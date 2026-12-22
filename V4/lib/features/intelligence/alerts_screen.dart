import 'package:material_ui/material_ui.dart' hide LoadingIndicator;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/finora_theme.dart';
import '../../core/widgets/finora_widgets.dart';
import '../../domain/analytics.dart';
import '../../shared/providers.dart';

IconData alertIcon(FinancialAlertKind kind) => switch (kind) {
  FinancialAlertKind.budget => Icons.account_balance_wallet_outlined,
  FinancialAlertKind.increase => Icons.trending_up_rounded,
  FinancialAlertKind.due => Icons.event_outlined,
  FinancialAlertKind.goal => Icons.flag_outlined,
  FinancialAlertKind.unusual => Icons.insights_outlined,
};

class AlertsScreen extends ConsumerWidget {
  const AlertsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alerts = ref.watch(alertsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Alertas'),
        actions: [
          IconButton(
            tooltip: 'Preferências de alertas',
            icon: const Icon(Icons.tune_rounded),
            onPressed: () => context.push('/alerts/settings'),
          ),
          IconButton(
            tooltip: 'Marcar todos como lidos',
            icon: const Icon(Icons.done_all_rounded),
            onPressed: alerts.value == null
                ? null
                : () async {
                    await ref
                        .read(alertRepositoryProvider)
                        .markRead(alerts.requireValue.map((a) => a.key));
                  },
          ),
        ],
      ),
      body: alerts.when(
        loading: () => const LoadingIndicator(),
        error: (_, _) => const Center(child: Text('Alertas indisponíveis.')),
        data: (items) => items.isEmpty
            ? const EmptyState(
                icon: Icons.notifications_none_rounded,
                title: 'Nenhum alerta',
                message: 'Os avisos aparecem quando os registros atendem às regras configuradas.',
              )
            : ListView(
                padding: const EdgeInsets.all(18),
                children: [
                  for (final item in items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: FinancialCard(
                        padding: EdgeInsets.zero,
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: context.greenColor.withValues(
                              alpha: .14,
                            ),
                            child: Icon(
                              alertIcon(item.kind),
                              color: context.greenColor,
                            ),
                          ),
                          title: Text(
                            item.title,
                            style: TextStyle(
                              fontWeight: item.read
                                  ? FontWeight.w500
                                  : FontWeight.w700,
                            ),
                          ),
                          subtitle: Text(item.message),
                          trailing: item.read
                              ? const Icon(Icons.chevron_right)
                              : Icon(
                                  Icons.circle,
                                  size: 9,
                                  color: context.greenColor,
                                ),
                          onTap: () async {
                            await ref.read(alertRepositoryProvider).markRead([
                              item.key,
                            ]);
                            if (context.mounted) context.push(item.route);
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

class AlertSettingsScreen extends ConsumerWidget {
  const AlertSettingsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(alertPreferencesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Preferências de alertas')),
      body: state.when(
        loading: () => const LoadingIndicator(),
        error: (_, _) =>
            const Center(child: Text('Preferências indisponíveis.')),
        data: (p) {
          Future<void> save(AlertPreferences value) =>
              ref.read(alertRepositoryProvider).savePreferences(value);
          return ListView(
            padding: const EdgeInsets.all(18),
            children: [
              Text(
                'Avisos no aplicativo',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                'As regras são avaliadas com o Finora aberto.',
                style: TextStyle(color: context.mutedColor),
              ),
              const SizedBox(height: 12),
              FinancialCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    SwitchListTile(
                      title: const Text('Limites de orçamento'),
                      subtitle: const Text(
                        'Quando uma categoria ultrapassa o limite',
                      ),
                      value: p.budgets,
                      onChanged: (v) => save(p.copyWith(budgets: v)),
                    ),
                    SwitchListTile(
                      title: const Text('Aumento de despesas'),
                      subtitle: const Text(
                        'Variação de pelo menos 50% em 30 dias',
                      ),
                      value: p.increases,
                      onChanged: (v) => save(p.copyWith(increases: v)),
                    ),
                    SwitchListTile(
                      title: const Text('Vencimentos'),
                      subtitle: const Text(
                        'Despesas previstas nos próximos 7 dias',
                      ),
                      value: p.due,
                      onChanged: (v) => save(p.copyWith(due: v)),
                    ),
                    SwitchListTile(
                      title: const Text('Metas alcançadas'),
                      value: p.goals,
                      onChanged: (v) => save(p.copyWith(goals: v)),
                    ),
                    SwitchListTile(
                      title: const Text('Movimentações fora do padrão'),
                      subtitle: const Text(
                        'Despesas a partir do dobro da média anterior da categoria',
                      ),
                      value: p.unusual,
                      onChanged: (v) => save(p.copyWith(unusual: v)),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
