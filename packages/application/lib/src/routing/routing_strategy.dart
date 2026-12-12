/// Interchangeable routing strategies (normal vs benchmark test mode).
library;

import 'package:application/src/routing/routing_context.dart';
import 'package:application/src/routing/routing_handler.dart';
import 'package:domain/domain.dart';

/// Strategy pattern contract selecting how routing handlers are assembled.
abstract interface class RoutingStrategy {
  /// Computes a traceable [RouteDecision] for [context].
  RouteDecision route(RoutingContext context);
}

/// Standard interactive strategy: privacy -> availability -> thermal ->
/// complexity -> default local.
final class NormalRoutingStrategy implements RoutingStrategy {
  /// Creates a [NormalRoutingStrategy].
  const new();

  static const RoutingHandler _chain = PrivacyRoutingHandler(
    next: AvailabilityRoutingHandler(
      next: ThermalRoutingHandler(
        next: ComplexityRoutingHandler(
          next: DefaultLocalRoutingHandler(),
        ),
      ),
    ),
  );

  @override
  RouteDecision route(RoutingContext context) => _chain.handle(context, []);
}

/// Benchmark strategy: privacy -> test mode -> availability -> thermal ->
/// complexity -> default local.
final class TestRoutingStrategy implements RoutingStrategy {
  /// Creates a [TestRoutingStrategy].
  const new();

  static const RoutingHandler _chain = PrivacyRoutingHandler(
    next: TestModeRoutingHandler(
      next: AvailabilityRoutingHandler(
        next: ThermalRoutingHandler(
          next: ComplexityRoutingHandler(
            next: DefaultLocalRoutingHandler(),
          ),
        ),
      ),
    ),
  );

  @override
  RouteDecision route(RoutingContext context) => _chain.handle(context, []);
}
