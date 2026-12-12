import 'package:application/application.dart';
import 'package:domain/domain.dart';
import 'package:domain/fakes.dart';
import 'package:test/test.dart';

void main() {
  Utterance makeUtterance(String text) => Utterance(
        id: UuidV7.generate(now: () => DateTime.utc(2026, 12, 12, 10)),
        text: text,
        timestamp: DateTime.utc(2026, 12, 12, 10),
      );

  group('AskQuestion', () {
    test('streams local answer with enableThinking always false', () async {
      final localLlm = FakeLlmPort(
        tokens: const ['Bonjour ', 'tout le monde.'],
      );
      final cloudLlm = FakeLlmPort(tokens: const ['Cloud']);
      final configPort = FakeConfigPort(
        initialConfig: const Config(llmThreads: 6),
      );
      final router = RequestRouter(
        privacyPolicy: const PrivacyPolicy(),
        configPort: configPort,
        deviceStatePort: FakeDeviceStatePort(),
      );
      final useCase = AskQuestion(
        localLlm: localLlm,
        cloudLlm: cloudLlm,
        router: router,
        configPort: configPort,
      );

      final events = await useCase
          .execute(makeUtterance("C'est quoi l'edge ?"))
          .toList();

      expect(events.whereType<AskQuestionRouted>(), hasLength(1));
      expect(events.whereType<AskQuestionToken>(), hasLength(2));
      final completed = events.whereType<AskQuestionCompleted>().single;
      expect(completed.answer.text, equals('Bonjour tout le monde.'));
      expect(completed.answer.provenance, equals(Provenance.local));
      expect(completed.answer.bytesSentToCloud, equals(0));
      expect(localLlm.lastParams?.threads, equals(6));
      expect(localLlm.lastParams?.enableThinking, isFalse);
      expect(cloudLlm.callCount, equals(0));
    });

    test(
      'US-A3: zero bytes sent to cloud on sensitive prompt even in test mode',
      () async {
      final localLlm = FakeLlmPort(tokens: const ['Réponse locale.']);
      final cloudLlm = FakeLlmPort(tokens: const ['Cloud']);
      final configPort = FakeConfigPort(
        initialConfig: const Config(
          mode: AppMode.test,
          complexityCharThreshold: 5,
        ),
      );
      final devicePort = FakeDeviceStatePort(
        initialState: const DeviceState(
          network: NetworkType.wifi,
          thermal: ThermalState.hot,
          freeRamMb: 4096,
        ),
      );
      final router = RequestRouter(
        privacyPolicy: const PrivacyPolicy(),
        configPort: configPort,
        deviceStatePort: devicePort,
      );
      final useCase = AskQuestion(
        localLlm: localLlm,
        cloudLlm: cloudLlm,
        router: router,
        configPort: configPort,
      );

      final events = await useCase
          .execute(makeUtterance('Envoie un mail à alice@example.com'))
          .toList();

      final completed = events.whereType<AskQuestionCompleted>().single;
      expect(completed.answer.provenance, equals(Provenance.local));
      expect(completed.answer.routeDecision.isPrivacyProtected, isTrue);
      expect(completed.answer.bytesSentToCloud, equals(0));
      expect(cloudLlm.callCount, equals(0));
      expect(cloudLlm.bytesReceived, equals(0));
    });

    test('routes to cloud on warm device and sequentially to both in test mode',
        () async {
      final localLlm = FakeLlmPort(tokens: const ['Local']);
      final cloudLlm = FakeLlmPort(
        tokens: const ['Cloud ', 'answer.'],
        serverDurationMs: 45,
      );
      final configPort = FakeConfigPort();
      final devicePort = FakeDeviceStatePort(
        initialState: const DeviceState(
          network: NetworkType.wifi,
          thermal: ThermalState.warm,
          freeRamMb: 4096,
        ),
      );
      final router = RequestRouter(
        privacyPolicy: const PrivacyPolicy(),
        configPort: configPort,
        deviceStatePort: devicePort,
      );
      final useCase = AskQuestion(
        localLlm: localLlm,
        cloudLlm: cloudLlm,
        router: router,
        configPort: configPort,
      );

      final cloudEvents = await useCase
          .execute(makeUtterance("C'est quoi l'edge ?"))
          .toList();
      final cloudDone = cloudEvents.whereType<AskQuestionCompleted>().single;
      expect(cloudDone.answer.provenance, equals(Provenance.cloud));
      expect(cloudDone.answer.serverDurationMs, equals(45));
      expect(cloudDone.answer.bytesSentToCloud, greaterThan(0));

      configPort.config = const Config(mode: AppMode.test);
      final bothEvents = await useCase
          .execute(makeUtterance("C'est quoi l'edge ?"))
          .toList();
      final answers =
          bothEvents.whereType<AskQuestionCompleted>().map((e) => e.answer);
      expect(
        answers.map((a) => a.provenance),
        equals([Provenance.local, Provenance.cloud]),
      );
    });

    test('US-A6: cancels mid-stream via CancelToken and validates empty input',
        () async {
      final localLlm = FakeLlmPort(
        tokens: const ['un ', 'deux ', 'trois ', 'quatre'],
        tokenDelay: const Duration(milliseconds: 20),
      );
      final configPort = FakeConfigPort();
      final router = RequestRouter(
        privacyPolicy: const PrivacyPolicy(),
        configPort: configPort,
        deviceStatePort: FakeDeviceStatePort(),
      );
      final useCase = AskQuestion(
        localLlm: localLlm,
        router: router,
        configPort: configPort,
      );

      final emptyEvents = await useCase.execute(makeUtterance('   ')).toList();
      expect(
        (emptyEvents.single as AskQuestionFailed).failure,
        isA<ValidationFailure>(),
      );

      final cancelToken = CancelToken();
      final collected = <AskQuestionEvent>[];
      await for (final event in useCase.execute(
        makeUtterance('Explique ?'),
        cancelToken: cancelToken,
      )) {
        collected.add(event);
        if (event is AskQuestionToken) {
          cancelToken.cancel();
        }
      }

      expect(collected.whereType<AskQuestionCompleted>(), isEmpty);
      expect(
        collected.whereType<AskQuestionFailed>().single.failure,
        isA<CancelledFailure>(),
      );
    });
  });
}
