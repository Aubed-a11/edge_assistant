import 'package:adapters/adapters.dart';
import 'package:domain/contract_tests.dart';
import 'package:domain/domain.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  runConfigPortContractTests(
    group: group,
    test: test,
    createPort: () async => LocalConfigAdapter(),
  );

  group('HardwareProfileSelector & LocalConfigAdapter', () {
    test('selects full context on 8 GB Tecno Spark 10 profile', () {
      final config = HardwareProfileSelector.select(
        freeRamMb: 4800,
        processorCount: 8,
      );

      expect(config.llmThreads, equals(4));
      expect(config.llmContextSize, equals(2048));
      expect(config.llmMaxTokens, equals(256));
      expect(config.llmNumGpuLayers, equals(0));
    });

    test('adapts context and tokens conservatively under tight RAM', () {
      final s8 = HardwareProfileSelector.select(
        freeRamMb: 2100,
        processorCount: 8,
      );
      expect(s8.llmThreads, equals(4));
      expect(s8.llmContextSize, equals(1024));
      expect(s8.llmMaxTokens, equals(192));

      final constrained = HardwareProfileSelector.select(
        freeRamMb: 1200,
        processorCount: 2,
      );
      expect(constrained.llmThreads, equals(2));
      expect(constrained.llmContextSize, equals(1024));
      expect(constrained.llmMaxTokens, equals(128));
    });

    test('LocalConfigAdapter validates and persists updates', () async {
      final adapter = LocalConfigAdapter();
      final invalid = await adapter.update(const Config(llmThreads: 0));
      expect(invalid.failureOrNull, isA<ValidationFailure>());

      final updated = await adapter.update(
        const Config(llmThreads: 3, mode: AppMode.test),
      );
      expect(updated.isSuccess, isTrue);

      final current = await adapter.current();
      expect(current.valueOrNull?.llmThreads, equals(3));
      expect(current.valueOrNull?.mode, equals(AppMode.test));
    });
  });
}
