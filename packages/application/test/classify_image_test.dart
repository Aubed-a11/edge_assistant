import 'dart:typed_data';

import 'package:application/application.dart';
import 'package:domain/domain.dart';
import 'package:domain/fakes.dart';
import 'package:test/test.dart';

void main() {
  final validImage = ImageBytes(bytes: Uint8List.fromList([1, 2, 3, 4]));

  group('ClassifyImage', () {
    test('US-V1 & US-V2: classifies locally by default and when offline',
        () async {
      final localVision = FakeVisionPort();
      final cloudVision = FakeVisionPort(
        defaultLabel: const ImageLabel(
          label: 'tasse',
          confidence: 0.96,
          provenance: Provenance.cloud,
          latencyMs: 140,
          modelName: 'EfficientNet-Lite0-f32',
          serverDurationMs: 35,
        ),
      );
      final devicePort = FakeDeviceStatePort(
        initialState: const DeviceState(
          network: NetworkType.offline,
          thermal: ThermalState.normal,
          freeRamMb: 4096,
        ),
      );
      final metrics = FakeMetricsPort();
      final useCase = ClassifyImage(
        localVision: localVision,
        cloudVision: cloudVision,
        deviceStatePort: devicePort,
        configPort: FakeConfigPort(),
        metricsPort: metrics,
      );

      final result = await useCase.execute(validImage, preferCloud: true);
      expect(result.isSuccess, isTrue);
      expect(result.valueOrNull?.provenance, equals(Provenance.local));
      expect(cloudVision.callCount, equals(0));
      expect(
        metrics.recorded.single.useCase,
        equals(UseCaseType.classifyImage),
      );
      expect(metrics.recorded.single.bytesSentToCloud, equals(0));
    });

    test(
      'offloads to cloud when requested or warm and falls back on network err',
      () async {
      final localVision = FakeVisionPort();
      final cloudVision = FakeVisionPort(
        defaultLabel: const ImageLabel(
          label: 'clavier',
          confidence: 0.95,
          provenance: Provenance.cloud,
          latencyMs: 120,
          modelName: 'EfficientNet-Lite0-f32',
          serverDurationMs: 30,
        ),
      );
      final devicePort = FakeDeviceStatePort(
        initialState: const DeviceState(
          network: NetworkType.wifi,
          thermal: ThermalState.warm,
          freeRamMb: 4096,
        ),
      );
      final metrics = FakeMetricsPort();
      final useCase = ClassifyImage(
        localVision: localVision,
        cloudVision: cloudVision,
        deviceStatePort: devicePort,
        configPort: FakeConfigPort(),
        metricsPort: metrics,
      );

      final cloudRes = await useCase.execute(validImage);
      expect(cloudRes.valueOrNull?.provenance, equals(Provenance.cloud));
      expect(metrics.recorded.last.bytesSentToCloud, equals(4));

      cloudVision.forcedFailure = const NetworkFailure(message: 'lost wifi');
      final fallbackRes = await useCase.execute(validImage);
      expect(fallbackRes.valueOrNull?.provenance, equals(Provenance.fallback));
      expect(
        metrics.recorded.last.routingRule,
        equals(RoutingRule.availability),
      );
      expect(metrics.recorded.last.bytesSentToCloud, equals(0));
    });

    test('rejects empty image bytes and propagates state/config failures',
        () async {
      final configPort = FakeConfigPort();
      final devicePort = FakeDeviceStatePort();
      final useCase = ClassifyImage(
        localVision: FakeVisionPort(),
        deviceStatePort: devicePort,
        configPort: configPort,
      );

      final empty = await useCase.execute(ImageBytes(bytes: Uint8List(0)));
      expect(empty.failureOrNull, isA<ValidationFailure>());

      configPort.forcedFailure = const StorageFailure(message: 'cfg err');
      expect((await useCase.execute(validImage)).isFailure, isTrue);

      configPort.forcedFailure = null;
      devicePort.forcedFailure = const StorageFailure(message: 'dev err');
      expect((await useCase.execute(validImage)).isFailure, isTrue);
    });
  });
}
