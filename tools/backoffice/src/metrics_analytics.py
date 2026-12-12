"""Pure analytics & strict filtering logic for the Streamlit back-office (US-T4).

Invariants enforced here:
1. Benchmark measurements (`benchmarkRunId != None`) are displayed ONLY when
   the associated `benchmark_runs` row has `status == 'completed'`.
2. Chronological ordering uses the UUIDv7 timestamp encoded in `id`
   (`measured_at_ms`), NEVER Supabase's ingestion timestamp (`received_at`).
"""

from __future__ import annotations

import json
from typing import Any, Mapping, Sequence

import pandas as pd

from src.uuid_v7 import extract_uuid_v7_datetime, extract_uuid_v7_timestamp_ms

MEASUREMENT_COLUMNS: tuple[str, ...] = (
    "id",
    "measured_at",
    "measured_at_ms",
    "received_at",
    "useCase",
    "provenance",
    "model",
    "quantization",
    "threads",
    "firstTokenMs",
    "totalMs",
    "generatedTokens",
    "tokensPerSecond",
    "serverDurationMs",
    "network_overhead_ms",
    "network",
    "thermal",
    "routingRule",
    "benchmarkRunId",
    "benchmark_status",
    "bytesSentToCloud",
    "accuracyScore",
    "device_model",
)


def _decode_payload(raw_payload: Any) -> dict[str, Any]:
    if isinstance(raw_payload, Mapping):
        return dict(raw_payload)
    if isinstance(raw_payload, str) and raw_payload.strip():
        decoded = json.loads(raw_payload)
        if isinstance(decoded, Mapping):
            return dict(decoded)
    return {}


def prepare_measurements_df(
    raw_rows: Sequence[Mapping[str, Any]],
    benchmark_runs: Sequence[Mapping[str, Any]] | None = None,
    *,
    only_benchmark_runs: bool = False,
) -> pd.DataFrame:
    """Normalize Supabase measurement rows into a chronologically sorted DataFrame.

    - Rejects any benchmark row whose status is not `'completed'`.
    - Optionally excludes non-benchmark interactive rows (`only_benchmark_runs=True`).
    - Sorts strictly ascending by `(measured_at_ms, id)`.
    """
    run_status_by_id: dict[str, str] = {}
    if benchmark_runs is not None:
        for run in benchmark_runs:
            run_id = run.get("id")
            status = run.get("status")
            if run_id is not None and status is not None:
                run_status_by_id[str(run_id)] = str(status)

    records: list[dict[str, Any]] = []
    for row in raw_rows:
        payload = _decode_payload(row.get("payload", row))
        row_id = str(payload.get("id") or row.get("id") or "").strip()
        if not row_id:
            continue

        benchmark_run_id = payload.get("benchmarkRunId")
        resolved_status = row.get("benchmark_status")
        if benchmark_run_id is not None:
            run_key = str(benchmark_run_id)
            if run_key in run_status_by_id:
                resolved_status = run_status_by_id[run_key]
            elif benchmark_runs is not None:
                # Benchmark run metadata supplied explicitly and run not found/completed.
                continue
            if resolved_status != "completed":
                continue
        elif only_benchmark_runs:
            continue

        measured_at_ms = extract_uuid_v7_timestamp_ms(row_id)
        measured_at = extract_uuid_v7_datetime(row_id)

        total_ms = payload.get("totalMs")
        server_ms = payload.get("serverDurationMs")
        network_overhead: float | None = None
        if total_ms is not None and server_ms is not None:
            network_overhead = float(max(0.0, float(total_ms) - float(server_ms)))

        records.append(
            {
                "id": row_id,
                "measured_at": measured_at,
                "measured_at_ms": measured_at_ms,
                "received_at": row.get("received_at"),
                "useCase": payload.get("useCase"),
                "provenance": payload.get("provenance"),
                "model": payload.get("model"),
                "quantization": payload.get("quantization"),
                "threads": payload.get("threads"),
                "firstTokenMs": payload.get("firstTokenMs"),
                "totalMs": total_ms,
                "generatedTokens": payload.get("generatedTokens"),
                "tokensPerSecond": payload.get("tokensPerSecond"),
                "serverDurationMs": server_ms,
                "network_overhead_ms": network_overhead,
                "network": payload.get("network"),
                "thermal": payload.get("thermal"),
                "routingRule": payload.get("routingRule"),
                "benchmarkRunId": (
                    str(benchmark_run_id) if benchmark_run_id is not None else None
                ),
                "benchmark_status": resolved_status,
                "bytesSentToCloud": payload.get("bytesSentToCloud", 0),
                "accuracyScore": payload.get("accuracyScore"),
                "device_model": row.get("device_model"),
            }
        )

    if not records:
        return pd.DataFrame(columns=list(MEASUREMENT_COLUMNS))

    df = pd.DataFrame.from_records(records, columns=list(MEASUREMENT_COLUMNS))
    numeric_cols = (
        "measured_at_ms",
        "threads",
        "firstTokenMs",
        "totalMs",
        "generatedTokens",
        "tokensPerSecond",
        "serverDurationMs",
        "network_overhead_ms",
        "bytesSentToCloud",
        "accuracyScore",
    )
    for col in numeric_cols:
        df[col] = pd.to_numeric(df[col], errors="coerce")

    df["bytesSentToCloud"] = df["bytesSentToCloud"].fillna(0).astype(int)
    df = df.sort_values(
        by=["measured_at_ms", "id"],
        ascending=[True, True],
        kind="mergesort",
    ).reset_index(drop=True)
    return df


