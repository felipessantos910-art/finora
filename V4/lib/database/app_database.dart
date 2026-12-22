import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'catalog.dart';

part 'app_database.g.dart';

@DataClassName('CategoryRow')
class Categories extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get type => text()();
  TextColumn get icon => text()();
  IntColumn get color => integer()();
  TextColumn get imageData => text().nullable()();
  BoolColumn get isDefault => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime()();
}

@DataClassName('MoneyTransactionRow')
class MoneyTransactions extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text()();
  IntColumn get amountInCents => integer()();
  TextColumn get type => text()();
  IntColumn get categoryId => integer().references(Categories, #id)();
  TextColumn get description => text().nullable()();
  DateTimeColumn get date => dateTime()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  BoolColumn get isRecurring => boolean().withDefault(const Constant(false))();
  IntColumn get recurringId =>
      integer().nullable().references(RecurringTransactions, #id)();
  TextColumn get notes => text().nullable()();
  TextColumn get imageData => text().nullable()();
  TextColumn get tags => text().nullable()();
  TextColumn get sourceType => text().nullable()();
  TextColumn get sourceDetail => text().nullable()();
  TextColumn get importKey => text().nullable()();
  TextColumn get sourceFile => text().nullable()();
}

@DataClassName('BudgetRow')
class Budgets extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get categoryId => integer().references(Categories, #id)();
  IntColumn get monthlyLimitInCents => integer()();
  IntColumn get month => integer()();
  IntColumn get year => integer()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
}

@DataClassName('FinancialGoalRow')
class FinancialGoals extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  IntColumn get targetAmountInCents => integer()();
  IntColumn get currentAmountInCents => integer()();
  DateTimeColumn get targetDate => dateTime().nullable()();
  TextColumn get description => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
}

@DataClassName('RecurringTransactionRow')
class RecurringTransactions extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text()();
  IntColumn get amountInCents => integer()();
  TextColumn get type => text()();
  IntColumn get categoryId => integer().references(Categories, #id)();
  TextColumn get frequency => text()();
  DateTimeColumn get startDate => dateTime()();
  DateTimeColumn get nextExecutionDate => dateTime()();
  DateTimeColumn get endDate => dateTime().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime()();
}

@DataClassName('SettingsRow')
class SettingsRows extends Table {
  IntColumn get id => integer()();
  TextColumn get displayName => text().withDefault(const Constant(''))();
  TextColumn get currency => text().withDefault(const Constant('BRL'))();
  TextColumn get appearance => text().withDefault(const Constant('dark'))();
  BoolColumn get hideAmounts => boolean().withDefault(const Constant(false))();
  BoolColumn get onboardingComplete =>
      boolean().withDefault(const Constant(false))();
  IntColumn get initialBalance => integer().withDefault(const Constant(0))();
  IntColumn get accentIndex => integer().withDefault(const Constant(0))();
  IntColumn get accentColor => integer().nullable()();
  TextColumn get profileImage => text().nullable()();
  TextColumn get dashboardLayout => text().nullable()();
  BoolColumn get showChart => boolean().withDefault(const Constant(true))();
  BoolColumn get showRecent => boolean().withDefault(const Constant(true))();
  BoolColumn get showPlanning => boolean().withDefault(const Constant(true))();
  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('BudgetPlanRow')
class BudgetPlans extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  DateTimeColumn get startDate => dateTime()();
  DateTimeColumn get endDate => dateTime()();
  IntColumn get legacyBudgetId => integer().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  @override
  List<Set<Column>> get uniqueKeys => [
    {legacyBudgetId},
  ];
}

