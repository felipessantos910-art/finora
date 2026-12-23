import 'dart:async';

import 'package:material_ui/material_ui.dart' hide LoadingIndicator;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/finora_theme.dart';
import '../../shared/providers.dart';

enum FacetKind { name, tag, file }

Future<String?> pickFacet(BuildContext context, FacetKind kind) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _FacetPicker(kind: kind),
    );

class _FacetPicker extends ConsumerStatefulWidget {
  final FacetKind kind;
  const _FacetPicker({required this.kind});
  @override
  ConsumerState<_FacetPicker> createState() => _FacetPickerState();
}

class _FacetPickerState extends ConsumerState<_FacetPicker> {
  Timer? timer;
  late Future<List<String>> results = load('');
  Future<List<String>> load(String query) {
    final repo = ref.read(repositoryProvider);
    return switch (widget.kind) {
      FacetKind.name => repo.facetNames(query),
      FacetKind.tag => repo.facetTags(query),
      FacetKind.file => repo.facetFiles().then(
        (rows) => rows
            .where((s) => s.toLowerCase().contains(query.toLowerCase().trim()))
            .toList(),
      ),
    };
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FractionallySizedBox(
    heightFactor: .8,
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        18,
        14,
        18,
        MediaQuery.viewInsetsOf(context).bottom + 12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(switch (widget.kind) {
            FacetKind.name => 'Selecionar nome',
            FacetKind.tag => 'Selecionar tag',
            FacetKind.file => 'Selecionar arquivo',
          }, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          TextField(
            decoration: const InputDecoration(
              hintText: 'Buscar',
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: (text) {
              timer?.cancel();
              timer = Timer(const Duration(milliseconds: 220), () {
                if (mounted) setState(() => results = load(text));
              });
            },
          ),
          Expanded(
            child: FutureBuilder<List<String>>(
              future: results,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return const Center(
                    child: Text('Não foi possível carregar.'),
                  );
                }
                final items = snapshot.data ?? const <String>[];
                if (items.isEmpty) {
                  return Center(
                    child: Text(
                      'Nenhuma opção encontrada.',
                      style: TextStyle(color: context.mutedColor),
                    ),
                  );
                }
                return ListView.builder(
                  itemCount: items.length,
                  itemBuilder: (context, i) => ListTile(
                    title: Text(items[i]),
                    onTap: () => Navigator.pop(context, items[i]),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}
