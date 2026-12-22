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
  final files = <(String, Uint8List)>[];
  final tags = TextEditingController();
  CsvPreview? preview;
  bool hasHeader = true, duplicates = false, busy = false;
  String? error;
  @override
  void dispose() {
    tags.dispose();
    super.dispose();
  }

  Future<void> refresh() async {
    final docs = <CsvDocument>[];
    for (final file in files) {
      try {
        docs.add(TransactionCsv.parse(file.$1, file.$2, hasHeader: hasHeader));
      } on FormatException catch (e) {
        docs.add(CsvDocument(file.$1, const [], [e.message]));
      }
    }
    final result = await CsvImportService(ref.read(databaseProvider))
        .preview(docs);
    if (mounted) setState(() => preview = result);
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
      final added = <(String, Uint8List)>[];
      for (final file in selected) {
        final size = file.lengthSync() ?? await file.length();
        if (size != null && size > TransactionCsv.maxBytes) {
          throw const FormatException('Cada arquivo deve ter até 32 MB.');
        }
        final bytes = await file.readAsBytes();
        if (bytes.length > TransactionCsv.maxBytes) {
          throw const FormatException('Cada arquivo deve ter até 32 MB.');
        }
        added.add((file.name, bytes));
      }
      files.addAll(added);
      await refresh();
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is FormatException
              ? e.message
              : 'Não foi possível abrir os arquivos.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> update() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await refresh();
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Não foi possível preparar a prévia.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> import() async {
    final p = preview;
    if (p == null) return;
    final count = p.candidates.where((c) => duplicates || !c.duplicate).length;
    if (count == 0) return;
    final ok = await confirmationDialog(
      context,
      title: 'Importar movimentações?',
      message:
          '$count registros serão adicionados ao histórico local. Linhas inválidas serão ignoradas.',
      confirmLabel: 'Importar',
    );
    if (!ok || !mounted) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final total = await CsvImportService(ref.read(databaseProvider)).import(
        p,
        includeDuplicates: duplicates,
        tags: TagCodec.parse(tags.text),
      );
      if (mounted) {
        showMessage(context, '$total movimentações importadas.');
        context.pop();
      }
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Não foi possível concluir a importação.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = preview;
    final selected = p?.candidates.where((c) => duplicates || !c.duplicate);
    final currency = ref.watch(preferencesProvider).value?.currency ?? 'BRL';
    return Scaffold(
      appBar: AppBar(title: const Text('Importar CSV')),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          const Text(
            'Selecione vários arquivos juntos ou adicione novos arquivos à mesma importação.',
          ),
          const SizedBox(height: 12),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Arquivos têm cabeçalho'),
            subtitle: Text(
              transactionCsvHeader.join(', '),
              style: const TextStyle(fontSize: 11),
            ),
            value: hasHeader,
            onChanged: busy
                ? null
                : (v) {
                    setState(() => hasHeader = v);
                    update();
                  },
          ),
          OutlinedButton.icon(
            onPressed: busy ? null : choose,
            icon: const Icon(Icons.add),
            label: const Text('Adicionar arquivos'),
          ),
          if (busy) const LinearProgressIndicator(),
          if (p != null) ...[
            const SizedBox(height: 12),
            for (var i = 0; i < p.files.length; i++)
              FinancialCard(
                padding: EdgeInsets.zero,
                child: ListTile(
                  leading: const Icon(Icons.description_outlined),
                  title: Text(p.files[i].name),
                  subtitle: Text(
                    '${p.files[i].rows.length} válidos · ${p.files[i].errors.length} inválidos',
                  ),
                  trailing: IconButton(
                    tooltip: 'Remover arquivo',
                    icon: const Icon(Icons.close),
                    onPressed: busy
                        ? null
                        : () {
                            setState(() => files.removeAt(i));
                            update();
                          },
                  ),
                ),
              ),
            if (p.candidates.isNotEmpty) ...[
              const SizedBox(height: 12),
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
                      '${p.candidates.length} registros válidos · ${p.duplicates} possíveis duplicados',
                    ),
                    Text(
                      'Entradas selecionadas · ${MoneyFormat.format(selected!.where((c) => c.row.kind.name == 'income').fold<int>(0, (n, c) => n + c.row.amount), currency)}',
                    ),
                    Text(
                      'Saídas selecionadas · ${MoneyFormat.format(selected.where((c) => c.row.kind.name == 'expense').fold<int>(0, (n, c) => n + c.row.amount), currency)}',
                    ),
                    Text(
                      'Período · ${_range(p)}',
                      style: TextStyle(color: context.mutedColor, fontSize: 12),
                    ),
                  ],
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Incluir possíveis duplicados'),
                subtitle: const Text(
                  'Desativado por padrão para evitar repetir arquivos.',
                ),
                value: duplicates,
                onChanged: busy ? null : (v) => setState(() => duplicates = v),
              ),
              TextField(
                controller: tags,
                decoration: const InputDecoration(
                  labelText: 'Tags para todos os registros (opcional)',
                  helperText: 'Separe por vírgulas',
                ),
              ),
              const SizedBox(height: 8),
              if (currency != 'BRL')
                Text(
                  'Os valores serão exibidos em $currency, sem conversão de moeda.',
                ),
            ],
            if (p.invalid > 0)
              Text(
                '${p.invalid} linhas ou arquivos inválidos serão ignorados.',
                style: TextStyle(color: context.redColor),
              ),
          ],
          if (error != null)
            Text(error!, style: TextStyle(color: context.redColor)),
          const SizedBox(height: 14),
          PrimaryButton(
            label: 'Importar movimentações',
            busy: busy,
            onPressed:
                p != null && p.candidates.any((c) => duplicates || !c.duplicate)
                ? import
                : null,
          ),
        ],
      ),
    );
  }

  String _range(CsvPreview p) {
    final dates = p.candidates.map((c) => c.row.date).toList()..sort();
    final f = DateFormat('dd/MM/yyyy', 'pt_BR');
    return '${f.format(dates.first)} a ${f.format(dates.last)}';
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
      final entries = await CsvImportService(ref.read(databaseProvider))
          .exportEntries(widget.query);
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
