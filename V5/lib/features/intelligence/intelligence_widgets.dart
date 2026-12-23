import '../../domain/money.dart';

import 'dart:math' as math;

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
import '../planning/planning_widgets.dart';

int calendarDays(Period p) => DateTime.utc(
  p.end.year,
  p.end.month,
  p.end.day,
).difference(DateTime.utc(p.start.year, p.start.month, p.start.day)).inDays;

Period shiftPeriod(Period p, int direction) => Period(
  calendarDay(p.start, calendarDays(p) * direction),
  calendarDay(p.end, calendarDays(p) * direction),
);

Period lastDays(int days, {DateTime? now}) {
  final today = calendarDay(now ?? DateTime.now());
  return Period(calendarDay(today, 1 - days), calendarDay(today, 1));
}

String periodText(Period p) => rangeLabel(p.start, p.end);

Future<Period?> pickAnalysisPeriod(BuildContext context, Period current) async {
  final today = calendarDay(DateTime.now());
  final first = DateTime(1900);
  final start = current.start.isBefore(first)
      ? first
      : current.start.isAfter(today)
      ? today
      : current.start;
  final last = calendarDay(current.end, -1);
  final end = last.isAfter(today)
      ? today
      : last.isBefore(start)
      ? start
      : last;
  final result = await showDateRangePicker(
    context: context,
    firstDate: first,
    lastDate: today,
    initialDateRange: DateTimeRange(start: start, end: end),
    locale: const Locale('pt', 'BR'),
  );
  return result == null ? null : Period.days(result.start, result.end);
}

class PeriodBar extends StatelessWidget {
  final Period period;
  final ValueChanged<Period> onChanged;
  final bool allowShift;
  const PeriodBar({
    super.key,
    required this.period,
    required this.onChanged,
    this.allowShift = true,
  });
  @override
  Widget build(BuildContext context) => FinancialCard(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    child: Row(
      children: [
        if (allowShift)
          IconButton(
            tooltip: 'Período anterior',
            icon: const Icon(Icons.chevron_left),
            onPressed: period.start.year <= 1900
                ? null
                : () => onChanged(shiftPeriod(period, -1)),
          ),
        Expanded(
          child: InkWell(
            onTap: () async {
              final p = await pickAnalysisPeriod(context, period);
              if (p != null) onChanged(p);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.calendar_today_outlined,
                    size: 17,
                    color: context.greenColor,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      periodText(period),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (allowShift)
          IconButton(
            tooltip: 'Próximo período',
            icon: const Icon(Icons.chevron_right),
            onPressed:
                !period.end.isBefore(FinancialRules.tomorrow(DateTime.now()))
                ? null
                : () {
                    final next = shiftPeriod(period, 1);
                    final tomorrow = FinancialRules.tomorrow(DateTime.now());
                    onChanged(
                      Period(
                        next.start,
                        next.end.isAfter(tomorrow) ? tomorrow : next.end,
                      ),
                    );
                  },
          ),
      ],
    ),
  );
}

class SectionHeading extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? action;
  const SectionHeading(this.title, {super.key, this.subtitle, this.action});
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.center,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
            ),
            if (subtitle != null)
              Text(
                subtitle!,
                style: TextStyle(fontSize: 12, color: context.mutedColor),
              ),
          ],
        ),
      ),
      ?action,
    ],
  );
}

class HeatmapGrid extends StatefulWidget {
  final Period period;
  final List<DailyMovement> days;
  final ValueChanged<DateTime>? onDay;
  const HeatmapGrid({
    super.key,
    required this.period,
    required this.days,
    this.onDay,
  });
  @override
  State<HeatmapGrid> createState() => _HeatmapGridState();
}

