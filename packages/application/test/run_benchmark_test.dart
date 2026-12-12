import 'package:application/application.dart';
import 'package:domain/domain.dart';
import 'package:domain/fakes.dart';
import 'package:test/test.dart';

void main() {
  group('RunBenchmark', () {
    test(
      'US-A7: runs fixed questions locally and cloud, skips cloud on PII',
      () async {
      final localLlm = FakeLlmPort(tokens: const ['Local ', 'ok.']);
      final cloudLlm = FakeLlmPort(
        tokens: const ['Cloud ', 'ok.'],
        serverDurationMs: 40,
      );
      final metrics = FakeMetricsPort();
      final useCase = RunBenchmark(
        localLlm: localLlm,
        cloudLlm: cloudLlm,
        privacyPolicy: const PrivacyPolicy(),
        configPort: FakeConfigPort(
          initialConfig: const Config(mode: AppMode.test),
        ),
        deviceStatePort: FakeDeviceStatePort(),
        metricsPort: metrics,
      );

      final result = await useCase.execute(
        questions: const [
          "C'est quoi l'edge computing ?",
          'Envoie mon iban à alice@example.com',
        ],
      );

      expect(result.isSuccess, isTrue);
      final report = result.valueOrNull!;
      expect(report.run.status, equals(BenchmarkRunStatus.completed));
      expect(report.run.completedQuestions, equals(2));
      expect(report.failures, isEmpty);
      expect(report.measurements, hasLength(3));
      expect(
        report.measurements.where((m) => m.provenance == Provenance.local),
        hasLength(2),
      );
      expect(
        report.measurements.where((m) => m.provenance == Provenance.cloud),
        hasLength(1),
      );
      expect(
        report.measurements.every((m) => m.benchmarkRunId == report.run.id),
        isTrue,
      );
      expect(cloudLlm.callCount, equals(1));
      expect(metrics.recorded, hasLength(3));
    });

    test('handles cancellation, empty questions, and cloud failure gracefully',
        () async {
      final localLlm = FakeLlmPort(
        tokens: const ['a', 'b'],
        tokenDelay: const Duration(milliseconds: 15),
      );
      final cloudLlm = FakeLlmPort(
        forcedFailure: const NetworkFailure(message: 'cloud down'),
      );
      final metrics = FakeMetricsPort();
      final useCase = RunBenchmark(
        localLlm: localLlm,
        cloudLlm: cloudLlm,
        privacyPolicy: const PrivacyPolicy(),
        configPort: FakeConfigPort(),
        deviceStatePort: FakeDeviceStatePort(),
        metricsPort: metrics,
      );

      final empty = await useCase.execute(questions: const []);
      expect(empty.failureOrNull, isA<ValidationFailure>());

      final cloudFailReport = (await useCase.execute(
        questions: const ["C'est quoi l'edge ?"],
      ))
          .valueOrNull!;
      expect(cloudFailReport.run.status, equals(BenchmarkRunStatus.completed));
      expect(cloudFailReport.measurements, hasLength(1));
      expect(cloudFailReport.failures.single, isA<NetworkFailure>());

      final cancelToken = CancelToken()..cancel();
      final cancelledReport = (await useCase.execute(
        questions: const ["C'est quoi l'edge ?"],
        cancelToken: cancelToken,
      ))
          .valueOrNull!;
      expect(cancelledReport.run.status, equals(BenchmarkRunStatus.cancelled));
      expect(cancelledReport.run.completedQuestions, equals(0));
    });

    test('excludes MetricsPort I/O latency from measured totalMs', () async {
      final slowMetrics = _SlowMetricsPort(
        delay: const Duration(milliseconds: 250),
      );
      final useCase = RunBenchmark(
        localLlm: FakeLlmPort(tokens: const ['Rapide.']),
        privacyPolicy: const PrivacyPolicy(),
        configPort: FakeConfigPort(
          initialConfig: const Config(mode: AppMode.test),
        ),
        deviceStatePort: FakeDeviceStatePort(),
        metricsPort: slowMetrics,
      );

      final result = await useCase.execute(
        questions: const ["C'est quoi l'edge ?"],
      );
      expect(result.isSuccess, isTrue);
      final m = result.valueOrNull!.measurements.single;
      expect(slowMetrics.recorded, hasLength(1));
      expect(m.totalMs, lessThan(100));
    });
  });
}

class _SlowMetricsPort implements MetricsPort {
  new({required this.delay});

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
