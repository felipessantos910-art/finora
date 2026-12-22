import 'package:material_ui/material_ui.dart' hide LoadingIndicator;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/formatters/money.dart';
import '../../core/theme/finora_theme.dart';
import '../../core/widgets/finora_widgets.dart';
import '../../data/finance_repository.dart';
import '../../domain/analytics.dart';
import '../../domain/finance.dart';
import '../../shared/providers.dart';
import '../intelligence/analysis_hub.dart';
import '../intelligence/charts.dart';
import '../intelligence/intelligence_widgets.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});
  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);

  @override
  Widget build(BuildContext context) {
    final prefsState = ref.watch(preferencesProvider);
    final prefs = prefsState.value;
    if (prefsState.hasError) {
      return const Center(child: Text('Não foi possível carregar o panorama.'));
    }
    if (prefs == null) return const LoadingIndicator();
    final period = Period.month(month);
    final previous = Period.month(DateTime(month.year, month.month - 1));
    final current = ref.watch(analyticsProvider(AnalyticsFilter(period)));
    final prior = ref.watch(analyticsProvider(AnalyticsFilter(previous)));
    final categories = ref.watch(
      breakdownProvider(AnalyticsFilter(period, kind: EntryKind.expense)),
    );
    final end = period.end.isBefore(FinancialRules.tomorrow(DateTime.now()))
        ? period.end
        : FinancialRules.tomorrow(DateTime.now());
    final sixMonths = Period(DateTime(month.year, month.month - 5), end);
    final history = prefs.showChart
        ? ref.watch(analyticsProvider(AnalyticsFilter(sixMonths)))
        : null;
    final recent = prefs.showRecent
        ? ref.watch(entriesProvider(HistoryQuery(period: period, limit: 5)))
        : null;
    final alerts = ref.watch(alertsProvider).value ?? const <FinancialAlert>[];
    final unread = alerts.any((a) => !a.read);
    final name = prefs.displayName.trim();
    final initials = name.isEmpty
        ? 'F'
        : name
              .split(RegExp(r'\s+'))
              .take(2)
              .map((part) => part.characters.first.toUpperCase())
              .join();

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
        children: [
          Row(
            children: [
              InkWell(
                customBorder: const CircleBorder(),
                onTap: () => context.go('/profile'),
                child: CircleAvatar(
                  radius: 22,
                  backgroundColor: context.greenColor.withValues(alpha: .14),
                  child: Text(
                    initials,
                    style: TextStyle(
                      color: context.greenColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name.isEmpty ? 'Olá!' : 'Olá, $name!',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      'Seu panorama financeiro',
                      style: TextStyle(fontSize: 12, color: context.mutedColor),
                    ),
                  ],
                ),
              ),
              _HeaderButton(
                icon: Icons.search_rounded,
                tooltip: 'Buscar transações',
                onTap: () => context.push('/search'),
              ),
              _HeaderButton(
                icon: Icons.notifications_none_rounded,
                tooltip: 'Alertas',
                badge: unread,
                onTap: () => context.push('/alerts'),
              ),
              _HeaderButton(
                icon: Icons.settings_outlined,
                tooltip: 'Configurações',
                onTap: () => context.go('/profile'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          MonthStrip(month: month, onChanged: (m) => setState(() => month = m)),
          const SizedBox(height: 14),
          if (current.hasError || prior.hasError)
            const Text('Resumo indisponível.')
          else if (current.isLoading || prior.isLoading)
            const LoadingIndicator()
          else ...[
            _Overview(
              snapshot: current.requireValue,
              previous: prior.requireValue,
              prefs: prefs,
              currentMonth:
                  month.year == DateTime.now().year &&
                  month.month == DateTime.now().month,
              onToggle: () => ref
                  .read(repositoryProvider)
                  .savePreferences(
                    prefs.copyWith(hideAmounts: !prefs.hideAmounts),
                  ),
            ),
            const SizedBox(height: 10),
            _PerformanceCard(
              snapshot: current.requireValue,
              previous: prior.requireValue,
              prefs: prefs,
            ),
            const SizedBox(height: 20),
            const SectionHeading(
              'Ferramentas',
              subtitle: 'Explore e organize suas finanças',
            ),
            const SizedBox(height: 10),
            ToolGrid(
              items: [
                for (final item in analysisTools)
                  if (prefs.showPlanning ||
                      !['/goals', '/planning'].contains(item.route))
                    item,
              ],
            ),
            if (prefs.showChart && history != null && history.hasValue) ...[
              const SizedBox(height: 20),
              _PreviewCard(
                title: 'Trading View',
                icon: Icons.candlestick_chart_outlined,
                route: '/analysis/trading',
                child: prefs.hideAmounts
                    ? const Text('Valores ocultos')
                    : SizedBox(
                        height: 150,
                        child: CandleChart(
                          candles: current.requireValue.candles(
                            CandleInterval.daily,
                          ),
                        ),
                      ),
              ),
              const SizedBox(height: 12),
              _PreviewCard(
                title: 'Mapa de calor',
                icon: Icons.grid_view_rounded,
                route: '/analysis/heatmap',
                child: prefs.hideAmounts
                    ? const Text('Valores ocultos')
                    : HeatmapGrid(
                        period: history.requireValue.period,
                        days: history.requireValue.days,
                      ),
              ),
              const SizedBox(height: 12),
              _PreviewCard(
                title: 'Distribuição por categoria',
                icon: Icons.donut_large_rounded,
                route: '/analysis/categories',
                child: categories.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (_, _) => const Text('Dados indisponíveis.'),
                  data: (items) => items.isEmpty
                      ? const Text('Sem despesas no mês.')
                      : prefs.hideAmounts
                      ? const Text('Valores ocultos')
                      : Row(
                          children: [
                            SizedBox(
                              width: 92,
                              height: 92,
                              child: DonutChart(totals: items),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                children: [
                                  for (final item in items.take(4))
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.circle,
                                          size: 9,
                                          color: CategoryIcon.colorFor(
                                            item.category.color,
                                          ),
                                        ),
                                        const SizedBox(width: 5),
                                        Expanded(
                                          child: Text(
                                            item.category.name,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          '${(item.amount * 100 / current.requireValue.expense).round()}%',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: context.mutedColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 12),
              _PreviewCard(
                title: 'Tendência financeira',
                icon: Icons.trending_up_rounded,
                route: '/analysis/trends',
                child: prefs.hideAmounts
                    ? const Text('Valores ocultos')
                    : Builder(
                        builder: (context) {
                          final months = monthlyPoints(
                            history.requireValue,
                            maxMonths: 6,
                          );
                          return SizedBox(
                            height: 150,
                            child: LineSeriesChart(
                              first: [for (final m in months) m.totals.income],
                              second: [
                                for (final m in months) m.totals.expense,
                              ],
                              labels: [
                                for (final m in months)
                                  DateFormat('MMM', 'pt_BR').format(m.month),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
            if (prefs.showRecent && recent != null) ...[
              const SizedBox(height: 18),
              SectionHeading(
                'Últimas transações',
                action: TextButton(
                  onPressed: () => context.go('/transactions'),
                  child: const Text('Ver todas →'),
                ),
              ),
              recent.when(
                loading: () => const LinearProgressIndicator(),
                error: (_, _) => const Text('Dados indisponíveis.'),
                data: (items) => items.isEmpty
                    ? EmptyState(
                        icon: Icons.receipt_long_outlined,
                        title: 'Nenhuma transação',
                        message: 'Registre sua primeira movimentação.',
                        action: TextButton(
                          onPressed: () => context.push('/transaction/new'),
                          child: const Text('Adicionar transação'),
                        ),
                      )
                    : Column(
                        children: [
                          for (final entry in items)
                            TransactionTile(
                              entry: entry,
                              preferences: prefs,
                              onTap: () => context.push('/entry/${entry.id}'),
                            ),
                        ],
                      ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _HeaderButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool badge;
  const _HeaderButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.badge = false,
  });
  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          onPressed: onTap,
          constraints: const BoxConstraints.tightFor(width: 36, height: 40),
          padding: EdgeInsets.zero,
          icon: Icon(icon, size: 22),
        ),
        if (badge)
          Positioned(
            top: 4,
            right: 4,
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: context.greenColor,
                shape: BoxShape.circle,
              ),
            ),
          ),
      ],
    ),
  );
}

class _PerformanceCard extends StatelessWidget {
  final AnalyticsSnapshot snapshot, previous;
  final Preferences prefs;
  const _PerformanceCard({
    required this.snapshot,
    required this.previous,
    required this.prefs,
  });
  @override
  Widget build(BuildContext context) {
    final net = snapshot.income - snapshot.expense;
    final old = previous.income - previous.expense;
    final count = snapshot.days.fold<int>(0, (n, d) => n + d.count);
    return FinancialCard(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Resultado do mês',
                  style: TextStyle(fontSize: 12, color: context.mutedColor),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    MoneyFormat.format(
                      net,
                      prefs.currency,
                      hidden: prefs.hideAmounts,
                    ),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: net >= 0 ? context.greenColor : context.redColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Vs. mês anterior',
                  style: TextStyle(fontSize: 12, color: context.mutedColor),
                ),
                Text(
                  variation(net, old, prefs.hideAmounts),
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'Registros',
                style: TextStyle(fontSize: 12, color: context.mutedColor),
              ),
              Text(
                '$count',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Overview extends StatelessWidget {
  final AnalyticsSnapshot snapshot, previous;
  final Preferences prefs;
  final bool currentMonth;
  final VoidCallback onToggle;
  const _Overview({
    required this.snapshot,
    required this.previous,
    required this.prefs,
    required this.currentMonth,
    required this.onToggle,
  });
  @override
  Widget build(BuildContext context) {
    final hero = _BalanceHero(
      snapshot: snapshot,
      previous: previous,
      prefs: prefs,
      currentMonth: currentMonth,
      onToggle: onToggle,
    );
    final income = _MetricCard(
      label: 'Receitas',
      value: snapshot.income,
      old: previous.income,
      prefs: prefs,
      positive: true,
    );
    final expense = _MetricCard(
      label: 'Despesas',
      value: snapshot.expense,
      old: previous.expense,
      prefs: prefs,
      positive: false,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 620) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 2, child: hero),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  children: [income, const SizedBox(height: 10), expense],
                ),
              ),
            ],
          );
        }
        return Column(
          children: [
            hero,
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: income),
                const SizedBox(width: 10),
                Expanded(child: expense),
              ],
            ),
          ],
        );
      },
    );
  }
}

String variation(int current, int old, bool hidden) {
  if (hidden) return 'Valores ocultos';
  final percent = FinancialRules.changePercent(current, old);
  if (percent == null) return 'Sem base anterior';
  return '${percent >= 0 ? '↑' : '↓'} ${percent.abs().toStringAsFixed(1).replaceAll('.', ',')}%';
}

class _BalanceHero extends StatelessWidget {
  final AnalyticsSnapshot snapshot, previous;
  final Preferences prefs;
  final bool currentMonth;
  final VoidCallback onToggle;
  const _BalanceHero({
    required this.snapshot,
    required this.previous,
    required this.prefs,
    required this.currentMonth,
    required this.onToggle,
  });
  @override
  Widget build(BuildContext context) {
    final series = <int>[snapshot.opening];
    var balance = snapshot.opening;
    for (final d in snapshot.days) {
      balance += d.net;
      series.add(balance);
    }
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: context.borderColor),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            context.cardColor,
            Color.lerp(
              context.cardColor,
              context.greenColor,
              context.isDark ? .09 : .04,
            )!,
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  currentMonth ? 'Saldo atual' : 'Saldo ao fim do período',
                  style: TextStyle(
                    fontSize: 14,
                    color: context.mutedColor,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              IconButton(
                tooltip: prefs.hideAmounts
                    ? 'Mostrar valores'
                    : 'Ocultar valores',
                onPressed: onToggle,
                constraints: const BoxConstraints.tightFor(
                  width: 36,
                  height: 32,
                ),
                padding: EdgeInsets.zero,
                icon: Icon(
                  prefs.hideAmounts
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 19,
                  color: context.mutedColor,
                ),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    MoneyFormat.format(
                      snapshot.closing,
                      prefs.currency,
                      hidden: prefs.hideAmounts,
                    ),
                    style: const TextStyle(
                      fontSize: 29,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -.8,
                    ),
                  ),
                ),
              ),
              if (prefs.showChart && !prefs.hideAmounts) ...[
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: SizedBox(
                    height: 50,
                    child: LineSeriesChart(first: series, axes: false),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${variation(snapshot.closing, previous.closing, prefs.hideAmounts)} · vs. mês anterior',
            style: TextStyle(
              fontSize: 12,
              color: snapshot.closing >= previous.closing
                  ? context.greenColor
                  : context.redColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  final String label;
  final int value, old;
  final Preferences prefs;
  final bool positive;
  const _MetricCard({
    required this.label,
    required this.value,
    required this.old,
    required this.prefs,
    required this.positive,
  });
  @override
  Widget build(BuildContext context) {
    final color = positive ? context.greenColor : context.redColor;
    return FinancialCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 3,
                height: 19,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  '$label · mês',
                  style: TextStyle(color: context.mutedColor, fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              MoneyFormat.format(
                value,
                prefs.currency,
                hidden: prefs.hideAmounts,
              ),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
          ),
          Text(
            variation(value, old, prefs.hideAmounts),
            style: TextStyle(fontSize: 11, color: color),
          ),
        ],
      ),
    );
  }
}

class _PreviewCard extends StatelessWidget {
  final String title, route;
  final IconData icon;
  final Widget child;
  const _PreviewCard({
    required this.title,
    required this.route,
    required this.icon,
    required this.child,
  });
  @override
  Widget build(BuildContext context) => FinancialCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: context.greenColor, size: 21),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Abrir $title',
              onPressed: () => context.push(route),
              icon: const Icon(Icons.open_in_new_rounded, size: 18),
            ),
          ],
        ),
        const SizedBox(height: 6),
        child,
      ],
    ),
  );
}
