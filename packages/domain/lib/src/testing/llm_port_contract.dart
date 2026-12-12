/// Shared contract test suite for all [LlmPort] implementations.
library;

import 'package:domain/src/common/cancel_token.dart';
import 'package:domain/src/common/failure.dart';
import 'package:domain/src/common/result.dart';
import 'package:domain/src/entities/prompt.dart';
import 'package:domain/src/entities/token.dart';
import 'package:domain/src/ports/llm_port.dart';
import 'package:domain/src/testing/contract_harness.dart';

/// Runs the Liskov contract suite against any [LlmPort] adapter.
void runLlmPortContractTests({
  required ContractGroupFn group,
  required ContractTestFn test,
  required Future<LlmPort> Function() createUnloadedPort,
  required Future<LlmPort> Function() createReadyPort,
  Future<LlmPort> Function()? createSlowCancellablePort,
  Future<LlmPort> Function()? createFailingPort,
  Future<void> Function(LlmPort port)? disposePort,
  GenerationParams? defaultParams,
}) {
  final params =
      defaultParams ??
      const GenerationParams(
        maxTokens: 32,
        contextSize: 512,
        threads: 2,
      );

  const samplePrompt = Prompt(
    systemPrompt: 'Tu es un assistant concis.',
    userMessage: "C'est quoi l'edge computing ?",
  );

  group('LlmPort contract', () {
    test('unloaded port reports ModelNotReadyFailure on generate', () async {
      final port = await createUnloadedPort();
      try {
        contractExpect(
          !port.isLoaded,
          'Unloaded port must start with !isLoaded',
        );
        final events = await port
            .generate(samplePrompt, params, CancelToken())
            .toList();
        contractExpect(events.isNotEmpty, 'Expected Err event before preload');
        contractExpectFailure<Token, ModelNotReadyFailure>(
          events.first,
          'generate before preload',
        );
      } finally {
        await disposePort?.call(port);
      }
    });

    test('preload loads the model and is idempotent', () async {
      final port = await createUnloadedPort();
      try {
        contractExpectSuccess(await port.preload(), 'first preload');
        contractExpect(port.isLoaded, 'isLoaded must be true after preload');
        contractExpectSuccess(await port.preload(), 'idempotent preload');
        contractExpect(port.isLoaded, 'isLoaded must remain true');
      } finally {
        await disposePort?.call(port);
      }
    });

    test(
      'generate streams sequential tokens, respects enableThinking=false',
      () async {
        final port = await createReadyPort();
        try {
          contractExpect(
            !params.enableThinking,
            'Architecture forbids enableThinking == true',
          );
          contractExpect(port.isLoaded, 'Ready port must have isLoaded=true');

          final events = await port
              .generate(samplePrompt, params, CancelToken())
              .toList();
          contractExpect(
            events.isNotEmpty,
            'generate must emit at least one event',
          );

          final tokens = <Token>[];
          for (var i = 0; i < events.length; i++) {
            final token = contractExpectSuccess(
              events[i],
              'token chunk $i',
            );
            contractExpectEquals(token.index, i, 'token.index');
            contractExpect(
              token.elapsedMs >= 0,
              'token.elapsedMs must be non-negative',
            );
            tokens.add(token);
          }

          final fullText = tokens.map((t) => t.text).join().trim();
          contractExpect(
            fullText.isNotEmpty,
            'Combined generated text must not be empty',
          );
          contractExpect(
            tokens.last.isFinal,
            'Last streamed token must mark isFinal=true',
          );
        } finally {
          await disposePort?.call(port);
        }
      },
    );

    test('generate with pre-cancelled token emits CancelledFailure', () async {
      final port = await createReadyPort();
      try {
        final cancelToken = CancelToken()..cancel();
        final sw = Stopwatch()..start();
        final events = await port
            .generate(samplePrompt, params, cancelToken)
            .toList();
        sw.stop();

        contractExpect(
          sw.elapsedMilliseconds < 500,
          'Pre-cancelled inference must settle under 500 ms',
        );
        contractExpect(events.isNotEmpty, 'Expected CancelledFailure event');
        contractExpectFailure<Token, CancelledFailure>(
          events.last,
          'pre-cancelled generate',
        );
      } finally {
        await disposePort?.call(port);
      }
    });

    test('mid-stream cancellation stops generation under 500 ms', () async {
      final port =
          await (createSlowCancellablePort ?? createReadyPort).call();
      try {
        final cancelToken = CancelToken();
        final sw = Stopwatch()..start();
        final events = <Result<Token>>[];

        await for (final event
            in port.generate(samplePrompt, params, cancelToken)) {
          events.add(event);
          if (events.length == 1 && event.isSuccess) {
            cancelToken.cancel();
          }
        }
        sw.stop();

        contractExpect(
          sw.elapsedMilliseconds < 500,
          'Mid-stream cancellation must settle within 500 ms (US-A6), '
          'took ${sw.elapsedMilliseconds} ms',
        );

        if (createSlowCancellablePort != null) {
          contractExpect(
            events.any((e) => e.failureOrNull is CancelledFailure),
            'Slow cancellable stream must emit CancelledFailure on abort',
          );
        } else {
          final hasValidEnd =
              events.any((e) => e.failureOrNull is CancelledFailure) ||
              (events.lastOrNull?.valueOrNull?.isFinal ?? false);
          contractExpect(
            hasValidEnd,
            'Stream must finish either with CancelledFailure or final token',
          );
        }
      } finally {
        await disposePort?.call(port);
      }
    });

    if (createFailingPort != null) {
      test('errors map to Failure without throwing uncaught exceptions',
          () async {
        final port = await createFailingPort();
        try {
          final preloadRes = await port.preload();
          final streamRes = await port
              .generate(samplePrompt, params, CancelToken())
              .toList();
          final hasTypedFailure =
              preloadRes.isFailure ||
              streamRes.any((event) => event.isFailure);
          contractExpect(
            hasTypedFailure,
            'Failing LlmPort must report at least one Err<Failure>',
          );
        } finally {
          await disposePort?.call(port);
        }
      });
    }
  });
}
