import '../../domain/money.dart';

import 'package:material_ui/material_ui.dart' hide LoadingIndicator;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatters/money.dart';
import '../../core/theme/finora_theme.dart';
import '../../core/widgets/finora_widgets.dart';
import '../../domain/finance.dart';
import '../../shared/providers.dart';
import 'planning_widgets.dart';

class InsightsScreen extends ConsumerWidget {
  const InsightsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final current = Period.month(now);
    final previous = Period.month(DateTime(now.year, now.month - 1));
    final currentTotals = ref.watch(totalsProvider(current));
    final previousTotals = ref.watch(totalsProvider(previous));
    final currentCategories = ref.watch(categoryTotalsProvider(current));
    final previousCategories = ref.watch(categoryTotalsProvider(previous));
    final months = ref.watch(monthsProvider(6));
    final prefs = ref.watch(preferencesProvider).value ?? Preferences();
    final states = [
      currentTotals,
      previousTotals,
      currentCategories,
      previousCategories,
      months,
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Análises locais')),
      body: states.any((state) => state.hasError)
          ? const PlanningError()
          : states.any((state) => state.isLoading)
          ? const LoadingIndicator()
          : _InsightsContent(
              current: currentTotals.requireValue,
              previous: previousTotals.requireValue,
              currentCategories: currentCategories.requireValue,
              previousCategories: previousCategories.requireValue,
              months: months.requireValue,
              prefs: prefs,
            ),
    );
  }
}

class _InsightsContent extends StatelessWidget {
  final Totals current;
  final Totals previous;
  final List<CategoryTotal> currentCategories;
  final List<CategoryTotal> previousCategories;
  final List<MonthPoint> months;
  final Preferences prefs;
  const _InsightsContent({
    required this.current,
    required this.previous,
    required this.currentCategories,
    required this.previousCategories,
    required this.months,
    required this.prefs,
  });

  String money(Object value) =>
      MoneyFormat.format(value, prefs.currency, hidden: prefs.hideAmounts);

  @override
  Widget build(BuildContext context) {
    final old = {
      for (final item in previousCategories) item.category.id: item.amount,
    };
    final currentById = {
      for (final item in currentCategories) item.category.id: item.amount,
    };
    final categories = {
      for (final item in [...previousCategories, ...currentCategories])
        item.category.id: item.category,
    };
    final changes = [
      for (final category in categories.values)
        (
          category: category,
          amount: currentById[category.id] ?? Money.zero,
          previous: old[category.id] ?? Money.zero,
        ),
    ]..sort((a, b) => (b.amount - b.previous).compareTo(a.amount - a.previous));
    final difference = current.expense - previous.expense;
    final percent = FinancialRules.changePercent(
      current.expense,
      previous.expense,
    );
    final average = current.expenseCount == 0
        ? Money.zero
        : (current.expense + current.expenseCount ~/ 2) ~/ current.expenseCount;
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Text(
          'Despesas do mês',
          style: TextStyle(color: context.mutedColor, fontSize: 13),
        ),
        const SizedBox(height: 8),
        FinancialCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                money(current.expense),
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                prefs.hideAmounts
                    ? 'Valores ocultos'
                    : percent == null
                    ? 'Sem despesas no mês anterior para comparação.'
                    : '${difference > 0
                          ? 'Aumento'
                          : difference < 0
                          ? 'Redução'
                          : 'Sem mudança'} · ${percent.abs().toStringAsFixed(1).replaceAll('.', ',')}% em relação ao mês anterior',
                style: TextStyle(color: context.mutedColor, fontSize: 13),
              ),
              const SizedBox(height: 12),
              Text('Média por despesa · ${money(average)}'),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'Evolução em 6 meses',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        FinancialCard(
          child: prefs.hideAmounts
              ? const Text('Valores ocultos')
              : SizedBox(height: 112, child: FinancialChart(points: months)),
        ),
        const SizedBox(height: 20),
        const Text(
          'Mudanças por categoria',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
        Text(
          'Despesas deste mês comparadas ao mês anterior.',
          style: TextStyle(color: context.mutedColor, fontSize: 12),
        ),
        const SizedBox(height: 8),
        if (changes.isEmpty)
          const EmptyState(
            icon: Icons.insights_outlined,
            title: 'Sem despesas neste mês',
            message: 'As análises aparecem quando houver registros.',
          ),
        for (final item in changes)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: CategoryIcon(category: item.category),
            title: Text(item.category.name),
            subtitle: Text(
              prefs.hideAmounts
                  ? 'Valores ocultos'
                  : item.previous.isZero
                  ? 'Sem base anterior'
                  : 'Anterior · ${money(item.previous)}',
            ),
            trailing: Text(
              money(item.amount),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
      ],
    );
  }
}
