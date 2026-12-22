import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart' hide LoadingIndicator;
import 'package:finora/app/app.dart';
import 'package:finora/database/app_database.dart';
import 'package:finora/shared/providers.dart';

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));
  testWidgets(
    'onboarding, lançamento, histórico e detalhes em tela 360 × 806',
    (tester) async {
      tester.view.devicePixelRatio = 2;
      tester.view.physicalSize = const Size(720, 1612);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final db = AppDatabase(NativeDatabase.memory());
      await db.select(db.settingsRows).getSingle();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWith((ref) => db)],
          child: const FinoraApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Começar'), findsOneWidget);
      await tester.tap(find.text('Começar'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Teste');
      await tester.ensureVisible(find.text('Abrir início'));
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
}
