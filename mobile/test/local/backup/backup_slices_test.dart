import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:qesma/local/backup/backup_format.dart';
import 'package:qesma/local/backup/backup_service.dart';
import 'package:qesma/local/backup/backup_validator.dart';
import 'package:qesma/local/db/local_database.dart';

import '../backend/support/local_http.dart';
import 'support/backup_support.dart';

/// Schema 15 (SA24): an item split by slices survives export -> import; a schema 14 file imports unchanged; a file whose
/// slices break STANDALONE_SPEC 23.1 is refused before anything is written.
void main() {
  late LocalHttp source;

  setUp(() async {
    source = await LocalHttp.open(profileName: 'Mona');
    await seedRichLedger(source);
  });
  tearDown(() => source.close());

  /// Two 255.00 pizzas of 8: 10 slices for "you", 6 for Omar.
  Future<void> addSliced() async {
    final g = await source.group(name: 'Pizza');
    final gid = g['id'] as String;
    final you = g['yourMemberId'] as String;
    final omar = await source.member(gid, 'Omar');
    final r = await source.expense(gid, {
      'title': 'Pizza night',
      'expenseDate': '2026-11-14',
      'splitType': 'ITEMIZED',
      'payers': [
        {'memberId': you, 'amountMinor': 51000},
      ],
      'items': [
        {
          'name': 'Pizza', 'quantity': 2, 'unitAmountMinor': 25500, 'assigneeMemberIds': [you, omar],
          'slicesPerUnit': 8,
          'assigneeSlices': [{'memberId': you, 'slices': 10}, {'memberId': omar, 'slices': 6}],
        },
      ],
    });
    expect(r.statusCode, 201, reason: '${r.data}');
  }

  Future<LocalHttp> restore(Uint8List bytes) async {
    final target = LocalDatabase.inMemory();
    final service = BackupService(target);
    await service.restore(await service.prepareRestore(bytes));
    final restored = await LocalHttp.open(database: target, withProfile: false);
    addTearDown(restored.close);
    return restored;
  }

  List<Map<String, dynamic>> rows(Map<String, dynamic> json, String table) =>
      (json[table] as List).cast<Map<String, dynamic>>();

  test('round trip: the contract reads back identically at schema 15, format 1', () async {
    await addSliced();
    final bytes = await exportBytes(source.db);
    final json = decodeBackup(bytes);
    expect((json['schemaVersion'], json['formatVersion']), (15, 1));
    expect(BackupValidator.currentSchemaVersion, source.db.schemaVersion);
    expect([for (final i in rows(json, 'expense_items')) ?i['slices_per_unit']], [8]);
    expect([for (final a in rows(json, 'expense_item_assignees')) ?a['slices']], unorderedEquals([10, 6]));
    expect(await contractDump(await restore(bytes)), await contractDump(source));
  });

  test('a schema 14 file (no slice keys) imports unchanged', () async {
    final json = decodeBackup(await exportBytes(source.db))..['schemaVersion'] = 14;
    for (final i in rows(json, 'expense_items')) {
      i.remove('slices_per_unit');
    }
    for (final a in rows(json, 'expense_item_assignees')) {
      a.remove('slices');
    }
    expect(await contractDump(await restore(encodeBackup(json))), await contractDump(source));
  });

  void setAll(List<Map<String, dynamic>> assignees, int? slices) {
    for (final a in assignees) {
      a['slices'] = slices;
    }
  }

  final broken = <String, void Function(Map<String, dynamic> item, List<Map<String, dynamic>> assignees)>{
    'a size without counts': (i, a) => setAll(a, null),
    'counts without a size': (i, a) => i['slices_per_unit'] = null,
    'a sum one below': (i, a) => a.first['slices'] = (a.first['slices'] as int) - 1,
    'a sum one above': (i, a) => a.first['slices'] = (a.first['slices'] as int) + 1,
    'an assignee without a count': (i, a) {
      a.first['slices'] = 16;
      a.last['slices'] = null;
    },
    'a zero count': (i, a) {
      a.first['slices'] = 16;
      a.last['slices'] = 0;
    },
    'size 1': (i, a) {
      i['slices_per_unit'] = 1;
      setAll(a, 1);
    },
    'size 17': (i, a) {
      i['slices_per_unit'] = 17;
      setAll(a, 17);
    },
    'half a slice': (i, a) => a.first['slices'] = 9.5,
  };
  for (final c in broken.entries) {
    test('${c.key} is refused as invalid and nothing is written', () async {
      await addSliced();
      final json = decodeBackup(await exportBytes(source.db));
      final item = rows(json, 'expense_items').singleWhere((i) => i['slices_per_unit'] != null);
      c.value(item, rows(json, 'expense_item_assignees').where((a) => a['item_id'] == item['id']).toList());
      final target = LocalDatabase.inMemory();
      addTearDown(target.close);
      final before = await fingerprint(target);
      await expectLater(BackupService(target).prepareRestore(encodeBackup(json)),
          throwsA(isA<BackupException>().having((e) => e.code, 'code', BackupError.invalid)));
      expect(await fingerprint(target), before);
    });
  }
}
