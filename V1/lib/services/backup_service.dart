import 'dart:convert';

import '../database/app_database.dart';
import '../domain/finance.dart';
import '../core/formatters/money.dart';

class BackupData {
  final SettingsRow settings;
  final List<CategoryRow> categories;
  final List<MoneyTransactionRow> transactions;
  final List<BudgetRow> budgets;
  final List<FinancialGoalRow> goals;
  final List<RecurringTransactionRow> recurring;

  const BackupData({
    required this.settings,
    required this.categories,
    required this.transactions,
    required this.budgets,
    required this.goals,
    required this.recurring,
  });
}

class BackupService {
  static const version = 1;
  static const maxFileBytes = 32 * 1024 * 1024;
  final AppDatabase db;
  const BackupService(this.db);

  Future<List<int>> exportBytes() => db.transaction(() async {
    final settings = await db.select(db.settingsRows).getSingle();
    final categories = await db.select(db.categories).get();
    final transactions = await db.select(db.moneyTransactions).get();
    final budgets = await db.select(db.budgets).get();
    final goals = await db.select(db.financialGoals).get();
    final recurring = await db.select(db.recurringTransactions).get();
    return utf8.encode(
      jsonEncode({
        'version': version,
        'settings': settings.toJson(),
        'categories': categories.map((e) => e.toJson()).toList(),
        'transactions': transactions.map((e) => e.toJson()).toList(),
        'budgets': budgets.map((e) => e.toJson()).toList(),
        'goals': goals.map((e) => e.toJson()).toList(),
        'recurring': recurring.map((e) => e.toJson()).toList(),
      }),
    );
  });

  BackupData validate(List<int> bytes) {
    if (bytes.length > maxFileBytes) {
      throw const FormatException('Arquivo muito grande.');
    }
    try {
      final json = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      if (json['version'] != version) {
        throw const FormatException('Versão de backup incompatível.');
      }
      List<T> rows<T>(String key, T Function(Map<String, dynamic>) decode) =>
          (json[key] as List)
              .map((e) => decode(e as Map<String, dynamic>))
              .toList();
      final data = BackupData(
        settings: SettingsRow.fromJson(
          json['settings'] as Map<String, dynamic>,
        ),
        categories: rows('categories', CategoryRow.fromJson),
        transactions: rows('transactions', MoneyTransactionRow.fromJson),
        budgets: rows('budgets', BudgetRow.fromJson),
        goals: rows('goals', FinancialGoalRow.fromJson),
        recurring: rows('recurring', RecurringTransactionRow.fromJson),
      );
      void unique(Iterable<int> ids) {
        final list = ids.toList();
        if (list.any((id) => id <= 0) || list.toSet().length != list.length) {
          throw const FormatException('Identificadores inválidos.');
        }
      }

      unique(data.categories.map((e) => e.id));
      unique(data.transactions.map((e) => e.id));
      unique(data.budgets.map((e) => e.id));
      unique(data.goals.map((e) => e.id));
      unique(data.recurring.map((e) => e.id));
      final cats = {for (final c in data.categories) c.id: c};
      final recurringIds = data.recurring.map((e) => e.id).toSet();
      bool validAmount(int n, {bool zero = false}) =>
          n >= (zero ? 0 : 1) && n <= FinancialRules.maxAmount;
      if (data.settings.id != 1 ||
          !MoneyFormat.currencies.contains(data.settings.currency) ||
          !Appearance.values.any((e) => e.name == data.settings.appearance) ||
          data.settings.initialBalance.abs() > FinancialRules.maxAmount ||
          data.categories.any(
            (c) =>
                c.name.trim().isEmpty ||
                !EntryKind.values.any((k) => k.name == c.type) ||
                c.color < 0 ||
                c.color > 5,
          ) ||
          data.transactions.any(
            (t) =>
                t.title.trim().isEmpty ||
                !validAmount(t.amountInCents) ||
                cats[t.categoryId]?.type != t.type ||
                (t.recurringId != null &&
                    !recurringIds.contains(t.recurringId)),
          ) ||
          data.budgets.any(
            (b) =>
                !cats.containsKey(b.categoryId) ||
                !validAmount(b.monthlyLimitInCents) ||
                b.month < 1 ||
                b.month > 12,
          ) ||
          data.goals.any(
            (g) =>
                g.name.trim().isEmpty ||
                !validAmount(g.targetAmountInCents) ||
                !validAmount(g.currentAmountInCents, zero: true),
          ) ||
          data.recurring.any(
            (r) =>
                r.title.trim().isEmpty ||
                !validAmount(r.amountInCents) ||
                cats[r.categoryId]?.type != r.type,
          )) {
        throw const FormatException('Dados inconsistentes no backup.');
      }
      return data;
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException('Arquivo de backup inválido.');
    }
  }

  // The caller must obtain explicit confirmation before replacing local data.
  Future<void> restore(BackupData data) => db.transaction(() async {
    await _clear();
    await db.batch((batch) {
      batch.insert(db.settingsRows, data.settings);
      batch.insertAll(db.categories, data.categories);
      batch.insertAll(db.recurringTransactions, data.recurring);
      batch.insertAll(db.moneyTransactions, data.transactions);
      batch.insertAll(db.budgets, data.budgets);
      batch.insertAll(db.financialGoals, data.goals);
    });
  });

  Future<void> _clear() async {
    await db.delete(db.moneyTransactions).go();
    await db.delete(db.budgets).go();
    await db.delete(db.financialGoals).go();
    await db.delete(db.recurringTransactions).go();
    await db.delete(db.categories).go();
    await db.delete(db.settingsRows).go();
  }

  Future<void> reset() => db.transaction(() async {
    await _clear();
    await db.seedDefaults();
  });
}
