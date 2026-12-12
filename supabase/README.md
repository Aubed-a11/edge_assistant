# Supabase — Mesures, Séries de test & Proxy Cloud (Incréments I4–I5)

Ce dossier contient les migrations SQL (I4) et l'Edge Function proxy LLM cloud
`llm-proxy` (I5).

## 1. Modèle de sécurité (RLS Mesures — I4)

- `public.measurements` (`id uuid primary key`, `payload jsonb not null`,
  `received_at timestamptz not null default now()`).
- `public.benchmark_runs` (`id uuid primary key`, `started_at`, `completed_at`,
  `status`, `total_questions`, `completed_questions`, `device_model`,
  `received_at`).
- Les rôles `anon` et `authenticated` (utilisés par l'application mobile avec
  `SUPABASE_URL` et `SUPABASE_ANON_KEY` via `--dart-define-from-file`) disposent
  **uniquement** du droit `INSERT` (couplé à `Prefer: resolution=ignore-duplicates`
  soit `ON CONFLICT (id) DO NOTHING`).
- Aucun `SELECT`, `UPDATE` ni `DELETE` n'est autorisé côté téléphone.
- Le back-office Streamlit ([tools/backoffice](../tools/backoffice/README.md))
  lit en **lecture seule** via la clé `service_role` stockée uniquement dans
  `.streamlit/secrets.toml` (ignoré par Git).

## 2. Edge Function proxy `llm-proxy` (I5)

- Code source : [`functions/llm-proxy/`](functions/llm-proxy/index.ts).
- Les clés du fournisseur cloud (`CLOUD_LLM_API_KEY`, `CLOUD_LLM_BASE_URL`) sont
  conservées exclusivement dans les **secrets Supabase** (jamais dans l'APK) :

```powershell
supabase secrets set --env-file supabase/functions/llm-proxy/.env
supabase functions deploy llm-proxy
```

- Garanties serveur de `llm-proxy` :
  - limitation de débit par fenêtre glissante (`LLM_PROXY_RATE_LIMIT_PER_MIN`, défaut `30/min`),
  - rejet immédiat HTTP `400` si `enable_thinking === true` ou `contains_sensitive_data === true`,
  - injection `chat_template_kwargs: { enable_thinking: false }` vers le serveur amont,
  - mesure et retour systématique de `server_duration_ms` pour isoler le temps serveur du réseau.

## 3. Application de la migration & tests du proxy

```powershell
supabase db push
node --test supabase/functions/llm-proxy/handler.test.ts
```
