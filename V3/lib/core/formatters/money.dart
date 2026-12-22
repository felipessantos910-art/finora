import 'package:intl/intl.dart';

import '../../domain/finance.dart';

class MoneyFormat {
  static const currencies = ['BRL', 'USD', 'EUR'];
  static const symbols = {'BRL': 'R\$', 'USD': 'US\$', 'EUR': '€'};

  static String format(int cents, String currency, {bool hidden = false}) {
    if (hidden) return '••••••';
    return NumberFormat.currency(
      locale: 'pt_BR',
      name: currency,
      symbol: symbols[currency] ?? currency,
    ).format(cents / 100);
  }

  static String input(int cents) {
    final sign = cents < 0 ? '-' : '';
    final value = cents.abs();
    return '$sign${value ~/ 100},${(value % 100).toString().padLeft(2, '0')}';
  }

  static int? parse(String text, {bool allowNegative = false}) {
    var value = text.trim().replaceAll(RegExp(r'\s'), '');
    if (value.isEmpty) return null;
    final negative = value.startsWith('-');
    if (negative) {
      if (!allowNegative) return null;
      value = value.substring(1);
    }
    if (value.contains(',')) {
      if (!RegExp(r'^\d{1,3}(\.\d{3})*,\d{1,2}$|^\d+,\d{1,2}$')
          .hasMatch(value)) {
        return null;
      }
      value = value.replaceAll('.', '').replaceAll(',', '.');
    }
    if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(value)) return null;
    final parts = value.split('.');
    final whole = int.tryParse(parts.first);
    if (whole == null || whole > FinancialRules.maxAmount ~/ 100) return null;
    final fraction = parts.length == 1
        ? 0
        : int.parse(parts[1].padRight(2, '0'));
    final cents = whole * 100 + fraction;
    if (cents > FinancialRules.maxAmount) return null;
    return negative ? -cents : cents;
  }
}
