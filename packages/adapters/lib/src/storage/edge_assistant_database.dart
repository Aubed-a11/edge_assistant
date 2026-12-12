/// Drift SQLite WAL database shared by the main isolate and WorkManager.
library;

import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart' as sql;

/// Local SQLite database configured with Write-Ahead Logging (WAL).
///
/// Hosts cache entries, inference measurements, the transactional outbox,
/// benchmark run metadata, and cross-isolate sync state (`benchmark_running`).
class EdgeAssistantDatabase extends GeneratedDatabase {
  /// Opens a [EdgeAssistantDatabase] backed by the given Drift [executor].
  new(super.executor);

  /// Creates an isolated in-memory database for unit & contract tests.
  factory forTesting() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    return EdgeAssistantDatabase(
      NativeDatabase.memory(setup: configureSqlite),
    );
  }

  /// Opens a file-backed WAL database on `file`.
  ///
  /// When [inBackground] is `true`, SQLite FFI executes on a dedicated Drift
  /// background isolate so the main isolate never blocks (section 3.6.1).
  factory openFile(
    File file, {
    bool inBackground = false,
  }) {
    file.parent.createSync(recursive: true);
    if (inBackground) {
      return EdgeAssistantDatabase(
        NativeDatabase.createInBackground(file, setup: configureSqlite),
      );
    }
    return EdgeAssistantDatabase(
      NativeDatabase(file, setup: configureSqlite),
    );
  }

  /// Resolves `<applicationSupportDirectory>/<fileName>` and opens the WAL DB.
  static Future<EdgeAssistantDatabase> openDefault({
    String fileName = 'edge_assistant.sqlite',
    bool inBackground = true,
  }) async {
    final supportDir = await getApplicationSupportDirectory();
    final dbFile = File(p.join(supportDir.path, fileName));
    return EdgeAssistantDatabase.openFile(
      dbFile,
      inBackground: inBackground,
    );
  }

  /// Applies WAL mode and concurrency pragmas immediately on SQLite open.
  static void configureSqlite(sql.Database db) {
    db
      ..execute('PRAGMA journal_mode = WAL;')
      ..execute('PRAGMA busy_timeout = 5000;')
      ..execute('PRAGMA synchronous = NORMAL;')
      ..execute('PRAGMA foreign_keys = ON;');
  }

  @override
  int get schemaVersion => 1;

  @override
  Iterable<TableInfo<Table, dynamic>> get allTables => const [];

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await _createSchema();
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA busy_timeout = 5000;');
      await customStatement('PRAGMA foreign_keys = ON;');
    },
  );

  Future<void> _createSchema() async {
    await customStatement(
      '''
      CREATE TABLE IF NOT EXISTS cache_entries (
        cache_key TEXT PRIMARY KEY,
        response_value TEXT NOT NULL,
        updated_at_ms INTEGER NOT NULL
      )
      ''',
    );

    await customStatement(
      '''
      CREATE TABLE IF NOT EXISTS measurements (
        id TEXT PRIMARY KEY,
        use_case TEXT NOT NULL,
        provenance TEXT NOT NULL,
        model TEXT NOT NULL,
        quantization TEXT NOT NULL,
        threads INTEGER NOT NULL,
        first_token_ms INTEGER NOT NULL,
        total_ms INTEGER NOT NULL,
        generated_tokens INTEGER NOT NULL,
        tokens_per_second REAL NOT NULL,
        server_duration_ms INTEGER,
        network TEXT NOT NULL,
        thermal TEXT NOT NULL,
        routing_rule TEXT NOT NULL,
        benchmark_run_id TEXT,
        bytes_sent_to_cloud INTEGER NOT NULL DEFAULT 0,
        payload_json TEXT NOT NULL,
        created_at_ms INTEGER NOT NULL
      )
      ''',
    );

    await customStatement(
      '''
      CREATE TABLE IF NOT EXISTS outbox_entries (
        id TEXT PRIMARY KEY,
        payload_json TEXT NOT NULL,
        created_at_ms INTEGER NOT NULL,
        attempt_count INTEGER NOT NULL DEFAULT 0,
        next_retry_at_ms INTEGER,
        last_error TEXT,
        status TEXT NOT NULL DEFAULT 'pending'
      )
      ''',
    );

    await customStatement(
      '''
      CREATE INDEX IF NOT EXISTS idx_outbox_pending
      ON outbox_entries(status, next_retry_at_ms, id)
      ''',
    );

    await customStatement(
      '''
      CREATE TABLE IF NOT EXISTS benchmark_runs (
        id TEXT PRIMARY KEY,
        started_at_ms INTEGER NOT NULL,
        completed_at_ms INTEGER,
        status TEXT NOT NULL,
        total_questions INTEGER NOT NULL,
        completed_questions INTEGER NOT NULL DEFAULT 0,
        synced INTEGER NOT NULL DEFAULT 0
      )
      ''',
    );

    await customStatement(
      '''
      CREATE TABLE IF NOT EXISTS sync_metadata (
        meta_key TEXT PRIMARY KEY,
        meta_value TEXT NOT NULL
      )
      ''',
    );
  }

  /// Reads the active SQLite `PRAGMA journal_mode` string (e.g. `wal`).
  Future<String> readJournalMode() async {
    final row = await customSelect('PRAGMA journal_mode;').getSingle();
    return row.read<String>('journal_mode').toLowerCase();
  }

  /// Reads a persistent metadata entry from `sync_metadata`.
  Future<String?> getSyncMetadata(String key) async {
    final row = await customSelect(
      'SELECT meta_value FROM sync_metadata WHERE meta_key = ?',
      variables: [Variable.withString(key)],
    ).getSingleOrNull();
    return row?.read<String>('meta_value');
  }

  /// Inserts or replaces a metadata entry in `sync_metadata`.
  Future<void> setSyncMetadata(String key, String value) async {
    await customInsert(
      '''
      INSERT INTO sync_metadata (meta_key, meta_value)
      VALUES (?, ?)
      ON CONFLICT(meta_key) DO UPDATE SET meta_value = excluded.meta_value
      ''',
      variables: [
        Variable.withString(key),
        Variable.withString(value),
      ],
    );
  }
}
