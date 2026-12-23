import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart' hide LoadingIndicator;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/formatters/money.dart';
import '../../core/theme/finora_theme.dart';
import '../../core/widgets/finora_widgets.dart';
import '../../data/finance_repository.dart';
import '../../domain/customization.dart';
import '../../services/transaction_csv.dart';
import '../../services/csv_stream_import.dart';
import '../../shared/providers.dart';

class CsvHomeScreen extends StatelessWidget {
  const CsvHomeScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Movimentações em CSV')),
    body: ListView(
      padding: const EdgeInsets.all(18),
      children: [
        const Text(
          'Importe arquivos de movimentações ou exporte seus registros no modelo de seis colunas.',
        ),
        const SizedBox(height: 14),
        FinancialCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              SettingsTile(
                icon: Icons.file_download_outlined,
                title: 'Importar arquivos CSV',
                subtitle:
                    'Selecione um ou mais arquivos e confira os registros',
                onTap: () => context.push('/csv/import'),
              ),
              SettingsTile(
                icon: Icons.file_upload_outlined,
                title: 'Exportar CSV',
                subtitle: 'Escolha se deseja incluir o cabeçalho',
                onTap: () => context.push('/csv/export'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          transactionCsvHeader.join(', '),
          style: TextStyle(color: context.mutedColor, fontSize: 12),
        ),
      ],
    ),
  );
}

class CsvImportScreen extends ConsumerStatefulWidget {
  const CsvImportScreen({super.key});
  @override
  ConsumerState<CsvImportScreen> createState() => _CsvImportScreenState();
}

class _CsvImportScreenState extends ConsumerState<CsvImportScreen> {
  final tags = TextEditingController();
  int? session;
  int nextIndex = 0, bytes = 0, size = 0, invalid = 0;
  bool hasHeader = true, duplicates = false, busy = false, importing = false;
  String? error;
  CsvStageSummary? preview;
  List<(int, String, int)> files = [];
  List<({int id, String status})> pending = [];
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => loadPending());
  }

  @override
  void dispose() {
    tags.dispose();
    super.dispose();
  }

  CsvStreamImporter get importer =>
      CsvStreamImporter(ref.read(databaseProvider));
  Future<void> loadPending() async {
    final rows = await importer.pending(ref.read(activeWalletIdProvider));
    if (mounted) {
      setState(
        () => pending = [
          for (final row in rows) (id: row.id, status: row.status),
        ],
      );
    }
  }

  Future<void> refresh() async {
    if (session == null) return;
    final summary = await importer.summary(session!);
    final list = await importer.files(session!);
    if (mounted) {
      setState(() {
        preview = summary;
        files = list;
        nextIndex = list.isEmpty ? 0 : list.last.$1 + 1;
      });
    }
  }

  Future<void> choose() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final selected = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv'],
      );
      if (selected.isEmpty) return;
      session ??= await importer.start(ref.read(activeWalletIdProvider));
      for (final file in selected) {
        final index = nextIndex++;
        if (mounted) {
          setState(() {
            bytes = 0;
            size = file.lengthSync() ?? 0;
          });
        }
        final result = await importer.stageFile(
          sessionId: session!,
          fileIndex: index,
          name: file.name,
          source: file.readAsByteStream,
          hasHeader: hasHeader,
          currency: ref.read(preferencesProvider).value?.currency ?? 'BRL',
          onProgress: (n) {
            if (mounted) setState(() => bytes = n);
          },
        );
        invalid += result.invalid;
        await refresh();
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is FormatException
              ? e.message.toString()
              : 'Não foi possível ler o arquivo.',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
          importing = false;
        });
      }
    }
  }

  Future<void> resume(int id) async {
    setState(() {
      session = id;
      busy = true;
      error = null;
    });
    try {
      await refresh();
    } catch (_) {
      if (mounted) setState(() => error = 'Prévia indisponível.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> discard(int id) async {
    await importer.discard(id);
    if (mounted) {
      setState(() {
        if (session == id) {
          session = null;
          preview = null;
          files = [];
          nextIndex = 0;
          invalid = 0;
        }
      });
      await loadPending();
    }
  }

  Future<void> import() async {
    if (session == null || preview == null) return;
    final count = preview!.valid - (duplicates ? 0 : preview!.duplicates);
    if (count <= 0) return;
    final ok = await confirmationDialog(
      context,
      title: 'Importar movimentações?',
      message: 'Até $count registros serão adicionados à carteira selecionada.',
      confirmLabel: 'Importar',
    );
    if (!ok || !mounted) return;
    setState(() {
      busy = true;
      importing = true;
      bytes = 0;
      error = null;
    });
    try {
      final total = await importer.importSession(
        session!,
        includeDuplicates: duplicates,
        tags: TagCodec.parse(tags.text),
        onProgress: (n) {
          if (mounted) setState(() => bytes = n);
        },
      );
      if (mounted) {
        showMessage(context, '$total movimentações importadas.');
        context.pop();
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'A importação foi interrompida. É possível retomar os registros pendentes.',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
          importing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currency = ref.watch(preferencesProvider).value?.currency ?? 'BRL';
    final p = preview;
    final date = DateFormat('dd/MM/yyyy', 'pt_BR');
    return Scaffold(
      appBar: AppBar(title: const Text('Importar CSV')),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          const Text(
            'Adicione arquivos à mesma análise. A leitura e a gravação acontecem em blocos.',
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Arquivos têm cabeçalho'),
            subtitle: Text(
              transactionCsvHeader.join(', '),
              style: const TextStyle(fontSize: 11),
            ),
            value: hasHeader,
            onChanged: busy || session != null
                ? null
                : (v) => setState(() => hasHeader = v),
          ),
          OutlinedButton.icon(
            onPressed: busy ? null : choose,
            icon: const Icon(Icons.add),
            label: const Text('Adicionar arquivos'),
          ),
          if (busy) ...[
            LinearProgressIndicator(
              value: importing
                  ? (p != null && p.valid > 0 ? bytes / p.valid : null)
                  : (size > 0 && bytes <= size ? bytes / size : null),
            ),
            Text(
              importing
                  ? '$bytes registros importados'
                  : (size > 0 ? '$bytes / $size bytes' : 'Processando…'),
            ),
          ],
          if (session == null)
            for (final item in pending)
              ListTile(
                leading: const Icon(Icons.history),
                title: Text('Importação ${item.id}'),
                subtitle: Text(
                  item.status == 'reading'
                      ? 'Leitura interrompida'
                      : 'Prévia ou importação pendente',
                ),
                onTap: item.status == 'reading' || busy
                    ? null
                    : () => resume(item.id),
                trailing: IconButton(
                  tooltip: 'Descartar',
                  onPressed: busy ? null : () => discard(item.id),
                  icon: const Icon(Icons.delete_outline),
                ),
              ),
          if (session != null) ...[
            const SizedBox(height: 12),
            for (final f in files)
              FinancialCard(
                padding: EdgeInsets.zero,
                child: ListTile(
                  leading: const Icon(Icons.description_outlined),
                  title: Text(f.$2),
                  subtitle: Text('${f.$3} registros'),
                  trailing: IconButton(
                    tooltip: 'Remover arquivo',
                    onPressed: busy
                        ? null
                        : () async {
                            await importer.removeFile(session!, f.$1);
                            await refresh();
                          },
                    icon: const Icon(Icons.close),
                  ),
                ),
              ),
            if (p != null)
              FinancialCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Prévia conjunta',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 17,
                      ),
                    ),
                    Text(
                      '${p.valid} válidos · ${p.duplicates} possíveis duplicados · $invalid inválidos',
                    ),
                    Text(
                      'Entradas · ${MoneyFormat.format(p.income, currency)}',
                    ),
                    Text('Saídas · ${MoneyFormat.format(p.expense, currency)}'),
                    if (p.first != null && p.last != null)
                      Text(
                        'Período · ${date.format(p.first!)} a ${date.format(p.last!)}',
                      ),
                  ],
                ),
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Incluir possíveis duplicados'),
              value: duplicates,
              onChanged: busy ? null : (v) => setState(() => duplicates = v),
            ),
            TextField(
              controller: tags,
              decoration: const InputDecoration(
                labelText: 'Tags (opcional)',
                helperText: 'Separe por vírgulas',
              ),
            ),
            const SizedBox(height: 12),
            PrimaryButton(
              label: 'Importar movimentações',
              busy: busy,
              onPressed: p != null && p.valid > (duplicates ? 0 : p.duplicates)
                  ? import
                  : null,
            ),
            TextButton(
              onPressed: busy ? null : () => discard(session!),
              child: const Text('Descartar prévia'),
            ),
          ],
          if (error != null)
            Text(error!, style: TextStyle(color: context.redColor)),
        ],
      ),
    );
  }
}

