"""Unit, filtering, chronological sort, and read-only AST tests (US-T4)."""

from __future__ import annotations

import ast
from datetime import datetime, timezone
from pathlib import Path
import sys
import uuid

import pytest

_BACKOFFICE_DIR = Path(__file__).resolve().parents[1]
if str(_BACKOFFICE_DIR) not in sys.path:
    sys.path.insert(0, str(_BACKOFFICE_DIR))

from src.metrics_analytics import (  # noqa: E402
    compute_accuracy_summary,
    compute_availability_summary,
    compute_latency_summary,
    compute_latency_vs_length,
    compute_privacy_bytes_summary,
    prepare_measurements_df,
)
from src.supabase_reader import ReadOnlySupabaseReader  # noqa: E402
from src.uuid_v7 import (  # noqa: E402
    extract_uuid_v7_datetime,
    extract_uuid_v7_timestamp_ms,
)


def make_uuid_v7(timestamp_ms: int, rand_tail: int = 1) -> str:
    """Build a deterministic valid RFC 9562 UUIDv7 from millisecond timestamp."""
    rand_a = (rand_tail >> 62) & 0x0FFF
    rand_b = rand_tail & 0x3FFFFFFFFFFFFFFF
    value = (timestamp_ms & 0xFFFFFFFFFFFF) << 80
    value |= 0x7 << 76
    value |= rand_a << 64
    value |= 0b10 << 62
    value |= rand_b
    return str(uuid.UUID(int=value))


def make_measurement_row(
    *,
    timestamp_ms: int,
    received_at: str,
    use_case: str = "askQuestion",
    provenance: str = "local",
    model: str = "Qwen3.5-0.8B",
    quantization: str = "Q4_K_M",
    first_token_ms: int = 120,
    total_ms: int = 600,
    generated_tokens: int = 20,
    tokens_per_second: float = 33.0,
    server_duration_ms: int | None = None,
    network: str = "wifi",
    thermal: str = "normal",
    routing_rule: str = "defaultLocal",
    benchmark_run_id: str | None = None,
    benchmark_status: str | None = None,
    bytes_sent: int = 0,
    accuracy_score: float | None = None,
    tail: int = 1,
) -> dict:
    row_id = make_uuid_v7(timestamp_ms, tail)
    payload: dict = {
        "id": row_id,
        "useCase": use_case,
        "provenance": provenance,
        "model": model,
        "quantization": quantization,
        "threads": 4,
        "firstTokenMs": first_token_ms,
        "totalMs": total_ms,
        "generatedTokens": generated_tokens,
        "tokensPerSecond": tokens_per_second,
        "serverDurationMs": server_duration_ms,
        "network": network,
        "thermal": thermal,
        "routingRule": routing_rule,
        "benchmarkRunId": benchmark_run_id,
        "bytesSentToCloud": bytes_sent,
    }
    if accuracy_score is not None:
        payload["accuracyScore"] = accuracy_score
    return {
        "id": row_id,
        "payload": payload,
        "received_at": received_at,
        "benchmark_status": benchmark_status,
        "device_model": "Tecno Spark 10",
    }


def test_uuid_v7_extracts_exact_utc_timestamp_and_rejects_v4() -> None:
    ts_ms = 1_765_500_000_123
    u7 = make_uuid_v7(ts_ms, rand_tail=42)
    assert extract_uuid_v7_timestamp_ms(u7) == ts_ms
    assert extract_uuid_v7_datetime(u7) == datetime.fromtimestamp(
        ts_ms / 1000.0, tz=timezone.utc
    )

    u4 = str(uuid.uuid4())
    with pytest.raises(ValueError, match="version 7"):
        extract_uuid_v7_timestamp_ms(u4)

    with pytest.raises(ValueError):
        extract_uuid_v7_timestamp_ms("not-a-uuid")


