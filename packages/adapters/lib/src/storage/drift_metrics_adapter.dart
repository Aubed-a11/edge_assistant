/// Drift-backed [MetricsPort] recording measurements & outbox atomically.
library;

import 'dart:convert';

import 'package:adapters/src/storage/edge_assistant_database.dart';
import 'package:domain/domain.dart';
import 'package:drift/drift.dart';

/// Persistent SQLite metrics recorder implementing [MetricsPort].
///
/// Writes into `measurements` and `outbox_entries` inside a single SQLite
/// transaction so no recorded inference is ever lost before sync.
class DriftMetricsAdapter implements MetricsPort {
  /// Creates a [DriftMetricsAdapter] bound to `_db`.
  const new(this._db);

  final EdgeAssistantDatabase _db;

  @override
  Future<Result<void>> record(Measurement measurement) async {
    try {
      final payloadJson = jsonEncode(measurement.toJson());
      final createdAtMs = measurement.id.timestamp.millisecondsSinceEpoch;

      await _db.transaction(() async {
        await _db.customInsert(
          '''
          INSERT OR REPLACE INTO measurements (
            id, use_case, provenance, model, quantization, threads,
            first_token_ms, total_ms, generated_tokens, tokens_per_second,
            server_duration_ms, network, thermal, routing_rule,
            benchmark_run_id, bytes_sent_to_cloud, payload_json, created_at_ms
          ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
          ''',
          variables: [
            Variable.withString(measurement.id.value),
            Variable.withString(measurement.useCase.name),
            Variable.withString(measurement.provenance.name),
            Variable.withString(measurement.model),
            Variable.withString(measurement.quantization),
            Variable.withInt(measurement.threads),
            Variable.withInt(measurement.firstTokenMs),
            Variable.withInt(measurement.totalMs),
            Variable.withInt(measurement.generatedTokens),
            Variable.withReal(measurement.tokensPerSecond),
            Variable<int>(measurement.serverDurationMs),
            Variable.withString(measurement.network.name),
            Variable.withString(measurement.thermal.name),
            Variable.withString(measurement.routingRule.name),
            Variable<String>(measurement.benchmarkRunId?.value),
            Variable.withInt(measurement.bytesSentToCloud),
            Variable.withString(payloadJson),
            Variable.withInt(createdAtMs),
          ],
        );

        await _db.customInsert(
          '''
          INSERT OR IGNORE INTO outbox_entries (
            id, payload_json, created_at_ms, attempt_count,
            next_retry_at_ms, last_error, status
          ) VALUES (?, ?, ?, 0, NULL, NULL, 'pending')
          ''',
          variables: [
            Variable.withString(measurement.id.value),
            Variable.withString(payloadJson),
            Variable.withInt(createdAtMs),
          ],
        );
      });

      return const Success(null);
    } on Object catch (error) {
      return Err(
        StorageFailure(
          message: "Impossible d'enregistrer la mesure dans SQLite.",
          cause: error,
        ),
      );
    }
  }

  @override
  Future<Result<String>> exportCsv() async {
    try {
      final rows = await _db
          .customSelect(
            'SELECT payload_json FROM measurements ORDER BY id ASC',
          )
          .get();

      final buffer = StringBuffer(
        'id,use_case,provenance,model,quantization,threads,'
        'first_token_ms,total_ms,generated_tokens,tps,server_duration_ms,'
        'network,thermal,routing_rule,benchmark_run_id,bytes_sent_to_cloud\n',
      );

      for (final row in rows) {
        final decoded = jsonDecode(row.read<String>('payload_json'));
        final m = Measurement.fromJson(
          (decoded as Map<Object?, Object?>).cast<String, Object?>(),
        );
        buffer.writeln(
          [
            _escapeCsv(m.id.value),
            _escapeCsv(m.useCase.name),
            _escapeCsv(m.provenance.name),
            _escapeCsv(m.model),
            _escapeCsv(m.quantization),
            '${m.threads}',
            '${m.firstTokenMs}',
            '${m.totalMs}',
            '${m.generatedTokens}',
            m.tokensPerSecond.toStringAsFixed(2),
            '${m.serverDurationMs ?? ''}',
            _escapeCsv(m.network.name),
            _escapeCsv(m.thermal.name),
            _escapeCsv(m.routingRule.name),
            _escapeCsv(m.benchmarkRunId?.value ?? ''),
            '${m.bytesSentToCloud}',
          ].join(','),
        );
      }

      return Success(buffer.toString());
    } on Object catch (error) {
      return Err(
        StorageFailure(
          message: "Impossible d'exporter les mesures en CSV.",
          cause: error,
        ),
      );
    }
  }

  String _escapeCsv(String field) {
    if (!field.contains(',') &&
        !field.contains('"') &&
        !field.contains('\n') &&
        !field.contains('\r')) {
      return field;
    }
    final escaped = field.replaceAll('"', '""');
    return '"$escaped"';
  }
}
