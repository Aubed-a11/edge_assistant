/// Pure Dart RFC 9562 UUIDv7 value object with timestamp extraction.
library;

import 'dart:math';

import 'package:meta/meta.dart';

/// Canonical RFC 9562 UUID version 7 identifier.
///
/// Embeds a 48-bit UTC millisecond timestamp in the most significant bits so
/// identifiers sort chronologically by measurement creation time.
@immutable
final class UuidV7 implements Comparable<UuidV7> {
  const new _(this.value);

  /// Generates a new RFC 9562 [UuidV7] identifier.
  ///
  /// Optional [now] and [random] callbacks can be provided for deterministic
  /// tests.
  factory generate({
    DateTime Function()? now,
    Random? random,
  }) {
    final clock = now ?? () => DateTime.now().toUtc();
    final rng = random ?? _defaultRandom;
    final ms = clock().toUtc().millisecondsSinceEpoch;
    if (ms < 0) {
      throw ArgumentError.value(
        ms,
        'now',
        'UUIDv7 timestamp cannot be before Unix epoch.',
      );
    }

    final bytes = List<int>.filled(16, 0);
    bytes[0] = (ms >> 40) & 0xff;
    bytes[1] = (ms >> 32) & 0xff;
    bytes[2] = (ms >> 24) & 0xff;
    bytes[3] = (ms >> 16) & 0xff;
    bytes[4] = (ms >> 8) & 0xff;
    bytes[5] = ms & 0xff;

    final randA = rng.nextInt(1 << 12);
    bytes[6] = 0x70 | ((randA >> 8) & 0x0f);
    bytes[7] = randA & 0xff;

    bytes[8] = 0x80 | rng.nextInt(1 << 6);
    for (var i = 9; i < 16; i++) {
      bytes[i] = rng.nextInt(256);
    }

    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    final formatted =
        '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
        '${hex.substring(20, 32)}';
    return UuidV7._(formatted);
  }

  /// Parses a canonical [UuidV7] string or throws a [FormatException].
  factory parse(String raw) {
    final normalized = raw.trim().toLowerCase();
    if (!_uuidV7Pattern.hasMatch(normalized)) {
      throw FormatException('Invalid UUIDv7 string: "$raw".');
    }
    return UuidV7._(normalized);
  }

  static final Random _defaultRandom = Random.secure();

  static final RegExp _uuidV7Pattern = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-7[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
  );

  /// Attempts to parse [raw] as a [UuidV7], returning `null` if invalid.
  static UuidV7? tryParse(String raw) {
    final normalized = raw.trim().toLowerCase();
    if (!_uuidV7Pattern.hasMatch(normalized)) return null;
    return UuidV7._(normalized);
  }

  /// Lowercase canonical 36-character UUIDv7 string (`8-4-4-4-12`).
  final String value;

  /// Extracts the embedded UTC creation timestamp from the top 48 bits.
  DateTime get timestamp {
    final hex48 = '${value.substring(0, 8)}${value.substring(9, 13)}';
    final ms = int.parse(hex48, radix: 16);
    return DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
  }

  @override
  int compareTo(UuidV7 other) => value.compareTo(other.value);

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is UuidV7 && other.value == value);

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => value;
}
