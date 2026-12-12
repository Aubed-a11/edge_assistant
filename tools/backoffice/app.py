"""Back-office Streamlit en lecture seule pour Edge Assistant (US-T4).

Fonctionnalités :
- Lecture seule sur Supabase (`completed_measurements_v` + `benchmark_runs`)
  via la clé de service conservée uniquement dans `.streamlit/secrets.toml`
  ou les secrets Streamlit Community Cloud.
- Filtre strict : n'affiche jamais une série dont le statut != `'completed'`.
- Tri chronologique par date de mesure extraite de l'UUIDv7 (jamais `received_at`).
- Rafraîchissement automatique toutes les 30 secondes (`ttl=30` + `run_every=30`).
"""

from __future__ import annotations

from datetime import datetime, timezone
from pathlib import Path
import sys

import pandas as pd
import plotly.express as px
import streamlit as st

_ROOT = Path(__file__).resolve().parent
if str(_ROOT) not in sys.path:
    sys.path.append(str(_ROOT))

from src.metrics_analytics import (  # noqa: E402
    compute_accuracy_summary,
    compute_availability_summary,
    compute_latency_summary,
    compute_latency_vs_length,
    compute_privacy_bytes_summary,
    prepare_measurements_df,
)
from src.supabase_reader import ReadOnlySupabaseReader  # noqa: E402

_PLACEHOLDER_PREFIX = "YOUR_"

PAGES: tuple[str, ...] = (
    "1. Latence",
    "2. Précision",
    "3. Disponibilité",
    "4. Confidentialité & octets",
    "5. Latence vs longueur",
)


def _read_supabase_secrets() -> tuple[str, str] | None:
    try:
        section = st.secrets["supabase"]
        url = str(section["url"]).strip()
        key = str(section["service_role_key"]).strip()
    except (KeyError, FileNotFoundError):
        return None
    if not url or not key:
        return None
    if _PLACEHOLDER_PREFIX in url or key.startswith(_PLACEHOLDER_PREFIX):
        return None
    return url, key


@st.cache_data(ttl=30, show_spinner=False)
def _load_completed_data(
    url: str,
    service_role_key: str,
) -> tuple[list[dict], list[dict], str]:
    reader = ReadOnlySupabaseReader(url=url, service_role_key=service_role_key)
    measurements = reader.fetch_completed_measurements()
    runs = reader.fetch_completed_benchmark_runs()
    fetched_at = datetime.now(timezone.utc).strftime("%H:%M:%S UTC")
    return measurements, runs, fetched_at


def _fmt_ms(value: float | None) -> str:
    if value is None or pd.isna(value):
        return "—"
    return f"{value:.0f} ms"


def _render_latency_page(df: pd.DataFrame) -> None:
    st.subheader("Latence (p50 / p95, Local vs Cloud, 1er mot)")
    summary = compute_latency_summary(df)
    if summary.empty:
        st.info("Aucune mesure disponible pour ces filtres.")
        return

    c1, c2, c3, c4 = st.columns(4)
    c1.metric("Mesures affichées", f"{len(df)}")
    c2.metric("1er mot médian (p50)", _fmt_ms(df["firstTokenMs"].quantile(0.50)))
    c3.metric("Latence totale p50", _fmt_ms(df["totalMs"].quantile(0.50)))
    c4.metric("Latence totale p95", _fmt_ms(df["totalMs"].quantile(0.95)))

    fig_box = px.box(
        df,
        x="provenance",
        y="totalMs",
        color="model",
        points="all",
        hover_data=["id", "measured_at", "firstTokenMs", "serverDurationMs"],
        title="Distribution latence totale par provenance et modèle",
        labels={
            "provenance": "Provenance",
            "totalMs": "Latence totale (ms)",
            "model": "Modèle",
        },
    )
    st.plotly_chart(fig_box, use_container_width=True)

    fig_ttft = px.line(
        df,
        x="measured_at",
        y="firstTokenMs",
        color="provenance",
        markers=True,
        hover_data=["id", "model", "tokensPerSecond"],
        title="Temps avant le 1er mot (ordre chronologique UUIDv7)",
        labels={
            "measured_at": "Date de mesure (UUIDv7 UTC)",
            "firstTokenMs": "1er mot (ms)",
            "provenance": "Provenance",
        },
    )
    st.plotly_chart(fig_ttft, use_container_width=True)

    st.dataframe(summary, use_container_width=True)


