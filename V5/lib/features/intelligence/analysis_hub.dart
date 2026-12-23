import 'package:material_ui/material_ui.dart' hide LoadingIndicator;
import 'package:go_router/go_router.dart';

import '../../core/theme/finora_theme.dart';

class ToolItem {
  final String title, description, route;
  final IconData icon;
  final bool fresh;
  final int tone;
  const ToolItem(
    this.title,
    this.description,
    this.icon,
    this.route, {
    this.fresh = false,
    this.tone = 0,
  });
}

const analysisTools = [
  ToolItem(
    'Análises',
    'Panorama das suas finanças',
    Icons.bar_chart_rounded,
    '/analysis',
  ),
  ToolItem(
    'Trading View',
    'Evolução do saldo em candles',
    Icons.candlestick_chart_outlined,
    '/analysis/trading',
    fresh: true,
  ),
  ToolItem(
    'Mapa de calor',
    'Movimentações por dia',
    Icons.grid_view_rounded,
    '/analysis/heatmap',
  ),
  ToolItem(
    'Categorias',
    'Distribuição de despesas',
    Icons.donut_large_rounded,
    '/analysis/categories',
  ),
  ToolItem(
    'Relatórios',
    'Consultas e exportação',
    Icons.description_outlined,
    '/analysis/reports',
    tone: 1,
  ),
  ToolItem(
    'Metas',
    'Objetivos e aportes',
    Icons.flag_outlined,
    '/goals',
    tone: 2,
  ),
  ToolItem(
    'Planejamento',
    'Orçamentos e recorrências',
    Icons.event_note_outlined,
    '/planning',
  ),
  ToolItem(
    'Alertas',
    'Avisos e preferências',
    Icons.notifications_none_rounded,
    '/alerts',
    tone: 3,
  ),
];

class ToolGrid extends StatelessWidget {
  final List<ToolItem> items;
  const ToolGrid({super.key, required this.items});
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = constraints.maxWidth >= 680
          ? 4
          : constraints.maxWidth >= 480
          ? 3
          : constraints.maxWidth >= 280
          ? 2
          : 1;
      const gap = 10.0;
      final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final item in items)
            SizedBox(
              width: width,
              child: ToolCard(item: item),
            ),
        ],
      );
    },
  );
}

class ToolCard extends StatelessWidget {
  final ToolItem item;
  const ToolCard({super.key, required this.item});
  @override
  Widget build(BuildContext context) => Material(
    color: context.cardColor,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(
        color: item.fresh
            ? context.greenColor.withValues(alpha: .5)
            : context.borderColor,
      ),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () {
        if (item.route == '/analysis') {
          context.go('/analysis');
        } else {
          context.push(item.route);
        }
      },
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 112),
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    item.icon,
                    color: item.tone == 0
                        ? context.greenColor
                        : FinoraColors.category[item.tone],
                    size: 25,
                  ),
                  const Spacer(),
                  if (item.fresh)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: context.greenColor.withValues(alpha: .14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'Novo',
                        style: TextStyle(
                          color: context.greenColor,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                item.title,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                item.description,
                style: TextStyle(
                  color: context.mutedColor,
                  fontSize: 12,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class AnalysisHub extends StatelessWidget {
  const AnalysisHub({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Análises'), centerTitle: false),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
      children: [
        Text(
          'Central de inteligência',
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 5),
        Text(
          'Explore os dados financeiros armazenados neste dispositivo.',
          style: TextStyle(color: context.mutedColor),
        ),
        const SizedBox(height: 18),
        ToolGrid(
          items: [
            ...analysisTools.where((item) => item.route != '/analysis'),
            const ToolItem(
              'Tendência financeira',
              'Receitas e despesas ao longo do tempo',
              Icons.trending_up_rounded,
              '/analysis/trends',
            ),
          ],
        ),
      ],
    ),
  );
}
