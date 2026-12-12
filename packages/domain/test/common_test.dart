import 'dart:math';

import 'package:domain/domain.dart';
import 'package:test/test.dart';

void main() {
  group('Result and Failure', () {
    test('Success exposes value, getters, fold, and value equality', () {
      const a = Success<int>(42);
      const b = Success<int>(42);
      const c = Success<int>(7);

      expect(a.isSuccess, isTrue);
      expect(a.isFailure, isFalse);
      expect(a.valueOrNull, equals(42));
      expect(a.failureOrNull, isNull);
      expect(
        a.fold(onSuccess: (v) => v * 2, onFailure: (_) => -1),
        equals(84),
      );
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a, isNot(equals(c)));
      expect(a.toString(), equals('Success(42)'));
    });

    test('Err exposes failure, getters, fold, and equality', () {
      const failure = NetworkFailure(message: 'timeout', cause: 'socket');
      const a = Err<int>(failure);
      const b = Err<int>(failure);

      expect(a.isSuccess, isFalse);
      expect(a.isFailure, isTrue);
      expect(a.valueOrNull, isNull);
      expect(a.failureOrNull, equals(failure));
      expect(
        a.fold(onSuccess: (_) => 'ok', onFailure: (f) => f.message),
        equals('timeout'),
      );
      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a.toString(), contains('NetworkFailure(timeout: socket)'));
    });

    test('all Failure subtypes preserve message, equality, and toString', () {
      const failures = <Failure>[
        CancelledFailure(),
        NetworkFailure(message: 'net'),
        ModelNotReadyFailure(message: 'loading'),
        InferenceFailure(message: 'crash'),
        UnsupportedCommandFailure(message: 'unknown'),
        PermissionFailure(message: 'mic denied'),
        StorageFailure(message: 'disk'),
        CircuitOpenFailure(),
        PrivacyViolationFailure(message: 'pii'),
        ValidationFailure(message: 'empty'),
        UnexpectedFailure(message: 'boom', cause: 500),
      ];

      for (final f in failures) {
        expect(f.message, isNotEmpty);
        expect(f.toString(), isNotEmpty);
        expect(f.hashCode, isA<int>());
      }
      expect(
        const NetworkFailure(message: 'net'),
        equals(const NetworkFailure(message: 'net')),
      );
      expect(
        const NetworkFailure(message: 'net'),
        isNot(equals(const StorageFailure(message: 'net'))),
      );
    });
  });

  group('CancelToken', () {
    test('notifies listeners once and completes whenCancelled', () async {
      final token = CancelToken();
      var count = 0;
      var unsubscribedCount = 0;

      token.onCancel(() => count++);
      final unsubscribe = token.onCancel(() => unsubscribedCount++);
      unsubscribe();

      expect(token.isCancelled, isFalse);
      token
        ..cancel()
        ..cancel();

      await token.whenCancelled;
      expect(token.isCancelled, isTrue);
      expect(count, equals(1));
      expect(unsubscribedCount, equals(0));

      var lateCount = 0;
      final lateUnsub = token.onCancel(() => lateCount++);
      lateUnsub();
      expect(lateCount, equals(1));
    });
  });

  group('UuidV7', () {
    test('generates valid RFC 9562 UUIDv7 ordered chronologically', () {
      final t1 = DateTime.utc(2026, 12, 12, 10, 0, 0, 100);
      final t2 = DateTime.utc(2026, 12, 12, 10, 0, 1, 250);

      final u1 = UuidV7.generate(now: () => t1, random: Random(1));
      final u2 = UuidV7.generate(now: () => t2, random: Random(2));

      expect(u1.value[14], equals('7'));
      expect(['8', '9', 'a', 'b'], contains(u1.value[19]));
      expect(u1.timestamp, equals(t1));
      expect(u2.timestamp, equals(t2));
      expect(u1.compareTo(u2), lessThan(0));
      expect(UuidV7.parse(u1.value.toUpperCase()), equals(u1));
      expect(UuidV7.tryParse(u1.value), equals(u1));
      expect(u1.hashCode, equals(UuidV7.parse(u1.value).hashCode));
      expect(u1.toString(), equals(u1.value));
    });

    test('rejects invalid UUIDv7 strings and pre-epoch timestamps', () {
      expect(UuidV7.tryParse('not-a-uuid'), isNull);
      expect(
        () => UuidV7.parse('550e8400-e29b-41d4-a716-446655440000'),
        throwsFormatException,
      );
      expect(
        () => UuidV7.generate(now: () => DateTime.utc(1969)),
        throwsArgumentError,
      );
    });
  });
}
