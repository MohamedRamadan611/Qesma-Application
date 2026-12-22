import '../db/local_database.dart';
import 'group_service.dart';
import 'ledger.dart';
import 'local_context.dart';
import 'reminder_planner.dart';

/// What one notification may say: when, and either the single group or just how many. Never amounts or people (A204).
final class SettleReminder {
  const SettleReminder({required this.at, required this.count, this.groupId, this.groupName, this.groupType});

  /// Device local time.
  final DateTime at;
  final int count;

  /// Set only when [count] is 1.
  final String? groupId;
  final String? groupName;
  final String? groupType;
}

/// STANDALONE_SPEC 22 (A203-A205): the "not settled" reminders and their settings, for the app itself (not part of the
/// HTTP contract). Nothing about delivery is stored.
final class ReminderService {
  ReminderService(this._ctx)
      : _groups = GroupService(_ctx),
        _ledger = Ledger(_ctx.db);

  final LocalContext _ctx;
  final GroupService _groups;
  final Ledger _ledger;

  LocalDatabase get _db => _ctx.db;

  Future<bool> enabled() async => (await _db.metaDao.get()).remindersEnabled == 1;
  Future<void> setEnabled(bool value) => _db.metaDao.setReminders(enabled: value);
  Future<bool> permissionAsked() async => (await _db.metaDao.get()).reminderPermissionAsked == 1;
  Future<void> setPermissionAsked() => _db.metaDao.setReminders(permissionAsked: true);

  Future<bool> muted(String groupId) async => (await _db.groupsDao.findById(groupId))?.remindersMuted == 1;
  Future<void> setMuted(String groupId, bool value) => _db.groupsDao.setRemindersMuted(groupId, value);

  /// A205: whether the permission card belongs on this group's screen (the OS permission is the caller's question).
  Future<bool> shouldAsk(String groupId) async =>
      await enabled() && !await permissionAsked() && !await muted(groupId) && !await _groups.isSettled(groupId);

  /// Every notification still to come, at the device time [now].
  Future<List<SettleReminder>> plan(DateTime now) async {
    final me = await _db.profileDao.find();
    if (me == null || !await enabled()) return const [];
    // One read transaction, so a group deleted meanwhile cannot vanish between the list and its balances.
    return _db.transaction(() async {
      final anchors = <String, DateTime>{};
      final open = <String, GroupRow>{};
      final count = await _db.groupsDao.countByOwner(me.id); // archived groups are in neither
      for (final g in await _db.groupsDao.listByOwner(me.id, limit: count, offset: 0)) {
        if (g.remindersMuted == 1 || await _groups.isSettled(g.id)) continue;
        final changed = await _ledger.lastChangeAt(g.id);
        if (changed == null) continue;
        var anchor = _day(DateTime.fromMillisecondsSinceEpoch(changed));
        final end = g.tripEndDate;
        if (end != null) {
          final tripEnd = DateTime.parse('${end}T00:00:00Z');
          if (tripEnd.isAfter(anchor)) anchor = tripEnd;
        }
        anchors[g.id] = anchor;
        open[g.id] = g;
      }
      return [
        for (final r in planReminders(anchors, now: now))
          if (r.groupIds case [final id])
            SettleReminder(at: r.at, count: 1, groupId: id, groupName: open[id]!.name, groupType: open[id]!.type)
          else
            SettleReminder(at: r.at, count: r.groupIds.length),
      ];
    });
  }

  /// The calendar day of a device-local time, as the planner counts days.
  static DateTime _day(DateTime local) => DateTime.utc(local.year, local.month, local.day);
}