def test_sorts_strictly_by_uuidv7_never_by_received_at() -> None:
    # Mesure 1 capturée plus tôt hors ligne, synchronisée plus tard.
    early = make_measurement_row(
        timestamp_ms=1_765_500_001_000,
        received_at="2026-12-12T12:00:00Z",
        first_token_ms=90,
    )
    # Mesure 2 capturée plus tard, arrivée plus tôt côté serveur.
    late = make_measurement_row(
        timestamp_ms=1_765_500_002_000,
        received_at="2026-12-12T10:00:00Z",
        first_token_ms=150,
    )
    middle = make_measurement_row(
        timestamp_ms=1_765_500_001_500,
        received_at="2026-12-12T11:00:00Z",
        first_token_ms=110,
    )

    df = prepare_measurements_df([late, early, middle])
    assert list(df["id"]) == [early["id"], middle["id"], late["id"]]
    assert list(df["firstTokenMs"]) == [90, 110, 150]


def test_strictly_excludes_non_completed_benchmark_runs() -> None:
    run_completed = make_uuid_v7(1_765_500_000_100, rand_tail=1)
    run_running = make_uuid_v7(1_765_500_000_200, rand_tail=2)
    run_cancelled = make_uuid_v7(1_765_500_000_300, rand_tail=3)
    run_failed = make_uuid_v7(1_765_500_000_400, rand_tail=4)

    runs = [
        {"id": run_completed, "status": "completed"},
        {"id": run_running, "status": "running"},
        {"id": run_cancelled, "status": "cancelled"},
        {"id": run_failed, "status": "failed"},
    ]

    interactive = make_measurement_row(
        timestamp_ms=1_765_500_010_000,
        received_at="2026-12-12T10:01:00Z",
    )
    ok_bench = make_measurement_row(
        timestamp_ms=1_765_500_011_000,
        received_at="2026-12-12T10:01:01Z",
        use_case="benchmark",
        benchmark_run_id=run_completed,
    )
    hidden_running = make_measurement_row(
        timestamp_ms=1_765_500_012_000,
        received_at="2026-12-12T10:01:02Z",
        use_case="benchmark",
        benchmark_run_id=run_running,
    )
    hidden_cancelled = make_measurement_row(
        timestamp_ms=1_765_500_013_000,
        received_at="2026-12-12T10:01:03Z",
        use_case="benchmark",
        benchmark_run_id=run_cancelled,
    )
    hidden_failed = make_measurement_row(
        timestamp_ms=1_765_500_014_000,
        received_at="2026-12-12T10:01:04Z",
        use_case="benchmark",
        benchmark_run_id=run_failed,
    )

    df_all = prepare_measurements_df(
        [interactive, ok_bench, hidden_running, hidden_cancelled, hidden_failed],
        benchmark_runs=runs,
        only_benchmark_runs=False,
    )
    assert list(df_all["id"]) == [interactive["id"], ok_bench["id"]]

    df_bench_only = prepare_measurements_df(
        [interactive, ok_bench, hidden_running, hidden_cancelled, hidden_failed],
        benchmark_runs=runs,
        only_benchmark_runs=True,
    )
    assert list(df_bench_only["id"]) == [ok_bench["id"]]


