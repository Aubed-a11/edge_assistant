/// Secondary port for deterministic command vs question classification.
library;

import 'package:domain/src/common/result.dart';
import 'package:domain/src/entities/intent.dart';

/// Contract for classifying transcribed text before invoking any LLM.
abstract interface class IntentClassifierPort {
  /// Classifies [text] as an allowlisted command, a question, or `null`.
  Future<Result<Intent?>> classify(String text);
}
