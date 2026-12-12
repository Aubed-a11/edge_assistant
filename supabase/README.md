# Supabase (Edge Assistant)

Ce répertoire contient :
- `migrations/` : schéma Postgres (`measurements`, `benchmark_runs`) et politiques RLS (incrément **I4**).
- `functions/` : Edge Function proxy `llm-proxy` (incrément **I5**).

Les fichiers locaux `supabase/.env`, `supabase/.temp/` et `supabase/.branches/` sont ignorés par Git.
