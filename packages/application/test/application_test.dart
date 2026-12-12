import 'package:application/application.dart';
import 'package:test/test.dart';

void main() {
  test('links application layer to domain', () {
    expect(applicationPackageName, equals('application'));
    expect(describeApplicationLayer(), equals('application -> domain'));
  });
}
