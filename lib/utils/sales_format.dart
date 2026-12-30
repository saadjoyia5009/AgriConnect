import 'package:intl/intl.dart';

String salesMoney(num value) =>
    'Rs. ${NumberFormat('#,##0.00', 'en_US').format(value)}';
String salesQuantity(num value) =>
    NumberFormat('#,##0.##', 'en_US').format(value);
String salesCount(int value) => NumberFormat('#,##0', 'en_US').format(value);
String salesPercent(double value) =>
    '${value > 0 ? '+' : ''}${NumberFormat('0.#', 'en_US').format(value)}%';
