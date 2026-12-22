enum EntryKind {
  income,
  expense;

  String get label => this == income ? 'Entrada' : 'Saída';

  static EntryKind fromName(String value) =>
      values.firstWhere((kind) => kind.name == value);
}

enum Appearance { dark, light, system }

class CategoryInfo {
  final int id;
  final String name;
  final EntryKind kind;
  final String icon;
  final int color;

  const CategoryInfo({
    required this.id,
    required this.name,
    required this.kind,
    required this.icon,
    required this.color,
  });
}

class LedgerEntry {
  final int id;
  final String title;
  final int amount;
  final EntryKind kind;
  final CategoryInfo category;
  final String? description;
  final String? notes;
  final DateTime date;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isRecurring;
  final int? recurringId;

  const LedgerEntry({
    required this.id,
    required this.title,
    required this.amount,
    required this.kind,
    required this.category,
    required this.date,
    required this.createdAt,
    required this.updatedAt,
    this.description,
    this.notes,
    this.isRecurring = false,
    this.recurringId,
  });

  bool isScheduled(DateTime now) =>
      date.isAfter(DateTime(now.year, now.month, now.day));
}

class Preferences {
  final String displayName;
  final String currency;
  final Appearance appearance;
  final bool hideAmounts;
  final bool onboardingComplete;
  final int initialBalance;
  final int accentIndex;
  final bool showChart;
  final bool showRecent;
  final bool showPlanning;

  const Preferences({
    this.displayName = '',
    this.currency = 'BRL',
    this.appearance = Appearance.dark,
    this.hideAmounts = false,
    this.onboardingComplete = false,
    this.initialBalance = 0,
    this.accentIndex = 0,
    this.showChart = true,
    this.showRecent = true,
    this.showPlanning = true,
  });

  Preferences copyWith({
    String? displayName,
    String? currency,
    Appearance? appearance,
    bool? hideAmounts,
    bool? onboardingComplete,
    int? initialBalance,
    int? accentIndex,
    bool? showChart,
    bool? showRecent,
    bool? showPlanning,
  }) => Preferences(
    displayName: displayName ?? this.displayName,
    currency: currency ?? this.currency,
    appearance: appearance ?? this.appearance,
    hideAmounts: hideAmounts ?? this.hideAmounts,
    onboardingComplete: onboardingComplete ?? this.onboardingComplete,
    initialBalance: initialBalance ?? this.initialBalance,
    accentIndex: accentIndex ?? this.accentIndex,
    showChart: showChart ?? this.showChart,
    showRecent: showRecent ?? this.showRecent,
    showPlanning: showPlanning ?? this.showPlanning,
  );
}

class Period {
  final DateTime start;
  final DateTime end;
  const Period(this.start, this.end);

  factory Period.month(DateTime date) => Period(
    DateTime(date.year, date.month),
    DateTime(date.year, date.month + 1),
  );

  factory Period.days(DateTime start, DateTime endInclusive) => Period(
    DateTime(start.year, start.month, start.day),
    DateTime(endInclusive.year, endInclusive.month, endInclusive.day + 1),
  );

  @override
  bool operator ==(Object other) =>
      other is Period && start == other.start && end == other.end;
  @override
  int get hashCode => Object.hash(start, end);
}

class Totals {
  final int income;
  final int expense;
  final int incomeCount;
  final int expenseCount;
  const Totals({
    this.income = 0,
    this.expense = 0,
    this.incomeCount = 0,
    this.expenseCount = 0,
  });
  int get net => income - expense;
}

class CategoryTotal {
  final CategoryInfo category;
  final int amount;
  const CategoryTotal(this.category, this.amount);
}

class MonthPoint {
  final DateTime month;
  final Totals totals;
  const MonthPoint(this.month, this.totals);
}

class FinancialRules {
  static const maxAmount = 999999999999;

  static Totals sum(Iterable<LedgerEntry> entries, {DateTime? through}) {
    var income = 0;
    var expense = 0;
    for (final entry in entries) {
      if (through != null && entry.isScheduled(through)) continue;
      if (entry.kind == EntryKind.income) {
        income += entry.amount;
      } else {
        expense += entry.amount;
      }
    }
    return Totals(income: income, expense: expense);
  }

  static int balance(int initial, Totals realized) => initial + realized.net;

  static double? changePercent(int current, int previous) {
    if (previous == 0) return null;
    return (current - previous) * 100 / previous.abs();
  }

  static DateTime tomorrow(DateTime now) =>
      DateTime(now.year, now.month, now.day + 1);
}
