# ADR 0007 — Durcissement, Accessibilité, Stabilisation MVP & Validation Matérielle (I6)

- **Statut** : Accepté
- **Date** : 2026-12-14
- **Incrément** : I6 (Durcissement & Stabilisation)

## Contexte

L'incrément I6 ferme le périmètre MVP (2 cas d'usage uniquement : Assistant
vocal/texte + Classification d'images) avant la campagne expérimentale finale
sur l'appareil de référence (**Tecno Spark 10 / `TECNO_KI5q`**, Android 13 /
API 33, `arm64-v8a`, 8 Go RAM, écran `360 × 806 dp`).

Les essais réels sur le téléphone et les tests automatisés d'accessibilité ont
mis en évidence plusieurs points de fragilité concrets à corriger durablement :
1. **Accessibilité (`1.5×` et cibles 48 dp)** : débordements horizontaux
   (`RenderFlex`) à zoom police `1.5×` sur `360 × 806 dp` dans `WhyLocalSheet`,
   `AssistantScreen` et `EaPillButton`, ainsi que cibles tactiles `< 48 dp` sur
   les puces rapides et « Pourquoi local ? ».
2. **TTS Android (`com.google.android.tts`)** : absence de la requête
   `<action android:name="android.intent.action.TTS_SERVICE" />` dans
   `AndroidManifest.xml` (requise Android 11+) et blocage possible de
   `awaitSpeakCompletion(true)` lorsque la voix locale `fr-FR` n'émet pas
   `onDone` (observé à `15 139 ms` sur Tecno Spark 10).
3. **Expérience Assistant & Réglages sur appareil réel** :
   - `AssistantController.build()` écoutait l'intégralité de
     `configControllerProvider`, réinitialisant la conversation et relançant
     `preloadModel()` à chaque édition de réglage (`reduceMotion`, `llmThreads`).
   - Absence de message d'erreur actionnable + bouton « Réessayer » lorsque
     `model.gguf` est absent du stockage interne.
   - Absence de défilement automatique de la conversation et d'action pour
     effacer l'historique.
   - Les réglages utilisateur (`mode`, `llmThreads`, `reduceMotion`) n'étaient
     pas conservés après redémarrage et l'export CSV n'était ni copié dans le
     presse-papiers ni enregistré dans un fichier récupérable.
4. **Acquisition d'image réelle côté Vision (sans toucher `packages/engine_tflite/`)** :
   - `VisionController` utilisait un tampon fixe de 6 octets en l'absence d'un
     pont caméra/galerie injectable depuis `app/`.

## Décisions

1. **Conformité accessibilité & budget PowerVR (`packages/ui`)**
   - Toutes les cibles interactives (puces rapides, « Pourquoi local ? »,
     « Réessayer », « Effacer la conversation », boutons pill et barre basse)
     respectent `minHeight >= 48 dp` (`EaSize.touch`) et exposent des libellés
     sémantiques explicites.
   - Contrôle automatisé dans
     [`accessibility_test.dart`](../../packages/ui/test/accessibility_test.dart) :
     contraste WCAG 2.1 AA (`>= 4.5`) sur l'ensemble des 18 paires `EaColors`,
     budget de l'orbe (`<= 64` points, `<= 30 FPS`), cibles `>= 48 dp`, et rendu
     sans erreur ni débordement à zoom `1.5×` sur `360 × 806 dp` pour
     `AssistantScreen`, `VisionScreen`, `WhyLocalSheet` et `SettingsSheet`.
   - **Responsivité multi-écrans & clavier (`EaSize` breakpoints)** :
     - Tokens adaptatifs ajoutés à `EaSize` (`orbCompact`, `contentMaxWidth`,
       `sheetMaxWidth`, `compactWidthBreakpoint`, `compactHeightBreakpoint`,
       `landscapeBreakpointWidth`, `wideBreakpointWidth`,
       `landscapeSidePanelWidth`).
     - Hauteurs fluides (`minHeight`) sur `EaBadge`, `EaStatusStrip`,
       `EaBottomNav` et les puces rapides ; en-têtes `Wrap` sur `VisionScreen`,
       `SettingsSheet` et `WhyLocalSheet` ; largeur maximale centrée sur
       tablette (`<= 640 dp` pour les écrans, `<= 560 dp` pour les feuilles).
     - Sur `AssistantScreen`, ouverture du clavier virtuel masque `EaVoiceOrb`
       et expose un bouton micro/annuler `48 dp` en ligne ; en paysage large
       (`>= 560 dp` et hauteur `< 520 dp`), `AssistantScreen` et `VisionScreen`
       basculent en disposition 2 colonnes.
     - Vérifié sans erreur sur 6 profils (`320 × 568`, `360 × 640`,
       `360 × 806` + clavier `300 dp`, `806 × 360` paysage, `640 × 360` +
       clavier `160 dp`, `840 × 1024` à `2.0×`) dans
       [`responsive_layout_test.dart`](../../packages/ui/test/responsive_layout_test.dart).

