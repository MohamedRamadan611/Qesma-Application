import 'package:drift/drift.dart';

import '../local_database.dart';

part 'meta_dao.g.dart';

/// The `local_meta` row (id 1), written when the database is created.
@DriftAccessor(include: {'../schema.drift'})
class MetaDao extends DatabaseAccessor<LocalDatabase> with _$MetaDaoMixin {
  MetaDao(super.db);

  Future<LocalMetaRow> get() => (select(localMeta)..where((m) => m.id.equals(1))).getSingle();

  /// Records a successful export and clears the reminder snooze (the banner starts counting again).
  Future<void> recordExport({required int exportedAt, required int formatVersion}) =>
      (update(localMeta)..where((m) => m.id.equals(1))).write(
        LocalMetaCompanion(
          lastExportAt: Value(exportedAt),
          lastExportFormatVersion: Value(formatVersion),
          backupReminderSnoozedUntil: const Value(null),
        ),
      );

  /// Hides the backup reminder until [untilMillis] (UTC epoch ms).
  Future<void> snoozeBackupReminder(int untilMillis) => (update(localMeta)..where((m) => m.id.equals(1)))
      .write(LocalMetaCompanion(backupReminderSnoozedUntil: Value(untilMillis)));

  /// SA12: writes the receipt-scan consent and limit state (device state, never exported).
  Future<void> writeOcr({
    required int? consentAt,
    required String? scanDay,
    required int scanCount,
    required int permissionErrors,
    required int? hiddenUntil,
  }) =>
      (update(localMeta)..where((m) => m.id.equals(1))).write(
        LocalMetaCompanion(
          ocrConsentAt: Value(consentAt),
          ocrScanDay: Value(scanDay),
          ocrScanCount: Value(scanCount),
          ocrPermissionErrors: Value(permissionErrors),
          ocrHiddenUntil: Value(hiddenUntil),
        ),
      );

  /// A184: how many days an archived group is kept before it is deleted (7, 15 or 30; the CHECK enforces it).
  Future<void> setArchiveRetentionDays(int days) =>
      (update(localMeta)..where((m) => m.id.equals(1))).write(LocalMetaCompanion(archiveRetentionDays: Value(days)));

  /// A205: the global switch and "the permission card was answered".
  Future<void> setReminders({bool? enabled, bool? permissionAsked}) => (update(localMeta)..where((m) => m.id.equals(1))).write(
        LocalMetaCompanion(
          remindersEnabled: enabled == null ? const Value.absent() : Value(enabled ? 1 : 0),
          reminderPermissionAsked: permissionAsked == null ? const Value.absent() : Value(permissionAsked ? 1 : 0),
        ),
      );

  /// Remembers the last-used reminder tone (A148).
  Future<void> setLastReminderTone(String tone) => (update(localMeta)..where((m) => m.id.equals(1)))
      .write(LocalMetaCompanion(lastReminderTone: Value(tone)));
}
