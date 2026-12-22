import 'package:material_ui/material_ui.dart' hide LoadingIndicator;
import 'package:go_router/go_router.dart';

import '../../core/widgets/finora_widgets.dart';

class PlanningHub extends StatelessWidget {
  const PlanningHub({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Planejamento')),
    body: ListView(
      padding: const EdgeInsets.all(18),
      children: [
        FinancialCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              SettingsTile(
                icon: Icons.event_available_outlined,
                title: 'Compromissos futuros',
                subtitle: 'Receitas e despesas previstas',
                onTap: () => context.push('/scheduled'),
              ),
              SettingsTile(
                icon: Icons.account_balance_wallet_outlined,
                title: 'Orçamentos',
                subtitle: 'Limites de gastos por período',
                onTap: () => context.push('/budgets'),
              ),
              SettingsTile(
                icon: Icons.flag_outlined,
                title: 'Metas',
                subtitle: 'Objetivos e aportes',
                onTap: () => context.push('/goals'),
              ),
              SettingsTile(
                icon: Icons.repeat_rounded,
                title: 'Recorrências',
                subtitle: 'Lançamentos agendados',
                onTap: () => context.push('/recurring'),
              ),
              SettingsTile(
                icon: Icons.insights_outlined,
                title: 'Análises locais',
                subtitle: 'Comparações e evolução de gastos',
                onTap: () => context.push('/insights'),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
