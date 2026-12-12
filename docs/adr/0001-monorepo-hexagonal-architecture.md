# ADR 0001 — Monorepo pub workspace et architecture hexagonale

- **Statut** : Accepté
- **Date** : 2026-12-12
- **Incrément** : I0 (Socle)

## Contexte

Edge Assistant est une application Android Flutter 3.50.3 / Dart 3.14.3 mesurant
l'apport de l'IA embarquée face au cloud selon une architecture hexagonale stricte
(section 3 de `docs/prompt-implementation-multi-agents.md`).

## Décisions

1. **Monorepo pub workspace (`resolution: workspace`)**
   - Un `pubspec.yaml` racine déclare les 8 membres : `app` et les 7 packages sous
     `packages/` (`domain`, `application`, `engine_llamacpp`, `engine_vosk`,
     `engine_tflite`, `adapters`, `ui`), avec un seul `pubspec.lock` à la racine.
   - Une configuration `analysis_options.yaml` unique à la racine inclut
     `package:very_good_analysis/analysis_options.yaml` et impose
     `depend_on_referenced_packages: error` afin que l'utilisation d'un package
     non déclaré échoue immédiatement à l'analyse.

2. **Graphe de dépendances hexagonal acyclique**
   - `domain` (Dart pur) : aucune dépendance runtime ; Flutter et Riverpod y sont
     interdits et provoquent une erreur d'analyse et de compilation.
   - `application` (Dart pur) : dépend uniquement de `domain`.
   - `engine_llamacpp`, `engine_vosk`, `engine_tflite`, `adapters` : adaptateurs
     indépendants qui dépendent uniquement de `domain` (et Flutter si requis).
     Aucun adaptateur ne peut importer un autre adaptateur (y compris entre
     sous-adaptateurs sous `packages/adapters/lib/src/<nom>/`).
   - `ui` : dépend de `domain`, `application`, `flutter`, `flutter_riverpod` et
     `material_ui`, jamais d'un adaptateur ni d'un moteur.
   - `app` : racine de composition qui assemble et injecte l'ensemble.

3. **Pile UI Flutter 3.50.3 (`package:material_ui/material_ui.dart`)**
   - `package:flutter/material.dart` est déprécié dans Flutter 3.50.3 : tout code
     UI et applicatif utilise `package:material_ui/material_ui.dart`.
   - `google_fonts` et `BackdropFilter` sont interdits.

4. **Statut réservé de `packages/engine_tflite`**
   - Le package `packages/engine_tflite` est créé en I0 comme emplacement minimal
     dans le pub workspace afin de respecter la structure de la section 3.2 et
     d'assurer la cohérence du graphe de dépendances.
   - Conformément à la section 0, le moteur TFLite est réalisé par l'utilisateur :
     les agents ne modifient pas `packages/engine_tflite` à partir d'I1.

5. **Garde-fous automatisés en CI (`tools/ci/`)**
   - `dart analyze --fatal-infos --fatal-warnings` (packages Dart pur et outillage CI)
     et `flutter analyze --fatal-infos --fatal-warnings` (packages Flutter et `app`).
   - Exécution de tous les tests unitaires et widgets (`dart test` / `flutter test`).
   - Contrôleur de dépendances (`tools/ci/check_dependencies.dart`) vérifiant la
     matrice hexagonale, l'absence de cycles inter-packages et intra-packages via
     `lakos --no-cycles-allowed`, les imports interdits, et l'absence de secrets
     ou de fichiers de modèles suivis par Git.

## Conséquences

- Toute violation de frontière architecturale ou tout cycle bloque la CI dès I0.
- `domain` et `application` restent testables en Dart pur sans dépendance Android/Flutter.
