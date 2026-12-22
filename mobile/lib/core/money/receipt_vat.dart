import 'money.dart';

/// Do the item prices of a scanned receipt already include VAT? Items − discount + service + delivery are compared with
/// the printed grand total (integers, piasters; a rounding gap of 1 piaster is allowed, e.g. 250.01 + 35.00 vs 285.00).
/// Equal => the prices include VAT; different => VAT is added on top. null when it cannot be decided: no printed total,
/// no items or an unreadable amount. Only a prefill of the VAT switch: the split itself is the backend's.
bool? itemsIncludeVat({
  required List<({String amountText, int quantity})> items,
  required int? printedTotalMinor,
  required String discountAmountText,
  required String discountPercentText,
  required bool serviceOn,
  required String serviceAmountText,
  required String servicePercentText,
  required String deliveryAmountText,
}) {
  if (printedTotalMinor == null || items.isEmpty) return null;
  var sum = 0;
  for (final item in items) {
    final unit = Money.parse(item.amountText);
    if (unit == null) return null;
    sum += unit * item.quantity;
  }
  var discount = 0;
  if (discountAmountText.isNotEmpty) {
    discount = Money.parse(discountAmountText) ?? -1;
  } else if (discountPercentText.isNotEmpty) {
    final bps = Bps.parse(discountPercentText);
    discount = bps == null ? -1 : (sum * bps + 5000) ~/ 10000;
  }
  if (discount < 0) return null;
  final base = sum - discount;
  var service = 0;
  if (serviceOn) {
    if (serviceAmountText.isNotEmpty) {
      service = Money.parse(serviceAmountText) ?? -1;
    } else {
      final bps = Bps.parse(servicePercentText);
      service = bps == null ? -1 : (base * bps + 5000) ~/ 10000;
    }
    if (service < 0) return null;
  }
  final delivery = deliveryAmountText.isEmpty ? 0 : (Money.parse(deliveryAmountText) ?? -1);
  if (delivery < 0) return null;
  return (base + service + delivery - printedTotalMinor).abs() <= 1;
}
