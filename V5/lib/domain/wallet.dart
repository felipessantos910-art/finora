import 'money.dart';

const walletIcons = [
  'wallet',
  'bank',
  'card',
  'cash',
  'briefcase',
  'home',
  'bitcoin',
];

class WalletInfo {
  final int id, color;
  final String name, currency, icon;
  final String? imageData;
  final Money initial;
  final DateTime createdAt;
  WalletInfo(
    this.id,
    this.name,
    this.currency,
    this.icon,
    this.color,
    this.imageData,
    Object initial,
    this.createdAt,
  ) : initial = Money(initial);
  CurrencySpec get asset => Currencies.get(currency);
}

class WalletBalance {
  final WalletInfo wallet;
  final Money income, expense;
  WalletBalance(this.wallet, Object income, Object expense)
    : income = Money(income),
      expense = Money(expense);
  Money get balance => wallet.initial + income - expense;
}

class CurrencyBalance {
  final String currency;
  final Money balance;
  CurrencyBalance(this.currency, Object balance) : balance = Money(balance);
}
