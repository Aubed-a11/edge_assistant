import 'dart:typed_data';

import 'package:domain/contract_tests.dart';
import 'package:domain/domain.dart';
import 'package:domain/fakes.dart';
import 'package:test/test.dart';

void main() {
  runLlmPortContractTests(
    group: group,
    test: test,
    createUnloadedPort: () async => FakeLlmPort(loaded: false),
    createReadyPort: () async => FakeLlmPort(),
    createSlowCancellablePort: () async => FakeLlmPort(
      tokenDelay: const Duration(milliseconds: 20),
    ),
    createFailingPort: () async => FakeLlmPort(
      forcedFailure: const InferenceFailure(message: 'forced failure'),
    ),
  );

  runSpeechToTextPortContractTests(
    group: group,
    test: test,
    createPort: () async => FakeSpeechToTextPort(
      scriptedTranscripts: const [
        Transcript(text: 'Bonjour', isFinal: false),
        Transcript(text: 'Bonjour assistant', isFinal: true),
      ],
    ),
    createStreamingPort: () async => FakeSpeechToTextPort(
      chunkDelay: const Duration(milliseconds: 50),
      scriptedTranscripts: const [
        Transcript(text: 'Un', isFinal: false),
        Transcript(text: 'Deux', isFinal: true),
      ],
    ),
    createFailingPort: () async => FakeSpeechToTextPort(
      forcedFailure: const PermissionFailure(message: 'mic denied'),
    ),
  );

  runTextToSpeechPortContractTests(
    group: group,
    test: test,
    createPort: () async => FakeTextToSpeechPort(),
    createFailingPort: () async => FakeTextToSpeechPort(
      forcedFailure: const InferenceFailure(message: 'tts failure'),
    ),
  );

  runPhoneActionPortContractTests(
    group: group,
    test: test,
    createPort: () async => FakePhoneActionPort(),
    createRestrictedPort: () async => FakePhoneActionPort(
      supportedCommands: const {CommandType.openWifiSettings},
    ),
    createFailingPort: () async => FakePhoneActionPort(
      forcedFailure: const PermissionFailure(message: 'intent denied'),
    ),
  );

  runIntentClassifierPortContractTests(
    group: group,
    test: test,
    createPort: () async => FakeIntentClassifierPort(),
    createFailingPort: () async => FakeIntentClassifierPort(
      forcedFailure: const UnexpectedFailure(message: 'classifier failure'),
    ),
  );

  runVisionPortContractTests(
    group: group,
    test: test,
    createUnloadedPort: () async => FakeVisionPort(loaded: false),
    createReadyPort: () async => FakeVisionPort(),
    sampleImage: () => ImageBytes(bytes: Uint8List.fromList([1, 2, 3, 4])),
    maxLatencyMs: 200,
    createFailingPort: () async => FakeVisionPort(
      forcedFailure: const InferenceFailure(message: 'vision error'),
    ),
  );

  runDeviceStatePortContractTests(
    group: group,
    test: test,
    createPort: () async => FakeDeviceStatePort(),
    emitSampleState: (port) async {
      (port as FakeDeviceStatePort).emit(
        const DeviceState(
          network: NetworkType.cellular,
          thermal: ThermalState.warm,
          freeRamMb: 2048,
        ),
      );
    },
    createFailingPort: () async => FakeDeviceStatePort(
      forcedFailure: const UnexpectedFailure(message: 'sensor unavailable'),
    ),
    disposePort: (port) => (port as FakeDeviceStatePort).dispose(),
  );

  runConfigPortContractTests(
    group: group,
    test: test,
    createPort: () async => FakeConfigPort(),
    createFailingPort: () async => FakeConfigPort(
      forcedFailure: const StorageFailure(message: 'config unreadable'),
    ),
  );

  runCachePortContractTests(
    group: group,
    test: test,
    createPort: () async => FakeCachePort(),
    createFailingPort: () async => FakeCachePort(
      forcedFailure: const StorageFailure(message: 'cache unavailable'),
    ),
  );

  runMetricsAndOutboxContractTests(
    group: group,
    test: test,
    createBundle: () async {
      final outbox = FakeOutboxPort();
      final metrics = FakeMetricsPort(outbox: outbox);
      return (metrics: metrics, outbox: outbox);
    },
    createFailingBundle: () async => (
      metrics: FakeMetricsPort(
        forcedFailure: const StorageFailure(message: 'metrics write failed'),
      ),
      outbox: FakeOutboxPort(
        forcedFailure: const StorageFailure(message: 'outbox failed'),
      ),
    ),
  );

  runRemoteMeasurementStoreContractTests(
    group: group,
    test: test,
    createStore: () async => FakeRemoteMeasurementStorePort(),
    countStored: (store) async =>
        (store as FakeRemoteMeasurementStorePort).storedById.length,
    createFailingStore: () async => FakeRemoteMeasurementStorePort(
      forcedFailure: const NetworkFailure(message: 'remote unreachable'),
    ),
  );
}
