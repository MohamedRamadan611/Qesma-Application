import 'package:flutter/material.dart';
import 'package:qesma_api/qesma_api.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../application/expense_form_controller.dart';
import '../application/expense_form_state.dart';
import 'member_picker_sheet.dart';

/// "Who shared this item?": opens the picker for [item] and applies the answer; dismissing it changes nothing.
///
/// [quantity] asks for a new quantity, applied together with the answer (by-person view: a sliced item's slices would
/// otherwise be lost before the user chose again). [without] opens with that person's slices taken back.
Future<void> pickItemPeople(
  BuildContext context, {
  required ItemDraft item,
  required String heading,
  required List<MemberDto> members,
  required ExpenseFormController controller,
  int? quantity,
  String? without,
}) async {
  final memberIds = [for (final m in members) m.id];
  final pick = await showMemberPicker(
    context,
    title: AppLocalizations.of(context).expenseItzPickerTitleShort,
    subtitle: heading,
    members: members,
    selected: item.assigneesAmong(memberIds),
    split: ItemSplit(
      quantity: quantity ?? item.quantity,
      unitPriceMinor: item.amountMinor,
      slicesPerUnit: item.slicesPerUnit,
      slices: {...item.slicesAmong(memberIds)}..remove(without),
    ),
  );
  switch (pick) {
    case PickedEqual(:final ids):
      if (quantity != null) controller.setItemQuantity(item.id, quantity);
      controller.setAssignees(item.id, ids);
    case PickedUnits(:final units):
      controller.splitItemUnits(item.id, units);
    case PickedSlices(:final slicesPerUnit, :final slices):
      controller.setSlices(item.id, slicesPerUnit, slices);
    case null:
      break;
  }
}
