/// Context passed down the routing chain of responsibility.
library;

import 'package:domain/domain.dart';

/// Immutable snapshot of all inputs evaluated by routing rules.
final class RoutingContext {
  /// Creates a [RoutingContext].
  const new({
    required this.utterance,
    required this.deviceState,
    required this.config,
    required this.privacyAssessment,
  });

  /// User utterance being routed.
  final Utterance utterance;

  /// Current device network, thermal, and circuit state.
  final DeviceState deviceState;

  /// Dynamic configuration providing thresholds and operating mode.
  final Config config;

  /// Precomputed privacy policy evaluation for [utterance].
  final PrivacyAssessment privacyAssessment;
}
