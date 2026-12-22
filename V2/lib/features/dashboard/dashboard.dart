import 'package:material_ui/material_ui.dart' hide LoadingIndicator;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/formatters/money.dart';
import '../../core/theme/finora_theme.dart';
import '../../core/widgets/finora_widgets.dart';
import '../../data/finance_repository.dart';
import '../../domain/finance.dart';
import '../../shared/providers.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});
  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  int selected = 0;
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final month = Period.month(now);
    final previous = Period.month(DateTime(now.year, now.month - 1));
    final labels = ['1M', '3M', '6M', '1A', 'Tudo'];
    final count = [1, 3, 6, 12, 0][selected];
    final period = Period(
      count == 0 ? DateTime(1900) : DateTime(now.year, now.month - count + 1),
      FinancialRules.tomorrow(now),
    );
    final prefs = ref.watch(preferencesProvider);
    final balance = ref.watch(
      totalsProvider(Period(DateTime(1900), FinancialRules.tomorrow(now))),
    );
    final current = ref.watch(totalsProvider(month));
    final prior = ref.watch(totalsProvider(previous));
    final selectedTotals = ref.watch(totalsProvider(period));
    final months = ref.watch(monthsProvider(6));
    final recent = ref.watch(entriesProvider(const HistoryQuery(limit: 5)));
    final values = [
      prefs,
      balance,
      current,
      prior,
      selectedTotals,
      months,
      recent,
    ];
    if (values.any((v) => v.hasError)) {
      return const SafeArea(
        child: Center(child: Text('Não foi possível carregar o resumo.')),
      );
    }
    if (values.any((v) => v.isLoading)) return const LoadingIndicator();
    final p = prefs.requireValue;
    final totals = selectedTotals.requireValue;
    final points = months.requireValue;
    final name = p.displayName.trim();
    final change = FinancialRules.changePercent(
      current.requireValue.net,
      prior.requireValue.net,
    );
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name.isEmpty ? 'Olá!' : 'Olá, $name 👋',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Vamos organizar suas finanças hoje?',
                      style: TextStyle(color: context.mutedColor, fontSize: 13),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Configurações',
                onPressed: () => context.go('/profile'),
                icon: const Icon(Icons.settings_outlined),
              ),
            ],
          ),
          const SizedBox(height: 18),
          BalanceCard(
            balance: FinancialRules.balance(
              p.initialBalance,
              balance.requireValue,
            ),
            preferences: p,
            change: change,
            points: points,
            showChart: p.showChart,
            onToggle: () => ref
                .read(repositoryProvider)
                .savePreferences(p.copyWith(hideAmounts: !p.hideAmounts)),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _TotalCard(
                  label: 'Entradas',
                  amount: totals.income,
                  prefs: p,
                  income: true,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _TotalCard(
                  label: 'Saídas',
                  amount: totals.expense,
                  prefs: p,
                  income: false,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          PeriodSelector(
            labels: labels,
            selected: selected,
            onChanged: (i) => setState(() => selected = i),
          ),
          if (p.showChart) ...[
            const SizedBox(height: 16),
            Text(
              'Movimentações · últimos 6 meses',
              style: TextStyle(color: context.mutedColor, fontSize: 12),
            ),
            const SizedBox(height: 8),
            if (p.hideAmounts)
              const SizedBox(
                height: 100,
                child: Center(child: Text('Valores ocultos')),
              )
            else ...[
              SizedBox(height: 104, child: FinancialChart(points: points)),
              const SizedBox(height: 6),
              Row(
                children: [
                  for (final point in points)
                    Expanded(
                      child: Text(
                        DateFormat.MMM('pt_BR')
                            .format(point.month)
                            .replaceAll('.', ''),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11,
                          color: context.mutedColor,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '● Entradas   ● Saídas',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: context.mutedColor),
              ),
            ],
          ],
          if (p.showPlanning) ...[
            const SizedBox(height: 18),
            const Text(
              'Planejamento',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _PlanningButton(
                  icon: Icons.account_balance_wallet_outlined,
                  label: 'Orçamentos',
                  route: '/budgets',
                ),
                _PlanningButton(
                  icon: Icons.flag_outlined,
                  label: 'Metas',
                  route: '/goals',
                ),
                _PlanningButton(
                  icon: Icons.repeat_rounded,
                  label: 'Recorrências',
                  route: '/recurring',
                ),
              ],
            ),
          ],
          if (p.showRecent) ...[
            const SizedBox(height: 18),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Últimas transações',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                  ),
                ),
                TextButton(
                  onPressed: () => context.go('/transactions'),
                  child: const Text('Ver todas →'),
                ),
              ],
            ),
            if (recent.requireValue.isEmpty)
              EmptyState(
                icon: Icons.receipt_long_outlined,
                title: 'Nenhuma transação',
                message: 'Registre sua primeira entrada ou saída.',
                action: TextButton(
                  onPressed: () => context.push('/transaction/new'),
                  child: const Text('Adicionar transação'),
                ),
              )
            else
              for (final entry in recent.requireValue)
                TransactionTile(
                  entry: entry,
                  preferences: p,
                  onTap: () => context.push('/entry/${entry.id}'),
                ),
          ],
        ],
      ),
    );
  }
}

class _PlanningButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final String route;
  const _PlanningButton({
    required this.icon,
    required this.label,
    required this.route,
  });
  @override
  Widget build(BuildContext context) => ActionChip(
    avatar: Icon(icon, size: 18, color: context.greenColor),
    label: Text(label),
    onPressed: () => context.push(route),
  );
}

class _TotalCard extends StatelessWidget {
  final String label;
  final int amount;
  final Preferences prefs;
  final bool income;
  const _TotalCard({
    required this.label,
    required this.amount,
    required this.prefs,
    required this.income,
  });
  @override
  Widget build(BuildContext context) {
    final color = income ? context.greenColor : context.redColor;
    return FinancialCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color.withValues(alpha: .14),
                ),
                child: Icon(
                  income ? Icons.north_east_rounded : Icons.south_rounded,
                  size: 16,
                  color: color,
                ),
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(color: context.mutedColor, fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              MoneyFormat.format(
                amount,
                prefs.currency,
                hidden: prefs.hideAmounts,
              ),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
