/// Native MethodChannel [AndroidIntentLauncher] backed by `PhoneActionBridge`.
library;

import 'package:adapters/adapters.dart';
import 'package:flutter/services.dart';

/// Launches allowlisted Android intents through `PhoneActionBridge` in
/// `MainActivity`, enabling `PackageManager.getLaunchIntentForPackage`
/// resolution and OEM fallbacks.
class NativeAndroidIntentLauncher implements AndroidIntentLauncher {
  /// Creates a [NativeAndroidIntentLauncher].
  const new({
    MethodChannel? channel,
  }) : _channel = channel ?? _defaultChannel;

  static const MethodChannel _defaultChannel = MethodChannel(
    'com.edgeassistant.edge_assistant/phone_action',
  );

  final MethodChannel _channel;

  @override
  Future<void> launch({
    required String action,
    String? package,
    String? category,
    Map<String, dynamic>? arguments,
    List<int>? flags,
  }) => _channel.invokeMethod<void>(
    'launch',
    <String, Object?>{
      'action': action,
      'package': package,
      'category': category,
      'arguments': arguments,
      'flags': flags,
    },
  );
}
