import 'package:drift/drift.dart';

import '../database/app_database.dart';
import '../domain/finance.dart';
import '../domain/customization.dart';

class HistoryQuery {
  final EntryKind? kind;
  final String search;
  final Period? period;
  final int? categoryId;
  final int? minAmount;
  final int? maxAmount;
  final bool amountOrder;
  final String? exactName;
  final String? tag;
  final String? sourceFile;
  final int limit;

  const HistoryQuery({
    this.kind,
    this.search = '',
    this.period,
    this.categoryId,
    this.minAmount,
    this.maxAmount,
    this.amountOrder = false,
    this.exactName,
    this.tag,
    this.sourceFile,
    this.limit = 50,
  });

  @override
  bool operator ==(Object other) =>
      other is HistoryQuery &&
      kind == other.kind &&
      search == other.search &&
      period == other.period &&
      categoryId == other.categoryId &&
      minAmount == other.minAmount &&
      maxAmount == other.maxAmount &&
      exactName == other.exactName &&
      tag == other.tag &&
      sourceFile == other.sourceFile &&
      amountOrder == other.amountOrder &&
      limit == other.limit;
  @override
  int get hashCode => Object.hash(
    kind,
    search,
    period,
    categoryId,
    minAmount,
    maxAmount,
    amountOrder,
    exactName,
    tag,
    sourceFile,
    limit,
  );
}

class FinanceRepository {
  final AppDatabase db;
  const FinanceRepository(this.db);

  static CategoryInfo categoryFrom(CategoryRow row) => CategoryInfo(
    id: row.id,
    name: row.name,
    kind: EntryKind.fromName(row.type),
    icon: row.icon,
    color: row.color,
    imageData: row.imageData,
  );

  static Preferences preferencesFrom(SettingsRow row) => Preferences(
    displayName: row.displayName,
    currency: row.currency,
    appearance: Appearance.values.byName(row.appearance),
    hideAmounts: row.hideAmounts,
    onboardingComplete: row.onboardingComplete,
    initialBalance: row.initialBalance,
    accentIndex: row.accentIndex,
    accentColor: row.accentColor,
    profileImage: row.profileImage,
    dashboardLayout: row.dashboardLayout,
    showChart: row.showChart,
    showRecent: row.showRecent,
    showPlanning: row.showPlanning,
  );

  Stream<Preferences> watchPreferences() => (db.select(
    db.settingsRows,
  )..where((s) => s.id.equals(1))).watchSingle().map(preferencesFrom);

  Future<Preferences> getPreferences() async => preferencesFrom(
    await (db.select(
      db.settingsRows,
    )..where((s) => s.id.equals(1))).getSingle(),
  );

  Future<void> savePreferences(Preferences prefs) async {
    await (db.update(db.settingsRows)..where((s) => s.id.equals(1))).write(
      SettingsRowsCompanion(
        displayName: Value(prefs.displayName),
        currency: Value(prefs.currency),
        appearance: Value(prefs.appearance.name),
        hideAmounts: Value(prefs.hideAmounts),
        onboardingComplete: Value(prefs.onboardingComplete),
        initialBalance: Value(prefs.initialBalance),
        accentIndex: Value(prefs.accentIndex),
        accentColor: Value(prefs.accentColor),
        profileImage: Value(prefs.profileImage),
        dashboardLayout: Value(prefs.dashboardLayout),
        showChart: Value(prefs.showChart),
        showRecent: Value(prefs.showRecent),
        showPlanning: Value(prefs.showPlanning),
      ),
    );
  }

  Stream<List<CategoryInfo>> watchCategories() =>
      (db.select(db.categories)..orderBy([(c) => OrderingTerm.asc(c.id)]))
          .watch()
          .map((rows) => rows.map(categoryFrom).toList());

  LedgerEntry _entryFrom(TypedResult result) {
    final row = result.readTable(db.moneyTransactions);
    final category = categoryFrom(result.readTable(db.categories));
    return LedgerEntry(
      id: row.id,
      title: row.title,
      amount: row.amountInCents,
      kind: EntryKind.fromName(row.type),
      category: category,
      description: row.description,
      notes: row.notes,
      date: row.date,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      isRecurring: row.isRecurring,
      recurringId: row.recurringId,
      imageData: row.imageData,
      tags: TagCodec.decode(row.tags),
      sourceType: row.sourceType,
      sourceDetail: row.sourceDetail,
      sourceFile: row.sourceFile,
    );
  }

