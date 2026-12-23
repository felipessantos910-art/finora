import '../../domain/money.dart';

abstract final class MoneyFormat {
  static final currencies = [for (final c in Currencies.all) c.code];
  static final symbols = {for (final c in Currencies.all) c.code: c.symbol};

  static String input(Object amount, {String currency = 'BRL'}) {
    final value = Money(amount);
    final precision = Currencies.get(currency).precision;
    final sign = value.isNegative ? '-' : '';
    final digits = value.atoms.abs().toString().padLeft(precision + 1, '0');
    if (precision == 0) return '$sign$digits';
    return '$sign${digits.substring(0, digits.length - precision)},${digits.substring(digits.length - precision)}';
  }

  static String format(Object amount, String currency, {bool hidden = false}) {
    if (hidden) return '••••••';
    final spec = Currencies.get(currency);
    final raw = input(amount, currency: currency);
    final negative = raw.startsWith('-');
    final parts = (negative ? raw.substring(1) : raw).split(',');
    final whole = parts.first.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (m) => '.',
    );
    var fraction = parts.length > 1 ? parts[1] : '';
    if (spec.kind == AssetKind.crypto) {
      fraction = fraction.replaceFirst(RegExp(r'0+$'), '');
    }
    return '${negative ? '-' : ''}${spec.symbol} $whole${fraction.isEmpty ? '' : ',$fraction'}';
  }

  static Money? parse(
    String text, {
    String currency = 'BRL',
    bool allowNegative = false,
  }) {
    final spec = Currencies.get(currency);
    var value = text.trim().replaceAll(RegExp(r'\s'), '');
    if (value.isEmpty) return null;
    final negative = value.startsWith('-');
    if (negative && !allowNegative) return null;
    if (negative) value = value.substring(1);
    String whole;
    String fraction = '';
    if (value.contains(',')) {
      final parts = value.split(',');
      if (parts.length != 2 ||
          !RegExp(r'^(?:\d+|\d{1,3}(?:\.\d{3})+)$').hasMatch(parts[0]) ||
          !RegExp(r'^\d+$').hasMatch(parts[1])) {
        return null;
      }
      whole = parts[0].replaceAll('.', '');
      fraction = parts[1];
    } else {
      final parts = value.split('.');
      if (parts.length == 2 &&
          RegExp(r'^\d+$').hasMatch(parts[0]) &&
          RegExp(r'^\d+$').hasMatch(parts[1]) &&
          parts[1].length <= spec.precision) {
        whole = parts[0];
        fraction = parts[1];
      } else if (RegExp(r'^(?:\d+|\d{1,3}(?:\.\d{3})+)$').hasMatch(value)) {
        whole = value.replaceAll('.', '');
      } else {
        return null;
      }
    }
    if (fraction.length > spec.precision) return null;
    final n = BigInt.tryParse(whole + fraction.padRight(spec.precision, '0'));
    if (n == null) return null;
    final result = Money(negative ? -n : n);
    return result.abs() <= Money.max ? result : null;
  }
}
