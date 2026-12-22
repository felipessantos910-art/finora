import 'package:material_ui/material_ui.dart' hide LoadingIndicator;
import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/finora_theme.dart';
import '../../core/widgets/finora_widgets.dart';
import '../../core/widgets/artwork.dart';
import '../../domain/finance.dart';
import '../../domain/planning.dart';
import '../../shared/providers.dart';
import 'planning_widgets.dart';

class CategoriesScreen extends ConsumerWidget {
  const CategoriesScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesProvider);
    Future<void> edit([
      CategoryInfo? category,
      EntryKind kind = EntryKind.expense,
    ]) async {
      final result = await showDialog<bool>(
        context: context,
        builder: (_) => _CategoryDialog(category: category, initialKind: kind),
      );
      if (result == true && context.mounted) {
        showMessage(context, 'Categoria salva.');
      }
    }

    Future<void> remove(CategoryInfo category) async {
      if (!await confirmationDialog(
            context,
            title: 'Excluir categoria?',
            message: 'Categorias em uso por transações, orçamentos ou recorrências precisam ser mantidas.',
            confirmLabel: 'Excluir',
            destructive: true,
          ) ||
          !context.mounted) {
        return;
      }
      try {
        await ref.read(planningRepositoryProvider).deleteCategory(category.id);
        if (context.mounted) showMessage(context, 'Categoria excluída.');
      } on StateError catch (e) {
        if (context.mounted) showMessage(context, e.message);
      } catch (_) {
        if (context.mounted) {
          showMessage(context, 'Não foi possível excluir a categoria.');
        }
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Categorias')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => edit(),
        icon: const Icon(Icons.add),
        label: const Text('Nova categoria'),
      ),
      body: categories.when(
        loading: () => const LoadingIndicator(),
        error: (_, _) => const PlanningError(),
        data: (items) => ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 90),
          children: [
            for (final kind in EntryKind.values) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  kind == EntryKind.income ? 'Entradas' : 'Saídas',
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              FinancialCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (final category in items.where((c) => c.kind == kind))
                      ListTile(
                        leading: CircleAvatar(
                          backgroundColor: CategoryIcon.colorFor(category.color)
                              .withValues(alpha: .18),
                          child: CategoryIcon(category: category),
                        ),
                        title: Text(category.name),
                        onTap: () => edit(category, kind),
                        trailing: PopupMenuButton<String>(
                          onSelected: (action) {
                            if (action == 'edit') {
                              edit(category, kind);
                            } else {
                              remove(category);
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'edit', child: Text('Editar')),
                            PopupMenuItem(
                              value: 'delete',
                              child: Text('Excluir'),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CategoryDialog extends ConsumerStatefulWidget {
  final CategoryInfo? category;
  final EntryKind initialKind;
  const _CategoryDialog({required this.category, required this.initialKind});
  @override
  ConsumerState<_CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends ConsumerState<_CategoryDialog> {
  late final name = TextEditingController(text: widget.category?.name ?? '');
  late EntryKind kind = widget.category?.kind ?? widget.initialKind;
  late String icon = widget.category?.icon ?? 'more';
  late int color = widget.category?.color.clamp(0, 5) ?? 0;
  late String? image = widget.category?.imageData;
  String? error;
  bool busy = false;
  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (name.text.trim().isEmpty) {
      setState(() => error = 'Informe um nome.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await ref
          .read(planningRepositoryProvider)
          .saveCategory(
            id: widget.category?.id,
            name: name.text,
            kind: kind,
            icon: icon,
            color: color,
            imageData: Value(image),
          );
      if (mounted) Navigator.pop(context, true);
    } on ArgumentError catch (e) {
      if (mounted) {
        setState(() => error = e.message?.toString() ?? 'Categoria inválida.');
      }
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Não foi possível salvar a categoria.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.category == null ? 'Nova categoria' : 'Editar categoria',
    ),
    content: SizedBox(
      width: 360,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.category == null) ...[
              PeriodSelector(
                labels: const ['Entrada', 'Saída'],
                selected: kind.index,
                onChanged: (i) => setState(() => kind = EntryKind.values[i]),
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: name,
              maxLength: 50,
              decoration: InputDecoration(labelText: 'Nome', errorText: error),
            ),
            ArtworkPicker(
              value: image,
              label: 'Logo da categoria',
              fallback: Icon(CategoryIcon.iconFor(icon)),
              onChanged: (v) => setState(() => image = v),
            ),
            const SizedBox(height: 8),
            const Text('Ícone', style: TextStyle(fontWeight: FontWeight.w600)),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (final key in categoryIconKeys)
                  Semantics(
                    button: true,
                    selected: key == icon,
                    label: key,
                    child: IconButton(
                      tooltip: key,
                      onPressed: () => setState(() => icon = key),
                      style: IconButton.styleFrom(
                        backgroundColor: key == icon
                            ? context.greenColor.withValues(alpha: .2)
                            : context.cardColor,
                      ),
                      icon: Icon(
                        CategoryIcon.iconFor(key),
                        color: key == icon
                            ? context.greenColor
                            : context.mutedColor,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            const Text('Cor', style: TextStyle(fontWeight: FontWeight.w600)),
            Wrap(
              spacing: 5,
              children: [
                for (var i = 0; i < 6; i++)
                  Semantics(
                    button: true,
                    selected: color == i,
                    label: 'Cor ${i + 1}',
                    child: IconButton(
                      onPressed: () => setState(() => color = i),
                      icon: CircleAvatar(
                        backgroundColor: CategoryIcon.colorFor(i),
                        radius: 14,
                        child: color == i
                            ? const Icon(
                                Icons.check,
                                size: 16,
                                color: Colors.black,
                              )
                            : null,
                      ),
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
        onPressed: busy ? null : () => Navigator.pop(context),
        child: const Text('Cancelar'),
      ),
      TextButton(onPressed: busy ? null : save, child: const Text('Salvar')),
    ],
  );
}
