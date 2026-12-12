# Rapport QA — Incrément I3 (Moteurs locaux & suites de contrat)

- **Date** : 2026-12-12
- **Périmètre** : `packages/domain` (`contract_tests.dart`), `packages/engine_llamacpp`, `packages/engine_vosk`, `packages/adapters`, `app/` (`FifoModelQueue`, pont natif Android, racine de composition, tests d'acceptation & intégration), `tools/ci/ci.dart`.
- **Statut `packages/engine_tflite/`** : **Intact** (`git status --short -- packages/engine_tflite` strictement vide). La suite de contrat `VisionPort` est livrée dans [`vision_port_contract.dart`](../../packages/domain/lib/src/testing/vision_port_contract.dart) et documentée dans [`vision-port-contract-guide.md`](../vision-port-contract-guide.md).

---

## 1. Analyse statique & garde-fous architecture

- `dart analyze --fatal-infos --fatal-warnings packages/domain packages/application tools/ci` : **0 issue**.
- `flutter analyze --fatal-infos --fatal-warnings packages/engine_llamacpp packages/engine_vosk packages/engine_tflite packages/adapters packages/ui app` : **0 issue**.
- `dart run tools/ci/check_dependencies.dart` : **passé** (`8` packages vérifiés, aucun cycle `lakos`, aucun Flutter dans `domain`, aucun import croisé entre adaptateurs ni sous-adaptateurs de `packages/adapters/lib/src/<nom>/`, aucune fuite `.gguf`/`.tflite`/`.env`).
- `dart test tools/ci/dependency_checker_test.dart` : **9/9 passés**.

---

## 2. Suites de tests & couverture LCOV

| Package | Tests passés | Couverture LCOV (lignes) | Seuil CI | Statut |
| --- | --- | --- | --- | --- |
| `packages/domain` | 58/58 | 95.91 % (1197/1248) | >= 90.0 % | Passé |
| `packages/application` | 29/29 | 94.15 % (451/479) | >= 90.0 % | Passé |
| Cumul cœur (`domain + application`) | 87/87 | 95.43 % (1648/1727) | >= 90.0 % | Passé |
| `packages/engine_llamacpp` | 16/16 | 79.00 % (158/200) | >= 70.0 % | Passé |
| `packages/engine_vosk` | 10/10 | 84.18 % (149/177) | >= 70.0 % | Passé |
| `packages/engine_tflite` | 1/1 | — (réservé utilisateur) | — | Passé |
| `packages/adapters` | 31/31 | 89.96 % (215/239) | >= 70.0 % | Passé |
| `packages/ui` | 15/15 | — | — | Passé |
| `app` | 7/7 | — | — | Passé |
| `tools/ci/dependency_checker_test.dart` | 9/9 | — | — | Passé |

Total : **176/176 tests passés** via `dart run tools/ci/ci.dart` (`ALL CI CHECKS PASSED.`).

---

## 3. Matrice d'acceptation fonctionnelle & technique I3

| Critère | Preuve automatisée | Statut |
| --- | --- | --- |
| **US-T2** : préchargement non bloquant | [`i3_acceptance_test.dart`](../../app/test/i3_acceptance_test.dart) (`US-T2 & US-A1`) | Passé (widget harness) |
| **US-A1** : push-to-talk STT -> LLM (`enableThinking: false`) -> TTS phrase par phrase | [`i3_acceptance_test.dart`](../../app/test/i3_acceptance_test.dart) + [`llama_cpp_llm_adapter_test.dart`](../../packages/engine_llamacpp/test/llama_cpp_llm_adapter_test.dart) | Passé (mocks FFI/canaux) |
| **US-A2** : commandes liste blanche (< 200 ms sans LLM) et rejet hors liste blanche | [`i3_acceptance_test.dart`](../../app/test/i3_acceptance_test.dart) + [`android_phone_action_adapter_test.dart`](../../packages/adapters/test/android_phone_action_adapter_test.dart) | Passé (widget harness) |
| **US-A3 & US-A4** : garde vie privée & mode avion (0 octet cloud) | [`i3_acceptance_test.dart`](../../app/test/i3_acceptance_test.dart) + [`ask_question_test.dart`](../../packages/application/test/ask_question_test.dart) | Passé |
| **US-A6** : annulation coopérative `< 500 ms` (LLM + STT + TTS) | [`i3_acceptance_test.dart`](../../app/test/i3_acceptance_test.dart) (`US-A6`) | Passé |
| **Section 3.6.2** : file FIFO unique `FifoModelQueue` (`LlmPort` / `VisionPort`) | [`fifo_model_queue_test.dart`](../../app/test/fifo_model_queue_test.dart) | Passé |
| **Contrat `VisionPort`** livré pour `packages/engine_tflite` | [`vision_port_contract.dart`](../../packages/domain/lib/src/testing/vision_port_contract.dart) + [`contract_fakes_test.dart`](../../packages/domain/test/contract_fakes_test.dart) | Passé |

---

## 4. Build Android & validation sur appareil physique

- **Compilation APK debug Android** (`flutter build apk --debug` dans `app/`, AGP `9.3.1`, Gradle `9.5.0`, Kotlin `2.4.20`, `minSdk = 28`) : **réussie** (`app/build/app/outputs/flutter-apk/app-debug.apk`, `264 684 935` octets, incluant les bibliothèques natives `fllama_cpp`, `vosk-android:0.3.75` et `jna:5.14.0@aar`).
- **Exécution sur appareil physique (Tecno Spark 10)** : **non exécutée dans cette session** car `adb devices -l` ne rapporte aucun appareil branché (`List of devices attached` vide).
- **Commandes à exécuter dès connexion USB du Tecno Spark 10** :

```powershell
# 1. Pousser le modèle GGUF et le modèle Vosk FR dans le répertoire privé de l'application
adb shell run-as com.edgeassistant.edge_assistant mkdir -p files
adb push C:\chemin\vers\qwen2.5-0.5b-instruct-q4_k_m.gguf /data/local/tmp/model.gguf
adb shell "run-as com.edgeassistant.edge_assistant cp /data/local/tmp/model.gguf files/model.gguf"

# Pour Vosk (dossier décompressé vosk-model-small-fr-0.22 renommé en vosk-model-small-fr)
adb push C:\chemin\vers\vosk-model-small-fr /data/local/tmp/vosk-model-small-fr
adb shell "run-as com.edgeassistant.edge_assistant cp -r /data/local/tmp/vosk-model-small-fr files/vosk-model-small-fr"

# 2. Exécuter la suite d'intégration native sur le téléphone
cd C:\dev\edge_assistant\app
flutter test integration_test/local_engines_integration_test.dart
```
