import 'dart:math' as math;

import 'finance.dart';

enum RepeatFrequency {
  weekly,
  monthly,
  yearly;

  String get label => switch (this) {
    weekly => 'Semanal',
    monthly => 'Mensal',
    yearly => 'Anual',
  };

  static RepeatFrequency? tryParse(String value) {
    for (final frequency in values) {
      if (frequency.name == value) return frequency;
    }
    return null;
  }
}

abstract final class RecurrenceCalendar {
  static DateTime day(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  static DateTime next(
    DateTime current,
    DateTime anchor,
    RepeatFrequency frequency,
  ) {
    if (frequency == RepeatFrequency.weekly) {
      return DateTime(current.year, current.month, current.day + 7);
    }
    final year = frequency == RepeatFrequency.yearly
        ? current.year + 1
        : current.year;
    final month = frequency == RepeatFrequency.yearly
        ? anchor.month
        : current.month + 1;
    final first = DateTime(year, month);
    final lastDay = DateTime(first.year, first.month + 1, 0).day;
    return DateTime(first.year, first.month, math.min(anchor.day, lastDay));
  }
}

class BudgetPlanInfo {
  final int id;
  final String name;
  final DateTime start;
  final DateTime end; // Exclusive.
  const BudgetPlanInfo(this.id, this.name, this.start, this.end);
}

class BudgetLine {
  final CategoryInfo category;
  final int limit;
  final int spent;
  const BudgetLine(this.category, this.limit, this.spent);
}

class GoalInfo {
  final int id;
  final String name;
  final int target;
  final int current;
  final DateTime? targetDate;
  final String? description;
  const GoalInfo(
    this.id,
    this.name,
    this.target,
    this.current,
    this.targetDate,
    this.description,
  );
}

class ContributionInfo {
  final int id;
  final int amount;
  final DateTime date;
  final String? note;
  const ContributionInfo(this.id, this.amount, this.date, this.note);
}

class RecurringInfo {
  final int id;
  final String title;
  final int amount;
  final EntryKind kind;
  final CategoryInfo category;
  final RepeatFrequency? frequency;
  final DateTime start;
  final DateTime next;
  final DateTime? end;
  final bool active;
  const RecurringInfo(
    this.id,
    this.title,
    this.amount,
    this.kind,
    this.category,
    this.frequency,
    this.start,
    this.next,
    this.end,
    this.active,
  );
}

const categoryIconKeys = <String>[
  'work',
  'computer',
  'trend',
  'gift',
  'diamond',
  'food',
  'car',
  'home',
  'repeat',
  'movie',
  'health',
  'bag',
  'school',
  'fitness',
  'more',
];
