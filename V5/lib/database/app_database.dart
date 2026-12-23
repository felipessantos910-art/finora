import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'catalog.dart';
import 'money_sql.dart';

part 'app_database.g.dart';

@DataClassName('WalletRow')
class Wallets extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get currency => text()();
  TextColumn get icon => text()();
  IntColumn get color => integer().withDefault(const Constant(0))();
  TextColumn get imageData => text().nullable()();
  TextColumn get initialAtoms => text().withDefault(const Constant('0'))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
}

@DataClassName('CategoryRow')
class Categories extends Table {
  IntColumn get walletId =>
      integer().withDefault(const Constant(1)).references(Wallets, #id)();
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
  TextColumn get amountAtoms => text().nullable()();
  IntColumn get walletId =>
      integer().withDefault(const Constant(1)).references(Wallets, #id)();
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
  TextColumn get limitAtoms => text().nullable()();
  IntColumn get walletId =>
      integer().withDefault(const Constant(1)).references(Wallets, #id)();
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
  TextColumn get currentAtoms => text().nullable()();
  TextColumn get targetAtoms => text().nullable()();
  IntColumn get walletId =>
      integer().withDefault(const Constant(1)).references(Wallets, #id)();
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
  TextColumn get amountAtoms => text().nullable()();
  IntColumn get walletId =>
      integer().withDefault(const Constant(1)).references(Wallets, #id)();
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
  IntColumn get selectedWalletId => integer().withDefault(const Constant(1))();
  IntColumn get defaultWalletId => integer().withDefault(const Constant(1))();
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
  IntColumn get walletId =>
      integer().withDefault(const Constant(1)).references(Wallets, #id)();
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
  TextColumn get limitAtoms => text().nullable()();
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
  TextColumn get amountAtoms => text().nullable()();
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

@DataClassName('CsvSessionRow')
class CsvSessions extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get walletId => integer().references(Wallets, #id)();
  TextColumn get status => text()();
  DateTimeColumn get createdAt => dateTime()();
}

@DataClassName('CsvStageRow')
class CsvStage extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get sessionId => integer().references(CsvSessions, #id)();
  IntColumn get fileIndex => integer()();
  TextColumn get fileName => text()();
  DateTimeColumn get date => dateTime()();
  TextColumn get type => text()();
  TextColumn get name => text()();
  TextColumn get sourceType => text()();
  TextColumn get detail => text()();
  TextColumn get amountAtoms => text()();
  TextColumn get identity => text()();
  TextColumn get importKey => text().nullable()();
  BoolColumn get duplicate => boolean().withDefault(const Constant(false))();
  BoolColumn get processed => boolean().withDefault(const Constant(false))();
}

@DriftDatabase(
  tables: [
    Wallets,
    CsvSessions,
    CsvStage,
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
        setup: registerMoneyFunctions,
      );
    }),
  );

  @override
  int get schemaVersion => 5;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
      await seedDefaults();
      await createWalletIndexes();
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
      if (from < 1 || from >= 5 || to != 5) {
        throw StateError('Migração de esquema $from para $to não disponível.');
      }
      await transaction(() async {
        if (from < 4) {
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
        }
        if (from == 1) {
          await m.addColumn(settingsRows, settingsRows.accentIndex);
          await m.addColumn(settingsRows, settingsRows.showChart);
          await m.addColumn(settingsRows, settingsRows.showRecent);
          await m.addColumn(settingsRows, settingsRows.showPlanning);
        }
        await m.createTable(wallets);
        await m.addColumn(settingsRows, settingsRows.selectedWalletId);
        await m.addColumn(settingsRows, settingsRows.defaultWalletId);
        await m.addColumn(categories, categories.walletId);
        await m.addColumn(moneyTransactions, moneyTransactions.walletId);
        await m.addColumn(moneyTransactions, moneyTransactions.amountAtoms);
        await m.addColumn(budgets, budgets.walletId);
        await m.addColumn(budgets, budgets.limitAtoms);
        await m.addColumn(financialGoals, financialGoals.walletId);
        await m.addColumn(financialGoals, financialGoals.targetAtoms);
        await m.addColumn(financialGoals, financialGoals.currentAtoms);
        await m.addColumn(
          recurringTransactions,
          recurringTransactions.walletId,
        );
        await m.addColumn(
          recurringTransactions,
          recurringTransactions.amountAtoms,
        );
        final old = await select(settingsRows).getSingle();
        final now = DateTime.now();
        await into(wallets).insert(
          WalletsCompanion.insert(
            id: const Value(1),
            name: 'Carteira principal',
            currency: old.currency,
            icon: 'wallet',
            initialAtoms: Value(old.initialBalance.toString()),
            createdAt: now,
            updatedAt: now,
          ),
        );
        if (from == 1) {
          await m.createTable(budgetPlans);
          await m.createTable(budgetLimits);
          await m.createTable(goalContributions);
          await importLegacyBudgets();
        } else {
          await m.addColumn(budgetPlans, budgetPlans.walletId);
          await m.addColumn(budgetLimits, budgetLimits.limitAtoms);
          await m.addColumn(goalContributions, goalContributions.amountAtoms);
        }
        if (from < 3) {
          await m.createTable(alertSettings);
          await m.createTable(alertReceipts);
          await into(alertSettings)
              .insert(const AlertSettingsCompanion(id: Value(1)));
        }
        await m.createTable(csvSessions);
        await m.createTable(csvStage);
        await createWalletIndexes();
      });
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  Future<void> createWalletIndexes() async {
    for (final table in [
      'categories',
      'money_transactions',
      'budgets',
      'financial_goals',
      'recurring_transactions',
      'budget_plans',
    ]) {
      await customStatement(
        'CREATE INDEX IF NOT EXISTS ${table}_wallet_idx ON $table (wallet_id)',
      );
    }
    await customStatement(
      'CREATE INDEX IF NOT EXISTS csv_stage_session_idx ON csv_stage (session_id, id)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS csv_stage_identity_idx ON csv_stage (session_id, identity, file_index, id)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS tx_date_idx ON money_transactions (date DESC)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS tx_category_idx ON money_transactions (category_id)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS tx_import_key_idx ON money_transactions (import_key)',
    );
  }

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
      batch.insert(
        wallets,
        WalletsCompanion.insert(
          id: const Value(1),
          name: 'Carteira principal',
          currency: 'BRL',
          icon: 'wallet',
          createdAt: now,
          updatedAt: now,
        ),
      );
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
