import 'package:flutter/material.dart';
import 'package:qesma_api/qesma_api.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/palette.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/widgets.dart';
import '../application/expense_form_state.dart';
import 'member_picker_counting.dart';
import 'member_picker_rows.dart';

/// What the picker returns: the people who share equally, each person's units (by quantity; the controller turns that
/// into one item per person, A172), or each person's slices of one item (A212).
sealed class MemberPick {
  const MemberPick();
}

class PickedEqual extends MemberPick {
  const PickedEqual(this.ids);

  final Set<String> ids;
}

class PickedUnits extends MemberPick {
  const PickedUnits(this.units);

  /// Member id to units (only people with at least one); the units add up to the item's quantity.
  final Map<String, int> units;
}

class PickedSlices extends MemberPick {
  const PickedSlices(this.slicesPerUnit, this.slices);

  final int slicesPerUnit;

  /// Member id to slices (only people with at least one); they add up to [slicesPerUnit] (A213).
  final Map<String, int> slices;
}

/// The item being split: given only when the picker is opened for an item, and then it offers more than "equal" (by
/// slices for a quantity of 1, by quantity above 1; A219).
class ItemSplit {
  const ItemSplit({required this.quantity, this.unitPriceMinor, this.slicesPerUnit, this.slices = const {}});

  final int quantity;

  /// The typed price, shown as typed.
  final int? unitPriceMinor;

  /// How the item is sliced now (null when it is not).
  final int? slicesPerUnit;
  final Map<String, int> slices;
}

/// Opens the picker for several members and returns the choice, or null when dismissed. Search above 8 members, an
/// all/none toggle, 48 dp rows and a sticky "Done". With [split] (an item, and more than one member) it also offers the
/// counting modes. Each mode keeps its own draft while the sheet is open, and only "Done" returns one.
Future<MemberPick?> showMemberPicker(
  BuildContext context, {
  required String title,
  String? subtitle,
  required List<MemberDto> members,
  required Set<String> selected,
  ItemSplit? split,
}) {
  return showModalBottomSheet<MemberPick>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.9),
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheetContext).bottom),
      child: _MultiPickerSheet(title: title, subtitle: subtitle, members: members, initial: selected, split: split),
    ),
  );
}

/// Opens the picker for ONE member (the person selector of the by-person mode) and returns the id, or null.
/// [trailingFor] draws something at the end of a row (the person's running total from the preview).
Future<String?> showSingleMemberPicker(
  BuildContext context, {
  required String title,
  required List<MemberDto> members,
  required String? selectedId,
  Widget? Function(String memberId)? trailingFor,
}) {
  return showAppBottomSheet<String>(
    context,
    title: title,
    child: MemberPickList(members: members, initial: {?selectedId}, multi: false, title: title, trailingFor: trailingFor),
  );
}

enum _PickMode { equal, quantity, slices }

class _MultiPickerSheet extends StatefulWidget {
  const _MultiPickerSheet({required this.title, this.subtitle, required this.members, required this.initial, required this.split});

  final String title;
  final String? subtitle;
  final List<MemberDto> members;
  final Set<String> initial;
  final ItemSplit? split;

  @override
  State<_MultiPickerSheet> createState() => _MultiPickerSheetState();
}

class _MultiPickerSheetState extends State<_MultiPickerSheet> {
  static const Set<int> _presets = {8, 6, 4};

  late final List<_PickMode> _modes = switch (widget.split) {
    final split? when widget.members.length > 1 => [_PickMode.equal, if (split.quantity > 1) _PickMode.quantity else _PickMode.slices],
    _ => const [_PickMode.equal],
  };
  late _PickMode _mode = widget.split?.slicesPerUnit != null && _modes.contains(_PickMode.slices) ? _PickMode.slices : _PickMode.equal;

  late Set<String> _selected = {...widget.initial};
  final Map<String, int> _units = {};
  late final Map<String, int> _slices = {...?widget.split?.slices};
  late int _size = widget.split?.slicesPerUnit ?? kDefaultSlicesPerUnit;
  late bool _custom = !_presets.contains(_size);
  String _query = '';

  int get _quantity => widget.split?.quantity ?? 1;

  static int _sum(Map<String, int> counts) => counts.values.fold<int>(0, (sum, n) => sum + n);

