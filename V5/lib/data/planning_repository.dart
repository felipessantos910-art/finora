import 'package:drift/drift.dart';

import '../database/app_database.dart';
import '../domain/finance.dart';
import '../domain/planning.dart';
import '../domain/money.dart';
import 'finance_repository.dart';

class PlanningRepository {
  final AppDatabase db;
  Future<void>? _processing;
  final int walletId;
  PlanningRepository(this.db, [this.walletId = 1]);

  static BudgetPlanInfo _plan(BudgetPlanRow row) =>
      BudgetPlanInfo(row.id, row.name, row.startDate, row.endDate);
  static GoalInfo _goal(FinancialGoalRow row) => GoalInfo(
    row.id,
    row.name,
    row.targetAtoms ?? row.targetAmountInCents,
    row.currentAtoms ?? row.currentAmountInCents,
    row.targetDate,
    row.description,
  );

  Stream<List<BudgetPlanInfo>> watchBudgets() =>
      (db.select(db.budgetPlans)
            ..where((p) => p.walletId.equals(walletId))
            ..orderBy([(p) => OrderingTerm.desc(p.startDate)]))
          .watch()
          .map((rows) => rows.map(_plan).toList());

  Stream<BudgetPlanInfo?> watchBudget(int id) =>
      (db.select(db.budgetPlans)
            ..where((p) => p.id.equals(id) & p.walletId.equals(walletId)))
          .watchSingleOrNull()
          .map((row) => row == null ? null : _plan(row));

  Stream<List<BudgetLine>> watchBudgetLines(int id, {DateTime? now}) {
    final tomorrow = FinancialRules.tomorrow(now ?? DateTime.now());
    final query = db.customSelect(
      '''SELECT c.id, c.name, c.type, c.icon, c.color, l.limit_in_cents, l.limit_atoms,
                money_sum(COALESCE(t.amount_atoms, t.amount_in_cents)) AS spent
         FROM budget_limits l JOIN categories c ON c.id = l.category_id
         JOIN budget_plans p ON p.id = l.plan_id
         LEFT JOIN money_transactions t ON t.category_id = c.id
           AND t.type = 'expense' AND t.date >= p.start_date
           AND t.date < p.end_date AND t.date < ?
         WHERE l.plan_id = ? AND p.wallet_id = ? GROUP BY l.id ORDER BY c.name''',
      variables: [
        Variable<int>(tomorrow.millisecondsSinceEpoch ~/ 1000),
        Variable<int>(id),
        Variable<int>(walletId),
      ],
      readsFrom: {
        db.budgetLimits,
        db.budgetPlans,
        db.categories,
        db.moneyTransactions,
      },
    );
    return query.watch().map(
      (rows) => [
        for (final row in rows)
          BudgetLine(
            CategoryInfo(
              id: row.read<int>('id'),
              name: row.read<String>('name'),
              kind: EntryKind.fromName(row.read<String>('type')),
              icon: row.read<String>('icon'),
              color: row.read<int>('color'),
            ),
            row.data['limit_atoms'] ?? row.read<int>('limit_in_cents'),
            row.data['spent'] ?? 0,
          ),
      ],
    );
  }

  Future<int> saveBudget({
    int? id,
    required String name,
    required DateTime start,
    required DateTime end,
    required Map<int, Object> limits,
  }) async {
    if (name.trim().isEmpty ||
        !end.isAfter(start) ||
        limits.isEmpty ||
        limits.values.any((n) => Money(n) <= 0 || Money(n) > Money.max)) {
      throw ArgumentError('Orçamento inválido.');
    }
    return db.transaction(() async {
      final cats =
          await (db.select(db.categories)..where(
                (c) => c.id.isIn(limits.keys) & c.walletId.equals(walletId),
              ))
              .get();
      if (cats.length != limits.length ||
          cats.any((c) => c.type != 'expense')) {
        throw ArgumentError('Selecione categorias de saída.');
      }
      final now = DateTime.now();
      int planId;
      if (id == null) {
        planId = await db
            .into(db.budgetPlans)
            .insert(
              BudgetPlansCompanion.insert(
                walletId: Value(walletId),
                name: name.trim(),
                startDate: start,
                endDate: end,
                createdAt: now,
                updatedAt: now,
              ),
            );
      } else {
        final changed =
            await (db.update(db.budgetPlans)
                  ..where((p) => p.id.equals(id) & p.walletId.equals(walletId)))
                .write(
                  BudgetPlansCompanion(
                    name: Value(name.trim()),
                    startDate: Value(start),
                    endDate: Value(end),
                    updatedAt: Value(now),
                  ),
                );
        if (changed != 1) throw StateError('Orçamento não encontrado.');
        await (db.delete(
          db.budgetLimits,
        )..where((l) => l.planId.equals(id))).go();
        planId = id;
      }
      await db.batch(
        (batch) => batch.insertAll(db.budgetLimits, [
          for (final entry in limits.entries)
            BudgetLimitsCompanion.insert(
              planId: planId,
              categoryId: entry.key,
              limitInCents: Money(entry.value).legacy,
              limitAtoms: Value(Money(entry.value).text),
            ),
        ]),
      );
      return planId;
    });
  }

