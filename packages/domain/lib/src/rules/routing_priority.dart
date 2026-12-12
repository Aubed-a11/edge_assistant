/// Canonical priority order for the routing chain of responsibility.
library;

import 'package:domain/src/entities/route_decision.dart';

/// Pure rule defining the fixed routing priority order (section 3.4).
abstract final class RoutingPriority {
  /// Exact order in which routing rules must be evaluated:
  /// privacy -> testMode -> availability -> thermal -> complexity -> default.
  static const List<RoutingRule> order = [
    RoutingRule.privacy,
    RoutingRule.testMode,
    RoutingRule.availability,
    RoutingRule.thermal,
    RoutingRule.complexity,
    RoutingRule.defaultLocal,
  ];
}
