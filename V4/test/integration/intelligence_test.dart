import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:finora/database/app_database.dart';
import 'package:finora/data/alert_repository.dart';
import 'package:finora/data/analytics_repository.dart';
import 'package:finora/data/finance_repository.dart';
import 'package:finora/data/planning_repository.dart';
import 'package:finora/domain/analytics.dart';
import 'package:finora/domain/finance.dart';
import 'package:finora/services/backup_service.dart';
import 'package:finora/services/report_exporter.dart';

void main() {
  setUpAll(
    () => drift.driftRuntimeOptions.dontWarnAboutMultipleDatabases = true,
  );
  late AppDatabase db;
  late FinanceRepository finance;
  late PlanningRepository planning;
  late AnalyticsRepository analytics;
  late AlertRepository alerts;
  late List<CategoryInfo> categories;
  final today = DateTime(2026, 12, 20);

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    finance = FinanceRepository(db);
    planning = PlanningRepository(db);
    analytics = AnalyticsRepository(db);
    alerts = AlertRepository(db);
    categories = await finance.watchCategories().first;
  });
  tearDown(() async => db.close());

  Future<void> add(
    String title,
    int amount,
    EntryKind kind,
    DateTime day,
    int category,
  ) async {
    await finance.saveEntry(
      title: title,
      amount: amount,
      kind: kind,
      categoryId: category,
      date: day,
    );
  }

  test('candles usam saldo anterior, extremos intradiários, volume e excluem futuros', () async {
    final income = categories.firstWhere((c) => c.kind == EntryKind.income).id;
    final expense = categories
        .firstWhere((c) => c.kind == EntryKind.expense)
        .id;
    await finance.savePreferences(const Preferences(initialBalance: 10000));
    await add(
      'Anterior',
      5000,
      EntryKind.income,
      DateTime(2026, 12, 1),
      income,
    );
    await add(
      'Entrada',
      2000,
      EntryKind.income,
      DateTime(2026, 12, 10),
      income,
    );
    await add(
      'Saída',
      4000,
      EntryKind.expense,
      DateTime(2026, 12, 10),
      expense,
    );
    await add('Outra', 1000, EntryKind.income, DateTime(2026, 12, 11), income);
    await add(
      'Futura',
      9000,
      EntryKind.expense,
      DateTime(2026, 12, 21),
      expense,
    );
    final period = Period(DateTime(2026, 12, 10), DateTime(2026, 12, 25));
    final data = await analytics.loadSnapshot(
      AnalyticsFilter(period),
      now: today,
    );
    expect(data.opening, 15000);
    expect(data.closing, 14000);
    final candles = data.candles(CandleInterval.daily);
    expect(candles.length, 11);
    expect(
      (
        candles.first.open,
        candles.first.high,
        candles.first.low,
        candles.first.close,
      ),
      (15000, 17000, 13000, 13000),
    );
    expect((candles.first.volume, candles.first.count), (6000, 2));
    final monthly = data.candles(CandleInterval.monthly).single;
    expect(
      (monthly.open, monthly.high, monthly.low, monthly.close),
      (15000, 17000, 13000, 14000),
    );
    final filtered = await analytics.loadSnapshot(
      AnalyticsFilter(period, kind: EntryKind.expense, categoryId: expense),
      now: today,
    );
    expect(filtered.income, 0);
    expect(filtered.expense, 4000);
    expect(
      (await analytics
              .watchBreakdown(
                AnalyticsFilter(period, kind: EntryKind.expense),
                now: today,
              )
              .first)
          .single
          .amount,
      4000,
    );
    final scheduled = Period(DateTime(2026, 12, 21), DateTime(2026, 12, 25));
    expect((await finance.watchScheduledTotals(scheduled).first).expense, 9000);
  });

  test(
    'alertas locais cobrem limites, aumentos, vencimentos, metas e desvios',
    () async {
      final cat = categories.firstWhere((c) => c.kind == EntryKind.expense).id;
      for (final offset in [-40, -39, -38, -20, -19, -18]) {
        await add(
          'Base',
          1000,
          EntryKind.expense,
          calendarDay(today, offset),
          cat,
        );
      }
      await add('Despesa alta', 10000, EntryKind.expense, today, cat);
      await add(
        'Vencimento',
        2000,
        EntryKind.expense,
        calendarDay(today, 3),
        cat,
      );
      await planning.saveBudget(
        name: 'Limite',
        start: calendarDay(today, -30),
        end: calendarDay(today, 1),
        limits: {cat: 5000},
      );
      final goal = await planning.saveGoal(name: 'Reserva', target: 1000);
      await planning.addContribution(goal, 1000, today);
      final found = await alerts.loadAlerts(now: today);
      expect(
        found.map((a) => a.kind).toSet(),
        FinancialAlertKind.values.toSet(),
      );
      await alerts.markRead([found.first.key]);
      expect((await alerts.loadAlerts(now: today)).first.read, true);
      await alerts.savePreferences(
        const AlertPreferences(
          budgets: false,
          increases: false,
          due: false,
          goals: false,
          unusual: false,
        ),
      );
      expect(await alerts.loadAlerts(now: today), isEmpty);
      final backup = BackupService(db);
      final bytes = await backup.exportBytes();
      await backup.reset();
      await backup.restore(backup.validate(bytes));
      expect((await alerts.watchPreferences().first).budgets, false);
      expect((await db.select(db.alertReceipts).get()).length, 1);
    },
  );

  test('relatórios exportam CSV e PDF com dados locais', () async {
    final cat = categories.firstWhere((c) => c.kind == EntryKind.expense);
    await add('Mercado', 5090, EntryKind.expense, today, cat.id);
    final period = Period(DateTime(2026, 12), calendarDay(today, 1));
    final snapshot = await analytics.loadSnapshot(
      AnalyticsFilter(period),
      now: today,
    );
    final data = ReportDocumentData(
      period: period,
      currency: 'BRL',
      filterLabel: 'Despesas',
      current: snapshot,
      previous: null,
      categories: [CategoryTotal(cat, 5090)],
    );
    final csv = utf8.decode(ReportExporter.csv(data));
    expect(csv, contains('50,90'));
    expect(csv, contains(cat.name));
    final font = await File('assets/fonts/Inter.ttf').readAsBytes();
    final pdf = await ReportExporter.pdf(data, ByteData.sublistView(font));
    expect(ascii.decode(pdf.take(5).toList()), '%PDF-');
  });

  test('migração V2 preserva preferências e cria alertas', () async {
    final dir = await Directory.systemTemp.createTemp('finora-v2-');
    final file = File('${dir.path}/legacy.sqlite');
    final migrated = AppDatabase(
      NativeDatabase(
        file,
        setup: (raw) {
          raw.execute('CREATE TABLE categories (id INTEGER PRIMARY KEY)');
          raw.execute(
            'CREATE TABLE money_transactions (id INTEGER PRIMARY KEY)',
          );
          raw.execute(
            'CREATE TABLE settings_rows (id INTEGER PRIMARY KEY, display_name TEXT NOT NULL, currency TEXT NOT NULL, appearance TEXT NOT NULL, hide_amounts INTEGER NOT NULL, onboarding_complete INTEGER NOT NULL, initial_balance INTEGER NOT NULL, accent_index INTEGER NOT NULL, show_chart INTEGER NOT NULL, show_recent INTEGER NOT NULL, show_planning INTEGER NOT NULL)',
          );
          raw.execute(
            "INSERT INTO settings_rows VALUES (1, 'Isaac', 'BRL', 'dark', 0, 1, 1234, 2, 1, 1, 1)",
          );
          raw.execute('PRAGMA user_version = 2');
        },
      ),
    );
    try {
      expect(
        (await FinanceRepository(migrated).getPreferences()).initialBalance,
        1234,
      );
      expect(
        (await migrated.select(migrated.alertSettings).getSingle()).budgets,
        true,
      );
    } finally {
      await migrated.close();
      await dir.delete(recursive: true);
    }
  });
}