  Future<void> deleteBudget(int id) => db.transaction(() async {
    final plan = await (db.select(
      db.budgetPlans,
    )..where((p) => p.id.equals(id) & p.walletId.equals(walletId))).getSingle();
    await (db.delete(db.budgetLimits)..where((l) => l.planId.equals(id))).go();
    await (db.delete(
      db.budgetPlans,
    )..where((p) => p.id.equals(id) & p.walletId.equals(walletId))).go();
    if (plan.legacyBudgetId != null) {
      await (db.delete(
        db.budgets,
      )..where((b) => b.id.equals(plan.legacyBudgetId!))).go();
    }
  });

  Stream<List<GoalInfo>> watchGoals() =>
      (db.select(db.financialGoals)
            ..where((g) => g.walletId.equals(walletId))
            ..orderBy([(g) => OrderingTerm.desc(g.createdAt)]))
          .watch()
          .map((rows) => rows.map(_goal).toList());
  Stream<GoalInfo?> watchGoal(int id) =>
      (db.select(db.financialGoals)
            ..where((g) => g.id.equals(id) & g.walletId.equals(walletId)))
          .watchSingleOrNull()
          .map((g) => g == null ? null : _goal(g));
  Stream<List<ContributionInfo>> watchContributions(int id) {
    final query =
        db.select(db.goalContributions).join([
            innerJoin(
              db.financialGoals,
              db.financialGoals.id.equalsExp(db.goalContributions.goalId),
            ),
          ])
          ..where(
            db.goalContributions.goalId.equals(id) &
                db.financialGoals.walletId.equals(walletId),
          )
          ..orderBy([
            OrderingTerm.desc(db.goalContributions.date),
            OrderingTerm.desc(db.goalContributions.id),
          ]);
    return query.watch().map(
      (rows) => [
        for (final row in rows)
          ContributionInfo(
            row.readTable(db.goalContributions).id,
            row.readTable(db.goalContributions).amountAtoms ??
                row.readTable(db.goalContributions).amountInCents,
            row.readTable(db.goalContributions).date,
            row.readTable(db.goalContributions).note,
          ),
      ],
    );
  }

  Future<int> saveGoal({
    int? id,
    required String name,
    required Object target,
    DateTime? targetDate,
    String? description,
  }) async {
    final value = Money(target);
    if (name.trim().isEmpty || value <= 0 || value > Money.max) {
      throw ArgumentError('Meta inválida.');
    }
    final now = DateTime.now();
    if (id == null) {
      return db
          .into(db.financialGoals)
          .insert(
            FinancialGoalsCompanion.insert(
              walletId: Value(walletId),
              name: name.trim(),
              targetAmountInCents: value.legacy,
              targetAtoms: Value(value.text),
              currentAtoms: const Value('0'),
              currentAmountInCents: 0,
              targetDate: Value(targetDate),
              description: Value(description?.trim()),
              createdAt: now,
              updatedAt: now,
            ),
          );
    }
    final changed =
        await (db.update(
          db.financialGoals,
        )..where((g) => g.id.equals(id) & g.walletId.equals(walletId))).write(
          FinancialGoalsCompanion(
            name: Value(name.trim()),
            targetAmountInCents: Value(value.legacy),
            targetAtoms: Value(value.text),
            targetDate: Value(targetDate),
            description: Value(description?.trim()),
            updatedAt: Value(now),
          ),
        );
    if (changed != 1) throw StateError('Meta não encontrada.');
    return id;
  }

