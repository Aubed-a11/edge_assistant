import 'dart:typed_data';

import 'package:domain/domain.dart';
import 'package:domain/fakes.dart';
import 'package:test/test.dart';

void main() {
  group('Fake adapters', () {
    test('FakeWakeWordPort emits events and respects forcedFailure', () async {
      final port = FakeWakeWordPort();
      final events = <Result<WakeEvent>>[];
      final sub = port.events().listen(events.add);

      expect((await port.start()).isSuccess, isTrue);
      expect(port.isListening, isTrue);
      port
        ..emit(WakeEvent(timestamp: DateTime.utc(2026), keyword: 'hey'))
        ..emitFailure(const PermissionFailure(message: 'denied'));
      expect((await port.stop()).isSuccess, isTrue);
      expect(port.isListening, isFalse);

      await Future<void>.delayed(Duration.zero);
      expect(events, hasLength(2));

      port.forcedFailure = const PermissionFailure(message: 'blocked');
      expect((await port.start()).isFailure, isTrue);
      expect((await port.stop()).isFailure, isTrue);

      await sub.cancel();
      await port.dispose();
    });

    test(
      'FakeSpeechToTextPort streams transcripts with delay and stops cleanly',
      () async {
      final port = FakeSpeechToTextPort(
        scriptedTranscripts: const [
          Transcript(text: 'bon', isFinal: false),
          Transcript(text: 'bonjour', isFinal: true),
        ],
        chunkDelay: const Duration(milliseconds: 1),
      );
      final list = await port.listen().toList();
      expect(list, hasLength(2));
      expect((await port.stop()).isSuccess, isTrue);
      expect(port.stopCount, equals(1));

      port.forcedFailure = const PermissionFailure(message: 'no mic');
      final errList = await port.listen().toList();
      expect(errList.single.isFailure, isTrue);
      expect((await port.stop()).isFailure, isTrue);
    });

    test('FakeIntentClassifierPort classifies commands and questions',
        () async {
      final classifier = FakeIntentClassifierPort(
        customCommands: {
          'custom cmd': const Command(
            type: CommandType.openWifiSettings,
            rawText: 'custom cmd',
          ),
        },
      );

      expect((await classifier.classify('   ')).valueOrNull, isNull);
      expect(
        (await classifier.classify('custom cmd')).valueOrNull?.command?.type,
        equals(CommandType.openWifiSettings),
      );
      expect(
        (await classifier.classify('Ouvre le Wi-Fi'))
            .valueOrNull
            ?.command
            ?.type,
        equals(CommandType.openWifiSettings),
      );
      final alarm = await classifier.classify('Mets une alarme à 7h30');
      expect(alarm.valueOrNull?.command?.type, equals(CommandType.setAlarm));
      expect(alarm.valueOrNull?.command?.parameters['hour'], equals('7'));
      expect(alarm.valueOrNull?.command?.parameters['minute'], equals('30'));

      final open = await classifier.classify('Ouvre WhatsApp');
      expect(open.valueOrNull?.command?.type, equals(CommandType.openApp));
      expect(
        open.valueOrNull?.command?.parameters['appName'],
        equals('whatsapp'),
      );

      final question = await classifier.classify("C'est quoi Dart ?");
      expect(question.valueOrNull?.kind, equals(IntentKind.question));

      classifier.forcedFailure = const InferenceFailure(message: 'fail');
      expect((await classifier.classify('Ouvre WhatsApp')).isFailure, isTrue);
    });

    test('FakeLlmPort supports preload, streaming, cancellation, and errors',
        () async {
      final llm = FakeLlmPort(loaded: false, serverDurationMs: 25);
      const prompt = Prompt(systemPrompt: 'sys', userMessage: 'hello');
      const params = GenerationParams(
        maxTokens: 2,
        contextSize: 2048,
        threads: 4,
      );

      final notLoaded =
          await llm.generate(prompt, params, CancelToken()).toList();
      expect(notLoaded.single.failureOrNull, isA<ModelNotReadyFailure>());

      expect((await llm.preload()).isSuccess, isTrue);
      expect(llm.isLoaded, isTrue);

      final ok = await llm.generate(prompt, params, CancelToken()).toList();
      expect(ok, hasLength(2));
      expect(ok.last.valueOrNull?.isFinal, isTrue);
      expect(ok.last.valueOrNull?.serverDurationMs, equals(25));
      expect(llm.callCount, equals(2));
      expect(llm.bytesReceived, greaterThan(0));
      expect(llm.lastPrompt, equals(prompt));
      expect(llm.lastParams, equals(params));

      final cancelled = CancelToken()..cancel();
      final cancelRes = await llm.generate(prompt, params, cancelled).toList();
      expect(cancelRes.single.failureOrNull, isA<CancelledFailure>());

      final delayedLlm = FakeLlmPort(
        tokens: const ['a', 'b', 'c'],
        tokenDelay: const Duration(milliseconds: 30),
      );
      final midToken = CancelToken();
      final midCollected = <Result<Token>>[];
      await for (final item in delayedLlm.generate(prompt, params, midToken)) {
        midCollected.add(item);
        if (item.isSuccess) midToken.cancel();
      }
      expect(midCollected.last.failureOrNull, isA<CancelledFailure>());

      llm.forcedFailure = const NetworkFailure(message: 'offline');
      expect((await llm.preload()).isFailure, isTrue);
      final errRes = await llm.generate(prompt, params, CancelToken()).toList();
      expect(errRes.single.failureOrNull, isA<NetworkFailure>());
    });

    test('FakeTextToSpeechPort and FakePhoneActionPort track invocations',
        () async {
      final tts = FakeTextToSpeechPort();
      expect((await tts.speak('Bonjour.')).isSuccess, isTrue);
      expect((await tts.stop()).isSuccess, isTrue);
      expect(tts.spokenSentences, equals(['Bonjour.']));
      expect(tts.stopCount, equals(1));
      tts.forcedFailure = const InferenceFailure(message: 'tts err');
      expect((await tts.speak('x')).isFailure, isTrue);
      expect((await tts.stop()).isFailure, isTrue);

      final allPhone = FakePhoneActionPort();
      expect(
        (await allPhone.execute(
          const Command(type: CommandType.setAlarm, rawText: 'alarme'),
        ))
            .isSuccess,
        isTrue,
      );
      expect(
        (await allPhone.execute(
          const Command(type: CommandType.openWifiSettings, rawText: 'wifi'),
        ))
            .isSuccess,
        isTrue,
      );

      final phone = FakePhoneActionPort(
        supportedCommands: const {CommandType.openApp},
      );
      final ok = await phone.execute(
        const Command(
          type: CommandType.openApp,
          rawText: 'ouvre WhatsApp',
          parameters: {'appName': 'WhatsApp'},
        ),
      );
      expect(ok.isSuccess, isTrue);
      expect(phone.executedCommands, hasLength(1));

      final unsupported = await phone.execute(
        const Command(type: CommandType.setAlarm, rawText: 'alarme'),
      );
      expect(unsupported.failureOrNull, isA<UnsupportedCommandFailure>());

      phone.forcedFailure = const PermissionFailure(message: 'denied');
      expect(
        (await phone.execute(
          const Command(type: CommandType.openApp, rawText: 'x'),
        ))
            .isFailure,
        isTrue,
      );
    });

    test('FakeVisionPort validates input, loaded state, and forcedFailure',
        () async {
      final vision = FakeVisionPort(loaded: false);
      final validImg = ImageBytes(bytes: Uint8List.fromList([1, 2, 3]));
      final emptyImg = ImageBytes(bytes: Uint8List(0));

      expect(
        (await vision.classify(emptyImg)).failureOrNull,
        isA<ValidationFailure>(),
      );
      expect(
        (await vision.classify(validImg)).failureOrNull,
        isA<ModelNotReadyFailure>(),
      );
      expect((await vision.preload()).isSuccess, isTrue);
      expect((await vision.classify(validImg)).isSuccess, isTrue);
      expect(vision.callCount, equals(3));

      vision.forcedFailure = const InferenceFailure(message: 'tflite');
      expect((await vision.preload()).isFailure, isTrue);
      expect((await vision.classify(validImg)).isFailure, isTrue);
    });

    test('FakeCachePort, FakeMetricsPort, FakeOutboxPort, FakeRemoteStore',
        () async {
      final cache = FakeCachePort();
      expect((await cache.write('k', 'v')).isSuccess, isTrue);
      expect((await cache.read('k')).valueOrNull, equals('v'));
      expect(cache.entries['k'], equals('v'));
      expect((await cache.invalidate('k')).isSuccess, isTrue);
      expect((await cache.read('k')).valueOrNull, isNull);
      await cache.write('k2', 'v2');
      await cache.clear();
      expect(cache.entries, isEmpty);
      cache.forcedFailure = const StorageFailure(message: 'cache err');
      expect((await cache.read('k')).isFailure, isTrue);
      expect((await cache.write('k', 'v')).isFailure, isTrue);
      expect((await cache.invalidate('k')).isFailure, isTrue);
      expect((await cache.clear()).isFailure, isTrue);

      final t0 = DateTime.utc(2026, 12, 12, 9);
      final m = Measurement(
        id: UuidV7.generate(now: () => t0),
        useCase: UseCaseType.askQuestion,
        provenance: Provenance.local,
        model: 'Qwen3.5-0.8B',
        quantization: 'Q4_K_M',
        threads: 4,
        firstTokenMs: 100,
        totalMs: 500,
        generatedTokens: 10,
        tokensPerSecond: 25,
        network: NetworkType.wifi,
        thermal: ThermalState.normal,
        routingRule: RoutingRule.defaultLocal,
      );

      final outbox = FakeOutboxPort();
      final metrics = FakeMetricsPort(outbox: outbox);
      expect((await metrics.record(m)).isSuccess, isTrue);
      expect(metrics.recorded, hasLength(1));
      final csv = (await metrics.exportCsv()).valueOrNull!;
      expect(csv, contains(m.id.value));
      expect((await outbox.pendingCount()).valueOrNull, equals(1));

      expect((await outbox.pendingBatch(limit: 0)).isFailure, isTrue);
      final batch =
          (await outbox.pendingBatch(limit: 10, now: t0)).valueOrNull!;
      expect(batch, hasLength(1));

      await outbox.markFailed(
        id: m.id,
        error: 'timeout',
        nextRetryAt: t0.add(const Duration(seconds: 30)),
        permanent: false,
      );
      expect(
        (await outbox.pendingBatch(limit: 10, now: t0)).valueOrNull,
        isEmpty,
      );
      expect(
        (await outbox.pendingBatch(
          limit: 10,
          now: t0.add(const Duration(seconds: 31)),
        ))
            .valueOrNull,
        hasLength(1),
      );

      final remote = FakeRemoteMeasurementStorePort(failNextBatch: true);
      expect((await remote.upsertBatch([m])).isFailure, isTrue);
      expect((await remote.upsertBatch([m])).isSuccess, isTrue);
      expect((await remote.upsertBatch([m])).isSuccess, isTrue);
      expect(remote.storedById, hasLength(1));
      expect(remote.upsertCallCount, equals(3));

      await outbox.markSent([m.id]);
      expect((await outbox.pendingCount()).valueOrNull, equals(0));

      metrics.forcedFailure = const StorageFailure(message: 'metrics err');
      expect((await metrics.record(m)).isFailure, isTrue);
      expect((await metrics.exportCsv()).isFailure, isTrue);

      outbox.forcedFailure = const StorageFailure(message: 'outbox err');
      expect((await outbox.pendingBatch(limit: 10)).isFailure, isTrue);
      expect((await outbox.markSent([m.id])).isFailure, isTrue);
      expect(
        (await outbox.markFailed(
          id: m.id,
          error: 'err',
          nextRetryAt: null,
          permanent: true,
        ))
            .isFailure,
        isTrue,
      );
      expect((await outbox.pendingCount()).isFailure, isTrue);
    });

    test('FakeDeviceStatePort and FakeConfigPort support state updates',
        () async {
      final device = FakeDeviceStatePort();
      final emitted = <DeviceState>[];
      final sub = device.states().listen(emitted.add);

      const warm = DeviceState(
        network: NetworkType.cellular,
        thermal: ThermalState.warm,
        freeRamMb: 2048,
      );
      device.emit(warm);
      expect((await device.current()).valueOrNull, equals(warm));
      await Future<void>.delayed(Duration.zero);
      expect(emitted, equals([warm]));

      device.forcedFailure = const StorageFailure(message: 'sensor err');
      expect((await device.current()).isFailure, isTrue);
      await sub.cancel();
      await device.dispose();

      final cfgPort = FakeConfigPort()..config = const Config(llmThreads: 8);
      expect((await cfgPort.current()).valueOrNull?.llmThreads, equals(8));
      cfgPort.forcedFailure = const StorageFailure(message: 'cfg err');
      expect((await cfgPort.current()).isFailure, isTrue);
    });
  });
}
