import 'package:material_ui/material_ui.dart' hide LoadingIndicator;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/finora_theme.dart';
import '../../core/widgets/finora_widgets.dart';
import '../../domain/finance.dart';
import '../../shared/providers.dart';
import '../settings/backup_actions.dart';
import '../settings/profile_form.dart';

class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(preferencesProvider);
    if (prefs.isLoading) return const Scaffold(body: LoadingIndicator());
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
                                  const FinoraLogo(size: 68),
                                  const SizedBox(height: 12),
                                  const Text(
                                    'Finora',
                                    style: TextStyle(
                                      fontSize: 36,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: -1.5,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    'Controle suas finanças.\nDo seu jeito.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 16,
                                      color: context.mutedColor,
                                      height: 1.4,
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
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawCircle(
      Offset(size.width, size.height * .12),
      size.width * .43,
      paint,
    );
    canvas.drawCircle(Offset(0, size.height * .95), size.width * .48, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WelcomePainter oldDelegate) => oldDelegate.color != color;
}

class SetupScreen extends ConsumerWidget {
  const SetupScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(
      title: const Text('Seu perfil local'),
      leading: BackButton(onPressed: () => context.go('/welcome')),
    ),
    body: SafeArea(
      child: ProfileForm(
        initial: const Preferences(),
        buttonLabel: 'Abrir início',
        onSave: (prefs) async {
          await ref.read(repositoryProvider).savePreferences(prefs);
          if (context.mounted) context.go('/home');
        },
      ),
    ),
  );
}
