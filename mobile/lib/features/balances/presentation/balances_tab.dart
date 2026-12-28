import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qesma_api/qesma_api.dart';

import '../../../core/errors/api_failure.dart';
import '../../../core/errors/error_copy.dart';
import '../../../core/features_for_mode.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/qesma_text.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/widgets.dart';
import '../../expenses/presentation/status_banner.dart';
import '../../expenses/presentation/expense_blocks.dart';
import '../../expenses/presentation/expense_ui.dart';
import '../../groups/presentation/group_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../groups/application/group_permissions.dart';
import '../../../core/format/clock.dart';
import '../application/balances_controller.dart';
import '../application/incoming_settlements.dart';
import '../application/remind_controller.dart';
import '../application/remind_rules.dart';
import '../application/settlement_rules.dart';
import 'reminder_sheet.dart';
import 'receiver_card.dart';
import '../application/record_payment_state.dart';
import '../application/settlements_controller.dart';
import 'member_net_row.dart';
import 'record_payment_sheet.dart';
import 'settlement_history.dart';
import 'transfer_card.dart';
import 'transfers_share_card.dart';
import '../../../core/theme/palette.dart';

/// The Balances tab of the group home (P9-01): the group's total, how many transfers settle it up,
/// the server's suggested transfers, each member's net balance and the payment history.
///
/// Everything shown is what the server said. "N transfers needed" is the number of suggested
/// transfers and "all settled" is "there are none"; nothing is added up, divided or compared here.
class BalancesTab extends ConsumerStatefulWidget {
  const BalancesTab({super.key, required this.group});

  final GroupDto group;

  @override
  ConsumerState<BalancesTab> createState() => _BalancesTabState();
}

class _BalancesTabState extends ConsumerState<BalancesTab> {
  String get _gid => widget.group.id;

  Future<void> _refresh() async {
    final failure = await ref.read(balancesControllerProvider(_gid).notifier).refresh();
    await ref.read(settlementsControllerProvider(_gid).notifier).refresh();
    ref.invalidate(incomingPaymentsProvider(_gid));
    if (failure != null && mounted) showAppSnackBar(context, AppLocalizations.of(context).balancesRefreshFailed);
  }