def _nan_safe_quantile(series: pd.Series, q: float) -> float | None:
    clean = series.dropna()
    if clean.empty:
        return None
    return float(clean.quantile(q))


def compute_latency_summary(df: pd.DataFrame) -> pd.DataFrame:
    """Compute p50/p95 first-token, total, server, network, and t/s summary."""
    columns = [
        "provenance",
        "model",
        "count",
        "first_token_p50_ms",
        "first_token_p95_ms",
        "total_p50_ms",
        "total_p95_ms",
        "server_p50_ms",
        "network_overhead_p50_ms",
        "tps_median",
    ]
    if df.empty:
        return pd.DataFrame(columns=columns)

    rows: list[dict[str, Any]] = []
    grouped = df.groupby(["provenance", "model"], sort=True, dropna=False)
    for (provenance, model), group in grouped:
        rows.append(
            {
                "provenance": provenance,
                "model": model,
                "count": int(len(group)),
                "first_token_p50_ms": _nan_safe_quantile(group["firstTokenMs"], 0.50),
                "first_token_p95_ms": _nan_safe_quantile(group["firstTokenMs"], 0.95),
                "total_p50_ms": _nan_safe_quantile(group["totalMs"], 0.50),
                "total_p95_ms": _nan_safe_quantile(group["totalMs"], 0.95),
                "server_p50_ms": _nan_safe_quantile(group["serverDurationMs"], 0.50),
                "network_overhead_p50_ms": _nan_safe_quantile(
                    group["network_overhead_ms"],
                    0.50,
                ),
                "tps_median": _nan_safe_quantile(group["tokensPerSecond"], 0.50),
            }
        )
    return pd.DataFrame.from_records(rows, columns=columns)


def _is_completed_output(row: pd.Series) -> bool:
    total_ms = row.get("totalMs")
    if pd.isna(total_ms) or float(total_ms) < 0:
        return False
    use_case = row.get("useCase")
    if use_case in ("askQuestion", "benchmark"):
        tokens = row.get("generatedTokens")
        return not pd.isna(tokens) and int(tokens) > 0
    return True


def compute_accuracy_summary(df: pd.DataFrame) -> pd.DataFrame:
    """Summarize output completion rate, mean length, and annotated accuracy."""
    columns = [
        "useCase",
        "provenance",
        "model",
        "quantization",
        "count",
        "non_empty_rate",
        "mean_tokens",
        "mean_accuracy_score",
    ]
    if df.empty:
        return pd.DataFrame(columns=columns)

    rows: list[dict[str, Any]] = []
    grouped = df.groupby(
        ["useCase", "provenance", "model", "quantization"],
        sort=True,
        dropna=False,
    )
    for (use_case, provenance, model, quant), group in grouped:
        valid_flags = group.apply(_is_completed_output, axis=1)
        acc_clean = group["accuracyScore"].dropna()
        tok_clean = group["generatedTokens"].dropna()
        rows.append(
            {
                "useCase": use_case,
                "provenance": provenance,
                "model": model,
                "quantization": quant,
                "count": int(len(group)),
                "non_empty_rate": float(valid_flags.mean()),
                "mean_tokens": float(tok_clean.mean()) if not tok_clean.empty else 0.0,
                "mean_accuracy_score": (
                    float(acc_clean.mean()) if not acc_clean.empty else None
                ),
            }
        )
    return pd.DataFrame.from_records(rows, columns=columns)


