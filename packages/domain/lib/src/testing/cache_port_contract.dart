/// Shared contract test suite for [CachePort] implementations.
library;

import 'package:domain/src/common/failure.dart';
import 'package:domain/src/ports/cache_port.dart';
import 'package:domain/src/testing/contract_harness.dart';

/// Runs the Liskov contract suite against any [CachePort] adapter.
void runCachePortContractTests({
  required ContractGroupFn group,
  required ContractTestFn test,
  required Future<CachePort> Function() createPort,
  Future<CachePort> Function()? createFailingPort,
  Future<void> Function(CachePort port)? disposePort,
}) {
  group('CachePort contract', () {
    test('read returns null when key does not exist', () async {
      final port = await createPort();
      try {
        final value = contractExpectSuccess(
          await port.read('missing_key'),
          'read missing key',
        );
        contractExpectEquals(value, null, 'missing cache value');
      } finally {
        await disposePort?.call(port);
      }
    });

    test('write stores value and overwrites existing entries cleanly',
        () async {
      final port = await createPort();
      try {
        contractExpectSuccess(
          await port.write('k1', 'Première réponse'),
          'write k1',
        );
        contractExpectEquals(
          contractExpectSuccess(await port.read('k1'), 'read k1'),
          'Première réponse',
          'stored cache value',
        );

        contractExpectSuccess(
          await port.write('k1', 'Réponse mise à jour'),
          'overwrite k1',
        );
        contractExpectEquals(
          contractExpectSuccess(await port.read('k1'), 'read overwritten k1'),
          'Réponse mise à jour',
          'overwritten cache value',
        );
      } finally {
        await disposePort?.call(port);
      }
    });

    test('invalidate removes only the targeted key', () async {
      final port = await createPort();
      try {
        contractExpectSuccess(await port.write('a', 'val-a'), 'write a');
        contractExpectSuccess(await port.write('b', 'val-b'), 'write b');
        contractExpectSuccess(await port.invalidate('a'), 'invalidate a');

        contractExpectEquals(
          contractExpectSuccess(await port.read('a'), 'read invalidated a'),
          null,
          'invalidated key',
        );
        contractExpectEquals(
          contractExpectSuccess(await port.read('b'), 'read untouched b'),
          'val-b',
          'surviving key',
        );
      } finally {
        await disposePort?.call(port);
      }
    });

    test('clear empties all stored keys', () async {
      final port = await createPort();
      try {
        contractExpectSuccess(await port.write('k1', 'v1'), 'write k1');
        contractExpectSuccess(await port.write('k2', 'v2'), 'write k2');
        contractExpectSuccess(await port.clear(), 'clear cache');

        contractExpectEquals(
          contractExpectSuccess(await port.read('k1'), 'read k1 after clear'),
          null,
          'cleared k1',
        );
        contractExpectEquals(
          contractExpectSuccess(await port.read('k2'), 'read k2 after clear'),
          null,
          'cleared k2',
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
          contractExpectFailure<String?, Failure>(
            await port.read('k1'),
            'failing CachePort.read',
          );
          contractExpectFailure<void, Failure>(
            await port.write('k1', 'v1'),
            'failing CachePort.write',
          );
          contractExpectFailure<void, Failure>(
            await port.invalidate('k1'),
            'failing CachePort.invalidate',
          );
          contractExpectFailure<void, Failure>(
            await port.clear(),
            'failing CachePort.clear',
          );
        } finally {
          await disposePort?.call(port);
        }
      });
    }
  });
}
