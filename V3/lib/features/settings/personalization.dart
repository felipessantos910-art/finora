import 'package:material_ui/material_ui.dart' hide LoadingIndicator;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/finora_theme.dart';
import '../../core/widgets/finora_widgets.dart';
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
            const Text(
              'Cor de destaque',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            FinancialCard(
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var i = 0; i < FinoraColors.accents.length; i++)
                    Semantics(
                      button: true,
                      selected: prefs.accentIndex == i,
                      label: 'Cor de destaque ${i + 1}',
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => save(prefs.copyWith(accentIndex: i)),
                        child: CircleAvatar(
                          radius: 21,
                          backgroundColor: FinoraColors.accents[i],
                          child: prefs.accentIndex == i
                              ? const Icon(Icons.check, color: Colors.black)
                              : null,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Tela inicial',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            FinancialCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  SwitchListTile(
                    title: const Text('Gráficos'),
                    subtitle: const Text('Exibir gráficos no início'),
                    value: prefs.showChart,
                    onChanged: (v) => save(prefs.copyWith(showChart: v)),
                  ),
                  SwitchListTile(
                    title: const Text('Transações recentes'),
                    value: prefs.showRecent,
                    onChanged: (v) => save(prefs.copyWith(showRecent: v)),
                  ),
                  SwitchListTile(
                    title: const Text('Atalhos de planejamento'),
                    value: prefs.showPlanning,
                    onChanged: (v) => save(prefs.copyWith(showPlanning: v)),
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
