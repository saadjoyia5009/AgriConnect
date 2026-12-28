// Django DateField values represent calendar days, independent of time zone.
String formatDeliveryDate(String value) {
  final date = DateTime.tryParse(value);
  if (date == null ||
      value.length != 10 ||
      date.toIso8601String().split('T').first != value) {
    return '—';
  }
  return value.split('-').reversed.join('/');
}
