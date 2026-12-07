import 'package:flutter_test/flutter_test.dart';
import 'package:qesma/local/service/local_context.dart';
import 'package:qesma/local/service/reminder_service.dart';

import '../backend/support/local_http.dart';

/// STANDALONE_SPEC 22.1, 22.2, 22.8 (A203-A205): which groups are planned, through the real local backend and database.
/// The fake clock starts on 2026-11-17 at 10:00 UTC.
void main() {
  late LocalHttp http;
  late ReminderService service;
  final now = DateTime(2026, 11, 17, 12);

  setUp(() async {
    http = await LocalHttp.open();
    service = ReminderService(LocalContext(http.db, clock: () => http.now[0]));
  });
  tearDown(() => http.close());

  /// A group where Ali owes you 50.00.
  Future<({String gid, String you, String ali, String expense})> open({String name = 'Dahab'}) async {
    final g = await http.group(name: name);
    final gid = g['id'] as String, you = g['yourMemberId'] as String;
    final ali = await http.member(gid, 'Ali');
    final r = await http.expense(gid, equalBody(10000, [(id: you, amount: 10000)]));
    return (gid: gid, you: you, ali: ali, expense: (r.data as Map)['id'] as String);
  }

  Future<List<int>> days([DateTime? at]) async => [for (final r in await service.plan(at ?? now)) r.at.day];

  test('an unsettled group is planned with its name and type; a settled one is silent', () async {
    final g = await open();
    final plan = await service.plan(now);
    expect([for (final r in plan) r.at.day], [19, 21, 23, 25, 27]);
    expect((plan.first.count, plan.first.groupId, plan.first.groupName, plan.first.groupType), (1, g.gid, 'Dahab', 'TRIP'));

    await http.settlement(g.gid, {'fromMemberId': g.ali, 'toMemberId': g.you, 'amountMinor': 5000, 'settledOn': '2026-11-17'});
    expect(await service.plan(now), isEmpty);
  });

  test('several groups share a notification that only says how many', () async {
    await open();
    await open(name: 'Flat');
    final first = (await service.plan(now)).first;
    expect((first.count, first.groupId, first.groupName), (2, null, null));
  });

  test('a new ledger change moves the anchor, a delete included', () async {
    final g = await open();
    await open(name: 'Other'); // stays open after the delete below
    http.advance(const Duration(days: 3));
    expect((await http.delete('/groups/${g.gid}/expenses/${g.expense}', ifMatch: '"1"')).statusCode, 204);
    expect((await http.expense(g.gid, equalBody(2000, [(id: g.you, amount: 2000)]))).statusCode, 201);
    // Other keeps 19..27 from the 17th; Dahab restarts from the 20th (22..30).
    expect(await days(), [19, 21, 23, 25, 27, 30]);
  });

  test('a trip end date after the last change is the anchor', () async {
    final g = await open();
    expect((await http.patch('/groups/${g.gid}', {'tripEndDate': '2026-11-24'}, ifMatch: '"1"')).statusCode, 200);
    expect(await days(), [26, 28, 30, 2, 4]);
  });

  test('muted and archived groups and the global switch schedule nothing', () async {
    final g = await open();
    await service.setMuted(g.gid, true);
    expect(await days(), isEmpty);
    await service.setMuted(g.gid, false);
    await http.db.groupsDao.setArchivedAt(g.gid, 1);
    expect(await days(), isEmpty);
    await http.db.groupsDao.setArchivedAt(g.gid, null);
    await service.setEnabled(false);
    expect(await days(), isEmpty);
    await service.setEnabled(true);
    expect(await days(), isNotEmpty);
  });

  test('money still in the pool counts as open', () async {
    final g = await http.group();
    final gid = g['id'] as String, you = g['yourMemberId'] as String;
    final ali = await http.member(gid, 'Ali');
    expect((await http.patch('/groups/$gid', {'treasurerMemberId': you}, ifMatch: '"1"')).statusCode, 200);
    expect(await days(), isEmpty);
    final r = await http.settlement(gid, {'fromMemberId': ali, 'toMemberId': you, 'amountMinor': 5000, 'settledOn': '2026-11-17', 'kind': 'POOL_DEPOSIT'});
    expect(r.statusCode, 201);
    expect(await days(), isNotEmpty);
  });

  test('the permission card is wanted once, only for an open unmuted group', () async {
    final g = await open();
    final quiet = (await http.group(name: 'Empty'))['id'] as String;
    expect(await service.shouldAsk(g.gid), isTrue);
    expect(await service.shouldAsk(quiet), isFalse);
    await service.setMuted(g.gid, true);
    expect(await service.shouldAsk(g.gid), isFalse);
    await service.setMuted(g.gid, false);
    await service.setPermissionAsked();
    expect(await service.shouldAsk(g.gid), isFalse);
  });
}
