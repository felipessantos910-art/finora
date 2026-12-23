import 'package:material_ui/material_ui.dart' hide LoadingIndicator;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/finora_theme.dart';
import '../../core/widgets/finora_widgets.dart';
import '../../core/widgets/artwork.dart';
import '../../domain/finance.dart';
import '../../services/backup_service.dart';
import '../../shared/providers.dart';
import 'backup_actions.dart';
import 'profile_form.dart';
import '../wallets/wallet_screens.dart';
import '../../core/formatters/money.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _appearance(
    BuildContext context,
    WidgetRef ref,
    Preferences prefs,
  ) async {
    final selected = await showDialog<Appearance>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Aparência'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final mode in Appearance.values)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(_appearanceLabel(mode)),
                trailing: mode == prefs.appearance
                    ? Icon(Icons.check_rounded, color: context.greenColor)
                    : null,
                onTap: () => Navigator.pop(context, mode),
              ),
          ],
        ),
      ),
    );
    if (selected != null && context.mounted) {
      await ref
          .read(repositoryProvider)
          .savePreferences(prefs.copyWith(appearance: selected));
    }
  }

  String _appearanceLabel(Appearance mode) => switch (mode) {
    Appearance.dark => 'Escuro',
    Appearance.light => 'Claro',
    Appearance.system => 'Sistema',
  };

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    if (!await confirmationDialog(
          context,
          title: 'Excluir meus dados?',
          message: 'Todas as transações, metas, orçamentos e configurações locais serão apagados.',
          confirmLabel: 'Continuar',
          destructive: true,
        ) ||
        !context.mounted) {
      return;
    }
    if (!await confirmationDialog(
          context,
          title: 'Confirmar exclusão definitiva?',
          message: 'Esta ação não pode ser desfeita. Exporte um backup antes de continuar se desejar manter seus dados.',
          confirmLabel: 'Excluir tudo',
          destructive: true,
        ) ||
        !context.mounted) {
      return;
    }
    try {
      await BackupService(ref.read(databaseProvider)).reset();
      if (context.mounted) {
        context.go('/welcome');
        showMessage(context, 'Dados locais excluídos.');
      }
    } catch (_) {
      if (context.mounted) {
        showMessage(context, 'Não foi possível excluir os dados.');
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(preferencesProvider);
    final wallet = ref.watch(selectedWalletProvider).value;
    final balances = ref.watch(walletBalancesProvider).value ?? [];
    final balance = balances
        .where((b) => b.wallet.id == wallet?.id)
        .firstOrNull;
    return Scaffold(
      appBar: AppBar(title: const Text('Configurações')),
      body: state.when(
        loading: () => const LoadingIndicator(),
        error: (_, _) => const Center(
          child: Text('Não foi possível carregar as configurações.'),
        ),
        data: (prefs) => SafeArea(
          top: false,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              FinancialCard(
                padding: const EdgeInsets.all(8),
                child: ListTile(
                  leading: Artwork(
                    data: prefs.profileImage,
                    size: 44,
                    fallback: CircleAvatar(
                      backgroundColor: context.greenColor.withValues(
                        alpha: .18,
                      ),
                      child: Text(
                        prefs.displayName.trim().isEmpty
                            ? 'F'
                            : prefs.displayName
                                  .trim()
                                  .characters
                                  .first
                                  .toUpperCase(),
                        style: TextStyle(
                          color: context.greenColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  title: Text(
                    prefs.displayName.trim().isEmpty
                        ? 'Perfil local'
                        : prefs.displayName,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text('Conta pessoal'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => _ProfileScreen(prefs: prefs),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              if (wallet != null) ...[
                const WalletSelector(),
                if (balance != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
                    child: Text(
                      'Saldo · ${MoneyFormat.format(balance.balance, wallet.currency, hidden: prefs.hideAmounts)}',
                      style: TextStyle(color: context.mutedColor),
                    ),
                  ),
                TextButton.icon(
                  onPressed: () => context.push('/wallets'),
                  icon: const Icon(Icons.account_balance_wallet_outlined),
                  label: const Text('Gerenciar carteiras'),
                ),
                const SizedBox(height: 8),
              ],
              FinancialCard(
                padding: const EdgeInsets.all(4),
                child: Column(
                  children: [
                    SettingsTile(
                      icon: Icons.visibility_outlined,
                      title: 'Privacidade',
                      subtitle: prefs.hideAmounts
                          ? 'Valores ocultos'
                          : 'Valores visíveis',
                      onTap: () => showDialog<void>(
                        context: context,
                        builder: (_) => const _PrivacyDialog(),
                      ),
                    ),
                    SettingsTile(
                      icon: Icons.folder_outlined,
                      title: 'Backup local',
                      onTap: () => showModalBottomSheet<void>(
                        context: context,
                        useSafeArea: true,
                        builder: (sheetContext) => Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                'Backup local',
                                style: TextStyle(
                                  fontSize: 21,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'O arquivo JSON contém seus dados em texto legível. Guarde-o em um local de sua escolha.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: context.mutedColor),
                              ),
                              const SizedBox(height: 10),
                              SettingsTile(
                                icon: Icons.upload_file_outlined,
                                title: 'Exportar backup',
                                onTap: () {
                                  Navigator.pop(sheetContext);
                                  exportBackup(context, ref);
                                },
                              ),
                              SettingsTile(
                                icon: Icons.download_outlined,
                                title: 'Importar backup',
                                onTap: () {
                                  Navigator.pop(sheetContext);
                                  importBackup(context, ref);
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    SettingsTile(
                      icon: Icons.table_view_outlined,
                      title: 'Movimentações em CSV',
                      onTap: () => context.push('/csv'),
                    ),
                    SettingsTile(
                      icon: Icons.dark_mode_outlined,
                      title: 'Aparência',
                      trailingText: _appearanceLabel(prefs.appearance),
                      onTap: () => _appearance(context, ref, prefs),
                    ),
                    SettingsTile(
                      icon: Icons.palette_outlined,
                      title: 'Personalização',
                      onTap: () => context.push('/personalization'),
                    ),
                    SettingsTile(
                      icon: Icons.category_outlined,
                      title: 'Categorias',
                      onTap: () => context.push('/categories'),
                    ),
                    SettingsTile(
                      icon: Icons.event_note_outlined,
                      title: 'Planejamento',
                      onTap: () => context.push('/planning'),
                    ),
                    SettingsTile(
                      icon: Icons.info_outline_rounded,
                      title: 'Sobre o app',
                      onTap: () => showAboutDialog(
                        context: context,
                        applicationName: 'Finora',
                        applicationVersion: '5.0.0',
                        applicationIcon: const FinoraLogo(size: 38),
                        children: const [
                          Text(
                            'Organizador financeiro pessoal com armazenamento local.',
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              OutlinedButton.icon(
                icon: const Icon(Icons.delete_outline_rounded),
                label: const Text('Excluir meus dados'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: context.redColor,
                  side: BorderSide(color: context.redColor),
                  shape: const StadiumBorder(),
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: () => _delete(context, ref),
              ),
              const SizedBox(height: 12),
              Text(
                'Seus dados são armazenados neste dispositivo.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: context.mutedColor),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileScreen extends ConsumerWidget {
  final Preferences prefs;
  const _ProfileScreen({required this.prefs});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Perfil local')),
    body: SafeArea(
      child: ProfileForm(
        initial: prefs,
        buttonLabel: 'Salvar perfil',
        onSave: (value) async {
          await ref.read(repositoryProvider).savePreferences(value);
          if (context.mounted) {
            showMessage(context, 'Perfil atualizado.');
            Navigator.pop(context);
          }
        },
      ),
    ),
  );
}

class _PrivacyDialog extends ConsumerWidget {
  const _PrivacyDialog();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(preferencesProvider).value;
    return AlertDialog(
      title: const Text('Privacidade'),
      content: SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Ocultar valores'),
        value: prefs?.hideAmounts ?? false,
        onChanged: prefs == null
            ? null
            : (value) async {
                await ref
                    .read(repositoryProvider)
                    .savePreferences(prefs.copyWith(hideAmounts: value));
              },
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Fechar'),
        ),
      ],
    );
  }
}
