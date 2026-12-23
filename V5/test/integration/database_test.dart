import 'package:finora/domain/money.dart';
import 'package:finora/database/money_sql.dart';

import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:drift/drift.dart' as drift;
import 'package:flutter_test/flutter_test.dart';
import 'package:finora/database/app_database.dart';
import 'package:finora/data/finance_repository.dart';
import 'package:finora/domain/finance.dart';
import 'package:finora/services/backup_service.dart';

void main() {
  setUpAll(() {
    drift.driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });
  late AppDatabase db;
  late FinanceRepository repo;
  late List<CategoryInfo> categories;
  final now = DateTime(2026, 12, 20, 12);
  setUp(() async {
    db = AppDatabase(NativeDatabase.memory(setup: registerMoneyFunctions));
    repo = FinanceRepository(db);
    categories = await repo.watchCategories().first;
  });
  tearDown(() async => db.close());

  Future<int> add(
    String title,
    int amount,
    EntryKind kind,
    DateTime date, {
    String? description,
  }) => repo.saveEntry(
    title: title,
    amount: amount,
    kind: kind,
    categoryId: categories.firstWhere((c) => c.kind == kind).id,
    date: date,
    description: description,
  );

  test('semeia categorias, configurações e esquema', () async {
    expect(categories.length, 16);
    expect((await repo.getPreferences()).currency, 'BRL');
    expect(db.schemaVersion, 5);
    final version = await db.customSelect('PRAGMA user_version').getSingle();
    expect(version.read<int>('user_version'), 5);
  });

  test('cria, pesquisa, filtra, ordena, edita e exclui', () async {
    final first = await add(
      'Salário de dezembro',
      500000,
      EntryKind.income,
      DateTime(2026, 12, 1),
      description: 'Pagamento mensal',
    );
    final second = await add(
      'Mercado',
      24780,
      EntryKind.expense,
      DateTime(2026, 12, 18),
    );
    expect(
      (await repo.watchEntries(const HistoryQuery(search: 'mensal')).first)
          .single
          .id,
      first,
    );
    expect(
      (await repo.watchEntries(const HistoryQuery(search: 'salário')).first)
          .single
          .id,
      first,
    );
    final categoryName = categories.first.name.toLowerCase();
    expect(
      (await repo.watchEntries(HistoryQuery(search: categoryName)).first)
          .isNotEmpty,
      isTrue,
    );
    expect(
      (await repo
              .watchEntries(const HistoryQuery(kind: EntryKind.expense))
              .first)
          .single
          .id,
      second,
    );
    expect(
      (await repo.watchEntries(const HistoryQuery(minAmount: 30000)).first)
          .single
          .id,
      first,
    );
    expect(
      (await repo.watchEntries(const HistoryQuery(amountOrder: true)).first)
          .first
          .id,
      first,
    );
    expect(
      (await repo
              .watchEntries(
                HistoryQuery(
                  period: Period.days(
                    DateTime(2026, 12, 10),
                    DateTime(2026, 12, 20),
                  ),
                ),
              )
              .first)
          .single
          .id,
      second,
    );
    await repo.saveEntry(
      id: second,
      title: 'Mercado atualizado',
      amount: 25000,
      kind: EntryKind.expense,
      categoryId: categories.firstWhere((c) => c.kind == EntryKind.expense).id,
      date: DateTime(2026, 12, 19),
    );
    expect((await repo.watchEntry(second).first)!.amount, Money(25000));
    await repo.deleteEntry(second);
    expect(await repo.watchEntry(second).first, isNull);
  });

  test('agrega valores reais, exclui agendadas e agrupa categorias', () async {
    await add('Entrada', 500000, EntryKind.income, DateTime(2026, 12, 1));
    await add('Saída', 200000, EntryKind.expense, DateTime(2026, 12, 19));
    await add('Futura', 90000, EntryKind.expense, DateTime(2026, 12, 21));
    await add('Anterior', 10000, EntryKind.expense, DateTime(2026, 11, 10));
    final totals = await repo.watchTotals(Period.month(now), now: now).first;
    expect(totals.income, Money(500000));
    expect(totals.expense, Money(200000));
    expect(totals.expenseCount, 1);
    expect(FinancialRules.balance(200000, totals), Money(500000));
    expect(
      (await repo.watchCategoryTotals(Period.month(now), now: now).first)
          .single
          .amount,
      Money(200000),
    );
    final months = await repo.watchMonths(2, now: now).first;
    expect(months.first.totals.expense, Money(10000));
    expect(months.last.totals.expense, Money(200000));
    expect(
      (await repo.watchTotals(Period.month(DateTime(2026, 10)), now: now).first)
          .net,
      Money(0),
    );
    final selected = await repo
        .watchPeriodMonths(
          Period.days(DateTime(2026, 12, 15), DateTime(2026, 12, 22)),
          now: now,
        )
        .first;
    expect(selected.single.totals.income, Money(0));
    expect(selected.single.totals.expense, Money(200000));
    expect(
      await repo
          .watchPeriodMonths(
            Period.days(DateTime(2026, 12, 21), DateTime(2026, 12, 25)),
            now: now,
          )
          .first,
      isEmpty,
    );
  });

  test('valida categoria e valor antes de gravar', () async {
    await expectLater(
      repo.saveEntry(
        title: 'Inválida',
        amount: 0,
        kind: EntryKind.income,
        categoryId: categories.first.id,
        date: now,
      ),
      throwsArgumentError,
    );
    await expectLater(
      repo.saveEntry(
        title: 'Inválida',
        amount: 100,
        kind: EntryKind.expense,
        categoryId: categories.first.id,
        date: now,
      ),
      throwsArgumentError,
    );
    expect(await db.select(db.moneyTransactions).get(), isEmpty);
  });

  test('backup completo faz ida e volta e rejeita dados inválidos', () async {
    final incomeCategory = categories.first;
    final expenseCategory = categories.firstWhere(
      (c) => c.kind == EntryKind.expense,
    );
    await repo.savePreferences(
      Preferences(
        displayName: 'Teste',
        onboardingComplete: true,
        initialBalance: -123,
      ),
    );
    await add('Entrada', 12345, EntryKind.income, now);
    final recurringId = await db
        .into(db.recurringTransactions)
        .insert(
          RecurringTransactionsCompanion.insert(
            title: 'Mensal',
            amountInCents: 200,
            type: 'income',
            categoryId: incomeCategory.id,
            frequency: 'monthly',
            startDate: now,
            nextExecutionDate: now,
            createdAt: now,
          ),
        );
    await db
        .into(db.budgets)
        .insert(
          BudgetsCompanion.insert(
            categoryId: expenseCategory.id,
            monthlyLimitInCents: 50000,
            month: 12,
            year: 2026,
            createdAt: now,
            updatedAt: now,
          ),
        );
    await db
        .into(db.financialGoals)
        .insert(
          FinancialGoalsCompanion.insert(
            name: 'Meta',
            targetAmountInCents: 100000,
            currentAmountInCents: 25000,
            createdAt: now,
            updatedAt: now,
          ),
        );
    final service = BackupService(db);
    final bytes = await service.exportBytes();
    final data = service.validate(bytes);
    expect(data.recurring.single.id, recurringId);
    await service.reset();
    expect(await db.select(db.moneyTransactions).get(), isEmpty);
    await service.restore(data);
    expect((await repo.getPreferences()).initialBalance, Money(-123));
    expect(
      (await db.select(db.moneyTransactions).get()).single.amountInCents,
      12345,
    );
    expect(
      (await db.select(db.budgets).get()).single.monthlyLimitInCents,
      50000,
    );
    expect(
      (await db.select(db.financialGoals).get()).single.currentAmountInCents,
      25000,
    );
    expect((await db.select(db.recurringTransactions).get()).length, 1);
    expect(
      () => service.validate(utf8.encode('not json')),
      throwsFormatException,
    );
    final modified = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    modified['version'] = 900;
    expect(
      () => service.validate(utf8.encode(jsonEncode(modified))),
      throwsFormatException,
    );
    modified['version'] = 1;
    (modified['transactions'] as List).first['categoryId'] = -99;
    expect(
      () => service.validate(utf8.encode(jsonEncode(modified))),
      throwsFormatException,
    );
    expect((await db.select(db.moneyTransactions).get()).length, 1);
  });

  test('restrições referenciais são aplicadas', () async {
    await expectLater(
      db
          .into(db.moneyTransactions)
          .insert(
            MoneyTransactionsCompanion.insert(
              title: 'Sem categoria',
              amountInCents: 100,
              type: 'income',
              categoryId: 99999,
              date: now,
              createdAt: now,
              updatedAt: now,
            ),
          ),
      throwsA(anything),
    );
  });

  test('persiste após fechar e reabrir o arquivo', () async {
    final dir = await Directory.systemTemp.createTemp('finora-test-');
    final file = File('${dir.path}/test.sqlite');
    try {
      final first = AppDatabase(
        NativeDatabase(file, setup: registerMoneyFunctions),
      );
      final firstRepo = FinanceRepository(first);
      final cats = await firstRepo.watchCategories().first;
      await firstRepo.saveEntry(
        title: 'Persistente',
        amount: 5090,
        kind: EntryKind.income,
        categoryId: cats.firstWhere((c) => c.kind == EntryKind.income).id,
        date: now,
      );
      await first.close();
      final reopened = AppDatabase(
        NativeDatabase(file, setup: registerMoneyFunctions),
      );
      try {
        final rows = await FinanceRepository(reopened)
            .watchEntries(const HistoryQuery())
            .first;
        expect(rows.single.amount, Money(5090));
      } finally {
        await reopened.close();
      }
    } finally {
      await dir.delete(recursive: true);
    }
  });
}
