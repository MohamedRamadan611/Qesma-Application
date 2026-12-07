import 'package:flutter_test/flutter_test.dart';
import 'package:qesma/local/backup/backup_format.dart';
import 'package:qesma/local/backup/backup_service.dart';
import 'package:qesma/local/db/local_database.dart';

import '../backend/support/local_http.dart';
import 'support/backup_support.dart';

/// Schema 14 (SA23, A205): the per-group mute is in the backup; the device settings are not.
void main() {
  late LocalHttp source;
  late String gid;

  setUp(() async {
    source = await LocalHttp.open();
    gid = (await source.group())['id'] as String;
    await source.db.groupsDao.setRemindersMuted(gid, true);
    await source.db.metaDao.setReminders(enabled: false, permissionAsked: true);
  });
  tearDown(() => source.close());

  Future<LocalDatabase> restore(Map<String, dynamic> json) async {
    final target = LocalDatabase.inMemory();
    addTearDown(target.close);
    final service = BackupService(target);
    await service.restore(await service.prepareRestore(encodeBackup(json)));
    return target;
  }

  test('round trip keeps the mute and leaves the device settings alone', () async {
    final restored = await restore(decodeBackup(await exportBytes(source.db)));
    expect((await restored.groupsDao.findById(gid))!.remindersMuted, 1);
    final meta = await restored.metaDao.get();
    expect((meta.remindersEnabled, meta.reminderPermissionAsked), (1, 0));
  });

  test('a v13 file (no reminders_muted) imports unmuted; a bad value is refused', () async {
    final json = decodeBackup(await exportBytes(source.db));
    final group = (json['groups'] as List).single as Map<String, dynamic>;
    group.remove('reminders_muted');
    json['schemaVersion'] = 13;
    expect((await (await restore(json)).groupsDao.findById(gid))!.remindersMuted, 0);

    group['reminders_muted'] = 2;
    json['schemaVersion'] = 14;
    await expectLater(restore(json), throwsA(isA<BackupException>()));
  });
}
