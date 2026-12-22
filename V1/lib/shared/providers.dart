import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/app_database.dart';
import '../data/finance_repository.dart';
import '../domain/finance.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase.open();
  ref.onDispose(db.close);
  return db;
});
final repositoryProvider = Provider<FinanceRepository>(
  (ref) => FinanceRepository(ref.watch(databaseProvider)),
);
final preferencesProvider = StreamProvider<Preferences>(
  (ref) => ref.watch(repositoryProvider).watchPreferences(),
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
