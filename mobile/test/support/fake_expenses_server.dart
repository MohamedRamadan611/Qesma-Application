import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:qesma_api/qesma_api.dart';

import 'fake_groups_server.dart';

/// A response body captured from the real backend (the files in test/fixtures/expenses).
dynamic fixtureJson(String name) => jsonDecode(File('test/fixtures/expenses/$name.json').readAsStringSync());

Map<String, dynamic> fixtureMap(String name) => (fixtureJson(name) as Map).cast<String, dynamic>();

/// Deep copy, so a test can change a fixture without touching the shared one.
Map<String, dynamic> copyJson(Map<String, dynamic> json) => (jsonDecode(jsonEncode(json)) as Map).cast<String, dynamic>();

/// Parses with the generated serializers, exactly like the app does.
ExpenseView expenseFrom(Map<String, dynamic> json) => standardSerializers.deserializeWith(ExpenseView.serializer, json)!;

ExpenseView expenseFixture(String name) => expenseFrom(fixtureMap(name));

/// A new expense shaped like [base] (an EQUAL or EXACT fixture) with its own id, title and date.
Map<String, dynamic> cloneExpense(Map<String, dynamic> base, {required String id, required String title, String? date, int? version}) {
  final copy = copyJson(base);
  copy['id'] = id;
  copy['title'] = title;
  if (date != null) copy['expenseDate'] = date;
  if (version != null) copy['version'] = version;
  return copy;
}

/// The expenses endpoints of the backend, as far as the client depends on them: newest-first
/// paging, the date and member filters, `ETag` on the detail read, `If-Match` on delete and edit
/// (409 `VERSION_CONFLICT`, 404 once gone), the revisions list, the preview, and create with an
/// `Idempotency-Key` (replay, key reuse, the validation codes). List/detail bodies are real
/// responses captured from the backend. The preview and create/update calculate with the same
/// rules as the backend's engine (largest remainder, extra piasters to the lowest sort order) so
/// the app is tested against realistic server numbers: the app itself never calculates them.
class FakeExpensesServer extends FakeGroupsServer {
  FakeExpensesServer() {
    final json = fixtureMap('group');
    group = FakeGroup(id: json['id'] as String, name: json['name'] as String, type: json['type'] as String);
    for (final m in (json['members'] as List).cast<Map<String, dynamic>>()) {
      group.members.add(FakeMember(id: m['id'] as String, name: m['displayName'] as String, isYou: m['isYou'] as bool, sortOrder: m['sortOrder'] as int));
    }
    groups[group.id] = group;
  }

  late final FakeGroup group;

  /// Live expenses of the group, any order (the server sorts on read).
  final List<Map<String, dynamic>> expenses = [];

  /// Revisions per expense id, oldest first.
  final Map<String, List<Map<String, dynamic>>> revisions = {};

  /// Only the expenses endpoints are unreachable (the group itself still loads).
  bool expensesOffline = false;

  /// The next DELETE is applied but its reply is lost (the client sees a timeout).
  bool loseNextDeleteResponse = false;

  /// The next list request waits for this to complete before it is answered (a slow reply).
  Completer<void>? holdNextList;

  /// The next DELETE is applied, then waits for this to complete before it is answered.
  Completer<void>? holdNextDelete;

  /// Replies to detail reads carry no ETag header (the client must fall back to the body's version).
  bool omitEtag = false;

  /// The next revisions read fails with a server error.
  bool failNextRevisions = false;

  // ---- preview / create / update ----

  /// Every preview request body, in arrival order.
  final List<Map<String, dynamic>> previewBodies = [];

  /// Preview requests whose HTTP call the client cancelled.
  int previewsCancelled = 0;

  /// Each arriving preview takes the first gate here (if any) and waits for it: lets a test answer
  /// preview #1 after preview #2 (out-of-order replies).
  final List<Completer<void>> previewGates = [];

  /// When set, every preview reports this for payersTotalMatches regardless of the amounts (the server's word is final).
  bool? forcePayersTotalMatches;

  /// The next preview fails with a 500.
  bool failNextPreview = false;

  /// Every preview of a bill with a non-zero adjustment is refused with 422 `VALIDATION_ERROR`, as the engine would
  /// when an adjustment makes a share negative (A12). For the printed-total tolerance test (A174).
  bool rejectAdjustments = false;

  /// SA19: while set, every preview and save of a SHARES expense is refused with 422 `VALIDATION_ERROR` and this title,
  /// as the backend names the field in its message (for example `shareParticipants[1].shareUnits must be ...`).
  String? sharesProblemTitle;

