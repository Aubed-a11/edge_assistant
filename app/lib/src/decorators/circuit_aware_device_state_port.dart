/// Decorator projecting cloud circuit-breaker status onto [DeviceStatePort].
library;

import 'dart:async';

import 'package:domain/domain.dart';

/// Wraps a [DeviceStatePort] so [DeviceState.isCloudCircuitOpen] reflects the
/// live state of `CircuitBreakerLlmPort` (enabling `RequestRouter` Rule 3).
class CircuitAwareDeviceStatePort implements DeviceStatePort {
  /// Creates a [CircuitAwareDeviceStatePort].
  const new({
    required this._delegate,
    required this._isCircuitOpen,
    required this._circuitOpenChanges,
  });

  final DeviceStatePort _delegate;
  final bool Function() _isCircuitOpen;
  final Stream<bool> _circuitOpenChanges;

  @override
  Future<Result<DeviceState>> current() async {
    final res = await _delegate.current();
    return switch (res) {
      Success<DeviceState>(:final value) => Success(_applyCircuitState(value)),
      Err<DeviceState>(:final failure) => Err(failure),
    };
  }

  @override
  Stream<DeviceState> states() {
    late final StreamController<DeviceState> controller;
    StreamSubscription<DeviceState>? stateSub;
    StreamSubscription<bool>? circuitSub;
    DeviceState? latestDelegateState;
    DeviceState? lastEmitted;

    void emitMerged() {
      final base = latestDelegateState;
      if (base == null || controller.isClosed) return;
      final merged = _applyCircuitState(base);
      if (merged != lastEmitted) {
        lastEmitted = merged;
        controller.add(merged);
      }
    }

    controller = StreamController<DeviceState>(
      onListen: () {
        stateSub = _delegate.states().listen(
          (state) {
            latestDelegateState = state;
            emitMerged();
          },
          onError: controller.addError,
        );
        circuitSub = _circuitOpenChanges.listen((_) {
          if (latestDelegateState != null) {
            emitMerged();
          } else {
            unawaited(
              current().then((res) {
                if (res case Success<DeviceState>(:final value)) {
                  latestDelegateState = value;
                  emitMerged();
                }
              }),
            );
          }
        });
      },
      onCancel: () async {
        await stateSub?.cancel();
        await circuitSub?.cancel();
      },
    );

    return controller.stream;
  }

  DeviceState _applyCircuitState(DeviceState base) => base.copyWith(
        isCloudCircuitOpen: base.isCloudCircuitOpen || _isCircuitOpen(),
      );
}
