import 'dart:convert';

import 'package:drift/drift.dart';

import '../core/formatters/money.dart';
import '../data/finance_repository.dart';
import '../database/app_database.dart';
import '../domain/customization.dart';
import '../domain/finance.dart';
import '../domain/money.dart';

const transactionCsvHeader = [
  'Data',
  'Hora',
  'Tipo de transação',
  'Nome',
  'Detalhe',
  'Valor',
];

class CsvMovement {
  final DateTime date;
  final EntryKind kind;
  final String name, type, detail;
  final Money amount;
  CsvMovement(
    this.date,
    this.kind,
    this.name,
    this.type,
    this.detail,
    Object amount,
  ) : amount = Money(amount);

  String get identity => jsonEncode([
    date.year,
    date.month,
    date.day,
    date.hour,
    date.minute,
    date.second,
    kind.name,
    name,
    type,
    detail,
    amount.atoms.isValidInt ? amount.legacy : amount.text,
  ]);
}

class CsvDocument {
  final String name;
  final List<CsvMovement> rows;
  final List<String> errors;
  const CsvDocument(this.name, this.rows, this.errors);
}

class CsvCandidate {
  final CsvMovement row;
  final String file, key;
  final bool duplicate;
  const CsvCandidate(this.row, this.file, this.key, this.duplicate);
}

class CsvPreview {
  final List<CsvDocument> files;
  final List<CsvCandidate> candidates;
  const CsvPreview(this.files, this.candidates);
  int get duplicates => candidates.where((c) => c.duplicate).length;
  int get invalid => files.fold(0, (n, f) => n + f.errors.length);
}

abstract final class TransactionCsv {
  static String _fold(String value) => value
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[áàâãä]'), 'a')
      .replaceAll(RegExp(r'[éêë]'), 'e')
      .replaceAll(RegExp(r'[íï]'), 'i')
      .replaceAll(RegExp(r'[óôõö]'), 'o')
      .replaceAll(RegExp(r'[úü]'), 'u')
      .replaceAll('ç', 'c');

