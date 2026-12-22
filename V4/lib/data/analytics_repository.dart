import 'dart:math' as math;

import 'package:drift/drift.dart';

import '../database/app_database.dart';
import '../domain/analytics.dart';
import '../domain/finance.dart';

class AnalyticsRepository {
  final AppDatabase db;
  const AnalyticsRepository(this.db);

  Stream<AnalyticsSnapshot> watchSnapshot(
    AnalyticsFilter filter, {
    DateTime? now,
  }) {
    final trigger = db.customSelect(
      'SELECT 1 AS tick',
      readsFrom: {db.moneyTransactions, db.settingsRows},
    );
    return trigger.watch().asyncMap((_) => loadSnapshot(filter, now: now));
  }

  Stream<List<CategoryTotal>> watchBreakdown(
    AnalyticsFilter filter, {
    DateTime? now,
  }) {
    final end =
        filter.period.end.isBefore(
          FinancialRules.tomorrow(now ?? DateTime.now()),
        )
        ? filter.period.end
        : FinancialRules.tomorrow(now ?? DateTime.now());
    final variables = <Variable>[
      Variable<int>(filter.period.start.millisecondsSinceEpoch ~/ 1000),
      Variable<int>(end.millisecondsSinceEpoch ~/ 1000),
    ];
    var extra = '';
    if (filter.kind != null) {
      extra += ' AND t.type = ?';
      variables.add(Variable<String>(filter.kind!.name));
    }
    if (filter.categoryId != null) {
      extra += ' AND t.category_id = ?';
      variables.add(Variable<int>(filter.categoryId!));
    }
    final query = db.customSelect(
      '''
      SELECT c.id, c.name, c.type, c.icon, c.color, c.image_data, SUM(t.amount_in_cents) AS total
      FROM money_transactions t JOIN categories c ON c.id = t.category_id
      WHERE t.date >= ? AND t.date < ? $extra
      GROUP BY c.id ORDER BY total DESC, c.id
    ''',
      variables: variables,
      readsFrom: {db.moneyTransactions, db.categories},
    );
    return query.watch().map(
      (rows) => [
        for (final row in rows)
          CategoryTotal(
            CategoryInfo(
              id: row.read<int>('id'),
              name: row.read<String>('name'),
              kind: EntryKind.fromName(row.read<String>('type')),
              icon: row.read<String>('icon'),
              color: row.read<int>('color'),
              imageData: row.data['image_data'] as String?,
            ),
            row.read<int>('total'),
          ),
      ],
    );
  }

  Future<AnalyticsSnapshot> loadSnapshot(
    AnalyticsFilter filter, {
    DateTime? now,
  }) => db.transaction(() async {
    final tomorrow = FinancialRules.tomorrow(now ?? DateTime.now());
    final end = filter.period.end.isBefore(tomorrow)
        ? filter.period.end
        : tomorrow;
    final start = filter.period.start.isAfter(end) ? end : filter.period.start;
    final startSeconds = start.millisecondsSinceEpoch ~/ 1000;
    final endSeconds = end.millisecondsSinceEpoch ~/ 1000;
    final settings = await db.select(db.settingsRows).getSingle();
    final prior = await db
        .customSelect(
          "SELECT COALESCE(SUM(CASE WHEN type = 'income' THEN amount_in_cents ELSE -amount_in_cents END), 0) AS net FROM money_transactions WHERE date < ?",
          variables: [Variable<int>(startSeconds)],
        )
        .getSingle();
    final variables = <Variable>[
      Variable<int>(startSeconds),
      Variable<int>(endSeconds),
    ];
    var extra = '';
    if (filter.kind != null) {
      extra += ' AND type = ?';
      variables.add(Variable<String>(filter.kind!.name));
    }
    if (filter.categoryId != null) {
      extra += ' AND category_id = ?';
      variables.add(Variable<int>(filter.categoryId!));
    }
    final rows = await db.customSelect('''
          WITH ordered AS (
            SELECT date(date, 'unixepoch', 'localtime') AS day, type, amount_in_cents,
              SUM(CASE WHEN type = 'income' THEN amount_in_cents ELSE -amount_in_cents END)
                OVER (PARTITION BY date(date, 'unixepoch', 'localtime')
                      ORDER BY date, created_at, id ROWS UNBOUNDED PRECEDING) AS running
            FROM money_transactions WHERE date >= ? AND date < ? $extra
          )
          SELECT day,
            SUM(CASE WHEN type = 'income' THEN amount_in_cents ELSE 0 END) AS income,
            SUM(CASE WHEN type = 'expense' THEN amount_in_cents ELSE 0 END) AS expense,
            COUNT(*) AS count, MIN(running) AS low_offset, MAX(running) AS high_offset
          FROM ordered GROUP BY day ORDER BY day
        ''', variables: variables).get();
    return AnalyticsSnapshot(
      Period(start, end),
      settings.initialBalance + prior.read<int>('net'),
      [
        for (final row in rows)
          DailyMovement(
            DateTime.parse(row.read<String>('day')),
            row.read<int>('income'),
            row.read<int>('expense'),
            row.read<int>('count'),
            math.min(0, row.read<int>('low_offset')),
            math.max(0, row.read<int>('high_offset')),
          ),
      ],
    );
  });
}
