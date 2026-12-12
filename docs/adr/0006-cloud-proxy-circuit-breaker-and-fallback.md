# ADR 0006 — Proxy Edge Function `llm-proxy`, Disjoncteur & Repli Local (I5)

- **Statut** : Accepté
- **Date** : 2026-12-12
- **Incrément** : I5 (Cloud)

## Contexte

L'incrément I5 ajoute l'inférence LLM cloud comparative sur le **même modèle
`Qwen3.5-0.8B` (F16 côté serveur)** via Supabase Edge Functions, afin de mesurer
équitablement le temps serveur pur face au temps réseau, tout en garantissant :
- l'absence totale de clé fournisseur cloud ou `service_role_key` dans l'APK,
- le refus strict du mode réflexion (`enableThinking: false`) et de toute donnée
  personnelle (`PrivacyPolicy`),
- un disjoncteur (*Circuit Breaker*) et un repli transparent (`Fallback`) en cas
  de coupure réseau en pleine requête,
- l'intégrité stricte de `packages/engine_tflite/` (la vision cloud étant
  réalisée par l'utilisateur).

## Décisions

1. **Edge Function proxy `supabase/functions/llm-proxy/`**
   - Séparation claire entre le point d'entrée Deno ([`index.ts`](../../supabase/functions/llm-proxy/index.ts))
     et le cœur HTTP Web-Standard testable ([`handler.ts`](../../supabase/functions/llm-proxy/handler.ts)).
   - Les secrets serveur (`CLOUD_LLM_BASE_URL`, `CLOUD_LLM_API_KEY`) vivent
     uniquement dans les secrets Supabase (`supabase secrets set`), ne sont
     jamais lus depuis les en-têtes/corps clients et ne sont jamais répercutés
     dans les messages d'erreur amont.
   - Garde-fous appliqués avant tout appel amont : vérification d'en-tête
     `apikey`/`Authorization`, limiteur de débit par fenêtre glissante
     (`SlidingWindowRateLimiter`, 30 req/min par défaut avec en-tête
     `Retry-After`), plafond de taille (`16 Ko`) et de jetons (`512`), rejet
     `HTTP 400` immédiat si `enable_thinking === true` ou
     `contains_sensitive_data === true`.
   - Injection systématique de `chat_template_kwargs: { enable_thinking: false }`
     et calcul/propagation de `server_duration_ms` (à partir des `timings`
     llama-server si disponibles, sinon horloge serveur encadrant l'appel amont)
     aussi bien en flux SSE (`done: true`) qu'en réponse JSON + en-tête
     `X-Edge-Server-Duration-Ms`.

2. **Adaptateur HTTP isolé `CloudLlmAdapter` (`packages/adapters/lib/src/cloud/`)**
   - Implémenté uniquement au-dessus de `dart:io` (`DartIoCloudHttpTransport`)
     et d'une interface testable `CloudHttpTransport`, sans aucune dépendance
     supplémentaire ni aucun import transversal depuis `supabase/` ou un autre
     sous-adaptateur.
   - Vérifie en défense en profondeur `prompt.containsSensitiveData`
     (`PrivacyViolationFailure` à 0 octet envoyé) et `!params.enableThinking`
     avant toute ouverture de socket.
   - Propage `CancelToken.onCancel` vers `request.abort()` pour interrompre la
     lecture SSE en `< 500 ms`, applique un timeout d'inactivité par chunk et
     convertit toute coupure TCP/EOF prématurée en `NetworkFailure` typée.
   - Passe intégralement la suite de contrat Liskov `runLlmPortContractTests`.

3. **Empilement des décorateurs de résilience (`app/lib/src/decorators/`)**
   - Composition câblée dans [`edge_assistant_bootstrap.dart`](../../app/lib/src/bootstrap/edge_assistant_bootstrap.dart) :
     `Metered -> Cached -> Fallback(primary: CircuitBreaker(Cloud), fallback: QueuedLocal)`.
   - Placer `CircuitBreakerLlmPort` à l'intérieur de `FallbackLlmPort` permet au
     disjoncteur d'observer réellement les échecs cloud avant que `FallbackLlmPort`
     ne les absorbe, tout en maintenant `CachedLlmPort` (cloisonné par
     provenance `cloud` vs `local`, sans mise en cache d'une réponse de repli
     sous la clé cloud) et `MeteredLlmPort` (chronomètre arrêté avant
     persistance SQLite) à l'extérieur.
   - `CircuitBreakerLlmPort` enregistre l'échec **avant** de céder `Err(failure)`
     dans le générateur `async*` afin que l'annulation immédiate de l'itérateur
     par `FallbackLlmPort` ne court-circuite pas le comptage (`3` échecs
     consécutifs -> `open` pendant `60 s`, réessai `halfOpen`).
   - `CircuitAwareDeviceStatePort` projette `isCloudCircuitOpen` sur
     `DeviceState` : dès que le disjoncteur s'ouvre, la Règle 3
     (`RoutingRule.availability`) de `RequestRouter` bascule les requêtes
     suivantes directement en local à `0 o`.

4. **Propagation de `Provenance.fallback` et absence de secrets mobiles**
   - `Token` porte une propriété optionnelle `provenance` permettant à
     `FallbackLlmPort` de marquer les jetons de secours `Provenance.fallback`.
   - `AskQuestion`, `RunBenchmark`, `MeteredLlmPort` et `AssistantController`
     réinitialisent tout préfixe cloud partiel lors d'une coupure mi-réponse et
     mettent à jour la même carte en place avec le badge **« Repli local »**,
     effaçant `serverDurationMs` et enregistrant une mesure propre en SQLite WAL.
   - `WhyLocalSheet` (`US-A5`) affiche la règle décisive, la trace évaluée,
     `serverDurationMs` lorsque applicable et les octets envoyés.
   - `packages/engine_tflite/` reste **intact** : la vision cloud est hors
     périmètre agent et reste sous contrôle exclusif de l'utilisateur.

## Conséquences

- Les critères **US-A5** et la porte de sortie **I5** (aucune clé fournisseur ni
  `service_role` dans le code ou l'APK ; coupure réseau en pleine requête
  repris sans blocage vers le local ; `llm-proxy` testé ; contrat `LlmPort` vert
  sur `CloudLlmAdapter`) sont validés automatiquement.
- Limite connue : sans connexion réseau ni instance Supabase distante déployée
  à ce stade, les essais réels contre un endpoint HTTPS distant seront vérifiés
  lors de l'incrément **I6 (Durcissement)** après `supabase functions deploy`.
