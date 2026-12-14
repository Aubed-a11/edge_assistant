import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:adapters/adapters.dart';
import 'package:domain/contract_tests.dart';
import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _InMemorySupabaseGateway implements SupabaseTableGateway {
  final Map<String, Map<String, Map<String, Object?>>> tables = {
    'measurements': {},
    'benchmark_runs': {},
  };

  Object? forcedError;
  int upsertCalls = 0;

  @override
  Future<void> upsertIgnoreDuplicates({
    required String table,
    required List<Map<String, Object?>> rows,
    required String onConflict,
  }) async {
    upsertCalls++;
    final err = forcedError;
    if (err != null) {
      if (err is Exception) throw err;
      if (err is Error) throw err;
    }

    final store = tables.putIfAbsent(table, () => {});
    for (final row in rows) {
      final pk = '${row[onConflict]}';
      // Mirrors ON CONFLICT (id) DO NOTHING strictly.
      store.putIfAbsent(pk, () => Map<String, Object?>.of(row));
    }
  }

  @override
  Future<void> close() async {}
}

void main() {
  final gateways = <RemoteMeasurementStorePort, _InMemorySupabaseGateway>{};

  runRemoteMeasurementStoreContractTests(
    group: group,
    test: test,
    createStore: () async {
      final gw = _InMemorySupabaseGateway();
      final store = SupabaseMeasurementStoreAdapter(gateway: gw);
      gateways[store] = gw;
      return store;
    },
    countStored: (store) async =>
        gateways[store]?.tables['measurements']?.length ?? 0,
    createFailingStore: () async {
      final gw = _InMemorySupabaseGateway()
        ..forcedError = const PostgrestException(
          message: 'permission denied for relation measurements',
          code: '42501',
        );
      final store = SupabaseMeasurementStoreAdapter(gateway: gw);
      gateways[store] = gw;
      return store;
    },
    disposeStore: (store) async {
      gateways.remove(store);
      await (store as SupabaseMeasurementStoreAdapter).dispose();
    },
  );

  group('SupabaseMeasurementStoreAdapter & RuntimeConfig details', () {
    test('rejects placeholder values and validates configured URLs', () {
      expect(
        const SupabaseRuntimeConfig(
          url: 'https://YOUR_PROJECT_REF.supabase.co',
          anonKey: 'anon-abc',
        ).isConfigured,
        isFalse,
      );
      expect(
        const SupabaseRuntimeConfig(
          url: 'https://proj.supabase.co',
          anonKey: 'YOUR_SUPABASE_ANON_KEY_HERE',
        ).isConfigured,
        isFalse,
      );
      expect(
        const SupabaseRuntimeConfig(
          url: 'https://proj.supabase.co',
          anonKey: 'YOUR_SUPABASE_PUBLISHABLE_KEY_HERE',
        ).isConfigured,
        isFalse,
      );
      expect(
        const SupabaseRuntimeConfig(
          url: 'https://proj.supabase.co',
          anonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.test',
        ).isConfigured,
        isTrue,
      );
      expect(
        const SupabaseRuntimeConfig(
          url: 'https://proj.supabase.co',
          anonKey: 'sb_publishable_demo_public_key',
        ).isConfigured,
        isTrue,
      );
      expect(
        SupabaseRuntimeConfig.fromEnvironment().isConfigured,
        isFalse,
      );
    });

    test('upsertBenchmarkRun sends metadata cleanly and avoids duplicates',
        () async {
      final gw = _InMemorySupabaseGateway();
      final store = SupabaseMeasurementStoreAdapter(gateway: gw);
      final t0 = DateTime.utc(2026, 12, 12, 13);
      final run = BenchmarkRun(
        id: UuidV7.generate(now: () => t0, random: Random(5)),
        startedAt: t0,
        completedAt: t0.add(const Duration(seconds: 40)),
        status: BenchmarkRunStatus.completed,
        totalQuestions: 3,
        completedQuestions: 3,
      );

      expect(
        (await store.upsertBenchmarkRun(run, deviceModel: 'Tecno Spark 10'))
            .isSuccess,
        isTrue,
      );
      expect(
        (await store.upsertBenchmarkRun(run, deviceModel: 'Tecno Spark 10'))
            .isSuccess,
        isTrue,
      );
      expect(gw.tables['benchmark_runs'], hasLength(1));
      expect(
        gw.tables['benchmark_runs']![run.id.value]!['status'],
        equals('completed'),
      );
    });

    test('maps SocketException, TimeoutException & errors to NetworkFailure',
        () async {
      final gw = _InMemorySupabaseGateway();
      final store = SupabaseMeasurementStoreAdapter(gateway: gw);
      final batch = [
        Measurement(
          id: UuidV7.generate(
            now: () => DateTime.utc(2026, 12, 12, 13, 5),
            random: Random(6),
          ),
          useCase: UseCaseType.askQuestion,
          provenance: Provenance.local,
          model: 'Qwen3.5-0.8B',
          quantization: 'Q4_K_M',
          threads: 4,
          firstTokenMs: 100,
          totalMs: 900,
          generatedTokens: 12,
          tokensPerSecond: 13.3,
          network: NetworkType.wifi,
          thermal: ThermalState.normal,
          routingRule: RoutingRule.defaultLocal,
        ),
      ];

      gw.forcedError = const SocketException('Network unreachable');
      expect(
        (await store.upsertBatch(batch)).failureOrNull,
        isA<NetworkFailure>(),
      );

      gw.forcedError = TimeoutException('Supabase timed out');
      expect(
        (await store.upsertBatch(batch)).failureOrNull,
        isA<NetworkFailure>(),
      );

      gw.forcedError = StateError('Unexpected transport error');
      expect(
        (await store.upsertBatch(batch)).failureOrNull,
        isA<NetworkFailure>(),
      );
      expect(
        (await store.upsertBenchmarkRun(
          BenchmarkRun(
            id: batch.first.id,
            startedAt: DateTime.utc(2026, 12, 12, 13, 5),
            status: BenchmarkRunStatus.completed,
            totalQuestions: 1,
          ),
        )).failureOrNull,
        isA<NetworkFailure>(),
      );

      const unconfigured = UnconfiguredRemoteMeasurementStore();
      expect(
        (await unconfigured.upsertBatch(batch)).failureOrNull,
        isA<NetworkFailure>(),
      );
    });
  });
}
