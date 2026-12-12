# Guide d'intégration — `VisionPort` & `packages/engine_tflite`

Ce guide explique comment vérifier votre implémentation TFLite dans
`packages/engine_tflite` grâce à la suite de contrat livrée en I3, puis la
brancher dans l'application sans modifier `packages/domain`,
`packages/application` ni `packages/ui`.

---

## 1. Contrat `VisionPort` attendu (`packages/domain`)

Votre adaptateur dans `packages/engine_tflite` doit implémenter `VisionPort`
(`package:domain/domain.dart`) :

- `bool get isLoaded` : `false` avant `preload()`, `true` après chargement réussi.
- `Future<Result<void>> preload()` : charge le modèle `.tflite` et les labels
  sans bloquer le thread UI ; idempotent si déjà chargé.
- `Future<Result<ImageLabel>> classify(ImageBytes image)` :
  - retourne `Err(ModelNotReadyFailure(...))` si `isLoaded == false` ;
  - retourne `Err(ValidationFailure(...))` si `image.bytes.isEmpty` ;
  - retourne `Success(ImageLabel(...))` avec `label` non vide, `confidence`
    dans `[0.0, 1.0]`, `latencyMs >= 0`, `modelName` non vide et
    `provenance` cohérente (`Provenance.local` pour le moteur TFLite local) ;
  - ne lève jamais d'exception non attrapée vers l'appelant (`Err(Failure)`).

---

## 2. Exécuter la suite de contrat Liskov (`package:domain/contract_tests.dart`)

La suite réutilisable [`runVisionPortContractTests`](../packages/domain/lib/src/testing/vision_port_contract.dart)
est exportée par `package:domain/contract_tests.dart` (zéro dépendance externe).

Dans `packages/engine_tflite/test/tflite_vision_adapter_test.dart` :

```dart
import 'dart:typed_data';

import 'package:domain/contract_tests.dart';
import 'package:domain/domain.dart';
import 'package:engine_tflite/engine_tflite.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  runVisionPortContractTests(
    group: group,
    test: test,
    createUnloadedPort: () async => TfliteVisionAdapter(/* ... */),
    createReadyPort: () async {
      final adapter = TfliteVisionAdapter(/* ... */);
      await adapter.preload();
      return adapter;
    },
    sampleImage: () => ImageBytes(
      bytes: Uint8List.fromList(const [0xFF, 0xD8, 0xFF, 0xE0]),
      mimeType: 'image/jpeg',
    ),
    expectedProvenance: Provenance.local,
    maxLatencyMs: 2500, // budget mobile (ex. MobileNetV3 / EfficientNet-Lite0)
    createFailingPort: () async => TfliteVisionAdapter(
      modelPathResolver: () async => '/chemin/inexistant/model.tflite',
    ),
    disposePort: (port) => (port as TfliteVisionAdapter).dispose(),
  );
}
```

---

## 3. Branchement dans la racine de composition (`app/`)

Le point de branchement dédié se trouve dans
[`buildLocalEnginesEdgeAssistantScope`](../app/lib/src/bootstrap/edge_assistant_bootstrap.dart#L92-L163) :

1. Importer `package:engine_tflite/engine_tflite.dart` dans
   `app/lib/src/bootstrap/edge_assistant_bootstrap.dart` (ou passer
   `visionPortOverride` depuis `app/lib/main.dart`).
2. Remplacer :
   ```dart
   final rawVision = visionPortOverride ?? FakeVisionPort(loaded: false);
   ```
   par :
   ```dart
   final rawVision = visionPortOverride ?? TfliteVisionAdapter();
   ```
3. Votre adaptateur est automatiquement enveloppé dans
   [`QueuedVisionPort`](../app/lib/src/scheduling/fifo_model_queue.dart)
   sur la même `FifoModelQueue` que `QueuedLlmPort`, garantissant qu'aucune
   inférence Vision ne concurrence le LLM en RAM/CPU (section 3.6.2).
4. `preloadInBackground: true` appelle déjà `queuedVision.preload()` en arrière-plan
   au démarrage de l'application.

---

## 4. Commandes de validation après intégration

```powershell
flutter analyze --fatal-infos --fatal-warnings packages/engine_tflite app
flutter test # dans packages/engine_tflite
dart run tools/ci/check_dependencies.dart
dart run tools/ci/ci.dart
```
