/// Shared contract test suite for paired [MetricsPort] & [OutboxPort].
library;

import 'dart:math';

import 'package:domain/src/common/failure.dart';
import 'package:domain/src/common/uuid_v7.dart';
import 'package:domain/src/entities/device_state.dart';
import 'package:domain/src/entities/measurement.dart';
import 'package:domain/src/entities/provenance.dart';
import 'package:domain/src/entities/route_decision.dart';
import 'package:domain/src/ports/metrics_port.dart';
import 'package:domain/src/ports/outbox_port.dart';
import 'package:domain/src/testing/contract_harness.dart';

/// Paired metrics & outbox ports sharing underlying persistent storage.
typedef MetricsAndOutboxBundle = ({MetricsPort metrics, OutboxPort outbox});

Measurement _makeSampleMeasurement(
  UuidV7 id, {
  Provenance provenance = Provenance.local,
  int generatedTokens = 14,
  int bytesSentToCloud = 0,
}) =>
    Measurement(
      id: id,
      useCase: UseCaseType.askQuestion,
      provenance: provenance,
      model: 'Qwen3.5-0.8B',
      quantization: provenance == Provenance.cloud ? 'F16' : 'Q4_K_M',
      threads: 4,
      firstTokenMs: 180,
      totalMs: 1200,
      generatedTokens: generatedTokens,
      tokensPerSecond: 11.6,
      serverDurationMs: provenance == Provenance.cloud ? 42 : null,
      network: NetworkType.wifi,
      thermal: ThermalState.normal,
      routingRule: RoutingRule.defaultLocal,
      bytesSentToCloud: bytesSentToCloud,
    );

