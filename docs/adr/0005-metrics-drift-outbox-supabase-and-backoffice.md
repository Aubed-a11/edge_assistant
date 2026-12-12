# ADR 0005 — Mesures Drift WAL, Outbox transactionnelle, Supabase RLS & Back-office Streamlit (I4)

- **Statut** : Accepté
- **Date** : 2026-12-12
- **Incrément** : I4 (Mesures et synchronisation)

## Contexte

L'incrément I4 doit persister localement le cache LLM, les mesures
d'inférence (`US-T1`), la file d'attente d'envoi (`outbox` / `US-T3`) et les
métadonnées des séries de test (`US-A7`), synchroniser ces lots de manière
idempotente vers Supabase Postgres en respectant une séparation stricte entre
l'application mobile et le back-office Streamlit (`US-T4`), sans jamais
corrompre le chronomètre par des écritures SQLite ou réseau, ni toucher à
`packages/engine_tflite/`.

## Décisions

1. **Base locale `drift` + SQLite WAL sans génération de code (`packages/adapters/lib/src/storage/`)**
   - `EdgeAssistantDatabase extends GeneratedDatabase` définit cinq tables en
     SQL pur dans `onCreate` (`cache_entries`, `measurements`,
     `outbox_entries`, `benchmark_runs`, `sync_metadata`), activant dès
     l'ouverture `PRAGMA journal_mode = WAL`, `PRAGMA synchronous = NORMAL`,
     `PRAGMA busy_timeout = 5000` et `PRAGMA foreign_keys = ON`.
   - Choix du schéma manuel plutôt que `drift_dev`/`build_runner` : aucune
     dépendance de génération dans le graphe, initialisation déterministe et
     testabilité immédiate avec `EdgeAssistantDatabase.forTesting()`.
   - `DriftMetricsAdapter.record` exécute une transaction atomique qui insère la
     mesure dans `measurements` et copie son JSON dans `outbox_entries`
     (`INSERT ... ON CONFLICT DO NOTHING`). `exportCsv()` génère un export
     RFC-4180 sur disque/chaîne comme solution de secours hors ligne.
   - `DriftOutboxAdapter` ne supprime les lignes (`DELETE FROM outbox_entries`)
     qu'après confirmation distante dans `markSent`. En cas d'échec,
     `markFailed` incrémente `attempt_count` et calcule `next_retry_at_ms`
     avec repli exponentiel (base `30 s`, plafond `1 h`, jusqu'à 10 essais).
   - `DriftBenchmarkRunStore` persiste l'état des `BenchmarkRun`, le verrou
     trans-isolats `benchmark_running` et `last_sync_at` dans `sync_metadata`.

2. **Schéma Supabase Postgres, RLS `INSERT`-only et idempotence UUIDv7 (`supabase/` & `packages/adapters/lib/src/supabase/`)**
   - Migration SQL `20261212000000_create_measurements_and_benchmark_runs.sql` :
     - `public.measurements` (`id uuid PRIMARY KEY`, `payload jsonb NOT NULL`,
       `received_at timestamptz NOT NULL DEFAULT now()`) avec contrainte
       d'égalité `(payload ->> 'id')::uuid = id`.
     - `public.benchmark_runs` (`id`, `started_at`, `completed_at`, `status`
       contrainte sur `running|completed|cancelled|failed`, `total_questions`,
       `completed_questions`, `device_model`).
     - Politiques RLS strictes : `REVOKE ALL` puis `GRANT INSERT` seul pour
       `anon` et `authenticated` (`app_insert_only_measurements` et
       `app_insert_only_benchmark_runs`). L'application ne possède ni `SELECT`,
       ni `UPDATE`, ni `DELETE`, et n'embarque jamais `service_role_key`.
     - Vue lecture seule `public.completed_measurements_v` joignant
       `measurements` et `benchmark_runs` pour masquer toute mesure issue d'une
       série non `completed`.
   - `SupabaseMeasurementStoreAdapter` utilise `upsert(..., onConflict: 'id', ignoreDuplicates: true)`
     (`Prefer: resolution=ignore-duplicates` -> `ON CONFLICT (id) DO NOTHING`),
     garantissant qu'un lot rejoué après coupure réseau ne crée aucun doublon
     même sous politique RLS `INSERT`-only. En mode non configuré
     (`SUPABASE_URL`/`SUPABASE_ANON_KEY` absents),
     `UnconfiguredRemoteMeasurementStore` retourne `NetworkFailure` pour garder
     les mesures intactes dans l'outbox SQLite sans blocage de l'UI.

3. **Pile de décorateurs `Metered -> Cached -> Queue -> Engine` et isolation du chronomètre (`app/`)**
   - L'ordre imposé en section 3.5 est câblé dans
     `buildLocalEnginesEdgeAssistantScope` :
     `MeteredLlmPort -> CachedLlmPort -> QueuedLlmPort -> LlamaCppLlmAdapter`.
   - `CachedLlmPort` calcule une clé déterministe SHA/FNV-1a 64 bits (deux
     accumulateurs 32 bits compatibles Web/VM) à partir du prompt, de la règle de
     routage et du profil matériel, et interroge `DriftCacheAdapter` sans
     jamais stocker de données personnelles côté serveur.
   - `MeteredLlmPort` et `RunBenchmark` arrêtent explicitement le `Stopwatch`
     **avant** d'appeler `MetricsPort.record(...)` : une latence SQLite ou réseau
     (testée avec un délai simulé de 250 ms) n'altère ni `firstTokenMs` ni
     `totalMs`.

4. **Synchronisation `workmanager`, pause pendant benchmark et reprise manuelle (`app/` & `packages/`)**
   - `BackgroundSyncScheduler` enregistre une tâche périodique WorkManager
     (`unmetered` Wi-Fi + `requiresDeviceIdle = true`).
   - Au démarrage d'une série de test (`BenchmarkLifecycleHook.onStarted`),
     le verrou `benchmark_running = '1'` est posé dans WAL et la tâche
     périodique est annulée ; à la fin (`onFinished`), le verrou est levé,
     la tâche périodique replanifiée et un envoi ponctuel (`oneOff`) déclenché.
   - L'isolat headless `edgeAssistantWorkmanagerDispatcher` réouvre la base WAL
     et exécute `SyncMeasurements` en respectant le repli exponentiel.
   - Un déclenchement manuel explicite par l'utilisateur (`SettingsController.syncNow`
     via le bouton « Synchroniser ») passe `ignoreBackoff: true` à
     `SyncMeasurements.execute()` afin de débloquer immédiatement les lots en
     attente dès le retour du Wi-Fi sans modifier les contrats du domaine.

