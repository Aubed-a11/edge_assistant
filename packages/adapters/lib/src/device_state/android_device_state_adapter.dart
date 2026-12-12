/// Android platform adapter exposing live network, thermal, and RAM state.
library;

import 'dart:async';

import 'package:domain/domain.dart';
import 'package:flutter/services.dart';

/// Abstraction over platform channels supplying Android device telemetry.
abstract interface class DeviceStateChannel {
  /// Fetches a point-in-time snapshot map (`network`, `thermal`, `freeRamMb`).
  Future<Map<Object?, Object?>> getDeviceState();

  /// Emits snapshot maps whenever network or thermal conditions change.
  Stream<Map<Object?, Object?>> watchDeviceState();
}

/// Production [DeviceStateChannel] wired to `DeviceStateBridge.kt`.
class MethodChannelDeviceStateChannel implements DeviceStateChannel {
  /// Creates a [MethodChannelDeviceStateChannel].
  new({
    MethodChannel? methodChannel,
    EventChannel? eventChannel,
  }) : _methodChannel =
           methodChannel ??
           const MethodChannel('com.edgeassistant.device_state/methods'),
       _eventChannel =
           eventChannel ??
           const EventChannel('com.edgeassistant.device_state/events');

  final MethodChannel _methodChannel;
  final EventChannel _eventChannel;
  Stream<Map<Object?, Object?>>? _sharedStream;

  @override
  Future<Map<Object?, Object?>> getDeviceState() async {
    final res = await _methodChannel.invokeMethod<Map<Object?, Object?>>(
      'getDeviceState',
    );
    return res ?? const <Object?, Object?>{};
  }

  @override
  Stream<Map<Object?, Object?>> watchDeviceState() =>
      _sharedStream ??= _eventChannel
          .receiveBroadcastStream()
          .where((event) => event is Map<Object?, Object?>)
          .cast<Map<Object?, Object?>>()
          .asBroadcastStream();
}

/// Parses a platform map into an immutable domain [DeviceState].
DeviceState parseDeviceStateMap(
  Map<Object?, Object?> raw, {
  bool isCloudCircuitOpen = false,
}) {
  final networkStr = (raw['network'] as String?)?.toLowerCase() ?? 'offline';
  final network = switch (networkStr) {
    'wifi' => NetworkType.wifi,
    'cellular' || 'mobile' => NetworkType.cellular,
    _ => NetworkType.offline,
  };

  final thermalStr = (raw['thermal'] as String?)?.toLowerCase() ?? 'normal';
  final thermal = switch (thermalStr) {
    'warm' => ThermalState.warm,
    'hot' || 'critical' || 'emergency' => ThermalState.hot,
    _ => ThermalState.normal,
  };

  final rawRam = raw['freeRamMb'];
  final freeRamMb = rawRam is num ? rawRam.toInt().clamp(0, 1 << 30) : 0;

  return DeviceState(
    network: network,
    thermal: thermal,
    freeRamMb: freeRamMb,
    isCloudCircuitOpen: isCloudCircuitOpen,
  );
}

/// Android implementation of [DeviceStatePort].
class AndroidDeviceStateAdapter implements DeviceStatePort {
  /// Creates an [AndroidDeviceStateAdapter].
  new({
    DeviceStateChannel? channel,
    this.isCloudCircuitOpen = false,
  }) : _channel = channel ?? MethodChannelDeviceStateChannel();

  final DeviceStateChannel _channel;

  /// Whether the cloud circuit breaker flag is currently forced open.
  final bool isCloudCircuitOpen;

  @override
  Future<Result<DeviceState>> current() async {
    try {
      final raw = await _channel.getDeviceState();
      return Success(
        parseDeviceStateMap(raw, isCloudCircuitOpen: isCloudCircuitOpen),
      );
    } on PlatformException catch (error) {
      return Err(
        UnexpectedFailure(
          message:
              error.message ?? "Erreur d'état appareil (${error.code}).",
          cause: error,
        ),
      );
    } on Object catch (error) {
      return Err(
        UnexpectedFailure(
          message: "Impossible de lire l'état matériel.",
          cause: error,
        ),
      );
    }
  }

  @override
  Stream<DeviceState> states() => _channel
      .watchDeviceState()
      .map(
        (raw) => parseDeviceStateMap(
          raw,
          isCloudCircuitOpen: isCloudCircuitOpen,
        ),
      )
      .distinct()
      .handleError((Object _) {
        // Channel stream errors must not crash downstream Riverpod listeners.
      });
}
