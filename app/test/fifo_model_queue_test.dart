import 'dart:async';
import 'dart:typed_data';

import 'package:domain/domain.dart';
import 'package:edge_assistant/src/scheduling/fifo_model_queue.dart';
import 'package:flutter_test/flutter_test.dart';

class _TrackingLlmPort implements LlmPort {
  new({required this.log, required this.onActiveDelta});

  final List<String> log;
  final void Function(int delta) onActiveDelta;
  bool _loaded = false;

  @override
  bool get isLoaded => _loaded;

  @override
  Future<Result<void>> preload() async {
    log.add('llm:preload:start');
    onActiveDelta(1);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    onActiveDelta(-1);
    _loaded = true;
    log.add('llm:preload:end');
    return const Success(null);
  }

  @override
  Stream<Result<Token>> generate(
    Prompt prompt,
    GenerationParams params,
    CancelToken cancelToken,
  ) async* {
    log.add('llm:generate:start');
    onActiveDelta(1);
    try {
      await Future<void>.delayed(const Duration(milliseconds: 15));
      if (cancelToken.isCancelled) {
        yield const Err(CancelledFailure());
        return;
      }
      yield const Success(Token(text: 'réponse', index: 0, isFinal: true));
    } finally {
      onActiveDelta(-1);
      log.add('llm:generate:end');
    }
  }
}

class _TrackingVisionPort implements VisionPort {
  new({required this.log, required this.onActiveDelta});

  final List<String> log;
  final void Function(int delta) onActiveDelta;
  bool _loaded = false;

  @override
  bool get isLoaded => _loaded;

  @override
  Future<Result<void>> preload() async {
    log.add('vision:preload:start');
    onActiveDelta(1);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    onActiveDelta(-1);
    _loaded = true;
    log.add('vision:preload:end');
    return const Success(null);
  }

  @override
  Future<Result<ImageLabel>> classify(ImageBytes image) async {
    log.add('vision:classify:start');
    onActiveDelta(1);
    try {
      await Future<void>.delayed(const Duration(milliseconds: 15));
      return const Success(
        ImageLabel(
          label: 'clavier',
          confidence: 0.91,
          provenance: Provenance.local,
          latencyMs: 15,
          modelName: 'EfficientNet-Lite0',
        ),
      );
    } finally {
      onActiveDelta(-1);
      log.add('vision:classify:end');
    }
  }
}

void main() {
  test('FifoModelQueue serializes LLM and Vision strictly one at a time',
      () async {
    final queue = FifoModelQueue();
    final events = <String>[];
    var active = 0;
    var maxConcurrent = 0;

    void trackActive(int delta) {
      active += delta;
      if (active > maxConcurrent) {
        maxConcurrent = active;
      }
    }

    final llm = QueuedLlmPort(
      delegate: _TrackingLlmPort(log: events, onActiveDelta: trackActive),
      queue: queue,
    );
    final vision = QueuedVisionPort(
      delegate: _TrackingVisionPort(log: events, onActiveDelta: trackActive),
      queue: queue,
    );

    await llm.preload();
    await vision.preload();
    events.clear();

    final llmFuture = llm
        .generate(
          const Prompt(systemPrompt: 's', userMessage: 'u'),
          const GenerationParams(
            maxTokens: 8,
            contextSize: 512,
            threads: 2,
          ),
          CancelToken(),
        )
        .toList();
    final visionFuture = vision.classify(
      ImageBytes(bytes: Uint8List.fromList([1, 2, 3])),
    );

    await Future.wait([llmFuture, visionFuture]);

    expect(maxConcurrent, equals(1));
    expect(
      events,
      equals([
        'llm:generate:start',
        'llm:generate:end',
        'vision:classify:start',
        'vision:classify:end',
      ]),
    );
    expect(queue.isBusy, isFalse);
  });

  test('FifoModelQueue cancels queued waiter immediately without blocking next',
      () async {
    final queue = FifoModelQueue();
    final events = <String>[];
    final llm = QueuedLlmPort(
      delegate: _TrackingLlmPort(log: events, onActiveDelta: (_) {}),
      queue: queue,
    );
    await llm.preload();

    final slowFuture = llm
        .generate(
          const Prompt(systemPrompt: 's', userMessage: 'first'),
          const GenerationParams(
            maxTokens: 8,
            contextSize: 512,
            threads: 2,
          ),
          CancelToken(),
        )
        .toList();

    final queuedToken = CancelToken();
    final queuedFuture = llm
        .generate(
          const Prompt(systemPrompt: 's', userMessage: 'cancelled-in-queue'),
          const GenerationParams(
            maxTokens: 8,
            contextSize: 512,
            threads: 2,
          ),
          queuedToken,
        )
        .toList();

    await Future<void>.delayed(Duration.zero);
    queuedToken.cancel();

    final queuedRes = await queuedFuture;
    expect(queuedRes.single.failureOrNull, isA<CancelledFailure>());

    final slowRes = await slowFuture;
    expect(slowRes.single.isSuccess, isTrue);
    expect(queue.pendingCount, equals(0));
    expect(queue.isBusy, isFalse);
  });
}
