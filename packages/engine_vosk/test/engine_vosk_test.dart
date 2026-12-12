import 'package:engine_vosk/engine_vosk.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('links engine_vosk adapter to domain', () {
    expect(engineVoskPackageName, equals('engine_vosk'));
    expect(describeEngineVoskAdapter(), equals('engine_vosk -> domain'));
  });
}
