import 'dart:async';

import 'package:material_ui/material_ui.dart' hide LoadingIndicator;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/formatters/money.dart';
import '../../core/theme/finora_theme.dart';
import '../../core/widgets/finora_widgets.dart';
import '../../core/widgets/artwork.dart';
import '../../domain/customization.dart';
import '../csv/csv_screens.dart';
import 'filter_facets.dart';
import '../../data/finance_repository.dart';
import '../../domain/finance.dart';
import '../../shared/providers.dart';

String dateText(DateTime date) =>
    DateFormat("d 'de' MMMM 'de' y", 'pt_BR').format(date);

class TransactionsScreen extends ConsumerStatefulWidget {
  final bool initialSearch;
  const TransactionsScreen({super.key, this.initialSearch = false});
  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  HistoryQuery filter = const HistoryQuery();
  late bool searching = widget.initialSearch;
  Timer? debounce;
  @override
  void dispose() {
    debounce?.cancel();
    super.dispose();
  }

  HistoryQuery updated({
    EntryKind? kind,
    bool clearKind = false,
    String? search,
    int? limit,
  }) => HistoryQuery(
    kind: clearKind ? null : kind ?? filter.kind,
    search: search ?? filter.search,
    period: filter.period,
    categoryId: filter.categoryId,
    minAmount: filter.minAmount,
    maxAmount: filter.maxAmount,
    amountOrder: filter.amountOrder,
    exactName: filter.exactName,
    tag: filter.tag,
    sourceFile: filter.sourceFile,
    limit: limit ?? 50,
  );

