import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart' hide LoadingIndicator;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/finora_widgets.dart';
import '../../services/backup_service.dart';
import '../../shared/providers.dart';

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

Future<void> exportBackup(BuildContext context, WidgetRef ref) async {
  try {
    final service = BackupService(ref.read(databaseProvider));
    final bytes = Uint8List.fromList(await service.exportBytes());
    if (!context.mounted) return;
    final result = await FilePicker.saveFile(
      fileName:
          'finora-backup-${DateTime.now().toIso8601String().substring(0, 10)}.json',
      bytes: bytes,
      mimeType: 'application/json',
    );
    if (context.mounted && result != null) {
      showMessage(context, 'Backup exportado.');
    }
  } catch (_) {
    if (context.mounted) {
      showMessage(context, 'Não foi possível exportar o backup.');
    }
  }
}

Future<void> importBackup(BuildContext context, WidgetRef ref) async {
  try {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (file == null || !context.mounted) return;
    final length = file.lengthSync() ?? await file.length();
    if (length != null && length > BackupService.maxFileBytes) {
      if (context.mounted) {
        showMessage(context, 'O arquivo excede o tamanho permitido.');
      }
      return;
    }
    final service = BackupService(ref.read(databaseProvider));
    final backup = service.validate(await file.readAsBytes());
    if (!context.mounted) return;
    final confirmed = await confirmationDialog(
      context,
      title: 'Restaurar backup?',
      message:
          'O backup contém ${backup.transactions.length} transações. Os dados atuais serão substituídos.',
      confirmLabel: 'Restaurar',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    await service.restore(backup);
    if (context.mounted) {
      context.go(backup.settings.onboardingComplete ? '/home' : '/welcome');
      showMessage(context, 'Backup restaurado.');
    }
  } on FormatException catch (error) {
    if (context.mounted) showMessage(context, error.message);
  } catch (_) {
    if (context.mounted) {
      showMessage(context, 'Não foi possível restaurar o backup.');
    }
  }
}
