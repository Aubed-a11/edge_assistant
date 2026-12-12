/// Secondary port for observing device network, thermal, and memory state.
library;

import 'package:domain/src/common/result.dart';
import 'package:domain/src/entities/device_state.dart';

/// Contract for reading and streaming current device conditions.
abstract interface class DeviceStatePort {
  /// Emits updated [DeviceState] snapshots as device conditions change.
  Stream<DeviceState> states();

  /// Returns the latest [DeviceState] snapshot.
  Future<Result<DeviceState>> current();
}
