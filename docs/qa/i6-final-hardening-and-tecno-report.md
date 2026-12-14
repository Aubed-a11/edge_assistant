# Rapport QA Final — Incrément I6 (Durcissement, Stabilisation & Validation Tecno Spark 10)

- **Date** : 2026-12-14
- **Référence** : `docs/prompt-implementation-multi-agents.md` (sections 6, 7.2, 7.3 et 8)
- **Appareil de référence validé** : **Tecno Spark 10 (`TECNO_KI5q`)**, série `099573735B000604`, Android 13 (API 33), `arm64-v8a`, 8 Go RAM, `360 × 806 dp`
- **Modèle LLM mesuré sur l'appareil** : `qwen-q4_k_m.gguf` (`547 308 768` octets = `522 MiB`, `Qwen3.5-0.8B` Q4_K_M, `enableThinking: false`)
- **Périmètre `packages/engine_tflite/`** : **strictement intouché** (`git status --short -- packages/engine_tflite` vide)

---

## 1. Tableau des Budgets & Métriques Réelles (Section 7.3)

| Critère (Section 7.3) | Objectif | Mesure observée (Tecno Spark 10 `TECNO_KI5q` / CI) | Statut |
|---|---|---|---|
| Préchargement froid LLM (`qwen-q4_k_m.gguf`) | Non bloquant (~15 s réf.) | **`6 883 ms`** (1er lancement froid `11 872 ms`, `threads=4`, `ctx=2048`) | **PASS** |
| Débit LLM local à chaud (`32` jetons, 3 requêtes) | `~5 t/s` (`>= 4.25 t/s` en debug) | Q1 : **`4.34 t/s`** (`1er jeton 3 423 ms`, `10 789 ms`) · Q2 : **`4.35 t/s`** (`1 866 ms`, `9 214 ms`) · Q3 : **`4.66 t/s`** (`1 763 ms`, `8 631 ms`) | **PASS** |
| Latence commande locale autorisée (`US-A2`) | `< 200 ms` | **`53 ms`** (sur Tecno Spark 10, `IntentKind.command`, 0 appel LLM) | **PASS** |
| Latence d'annulation en cours de génération (`US-A6`) | `< 500 ms` | **`9 ms`** (mesure précédente `21 ms`) | **PASS** |
| Fluidité UI pendant génération LLM (`118` frames) | Aucun gel `> 100 ms` | `maxBuildMs = 79.6 ms`, `maxRasterMs = 7.7 ms`, `p95TotalMs = 34.4 ms` | **PASS** |
| Mémoire RSS en pointe (LLM chargé + génération) | `< 3 Go` | **`1 297.6 MiB`** (RSS courant `1 270.8 MiB`) | **PASS** |
| Mémoire au démarrage froid `MainActivity` (`dumpsys meminfo`) | `< 3 Go` et 0 crash | `TOTAL PSS = 315 351 KB (~308 MiB)`, `TOTAL RSS = 414 938 KB (~405 MiB)`, **0 erreur fatale** (`logcat`) | **PASS** |
| Persistance SQLite WAL sur appareil | Intégrité & CSV prêts | `count = 3` mesures, `csvLines = 4` (en-tête + 3 lignes) | **PASS** |
| Absence modèle Vosk optionnel | Repli propre sans crash | `ModelNotReadyFailure` propre (`vosk-model-small-fr` absent du stockage interne) | **PASS** |
| Contraste WCAG 2.1 AA (`EaColors`) | `>= 4.5:1` | 18/18 paires vérifiées automatiquement (`accessibility_test.dart`) | **PASS** |
| Cibles tactiles & zoom `1.5×` sur `360 × 806 dp` | `>= 48 dp`, 0 overflow | 100 % conforme sur Assistant, Vision, `WhyLocalSheet`, `SettingsSheet` | **PASS** |
| Budget GPU PowerVR GE8320 (`EaVoiceOrb`) | `<= 64` points, `<= 30 FPS`, 0 `BackdropFilter` | Vérifié par test automatisé + `dependency_checker` | **PASS** |

---

## 2. Stabilisations & Fonctionnalités MVP Complétées (I6)

Strictement circonscrites aux 2 cas d'usage du MVP (Assistant vocal/texte + Classification d'images) :

1. **Accessibilité & Mise en page `1.5×` (`packages/ui`)**
   - Correction de 3 débordements `RenderFlex` réels à zoom `1.5×` sur `360 × 806 dp` (`WhyLocalSheet`, `AssistantScreen`, `EaPillButton`) et garantie `minHeight >= 48 dp` + `Semantics` sur toutes les cibles interactives.
2. **TTS Android auto-cicatrisant (`packages/adapters/lib/src/tts/flutter_tts_adapter.dart` & `AndroidManifest.xml`)**
   - Déclaration `<action android:name="android.intent.action.TTS_SERVICE" />` dans `<queries>` (Android 11+).
   - Délais bornés (`configTimeout = 5 s`, `speakTimeout = 8 s`) + bascule automatique en mode non bloquant (`awaitSpeakCompletion(false)`) dès le premier timeout afin d'éviter un blocage de 15 s par phrase si la voix locale OEM ne déclenche pas `onDone`.
