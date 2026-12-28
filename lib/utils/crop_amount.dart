// Crop and inquiry amounts use DecimalField(max_digits=10, decimal_places=2).
// Validate the whole input. Never strip characters or round before sending it.
final _decimal = RegExp(r'^(?:[0-9]+(?:\.[0-9]{0,2})?|\.[0-9]{1,2})$');

double? parseCropAmount(String input) {
  final text = input.trim();
  if (!_decimal.hasMatch(text)) return null;
  final amount = double.tryParse(text);
  return amount != null && amount <= 99999999.99 ? amount : null;
}