def test_latency_accuracy_availability_privacy_and_curve_summaries() -> None:
    rows = [
        make_measurement_row(
            timestamp_ms=1_765_500_100_000,
            received_at="2026-12-12T10:00:01Z",
            provenance="local",
            routing_rule="privacy",
            first_token_ms=100,
            total_ms=400,
            generated_tokens=10,
            bytes_sent=0,
            accuracy_score=1.0,
        ),
        make_measurement_row(
            timestamp_ms=1_765_500_101_000,
            received_at="2026-12-12T10:00:02Z",
            provenance="local",
            routing_rule="defaultLocal",
            first_token_ms=200,
            total_ms=800,
            generated_tokens=30,
            bytes_sent=0,
            accuracy_score=0.5,
        ),
        make_measurement_row(
            timestamp_ms=1_765_500_102_000,
            received_at="2026-12-12T10:00:03Z",
            provenance="cloud",
            model="Qwen3.5-0.8B-cloud",
            quantization="F16",
            routing_rule="testCloud",
            first_token_ms=180,
            total_ms=520,
            server_duration_ms=120,
            generated_tokens=40,
            bytes_sent=640,
        ),
        make_measurement_row(
            timestamp_ms=1_765_500_103_000,
            received_at="2026-12-12T10:00:04Z",
            provenance="fallback",
            routing_rule="cloudFallback",
            network="offline",
            thermal="warm",
            first_token_ms=140,
            total_ms=500,
            generated_tokens=15,
            bytes_sent=0,
        ),
    ]
    df = prepare_measurements_df(rows)

    latency = compute_latency_summary(df)
    cloud_row = latency[latency["provenance"] == "cloud"].iloc[0]
    assert cloud_row["server_p50_ms"] == pytest.approx(120.0)
    assert cloud_row["network_overhead_p50_ms"] == pytest.approx(400.0)
    local_row = latency[latency["provenance"] == "local"].iloc[0]
    assert local_row["total_p50_ms"] == pytest.approx(600.0)
    assert local_row["total_p95_ms"] == pytest.approx(780.0)

    acc = compute_accuracy_summary(df)
    local_acc = acc[acc["provenance"] == "local"].iloc[0]
    assert local_acc["non_empty_rate"] == pytest.approx(1.0)
    assert local_acc["mean_accuracy_score"] == pytest.approx(0.75)

    avail = compute_availability_summary(df)
    assert avail["total_count"] == 4
    assert avail["fallback_count"] == 1
    assert avail["fallback_rate"] == pytest.approx(0.25)

    priv = compute_privacy_bytes_summary(df)
    assert priv["total_bytes_sent"] == 640
    assert priv["local_bytes_sent"] == 0
    assert priv["privacy_rule_bytes_sent"] == 0
    assert priv["privacy_invariant_ok"] is True

    # Flag violation cleanly if privacy invariant ever breaks.
    bad_df = df.copy()
    bad_df.loc[bad_df["routingRule"] == "privacy", "bytesSentToCloud"] = 128
    assert compute_privacy_bytes_summary(bad_df)["privacy_invariant_ok"] is False

    curve = compute_latency_vs_length(df)
    assert list(curve["generatedTokens"]) == [10, 15, 30, 40]


def test_read_only_supabase_reader_queries_completed_only() -> None:
    calls: list[dict] = []

    class _FakeResponse:
        def __init__(self, data: list[dict]) -> None:
            self.data = data

    class _FakeQuery:
        def __init__(self, table: str) -> None:
            self._record = {"table": table, "ops": []}
            calls.append(self._record)

        def select(self, cols: str) -> _FakeQuery:
            self._record["ops"].append(("select", cols))
            return self

        def eq(self, col: str, val: str) -> _FakeQuery:
            self._record["ops"].append(("eq", col, val))
            return self

        def order(self, col: str, *, desc: bool = False) -> _FakeQuery:
            self._record["ops"].append(("order", col, desc))
            return self

        def limit(self, n: int) -> _FakeQuery:
            self._record["ops"].append(("limit", n))
            return self

        def execute(self) -> _FakeResponse:
            return _FakeResponse([{"id": "stub"}])

    class _FakeClient:
        def table(self, name: str) -> _FakeQuery:
            return _FakeQuery(name)

    reader = ReadOnlySupabaseReader(
        url="https://example.supabase.co",
        service_role_key="service-role-test",
        client=_FakeClient(),
    )
    assert reader.fetch_completed_measurements(limit=100) == [{"id": "stub"}]
    assert reader.fetch_completed_benchmark_runs(limit=50) == [{"id": "stub"}]
    assert calls[0]["table"] == "completed_measurements_v"
    assert ("limit", 100) in calls[0]["ops"]
    assert calls[1]["table"] == "benchmark_runs"
    assert ("eq", "status", "completed") in calls[1]["ops"]


def test_ast_contains_zero_supabase_write_operations() -> None:
    forbidden_methods = {"insert", "update", "upsert", "delete", "rpc"}
    files_to_audit = [
        _BACKOFFICE_DIR / "src" / "supabase_reader.py",
        _BACKOFFICE_DIR / "app.py",
    ]
    for path in files_to_audit:
        tree = ast.parse(path.read_text(encoding="utf-8"), filename=str(path))
        for node in ast.walk(tree):
            if isinstance(node, ast.Call) and isinstance(node.func, ast.Attribute):
                # Allow pandas Series/DataFrame methods unrelated to DB if none collide;
                # none of these names belong in read-only UI/reader modules.
                assert node.func.attr not in forbidden_methods, (
                    f"Forbidden write/RPC call `.{node.func.attr}()` found in {path}"
                )
