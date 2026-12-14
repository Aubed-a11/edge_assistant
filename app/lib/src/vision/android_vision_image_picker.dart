/// Android platform-channel image picker wiring camera & gallery to Vision.
library;

import 'package:domain/domain.dart';
import 'package:flutter/services.dart';
import 'package:ui/ui.dart';

/// Acquires camera or gallery images via `VisionImageBridge` in `MainActivity`.
class AndroidVisionImagePicker {
  /// Creates an [AndroidVisionImagePicker].
  const new({
    MethodChannel? channel,
  }) : _channel = channel ?? _defaultChannel;

  static const MethodChannel _defaultChannel = MethodChannel(
    'com.edgeassistant.edge_assistant/vision_image',
  );

  final MethodChannel _channel;

  /// Launches the native camera or gallery chooser and returns JPEG bytes,
  /// or `Success(null)` when the user cancels.
  Future<Result<ImageBytes?>> pick(VisionImageSource source) async {
    try {
      final raw = await _channel.invokeMapMethod<String, Object?>(
        'pickImage',
        <String, Object>{'source': source.name},
      );
      if (raw == null) {
        return const Success<ImageBytes?>(null);
      }

      final bytes = raw['bytes'];
      final width = raw['width'];
      final height = raw['height'];
      if (bytes is! Uint8List ||
          bytes.isEmpty ||
          width is! int ||
          height is! int ||
          width <= 0 ||
          height <= 0) {
        return const Err(
          InferenceFailure(
            message: 'Image capturée invalide ou vide.',
          ),
        );
      }

      return Success<ImageBytes?>(
        ImageBytes(bytes: bytes, width: width, height: height),
      );
    } on MissingPluginException {
      return const Err(
        InferenceFailure(
          message: 'Capture photo indisponible sur cette plateforme.',
        ),
      );
    } on PlatformException catch (error) {
      return Err(
        InferenceFailure(
          message: error.message ?? 'Impossible de charger la photo.',
          cause: error,
        ),
      );
    } on Object catch (error) {
      return Err(
        InferenceFailure(
          message: "Erreur inattendue lors de la sélection d'image.",
          cause: error,
        ),
      );
    }
  }
}
