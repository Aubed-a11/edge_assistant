/// Shared contract test suite for [RemoteMeasurementStorePort].
library;

import 'dart:math';

import 'package:domain/src/common/failure.dart';
import 'package:domain/src/common/uuid_v7.dart';
import 'package:domain/src/entities/device_state.dart';
import 'package:domain/src/entities/measurement.dart';
import 'package:domain/src/entities/provenance.dart';
import 'package:domain/src/entities/route_decision.dart';
import 'package:domain/src/ports/remote_measurement_store_port.dart';
import 'package:domain/src/testing/contract_harness.dart';

Measurement _sampleRemoteMeasurement(UuidV7 id) => Measurement(
      id: id,
      useCase: UseCaseType.benchmark,
      provenance: Provenance.local,
      model: 'Qwen3.5-0.8B',
      quantization: 'Q4_K_M',
      threads: 4,
      firstTokenMs: 190,
      totalMs: 1400,
      generatedTokens: 16,
      tokensPerSecond: 11.4,
      network: NetworkType.wifi,
      thermal: ThermalState.normal,
      routingRule: RoutingRule.testMode,
    );

/// Runs the Liskov contract suite against any [RemoteMeasurementStorePort].
void runRemoteMeasurementStoreContractTests({
  required ContractGroupFn group,
  required ContractTestFn test,
  required Future<RemoteMeasurementStorePort> Function() createStore,
  Future<int?> Function(RemoteMeasurementStorePort store)? countStored,
  Future<RemoteMeasurementStorePort> Function()? createFailingStore,
  Future<void> Function(RemoteMeasurementStorePort store)? disposeStore,
}) {
  group('RemoteMeasurementStorePort contract', () {
    test('upsertBatch succeeds on an empty batch', () async {
      final store = await createStore();
      try {
        contractExpectSuccess(
          await store.upsertBatch(const []),
          'upsert empty batch',
        );
        if (countStored != null) {
          final count = await countStored(store);
          if (count != null) {
            contractExpectEquals(count, 0, 'stored count after empty batch');
          }
        }
      } finally {
        await disposeStore?.call(store);
      }
    });

    test('upsertBatch is strictly idempotent when replaying the same UUIDv7s',
        () async {
      final store = await createStore();
      try {
        final t1 = DateTime.utc(2026, 12, 12, 11, 0, 1);
        final t2 = DateTime.utc(2026, 12, 12, 11, 0, 2);
        final batch = [
          _sampleRemoteMeasurement(
            UuidV7.generate(now: () => t1, random: Random(71)),
          ),
          _sampleRemoteMeasurement(
            UuidV7.generate(now: () => t2, random: Random(72)),
          ),
        ];

        contractExpectSuccess(
          await store.upsertBatch(batch),
          'first upsertBatch',
        );
        contractExpectSuccess(
          await store.upsertBatch(batch),
          'replayed upsertBatch (idempotent)',
        );

        if (countStored != null) {
          final count = await countStored(store);
          if (count != null) {
            contractExpectEquals(
              count,
              batch.length,
              'idempotent row count after duplicate batch replay',
            );
          }
        }
      } finally {
        await disposeStore?.call(store);
      }
    });

    if (createFailingStore != null) {
      test('errors map to Failure without throwing uncaught exceptions',
          () async {
        final store = await createFailingStore();
        try {
          final batch = [
            _sampleRemoteMeasurement(
              UuidV7.generate(
                now: () => DateTime.utc(2026, 12, 12, 11, 5),
                random: Random(73),
              ),
            ),
          ];
          contractExpectFailure<void, Failure>(
            await store.upsertBatch(batch),
            'failing RemoteMeasurementStorePort.upsertBatch',
          );
        } finally {
          await disposeStore?.call(store);
        }
      });
    }
  });
}