/// Runs the Liskov contract suite against paired [MetricsPort] & [OutboxPort].
void runMetricsAndOutboxContractTests({
  required ContractGroupFn group,
  required ContractTestFn test,
  required Future<MetricsAndOutboxBundle> Function() createBundle,
  Future<MetricsAndOutboxBundle> Function()? createFailingBundle,
  Future<void> Function(MetricsAndOutboxBundle bundle)? disposeBundle,
}) {
  group('MetricsPort & OutboxPort contract', () {
    test('record persists measurement and queues outbox entry atomically',
        () async {
      final bundle = await createBundle();
      try {
        final t0 = DateTime.utc(2026, 12, 12, 10);
        final id = UuidV7.generate(now: () => t0, random: Random(1));
        final sample = _makeSampleMeasurement(id);

        contractExpectEquals(
          contractExpectSuccess(
            await bundle.outbox.pendingCount(),
            'initial pendingCount',
          ),
          0,
          'initial pendingCount',
        );

        contractExpectSuccess(
          await bundle.metrics.record(sample),
          'record measurement',
        );

        contractExpectEquals(
          contractExpectSuccess(
            await bundle.outbox.pendingCount(),
            'pendingCount after record',
          ),
          1,
          'pendingCount after record',
        );

        final batch = contractExpectSuccess(
          await bundle.outbox.pendingBatch(
            limit: 10,
            now: t0.add(const Duration(seconds: 1)),
          ),
          'pendingBatch after record',
        );
        contractExpectEquals(batch.length, 1, 'batch length');
        contractExpectEquals(batch.first.id, id, 'queued entry id');
        contractExpectEquals(
          batch.first.measurement,
          sample,
          'queued measurement payload',
        );
      } finally {
        await disposeBundle?.call(bundle);
      }
    });

    test('pendingBatch sorts chronologically by UUIDv7 and respects limit',
        () async {
      final bundle = await createBundle();
      try {
        final t1 = DateTime.utc(2026, 12, 12, 10, 0, 1);
        final t2 = DateTime.utc(2026, 12, 12, 10, 0, 2);
        final t3 = DateTime.utc(2026, 12, 12, 10, 0, 3);
        final id1 = UuidV7.generate(now: () => t1, random: Random(10));
        final id2 = UuidV7.generate(now: () => t2, random: Random(11));
        final id3 = UuidV7.generate(now: () => t3, random: Random(12));

        // Record out of chronological order to ensure query sorts by UUIDv7.
        contractExpectSuccess(
          await bundle.metrics.record(_makeSampleMeasurement(id2)),
          'record id2',
        );
        contractExpectSuccess(
          await bundle.metrics.record(_makeSampleMeasurement(id3)),
          'record id3',
        );
        contractExpectSuccess(
          await bundle.metrics.record(_makeSampleMeasurement(id1)),
          'record id1',
        );

        final firstTwo = contractExpectSuccess(
          await bundle.outbox.pendingBatch(
            limit: 2,
            now: t3.add(const Duration(seconds: 1)),
          ),
          'pendingBatch limit 2',
        );
        contractExpectEquals(firstTwo.length, 2, 'limited batch size');
        contractExpectEquals(firstTwo[0].id, id1, 'earliest UUIDv7 first');
        contractExpectEquals(firstTwo[1].id, id2, 'second UUIDv7 second');
      } finally {
        await disposeBundle?.call(bundle);
      }
    });

    test('pendingBatch rejects non-positive limit with ValidationFailure',
        () async {
      final bundle = await createBundle();
      try {
        contractExpectFailure<List<OutboxEntry>, ValidationFailure>(
          await bundle.outbox.pendingBatch(limit: 0),
          'pendingBatch limit 0',
        );
      } finally {
        await disposeBundle?.call(bundle);
      }
    });

    test('exportCsv includes header and all recorded US-T1 fields', () async {
      final bundle = await createBundle();
      try {
        final id = UuidV7.generate(
          now: () => DateTime.utc(2026, 12, 12, 10, 5),
          random: Random(20),
        );
        contractExpectSuccess(
          await bundle.metrics.record(
            _makeSampleMeasurement(
              id,
              provenance: Provenance.cloud,
              generatedTokens: 42,
              bytesSentToCloud: 128,
            ),
          ),
          'record for csv',
        );

        final csv = contractExpectSuccess(
          await bundle.metrics.exportCsv(),
          'exportCsv',
        );
        contractExpect(
          csv.contains('id,use_case,provenance,model,quantization'),
          'CSV must include US-T1 header columns',
        );
        contractExpect(
          csv.contains(id.value),
          'CSV must contain measurement UUIDv7',
        );
        contractExpect(
          csv.contains(',cloud,Qwen3.5-0.8B,F16,4,180,1200,42,'),
          'CSV must contain recorded telemetry fields',
        );
        contractExpect(
          csv.contains(',128'),
          'CSV must contain bytesSentToCloud',
        );
      } finally {
        await disposeBundle?.call(bundle);
      }
    });

    test('markFailed tracks backoff eligibility and permanent failures',
        () async {
      final bundle = await createBundle();
      try {
        final t0 = DateTime.utc(2026, 12, 12, 10, 10);
        final retryAt = t0.add(const Duration(seconds: 30));
        final id = UuidV7.generate(now: () => t0, random: Random(30));
        contractExpectSuccess(
          await bundle.metrics.record(_makeSampleMeasurement(id)),
          'record before markFailed',
        );

        contractExpectSuccess(
          await bundle.outbox.markFailed(
            id: id,
            error: 'timeout serveur',
            nextRetryAt: retryAt,
            permanent: false,
          ),
          'markFailed transient',
        );

        contractExpectEquals(
          contractExpectSuccess(
            await bundle.outbox.pendingCount(),
            'pendingCount while backed off',
          ),
          1,
          'pendingCount stays 1 for retryable failure',
        );

        final beforeWindow = contractExpectSuccess(
          await bundle.outbox.pendingBatch(
            limit: 10,
            now: t0.add(const Duration(seconds: 10)),
          ),
          'pendingBatch before retry window',
        );
        contractExpectEquals(beforeWindow.length, 0, 'skipped before retryAt');

        final atWindow = contractExpectSuccess(
          await bundle.outbox.pendingBatch(limit: 10, now: retryAt),
          'pendingBatch at retry window',
        );
        contractExpectEquals(atWindow.length, 1, 'eligible at retryAt');
        contractExpectEquals(atWindow.first.attemptCount, 1, 'attemptCount');
        contractExpectEquals(
          atWindow.first.lastError,
          'timeout serveur',
          'lastError recorded',
        );

        contractExpectSuccess(
          await bundle.outbox.markFailed(
            id: id,
            error: 'abandon définitif',
            nextRetryAt: null,
            permanent: true,
          ),
          'markFailed permanent',
        );

        contractExpectEquals(
          contractExpectSuccess(
            await bundle.outbox.pendingCount(),
            'pendingCount after permanent failure',
          ),
          0,
          'permanent failure excluded from pendingCount',
        );

        final afterPermanent = contractExpectSuccess(
          await bundle.outbox.pendingBatch(
            limit: 10,
            now: t0.add(const Duration(days: 1)),
          ),
          'pendingBatch after permanent failure',
        );
        contractExpectEquals(
          afterPermanent.length,
          0,
          'permanent failure excluded from future batches',
        );
      } finally {
        await disposeBundle?.call(bundle);
      }
    });

    test('markSent clears confirmed outbox entries while keeping CSV intact',
        () async {
      final bundle = await createBundle();
      try {
        final t1 = DateTime.utc(2026, 12, 12, 10, 20);
        final t2 = DateTime.utc(2026, 12, 12, 10, 21);
        final id1 = UuidV7.generate(now: () => t1, random: Random(40));
        final id2 = UuidV7.generate(now: () => t2, random: Random(41));

        contractExpectSuccess(
          await bundle.metrics.record(_makeSampleMeasurement(id1)),
          'record id1',
        );
        contractExpectSuccess(
          await bundle.metrics.record(_makeSampleMeasurement(id2)),
          'record id2',
        );

        contractExpectSuccess(
          await bundle.outbox.markSent([id1]),
          'markSent id1',
        );

        contractExpectEquals(
          contractExpectSuccess(
            await bundle.outbox.pendingCount(),
            'pendingCount after markSent',
          ),
          1,
          'remaining pending outbox count',
        );

        final remaining = contractExpectSuccess(
          await bundle.outbox.pendingBatch(
            limit: 10,
            now: t2.add(const Duration(seconds: 1)),
          ),
          'pendingBatch after markSent',
        );
        contractExpectEquals(remaining.length, 1, 'remaining batch length');
        contractExpectEquals(remaining.first.id, id2, 'only id2 remains');

        final csv = contractExpectSuccess(
          await bundle.metrics.exportCsv(),
          'exportCsv preserves sent records',
        );
        contractExpect(
          csv.contains(id1.value) && csv.contains(id2.value),
          'measurements remain exportable after outbox confirmation',
        );
      } finally {
        await disposeBundle?.call(bundle);
      }
    });

    if (createFailingBundle != null) {
      test('errors map to Failure without throwing uncaught exceptions',
          () async {
        final bundle = await createFailingBundle();
        try {
          final id = UuidV7.generate(
            now: () => DateTime.utc(2026, 12, 12, 10, 30),
            random: Random(50),
          );
          contractExpectFailure<void, Failure>(
            await bundle.metrics.record(_makeSampleMeasurement(id)),
            'failing MetricsPort.record',
          );
          contractExpectFailure<String, Failure>(
            await bundle.metrics.exportCsv(),
            'failing MetricsPort.exportCsv',
          );
          contractExpectFailure<List<OutboxEntry>, Failure>(
            await bundle.outbox.pendingBatch(limit: 5),
            'failing OutboxPort.pendingBatch',
          );
          contractExpectFailure<int, Failure>(
            await bundle.outbox.pendingCount(),
            'failing OutboxPort.pendingCount',
          );
          contractExpectFailure<void, Failure>(
            await bundle.outbox.markSent([id]),
            'failing OutboxPort.markSent',
          );
          contractExpectFailure<void, Failure>(
            await bundle.outbox.markFailed(
              id: id,
              error: 'err',
              nextRetryAt: null,
              permanent: false,
            ),
            'failing OutboxPort.markFailed',
          );
        } finally {
          await disposeBundle?.call(bundle);
        }
      });
    }
  });
}
