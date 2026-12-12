# Supabase — Mesures & Séries de test (Incrément I4)

Ce dossier contient les migrations SQL et la configuration Supabase pour
l'enregistrement idempotent des mesures (`measurements`) et des séries de
benchmark (`benchmark_runs`).

## Modèle de sécurité (RLS)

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

## Application de la migration

```powershell
supabase db push
```

## Vérification manuelle d'idempotence SQL

Exécuter deux fois le même `INSERT ... ON CONFLICT (id) DO NOTHING` avec le
même UUIDv7 : une seule ligne doit exister dans `public.measurements`, et une
requête `SELECT` ou `UPDATE` exécutée sous le rôle `anon` doit échouer.