def _render_accuracy_page(df: pd.DataFrame) -> None:
    st.subheader("Précision et complétude des réponses")
    summary = compute_accuracy_summary(df)
    if summary.empty:
        st.info("Aucune mesure disponible pour ces filtres.")
        return

    mean_completion = float(summary["non_empty_rate"].mean() * 100.0)
    scored = summary["mean_accuracy_score"].dropna()
    c1, c2, c3 = st.columns(3)
    c1.metric("Taux de réponses valides", f"{mean_completion:.1f} %")
    c2.metric("Tokens moyens générés", f"{df['generatedTokens'].mean():.1f}")
    c3.metric(
        "Score annoté moyen",
        f"{scored.mean() * 100:.1f} %" if not scored.empty else "Non annoté",
    )

    fig = px.bar(
        summary,
        x="model",
        y="non_empty_rate",
        color="provenance",
        barmode="group",
        facet_col="useCase",
        title="Complétude des réponses par cas d'usage, modèle et provenance",
        labels={
            "model": "Modèle",
            "non_empty_rate": "Taux valide",
            "provenance": "Provenance",
        },
    )
    fig.update_yaxes(range=[0, 1.05])
    st.plotly_chart(fig, use_container_width=True)
    st.dataframe(summary, use_container_width=True)


def _render_availability_page(df: pd.DataFrame) -> None:
    st.subheader("Disponibilité, replis (fallback) et décisions de routage")
    avail = compute_availability_summary(df)
    if avail["total_count"] == 0:
        st.info("Aucune mesure disponible pour ces filtres.")
        return

    c1, c2, c3 = st.columns(3)
    c1.metric("Total mesures", f"{avail['total_count']}")
    c2.metric("Taux de réponses", f"{avail['response_rate'] * 100:.1f} %")
    c3.metric(
        "Taux de repli local",
        f"{avail['fallback_rate'] * 100:.1f} % ({avail['fallback_count']})",
    )

    col_left, col_right = st.columns(2)
    with col_left:
        fig_rule = px.bar(
            avail["by_routing_rule"],
            x="routingRule",
            y="count",
            title="Répartition par règle de routage",
            labels={"routingRule": "Règle", "count": "Nombre"},
        )
        st.plotly_chart(fig_rule, use_container_width=True)
    with col_right:
        fig_nt = px.bar(
            avail["by_network_thermal"],
            x="network",
            y="count",
            color="provenance",
            facet_col="thermal",
            title="Provenance selon réseau et état thermique",
            labels={"network": "Réseau", "count": "Nombre"},
        )
        st.plotly_chart(fig_nt, use_container_width=True)

    st.dataframe(avail["by_routing_rule"], use_container_width=True)


def _render_privacy_page(df: pd.DataFrame) -> None:
    st.subheader("Confidentialité & octets envoyés hors du téléphone")
    priv = compute_privacy_bytes_summary(df)
    c1, c2, c3, c4 = st.columns(4)
    c1.metric("Octets totaux envoyés", f"{priv['total_bytes_sent']} o")
    c2.metric("Inférences locales", f"{priv['local_bytes_sent']} o")
    c3.metric("Règle privacy", f"{priv['privacy_rule_bytes_sent']} o")
    c4.metric(
        "Invariant 0 octet",
        "Conforme" if priv["privacy_invariant_ok"] else "VIOLATION",
    )

    if priv["by_provenance_rule"].empty:
        st.info("Aucune donnée de volume réseau pour ces filtres.")
        return

    fig = px.bar(
        priv["by_provenance_rule"],
        x="routingRule",
        y="total_bytes",
        color="provenance",
        barmode="group",
        title="Volume transmis (octets) par règle de routage et provenance",
        labels={
            "routingRule": "Règle de routage",
            "total_bytes": "Octets envoyés",
            "provenance": "Provenance",
        },
    )
    st.plotly_chart(fig, use_container_width=True)
    st.dataframe(priv["by_provenance_rule"], use_container_width=True)


