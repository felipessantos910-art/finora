import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' hide LoadingIndicator;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatters/money.dart';
import '../../core/theme/finora_theme.dart';
import '../../core/widgets/finora_widgets.dart';
import '../../domain/analytics.dart';
import '../../domain/finance.dart';
import '../../services/report_exporter.dart';
import '../../shared/providers.dart';
import 'intelligence_widgets.dart';

enum ReportPeriod { week, month, year, custom }

class IntelligenceReportsScreen extends ConsumerStatefulWidget {
  const IntelligenceReportsScreen({super.key});
  @override
  ConsumerState<IntelligenceReportsScreen> createState() =>
      _IntelligenceReportsScreenState();
}

class _IntelligenceReportsScreenState
    extends ConsumerState<IntelligenceReportsScreen> {
  ReportPeriod preset = ReportPeriod.month;
  late Period period = presetPeriod(ReportPeriod.month);
  EntryKind? kind;
  int? category;
  bool compare = true, busy = false;

  Period presetPeriod(ReportPeriod mode) {
    final today = calendarDay(DateTime.now()), end = calendarDay(today, 1);
    return switch (mode) {
      ReportPeriod.week => Period(CandleInterval.weekly.floor(today), end),
      ReportPeriod.month => Period(DateTime(today.year, today.month), end),
      ReportPeriod.year => Period(DateTime(today.year), end),
      ReportPeriod.custom => lastDays(30),
    };
  }

  Period previousPeriod() => switch (preset) {
    ReportPeriod.week => Period(calendarDay(period.start, -7), period.start),
    ReportPeriod.month => Period(
      DateTime(period.start.year, period.start.month - 1),
      period.start,
    ),
    ReportPeriod.year => Period(DateTime(period.start.year - 1), period.start),
    ReportPeriod.custom => shiftPeriod(period, -1),
  };
  Future<void> choose(int index) async {
    final mode = ReportPeriod.values[index];
    if (mode == ReportPeriod.custom) {
      final result = await pickAnalysisPeriod(context, period);
      if (result != null && mounted) {
        setState(() {
          preset = mode;
          period = result;
        });
      }
    } else {
      setState(() {
        preset = mode;
        period = presetPeriod(mode);
      });
    }
  }

  Future<void> export(ReportDocumentData data, bool pdf, bool hidden) async {
    if (hidden &&
        !await confirmationDialog(
          context,
          title: 'Exportar valores?',
          message:
              'O arquivo conterá os valores do relatório em formato legível.',
          confirmLabel: 'Exportar',
        )) {
      return;
    }
    if (!mounted) return;
    setState(() => busy = true);
    try {
      final bytes = pdf
          ? await ReportExporter.pdf(
              data,
              await rootBundle.load('assets/fonts/Inter.ttf'),
            )
          : Uint8List.fromList(ReportExporter.csv(data));
      final extension = pdf ? 'pdf' : 'csv';
      final result = await FilePicker.saveFile(
        fileName:
            'finora-relatorio-${data.period.start.toIso8601String().substring(0, 10)}.$extension',
        bytes: bytes,
        mimeType: pdf ? 'application/pdf' : 'text/csv',
      );
      if (mounted && result != null) {
        showMessage(context, 'Relatório exportado.');
      }
    } catch (_) {
      if (mounted) {
        showMessage(context, 'Não foi possível exportar o relatório.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filter = AnalyticsFilter(period, kind: kind, categoryId: category);
    final snapshot = ref.watch(analyticsProvider(filter));
    final breakdown = ref.watch(breakdownProvider(filter));
    final prior = compare
        ? ref.watch(
            analyticsProvider(
              AnalyticsFilter(
                previousPeriod(),
                kind: kind,
                categoryId: category,
              ),
            ),
          )
        : null;
    final cats = ref.watch(categoriesProvider).value ?? const <CategoryInfo>[];
    final available = cats
        .where((c) => kind == null || c.kind == kind)
        .toList();
    final prefs = ref.watch(preferencesProvider).value ?? const Preferences();
    String money(int n) =>
        MoneyFormat.format(n, prefs.currency, hidden: prefs.hideAmounts);
    final ready =
        snapshot.hasValue &&
        breakdown.hasValue &&
        (prior == null || prior.hasValue);
    return Scaffold(
      appBar: AppBar(title: const Text('Relatórios inteligentes')),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          const SectionHeading(
            'Gerar relatório',
            subtitle: 'Escolha o período e os filtros.',
          ),
          const SizedBox(height: 10),
          PeriodSelector(
            labels: const ['Semanal', 'Mensal', 'Anual', 'Personalizado'],
            selected: preset.index,
            onChanged: choose,
          ),
          const SizedBox(height: 10),
          PeriodBar(
            period: period,
            allowShift: false,
            onChanged: (p) => setState(() {
              period = p;
              preset = ReportPeriod.custom;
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
            initialValue: category,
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
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Comparar período anterior'),
            value: compare,
            onChanged: (v) => setState(() => compare = v),
          ),
          if (snapshot.hasError ||
              breakdown.hasError ||
              (prior?.hasError ?? false))
            const Text('Não foi possível carregar o relatório.')
          else if (!ready)
            const LoadingIndicator()
          else ...[
            FinancialCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Resumo do período',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Receitas · ${money(snapshot.requireValue.income)}',
                    style: TextStyle(color: context.greenColor),
                  ),
                  Text(
                    'Despesas · ${money(snapshot.requireValue.expense)}',
                    style: TextStyle(color: context.redColor),
                  ),
                  Text(
                    'Resultado · ${money(snapshot.requireValue.income - snapshot.requireValue.expense)}',
                  ),
                  if (prior != null) ...[
                    const Divider(),
                    Text(
                      'Resultado anterior · ${money(prior.requireValue.income - prior.requireValue.expense)}',
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            const SectionHeading('Categorias'),
            if (breakdown.requireValue.isEmpty)
              const Text('Sem movimentações no período.'),
            for (final c in breakdown.requireValue)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CategoryIcon(category: c.category),
                title: Text(c.category.name),
                subtitle: Text(c.category.kind.label),
                trailing: Text(money(c.amount)),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: busy
                        ? null
                        : () => export(document(), false, prefs.hideAmounts),
                    icon: const Icon(Icons.table_view_outlined),
                    label: const Text('CSV'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: busy
                        ? null
                        : () => export(document(), true, prefs.hideAmounts),
                    icon: const Icon(Icons.picture_as_pdf_outlined),
                    label: const Text('PDF'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  ReportDocumentData document() {
    final filter = AnalyticsFilter(period, kind: kind, categoryId: category);
    final current = ref.read(analyticsProvider(filter)).requireValue;
    final categories = ref.read(breakdownProvider(filter)).requireValue;
    final previous = compare
        ? ref
              .read(
                analyticsProvider(
                  AnalyticsFilter(
                    previousPeriod(),
                    kind: kind,
                    categoryId: category,
                  ),
                ),
              )
              .requireValue
        : null;
    final label = category == null
        ? kind?.label ?? 'Todas'
        : (ref
                  .read(categoriesProvider)
                  .value
                  ?.where((c) => c.id == category)
                  .firstOrNull
                  ?.name ??
              'Categoria');
    return ReportDocumentData(
      period: period,
      currency: ref.read(preferencesProvider).value?.currency ?? 'BRL',
      filterLabel: label,
      current: current,
      previous: previous,
      categories: categories,
    );
  }
}
