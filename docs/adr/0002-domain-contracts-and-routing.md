# ADR 0002 — Contrats du domaine, faux adaptateurs et routeur (I1)

- **Statut** : Accepté
- **Date** : 2026-12-12
- **Incrément** : I1 (Cœur)

## Contexte

L'incrément I1 établit l'ensemble de la logique métier de Edge Assistant dans
`packages/domain` et `packages/application` en Dart pur (sans Flutter ni
Riverpod), tout en livrant les faux adaptateurs permettant à l'UI (I2) et aux
tests de contrat (I3) d'avancer en parallèle.

## Décisions

1. **Frontière typée sans exception (`Result<T>` et `sealed class Failure`)**
   - Aucune exception ne traverse un port secondaire. Tous les ports et cas
     d'usage retournent `Result<T>` (`Success<T>` / `Err<T>`) ou
     `Stream<Result<T>>`.
   - `Failure` est une hiérarchie `sealed` exhaustive couvrant annulation,
     réseau, modèle non prêt, inférence, commande non supportée, permission,
     stockage, disjoncteur ouvert, confidentialité, validation et erreur
     inattendue.

2. **`UuidV7` RFC 9562 en Dart pur**
   - Implémenté dans `packages/domain` (`UuidV7`) sans dépendance externe
     (hors `meta` pour les annotations `@immutable`), avec extraction directe du
     timestamp UTC sur 48 bits pour le tri chronologique et l'upsert idempotent
     Supabase (US-T1 / US-T3 / US-T4).

3. **Invariant structurel `enableThinking == false`**
   - `GenerationParams.enableThinking` retourne invariablement `false` afin
     d'empêcher l'activation accidentelle du mode réflexion sur Qwen3.5 (section
     2.3 et section 8).

4. **Barrel séparé `package:domain/fakes.dart` pour les 13 faux adaptateurs**
   - Les 13 ports (`WakeWordPort`, `SpeechToTextPort`, `IntentClassifierPort`,
     `LlmPort`, `TextToSpeechPort`, `PhoneActionPort`, `VisionPort`,
     `CachePort`, `MetricsPort`, `OutboxPort`, `RemoteMeasurementStorePort`,
     `DeviceStatePort`, `ConfigPort`) sont exportés depuis
     `package:domain/domain.dart`, tandis que leurs 13 implémentations en mémoire
     (`Fake*`) sont exportées via `package:domain/fakes.dart` pour ne pas
     polluer le graphe de production.

5. **Routeur : Chaîne de responsabilité + patron Stratégie**
   - Ordre strict imposé par `RoutingPriority.order` :
     `privacy -> testMode -> availability -> thermal -> complexity -> defaultLocal`.
   - `PrivacyPolicy` s'exécute toujours avant toute stratégie et force
     l'exécution locale en cas de donnée personnelle ou de doute (`isPrivacyProtected`),
     y compris en mode test (US-A3).
   - En mode test hors ligne ou disjoncteur ouvert, `TestModeRoutingHandler`
     laisse la main à `AvailabilityRoutingHandler` pour garantir le repli local
     traçable.

6. **Synchronisation Outbox avec backoff exponentiel et jitter**
   - `SyncMeasurements` ne marque les lignes envoyées qu'après confirmation du
     serveur (`RemoteMeasurementStorePort.upsertBatch`) ; en cas d'échec, le
     délai est `30 s * 2^tentative` plafonné à `1 h` (`3600 s`) avec jitter
     positif borné (0–20 %), et passage en `failedPermanent` à la 10e tentative.

7. **Seuil de couverture CI**
   - `tools/ci/ci.dart` génère et vérifie la couverture LCOV (`coverage:format_coverage`)
     sur `packages/domain` et `packages/application` et exige ≥ 90,0 % par package
     et au cumul.

## Conséquences

- Le cœur métier est entièrement testable sans appareil Android ni modèle GGUF.
- `packages/engine_tflite` demeure strictement intact pour l'implémentation
  utilisateur.