class _HeatmapGridState extends State<HeatmapGrid> {
  final controller = ScrollController();
  DateTime? selected;
  void endScroll() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted && controller.hasClients) {
      controller.jumpTo(controller.position.maxScrollExtent);
    }
  });
  @override
  void initState() {
    super.initState();
    endScroll();
  }

  @override
  void didUpdateWidget(covariant HeatmapGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.period != widget.period) {
      selected = null;
      endScroll();
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final first = CandleInterval.weekly.floor(widget.period.start);
    final count =
        (DateTime.utc(
                  widget.period.end.year,
                  widget.period.end.month,
                  widget.period.end.day,
                )
                .difference(DateTime.utc(first.year, first.month, first.day))
                .inDays +
            6) ~/
        7;
    final values = {for (final d in widget.days) d.date: d};
    final maximum = widget.days.fold(
      Money.zero,
      (m, d) => maxMoney(m, d.volume),
    );
    final dark = context.isDark;
    Color shadeRatio(double ratio) {
      if (ratio <= 0) {
        return dark ? const Color(0xff24282b) : const Color(0xffe1e6e3);
      }
      return Color.lerp(
        dark ? const Color(0xff164433) : const Color(0xffb0dfc4),
        context.greenColor,
        math.sqrt(ratio).clamp(0.0, 1.0),
      )!;
    }

    Color shade(Money amount) =>
        shadeRatio(maximum.isZero ? 0 : amount / maximum);

    const names = ['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 176,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              SizedBox(
                width: 32,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    for (final day in names)
                      SizedBox(
                        height: 20,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            day,
                            style: TextStyle(
                              fontSize: 10,
                              color: context.mutedColor,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  controller: controller,
                  scrollDirection: Axis.horizontal,
                  itemCount: math.max(0, count),
                  itemBuilder: (context, week) {
                    final start = calendarDay(first, week * 7);
                    final previous = calendarDay(start, -7);
                    final month = week == 0 || start.month != previous.month
                        ? DateFormat.MMM('pt_BR')
                              .format(start)
                              .replaceAll('.', '')
                        : '';
                    return SizedBox(
                      width: 23,
                      child: Column(
                        children: [
                          SizedBox(
                            height: 22,
                            width: 23,
                            child: OverflowBox(
                              maxWidth: 34,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                month,
                                style: TextStyle(
                                  fontSize: 10,
                                  color: context.mutedColor,
                                ),
                              ),
                            ),
                          ),
                          for (var i = 0; i < 7; i++)
                            Builder(
                              builder: (context) {
                                final day = calendarDay(start, i);
                                final inRange =
                                    !day.isBefore(widget.period.start) &&
                                    day.isBefore(widget.period.end);
                                final movement = values[day];
                                return Padding(
                                  padding: const EdgeInsets.all(2),
                                  child: SizedBox(
                                    height: 16,
                                    width: 19,
                                    child: !inRange
                                        ? null
                                        : Semantics(
                                            button: widget.onDay != null,
                                            label:
                                                '${shortDate(day)}, ${movement?.count ?? 0} movimentações',
                                            child: InkWell(
                                              borderRadius:
                                                  BorderRadius.circular(3),
                                              onTap: widget.onDay == null
                                                  ? null
                                                  : () {
                                                      setState(
                                                        () => selected = day,
                                                      );
                                                      widget.onDay!(day);
                                                    },
                                              child: DecoratedBox(
                                                decoration: BoxDecoration(
                                                  color: shade(
                                                    movement?.volume ??
                                                        Money.zero,
                                                  ),
                                                  borderRadius:
                                                      BorderRadius.circular(3),
                                                  border: selected == day
                                                      ? Border.all(
                                                          color: context
                                                              .greenColor,
                                                          width: 2,
                                                        )
                                                      : null,
                                                ),
                                              ),
                                            ),
                                          ),
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text(
              'Menor',
              style: TextStyle(fontSize: 11, color: context.mutedColor),
            ),
            const SizedBox(width: 5),
            for (final fraction in [0.0, .12, .35, .65, 1.0])
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 2),
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: shadeRatio(fraction),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            const SizedBox(width: 5),
            Text(
              'Maior',
              style: TextStyle(fontSize: 11, color: context.mutedColor),
            ),
          ],
        ),
      ],
    );
  }
}

Future<void> showDayDetails(
  BuildContext context,
  DateTime date, {
  EntryKind? kind,
  int? categoryId,
}) => showModalBottomSheet<void>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  builder: (_) => DayDetails(date: date, kind: kind, categoryId: categoryId),
);

class DayDetails extends ConsumerStatefulWidget {
  final DateTime date;
  final EntryKind? kind;
  final int? categoryId;
  const DayDetails({super.key, required this.date, this.kind, this.categoryId});
  @override
  ConsumerState<DayDetails> createState() => _DayDetailsState();
}

class _DayDetailsState extends ConsumerState<DayDetails> {
  int limit = 50;
  @override
  Widget build(BuildContext context) {
    final period = Period.days(widget.date, widget.date);
    final filter = AnalyticsFilter(
      period,
      kind: widget.kind,
      categoryId: widget.categoryId,
    );
    final summary = ref.watch(analyticsProvider(filter));
    final categories = ref.watch(breakdownProvider(filter));
    final entries = ref.watch(
      entriesProvider(
        HistoryQuery(
          kind: widget.kind,
          categoryId: widget.categoryId,
          period: Period.days(widget.date, widget.date),
          limit: limit,
        ),
      ),
    );
    final prefs = ref.watch(preferencesProvider).value ?? Preferences();
    return FractionallySizedBox(
      heightFactor: .75,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              shortDate(widget.date),
              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w600),
            ),
            if (summary.hasValue)
              Text(
                '${MoneyFormat.format(summary.requireValue.income + summary.requireValue.expense, prefs.currency, hidden: prefs.hideAmounts)} · ${summary.requireValue.days.fold<int>(0, (n, d) => n + d.count)} movimentações',
                style: TextStyle(color: context.mutedColor),
              ),
            if (categories.hasValue && categories.requireValue.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  categories.requireValue
                      .map((c) => c.category.name)
                      .join(' · '),
                  style: TextStyle(fontSize: 12, color: context.mutedColor),
                ),
              ),
            const SizedBox(height: 8),
            Expanded(
              child: entries.when(
                loading: () => const LoadingIndicator(),
                error: (_, _) =>
                    const Center(child: Text('Dados indisponíveis.')),
                data: (items) => items.isEmpty
                    ? const Center(child: Text('Sem movimentações neste dia.'))
                    : ListView.builder(
                        itemCount:
                            items.length + (items.length == limit ? 1 : 0),
                        itemBuilder: (_, i) {
                          if (i == items.length) {
                            return TextButton(
                              onPressed: () => setState(() => limit += 50),
                              child: const Text('Carregar mais'),
                            );
                          }
                          final entry = items[i];
                          return TransactionTile(
                            entry: entry,
                            preferences: prefs,
                            onTap: () {
                              final router = GoRouter.of(context);
                              Navigator.pop(context);
                              router.push('/entry/${entry.id}');
                            },
                          );
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CategoryEntriesScreen extends ConsumerStatefulWidget {
  final int categoryId;
  final Period period;
  const CategoryEntriesScreen({
    super.key,
    required this.categoryId,
    required this.period,
  });
  @override
  ConsumerState<CategoryEntriesScreen> createState() =>
      _CategoryEntriesScreenState();
}

class _CategoryEntriesScreenState extends ConsumerState<CategoryEntriesScreen> {
  int limit = 50;
  @override
  Widget build(BuildContext context) {
    final entries = ref.watch(
      entriesProvider(
        HistoryQuery(
          categoryId: widget.categoryId,
          period: widget.period,
          limit: limit,
        ),
      ),
    );
    final category = ref
        .watch(categoriesProvider)
        .value
        ?.where((c) => c.id == widget.categoryId)
        .firstOrNull;
    final prefs = ref.watch(preferencesProvider).value ?? Preferences();
    return Scaffold(
      appBar: AppBar(title: Text(category?.name ?? 'Categoria')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              periodText(widget.period),
              style: TextStyle(color: context.mutedColor),
            ),
          ),
          Expanded(
            child: entries.when(
              loading: () => const LoadingIndicator(),
              error: (_, _) =>
                  const Center(child: Text('Dados indisponíveis.')),
              data: (items) => items.isEmpty
                  ? const Center(child: Text('Sem movimentações no período.'))
                  : ListView.builder(
                      padding: const EdgeInsets.all(18),
                      itemCount: items.length + (items.length == limit ? 1 : 0),
                      itemBuilder: (_, i) {
                        if (i == items.length) {
                          return TextButton(
                            onPressed: () => setState(() => limit += 50),
                            child: const Text('Carregar mais'),
                          );
                        }
                        return TransactionTile(
                          entry: items[i],
                          preferences: prefs,
                          onTap: () => context.push('/entry/${items[i].id}'),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class MonthStrip extends StatelessWidget {
  final DateTime month;
  final ValueChanged<DateTime> onChanged;
  const MonthStrip({super.key, required this.month, required this.onChanged});
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final current = DateTime(now.year, now.month);
    final selected = DateTime(month.year, month.month);
    return FinancialCard(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Mês anterior',
            icon: const Icon(Icons.chevron_left),
            onPressed: () =>
                onChanged(DateTime(selected.year, selected.month - 1)),
          ),
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              reverse: true,
              child: Row(
                children: [
                  for (var i = -1; i <= 1; i++)
                    Builder(
                      builder: (context) {
                        final date = DateTime(
                          selected.year,
                          selected.month + i,
                        );
                        if (date.isAfter(current)) {
                          return const SizedBox.shrink();
                        }
                        final active = date == selected;
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: ChoiceChip(
                            selected: active,
                            onSelected: (_) => onChanged(date),
                            label: Text(
                              DateFormat(
                                'MMM yy',
                                'pt_BR',
                              ).format(date).replaceAll('.', ''),
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
          ),
          IconButton(
            tooltip: 'Escolher data',
            icon: const Icon(Icons.calendar_month_outlined),
            onPressed: () async {
              final day = await showDatePicker(
                context: context,
                initialDate: selected,
                firstDate: DateTime(1900),
                lastDate: now,
                locale: const Locale('pt', 'BR'),
              );
              if (day != null) onChanged(DateTime(day.year, day.month));
            },
          ),
          IconButton(
            tooltip: 'Próximo mês',
            icon: const Icon(Icons.chevron_right),
            onPressed: selected.isBefore(current)
                ? () => onChanged(DateTime(selected.year, selected.month + 1))
                : null,
          ),
        ],
      ),
    );
  }
}

List<MonthPoint> monthlyPoints(AnalyticsSnapshot data, {int maxMonths = 12}) {
  if (!data.period.end.isAfter(data.period.start)) return const [];
  final last = calendarDay(data.period.end, -1);
  final lastMonth = DateTime(last.year, last.month);
  final earliest = DateTime(last.year, last.month - maxMonths + 1);
  final start = data.period.start.isAfter(earliest)
      ? data.period.start
      : earliest;
  final first = DateTime(start.year, start.month);
  final totals = <DateTime, Totals>{};
  for (final d in data.days) {
    final key = DateTime(d.date.year, d.date.month);
    final old = totals[key] ?? Totals();
    totals[key] = Totals(
      income: old.income + d.income,
      expense: old.expense + d.expense,
      incomeCount: old.incomeCount,
    );
  }
  final count =
      (lastMonth.year - first.year) * 12 + lastMonth.month - first.month + 1;
  return [
    for (var i = 0; i < count; i++)
      MonthPoint(
        DateTime(first.year, first.month + i),
        totals[DateTime(first.year, first.month + i)] ?? Totals(),
      ),
  ];
}
