import 'dart:async';

import 'package:adapters/adapters.dart';
import 'package:domain/contract_tests.dart';
import 'package:domain/domain.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeDeviceStateChannel implements DeviceStateChannel {
  final StreamController<Map<Object?, Object?>> _controller =
      StreamController<Map<Object?, Object?>>.broadcast();

  Map<Object?, Object?> snapshot = const {
    'network': 'wifi',
    'thermal': 'normal',
    'freeRamMb': 4200,
  };
  Object? forcedError;

  @override
  Future<Map<Object?, Object?>> getDeviceState() async {
    final err = forcedError;
    if (err case final Exception exception) throw exception;
    if (err case final Error error) throw error;
    return snapshot;
  }

  @override
  Stream<Map<Object?, Object?>> watchDeviceState() => _controller.stream;

  void emitRaw(Map<Object?, Object?> raw) {
    snapshot = raw;
    if (!_controller.isClosed) {
      _controller.add(raw);
    }
  }

  void emitError(Object err) {
    if (!_controller.isClosed) {
      _controller.addError(err);
    }
  }

  Future<void> close() => _controller.close();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final channels = <_FakeDeviceStateChannel>[];

  runDeviceStatePortContractTests(
    group: group,
    test: test,
    createPort: () async {
      final ch = _FakeDeviceStateChannel();
      channels.add(ch);
      return AndroidDeviceStateAdapter(channel: ch);
    },
    emitSampleState: (port) async {
      channels.last.emitRaw(const {
        'network': 'cellular',
        'thermal': 'warm',
        'freeRamMb': 2048,
      });
    },
    createFailingPort: () async => AndroidDeviceStateAdapter(
      channel: _FakeDeviceStateChannel()
        ..forcedError = PlatformException(
          code: 'SENSOR_FAULT',
          message: 'Thermal sensor failed',
        ),
    ),
    disposePort: (_) async {
      if (channels.isNotEmpty) {
        await channels.removeLast().close();
      }
    },
  );

  group('AndroidDeviceStateAdapter & MethodChannelDeviceStateChannel', () {
    test('parseDeviceStateMap maps mobile, hot, missing, and circuit flag',
        () {
      final parsed = parseDeviceStateMap(
        const {'network': 'mobile', 'thermal': 'critical', 'freeRamMb': 1536.4},
        isCloudCircuitOpen: true,
      );
      expect(parsed.network, equals(NetworkType.cellular));
      expect(parsed.thermal, equals(ThermalState.hot));
      expect(parsed.freeRamMb, equals(1536));
      expect(parsed.isCloudCircuitOpen, isTrue);

      final fallback = parseDeviceStateMap(const {'freeRamMb': -50});
      expect(fallback.network, equals(NetworkType.offline));
      expect(fallback.thermal, equals(ThermalState.normal));
      expect(fallback.freeRamMb, equals(0));
    });

    test('states stream deduplicates identical snapshots and absorbs errors',
        () async {
      final ch = _FakeDeviceStateChannel();
      addTearDown(ch.close);
      final adapter = AndroidDeviceStateAdapter(channel: ch);

      final collected = <DeviceState>[];
      final sub = adapter.states().listen(collected.add);
      addTearDown(sub.cancel);

      ch
        ..emitRaw(const {
          'network': 'wifi',
          'thermal': 'normal',
          'freeRamMb': 3000,
        })
        ..emitRaw(const {
          'network': 'wifi',
          'thermal': 'normal',
          'freeRamMb': 3000,
        })
        ..emitError(StateError('transient blip'))
        ..emitRaw(const {
          'network': 'offline',
          'thermal': 'warm',
          'freeRamMb': 2900,
        });

      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(collected, hasLength(2));
      expect(collected.first.network, equals(NetworkType.wifi));
      expect(collected.last.network, equals(NetworkType.offline));
    });

    test('MethodChannelDeviceStateChannel decodes platform channels cleanly',
        () async {
      const methodChannel =
          MethodChannel('com.edgeassistant.device_state/methods');
      const eventChannel =
          EventChannel('com.edgeassistant.device_state/events');

      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            ..setMockMethodCallHandler(methodChannel, (call) async {
              if (call.method == 'getDeviceState') {
                return <String, Object>{
                  'network': 'wifi',
                  'thermal': 'normal',
                  'freeRamMb': 5120,
                };
              }
              return null;
            })
            ..setMockStreamHandler(
              eventChannel,
              MockStreamHandler.inline(
                onListen: (_, events) {
                  events
                    ..success({
                      'network': 'cellular',
                      'thermal': 'warm',
                      'freeRamMb': 3800,
                    })
                    ..endOfStream();
                },
              ),
            );

      addTearDown(() {
        messenger
          ..setMockMethodCallHandler(methodChannel, null)
          ..setMockStreamHandler(eventChannel, null);
      });

      final adapter = AndroidDeviceStateAdapter();
      final current = await adapter.current();
      expect(current.valueOrNull?.freeRamMb, equals(5120));

      final firstEvent = await adapter.states().first;
      expect(firstEvent.network, equals(NetworkType.cellular));
      expect(firstEvent.thermal, equals(ThermalState.warm));
    });
  });
}
