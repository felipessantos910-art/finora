import 'package:intl/intl.dart';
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
  int visibleCount = 24;
  int offset = 0;

  void changePeriod(Period value) => setState(() {
    period = value;
    selected = null;
    offset = 0;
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

  void zoom(bool closer) => setState(() {
    visibleCount =
        (closer ? (visibleCount / 1.5).round() : (visibleCount * 1.5).round())
            .clamp(5, 120);
    selected = null;
  });

  String candlePeriod(FinancialCandle candle) {
    final format = DateFormat('dd/MM/yyyy', 'pt_BR');
    final last = calendarDay(candle.end, -1);
    return candle.start == last
        ? format.format(candle.start)
        : '${format.format(candle.start)} a ${format.format(last)}';
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(analyticsProvider(AnalyticsFilter(period)));
    final prior = compare
        ? ref.watch(analyticsProvider(AnalyticsFilter(shiftPeriod(period, -1))))
        : null;
    final prefs = ref.watch(preferencesProvider).value ?? Preferences();
    String money(Object value) =>
        MoneyFormat.format(value, prefs.currency, hidden: prefs.hideAmounts);
    return Scaffold(
      appBar: AppBar(title: const Text('Trading View')),
      body: state.when(
        loading: () => const LoadingIndicator(),
        error: (_, _) => const Center(child: Text('Dados indisponíveis.')),
        data: (snapshot) {
          final candles = snapshot.candles(interval);
          final maxOffset = (candles.length - visibleCount).clamp(
            0,
            candles.length,
          );
          final shownOffset = offset.clamp(0, maxOffset);
          final end = candles.length - shownOffset;
          final start = (end - visibleCount).clamp(0, end);
          final index =
              selected != null && selected! >= start && selected! < end
              ? selected!
              : end - 1;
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
                  setState(() {
                    interval = unit;
                    offset = 0;
                    selected = null;
                  });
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
                    if (!prefs.hideAmounts && candle != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          '${interval.label} · ${candlePeriod(candle)}',
                          style: TextStyle(
                            color: context.greenColor,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    if (prefs.hideAmounts)
                      const SizedBox(
                        height: 150,
                        child: Center(child: Text('Valores ocultos')),
                      )
                    else
                      CandleViewport(
                        currency: prefs.currency,
                        candles: candles,
                        selected: index,
                        visibleCount: visibleCount,
                        offset: shownOffset,
                        showAverage: average,
                        onSelected: (i) => setState(() => selected = i),
                        onWindow: (count, nextOffset) => setState(() {
                          visibleCount = count;
                          offset = nextOffset;
                          selected = null;
                        }),
                      ),

                    if (!prefs.hideAmounts && candle != null) ...[
                      const Divider(),
                      const SizedBox(height: 5),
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
                'Toque em um candle para ver o período e os valores. Arraste para navegar e use dois dedos para ampliar.',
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
