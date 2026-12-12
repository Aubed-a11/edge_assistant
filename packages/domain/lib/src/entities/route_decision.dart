/// Routing decision and decisive rule trace entities.
library;

import 'package:meta/meta.dart';

/// Ordered rules of the Chain-of-Responsibility router (section 3.4).
enum RoutingRule {
  /// Rule 1: Personal data or doubt forces local execution.
  privacy,

  /// Rule 2: Test mode sends benchmark queries to both local and cloud.
  testMode,

  /// Rule 3: Offline or open circuit breaker forces local execution.
  availability,

  /// Rule 4: Warm or hot device offloads to cloud when network is available.
  thermal,

  /// Rule 5: Long or complex queries offload to cloud when available.
  complexity,

  /// Rule 6: Default fallback to local execution.
  defaultLocal,
}

/// Target backend(s) chosen by the router.
enum RouteTarget {
  /// Execute only on the on-device engine.
  local,

  /// Execute via the cloud proxy endpoint.
  cloud,

  /// Execute sequentially on both local and cloud (benchmark test mode).
  both,
}

/// Traceable decision produced by the router for « Pourquoi local ? » (US-A5).
@immutable
class RouteDecision {
  /// Creates a [RouteDecision].
  const new({
    required this.target,
    required this.decisiveRule,
    required this.reason,
    required this.evaluatedRules,
    this.isPrivacyProtected = false,
  });

  /// Selected execution target.
  final RouteTarget target;

  /// The chain-of-responsibility rule that took the decision.
  final RoutingRule decisiveRule;

  /// Human-readable French explanation displayed in the UI.
  final String reason;

  /// Ordered list of rules evaluated before reaching [decisiveRule].
  final List<RoutingRule> evaluatedRules;

  /// Whether privacy policy locked this request on-device.
  final bool isPrivacyProtected;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RouteDecision &&
          other.target == target &&
          other.decisiveRule == decisiveRule &&
          other.reason == reason &&
          other.isPrivacyProtected == isPrivacyProtected &&
          _listsEqual(other.evaluatedRules, evaluatedRules));

  @override
  int get hashCode => Object.hash(
        target,
        decisiveRule,
        reason,
        isPrivacyProtected,
        Object.hashAll(evaluatedRules),
      );

  @override
  String toString() =>
      'RouteDecision(target: $target, rule: $decisiveRule, '
      'privacy: $isPrivacyProtected, reason: "$reason")';
}

bool _listsEqual<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