  /// One more or one fewer for a person, never below 0 or past [limit] in all.
  void _step(Map<String, int> counts, String id, int delta, int limit) {
    final next = (counts[id] ?? 0) + delta;
    if (next < 0 || (delta > 0 && _sum(counts) >= limit)) return;
    setState(() => next == 0 ? counts.remove(id) : counts[id] = next);
  }

  /// A size too small for the slices already given starts over; a bigger one keeps them.
  void _resize(int size) => setState(() {
    _size = size;
    if (_sum(_slices) > size) _slices.clear();
  });

  String _label(AppLocalizations l10n, _PickMode mode) => switch (mode) {
    _PickMode.equal => l10n.expenseItzPickerModeEqual,
    _PickMode.quantity => l10n.expenseItzPickerModeQuantity,
    _PickMode.slices => l10n.expenseItzPickerModeSlices,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final given = _sum(_mode == _PickMode.slices ? _slices : _units);
    final names = switch (_mode) {
      _PickMode.equal => [for (final m in widget.members) if (_selected.contains(m.id)) m.displayName],
      _PickMode.quantity => [for (final m in widget.members) if ((_units[m.id] ?? 0) > 0) '${m.displayName} ×${ltrIsolate('${_units[m.id]}')}'],
      _PickMode.slices => const <String>[], // the drawing and the rows show it
    };
    final (doneLabel, doneEnabled) = switch (_mode) {
      _PickMode.equal => (l10n.expenseItzPickerDone('${_selected.length}'), true),
      _PickMode.quantity => (l10n.expenseItzPickerDone('${_units.length}'), given == _quantity),
      _PickMode.slices => (l10n.expenseItzPickerDone(l10n.expenseItzSlicesCount(given)), given == _size),
    };
    MemberPick answer() => switch (_mode) {
      _PickMode.equal => PickedEqual(_selected),
      _PickMode.quantity => PickedUnits({..._units}),
      _PickMode.slices => PickedSlices(_size, {..._slices}),
    };
    return AppBottomSheet(
      title: widget.title,
      subtitle: widget.subtitle,
      action: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (names.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: QesmaSpacing.sm),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  '${l10n.expenseItzPickerCount('${names.length}', '${widget.members.length}')} · ${names.join(l10n.expenseListSeparator)}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: context.colors.textSecondary),
                ),
              ),
            ),
          AppButton(label: doneLabel, icon: Icons.check, onPressed: doneEnabled ? () => Navigator.of(context).pop(answer()) : null),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_modes.length > 1) ...[
            Semantics(
              container: true,
              label: l10n.expenseItzPickerModeSpoken,
              child: SegmentedButton<_PickMode>(
                showSelectedIcon: false,
                segments: [for (final mode in _modes) ButtonSegment(value: mode, label: Text(_label(l10n, mode)))],
                selected: {_mode},
                onSelectionChanged: (value) => setState(() {
                  _mode = value.first;
                  _query = '';
                }),
                style: const ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(0, kMinTouch))),
              ),
            ),
            const SizedBox(height: QesmaSpacing.md),
          ],
          switch (_mode) {
            _PickMode.equal => MemberPickList(members: widget.members, initial: _selected, multi: true, title: widget.title, onChanged: (value) => setState(() => _selected = value)),
            _PickMode.quantity => QuantityBody(
              quantity: _quantity,
              unitPriceMinor: widget.split?.unitPriceMinor,
              members: widget.members,
              units: _units,
              given: given,
              query: _query,
              onQuery: (value) => setState(() => _query = value),
              onStep: (id, delta) => _step(_units, id, delta, _quantity),
              onClear: () => setState(_units.clear),
            ),
            _PickMode.slices => SlicesBody(
              size: _size,
              custom: _custom,
              members: widget.members,
              slices: _slices,
              given: given,
              query: _query,
              onPreset: (size) {
                _custom = false;
                _resize(size);
              },
              onCustom: () => setState(() => _custom = true),
              onCustomSize: _resize,
              onQuery: (value) => setState(() => _query = value),
              onStep: (id, delta) => _step(_slices, id, delta, _size),
              onClear: () => setState(_slices.clear),
            ),
          },
        ],
      ),
    );
  }
}