def compute_availability_summary(df: pd.DataFrame) -> dict[str, Any]:
    """Compute response rate, cloud fallback rate, and routing breakdowns."""
    empty_rule = pd.DataFrame(columns=["routingRule", "count", "share"])
    empty_nt = pd.DataFrame(columns=["network", "thermal", "provenance", "count"])
    if df.empty:
        return {
            "total_count": 0,
            "response_rate": 0.0,
            "fallback_count": 0,
            "fallback_rate": 0.0,
            "by_routing_rule": empty_rule,
            "by_network_thermal": empty_nt,
        }

    total_count = int(len(df))
    valid_flags = df.apply(_is_completed_output, axis=1)
    response_rate = float(valid_flags.mean())
    fallback_count = int((df["provenance"] == "fallback").sum())
    fallback_rate = float(fallback_count / total_count)

    rule_counts = (
        df.groupby("routingRule", sort=True, dropna=False)
        .size()
        .reset_index(name="count")
    )
    rule_counts["share"] = rule_counts["count"] / float(total_count)

    nt_counts = (
        df.groupby(["network", "thermal", "provenance"], sort=True, dropna=False)
        .size()
        .reset_index(name="count")
    )

    return {
        "total_count": total_count,
        "response_rate": response_rate,
        "fallback_count": fallback_count,
        "fallback_rate": fallback_rate,
        "by_routing_rule": rule_counts,
        "by_network_thermal": nt_counts,
    }


def compute_privacy_bytes_summary(df: pd.DataFrame) -> dict[str, Any]:
    """Verify the strict 0-byte invariant on local and privacy-guarded runs."""
    empty_table = pd.DataFrame(
        columns=["provenance", "routingRule", "count", "total_bytes", "avg_bytes", "max_bytes"]
    )
    if df.empty:
        return {
            "total_bytes_sent": 0,
            "local_bytes_sent": 0,
            "privacy_rule_bytes_sent": 0,
            "privacy_invariant_ok": True,
            "by_provenance_rule": empty_table,
        }

    bytes_series = df["bytesSentToCloud"].fillna(0).astype(int)
    local_bytes = int(bytes_series[df["provenance"] == "local"].sum())
    privacy_rule_bytes = int(bytes_series[df["routingRule"] == "privacy"].sum())

    rows: list[dict[str, Any]] = []
    for (prov, rule), group in df.groupby(
        ["provenance", "routingRule"], sort=True, dropna=False
    ):
        g_bytes = group["bytesSentToCloud"].fillna(0).astype(int)
        rows.append(
            {
                "provenance": prov,
                "routingRule": rule,
                "count": int(len(group)),
                "total_bytes": int(g_bytes.sum()),
                "avg_bytes": float(g_bytes.mean()),
                "max_bytes": int(g_bytes.max()),
            }
        )
    by_prov_rule = pd.DataFrame.from_records(
        rows,
        columns=[
            "provenance",
            "routingRule",
            "count",
            "total_bytes",
            "avg_bytes",
            "max_bytes",
        ],
    )

    return {
        "total_bytes_sent": int(bytes_series.sum()),
        "local_bytes_sent": local_bytes,
        "privacy_rule_bytes_sent": privacy_rule_bytes,
        "privacy_invariant_ok": bool(local_bytes == 0 and privacy_rule_bytes == 0),
        "by_provenance_rule": by_prov_rule,
    }


def compute_latency_vs_length(df: pd.DataFrame) -> pd.DataFrame:
    """Return latency vs generated token count points ordered by token length."""
    columns = [
        "id",
        "measured_at",
        "provenance",
        "model",
        "generatedTokens",
        "totalMs",
        "firstTokenMs",
        "tokensPerSecond",
    ]
    if df.empty:
        return pd.DataFrame(columns=columns)

    subset = df[df["useCase"].isin(["askQuestion", "benchmark"])].copy()
    subset = subset.dropna(subset=["generatedTokens", "totalMs"])
    if subset.empty:
        return pd.DataFrame(columns=columns)

    subset = subset.sort_values(
        by=["generatedTokens", "measured_at_ms", "id"],
        ascending=[True, True, True],
        kind="mergesort",
    )
    return subset[columns].reset_index(drop=True)
