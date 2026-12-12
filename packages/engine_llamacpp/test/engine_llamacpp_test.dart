import 'package:engine_llamacpp/engine_llamacpp.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('links engine_llamacpp adapter to domain', () {
    expect(engineLlamacppPackageName, equals('engine_llamacpp'));
    expect(
      describeEngineLlamacppAdapter(),
      equals('engine_llamacpp -> domain'),
    );
  });
}
