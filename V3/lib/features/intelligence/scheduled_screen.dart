import 'package:material_ui/material_ui.dart' hide LoadingIndicator;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/formatters/money.dart';
import '../../core/theme/finora_theme.dart';
import '../../core/widgets/finora_widgets.dart';
import '../../domain/analytics.dart';
import '../../domain/finance.dart';
import '../../shared/providers.dart';
import 'intelligence_widgets.dart';

class ScheduledScreen extends ConsumerStatefulWidget {
  const ScheduledScreen({super.key});
  @override
  ConsumerState<ScheduledScreen> createState() => _ScheduledScreenState();
}

class _ScheduledScreenState extends ConsumerState<ScheduledScreen> {
  int days = 30, limit = 50;
  @override
  Widget build(BuildContext context) {
    final tomorrow = calendarDay(DateTime.now(), 1);
    final period = Period(tomorrow, calendarDay(tomorrow, days));
    final entries = ref.watch(scheduledProvider((period, limit)));
    final totals = ref.watch(scheduledTotalsProvider(period));
    final prefs = ref.watch(preferencesProvider).value ?? const Preferences();
    String money(int n) =>
        MoneyFormat.format(n, prefs.currency, hidden: prefs.hideAmounts);
    return Scaffold(
      appBar: AppBar(title: const Text('Compromissos futuros')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/transaction/new'),
        icon: const Icon(Icons.add),
        label: const Text('Adicionar'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 90),
        children: [
          const SectionHeading(
            'Previsões registradas',
            subtitle: 'Lançamentos futuros ficam fora do saldo disponível.',
          ),
          const SizedBox(height: 12),
          PeriodSelector(
            labels: const ['7 dias', '30 dias', '90 dias'],
            selected: [7, 30, 90].indexOf(days),
            onChanged: (i) => setState(() {
              days = [7, 30, 90][i];
              limit = 50;
            }),
          ),
          const SizedBox(height: 12),
          totals.when(
            loading: () => const LinearProgressIndicator(),
            error: (_, _) => const Text('Totais indisponíveis.'),
            data: (t) => FinancialCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Receitas previstas · ${money(t.income)}',
                    style: TextStyle(color: context.greenColor),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Despesas previstas · ${money(t.expense)}',
                    style: TextStyle(color: context.redColor),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const SectionHeading('Lançamentos previstos'),
          entries.when(
            loading: () => const LoadingIndicator(),
            error: (_, _) => const Text('Dados indisponíveis.'),
            data: (items) => items.isEmpty
                ? const EmptyState(
                    icon: Icons.event_available_outlined,
                    title: 'Sem compromissos',
                    message: 'Cadastre uma transação com data futura.',
                  )
                : Column(
                    children: [
                      for (final entry in items)
                        TransactionTile(
                          entry: entry,
                          preferences: prefs,
                          onTap: () => context.push('/entry/${entry.id}'),
                        ),
                      if (items.length == limit)
                        TextButton(
                          onPressed: () => setState(() => limit += 50),
                          child: const Text('Carregar mais'),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
