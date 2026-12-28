import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/widgets.dart';
import '../../../local/insights/reminder_providers.dart';
import '../../groups/application/group_detail_controller.dart';
import '../application/reminder_scheduler.dart';

/// The global switch in the profile hub (A205). Turning it on also asks the phone for the permission if it is missing.
class ReminderSettingRow extends ConsumerWidget {
  const ReminderSettingRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final on = ref.watch(remindersEnabledProvider).value;
    final allowed = ref.watch(remindersAllowedProvider).value ?? true;
    return SwitchListTile(
      secondary: const Icon(Icons.alarm),
      title: Text(l10n.settleRemindersTitle),
      subtitle: Text((on ?? false) && !allowed ? l10n.settleRemindersBlocked : l10n.settleRemindersHint),
      // Off while the phone would show nothing, so one tap asks for the permission.
      value: (on ?? true) && allowed,
      onChanged: on == null
          ? null
          : (value) async {
              final service = ref.read(reminderServiceProvider);
              final scheduler = ref.read(reminderSchedulerProvider);
              await service.setEnabled(value);
              if (value && scheduler != null && !await scheduler.allowed()) {
                await scheduler.request();
                await service.setPermissionAsked();
              }
              if (!context.mounted) return;
              ref.invalidate(remindersEnabledProvider);
              ref.invalidate(remindersAllowedProvider);
            },
    );
  }
}

/// The per-group mute on Edit group (A205), saved at once: it is not part of the group the Save button sends.
class GroupReminderSwitch extends ConsumerWidget {
  const GroupReminderSwitch({super.key, required this.gid});

  final String gid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final muted = ref.watch(groupRemindersMutedProvider(gid)).value;
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(l10n.settleRemindersGroupTitle),
      value: !(muted ?? false),
      onChanged: muted == null
          ? null
          : (value) async {
              await ref.read(reminderServiceProvider).setMuted(gid, !value);
              if (context.mounted) ref.invalidate(groupRemindersMutedProvider(gid));
            },
    );
  }
}

/// Whether the permission card belongs on this group (A205): unsettled, wanted, never answered, not yet granted.
final reminderAskProvider = FutureProvider.autoDispose.family<bool, String>((ref, gid) async {
  final scheduler = ref.watch(reminderSchedulerProvider);
  // Looked at again whenever the group is read again (a new expense or payment).
  final loaded = ref.watch(groupDetailControllerProvider(gid).select((s) => s.group)) != null;
  if (scheduler == null || !loaded) return false;
  return await ref.watch(reminderServiceProvider).shouldAsk(gid) && !await scheduler.allowed();
});

/// The in-app card that comes before the OS permission dialog (A205). Either answer hides it for good.
class ReminderPermissionCard extends ConsumerWidget {
  const ReminderPermissionCard({super.key, required this.gid});

  final String gid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!(ref.watch(reminderAskProvider(gid)).value ?? false)) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);

    Future<void> answer({required bool allow}) async {
      final service = ref.read(reminderServiceProvider);
      final scheduler = ref.read(reminderSchedulerProvider);
      await service.setPermissionAsked();
      if (allow) await scheduler?.request();
      if (!context.mounted) return;
      ref.invalidate(reminderAskProvider(gid));
      ref.invalidate(remindersAllowedProvider);
    }

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(QesmaSpacing.margin, 0, QesmaSpacing.margin, QesmaSpacing.sm),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.settleRemindersAsk, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: QesmaSpacing.sm),
            AppButton(label: l10n.settleRemindersAllow, icon: Icons.alarm, onPressed: () => answer(allow: true)),
            const SizedBox(height: QesmaSpacing.xs),
            AppButton(label: l10n.settleRemindersLater, variant: AppButtonVariant.secondary, onPressed: () => answer(allow: false)),
          ],
        ),
      ),
    );
  }
}