  Future<void> openFilters(List<CategoryInfo> categories) async {
    final result = await showModalBottomSheet<HistoryQuery>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _FilterSheet(initial: filter, categories: categories),
    );
    if (result != null && mounted) setState(() => filter = result);
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(preferencesProvider);
    final categories = ref.watch(categoriesProvider);
    final entries = ref.watch(entriesProvider(filter));
    final hasFilters =
        filter.search.isNotEmpty ||
        filter.kind != null ||
        filter.period != null ||
        filter.categoryId != null ||
        filter.exactName != null ||
        filter.tag != null ||
        filter.sourceFile != null ||
        filter.minAmount != null ||
        filter.maxAmount != null;
    final totals = hasFilters
        ? ref.watch(filteredTotalsProvider(filter))
        : null;
    final p = prefs.value;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Transações'),
        centerTitle: false,
        actions: [
          IconButton(
            tooltip: searching ? 'Fechar busca' : 'Buscar',
            icon: Icon(searching ? Icons.close : Icons.search),
            onPressed: () => setState(() {
              searching = !searching;
              if (!searching) {
                debounce?.cancel();
                filter = updated(search: '');
              }
            }),
          ),
          IconButton(
            tooltip: 'Exportar CSV filtrado',
            icon: const Icon(Icons.file_upload_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => CsvExportScreen(query: filter),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Filtros',
            icon: const Icon(Icons.tune_rounded),
            onPressed: categories.hasValue
                ? () => openFilters(categories.requireValue)
                : null,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.small(
        tooltip: 'Adicionar transação',
        onPressed: () => context.push('/transaction/new'),
        child: const Icon(Icons.add),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            if (searching)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 12),
                child: SearchField(
                  autofocus: widget.initialSearch,
                  onChanged: (value) {
                    debounce?.cancel();
                    debounce = Timer(const Duration(milliseconds: 250), () {
                      if (mounted) {
                        setState(() => filter = updated(search: value));
                      }
                    });
                  },
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 8),
              child: PeriodSelector(
                labels: const ['Todas', 'Entradas', 'Saídas'],
                selected: filter.kind == EntryKind.income
                    ? 1
                    : filter.kind == EntryKind.expense
                    ? 2
                    : 0,
                onChanged: (i) => setState(
                  () => filter = updated(
                    kind: i == 1
                        ? EntryKind.income
                        : i == 2
                        ? EntryKind.expense
                        : null,
                    clearKind: i == 0,
                  ),
                ),
              ),
            ),
            if (hasFilters && p != null && totals != null && totals.hasValue)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
                child: FinancialCard(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        filter.exactName ?? filter.tag ?? 'Resumo dos filtros',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Wrap(
                        spacing: 12,
                        runSpacing: 4,
                        children: [
                          Text(
                            'Entradas · ${MoneyFormat.format(totals.requireValue.income, p.currency, hidden: p.hideAmounts)}',
                            style: TextStyle(color: context.greenColor),
                          ),
                          Text(
                            'Saídas · ${MoneyFormat.format(totals.requireValue.expense, p.currency, hidden: p.hideAmounts)}',
                            style: TextStyle(color: context.redColor),
                          ),
                        ],
                      ),
                      Text(
                        'Resultado · ${MoneyFormat.format(totals.requireValue.net, p.currency, hidden: p.hideAmounts)}',
                        style: TextStyle(
                          color: context.mutedColor,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (filter.period != null ||
                filter.categoryId != null ||
                filter.exactName != null ||
                filter.tag != null ||
                filter.sourceFile != null ||
                filter.minAmount != null ||
                filter.maxAmount != null ||
                filter.amountOrder)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => setState(
                    () => filter = HistoryQuery(
                      kind: filter.kind,
                      search: filter.search,
                    ),
                  ),
                  icon: const Icon(Icons.filter_alt_off_outlined, size: 18),
                  label: const Text('Limpar filtros adicionais'),
                ),
              ),
            Expanded(
              child: entries.when(
                loading: () => const LoadingIndicator(),
                error: (_, _) => const Center(
                  child: Text('Não foi possível carregar as transações.'),
                ),
                data: (items) {
                  if (p == null) return const LoadingIndicator();
                  if (items.isEmpty) {
                    return const Center(
                      child: EmptyState(
                        icon: Icons.receipt_long_outlined,
                        title: 'Nenhuma transação encontrada',
                        message: 'Adicione uma transação ou ajuste os filtros.',
                      ),
                    );
                  }
                  return ListView.builder(
                    padding: const EdgeInsets.fromLTRB(18, 4, 18, 78),
                    itemCount:
                        items.length + (items.length == filter.limit ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == items.length) {
                        return TextButton(
                          onPressed: () => setState(
                            () => filter = updated(limit: filter.limit + 50),
                          ),
                          child: const Text('Carregar mais'),
                        );
                      }
                      final item = items[index];
                      final showHeader =
                          !filter.amountOrder &&
                          (index == 0 ||
                              !DateUtils.isSameDay(
                                items[index - 1].date,
                                item.date,
                              ));
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (showHeader)
                            Padding(
                              padding: const EdgeInsets.only(
                                top: 16,
                                bottom: 4,
                              ),
                              child: Text(
                                dateText(item.date),
                                style: TextStyle(
                                  color: context.mutedColor,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          TransactionTile(
                            entry: item,
                            preferences: p,
                            onTap: () => context.push('/entry/${item.id}'),
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterSheet extends ConsumerStatefulWidget {
  final HistoryQuery initial;
  final List<CategoryInfo> categories;
  const _FilterSheet({required this.initial, required this.categories});
  @override
  ConsumerState<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends ConsumerState<_FilterSheet> {
  late Period? period = widget.initial.period;
  late int? category = widget.initial.categoryId;
  late bool amountOrder = widget.initial.amountOrder;
  late String? name = widget.initial.exactName;
  late String? tag = widget.initial.tag;
  late String? file = widget.initial.sourceFile;

  Future<void> selectFacet(FacetKind kind) async {
    final value = await pickFacet(context, kind);
    if (!mounted || value == null) return;
    setState(() {
      switch (kind) {
        case FacetKind.name:
          name = value;
        case FacetKind.tag:
          tag = value;
        case FacetKind.file:
          file = value;
      }
    });
  }

  Widget facet(String label, String? value, FacetKind kind) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(label),
    subtitle: Text(value ?? 'Todos'),
    trailing: value == null
        ? const Icon(Icons.chevron_right)
        : IconButton(
            tooltip: 'Limpar $label',
            icon: const Icon(Icons.close),
            onPressed: () => setState(() {
              switch (kind) {
                case FacetKind.name:
                  name = null;
                case FacetKind.tag:
                  tag = null;
                case FacetKind.file:
                  file = null;
              }
            }),
          ),
    onTap: () => selectFacet(kind),
  );
  String get currency => ref.read(preferencesProvider).value?.currency ?? 'BRL';
  late final TextEditingController min = TextEditingController(
    text: widget.initial.minAmount == null
        ? ''
        : MoneyFormat.input(widget.initial.minAmount!, currency: currency),
  );
  late final TextEditingController max = TextEditingController(
    text: widget.initial.maxAmount == null
        ? ''
        : MoneyFormat.input(widget.initial.maxAmount!, currency: currency),
  );
  String? error;
  @override
  void dispose() {
    min.dispose();
    max.dispose();
    super.dispose();
  }

  Future<void> choosePeriod() async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100, 12, 31),
      initialDateRange: period == null
          ? null
          : DateTimeRange(
              start: period!.start,
              end: period!.end.subtract(const Duration(days: 1)),
            ),
      locale: const Locale('pt', 'BR'),
      currentDate: now,
    );
    if (range != null && mounted) {
      setState(() => period = Period.days(range.start, range.end));
    }
  }

  void apply() {
    final low = min.text.trim().isEmpty
        ? null
        : MoneyFormat.parse(min.text, currency: currency);
    final high = max.text.trim().isEmpty
        ? null
        : MoneyFormat.parse(max.text, currency: currency);
    if ((min.text.trim().isNotEmpty && low == null) ||
        (max.text.trim().isNotEmpty && high == null) ||
        (low != null && high != null && low > high)) {
      setState(
        () => error =
            'Informe valores válidos e um máximo maior ou igual ao mínimo.',
      );
      return;
    }
    Navigator.pop(
      context,
      HistoryQuery(
        kind: widget.initial.kind,
        search: widget.initial.search,
        period: period,
        categoryId: category,
        minAmount: low,
        maxAmount: high,
        amountOrder: amountOrder,
        exactName: name,
        tag: tag,
        sourceFile: file,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Filtros de transações',
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 14),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Período'),
            subtitle: Text(
              period == null
                  ? 'Todos os períodos'
                  : '${dateText(period!.start)} até ${dateText(period!.end.subtract(const Duration(days: 1)))}',
            ),
            trailing: const Icon(Icons.calendar_today_outlined),
            onTap: choosePeriod,
          ),
          if (period != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => setState(() => period = null),
                child: const Text('Limpar período'),
              ),
            ),
          facet('Nome', name, FacetKind.name),
          facet('Tag', tag, FacetKind.tag),
          facet('Arquivo de origem', file, FacetKind.file),
          DropdownButtonFormField<int?>(
            isExpanded: true,
            initialValue: category,
            decoration: const InputDecoration(labelText: 'Categoria'),
            items: [
              const DropdownMenuItem<int?>(value: null, child: Text('Todas')),
              for (final c in widget.categories)
                DropdownMenuItem<int?>(
                  value: c.id,
                  child: Text('${c.name} · ${c.kind.label}'),
                ),
            ],
            onChanged: (value) => setState(() => category = value),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: min,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Valor mínimo'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: max,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Valor máximo'),
                ),
              ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Ordenar por valor'),
            subtitle: const Text('Maior valor primeiro'),
            value: amountOrder,
            onChanged: (value) => setState(() => amountOrder = value),
          ),
          if (error != null)
            Text(error!, style: TextStyle(color: context.redColor)),
          const SizedBox(height: 12),
          PrimaryButton(label: 'Aplicar filtros', onPressed: apply),
        ],
      ),
    ),
  );
}

class TransactionEditor extends ConsumerWidget {
  final int? id;
  const TransactionEditor({super.key, this.id});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesProvider);
    final prefs = ref.watch(preferencesProvider);
    final entry = id == null ? null : ref.watch(entryProvider(id!));
    if (categories.hasError || prefs.hasError || (entry?.hasError ?? false)) {
      return const Scaffold(
        body: Center(child: Text('Não foi possível carregar o formulário.')),
      );
    }
    if (categories.isLoading ||
        prefs.isLoading ||
        (entry?.isLoading ?? false)) {
      return const Scaffold(body: LoadingIndicator());
    }
    if (id != null && entry?.value == null) {
      return const Scaffold(
        body: Center(child: Text('Transação não encontrada.')),
      );
    }
    return _EditorForm(
      key: ValueKey(id),
      entry: entry?.value,
      categories: categories.requireValue,
      prefs: prefs.requireValue,
    );
  }
}

class _EditorForm extends ConsumerStatefulWidget {
  final LedgerEntry? entry;
  final List<CategoryInfo> categories;
  final Preferences prefs;
  const _EditorForm({
    super.key,
    this.entry,
    required this.categories,
    required this.prefs,
  });
  @override
  ConsumerState<_EditorForm> createState() => _EditorFormState();
}

class _EditorFormState extends ConsumerState<_EditorForm> {
  late EntryKind kind = widget.entry?.kind ?? EntryKind.income;
  late int? categoryId =
      widget.entry?.category.id ??
      widget.categories.where((c) => c.kind == kind).firstOrNull?.id;
  late DateTime date = widget.entry?.date ?? DateTime.now();
  late final TextEditingController amount = TextEditingController(
    text: widget.entry == null
        ? ''
        : MoneyFormat.input(
            widget.entry!.amount,
            currency: widget.prefs.currency,
          ),
  );
  late final TextEditingController title = TextEditingController(
    text: widget.entry?.title ?? '',
  );
  late final TextEditingController description = TextEditingController(
    text: widget.entry?.description ?? '',
  );
  late final TextEditingController notes = TextEditingController(
    text: widget.entry?.notes ?? '',
  );
  late String? image = widget.entry?.imageData;
  late final TextEditingController tags = TextEditingController(
    text: widget.entry?.tags.join(', ') ?? '',
  );
  String? error;
  bool busy = false;
  @override
  void dispose() {
    amount.dispose();
    title.dispose();
    description.dispose();
    notes.dispose();
    tags.dispose();
    super.dispose();
  }

