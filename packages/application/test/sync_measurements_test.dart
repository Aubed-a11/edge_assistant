import 'dart:math';

import 'package:application/application.dart';
import 'package:domain/domain.dart';
import 'package:domain/fakes.dart';
import 'package:test/test.dart';

void main() {
  Measurement makeMeasurement(DateTime ts) => Measurement(
        id: UuidV7.generate(now: () => ts, random: Random(ts.millisecond)),
        useCase: UseCaseType.askQuestion,
        provenance: Provenance.local,
        model: 'Qwen3.5-0.8B',
        quantization: 'Q4_K_M',
        threads: 4,
        firstTokenMs: 120,
        totalMs: 600,
        generatedTokens: 12,
        tokensPerSecond: 25,
        network: NetworkType.wifi,
        thermal: ThermalState.normal,
        routingRule: RoutingRule.defaultLocal,
      );

  group('SyncMeasurements (Outbox pattern)', () {
    test(
      'US-T3: confirms server upsert before marking sent and stays idempotent',
      () async {
      final t0 = DateTime.utc(2026, 12, 12, 10);
      final m1 = makeMeasurement(t0);
      final m2 = makeMeasurement(t0.add(const Duration(seconds: 1)));

      final outbox = FakeOutboxPort(initial: [m1, m2]);
      final remote = FakeRemoteMeasurementStorePort();
      final sync = SyncMeasurements(
        outboxPort: outbox,
        remoteStore: remote,
        deviceStatePort: FakeDeviceStatePort(),
        configPort: FakeConfigPort(),
        now: () => t0.add(const Duration(seconds: 5)),
        random: Random(0),
      );

      final res = (await sync.execute()).valueOrNull!;
      expect(res.syncedCount, equals(2));
      expect(res.failedCount, equals(0));
      expect((await outbox.pendingCount()).valueOrNull, equals(0));
      expect(remote.storedById, hasLength(2));

      // Replay batch remotely: upsert on UUIDv7 yields zero duplicates.
      await remote.upsertBatch([m1, m2]);
      expect(remote.storedById, hasLength(2));
    });

    test(
      'retains outbox on network cut, backs off up to 1h, fails at 10th try',
      () async {
      var now = DateTime.utc(2026, 12, 12, 10);
      final m = makeMeasurement(now);
      final outbox = FakeOutboxPort(initial: [m]);
      final remote = FakeRemoteMeasurementStorePort(
        forcedFailure: const NetworkFailure(message: 'connection dropped'),
      );
      final sync = SyncMeasurements(
        outboxPort: outbox,
        remoteStore: remote,
        deviceStatePort: FakeDeviceStatePort(),
        configPort: FakeConfigPort(),
        now: () => now,
        random: Random(0),
      );

      final b0 = sync.computeBackoff(0);
      final b1 = sync.computeBackoff(1);
      final b9 = sync.computeBackoff(9);
      expect(b0.inSeconds, inInclusiveRange(30, 36));
      expect(b1.inSeconds, inInclusiveRange(60, 72));
      expect(b9.inSeconds, equals(3600));

      for (var attempt = 1; attempt < SyncMeasurements.maxAttempts; attempt++) {
        final failRes = (await sync.execute()).valueOrNull!;
        expect(failRes.syncedCount, equals(0));
        expect(failRes.failedCount, equals(1));
        expect((await outbox.pendingCount()).valueOrNull, equals(1));
        final entry = outbox.entries[m.id]!;
        expect(entry.attemptCount, equals(attempt));
        expect(entry.status, equals(OutboxStatus.pending));
        now = entry.nextRetryAt!;
      }

      final permRes = (await sync.execute()).valueOrNull!;
      expect(permRes.permanentlyFailedCount, equals(1));
      expect(
        outbox.entries[m.id]!.status,
        equals(OutboxStatus.failedPermanent),
      );
      expect((await outbox.pendingCount()).valueOrNull, equals(0));
    });

    test(
      'skips sync during benchmark run, offline, or cellular unless allowed',
      () async {
      final now = DateTime.utc(2026, 12, 12, 10);
      final m = makeMeasurement(now);
      final outbox = FakeOutboxPort(initial: [m]);
      final remote = FakeRemoteMeasurementStorePort();
      final devicePort = FakeDeviceStatePort(
        initialState: const DeviceState(
          network: NetworkType.cellular,
          thermal: ThermalState.normal,
          freeRamMb: 4096,
        ),
      );
      final sync = SyncMeasurements(
        outboxPort: outbox,
        remoteStore: remote,
        deviceStatePort: devicePort,
        configPort: FakeConfigPort(),
        now: () => now,
      );

      final duringBenchmark = (await sync.execute(
        isBenchmarkRunning: true,
      ))
          .valueOrNull!;
      expect(duringBenchmark.skippedReason, equals('benchmark_running'));

      final onCellular = (await sync.execute()).valueOrNull!;
      expect(onCellular.skippedReason, equals('not_on_wifi'));

      devicePort.emit(
        const DeviceState(
          network: NetworkType.offline,
          thermal: ThermalState.normal,
          freeRamMb: 4096,
        ),
      );
      final offline = (await sync.execute()).valueOrNull!;
      expect(offline.skippedReason, equals('offline'));
      expect(remote.upsertCallCount, equals(0));

      devicePort.emit(
        const DeviceState(
          network: NetworkType.cellular,
          thermal: ThermalState.normal,
          freeRamMb: 4096,
        ),
      );
      final forced = (await sync.execute(allowCellular: true)).valueOrNull!;
      expect(forced.syncedCount, equals(1));
    });

    test('propagates device, config, and outbox failures cleanly', () async {
      final now = DateTime.utc(2026, 12, 12, 10);
      final m = makeMeasurement(now);
      final outbox = FakeOutboxPort(initial: [m]);
      final remote = FakeRemoteMeasurementStorePort();
      final devicePort = FakeDeviceStatePort();
      final configPort = FakeConfigPort();
      final sync = SyncMeasurements(
        outboxPort: outbox,
        remoteStore: remote,
        deviceStatePort: devicePort,
        configPort: configPort,
        now: () => now,
      );

      devicePort.forcedFailure = const StorageFailure(message: 'dev err');
      expect((await sync.execute()).isFailure, isTrue);

      devicePort.forcedFailure = null;
      configPort.forcedFailure = const StorageFailure(message: 'cfg err');
      expect((await sync.execute()).isFailure, isTrue);

      configPort.forcedFailure = null;
      outbox.forcedFailure = const StorageFailure(message: 'outbox err');
      expect((await sync.execute()).isFailure, isTrue);
    });

    test(
      'manual ignoreBackoff retries entries still within exponential backoff',
      () async {
      final now = DateTime.utc(2026, 12, 12, 10);
      final m = makeMeasurement(now);
      final outbox = FakeOutboxPort(initial: [m]);
      final remote = FakeRemoteMeasurementStorePort(
        forcedFailure: const NetworkFailure(message: 'transient drop'),
      );
      final sync = SyncMeasurements(
        outboxPort: outbox,
        remoteStore: remote,
        deviceStatePort: FakeDeviceStatePort(),
        configPort: FakeConfigPort(),
        now: () => now,
        random: Random(0),
      );

      final firstFail = (await sync.execute()).valueOrNull!;
      expect(firstFail.failedCount, equals(1));
      expect((await outbox.pendingCount()).valueOrNull, equals(1));

      remote.forcedFailure = null;

      // Background sync respects the 30s..36s backoff window at `now`.
      final autoRetry = (await sync.execute()).valueOrNull!;
      expect(autoRetry.syncedCount, equals(0));
      expect((await outbox.pendingCount()).valueOrNull, equals(1));

      // Explicit manual sync (`ignoreBackoff: true`) flushes immediately.
      final manualRetry =
          (await sync.execute(ignoreBackoff: true)).valueOrNull!;
      expect(manualRetry.syncedCount, equals(1));
      expect((await outbox.pendingCount()).valueOrNull, equals(0));
      expect(remote.storedById, hasLength(1));
    });
  });
}
