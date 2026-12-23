import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:finora/core/formatters/money.dart';
import 'package:finora/data/analytics_repository.dart';
import 'package:finora/data/finance_repository.dart';
import 'package:finora/data/planning_repository.dart';
import 'package:finora/data/wallet_repository.dart';
import 'package:finora/database/app_database.dart';
import 'package:finora/database/money_sql.dart';
import 'package:finora/domain/analytics.dart';
import 'package:finora/domain/finance.dart';
import 'package:finora/domain/money.dart';
import 'package:finora/services/backup_service.dart';
import 'package:finora/services/csv_stream_import.dart';

void main() {
  setUpAll(
    () => drift.driftRuntimeOptions.dontWarnAboutMultipleDatabases = true,
  );
  late AppDatabase db;
  late WalletRepository wallets;
  late Directory directory;
  final now = DateTime(2026, 12, 22, 12);
  final period = Period(DateTime(2026, 12), DateTime(2027));
  AppDatabase open() => AppDatabase(
    NativeDatabase(
      File('${directory.path}/test.sqlite'),
      setup: registerMoneyFunctions,
    ),
  );

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('finora-v5-test-');
    db = open();
    wallets = WalletRepository(db);
    await FinanceRepository(db).getPreferences();
  });
  tearDown(() async {
    await db.close();
    await directory.delete(recursive: true);
  });

  test('precisão de moedas fiduciárias e criptoativos sem perda', () {
    expect(
      Currencies.all.map((c) => c.code),
      containsAll(['BRL', 'USD', 'EUR', 'CNY', 'GBP', 'JPY', 'BTC', 'ETH']),
    );
    expect(MoneyFormat.parse('1.234,56'), Money(123456));
    expect(MoneyFormat.parse('123', currency: 'JPY'), Money(123));
    expect(MoneyFormat.parse('123,1', currency: 'JPY'), isNull);
    final btc = MoneyFormat.parse('0,12345678', currency: 'BTC')!;
    expect(btc, Money('12345678'));
    final eth = MoneyFormat.parse('12,123456789012345678', currency: 'ETH')!;
    expect(eth, Money('12123456789012345678'));
    expect(MoneyFormat.format(eth, 'ETH'), 'ETH 12,123456789012345678');
    expect(MoneyFormat.parse('1,1234567890123456789', currency: 'ETH'), isNull);
    expect(
      MoneyFormat.parse(
        MoneyFormat.input(eth, currency: 'ETH'),
        currency: 'ETH',
      ),
      eth,
    );
  });

  test(
    'carteiras persistem e isolam histórico, planejamento e análise',
    () async {
      final usd = await wallets.save(
        name: 'Dólar',
        currency: 'USD',
        icon: 'bank',
        initial: 20000,
      );
      final eth = await wallets.save(
        name: 'Ethereum',
        currency: 'ETH',
        icon: 'card',
        initial: Money('1000000000000000000'),
      );
      final brl = FinanceRepository(db, 1);
      final dollars = FinanceRepository(db, usd);
      final crypto = FinanceRepository(db, eth);
      final bc = (await brl.watchCategories().first).firstWhere(
        (c) => c.kind == EntryKind.income,
      );
      final uc = (await dollars.watchCategories().first).firstWhere(
        (c) => c.kind == EntryKind.income,
      );
      final ec = (await crypto.watchCategories().first).firstWhere(
        (c) => c.kind == EntryKind.expense,
      );
      final b = await brl.saveEntry(
        title: 'Salário',
        amount: 50000,
        kind: EntryKind.income,
        categoryId: bc.id,
        date: now,
      );
      await dollars.saveEntry(
        title: 'Venda USD',
        amount: 3500,
        kind: EntryKind.income,
        categoryId: uc.id,
        date: now,
      );
      await crypto.saveEntry(
        title: 'Taxa',
        amount: Money('123456789012345678'),
        kind: EntryKind.expense,
        categoryId: ec.id,
        date: now,
      );
      await brl.saveEntry(
        title: 'Agendada',
        amount: 99999,
        kind: EntryKind.income,
        categoryId: bc.id,
        date: DateTime(2026, 12, 23),
      );
      expect(
        (await brl.watchEntries(const HistoryQuery()).first).map(
          (e) => e.title,
        ),
        containsAll(['Salário', 'Agendada']),
      );
      expect(
        (await dollars.watchEntries(const HistoryQuery()).first).single.title,
        'Venda USD',
      );
      expect(await dollars.watchEntry(b).first, isNull);
      await expectLater(
        dollars.saveEntry(
          title: 'Inválida',
          amount: 1,
          kind: EntryKind.income,
          categoryId: bc.id,
          date: now,
        ),
        throwsA(anything),
      );
      final snapshot = await AnalyticsRepository(
        db,
        eth,
      ).loadSnapshot(AnalyticsFilter(period), now: now);
      expect(snapshot.opening, Money('1000000000000000000'));
      expect(snapshot.expense, Money('123456789012345678'));
      final filtered = await AnalyticsRepository(
        db,
        usd,
      ).loadSnapshot(AnalyticsFilter(period, categoryId: bc.id), now: now);
      expect(filtered.income, Money.zero);
      final balances = await wallets.watchBalances(now: now).first;
      expect(
        balances.firstWhere((b) => b.wallet.id == 1).balance,
        Money(50000),
      );
      expect(
        balances.firstWhere((b) => b.wallet.id == usd).balance,
        Money(23500),
      );
      expect(
        WalletRepository.consolidate(balances).map((b) => b.currency).toSet(),
        {'BRL', 'USD', 'ETH'},
      );
      final goal = await PlanningRepository(
        db,
        usd,
      ).saveGoal(name: 'Viagem', target: 10000);
      await PlanningRepository(db, usd).addContribution(goal, 100, now);
      expect(await PlanningRepository(db, 1).watchGoal(goal).first, isNull);
      expect(
        await PlanningRepository(db, 1).watchContributions(goal).first,
        isEmpty,
      );
      await wallets.select(usd, makeDefault: true);
      await db.close();
      db = open();
      wallets = WalletRepository(db);
      expect((await FinanceRepository(db).getPreferences()).walletId, usd);
      expect((await wallets.watchSelected().first)!.currency, 'USD');
      expect(
        (await FinanceRepository(
          db,
          eth,
        ).watchEntries(const HistoryQuery()).first).single.amount,
        Money('123456789012345678'),
      );
      await expectLater(wallets.delete(usd), throwsStateError);
      await expectLater(
        wallets.save(id: usd, name: 'Dólar', currency: 'BRL'),
        throwsStateError,
      );
    },
  );

  test('edição e exclusão de carteira vazia preservam as demais', () async {
    final id = await wallets.save(
      name: 'Temporária',
      currency: 'JPY',
      icon: 'home',
      imageData: 'aW1hZ2U=',
    );
    await wallets.save(
      id: id,
      name: 'Alterada',
      currency: 'EUR',
      icon: 'card',
      color: 2,
      imageData: 'aW1hZ2U=',
    );
    final edited = (await wallets.watchWallets().first).firstWhere(
      (w) => w.id == id,
    );
    expect(
      (edited.name, edited.currency, edited.icon, edited.imageData),
      ('Alterada', 'EUR', 'card', 'aW1hZ2U='),
    );
    await wallets.select(id, makeDefault: true);
    await wallets.delete(id);
    expect((await wallets.watchWallets().first).length, 1);
    expect((await wallets.watchSelected().first)!.id, 1);
    final settings = await db.select(db.settingsRows).getSingle();
    expect(settings.defaultWalletId, 1);
  });

  test('backup V5 mantém carteiras e migra um backup V4', () async {
    final backup = BackupService(db);
    final legacy = jsonDecode(
      utf8.decode(await backup.exportBytes()),
    ) as Map<String, dynamic>;
    legacy['version'] = 4;
    legacy.remove('wallets');
    (legacy['settings'] as Map).remove('selectedWalletId');
    (legacy['settings'] as Map).remove('defaultWalletId');
    for (final key in [
      'categories',
      'transactions',
      'budgets',
      'goals',
      'recurring',
      'plans',
    ]) {
      for (final row in legacy[key] as List) {
        (row as Map).remove('walletId');
      }
    }
    final migrated = backup.validate(utf8.encode(jsonEncode(legacy)));
    expect(migrated.wallets.single.currency, 'BRL');
    final id = await wallets.save(
      name: 'Bitcoin',
      currency: 'BTC',
      initial: Money('12345678'),
    );
    await wallets.select(id, makeDefault: true);
    final data = backup.validate(await backup.exportBytes());
    await backup.reset();
    await backup.restore(data);
    expect((await wallets.watchSelected().first)!.initial, Money('12345678'));
    expect((await wallets.watchWallets().first).length, 2);
    await backup.reset();
    await backup.restore(migrated);
    expect((await wallets.watchWallets().first).single.currency, 'BRL');
    expect(
      () => backup.validate(utf8.encode('inválido')),
      throwsFormatException,
    );
  });

  test('migração do banco V4 preserva valores e planejamento', () async {
    final sql = await File('test/fixtures/v4_schema.sql').readAsString();
    final migrated = AppDatabase(
      NativeDatabase(
        File('${directory.path}/legacy.sqlite'),
        setup: (raw) {
          registerMoneyFunctions(raw);
          raw.execute(sql);
        },
      ),
    );
    try {
      final finance = FinanceRepository(migrated);
      final prefs = await finance.getPreferences();
      expect((prefs.currency, prefs.initialBalance), ('USD', Money(200000)));
      expect(
        (await finance.watchEntries(const HistoryQuery()).first).single.amount,
        Money(50000),
      );
      final planning = PlanningRepository(migrated);
      expect((await planning.watchGoals().first).single.current, Money(5000));
      expect((await planning.watchBudgets().first).single.name, 'Plano V4');
      expect((await planning.watchRecurring().first).single.title, 'Mensal V4');
      final version = await migrated
          .customSelect('PRAGMA user_version')
          .getSingle();
      expect(version.read<int>('user_version'), 5);
    } finally {
      await migrated.close();
    }
  });

  test('CSV em blocos preserva campos, combina arquivos e limita deduplicação à carteira', () async {
    final importer = CsvStreamImporter(db);
    final usd = await wallets.save(name: 'USD', currency: 'USD');
    final session = await importer.start(usd);
    const content =
        'Data;Hora;Tipo de transação;Nome;Detalhe;Valor\r\n'
        '01/01/2026;09:00;Pix;"Ana ""A""";"linha 1\nlinha 2";+12,34\r\n'
        '02/01/2026;10:00;Cartão;Loja;Compra;-2,00\r\n';
    Stream<List<int>> chunks() async* {
      final bytes = utf8.encode(content);
      for (var i = 0; i < bytes.length; i += 3) {
        yield bytes.sublist(i, i + 3 > bytes.length ? bytes.length : i + 3);
      }
    }

    final first = await importer.stageFile(
      sessionId: session,
      fileIndex: 0,
      name: 'dia1.csv',
      source: chunks,
      currency: 'USD',
      hasHeader: true,
    );
    final second = await importer.stageFile(
      sessionId: session,
      fileIndex: 1,
      name: 'copia.csv',
      source: chunks,
      currency: 'USD',
      hasHeader: true,
    );
    expect((first.valid, second.valid), (2, 2));
    final preview = await importer.summary(session);
    expect((preview.valid, preview.duplicates), (4, 2));
    expect((preview.income, preview.expense), (Money(2468), Money(400)));
    expect(await importer.importSession(session), 2);
    final rows = await FinanceRepository(
      db,
      usd,
    ).watchEntries(const HistoryQuery()).first;
    expect(rows.length, 2);
    expect(
      rows.firstWhere((e) => e.title.startsWith('Ana')).description,
      'linha 1\nlinha 2',
    );
    expect(
      await FinanceRepository(db, 1).watchEntries(const HistoryQuery()).first,
      isEmpty,
    );
    final another = await importer.start(usd);
    await importer.stageFile(
      sessionId: another,
      fileIndex: 0,
      name: 'dia1.csv',
      source: chunks,
      currency: 'USD',
      hasHeader: true,
    );
    expect((await importer.summary(another)).duplicates, 2);
    await importer.discard(another);
    final brl = await importer.start(1);
    await importer.stageFile(
      sessionId: brl,
      fileIndex: 0,
      name: 'dia1.csv',
      source: chunks,
      currency: 'BRL',
      hasHeader: true,
    );
    expect((await importer.summary(brl)).duplicates, 0);
    await importer.discard(brl);
  });

  test('CSV grande processa mais de 100 mil linhas incrementalmente', () async {
    final importer = CsvStreamImporter(db);
    final session = await importer.start(1);
    Stream<List<int>> source() async* {
      yield utf8.encode('Data;Hora;Tipo de transação;Nome;Detalhe;Valor\n');
      for (var i = 0; i < 100001; i++) {
        yield utf8.encode('01/01/2026;12:00;Pix;Venda $i;;+1,00\n');
      }
    }

    final result = await importer.stageFile(
      sessionId: session,
      fileIndex: 0,
      name: 'grande.csv',
      source: source,
      currency: 'BRL',
      hasHeader: true,
    );
    expect((result.valid, result.invalid), (100001, 0));
    final summary = await importer.summary(session);
    expect(
      (summary.valid, summary.duplicates, summary.income),
      (100001, 0, Money(10000100)),
    );
    expect(await importer.importSession(session), 100001);
    expect(
      (await FinanceRepository(db)
              .watchTotals(Period(DateTime(2026), DateTime(2026, 2)), now: now)
              .first)
          .income,
      Money(10000100),
    );
  }, timeout: const Timeout(Duration(minutes: 15)));
}
