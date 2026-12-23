import '../../domain/money.dart';

import 'package:material_ui/material_ui.dart' hide LoadingIndicator;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/formatters/money.dart';
import '../../core/theme/finora_theme.dart';
import '../../core/widgets/finora_widgets.dart';
import '../../domain/finance.dart';
import '../../domain/planning.dart';
import '../../shared/providers.dart';
import 'planning_widgets.dart';

class BudgetsScreen extends ConsumerWidget {
  const BudgetsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plans = ref.watch(budgetsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Orçamentos')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/budgets/new'),
        icon: const Icon(Icons.add),
        label: const Text('Novo orçamento'),
      ),
      body: plans.when(
        loading: () => const LoadingIndicator(),
        error: (_, _) => const PlanningError(),
        data: (items) => items.isEmpty
            ? EmptyState(
                icon: Icons.account_balance_wallet_outlined,
                title: 'Nenhum orçamento',
                message:
                    'Defina limites por categoria para acompanhar seus gastos.',
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 90),
                children: [
                  for (final plan in items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _BudgetCard(plan: plan),
                    ),
                ],
              ),
      ),
    );
  }
}

class _BudgetCard extends ConsumerWidget {
  final BudgetPlanInfo plan;
  const _BudgetCard({required this.plan});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lines = ref.watch(budgetLinesProvider(plan.id));
    final prefs = ref.watch(preferencesProvider).value ?? Preferences();
    final now = DateTime.now();
    final status = now.isBefore(plan.start)
        ? 'Futuro'
        : !now.isBefore(plan.end)
        ? 'Encerrado'
        : 'Em andamento';
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => context.push('/budgets/${plan.id}'),
      child: FinancialCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    plan.name,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
            Text(
              '$status · ${rangeLabel(plan.start, plan.end)}',
              style: TextStyle(color: context.mutedColor, fontSize: 12),
            ),
            const SizedBox(height: 12),
            lines.when(
              loading: () => const LinearProgressIndicator(),
              error: (_, _) => const Text('Dados indisponíveis.'),
              data: (items) => ProgressAmount(
                current: items.fold(Money.zero, (n, e) => n + e.spent),
                target: items.fold(Money.zero, (n, e) => n + e.limit),
                prefs: prefs,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class BudgetDetails extends ConsumerWidget {
  final int id;
  const BudgetDetails({super.key, required this.id});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(budgetProvider(id));
    final lines = ref.watch(budgetLinesProvider(id));
    final prefs = ref.watch(preferencesProvider).value ?? Preferences();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detalhes do orçamento'),
        actions: [
          IconButton(
            tooltip: 'Editar',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => context.push('/budgets/$id/edit'),
          ),
          IconButton(
            tooltip: 'Excluir',
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              if (!await confirmationDialog(
                    context,
                    title: 'Excluir orçamento?',
                    message: 'As transações permanecem no histórico.',
                    confirmLabel: 'Excluir',
                    destructive: true,
                  ) ||
                  !context.mounted) {
                return;
              }
              try {
                await ref.read(planningRepositoryProvider).deleteBudget(id);
                if (context.mounted) context.pop();
              } catch (_) {
                if (context.mounted) {
                  showMessage(context, 'Não foi possível excluir.');
                }
              }
            },
          ),
        ],
      ),
      body: plan.isLoading || lines.isLoading
          ? const LoadingIndicator()
          : plan.hasError || lines.hasError
          ? const PlanningError()
          : plan.value == null
          ? const PlanningError(message: 'Orçamento não encontrado.')
          : ListView(
              padding: const EdgeInsets.all(18),
              children: [
                Text(
                  plan.requireValue!.name,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  rangeLabel(plan.requireValue!.start, plan.requireValue!.end),
                  style: TextStyle(color: context.mutedColor),
                ),
                const SizedBox(height: 16),
                for (final line in lines.requireValue)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: FinancialCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              CategoryIcon(category: line.category),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  line.category.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          ProgressAmount(
                            current: line.spent,
                            target: line.limit,
                            prefs: prefs,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            prefs.hideAmounts
                                ? 'Valores ocultos'
                                : line.limit >= line.spent
                                ? 'Restante · ${MoneyFormat.format(line.limit - line.spent, prefs.currency)}'
                                : 'Acima do limite · ${MoneyFormat.format(line.spent - line.limit, prefs.currency)}',
                            style: TextStyle(
                              color: line.spent > line.limit
                                  ? context.redColor
                                  : context.mutedColor,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

class BudgetEditor extends ConsumerWidget {
  final int? id;
  const BudgetEditor({super.key, this.id});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cats = ref.watch(categoriesProvider);
    final plan = id == null ? null : ref.watch(budgetProvider(id!));
    final lines = id == null ? null : ref.watch(budgetLinesProvider(id!));
    if (cats.hasError ||
        (plan?.hasError ?? false) ||
        (lines?.hasError ?? false)) {
      return const Scaffold(body: PlanningError());
    }
    if (cats.isLoading ||
        (plan?.isLoading ?? false) ||
        (lines?.isLoading ?? false)) {
      return const Scaffold(body: LoadingIndicator());
    }
    if (id != null && plan?.value == null) {
      return const Scaffold(
        body: PlanningError(message: 'Orçamento não encontrado.'),
      );
    }
    return _BudgetForm(
      key: ValueKey(id),
      plan: plan?.value,
      lines: lines?.value ?? const [],
      categories: cats.requireValue
          .where((c) => c.kind == EntryKind.expense)
          .toList(),
    );
  }
}

class _BudgetForm extends ConsumerStatefulWidget {
  final BudgetPlanInfo? plan;
  final List<BudgetLine> lines;
  final List<CategoryInfo> categories;
  const _BudgetForm({
    super.key,
    required this.plan,
    required this.lines,
    required this.categories,
  });
  @override
  ConsumerState<_BudgetForm> createState() => _BudgetFormState();
}

class _BudgetFormState extends ConsumerState<_BudgetForm> {
  late final TextEditingController name = TextEditingController(
    text: widget.plan?.name ?? '',
  );
  late final Map<int, TextEditingController> amounts = {
    for (final c in widget.categories)
      c.id: TextEditingController(
        text:
            widget.lines
                .where((l) => l.category.id == c.id)
                .map(
                  (l) => MoneyFormat.input(
                    l.limit,
                    currency:
                        ref.read(preferencesProvider).value?.currency ?? 'BRL',
                  ),
                )
                .firstOrNull ??
            '',
      ),
  };
  late final Set<int> selected = widget.lines.map((l) => l.category.id).toSet();
  late Period period = widget.plan == null
      ? Period.month(DateTime.now())
      : Period(widget.plan!.start, widget.plan!.end);
  String? error;
  bool busy = false;
  @override
  void dispose() {
    name.dispose();
    for (final c in amounts.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> chooseRange() async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100, 12, 31),
      locale: const Locale('pt', 'BR'),
      initialDateRange: DateTimeRange(
        start: period.start,
        end: DateTime(period.end.year, period.end.month, period.end.day - 1),
      ),
    );
    if (range != null && mounted) {
      setState(() => period = Period.days(range.start, range.end));
    }
  }

  Future<void> save() async {
    final limits = <int, Money>{};
    for (final id in selected) {
      final value = MoneyFormat.parse(
        amounts[id]!.text,
        currency: ref.read(preferencesProvider).value?.currency ?? 'BRL',
      );
      if (value == null || value <= 0) {
        setState(
          () => error =
              'Informe limites válidos para as categorias selecionadas.',
        );
        return;
      }
      limits[id] = value;
    }
    if (name.text.trim().isEmpty || limits.isEmpty) {
      setState(
        () => error = 'Informe um nome e selecione ao menos uma categoria.',
      );
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await ref
          .read(planningRepositoryProvider)
          .saveBudget(
            id: widget.plan?.id,
            name: name.text,
            start: period.start,
            end: period.end,
            limits: limits,
          );
      if (mounted) {
        showMessage(context, 'Orçamento salvo.');
        context.pop();
      }
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Não foi possível salvar o orçamento.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.plan == null ? 'Novo orçamento' : 'Editar orçamento'),
    ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          TextField(
            controller: name,
            maxLength: 80,
            decoration: const InputDecoration(labelText: 'Nome do orçamento'),
          ),
          const SizedBox(height: 8),
          FinancialCard(
            padding: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(Icons.date_range_outlined),
              title: const Text('Período'),
              subtitle: Text(rangeLabel(period.start, period.end)),
              trailing: const Icon(Icons.chevron_right),
              onTap: chooseRange,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              ActionChip(
                label: const Text('Mês atual'),
                onPressed: () =>
                    setState(() => period = Period.month(DateTime.now())),
              ),
              ActionChip(
                label: const Text('7 dias'),
                onPressed: () => setState(() {
                  final now = RecurrenceDay.today();
                  period = Period(
                    now,
                    DateTime(now.year, now.month, now.day + 7),
                  );
                }),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'Limites por categoria',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
          ),
          Text(
            'As despesas das categorias selecionadas contam no período.',
            style: TextStyle(color: context.mutedColor),
          ),
          const SizedBox(height: 8),
          for (final c in widget.categories) ...[
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: selected.contains(c.id),
              secondary: CategoryIcon(category: c),
              title: Text(c.name),
              onChanged: (value) => setState(() {
                if (value == true) {
                  selected.add(c.id);
                } else {
                  selected.remove(c.id);
                }
              }),
            ),
            if (selected.contains(c.id))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: TextField(
                  controller: amounts[c.id],
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Limite',
                    hintText: '0,00',
                  ),
                ),
              ),
          ],
          if (error != null)
            Text(error!, style: TextStyle(color: context.redColor)),
          const SizedBox(height: 16),
          PrimaryButton(label: 'Salvar orçamento', busy: busy, onPressed: save),
        ],
      ),
    ),
  );
}

abstract final class RecurrenceDay {
  static DateTime today() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }
}
