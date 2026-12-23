import 'package:drift/drift.dart';

import '../database/app_database.dart';
import '../domain/analytics.dart';
import '../domain/money.dart';

class AlertRepository {
  final AppDatabase db;
  final int walletId;
  const AlertRepository(this.db, [this.walletId = 1]);

  Stream<AlertPreferences> watchPreferences() => db
      .select(db.alertSettings)
      .watchSingle()
      .map(
        (s) => AlertPreferences(
          budgets: s.budgets,
          increases: s.increases,
          due: s.due,
          goals: s.goals,
          unusual: s.unusual,
        ),
      );

  Future<void> savePreferences(AlertPreferences p) async {
    await (db.update(db.alertSettings)..where((s) => s.id.equals(1))).write(
      AlertSettingsCompanion(
        budgets: Value(p.budgets),
        increases: Value(p.increases),
        due: Value(p.due),
        goals: Value(p.goals),
        unusual: Value(p.unusual),
      ),
    );
  }

  Stream<List<FinancialAlert>> watchAlerts({DateTime? now}) => db
      .customSelect(
        'SELECT 1 AS tick',
        readsFrom: {
          db.alertSettings,
          db.alertReceipts,
          db.moneyTransactions,
          db.categories,
          db.budgetPlans,
          db.budgetLimits,
          db.financialGoals,
          db.recurringTransactions,
        },
      )
      .watch()
      .asyncMap((_) => loadAlerts(now: now));

  Future<void> markRead(Iterable<String> keys) async {
    final now = DateTime.now();
    await db.batch(
      (batch) => batch.insertAllOnConflictUpdate(db.alertReceipts, [
        for (final key in keys)
          AlertReceiptsCompanion.insert(key: key, readAt: now),
      ]),
    );
  }

