import 'package:flutter_test/flutter_test.dart';
import 'package:qesma/local/service/reminder_planner.dart';

/// STANDALONE_SPEC 22.3, 22.4 and 22.9 (A203, A204). Days are calendar days (UTC midnight values).
void main() {
  DateTime day(int d) => DateTime.utc(2026, 11, d);
  final morning = DateTime(2026, 11, 1, 9);

  List<int> days(List<PlannedReminder> plan) => [for (final r in plan) r.at.day];

  test('anchor + 2, 4, 6, 8, 10 at 20:00 device time, then silence', () {
    final plan = planReminders({'a': day(1)}, now: morning);
    expect(days(plan), [3, 5, 7, 9, 11]);
    expect(plan.every((r) => r.at == DateTime(2026, 11, r.at.day, 20) && !r.at.isUtc), isTrue);
    expect(plan.every((r) => r.groupIds.single == 'a'), isTrue);
  });

  test('past days are skipped; today stays after 20:00 (a late alarm must not be cancelled)', () {
    expect(days(planReminders({'a': day(1)}, now: DateTime(2026, 11, 5, 19, 59))), [5, 7, 9, 11]);
    expect(days(planReminders({'a': day(1)}, now: DateTime(2026, 11, 5, 23))), [5, 7, 9, 11]);
    expect(planReminders({'a': day(1)}, now: DateTime(2026, 11, 12)), isEmpty);
  });

  test('an anchor in the future (trip end) starts counting from it', () {
    expect(days(planReminders({'a': day(20)}, now: morning)), [22, 24, 26, 28, 30]);
  });

  test('two groups one day apart share one notification and keep the 2-day gap', () {
    final plan = planReminders({'a': day(1), 'b': day(2)}, now: morning);
    expect(days(plan), [3, 5, 7, 9, 11]);
    expect(plan[0].groupIds, ['a']); // b's window starts on the 4th
    expect(plan[1].groupIds, ['a', 'b']);
    expect(plan[4].groupIds, ['a', 'b']);
  });

  test('past dates take part in the 2-day walk', () {
    // a: 3, 5, 7, 9, 11; b: 4, 6, 8, 10, 12. Kept: 3, 5, 7, 9, 11 even when today is the 4th.
    expect(days(planReminders({'a': day(1), 'b': day(2)}, now: DateTime(2026, 11, 4))), [5, 7, 9, 11]);
  });

  test('calendar days across the Egyptian clock change stay at 20:00', () {
    final plan = planReminders({'a': DateTime.utc(2026, 10, 27)}, now: DateTime(2026, 10, 27));
    expect([for (final r in plan) (r.at.month, r.at.day, r.at.hour)], [(10, 29, 20), (10, 31, 20), (11, 2, 20), (11, 4, 20), (11, 6, 20)]);
  });

  test('no group, no reminder', () => expect(planReminders(const {}, now: morning), isEmpty));
}
