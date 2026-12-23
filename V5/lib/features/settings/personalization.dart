import 'package:material_ui/material_ui.dart' hide LoadingIndicator;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/finora_theme.dart';
import '../../core/widgets/finora_widgets.dart';
import '../../domain/customization.dart';
import '../../domain/finance.dart';
import '../../shared/providers.dart';

class PersonalizationScreen extends ConsumerWidget {
  const PersonalizationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(preferencesProvider);
    Future<void> save(Preferences prefs) async {
      try {
        await ref.read(repositoryProvider).savePreferences(prefs);
      } catch (_) {
        if (context.mounted) {
          showMessage(context, 'Não foi possível salvar a preferência.');
        }
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Personalização')),
      body: state.when(
        loading: () => const LoadingIndicator(),
        error: (_, _) =>
            const Center(child: Text('Preferências indisponíveis.')),
        data: (prefs) => ListView(
          padding: const EdgeInsets.all(18),
          children: [
            FinancialCard(
              padding: EdgeInsets.zero,
              child: SettingsTile(
                icon: Icons.dashboard_customize_outlined,
                title: 'Editar tela inicial',
                subtitle: 'Organize, mostre ou oculte os blocos',
                onTap: () => context.push('/personalization/dashboard'),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Cor de destaque',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            FinancialCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (var i = 0; i < FinoraColors.accents.length; i++)
                        Semantics(
                          button: true,
                          selected:
                              prefs.accentColor == null &&
                              prefs.accentIndex == i,
                          label: 'Cor de destaque ${i + 1}',
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => save(
                              prefs.copyWith(
                                accentIndex: i,
                                clearAccentColor: true,
                              ),
                            ),
                            child: CircleAvatar(
                              radius: 21,
                              backgroundColor: FinoraColors.accents[i],
                              child:
                                  prefs.accentColor == null &&
                                      prefs.accentIndex == i
                                  ? const Icon(Icons.check, color: Colors.black)
                                  : null,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final color = await showDialog<int>(
                        context: context,
                        builder: (_) => _ColorDialog(
                          initial:
                              prefs.accentColor ??
                              FinoraColors
                                  .accents[prefs.accentIndex.clamp(0, 5)]
                                  .toARGB32(),
                        ),
                      );
                      if (color != null && context.mounted) {
                        await save(prefs.copyWith(accentColor: color));
                      }
                    },
                    icon: const Icon(Icons.palette_outlined),
                    label: Text(
                      prefs.accentColor == null
                          ? 'Cor personalizada'
                          : AccentParser.hex(prefs.accentColor!),
                    ),
                  ),
                  Text(
                    'Escolha por HEX ou RGB.',
                    style: TextStyle(color: context.mutedColor, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ColorDialog extends StatefulWidget {
  final int initial;
  const _ColorDialog({required this.initial});
  @override
  State<_ColorDialog> createState() => _ColorDialogState();
}

class _ColorDialogState extends State<_ColorDialog> {
  late int color = widget.initial;
  late final controller = TextEditingController(text: AccentParser.hex(color));
  String? error;
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void channel(int index, double value) {
    final shift = (2 - index) * 8;
    setState(() {
      color = (color & ~(255 << shift)) | (value.round() << shift);
      controller.text = AccentParser.hex(color);
      error = null;
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Cor personalizada'),
    content: SizedBox(
      width: 320,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 42,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Color(color),
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              decoration: InputDecoration(
                labelText: 'HEX ou RGB',
                hintText: '#21E68C ou rgb(33,230,140)',
                errorText: error,
              ),
              onChanged: (text) {
                final parsed = AccentParser.parse(text);
                setState(() {
                  if (parsed != null) color = parsed;
                  error = parsed == null ? 'Cor inválida' : null;
                });
              },
            ),
            for (var i = 0; i < 3; i++)
              Row(
                children: [
                  Text(['R', 'G', 'B'][i]),
                  Expanded(
                    child: Slider(
                      min: 0,
                      max: 255,
                      divisions: 255,
                      value: ((color >> ((2 - i) * 8)) & 255).toDouble(),
                      onChanged: (v) => channel(i, v),
                    ),
                  ),
                  SizedBox(
                    width: 30,
                    child: Text(
                      '${(color >> ((2 - i) * 8)) & 255}',
                      textAlign: TextAlign.end,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      TextButton(
        onPressed: error == null ? () => Navigator.pop(context, color) : null,
        child: const Text('Aplicar'),
      ),
    ],
  );
}

IconData dashboardIcon(DashboardBlock block) => switch (block) {
  DashboardBlock.balance => Icons.account_balance_wallet_outlined,
  DashboardBlock.metrics => Icons.swap_vert_rounded,
  DashboardBlock.performance => Icons.insights_outlined,
  DashboardBlock.tools => Icons.bolt_outlined,
  DashboardBlock.candles => Icons.candlestick_chart_outlined,
  DashboardBlock.heatmap => Icons.grid_view_rounded,
  DashboardBlock.categories => Icons.donut_large_rounded,
  DashboardBlock.trends => Icons.trending_up_rounded,
  DashboardBlock.goals => Icons.flag_outlined,
  DashboardBlock.alerts => Icons.notifications_none_rounded,
  DashboardBlock.recent => Icons.receipt_long_outlined,
};

class DashboardEditor extends ConsumerWidget {
  const DashboardEditor({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(preferencesProvider);
    return state.when(
      loading: () => const Scaffold(body: LoadingIndicator()),
      error: (_, _) => const Scaffold(
        body: Center(child: Text('Preferências indisponíveis.')),
      ),
      data: (prefs) => _DashboardEditor(initial: prefs.layout),
    );
  }
}

class _DashboardEditor extends ConsumerStatefulWidget {
  final DashboardLayout initial;
  const _DashboardEditor({required this.initial});
  @override
  ConsumerState<_DashboardEditor> createState() => _DashboardEditorState();
}

class _DashboardEditorState extends ConsumerState<_DashboardEditor> {
  late DashboardLayout draft = widget.initial;
  bool busy = false;

  void changeItem(int index, DashboardItem item) => setState(() {
    final items = [...draft.items]..[index] = item;
    draft = draft.copyWith(items: items);
  });

  Future<void> save() async {
    setState(() => busy = true);
    try {
      final repo = ref.read(repositoryProvider);
      final prefs = await repo.getPreferences();
      await repo.savePreferences(
        prefs.copyWith(dashboardLayout: draft.encode()),
      );
      if (mounted) {
        showMessage(context, 'Tela inicial personalizada.');
        context.pop();
      }
    } catch (_) {
      if (mounted) {
        showMessage(context, 'Não foi possível salvar a tela inicial.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Editar tela inicial'),
      actions: [
        TextButton(
          onPressed: () => setState(() => draft = DashboardLayout.defaults()),
          child: const Text('Restaurar padrão'),
        ),
      ],
    ),
    body: CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Prévia',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 10),
                FinancialCard(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final width = constraints.maxWidth;
                      return Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final item in draft.items.where(
                            (i) => i.visible,
                          ))
                            SizedBox(
                              width:
                                  draft.view == DashboardView.grid &&
                                      item.width == BlockWidth.half
                                  ? (width - 6) / 2
                                  : width,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: context.greenColor.withValues(
                                    alpha: .10,
                                  ),
                                  border: Border.all(
                                    color: context.greenColor.withValues(
                                      alpha: .55,
                                    ),
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      dashboardIcon(item.block),
                                      size: 17,
                                      color: context.greenColor,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        item.block.title,
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          if (!draft.items.any((i) => i.visible))
                            const Text('Nenhum bloco visível.'),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Layout',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                SegmentedButton<DashboardView>(
                  segments: const [
                    ButtonSegment(
                      value: DashboardView.list,
                      label: Text('Lista'),
                      icon: Icon(Icons.view_list_outlined),
                    ),
                    ButtonSegment(
                      value: DashboardView.grid,
                      label: Text('Grade'),
                      icon: Icon(Icons.grid_view_rounded),
                    ),
                  ],
                  selected: {draft.view},
                  onSelectionChanged: (v) =>
                      setState(() => draft = draft.copyWith(view: v.first)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Espaçamento compacto'),
                  value: draft.compact,
                  onChanged: (v) =>
                      setState(() => draft = draft.copyWith(compact: v)),
                ),
                const Text(
                  'Arraste para ordenar',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
        SliverReorderableList(
          itemCount: draft.items.length,
          onReorderItem: (oldIndex, newIndex) => setState(() {
            final items = [...draft.items];
            items.insert(newIndex, items.removeAt(oldIndex));
            draft = draft.copyWith(items: items);
          }),
          itemBuilder: (context, index) {
            final item = draft.items[index];
            return Padding(
              key: ValueKey(item.block),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 3),
              child: FinancialCard(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  children: [
                    ReorderableDragStartListener(
                      index: index,
                      child: const Padding(
                        padding: EdgeInsets.all(8),
                        child: Icon(Icons.drag_indicator_rounded),
                      ),
                    ),
                    Icon(
                      dashboardIcon(item.block),
                      color: context.greenColor,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Text(item.block.title)),
                    if (draft.view == DashboardView.grid)
                      PopupMenuButton<BlockWidth>(
                        tooltip: 'Largura',
                        initialValue: item.width,
                        icon: const Icon(Icons.view_week_outlined, size: 20),
                        onSelected: (v) =>
                            changeItem(index, item.copyWith(width: v)),
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: BlockWidth.full,
                            child: Text('Largura total'),
                          ),
                          PopupMenuItem(
                            value: BlockWidth.half,
                            child: Text('Meia largura'),
                          ),
                        ],
                      ),
                    Switch(
                      value: item.visible,
                      onChanged: (v) =>
                          changeItem(index, item.copyWith(visible: v)),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 16)),
      ],
    ),
    bottomNavigationBar: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: PrimaryButton(
          label: 'Salvar personalização',
          onPressed: save,
          busy: busy,
        ),
      ),
    ),
  );
}
