/// Supabase adapter implementing idempotent [RemoteMeasurementStorePort].
library;

import 'dart:async';
import 'dart:io';

import 'package:adapters/src/supabase/supabase_runtime_config.dart';
import 'package:domain/domain.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Minimal PostgREST upsert gateway injected into
/// [SupabaseMeasurementStoreAdapter] for clean unit & contract testing.
abstract interface class SupabaseTableGateway {
  /// Inserts [rows] into [table] using `ON CONFLICT (onConflict) DO NOTHING`.
  Future<void> upsertIgnoreDuplicates({
    required String table,
    required List<Map<String, Object?>> rows,
    required String onConflict,
  });

  /// Releases any underlying client resources owned by this gateway.
  Future<void> close() async {}
}

/// Production [SupabaseTableGateway] backed by `package:supabase_flutter`.
class FlutterSupabaseTableGateway implements SupabaseTableGateway {
  /// Wraps an existing [SupabaseClient].
  const new(this._client, {this._ownsClient = false});

  /// Instantiates a standalone [SupabaseClient] suitable for background
  /// isolates (WorkManager) without Flutter platform channel initialization.
  factory forConfig(SupabaseRuntimeConfig config) =>
      FlutterSupabaseTableGateway(
        SupabaseClient(
          config.url,
          config.anonKey,
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        ),
        ownsClient: true,
      );

  final SupabaseClient _client;
  final bool _ownsClient;

  @override
  Future<void> upsertIgnoreDuplicates({
    required String table,
    required List<Map<String, Object?>> rows,
    required String onConflict,
  }) => _client
      .from(table)
      .upsert(
        rows,
        onConflict: onConflict,
        ignoreDuplicates: true,
      );

  @override
  Future<void> close() async {
    if (_ownsClient) {
      await _client.dispose();
    }
  }
}

/// Uploads [Measurement] batches and [BenchmarkRun] metadata to Supabase
/// idempotently on UUIDv7 (`ON CONFLICT (id) DO NOTHING`).
class SupabaseMeasurementStoreAdapter implements RemoteMeasurementStorePort {
  /// Creates a [SupabaseMeasurementStoreAdapter].
  const new({required this._gateway});

  /// Convenience factory from a live [SupabaseClient].
  factory fromClient(SupabaseClient client) =>
      SupabaseMeasurementStoreAdapter(
        gateway: FlutterSupabaseTableGateway(client),
      );

  final SupabaseTableGateway _gateway;

  @override
  Future<Result<void>> upsertBatch(List<Measurement> measurements) async {
    if (measurements.isEmpty) {
      return const Success(null);
    }

    final rows = [
      for (final m in measurements)
        <String, Object?>{
          'id': m.id.value,
          'payload': m.toJson(),
        },
    ];

    try {
      await _gateway.upsertIgnoreDuplicates(
        table: 'measurements',
        rows: rows,
        onConflict: 'id',
      );
      return const Success(null);
    } on PostgrestException catch (error) {
      return Err(
        NetworkFailure(
          message: 'Erreur Supabase lors de la synchronisation : '
              '${error.message}',
          cause: error,
        ),
      );
    } on SocketException catch (error) {
      return Err(
        NetworkFailure(
          message: 'Réseau indisponible pendant la synchronisation Supabase.',
          cause: error,
        ),
      );
    } on TimeoutException catch (error) {
      return Err(
        NetworkFailure(
          message: "Délai dépassé lors de l'envoi vers Supabase.",
          cause: error,
        ),
      );
    } on Object catch (error) {
      return Err(
        NetworkFailure(
          message: "Échec d'envoi des mesures vers Supabase.",
          cause: error,
        ),
      );
    }
  }

  /// Publishes a completed [BenchmarkRun] row so Streamlit filters completed
  /// benchmark series reliably (US-T4).
  Future<Result<void>> upsertBenchmarkRun(
    BenchmarkRun run, {
    String? deviceModel,
  }) async {
    final row = <String, Object?>{
      'id': run.id.value,
      'started_at': run.startedAt.toUtc().toIso8601String(),
      'completed_at': run.completedAt?.toUtc().toIso8601String(),
      'status': run.status.name,
      'total_questions': run.totalQuestions,
      'completed_questions': run.completedQuestions,
      'device_model': ?deviceModel,
    };

    try {
      await _gateway.upsertIgnoreDuplicates(
        table: 'benchmark_runs',
        rows: [row],
        onConflict: 'id',
      );
      return const Success(null);
    } on PostgrestException catch (error) {
      return Err(
        NetworkFailure(
          message: 'Erreur Supabase (benchmark_runs) : ${error.message}',
          cause: error,
        ),
      );
    } on Object catch (error) {
      return Err(
        NetworkFailure(
          message: 'Impossible de publier la série de test vers Supabase.',
          cause: error,
        ),
      );
    }
  }

  /// Releases gateway resources if owned.
  Future<void> dispose() => _gateway.close();
}

/// Fallback [RemoteMeasurementStorePort] when Supabase defines are absent.
class UnconfiguredRemoteMeasurementStore implements RemoteMeasurementStorePort {
  /// Creates an [UnconfiguredRemoteMeasurementStore].
  const new();

  @override
  Future<Result<void>> upsertBatch(List<Measurement> measurements) =>
      Future<Result<void>>.syncValue(
        const Err(
          NetworkFailure(
            message:
                'Supabase non configuré : mesures conservées dans SQLite '
                '(export CSV disponible).',
          ),
        ),
      );
}
