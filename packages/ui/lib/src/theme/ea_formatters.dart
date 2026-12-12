/// French locale-aware metric formatters using narrow non-breaking spaces.
library;

/// Formats measurement values consistently with French design guidelines.
abstract final class EaFormatters {
  static const String _nbsp = '\u202F';

  /// Formats [milliseconds] as `ms` under 1000 ms, or `s` with one decimal.
  static String formatDuration(int milliseconds) {
    if (milliseconds < 1000) {
      return '$milliseconds${_nbsp}ms';
    }
    final seconds = (milliseconds / 1000).toStringAsFixed(1).replaceAll(
      '.',
      ',',
    );
    return '$seconds${_nbsp}s';
  }

  /// Formats token generation throughput in `t/s`.
  static String formatTps(double tokensPerSecond) {
    final formatted = tokensPerSecond.toStringAsFixed(1).replaceAll('.', ',');
    return '$formatted${_nbsp}t/s';
  }

  /// Formats a `[0.0, 1.0]` confidence score as a whole percentage (`92 %`).
  static String formatPercent(double ratio) {
    final pct = (ratio.clamp(0, 1) * 100).round();
    return '$pct$_nbsp%';
  }

  /// Formats a byte count (`0 o` or `128 o`).
  static String formatBytes(int bytes) => '$bytes${_nbsp}o';
}
