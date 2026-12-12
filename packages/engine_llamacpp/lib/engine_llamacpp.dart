/// Local llama.cpp engine adapter for Edge Assistant.
library;

import 'package:domain/domain.dart';

export 'package:engine_llamacpp/src/llama_backend.dart';
export 'package:engine_llamacpp/src/llama_cpp_llm_adapter.dart';

/// Identifier of the llama.cpp engine package.
const String engineLlamacppPackageName = 'engine_llamacpp';

/// Returns the dependency summary for smoke verification in I0.
String describeEngineLlamacppAdapter() =>
    '$engineLlamacppPackageName -> $domainPackageName';