  Future<void> _record(PaymentSeed seed) async {
    final created = await showRecordPaymentSheet(context, gid: _gid, seed: seed);
    if (created == null || !mounted) return;
    final l10n = AppLocalizations.of(context);
    final nameOf = memberNameResolver(widget.group, l10n);
    // The wording follows the status the server gave the payment, never a guess.
    final text = created.statusKind == SettlementStatus.pending ? l10n.paymentSentPending(fsIsolate(nameOf(created.toMemberId))) : l10n.paymentRecorded;
    showAppSnackBar(context, text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(balancesControllerProvider(_gid));
    final controller = ref.read(balancesControllerProvider(_gid).notifier);

    switch (state.status) {
      case BalancesStatus.loading:
        return const SkeletonList();
      case BalancesStatus.failed:
        final failure = state.failure!;
        return failure is ApiNoConnection || failure is ApiTimeout
            ? NoInternetState(onRetry: controller.load)
            : ErrorState(onRetry: controller.load, message: errorCopyFor(l10n, failure).message, requestId: failure.problem?.requestId);
      case BalancesStatus.ready:
        return _ready(state.balances!);
    }
  }

  /// Local mode (SA9): the WhatsApp reminder is offered only to the receiver ("you" are owed); no server rules apply.
  RemindState _toneRemindState(bool youAreReceiver) =>
      RemindState(youAreReceiver ? RemindKind.enabled : RemindKind.hidden);

  Future<void> _remind(String fromId, String toId) async {
    final l10n = AppLocalizations.of(context);
    final result = await ref.read(remindControllerProvider(_gid).notifier).remind(fromId, toId);
    if (!mounted) return;
    final text = switch (result.outcome) {
      RemindOutcome.sent => l10n.remindSent,
      RemindOutcome.rateLimited => l10n.remindSentToday,
      RemindOutcome.gone => l10n.remindGone,
      RemindOutcome.forbidden => l10n.errorForbidden,
      RemindOutcome.failed => result.failure == null
          ? null
          : (result.failure!.retryable || result.failure is ApiNoConnection || result.failure is ApiTimeout
              ? l10n.remindRetry
              : errorCopyFor(l10n, result.failure!).message),
    };
    if (text == null) return;
    final canRetry = result.outcome == RemindOutcome.failed;
    showAppSnackBar(context, text, actionLabel: canRetry ? l10n.commonRetry : null, onAction: canRetry ? () => _remind(fromId, toId) : null);
  }

  Widget _ready(BalanceView balances) {
    final l10n = AppLocalizations.of(context);
    final group = widget.group;
    final nameOf = memberNameResolver(group, l10n);
    final settlements = ref.watch(settlementsControllerProvider(_gid));
    final members = {for (final m in group.members) m.id: m};
    final transfers = balances.transfers.toList();
    final permissions = ref.watch(groupPermissionsProvider(_gid));
    final canRecordForOthers = permissions.canManageMembers;
    final remindState = ref.watch(remindControllerProvider(_gid));
    final features = ref.watch(modeFeaturesProvider);
    final now = ref.watch(clockProvider)();

    return RefreshIndicator(
      onRefresh: _refresh,
      child: Semantics(
        customSemanticsActions: {CustomSemanticsAction(label: l10n.balancesRefresh): _refresh},
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsetsDirectional.fromSTEB(QesmaSpacing.margin, QesmaSpacing.sm, QesmaSpacing.margin, QesmaSpacing.xl),
          children: [
            _StatusCard(totalSpentMinor: group.totalSpentMinor, transferCount: transfers.length),
            const SizedBox(height: QesmaSpacing.md),
            // SA10: refunds of the pool and top-ups of the treasurer are ordinary suggested transfers (A136).
            if (ref.watch(modeFeaturesProvider).pool && group.treasurerMemberId != null) ...[
              StatusBanner(icon: Icons.savings_outlined, text: l10n.balancesPoolNote, tone: BannerTone.neutral),
              const SizedBox(height: QesmaSpacing.md),
            ],
            IncomingPaymentsSection(group: group),
            if (transfers.isEmpty)
              _AllSettled(
                onViewRecap: ref.watch(modeFeaturesProvider).recap
                    ? () => context.push(Routes.recap(group.id))
                    : null,
              )
            else
              SectionCard(
                title: l10n.balancesSuggestedTitle,
                icon: Icons.swap_horiz,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < transfers.length; i++) ...[
                      if (i > 0) const SizedBox(height: QesmaSpacing.sm + 4),
                      _transferCard(
                        transfers[i],
                        nameOf,
                        memberAvatarResolver(group),
                        group.yourMemberId,
                        canRecordForOthers,
                        remind: features.reminderTones
                            ? _toneRemindState(transfers[i].toMemberId == group.yourMemberId)
                            : (!features.serverRemind
                                ? const RemindState(RemindKind.hidden)
                                : remindStateFor(
                          isCreditor: transfers[i].toMemberId == group.yourMemberId,
                          isDebtor: transfers[i].fromMemberId == group.yourMemberId,
                          canRemindAny: permissions.canRemindAny,
                          debtorHasAccount: members[transfers[i].fromMemberId]?.hasAccount ?? false,
                          debtorStatus: members[transfers[i].fromMemberId]?.status ?? 'UNKNOWN',
                          canRemindAt: transfers[i].canRemindAt,
                          lockedUntil: remindState.lockedUntil[remindPairKey(transfers[i].fromMemberId, transfers[i].toMemberId)],
                          now: now,
                        )),
                        remindBusy: remindState.busy,
                        onRemind: features.reminderTones
                            ? () => ReminderSheet.show(
                                  context,
                                  debtorName: nameOf(transfers[i].fromMemberId),
                                  amountMinor: transfers[i].amountMinor,
                                  groupName: group.name,
                                )
                            : null,
                      ),
                    ],
                    const SizedBox(height: QesmaSpacing.md),
                    AppButton(
                      label: l10n.recapShareImage,
                      icon: Icons.photo_outlined,
                      variant: AppButtonVariant.secondary,
                      onPressed: () => showShareImageDialog(
                        context,
                        card: TransfersShareCard(groupName: group.name, transfers: transfers, nameOf: nameOf),
                      ),
                    ),
                  ],
                ),
              ),
            if (group.members.length >= 2) ...[
              const SizedBox(height: QesmaSpacing.md),
              AppButton(label: l10n.balancesRecordAnother, icon: Icons.add, variant: AppButtonVariant.secondary, onPressed: () => _record(const PaymentSeed())),
            ],
            const SizedBox(height: QesmaSpacing.md),
            SectionCard(
              title: l10n.balancesNetsTitle,
              icon: Icons.balance,
              count: memberCountText(l10n, balances.nets.length),
              child: Column(
                children: [
                  for (final net in balances.nets)
                    MemberNetRow(
                      memberId: net.memberId,
                      name: nameOf(net.memberId),
                      avatarKey: members[net.memberId]?.avatarKey,
                      netMinor: net.netMinor,
                      isYou: members[net.memberId]?.isYou ?? false,
                    ),
                ],
              ),
            ),
            const SizedBox(height: QesmaSpacing.md),
            SettlementHistory(
              state: settlements,
              nameOf: nameOf,
              onOpen: (payment) => context.push(Routes.settlement(_gid, payment.id)),
              onLoadMore: () => ref.read(settlementsControllerProvider(_gid).notifier).loadMore(retry: true),
              onRetry: ref.read(settlementsControllerProvider(_gid).notifier).load,
            ),
          ],
        ),
      ),
    );
  }
}