  Future<void> addContribution(
    int goalId,
    Object amount,
    DateTime date, {
    String? note,
  }) => db.transaction(() async {
    final value = Money(amount);
    if (value <= 0 || value > Money.max) {
      throw ArgumentError('Aporte inválido.');
    }
    final goal =
        await (db.select(db.financialGoals)
              ..where((g) => g.id.equals(goalId) & g.walletId.equals(walletId)))
            .getSingle();
    final current =
        Money(goal.currentAtoms ?? goal.currentAmountInCents) + value;
    if (current > Money.max) {
      throw ArgumentError('Valor acumulado excede o limite.');
    }
    await db
        .into(db.goalContributions)
        .insert(
          GoalContributionsCompanion.insert(
            goalId: goalId,
            amountInCents: value.legacy,
            amountAtoms: Value(value.text),
            date: RecurrenceCalendar.day(date),
            note: Value(note?.trim()),
          ),
        );
    await (db.update(
      db.financialGoals,
    )..where((g) => g.id.equals(goalId) & g.walletId.equals(walletId))).write(
      FinancialGoalsCompanion(
        currentAmountInCents: Value(current.legacy),
        currentAtoms: Value(current.text),
        updatedAt: Value(DateTime.now()),
      ),
    );
  });

  Future<void> deleteContribution(int id) => db.transaction(() async {
    final contribution = await (db.select(
      db.goalContributions,
    )..where((c) => c.id.equals(id))).getSingle();
    final goal =
        await (db.select(db.financialGoals)..where(
              (g) =>
                  g.id.equals(contribution.goalId) &
                  g.walletId.equals(walletId),
            ))
            .getSingle();
    final current =
        Money(goal.currentAtoms ?? goal.currentAmountInCents) -
        Money(contribution.amountAtoms ?? contribution.amountInCents);
    if (current < 0) throw StateError('Aporte inconsistente.');
    await (db.delete(db.goalContributions)..where((c) => c.id.equals(id))).go();
    await (db.update(
      db.financialGoals,
    )..where((g) => g.id.equals(goal.id))).write(
      FinancialGoalsCompanion(
        currentAmountInCents: Value(current.legacy),
        currentAtoms: Value(current.text),
        updatedAt: Value(DateTime.now()),
      ),
    );
  });

  Future<void> deleteGoal(int id) => db.transaction(() async {
    await (db.select(
      db.financialGoals,
    )..where((g) => g.id.equals(id) & g.walletId.equals(walletId))).getSingle();
    await (db.delete(
      db.goalContributions,
    )..where((c) => c.goalId.equals(id))).go();
    await (db.delete(
      db.financialGoals,
    )..where((g) => g.id.equals(id) & g.walletId.equals(walletId))).go();
  });

  Stream<List<RecurringInfo>> watchRecurring() {
    final query =
        db.select(db.recurringTransactions).join([
            innerJoin(
              db.categories,
              db.categories.id.equalsExp(db.recurringTransactions.categoryId),
            ),
          ])
          ..where(db.recurringTransactions.walletId.equals(walletId))
          ..orderBy([
            OrderingTerm.asc(db.recurringTransactions.nextExecutionDate),
          ]);
    return query.watch().map(
      (rows) => [
        for (final row in rows)
          _recurring(
            row.readTable(db.recurringTransactions),
            row.readTable(db.categories),
          ),
      ],
    );
  }

  RecurringInfo _recurring(RecurringTransactionRow row, CategoryRow cat) =>
      RecurringInfo(
        row.id,
        row.title,
        row.amountAtoms ?? row.amountInCents,
        EntryKind.fromName(row.type),
        FinanceRepository.categoryFrom(cat),
        RepeatFrequency.tryParse(row.frequency),
        row.startDate,
        row.nextExecutionDate,
        row.endDate,
        row.isActive,
      );

