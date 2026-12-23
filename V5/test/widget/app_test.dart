import 'package:finora/database/money_sql.dart';

import 'dart:async';

import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart' hide LoadingIndicator;
import 'package:go_router/go_router.dart';
import 'package:finora/app/app.dart';
import 'package:finora/database/app_database.dart';
import 'package:finora/data/finance_repository.dart';
import 'package:finora/data/wallet_repository.dart';
import 'package:finora/domain/finance.dart';
import 'package:finora/domain/customization.dart';
import 'package:finora/features/intelligence/charts.dart';
import 'package:finora/shared/providers.dart';

void main() {
  setUpAll(() async {
    drift.driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    await initializeDateFormatting('pt_BR');
  });
  testWidgets('troca carteira no início e abre o gerenciamento', (
    tester,
  ) async {
    late AppDatabase db;
    late FinanceRepository finance;
    late int usd;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory(setup: registerMoneyFunctions));
      finance = FinanceRepository(db);
      await finance.savePreferences(Preferences(onboardingComplete: true));
      final wallets = WalletRepository(db);
      usd = await wallets.save(name: 'Carteira dólar', currency: 'USD');
      final category =
          (await (db.select(
                db.categories,
              )..where((c) => c.walletId.equals(usd) & c.type.equals('income')))
              .get()).first;
      await FinanceRepository(db, usd).saveEntry(
        title: 'Venda USD',
        amount: 3500,
        kind: EntryKind.income,
        categoryId: category.id,
        date: DateTime.now(),
      );
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWith((ref) => db),
          recurrenceProcessingEnabledProvider.overrideWith((ref) => false),
        ],
        child: const FinoraApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Carteira principal · BRL'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Carteira dólar'));
    await tester.pumpAndSettle();
    expect(find.text('Carteira dólar · USD'), findsOneWidget);
    final selected = await tester.runAsync(() => finance.getPreferences());
    expect(selected!.walletId, usd);
    await tester.tap(find.text('Carteira dólar · USD'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gerenciar carteiras'));
    await tester.pumpAndSettle();
    expect(find.text('Patrimônio por moeda'), findsOneWidget);
    expect(find.text('Nova carteira'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
    unawaited(db.close());
    await tester.pump(Duration.zero);
  });
  testWidgets(
    'onboarding, lançamento, histórico e detalhes em tela 360 × 806',
    (tester) async {
      tester.view.devicePixelRatio = 2;
      tester.view.physicalSize = const Size(720, 1612);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final db = AppDatabase(
        NativeDatabase.memory(setup: registerMoneyFunctions),
      );
      await db.select(db.settingsRows).getSingle();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWith((ref) => db),
            recurrenceProcessingEnabledProvider.overrideWith((ref) => false),
          ],
          child: const FinoraApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Começar'), findsOneWidget);
      await tester.tap(find.text('Começar'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Teste');
      await tester.scrollUntilVisible(
        find.text('Abrir início'),
        300,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Abrir início'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Olá, Teste'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.add_rounded).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Saída'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '50,90');
      await tester.enterText(find.byType(TextField).at(1), 'Mercado');
      tester.view.resetViewInsets();
      await tester.scrollUntilVisible(
        find.text('Salvar'),
        250,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.tap(find.text('Salvar'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Mercado'),
        250,
        scrollable: find
            .descendant(
              of: find.byType(ListView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('Mercado'), findsOneWidget);
      await tester.ensureVisible(find.text('Ver todas →'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ver todas →'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mercado'));
      await tester.pumpAndSettle();
      expect(find.text('Detalhes'), findsOneWidget);
      await tester.tap(find.text('Excluir transação'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Excluir').last);
      await tester.pumpAndSettle();
      expect(find.text('Nenhuma transação encontrada'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
      unawaited(db.close());
      await tester.pump(Duration.zero);
    },
  );

  testWidgets('personalização e orçamento salvam no banco local', (
    tester,
  ) async {
    final db = AppDatabase(
      NativeDatabase.memory(setup: registerMoneyFunctions),
    );
    final finance = FinanceRepository(db);
    await finance.savePreferences(Preferences(onboardingComplete: true));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWith((ref) => db),
          recurrenceProcessingEnabledProvider.overrideWith((ref) => false),
        ],
        child: const FinoraApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Perfil'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Personalização'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Personalização'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cor personalizada'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'rgb(33,230,140)');
    await tester.tap(find.text('Aplicar'));
    await tester.pumpAndSettle();
    expect((await finance.getPreferences()).accentColor, 0xff21e68c);
    await tester.tap(find.text('Editar tela inicial'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Lista'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lista'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salvar personalização'));
    await tester.pumpAndSettle();
    expect((await finance.getPreferences()).layout.view, DashboardView.list);
    await tester.binding.handlePopRoute();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Planejamento'));
    await tester.tap(find.text('Planejamento'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Orçamentos'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Novo orçamento'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Casa');
    await tester.ensureVisible(find.text('Alimentação'));
    await tester.tap(find.text('Alimentação'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '250,00');
    await tester.scrollUntilVisible(
      find.text('Salvar orçamento'),
      350,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.ensureVisible(find.text('Salvar orçamento'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salvar orçamento'));
    await tester.pumpAndSettle();
    expect((await db.select(db.budgetPlans).get()).single.name, 'Casa');
    expect((await db.select(db.budgetLimits).get()).single.limitInCents, 25000);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
    unawaited(db.close());
    await tester.pump(Duration.zero);
  });

  testWidgets('dashboard e ferramentas analíticas navegam com dados locais', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(720, 1612);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final db = AppDatabase(
      NativeDatabase.memory(setup: registerMoneyFunctions),
    );
    final finance = FinanceRepository(db);
    await finance.savePreferences(
      Preferences(displayName: 'Isaac', onboardingComplete: true),
    );
    final category = FinanceRepository.categoryFrom(
      (await db.select(db.categories).get()).firstWhere(
        (c) => c.type == 'expense',
      ),
    );
    await finance.saveEntry(
      title: 'Mercado',
      amount: 5090,
      kind: EntryKind.expense,
      categoryId: category.id,
      date: DateTime.now(),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWith((ref) => db),
          recurrenceProcessingEnabledProvider.overrideWith((ref) => false),
        ],
        child: const FinoraApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Olá, Isaac'), findsOneWidget);
    final router = GoRouter.of(
      tester.element(find.textContaining('Olá, Isaac')),
    );
    await tester.tap(find.byTooltip('Mês anterior'));
    await tester.pumpAndSettle();
    expect(find.text('Saldo ao fim do período'), findsOneWidget);
    await tester.tap(find.byTooltip('Próximo mês'));
    await tester.pumpAndSettle();
    router.go('/analysis/trading');
    await tester.pumpAndSettle();
    expect(find.text('Trading View'), findsOneWidget);
    await tester.tap(find.text('Semana'));
    await tester.pumpAndSettle();
    final chart = find.byType(CandleChart);
    await tester.ensureVisible(chart);
    await tester.pumpAndSettle();
    final before = tester
        .widget<CandleViewport>(find.byType(CandleViewport))
        .selected;
    final chartRect = tester.getRect(chart);
    await tester.tapAt(
      Offset(chartRect.left + chartRect.width * .2, chartRect.top + 80),
    );
    await tester.pumpAndSettle();
    final after = tester
        .widget<CandleViewport>(find.byType(CandleViewport))
        .selected;
    expect(after, isNot(before));
    expect(find.textContaining('Semana ·'), findsOneWidget);
    router.go('/analysis/heatmap');
    await tester.pumpAndSettle();
    expect(find.text('Movimentações por dia'), findsOneWidget);
    await tester.tap(find.text('Receitas'));
    await tester.pumpAndSettle();
    router.go('/analysis/categories');
    await tester.pumpAndSettle();
    expect(find.text(category.name), findsOneWidget);
    await tester.tap(find.text(category.name));
    await tester.pumpAndSettle();
    expect(find.text('Mercado'), findsOneWidget);
    router.go('/analysis/reports');
    await tester.pumpAndSettle();
    expect(find.text('Relatórios inteligentes'), findsOneWidget);
    router.go('/transactions');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Filtros'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nome'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mercado').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Aplicar filtros'));
    await tester.tap(find.text('Aplicar filtros'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Saídas ·'), findsOneWidget);
    router.go('/alerts/settings');
    await tester.pumpAndSettle();
    expect(find.text('Limites de orçamento'), findsOneWidget);
    await tester.tap(find.text('Limites de orçamento'));
    await tester.pumpAndSettle();
    expect((await db.select(db.alertSettings).getSingle()).budgets, false);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
    unawaited(db.close());
    await tester.pump(Duration.zero);
  });
}
