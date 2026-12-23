import 'finance.dart';
import 'money.dart';

DateTime calendarDay(DateTime date, [int offset = 0]) =>
    DateTime(date.year, date.month, date.day + offset);

enum CandleInterval {
  daily,
  weekly,
  monthly;

  String get label => switch (this) {
    daily => 'Dia',
    weekly => 'Semana',
    monthly => 'Mês',
  };

  DateTime floor(DateTime date) => switch (this) {
    daily => calendarDay(date),
    weekly => calendarDay(date, 1 - date.weekday),
    monthly => DateTime(date.year, date.month),
  };

  DateTime next(DateTime date, [int steps = 1]) => switch (this) {
    daily => calendarDay(date, steps),
    weekly => calendarDay(date, steps * 7),
    monthly => DateTime(date.year, date.month + steps),
  };
}

class DailyMovement {
  final DateTime date;
  final Money income, expense, lowOffset, highOffset;
  final int count;
  DailyMovement(
    this.date,
    Object income,
    Object expense,
    this.count,
    Object lowOffset,
    Object highOffset,
  ) : income = Money(income),
      expense = Money(expense),
      lowOffset = Money(lowOffset),
      highOffset = Money(highOffset);
  Money get net => income - expense;
  Money get volume => income + expense;
}

class FinancialCandle {
  final DateTime start, end;
  final Money open, close, high, low, volume;
  final int count;
  FinancialCandle(
    this.start,
    this.end,
    Object open,
    Object close,
    Object high,
    Object low,
    Object volume,
    this.count,
  ) : open = Money(open),
      close = Money(close),
      high = Money(high),
      low = Money(low),
      volume = Money(volume);
}

class AnalyticsSnapshot {
  final Period period;
  final Money opening;
  final List<DailyMovement> days;
  AnalyticsSnapshot(this.period, Object opening, this.days)
    : opening = Money(opening);

  Money get income => days.fold(Money.zero, (sum, day) => sum + day.income);
  Money get expense => days.fold(Money.zero, (sum, day) => sum + day.expense);
  Money get closing => opening + income - expense;

  List<FinancialCandle> candles(CandleInterval interval) {
    if (!period.end.isAfter(period.start)) return const [];
    final result = <FinancialCandle>[];
    var cursor = interval.floor(period.start);
    var balance = opening;
    var index = 0;
    while (cursor.isBefore(period.end)) {
      final next = interval.next(cursor);
      final start = cursor.isBefore(period.start) ? period.start : cursor;
      final end = next.isAfter(period.end) ? period.end : next;
      final open = balance;
      var high = open, low = open, volume = Money.zero;
      var count = 0;
      while (index < days.length && days[index].date.isBefore(end)) {
        final day = days[index++];
        high = maxMoney(high, balance + day.highOffset);
        low = minMoney(low, balance + day.lowOffset);
        balance += day.net;
        volume += day.volume;
        count += day.count;
      }
      result.add(
        FinancialCandle(start, end, open, balance, high, low, volume, count),
      );
      cursor = next;
    }
    return result;
  }
}

class AnalyticsFilter {
  final Period period;
  final EntryKind? kind;
  final int? categoryId;
  const AnalyticsFilter(this.period, {this.kind, this.categoryId});
  @override
  bool operator ==(Object other) =>
      other is AnalyticsFilter &&
      other.period == period &&
      other.kind == kind &&
      other.categoryId == categoryId;
  @override
  int get hashCode => Object.hash(period, kind, categoryId);
}

enum FinancialAlertKind { budget, increase, due, goal, unusual }

class FinancialAlert {
  final String key, title, message;
  final FinancialAlertKind kind;
  final String route;
  final bool read;
  const FinancialAlert(
    this.key,
    this.kind,
    this.title,
    this.message,
    this.route,
    this.read,
  );
}

class AlertPreferences {
  final bool budgets, increases, due, goals, unusual;
  const AlertPreferences({
    this.budgets = true,
    this.increases = true,
    this.due = true,
    this.goals = true,
    this.unusual = true,
  });
  AlertPreferences copyWith({
    bool? budgets,
    bool? increases,
    bool? due,
    bool? goals,
    bool? unusual,
  }) => AlertPreferences(
    budgets: budgets ?? this.budgets,
    increases: increases ?? this.increases,
    due: due ?? this.due,
    goals: goals ?? this.goals,
    unusual: unusual ?? this.unusual,
  );
}
