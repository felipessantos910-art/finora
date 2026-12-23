import 'dart:convert';

import 'package:drift/drift.dart';

import '../database/app_database.dart';
import '../domain/customization.dart';
import '../domain/money.dart';
import 'transaction_csv.dart';

typedef CsvSource = Stream<List<int>> Function();

class CsvStageResult {
  final int valid, invalid;
  const CsvStageResult(this.valid, this.invalid);
}

class CsvStageSummary {
  final int valid, duplicates;
  final Money income, expense;
  final DateTime? first, last;
  const CsvStageSummary(
    this.valid,
    this.duplicates,
    this.income,
    this.expense,
    this.first,
    this.last,
  );
}

class CsvStreamImporter {
  final AppDatabase db;
  const CsvStreamImporter(this.db);

  Future<int> start(int walletId) => db
      .into(db.csvSessions)
      .insert(
        CsvSessionsCompanion.insert(
          walletId: walletId,
          status: 'draft',
          createdAt: DateTime.now(),
        ),
      );

  Future<void> discard(int sessionId) => db.transaction(() async {
    await (db.delete(
      db.csvStage,
    )..where((s) => s.sessionId.equals(sessionId))).go();
    await (db.delete(
      db.csvSessions,
    )..where((s) => s.id.equals(sessionId))).go();
  });

  Future<void> removeFile(int sessionId, int fileIndex) async {
    await (db.delete(db.csvStage)..where(
          (s) => s.sessionId.equals(sessionId) & s.fileIndex.equals(fileIndex),
        ))
        .go();
    await finalize(sessionId);
  }

  // Only one logical CSV record and a bounded write batch are held in memory.
  static Stream<String> _records(Stream<String> source) async* {
    var buffer = StringBuffer();
    var quoted = false, skipLf = false;
    await for (final chunk in source) {
      for (var i = 0; i < chunk.length; i++) {
        final ch = chunk[i];
        if (skipLf) {
          skipLf = false;
          if (ch == '\n') continue;
        }
        if (ch == '"') quoted = !quoted;
        if (!quoted && (ch == '\r' || ch == '\n')) {
          if (buffer.isNotEmpty) yield buffer.toString();
          buffer = StringBuffer();
          skipLf = ch == '\r';
        } else {
          buffer.write(ch);
        }
      }
    }
    if (quoted) {
      throw const FormatException('Há um campo entre aspas sem fechamento.');
    }
    if (buffer.isNotEmpty) yield buffer.toString();
  }

  static String _delimiter(String record) {
    var quoted = false, commas = 0, semicolons = 0;
    for (final ch in record.split('')) {
      if (ch == '"') quoted = !quoted;
      if (!quoted && ch == ',') commas++;
      if (!quoted && ch == ';') semicolons++;
    }
    return semicolons > commas ? ';' : ',';
  }

  static List<String> _fields(String record, String delimiter) {
    final fields = <String>[];
    var field = StringBuffer(), quoted = false;
    for (var i = 0; i < record.length; i++) {
      final ch = record[i];
      if (ch == '"') {
        if (quoted && i + 1 < record.length && record[i + 1] == '"') {
          field.write('"');
          i++;
        } else {
          quoted = !quoted;
        }
      } else if (!quoted && ch == delimiter) {
        fields.add(field.toString());
        field = StringBuffer();
      } else {
        field.write(ch);
      }
    }
    fields.add(field.toString());
    return fields;
  }

