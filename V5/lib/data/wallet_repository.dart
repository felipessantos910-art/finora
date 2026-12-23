import 'package:drift/drift.dart';

import '../database/app_database.dart';
import '../domain/finance.dart';
import '../domain/money.dart';
import '../domain/wallet.dart';
import '../database/catalog.dart';

class WalletRepository {
  final AppDatabase db;
  const WalletRepository(this.db);

  static WalletInfo fromRow(WalletRow row) => WalletInfo(
    row.id,
    row.name,
    row.currency,
    row.icon,
    row.color,
    row.imageData,
    row.initialAtoms,
    row.createdAt,
  );

  Stream<List<WalletInfo>> watchWallets() =>
      (db.select(db.wallets)..orderBy([(w) => OrderingTerm.asc(w.id)]))
          .watch()
          .map((rows) => rows.map(fromRow).toList());

  Stream<WalletInfo?> watchSelected() {
    final q = db.select(db.settingsRows).join([
      innerJoin(
        db.wallets,
        db.wallets.id.equalsExp(db.settingsRows.selectedWalletId),
      ),
    ])..where(db.settingsRows.id.equals(1));
    return q.watchSingleOrNull().map(
      (r) => r == null ? null : fromRow(r.readTable(db.wallets)),
    );
  }

  Future<void> select(int id, {bool makeDefault = false}) => db.transaction(
    () async {
      await (db.select(db.wallets)..where((w) => w.id.equals(id))).getSingle();
      await (db.update(db.settingsRows)..where((s) => s.id.equals(1))).write(
        SettingsRowsCompanion(
          selectedWalletId: Value(id),
          defaultWalletId: makeDefault ? Value(id) : const Value.absent(),
        ),
      );
    },
  );

  Future<void> setDefault(int id) => db.transaction(() async {
    await (db.select(db.wallets)..where((w) => w.id.equals(id))).getSingle();
    await (db.update(db.settingsRows)..where((s) => s.id.equals(1))).write(
      SettingsRowsCompanion(defaultWalletId: Value(id)),
    );
  });

  Future<int> save({
    int? id,
    required String name,
    required String currency,
    String icon = 'wallet',
    int color = 0,
    String? imageData,
    Object initial = 0,
    bool makeDefault = false,
  }) => db.transaction(() async {
    final money = Money(initial);
    if (name.trim().isEmpty ||
        name.trim().length > 80 ||
        Currencies.find(currency) == null ||
        !walletIcons.contains(icon) ||
        color < 0 ||
        color > 5 ||
        money.abs() > Money.max) {
      throw ArgumentError('Carteira inválida.');
    }
    final now = DateTime.now();
    int walletId;
    if (id == null) {
      walletId = await db
          .into(db.wallets)
          .insert(
            WalletsCompanion.insert(
              name: name.trim(),
              currency: currency,
              icon: icon,
              color: Value(color),
              imageData: Value(imageData),
              initialAtoms: Value(money.text),
              createdAt: now,
              updatedAt: now,
            ),
          );
      await db.batch(
        (batch) => batch.insertAll(db.categories, [
          for (final item in categorySeeds)
            CategoriesCompanion.insert(
              walletId: Value(walletId),
              name: item.name,
              type: item.kind.name,
              icon: item.icon,
              color: item.color,
              createdAt: now,
            ),
        ]),
      );
    } else {
      final old = await (db.select(
        db.wallets,
      )..where((w) => w.id.equals(id))).getSingle();
      if (old.currency != currency &&
          (!Money(old.initialAtoms).isZero || await _hasFinancialData(id))) {
        throw StateError(
          'A moeda só pode mudar em uma carteira sem valores ou registros.',
        );
      }
      await (db.update(db.wallets)..where((w) => w.id.equals(id))).write(
        WalletsCompanion(
          name: Value(name.trim()),
          currency: Value(currency),
          icon: Value(icon),
          color: Value(color),
          imageData: Value(imageData),
          initialAtoms: Value(money.text),
          updatedAt: Value(now),
        ),
      );
      walletId = id;
    }
    if (makeDefault) {
      await (db.update(db.settingsRows)..where((s) => s.id.equals(1))).write(
        SettingsRowsCompanion(defaultWalletId: Value(walletId)),
      );
    }
    return walletId;
  });

  Future<bool> _hasFinancialData(int id) async {
    for (final table in [
      'money_transactions',
      'budgets',
      'budget_plans',
      'financial_goals',
      'recurring_transactions',
      'csv_sessions',
    ]) {
      final row = await db
          .customSelect(
            'SELECT 1 AS found FROM $table WHERE wallet_id = ? LIMIT 1',
            variables: [Variable<int>(id)],
          )
          .getSingleOrNull();
      if (row != null) return true;
    }
    return false;
  }

  Future<void> delete(int id) => db.transaction(() async {
    final all = await db.select(db.wallets).get();
    if (all.length <= 1) throw StateError('Mantenha ao menos uma carteira.');
    final wallet = all.where((w) => w.id == id).firstOrNull;
    if (wallet == null) throw StateError('Carteira não encontrada.');
    if (!Money(wallet.initialAtoms).isZero || await _hasFinancialData(id)) {
      throw StateError(
        'A carteira possui saldo ou registros e não pode ser excluída.',
      );
    }
    final next = all.firstWhere((w) => w.id != id).id;
    final settings = await db.select(db.settingsRows).getSingle();
    await (db.update(db.settingsRows)..where((s) => s.id.equals(1))).write(
      SettingsRowsCompanion(
        selectedWalletId: Value(
          settings.selectedWalletId == id ? next : settings.selectedWalletId,
        ),
        defaultWalletId: Value(
          settings.defaultWalletId == id ? next : settings.defaultWalletId,
        ),
      ),
    );
    await (db.delete(db.categories)..where((c) => c.walletId.equals(id))).go();
    await (db.delete(db.wallets)..where((w) => w.id.equals(id))).go();
  });

  Stream<List<WalletBalance>> watchBalances({DateTime? now}) {
    final tomorrow = FinancialRules.tomorrow(now ?? DateTime.now());
    return db
        .customSelect(
          '''SELECT w.*, money_sum(CASE WHEN t.type = 'income' THEN
          COALESCE(t.amount_atoms, t.amount_in_cents) ELSE '0' END) AS income,
          money_sum(CASE WHEN t.type = 'expense' THEN
          COALESCE(t.amount_atoms, t.amount_in_cents) ELSE '0' END) AS expense
          FROM wallets w LEFT JOIN money_transactions t ON t.wallet_id = w.id AND t.date < ?
          GROUP BY w.id ORDER BY w.id''',
          variables: [Variable<int>(tomorrow.millisecondsSinceEpoch ~/ 1000)],
          readsFrom: {db.wallets, db.moneyTransactions},
        )
        .watch()
        .asyncMap((rows) async {
          final wallets = await db.select(db.wallets).get();
          final byId = {for (final w in wallets) w.id: fromRow(w)};
          return [
            for (final r in rows)
              WalletBalance(
                byId[r.read<int>('id')]!,
                r.read<String>('income'),
                r.read<String>('expense'),
              ),
          ];
        });
  }

  static List<CurrencyBalance> consolidate(List<WalletBalance> balances) {
    final totals = <String, Money>{};
    for (final b in balances) {
      totals.update(
        b.wallet.currency,
        (n) => n + b.balance,
        ifAbsent: () => b.balance,
      );
    }
    return [
      for (final entry in totals.entries)
        CurrencyBalance(entry.key, entry.value),
    ];
  }
}
