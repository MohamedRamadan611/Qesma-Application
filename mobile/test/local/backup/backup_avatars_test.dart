import 'package:flutter_test/flutter_test.dart';
import 'package:qesma/local/backup/backup_format.dart';
import 'package:qesma/local/backup/backup_service.dart';
import 'package:qesma/local/db/local_database.dart';

import '../backend/support/local_http.dart';
import 'support/backup_support.dart';

/// Schema 13 (SA21): avatar keys survive export -> import; older files import unchanged; a bad key is refused.
void main() {
  late LocalHttp source;

  setUp(() async {
    source = await LocalHttp.open(profileName: 'Mona');
    final gid = (await source.group())['id'] as String;
    expect((await source.patch('/me', {'displayName': 'Mona', 'avatarKey': 'person_05'})).statusCode, 200);
    expect((await source.post('/groups/$gid/members', {'displayName': 'Ali', 'avatarKey': 'person_07'})).statusCode, 201);
  });
  tearDown(() => source.close());

  Future<LocalDatabase> restore(Map<String, dynamic> json) async {
    final target = LocalDatabase.inMemory();
    addTearDown(target.close);
    final service = BackupService(target);
    await service.restore(await service.prepareRestore(encodeBackup(json)));
    return target;
  }

  /// The profile key, then the member keys (sorted).
  Future<List<String?>> keys(LocalDatabase db) async => [
        (await db.profileDao.find())!.avatarKey,
        ...[for (final m in await db.select(db.members).get()) m.avatarKey]..sort((a, b) => '$a'.compareTo('$b')),
      ];

  test('round trip keeps the profile and member keys', () async {
    final restored = await restore(decodeBackup(await exportBytes(source.db)));
    expect(await keys(restored), ['person_05', null, 'person_07']);
  });

  test('a v12 file (no avatar_key) imports with no avatars', () async {
    final json = decodeBackup(await exportBytes(source.db))..['schemaVersion'] = 12;
    (json['profile'] as Map).remove('avatar_key');
    for (final row in (json['members'] as List).cast<Map<String, dynamic>>()) {
      row.remove('avatar_key');
    }
    expect(await keys(await restore(json)), [null, null, null]);
  });

  test('a badly formed key is refused before anything is written', () async {
    for (final bad in <Object>['', 'Person_01', 'a' * 33, 7]) {
      for (final spot in ['profile', 'members']) {
        final json = decodeBackup(await exportBytes(source.db));
        final row = spot == 'profile' ? json['profile'] as Map : (json['members'] as List).first as Map;
        row['avatar_key'] = bad;
        await expectLater(restore(json),
            throwsA(isA<BackupException>().having((e) => e.code, 'code', BackupError.invalid)),
            reason: '$spot $bad');
      }
    }
  });
}