  Future<int> saveRecurring({
    int? id,
    required String title,
    required Object amount,
    required EntryKind kind,
    required int categoryId,
    required RepeatFrequency frequency,
    required DateTime start,
    DateTime? end,
  }) async {
    final value = Money(amount);
    if (title.trim().isEmpty ||
        value <= 0 ||
        value > Money.max ||
        (end != null &&
            RecurrenceCalendar.day(end)
                .isBefore(RecurrenceCalendar.day(start)))) {
      throw ArgumentError('Recorrência inválida.');
    }
    final cat =
        await (db.select(db.categories)..where(
              (c) => c.id.equals(categoryId) & c.walletId.equals(walletId),
            ))
            .getSingle();
    if (cat.type != kind.name) throw ArgumentError('Categoria incompatível.');
    if (id == null) {
      return db
          .into(db.recurringTransactions)
          .insert(
            RecurringTransactionsCompanion.insert(
              walletId: Value(walletId),
              title: title.trim(),
              amountInCents: value.legacy,
              amountAtoms: Value(value.text),
              type: kind.name,
              categoryId: categoryId,
              frequency: frequency.name,
              startDate: RecurrenceCalendar.day(start),
              nextExecutionDate: RecurrenceCalendar.day(start),
              endDate: Value(end == null ? null : RecurrenceCalendar.day(end)),
              createdAt: DateTime.now(),
            ),
          );
    }
    final changed =
        await (db.update(
          db.recurringTransactions,
        )..where((r) => r.id.equals(id) & r.walletId.equals(walletId))).write(
          RecurringTransactionsCompanion(
            title: Value(title.trim()),
            amountInCents: Value(value.legacy),
            amountAtoms: Value(value.text),
            type: Value(kind.name),
            categoryId: Value(categoryId),
            frequency: Value(frequency.name),
            endDate: Value(end == null ? null : RecurrenceCalendar.day(end)),
          ),
        );
    if (changed != 1) throw StateError('Recorrência não encontrada.');
    return id;
  }

  Future<void> setRecurringActive(int id, bool active, {DateTime? now}) =>
      db.transaction(() async {
        final rule =
            await (db.select(db.recurringTransactions)
                  ..where((r) => r.id.equals(id) & r.walletId.equals(walletId)))
                .getSingle();
        var next = RecurrenceCalendar.day(rule.nextExecutionDate);
        if (active && !rule.isActive) {
          final frequency = RepeatFrequency.tryParse(rule.frequency);
          if (frequency == null) throw StateError('Frequência inválida.');
          final today = RecurrenceCalendar.day(now ?? DateTime.now());
          final end = rule.endDate == null
              ? null
              : RecurrenceCalendar.day(rule.endDate!);
          while (next.isBefore(today) && (end == null || !next.isAfter(end))) {
            next = RecurrenceCalendar.next(next, rule.startDate, frequency);
          }
          if (end != null && next.isAfter(end)) {
            throw StateError('A data final da recorrência já passou.');
          }
        }
        await (db.update(
          db.recurringTransactions,
        )..where((r) => r.id.equals(id) & r.walletId.equals(walletId))).write(
          RecurringTransactionsCompanion(
            isActive: Value(active),
            nextExecutionDate: Value(next),
          ),
        );
      });

  Future<void> deleteRecurring(int id) => db.transaction(() async {
    await (db.select(
      db.recurringTransactions,
    )..where((r) => r.id.equals(id) & r.walletId.equals(walletId))).getSingle();
    await (db.update(
      db.moneyTransactions,
    )..where((t) => t.recurringId.equals(id))).write(
      const MoneyTransactionsCompanion(
        recurringId: Value(null),
        isRecurring: Value(false),
      ),
    );
    await (db.delete(
      db.recurringTransactions,
    )..where((r) => r.id.equals(id) & r.walletId.equals(walletId))).go();
  });

  Future<void> processDue({DateTime? now}) {
    if (_processing != null) return _processing!;
    final future = _processDue(now ?? DateTime.now());
    _processing = future;
    return future.whenComplete(() => _processing = null);
  }

