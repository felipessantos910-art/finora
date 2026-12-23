import 'customization.dart';
import 'money.dart';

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
  final String? imageData;

  const CategoryInfo({
    required this.id,
    required this.name,
    required this.kind,
    required this.icon,
    required this.color,
    this.imageData,
  });
}

class LedgerEntry {
  final int id;
  final String title;
  final Money amount;
  final EntryKind kind;
  final CategoryInfo category;
  final String? description;
  final String? notes;
  final DateTime date;
  final DateTime createdAt;
  final DateTime updatedAt;
  final bool isRecurring;
  final int? recurringId;
  final String? imageData;
  final List<String> tags;
  final String? sourceType, sourceDetail, sourceFile;

  LedgerEntry({
    required this.id,
    required this.title,
    required Object amount,
    required this.kind,
    required this.category,
    required this.date,
    required this.createdAt,
    required this.updatedAt,
    this.description,
    this.notes,
    this.isRecurring = false,
    this.recurringId,
    this.imageData,
    this.tags = const [],
    this.sourceType,
    this.sourceDetail,
    this.sourceFile,
  }) : amount = Money(amount);

  bool isScheduled(DateTime now) =>
      !date.isBefore(DateTime(now.year, now.month, now.day + 1));
}

class Preferences {
  final String displayName;
  final String currency;
  final Appearance appearance;
  final bool hideAmounts;
  final bool onboardingComplete;
  final Money initialBalance;
  final int walletId;
  final int accentIndex;
  final int? accentColor;
  final String? profileImage;
  final String? dashboardLayout;
  final bool showChart;
  final bool showRecent;
  final bool showPlanning;

  Preferences({
    this.displayName = '',
    this.currency = 'BRL',
    this.appearance = Appearance.dark,
    this.hideAmounts = false,
    this.onboardingComplete = false,
    Object initialBalance = 0,
    this.walletId = 1,
    this.accentIndex = 0,
    this.accentColor,
    this.profileImage,
    this.dashboardLayout,
    this.showChart = true,
    this.showRecent = true,
    this.showPlanning = true,
  }) : initialBalance = Money(initialBalance);

  DashboardLayout get layout => DashboardLayout.decode(
    dashboardLayout,
    charts: showChart,
    recent: showRecent,
  );

  Preferences copyWith({
    String? displayName,
    String? currency,
    Appearance? appearance,
    bool? hideAmounts,
    bool? onboardingComplete,
    Object? initialBalance,
    int? walletId,
    int? accentIndex,
    int? accentColor,
    bool clearAccentColor = false,
    String? profileImage,
    bool clearProfileImage = false,
    String? dashboardLayout,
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
    walletId: walletId ?? this.walletId,
    accentIndex: accentIndex ?? this.accentIndex,
    accentColor: clearAccentColor ? null : accentColor ?? this.accentColor,
    profileImage: clearProfileImage ? null : profileImage ?? this.profileImage,
    dashboardLayout: dashboardLayout ?? this.dashboardLayout,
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
  final Money income, expense;
  final int incomeCount, expenseCount;
  Totals({
    Object income = 0,
    Object expense = 0,
    this.incomeCount = 0,
    this.expenseCount = 0,
  }) : income = Money(income),
       expense = Money(expense);
  Money get net => income - expense;
}

class CategoryTotal {
  final CategoryInfo category;
  final Money amount;
  CategoryTotal(this.category, Object amount) : amount = Money(amount);
}

class MonthPoint {
  final DateTime month;
  final Totals totals;
  const MonthPoint(this.month, this.totals);
}

class FinancialRules {
  static const maxAmount = 999999999999;

  static Totals sum(Iterable<LedgerEntry> entries, {DateTime? through}) {
    var income = Money.zero;
    var expense = Money.zero;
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

  static Money balance(Object initial, Totals realized) =>
      Money(initial) + realized.net;

  static double? changePercent(Object current, Object previous) {
    final old = Money(previous);
    if (old.isZero) return null;
    return (Money(current) - old) * 100 / old.abs();
  }

  /// Matches elapsed days when comparing the current month with the previous
  /// month. Completed months are compared in full.
  static Period previousComparableMonth(DateTime month, DateTime now) {
    final start = DateTime(month.year, month.month - 1);
    final current = month.year == now.year && month.month == now.month;
    final lastDay = DateTime(month.year, month.month, 0).day;
    final end = current
        ? DateTime(
            start.year,
            start.month,
            (now.day < lastDay ? now.day : lastDay) + 1,
          )
        : DateTime(month.year, month.month);
    return Period(start, end);
  }

  static DateTime tomorrow(DateTime now) =>
      DateTime(now.year, now.month, now.day + 1);
}