  JoinedSelectStatement<HasResultSet, dynamic> _joinedEntries() =>
      db.select(db.moneyTransactions).join([
        innerJoin(
          db.categories,
          db.categories.id.equalsExp(db.moneyTransactions.categoryId),
        ),
      ]);

  JoinedSelectStatement<HasResultSet, dynamic> _filteredEntries(
    HistoryQuery filter,
  ) {
    final t = db.moneyTransactions;
    final c = db.categories;
    final query = _joinedEntries();
    if (filter.kind != null) query.where(t.type.equals(filter.kind!.name));
    if (filter.categoryId != null) {
      query.where(t.categoryId.equals(filter.categoryId!));
    }
    if (filter.sourceFile != null) {
      query.where(t.sourceFile.equals(filter.sourceFile!));
    }
    if (filter.exactName != null) {
      query.where(t.title.equals(filter.exactName!));
    }
    if (filter.tag != null) {
      query.where(
        FunctionCallExpression<int>('instr', [
          t.tags,
          Variable<String>(
            '${TagCodec.separator}${filter.tag!.toLowerCase()}${TagCodec.separator}',
          ),
        ]).isBiggerThanValue(0),
      );
    }
    if (filter.period != null) {
      query.where(
        t.date.isBiggerOrEqualValue(filter.period!.start) &
            t.date.isSmallerThanValue(filter.period!.end),
      );
    }
    if (filter.minAmount != null) {
      query.where(t.amountInCents.isBiggerOrEqualValue(filter.minAmount!));
    }
    if (filter.maxAmount != null) {
      query.where(t.amountInCents.isSmallerOrEqualValue(filter.maxAmount!));
    }
    final search = filter.search.trim().toLowerCase();
    if (search.isNotEmpty) {
      final pattern = '%$search%';
      query.where(
        t.title.lower().like(pattern) |
            t.description.lower().like(pattern) |
            c.name.lower().like(pattern) |
            t.tags.lower().like(pattern),
      );
    }
    return query;
  }

  Stream<List<LedgerEntry>> watchEntries(HistoryQuery filter) {
    final t = db.moneyTransactions;
    final query = _filteredEntries(filter)
      ..orderBy([
        if (filter.amountOrder) OrderingTerm.desc(t.amountInCents),
        OrderingTerm.desc(t.date),
        OrderingTerm.desc(t.id),
      ])
      ..limit(filter.limit);
    return query.watch().map((rows) => rows.map(_entryFrom).toList());
  }

  Stream<Totals> watchFilteredTotals(HistoryQuery filter) {
    final t = db.moneyTransactions;
    final sum = t.amountInCents.sum();
    final query = _filteredEntries(filter)
      ..addColumns([sum])
      ..groupBy([t.type]);
    return query.watch().map((rows) {
      var income = 0, expense = 0;
      for (final row in rows) {
        if (row.read(t.type) == 'income') income = row.read(sum) ?? 0;
        if (row.read(t.type) == 'expense') expense = row.read(sum) ?? 0;
      }
      return Totals(income: income, expense: expense);
    });
  }

  Future<List<String>> facetNames(String search) async {
    final rows = await db
        .customSelect(
          'SELECT DISTINCT title FROM money_transactions WHERE instr(lower(title), lower(?)) > 0 ORDER BY title COLLATE NOCASE LIMIT 100',
          variables: [Variable<String>(search.trim())],
        )
        .get();
    return [for (final row in rows) row.read<String>('title')];
  }

  Future<List<String>> facetFiles() async {
    final rows = await db
        .customSelect(
          'SELECT DISTINCT source_file FROM money_transactions WHERE source_file IS NOT NULL ORDER BY source_file',
        )
        .get();
    return [for (final row in rows) row.read<String>('source_file')];
  }

  Future<List<String>> facetTags(String search) async {
    final rows = await db
        .customSelect(
          'SELECT DISTINCT tags FROM money_transactions WHERE tags IS NOT NULL',
        )
        .get();
    final tags = <String>{
      for (final row in rows) ...TagCodec.decode(row.read<String>('tags')),
    };
    return (tags.where((t) => t.contains(search.trim().toLowerCase())).toList()
          ..sort())
        .take(100)
        .toList();
  }

