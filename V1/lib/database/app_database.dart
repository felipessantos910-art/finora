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
  @override
  Set<Column> get primaryKey => {id};
}

@DriftDatabase(
  tables: [
    Categories,
    MoneyTransactions,
    Budgets,
    FinancialGoals,
    RecurringTransactions,
    SettingsRows,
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
  int get schemaVersion => 1;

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
    },
    onUpgrade: (m, from, to) async {
      throw StateError('Migração de esquema $from para $to não disponível.');
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  Future<void> seedDefaults() async {
    final now = DateTime.now();
    await batch((batch) {
      batch.insert(settingsRows, const SettingsRowsCompanion(id: Value(1)));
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