@DataClassName('BudgetLimitRow')
class BudgetLimits extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get planId => integer().references(BudgetPlans, #id)();
  IntColumn get categoryId => integer().references(Categories, #id)();
  IntColumn get limitInCents => integer()();
  @override
  List<Set<Column>> get uniqueKeys => [
    {planId, categoryId},
  ];
}

@DataClassName('GoalContributionRow')
class GoalContributions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get goalId => integer().references(FinancialGoals, #id)();
  IntColumn get amountInCents => integer()();
  DateTimeColumn get date => dateTime()();
  TextColumn get note => text().nullable()();
}

@DataClassName('AlertSettingsRow')
class AlertSettings extends Table {
  IntColumn get id => integer()();
  BoolColumn get budgets => boolean().withDefault(const Constant(true))();
  BoolColumn get increases => boolean().withDefault(const Constant(true))();
  BoolColumn get due => boolean().withDefault(const Constant(true))();
  BoolColumn get goals => boolean().withDefault(const Constant(true))();
  BoolColumn get unusual => boolean().withDefault(const Constant(true))();
  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('AlertReceiptRow')
class AlertReceipts extends Table {
  TextColumn get key => text()();
  DateTimeColumn get readAt => dateTime()();
  @override
  Set<Column> get primaryKey => {key};
}

@DriftDatabase(
  tables: [
    Categories,
    MoneyTransactions,
    Budgets,
    FinancialGoals,
    RecurringTransactions,
    SettingsRows,
    BudgetPlans,
    BudgetLimits,
    GoalContributions,
    AlertSettings,
    AlertReceipts,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  factory AppDatabase.open() => AppDatabase(
    LazyDatabase(() async {
      final directory = await getApplicationDocumentsDirectory();
      return NativeDatabase.createInBackground(
        File(p.join(directory.path, 'finora.sqlite')),
      );
    }),
  );

  @override
  int get schemaVersion => 4;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await seedDefaults();
      await customStatement(
        'CREATE INDEX IF NOT EXISTS tx_date_idx ON money_transactions (date DESC)',
      );
      await customStatement(
        'CREATE INDEX IF NOT EXISTS tx_category_idx ON money_transactions (category_id)',
      );
      await customStatement(
        'CREATE INDEX IF NOT EXISTS tx_import_key_idx ON money_transactions (import_key)',
      );
    },
    onUpgrade: (m, from, to) async {
      if (from >= 1 && from < 4 && to == 4) {
        await transaction(() async {
          await m.addColumn(categories, categories.imageData);
          await m.addColumn(moneyTransactions, moneyTransactions.imageData);
          await m.addColumn(moneyTransactions, moneyTransactions.tags);
          await m.addColumn(moneyTransactions, moneyTransactions.sourceType);
          await m.addColumn(moneyTransactions, moneyTransactions.sourceDetail);
          await m.addColumn(moneyTransactions, moneyTransactions.importKey);
          await m.addColumn(moneyTransactions, moneyTransactions.sourceFile);
          await m.addColumn(settingsRows, settingsRows.accentColor);
          await m.addColumn(settingsRows, settingsRows.profileImage);
          await m.addColumn(settingsRows, settingsRows.dashboardLayout);
          await customStatement(
            'CREATE INDEX IF NOT EXISTS tx_import_key_idx ON money_transactions (import_key)',
          );
          if (from == 1) {
            await m.addColumn(settingsRows, settingsRows.accentIndex);
            await m.addColumn(settingsRows, settingsRows.showChart);
            await m.addColumn(settingsRows, settingsRows.showRecent);
            await m.addColumn(settingsRows, settingsRows.showPlanning);
            await m.createTable(budgetPlans);
            await m.createTable(budgetLimits);
            await m.createTable(goalContributions);
            await importLegacyBudgets();
          }
          if (from < 3) {
            await m.createTable(alertSettings);
            await m.createTable(alertReceipts);
            await into(alertSettings)
                .insert(const AlertSettingsCompanion(id: Value(1)));
          }
        });
      } else {
        throw StateError('Migração de esquema $from para $to não disponível.');
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  Future<void> importLegacyBudgets() async {
    final old = await select(budgets).get();
    for (final budget in old) {
      final existing = await (select(
        budgetPlans,
      )..where((p) => p.legacyBudgetId.equals(budget.id))).getSingleOrNull();
      if (existing != null) continue;
      final category = await (select(
        categories,
      )..where((c) => c.id.equals(budget.categoryId))).getSingle();
      final planId = await into(budgetPlans).insert(
        BudgetPlansCompanion.insert(
          name: category.name,
          startDate: DateTime(budget.year, budget.month),
          endDate: DateTime(budget.year, budget.month + 1),
          legacyBudgetId: Value(budget.id),
          createdAt: budget.createdAt,
          updatedAt: budget.updatedAt,
        ),
      );
      await into(budgetLimits).insert(
        BudgetLimitsCompanion.insert(
          planId: planId,
          categoryId: budget.categoryId,
          limitInCents: budget.monthlyLimitInCents,
        ),
      );
    }
  }

  Future<void> seedDefaults() async {
    final now = DateTime.now();
    await batch((batch) {
      batch.insert(settingsRows, const SettingsRowsCompanion(id: Value(1)));
      batch.insert(alertSettings, const AlertSettingsCompanion(id: Value(1)));
      batch.insertAll(categories, [
        for (final item in categorySeeds)
          CategoriesCompanion.insert(
            name: item.name,
            type: item.kind.name,
            icon: item.icon,
            color: item.color,
            createdAt: now,
          ),
      ]);
    });
  }
}