  Future<void> _processDue(DateTime now) => db.transaction(() async {
    final tomorrow = FinancialRules.tomorrow(now);
    final due =
        await (db.select(db.recurringTransactions)..where(
              (r) =>
                  r.walletId.equals(walletId) &
                  r.isActive.equals(true) &
                  r.nextExecutionDate.isSmallerThanValue(tomorrow),
            ))
            .get();
    for (final rule in due) {
      final frequency = RepeatFrequency.tryParse(rule.frequency);
      if (frequency == null) continue;
      var next = RecurrenceCalendar.day(rule.nextExecutionDate);
      var active = true;
      for (var count = 0; count < 500 && next.isBefore(tomorrow); count++) {
        if (rule.endDate != null &&
            next.isAfter(RecurrenceCalendar.day(rule.endDate!))) {
          active = false;
          break;
        }
        final existing =
            await (db.select(db.moneyTransactions)..where(
                  (t) => t.recurringId.equals(rule.id) & t.date.equals(next),
                ))
                .getSingleOrNull();
        if (existing == null) {
          await db
              .into(db.moneyTransactions)
              .insert(
                MoneyTransactionsCompanion.insert(
                  title: rule.title,
                  walletId: Value(walletId),
                  amountAtoms: Value(rule.amountAtoms),
                  amountInCents: rule.amountInCents,
                  type: rule.type,
                  categoryId: rule.categoryId,
                  date: next,
                  createdAt: now,
                  updatedAt: now,
                  isRecurring: const Value(true),
                  recurringId: Value(rule.id),
                ),
              );
        }
        next = RecurrenceCalendar.next(next, rule.startDate, frequency);
      }
      if (rule.endDate != null &&
          next.isAfter(RecurrenceCalendar.day(rule.endDate!))) {
        active = false;
      }
      await (db.update(
        db.recurringTransactions,
      )..where((r) => r.id.equals(rule.id))).write(
        RecurringTransactionsCompanion(
          nextExecutionDate: Value(next),
          isActive: Value(active),
        ),
      );
    }
  });

  Future<int> saveCategory({
    int? id,
    required String name,
    required EntryKind kind,
    required String icon,
    required int color,
    Value<String?> imageData = const Value.absent(),
  }) async {
    if (name.trim().isEmpty ||
        !categoryIconKeys.contains(icon) ||
        color < 0 ||
        color > 5) {
      throw ArgumentError('Categoria inválida.');
    }
    final rows =
        await (db.select(db.categories)..where(
              (c) => c.type.equals(kind.name) & c.walletId.equals(walletId),
            ))
            .get();
    if (rows.any(
      (c) =>
          c.id != id &&
          c.name.trim().toLowerCase() == name.trim().toLowerCase(),
    )) {
      throw ArgumentError('Já existe uma categoria com esse nome.');
    }
    if (id == null) {
      return db
          .into(db.categories)
          .insert(
            CategoriesCompanion.insert(
              walletId: Value(walletId),
              name: name.trim(),
              type: kind.name,
              icon: icon,
              color: color,
              imageData: imageData,
              isDefault: const Value(false),
              createdAt: DateTime.now(),
            ),
          );
    }
    final changed =
        await (db.update(db.categories)..where(
              (c) =>
                  c.id.equals(id) &
                  c.type.equals(kind.name) &
                  c.walletId.equals(walletId),
            ))
            .write(
              CategoriesCompanion(
                name: Value(name.trim()),
                icon: Value(icon),
                color: Value(color),
                imageData: imageData,
              ),
            );
    if (changed != 1) throw StateError('Categoria não encontrada.');
    return id;
  }

  Future<void> deleteCategory(int id) => db.transaction(() async {
    final category = await (db.select(
      db.categories,
    )..where((c) => c.id.equals(id) & c.walletId.equals(walletId))).getSingle();
    final sameKind =
        await (db.select(db.categories)..where(
              (c) => c.type.equals(category.type) & c.walletId.equals(walletId),
            ))
            .get();
    if (sameKind.length <= 1) {
      throw StateError('Mantenha ao menos uma categoria de cada tipo.');
    }
    final used = await (db.select(
      db.moneyTransactions,
    )..where((t) => t.categoryId.equals(id))).get();
    final recurring = await (db.select(
      db.recurringTransactions,
    )..where((r) => r.categoryId.equals(id))).get();
    final limits = await (db.select(
      db.budgetLimits,
    )..where((l) => l.categoryId.equals(id))).get();
    final legacy = await (db.select(
      db.budgets,
    )..where((b) => b.categoryId.equals(id))).get();
    if (used.isNotEmpty ||
        recurring.isNotEmpty ||
        limits.isNotEmpty ||
        legacy.isNotEmpty) {
      throw StateError('A categoria está em uso.');
    }
    await (db.delete(db.categories)..where((c) => c.id.equals(id))).go();
  });
}
