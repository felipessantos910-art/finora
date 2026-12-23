import 'package:finora/database/money_sql.dart';

import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:integration_test/integration_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart' hide LoadingIndicator;
import 'package:path_provider/path_provider.dart';
import 'package:finora/app/app.dart';
import 'package:finora/database/app_database.dart';
import 'package:finora/data/finance_repository.dart';
import 'package:finora/shared/providers.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('fluxo local em banco isolado no dispositivo', (tester) async {
    await initializeDateFormatting('pt_BR');
    final directory = await getTemporaryDirectory();
    final file = File(
      '${directory.path}/finora-test-${DateTime.now().microsecondsSinceEpoch}.sqlite',
    );
    final db = AppDatabase(
      NativeDatabase.createInBackground(file, setup: registerMoneyFunctions),
    );
    try {
      final repo = FinanceRepository(db);
      await repo.getPreferences();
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
      await tester.tap(find.text('Começar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Abrir início'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.add_rounded).first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '25,50');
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
      expect(
        (await repo.watchEntries(const HistoryQuery()).first).single.amount,
        2550,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await db.close();
      final reopened = AppDatabase(
        NativeDatabase.createInBackground(file, setup: registerMoneyFunctions),
      );
      try {
        expect(
          (await FinanceRepository(
            reopened,
          ).watchEntries(const HistoryQuery()).first).single.amount,
          2550,
        );
      } finally {
        await reopened.close();
      }
    } finally {
      if (file.existsSync()) {
        await file.delete();
      }
    }
  });
}
