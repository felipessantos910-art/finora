import 'dart:convert';

import '../core/formatters/money.dart';
import '../database/app_database.dart';
import '../domain/finance.dart';
import '../domain/planning.dart';

class BackupData {
  final int version;
  final SettingsRow settings;
  final List<CategoryRow> categories;
  final List<MoneyTransactionRow> transactions;
  final List<BudgetRow> budgets;
  final List<FinancialGoalRow> goals;
  final List<RecurringTransactionRow> recurring;
  final List<BudgetPlanRow> plans;
  final List<BudgetLimitRow> limits;
  final List<GoalContributionRow> contributions;
  final AlertSettingsRow alertSettings;
  final List<AlertReceiptRow> alertReceipts;

  const BackupData({
    required this.version,
    required this.settings,
    required this.categories,
    required this.transactions,
    required this.budgets,
    required this.goals,
    required this.recurring,
    required this.plans,
    required this.limits,
    required this.contributions,
    required this.alertSettings,
    required this.alertReceipts,
  });
}

class BackupService {
  static const version = 4;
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
    final plans = await db.select(db.budgetPlans).get();
    final limits = await db.select(db.budgetLimits).get();
    final contributions = await db.select(db.goalContributions).get();
    final alertSettings = await db.select(db.alertSettings).getSingle();
    final alertReceipts = await db.select(db.alertReceipts).get();
    return utf8.encode(
      jsonEncode({
        'version': version,
        'settings': settings.toJson(),
        'categories': categories.map((e) => e.toJson()).toList(),
        'transactions': transactions.map((e) => e.toJson()).toList(),
        'budgets': budgets.map((e) => e.toJson()).toList(),
        'goals': goals.map((e) => e.toJson()).toList(),
        'recurring': recurring.map((e) => e.toJson()).toList(),
        'plans': plans.map((e) => e.toJson()).toList(),
        'limits': limits.map((e) => e.toJson()).toList(),
        'contributions': contributions.map((e) => e.toJson()).toList(),
        'alertSettings': alertSettings.toJson(),
        'alertReceipts': alertReceipts.map((e) => e.toJson()).toList(),
      }),
    );
  });

  BackupData validate(List<int> bytes) {
    if (bytes.length > maxFileBytes) {
      throw const FormatException('Arquivo muito grande.');
    }
    try {
      final json = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      final format = json['version'];
      if (format != 1 && format != 2 && format != 3 && format != version) {
        throw const FormatException('Versão de backup incompatível.');
      }
      final settings = Map<String, dynamic>.from(json['settings'] as Map);
      if (format == 1) {
        settings.addAll({
          'accentIndex': 0,
          'showChart': true,
          'showRecent': true,
          'showPlanning': true,
        });
      }
      List<T> rows<T>(String key, T Function(Map<String, dynamic>) decode) =>
          (json[key] as List)
              .map((e) => decode(e as Map<String, dynamic>))
              .toList();
      final data = BackupData(
        version: format as int,
        settings: SettingsRow.fromJson(settings),
        categories: rows('categories', CategoryRow.fromJson),
        transactions: rows('transactions', MoneyTransactionRow.fromJson),
        budgets: rows('budgets', BudgetRow.fromJson),
        goals: rows('goals', FinancialGoalRow.fromJson),
        recurring: rows('recurring', RecurringTransactionRow.fromJson),
        plans: format == 1 ? [] : rows('plans', BudgetPlanRow.fromJson),
        limits: format == 1 ? [] : rows('limits', BudgetLimitRow.fromJson),
        contributions: format == 1
            ? []
            : rows('contributions', GoalContributionRow.fromJson),
        alertSettings: format >= 3
            ? AlertSettingsRow.fromJson(
                json['alertSettings'] as Map<String, dynamic>,
              )
            : const AlertSettingsRow(
                id: 1,
                budgets: true,
                increases: true,
                due: true,
                goals: true,
                unusual: true,
              ),
        alertReceipts: format >= 3
            ? rows('alertReceipts', AlertReceiptRow.fromJson)
            : [],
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
      unique(data.plans.map((e) => e.id));
      unique(data.limits.map((e) => e.id));
      unique(data.contributions.map((e) => e.id));
      final cats = {for (final c in data.categories) c.id: c};
      final recurring = data.recurring.map((e) => e.id).toSet();
      final plans = data.plans.map((e) => e.id).toSet();
      final goals = {for (final g in data.goals) g.id: g};
      final legacy = data.budgets.map((e) => e.id).toSet();
      final pairs = <(int, int)>{};
      final legacyIds = <int>{};
      final contributed = <int, int>{};
      bool amount(int n, {bool zero = false}) =>
          n >= (zero ? 0 : 1) && n <= FinancialRules.maxAmount;
      for (final c in data.contributions) {
        contributed.update(
          c.goalId,
          (n) => n + c.amountInCents,
          ifAbsent: () => c.amountInCents,
        );
      }
      if (data.alertSettings.id != 1 ||
          data.alertReceipts.any((r) => r.key.isEmpty) ||
          data.alertReceipts.map((r) => r.key).toSet().length !=
              data.alertReceipts.length ||
          data.settings.id != 1 ||
          !MoneyFormat.currencies.contains(data.settings.currency) ||
          !Appearance.values.any((e) => e.name == data.settings.appearance) ||
          data.settings.initialBalance.abs() > FinancialRules.maxAmount ||
          data.settings.accentIndex < 0 ||
          data.settings.accentIndex > 5 ||
          data.categories.isEmpty ||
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
                !amount(t.amountInCents) ||
                cats[t.categoryId]?.type != t.type ||
                (t.recurringId != null && !recurring.contains(t.recurringId)),
          ) ||
          data.budgets.any(
            (b) =>
                !cats.containsKey(b.categoryId) ||
                !amount(b.monthlyLimitInCents) ||
                b.month < 1 ||
                b.month > 12 ||
                b.year < 1900 ||
                b.year > 2100,
          ) ||
          data.goals.any(
            (g) =>
                g.name.trim().isEmpty ||
                !amount(g.targetAmountInCents) ||
                !amount(g.currentAmountInCents, zero: true),
          ) ||
          data.recurring.any(
            (r) =>
                r.title.trim().isEmpty ||
                !amount(r.amountInCents) ||
                cats[r.categoryId]?.type != r.type ||
                RepeatFrequency.tryParse(r.frequency) == null,
          ) ||
          data.plans.any(
            (p) =>
                p.name.trim().isEmpty ||
                !p.endDate.isAfter(p.startDate) ||
                (p.legacyBudgetId != null &&
                    (!legacy.contains(p.legacyBudgetId) ||
                        !legacyIds.add(p.legacyBudgetId!))),
          ) ||
          data.limits.any(
            (l) =>
                !plans.contains(l.planId) ||
                cats[l.categoryId]?.type != 'expense' ||
                !amount(l.limitInCents) ||
                !pairs.add((l.planId, l.categoryId)),
          ) ||
          data.contributions.any(
            (c) => !goals.containsKey(c.goalId) || !amount(c.amountInCents),
          ) ||
          contributed.entries.any(
            (e) => e.value > (goals[e.key]?.currentAmountInCents ?? 0),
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

  Future<void> restore(BackupData data) => db.transaction(() async {
    await _clear();
    await db.batch((batch) {
      batch.insert(db.settingsRows, data.settings);
      batch.insertAll(db.categories, data.categories);
      batch.insertAll(db.recurringTransactions, data.recurring);
      batch.insertAll(db.moneyTransactions, data.transactions);
      batch.insertAll(db.budgets, data.budgets);
      batch.insertAll(db.financialGoals, data.goals);
      batch.insertAll(db.budgetPlans, data.plans);
      batch.insertAll(db.budgetLimits, data.limits);
      batch.insertAll(db.goalContributions, data.contributions);
      batch.insert(db.alertSettings, data.alertSettings);
      batch.insertAll(db.alertReceipts, data.alertReceipts);
    });
    if (data.version == 1) await db.importLegacyBudgets();
  });

  Future<void> _clear() async {
    await db.delete(db.alertReceipts).go();
    await db.delete(db.alertSettings).go();
    await db.delete(db.goalContributions).go();
    await db.delete(db.budgetLimits).go();
    await db.delete(db.budgetPlans).go();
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