3. **Expérience Assistant stabilisée (`packages/ui/lib/src/state/assistant_controller.dart` & `assistant_screen.dart`)**
   - Correction du bug où toute modification de réglage (`reduceMotion`, `llmThreads`) reconstruisait `AssistantController` et effaçait l'historique : écoute ciblée de `config.mode` uniquement.
   - Affichage explicite de `modelLoadError` avec bouton **« Réessayer »** (48 dp) si `model.gguf` manque ou échoue au chargement.
   - Défilement automatique instantané (`jumpTo`, sans surcoût PowerVR) et bouton **« Effacer la conversation »** (`EaIconTile` 48 dp en ligne).
4. **Persistance des réglages & Export CSV exploitable (`packages/adapters`, `packages/ui`, `app/`)**
   - Sauvegarde des préférences utilisateur (`mode`, `llmThreads`, `reduceMotion`) dans `sync_metadata` (`user_config_json`), restaurées au démarrage par-dessus `HardwareProfileSelector`.
   - `SettingsController.exportCsv()` copie le CSV dans le presse-papiers sans blocage et écrit `<appSupportDir>/exports/edge_assistant_measurements_<timestamp>.csv` via `LocalCsvFileExporter`.
   - Démarrage à froid blindé (`try/catch` sur `Supabase.initialize` et `BackgroundSyncScheduler.initialize`).
5. **Acquisition photo réelle Caméra / Galerie pour Vision (`VisionImageBridge.kt`, `AndroidVisionImagePicker`, `VisionScreen`)**
   - Pont natif Kotlin (`com.edgeassistant.edge_assistant/vision_image`) sans plugin Gradle externe ni permission runtime additionnelle : `ACTION_IMAGE_CAPTURE` + `ACTION_GET_CONTENT`, redimensionnement `<= 640 px` JPEG 85 % hors thread UI, gestion propre de l'annulation, aperçu miniature et bouton **« Galerie »**.
   - `packages/engine_tflite/` **strictement non modifié**.

---

## 3. Portail de Vérification Final (Section 7)

| Contrôle | Commande exécutée | Résultat observé |
|---|---|---|
| Résolution workspace | `flutter pub get` | **PASS** (`Got dependencies!`) |
| CI complète (analyse + `lakos` + hygiène Git + tests + couverture) | `dart run tools/ci/ci.dart` | **PASS** (`ALL CI CHECKS PASSED.`) |
| Couverture cœur (`>= 90 %`) | `ci.dart` LCOV | **`domain` 95.67 %** (`1435/1500`), **`application` 94.12 %** (`464/493`), **combiné 95.28 %** |
| Couverture moteurs & adaptateurs (`>= 70 %`) | `ci.dart` LCOV | **`engine_llamacpp` 79.00 %** (`158/200`), **`engine_vosk` 84.18 %** (`149/177`), **`adapters` 89.66 %** (`676/754`) |
| Tests UI + Goldens + Accessibilité + Stabilisation | `packages/ui` (`ci.dart`) | **23/23 PASS** (`ea_components_board.png` inchangé) |
| Tests intégration `app/` (I3, I4, I5, I6 E2E WAL, ponts) | `app` (`ci.dart`) | **30/30 PASS** |
| Edge Function `llm-proxy` | `node --test supabase/functions/llm-proxy/handler.test.ts` | **7/7 PASS** |
| Backoffice Streamlit lecture seule | `tools/backoffice/.venv/Scripts/pytest.exe tools/backoffice/tests/test_backoffice.py -v` | **6/6 PASS** |
| Compilation APK Android Debug (avec Kotlin `VisionImageBridge`) | `flutter build apk --debug` (`app/`) | **PASS** (`app-debug.apk`, `321.9 MiB`) |
| Audit binaire secrets APK | Scan `zipfile` sur `app-debug.apk` | **0 clé API / secret embarqué** (`CLOUD_LLM_API_KEY`, `sk-*`, `AIza*` : 0 ; les seules occurrences textuelles `service_role`/`sb_secret_` proviennent des constantes/docstrings défensives de `supabase_flutter`) |
| Intégrité `packages/engine_tflite/` | `git status --short -- packages/engine_tflite` | **Vide (intouché)** |

---

## 4. Installation rapide dès reconnexion du Tecno Spark 10

```powershell
adb install -r C:\dev\edge_assistant\app\build\app\outputs\flutter-apk\app-debug.apk
adb shell run-as com.edgeassistant.edge_assistant ls -lh files/model.gguf
```
*(Si `files/model.gguf` a été nettoyé suite à une désinstallation préalable, repousser `models/gguf/qwen-q4_k_m.gguf` via `/data/local/tmp/model.gguf` puis `adb shell run-as com.edgeassistant.edge_assistant cp /data/local/tmp/model.gguf files/model.gguf`.)*
