import 'dart:async';

import 'package:adapters/adapters.dart';
import 'package:domain/domain.dart';
import 'package:domain/fakes.dart';
import 'package:edge_assistant/src/decorators/cached_llm_port.dart';
import 'package:edge_assistant/src/decorators/circuit_aware_device_state_port.dart';
import 'package:edge_assistant/src/decorators/circuit_breaker_llm_port.dart';
import 'package:edge_assistant/src/decorators/fallback_llm_port.dart';
import 'package:edge_assistant/src/decorators/metered_llm_port.dart';
import 'package:flutter_test/flutter_test.dart';

class _ScriptedCloudPort implements LlmPort {
  final List<Stream<Result<Token>> Function()> behaviors = [];
  int callCount = 0;

  @override
  bool get isLoaded => true;

  @override
  Future<Result<void>> preload() async => const Success(null);

  @override
  Stream<Result<Token>> generate(
    Prompt prompt,
    GenerationParams params,
    CancelToken cancelToken,
  ) {
    final idx = callCount++;
    final fn = behaviors[idx < behaviors.length ? idx : behaviors.length - 1];
    return fn();
  }
}

class _SlowMetrics implements MetricsPort {
  new(this.delay);

  final Duration delay;
  final List<Measurement> recorded = [];

  @override
  Future<Result<void>> record(Measurement measurement) async {
    await Future<void>.delayed(delay);
    recorded.add(measurement);
    return const Success(null);
  }

  @override
  Future<Result<String>> exportCsv() async => const Success('');
}

