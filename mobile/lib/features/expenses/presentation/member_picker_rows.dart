import 'package:flutter/material.dart';
import 'package:qesma_api/qesma_api.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/palette.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/widgets.dart';

/// Search is offered above this many members (SA16, STANDALONE_SPEC 18.5).
const int kPickerSearchThreshold = 8;

/// Members whose name contains [query] (case-insensitive, trimmed); everyone while the query is empty.
List<MemberDto> filterMembers(List<MemberDto> members, String query) {
  final q = query.trim().toLowerCase();
  return q.isEmpty ? members : [for (final m in members) if (m.displayName.toLowerCase().contains(q)) m];
}

/// Search, all/none and the 48 dp rows.
class MemberPickList extends StatefulWidget {
  const MemberPickList({super.key, required this.members, required this.initial, required this.multi, required this.title, this.onChanged, this.trailingFor});

  final List<MemberDto> members;
  final Set<String> initial;
  final bool multi;
  final String title;
  final ValueChanged<Set<String>>? onChanged;
  final Widget? Function(String memberId)? trailingFor;

  @override
  State<MemberPickList> createState() => _MemberPickListState();
}

class _MemberPickListState extends State<MemberPickList> {
  late Set<String> _selected = {...widget.initial};
  String _query = '';

  void _set(Set<String> value) {
    setState(() => _selected = value);
    widget.onChanged?.call(value);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final shown = filterMembers(widget.members, _query);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.members.length > kPickerSearchThreshold) ...[
          MemberSearchField(onChanged: (value) => setState(() => _query = value)),
          const SizedBox(height: QesmaSpacing.sm),
        ],
        if (widget.multi) ...[
          Wrap(
            spacing: QesmaSpacing.sm,
            runSpacing: QesmaSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              AppChoiceChip(
                label: l10n.expenseItzPickerAll,
                selected: _selected.length == widget.members.length,
                onSelected: (_) => _set({for (final m in widget.members) m.id}),
              ),
              AppChoiceChip(label: l10n.expenseItzPickerNone, selected: false, onSelected: (_) => _set(<String>{})),
              Semantics(
                liveRegion: true,
                child: Text(l10n.expenseItzPickerCount('${_selected.length}', '${widget.members.length}'), style: theme.textTheme.bodySmall?.copyWith(color: context.colors.textSecondary)),
              ),
            ],
          ),
          const SizedBox(height: QesmaSpacing.sm),
        ],
        if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.all(QesmaSpacing.md),
            child: Text(l10n.expenseItzPickerNoResults, style: theme.textTheme.bodyMedium?.copyWith(color: context.colors.textSecondary)),
          ),
        for (final member in shown)
          MemberPickRow(
            member: member,
            selected: _selected.contains(member.id),
            multi: widget.multi,
            trailing: widget.trailingFor?.call(member.id),
            onTap: () {
              if (!widget.multi) {
                Navigator.of(context).pop(member.id);
                return;
              }
              final next = {..._selected};
              if (!next.add(member.id)) next.remove(member.id);
              _set(next);
            },
          ),
      ],
    );
  }
}

/// The search box shown above [kPickerSearchThreshold] members (picker and paid-by sheet).
class MemberSearchField extends StatelessWidget {
  const MemberSearchField({super.key, required this.onChanged});

  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      textField: true,
      label: l10n.expenseItzPickerSearch,
      child: TextField(
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: l10n.expenseItzPickerSearch,
          prefixIcon: const ExcludeSemantics(child: Icon(Icons.search)),
        ),
      ),
    );
  }
}

/// One member row: avatar, name, a check (box when [multi], tick when single) and an optional trailing widget. 48 dp.
class MemberPickRow extends StatelessWidget {
  const MemberPickRow({super.key, required this.member, required this.selected, required this.multi, required this.onTap, this.trailing});

  final MemberDto member;
  final bool selected;
  final bool multi;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Semantics(
      container: true,
      checked: multi ? selected : null,
      selected: multi ? null : selected,
      inMutuallyExclusiveGroup: !multi,
      button: !multi,
      label: member.isYou ? '${member.displayName} ${l10n.membersYouTag}' : member.displayName,
      onTap: onTap,
      child: ExcludeSemantics(
        child: InkWell(
          borderRadius: BorderRadius.circular(QesmaRadii.control),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: kMinTouch),
            child: Row(
              children: [
                if (multi) Checkbox(value: selected, onChanged: (_) => onTap()) else SizedBox(width: kMinTouch, child: selected ? Icon(Icons.check, color: context.colors.primary) : null),
                MemberAvatar(memberId: member.id, name: member.displayName, avatarKey: member.avatarKey, size: 36),
                const SizedBox(width: QesmaSpacing.sm + 4),
                Expanded(
                  child: Wrap(
                    spacing: QesmaSpacing.sm,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(member.displayName, style: theme.textTheme.titleMedium),
                      if (member.isYou) AppTag(label: l10n.membersYouTag, tone: AppTagTone.primary),
                    ],
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The rows of a counting mode, with the search box above [kPickerSearchThreshold] members.
class MemberCountList extends StatelessWidget {
  const MemberCountList({super.key, required this.members, required this.query, required this.onQuery, required this.rowOf});

  final List<MemberDto> members;
  final String query;
  final ValueChanged<String> onQuery;
  final Widget Function(MemberDto member) rowOf;

  @override
  Widget build(BuildContext context) {
    final shown = filterMembers(members, query);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (members.length > kPickerSearchThreshold) ...[
          MemberSearchField(onChanged: onQuery),
          const SizedBox(height: QesmaSpacing.sm),
        ],
        if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.all(QesmaSpacing.md),
            child: Text(AppLocalizations.of(context).expenseItzPickerNoResults, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: context.colors.textSecondary)),
          ),
        for (final member in shown) rowOf(member),
      ],
    );
  }
}

/// One member with a "− n +" count. [canAdd] is false once everything is given out. [ring] circles the avatar with the
/// colour the member has in the drawing (a picture avatar shows no tint of its own).
class MemberCountRow extends StatelessWidget {
  const MemberCountRow({
    super.key,
    required this.member,
    required this.count,
    required this.spoken,
    required this.lessTooltip,
    required this.moreTooltip,
    required this.canAdd,
    required this.onStep,
    this.ring,
  });

  final MemberDto member;
  final int count;
  final String spoken;
  final String lessTooltip;
  final String moreTooltip;
  final bool canAdd;
  final ValueChanged<int> onStep;
  final Color? ring;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final avatar = MemberAvatar(memberId: member.id, name: member.displayName, avatarKey: member.avatarKey, size: 36);
    return Semantics(
      container: true,
      label: spoken,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: kMinTouch),
        child: Row(
          children: [
            ExcludeSemantics(
              child: ring == null
                  ? avatar
                  : Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: ring!, width: 3)),
                      child: avatar,
                    ),
            ),
            const SizedBox(width: QesmaSpacing.sm + 4),
            Expanded(child: ExcludeSemantics(child: Text(member.displayName, style: theme.textTheme.titleMedium))),
            IconButton(icon: const Icon(Icons.remove_circle_outline), tooltip: lessTooltip, onPressed: count > 0 ? () => onStep(-1) : null),
            ExcludeSemantics(
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 28),
                child: Text(ltrIsolate('$count'), textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
              ),
            ),
            IconButton(icon: const Icon(Icons.add_circle_outline), tooltip: moreTooltip, onPressed: canAdd ? () => onStep(1) : null),
          ],
        ),
      ),
    );
  }
}