  Future<CsvStageResult> stageFile({
    required int sessionId,
    required int fileIndex,
    required String name,
    required CsvSource source,
    required String currency,
    required bool hasHeader,
    void Function(int bytes)? onProgress,
  }) async {
    await (db.update(db.csvSessions)..where((s) => s.id.equals(sessionId)))
        .write(const CsvSessionsCompanion(status: Value('reading')));
    Future<void> clear() async {
      await (db.delete(db.csvStage)..where(
            (s) =>
                s.sessionId.equals(sessionId) & s.fileIndex.equals(fileIndex),
          ))
          .go();
    }

    Future<CsvStageResult> read(Encoding encoding) async {
      var bytes = 0, valid = 0, invalid = 0;
      Stream<List<int>> counted() async* {
        await for (final chunk in source()) {
          bytes += chunk.length;
          onProgress?.call(bytes);
          yield chunk;
        }
      }

      String? delimiter;
      List<int> columns = [0, 1, 2, 3, 4, 5];
      var first = true;
      final batch = <CsvStageCompanion>[];
      Future<void> flush() async {
        if (batch.isEmpty) return;
        await db.batch((b) => b.insertAll(db.csvStage, batch));
        batch.clear();
      }

      await for (final raw in _records(encoding.decoder.bind(counted()))) {
        final record = raw.startsWith('\ufeff') ? raw.substring(1) : raw;
        if (record.trim().isEmpty) continue;
        delimiter ??= _delimiter(record);
        final fields = _fields(record, delimiter);
        if (first && hasHeader) {
          columns = TransactionCsv.columns(fields);
          first = false;
          continue;
        }
        first = false;
        final movement = TransactionCsv.movement(fields, columns, currency);
        if (movement == null) {
          invalid++;
          continue;
        }
        valid++;
        batch.add(
          CsvStageCompanion.insert(
            sessionId: sessionId,
            fileIndex: fileIndex,
            fileName: name,
            date: movement.date,
            type: movement.kind.name,
            name: movement.name,
            sourceType: movement.type,
            detail: movement.detail,
            amountAtoms: movement.amount.text,
            identity: movement.identity,
          ),
        );
        if (batch.length >= 300) await flush();
      }
      await flush();
      return CsvStageResult(valid, invalid);
    }

    try {
      await clear();
      CsvStageResult result;
      try {
        result = await read(utf8);
      } on FormatException {
        await clear();
        result = await read(latin1);
      }
      await finalize(sessionId);
      return result;
    } catch (_) {
      await clear();
      rethrow;
    } finally {
      await (db.update(db.csvSessions)..where((s) => s.id.equals(sessionId)))
          .write(const CsvSessionsCompanion(status: Value('draft')));
    }
  }

  Future<void> finalize(int sessionId) => db.transaction(() async {
    final session = await (db.select(
      db.csvSessions,
    )..where((s) => s.id.equals(sessionId))).getSingle();
    await db.customStatement(
      '''
      WITH ranked AS MATERIALIZED (
        SELECT id, identity, row_number() OVER (PARTITION BY file_index, identity ORDER BY id) AS n
        FROM csv_stage WHERE session_id = ?
      )
      UPDATE csv_stage SET import_key = (
        SELECT json_array(r.identity, r.n) FROM ranked r WHERE r.id = csv_stage.id
      ) WHERE session_id = ?
    ''',
      [sessionId, sessionId],
    );
    await db.customStatement('''CREATE INDEX IF NOT EXISTS csv_stage_key_idx
      ON csv_stage(session_id, import_key, file_index)''');
    await db.customStatement(
      '''
      UPDATE csv_stage AS s SET duplicate =
        EXISTS(SELECT 1 FROM money_transactions t WHERE t.wallet_id = ? AND t.import_key = s.import_key)
        OR EXISTS(SELECT 1 FROM csv_stage earlier WHERE earlier.session_id = s.session_id
          AND earlier.import_key = s.import_key AND earlier.file_index < s.file_index)
      WHERE s.session_id = ?
    ''',
      [session.walletId, sessionId],
    );
  });

  Future<CsvStageSummary> summary(int sessionId) async {
    final row = await db
        .customSelect(
          '''
      SELECT COUNT(*) AS n, COALESCE(SUM(duplicate), 0) AS duplicates,
        COALESCE(money_sum(CASE WHEN type = 'income' THEN amount_atoms ELSE '0' END), '0') AS income,
        COALESCE(money_sum(CASE WHEN type = 'expense' THEN amount_atoms ELSE '0' END), '0') AS expense,
        MIN(date) AS first_date, MAX(date) AS last_date
      FROM csv_stage WHERE session_id = ?
    ''',
          variables: [Variable<int>(sessionId)],
        )
        .getSingle();
    DateTime? date(String key) => row.data[key] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(row.read<int>(key) * 1000);
    return CsvStageSummary(
      row.read<int>('n'),
      row.read<int>('duplicates'),
      Money(row.read<String>('income')),
      Money(row.read<String>('expense')),
      date('first_date'),
      date('last_date'),
    );
  }

