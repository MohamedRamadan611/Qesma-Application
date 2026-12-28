import 'package:flutter/material.dart';
import 'package:qesma_api/qesma_api.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/palette.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/widgets.dart';

/// Groups of this many members or fewer keep inline chips on an item card; bigger groups get the summary chip.
const int kInlineChipMembers = 5;

/// Up to three avatars, then "+N", or "everyone", or "Choose people" while nobody is chosen. Tapping it opens the
/// member picker. [people] are the assignees who are current members, in member order.
class AssigneeSummaryChip extends StatelessWidget {
  const AssigneeSummaryChip({super.key, required this.people, required this.totalMembers, required this.onTap, this.hasError = false, this.expand = false, this.slices});

  final List<MemberDto> people;
  final int totalMembers;
  final VoidCallback onTap;
  final bool hasError;

  /// Fills the width and writes the names (the open item card); the default is the small avatar chip.
  final bool expand;

  /// An item split by slices: "By slices · 8 of 8" over who has how many, with a pizza icon instead of the avatars.
  final ({String title, String names})? slices;

  static const int _avatars = 3;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final everyone = people.isNotEmpty && people.length == totalMembers;
    final extra = people.length - _avatars;
    final names = people.map((p) => p.displayName).join(l10n.expenseListSeparator);
    final label = people.isEmpty
        ? l10n.expenseItzSummaryNone
        : (everyone ? l10n.expenseItzSummaryAll : (expand ? names : (extra > 0 ? l10n.expenseItzSummaryMore('$extra') : null)));
    final sliced = slices;
    final corner = BorderRadius.circular(sliced == null ? QesmaRadii.pill : QesmaRadii.control);
    final spoken = sliced != null ? l10n.expenseItzSummarySpoken(stripIsolates('${sliced.title}, ${sliced.names}')) : people.isEmpty ? l10n.expenseItzSummaryNone : l10n.expenseItzSummarySpoken(people.map((p) => p.displayName).join(l10n.expenseListSeparator));
    final border = hasError ? context.colors.error : context.colors.buttonBorder;
    return Semantics(
      button: true,
      label: spoken,
      onTap: onTap,
      child: ExcludeSemantics(
        child: InkWell(
          borderRadius: corner,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: kMinTouch),
            child: Center(
              widthFactor: expand ? null : 1,
              child: Container(
                padding: const EdgeInsetsDirectional.fromSTEB(10, 6, 12, 6),
                decoration: BoxDecoration(
                  color: context.colors.card,
                  borderRadius: corner,
                  border: Border.all(color: border, width: hasError ? 1.5 : 1),
                ),
                child: Row(
                  mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
                  children: [
                    if (sliced != null)
                      Icon(Icons.local_pizza_outlined, size: 28, color: context.colors.primary)
                    else if (people.isEmpty)
                      Icon(Icons.group_add_outlined, size: 20, color: hasError ? context.colors.error : context.colors.primary)
                    else
                      SizedBox(
                        width: 28.0 + 18.0 * (people.length.clamp(1, _avatars) - 1),
                        height: 28,
                        child: Stack(
                          children: [
                            for (var i = 0; i < people.length.clamp(0, _avatars); i++)
                              PositionedDirectional(
                                start: 18.0 * i,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(color: context.colors.card, width: 2),
                                  ),
                                  child: MemberAvatar(memberId: people[i].id, name: people[i].displayName, avatarKey: people[i].avatarKey, size: 28),
                                ),
                              ),
                          ],
                        ),
                      ),
                    if (sliced != null) ...[
                      const SizedBox(width: QesmaSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(sliced.title, style: theme.textTheme.labelLarge),
                            Text(sliced.names, style: theme.textTheme.bodySmall?.copyWith(color: context.colors.textSecondary)),
                          ],
                        ),
                      ),
                    ] else if (label != null) ...[
                      const SizedBox(width: QesmaSpacing.sm),
                      Flexible(
                        child: Text(label, style: theme.textTheme.labelLarge, maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                    ],
                    if (expand && sliced == null) const Spacer() else const SizedBox(width: QesmaSpacing.xs),
                    const Icon(Icons.arrow_drop_down, size: 22),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
