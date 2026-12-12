import 'package:engine_tflite/engine_tflite.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('links engine_tflite adapter to domain', () {
    expect(engineTflitePackageName, equals('engine_tflite'));
    expect(describeEngineTfliteAdapter(), equals('engine_tflite -> domain'));
  });
}
