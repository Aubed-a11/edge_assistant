/// Drift persistence helpers for [BenchmarkRun] & WAL sync flags (US-A7/T3).
library;

import 'dart:convert';

import 'package:adapters/src/storage/edge_assistant_database.dart';
import 'package:domain/domain.dart';
import 'package:drift/drift.dart';

/// Persists benchmark run status & shared WAL sync flags in SQLite.
class DriftBenchmarkRunStore {
  /// Creates a [DriftBenchmarkRunStore] bound to `_db`.
  const new(this._db);

  static const String _benchmarkRunningKey = 'benchmark_running';
  static const String _lastSyncAtKey = 'last_sync_at_ms';
  static const String _userConfigKey = 'user_config_json';

  final EdgeAssistantDatabase _db;

  /// Records or updates [run] in `benchmark_runs`.
  Future<Result<void>> saveRun(BenchmarkRun run) async {
    try {
      await _db.customInsert(
        '''
        INSERT INTO benchmark_runs (
          id, started_at_ms, completed_at_ms, status,
          total_questions, completed_questions, synced
        ) VALUES (?, ?, ?, ?, ?, ?, 0)
        ON CONFLICT(id) DO UPDATE SET
          completed_at_ms = excluded.completed_at_ms,
          status = excluded.status,
          total_questions = excluded.total_questions,
          completed_questions = excluded.completed_questions,
          synced = 0
        ''',
        variables: [
          Variable.withString(run.id.value),
          Variable.withInt(run.startedAt.toUtc().millisecondsSinceEpoch),
          Variable<int>(run.completedAt?.toUtc().millisecondsSinceEpoch),
          Variable.withString(run.status.name),
          Variable.withInt(run.totalQuestions),
          Variable.withInt(run.completedQuestions),
        ],
      );
      return const Success(null);
    } on Object catch (error) {
      return Err(
        StorageFailure(
          message: "Impossible d'enregistrer la série de test dans SQLite.",
          cause: error,
        ),
      );
    }
  }

  /// Returns terminal benchmark runs (`completed`/`cancelled`/`failed`) that
  /// have not yet been published remotely.
  Future<Result<List<BenchmarkRun>>> unsyncedTerminalRuns() async {
    try {
      final rows = await _db
          .customSelect(
            '''
            SELECT id, started_at_ms, completed_at_ms, status,
                   total_questions, completed_questions
            FROM benchmark_runs
            WHERE synced = 0 AND status != 'running'
            ORDER BY id ASC
            ''',
          )
          .get();

      final runs = <BenchmarkRun>[];
      for (final row in rows) {
        final completedAtMs = row.readNullable<int>('completed_at_ms');
        runs.add(
          BenchmarkRun(
            id: UuidV7.parse(row.read<String>('id')),
            startedAt: DateTime.fromMillisecondsSinceEpoch(
              row.read<int>('started_at_ms'),
              isUtc: true,
            ),
            completedAt: completedAtMs == null
                ? null
                : DateTime.fromMillisecondsSinceEpoch(
                    completedAtMs,
                    isUtc: true,
                  ),
            status: BenchmarkRunStatus.values.byName(
              row.read<String>('status'),
            ),
            totalQuestions: row.read<int>('total_questions'),
            completedQuestions: row.read<int>('completed_questions'),
          ),
        );
      }
      return Success(runs);
    } on Object catch (error) {
      return Err(
        StorageFailure(
          message: 'Impossible de lire les séries de test en attente.',
          cause: error,
        ),
      );
    }
  }

  /// Marks [runId] as published to Supabase.
  Future<Result<void>> markRunSynced(UuidV7 runId) async {
    try {
      await _db.customUpdate(
        'UPDATE benchmark_runs SET synced = 1 WHERE id = ?',
        variables: [Variable.withString(runId.value)],
      );
      return const Success(null);
    } on Object catch (error) {
      return Err(
        StorageFailure(
          message: 'Impossible de marquer la série comme synchronisée.',
          cause: error,
        ),
      );
    }
  }

  /// Reads whether a benchmark series is currently executing across isolates.
  Future<bool> isBenchmarkRunning() async {
    final val = await _db.getSyncMetadata(_benchmarkRunningKey);
    return val == 'true';
  }

  /// Persists cross-isolate WAL flag indicating active benchmark execution.
  Future<void> setBenchmarkRunning({required bool running}) =>
      _db.setSyncMetadata(_benchmarkRunningKey, running ? 'true' : 'false');

  /// Reads the persisted UTC timestamp of the last successful outbox upload.
  Future<DateTime?> readLastSyncAt() async {
    final raw = await _db.getSyncMetadata(_lastSyncAtKey);
    if (raw == null || raw.isEmpty) return null;
    final ms = int.tryParse(raw);
    if (ms == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
  }

  /// Persists the UTC timestamp of the latest successful outbox upload.
  Future<void> writeLastSyncAt(DateTime timestamp) => _db.setSyncMetadata(
    _lastSyncAtKey,
    timestamp.toUtc().millisecondsSinceEpoch.toString(),
  );

  /// Restores user-edited [Config] preferences (`mode`, `llmThreads`,
  /// `reduceMotion`, `wakeWordEnabled`, `wakeWordPhrase`) overlaid on top of
  /// hardware-selected [base].
  Future<Config> readUserConfig(Config base) async {
    try {
      final raw = await _db.getSyncMetadata(_userConfigKey);
      if (raw == null || raw.isEmpty) return base;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, Object?>) return base;

      final modeName = decoded['mode'];
      final mode = modeName is String &&
              AppMode.values.any((m) => m.name == modeName)
          ? AppMode.values.byName(modeName)
          : base.mode;

      final threadsVal = decoded['llmThreads'];
      final llmThreads = threadsVal is int && threadsVal >= 1 && threadsVal <= 8
          ? threadsVal
          : base.llmThreads;

      final reduceMotionVal = decoded['reduceMotion'];
      final reduceMotion =
          reduceMotionVal is bool ? reduceMotionVal : base.reduceMotion;

      final wakeWordEnabledVal = decoded['wakeWordEnabled'];
      final wakeWordEnabled = wakeWordEnabledVal is bool
          ? wakeWordEnabledVal
          : base.wakeWordEnabled;

      final wakeWordPhraseVal = decoded['wakeWordPhrase'];
      final wakeWordPhrase =
          wakeWordPhraseVal is String && wakeWordPhraseVal.trim().isNotEmpty
          ? wakeWordPhraseVal.trim()
          : base.wakeWordPhrase;

      return base.copyWith(
        mode: mode,
        llmThreads: llmThreads,
        reduceMotion: reduceMotion,
        wakeWordEnabled: wakeWordEnabled,
        wakeWordPhrase: wakeWordPhrase,
      );
    } on Object {
      return base;
    }
  }

  /// Persists user-edited [Config] preferences so settings survive restarts.
  Future<void> writeUserConfig(Config config) => _db.setSyncMetadata(
    _userConfigKey,
    jsonEncode(<String, Object>{
      'mode': config.mode.name,
      'llmThreads': config.llmThreads,
      'reduceMotion': config.reduceMotion,
      'wakeWordEnabled': config.wakeWordEnabled,
      'wakeWordPhrase': config.wakeWordPhrase,
    }),
  );
}
