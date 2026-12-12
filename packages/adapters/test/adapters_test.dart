import 'package:adapters/adapters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('links adapters package to domain', () {
    expect(adaptersPackageName, equals('adapters'));
    expect(describeAdaptersPackage(), equals('adapters -> domain'));
  });
}
