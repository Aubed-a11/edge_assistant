"""Strictly read-only Supabase client for the Streamlit back-office (US-T4).

Security guarantee:
- Reads exclusively from `completed_measurements_v` and `benchmark_runs`
  (filtered to `status == 'completed'`).
- Contains zero mutation paths: no row creation, modification, or deletion
  methods are invoked anywhere in this module.
"""

from __future__ import annotations

from typing import Any

from supabase import create_client


class ReadOnlySupabaseReader:
    """Read-only gateway querying completed Edge Assistant measurements."""

    def __init__(
        self,
        url: str,
        service_role_key: str,
        *,
        client: Any | None = None,
    ) -> None:
        if not url.strip():
            raise ValueError("Supabase URL must be non-empty.")
        if not service_role_key.strip():
            raise ValueError("Supabase service_role_key must be non-empty.")
        self._client = (
            client if client is not None else create_client(url, service_role_key)
        )

    def fetch_completed_measurements(self, limit: int = 5000) -> list[dict[str, Any]]:
        """Read measurements whose benchmark series is either absent or completed."""
        response = (
            self._client.table("completed_measurements_v")
            .select("id, payload, received_at, benchmark_status, device_model")
            .order("id", desc=False)
            .limit(limit)
            .execute()
        )
        return list(response.data or [])

    def fetch_completed_benchmark_runs(self, limit: int = 200) -> list[dict[str, Any]]:
        """Read strictly completed benchmark run metadata rows."""
        response = (
            self._client.table("benchmark_runs")
            .select(
                "id, started_at, completed_at, status, "
                "total_questions, completed_questions, device_model"
            )
            .eq("status", "completed")
            .order("id", desc=True)
            .limit(limit)
            .execute()
        )
        return list(response.data or [])
