/// Shared contract test suite for [VisionPort] implementations.
///
/// Delivered in I3 so the user can verify their `engine_tflite` local and
/// cloud adapters satisfy Liskov substitutability and latency budgets.
library;

import 'dart:typed_data';

import 'package:domain/src/common/failure.dart';
import 'package:domain/src/entities/image_label.dart';
import 'package:domain/src/entities/provenance.dart';
import 'package:domain/src/ports/vision_port.dart';
import 'package:domain/src/testing/contract_harness.dart';

/// Runs the Liskov contract suite against any [VisionPort] adapter.
void runVisionPortContractTests({
  required ContractGroupFn group,
  required ContractTestFn test,
  required Future<VisionPort> Function() createUnloadedPort,
  required Future<VisionPort> Function() createReadyPort,
  required ImageBytes Function() sampleImage,
  Provenance expectedProvenance = Provenance.local,
  int? maxLatencyMs,
  Future<VisionPort> Function()? createFailingPort,
  Future<void> Function(VisionPort port)? disposePort,
}) {
  group('VisionPort contract (${expectedProvenance.name})', () {
    test('unloaded port reports ModelNotReadyFailure on classify', () async {
      final port = await createUnloadedPort();
      try {
        contractExpect(
          !port.isLoaded,
          'Unloaded VisionPort must have isLoaded=false',
        );
        contractExpectFailure<ImageLabel, ModelNotReadyFailure>(
          await port.classify(sampleImage()),
          'classify before preload',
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

    test('classify returns a valid ImageLabel within constraints', () async {
      final port = await createReadyPort();
      try {
        contractExpect(port.isLoaded, 'Ready VisionPort must be loaded');
        final image = sampleImage();
        contractExpect(
          image.bytes.isNotEmpty,
          'Test harness sampleImage must have non-empty bytes',
        );

        final label = contractExpectSuccess(
          await port.classify(image),
          'classify valid image',
        );
        contractExpect(
          label.label.trim().isNotEmpty,
          'ImageLabel.label must not be empty',
        );
        contractExpectInRange(
          label.confidence,
          0.0,
          1.0,
          'ImageLabel.confidence',
        );
        contractExpect(
          label.latencyMs >= 0,
          'ImageLabel.latencyMs must be non-negative',
        );
        contractExpect(
          label.modelName.trim().isNotEmpty,
          'ImageLabel.modelName must not be empty',
        );
        contractExpectEquals(
          label.provenance,
          expectedProvenance,
          'ImageLabel.provenance',
        );
        if (maxLatencyMs != null) {
          contractExpect(
            label.latencyMs <= maxLatencyMs,
            'Vision latency ${label.latencyMs} ms exceeds budget '
            '$maxLatencyMs ms',
          );
        }
      } finally {
        await disposePort?.call(port);
      }
    });

    test('classify rejects empty image bytes with ValidationFailure', () async {
      final port = await createReadyPort();
      try {
        contractExpectFailure<ImageLabel, ValidationFailure>(
          await port.classify(ImageBytes(bytes: Uint8List(0))),
          'classify empty image',
        );
      } finally {
        await disposePort?.call(port);
      }
    });

    test('repeated classify calls remain consistent and side-effect free',
        () async {
      final port = await createReadyPort();
      try {
        final image = sampleImage();
        final first = contractExpectSuccess(
          await port.classify(image),
          'first classify call',
        );
        final second = contractExpectSuccess(
          await port.classify(image),
          'second classify call',
        );
        contractExpectEquals(second.label, first.label, 'repeated label');
        contractExpectEquals(
          second.provenance,
          first.provenance,
          'repeated provenance',
        );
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
          final classifyRes = await port.classify(sampleImage());
          contractExpect(
            preloadRes.isFailure || classifyRes.isFailure,
            'Failing VisionPort must surface Err<Failure>',
          );
        } finally {
          await disposePort?.call(port);
        }
      });
    }
  });
}
