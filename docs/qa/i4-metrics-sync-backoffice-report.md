# Rapport QA — Incrément I4 (Mesures, Drift WAL, Supabase & Back-office)

- **Date** : 2026-12-12
- **Périmètre** : `packages/domain` (`contract_tests.dart` étendu), `packages/application` (`SyncMeasurements`, isolation chronomètre `RunBenchmark`), `packages/adapters` (`storage/`, `supabase/`), `packages/ui` (hooks de cycle de vie `BenchmarkLifecycleHook`, synchro manuelle & chargement `lastSyncAt`), `app/` (`MeteredLlmPort`, `MeteredVisionPort`, `CachedLlmPort`, `BackgroundSyncScheduler`, racine de composition), `supabase/`, `tools/backoffice/`.
- **Statut `packages/engine_tflite/`** : **Intact** (`git status --short -- packages/engine_tflite` strictement vide).
- **Statut Git I4** : Non commité localement (en attente de validation utilisateur avant commit/push et avant I5).

---

## 1. Analyse statique & garde-fous architecture

- `dart analyze --fatal-infos --fatal-warnings packages/domain packages/application tools/ci` : **0 issue**.
- `flutter analyze --fatal-infos --fatal-warnings packages/engine_llamacpp packages/engine_vosk packages/engine_tflite packages/adapters packages/ui app` : **0 issue**.
- `dart run tools/ci/check_dependencies.dart` : **passé** (`8` packages vérifiés, aucun cycle `lakos`, aucun Flutter/`drift`/`supabase`/`workmanager` dans `domain`, `application` ou `ui`, aucun import croisé entre adaptateurs ni sous-adaptateurs de `packages/adapters/lib/src/<nom>/`, aucun secret ou `.venv` suivi).
- `dart test tools/ci/dependency_checker_test.dart` : **9/9 passés**.
- Audit AST Python (`test_ast_contains_zero_supabase_write_operations` dans [`test_backoffice.py`](../../tools/backoffice/tests/test_backoffice.py)) : **0** appel `.insert()`, `.update()`, `.upsert()`, `.delete()` ou `.rpc()` dans [`supabase_reader.py`](../../tools/backoffice/src/supabase_reader.py) et [`app.py`](../../tools/backoffice/app.py).

---

## 2. Suites de tests & couverture LCOV (`dart run tools/ci/ci.dart` & `pytest`)

| Composant | Tests passés | Couverture LCOV (lignes) | Seuil CI | Statut |
| --- | --- | --- | --- | --- |
| `packages/domain` | 73/73 | 95.65 % (1428/1493) | >= 90.0 % | Passé |
| `packages/application` | 31/31 | 94.17 % (452/480) | >= 90.0 % | Passé |
| Cumul cœur (`domain + application`) | 104/104 | 95.29 % (1880/1973) | >= 90.0 % | Passé |
| `packages/engine_llamacpp` | 16/16 | 79.00 % (158/200) | >= 70.0 % | Passé |
| `packages/engine_vosk` | 10/10 | 84.18 % (149/177) | >= 70.0 % | Passé |
| `packages/engine_tflite` | 1/1 | — (réservé utilisateur) | — | Passé |
| `packages/adapters` | 53/53 | 89.91 % (517/575) | >= 70.0 % | Passé |
| `packages/ui` | 15/15 | — | — | Passé |
| `app` | 15/15 | — | — | Passé |
| `tools/ci/dependency_checker_test.dart` | 9/9 | — | — | Passé |
| `tools/backoffice` (`pytest`) | 6/6 | — | 100 % passés | Passé |

Total : **223/223** tests Dart/Flutter (`ALL CI CHECKS PASSED.`) + **6/6** tests Python `pytest` (`0` échec, `0` skipped).

---

## 3. Matrice d'acceptation fonctionnelle & technique I4

| Critère | Preuve automatisée | Statut |
| --- | --- | --- |
| **US-T1** : capture complète UUIDv7 -> t/s, SQLite WAL + export CSV RFC-4180 | [`drift_storage_adapter_test.dart`](../../packages/adapters/test/drift_storage_adapter_test.dart) + [`i4_acceptance_test.dart`](../../app/test/i4_acceptance_test.dart) | Passé (in-memory & fichier WAL) |
| **US-T3** : outbox transactionnelle, coupure réseau mi-envoi sans perte, suppression post-confirmation, repli manuel (`ignoreBackoff`) | [`i4_acceptance_test.dart`](../../app/test/i4_acceptance_test.dart) + [`sync_measurements_test.dart`](../../packages/application/test/sync_measurements_test.dart) | Passé |
| **Idempotence UUIDv7** (`ON CONFLICT (id) DO NOTHING` / RLS `INSERT`-only) | [`remote_measurement_store_contract.dart`](../../packages/domain/lib/src/testing/remote_measurement_store_contract.dart) + [`supabase_measurement_store_adapter_test.dart`](../../packages/adapters/test/supabase_measurement_store_adapter_test.dart) | Passé |
| **Isolation du chronomètre** (SQLite + I/O exclus de `firstTokenMs`/`totalMs`) | [`metered_and_cached_decorators_test.dart`](../../app/test/metered_and_cached_decorators_test.dart) + [`run_benchmark_test.dart`](../../packages/application/test/run_benchmark_test.dart) (`_SlowMetricsPort` 250 ms) | Passé |
| **Section 3.5** (`Metered -> Cached -> Queue -> Engine`) & cache local | [`metered_and_cached_decorators_test.dart`](../../app/test/metered_and_cached_decorators_test.dart) | Passé |
| **US-A7** : mode test statique, pause/reprise WorkManager (`benchmark_running`), enregistrement `BenchmarkRun` | [`background_sync_scheduler_test.dart`](../../app/test/background_sync_scheduler_test.dart) + [`i4_acceptance_test.dart`](../../app/test/i4_acceptance_test.dart) | Passé |
| **US-T4** : back-office Streamlit lecture seule (5 pages, `completed` uniquement, tri UUIDv7, rafraîchissement 30 s) | [`test_backoffice.py`](../../tools/backoffice/tests/test_backoffice.py) (6/6 passés) + compilation [`app.py`](../../tools/backoffice/app.py) | Passé |

---

## 4. Build Android & état appareil physique

- **Compilation APK debug Android** (`flutter build apk --debug` dans `app/`) : **réussie** (`app/build/app/outputs/flutter-apk/app-debug.apk`, **337 513 442 octets**, incluant `drift`, `sqlite3`, `supabase_flutter`, `workmanager`, `fllama_cpp` et `engine_vosk`).
- **Appareil physique (Tecno Spark 10)** : `adb devices -l` ne détecte aucun téléphone connecté (`List of devices attached` vide) ; la validation en ligne réelle contre une instance Supabase distante et le réveil réel WorkManager sur appareil restent donc à exécuter dès connexion du téléphone et déploiement du schéma [`20261212000000_create_measurements_and_benchmark_runs.sql`](../../supabase/migrations/20261212000000_create_measurements_and_benchmark_runs.sql).
