# ADR 0004 — Moteurs locaux, plugin Vosk natif, file FIFO et suites de contrat (I3)

- **Statut** : Accepté
- **Date** : 2026-12-12
- **Incrément** : I3 (Moteurs locaux & suites de contrat)

## Contexte

L'incrément I3 remplace les faux adaptateurs d'inférence locale et d'interaction
appareil par des moteurs réels dans `packages/engine_llamacpp`,
`packages/engine_vosk`, `packages/adapters` et `app/`, tout en livrant les
suites de contrat Liskov de tous les ports et en laissant intact
`packages/engine_tflite/` pour l'implémentation Vision par l'utilisateur.

## Décisions

1. **Suites de contrat Liskov sans dépendance externe (`package:domain/contract_tests.dart`)**
   - `packages/domain` exporte désormais `contract_tests.dart` avec une suite
     de tests paramétrée (`ContractGroupFn` / `ContractTestFn`) sans aucune
     dépendance vers `test`, `flutter_test` ni `flutter`.
   - Ports couverts : `LlmPort`, `SpeechToTextPort`, `TextToSpeechPort`,
     `PhoneActionPort`, `IntentClassifierPort`, `VisionPort`, `DeviceStatePort`
     et `ConfigPort`.
   - Chaque suite est exécutée à la fois sur les `Fake*` du domaine et sur les
     adaptateurs réels. `runVisionPortContractTests` est livrée prête à l'emploi
     pour `packages/engine_tflite`.

2. **LLM local via `fllama_cpp: ^1.5.1` (`packages/engine_llamacpp`)**
   - `LlamaCppLlmAdapter` s'appuie sur `FllamaCppBackend` qui encapsule les appels
     `Fllama.instance()` avec `FllamaInferenceRequest.fromOpenAiRequest(...)`.
   - `enableThinking: false` est imposé sans dérogation possible (validé en
     amont avec `ValidationFailure` et fixé dans `OpenAiRequest`).
   - Le nombre de threads (`threads`), la taille de contexte (`contextSize`) et
     `numGpuLayers` proviennent dynamiquement de `ConfigPort` /
     `HardwareProfileSelector` (aucune constante codée en dur dans le moteur).
   - `preload()` effectue un préchargement asynchrone non bloquant (vérification
     d'existence + warmup 1 token), `generate()` convertit les réponses
     cumulatives `fllama_cpp` en deltas incrémentaux et propage
     `CancelToken` jusqu'à `fllamaCancelInference`.

3. **Reconnaissance vocale Vosk par plugin Android maison (`packages/engine_vosk`)**
   - Audit pub.dev : `vosk_flutter` (`0.3.48`) est non maintenu depuis plus de
     2 ans et incompatible avec la pile Gradle 9.5.0 / AGP 9.3.1 / Kotlin
     2.4.20 du projet (`namespace`, cibles JVM).
   - Décision : implémentation d'un plugin Flutter Android interne léger
     (`MethodChannel` + `EventChannel`) adossé aux dépendances Maven officielles
     `com.alphacephei:vosk-android:0.3.75` et `net.java.dev.jna:jna:5.14.0@aar`
     dans `packages/engine_vosk/android/`.
   - `VoskSpeechToTextAdapter` précharge hors thread principal, filtre les
     partiels vides, mappe permissions/modèles manquants en `Failure` typées,
     et annule sa souscription d'événements sans bloquer `stopListening()`.

4. **Cinq sous-adaptateurs strictement isolés (`packages/adapters/lib/src/<nom>/`)**
   - `intent_classifier` (`RuleBasedIntentClassifierAdapter`) : heuristique FR
     déterministe (< 1 ms, tolérance aux accents/casse) sans appel LLM.
   - `intents` (`AndroidPhoneActionAdapter`) : `android_intent_plus: ^6.1.0`
     avec liste blanche stricte (alarme, appel, WhatsApp, caméra, réglages,
     Wi-Fi).
   - `tts` (`FlutterTtsAdapter`) : `flutter_tts: ^4.2.5` (FR, `awaitSpeakCompletion`).
   - `device_state` (`AndroidDeviceStateAdapter`) : `MethodChannel`/`EventChannel`
     connectés à `DeviceStateBridge.kt` dans `app/android/`.
   - `config` (`LocalConfigAdapter` + `HardwareProfileSelector`) : adaptation du
     nombre de threads `[2, 4]` et des budgets mémoire selon la RAM libre.
   - Aucun import transversal entre sous-adaptateurs (vérifié par `check_dependencies.dart`).

5. **File FIFO unique `FifoModelQueue` et branchement `VisionPort` (`app/`)**
   - `QueuedLlmPort` et `QueuedVisionPort` partagent une instance unique de
     `FifoModelQueue` dans `edge_assistant_bootstrap.dart` afin qu'un seul modèle
     lourd (LLM ou Vision) s'exécute à la fois (section 3.6.2).
   - `VoicePipeline` et `AskQuestion` utilisent des `StreamIterator` explicites
     avec `unawaited(iterator.cancel())` dans `finally` pour garantir une
     annulation déterministe (sous Dart 3.14 / `FakeAsync` comme en production).
   - `buildLocalEnginesEdgeAssistantScope` expose `visionPortOverride` pour
     brancher `packages/engine_tflite` dès réception sans toucher au câblage UI.

6. **Seuil de couverture CI élargi (`tools/ci/ci.dart`)**
   - Conservation de `>= 90.0 %` pour `domain`, `application` et leur cumul, et
     ajout d'une barrière bloquante `>= 70.0 %` sur `engine_llamacpp`,
     `engine_vosk` et `adapters`.

## Conséquences

- Tous les flux locaux I3 (préchargement non bloquant US-T2, voix/texte local
  US-A1, commandes sans LLM < 200 ms US-A2, garde vie privée & avion US-A3/A4,
  annulation coopérative < 500 ms US-A6) sont couverts en CI automatisée.
- Limite connue : l'exécution sur appareil physique Tecno Spark 10 via
  `app/integration_test/local_engines_integration_test.dart` reste à valider dès
  qu'un téléphone avec les modèles GGUF/Vosk sera raccordé en ADB.
