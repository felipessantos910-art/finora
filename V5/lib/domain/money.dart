/// An integer number of the selected asset's smallest units.
class Money implements Comparable<Money> {
  final BigInt atoms;
  const Money._(this.atoms);

  factory Money(Object value) => switch (value) {
    Money() => value,
    BigInt() => Money._(value),
    int() => Money._(BigInt.from(value)),
    String() => Money._(BigInt.parse(value)),
    _ => throw ArgumentError.value(value, 'value'),
  };

  static final zero = Money._(BigInt.zero);
  static final max = Money._(BigInt.from(10).pow(60) - BigInt.one);
  Money operator +(Object other) => Money._(atoms + Money(other).atoms);
  Money operator -(Object other) => Money._(atoms - Money(other).atoms);
  Money operator *(int factor) => Money._(atoms * BigInt.from(factor));
  Money operator ~/(int divisor) => Money._(atoms ~/ BigInt.from(divisor));
  double operator /(Object other) =>
      atoms.toDouble() / Money(other).atoms.toDouble();
  bool operator >(Object other) => compareTo(Money(other)) > 0;
  bool operator <(Object other) => compareTo(Money(other)) < 0;
  bool operator >=(Object other) => compareTo(Money(other)) >= 0;
  bool operator <=(Object other) => compareTo(Money(other)) <= 0;
  @override
  int compareTo(Money other) => atoms.compareTo(other.atoms);
  Money abs() => Money._(atoms.abs());
  bool get isNegative => atoms.isNegative;
  bool get isZero => atoms == BigInt.zero;
  double toDouble() => atoms.toDouble();
  String get text => atoms.toString();
  // The old column remains readable for legacy backups. Exact values live in TEXT.
  int get legacy => atoms.isValidInt ? atoms.toInt() : 0;
  @override
  bool operator ==(Object other) => other is Money
      ? atoms == other.atoms
      : other is int && atoms == BigInt.from(other);
  @override
  int get hashCode =>
      atoms.isValidInt ? atoms.toInt().hashCode : atoms.hashCode;
  @override
  String toString() => text;
}

Money minMoney(Money a, Money b) => a < b ? a : b;
Money maxMoney(Money a, Money b) => a > b ? a : b;

enum AssetKind { fiat, crypto }

class CurrencySpec {
  final String code, symbol, name;
  final int precision;
  final AssetKind kind;
  const CurrencySpec(
    this.code,
    this.symbol,
    this.name,
    this.precision,
    this.kind,
  );
}

abstract final class Currencies {
  static const all = <CurrencySpec>[
    CurrencySpec('BRL', 'R\$', 'Real brasileiro', 2, AssetKind.fiat),
    CurrencySpec('USD', '\$', 'Dólar americano', 2, AssetKind.fiat),
    CurrencySpec('EUR', '€', 'Euro', 2, AssetKind.fiat),
    CurrencySpec('CNY', '¥', 'Yuan chinês', 2, AssetKind.fiat),
    CurrencySpec('GBP', '£', 'Libra esterlina', 2, AssetKind.fiat),
    CurrencySpec('JPY', '¥', 'Iene japonês', 0, AssetKind.fiat),
    CurrencySpec('BTC', '₿', 'Bitcoin', 8, AssetKind.crypto),
    CurrencySpec('ETH', 'ETH', 'Ethereum', 18, AssetKind.crypto),
  ];
  static CurrencySpec? find(String code) =>
      all.where((c) => c.code == code).firstOrNull;
  static CurrencySpec get(String code) =>
      find(code) ?? (throw ArgumentError.value(code, 'currency'));
}
