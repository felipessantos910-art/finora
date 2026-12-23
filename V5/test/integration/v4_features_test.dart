import '../legacy_schema.dart';

import 'package:finora/database/money_sql.dart';
import 'package:finora/domain/money.dart';

import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:finora/data/analytics_repository.dart';
import 'package:finora/data/finance_repository.dart';
import 'package:finora/database/app_database.dart';
import 'package:finora/domain/analytics.dart';
import 'package:finora/domain/customization.dart';
import 'package:finora/domain/finance.dart';
import 'package:finora/services/backup_service.dart';
import 'package:finora/services/transaction_csv.dart';

void main() {
  setUpAll(
    () => drift.driftRuntimeOptions.dontWarnAboutMultipleDatabases = true,
  );
  late AppDatabase db;
  late FinanceRepository finance;
  late CsvImportService csv;
  setUp(() async {
    db = AppDatabase(NativeDatabase.memory(setup: registerMoneyFunctions));
    finance = FinanceRepository(db);
    csv = CsvImportService(db);
    await finance.getPreferences();
  });
  tearDown(() async => db.close());

  CsvDocument parse(String name, String text, {bool header = true}) =>
      TransactionCsv.parse(name, utf8.encode(text), hasHeader: header);

  test(
    'CSV reconhece cabeçalho, aspas, datas, centavos e linhas inválidas',
    () {
      final doc = parse(
        'a.csv',
        '\uFEFFData;Hora;Tipo de transação;Nome;Detalhe;Valor\r\n'
            '01/01/2026;09:10:11;Pix;"Ana; Silva";"linha 1\nlinha 2";+1.234,56\r\n'
            '02/01/2026;14:00;Cartão;Bia;Compra;-12,05\r\n'
            '31/02/2026;12:00;Pix;Inválido;;+2,00\r\n',
      );
      expect(doc.rows.length, 2);
      expect(doc.rows.first.name, 'Ana; Silva');
      expect(doc.rows.first.detail, 'linha 1\nlinha 2');
      expect(doc.rows.first.date, DateTime(2026, 1, 1, 9, 10, 11));
      expect(doc.rows.first.amount, Money(123456));
      expect(doc.rows.last.kind, EntryKind.expense);
      expect(doc.rows.last.amount, Money(1205));
      expect(doc.errors.length, 1);
      final noHeader = parse(
        'b.csv',
        '2026-01-03,08:00,Entrada,Ana,Pix,12.34',
        header: false,
      );
      expect(noHeader.rows.single.amount, Money(1234));
      expect(
        () => parse('bad.csv', 'Data,Valor\n01/01/2026,10'),
        throwsFormatException,
      );
      expect(() => parse('bad.csv', '"sem fechamento'), throwsFormatException);
    },
  );

  test(
    'combina arquivos, evita repetição, exporta e reimporta com precisão',
    () async {
      const header = 'Data,Hora,Tipo de transação,Nome,Detalhe,Valor\n';
      final first = parse(
        'dia1.csv',
        '${header}01/01/2026,09:00,Pix,Ana,Recebido,"+1.234,56"\n'
            '01/01/2026,10:00,Cartão,Bia,Compra,"-10,25"\n'
            '01/01/2026,10:00,Cartão,Bia,Compra,"-10,25"\n',
      );
      final second = parse(
        'dia2.csv',
        '${header}02/01/2026,12:30,Pix,Ana,Recebido,"+50,90"\n',
      );
      final preview = await csv.preview([first, second, first]);
      expect(preview.candidates.length, 7);
      expect(preview.duplicates, 3);
      expect(await csv.import(preview, tags: ['loja']), 4);
      expect(await csv.import(await csv.preview([first, second])), 0);
      final entries = await csv.exportEntries(const HistoryQuery());
      expect(entries.length, 4);
      final output = TransactionCsv.export(entries);
      final roundTrip = TransactionCsv.parse('export.csv', output);
      expect(roundTrip.errors, isEmpty);
      expect(
        roundTrip.rows.map((r) => r.amount).fold(Money.zero, (a, b) => a + b),
        Money(130596),
      );
      expect(
        roundTrip.rows.map((r) => r.date).toSet(),
        entries.map((r) => r.date).toSet(),
      );
      expect(
        TransactionCsv.parse(
          'sem.csv',
          TransactionCsv.export(entries, header: false),
          hasHeader: false,
        ).rows.length,
        4,
      );
      final totals = await finance
          .watchFilteredTotals(
            const HistoryQuery(exactName: 'Ana', tag: 'loja'),
          )
          .first;
      expect((totals.income, totals.expense), (Money(128546), Money(0)));
      expect(
        (await finance
                .watchEntries(const HistoryQuery(sourceFile: 'dia1.csv'))
                .first)
            .length,
        3,
      );
      expect(await finance.facetTags('loj'), ['loja']);
      expect(await finance.facetNames('Ana'), ['Ana']);
      expect(
        (await finance
                .watchFilteredTotals(const HistoryQuery(tag: 'loj'))
                .first)
            .net,
        Money(0),
      );
      expect(await finance.facetFiles(), ['dia1.csv', 'dia2.csv']);
    },
  );

  test(
    'análise conserva ordem intradiária e exclui lançamentos futuros',
    () async {
      const header = 'Data,Hora,Tipo de transação,Nome,Detalhe,Valor\n';
      final file = parse(
        'a.csv',
        '${header}01/01/2026,10:00,Pix,Ana,,"+100,00"\n'
            '01/01/2026,11:00,Cartão,Bia,,"-150,00"\n'
            '01/01/2026,12:00,Pix,Caio,,"+75,00"\n'
            '03/01/2026,12:00,Pix,Davi,,"+500,00"\n',
      );
      await csv.import(await csv.preview([file]));
      final snapshot = await AnalyticsRepository(db).loadSnapshot(
        AnalyticsFilter(Period(DateTime(2026, 1, 1), DateTime(2026, 1, 5))),
        now: DateTime(2026, 1, 2),
      );
      final candle = snapshot.candles(CandleInterval.daily).first;
      expect(
        (candle.open, candle.high, candle.low, candle.close),
        (Money(0), Money(10000), Money(-5000), Money(2500)),
      );
      expect((candle.volume, candle.count), (Money(32500), 3));
      expect(snapshot.income, Money(17500));
    },
  );

  test('preferências, tags e imagens locais permanecem no backup', () async {
    final defaults = DashboardLayout.defaults();
    final layout = defaults.copyWith(
      view: DashboardView.list,
      compact: true,
      items: [
        defaults.items.first.copyWith(visible: false, width: BlockWidth.half),
        ...defaults.items.skip(1),
      ],
    );
    await finance.savePreferences(
      Preferences(
        onboardingComplete: true,
        accentColor: 0xff21e68c,
        profileImage: 'aW1hZ2U=',
        dashboardLayout: layout.encode(),
      ),
    );
    final cat = (await finance.watchCategories().first).first;
    await finance.saveEntry(
      title: 'Ana',
      amount: 100,
      kind: cat.kind,
      categoryId: cat.id,
      date: DateTime(2026, 1, 1),
      tags: ['Loja', 'VIP'],
      imageData: 'aW1hZ2U=',
    );
    final backup = BackupService(db);
    final data = backup.validate(await backup.exportBytes());
    await backup.reset();
    await backup.restore(data);
    final prefs = await finance.getPreferences();
    expect(prefs.accentColor, 0xff21e68c);
    expect(prefs.profileImage, 'aW1hZ2U=');
    expect(prefs.layout.view, DashboardView.list);
    expect(prefs.layout.items.first.visible, false);
    expect(prefs.layout.items.first.width, BlockWidth.half);
    final entry =
        (await finance.watchEntries(const HistoryQuery(tag: 'vip')).first)
            .single;
    expect(entry.tags, ['loja', 'vip']);
    expect(entry.imageData, 'aW1hZ2U=');
  });

  test('comparações e cores tratam limites de calendário e formatos', () {
    expect(AccentParser.parse('#21E68c'), 0xff21e68c);
    expect(AccentParser.parse('rgb(33, 230, 140)'), 0xff21e68c);
    expect(AccentParser.parse('rgb(256, 1, 2)'), isNull);
    expect(AccentParser.hex(0xff21e68c), '#21E68C');
    final feb = FinancialRules.previousComparableMonth(
      DateTime(2024, 3),
      DateTime(2024, 3, 31),
    );
    expect((feb.start, feb.end), (DateTime(2024, 2), DateTime(2024, 3)));
    final prior = FinancialRules.previousComparableMonth(
      DateTime(2026, 12),
      DateTime(2026, 12, 5),
    );
    expect(
      (prior.start, prior.end),
      (DateTime(2026, 11), DateTime(2026, 11, 6)),
    );
    final full = FinancialRules.previousComparableMonth(
      DateTime(2026, 11),
      DateTime(2026, 12, 5),
    );
    expect((full.start, full.end), (DateTime(2026, 10), DateTime(2026, 11)));
  });

  final samplePath = Platform.environment['FINORA_CSV_SAMPLE'];
  if (samplePath != null) {
    test('arquivo de referência importa e conserva os totais', () async {
      final file = File(samplePath);
      final document = TransactionCsv.parse(
        'referencia.csv',
        await file.readAsBytes(),
      );
      expect(document.errors, isEmpty);
      expect(document.rows.length, 8928);
      expect(await csv.import(await csv.preview([document])), 8928);
      final totals = await finance
          .watchFilteredTotals(const HistoryQuery())
          .first;
      expect(totals.income, Money(7291807));
      expect(totals.expense, Money(7285517));
      expect(await csv.import(await csv.preview([document])), 0);
    });
  }

  test('migração V3 preserva lançamentos e preferências', () async {
    final dir = await Directory.systemTemp.createTemp('finora-v3-migration-');
    final file = File('${dir.path}/legacy.sqlite');
    final migrated = AppDatabase(
      NativeDatabase(
        file,
        setup: (raw) {
          registerMoneyFunctions(raw);
          createLegacyPlanningTables(raw);
          for (final sql in [
            'CREATE TABLE categories (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, type TEXT NOT NULL, icon TEXT NOT NULL, color INTEGER NOT NULL, is_default INTEGER NOT NULL, created_at INTEGER NOT NULL)',
            'CREATE TABLE money_transactions (id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL, amount_in_cents INTEGER NOT NULL, type TEXT NOT NULL, category_id INTEGER NOT NULL, description TEXT, date INTEGER NOT NULL, created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL, is_recurring INTEGER NOT NULL, recurring_id INTEGER, notes TEXT)',
            'CREATE TABLE settings_rows (id INTEGER PRIMARY KEY, display_name TEXT NOT NULL, currency TEXT NOT NULL, appearance TEXT NOT NULL, hide_amounts INTEGER NOT NULL, onboarding_complete INTEGER NOT NULL, initial_balance INTEGER NOT NULL, accent_index INTEGER NOT NULL, show_chart INTEGER NOT NULL, show_recent INTEGER NOT NULL, show_planning INTEGER NOT NULL)',
            "INSERT INTO categories VALUES (1, 'Mercado', 'expense', 'food', 1, 1, 1767225600)",
            "INSERT INTO money_transactions VALUES (1, 'Compra', 2590, 'expense', 1, NULL, 1767225600, 1767225600, 1767225600, 0, NULL, NULL)",
            "INSERT INTO settings_rows VALUES (1, 'Isaac', 'BRL', 'dark', 0, 1, 1000, 2, 1, 1, 1)",
            'PRAGMA user_version = 3',
          ]) {
            raw.execute(sql);
          }
        },
      ),
    );
    try {
      final repo = FinanceRepository(migrated);
      expect((await repo.getPreferences()).displayName, 'Isaac');
      final entry =
          (await repo.watchEntries(const HistoryQuery()).first).single;
      expect(entry.title, 'Compra');
      expect(entry.amount, Money(2590));
      expect(entry.tags, isEmpty);
      expect(migrated.schemaVersion, 5);
    } finally {
      await migrated.close();
      await dir.delete(recursive: true);
    }
  });
}