  Future<List<FinancialAlert>> loadAlerts({
    DateTime? now,
  }) => db.transaction(() async {
    final today = calendarDay(now ?? DateTime.now());
    int stamp(DateTime date) => date.millisecondsSinceEpoch ~/ 1000;
    final settings = await db.select(db.alertSettings).getSingle();
    final wallet = await (db.select(
      db.wallets,
    )..where((w) => w.id.equals(walletId))).getSingle();
    final asset = Currencies.get(wallet.currency);
    final unusualThreshold = asset.kind == AssetKind.crypto
        ? BigInt.from(10).pow(asset.precision - 3).toString()
        : (BigInt.from(10).pow(asset.precision) * BigInt.from(10)).toString();
    final receipts = (await db.select(db.alertReceipts).get())
        .map((r) => r.key)
        .toSet();
    final alerts = <FinancialAlert>[];
    void add(
      String key,
      FinancialAlertKind kind,
      String title,
      String message,
      String route,
    ) {
      alerts.add(
        FinancialAlert(
          key,
          kind,
          title,
          message,
          route,
          receipts.contains(key),
        ),
      );
    }

    if (settings.budgets) {
      final rows = await db
          .customSelect(
            '''
        SELECT p.id AS plan_id, p.name AS plan, l.id AS limit_id, c.name AS category,
          COALESCE(l.limit_atoms, l.limit_in_cents) AS lim, money_sum(COALESCE(t.amount_atoms, t.amount_in_cents)) AS spent
        FROM budget_plans p JOIN budget_limits l ON l.plan_id = p.id
        JOIN categories c ON c.id = l.category_id
        LEFT JOIN money_transactions t ON t.category_id = c.id AND t.type = 'expense'
          AND t.date >= p.start_date AND t.date < p.end_date AND t.date < ?
        WHERE p.start_date <= ? AND p.end_date > ? AND p.wallet_id = ?
        GROUP BY l.id HAVING money_cmp(spent, lim) > 0
      ''',
            variables: [
              Variable<int>(stamp(calendarDay(today, 1))),
              Variable<int>(stamp(today)),
              Variable<int>(stamp(today)),
              Variable<int>(walletId),
            ],
          )
          .get();
      for (final row in rows) {
        add(
          'budget:${row.read<int>('limit_id')}',
          FinancialAlertKind.budget,
          'Limite ultrapassado',
          '${row.read<String>('category')} · ${row.read<String>('plan')}',
          '/budgets/${row.read<int>('plan_id')}',
        );
      }
    }
    final recentStart = calendarDay(today, -29);
    final priorStart = calendarDay(today, -59);
    if (settings.increases) {
      final rows = await db
          .customSelect(
            '''
        SELECT c.id, c.name,
          money_sum(CASE WHEN t.date >= ? THEN COALESCE(t.amount_atoms, t.amount_in_cents) ELSE '0' END) AS current_total,
          money_sum(CASE WHEN t.date < ? THEN COALESCE(t.amount_atoms, t.amount_in_cents) ELSE '0' END) AS prior_total
        FROM money_transactions t JOIN categories c ON c.id = t.category_id
        WHERE t.type = 'expense' AND t.date >= ? AND t.date < ? AND t.wallet_id = ?
        GROUP BY c.id
      ''',
            variables: [
              Variable<int>(stamp(recentStart)),
              Variable<int>(stamp(recentStart)),
              Variable<int>(stamp(priorStart)),
              Variable<int>(stamp(calendarDay(today, 1))),
              Variable<int>(walletId),
            ],
          )
          .get();
      for (final row in rows) {
        final prior = Money(row.read<String>('prior_total')),
            current = Money(row.read<String>('current_total'));
        if (prior > 0 && current * 2 >= prior * 3) {
          add(
            'increase:${row.read<int>('id')}:${today.year}-${today.month}',
            FinancialAlertKind.increase,
            'Aumento de despesas',
            '${row.read<String>('name')} cresceu pelo menos 50% nos últimos 30 dias.',
            '/analysis/categories',
          );
        }
      }
    }
    if (settings.due) {
      final rows =
          await (db.select(db.moneyTransactions)
                ..where(
                  (t) =>
                      t.walletId.equals(walletId) &
                      t.type.equals('expense') &
                      t.date.isBiggerOrEqualValue(calendarDay(today, 1)) &
                      t.date.isSmallerThanValue(calendarDay(today, 8)),
                )
                ..limit(50))
              .get();
      for (final row in rows) {
        add(
          'due:entry:${row.id}',
          FinancialAlertKind.due,
          'Despesa prevista',
          row.title,
          '/entry/${row.id}',
        );
      }
      final rules =
          await (db.select(db.recurringTransactions)
                ..where(
                  (r) =>
                      r.walletId.equals(walletId) &
                      r.isActive.equals(true) &
                      r.type.equals('expense') &
                      r.nextExecutionDate.isBiggerThanValue(today) &
                      r.nextExecutionDate.isSmallerThanValue(
                        calendarDay(today, 8),
                      ),
                )
                ..limit(50))
              .get();
      for (final rule in rules) {
        add(
          'due:rule:${rule.id}:${stamp(rule.nextExecutionDate)}',
          FinancialAlertKind.due,
          'Recorrência próxima',
          rule.title,
          '/recurring',
        );
      }
    }
    if (settings.goals) {
      final goals =
          (await (db.select(
            db.financialGoals,
          )..where((g) => g.walletId.equals(walletId))).get()).where(
            (g) =>
                Money(g.currentAtoms ?? g.currentAmountInCents) >=
                Money(g.targetAtoms ?? g.targetAmountInCents),
          );
      for (final goal in goals) {
        add(
          'goal:${goal.id}:${goal.targetAtoms ?? goal.targetAmountInCents}',
          FinancialAlertKind.goal,
          'Meta alcançada',
          goal.name,
          '/goals/${goal.id}',
        );
      }
    }
    if (settings.unusual) {
      final recent = calendarDay(today, -6);
      final baseline = calendarDay(recent, -30);
      final rows = await db
          .customSelect(
            '''
        WITH baseline AS (
          SELECT category_id, money_sum(COALESCE(amount_atoms, amount_in_cents)) AS total, COUNT(*) AS n
          FROM money_transactions WHERE type = 'expense' AND date >= ? AND date < ? AND wallet_id = ?
          GROUP BY category_id HAVING COUNT(*) >= 3
        )
        SELECT t.id, t.title FROM money_transactions t JOIN baseline b ON b.category_id = t.category_id
        WHERE t.type = 'expense' AND t.date >= ? AND t.date < ? AND t.wallet_id = ?
          AND money_mul_cmp(COALESCE(t.amount_atoms, t.amount_in_cents), b.n, b.total, 2) >= 0
          AND money_cmp(COALESCE(t.amount_atoms, t.amount_in_cents), ?) >= 0
        ORDER BY t.date DESC LIMIT 50
      ''',
            variables: [
              Variable<int>(stamp(baseline)),
              Variable<int>(stamp(recent)),
              Variable<int>(walletId),
              Variable<int>(stamp(recent)),
              Variable<int>(stamp(calendarDay(today, 1))),
              Variable<int>(walletId),
              Variable<String>(unusualThreshold),
            ],
          )
          .get();
      for (final row in rows) {
        add(
          'unusual:${row.read<int>('id')}',
          FinancialAlertKind.unusual,
          'Despesa fora do padrão',
          '${row.read<String>('title')} vale pelo menos o dobro da média anterior da categoria.',
          '/entry/${row.read<int>('id')}',
        );
      }
    }
    return alerts;
  });
}
