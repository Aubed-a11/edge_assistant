/// In-memory fake implementation of [DeviceStatePort].
library;

import 'dart:async';

import 'package:domain/src/common/failure.dart';
import 'package:domain/src/common/result.dart';
import 'package:domain/src/entities/device_state.dart';
import 'package:domain/src/ports/device_state_port.dart';

/// Fake [DeviceStatePort] allowing tests to mutate and stream device state.
class FakeDeviceStatePort implements DeviceStatePort {
  /// Creates a [FakeDeviceStatePort] with an optional [initialState].
  new({
    DeviceState initialState = const DeviceState(
      network: NetworkType.wifi,
      thermal: ThermalState.normal,
      freeRamMb: 4096,
    ),
    this.forcedFailure,
  }) : _current = initialState;

  final StreamController<DeviceState> _controller =
      StreamController<DeviceState>.broadcast();

  DeviceState _current;

  /// Optional failure returned by [current].
  Failure? forcedFailure;

  /// Updates the current [DeviceState] and broadcasts it on [states].
  void emit(DeviceState state) {
    _current = state;
    if (!_controller.isClosed) {
      _controller.add(state);
    }
  }

  @override
  Stream<DeviceState> states() => _controller.stream;

  @override
  Future<Result<DeviceState>> current() async {
    final failure = forcedFailure;
    if (failure != null) return Err(failure);
    return Success(_current);
  }

  /// Closes the underlying stream controller.
  Future<void> dispose() => _controller.close();
}