def _render_latency_vs_length_page(df: pd.DataFrame) -> None:
    st.subheader("Courbe latence selon la longueur de réponse")
    curve_df = compute_latency_vs_length(df)
    if curve_df.empty:
        st.info("Aucune mesure LLM avec nombre de tokens disponible.")
        return

    fig = px.scatter(
        curve_df,
        x="generatedTokens",
        y="totalMs",
        color="provenance",
        symbol="model",
        hover_data=["id", "measured_at", "firstTokenMs", "tokensPerSecond"],
        title="Latence totale (ms) selon le nombre de tokens générés",
        labels={
            "generatedTokens": "Longueur réponse (tokens)",
            "totalMs": "Latence totale (ms)",
            "provenance": "Provenance",
        },
    )
    st.plotly_chart(fig, use_container_width=True)
    st.dataframe(curve_df, use_container_width=True)


@st.fragment(run_every=30)
def _live_dashboard(
    url: str,
    service_role_key: str,
    page: str,
    only_benchmarks: bool,
    provenance_filter: list[str],
) -> None:
    raw_rows, runs, fetched_at = _load_completed_data(url, service_role_key)
    df = prepare_measurements_df(
        raw_rows,
        benchmark_runs=runs,
        only_benchmark_runs=only_benchmarks,
    )
    if provenance_filter and not df.empty:
        df = df[df["provenance"].isin(provenance_filter)].reset_index(drop=True)

    st.caption(
        f"Mode lecture seule • Tri chronologique UUIDv7 (jamais `received_at`) • "
        f"Séries affichées : statut `completed` uniquement • Dernier relevé : {fetched_at} "
        f"(rafraîchissement auto 30 s)"
    )

    if page == PAGES[0]:
        _render_latency_page(df)
    elif page == PAGES[1]:
        _render_accuracy_page(df)
    elif page == PAGES[2]:
        _render_availability_page(df)
    elif page == PAGES[3]:
        _render_privacy_page(df)
    else:
        _render_latency_vs_length_page(df)


def main() -> None:
    """Point d'entrée principal Streamlit."""
    st.set_page_config(
        page_title="Edge Assistant — Back-office Mesures",
        layout="wide",
    )
    st.title("Edge Assistant — Observatoire des mesures (lecture seule)")

    creds = _read_supabase_secrets()
    if creds is None:
        st.warning(
            "Secrets Supabase absents ou non configurés. "
            "Copiez `tools/backoffice/.streamlit/secrets.example.toml` vers "
            "`.streamlit/secrets.toml` (ignoré par Git) et renseignez `[supabase]` "
            "`url` + `service_role_key`, ou configurez **Settings -> Secrets** "
            "dans Streamlit Community Cloud."
        )
        return

    with st.sidebar:
        page = st.radio("Pages analytiques", options=list(PAGES))
        only_benchmarks = st.checkbox(
            "Séries de test terminées uniquement",
            value=False,
        )
        provenance_filter = st.multiselect(
            "Provenance",
            options=["local", "cloud", "fallback"],
            default=["local", "cloud", "fallback"],
        )
        if st.button("Rafraîchir maintenant"):
            _load_completed_data.clear()

    url, key = creds
    _live_dashboard(
        url=url,
        service_role_key=key,
        page=page,
        only_benchmarks=only_benchmarks,
        provenance_filter=provenance_filter,
    )


if __name__ == "__main__":
    main()
