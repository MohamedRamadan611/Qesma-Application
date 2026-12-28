import '../../../core/money/receipt_vat.dart';
import '../../expenses/application/expense_draft.dart';
import '../../expenses/application/expense_form_state.dart';
import 'parsed_receipt.dart';

/// ParsedReceipt -> the unsaved itemized draft the editor opens with (SA12, SA17). Every item starts with nobody
/// assigned and carries its quantity and unit price. VAT on/off is decided by [itemsIncludeVat] when possible.
ScanDraft scanDraftFrom(ParsedReceipt receipt) {
  final includesVat = itemsIncludeVat(
    items: [for (final i in receipt.items) (amountText: i.amountText, quantity: i.quantity)],
    printedTotalMinor: receipt.printedTotalMinor,
    discountAmountText: receipt.discountAmountText,
    discountPercentText: receipt.discountPercentText,
    serviceOn: receipt.serviceOn,
    serviceAmountText: receipt.serviceAmountText,
    servicePercentText: receipt.servicePercentText,
    deliveryAmountText: receipt.deliveryAmountText,
  );
  final taxOn = includesVat == null ? receipt.taxOn : !includesVat;
  return _scanDraft(receipt, taxOn);
}

ScanDraft _scanDraft(ParsedReceipt receipt, bool taxOn) => ScanDraft(
      itemized: ItemizedDraft(
        items: [
          for (var i = 0; i < receipt.items.length; i++)
            ItemDraft(
              id: 'scan-$i',
              name: receipt.items[i].name,
              amountText: receipt.items[i].amountText,
              quantity: receipt.items[i].quantity,
              touched: receipt.items[i].flagged,
            ),
        ],
        discountOn: receipt.discountOn,
        discountMode: receipt.discountAmountText.isNotEmpty ? ChargeMode.amount : ChargeMode.percent,
        discountPercentText: receipt.discountPercentText,
        discountAmountText: receipt.discountAmountText,
        serviceOn: receipt.serviceOn,
        serviceMode: receipt.serviceAmountText.isNotEmpty ? ChargeMode.amount : ChargeMode.percent,
        servicePercentText: receipt.servicePercentText,
        serviceAmountText: receipt.serviceAmountText,
        taxOn: taxOn,
        taxMode: receipt.taxAmountText.isNotEmpty ? ChargeMode.amount : ChargeMode.percent,
        taxPercentText: taxOn && receipt.taxPercentText.isEmpty && receipt.taxAmountText.isEmpty ? kDefaultTaxPercent : receipt.taxPercentText,
        taxAmountText: receipt.taxAmountText,
        taxBase: receipt.taxOnSubtotalOnly ? TaxBase.subtotal : TaxBase.subtotalPlusService,
        deliveryOn: receipt.deliveryAmountText.isNotEmpty,
        deliveryAmountText: receipt.deliveryAmountText,
      ),
      printedTotalMinor: receipt.printedTotalMinor,
      merchantName: receipt.merchantName,
      category: receipt.category,
      notes: {
        if (receipt.hasFlaggedItems) ScanNote.flaggedItems,
        if (receipt.hasQuantityToCheck) ScanNote.quantityCheck,
        if (receipt.hasUnitPriceToCheck) ScanNote.unitPriceCheck,
        if (receipt.discountOn) ScanNote.discountFound,
        if (receipt.discountBothPrinted) ScanNote.discountPercentKept,
        if (receipt.discountDropped) ScanNote.discountDropped,
        if (receipt.truncated) ScanNote.truncated,
      },
    );
