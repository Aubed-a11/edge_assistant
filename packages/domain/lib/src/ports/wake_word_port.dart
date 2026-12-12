/// Secondary port for optional wake-word detection (stubbed in MVP).
library;

import 'package:domain/src/common/result.dart';
import 'package:domain/src/entities/transcript.dart';

/// Contract for wake-word detection engines (deferred beyond MVP).
abstract interface class WakeWordPort {
  /// Stream of wake-word detection events or typed failures.
  Stream<Result<WakeEvent>> events();

  /// Starts listening for the wake word.
  Future<Result<void>> start();

  /// Stops listening for the wake word.
  Future<Result<void>> stop();
}
