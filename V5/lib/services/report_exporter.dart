import 'dart:convert';
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../core/formatters/money.dart';
import '../domain/analytics.dart';
import '../domain/finance.dart';

class ReportDocumentData {
  final Period period;
  final String currency;
  final String filterLabel;
  final AnalyticsSnapshot current;
  final AnalyticsSnapshot? previous;
  final List<CategoryTotal> categories;
  const ReportDocumentData({
    required this.period,
    required this.currency,
    required this.filterLabel,
    required this.current,
    required this.previous,
    required this.categories,
  });
}

abstract final class ReportExporter {
  static String _date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  static List<int> csv(ReportDocumentData data) {
    String quote(Object value) => '"${value.toString().replaceAll('"', '""')}"';
    final last = calendarDay(data.period.end, -1);
    final rows = <List<Object>>[
      ['Finora', 'Relatório financeiro'],
      ['Início', _date(data.period.start)],
      ['Fim', _date(last)],
      ['Filtro', data.filterLabel],
      ['Moeda', data.currency],
      [
        'Receitas',
        MoneyFormat.input(data.current.income, currency: data.currency),
      ],
      [
        'Despesas',
        MoneyFormat.input(data.current.expense, currency: data.currency),
      ],
      [
        'Resultado',
        MoneyFormat.input(
          data.current.income - data.current.expense,
          currency: data.currency,
        ),
      ],
      if (data.previous != null) ...[
        [
          'Receitas anteriores',
          MoneyFormat.input(data.previous!.income, currency: data.currency),
        ],
        [
          'Despesas anteriores',
          MoneyFormat.input(data.previous!.expense, currency: data.currency),
        ],
        [
          'Resultado anterior',
          MoneyFormat.input(
            data.previous!.income - data.previous!.expense,
            currency: data.currency,
          ),
        ],
      ],
      ['Categoria', 'Tipo', 'Valor'],
      for (final row in data.categories)
        [
          row.category.name,
          row.category.kind.label,
          MoneyFormat.input(row.amount, currency: data.currency),
        ],
    ];
    return utf8.encode(
      '\ufeff${rows.map((row) => row.map(quote).join(';')).join('\r\n')}\r\n',
    );
  }

  static Future<Uint8List> pdf(
    ReportDocumentData data,
    ByteData fontBytes,
  ) async {
    final font = pw.Font.ttf(fontBytes);
    final document = pw.Document();
    final theme = pw.ThemeData.withFont(base: font, bold: font);
    String money(Object cents) => MoneyFormat.format(cents, data.currency);
    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        theme: theme,
        margin: const pw.EdgeInsets.all(36),
        build: (_) => [
          pw.Text(
            'Finora',
            style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold),
          ),
          pw.Text(
            'Relatório financeiro',
            style: const pw.TextStyle(fontSize: 16),
          ),
          pw.SizedBox(height: 8),
          pw.Text(
            '${_date(data.period.start)} a ${_date(calendarDay(data.period.end, -1))}',
          ),
          pw.Text('Filtro · ${data.filterLabel}'),
          pw.SizedBox(height: 16),
          pw.Text('Receitas · ${money(data.current.income)}'),
          pw.Text('Despesas · ${money(data.current.expense)}'),
          pw.Text(
            'Resultado · ${money(data.current.income - data.current.expense)}',
          ),
          if (data.previous != null) ...[
            pw.SizedBox(height: 8),
            pw.Text(
              'Período anterior',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            ),
            pw.Text('Receitas · ${money(data.previous!.income)}'),
            pw.Text('Despesas · ${money(data.previous!.expense)}'),
            pw.Text(
              'Resultado · ${money(data.previous!.income - data.previous!.expense)}',
            ),
          ],
          pw.SizedBox(height: 16),
          pw.Text(
            'Categorias',
            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          if (data.categories.isEmpty)
            pw.Text('Sem movimentações no período.')
          else
            pw.TableHelper.fromTextArray(
              data: [
                ['Categoria', 'Tipo', 'Valor'],
                for (final row in data.categories)
                  [
                    row.category.name,
                    row.category.kind.label,
                    money(row.amount),
                  ],
              ],
              headerDecoration: const pw.BoxDecoration(
                color: PdfColors.green100,
              ),
              cellStyle: const pw.TextStyle(fontSize: 10),
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            ),
        ],
      ),
    );
    return document.save();
  }
}
