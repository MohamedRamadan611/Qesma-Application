import 'package:flutter/material.dart';
import 'package:qesma_api/qesma_api.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/palette.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/widgets.dart';
import '../application/expense_form_state.dart';
import 'itemized_items_card.dart' show QuantityStepper;
import 'member_picker_rows.dart';
import 'pizza_drawing.dart';
import 'status_banner.dart';

/// "By quantity": the typed line, how many of the units are given out (icon and words) and a stepper per person. Counts
/// only: the price is shown as typed. "+" stops at the quantity, so more can never be given.
class QuantityBody extends StatelessWidget {
  const QuantityBody({
    super.key,
    required this.quantity,
    required this.unitPriceMinor,
    required this.members,
    required this.units,
    required this.given,
    required this.query,
    required this.onQuery,
    required this.onStep,
    required this.onClear,
  });

  final int quantity;
  final int? unitPriceMinor;
  final List<MemberDto> members;
  final Map<String, int> units;
  final int given;
  final String query;
  final ValueChanged<String> onQuery;
  final void Function(String id, int delta) onStep;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final done = given == quantity;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                unitPriceMinor == null
                    ? '${l10n.expenseItzQuantityLabel} ${ltrIsolate('$quantity')}'
                    : l10n.expenseItzPickerQtyLine(ltrIsolate('$quantity'), moneyDisplay(l10n, unitPriceMinor!)),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: context.colors.textSecondary),
              ),
            ),
            TextButton(onPressed: units.isEmpty ? null : onClear, child: Text(l10n.expenseItzPickerClearAll)),
          ],
        ),
        const SizedBox(height: QesmaSpacing.sm),
        StatusBanner(
          icon: done ? Icons.check_circle_outline : Icons.warning_amber_rounded,
          text: done ? l10n.expenseItzSplitMatches : l10n.expenseItzPickerDistributed('$given', '$quantity'),
          tone: done ? BannerTone.success : BannerTone.warning,
        ),
        const SizedBox(height: QesmaSpacing.sm),
        MemberCountList(
          members: members,
          query: query,
          onQuery: onQuery,
          rowOf: (m) => MemberCountRow(
            member: m,
            count: units[m.id] ?? 0,
            spoken: l10n.expenseItzSplitPersonSpoken(m.displayName, '${units[m.id] ?? 0}'),
            lessTooltip: l10n.expenseItzQuantityMinus,
            moreTooltip: l10n.expenseItzQuantityPlus,
            canAdd: !done,
            onStep: (d) => onStep(m.id, d),
          ),
        ),
      ],
    );
  }
}

/// "By slices" (A212, A219): one pizza. Its size, a drawing of who has what, the count, and a stepper per person. "+"
/// stops when every slice is given.
class SlicesBody extends StatelessWidget {
  const SlicesBody({
    super.key,
    required this.size,
    required this.custom,
    required this.members,
    required this.slices,
    required this.given,
    required this.query,
    required this.onPreset,
    required this.onCustom,
    required this.onCustomSize,
    required this.onQuery,
    required this.onStep,
    required this.onClear,
  });

  final int size;

  /// The "other" size is open (its stepper shows).
  final bool custom;
  final List<MemberDto> members;
  final Map<String, int> slices;
  final int given;
  final String query;
  final ValueChanged<int> onPreset;
  final VoidCallback onCustom;
  final ValueChanged<int> onCustomSize;
  final ValueChanged<String> onQuery;
  final void Function(String id, int delta) onStep;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final stacked = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final left = size - given;
    final tints = sliceTints(members, context.colors.avatarTints.length);
    final status = given == 0 ? l10n.expenseItzSlicesNone : (left == 0 ? l10n.expenseItzSlicesAll : l10n.expenseItzSlicesLeft(l10n.expenseItzSlicesCount(left)));