  Future<List<(int, String, int)>> files(int sessionId) async {
    final rows = await db
        .customSelect(
          '''SELECT file_index, file_name, COUNT(*) AS n FROM csv_stage
      WHERE session_id = ? GROUP BY file_index, file_name ORDER BY file_index''',
          variables: [Variable<int>(sessionId)],
        )
        .get();
    return [
      for (final r in rows)
        (
          r.read<int>('file_index'),
          r.read<String>('file_name'),
          r.read<int>('n'),
        ),
    ];
  }

  Future<List<CsvSessionRow>> pending(int walletId) =>
      (db.select(db.csvSessions)
            ..where((s) => s.walletId.equals(walletId))
            ..orderBy([(s) => OrderingTerm.desc(s.id)]))
          .get();

  // Each committed batch checkpoints its rows. An interrupted import can resume.
  Future<int> importSession(
    int sessionId, {
    bool includeDuplicates = false,
    List<String> tags = const [],
    void Function(int count)? onProgress,
  }) async {
    final session = await (db.select(
      db.csvSessions,
    )..where((s) => s.id.equals(sessionId))).getSingle();
    if (session.status == 'reading') {
      throw StateError(
        'A leitura foi interrompida. Selecione o arquivo novamente.',
      );
    }
    await (db.update(db.csvSessions)..where((s) => s.id.equals(sessionId)))
        .write(const CsvSessionsCompanion(status: Value('importing')));
    var count = 0;
    while (true) {
      final result = await db.transaction(() async {
        final rows =
            await (db.select(db.csvStage)
                  ..where(
                    (s) =>
                        s.sessionId.equals(sessionId) &
                        s.processed.equals(false),
                  )
                  ..orderBy([(s) => OrderingTerm.asc(s.id)])
                  ..limit(300))
                .get();
        if (rows.isEmpty) return -1;
        final cats = await (db.select(
          db.categories,
        )..where((c) => c.walletId.equals(session.walletId))).get();
        final ids = <(String, String), int>{
          for (final c in cats) (c.name.trim().toLowerCase(), c.type): c.id,
        };
        final now = DateTime.now();
        final entries = <MoneyTransactionsCompanion>[];
        for (final row in rows) {
          if (row.duplicate && !includeDuplicates) continue;
          final key = (row.sourceType.toLowerCase(), row.type);
          var category = ids[key];
          if (category == null) {
            category = await db
                .into(db.categories)
                .insert(
                  CategoriesCompanion.insert(
                    walletId: Value(session.walletId),
                    name: row.sourceType,
                    type: row.type,
                    icon: 'more',
                    color: 5,
                    isDefault: const Value(false),
                    createdAt: now,
                  ),
                );
            ids[key] = category;
          }
          final amount = Money(row.amountAtoms);
          entries.add(
            MoneyTransactionsCompanion.insert(
              walletId: Value(session.walletId),
              title: row.name,
              amountInCents: amount.legacy,
              amountAtoms: Value(amount.text),
              type: row.type,
              categoryId: category,
              date: row.date,
              createdAt: row.date,
              updatedAt: now,
              description: Value(row.detail.isEmpty ? null : row.detail),
              tags: Value(TagCodec.encode(tags)),
              sourceType: Value(row.sourceType),
              sourceDetail: Value(row.detail),
              sourceFile: Value(row.fileName),
              importKey: Value(row.importKey),
            ),
          );
        }
        if (entries.isNotEmpty) {
          await db.batch((b) => b.insertAll(db.moneyTransactions, entries));
        }
        await (db.update(db.csvStage)..where(
              (s) =>
                  s.sessionId.equals(sessionId) &
                  s.id.isSmallerOrEqualValue(rows.last.id) &
                  s.processed.equals(false),
            ))
            .write(const CsvStageCompanion(processed: Value(true)));
        return entries.length;
      });
      if (result < 0) break;
      count += result;
      onProgress?.call(count);
    }
    await discard(sessionId);
    return count;
  }
}
