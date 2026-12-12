# Rapport QA — Incrément I5 (Cloud, Proxy `llm-proxy`, Disjoncteur & Repli)

- **Date** : 2026-12-12
- **Commit I4 poussé** : `363f914` (`main -> origin/main`)
- **Périmètre I5** : [`supabase/functions/llm-proxy/`](../../supabase/functions/llm-proxy/handler.ts), [`cloud_llm_adapter.dart`](../../packages/adapters/lib/src/cloud/cloud_llm_adapter.dart), `packages/domain` ([`token.dart`](../../packages/domain/lib/src/entities/token.dart)), `packages/application` ([`ask_question.dart`](../../packages/application/lib/src/use_cases/ask_question.dart), [`run_benchmark.dart`](../../packages/application/lib/src/use_cases/run_benchmark.dart)), `packages/ui` ([`assistant_controller.dart`](../../packages/ui/lib/src/state/assistant_controller.dart)), `app/` ([`circuit_breaker_llm_port.dart`](../../app/lib/src/decorators/circuit_breaker_llm_port.dart), [`fallback_llm_port.dart`](../../app/lib/src/decorators/fallback_llm_port.dart), [`circuit_aware_device_state_port.dart`](../../app/lib/src/decorators/circuit_aware_device_state_port.dart), [`cached_llm_port.dart`](../../app/lib/src/decorators/cached_llm_port.dart), [`metered_llm_port.dart`](../../app/lib/src/decorators/metered_llm_port.dart), [`edge_assistant_bootstrap.dart`](../../app/lib/src/bootstrap/edge_assistant_bootstrap.dart)).
- **Statut `packages/engine_tflite/`** : **Intact** (`git status --short -- packages/engine_tflite` strictement vide).
- **Statut Git I5** : Non commité localement (en attente de validation utilisateur avant commit/push et avant I6).

---

## 1. Analyse statique, architecture & garde-fous secrets

- `dart analyze --fatal-infos --fatal-warnings packages/domain packages/application tools/ci` : **0 issue**.
- `flutter analyze --fatal-infos --fatal-warnings packages/engine_llamacpp packages/engine_vosk packages/engine_tflite packages/adapters packages/ui app` : **0 issue**.
- `dart run tools/ci/check_dependencies.dart` : **passé** (`8` packages vérifiés, aucun cycle `lakos`, aucun import croisé entre adaptateurs ni entre sous-adaptateurs de `packages/adapters/lib/src/<nom>/`, dont `cloud/` totalement isolé de `supabase/`).
- `dart test tools/ci/dependency_checker_test.dart` : **9/9 passés**.
- Audit source mobile (`I5 Exit Gate` dans [`i5_acceptance_test.dart`](../../app/test/i5_acceptance_test.dart)) : **0** occurrence de clés fournisseur (`CLOUD_LLM_API_KEY`, `OPENAI_API_KEY`, `GROQ_API_KEY`, `ANTHROPIC_API_KEY`, `service_role_key`, `SUPABASE_SERVICE_ROLE_KEY`, préfixes `sk-proj-`/`gsk_`) dans `packages/` et `app/lib/`.
- Audit binaire APK (`app/build/app/outputs/flutter-apk/app-debug.apk`, **337 543 396 octets**, `52` entrées `.dex`/`.json`/`.bin`/`.dart`/`.txt`/`flutter_assets/*` analysées via `zipfile`) : **0 hit** (`hits=0`).

---

## 2. Suites de tests & couverture LCOV

| Composant | Tests passés | Couverture LCOV (lignes) | Seuil CI | Statut |
| --- | --- | --- | --- | --- |
| `packages/domain` | 73/73 | 95.67 % (1435/1500) | >= 90.0 % | Passé |
| `packages/application` | 32/32 | 94.12 % (464/493) | >= 90.0 % | Passé |
| Cumul cœur (`domain + application`) | 105/105 | 95.28 % (1899/1993) | >= 90.0 % | Passé |
| `packages/engine_llamacpp` | 16/16 | 79.00 % (158/200) | >= 70.0 % | Passé |
| `packages/engine_vosk` | 10/10 | 84.18 % (149/177) | >= 70.0 % | Passé |
| `packages/engine_tflite` | 1/1 | — (réservé utilisateur) | — | Passé |
| `packages/adapters` | 64/64 | 89.61 % (647/722) | >= 70.0 % | Passé |
| `packages/ui` | 15/15 | — | — | Passé |
| `app` | 22/22 | — | — | Passé |
| `tools/ci/dependency_checker_test.dart` | 9/9 | — | — | Passé |
| `supabase/functions/llm-proxy/handler.test.ts` (`node --test`) | 7/7 | — | 100 % passés | Passé |
| `tools/backoffice` (`pytest`) | 6/6 | — | 100 % passés | Passé |

Total : **242/242** tests Dart/Flutter (`ALL CI CHECKS PASSED.`) + **7/7** tests Node TypeScript (`llm-proxy`) + **6/6** tests Python (`pytest`). Aucun test ignoré (`skipped = 0`).

---

## 3. Matrice d'acceptation I5

| Critère | Preuve automatisée | Statut |
| --- | --- | --- |
| Proxy Edge Function `llm-proxy` (clé serveur, rate-limit `429` + `Retry-After`, `enable_thinking: false`, `server_duration_ms` SSE/JSON, erreurs sans fuite) | [`handler.test.ts`](../../supabase/functions/llm-proxy/handler.test.ts) (`node --test` : 7/7) | Passé |
| Contrat Liskov `LlmPort` sur `CloudLlmAdapter` + loopback `HttpServer` SSE/JSON + blocage `PrivacyPolicy` | [`cloud_llm_adapter_test.dart`](../../packages/adapters/test/cloud_llm_adapter_test.dart) (11/11) | Passé |
| `CircuitBreakerLlmPort`, `FallbackLlmPort`, `CircuitAwareDeviceStatePort` et pile `Metered -> Cached -> Fallback -> CircuitBreaker -> Cloud` | [`cloud_resilience_decorators_test.dart`](../../app/test/cloud_resilience_decorators_test.dart) (4/4) | Passé |
| **US-A5** (« Pourquoi local ? », `serverDurationMs`, règle décisive, trace, `0 o` sur PII) | [`i5_acceptance_test.dart`](../../app/test/i5_acceptance_test.dart) | Passé |
| Coupure réseau en pleine requête -> repli local immédiat (`Repli local`) sans blocage & bascule Règle 3 (`Disponibilité`) après 3 échecs | [`i5_acceptance_test.dart`](../../app/test/i5_acceptance_test.dart) | Passé |
| Aucune clé fournisseur cloud / `service_role` dans le code mobile ni dans l'APK compilé | [`i5_acceptance_test.dart`](../../app/test/i5_acceptance_test.dart) + scan binaire `zipfile` (`0` hit) | Passé |

---

## 4. Build Android & état appareil physique

- **Compilation APK debug Android** (`flutter build apk --debug` dans `app/`) : **réussie** (`app/build/app/outputs/flutter-apk/app-debug.apk`, **337 543 396 octets**).
- **Appareil physique (Tecno Spark 10)** : `adb devices -l` ne détecte aucun téléphone branché (`List of devices attached` vide) ; l'essai en ligne réel vers `llm-proxy` déployé sur Supabase reste à valider sur appareil en **I6**.