  /// SA19: the fake's amount per share unit. Deliberately NOT the engine's proration, so a test can prove the app shows
  /// the server's numbers and never its own.
  static const int sharesPiastersPerUnit = 1111;

  /// Every create request: the key and the body, in arrival order (including replays).
  final List<({String? key, Map<String, dynamic> body})> creates = [];

  /// The Idempotency-Key of every create attempt that reached the server's door, including the ones
  /// that never got an answer (offline).
  final List<String?> createAttemptKeys = [];

  /// Every update request body, in arrival order.
  final List<Map<String, dynamic>> updates = [];

  /// The next create is stored but its reply is lost (the client sees a timeout).
  bool loseNextCreateResponse = false;

  /// The next create fails with a 500 before anything is stored.
  bool failNextCreate = false;

  /// The next create is refused with this 422 code (nothing stored), as if the server disagreed.
  String? forceNextCreateCode;

  /// The next update is applied but its reply is lost.
  bool loseNextUpdateResponse = false;

  /// Real backend preview responses (captured) for a restaurant bill, by the bill's key (see
  /// [itemizedKey]). A bill with an entry here is answered verbatim from the capture; any other
  /// restaurant bill is calculated by the engine below.
  final Map<String, Map<String, dynamic>> cannedPreviews = {};

  /// The inputs of a restaurant bill that decide its numbers (not the title, date or payers).
  String itemizedKey(Map<String, dynamic> body) => _canonical({
        'items': body['items'],
        'discount': body['discount'],
        'service': body['service'],
        'tax': body['tax'],
        'adjustmentMinor': body['adjustmentMinor'] ?? 0,
        if ((body['deliveryMinor'] as int? ?? 0) != 0) 'deliveryMinor': body['deliveryMinor'],
      });

  _ItemizedCalc? _itemized;

  final Map<String, ({String body, Map<String, dynamic> response})> _idempotency = {};
  int _newId = 0;

  /// Replaces the stored version, as if someone else edited the expense (for the 409 test).
  void bumpVersion(String id) {
    final e = expenses.firstWhere((x) => x['id'] == id);
    e['version'] = (e['version'] as int) + 1;
  }

  String get gid => group.id;

  /// Member ids in their fixed order.
  List<String> get memberOrder => (group.members.toList()..sort((a, b) => a.sortOrder.compareTo(b.sortOrder))).map((m) => m.id).toList();

  static final RegExp _path = RegExp(r'/api/v1/groups/([^/]+)/expenses(?:/([^/]+))?(/revisions)?$');

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    final match = _path.firstMatch(options.uri.path);
    if (match == null) return super.fetch(options, requestStream, cancelFuture);

    requests.add('${options.method} ${options.uri.path}${options.uri.hasQuery ? '?${options.uri.query}' : ''}'
        '${options.headers['If-Match'] != null ? ' if-match=${options.headers['If-Match']}' : ''}');
    if (options.method == 'POST' && match.group(2) == null) createAttemptKeys.add(options.headers['Idempotency-Key'] as String?);
    if (offline || expensesOffline) {
      throw DioException.connectionError(requestOptions: options, reason: 'offline', error: const HttpException('offline'));
    }
    if (match.group(1) != gid) return problemResponse(404, 'NOT_FOUND');

    final eid = match.group(2);
    if (eid == null) {
      if (options.method == 'POST') return _create(options, requestStream);
      final gate = holdNextList;
      holdNextList = null;
      if (gate != null) await gate.future;
      return _list(options);
    }
    if (eid == 'preview' && options.method == 'POST') return _preview(options, requestStream, cancelFuture);
    final current = expenses.where((e) => e['id'] == eid).firstOrNull;

    if (match.group(3) != null) {
      if (failNextRevisions) {
        failNextRevisions = false;
        return problemResponse(500, 'INTERNAL_ERROR');
      }
      final list = revisions[eid];
      // A revisions list survives the expense's deletion (A40).
      if (list == null && current == null) return problemResponse(404, 'NOT_FOUND');
      return jsonOk(200, list ?? const <Map<String, dynamic>>[]);
    }

