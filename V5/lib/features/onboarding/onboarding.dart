import 'package:material_ui/material_ui.dart' hide LoadingIndicator;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/finora_theme.dart';
import '../../core/widgets/finora_widgets.dart';
import '../../shared/providers.dart';
import '../settings/backup_actions.dart';
import '../../core/widgets/artwork.dart';
import '../wallets/wallet_screens.dart';
import '../../core/formatters/money.dart';
import '../../domain/money.dart';

class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final startup = ref.watch(initializeWalletProvider);
    final prefs = ref.watch(preferencesProvider);
    if (startup.isLoading || prefs.isLoading) {
      return const Scaffold(body: LoadingIndicator());
    }
    if (prefs.value?.onboardingComplete == true) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.go('/home');
      });
    }
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return CustomPaint(
              painter: _WelcomePainter(
                context.greenColor.withValues(alpha: .23),
              ),
              child: SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: IntrinsicHeight(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(28, 24, 28, 20),
                      child: Column(
                        children: [
                          Expanded(
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const FinoraLogo(size: 82),
                                  const SizedBox(height: 12),
                                  const Text(
                                    'Finora',
                                    style: TextStyle(
                                      fontSize: 36,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: -1.5,
                                    ),
                                  ),
                                  const SizedBox(height: 28),
                                  Text.rich(
                                    TextSpan(
                                      children: [
                                        const TextSpan(
                                          text: 'Controle suas finanças.\n',
                                        ),
                                        TextSpan(
                                          text: 'Do seu jeito.',
                                          style: TextStyle(
                                            color: context.greenColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 18,
                                      height: 1.4,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          PrimaryButton(
                            label: 'Começar',
                            onPressed: () => context.go('/setup'),
                          ),
                          const SizedBox(height: 6),
                          SecondaryButton(
                            label: 'Entrar',
                            onPressed: () => showDialog<void>(
                              context: context,
                              builder: (dialogContext) => AlertDialog(
                                title: const Text('Acessar dados locais'),
                                content: const Text(
                                  'Para recuperar um perfil em outro dispositivo, selecione um backup do Finora.',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.pop(dialogContext),
                                    child: const Text('Cancelar'),
                                  ),
                                  TextButton(
                                    onPressed: () {
                                      Navigator.pop(dialogContext);
                                      importBackup(context, ref);
                                    },
                                    child: const Text('Selecionar backup'),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _WelcomePainter extends CustomPainter {
  final Color color;
  _WelcomePainter(this.color);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (var i = 0; i < 2; i++) {
      final y = size.height * (i == 0 ? .76 : .64);
      final wave = Path()
        ..moveTo(0, y + size.height * .14)
        ..cubicTo(
          size.width * .42,
          y + size.height * .17,
          size.width * .63,
          y + size.height * .01,
          size.width,
          y,
        )
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();
      canvas.drawPath(
        wave,
        Paint()..color = color.withValues(alpha: i == 0 ? .09 : .13),
      );
      canvas.drawPath(
        wave,
        Paint()
          ..color = color.withValues(alpha: i == 0 ? .20 : .65)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WelcomePainter oldDelegate) => oldDelegate.color != color;
}

class SetupScreen extends ConsumerStatefulWidget {
  const SetupScreen({super.key});
  @override
  ConsumerState<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends ConsumerState<SetupScreen> {
  final name = TextEditingController();
  String? image;
  final wallets = <WalletDraft>[WalletDraft(id: 1)];
  int preferred = 0;
  bool busy = false;
  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> selectCurrency(String currency) async {
    final old = wallets.first;
    if (old.currency == currency) return;
    if (!old.initial.isZero) {
      final confirmed = await confirmationDialog(
        context,
        title: 'Alterar moeda?',
        message: 'O saldo inicial desta carteira será zerado para informar o valor na nova moeda.',
        confirmLabel: 'Alterar',
      );
      if (!confirmed || !mounted) return;
    }
    setState(
      () => wallets[0] = WalletDraft(
        id: old.id,
        name: old.name,
        currency: currency,
        icon: old.icon,
        color: old.color,
        image: old.image,
      ),
    );
  }

  Future<void> edit([int? index]) async {
    final draft = await editWallet(
      context,
      initial: index == null ? null : wallets[index],
    );
    if (draft == null || !mounted) return;
    setState(() {
      if (index == null) {
        wallets.add(draft);
      } else {
        wallets[index] = draft;
      }
    });
  }

  Future<void> save() async {
    setState(() => busy = true);
    try {
      final db = ref.read(databaseProvider);
      final repo = ref.read(walletRepositoryProvider);
      await db.transaction(() async {
        final ids = <int>[];
        for (final w in wallets) {
          ids.add(
            await repo.save(
              id: w.id,
              name: w.name,
              currency: w.currency,
              icon: w.icon,
              color: w.color,
              imageData: w.image,
              initial: w.initial,
            ),
          );
        }
        await repo.select(ids[preferred], makeDefault: true);
        final prefs = await ref.read(repositoryProvider).getPreferences();
        await ref
            .read(repositoryProvider)
            .savePreferences(
              prefs.copyWith(
                displayName: name.text.trim(),
                profileImage: image,
                clearProfileImage: image == null,
                walletId: ids[preferred],
                currency: wallets[preferred].currency,
                initialBalance: wallets[preferred].initial,
                onboardingComplete: true,
              ),
            );
      });
      if (mounted) context.go('/home');
    } catch (_) {
      if (mounted) {
        showMessage(context, 'Não foi possível concluir a configuração.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Configuração inicial'),
      leading: BackButton(onPressed: () => context.go('/welcome')),
    ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          Text(
            'Seu espaço financeiro',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 6),
          Text(
            'Configure seu perfil e suas carteiras locais.',
            style: TextStyle(color: context.mutedColor),
          ),
          const SizedBox(height: 20),
          FinancialCard(
            child: Column(
              children: [
                Center(
                  child: ArtworkPicker(
                    compact: true,
                    value: image,
                    label: 'Foto de perfil',
                    fallback: const Icon(Icons.person_outline_rounded),
                    onChanged: (v) => setState(() => image = v),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: name,
                  maxLength: 60,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Nome de exibição (opcional)',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Moeda da primeira carteira',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, c) {
              final columns = c.maxWidth < 340 ? 3 : 4;
              final width = (c.maxWidth - (columns - 1) * 8) / columns;
              return Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final asset in Currencies.all)
                    SizedBox(
                      width: width,
                      child: Tooltip(
                        message: asset.name,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => selectCurrency(asset.code),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              vertical: 12,
                              horizontal: 4,
                            ),
                            decoration: BoxDecoration(
                              color: context.cardColor,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: wallets.first.currency == asset.code
                                    ? context.greenColor
                                    : context.borderColor,
                                width: wallets.first.currency == asset.code
                                    ? 1.5
                                    : 1,
                              ),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  asset.symbol,
                                  style: TextStyle(
                                    fontSize: 21,
                                    color: context.greenColor,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  asset.code,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 20),
          Text('Suas carteiras', style: Theme.of(context).textTheme.titleLarge),
          Text(
            'Escolha uma carteira padrão. Cada uma mantém seus próprios registros.',
            style: TextStyle(color: context.mutedColor),
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < wallets.length; i++)
            FinancialCard(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: ListTile(
                leading: WalletIcon(
                  icon: wallets[i].icon,
                  color: wallets[i].color,
                  image: wallets[i].image,
                ),
                title: Text(wallets[i].name),
                subtitle: Text(
                  '${wallets[i].currency} · ${MoneyFormat.format(wallets[i].initial, wallets[i].currency)}',
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Definir como padrão',
                      onPressed: () => setState(() => preferred = i),
                      icon: Icon(
                        preferred == i
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                        color: preferred == i
                            ? context.greenColor
                            : context.mutedColor,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Editar',
                      onPressed: () => edit(i),
                      icon: const Icon(Icons.edit_outlined),
                    ),
                    if (i > 0)
                      IconButton(
                        tooltip: 'Remover',
                        onPressed: () => setState(() {
                          wallets.removeAt(i);
                          if (preferred == i) {
                            preferred = 0;
                          } else if (preferred > i) {
                            preferred--;
                          }
                        }),
                        icon: const Icon(Icons.close),
                      ),
                  ],
                ),
              ),
            ),
          TextButton.icon(
            onPressed: () => edit(),
            icon: const Icon(Icons.add),
            label: const Text('Adicionar carteira'),
          ),
          const SizedBox(height: 20),
          PrimaryButton(label: 'Abrir início', onPressed: save, busy: busy),
        ],
      ),
    ),
  );
}
