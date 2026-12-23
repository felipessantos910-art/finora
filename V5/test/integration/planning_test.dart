import 'package:finora/domain/money.dart';
import 'package:finora/database/money_sql.dart';

import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:finora/database/app_database.dart';
import 'package:finora/data/finance_repository.dart';
import 'package:finora/data/planning_repository.dart';
import 'package:finora/domain/finance.dart';
import 'package:finora/domain/planning.dart';
import 'package:finora/services/backup_service.dart';

void main() {
  setUpAll(
    () => drift.driftRuntimeOptions.dontWarnAboutMultipleDatabases = true,
  );
  late AppDatabase db;
  late FinanceRepository finance;
  late PlanningRepository planning;
  late List<CategoryInfo> categories;
  setUp(() async {
    db = AppDatabase(NativeDatabase.memory(setup: registerMoneyFunctions));
    finance = FinanceRepository(db);
    planning = PlanningRepository(db);
    categories = await finance.watchCategories().first;
  });
  tearDown(() async => db.close());

  test(
    'calendário preserva a data original em meses curtos e anos bissextos',
    () {
      final anchor = DateTime(2024, 1, 31);
      final feb = RecurrenceCalendar.next(
        anchor,
        anchor,
        RepeatFrequency.monthly,
      );
      expect(feb, DateTime(2024, 2, 29));
      expect(
        RecurrenceCalendar.next(feb, anchor, RepeatFrequency.monthly),
        DateTime(2024, 3, 31),
      );
      final leap = DateTime(2024, 2, 29);
      expect(
        RecurrenceCalendar.next(leap, leap, RepeatFrequency.yearly),
        DateTime(2025, 2, 28),
      );
      expect(
        RecurrenceCalendar.next(
          DateTime(2027, 2, 28),
          leap,
          RepeatFrequency.yearly,
        ),
        DateTime(2028, 2, 29),
      );
      expect(
        RecurrenceCalendar.next(
          DateTime(2026, 12, 28),
          DateTime(2026, 12, 28),
          RepeatFrequency.weekly,
        ),
        DateTime(2027, 1, 4),
      );
    },
  );

  test(
    'orçamento considera apenas despesas realizadas dentro do período',
    () async {
      final category = categories.firstWhere(
        (c) => c.kind == EntryKind.expense,
      );
      final plan = await planning.saveBudget(
        name: 'Dezembro',
        start: DateTime(2026, 12),
        end: DateTime(2027, 1),
        limits: {category.id: 10000},
      );
      for (final entry in [
        ('Anterior', 100, DateTime(2026, 11, 30)),
        ('Realizada', 2500, DateTime(2026, 12, 15)),
        ('Futura', 1500, DateTime(2026, 12, 25)),
        ('Fora', 900, DateTime(2027, 1, 1)),
      ]) {
        await finance.saveEntry(
          title: entry.$1,
          amount: entry.$2,
          kind: EntryKind.expense,
          categoryId: category.id,
          date: entry.$3,
        );
      }
      final line =
          (await planning
                  .watchBudgetLines(plan, now: DateTime(2026, 12, 20))
                  .first)
              .single;
      expect(line.spent, Money(2500));
      expect(line.limit, Money(10000));
      await planning.saveBudget(
        id: plan,
        name: 'Revisado',
        start: DateTime(2026, 12),
        end: DateTime(2027, 1),
        limits: {category.id: 12000},
      );
      expect(
        (await planning.watchBudgetLines(plan).first).single.limit,
        Money(12000),
      );
      await planning.deleteBudget(plan);
      expect(await planning.watchBudgets().first, isEmpty);
    },
  );

  test('metas registram e removem aportes sem alterar o saldo', () async {
    final goal = await planning.saveGoal(name: 'Reserva', target: 10000);
    await planning.addContribution(
      goal,
      2500,
      DateTime(2026, 12, 20),
      note: 'Primeiro',
    );
    expect((await planning.watchGoal(goal).first)!.current, Money(2500));
    expect(await db.select(db.moneyTransactions).get(), isEmpty);
    final contribution = (await planning.watchContributions(goal).first).single;
    await planning.deleteContribution(contribution.id);
    expect((await planning.watchGoal(goal).first)!.current, Money(0));
    await planning.deleteGoal(goal);
    expect(await planning.watchGoals().first, isEmpty);
  });

  test('recorrências geram uma vez por data e respeitam o fim', () async {
    final category = categories.firstWhere((c) => c.kind == EntryKind.expense);
    final rule = await planning.saveRecurring(
      title: 'Mensalidade',
      amount: 3500,
      kind: EntryKind.expense,
      categoryId: category.id,
      frequency: RepeatFrequency.monthly,
      start: DateTime(2024, 1, 31),
      end: DateTime(2024, 3, 31),
    );
    await planning.processDue(now: DateTime(2024, 3, 31, 12));
    await planning.processDue(now: DateTime(2024, 3, 31, 12));
    final entries = await db.select(db.moneyTransactions).get();
    expect(entries.map((e) => e.date).toSet(), {
      DateTime(2024, 1, 31),
      DateTime(2024, 2, 29),
      DateTime(2024, 3, 31),
    });
    expect((await planning.watchRecurring().first).single.active, false);
    await planning.deleteRecurring(rule);
    expect(
      (await db.select(db.moneyTransactions).get()).every(
        (e) => e.recurringId == null,
      ),
      true,
    );
  });

  test('reativação ignora o período pausado', () async {
    final category = categories.firstWhere((c) => c.kind == EntryKind.expense);
    final rule = await planning.saveRecurring(
      title: 'Assinatura',
      amount: 1000,
      kind: EntryKind.expense,
      categoryId: category.id,
      frequency: RepeatFrequency.monthly,
      start: DateTime(2026, 1, 15),
    );
    await planning.setRecurringActive(rule, false);
    await planning.setRecurringActive(rule, true, now: DateTime(2026, 4, 10));
    await planning.processDue(now: DateTime(2026, 4, 15));
    final entries = await db.select(db.moneyTransactions).get();
    expect(entries.single.date, DateTime(2026, 4, 15));
  });

  test(
    'categorias personalizadas respeitam referências e preferências persistem',
    () async {
      final id = await planning.saveCategory(
        name: 'Pets',
        kind: EntryKind.expense,
        icon: 'health',
        color: 2,
      );
      await expectLater(
        planning.saveCategory(
          name: 'pets',
          kind: EntryKind.expense,
          icon: 'more',
          color: 0,
        ),
        throwsArgumentError,
      );
      await finance.saveEntry(
        title: 'Consulta',
        amount: 1500,
        kind: EntryKind.expense,
        categoryId: id,
        date: DateTime(2026, 12, 20),
      );
      await expectLater(planning.deleteCategory(id), throwsStateError);
      await planning.saveCategory(
        id: id,
        name: 'Animais',
        kind: EntryKind.expense,
        icon: 'health',
        color: 4,
      );
      expect(
        (await finance.watchCategories().first)
            .singleWhere((c) => c.id == id)
            .name,
        'Animais',
      );
      await finance.savePreferences(
        Preferences(
          accentIndex: 3,
          showChart: false,
          showRecent: false,
          showPlanning: false,
        ),
      );
      final prefs = await finance.getPreferences();
      expect(prefs.accentIndex, 3);
      expect(prefs.showChart || prefs.showRecent || prefs.showPlanning, false);
    },
  );

  test('backup V2 restaura planejamento e aceita backup V1', () async {
    final category = categories.firstWhere((c) => c.kind == EntryKind.expense);
    await planning.saveBudget(
      name: 'Limite',
      start: DateTime(2026, 12),
      end: DateTime(2027, 1),
      limits: {category.id: 20000},
    );
    final goal = await planning.saveGoal(name: 'Viagem', target: 50000);
    await planning.addContribution(goal, 5000, DateTime(2026, 12, 20));
    final service = BackupService(db);
    final bytes = await service.exportBytes();
    await service.restore(service.validate(bytes));
    expect((await planning.watchBudgets().first).single.name, 'Limite');
    expect((await planning.watchGoal(goal).first)!.current, Money(5000));
    final legacy = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    legacy['version'] = 1;
    legacy.remove('plans');
    legacy.remove('limits');
    legacy.remove('contributions');
    final settings = legacy['settings'] as Map<String, dynamic>;
    for (final key in [
      'accentIndex',
      'showChart',
      'showRecent',
      'showPlanning',
    ]) {
      settings.remove(key);
    }
    final time = DateTime(2026, 12, 20).millisecondsSinceEpoch;
    legacy['budgets'] = [
      {
        'id': 9,
        'categoryId': category.id,
        'monthlyLimitInCents': 30000,
        'month': 12,
        'year': 2026,
        'createdAt': time,
        'updatedAt': time,
      },
    ];
    await service.restore(service.validate(utf8.encode(jsonEncode(legacy))));
    expect((await planning.watchBudgets().first).single.name, category.name);
    expect(
      (await planning
              .watchBudgetLines((await planning.watchBudgets().first).single.id)
              .first)
          .single
          .limit,
      Money(30000),
    );
  });

  test('migração de arquivo V1 mantém dados e converte orçamento', () async {
    final dir = await Directory.systemTemp.createTemp('finora-v1-');
    final file = File('${dir.path}/legacy.sqlite');
    final stamp = DateTime(2026, 12, 10).millisecondsSinceEpoch ~/ 1000;
    final migrated = AppDatabase(
      NativeDatabase(
        file,
        setup: (raw) {
          registerMoneyFunctions(raw);
          for (final statement in [
            'CREATE TABLE categories (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, type TEXT NOT NULL, icon TEXT NOT NULL, color INTEGER NOT NULL, is_default INTEGER NOT NULL DEFAULT 1, created_at INTEGER NOT NULL)',
            'CREATE TABLE settings_rows (id INTEGER PRIMARY KEY, display_name TEXT NOT NULL DEFAULT \'\', currency TEXT NOT NULL DEFAULT \'BRL\', appearance TEXT NOT NULL DEFAULT \'dark\', hide_amounts INTEGER NOT NULL DEFAULT 0, onboarding_complete INTEGER NOT NULL DEFAULT 0, initial_balance INTEGER NOT NULL DEFAULT 0)',
            'CREATE TABLE money_transactions (id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL, amount_in_cents INTEGER NOT NULL, type TEXT NOT NULL, category_id INTEGER NOT NULL, description TEXT, date INTEGER NOT NULL, created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL, is_recurring INTEGER NOT NULL DEFAULT 0, recurring_id INTEGER, notes TEXT)',
            'CREATE TABLE budgets (id INTEGER PRIMARY KEY AUTOINCREMENT, category_id INTEGER NOT NULL, monthly_limit_in_cents INTEGER NOT NULL, month INTEGER NOT NULL, year INTEGER NOT NULL, created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL)',
            'CREATE TABLE financial_goals (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, target_amount_in_cents INTEGER NOT NULL, current_amount_in_cents INTEGER NOT NULL, target_date INTEGER, description TEXT, created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL)',
            'CREATE TABLE recurring_transactions (id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL, amount_in_cents INTEGER NOT NULL, type TEXT NOT NULL, category_id INTEGER NOT NULL, frequency TEXT NOT NULL, start_date INTEGER NOT NULL, next_execution_date INTEGER NOT NULL, end_date INTEGER, is_active INTEGER NOT NULL DEFAULT 1, created_at INTEGER NOT NULL)',
            "INSERT INTO categories VALUES (1, 'Alimentação', 'expense', 'food', 3, 1, $stamp)",
            "INSERT INTO settings_rows (id, display_name, onboarding_complete) VALUES (1, 'Isaac', 1)",
            "INSERT INTO money_transactions (id, title, amount_in_cents, type, category_id, date, created_at, updated_at) VALUES (1, 'Mercado', 2500, 'expense', 1, $stamp, $stamp, $stamp)",
            "INSERT INTO budgets VALUES (1, 1, 10000, 12, 2026, $stamp, $stamp)",
            'PRAGMA user_version = 1',
          ]) {
            raw.execute(statement);
          }
        },
      ),
    );
    try {
      final prefs = await FinanceRepository(migrated).getPreferences();
      expect(prefs.displayName, 'Isaac');
      expect(prefs.showPlanning, true);
      expect(
        (await FinanceRepository(
          migrated,
        ).watchEntries(const HistoryQuery()).first).single.amount,
        Money(2500),
      );
      final plans = await PlanningRepository(migrated).watchBudgets().first;
      expect(plans.single.name, 'Alimentação');
      expect(
        (await PlanningRepository(migrated)
                .watchBudgetLines(plans.single.id, now: DateTime(2026, 12, 20))
                .first)
            .single
            .spent,
        Money(2500),
      );
    } finally {
      await migrated.close();
      await dir.delete(recursive: true);
    }
  });
}
