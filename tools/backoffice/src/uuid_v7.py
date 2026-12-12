"""UUIDv7 (RFC 9562) timestamp extraction helpers for measurement ordering."""

from __future__ import annotations

from datetime import datetime, timezone
import uuid


def extract_uuid_v7_timestamp_ms(uuid_str: str) -> int:
    """Extract the 48-bit Unix epoch millisecond timestamp from a UUIDv7.

    Raises:
        ValueError: If `uuid_str` is malformed or is not a version 7 UUID.
    """
    if not isinstance(uuid_str, str) or not uuid_str.strip():
        raise ValueError("UUIDv7 string must be non-empty.")
    try:
        parsed = uuid.UUID(uuid_str.strip())
    except (ValueError, AttributeError) as exc:
        raise ValueError(f"Invalid UUID string: {uuid_str!r}") from exc

    version_nibble = (parsed.int >> 76) & 0xF
    if version_nibble != 7:
        raise ValueError(
            f"Expected UUIDv7 (version 7), got version {version_nibble}: {uuid_str!r}"
        )

    return parsed.int >> 80


def extract_uuid_v7_datetime(uuid_str: str) -> datetime:
    """Extract the UTC creation datetime encoded in a UUIDv7."""
    timestamp_ms = extract_uuid_v7_timestamp_ms(uuid_str)
    return datetime.fromtimestamp(timestamp_ms / 1000.0, tz=timezone.utc)
