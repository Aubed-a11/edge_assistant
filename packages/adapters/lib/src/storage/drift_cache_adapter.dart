/// Drift-backed [CachePort] adapter with bounded LRU eviction.
library;

import 'package:adapters/src/storage/edge_assistant_database.dart';
import 'package:domain/domain.dart';
import 'package:drift/drift.dart';

/// Persistent SQLite response cache implementing [CachePort].
class DriftCacheAdapter implements CachePort {
  /// Creates a [DriftCacheAdapter] bound to `_db`.
  new(
    this._db, {
    this.maxEntries = 200,
    DateTime Function()? now,
  }) : _now = now ?? _defaultNow;

  final EdgeAssistantDatabase _db;

  /// Maximum cached keys retained before oldest-accessed entries are evicted.
  final int maxEntries;

  final DateTime Function() _now;

  static DateTime _defaultNow() => DateTime.now().toUtc();

  @override
  Future<Result<String?>> read(String key) async {
    try {
      final row = await _db
          .customSelect(
            'SELECT response_value FROM cache_entries WHERE cache_key = ?',
            variables: [Variable.withString(key)],
          )
          .getSingleOrNull();
      if (row == null) return const Success(null);

      final nowMs = _now().toUtc().millisecondsSinceEpoch;
      await _db.customUpdate(
        'UPDATE cache_entries SET updated_at_ms = ? WHERE cache_key = ?',
        variables: [
          Variable.withInt(nowMs),
          Variable.withString(key),
        ],
      );
      return Success(row.read<String>('response_value'));
    } on Object catch (error) {
      return Err(
        StorageFailure(
          message: 'Impossible de lire le cache SQLite.',
          cause: error,
        ),
      );
    }
  }

  @override
  Future<Result<void>> write(String key, String value) async {
    try {
      final nowMs = _now().toUtc().millisecondsSinceEpoch;
      await _db.transaction(() async {
        await _db.customInsert(
          '''
          INSERT INTO cache_entries (cache_key, response_value, updated_at_ms)
          VALUES (?, ?, ?)
          ON CONFLICT(cache_key) DO UPDATE SET
            response_value = excluded.response_value,
            updated_at_ms = excluded.updated_at_ms
          ''',
          variables: [
            Variable.withString(key),
            Variable.withString(value),
            Variable.withInt(nowMs),
          ],
        );

        if (maxEntries > 0) {
          await _db.customUpdate(
            '''
            DELETE FROM cache_entries
            WHERE cache_key IN (
              SELECT cache_key FROM cache_entries
              ORDER BY updated_at_ms DESC, cache_key ASC
              LIMIT -1 OFFSET ?
            )
            ''',
            variables: [Variable.withInt(maxEntries)],
          );
        }
      });
      return const Success(null);
    } on Object catch (error) {
      return Err(
        StorageFailure(
          message: "Impossible d'écrire dans le cache SQLite.",
          cause: error,
        ),
      );
    }
  }

  @override
  Future<Result<void>> invalidate(String key) async {
    try {
      await _db.customUpdate(
        'DELETE FROM cache_entries WHERE cache_key = ?',
        variables: [Variable.withString(key)],
      );
      return const Success(null);
    } on Object catch (error) {
      return Err(
        StorageFailure(
          message: 'Impossible de supprimer cette entrée du cache.',
          cause: error,
        ),
      );
    }
  }

  @override
  Future<Result<void>> clear() async {
    try {
      await _db.customUpdate('DELETE FROM cache_entries');
      return const Success(null);
    } on Object catch (error) {
      return Err(
        StorageFailure(
          message: 'Impossible de vider le cache SQLite.',
          cause: error,
        ),
      );
    }
  }
}
