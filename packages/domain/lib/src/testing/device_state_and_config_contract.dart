/// Shared contract test suites for [DeviceStatePort] and [ConfigPort].
library;

import 'package:domain/src/common/failure.dart';
import 'package:domain/src/entities/device_state.dart';
import 'package:domain/src/ports/config_port.dart';
import 'package:domain/src/ports/device_state_port.dart';
import 'package:domain/src/testing/contract_harness.dart';

/// Runs the Liskov contract suite against any [DeviceStatePort] adapter.
void runDeviceStatePortContractTests({
  required ContractGroupFn group,
  required ContractTestFn test,
  required Future<DeviceStatePort> Function() createPort,
  Future<void> Function(DeviceStatePort port)? emitSampleState,
  Future<DeviceStatePort> Function()? createFailingPort,
  Future<void> Function(DeviceStatePort port)? disposePort,
}) {
  group('DeviceStatePort contract', () {
    test('current returns a valid DeviceState with non-negative RAM', () async {
      final port = await createPort();
      try {
        final state = contractExpectSuccess(
          await port.current(),
          'deviceState.current',
        );
        contractExpect(
          state.freeRamMb >= 0,
          'DeviceState.freeRamMb must be >= 0',
        );
      } finally {
        await disposePort?.call(port);
      }
    });

    test('states stream can be subscribed and cancelled cleanly', () async {
      final port = await createPort();
      final emitted = <DeviceState>[];
      final sub = port.states().listen(emitted.add);
      try {
        await emitSampleState?.call(port);
        await Future<void>.delayed(const Duration(milliseconds: 10));
        for (final snapshot in emitted) {
          contractExpect(
            snapshot.freeRamMb >= 0,
            'Emitted DeviceState.freeRamMb must be >= 0',
          );
        }
      } finally {
        await sub.cancel();
        await disposePort?.call(port);
      }
    });

    if (createFailingPort != null) {
      test('errors map to Failure without throwing uncaught exceptions',
          () async {
        final port = await createFailingPort();
        try {
          contractExpectFailure<DeviceState, Failure>(
            await port.current(),
            'failing DeviceStatePort',
          );
        } finally {
          await disposePort?.call(port);
        }
      });
    }
  });
}

/// Runs the Liskov contract suite against any [ConfigPort] adapter.
void runConfigPortContractTests({
  required ContractGroupFn group,
  required ContractTestFn test,
  required Future<ConfigPort> Function() createPort,
  Future<ConfigPort> Function()? createFailingPort,
}) {
  group('ConfigPort contract', () {
    test('current returns positive engine threads and routing thresholds',
        () async {
      final port = await createPort();
      final config = contractExpectSuccess(
        await port.current(),
        'config.current',
      );
      contractExpect(
        config.llmThreads > 0,
        'Config.llmThreads must be positive',
      );
      contractExpect(
        config.llmContextSize > 0,
        'Config.llmContextSize must be positive',
      );
      contractExpect(
        config.llmMaxTokens > 0,
        'Config.llmMaxTokens must be positive',
      );
      contractExpect(
        config.llmNumGpuLayers >= 0,
        'Config.llmNumGpuLayers must be >= 0',
      );
      contractExpect(
        config.complexityCharThreshold > 0,
        'Config.complexityCharThreshold must be positive',
      );
      contractExpect(
        config.complexityWordThreshold > 0,
        'Config.complexityWordThreshold must be positive',
      );
      contractExpect(
        config.localModelName.trim().isNotEmpty,
        'Config.localModelName must not be empty',
      );
    });

    if (createFailingPort != null) {
      test('errors map to Failure without throwing uncaught exceptions',
          () async {
        final port = await createFailingPort();
        contractExpectFailure<Object, Failure>(
          await port.current(),
          'failing ConfigPort',
        );
      });
    }
  });
}