  static List<List<String>> _rows(String text, String delimiter) {
    final rows = <List<String>>[];
    var row = <String>[],
        field = StringBuffer(),
        quoted = false,
        started = false;
    for (var i = 0; i < text.length; i++) {
      final ch = text[i];
      if (quoted) {
        if (ch == '"') {
          if (i + 1 < text.length && text[i + 1] == '"') {
            field.write('"');
            i++;
          } else {
            quoted = false;
          }
        } else {
          field.write(ch);
        }
      } else if (ch == '"' && !started) {
        quoted = true;
        started = true;
      } else if (ch == delimiter) {
        row.add(field.toString());
        field = StringBuffer();
        started = false;
      } else if (ch == '\n' || ch == '\r') {
        if (ch == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
        row.add(field.toString());
        if (row.any((v) => v.trim().isNotEmpty)) rows.add(row);
        row = [];
        field = StringBuffer();
        started = false;
      } else {
        field.write(ch);
        started = true;
      }
    }
    if (quoted) {
      throw const FormatException('Há um campo entre aspas sem fechamento.');
    }
    if (started || field.isNotEmpty || row.isNotEmpty) {
      row.add(field.toString());
      if (row.any((v) => v.trim().isNotEmpty)) rows.add(row);
    }
    return rows;
  }

  static DateTime? _date(String day, String time) {
    final iso = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(day);
    final br = RegExp(r'^(\d{2})/(\d{2})/(\d{4})$').firstMatch(day);
    if (iso == null && br == null) return null;
    final y = int.parse(iso?[1] ?? br![3]!);
    final m = int.parse(iso?[2] ?? br![2]!);
    final d = int.parse(iso?[3] ?? br![1]!);
    final clock = RegExp(r'^(\d{1,2}):(\d{2})(?::(\d{2}))?$').firstMatch(time);
    if (clock == null || y < 1900 || y > 2100) return null;
    final h = int.parse(clock[1]!),
        min = int.parse(clock[2]!),
        sec = int.parse(clock[3] ?? '0');
    if (h > 23 || min > 59 || sec > 59) return null;
    final result = DateTime(y, m, d, h, min, sec);
    return result.year == y && result.month == m && result.day == d
        ? result
        : null;
  }

  static (EntryKind, Money)? _amount(
    String value,
    String type,
    String currency,
  ) {
    var text = value.trim().replaceAll(RegExp(r'\s+'), '');
    for (final symbol in [
      ...MoneyFormat.symbols.values,
      ...MoneyFormat.currencies,
    ]..sort((a, b) => b.length.compareTo(a.length))) {
      text = text.replaceAll(symbol, '');
    }
    EntryKind? kind;
    if (text.startsWith('-')) {
      kind = EntryKind.expense;
      text = text.substring(1);
    } else if (text.startsWith('+')) {
      kind = EntryKind.income;
      text = text.substring(1);
    }
    kind ??= switch (_fold(type)) {
      'entrada' || 'receita' || 'income' => EntryKind.income,
      'saida' || 'despesa' || 'expense' => EntryKind.expense,
      _ => null,
    };
    final amount = MoneyFormat.parse(text, currency: currency);
    return kind != null && amount != null && amount > 0 ? (kind, amount) : null;
  }

  static List<int> columns(List<String> header) {
    final folded = header.map(_fold).toList();
    final indexes = [
      for (final title in transactionCsvHeader) folded.indexOf(_fold(title)),
    ];
    if (indexes.any((i) => i < 0)) {
      throw const FormatException(
        'Cabeçalho esperado ausente. Confira as seis colunas do modelo.',
      );
    }
    return indexes;
  }

  static CsvMovement? movement(
    List<String> row,
    List<int> columns,
    String currency,
  ) {
    if (columns.any((i) => i >= row.length)) return null;
    String cell(int i) => row[columns[i]].trim();
    final date = _date(cell(0), cell(1));
    final amount = _amount(cell(5), cell(2), currency);
    if (date == null ||
        amount == null ||
        cell(2).isEmpty ||
        cell(3).isEmpty ||
        cell(2).length > 80 ||
        cell(3).length > 300 ||
        cell(4).length > 3000) {
      return null;
    }
    return CsvMovement(date, amount.$1, cell(3), cell(2), cell(4), amount.$2);
  }

  static CsvDocument parse(
    String name,
    List<int> bytes, {
    bool hasHeader = true,
    String currency = 'BRL',
  }) {
    String text;
    try {
      text = utf8.decode(bytes);
    } on FormatException {
      text = latin1.decode(bytes);
    }
    if (text.startsWith('\ufeff')) text = text.substring(1);
    final first = text.split(RegExp(r'[\r\n]')).first;
    final delimiter =
        ';'.allMatches(first).length > ','.allMatches(first).length ? ';' : ',';
    final rows = _rows(text, delimiter);
    if (rows.isEmpty) return CsvDocument(name, const [], const []);
    List<int> columns = [0, 1, 2, 3, 4, 5];
    var start = 0;
    if (hasHeader) {
      columns = TransactionCsv.columns(rows.first);
      start = 1;
    }
    final result = <CsvMovement>[], errors = <String>[];
    for (var i = start; i < rows.length; i++) {
      final row = movement(rows[i], columns, currency);
      if (row == null) {
        errors.add('Linha ${i + 1}');
      } else {
        result.add(row);
      }
    }
    return CsvDocument(name, result, errors);
  }

  static String _quote(String text) => '"${text.replaceAll('"', '""')}"';
  static String _pad(int n) => n.toString().padLeft(2, '0');
  static List<int> export(
    Iterable<LedgerEntry> entries, {
    bool header = true,
    String currency = 'BRL',
  }) {
    final symbol = MoneyFormat.symbols[currency] ?? currency;
    final rows = <List<String>>[
      if (header) transactionCsvHeader,
      for (final entry in entries)
        [
          '${entry.date.year}-${_pad(entry.date.month)}-${_pad(entry.date.day)}',
          '${_pad(entry.date.hour)}:${_pad(entry.date.minute)}:${_pad(entry.date.second)}',
          entry.sourceType ?? entry.category.name,
          entry.title,
          entry.sourceDetail ?? entry.description ?? '',
          '${entry.kind == EntryKind.income ? '+' : '-'}$symbol ${MoneyFormat.input(entry.amount, currency: currency)}',
        ],
    ];
    return utf8.encode(
      '\ufeff${rows.map((r) => r.map(_quote).join(',')).join('\r\n')}\r\n',
    );
  }
}

class CsvImportService {
  final AppDatabase db;
  final int walletId;
  const CsvImportService(this.db, [this.walletId = 1]);