5. **Back-office Streamlit en lecture seule (`tools/backoffice/`)**
   - Cinq pages (`Latence`, `Précision`, `Disponibilité`,
     `Confidentialité & octets`, `Latence vs longueur`), rafraîchissement
     toutes les 30 s (`@st.cache_data(ttl=30)` + `@st.fragment(run_every=30)`),
     déployable sur Streamlit Community Cloud avec secrets externes.
   - `prepare_measurements_df` rejette toute mesure rattachée à une série dont
     le statut n'est pas `'completed'`, extrait l'horodatage UTC depuis les
     48 bits de poids fort de l'UUIDv7 (`id`) et trie exclusivement par
     `(measured_at_ms, id)`, jamais par `received_at`.

## Conséquences

- Les critères `US-T1`, `US-T3`, `US-T4` et `US-A7` sont couverts en CI Dart,
  Flutter et Python (`pytest` + audit AST zéro écriture).
- Le proxy Edge Function `llm-proxy` et l'adaptateur LLM cloud (`CircuitBreaker`
  + `Fallback` en incrément I5) se brancheront directement sur le fournisseur
  `cloudLlmPortProvider` et `RunBenchmark` sans modifier ni `DriftMetricsAdapter`,
  ni `SupabaseMeasurementStoreAdapter`, ni le back-office Streamlit.
