import 'dart:convert';

import 'package:drift/drift.dart' show Variable;
import 'package:flutter_test/flutter_test.dart';
import 'package:qesma/core/api/uuid_v4.dart';
import 'package:qesma/local/errors.dart';
import 'package:qesma/local/service/commands.dart';
import 'package:qesma/local/service/expense_service.dart';
import 'package:qesma/local/service/expense_validator.dart';
import 'package:qesma/local/service/idempotency_service.dart';
import 'package:qesma/local/service/json_fields.dart';

import 'support/local_http.dart';

/// An item split by slices through the local HTTP contract (SA24, STANDALONE_SPEC 23, A212-A217): create, preview, edit,
/// revisions, replay and the validation matrix of the Java `ItemizedExpensesIT`.
void main() {
  late LocalHttp http;
  late String gid;
  late String you;
  late String ali;
  late String sara;

  setUp(() async {
    http = await LocalHttp.open();
    final g = await http.group();
    gid = g['id'] as String;
    you = g['yourMemberId'] as String;
    ali = await http.member(gid, 'Ali');
    sara = await http.member(gid, 'Sara');
  });
  tearDown(() => http.close());

  void expectProblem(dynamic r, int status, String code) =>
      expect((r.statusCode, r.data['code']), (status, code), reason: '${r.data}');

  Map<String, Object?> had(String memberId, Object? slices) => {'memberId': memberId, 'slices': slices};

  /// A 255.00 pizza; [size] or [slices] null = the field is not sent.
  Map<String, Object?> pizza(Object? size, List<Map<String, Object?>?>? slices, List<String> assignees) => {
        'name': 'Pizza',
        'unitAmountMinor': 25500,
        'assigneeMemberIds': assignees,
        'slicesPerUnit': ?size,
        'assigneeSlices': ?slices,
      };

  Map<String, Object?> bill(List<Map<String, Object?>> items, {int total = 25500}) => {
        'title': 'Pizza night',
        'expenseDate': '2026-11-10',
        'splitType': 'ITEMIZED',
        'payers': [
          {'memberId': you, 'amountMinor': total},
        ],
        'items': items,
      };

  Map<String, Object?> sliced() => bill([
        pizza(8, [had(sara, 2), had(you, 3), had(ali, 3)], [sara, you, ali]),
      ]);

  Map<String, Object?> owedOf(dynamic data, [String list = 'shares']) =>
      {for (final s in data[list] as List) s['memberId'] as String: s['owedMinor']};

  group('create, read and preview', () {
    test('the slices are returned in member order, null on an equal item; GET and preview agree with create', () async {
      final body = bill([
        pizza(8, [had(sara, 2), had(you, 3), had(ali, 3)], [sara, you, ali]),
        {'name': 'Pepsi', 'amountMinor': 300, 'assigneeMemberIds': [ali, you, sara]},
      ], total: 25800);
      final created = await http.expense(gid, body);
      expect(created.statusCode, 201, reason: '${created.data}');
      final items = created.data['items'] as List;
      expect(items[0]['slicesPerUnit'], 8);
      expect(items[0]['assigneeSlices'], [had(you, 3), had(ali, 3), had(sara, 2)]);
      expect(items[0]['assigneeMemberIds'], [you, ali, sara]);
      expect((items[1] as Map).keys, isNot(anyOf(contains('slicesPerUnit'), contains('assigneeSlices'))));
      // 255.00 x 3/8 = 95.625 twice: the leftover piaster goes to the lower sort order; the drinks are 1.00 each.
      expect(owedOf(created.data), {you: 9663, ali: 9662, sara: 6475});

      expect((await http.get('/groups/$gid/expenses/${created.data['id']}')).data, created.data);
      final preview = await http.post('/groups/$gid/expenses/preview', body);
      expect(preview.statusCode, 200, reason: '${preview.data}');
      expect(owedOf(preview.data, 'members'), owedOf(created.data));
    });

    test('a legacy amountMinor line counts as quantity 1; quantity 2 needs 2 x the size', () async {
      final legacy = {
        'name': 'Pizza', 'amountMinor': 25500, 'assigneeMemberIds': [you, ali],
        'slicesPerUnit': 4, 'assigneeSlices': [had(you, 1), had(ali, 3)],
      };
      final r = await http.expense(gid, bill([legacy]));
      expect(r.statusCode, 201, reason: '${r.data}');
      expect(owedOf(r.data), {you: 6375, ali: 19125});
      final two = {...pizza(4, [had(you, 1), had(ali, 3)], [you, ali]), 'quantity': 2};
      expectProblem(await http.expense(gid, bill([two], total: 51000)), 422, 'VALIDATION_ERROR');
    });

    test('a member who has slices cannot be deleted', () async {
      expect((await http.expense(gid, sliced())).statusCode, 201);
      expectProblem(await http.delete('/groups/$gid/members/$sara'), 409, 'MEMBER_HAS_TRANSACTIONS');
    });
  });

  group('edit and revisions', () {
    test('sliced -> equal -> sliced: the columns are cleared, then set; every revision keeps its own state', () async {
      final id = (await http.expense(gid, sliced())).data['id'];
      Future<int> slicedCells() async => (await http.db
              .customSelect('SELECT (SELECT COUNT(slices) FROM expense_item_assignees) + '
                  '(SELECT COUNT(slices_per_unit) FROM expense_items) AS n')
              .getSingle())
          .read<int>('n');
      expect(await slicedCells(), 4);

      final equal = await http.put('/groups/$gid/expenses/$id', bill([pizza(null, null, [you, ali, sara])]), ifMatch: '"1"');
      expect(equal.statusCode, 200, reason: '${equal.data}');
      expect(owedOf(equal.data), {you: 8500, ali: 8500, sara: 8500});
      expect(await slicedCells(), 0);

      final back = await http.put('/groups/$gid/expenses/$id', sliced(), ifMatch: '"2"');
      expect(owedOf(back.data), {you: 9563, ali: 9562, sara: 6375});
      expect(await slicedCells(), 4);

      final revs = (await http.get('/groups/$gid/expenses/$id/revisions')).data as List;
      expect([for (final r in revs) (r['snapshot']['items'] as List).single['slicesPerUnit']], [8, null, 8]);
      expect((revs[0]['snapshot']['items'] as List).single['assigneeSlices'], [had(you, 3), had(ali, 3), had(sara, 2)]);
    });

    test('an equal item writes a snapshot without the slice keys, as before SA24, and reads back with them null', () async {
      final created = await http.expense(gid, bill([pizza(null, null, [you, ali])]));
      final id = created.data['id'];
      final stored = await http.db.customSelect("SELECT snapshot FROM expense_revisions WHERE expense_id = '$id'").getSingle();
      expect(stored.read<String>('snapshot').toLowerCase(), isNot(contains('slices')));
      final revs = (await http.get('/groups/$gid/expenses/$id/revisions')).data as List;
      expect(revs.single['snapshot'], created.data);
    });
  });

  group('replay (A166 pattern)', () {
    test('the order of the counts is not meaning; other counts are another request', () async {
      final key = newUuidV4();
      final first = await http.expense(gid, sliced(), key: key);
      final again = await http.expense(
          gid, bill([pizza(8, [had(ali, 3), had(sara, 2), had(you, 3)], [ali, sara, you])]), key: key);
      expect((again.statusCode, again.headers.value('idempotency-replayed')), (201, 'true'));
      expect(again.data, first.data);
      for (final other in [
        pizza(8, [had(ali, 2), had(sara, 3), had(you, 3)], [ali, sara, you]),
        pizza(null, null, [ali, sara, you]),
      ]) {
        expectProblem(await http.expense(gid, bill([other]), key: key), 422, 'IDEMPOTENCY_KEY_REUSED');
      }
      expect(await http.count('expenses'), 1);
    });

    test('a response stored before SA24 (no slice keys) replays unchanged', () async {
      final key = newUuidV4();
      final body = bill([pizza(null, null, [you, ali])]);
      final first = await http.expense(gid, body, key: key);
      final row = await http.db.customSelect('SELECT response_body AS b FROM idempotency_keys WHERE "key" = ?',
          variables: [Variable.withString(key)]).getSingle();
      expect(row.read<String>('b').toLowerCase(), isNot(contains('slices')));
      final again = await http.expense(gid, body, key: key);
      expect(again.headers.value('idempotency-replayed'), 'true');
      expect(again.data, first.data);
    });

    test('canonical form: both keys after the assignees, sorted by member id, and only when present (Java RequestHasher)', () {
      const a = '00000000-0000-4000-8000-0000000000b1';
      const b = '00000000-0000-4000-8000-0000000000b2';
      String items(Map<String, Object?> item) {
        final v = ExpenseValidator.validate(ExpenseIn.read(JsonFields(bill([item]))));
        return jsonEncode((jsonDecode(IdempotencyService.fingerprint(ExpenseService.canonical('e', 'g', v))) as Map)['items']);
      }

      expect(items(pizza(8, [had(b, 2), had(a, 6)], [b, a])),
          '[{"name":"Pizza","amountMinor":25500,"assigneeMemberIds":["$a","$b"],"slicesPerUnit":8,'
          '"assigneeSlices":[{"memberId":"$a","slices":6},{"memberId":"$b","slices":2}]}]');
      expect(items(pizza(null, null, [b, a])), '[{"name":"Pizza","amountMinor":25500,"assigneeMemberIds":["$a","$b"]}]');
    });
  });

  group('validation (V32, V33, A216)', () {
    const outsider = '00000000-0000-4000-8000-0000000000ff';
    final cases = <String, Map<String, Object?> Function()>{
      'one below': () => pizza(8, [had(you, 4), had(ali, 3)], [you, ali]),
      'one above': () => pizza(8, [had(you, 4), had(ali, 5)], [you, ali]),
      'a zero count': () => pizza(8, [had(you, 8), had(ali, 0)], [you, ali]),
      'size 1': () => pizza(1, [had(you, 1)], [you]),
      'size 17': () => pizza(17, [had(you, 17)], [you]),
      'a size without counts': () => pizza(8, null, [you]),
      'counts without a size': () => pizza(null, [had(you, 8)], [you]),
      'an empty list without a size': () => pizza(null, [], [you]),
      'an empty list with a size': () => pizza(8, [], [you]),
      'a member twice': () => pizza(8, [had(you, 4), had(you, 4)], [you]),
      'other members': () => pizza(8, [had(you, 4), had(sara, 4)], [you, ali]),
      'an outsider in the counts only': () => pizza(8, [had(you, 4), had(outsider, 4)], [you, ali]),
      'an assignee without slices': () => pizza(8, [had(you, 8)], [you, ali]),
      'a count missing': () => pizza(8, [had(you, null)], [you]),
      'a member missing': () => pizza(8, [{'slices': 8}], [you]),
      'a null entry': () => pizza(8, [null], [you]),
      '101 entries': () => pizza(8, [for (var i = 0; i < 101; i++) had(you, 1)], [you]),
    };
    for (final c in cases.entries) {
      test('${c.key} is 422 VALIDATION_ERROR on create, preview and update', () async {
        final id = (await http.expense(gid, sliced())).data['id'];
        final body = bill([c.value()]);
        expectProblem(await http.expense(gid, body), 422, 'VALIDATION_ERROR');
        expectProblem(await http.post('/groups/$gid/expenses/preview', body), 422, 'VALIDATION_ERROR');
        expectProblem(await http.put('/groups/$gid/expenses/$id', body, ifMatch: '"1"'), 422, 'VALIDATION_ERROR');
        expect(await http.count('expense_revisions'), 1, reason: 'nothing was written');
      });
    }

    test('an outsider in both lists is MEMBER_NOT_IN_GROUP', () async {
      final body = bill([pizza(8, [had(you, 4), had(outsider, 4)], [you, outsider])]);
      expectProblem(await http.expense(gid, body), 422, 'MEMBER_NOT_IN_GROUP');
      expectProblem(await http.post('/groups/$gid/expenses/preview', body), 422, 'MEMBER_NOT_IN_GROUP');
    });

    test('half a slice is not an integer: 400 like Jackson', () async {
      expect((await http.expense(gid, bill([pizza(8, [had(you, 7.5)], [you])]))).statusCode, 400);
    });

    test('messages are the Java ones', () {
      String message(Map<String, Object?> item) {
        try {
          ExpenseValidator.validate(ExpenseIn.read(JsonFields(bill([item]))));
        } on LocalApiException catch (e) {
          return e.title;
        }
        fail('accepted');
      }

      expect(message(cases['101 entries']!()), 'At most 100 assigneeSlices per item are allowed');
      expect(message(cases['a count missing']!()), 'Every assigneeSlices entry needs memberId and slices');
      expect(message(cases['one below']!()), 'The slices must add up to slicesPerUnit x quantity');
      // The assignee checks come before the line, as in Java.
      expect(message({...pizza(8, null, []), 'unitAmountMinor': 0}), 'Every item needs at least one assignee');
    });
  });
}