  Future<CsvPreview> preview(List<CsvDocument> files) async {
    final existing =
        (await db
                .customSelect(
                  'SELECT import_key FROM money_transactions WHERE wallet_id = ? AND import_key IS NOT NULL',
                  variables: [Variable<int>(walletId)],
                )
                .get())
            .map((r) => r.read<String>('import_key'))
            .toSet();
    final candidates = <CsvCandidate>[];
    for (final file in files) {
      final occurrences = <String, int>{};
      for (final row in file.rows) {
        final identity = row.identity;
        final occurrence = occurrences.update(
          identity,
          (n) => n + 1,
          ifAbsent: () => 1,
        );
        final key = jsonEncode([identity, occurrence]);
        candidates.add(CsvCandidate(row, file.name, key, !existing.add(key)));
      }
    }
    return CsvPreview(files, candidates);
  }

  Future<int> import(
    CsvPreview preview, {
    bool includeDuplicates = false,
    List<String> tags = const [],
  }) => db.transaction(() async {
    final current = await this.preview(preview.files);
    final cats = await (db.select(
      db.categories,
    )..where((c) => c.walletId.equals(walletId))).get();
    final categoryIds = <(String, String), int>{
      for (final c in cats) (c.name.trim().toLowerCase(), c.type): c.id,
    };
    final now = DateTime.now();
    final companions = <MoneyTransactionsCompanion>[];
    for (final candidate in current.candidates) {
      if (candidate.duplicate && !includeDuplicates) continue;
      final row = candidate.row;
      final catKey = (row.type.toLowerCase(), row.kind.name);
      var id = categoryIds[catKey];
      if (id == null) {
        id = await db
            .into(db.categories)
            .insert(
              CategoriesCompanion.insert(
                walletId: Value(walletId),
                name: row.type,
                type: row.kind.name,
                icon: 'more',
                color: 5,
                isDefault: const Value(false),
                createdAt: now,
              ),
            );
        categoryIds[catKey] = id;
      }
      companions.add(
        MoneyTransactionsCompanion.insert(
          title: row.name,
          walletId: Value(walletId),
          amountAtoms: Value(row.amount.text),
          amountInCents: row.amount.legacy,
          type: row.kind.name,
          categoryId: id,
          date: row.date,
          createdAt: row.date,
          updatedAt: now,
          description: Value(row.detail.isEmpty ? null : row.detail),
          tags: Value(TagCodec.encode(tags)),
          sourceType: Value(row.type),
          sourceDetail: Value(row.detail),
          sourceFile: Value(candidate.file),
          importKey: Value(candidate.key),
        ),
      );
    }
    if (companions.isNotEmpty) {
      await db.batch(
        (batch) => batch.insertAll(db.moneyTransactions, companions),
      );
    }
    return companions.length;
  });

  Future<List<LedgerEntry>> exportEntries(HistoryQuery query) =>
      FinanceRepository(db, walletId)
          .watchEntries(
            HistoryQuery(
              kind: query.kind,
              search: query.search,
              period: query.period,
              categoryId: query.categoryId,
              minAmount: query.minAmount,
              maxAmount: query.maxAmount,
              exactName: query.exactName,
              tag: query.tag,
              sourceFile: query.sourceFile,
              amountOrder: query.amountOrder,
              limit: 2147483647,
            ),
          )
          .first;
}