class CsvExportScreen extends ConsumerStatefulWidget {
  final HistoryQuery query;
  const CsvExportScreen({super.key, this.query = const HistoryQuery()});
  @override
  ConsumerState<CsvExportScreen> createState() => _CsvExportScreenState();
}

class _CsvExportScreenState extends ConsumerState<CsvExportScreen> {
  bool header = true, busy = false;
  Future<void> export() async {
    final prefs = await ref.read(repositoryProvider).getPreferences();
    if (!mounted) return;
    if (prefs.hideAmounts &&
        !await confirmationDialog(
          context,
          title: 'Exportar valores?',
          message: 'O CSV conterá os valores em texto legível.',
          confirmLabel: 'Exportar',
        )) {
      return;
    }
    if (!mounted) return;
    setState(() => busy = true);
    try {
      final entries = await CsvImportService(
        ref.read(databaseProvider),
        ref.read(activeWalletIdProvider),
      ).exportEntries(widget.query);
      if (entries.isEmpty) {
        if (mounted) showMessage(context, 'Nenhum registro para exportar.');
        return;
      }
      final bytes = Uint8List.fromList(
        TransactionCsv.export(
          entries,
          header: header,
          currency: prefs.currency,
        ),
      );
      final result = await FilePicker.saveFile(
        fileName: 'finora-movimentacoes.csv',
        bytes: bytes,
        mimeType: 'text/csv',
      );
      if (mounted && result != null) showMessage(context, 'CSV exportado.');
    } catch (_) {
      if (mounted) showMessage(context, 'Não foi possível exportar o CSV.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Exportar CSV')),
    body: ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Text(
          'Exportar os registros que correspondem aos filtros atuais.',
          style: TextStyle(color: context.mutedColor),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Incluir cabeçalho'),
          subtitle: Text(
            transactionCsvHeader.join(', '),
            style: const TextStyle(fontSize: 11),
          ),
          value: header,
          onChanged: (v) => setState(() => header = v),
        ),
        PrimaryButton(label: 'Salvar CSV', onPressed: export, busy: busy),
      ],
    ),
  );
}
