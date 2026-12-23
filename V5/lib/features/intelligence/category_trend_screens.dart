import '../../domain/money.dart';

import 'package:material_ui/material_ui.dart' hide LoadingIndicator;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/formatters/money.dart';
import '../../data/finance_repository.dart';

import 'package:go_router/go_router.dart';

import '../../core/theme/finora_theme.dart';
import '../../core/widgets/finora_widgets.dart';
import '../../domain/analytics.dart';
import '../../domain/finance.dart';
import '../../shared/providers.dart';
import 'charts.dart';
import 'intelligence_widgets.dart';

class CategoryAnalysisScreen extends ConsumerStatefulWidget {
  const CategoryAnalysisScreen({super.key});
  @override
  ConsumerState<CategoryAnalysisScreen> createState() =>
      _CategoryAnalysisScreenState();
}

class _CategoryAnalysisScreenState
    extends ConsumerState<CategoryAnalysisScreen> {
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  @override
  Widget build(BuildContext context) {
    final period = Period.month(month);
    final previous = Period.month(DateTime(month.year, month.month - 1));
    final current = ref.watch(
      breakdownProvider(AnalyticsFilter(period, kind: EntryKind.expense)),
    );
    final prior = ref.watch(
      breakdownProvider(AnalyticsFilter(previous, kind: EntryKind.expense)),
    );
    final prefs = ref.watch(preferencesProvider).value ?? Preferences();
    String money(Object n) =>
        MoneyFormat.format(n, prefs.currency, hidden: prefs.hideAmounts);
    return Scaffold(
      appBar: AppBar(title: const Text('Categorias')),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          const SectionHeading('Distribuição de despesas'),
          const SizedBox(height: 12),
          MonthStrip(month: month, onChanged: (m) => setState(() => month = m)),
          const SizedBox(height: 14),
          if (current.isLoading || prior.isLoading)
            const LoadingIndicator()
          else if (current.hasError || prior.hasError)
            const Text('Dados indisponíveis.')
          else if (current.requireValue.isEmpty)
            const EmptyState(
              icon: Icons.donut_large_outlined,
              title: 'Sem despesas',
              message: 'As categorias aparecem quando há despesas no mês.',
            ),
          if (current.hasValue &&
              prior.hasValue &&
              current.requireValue.isNotEmpty) ...[
            FinancialCard(
              child: Column(
                children: [
                  if (!prefs.hideAmounts)
                    SizedBox(
                      width: 125,
                      height: 125,
                      child: DonutChart(totals: current.requireValue),
                    ),
                  Text(
                    money(
                      current.requireValue.fold<Money>(
                        Money.zero,
                        (n, e) => n + e.amount,
                      ),
                    ),
                    style: const TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            for (final item in current.requireValue)
              Builder(
                builder: (context) {
                  final total = current.requireValue.fold(
                    Money.zero,
                    (n, e) => n + e.amount,
                  );
                  final old =
                      prior.requireValue
                          .where((e) => e.category.id == item.category.id)
                          .firstOrNull
                          ?.amount ??
                      0;
                  final change = FinancialRules.changePercent(item.amount, old);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => CategoryDetailScreen(
                            category: item.category,
                            period: period,
                          ),
                        ),
                      ),
                      child: FinancialCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CategoryIcon(category: item.category),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    item.category.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const Icon(Icons.chevron_right),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              money(item.amount),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (!prefs.hideAmounts) ...[
                              Text(
                                '${(100 * (item.amount / total)).toStringAsFixed(1).replaceAll('.', ',')}% do total · '
                                '${change == null ? 'Sem base anterior' : '${change >= 0 ? '↑' : '↓'} ${change.abs().toStringAsFixed(1).replaceAll('.', ',')}% vs. mês anterior'}',
                                style: TextStyle(
                                  color: context.mutedColor,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 8),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(5),
                                child: LinearProgressIndicator(
                                  value: item.amount / total,
                                  minHeight: 5,
                                  color: CategoryIcon.colorFor(
                                    item.category.color,
                                  ),
                                  backgroundColor: context.borderColor,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
          ],
        ],
      ),
    );
  }
}

class CategoryDetailScreen extends ConsumerStatefulWidget {
  final CategoryInfo category;
  final Period period;
  const CategoryDetailScreen({
    super.key,
    required this.category,
    required this.period,
  });
  @override
  ConsumerState<CategoryDetailScreen> createState() =>
      _CategoryDetailScreenState();
}

class _CategoryDetailScreenState extends ConsumerState<CategoryDetailScreen> {
  int limit = 50;
  @override
  Widget build(BuildContext context) {
    final last = calendarDay(widget.period.end, -1);
    final history = Period(
      DateTime(last.year, last.month - 5),
      widget.period.end,
    );
    final state = ref.watch(
      analyticsProvider(
        AnalyticsFilter(history, categoryId: widget.category.id),
      ),
    );
    final entries = ref.watch(
      entriesProvider(
        HistoryQuery(
          categoryId: widget.category.id,
          period: widget.period,
          limit: limit,
        ),
      ),
    );
    final prefs = ref.watch(preferencesProvider).value ?? Preferences();
    return Scaffold(
      appBar: AppBar(title: Text(widget.category.name)),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          const SectionHeading('Evolução mensal de despesas'),
          const SizedBox(height: 10),
          state.when(
            loading: () => const LinearProgressIndicator(),
            error: (_, _) => const Text('Evolução indisponível.'),
            data: (data) {
              final months = monthlyPoints(data, maxMonths: 6);
              return FinancialCard(
                child: prefs.hideAmounts
                    ? const Text('Valores ocultos')
                    : SizedBox(
                        height: 180,
                        child: LineSeriesChart(
                          currency: prefs.currency,
                          first: [for (final m in months) m.totals.expense],
                          labels: [
                            for (final m in months)
                              DateFormat('MMM', 'pt_BR').format(m.month),
                          ],
                        ),
                      ),
              );
            },
          ),
          const SizedBox(height: 16),
          const SectionHeading('Movimentações do período'),
          entries.when(
            loading: () => const LoadingIndicator(),
            error: (_, _) => const Text('Dados indisponíveis.'),
            data: (items) => items.isEmpty
                ? const Text('Sem movimentações no período.')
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

class TrendScreen extends ConsumerStatefulWidget {
  const TrendScreen({super.key});
  @override
  ConsumerState<TrendScreen> createState() => _TrendScreenState();
}

class _TrendScreenState extends ConsumerState<TrendScreen> {
  Period period = Period(
    DateTime(DateTime.now().year, DateTime.now().month - 11),
    FinancialRules.tomorrow(DateTime.now()),
  );
  @override
  Widget build(BuildContext context) {
    final state = ref.watch(analyticsProvider(AnalyticsFilter(period)));
    final prefs = ref.watch(preferencesProvider).value ?? Preferences();
    String money(Object n) =>
        MoneyFormat.format(n, prefs.currency, hidden: prefs.hideAmounts);
    return Scaffold(
      appBar: AppBar(title: const Text('Tendência financeira')),
      body: state.when(
        loading: () => const LoadingIndicator(),
        error: (_, _) => const Center(child: Text('Dados indisponíveis.')),
        data: (data) {
          final months = monthlyPoints(data);
          final count = months.length;
          final income = count == 0
              ? Money.zero
              : (months.fold(Money.zero, (n, m) => n + m.totals.income) +
                        count ~/ 2) ~/
                    count;
          final expense = count == 0
              ? Money.zero
              : (months.fold(Money.zero, (n, m) => n + m.totals.expense) +
                        count ~/ 2) ~/
                    count;
          final today = DateTime.now();
          final complete = months
              .where(
                (m) =>
                    !m.month.isBefore(period.start) &&
                    !DateTime(
                      m.month.year,
                      m.month.month + 1,
                    ).isAfter(period.end) &&
                    m.month.isBefore(DateTime(today.year, today.month)),
              )
              .toList();
          final sample = complete.length > 3
              ? complete.sublist(complete.length - 3)
              : complete;
          final projection = sample.isEmpty
              ? null
              : (sample.fold(Money.zero, (n, m) => n + m.totals.net) ~/
                    sample.length);
          return ListView(
            padding: const EdgeInsets.all(18),
            children: [
              PeriodBar(
                period: period,
                onChanged: (p) => setState(() => period = p),
              ),
              const SizedBox(height: 14),
              const SectionHeading(
                'Receitas e despesas',
                subtitle: 'Últimos 12 meses do período selecionado',
              ),
              const SizedBox(height: 8),
              FinancialCard(
                child: Column(
                  children: [
                    if (prefs.hideAmounts)
                      const Text('Valores ocultos')
                    else ...[
                      SizedBox(
                        height: 210,
                        child: LineSeriesChart(
                          currency: prefs.currency,
                          first: [for (final m in months) m.totals.income],
                          second: [for (final m in months) m.totals.expense],
                          labels: [
                            for (final m in months)
                              DateFormat('MMM', 'pt_BR').format(m.month),
                          ],
                        ),
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '● Receitas',
                            style: TextStyle(
                              color: context.greenColor,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Text(
                            '● Despesas',
                            style: TextStyle(
                              color: context.redColor,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              FinancialCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Média mensal de receitas · ${money(income)}'),
                    const SizedBox(height: 6),
                    Text('Média mensal de despesas · ${money(expense)}'),
                    const SizedBox(height: 10),
                    Text(
                      projection == null
                          ? 'Sem meses completos para estimar.'
                          : 'Estimativa de resultado para o mês seguinte ao período · ${money(projection)}',
                      style: TextStyle(color: context.mutedColor),
                    ),
                    const Text(
                      'Estimativa pela média dos até três meses completos selecionados.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const SectionHeading('Resultados mensais'),
              for (var i = months.length - 1; i >= 0; i--)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    DateFormat('MMMM yyyy', 'pt_BR').format(months[i].month),
                  ),
                  subtitle: Text(
                    'Receitas ${money(months[i].totals.income)} · Despesas ${money(months[i].totals.expense)}'
                    '${prefs.hideAmounts || i == 0 ? '' : '\n${_monthlyVariation(months[i].totals.net, months[i - 1].totals.net)}'}',
                  ),
                  trailing: Text(
                    money(months[i].totals.net),
                    style: TextStyle(
                      color: months[i].totals.net >= 0
                          ? context.greenColor
                          : context.redColor,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

String _monthlyVariation(Object current, Object previous) {
  final change = FinancialRules.changePercent(current, previous);
  if (change == null) return 'Resultado sem base no mês anterior';
  final value = change.abs().toStringAsFixed(1).replaceAll('.', ',');
  return 'Resultado ${change >= 0 ? '↑' : '↓'} $value% vs. mês anterior';
}
