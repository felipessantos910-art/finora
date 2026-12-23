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

class GoalsScreen extends ConsumerWidget {
  const GoalsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goals = ref.watch(goalsProvider);
    final prefs = ref.watch(preferencesProvider).value ?? Preferences();
    return Scaffold(
      appBar: AppBar(title: const Text('Metas')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/goals/new'),
        icon: const Icon(Icons.add),
        label: const Text('Nova meta'),
      ),
      body: goals.when(
        loading: () => const LoadingIndicator(),
        error: (_, _) => const PlanningError(),
        data: (items) => items.isEmpty
            ? const EmptyState(
                icon: Icons.flag_outlined,
                title: 'Nenhuma meta',
                message: 'Crie uma meta e acompanhe seus aportes.',
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 90),
                children: [
                  for (final goal in items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: FinancialCard(
                        padding: EdgeInsets.zero,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () => context.push('/goals/${goal.id}'),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        goal.name,
                                        style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    const Icon(Icons.chevron_right),
                                  ],
                                ),
                                if (goal.targetDate != null)
                                  Text(
                                    'Até ${shortDate(goal.targetDate!)}',
                                    style: TextStyle(
                                      color: context.mutedColor,
                                      fontSize: 12,
                                    ),
                                  ),
                                const SizedBox(height: 10),
                                ProgressAmount(
                                  current: goal.current,
                                  target: goal.target,
                                  prefs: prefs,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

class GoalDetails extends ConsumerWidget {
  final int id;
  const GoalDetails({super.key, required this.id});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goal = ref.watch(goalProvider(id));
    final contributions = ref.watch(contributionsProvider(id));
    final prefs = ref.watch(preferencesProvider).value ?? Preferences();
    Future<void> add() async {
      final result =
          await showDialog<({Money amount, DateTime date, String? note})>(
            context: context,
            builder: (_) => _ContributionDialog(currency: prefs.currency),
          );
      if (result == null || !context.mounted) return;
      try {
        await ref
            .read(planningRepositoryProvider)
            .addContribution(id, result.amount, result.date, note: result.note);
        if (context.mounted) showMessage(context, 'Aporte registrado.');
      } catch (_) {
        if (context.mounted) {
          showMessage(context, 'Não foi possível registrar o aporte.');
        }
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detalhes da meta'),
        actions: [
          IconButton(
            tooltip: 'Editar',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => context.push('/goals/$id/edit'),
          ),
          IconButton(
            tooltip: 'Excluir',
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              if (!await confirmationDialog(
                    context,
                    title: 'Excluir meta?',
                    message: 'O histórico de aportes desta meta também será excluído.',
                    confirmLabel: 'Excluir',
                    destructive: true,
                  ) ||
                  !context.mounted) {
                return;
              }
              try {
                await ref.read(planningRepositoryProvider).deleteGoal(id);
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
      body: goal.isLoading || contributions.isLoading
          ? const LoadingIndicator()
          : goal.hasError || contributions.hasError
          ? const PlanningError()
          : goal.value == null
          ? const PlanningError(message: 'Meta não encontrada.')
          : ListView(
              padding: const EdgeInsets.all(18),
              children: [
                Text(
                  goal.requireValue!.name,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (goal.requireValue!.targetDate != null)
                  Text(
                    'Até ${shortDate(goal.requireValue!.targetDate!)}',
                    style: TextStyle(color: context.mutedColor),
                  ),
                if ((goal.requireValue!.description ?? '').isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(goal.requireValue!.description!),
                  ),
                const SizedBox(height: 16),
                FinancialCard(
                  child: ProgressAmount(
                    current: goal.requireValue!.current,
                    target: goal.requireValue!.target,
                    prefs: prefs,
                  ),
                ),
                const SizedBox(height: 12),
                PrimaryButton(label: 'Registrar aporte', onPressed: add),
                const SizedBox(height: 8),
                Text(
                  'Os aportes acompanham a meta e não alteram o saldo das transações.',
                  style: TextStyle(color: context.mutedColor, fontSize: 12),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Histórico de aportes',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                ),
                if (contributions.requireValue.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text('Nenhum aporte registrado.'),
                  ),
                for (final item in contributions.requireValue)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      MoneyFormat.format(
                        item.amount,
                        prefs.currency,
                        hidden: prefs.hideAmounts,
                      ),
                    ),
                    subtitle: Text(
                      '${shortDate(item.date)}${(item.note ?? '').isEmpty ? '' : ' · ${item.note}'}',
                    ),
                    trailing: IconButton(
                      tooltip: 'Excluir aporte',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        if (!await confirmationDialog(
                              context,
                              title: 'Excluir aporte?',
                              message:
                                  'O valor acumulado da meta será atualizado.',
                              confirmLabel: 'Excluir',
                              destructive: true,
                            ) ||
                            !context.mounted) {
                          return;
                        }
                        try {
                          await ref
                              .read(planningRepositoryProvider)
                              .deleteContribution(item.id);
                        } catch (_) {
                          if (context.mounted) {
                            showMessage(
                              context,
                              'Não foi possível excluir o aporte.',
                            );
                          }
                        }
                      },
                    ),
                  ),
              ],
            ),
    );
  }
}

class GoalEditor extends ConsumerWidget {
  final int? id;
  const GoalEditor({super.key, this.id});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = id == null ? null : ref.watch(goalProvider(id!));
    final prefs = ref.watch(preferencesProvider).value ?? Preferences();
    if (state?.isLoading ?? false) {
      return const Scaffold(body: LoadingIndicator());
    }
    if ((state?.hasError ?? false) || (id != null && state?.value == null)) {
      return const Scaffold(body: PlanningError(message: 'Meta indisponível.'));
    }
    return _GoalForm(
      key: ValueKey(id),
      goal: state?.value,
      currency: prefs.currency,
    );
  }
}

class _GoalForm extends ConsumerStatefulWidget {
  final GoalInfo? goal;
  final String currency;
  const _GoalForm({super.key, required this.goal, required this.currency});
  @override
  ConsumerState<_GoalForm> createState() => _GoalFormState();
}

class _GoalFormState extends ConsumerState<_GoalForm> {
  late final name = TextEditingController(text: widget.goal?.name ?? '');
  late final amount = TextEditingController(
    text: widget.goal == null
        ? ''
        : MoneyFormat.input(widget.goal!.target, currency: widget.currency),
  );
  late final description = TextEditingController(
    text: widget.goal?.description ?? '',
  );
  late DateTime? date = widget.goal?.targetDate;
  String? error;
  bool busy = false;
  @override
  void dispose() {
    name.dispose();
    amount.dispose();
    description.dispose();
    super.dispose();
  }

  Future<void> save() async {
    final target = MoneyFormat.parse(amount.text, currency: widget.currency);
    if (name.text.trim().isEmpty || target == null || target <= 0) {
      setState(() => error = 'Informe um nome e um valor desejado válido.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await ref
          .read(planningRepositoryProvider)
          .saveGoal(
            id: widget.goal?.id,
            name: name.text,
            target: target,
            targetDate: date,
            description: description.text,
          );
      if (mounted) {
        showMessage(context, 'Meta salva.');
        context.pop();
      }
    } catch (_) {
      if (mounted) setState(() => error = 'Não foi possível salvar a meta.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.goal == null ? 'Nova meta' : 'Editar meta'),
    ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          TextField(
            controller: name,
            maxLength: 80,
            decoration: const InputDecoration(labelText: 'Nome da meta'),
          ),
          AmountInput(controller: amount, currency: widget.currency),
          const SizedBox(height: 12),
          TextField(
            controller: description,
            maxLength: 300,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Descrição opcional'),
          ),
          PlanningDateField(
            label: 'Data prevista',
            date: date,
            onChanged: (v) => setState(() => date = v),
            onClear: () => setState(() => date = null),
          ),
          if (error != null)
            Text(error!, style: TextStyle(color: context.redColor)),
          const SizedBox(height: 16),
          PrimaryButton(label: 'Salvar meta', busy: busy, onPressed: save),
        ],
      ),
    ),
  );
}

class _ContributionDialog extends StatefulWidget {
  final String currency;
  const _ContributionDialog({required this.currency});
  @override
  State<_ContributionDialog> createState() => _ContributionDialogState();
}

class _ContributionDialogState extends State<_ContributionDialog> {
  final amount = TextEditingController();
  final note = TextEditingController();
  DateTime date = DateTime.now();
  String? error;
  @override
  void dispose() {
    amount.dispose();
    note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Registrar aporte'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AmountInput(
            controller: amount,
            currency: widget.currency,
            error: error,
          ),
          TextField(
            controller: note,
            maxLength: 150,
            decoration: const InputDecoration(labelText: 'Nota opcional'),
          ),
          DateSelector(
            date: RecurrenceCalendar.day(date),
            onChanged: (v) => setState(() => date = v),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      TextButton(
        onPressed: () {
          final value = MoneyFormat.parse(
            amount.text,
            currency: widget.currency,
          );
          if (value == null || value <= 0) {
            setState(() => error = 'Informe um valor válido.');
            return;
          }
          Navigator.pop(context, (amount: value, date: date, note: note.text));
        },
        child: const Text('Registrar'),
      ),
    ],
  );
}
