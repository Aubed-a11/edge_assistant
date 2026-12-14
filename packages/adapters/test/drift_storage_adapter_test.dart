import 'dart:io';
import 'dart:math';

import 'package:adapters/adapters.dart';
import 'package:domain/contract_tests.dart';
import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  final cacheDbs = <CachePort, EdgeAssistantDatabase>{};
  runCachePortContractTests(
    group: group,
    test: test,
    createPort: () async {
      final db = EdgeAssistantDatabase.forTesting();
      final cache = DriftCacheAdapter(db);
      cacheDbs[cache] = db;
      return cache;
    },
    createFailingPort: () async {
      final db = EdgeAssistantDatabase.forTesting();
      await db.customStatement('DROP TABLE cache_entries;');
      final cache = DriftCacheAdapter(db);
      cacheDbs[cache] = db;
      return cache;
    },
    disposePort: (port) async {
      final db = cacheDbs.remove(port);
      await db?.close();
    },
  );

  final bundleDbs = <MetricsPort, EdgeAssistantDatabase>{};
  runMetricsAndOutboxContractTests(
    group: group,
    test: test,
    createBundle: () async {
      final db = EdgeAssistantDatabase.forTesting();
      final metrics = DriftMetricsAdapter(db);
      final outbox = DriftOutboxAdapter(db);
      bundleDbs[metrics] = db;
      return (metrics: metrics, outbox: outbox);
    },
    createFailingBundle: () async {
      final db = EdgeAssistantDatabase.forTesting();
      await db.customStatement('DROP TABLE measurements;');
      await db.customStatement('DROP TABLE outbox_entries;');
      final metrics = DriftMetricsAdapter(db);
      final outbox = DriftOutboxAdapter(db);
      bundleDbs[metrics] = db;
      return (metrics: metrics, outbox: outbox);
    },
    disposeBundle: (bundle) async {
      final db = bundleDbs.remove(bundle.metrics);
      await db?.close();
    },
  );

  group('EdgeAssistantDatabase & Drift storage specifics', () {
    test('enables SQLite WAL mode on file-backed database', () async {
      final tmpDir = await Directory.systemTemp.createTemp('ea_wal_test_');
      final dbFile = File(p.join(tmpDir.path, 'metrics.sqlite'));
      final db = EdgeAssistantDatabase.openFile(dbFile);
      try {
        expect(await db.readJournalMode(), equals('wal'));
      } finally {
        await db.close();
        if (tmpDir.existsSync()) {
          await tmpDir.delete(recursive: true);
        }
      }
    });

    test('DriftCacheAdapter evicts oldest entries past maxEntries', () async {
      var tick = 0;
      final db = EdgeAssistantDatabase.forTesting();
      final cache = DriftCacheAdapter(
        db,
        maxEntries: 2,
        now: () => DateTime.utc(2026, 12, 12, 12, 0, ++tick),
      );
      try {
        await cache.write('k1', 'v1');
        await cache.write('k2', 'v2');
        // Touch k1 so k2 becomes the least recently used entry.
        expect((await cache.read('k1')).valueOrNull, equals('v1'));
        await cache.write('k3', 'v3');

        expect((await cache.read('k1')).valueOrNull, equals('v1'));
        expect((await cache.read('k2')).valueOrNull, isNull);
        expect((await cache.read('k3')).valueOrNull, equals('v3'));
      } finally {
        await db.close();
      }
    });

    test('DriftMetricsAdapter escapes CSV commas and quotes cleanly', () async {
      final db = EdgeAssistantDatabase.forTesting();
      final metrics = DriftMetricsAdapter(db);
      try {
        final id = UuidV7.generate(
          now: () => DateTime.utc(2026, 12, 12, 12, 10),
          random: Random(1),
        );
        await metrics.record(
          Measurement(
            id: id,
            useCase: UseCaseType.askQuestion,
            provenance: Provenance.local,
            model: 'Qwen, "0.8B"',
            quantization: 'Q4_K_M',
            threads: 4,
            firstTokenMs: 120,
            totalMs: 800,
            generatedTokens: 10,
            tokensPerSecond: 14.25,
            network: NetworkType.offline,
            thermal: ThermalState.normal,
            routingRule: RoutingRule.availability,
          ),
        );
        final csv = (await metrics.exportCsv()).valueOrNull!;
        expect(csv, contains('"Qwen, ""0.8B"""'));
      } finally {
        await db.close();
      }
    });

    test('DriftBenchmarkRunStore persists runs, running flag & lastSyncAt',
        () async {
      final db = EdgeAssistantDatabase.forTesting();
      final store = DriftBenchmarkRunStore(db);
      try {
        expect(await store.isBenchmarkRunning(), isFalse);
        await store.setBenchmarkRunning(running: true);
        expect(await store.isBenchmarkRunning(), isTrue);

        final t0 = DateTime.utc(2026, 12, 12, 12, 30);
        final runId = UuidV7.generate(now: () => t0, random: Random(99));
        await store.saveRun(
          BenchmarkRun(
            id: runId,
            startedAt: t0,
            status: BenchmarkRunStatus.running,
            totalQuestions: 3,
          ),
        );
        expect((await store.unsyncedTerminalRuns()).valueOrNull, isEmpty);

        await store.saveRun(
          BenchmarkRun(
            id: runId,
            startedAt: t0,
            completedAt: t0.add(const Duration(seconds: 20)),
            status: BenchmarkRunStatus.completed,
            totalQuestions: 3,
            completedQuestions: 3,
          ),
        );
        final pending = (await store.unsyncedTerminalRuns()).valueOrNull!;
        expect(pending, hasLength(1));
        expect(pending.first.status, equals(BenchmarkRunStatus.completed));

        await store.markRunSynced(runId);
        expect((await store.unsyncedTerminalRuns()).valueOrNull, isEmpty);

        await store.setBenchmarkRunning(running: false);
        expect(await store.isBenchmarkRunning(), isFalse);

        expect(await store.readLastSyncAt(), isNull);
        final syncedAt = DateTime.utc(2026, 12, 12, 12, 35);
        await store.writeLastSyncAt(syncedAt);
        expect(await store.readLastSyncAt(), equals(syncedAt));

        const base = Config(llmThreads: 2);
        expect(await store.readUserConfig(base), equals(base));

        final updated = base.copyWith(
          mode: AppMode.test,
          llmThreads: 4,
          reduceMotion: true,
        );
        await store.writeUserConfig(updated);
        final restored = await store.readUserConfig(base);
        expect(restored.mode, equals(AppMode.test));
        expect(restored.llmThreads, equals(4));
        expect(restored.reduceMotion, isTrue);

        // Corrupt JSON degrades gracefully to hardware base config.
        await db.setSyncMetadata('user_config_json', '{not-json');
        expect(await store.readUserConfig(base), equals(base));
      } finally {
        await db.close();
      }
    });
  });
}