2. **TTS Android auto-cicatrisant (`packages/adapters/lib/src/tts/`)**
   - Ajout de la déclaration `<intent><action android:name="android.intent.action.TTS_SERVICE" /></intent>`
     dans [`AndroidManifest.xml`](../../app/android/app/src/main/AndroidManifest.xml).
   - `FlutterTtsAdapter` applique des délais bornés (`configTimeout = 5 s`,
     `speakTimeout = 8 s`) et bascule automatiquement en mode non-bloquant
     (`awaitSpeakCompletion(false)`) dès le premier dépassement de délai
     (`isCompletionDegraded == true`), évitant de bloquer `VoicePipeline` sur
     chaque phrase suivante lorsque le moteur TTS OEM ne renvoie pas `onDone`.

3. **Stabilisation Assistant, Persistance Réglages & Export CSV réel**
   - `AssistantController` n'observe que `config.mode` via `ref.listen` (sans
     reconstruire ni effacer le fil lors des changements de réglages), expose
     `modelLoadError` avec un bouton « Réessayer », et offre
     `clearConversation()` via un `EaIconTile` 48 dp en ligne à côté de l'envoi.
   - `AssistantScreen` fait défiler automatiquement le fil (`jumpTo`, sans coût
     GPU additionnel sur PowerVR GE8320) dès l'arrivée d'un nouveau message ou
     d'un jeton en streaming.
   - `DriftBenchmarkRunStore` persiste les préférences utilisateur
     (`user_config_json` dans la table `sync_metadata`, sans migration de schéma)
     et `edge_assistant_bootstrap.dart` les restaure au démarrage au-dessus du
     profil matériel (`HardwareProfileSelector`).
   - `SettingsController.exportCsv()` copie le CSV dans le presse-papiers de
     façon non bloquante et délègue optionnellement à `csvFileExporterProvider`
     ([`LocalCsvFileExporter`](../../app/lib/src/export/local_csv_file_exporter.dart))
     qui écrit `<appSupportDir>/exports/edge_assistant_measurements_<timestamp>.csv`.
   - `main.dart` et `edge_assistant_bootstrap.dart` encadrent
     `Supabase.initialize()` et `BackgroundSyncScheduler.initialize()` dans des
     blocs `try/catch` afin qu'un démarrage hors ligne ou un gestionnaire OEM
     restrictif n'empêche jamais le lancement de l'application.

4. **Acquisition Caméra / Galerie découplée pour Vision (`VisionImageBridge.kt`)**
   - Ajout du contrat optionnel `visionImagePickerProvider` dans
     [`ea_providers.dart`](../../packages/ui/lib/src/state/ea_providers.dart)
     (`VisionImageSource.camera` / `gallery`), par défaut `null` afin de
     préserver le déterminisme de tous les tests widgets.
   - En production Android (`enableNativeDeviceBridges: true`),
     [`VisionImageBridge.kt`](../../app/android/app/src/main/kotlin/com/edgeassistant/edge_assistant/VisionImageBridge.kt)
     (raccordé dans [`MainActivity.kt`](../../app/android/app/src/main/kotlin/com/edgeassistant/edge_assistant/MainActivity.kt))
     lance `MediaStore.ACTION_IMAGE_CAPTURE` ou `Intent.ACTION_GET_CONTENT`
     (`image/*`), décode et redimensionne l'image hors thread UI (`<= 640 px`,
     JPEG 85 %), et renvoie `{bytes, width, height}` via `MethodChannel` sans
     aucun plugin Gradle externe ni permission runtime supplémentaire.
   - `VisionScreen` affiche la miniature de la photo capturée (hauteur bornée
     par le token `EaSize.visionThumbnailMaxHeight`) ainsi qu'un bouton
     secondaire « Galerie ». `packages/engine_tflite/` reste strictement intact.

5. **Validation matérielle & E2E reproductible**
   - Dry-run complet E2E (`US-A1..US-A6`, `US-V1/V2`, SQLite WAL + coupure
     mi-sync + rejeu idempotent) dans
     [`i6_e2e_protocol_dry_run_test.dart`](../../app/test/i6_e2e_protocol_dry_run_test.dart).
   - Banc matériel automatisé exécuté sur Tecno Spark 10 (`TECNO_KI5q`) dans
     [`i6_hardening_device_test.dart`](../../app/integration_test/i6_hardening_device_test.dart).
   - La suite E2E s'appuie sur `flutter_test` + `integration_test` plutôt que
     `patrol` afin d'éviter l'ajout de dépendances Gradle externes sur l'appareil
     cible tout en testant les flux complets avec ports injectés et moteurs réels.

## Conséquences

- **Positives** : zéro dépendance externe ajoutée ; architecture hexagonale et
  contrats Liskov intégralement respectés ; `packages/engine_tflite/` intouché ;
  application directement exploitable sur téléphone (caméra/galerie, export CSV
  copié et sauvegardé sur disque, réglages persistants, gestion explicite de
  l'absence de `model.gguf`, TTS résilient) et prête pour la campagne terrain.
- **Compromis** : `ACTION_IMAGE_CAPTURE` sans `FileProvider` renvoie une
  miniature matérielle Android (suffisante pour les entrées `224 × 224` de
  classification d'images TFLite) ; la sélection Galerie décode en pleine
  résolution redimensionnée à `640 px`.