/// A suggested transfer with the controls this person's role allows: the payer pays, the receiver can record cash received,
/// an Owner/Admin can record on behalf, anyone else only reads it.
extension on _BalancesTabState {
  Widget _transferCard(
    TransferView t,
    String Function(String) nameOf,
    String? Function(String) avatarOf,
    String you,
    bool canRecordForOthers, {
    required RemindState remind,
    required bool remindBusy,
    VoidCallback? onRemind,
  }) {
    final role = t.fromMemberId == you ? TransferRole.payer : (t.toMemberId == you ? TransferRole.receiver : TransferRole.other);
    final seed = PaymentSeed(fromId: t.fromMemberId, toId: t.toMemberId, amountMinor: t.amountMinor);
    return TransferCard(
      transfer: t,
      nameOf: nameOf,
      avatarOf: avatarOf,
      role: role,
      onRecord: role == TransferRole.other && !canRecordForOthers ? null : () => _record(seed),
      remind: remind,
      remindBusy: remindBusy,
      onRemind: onRemind ?? () => _remind(t.fromMemberId, t.toMemberId),
    );
  }
}

/// Total spent and the "N transfers needed" line. The count is the number of suggested transfers.
class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.totalSpentMinor, required this.transferCount});

  final int totalSpentMinor;
  final int transferCount;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final status = transferCount == 0
        ? l10n.balancesAllSettledTitle
        : countPhrase(transferCount, one: l10n.balancesNeedOne, two: l10n.balancesNeedTwo, few: l10n.balancesNeed, many: l10n.balancesNeedMany);
    return MergeSemantics(
      child: Semantics(
        liveRegion: true,
        child: DecoratedBox(
          decoration: BoxDecoration(color: context.colors.primary, borderRadius: BorderRadius.circular(QesmaRadii.hero), boxShadow: QesmaShadows.card),
          child: Padding(
            padding: const EdgeInsets.all(QesmaSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.balancesTotalSpent, style: theme.textTheme.bodyMedium?.copyWith(color: context.colors.onPrimary)),
                const SizedBox(height: QesmaSpacing.xs),
                Text(moneyDisplay(l10n, totalSpentMinor), style: QesmaText.amountLarge().copyWith(color: context.colors.onPrimary)),
                const SizedBox(height: QesmaSpacing.sm + 4),
                Row(
                  children: [
                    ExcludeSemantics(child: Icon(Icons.swap_horiz, color: context.colors.onPrimary, size: 20)),
                    const SizedBox(width: QesmaSpacing.sm),
                    Expanded(child: Text(status, style: theme.textTheme.titleSmall?.copyWith(color: context.colors.onPrimary))),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AllSettled extends StatelessWidget {
  const _AllSettled({this.onViewRecap});

  final VoidCallback? onViewRecap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return MergeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(color: context.colors.successContainer, borderRadius: BorderRadius.circular(QesmaRadii.card)),
        child: Padding(
          padding: const EdgeInsets.all(QesmaSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  ExcludeSemantics(child: Icon(Icons.check_circle, color: context.colors.success)),
                  const SizedBox(width: QesmaSpacing.sm + 4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l10n.balancesAllSettledTitle, style: theme.textTheme.titleSmall?.copyWith(color: context.colors.success)),
                        Text(l10n.balancesAllSettledBody, style: theme.textTheme.bodyMedium?.copyWith(color: context.colors.success)),
                      ],
                    ),
                  ),
                ],
              ),
              if (onViewRecap != null) ...[
                const SizedBox(height: QesmaSpacing.sm + 4),
                AppButton(
                  label: l10n.recapViewButton,
                  icon: Icons.photo,
                  variant: AppButtonVariant.secondary,
                  onPressed: onViewRecap,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
