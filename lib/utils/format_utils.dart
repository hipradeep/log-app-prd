import 'package:intl/intl.dart';

class AppFormat {
  static final NumberFormat _currency = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  static final DateFormat _mediumDate = DateFormat('d MMM yyyy');

  static String currency(num value) => _currency.format(value);

  static String mediumDate(DateTime date) => _mediumDate.format(date);
}
