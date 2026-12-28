/// STANDALONE_SPEC 22 (A203, A204), pure: which "not settled" reminders to schedule.
library;

/// One notification: when (device local time) and the groups it speaks for, never empty.
final class PlannedReminder {
  const PlannedReminder(this.at, this.groupIds);

  final DateTime at;
  final List<String> groupIds;
}

const List<int> _offsets = [2, 4, 6, 8, 10];
const int reminderHour = 20;

/// [anchors] maps each qualifying group to its anchor day (a UTC-midnight calendar day, so adding days never meets a
/// clock change); [now] is device local time.
List<PlannedReminder> planReminders(Map<String, DateTime> anchors, {required DateTime now}) {
  final days = {
    for (final anchor in anchors.values)
      for (final o in _offsets) anchor.add(Duration(days: o)),
  }.toList()
    ..sort();
  final plan = <PlannedReminder>[];
  DateTime? kept;
  final today = DateTime.utc(now.year, now.month, now.day);
  for (final day in days) {
    // Past days take part in the walk, so the same days are kept whenever the plan is made again.
    if (kept != null && day.difference(kept).inDays < 2) continue;
    kept = day;
    // Today stays even after 20:00: its inexact alarm may still be waiting, and the scheduler must not cancel it.
    if (day.isBefore(today)) continue;
    plan.add(PlannedReminder(DateTime(day.year, day.month, day.day, reminderHour), [
      for (final e in anchors.entries)
        if (day.difference(e.value).inDays case final n when n >= _offsets.first && n <= _offsets.last) e.key,
    ]));
  }
  return plan;
}