  void selectKind(EntryKind value) => setState(() {
    kind = value;
    categoryId = widget.categories.where((c) => c.kind == kind).firstOrNull?.id;
  });

  Future<void> save() async {
    final cents = MoneyFormat.parse(
      amount.text,
      currency: widget.prefs.currency,
    );
    if (cents == null || cents <= 0 || categoryId == null) {
      setState(
        () => error =
            'Informe um valor maior que zero e selecione uma categoria.',
      );
      return;
    }
    final category = widget.categories.firstWhere((c) => c.id == categoryId);
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await ref
          .read(repositoryProvider)
          .saveEntry(
            id: widget.entry?.id,
            title: title.text.trim().isEmpty ? category.name : title.text,
            amount: cents,
            kind: kind,
            categoryId: category.id,
            date: date,
            description: description.text,
            notes: notes.text,
            tags: TagCodec.parse(tags.text),
            imageData: image,
          );
      if (mounted) {
        showMessage(
          context,
          widget.entry == null ? 'Transação salva.' : 'Transação atualizada.',
        );
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/transactions');
        }
      }
    } catch (_) {
      if (mounted) showMessage(context, 'Não foi possível salvar a transação.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = widget.categories.where((c) => c.kind == kind).toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.entry == null ? 'Nova transação' : 'Editar transação',
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            PeriodSelector(
              labels: const ['Entrada', 'Saída'],
              selected: kind == EntryKind.income ? 0 : 1,
              onChanged: (i) =>
                  selectKind(i == 0 ? EntryKind.income : EntryKind.expense),
            ),
            const SizedBox(height: 18),
            AmountInput(controller: amount, currency: widget.prefs.currency),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(error!, style: TextStyle(color: context.redColor)),
              ),
            const SizedBox(height: 16),
            Text(
              'Categoria',
              style: TextStyle(
                color: context.mutedColor,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 300 ? 3 : 2;
                final width =
                    (constraints.maxWidth - (columns - 1) * 8) / columns;
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final c in categories)
                      SizedBox(
                        width: width,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 74),
                          child: CategoryTile(
                            category: c,
                            selected: categoryId == c.id,
                            onTap: () => setState(() => categoryId = c.id),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
            TextField(
              controller: title,
              maxLength: 80,
              decoration: const InputDecoration(
                labelText: 'Título (opcional)',
                prefixIcon: Icon(Icons.title_rounded),
                counterText: '',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: description,
              maxLength: 300,
              decoration: const InputDecoration(
                labelText: 'Descrição (opcional)',
                prefixIcon: Icon(Icons.description_outlined),
                counterText: '',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: tags,
              decoration: const InputDecoration(
                labelText: 'Tags (opcional)',
                helperText: 'Separe por vírgulas',
                prefixIcon: Icon(Icons.sell_outlined),
              ),
            ),
            const SizedBox(height: 10),
            ArtworkPicker(
              value: image,
              label: 'Logo desta transação',
              fallback: const Icon(Icons.image_outlined),
              onChanged: (v) => setState(() => image = v),
            ),
            const SizedBox(height: 10),
            FinancialCard(
              padding: EdgeInsets.zero,
              child: DateSelector(
                date: date,
                onChanged: (value) => setState(() {
                  date = DateTime(
                    value.year,
                    value.month,
                    value.day,
                    date.hour,
                    date.minute,
                    date.second,
                  );
                }),
              ),
            ),
            FinancialCard(
              padding: EdgeInsets.zero,
              child: ListTile(
                leading: const Icon(Icons.schedule_outlined),
                title: const Text('Hora'),
                trailing: Text(
                  DateFormat('HH:mm:ss', 'pt_BR').format(date),
                  style: TextStyle(color: context.greenColor),
                ),
                onTap: () async {
                  final time = await showTimePicker(
                    context: context,
                    initialTime: TimeOfDay.fromDateTime(date),
                  );
                  if (time != null && mounted) {
                    setState(
                      () => date = DateTime(
                        date.year,
                        date.month,
                        date.day,
                        time.hour,
                        time.minute,
                      ),
                    );
                  }
                },
              ),
            ),
            ExpansionTile(
              title: const Text('Notas'),
              children: [
                TextField(
                  controller: notes,
                  maxLines: 3,
                  maxLength: 1000,
                  decoration: const InputDecoration(
                    labelText: 'Notas (opcional)',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            PrimaryButton(label: 'Salvar', onPressed: save, busy: busy),
            SecondaryButton(label: 'Cancelar', onPressed: () => context.pop()),
          ],
        ),
      ),
    );
  }
}

class EntryDetails extends ConsumerWidget {
  final int id;
  const EntryDetails({super.key, required this.id});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entry = ref.watch(entryProvider(id));
    final prefs = ref.watch(preferencesProvider);
    final item = entry.value;
    final p = prefs.value;
    return Scaffold(
      appBar: AppBar(title: const Text('Detalhes')),
      body: entry.isLoading || prefs.isLoading
          ? const LoadingIndicator()
          : item == null || p == null
          ? const Center(child: Text('Transação não encontrada.'))
          : SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  FinancialCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          MoneyFormat.format(
                            item.amount,
                            p.currency,
                            hidden: p.hideAmounts,
                          ),
                          style: TextStyle(
                            fontSize: 27,
                            fontWeight: FontWeight.w700,
                            color: item.kind == EntryKind.income
                                ? context.greenColor
                                : context.redColor,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text('${item.kind.label} · ${item.category.name}'),
                        Text(
                          dateText(item.date),
                          style: TextStyle(color: context.mutedColor),
                        ),
                        if (item.isScheduled(DateTime.now()))
                          const Text('Agendada'),
                        if (item.description != null) ...[
                          const SizedBox(height: 12),
                          Text(item.description!),
                        ],
                        if (item.sourceFile != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Arquivo · ${item.sourceFile}',
                            style: TextStyle(color: context.mutedColor),
                          ),
                        ],
                        if (item.tags.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 5,
                            children: [
                              for (final tag in item.tags)
                                Chip(label: Text(tag)),
                            ],
                          ),
                        ],
                        if (item.notes != null) ...[
                          const SizedBox(height: 12),
                          Text(item.notes!),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  PrimaryButton(
                    label: 'Editar',
                    onPressed: () => context.push('/entry/$id/edit'),
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: context.redColor,
                    ),
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Excluir transação'),
                    onPressed: () async {
                      final confirmed = await confirmationDialog(
                        context,
                        title: 'Excluir transação?',
                        message: 'Esta transação será removida do histórico.',
                        confirmLabel: 'Excluir',
                        destructive: true,
                      );
                      if (!confirmed || !context.mounted) return;
                      try {
                        await ref.read(repositoryProvider).deleteEntry(id);
                        if (context.mounted) {
                          showMessage(context, 'Transação excluída.');
                          if (context.canPop()) {
                            context.pop();
                          } else {
                            context.go('/transactions');
                          }
                        }
                      } catch (_) {
                        if (context.mounted) {
                          showMessage(
                            context,
                            'Não foi possível excluir a transação.',
                          );
                        }
                      }
                    },
                  ),
                ],
              ),
            ),
    );
  }
}