    if (options.method == 'GET') {
      if (current == null) return problemResponse(404, 'NOT_FOUND');
      return jsonOk(200, current, etag: omitEtag ? null : '${current['version']}');
    }
    if (options.method == 'PUT') return _update(options, requestStream, current);
    if (options.method == 'DELETE') {
      if (current == null) return problemResponse(404, 'NOT_FOUND');
      if (options.headers['If-Match'] != '"${current['version']}"') return problemResponse(409, 'VERSION_CONFLICT');
      expenses.remove(current);
      final newVersion = (current['version'] as int) + 1;
      revisions.putIfAbsent(eid, () => []).add({
        'version': newVersion,
        'changeType': 'DELETE',
        'changedAt': '2026-11-09T10:00:00Z',
        'changedByUserId': 'u1',
        'snapshot': {...current, 'version': newVersion},
      });
      final gate = holdNextDelete;
      holdNextDelete = null;
      if (gate != null) await gate.future;
      if (loseNextDeleteResponse) {
        loseNextDeleteResponse = false;
        throw DioException.receiveTimeout(requestOptions: options, timeout: const Duration(seconds: 20));
      }
      return jsonOk(204, null, etag: '$newVersion');
    }
    return problemResponse(404, 'NOT_FOUND');
  }

  ResponseBody _list(RequestOptions options) {
    final q = options.uri.queryParameters;
    final page = int.parse(q['page'] ?? '0');
    final size = int.parse(q['size'] ?? '20');
    final from = q['fromDate'];
    final to = q['toDate'];
    final member = q['memberId'];

    bool involves(Map<String, dynamic> e) =>
        (e['payers'] as List).any((p) => p['memberId'] == member) || (e['shares'] as List).any((s) => s['memberId'] == member);

    // Newest first by expenseDate; the sort is stable, so ties keep insertion order.
    final matching = [
      for (final e in expenses)
        if ((from == null || (e['expenseDate'] as String).compareTo(from) >= 0) &&
            (to == null || (e['expenseDate'] as String).compareTo(to) <= 0) &&
            (member == null || involves(e)))
          e,
    ]..sort((a, b) => (b['expenseDate'] as String).compareTo(a['expenseDate'] as String));

    final pages = matching.isEmpty ? 1 : (matching.length + size - 1) ~/ size;
    final slice = matching.skip(page * size).take(size).toList();
    return jsonOk(200, {'items': slice, 'page': page, 'size': size, 'totalElements': matching.length, 'totalPages': pages});
  }

  // ---- body handling and the engine's rules ----

  Future<Map<String, dynamic>> _body(RequestOptions options, Stream<Uint8List>? stream) async {
    if (stream == null) return (options.data as Map?)?.cast<String, dynamic>() ?? {};
    final bytes = <int>[];
    await for (final chunk in stream) {
      bytes.addAll(chunk);
    }
    return bytes.isEmpty ? {} : (jsonDecode(utf8.decode(bytes)) as Map).cast<String, dynamic>();
  }

  /// Largest remainder with weight 1: everybody gets the integer part, the extra piasters go to
  /// the lowest sort order first (spec 7.2).
  Map<String, int> _equalShares(int total, List<String> ids) {
    final ordered = [for (final id in memberOrder) if (ids.contains(id)) id];
    final base = total ~/ ordered.length;
    final extra = total % ordered.length;
    return {for (var i = 0; i < ordered.length; i++) ordered[i]: base + (i < extra ? 1 : 0)};
  }

  ResponseBody? _problem;

  /// Validates like the backend. Returns the shares per member, or null after setting [_problem].
  Map<String, int>? _validate(Map<String, dynamic> body, {required bool requirePayers, bool checkPayersTotal = true}) {
    _problem = null;
    _itemized = null;
    if (body['splitType'] == 'ITEMIZED') return _validateItemized(body, requirePayers: requirePayers, checkPayersTotal: checkPayersTotal);
    final title = (body['title'] as String?)?.trim() ?? '';
    final total = body['totalMinor'] as int?;
    if (title.isEmpty || title.runes.length > 100 || total == null || total <= 0) {
      _problem = problemResponse(422, 'VALIDATION_ERROR');
      return null;
    }
    final known = memberOrder.toSet();
    final payers = (body['payers'] as List?)?.cast<Map<String, dynamic>>() ?? const [];
    if (requirePayers && payers.isEmpty) {
      _problem = problemResponse(422, 'VALIDATION_ERROR');
      return null;
    }
    if (payers.any((p) => !known.contains(p['memberId']))) {
      _problem = problemResponse(422, 'MEMBER_NOT_IN_GROUP');
      return null;
    }
    Map<String, int> shares;
    if (body['splitType'] == 'SHARES') {
      final problem = sharesProblemTitle;
      final list = (body['shareParticipants'] as List?)?.cast<Map<String, dynamic>>() ?? const [];
      if (problem != null) {
        _problem = problemResponse(422, 'VALIDATION_ERROR', title: problem);
        return null;
      }
      if (list.isEmpty || list.any((s) => !known.contains(s['memberId']))) {
        _problem = problemResponse(422, list.isEmpty ? 'VALIDATION_ERROR' : 'MEMBER_NOT_IN_GROUP');
        return null;
      }
      shares = {for (final s in list) s['memberId'] as String: (s['shareUnits'] as int) * sharesPiastersPerUnit};
    } else if (body['splitType'] == 'EXACT') {
      final list = (body['shares'] as List?)?.cast<Map<String, dynamic>>() ?? const [];
      if (list.any((s) => !known.contains(s['memberId']))) {
        _problem = problemResponse(422, 'MEMBER_NOT_IN_GROUP');
        return null;
      }
      shares = {for (final s in list) s['memberId'] as String: s['amountMinor'] as int};
      final sum = shares.values.fold<int>(0, (a, b) => a + b);
      if (sum != total || shares.values.every((v) => v == 0)) {
        _problem = problemResponse(422, 'SPLIT_TOTAL_MISMATCH');
        return null;
      }
    } else {
      final explicit = (body['participantMemberIds'] as List?)?.cast<String>();
      if (explicit != null && explicit.isEmpty) {
        _problem = problemResponse(422, 'VALIDATION_ERROR');
        return null;
      }
      if (explicit != null && explicit.any((id) => !known.contains(id))) {
        _problem = problemResponse(422, 'MEMBER_NOT_IN_GROUP');
        return null;
      }
      shares = _equalShares(total, explicit ?? memberOrder);
    }
    if (checkPayersTotal && payers.isNotEmpty && payers.fold<int>(0, (a, p) => a + (p['amountMinor'] as int)) != total) {
      _problem = problemResponse(422, 'PAYERS_TOTAL_MISMATCH');
      return null;
    }
    return shares;
  }

  Map<String, dynamic> _expenseJson(String id, int version, Map<String, dynamic> body, Map<String, int> shares) {
    final calc = _itemized;
    final json = _plainExpenseJson(id, version, body, shares);
    if (calc == null) return json;
    json['items'] = [
      for (var i = 0; i < calc.items.length; i++)
        // BSA2 response shape: the app still sends legacy amountMinor items, which the server stores as 1 x amount.
        {
          'id': '$id-item-$i',
          'name': calc.items[i]['name'],
          'quantity': calc.items[i]['quantity'],
          'unitAmountMinor': calc.items[i]['unitAmountMinor'],
          'amountMinor': calc.items[i]['amountMinor'],
          'assigneeMemberIds': calc.items[i]['assigneeMemberIds'],
          'slicesPerUnit': ?calc.items[i]['slicesPerUnit'],
          'assigneeSlices': ?calc.items[i]['assigneeSlices'],
        },
    ];
    json['charges'] = {
      'subtotalMinor': calc.subtotal,
      'discount': calc.discount == 0 ? null : {'bps': calc.discountBps, 'amountMinor': calc.discount},
      'service': !calc.hasService ? null : {'bps': calc.serviceBps, 'amountMinor': calc.service},
      'tax': !calc.hasTax ? null : {'bps': calc.taxBps, 'base': calc.taxBase, 'amountMinor': calc.tax},
      'adjustmentMinor': calc.adjustment,
      'deliveryMinor': calc.delivery,
    };
    json['shares'] = [
      for (final m in calc.members)
        {'memberId': m['memberId'], 'owedMinor': m['owedMinor'], 'itemsMinor': m['itemsMinor'], 'discountMinor': m['discountMinor'], 'serviceMinor': m['serviceMinor'], 'taxMinor': m['taxMinor'], 'adjustmentMinor': m['adjustmentMinor'], 'deliveryMinor': m['deliveryMinor']},
    ];
    return json;
  }

  Map<String, dynamic> _plainExpenseJson(String id, int version, Map<String, dynamic> body, Map<String, int> shares) => {
        'id': id,
        'groupId': gid,
        'title': (body['title'] as String).trim(),
        'splitType': body['splitType'],
        'category': body['category'] ?? 'OTHER',
        'paidFromPool': false,
        'totalMinor': body['totalMinor'],
        'expenseDate': body['expenseDate'],
        'payers': [for (final p in (body['payers'] as List).cast<Map<String, dynamic>>()) {'memberId': p['memberId'], 'amountMinor': p['amountMinor']}],
        'shares': [
          for (final id in memberOrder)
            if (shares.containsKey(id)) {'memberId': id, 'owedMinor': shares[id], 'itemsMinor': null, 'serviceMinor': null, 'taxMinor': null, 'adjustmentMinor': null, ..._shareExtras(body, id)},
        ],
        if (body['splitType'] == 'SHARES') 'periodFrom': body['periodFrom'],
        if (body['splitType'] == 'SHARES') 'periodTo': body['periodTo'],
        'items': null,
        'charges': null,
        'createdAt': '2026-11-09T10:00:00Z',
        'version': version,
      };

  /// SA19: what a SHARES share carries besides the amount: its units and, with a period, the stored (normalized)
  /// presence range (a missing bound is the period's bound, A195).
  Map<String, dynamic> _shareExtras(Map<String, dynamic> body, String memberId) {
    if (body['splitType'] != 'SHARES') return const {};
    final person = (body['shareParticipants'] as List).cast<Map<String, dynamic>>().firstWhere((s) => s['memberId'] == memberId);
    final periodFrom = body['periodFrom'];
    final periodTo = body['periodTo'];
    return {
      'shareUnits': person['shareUnits'],
      if (periodFrom != null) 'presentFrom': person['presentFrom'] ?? periodFrom,
      if (periodTo != null) 'presentTo': person['presentTo'] ?? periodTo,
    };
  }

  ResponseBody _created(Map<String, dynamic> expense, {bool replayed = false}) => ResponseBody.fromString(
        jsonEncode(expense),
        201,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
          'etag': ['"${expense['version']}"'],
          if (replayed) 'idempotency-replayed': ['true'],
        },
      );

  String _canonical(Object? value) {
    Object? sorted(Object? v) {
      if (v is Map) return {for (final k in (v.keys.map((k) => '$k').toList()..sort())) k: sorted(v[k])};
      if (v is List) return v.map(sorted).toList();
      return v;
    }

    return jsonEncode(sorted(value));
  }

  // ---- endpoints ----

  Future<ResponseBody> _preview(RequestOptions options, Stream<Uint8List>? stream, Future<void>? cancelFuture) async {
    final body = await _body(options, stream);
    previewBodies.add(copyJson(body));
    var cancelled = false;
    unawaited(cancelFuture?.then((_) {
      cancelled = true;
      previewsCancelled++;
    }));
    final gate = previewGates.isEmpty ? null : previewGates.removeAt(0);
    if (gate != null) await gate.future;
    if (cancelled) throw DioException.requestCancelled(requestOptions: options, reason: 'cancelled');
    if (failNextPreview) {
      failNextPreview = false;
      return problemResponse(500, 'INTERNAL_ERROR');
    }
    if (rejectAdjustments && ((body['adjustmentMinor'] as int?) ?? 0) != 0) return problemResponse(422, 'VALIDATION_ERROR');
    if (body['splitType'] == 'ITEMIZED' && (body['payers'] == null || (body['payers'] as List).isEmpty)) {
      final canned = cannedPreviews[itemizedKey(body)];
      if (canned != null) return jsonOk(200, canned);
    }
    final shares = _validate(body, requirePayers: false, checkPayersTotal: false);
    if (shares == null) return _problem!;
    final payers = (body['payers'] as List?)?.cast<Map<String, dynamic>>() ?? const [];
    final matches = forcePayersTotalMatches ?? (payers.isNotEmpty && payers.fold<int>(0, (a, p) => a + (p['amountMinor'] as int)) == body['totalMinor']);
    final calc = _itemized;
    if (calc != null) {
      return jsonOk(200, {
        'totalMinor': body['totalMinor'],
        'subtotalMinor': calc.subtotal,
        'discountMinor': calc.discount == 0 ? null : calc.discount,
        'serviceMinor': calc.service,
        'taxMinor': calc.tax,
        'adjustmentMinor': calc.adjustment,
        'deliveryMinor': calc.delivery,
        'members': calc.members,
        'payersTotalMatches': matches,
      });
    }
    return jsonOk(200, {
      'totalMinor': body['totalMinor'],
      if (body['splitType'] == 'SHARES') 'periodFrom': body['periodFrom'],
      if (body['splitType'] == 'SHARES') 'periodTo': body['periodTo'],
      'members': [
        for (final id in memberOrder)
          if (shares.containsKey(id)) {'memberId': id, 'owedMinor': shares[id], 'itemsMinor': null, 'serviceMinor': null, 'taxMinor': null, 'adjustmentMinor': null, ..._shareExtras(body, id)},
      ],
      'payersTotalMatches': matches,
    });
  }

  Future<ResponseBody> _create(RequestOptions options, Stream<Uint8List>? stream) async {
    final body = await _body(options, stream);
    final key = options.headers['Idempotency-Key'] as String?;
    creates.add((key: key, body: copyJson(body)));
    final uuid = RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$');
    if (key == null || !uuid.hasMatch(key)) return problemResponse(422, 'VALIDATION_ERROR');

    final canonical = _canonical(body);
    final stored = _idempotency[key];
    if (stored != null) {
      if (stored.body != canonical) return problemResponse(422, 'IDEMPOTENCY_KEY_REUSED');
      return _created(stored.response, replayed: true);
    }
    if (failNextCreate) {
      failNextCreate = false;
      return problemResponse(500, 'INTERNAL_ERROR');
    }
    final forced = forceNextCreateCode;
    if (forced != null) {
      forceNextCreateCode = null;
      return problemResponse(422, forced);
    }
    final shares = _validate(body, requirePayers: true);
    if (shares == null) return _problem!;

    final expense = _expenseJson('new-${_newId++}', 1, body, shares);
    expenses.add(expense);
    _idempotency[key] = (body: canonical, response: expense);
    revisions['${expense['id']}'] = [
      {'version': 1, 'changeType': 'CREATE', 'changedAt': '2026-11-09T10:00:00Z', 'changedByUserId': 'u1', 'snapshot': expense},
    ];
    if (loseNextCreateResponse) {
      loseNextCreateResponse = false;
      throw DioException.receiveTimeout(requestOptions: options, timeout: const Duration(seconds: 20));
    }
    return _created(expense);
  }

  Future<ResponseBody> _update(RequestOptions options, Stream<Uint8List>? stream, Map<String, dynamic>? current) async {
    final body = await _body(options, stream);
    updates.add(copyJson(body));
    if (current == null) return problemResponse(404, 'NOT_FOUND');
    if (options.headers['If-Match'] != '"${current['version']}"') return problemResponse(409, 'VERSION_CONFLICT');
    final shares = _validate(body, requirePayers: true);
    if (shares == null) return _problem!;

    final version = (current['version'] as int) + 1;
    final updated = _expenseJson('${current['id']}', version, body, shares);
    expenses[expenses.indexOf(current)] = updated;
    revisions.putIfAbsent('${current['id']}', () => []).add({'version': version, 'changeType': 'UPDATE', 'changedAt': '2026-11-09T10:00:00Z', 'changedByUserId': 'u1', 'snapshot': updated});
    if (loseNextUpdateResponse) {
      loseNextUpdateResponse = false;
      throw DioException.receiveTimeout(requestOptions: options, timeout: const Duration(seconds: 20));
    }
    return jsonOk(200, updated, etag: '$version');
  }

  // ---- the restaurant-bill engine (spec 7.4), as the backend applies it ----

  /// Largest remainder: everybody gets the integer part of their weighted share, the leftover
  /// piasters go to the largest remainders, ties to the lowest sort order. A negative [total] is
  /// spread as its absolute value and negated.
  Map<String, int> _lrm(int total, Map<String, int> weights) {
    final order = memberOrder;
    final ids = [for (final id in order) if ((weights[id] ?? 0) > 0) id];
    final sum = ids.fold<int>(0, (a, id) => a + weights[id]!);
    if (ids.isEmpty || sum == 0) return {for (final id in ids) id: 0};
    final sign = total < 0 ? -1 : 1;
    final t = total.abs();
    final base = {for (final id in ids) id: t * weights[id]! ~/ sum};
    final remainder = {for (final id in ids) id: t * weights[id]! % sum};
    var left = t - base.values.fold<int>(0, (a, b) => a + b);
    final byRemainder = [...ids]..sort((a, b) {
        final byValue = remainder[b]!.compareTo(remainder[a]!);
        return byValue != 0 ? byValue : order.indexOf(a).compareTo(order.indexOf(b));
      });
    for (final id in byRemainder) {
      if (left == 0) break;
      base[id] = base[id]! + 1;
      left--;
    }
    return {for (final id in ids) id: sign * base[id]!};
  }

  Map<String, int>? _validateItemized(Map<String, dynamic> body, {required bool requirePayers, required bool checkPayersTotal}) {
    ResponseBody? fail(String code) {
      _problem = problemResponse(422, code);
      return null;
    }

    final title = (body['title'] as String?)?.trim() ?? '';
    if (title.isEmpty || title.runes.length > 100) {
      fail('VALIDATION_ERROR');
      return null;
    }
    final known = memberOrder.toSet();
    final items = (body['items'] as List?)?.cast<Map<String, dynamic>>() ?? const [];
    if (items.isEmpty || items.length > 100) {
      fail('VALIDATION_ERROR');
      return null;
    }
    final itemsByMember = <String, int>{};
    var subtotal = 0;
    final normalized = <Map<String, dynamic>>[];
    for (final item in items) {
      final name = (item['name'] as String?)?.trim() ?? '';
      // BSA2 / A172: either legacy `amountMinor` (quantity 1) or `unitAmountMinor` with an optional quantity (1..999).
      final legacy = item['amountMinor'] as int?;
      final unit = item['unitAmountMinor'] as int?;
      final quantity = (item['quantity'] as int?) ?? 1;
      if ((legacy != null && (unit != null || item.containsKey('quantity'))) || quantity < 1 || quantity > 999) {
        fail('VALIDATION_ERROR');
        return null;
      }
      final amount = legacy ?? (unit == null ? null : unit * quantity);
      final assignees = (item['assigneeMemberIds'] as List?)?.cast<String>() ?? const [];
      if (name.isEmpty || name.runes.length > 100 || amount == null || amount <= 0 || assignees.isEmpty) {
        fail('VALIDATION_ERROR');
        return null;
      }
      if (assignees.any((id) => !known.contains(id))) {
        fail('MEMBER_NOT_IN_GROUP');
        return null;
      }
      // A212, A213: both or neither; the slices name exactly the assignees and add up to size x quantity.
      final size = item['slicesPerUnit'] as int?;
      final slices = (item['assigneeSlices'] as List?)?.cast<Map<String, dynamic>>();
      final weights = {for (final s in slices ?? const <Map<String, dynamic>>[]) s['memberId'] as String: s['slices'] as int};
      if ((size == null) != (slices == null) ||
          (size != null &&
              (size < 2 ||
                  size > 16 ||
                  weights.length != slices!.length ||
                  weights.length != assignees.length ||
                  !assignees.every(weights.containsKey) ||
                  weights.values.any((n) => n < 1) ||
                  weights.values.fold<int>(0, (a, b) => a + b) != size * quantity))) {
        fail('VALIDATION_ERROR');
        return null;
      }
      subtotal += amount;
      normalized.add({
        'name': item['name'],
        'quantity': quantity,
        'unitAmountMinor': legacy ?? unit,
        'amountMinor': amount,
        'assigneeMemberIds': item['assigneeMemberIds'],
        'slicesPerUnit': ?size,
        'assigneeSlices': ?slices,
      });
      _lrm(amount, size != null ? weights : {for (final id in assignees) id: 1}).forEach((id, v) => itemsByMember[id] = (itemsByMember[id] ?? 0) + v);
    }

    // A171: one bill discount, a percentage or an amount, 0 < discount < subtotal; allocated over the item shares.
    final discountMap = body['discount'] as Map?;
    final discountBps = discountMap?['bps'] as int?;
    final discountAmount = discountMap?['amountMinor'] as int?;
    var discount = 0;
    if (discountMap != null) {
      if ((discountBps == null) == (discountAmount == null) || (discountBps != null && (discountBps < 1 || discountBps > 9999))) {
        fail('VALIDATION_ERROR');
        return null;
      }
      discount = discountBps != null ? (subtotal * discountBps + 5000) ~/ 10000 : discountAmount!;
      if (discount <= 0 || discount >= subtotal) {
        fail('VALIDATION_ERROR');
        return null;
      }
    }
    final discountShares = discount == 0 ? <String, int>{} : _lrm(discount, itemsByMember);
    final netByMember = {for (final id in itemsByMember.keys) id: itemsByMember[id]! - (discountShares[id] ?? 0)};
    final netSubtotal = subtotal - discount;

    final serviceMap = body['service'] as Map?;
    final serviceBps = serviceMap?['bps'] as int?;
    final serviceAmountForm = serviceMap?['amountMinor'] as int?;
    final taxMap = body['tax'] as Map?;
    final taxBps = taxMap?['bps'] as int?;
    final taxAmountForm = taxMap?['amountMinor'] as int?;
    final taxBase = (taxMap?['base'] as String?) ?? 'SUBTOTAL_PLUS_SERVICE';
    if ((serviceBps != null && (serviceBps < 0 || serviceBps > 10000)) || (taxBps != null && (taxBps < 0 || taxBps > 10000))) {
      fail('VALIDATION_ERROR');
      return null;
    }
    final adjustment = (body['adjustmentMinor'] as int?) ?? 0;
    // A180: delivery, an amount outside discount, service and tax, split equally among members with an item.
    final delivery = (body['deliveryMinor'] as int?) ?? 0;
    if (delivery < 0 || delivery > 1000000000000) {
      fail('VALIDATION_ERROR');
      return null;
    }

    final hasService = serviceBps != null || serviceAmountForm != null;
    final hasTax = taxBps != null || taxAmountForm != null;
    final service = serviceBps != null ? (netSubtotal * serviceBps + 5000) ~/ 10000 : (serviceAmountForm ?? 0);
    final serviceShares = hasService ? _lrm(service, netByMember) : <String, int>{};
    final withService = {for (final id in netByMember.keys) id: netByMember[id]! + (serviceShares[id] ?? 0)};
    final taxBaseTotal = taxBase == 'SUBTOTAL' ? netSubtotal : netSubtotal + service;
    final tax = taxBps != null ? (taxBaseTotal * taxBps + 5000) ~/ 10000 : (taxAmountForm ?? 0);
    final taxShares = hasTax ? _lrm(tax, taxBase == 'SUBTOTAL' ? netByMember : withService) : <String, int>{};
    final adjustmentShares = adjustment == 0 ? <String, int>{} : _lrm(adjustment, netByMember);
    final deliveryShares = delivery == 0 ? <String, int>{} : _lrm(delivery, {for (final id in itemsByMember.keys) id: 1});

    final total = netSubtotal + service + tax + delivery + adjustment;
    final members = <Map<String, dynamic>>[];
    final owedByMember = <String, int>{};
    for (final id in memberOrder) {
      if (!itemsByMember.containsKey(id)) continue;
      final owed = netByMember[id]! + (serviceShares[id] ?? 0) + (taxShares[id] ?? 0) + (deliveryShares[id] ?? 0) + (adjustmentShares[id] ?? 0);
      if (owed < 0) {
        fail('VALIDATION_ERROR');
        return null;
      }
      if (owed == 0) continue; // a member who owes nothing is not a participant (A34)
      owedByMember[id] = owed;
      members.add({
        'memberId': id,
        'owedMinor': owed,
        'itemsMinor': itemsByMember[id],
        'discountMinor': discountShares[id] ?? 0,
        'serviceMinor': serviceShares[id] ?? 0,
        'taxMinor': taxShares[id] ?? 0,
        'adjustmentMinor': adjustmentShares[id] ?? 0,
        'deliveryMinor': deliveryShares[id] ?? 0,
      });
    }
    if (total <= 0) {
      fail('VALIDATION_ERROR');
      return null;
    }

    final payers = (body['payers'] as List?)?.cast<Map<String, dynamic>>() ?? const [];
    if (requirePayers && payers.isEmpty) {
      fail('VALIDATION_ERROR');
      return null;
    }
    if (payers.any((p) => !known.contains(p['memberId']))) {
      fail('MEMBER_NOT_IN_GROUP');
      return null;
    }
    if (body['totalMinor'] != null && body['totalMinor'] != total) {
      fail('SPLIT_TOTAL_MISMATCH');
      return null;
    }
    body['totalMinor'] = total;
    if (checkPayersTotal && payers.isNotEmpty && payers.fold<int>(0, (a, p) => a + (p['amountMinor'] as int)) != total) {
      fail('PAYERS_TOTAL_MISMATCH');
      return null;
    }
    _itemized = _ItemizedCalc(
      items: normalized,
      subtotal: subtotal,
      discount: discount,
      discountBps: discountBps,
      service: service,
      tax: tax,
      adjustment: adjustment,
      delivery: delivery,
      serviceBps: serviceBps,
      hasService: hasService,
      taxBps: taxBps,
      hasTax: hasTax,
      taxBase: taxBase,
      members: members,
    );
    return owedByMember;
  }
}

/// The numbers of one restaurant bill, as the engine works them out.
class _ItemizedCalc {
  _ItemizedCalc({
    required this.items,
    required this.subtotal,
    required this.discount,
    required this.discountBps,
    required this.service,
    required this.tax,
    required this.adjustment,
    required this.delivery,
    required this.serviceBps,
    required this.hasService,
    required this.taxBps,
    required this.hasTax,
    required this.taxBase,
    required this.members,
  });

  final List<Map<String, dynamic>> items;
  final int subtotal;
  final int discount;
  final int? discountBps;
  final int service;
  final int tax;
  final int adjustment;
  final int delivery;
  final int? serviceBps;
  final bool hasService;
  final int? taxBps;
  final bool hasTax;
  final String taxBase;
  final List<Map<String, dynamic>> members;
}
