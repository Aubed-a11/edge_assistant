/// Execution provenance of an assistant response or classification.
library;

/// Indicates where inference was executed.
enum Provenance {
  /// Executed entirely on-device.
  local,

  /// Executed via the cloud proxy endpoint.
  cloud,

  /// Fell back to local execution after a cloud or network error.
  fallback,
}
