import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/app_database.dart';
import '../data/analytics_repository.dart';
import '../data/alert_repository.dart';
import '../domain/analytics.dart';
import '../data/finance_repository.dart';
import '../data/planning_repository.dart';
import '../data/wallet_repository.dart';
import '../domain/wallet.dart';
import '../domain/planning.dart';
import '../domain/finance.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase.open();
  ref.onDispose(db.close);
  return db;
});
final preferencesProvider = StreamProvider<Preferences>(
  (ref) => FinanceRepository(ref.watch(databaseProvider)).watchPreferences(),
);
final activeWalletIdProvider = Provider<int>(
  (ref) => ref.watch(preferencesProvider).value?.walletId ?? 1,
);
final walletRepositoryProvider = Provider<WalletRepository>(
  (ref) => WalletRepository(ref.watch(databaseProvider)),
);
final initializeWalletProvider = FutureProvider<void>((ref) async {
  final db = ref.watch(databaseProvider);
  final settings = await db.select(db.settingsRows).getSingle();
  if (settings.selectedWalletId != settings.defaultWalletId) {
    await ref.read(walletRepositoryProvider).select(settings.defaultWalletId);
  }
});
final walletsProvider = StreamProvider<List<WalletInfo>>(
  (ref) => ref.watch(walletRepositoryProvider).watchWallets(),
);
final selectedWalletProvider = StreamProvider<WalletInfo?>(
  (ref) => ref.watch(walletRepositoryProvider).watchSelected(),
);
final walletBalancesProvider = StreamProvider<List<WalletBalance>>(
  (ref) => ref.watch(walletRepositoryProvider).watchBalances(),
);
final repositoryProvider = Provider<FinanceRepository>(
  (ref) => FinanceRepository(
    ref.watch(databaseProvider),
    ref.watch(activeWalletIdProvider),
  ),
);
final categoriesProvider = StreamProvider<List<CategoryInfo>>(
  (ref) => ref.watch(repositoryProvider).watchCategories(),
);
final entriesProvider = StreamProvider.autoDispose
    .family<List<LedgerEntry>, HistoryQuery>(
      (ref, query) => ref.watch(repositoryProvider).watchEntries(query),
    );
final entryProvider = StreamProvider.autoDispose.family<LedgerEntry?, int>(
  (ref, id) => ref.watch(repositoryProvider).watchEntry(id),
);
final totalsProvider = StreamProvider.autoDispose.family<Totals, Period>(
  (ref, period) => ref.watch(repositoryProvider).watchTotals(period),
);
final categoryTotalsProvider = StreamProvider.autoDispose
    .family<List<CategoryTotal>, Period>(
      (ref, period) =>
          ref.watch(repositoryProvider).watchCategoryTotals(period),
    );
final monthsProvider = StreamProvider.autoDispose.family<List<MonthPoint>, int>(
  (ref, count) => ref.watch(repositoryProvider).watchMonths(count),
);
final periodMonthsProvider = StreamProvider.autoDispose
    .family<List<MonthPoint>, Period>(
      (ref, period) => ref.watch(repositoryProvider).watchPeriodMonths(period),
    );

final planningRepositoryProvider = Provider<PlanningRepository>(
  (ref) => PlanningRepository(
    ref.watch(databaseProvider),
    ref.watch(activeWalletIdProvider),
  ),
);
final budgetsProvider = StreamProvider.autoDispose<List<BudgetPlanInfo>>(
  (ref) => ref.watch(planningRepositoryProvider).watchBudgets(),
);
final budgetProvider = StreamProvider.autoDispose.family<BudgetPlanInfo?, int>(
  (ref, id) => ref.watch(planningRepositoryProvider).watchBudget(id),
);
final budgetLinesProvider = StreamProvider.autoDispose
    .family<List<BudgetLine>, int>(
      (ref, id) => ref.watch(planningRepositoryProvider).watchBudgetLines(id),
    );
final goalsProvider = StreamProvider.autoDispose<List<GoalInfo>>(
  (ref) => ref.watch(planningRepositoryProvider).watchGoals(),
);
final goalProvider = StreamProvider.autoDispose.family<GoalInfo?, int>(
  (ref, id) => ref.watch(planningRepositoryProvider).watchGoal(id),
);
final contributionsProvider = StreamProvider.autoDispose
    .family<List<ContributionInfo>, int>(
      (ref, id) => ref.watch(planningRepositoryProvider).watchContributions(id),
    );
final recurringProvider = StreamProvider.autoDispose<List<RecurringInfo>>(
  (ref) => ref.watch(planningRepositoryProvider).watchRecurring(),
);
final recurrenceProcessingEnabledProvider = Provider<bool>((ref) => true);

final analyticsRepositoryProvider = Provider<AnalyticsRepository>(
  (ref) => AnalyticsRepository(
    ref.watch(databaseProvider),
    ref.watch(activeWalletIdProvider),
  ),
);
final analyticsProvider = StreamProvider.autoDispose
    .family<AnalyticsSnapshot, AnalyticsFilter>(
      (ref, filter) =>
          ref.watch(analyticsRepositoryProvider).watchSnapshot(filter),
    );
final alertRepositoryProvider = Provider<AlertRepository>(
  (ref) => AlertRepository(
    ref.watch(databaseProvider),
    ref.watch(activeWalletIdProvider),
  ),
);
final alertPreferencesProvider = StreamProvider<AlertPreferences>(
  (ref) => ref.watch(alertRepositoryProvider).watchPreferences(),
);
final alertsProvider = StreamProvider.autoDispose<List<FinancialAlert>>(
  (ref) => ref.watch(alertRepositoryProvider).watchAlerts(),
);
final breakdownProvider = StreamProvider.autoDispose
    .family<List<CategoryTotal>, AnalyticsFilter>(
      (ref, filter) =>
          ref.watch(analyticsRepositoryProvider).watchBreakdown(filter),
    );

final scheduledProvider = StreamProvider.autoDispose
    .family<List<LedgerEntry>, (Period, int)>(
      (ref, args) =>
          ref.watch(repositoryProvider).watchScheduled(args.$1, limit: args.$2),
    );
final scheduledTotalsProvider = StreamProvider.autoDispose
    .family<Totals, Period>(
      (ref, period) =>
          ref.watch(repositoryProvider).watchScheduledTotals(period),
    );

final filteredTotalsProvider = StreamProvider.autoDispose
    .family<Totals, HistoryQuery>(
      (ref, query) => ref.watch(repositoryProvider).watchFilteredTotals(query),
    );
