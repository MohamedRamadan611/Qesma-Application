import '../../../core/l10n/generated/app_localizations.dart';
import '../../../local/service/reminder_service.dart';
import '../../expenses/presentation/expense_ui.dart';
import '../../groups/data/group_type.dart';
import 'reminder_scheduler.dart';

/// A204: the group's own name (one group) or how many (several). Never amounts or people's names.
ReminderNotice reminderNotice(AppLocalizations l10n, SettleReminder r) {
  final name = r.groupName;
  final title = name == null
      ? countPhrase(r.count, one: l10n.settleReminderTwo, two: l10n.settleReminderTwo, few: l10n.settleReminderFew, many: l10n.settleReminderMany)
      : switch (GroupType.fromWire(r.groupType!)) {
          GroupType.trip => l10n.settleReminderTrip(name),
          GroupType.outing => l10n.settleReminderOuting(name),
          GroupType.housing => l10n.settleReminderHousing(name),
          GroupType.other => l10n.settleReminderOther(name),
        };
  return ReminderNotice(at: r.at, title: title, body: l10n.settleReminderBody, payload: r.groupId ?? '');
}
