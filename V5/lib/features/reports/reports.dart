import '../../domain/money.dart';

import 'package:material_ui/material_ui.dart' hide LoadingIndicator;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/formatters/money.dart';
import '../../core/theme/finora_theme.dart';
import '../../core/widgets/finora_widgets.dart';
import '../../domain/finance.dart';
import '../../shared/providers.dart';

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});
  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  int tab = 0;
  late Period period = Period.month(DateTime.now());
  bool custom = false;
  Period? trendPeriod;

  Period get defaultTrend {
    final today = DateTime.now();
    return Period(
      DateTime(today.year, today.month - 11),
      FinancialRules.tomorrow(today),
    );
  }

  Period get activePeriod => tab == 2 ? trendPeriod ?? defaultTrend : period;

  Future<void> pickPeriod() async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100, 12, 31),
      locale: const Locale('pt', 'BR'),
      initialDateRange: DateTimeRange(
        start: activePeriod.start,
        end: activePeriod.end.subtract(const Duration(days: 1)),
      ),
    );
    if (range != null && mounted) {
      setState(() {
        if (tab == 2) {
          trendPeriod = Period.days(range.start, range.end);
        } else {
          period = Period.days(range.start, range.end);
          custom = true;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(preferencesProvider);
    final selected = activePeriod;
    final totals = ref.watch(totalsProvider(selected));
    final isCustom = tab == 2 ? trendPeriod != null : custom;
    final prevPeriod = isCustom
        ? Period(
            selected.start.subtract(selected.end.difference(selected.start)),
            selected.start,
          )
        : Period.month(DateTime(selected.start.year, selected.start.month - 1));
    final previous = ref.watch(totalsProvider(prevPeriod));
    final categories = ref.watch(categoryTotalsProvider(selected));
    final months = ref.watch(periodMonthsProvider(selected));
    final states = [prefs, totals, previous, categories, months];
    final periodLabel = isCustom || tab == 2
        ? '${DateFormat('dd/MM/yy').format(selected.start)} a ${DateFormat('dd/MM/yy').format(selected.end.subtract(const Duration(days: 1)))}'
        : DateFormat('MMMM yyyy', 'pt_BR').format(period.start);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Relatórios'),
        actions: [
          IconButton(
            tooltip: 'Selecionar período',
            icon: const Icon(Icons.calendar_month_outlined),
            onPressed: pickPeriod,
          ),
        ],
      ),
      body: states.any((v) => v.hasError)
          ? const Center(
              child: Text('Não foi possível carregar os relatórios.'),
            )
          : states.any((v) => v.isLoading)
          ? const LoadingIndicator()
          : SafeArea(
              top: false,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 20),
                children: [
                  PeriodSelector(
                    labels: const ['Resumo', 'Categorias', 'Por período'],
                    selected: tab,
                    onChanged: (i) => setState(() => tab = i),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          periodLabel,
                          style: TextStyle(
                            color: context.mutedColor,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      if (isCustom)
                        TextButton(
                          onPressed: () => setState(() {
                            if (tab == 2) {
                              trendPeriod = null;
                            } else {
                              period = Period.month(DateTime.now());
                              custom = false;
                            }
                          }),
                          child: Text(tab == 2 ? 'Padrão' : 'Mês atual'),
                        ),
                      IconButton(
                        tooltip: 'Alterar período',
                        onPressed: pickPeriod,
                        icon: const Icon(
                          Icons.edit_calendar_outlined,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (tab == 0) ...[
                    _SummaryCard(
                      totals: totals.requireValue,
                      prefs: prefs.requireValue,
                    ),
                    const SizedBox(height: 12),
                    FinancialCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Média de despesas',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            MoneyFormat.format(
                              totals.requireValue.expenseCount == 0
                                  ? 0
                                  : (totals.requireValue.expense +
                                            totals.requireValue.expenseCount ~/
                                                2) ~/
                                        totals.requireValue.expenseCount,
                              prefs.requireValue.currency,
                              hidden: prefs.requireValue.hideAmounts,
                            ),
                            style: const TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Comparação com período anterior',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _comparison(
                              totals.requireValue.net,
                              previous.requireValue.net,
                              prefs.requireValue.hideAmounts,
                            ),
                            style: TextStyle(color: context.mutedColor),
                          ),
                        ],
                      ),
                    ),
                  ] else if (tab == 1) ...[
                    _CategoryReport(
                      items: categories.requireValue,
                      prefs: prefs.requireValue,
                    ),
                  ] else ...[
                    _SummaryCard(
                      totals: totals.requireValue,
                      prefs: prefs.requireValue,
                    ),
                    const SizedBox(height: 12),
                    FinancialCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Evolução · até 12 meses do período',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 12),
                          if (prefs.requireValue.hideAmounts)
                            const Text('Valores ocultos')
                          else
                            SizedBox(
                              height: 110,
                              child: FinancialChart(
                                points: months.requireValue,
                                line: true,
                              ),
                            ),
                          const SizedBox(height: 6),
                          Text(
                            'Resultado líquido mensal',
                            style: TextStyle(
                              color: context.mutedColor,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    for (final point in months.requireValue.reversed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: FinancialCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                DateFormat(
                                  'MMMM yyyy',
                                  'pt_BR',
                                ).format(point.month),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 8),
                              _Metric(
                                'Entradas',
                                point.totals.income,
                                prefs.requireValue,
                                context.greenColor,
                              ),
                              _Metric(
                                'Saídas',
                                point.totals.expense,
                                prefs.requireValue,
                                context.redColor,
                              ),
                              _Metric(
                                'Resultado',
                                point.totals.net,
                                prefs.requireValue,
                                null,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
    );
  }

  String _comparison(Object current, Object prior, bool hidden) {
    if (hidden) return 'Valores ocultos';
    final change = FinancialRules.changePercent(current, prior);
    if (change == null) return 'Sem base no período anterior';
    return '${change >= 0 ? '↑' : '↓'} ${change.abs().toStringAsFixed(1).replaceAll('.', ',')}% no resultado';
  }
}

class _Metric extends StatelessWidget {
  final String label;
  final Money amount;
  final Preferences prefs;
  final Color? color;
  const _Metric(this.label, this.amount, this.prefs, this.color);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(
          child: Text(label, style: TextStyle(color: context.mutedColor)),
        ),
        Flexible(
          child: Text(
            MoneyFormat.format(
              amount,
              prefs.currency,
              hidden: prefs.hideAmounts,
            ),
            textAlign: TextAlign.end,
            style: TextStyle(color: color, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

class _SummaryCard extends StatelessWidget {
  final Totals totals;
  final Preferences prefs;
  const _SummaryCard({required this.totals, required this.prefs});
  @override
  Widget build(BuildContext context) => FinancialCard(
    child: Column(
      children: [
        _Metric('Entradas', totals.income, prefs, context.greenColor),
        _Metric('Saídas', totals.expense, prefs, context.redColor),
        Divider(color: context.borderColor),
        _Metric('Resultado líquido', totals.net, prefs, null),
      ],
    ),
  );
}

class _CategoryReport extends StatelessWidget {
  final List<CategoryTotal> items;
  final Preferences prefs;
  const _CategoryReport({required this.items, required this.prefs});
  @override
  Widget build(BuildContext context) {
    final total = items.fold(Money.zero, (sum, e) => sum + e.amount);
    if (items.isEmpty) {
      return const EmptyState(
        icon: Icons.donut_large_outlined,
        title: 'Sem despesas no período',
        message: 'As categorias aparecerão após registrar saídas.',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FinancialCard(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final legend = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final item in items.take(4))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 4,
                            backgroundColor: CategoryIcon.colorFor(
                              item.category.color,
                            ),
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              item.category.name,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                          Text(
                            prefs.hideAmounts
                                ? '••'
                                : '${(item.amount * 100 / total).round()}%',
                            style: TextStyle(
                              fontSize: 12,
                              color: context.mutedColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              );
              final ring = Center(child: DonutChart(totals: items));
              return constraints.maxWidth < 260
                  ? Column(children: [ring, legend])
                  : Row(
                      children: [
                        SizedBox(width: 112, height: 112, child: ring),
                        const SizedBox(width: 12),
                        Expanded(child: legend),
                      ],
                    );
            },
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Ranking de despesas',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        for (final item in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: FinancialCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.category.name,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      Text(
                        MoneyFormat.format(
                          item.amount,
                          prefs.currency,
                          hidden: prefs.hideAmounts,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 9),
                  if (!prefs.hideAmounts)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: LinearProgressIndicator(
                        value: item.amount / total,
                        color: CategoryIcon.colorFor(item.category.color),
                        backgroundColor: context.borderColor,
                        minHeight: 5,
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