  Stream<LedgerEntry?> watchEntry(int id) {
    final query = _joinedEntries()..where(db.moneyTransactions.id.equals(id));
    return query.watch().map(
      (rows) => rows.isEmpty ? null : _entryFrom(rows.first),
    );
  }

  Stream<List<LedgerEntry>> watchScheduled(Period period, {int limit = 50}) {
    final t = db.moneyTransactions;
    final query = _joinedEntries()
      ..where(
        t.date.isBiggerOrEqualValue(period.start) &
            t.date.isSmallerThanValue(period.end),
      )
      ..orderBy([OrderingTerm.asc(t.date), OrderingTerm.asc(t.id)])
      ..limit(limit);
    return query.watch().map((rows) => rows.map(_entryFrom).toList());
  }

  Stream<Totals> watchScheduledTotals(Period period) {
    final t = db.moneyTransactions;
    final sum = t.amountInCents.sum();
    final query = db.selectOnly(t)
      ..addColumns([t.type, sum])
      ..where(
        t.date.isBiggerOrEqualValue(period.start) &
            t.date.isSmallerThanValue(period.end),
      )
      ..groupBy([t.type]);
    return query.watch().map((rows) {
      var income = 0, expense = 0;
      for (final row in rows) {
        if (row.read(t.type) == 'income') {
          income = row.read(sum) ?? 0;
        }
        if (row.read(t.type) == 'expense') {
          expense = row.read(sum) ?? 0;
        }
      }
      return Totals(income: income, expense: expense);
    });
  }

  Future<int> saveEntry({
    int? id,
    required String title,
    required int amount,
    required EntryKind kind,
    required int categoryId,
    required DateTime date,
    String? description,
    String? notes,
    List<String> tags = const [],
    String? imageData,
  }) async {
    if (title.trim().isEmpty ||
        amount <= 0 ||
        amount > FinancialRules.maxAmount) {
      throw ArgumentError('Informe um título e um valor válido.');
    }
    final category = await (db.select(
      db.categories,
    )..where((c) => c.id.equals(categoryId))).getSingle();
    if (category.type != kind.name) {
      throw ArgumentError('Categoria incompatível.');
    }
    final now = DateTime.now();
    final day = date;
    String? optional(String? value) =>
        value == null || value.trim().isEmpty ? null : value.trim();
    if (id == null) {
      return db
          .into(db.moneyTransactions)
          .insert(
            MoneyTransactionsCompanion.insert(
              title: title.trim(),
              amountInCents: amount,
              type: kind.name,
              categoryId: categoryId,
              date: day,
              createdAt: now,
              updatedAt: now,
              description: Value(optional(description)),
              notes: Value(optional(notes)),
              tags: Value(TagCodec.encode(TagCodec.parse(tags.join(',')))),
              imageData: Value(imageData),
            ),
          );
    }
    final changed =
        await (db.update(
          db.moneyTransactions,
        )..where((t) => t.id.equals(id))).write(
          MoneyTransactionsCompanion(
            title: Value(title.trim()),
            amountInCents: Value(amount),
            type: Value(kind.name),
            categoryId: Value(categoryId),
            date: Value(day),
            updatedAt: Value(now),
            description: Value(optional(description)),
            notes: Value(optional(notes)),
            tags: Value(TagCodec.encode(TagCodec.parse(tags.join(',')))),
            imageData: Value(imageData),
          ),
        );
    if (changed != 1) throw StateError('Transação não encontrada.');
    return id;
  }

  Future<void> deleteEntry(int id) async {
    await (db.delete(db.moneyTransactions)..where((t) => t.id.equals(id))).go();
  }

  Period _realizedPeriod(Period period, DateTime now) {
    final tomorrow = FinancialRules.tomorrow(now);
    return Period(
      period.start,
      period.end.isBefore(tomorrow) ? period.end : tomorrow,
    );
  }