void main() {
  const prompt = Prompt(systemPrompt: 'Sys', userMessage: 'Question cloud');
  const params = GenerationParams(
    maxTokens: 64,
    contextSize: 2048,
    threads: 4,
    temperature: 0.1,
  );

  group('CircuitBreakerLlmPort', () {
    test(
      'opens after threshold failures, fast-fails & recovers after cooldown',
      () async {
      var now = DateTime.utc(2026, 12, 12, 10);
      final delegate = _ScriptedCloudPort()
        ..behaviors.addAll([
          () => Stream.value(
                const Err(NetworkFailure(message: 'timeout 1')),
              ),
          () => Stream.value(
                const Err(NetworkFailure(message: 'timeout 2')),
              ),
          () => Stream.value(
                const Err(NetworkFailure(message: 'timeout 3')),
              ),
          () => Stream.value(
                const Success(
                  Token(
                    text: 'Reprise cloud.',
                    index: 0,
                    isFinal: true,
                    serverDurationMs: 40,
                  ),
                ),
              ),
        ]);

      final breaker = CircuitBreakerLlmPort(
        delegate: delegate,
        now: () => now,
      );
      addTearDown(breaker.dispose);

      final openEvents = <bool>[];
      final sub = breaker.openChanges.listen(openEvents.add);
      addTearDown(sub.cancel);

      for (var i = 0; i < 3; i++) {
        final ev = await breaker
            .generate(prompt, params, CancelToken())
            .toList();
        expect(ev.single.failureOrNull, isA<NetworkFailure>());
      }
      expect(breaker.state, equals(CircuitState.open));
      expect(breaker.isOpen, isTrue);

      // While open, fast-fails without invoking delegate.
      final blocked = await breaker
          .generate(prompt, params, CancelToken())
          .toList();
      expect(blocked.single.failureOrNull, isA<CircuitOpenFailure>());
      expect(delegate.callCount, equals(3));

      // Cancel and privacy errors must NEVER count toward circuit opening.
      now = now.add(const Duration(seconds: 61));
      expect(breaker.state, equals(CircuitState.halfOpen));
      final probe = await breaker
          .generate(prompt, params, CancelToken())
          .toList();
      expect(probe.single.valueOrNull?.text, equals('Reprise cloud.'));
      expect(breaker.state, equals(CircuitState.closed));
      expect(breaker.isOpen, isFalse);

      await Future<void>.delayed(Duration.zero);
      expect(openEvents, equals([true, false]));
    });

    test('ignores CancelledFailure without tripping circuit', () async {
      final delegate = _ScriptedCloudPort()
        ..behaviors.add(
          () => Stream.value(const Err(CancelledFailure())),
        );
      final breaker = CircuitBreakerLlmPort(
        delegate: delegate,
        failureThreshold: 1,
      );
      addTearDown(breaker.dispose);

      final res = await breaker
          .generate(prompt, params, CancelToken())
          .toList();
      expect(res.single.failureOrNull, isA<CancelledFailure>());
      expect(breaker.isOpen, isFalse);
      expect(breaker.consecutiveFailures, equals(0));
    });
  });

  group('FallbackLlmPort & CircuitAwareDeviceStatePort', () {
    test(
      'handles mid-stream socket cut seamlessly via local fallback without '
      'falling back on cancellation or privacy errors',
      () async {
      final primary = _ScriptedCloudPort()
        ..behaviors.add(() async* {
          yield const Success(
            Token(text: 'Début nuage ', index: 0, serverDurationMs: 22),
          );
          yield const Err(NetworkFailure(message: 'Coupure réseau 4G'));
        });
      final local = FakeLlmPort(
        tokens: const ['Réponse ', 'locale ', 'complète.'],
      );
      final fallback = FallbackLlmPort(primary: primary, fallback: local);

      final events = await fallback
          .generate(prompt, params, CancelToken())
          .toList();
      final fallbackTokens = events
          .where((e) => e.valueOrNull?.provenance == Provenance.fallback)
          .map((e) => e.valueOrNull!)
          .toList();
      expect(fallbackTokens, hasLength(3));
      expect(
        fallbackTokens.map((t) => t.text).join(),
        equals('Réponse locale complète.'),
      );
      expect(fallbackTokens.map((t) => t.index), equals([0, 1, 2]));
      expect(events.any((e) => e.isFailure), isFalse);

      // Privacy and cancel failures propagate directly without local fallback.
      final blockedPrimary = _ScriptedCloudPort()
        ..behaviors.add(
          () => Stream.value(
            const Err(PrivacyViolationFailure(message: 'privé')),
          ),
        );
      final fb2 = FallbackLlmPort(primary: blockedPrimary, fallback: local);
      final privRes = await fb2
          .generate(prompt, params, CancelToken())
          .toList();
      expect(privRes.single.failureOrNull, isA<PrivacyViolationFailure>());
    });

    test(
      'full section 3.5 cloud stack skips cache write on fallback and '
      'isolates stopwatch from slow Drift metrics',
      () async {
      final db = EdgeAssistantDatabase.forTesting();
      final cache = DriftCacheAdapter(db);
      // Warm up in-memory SQLite table creation prior to timing inference.
      await cache.read('warmup_key');
      final slowMetrics = _SlowMetrics(const Duration(milliseconds: 300));
      addTearDown(db.close);

      final rawCloud = _ScriptedCloudPort()
        ..behaviors.addAll([
          // Call 1: cloud cuts mid-stream -> local fallback runs cleanly.
          () async* {
            yield const Success(Token(text: 'Cloud cut ', index: 0));
            yield const Err(NetworkFailure(message: 'TCP drop'));
          },
          // Call 2: cloud recovers -> hits server, writes cloud cache.
          () => Stream.value(
                const Success(
                  Token(
                    text: 'Succès cloud F16.',
                    index: 0,
                    isFinal: true,
                    serverDurationMs: 44,
                  ),
                ),
              ),
        ]);

      final breaker = CircuitBreakerLlmPort(delegate: rawCloud);
      addTearDown(breaker.dispose);
      final baseState = FakeDeviceStatePort(
        initialState: const DeviceState(
          network: NetworkType.wifi,
          thermal: ThermalState.warm,
          freeRamMb: 4096,
        ),
      );
      addTearDown(baseState.dispose);

      final awareState = CircuitAwareDeviceStatePort(
        delegate: baseState,
        isCircuitOpen: () => breaker.isOpen,
        circuitOpenChanges: breaker.openChanges,
      );

      final meteredCloud = MeteredLlmPort(
        delegate: CachedLlmPort(
          delegate: FallbackLlmPort(
            primary: breaker,
            fallback: FakeLlmPort(tokens: const ['Repli ', 'sûr.']),
          ),
          cachePort: cache,
          configPort: FakeConfigPort(),
          provenance: Provenance.cloud,
        ),
        metricsPort: slowMetrics,
        deviceStatePort: awareState,
        configPort: FakeConfigPort(),
        provenance: Provenance.cloud,
      );

      // 1) Mid-stream drop -> fallback measurement recorded, NOT cached.
      await meteredCloud.generate(prompt, params, CancelToken()).drain<void>();
      expect(slowMetrics.recorded, hasLength(1));
      expect(
        slowMetrics.recorded.first.provenance,
        equals(Provenance.fallback),
      );
      expect(slowMetrics.recorded.first.serverDurationMs, isNull);
      expect(slowMetrics.recorded.first.totalMs, lessThan(150));

      // 2) Next call hits real cloud (fallback was not cached under cloud).
      await meteredCloud.generate(prompt, params, CancelToken()).drain<void>();
      expect(rawCloud.callCount, equals(2));
      expect(slowMetrics.recorded, hasLength(2));
      expect(slowMetrics.recorded.last.provenance, equals(Provenance.cloud));
      expect(slowMetrics.recorded.last.serverDurationMs, equals(44));

      // 3) Third call hits cloud cache directly without calling rawCloud.
      final cachedOut = await meteredCloud
          .generate(prompt, params, CancelToken())
          .toList();
      expect(rawCloud.callCount, equals(2));
      expect(
        cachedOut.single.valueOrNull?.text,
        equals('Succès cloud F16.'),
      );
    });
  });
}