    final tiles = [
      for (final (value, name) in [
        (8, l10n.expenseItzSliceSizeLarge),
        (6, l10n.expenseItzSliceSizeMedium),
        (4, l10n.expenseItzSliceSizeSmall),
      ])
        _SizeTile(title: name, detail: l10n.expenseItzSlicesCount(value), selected: !custom && size == value, onTap: () => onPreset(value)),
      _SizeTile(
        title: l10n.expenseItzSliceSizeOther,
        detail: custom ? l10n.expenseItzSlicesCount(size) : l10n.expenseItzSliceSizeChoose,
        selected: custom,
        onTap: onCustom,
      ),
    ];
    Widget tileRow(List<Widget> row) => IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, tile) in row.indexed) ...[if (i > 0) const SizedBox(width: QesmaSpacing.sm), Expanded(child: tile)],
        ],
      ),
    );

    final count = Column(
      crossAxisAlignment: stacked ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // The status below says the same in words, so a screen reader skips these.
        ExcludeSemantics(child: Text(l10n.expenseItzPickerCount('$given', '$size'), style: theme.textTheme.headlineSmall)),
        ExcludeSemantics(child: Text(l10n.expenseItzSlicesGivenCaption, style: theme.textTheme.bodySmall?.copyWith(color: context.colors.textSecondary))),
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(kMinTouch, kMinTouch), padding: EdgeInsets.zero),
          onPressed: given == 0 ? null : onClear,
          child: Text(l10n.expenseItzPickerClearAll),
        ),
      ],
    );
    final drawing = PizzaDrawing(members: members, slices: slices, size: size, label: status);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (stacked) ...[tileRow(tiles.sublist(0, 2)), const SizedBox(height: QesmaSpacing.sm), tileRow(tiles.sublist(2))] else tileRow(tiles),
        if (custom) ...[
          const SizedBox(height: QesmaSpacing.sm),
          Wrap(
            spacing: QesmaSpacing.md,
            runSpacing: QesmaSpacing.xs,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ExcludeSemantics(child: Text(l10n.expenseItzSliceCustomLabel, style: theme.textTheme.bodyMedium)),
              QuantityStepper(
                quantity: size,
                name: l10n.expenseItzPickerModeSlices,
                label: l10n.expenseItzSliceCustomLabel,
                min: kMinSlicesPerUnit,
                max: kMaxSlicesPerUnit,
                decreaseTooltip: l10n.expenseItzSliceSizeLess,
                increaseTooltip: l10n.expenseItzSliceSizeMore,
                onStep: (d) => onCustomSize(size + d),
              ),
            ],
          ),
        ],
        const SizedBox(height: QesmaSpacing.md),
        if (stacked) ...[
          Center(child: drawing),
          const SizedBox(height: QesmaSpacing.sm),
          count,
        ] else
          Row(
            children: [
              drawing,
              const SizedBox(width: QesmaSpacing.md),
              Expanded(child: count),
            ],
          ),
        const SizedBox(height: QesmaSpacing.md),
        StatusBanner(
          icon: left == 0 ? Icons.check_circle_outline : Icons.warning_amber_rounded,
          text: status,
          tone: left == 0 ? BannerTone.success : BannerTone.warning,
        ),
        const SizedBox(height: QesmaSpacing.sm),
        MemberCountList(
          members: members,
          query: query,
          onQuery: onQuery,
          rowOf: (m) => MemberCountRow(
            member: m,
            count: slices[m.id] ?? 0,
            spoken: l10n.expenseItzSlicesPersonSpoken(m.displayName, l10n.expenseItzSlicesCount(slices[m.id] ?? 0)),
            lessTooltip: l10n.expenseItzSliceLess(m.displayName),
            moreTooltip: l10n.expenseItzSliceMore(m.displayName),
            canAdd: left > 0,
            ring: context.colors.avatarTints[tints[m.id]!].$2,
            onStep: (d) => onStep(m.id, d),
          ),
        ),
      ],
    );
  }
}

/// A size: its name and its number of slices on two lines (P15-01).
class _SizeTile extends StatelessWidget {
  const _SizeTile({required this.title, required this.detail, required this.selected, required this.onTap});

  final String title;
  final String detail;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = selected ? context.colors.onPrimaryContainer : context.colors.textPrimary;
    return Semantics(
      button: true,
      selected: selected,
      label: '$title, $detail',
      onTap: onTap,
      child: ExcludeSemantics(
        child: InkWell(
          borderRadius: BorderRadius.circular(QesmaRadii.control),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: kMinTouch),
            padding: const EdgeInsets.symmetric(horizontal: QesmaSpacing.xs, vertical: QesmaSpacing.sm),
            decoration: BoxDecoration(
              color: selected ? context.colors.primaryContainer : context.colors.card,
              borderRadius: BorderRadius.circular(QesmaRadii.control),
              border: Border.all(color: selected ? context.colors.primary : context.colors.buttonBorder, width: selected ? 2 : 1),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(title, textAlign: TextAlign.center, style: theme.textTheme.labelLarge?.copyWith(color: ink)),
                Text(detail, textAlign: TextAlign.center, style: theme.textTheme.bodySmall?.copyWith(color: selected ? ink : context.colors.textSecondary)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