  Stream<Totals> watchTotals(Period period, {DateTime? now}) {
    final range = _realizedPeriod(period, now ?? DateTime.now());
    final t = db.moneyTransactions;
    final sum = t.amountInCents.sum();
    final count = t.id.count();
    final query = db.selectOnly(t)
      ..addColumns([t.type, sum, count])
      ..where(
        t.date.isBiggerOrEqualValue(range.start) &
            t.date.isSmallerThanValue(range.end),
      )
      ..groupBy([t.type]);
    return query.watch().map((rows) {
      var income = 0;
      var expense = 0;
      var incomeCount = 0;
      var expenseCount = 0;
      for (final row in rows) {
        final amount = row.read(sum) ?? 0;
        if (row.read(t.type) == EntryKind.income.name) {
          income = amount;
          incomeCount = row.read(count) ?? 0;
        }
        if (row.read(t.type) == EntryKind.expense.name) {
          expense = amount;
          expenseCount = row.read(count) ?? 0;
        }
      }
      return Totals(
        income: income,
        expense: expense,
        incomeCount: incomeCount,
        expenseCount: expenseCount,
      );
    });
  }

  Stream<List<CategoryTotal>> watchCategoryTotals(
    Period period, {
    DateTime? now,
  }) {
    final range = _realizedPeriod(period, now ?? DateTime.now());
    final query = db.customSelect(
      '''SELECT c.id, c.name, c.type, c.icon, c.color,
                SUM(t.amount_in_cents) AS total
         FROM money_transactions t JOIN categories c ON c.id = t.category_id
         WHERE t.type = 'expense' AND t.date >= ? AND t.date < ?
         GROUP BY c.id ORDER BY total DESC, c.id''',
      variables: [
        Variable<int>(range.start.millisecondsSinceEpoch ~/ 1000),
        Variable<int>(range.end.millisecondsSinceEpoch ~/ 1000),
      ],
      readsFrom: {db.moneyTransactions, db.categories},
    );
    return query.watch().map(
      (rows) => [
        for (final row in rows)
          CategoryTotal(
            CategoryInfo(
              id: row.read<int>('id'),
              name: row.read<String>('name'),
              kind: EntryKind.fromName(row.read<String>('type')),
              icon: row.read<String>('icon'),
              color: row.read<int>('color'),
            ),
            row.read<int>('total'),
          ),
      ],
    );
  }

  Stream<List<MonthPoint>> watchMonths(int count, {DateTime? now}) {
    final today = now ?? DateTime.now();
    final start = DateTime(today.year, today.month - count + 1);
    final end = FinancialRules.tomorrow(today);
    return _watchMonths(start, end, start, count);
  }

  Stream<List<MonthPoint>> watchPeriodMonths(Period period, {DateTime? now}) {
    final tomorrow = FinancialRules.tomorrow(now ?? DateTime.now());
    final end = period.end.isBefore(tomorrow) ? period.end : tomorrow;
    if (!end.isAfter(period.start)) return Stream.value(const []);
    final lastDay = DateTime(end.year, end.month, end.day - 1);
    final lastMonth = DateTime(lastDay.year, lastDay.month);
    final earliest = DateTime(lastMonth.year, lastMonth.month - 11);
    final start = period.start.isAfter(earliest) ? period.start : earliest;
    final first = DateTime(start.year, start.month);
    final count =
        (lastMonth.year - first.year) * 12 + lastMonth.month - first.month + 1;
    return _watchMonths(start, end, first, count);
  }

  Stream<List<MonthPoint>> _watchMonths(
    DateTime start,
    DateTime end,
    DateTime first,
    int count,
  ) {
    final query = db.customSelect(
      '''SELECT strftime('%Y-%m', date, 'unixepoch', 'localtime') AS month_key,
                type, SUM(amount_in_cents) AS total
         FROM money_transactions WHERE date >= ? AND date < ?
         GROUP BY month_key, type''',
      variables: [
        Variable<int>(start.millisecondsSinceEpoch ~/ 1000),
        Variable<int>(end.millisecondsSinceEpoch ~/ 1000),
      ],
      readsFrom: {db.moneyTransactions},
    );
    return query.watch().map((rows) {
      final values = <String, Totals>{};
      for (final row in rows) {
        final key = row.read<String>('month_key');
        final previous = values[key] ?? const Totals();
        final amount = row.read<int>('total');
        values[key] = row.read<String>('type') == 'income'
            ? Totals(income: amount, expense: previous.expense)
            : Totals(income: previous.income, expense: amount);
      }
      return [
        for (var i = 0; i < count; i++)
          _monthPoint(DateTime(first.year, first.month + i), values),
      ];
    });
  }

  MonthPoint _monthPoint(DateTime month, Map<String, Totals> values) {
    final key = '${month.year}-${month.month.toString().padLeft(2, '0')}';
    return MonthPoint(month, values[key] ?? const Totals());
  }
}
