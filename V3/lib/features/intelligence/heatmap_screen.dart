import 'package:material_ui/material_ui.dart' hide LoadingIndicator;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatters/money.dart';
import '../../core/theme/finora_theme.dart';
import '../../core/widgets/finora_widgets.dart';
import '../../domain/analytics.dart';
import '../../domain/finance.dart';
import '../../shared/providers.dart';
import 'intelligence_widgets.dart';

class HeatmapScreen extends ConsumerStatefulWidget {
  const HeatmapScreen({super.key});
  @override
  ConsumerState<HeatmapScreen> createState() => _HeatmapScreenState();
}

class _HeatmapScreenState extends ConsumerState<HeatmapScreen> {
  Period period = lastDays(30);
  int preset = 1;
  EntryKind? kind;
  int? category;
  bool compare = false;

  void selectPreset(int index) {
    final today = calendarDay(DateTime.now());
    final end = calendarDay(today, 1);
    setState(() {
      preset = index;
      period = switch (index) {
        0 => lastDays(7),
        1 => lastDays(30),
        2 => Period(DateTime(today.year, today.month - 2), end),
        3 => Period(DateTime(today.year, today.month - 5), end),
        _ => Period(DateTime(today.year, today.month - 11), end),
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = ref.watch(
      analyticsProvider(
        AnalyticsFilter(period, kind: kind, categoryId: category),
      ),
    );
    final previous = compare
        ? ref.watch(
            analyticsProvider(
              AnalyticsFilter(
                shiftPeriod(period, -1),
                kind: kind,
                categoryId: category,
              ),
            ),
          )
        : null;
    final cats = ref.watch(categoriesProvider).value ?? const <CategoryInfo>[];
    final prefs = ref.watch(preferencesProvider).value ?? const Preferences();
    final available = cats
        .where((c) => kind == null || c.kind == kind)
        .toList();
    final selectedCategory = available.any((c) => c.id == category)
        ? category
        : null;
    String money(int value) =>
        MoneyFormat.format(value, prefs.currency, hidden: prefs.hideAmounts);
    return Scaffold(
      appBar: AppBar(title: const Text('Mapa de calor')),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          const SectionHeading(
            'Movimentações por dia',
            subtitle: 'A intensidade representa o valor movimentado.',
          ),
          const SizedBox(height: 12),
          PeriodSelector(
            labels: const [
              '7 dias',
              '30 dias',
              '3 meses',
              '6 meses',
              '12 meses',
            ],
            selected: preset,
            onChanged: selectPreset,
          ),
          const SizedBox(height: 10),
          PeriodBar(
            period: period,
            onChanged: (p) => setState(() {
              period = p;
              preset = -1;
            }),
          ),
          const SizedBox(height: 10),
          PeriodSelector(
            labels: const ['Todas', 'Receitas', 'Despesas'],
            selected: kind == null
                ? 0
                : kind == EntryKind.income
                ? 1
                : 2,
            onChanged: (i) => setState(() {
              kind = i == 0
                  ? null
                  : i == 1
                  ? EntryKind.income
                  : EntryKind.expense;
              category = null;
            }),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<int?>(
            key: ValueKey(kind),
            isExpanded: true,
            initialValue: selectedCategory,
            decoration: const InputDecoration(labelText: 'Categoria'),
            items: [
              const DropdownMenuItem<int?>(
                value: null,
                child: Text('Todas as categorias'),
              ),
              for (final c in available)
                DropdownMenuItem<int?>(value: c.id, child: Text(c.name)),
            ],
            onChanged: (v) => setState(() => category = v),
          ),
          const SizedBox(height: 12),
          snapshot.when(
            loading: () => const LoadingIndicator(),
            error: (_, _) => const Text('Dados indisponíveis.'),
            data: (data) => FinancialCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Total movimentado · ${money(data.income + data.expense)}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    '${data.days.fold<int>(0, (n, d) => n + d.count)} movimentações',
                    style: TextStyle(color: context.mutedColor, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  HeatmapGrid(
                    period: data.period,
                    days: data.days,
                    onDay: (day) => showDayDetails(
                      context,
                      day,
                      kind: kind,
                      categoryId: category,
                    ),
                  ),
                  Text(
                    'Selecione um dia para ver os lançamentos.',
                    style: TextStyle(color: context.mutedColor, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Comparar período anterior'),
            value: compare,
            onChanged: (v) => setState(() => compare = v),
          ),
          if (previous != null)
            previous.when(
              loading: () => const LinearProgressIndicator(),
              error: (_, _) => const Text('Comparação indisponível.'),
              data: (p) => snapshot.when(
                loading: () => const SizedBox.shrink(),
                error: (_, _) => const SizedBox.shrink(),
                data: (s) => FinancialCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Anterior · ${money(p.income + p.expense)}'),
                      Text('Atual · ${money(s.income + s.expense)}'),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
