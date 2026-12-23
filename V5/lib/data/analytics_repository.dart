import 'package:drift/drift.dart';

import '../database/app_database.dart';
import '../domain/analytics.dart';
import '../domain/finance.dart';
import '../domain/money.dart';

class AnalyticsRepository {
  final AppDatabase db;
  final int walletId;
  const AnalyticsRepository(this.db, [this.walletId = 1]);

  Stream<AnalyticsSnapshot> watchSnapshot(
    AnalyticsFilter filter, {
    DateTime? now,
  }) => db
      .customSelect(
        'SELECT 1 AS tick',
        readsFrom: {db.moneyTransactions, db.wallets},
      )
      .watch()
      .asyncMap((_) => loadSnapshot(filter, now: now));

  Stream<List<CategoryTotal>> watchBreakdown(
    AnalyticsFilter filter, {
    DateTime? now,
  }) {
    final tomorrow = FinancialRules.tomorrow(now ?? DateTime.now());
    final end = filter.period.end.isBefore(tomorrow)
        ? filter.period.end
        : tomorrow;
    final variables = <Variable>[
      Variable<int>(walletId),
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
    return db
        .customSelect(
          '''
      SELECT c.id, c.name, c.type, c.icon, c.color, c.image_data,
        money_sum(COALESCE(t.amount_atoms, t.amount_in_cents)) AS total
      FROM money_transactions t JOIN categories c ON c.id = t.category_id
      WHERE t.wallet_id = ? AND t.date >= ? AND t.date < ? $extra
      GROUP BY c.id ORDER BY length(total) DESC, total DESC, c.id
    ''',
          variables: variables,
          readsFrom: {db.moneyTransactions, db.categories},
        )
        .watch()
        .map(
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
                row.read<String>('total'),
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
    final wallet = await (db.select(
      db.wallets,
    )..where((w) => w.id.equals(walletId))).getSingle();
    final prior = await db
        .customSelect(
          """SELECT money_sum(CASE WHEN type = 'income' THEN COALESCE(amount_atoms, amount_in_cents)
          ELSE money_neg(COALESCE(amount_atoms, amount_in_cents)) END) AS net
          FROM money_transactions WHERE wallet_id = ? AND date < ?""",
          variables: [Variable<int>(walletId), Variable<int>(startSeconds)],
        )
        .getSingle();
    final variables = <Variable>[
      Variable<int>(walletId),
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
          SELECT date(date, 'unixepoch', 'localtime') AS day, type,
            COALESCE(amount_atoms, amount_in_cents) AS amount,
            money_sum(CASE WHEN type = 'income' THEN COALESCE(amount_atoms, amount_in_cents)
              ELSE money_neg(COALESCE(amount_atoms, amount_in_cents)) END)
              OVER (PARTITION BY date(date, 'unixepoch', 'localtime')
                ORDER BY date, created_at, id ROWS UNBOUNDED PRECEDING) AS running
          FROM money_transactions WHERE wallet_id = ? AND date >= ? AND date < ? $extra
        )
        SELECT day, money_sum(CASE WHEN type = 'income' THEN amount ELSE '0' END) AS income,
          money_sum(CASE WHEN type = 'expense' THEN amount ELSE '0' END) AS expense,
          COUNT(*) AS count, money_min(running) AS low_offset, money_max(running) AS high_offset
        FROM ordered GROUP BY day ORDER BY day
      ''', variables: variables).get();
    return AnalyticsSnapshot(
      Period(start, end),
      Money(wallet.initialAtoms) + Money(prior.data['net'] ?? 0),
      [
        for (final row in rows)
          DailyMovement(
            DateTime.parse(row.read<String>('day')),
            row.read<String>('income'),
            row.read<String>('expense'),
            row.read<int>('count'),
            minMoney(Money.zero, Money(row.read<String>('low_offset'))),
            maxMoney(Money.zero, Money(row.read<String>('high_offset'))),
          ),
      ],
    );
  });
}
