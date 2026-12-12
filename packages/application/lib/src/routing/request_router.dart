/// Request router orchestrating privacy evaluation and routing strategies.
library;

import 'package:application/src/routing/routing_context.dart';
import 'package:application/src/routing/routing_strategy.dart';
import 'package:domain/domain.dart';

/// Routes user utterances using [PrivacyPolicy] and active [RoutingStrategy].
class RequestRouter {
  /// Creates a [RequestRouter].
  const new({
    required this._privacyPolicy,
    required this._configPort,
    required this._deviceStatePort,
    this._normalStrategy = const NormalRoutingStrategy(),
    this._testStrategy = const TestRoutingStrategy(),
  });

  final PrivacyPolicy _privacyPolicy;
  final ConfigPort _configPort;
  final DeviceStatePort _deviceStatePort;
  final RoutingStrategy _normalStrategy;
  final RoutingStrategy _testStrategy;

  /// Evaluates [utterance] and returns a traceable [RouteDecision].
  ///
  /// Always runs [PrivacyPolicy] before delegating to the active strategy so
  /// personal data can never be routed to the cloud.
  Future<Result<RouteDecision>> route(
    Utterance utterance, {
    RoutingStrategy? strategyOverride,
  }) async {
    final configResult = await _configPort.current();
    if (configResult case Err<Config>(:final failure)) {
      return Err(failure);
    }
    final config = (configResult as Success<Config>).value;

    final stateResult = await _deviceStatePort.current();
    if (stateResult case Err<DeviceState>(:final failure)) {
      return Err(failure);
    }
    final deviceState = (stateResult as Success<DeviceState>).value;

    final privacyAssessment = _privacyPolicy.evaluate(utterance.text);
    final context = RoutingContext(
      utterance: utterance,
      deviceState: deviceState,
      config: config,
      privacyAssessment: privacyAssessment,
    );

    final strategy = strategyOverride ??
        switch (config.mode) {
          AppMode.normal => _normalStrategy,
          AppMode.test => _testStrategy,
        };

    return Success(strategy.route(context));
  }
}
