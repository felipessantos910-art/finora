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

class RecurringScreen extends ConsumerWidget {
  const RecurringScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rules = ref.watch(recurringProvider);
    final prefs = ref.watch(preferencesProvider).value ?? Preferences();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Recorrências'),
        actions: [
          IconButton(
            tooltip: 'Processar agendamentos',
            icon: const Icon(Icons.sync),
            onPressed: () async {
              try {
                await ref.read(planningRepositoryProvider).processDue();
                if (context.mounted) {
                  showMessage(context, 'Agendamentos atualizados.');
                }
              } catch (_) {
                if (context.mounted) {
                  showMessage(
                    context,
                    'Não foi possível atualizar os agendamentos.',
                  );
                }
              }
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/recurring/new'),
        icon: const Icon(Icons.add),
        label: const Text('Nova recorrência'),
      ),
      body: rules.when(
        loading: () => const LoadingIndicator(),
        error: (_, _) => const PlanningError(),
        data: (items) => items.isEmpty
            ? const EmptyState(
                icon: Icons.repeat_rounded,
                title: 'Nenhuma recorrência',
                message:
                    'Agende entradas e saídas semanais, mensais ou anuais.',
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 90),
                children: [
                  for (final rule in items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: FinancialCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CategoryIcon(category: rule.category),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        rule.title,
                                        style: const TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        '${rule.kind.label} · ${rule.frequency?.label ?? 'Frequência desconhecida'}',
                                        style: TextStyle(
                                          color: context.mutedColor,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                PopupMenuButton<String>(
                                  onSelected: (action) async {
                                    if (action == 'edit') {
                                      context.push(
                                        '/recurring/${rule.id}/edit',
                                      );
                                      return;
                                    }
                                    if (!await confirmationDialog(
                                          context,
                                          title: 'Excluir recorrência?',
                                          message: 'As transações já registradas serão mantidas.',
                                          confirmLabel: 'Excluir',
                                          destructive: true,
                                        ) ||
                                        !context.mounted) {
                                      return;
                                    }
                                    try {
                                      await ref
                                          .read(planningRepositoryProvider)
                                          .deleteRecurring(rule.id);
                                      if (context.mounted) {
                                        showMessage(
                                          context,
                                          'Recorrência excluída.',
                                        );
                                      }
                                    } catch (_) {
                                      if (context.mounted) {
                                        showMessage(
                                          context,
                                          'Não foi possível excluir.',
                                        );
                                      }
                                    }
                                  },
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(
                                      value: 'edit',
                                      child: Text('Editar'),
                                    ),
                                    PopupMenuItem(
                                      value: 'delete',
                                      child: Text('Excluir'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              MoneyFormat.format(
                                rule.amount,
                                prefs.currency,
                                hidden: prefs.hideAmounts,
                              ),
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: rule.kind == EntryKind.income
                                    ? context.greenColor
                                    : context.redColor,
                              ),
                            ),
                            Text(
                              rule.active
                                  ? 'Próxima em ${shortDate(rule.next)}'
                                  : 'Pausada ou encerrada',
                              style: TextStyle(
                                color: context.mutedColor,
                                fontSize: 12,
                              ),
                            ),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Ativa'),
                              value: rule.active,
                              onChanged: rule.frequency == null
                                  ? null
                                  : (value) async {
                                      try {
                                        await ref
                                            .read(planningRepositoryProvider)
                                            .setRecurringActive(rule.id, value);
                                        if (value) {
                                          await ref
                                              .read(planningRepositoryProvider)
                                              .processDue();
                                        }
                                      } catch (_) {
                                        if (context.mounted) {
                                          showMessage(
                                            context,
                                            'Não foi possível atualizar a recorrência.',
                                          );
                                        }
                                      }
                                    },
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

class RecurringEditor extends ConsumerWidget {
  final int? id;
  const RecurringEditor({super.key, this.id});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cats = ref.watch(categoriesProvider);
    final rules = id == null ? null : ref.watch(recurringProvider);
    final prefs = ref.watch(preferencesProvider).value ?? Preferences();
    if (cats.hasError || (rules?.hasError ?? false)) {
      return const Scaffold(body: PlanningError());
    }
    if (cats.isLoading || (rules?.isLoading ?? false)) {
      return const Scaffold(body: LoadingIndicator());
    }
    final rule = rules?.value?.where((r) => r.id == id).firstOrNull;
    if (id != null && rule == null) {
      return const Scaffold(
        body: PlanningError(message: 'Recorrência não encontrada.'),
      );
    }
    return _RecurringForm(
      key: ValueKey(id),
      rule: rule,
      categories: cats.requireValue,
      currency: prefs.currency,
    );
  }
}

class _RecurringForm extends ConsumerStatefulWidget {
  final RecurringInfo? rule;
  final List<CategoryInfo> categories;
  final String currency;
  const _RecurringForm({
    super.key,
    required this.rule,
    required this.categories,
    required this.currency,
  });
  @override
  ConsumerState<_RecurringForm> createState() => _RecurringFormState();
}

class _RecurringFormState extends ConsumerState<_RecurringForm> {
  late final title = TextEditingController(text: widget.rule?.title ?? '');
  late final amount = TextEditingController(
    text: widget.rule == null
        ? ''
        : MoneyFormat.input(widget.rule!.amount, currency: widget.currency),
  );
  late EntryKind kind = widget.rule?.kind ?? EntryKind.expense;
  late int? category = widget.rule?.category.id;
  late RepeatFrequency frequency =
      widget.rule?.frequency ?? RepeatFrequency.monthly;
  late DateTime start = RecurrenceCalendar.day(
    widget.rule?.start ?? DateTime.now(),
  );
  late DateTime? end = widget.rule?.end;
  String? error;
  bool busy = false;
  @override
  void dispose() {
    title.dispose();
    amount.dispose();
    super.dispose();
  }

  Future<void> save() async {
    final value = MoneyFormat.parse(amount.text, currency: widget.currency);
    if (title.text.trim().isEmpty ||
        value == null ||
        value <= 0 ||
        category == null ||
        (end != null && end!.isBefore(start))) {
      setState(
        () => error = 'Informe título, valor, categoria e um período válido.',
      );
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final repo = ref.read(planningRepositoryProvider);
      await repo.saveRecurring(
        id: widget.rule?.id,
        title: title.text,
        amount: value,
        kind: kind,
        categoryId: category!,
        frequency: frequency,
        start: start,
        end: end,
      );
      await repo.processDue();
      if (mounted) {
        showMessage(context, 'Recorrência salva.');
        context.pop();
      }
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Não foi possível concluir a atualização.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cats = widget.categories.where((c) => c.kind == kind).toList();
    final chosen = category != null && cats.any((c) => c.id == category)
        ? category
        : null;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.rule == null ? 'Nova recorrência' : 'Editar recorrência',
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            PeriodSelector(
              labels: const ['Entrada', 'Saída'],
              selected: kind == EntryKind.income ? 0 : 1,
              onChanged: (i) => setState(() {
                kind = i == 0 ? EntryKind.income : EntryKind.expense;
                category = null;
              }),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: title,
              maxLength: 80,
              decoration: const InputDecoration(labelText: 'Título'),
            ),
            AmountInput(controller: amount, currency: widget.currency),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              key: ValueKey(kind),
              initialValue: chosen,
              decoration: const InputDecoration(labelText: 'Categoria'),
              items: [
                for (final c in cats)
                  DropdownMenuItem(value: c.id, child: Text(c.name)),
              ],
              onChanged: (v) => setState(() => category = v),
            ),
            const SizedBox(height: 16),
            const Text(
              'Frequência',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            PeriodSelector(
              labels: [for (final f in RepeatFrequency.values) f.label],
              selected: frequency.index,
              onChanged: (i) =>
                  setState(() => frequency = RepeatFrequency.values[i]),
            ),
            const SizedBox(height: 12),
            PlanningDateField(
              label: 'Data inicial',
              date: start,
              enabled: widget.rule == null,
              onChanged: (v) => setState(() => start = v),
            ),
            PlanningDateField(
              label: 'Data final opcional',
              date: end,
              onChanged: (v) => setState(() => end = v),
              onClear: () => setState(() => end = null),
            ),
            Text(
              'Os lançamentos vencidos são criados quando o app estiver aberto. Ao reativar, os períodos pausados são ignorados.',
              style: TextStyle(color: context.mutedColor, fontSize: 12),
            ),
            if (error != null)
              Text(error!, style: TextStyle(color: context.redColor)),
            const SizedBox(height: 16),
            PrimaryButton(
              label: 'Salvar recorrência',
              busy: busy,
              onPressed: save,
            ),
          ],
        ),
      ),
    );
  }
}
