import 'package:material_ui/material_ui.dart' hide LoadingIndicator;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatters/money.dart';
import '../../core/theme/finora_theme.dart';
import '../../core/widgets/finora_widgets.dart';
import '../../domain/analytics.dart';
import '../../domain/finance.dart';
import '../../shared/providers.dart';
import 'charts.dart';
import 'intelligence_widgets.dart';

class TradingScreen extends ConsumerStatefulWidget {
  const TradingScreen({super.key});
  @override
  ConsumerState<TradingScreen> createState() => _TradingScreenState();
}

class _TradingScreenState extends ConsumerState<TradingScreen> {
  Period period = lastDays(30);
  CandleInterval interval = CandleInterval.daily;
  bool average = true;
  int? selected;
  bool compare = false;

  void changePeriod(Period value) => setState(() {
    period = value;
    selected = null;
    final days = calendarDays(value);
    if (interval == CandleInterval.daily && days > 180) {
      interval = days > 730 ? CandleInterval.monthly : CandleInterval.weekly;
    } else if (interval == CandleInterval.weekly && days > 730) {
      interval = CandleInterval.monthly;
    }
  });
  void window(CandleInterval unit, int count) {
    final end = period.end;
    final last = calendarDay(end, -1);
    final start = unit.next(unit.floor(last), 1 - count);
    final first = DateTime(1900);
    changePeriod(Period(start.isBefore(first) ? first : start, end));
  }

  void zoom(bool closer) {
    final count = switch (interval) {
      CandleInterval.daily => calendarDays(period),
      CandleInterval.weekly => (calendarDays(period) / 7).ceil(),
      CandleInterval.monthly =>
        ((period.end.year - period.start.year) * 12 +
                period.end.month -
                period.start.month)
            .clamp(1, 1200),
    };
    final max = switch (interval) {
      CandleInterval.daily => 180,
      CandleInterval.weekly => 104,
      CandleInterval.monthly => 120,
    };
    window(interval, (closer ? (count / 2).ceil() : count * 2).clamp(1, max));
  }

  void navigate(int direction) {
    final next = shiftPeriod(period, direction);
    if (next.start.year < 1900) return;
    final tomorrow = FinancialRules.tomorrow(DateTime.now());
    if (!next.start.isBefore(tomorrow)) return;
    changePeriod(
      Period(next.start, next.end.isAfter(tomorrow) ? tomorrow : next.end),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(analyticsProvider(AnalyticsFilter(period)));
    final prior = compare
        ? ref.watch(analyticsProvider(AnalyticsFilter(shiftPeriod(period, -1))))
        : null;
    final prefs = ref.watch(preferencesProvider).value ?? const Preferences();
    String money(int value) =>
        MoneyFormat.format(value, prefs.currency, hidden: prefs.hideAmounts);
    return Scaffold(
      appBar: AppBar(title: const Text('Trading View')),
      body: state.when(
        loading: () => const LoadingIndicator(),
        error: (_, _) => const Center(child: Text('Dados indisponíveis.')),
        data: (snapshot) {
          final candles = snapshot.candles(interval);
          final index = selected != null && selected! < candles.length
              ? selected!
              : candles.length - 1;
          final candle = index >= 0 ? candles[index] : null;
          final high = candles.isEmpty
              ? snapshot.opening
              : candles.map((c) => c.high).reduce((a, b) => a > b ? a : b);
          final low = candles.isEmpty
              ? snapshot.opening
              : candles.map((c) => c.low).reduce((a, b) => a < b ? a : b);
          return ListView(
            padding: const EdgeInsets.all(18),
            children: [
              Text(
                'Movimentação financeira',
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              Text(
                'Candles calculados a partir do saldo e dos lançamentos realizados.',
                style: TextStyle(color: context.mutedColor, fontSize: 13),
              ),
              const SizedBox(height: 14),
              PeriodBar(period: period, onChanged: changePeriod),
              const SizedBox(height: 10),
              PeriodSelector(
                labels: [for (final unit in CandleInterval.values) unit.label],
                selected: interval.index,
                onChanged: (i) {
                  final unit = CandleInterval.values[i];
                  setState(() => interval = unit);
                  window(unit, switch (unit) {
                    CandleInterval.daily => 30,
                    CandleInterval.weekly => 12,
                    CandleInterval.monthly => 12,
                  });
                },
              ),
              const SizedBox(height: 12),
              FinancialCard(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Saldo por intervalo',
                            style: TextStyle(
                              color: context.mutedColor,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Ampliar período',
                          icon: const Icon(Icons.zoom_out),
                          onPressed: () => zoom(false),
                        ),
                        IconButton(
                          tooltip: 'Reduzir período',
                          icon: const Icon(Icons.zoom_in),
                          onPressed: () => zoom(true),
                        ),
                      ],
                    ),
                    if (prefs.hideAmounts)
                      const SizedBox(
                        height: 150,
                        child: Center(child: Text('Valores ocultos')),
                      )
                    else
                      SizedBox(
                        height: 260,
                        child: CandleChart(
                          candles: candles,
                          selected: index,
                          showAverage: average,
                          onSelected: (i) => setState(() => selected = i),
                          onNavigate: navigate,
                        ),
                      ),
                    if (!prefs.hideAmounts && candle != null) ...[
                      const Divider(),
                      Text(
                        'Abertura ${money(candle.open)} · Fechamento ${money(candle.close)}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'Máxima ${money(candle.high)} · Mínima ${money(candle.low)}',
                        style: TextStyle(
                          fontSize: 12,
                          color: context.mutedColor,
                        ),
                      ),
                      Text(
                        'Volume ${money(candle.volume)} · ${candle.count} movimentações',
                        style: TextStyle(
                          fontSize: 12,
                          color: context.mutedColor,
                        ),
                      ),
                    ],
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Média móvel de 5 intervalos'),
                      value: average,
                      onChanged: (v) => setState(() => average = v),
                    ),
                  ],
                ),
              ),
              if (snapshot.days.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Sem movimentações no período. Os candles permanecem no saldo de abertura.',
                    style: TextStyle(color: context.mutedColor, fontSize: 12),
                  ),
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: _Stat('Máxima do período', money(high))),
                  const SizedBox(width: 8),
                  Expanded(child: _Stat('Mínima do período', money(low))),
                ],
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Comparar período anterior'),
                value: compare,
                onChanged: (v) => setState(() => compare = v),
              ),
              if (prior != null)
                prior.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (_, _) => const Text('Comparação indisponível.'),
                  data: (p) => FinancialCard(
                    child: Text(
                      'Resultado anterior ${money(p.income - p.expense)} · atual ${money(snapshot.income - snapshot.expense)}',
                    ),
                  ),
                ),
              Text(
                'Arraste o gráfico para navegar pelo histórico ou use o seletor de datas.',
                style: TextStyle(color: context.mutedColor, fontSize: 12),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String title, value;
  const _Stat(this.title, this.value);
  @override
  Widget build(BuildContext context) => FinancialCard(
    padding: const EdgeInsets.all(12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: TextStyle(color: context.mutedColor, fontSize: 12)),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}
