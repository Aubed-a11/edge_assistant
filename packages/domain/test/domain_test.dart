import 'package:domain/domain.dart';
import 'package:test/test.dart';

void main() {
  test('exposes domain package identifier', () {
    expect(domainPackageName, equals('domain'));
  });
}
