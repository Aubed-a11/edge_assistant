# Logique métier, sécurité et cas d'usage — Edge Assistant

> Document de référence technique généré à partir du code source du dépôt (`packages/domain`, `packages/application`, `packages/adapters`, `app`).  
> Il couvre l'architecture hexagonale, le filtrage des commandes Android (Intents), la politique de confidentialité (*triple verrou + non-persistance*), la configuration du mot de lancement (`WakeWordPort`), les 5 cas d'usage principaux, l'orchestrateur vocal (`VoicePipeline` / `SentenceSplitter`) et les diagrammes de flux associés.

---

## 1. Vue d'ensemble architecturale (Architecture Hexagonale)

Le projet suit une **architecture hexagonale (Ports & Adaptateurs)** stricte ([section 3](file:///c:/dev/edge_assistant/docs/prompt-implementation-multi-agents.md#L82-L164)) :

- **`packages/domain`** *(Dart pur, aucune dépendance Flutter)* : contient les entités immuables (`Utterance`, `Intent`, `Command`, `Answer`, `Token`, `ImageLabel`, `Measurement`, `RouteDecision`, `DeviceState`, `Config`, `WakeEvent`), les erreurs typées `sealed Failure`, les **13 ports secondaires** et les règles métier pures (`PrivacyPolicy`, `RoutingPriority`).
- **`packages/application`** *(dépend uniquement de `domain`)* : contient les **5 cas d'usage** (`ExecuteCommand`, `AskQuestion`, `ClassifyImage`, `RunBenchmark`, `SyncMeasurements`), la chaîne de responsabilité du routeur (`RequestRouter` + `RoutingStrategy`) et l'orchestrateur vocal (`VoicePipeline` + `SentenceSplitter`).
- **`packages/adapters`, `engine_llamacpp`, `engine_vosk`, `engine_tflite`** : implémentent les ports secondaires vers le matériel Android, SQLite Drift (WAL), HTTP SSE (`llm-proxy`) et les moteurs d'inférence. Aucun adaptateur n'importe un autre adaptateur.
- **`app`** *(racine de composition)* : instancie et enchaîne les décorateurs dans l'ordre exact `Metered -> Cached -> CircuitBreaker -> Fallback` (`edge_assistant_bootstrap.dart`).

### Diagramme 1 — Architecture hexagonale globale

```mermaid
flowchart TB
    subgraph Presentation["Couche Presentation et Composition"]
        UI["packages/ui (Ecrans et Riverpod)"]
        APP["app (Racine de composition et Decorateurs)"]
    end

    subgraph AppLayer["Couche Application (Logique metier pure)"]
        VP["VoicePipeline + SentenceSplitter"]
        EC["ExecuteCommand"]
        AQ["AskQuestion"]
        CI["ClassifyImage"]
        RB["RunBenchmark"]
        SM["SyncMeasurements"]
        RR["RequestRouter (Chaine de responsabilite)"]
    end

    subgraph DomainLayer["Couche Domaine (Dart pur, sans Flutter)"]
        PP["PrivacyPolicy + RoutingPriority"]
        PORTS["Ports secondaires (LlmPort, VisionPort, PhoneActionPort, WakeWordPort, OutboxPort...)"]
    end

    subgraph AdaptersLayer["Adaptateurs et Moteurs"]
        LOCAL_LLM["engine_llamacpp (Qwen3.5-0.8B Q4_K_M)"]
        VOSK["engine_vosk (STT francais)"]
        VISION["engine_tflite (VisionPort - hors agents)"]
        INTENT["AndroidPhoneActionAdapter + PhoneActionBridge.kt"]
        DRIFT["Drift SQLite WAL (Cache, Metrics, Outbox)"]
        CLOUD["CloudLlmAdapter (Supabase Edge Function llm-proxy)"]
    end

    UI --> APP
    APP --> VP
    APP --> CI
    APP --> RB
    APP --> SM
    VP --> EC
    VP --> AQ
    AQ --> RR
    RR --> PP
    RB --> PP
    EC --> PORTS
    AQ --> PORTS
    CI --> PORTS
    RB --> PORTS
    SM --> PORTS
    LOCAL_LLM --> PORTS
    VOSK --> PORTS
    VISION --> PORTS
    INTENT --> PORTS
    DRIFT --> PORTS
    CLOUD --> PORTS
```

---

## 2. Méthodologie de filtrage et confidentialité (US-A3)

### 2.1 Principe général : « en cas de doute, rester en local »

Avant qu'une question générale ne soit envoyée à un modèle de langage, `PrivacyPolicy.evaluate(String text)` ([privacy_policy.dart](file:///c:/dev/edge_assistant/packages/domain/lib/src/rules/privacy_policy.dart#L222-L272)) inspecte le texte brut à la recherche de **6 familles de signaux sensibles (`PrivacySignal`)** :

| Signal (`PrivacySignal`) | Mécanisme de détection dans `PrivacyPolicy` | Exemples bloqués |
| --- | --- | --- |
| **`email`** | Expression régulière `_emailPattern` (RFC simplifiée) | `alice@example.com` |
| **`phoneNumber`** | Expressions `_frPhonePattern` (`0[1-9]...` à 10 chiffres) et `_intlPhonePattern` (`+...` ou `00...`) | `06 12 34 56 78`, `+33 6 12 34 56 78` |
| **`numericIdentifier`** | Expressions `_ibanPattern`, `_cardPattern` (13 à 19 chiffres groupés) et `_nirPattern` (Sécurité sociale) | `FR763000...`, `4532 1234 5678 9012`, `1 85 05 75...` |
| **`sensitiveKeyword`** | Recherche par frontière de mot sur **40 mots-clés** (`_sensitiveKeywords`) | `mot de passe`, `password`, `code pin`, `iban`, `bic`, `carte bancaire`, `ordonnance`, `médecin`, `diagnostic`, `salaire`, `impôts`, `mon adresse`, `mon numéro`, `mon mail`, `ma banque`, `confidentiel`, `secret`, `clé api`, `passeport`, `carte d'identité`... |
| **`personalName`** | 4 heuristiques (`_hasPersonalName`) : formules d'introduction (`je m'appelle...`), verbes d'action (`appelle / écris à...`), titres (`M.`, `Mme`, `Dr`, `Pr`...), ou 2 mots capitalisés consécutifs hors liste d'exclusion `_nonPersonProperNouns` | `Lucas Martin`, `Dr Dupont`, `Claire Moreau` |
| **`ambiguousPersonalReference`** | Recherche par frontière de mot sur **21 locutions ambiguës** (`_ambiguousPersonalPhrases`) | `mon compte`, `mon rendez-vous`, `mon patron`, `ma famille`, `chez moi`, `mon client`, `notre contrat`... |

#### Liste d'exclusion anti-faux-positifs (`_nonPersonProperNouns`)

Pour éviter que des termes techniques ou géographiques courants avec majuscules (par exemple *"Edge Computing et Machine Learning sur Android Studio"*) ne soient bloqués à tort comme des noms de personnes, `_nonPersonProperNouns` contient **31 termes** autorisés ([privacy_policy.dart](file:///c:/dev/edge_assistant/packages/domain/lib/src/rules/privacy_policy.dart#L184-L216)) :
`android`, `whatsapp`, `google`, `chrome`, `gmail`, `wifi`, `wi-fi`, `paris`, `france`, `lyon`, `marseille`, `edge`, `computing`, `machine`, `learning`, `deep`, `studio`, `qwen`, `tecno`, `spark`, `galaxy`, `supabase`, `flutter`, `dart`, `hugging`, `face`, `europe`, `new`, `york`, `tcp`, `udp`.

---

### 2.2 Code métier exact : `PrivacyPolicy.evaluate` et `_hasPersonalName`

Extrait intégral de [packages/domain/lib/src/rules/privacy_policy.dart](file:///c:/dev/edge_assistant/packages/domain/lib/src/rules/privacy_policy.dart#L222-L321) :

```dart
  PrivacyAssessment evaluate(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return PrivacyAssessment.clean;

    final signals = <PrivacySignal>{};
    final labels = <String>[];
    final lower = trimmed.toLowerCase();

    if (_emailPattern.hasMatch(trimmed)) {
      signals.add(PrivacySignal.email);
      labels.add('e-mail');
    }

    if (_frPhonePattern.hasMatch(trimmed) ||
        _intlPhonePattern.hasMatch(trimmed)) {
      signals.add(PrivacySignal.phoneNumber);
      labels.add('numéro de téléphone');
    }

    if (_ibanPattern.hasMatch(trimmed) ||
        _cardPattern.hasMatch(trimmed) ||
        _nirPattern.hasMatch(trimmed)) {
      signals.add(PrivacySignal.numericIdentifier);
      labels.add('identifiant sensible');
    }

    if (_containsAnyPhrase(lower, _sensitiveKeywords)) {
      signals.add(PrivacySignal.sensitiveKeyword);
      labels.add('mot-clé sensible');
    }

    if (_hasPersonalName(trimmed)) {
      signals.add(PrivacySignal.personalName);
      labels.add('nom personnel');
    }

    if (_containsAnyPhrase(lower, _ambiguousPersonalPhrases)) {
      signals.add(PrivacySignal.ambiguousPersonalReference);
      labels.add('référence personnelle');
    }

    if (signals.isEmpty) {
      return PrivacyAssessment.clean;
    }

    return PrivacyAssessment(
      signals: Set<PrivacySignal>.unmodifiable(signals),
      reason: 'Gardé en local : données personnelles détectées '
          '(${labels.join(', ')}).',
    );
  }

  bool _hasPersonalName(String text) {
    for (final match in _introNamePattern.allMatches(text)) {
      final candidate = match.group(1);
      if (candidate != null && !_isWhitelistPhrase(candidate)) {
        return true;
      }
    }
    for (final match in _actionNamePattern.allMatches(text)) {
      final candidate = match.group(1);
      if (candidate != null && !_isWhitelistPhrase(candidate)) {
        return true;
      }
    }
    if (_titleNamePattern.hasMatch(text)) {
      return true;
    }
    for (final match in _twoCapitalizedWordsPattern.allMatches(text)) {
      final first = match.group(1);
      final second = match.group(2);
      if (first != null &&
          second != null &&
          (!_nonPersonProperNouns.contains(first.toLowerCase()) ||
              !_nonPersonProperNouns.contains(second.toLowerCase()))) {
        if (!_isWhitelistPhrase('$first $second')) {
          return true;
        }
      }
    }
    return false;
  }
```

---

### 2.3 Chaîne de responsabilité du routeur (`RequestRouter`) et quadruple protection

Le routage suit l'ordre immuable défini dans `RoutingPriority.order` ([routing_priority.dart](file:///c:/dev/edge_assistant/packages/domain/lib/src/rules/routing_priority.dart#L10-L17)) :
1. **`privacy`** (`PrivacyRoutingHandler`) : prioritaire sur tout, y compris le mode test.
2. **`testMode`** (`TestModeRoutingHandler`) : présent uniquement dans `TestRoutingStrategy` ; envoie en local **et** cloud si le réseau est disponible et le disjoncteur fermé.
3. **`availability`** (`AvailabilityRoutingHandler`) : hors-ligne ou disjoncteur cloud ouvert → local.
4. **`thermal`** (`ThermalRoutingHandler`) : appareil `warm` ou `hot` et réseau disponible → déport cloud.
5. **`complexity`** (`ComplexityRoutingHandler`) : seuils lus depuis `ConfigPort` (`complexityCharThreshold = 120`, `complexityWordThreshold = 20`, ou `>= 2` points d'interrogation) → déport cloud.
6. **`defaultLocal`** (`DefaultLocalRoutingHandler`) : exécution locale par défaut.

#### Code métier exact : `RequestRouter.route` et `PrivacyRoutingHandler`

Extrait de [request_router.dart](file:///c:/dev/edge_assistant/packages/application/lib/src/routing/request_router.dart#L29-L60) et [routing_handler.dart](file:///c:/dev/edge_assistant/packages/application/lib/src/routing/routing_handler.dart#L46-L67) :

```dart
  Future<Result<RouteDecision>> route(
    Utterance utterance, {
    RoutingStrategy? strategyOverride,
  }) async {
    final configResult = await _configPort.current();
    if (configResult case Err<Config>(:final failure)) {
      return Err(failure);
    }
    final config = (configResult as Success<Config>).value;

    final stateResult = await _deviceStatePort.current();
    if (stateResult case Err<DeviceState>(:final failure)) {
      return Err(failure);
    }
    final deviceState = (stateResult as Success<DeviceState>).value;

    final privacyAssessment = _privacyPolicy.evaluate(utterance.text);
    final context = RoutingContext(
      utterance: utterance,
      deviceState: deviceState,
      config: config,
      privacyAssessment: privacyAssessment,
    );

    final strategy = strategyOverride ??
        switch (config.mode) {
          AppMode.normal => _normalStrategy,
          AppMode.test => _testStrategy,
        };

    return Success(strategy.route(context));
  }
```

```dart
final class PrivacyRoutingHandler extends RoutingHandler {
  const new({super.next});

  @override
  RoutingRule get rule => RoutingRule.privacy;

  @override
  RouteDecision? tryDecide(
    RoutingContext context,
    List<RoutingRule> evaluatedRules,
  ) {
    if (!context.privacyAssessment.isSensitive) return null;
    return RouteDecision(
      target: RouteTarget.local,
      decisiveRule: RoutingRule.privacy,
      reason: context.privacyAssessment.reason,
      evaluatedRules: evaluatedRules,
      isPrivacyProtected: true,
    );
  }
}
```

#### Défense en profondeur (4 verrous indépendants)

1. **Verrou 1 — Routeur (`PrivacyRoutingHandler`)** : coupe immédiatement la chaîne en règle n°1 (`RouteTarget.local`, `isPrivacyProtected: true`).
2. **Verrou 2 — Cas d'usage (`AskQuestion._resolveTargets`)** : force `[Provenance.local]`, met `bytesSentToCloud = 0` et marque `Prompt(containsSensitiveData: true)`.
3. **Verrou 3 — Cache persistant (`CachedLlmPort`)** : `cacheEligible = !prompt.containsSensitiveData && config.mode != AppMode.test && params.temperature <= 0.3` ; aucune requête sensible n'est écrite ni relue dans SQLite.
4. **Verrou 4 — Disjoncteur & Transport HTTP (`CircuitBreakerLlmPort` et `CloudLlmAdapter`)** : si `prompt.containsSensitiveData == true`, les deux classes retournent immédiatement `Err(PrivacyViolationFailure(...))` **avant** toute ouverture de socket vers `llm-proxy`.

### Diagramme 2 — Pipeline de confidentialité et chaîne de routage

```mermaid
flowchart TD
    IN["Question utilisateur (Utterance)"] --> PP["PrivacyPolicy.evaluate(text)"]
    PP --> CHECK{"Signal sensible ou doute detecte ?"}

    CHECK -- "Oui (email, tel, IBAN/carte/NIR, 40 mots-cles, nom, 21 locutions)" --> V1["Verrou 1 : PrivacyRoutingHandler -> local"]
    V1 --> V2["Verrou 2 : AskQuestion._resolveTargets -> local seul, 0 octet cloud"]
    V2 --> V3["Verrou 3 : CachedLlmPort -> bypass cache SQLite"]
    V3 --> LOCAL["Execution llama.cpp (Qwen3.5-0.8B Q4_K_M)"]

    CHECK -- "Non (Clean)" --> MODE{"Mode == test et reseau + circuit OK ?"}
    MODE -- "Oui" --> BOTH["RouteTarget.both : local puis cloud"]
    MODE -- "Non" --> NET{"Reseau disponible et circuit ferme ?"}
    NET -- "Non" --> FALLBACK_LOCAL["AvailabilityRoutingHandler -> local"]
    NET -- "Oui" --> THERM{"Appareil warm ou hot ?"}
    THERM -- "Oui" --> CLOUD_GUARD["Verrou 4 : CloudLlmAdapter verifie !containsSensitiveData"]
    THERM -- "Non" --> COMP{"Longueur >= 120 ou Mots >= 20 ou ? >= 2"}
    COMP -- "Oui" --> CLOUD_GUARD
    COMP -- "Non" --> DEF_LOCAL["DefaultLocalRoutingHandler -> local"]
    CLOUD_GUARD --> CLOUD_HTTP["Supabase Edge Function llm-proxy (SSE)"]
```

---

## 3. Filtrage des Intents, liste blanche isolée et Cas d'usage 1 — `ExecuteCommand` (US-A2)

**Aucune commande Android (Intent) n'est jamais envoyée vers le cloud ni traitée par le LLM.** Le filtrage s'effectue en deux barrières successives puis s'exécute via `MethodChannel` côté Android natif.

### 3.1 Comment les Intents sont filtrés (2 niveaux)

1. **Niveau 1 — Séparation sémantique déterministe (`RuleBasedIntentClassifierAdapter.classify`)** ([rule_based_intent_classifier_adapter.dart](file:///c:/dev/edge_assistant/packages/adapters/lib/src/intent_classifier/rule_based_intent_classifier_adapter.dart#L47-L132)) :
   - Normalise le texte (minuscules, suppression des accents français, remplacement des apostrophes).
   - **Filtre anti-faux-positifs interrogatif en premier (`_looksLikeQuestion`)** : si le texte se termine par `?` ou commence par un préfixe interrogatif (*« c est quoi », « qu est ce », « pourquoi », « comment fonctionne », « comment marche », « explique », « definis », « que signifie », « quel est », « quelle est », « qui est », « est ce que »*), il est **forcé en `IntentKind.question`** même s'il contient des mots de commande (ex. : *"Comment fonctionne le Wi-Fi ?"* ou *"Explique pourquoi ouvre WhatsApp consomme peu de RAM"* ne déclenche **jamais** d'Intent Android).
   - Teste ensuite dans l'ordre :
     1. `_matchesWifiSettings` (`wifi` / `wi-fi` + verbe d'action ou mot seul) → `CommandType.openWifiSettings`
     2. `_matchesAlarm` (`alarme` ou `reveil`) + extraction `_extractAlarmParams` → `CommandType.setAlarm`
     3. `_openAppPattern` (`ouvre` / `ouvrir` / `lance` / `lancer` / `demarre` / `demarrer` / `execute` / `executer` + nettoyage des articles français et formules de politesse) → `CommandType.openApp`
   - Tout le reste → `IntentKind.question` (`default-question`).

2. **Niveau 2 — Double liste blanche d'exécution** :
   - **Liste blanche des commandes (`ExecuteCommand._allowedCommands`)** : n'autorise que `{CommandType.openApp, CommandType.setAlarm, CommandType.openWifiSettings}`.
   - **Liste blanche des applications (`AndroidPhoneActionAdapter.defaultAllowedApps`)** : aucun nom de paquet libre ou arbitraire ne peut être lancé.

---

### 3.2 Liste blanche isolée des commandes et applications autorisées

#### Commandes autorisées (`CommandType`)

| # | `CommandType` | Validation / Paramètres | Intent Android envoyé (`PhoneActionBridge.kt`) |
| --- | --- | --- | --- |
| **1** | `openApp` | `appName` obligatoire + présent dans `defaultAllowedApps` | `getLaunchIntentForPackage` (+ fallbacks Tecno/Transsion) ou `STILL_IMAGE_CAMERA` |
| **2** | `setAlarm` | `hour` entier `0..23` et `minute` entier `0..59` (`ValidationFailure` sinon) | `AlarmClock.ACTION_SET_ALARM` (`HOUR`, `MINUTES`, `SKIP_UI=false`, `MESSAGE`) |
| **3** | `openWifiSettings` | Aucun argument libre | `Settings.Panel.ACTION_WIFI` (Android 10+), repli `Settings.ACTION_WIFI_SETTINGS` (API 28) |

#### Liste blanche des applications (`defaultAllowedApps`) — 33 alias → 13 cibles

Extraite exactement de [packages/adapters/lib/src/intents/android_phone_action_adapter.dart](file:///c:/dev/edge_assistant/packages/adapters/lib/src/intents/android_phone_action_adapter.dart#L62-L96) :

| Alias reconnus (normalisés sans accents) | Identifiant de paquet ou action Android cible | Fallbacks OEM Tecno / Stock (`PhoneActionBridge.kt`) |
| --- | --- | --- |
| `whatsapp` | `com.whatsapp` | `com.whatsapp`, `com.whatsapp.w4b` |
| `chrome`, `google`, `navigateur` | `com.android.chrome` | `com.android.chrome`, `com.transsion.phoenix` |
| `youtube` | `com.google.android.youtube` | `com.google.android.youtube` |
| `maps`, `google maps` | `com.google.android.apps.maps` | `com.google.android.apps.maps` |
| `parametres`, `parametre`, `reglages`, `reglage`, `settings` | `com.android.settings` | `getLaunchIntentForPackage` ou `Settings.ACTION_SETTINGS` |
| `horloge`, `clock` | `com.google.android.deskclock` | `com.google.android.deskclock`, `com.transsion.deskclock`, `com.android.deskclock` |
| `calculatrice`, `calculator` | `com.google.android.calculator` | `com.google.android.calculator`, `com.transsion.calculator`, `com.android.calculator2` |
| `gmail`, `mail`, `email` | `com.google.android.gm` | `com.google.android.gm` |
| `spotify`, `musique` | `com.spotify.music` | `com.spotify.music` |
| `messages`, `message`, `sms` | `com.google.android.apps.messaging` | `com.google.android.apps.messaging`, `com.android.mms`, `com.transsion.mms` |
| `telephone`, `appel`, `appels`, `phone` | `com.google.android.dialer` | `com.google.android.dialer`, `com.sh.smart.caller`, `com.android.dialer` |
| `contacts`, `contact` | `com.google.android.contacts` | `com.google.android.contacts`, `com.sh.smart.contacts`, `com.android.contacts` |
| `appareil photo`, `camera`, `photo` | `android.media.action.STILL_IMAGE_CAMERA` | Action système caméra directe (sans nom de paquet fixe) |

> Toute demande d'ouverture hors de cette table (ex. *« Ouvre MalwareApp »*) est rejetée avant tout appel natif avec `UnsupportedCommandFailure('Application hors liste blanche ou inconnue : ...')`.

---

### 3.3 Détail complet de la commande 2 : `setAlarm`

1. **Extraction linguistique (`RuleBasedIntentClassifierAdapter._extractAlarmParams`)** :
   - L'expression régulière `(\d{1,2})\s*(?:heures?|h|:)\s*(\d{0,2})` extrait l'heure et les minutes depuis des tournures naturelles (*« Mets une alarme à 7 h »*, *« Mets un réveil à 07:05 »*, *« Règle une alarme pour 6 heures 30 »*).
   - Si les minutes sont absentes, la valeur par défaut `'00'` est appliquée ; sinon elle est complétée à 2 chiffres (`padLeft(2, '0')`).
2. **Validation stricte des bornes (`AndroidPhoneActionAdapter._setAlarm`)** :
   - `hour` doit être un entier valide dans `[0, 23]` → sinon `Err(ValidationFailure("Heure d'alarme invalide (0-23 attendu)."))`.
   - `minute` doit être un entier valide dans `[0, 59]` → sinon `Err(ValidationFailure("Minutes d'alarme invalides (0-59 attendu)."))`.
3. **Exécution Android native (`PhoneActionBridge.kt -> launchAlarmIntent`)** :
   - Construit un `Intent(AlarmClock.ACTION_SET_ALARM)` avec `FLAG_ACTIVITY_NEW_TASK`.
   - Injecte uniquement les extras autorisés : `android.intent.extra.alarm.HOUR`, `android.intent.extra.alarm.MINUTES`, `android.intent.extra.alarm.SKIP_UI: false` (affiche l'horloge système pour transparence utilisateur) et `MESSAGE` optionnel.
   - Retourne `ActionResult(executed: true, userMessage: 'Alarme configurée pour $hour h $formattedMin.', commandType: CommandType.setAlarm, durationMs: ...)`.

---

### 3.4 Code métier exact : `ExecuteCommand.execute`, `_openApp` et `_setAlarm`

Extrait de [execute_command.dart](file:///c:/dev/edge_assistant/packages/application/lib/src/use_cases/execute_command.dart#L25-L60) :

```dart
  Future<Result<ActionResult>> execute(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      return const Err(
        ValidationFailure(message: 'Command text cannot be empty.'),
      );
    }

    final intentResult = await _classifier.classify(trimmed);
    if (intentResult case Err<Intent?>(:final failure)) {
      return Err(failure);
    }
    final intent = (intentResult as Success<Intent?>).value;
    final command = intent?.command;

    if (intent == null ||
        intent.kind != IntentKind.command ||
        command == null) {
      return Err(
        UnsupportedCommandFailure(
          message: 'Commande non reconnue : "$trimmed".',
        ),
      );
    }

    if (!_allowedCommands.contains(command.type)) {
      return Err(
        UnsupportedCommandFailure(
          message: 'Commande non autorisée : ${command.type.name}.',
        ),
      );
    }

    return await _phoneAction.execute(command);
  }
```

Extrait de [android_phone_action_adapter.dart](file:///c:/dev/edge_assistant/packages/adapters/lib/src/intents/android_phone_action_adapter.dart#L135-L205) :

```dart
  Future<Result<String>> _openApp(Command command) async {
    final rawApp = (command.parameters['appName'] ?? '').trim();
    if (rawApp.isEmpty) {
      return const Err(
        ValidationFailure(message: "Nom d'application manquant."),
      );
    }

    final normalized = _normalizeKey(rawApp);
    final packageName = _allowedApps[normalized];
    if (packageName == null) {
      return Err(
        UnsupportedCommandFailure(
          message: 'Application hors liste blanche ou inconnue : $rawApp.',
        ),
      );
    }

    if (packageName == cameraAction) {
      await _launcher.launch(
        action: cameraAction,
        flags: const [Flag.FLAG_ACTIVITY_NEW_TASK],
      );
    } else {
      await _launcher.launch(
        action: 'android.intent.action.MAIN',
        package: packageName,
        category: 'android.intent.category.LAUNCHER',
        flags: const [Flag.FLAG_ACTIVITY_NEW_TASK],
      );
    }

    return Success('Ouverture de $rawApp.');
  }

  Future<Result<String>> _setAlarm(Command command) async {
    final hour = int.tryParse(command.parameters['hour'] ?? '');
    final minuteStr = command.parameters['minute'];
    final minute = minuteStr == null ? 0 : int.tryParse(minuteStr);

    if (hour == null || hour < 0 || hour > 23) {
      return const Err(
        ValidationFailure(message: "Heure d'alarme invalide (0-23 attendu)."),
      );
    }
    if (minute == null || minute < 0 || minute > 59) {
      return const Err(
        ValidationFailure(
          message: "Minutes d'alarme invalides (0-59 attendu).",
        ),
      );
    }

    final label = command.parameters['label']?.trim();
    final args = <String, dynamic>{
      'android.intent.extra.alarm.HOUR': hour,
      'android.intent.extra.alarm.MINUTES': minute,
      'android.intent.extra.alarm.SKIP_UI': false,
      if (label != null && label.isNotEmpty)
        'android.intent.extra.alarm.MESSAGE': label,
    };

    await _launcher.launch(
      action: 'android.intent.action.SET_ALARM',
      arguments: args,
      flags: const [Flag.FLAG_ACTIVITY_NEW_TASK],
    );

    final formattedMin = minute.toString().padLeft(2, '0');
    return Success('Alarme configurée pour $hour h $formattedMin.');
  }
```

---

## 4. Cas d'usage 2 — `AskQuestion` (Question routée et streaming, US-A1 / A3 / A4 / A5 / A6)

### 4.1 Fonctionnement pas à pas

1. **Validation & annulation préventive** : refuse une requête vide (`ValidationFailure`) ou un `CancelToken` déjà annulé (`CancelledFailure`).
2. **Lecture de configuration & routage** : lit `ConfigPort.current()` (`llmThreads`, `llmContextSize`, `llmMaxTokens`, `llmNumGpuLayers`) puis appelle `RequestRouter.route(utterance)`. Émet `AskQuestionRouted(decision)`.
3. **Invariant architectural `enableThinking == false`** : dans `GenerationParams` ([prompt.dart](file:///c:/dev/edge_assistant/packages/domain/lib/src/entities/prompt.dart#L74)), `bool get enableThinking => false;` empêche à la compilation toute activation du mode réflexion sur Qwen3.5.
4. **Résolution sécurisée des cibles (`_resolveTargets`)** : si `decision.isPrivacyProtected == true`, retourne impérativement `[Provenance.local]`. Sinon suit `local`, `cloud` (ou repli `local` si pas de proxy cloud) ou `[local, cloud]` en mode test.
5. **Streaming & métrologie** : émet `AskQuestionToken` en direct, mesure le temps avant le 1er mot (`firstTokenMs`), les tokens/seconde (`tokensPerSecond`), la durée totale (`totalMs`), le temps serveur renvoyé par le cloud (`serverDurationMs`) et la taille UTF-8 réellement envoyée (`bytesSentToCloud = 0` en local ou repli). Si le flux bascule sur `Provenance.fallback` via `FallbackLlmPort`, le tampon texte et les compteurs repartent à zéro sur la réponse locale de repli.

### 4.2 Code métier exact : `AskQuestion.execute` et `_resolveTargets`

Extrait de [packages/application/lib/src/use_cases/ask_question.dart](file:///c:/dev/edge_assistant/packages/application/lib/src/use_cases/ask_question.dart#L90-L255) :

```dart
  Stream<AskQuestionEvent> execute(
    Utterance utterance, {
    CancelToken? cancelToken,
    RoutingStrategy? strategyOverride,
  }) async* {
    final effectiveToken = cancelToken ?? CancelToken();
    final trimmed = utterance.text.trim();
    if (trimmed.isEmpty) {
      yield const AskQuestionFailed(
        failure: ValidationFailure(message: 'Question cannot be empty.'),
      );
      return;
    }

    if (effectiveToken.isCancelled) {
      yield const AskQuestionFailed(failure: CancelledFailure());
      return;
    }

    final configResult = await _configPort.current();
    if (configResult case Err<Config>(:final failure)) {
      yield AskQuestionFailed(failure: failure);
      return;
    }
    final config = (configResult as Success<Config>).value;

    final routeResult = await _router.route(
      utterance,
      strategyOverride: strategyOverride,
    );
    if (routeResult case Err<RouteDecision>(:final failure)) {
      yield AskQuestionFailed(failure: failure);
      return;
    }
    final decision = (routeResult as Success<RouteDecision>).value;
    yield AskQuestionRouted(decision);

    final params = GenerationParams(
      maxTokens: config.llmMaxTokens,
      contextSize: config.llmContextSize,
      threads: config.llmThreads,
      numGpuLayers: config.llmNumGpuLayers,
    );

    final targets = _resolveTargets(decision);
    final prompt = Prompt(
      systemPrompt: _systemPrompt,
      userMessage: trimmed,
      containsSensitiveData: decision.isPrivacyProtected,
    );

    for (final target in targets) {
      if (effectiveToken.isCancelled) {
        yield AskQuestionFailed(
          failure: const CancelledFailure(),
          provenance: target,
        );
        return;
      }

      final port = target == Provenance.cloud ? _cloudLlm! : _localLlm;
      final bytesSent = target == Provenance.cloud
          ? utf8.encode(_systemPrompt).length + utf8.encode(trimmed).length
          : 0;
      // ... itération sur port.generate(prompt, params, effectiveToken),
      // mesure de firstTokenMs, tps, gestion fallback, puis émission AskQuestionCompleted(Answer(...))
    }
  }

  List<Provenance> _resolveTargets(RouteDecision decision) {
    if (decision.isPrivacyProtected) {
      return const [Provenance.local];
    }
    return switch (decision.target) {
      RouteTarget.local => const [Provenance.local],
      RouteTarget.cloud =>
        _cloudLlm != null ? const [Provenance.cloud] : const [Provenance.local],
      RouteTarget.both => [
        Provenance.local,
        if (_cloudLlm != null) Provenance.cloud,
      ],
    };
  }
```

---

## 5. Orchestrateur vocal (`VoicePipeline`, `SentenceSplitter`) et mot de lancement (`WakeWordPort`)

### 5.1 Fonctionnement de `VoicePipeline` & `SentenceSplitter`

1. **Écoute (`SpeechToTextPort.listen()`)** : diffuse les transcriptions partielles puis finale (`VoiceTranscriptUpdated`), s'arrête dès que `value.isFinal == true`.
2. **Aiguillage commande vs question** : appelle `_intentClassifier.classify(trimmed)`.
   - Si `intent.kind == IntentKind.command` → exécute `_executeCommand.execute(trimmed)` **sans jamais toucher au LLM**, émet `VoiceCommandExecuted` puis lit la confirmation à voix haute (`_textToSpeech.speak`).
   - Sinon → crée un `Utterance` (UUIDv7 + horodatage UTC), lance `_askQuestion.execute(...)` et alimente `SentenceSplitter`.
3. **Découpage incrémental `SentenceSplitter`** : accumule les jetons streamés et déclenche le TTS dès qu'une phrase complète se termine par `.`, `!`, `?` ou `\n`, tout en **protégeant les nombres décimaux** (ex. `5.7 t/s` ou `Qwen3.5` : si un `.` suit un chiffre en fin de chunk, le splitter attend le token suivant pour vérifier s'il est suivi d'un chiffre).
4. **Annulation rapide (US-A6, < 500 ms)** : `VoicePipeline.cancel(cancelToken)` positionne `cancelToken.cancel()` (propagé jusqu'à `fllamaCancelInference` côté moteur) puis appelle `_speechToText.stop()` et `_textToSpeech.stop()`.

### 5.2 Architecture du mot de lancement (`WakeWordPort`) et configuration « ENIAD »

Dans la couche domaine actuelle :
- Le contrat **`WakeWordPort`** ([wake_word_port.dart](file:///c:/dev/edge_assistant/packages/domain/lib/src/ports/wake_word_port.dart)) définit 3 opérations : `Stream<Result<WakeEvent>> events()`, `Future<Result<void>> start()` et `Future<Result<void>> stop()`.
- L'entité **`WakeEvent`** ([transcript.dart](file:///c:/dev/edge_assistant/packages/domain/lib/src/entities/transcript.dart#L43-L74)) transporte `timestamp` (UTC), `keyword` (ex. `"Hey ENIAD"`) et `confidence`.
- Le faux adaptateur **`FakeWakeWordPort`** ([fake_wake_word_port.dart](file:///c:/dev/edge_assistant/packages/domain/lib/src/fakes/fake_wake_word_port.dart)) permet de simuler l'émission de `WakeEvent` en tests.

> **Statut réel dans le dépôt :** conformément à la [section 3.3 du cahier des charges](file:///c:/dev/edge_assistant/docs/prompt-implementation-multi-agents.md#L112-L128), `WakeWordPort` est **stubbé dans le MVP** (déclenchement par pression sur l'orbe vocal). À la date de ce document, le mot d'éveil **`"Hey ENIAD"` n'est pas encore intégré ni activé dans `Config` ou `engine_vosk`** tant que le choix d'implémentation (faux MVP vs écoute continue Vosk + ADR) n'a pas été validé. Le point d'extension prévu consiste à connecter un écouteur sur `WakeWordPort.events()` filtrant `event.keyword == config.wakeWord` pour déclencher automatiquement `VoicePipeline.run()`.

### 5.3 Code métier exact : `VoicePipeline` & `SentenceSplitter`

Extrait de [voice_pipeline.dart](file:///c:/dev/edge_assistant/packages/application/lib/src/pipeline/voice_pipeline.dart#L176-L249) et [sentence_splitter.dart](file:///c:/dev/edge_assistant/packages/application/lib/src/pipeline/sentence_splitter.dart#L32-L75) :

```dart
    final intentResult = await _intentClassifier.classify(trimmed);
    if (intentResult case Err<Intent?>(:final failure)) {
      yield VoicePipelineFailed(failure);
      return;
    }
    final intent = (intentResult as Success<Intent?>).value;

    if (intent != null &&
        intent.kind == IntentKind.command &&
        intent.command != null) {
      final actionResult = await _executeCommand.execute(trimmed);
      switch (actionResult) {
        case Success<ActionResult>(:final value):
          yield VoiceCommandExecuted(value);
          if (!effectiveToken.isCancelled) {
            await _textToSpeech.speak(value.userMessage);
          }
        case Err<ActionResult>(:final failure):
          yield VoicePipelineFailed(failure);
      }
      return;
    }
    // ... sinon AskQuestion.execute(...) -> SentenceSplitter -> _textToSpeech.speak(...)

  Future<void> cancel(CancelToken cancelToken) async {
    cancelToken.cancel();
    await _speechToText.stop();
    await _textToSpeech.stop();
  }
```

```dart
  List<String> _extractCompleteSentences() {
    final text = _buffer.toString();
    final sentences = <String>[];
    var start = 0;

    for (var i = 0; i < text.length; i++) {
      final unit = text.codeUnitAt(i);
      final isTerminator =
          unit == 0x2E || unit == 0x21 || unit == 0x3F || unit == 0x0A;
      if (!isTerminator) continue;

      if (unit == 0x2E) {
        final prevIsDigit = i > 0 && _isDigit(text.codeUnitAt(i - 1));
        if (prevIsDigit) {
          if (i + 1 >= text.length) {
            // Attend le token suivant pour distinguer "5." + "7" de "5."
            break;
          }
          if (_isDigit(text.codeUnitAt(i + 1))) {
            continue;
          }
        }
      }

      final candidate = text.substring(start, i + 1).trim();
      if (candidate.isNotEmpty) {
        sentences.add(candidate);
      }
      start = i + 1;
    }

    if (start > 0) {
      final remainder = text.substring(start);
      _buffer
        ..clear()
        ..write(remainder);
    }

    return sentences;
  }
```

### Diagramme 3 — Séquence du pipeline vocal (`VoicePipeline`)

```mermaid
sequenceDiagram
    participant U as Utilisateur
    participant WW as "WakeWordPort (extension future)"
    participant VP as "VoicePipeline"
    participant STT as "SpeechToTextPort (Vosk)"
    participant IC as "RuleBasedIntentClassifier"
    participant EC as "ExecuteCommand + AndroidBridge"
    participant AQ as "AskQuestion + RequestRouter"
    participant TTS as "TextToSpeechPort (Android TTS)"

    Note over U,WW: "MVP : appui bouton (extension : WakeEvent Hey ENIAD)"
    U->>VP: "run(cancelToken)"
    VP->>STT: "listen()"
    STT-->>VP: "Transcript partiels puis isFinal=true"
    VP->>IC: "classify(trimmed)"

    alt "IntentKind.command (liste blanche)"
        IC-->>VP: "Command(openApp | setAlarm | openWifiSettings)"
        VP->>EC: "execute(trimmed) — ZERO appel LLM"
        EC-->>VP: "ActionResult(userMessage, durationMs)"
        VP->>TTS: "speak(userMessage)"
    else "IntentKind.question"
        IC-->>VP: "Intent(question)"
        VP->>AQ: "execute(Utterance, cancelToken)"
        AQ-->>VP: "AskQuestionRouted + AskQuestionToken..."
        VP->>TTS: "speak(phrase) via SentenceSplitter"
        AQ-->>VP: "AskQuestionCompleted(Answer + metriques)"
    end
```

---

## 6. Cas d'usage 3 — `ClassifyImage` (Classification locale / cloud et repli, US-V1 / US-V2)

### 6.1 Fonctionnement pas à pas

1. Vérifie que `image.bytes` n'est pas vide (`ValidationFailure` sinon).
2. Lit `ConfigPort` et `DeviceStatePort`.
3. Décide la cible cloud (`canUseCloud`) uniquement si les **4 conditions** sont réunies : `_cloudVision != null`, réseau disponible (`hasNetwork`), disjoncteur fermé (`!isCloudCircuitOpen`), et (`preferCloud == true` ou appareil chaud `isWarmOrHot`). Sinon → exécution directe sur `_localVision` (TFLite `int8`, hors ligne possible).
4. **Repli automatique transparent** : si `_cloudVision.classify(image)` échoue avec `NetworkFailure` ou `CircuitOpenFailure`, `bytesSentToCloud` est remis à `0`, `routingRule` passe à `RoutingRule.availability`, et `_localVision.classify(image)` prend le relais avec `Provenance.fallback`.
5. **Télémétrie (`MetricsPort`)** : enregistre une `Measurement` (`UseCaseType.classifyImage`, quantification `'float32'` si cloud, `'int8'` sinon, `latencyMs`, `serverDurationMs`, `routingRule`, `bytesSentToCloud`).

### 6.2 Code métier exact : `ClassifyImage.execute`

Extrait de [packages/application/lib/src/use_cases/classify_image.dart](file:///c:/dev/edge_assistant/packages/application/lib/src/use_cases/classify_image.dart#L27-L133) :

```dart
  Future<Result<ImageLabel>> execute(
    ImageBytes image, {
    bool preferCloud = false,
  }) async {
    if (image.bytes.isEmpty) {
      return const Err(
        ValidationFailure(message: 'Image bytes cannot be empty.'),
      );
    }

    final configResult = await _configPort.current();
    if (configResult case Err<Config>(:final failure)) {
      return Err(failure);
    }
    final config = (configResult as Success<Config>).value;

    final stateResult = await _deviceStatePort.current();
    if (stateResult case Err<DeviceState>(:final failure)) {
      return Err(failure);
    }
    final deviceState = (stateResult as Success<DeviceState>).value;

    final canUseCloud =
        _cloudVision != null &&
        deviceState.hasNetwork &&
        !deviceState.isCloudCircuitOpen &&
        (preferCloud || deviceState.isWarmOrHot);

    final sw = Stopwatch()..start();
    late Result<ImageLabel> result;
    late RoutingRule routingRule;
    var bytesSentToCloud = 0;

    if (canUseCloud) {
      routingRule = deviceState.isWarmOrHot
          ? RoutingRule.thermal
          : RoutingRule.complexity;
      bytesSentToCloud = image.bytes.length;
      final cloudResult = await _cloudVision.classify(image);
      switch (cloudResult) {
        case Success<ImageLabel>(:final value):
          sw.stop();
          result = Success(
            value.copyWith(
              provenance: Provenance.cloud,
              latencyMs: value.latencyMs > 0
                  ? value.latencyMs
                  : sw.elapsedMilliseconds,
            ),
          );
        case Err<ImageLabel>(:final failure):
          if (failure is NetworkFailure || failure is CircuitOpenFailure) {
            bytesSentToCloud = 0;
            routingRule = RoutingRule.availability;
            final localFallback = await _localVision.classify(image);
            sw.stop();
            result = switch (localFallback) {
              Success<ImageLabel>(:final value) => Success(
                value.copyWith(
                  provenance: Provenance.fallback,
                  latencyMs: value.latencyMs > 0
                      ? value.latencyMs
                      : sw.elapsedMilliseconds,
                ),
              ),
              Err<ImageLabel>(:final failure) => Err(failure),
            };
          } else {
            sw.stop();
            result = Err(failure);
          }
      }
    } else {
      routingRule = deviceState.hasNetwork && !deviceState.isCloudCircuitOpen
          ? RoutingRule.defaultLocal
          : RoutingRule.availability;
      result = await _localVision.classify(image);
      sw.stop();
    }

    if (result case Success<ImageLabel>(:final value)) {
      final metricsPort = _metricsPort;
      if (metricsPort != null) {
        final measurement = Measurement(
          id: _idGenerator(),
          useCase: UseCaseType.classifyImage,
          provenance: value.provenance,
          model: value.modelName,
          quantization:
              value.provenance == Provenance.cloud ? 'float32' : 'int8',
          threads: config.llmThreads,
          firstTokenMs: value.latencyMs,
          totalMs: value.latencyMs,
          generatedTokens: 1,
          tokensPerSecond: 0,
          serverDurationMs: value.serverDurationMs,
          network: deviceState.network,
          thermal: deviceState.thermal,
          routingRule: routingRule,
          bytesSentToCloud: bytesSentToCloud,
        );
        await metricsPort.record(measurement);
      }
    }

    return result;
  }
```

### Diagramme 4 — Flux de décision `ClassifyImage`

```mermaid
flowchart TD
    IMG["ImageBytes"] --> VAL{"bytes.isEmpty ?"}
    VAL -- "Oui" --> ERR_V["Err(ValidationFailure)"]
    VAL -- "Non" --> COND{"_cloudVision != null et hasNetwork et !circuitOpen et (preferCloud ou warm/hot) ?"}

    COND -- "Non" --> LOC["VisionPort local (EfficientNet-Lite0 int8)"]
    LOC --> MET["MetricsPort.record(quant='int8')"]

    COND -- "Oui" --> CLD["VisionPort cloud (float32)"]
    CLD -- "Succes" --> MET_C["MetricsPort.record(provenance=cloud, quant='float32')"]
    CLD -- "NetworkFailure / CircuitOpenFailure" --> FB["Repli local (provenance=fallback, bytesSentToCloud=0)"]
    FB --> MET_F["MetricsPort.record(routingRule=availability, quant='int8')"]
    CLD -- "Autre echec" --> ERR_O["Err(failure)"]
```

---

## 7. Cas d'usage 4 — `RunBenchmark` (Série comparative local vs cloud, US-A7)

### 7.1 Fonctionnement pas à pas

1. Utilise le jeu par défaut (`defaultQuestions` sans données personnelles) ou une liste personnalisée non vide (`ValidationFailure` sinon).
2. Crée un `BenchmarkRun(status: BenchmarkRunStatus.running)` identifié par un UUIDv7 (`runId`).
3. Pour chaque question :
   - **Évalue `PrivacyPolicy.evaluate(question)`** : si une donnée personnelle était présente même en mode test, `containsSensitiveData = true` et **`canRunCloud` devient strictement `false`** (aucun octet envoyé).
   - Exécute d'abord la passe locale `_localLlm` via `_runSingle`, puis (si `!privacy.isSensitive && cloudPort != null && hasNetwork && !isCloudCircuitOpen`) la passe cloud `_cloudLlm`.
   - **Séparation stricte du chronomètre** : dans `_runSingle`, `Stopwatch` mesure **uniquement** le stream `port.generate(...)` et est arrêté **avant** `MetricsPort.record(value)` (section 3.5 & I4).
4. Clôture la série avec `BenchmarkRunStatus.completed` (ou `cancelled` si `CancelToken` déclenché).

### 7.2 Code métier exact : `RunBenchmark.execute` et `_runSingle`

Extrait de [packages/application/lib/src/use_cases/run_benchmark.dart](file:///c:/dev/edge_assistant/packages/application/lib/src/use_cases/run_benchmark.dart#L111-L264) :

```dart
    for (final question in suite) {
      if (effectiveToken.isCancelled) {
        cancelled = true;
        break;
      }

      final privacy = _privacyPolicy.evaluate(question);
      final prompt = Prompt(
        systemPrompt: _systemPrompt,
        userMessage: question,
        containsSensitiveData: privacy.isSensitive,
      );

      final localOutcome = await _runSingle(
        port: _localLlm,
        prompt: prompt,
        params: params,
        cancelToken: effectiveToken,
        provenance: Provenance.local,
        model: config.localModelName,
        quantization: config.localQuantization,
        threads: config.llmThreads,
        deviceState: deviceState,
        routingRule:
            privacy.isSensitive ? RoutingRule.privacy : RoutingRule.testMode,
        benchmarkRunId: runId,
        bytesSentToCloud: 0,
      );

      if (localOutcome case Success<Measurement>(:final value)) {
        measurements.add(value);
        final recordResult = await _metricsPort.record(value);
        if (recordResult case Err<void>(:final failure)) {
          failures.add(failure);
        }
      } else if (localOutcome case Err<Measurement>(:final failure)) {
        failures.add(failure);
        if (failure is CancelledFailure) {
          cancelled = true;
          break;
        }
      }

      final cloudPort = _cloudLlm;
      final canRunCloud =
          !privacy.isSensitive &&
          cloudPort != null &&
          deviceState.hasNetwork &&
          !deviceState.isCloudCircuitOpen &&
          !effectiveToken.isCancelled;
      // ... si canRunCloud : appel _runSingle sur cloudPort et record séparé
    }
```

```dart
    final sw = Stopwatch()..start();
    // ...
    await for (final chunk in port.generate(prompt, params, cancelToken)) {
      // ... comptage firstTokenMs et generatedTokens uniquement pendant l'inférence
    }
    sw.stop();
```

---

## 8. Cas d'usage 5 — `SyncMeasurements` (Patron Outbox hors ligne d'abord, US-T3)

### 8.1 Fonctionnement pas à pas

1. **Pause pendant benchmark** : si `isBenchmarkRunning == true`, retourne immédiatement `skippedReason: 'benchmark_running'` pour ne pas perturber les mesures CPU/réseau.
2. **Contraintes réseau / Wi-Fi** : si `!deviceState.hasNetwork` → `'offline'`. Si `!allowCellular && network != NetworkType.wifi` → `'not_on_wifi'`.
3. **Lecture transactionnelle par lot** : demande à `OutboxPort.pendingBatch(limit: config.syncBatchSize, now: batchCutoff)` les mesures prêtes (ou toutes si `ignoreBackoff: true` lors d'un appui manuel).
4. **Envoi idempotent & confirmation stricte** : appelle `RemoteMeasurementStorePort.upsertBatch(measurements)` (idempotent sur la clé primaire UUIDv7).
   - **Succès serveur** → appelle `OutboxPort.markSent(ids)`. Aucune ligne n'est jamais supprimée avant la confirmation.
   - **Échec serveur** → calcule un backoff exponentiel borné avec gigue positive (`0..20 %`) : base `30 s`, doublé à chaque tentative (`30 s`, `60 s`, `120 s`… plafonné à `3600 s` / 1 h), puis appelle `OutboxPort.markFailed(..., permanent: nextAttempt >= 10)`.

### 8.2 Code métier exact : `SyncMeasurements.execute` et `computeBackoff`

Extrait de [packages/application/lib/src/use_cases/sync_measurements.dart](file:///c:/dev/edge_assistant/packages/application/lib/src/use_cases/sync_measurements.dart#L71-L207) :

```dart
  Future<Result<SyncResult>> execute({
    bool isBenchmarkRunning = false,
    bool allowCellular = false,
    bool ignoreBackoff = false,
  }) async {
    if (isBenchmarkRunning) {
      return const Success(
        SyncResult(
          syncedCount: 0,
          failedCount: 0,
          permanentlyFailedCount: 0,
          skippedReason: 'benchmark_running',
        ),
      );
    }

    final stateResult = await _deviceStatePort.current();
    if (stateResult case Err<DeviceState>(:final failure)) {
      return Err(failure);
    }
    final deviceState = (stateResult as Success<DeviceState>).value;

    if (!deviceState.hasNetwork) {
      return const Success(
        SyncResult(
          syncedCount: 0,
          failedCount: 0,
          permanentlyFailedCount: 0,
          skippedReason: 'offline',
        ),
      );
    }

    if (!allowCellular && deviceState.network != NetworkType.wifi) {
      return const Success(
        SyncResult(
          syncedCount: 0,
          failedCount: 0,
          permanentlyFailedCount: 0,
          skippedReason: 'not_on_wifi',
        ),
      );
    }

    final configResult = await _configPort.current();
    if (configResult case Err<Config>(:final failure)) {
      return Err(failure);
    }
    final config = (configResult as Success<Config>).value;

    final currentTime = _now().toUtc();
    final batchCutoff = ignoreBackoff
        ? currentTime.add(const Duration(seconds: maxDelaySeconds + 60))
        : currentTime;
    final batchResult = await _outboxPort.pendingBatch(
      limit: config.syncBatchSize,
      now: batchCutoff,
    );
    if (batchResult case Err<List<OutboxEntry>>(:final failure)) {
      return Err(failure);
    }
    final entries = (batchResult as Success<List<OutboxEntry>>).value;
    if (entries.isEmpty) {
      return const Success(
        SyncResult(
          syncedCount: 0,
          failedCount: 0,
          permanentlyFailedCount: 0,
        ),
      );
    }

    final measurements = entries.map((e) => e.measurement).toList();
    final remoteResult = await _remoteStore.upsertBatch(measurements);

    if (remoteResult case Success<void>()) {
      final markResult = await _outboxPort.markSent(
        entries.map((e) => e.id).toList(),
      );
      if (markResult case Err<void>(:final failure)) {
        return Err(failure);
      }
      return Success(
        SyncResult(
          syncedCount: entries.length,
          failedCount: 0,
          permanentlyFailedCount: 0,
        ),
      );
    }

    final failure = (remoteResult as Err<void>).failure;
    var failedCount = 0;
    var permanentCount = 0;

    for (final entry in entries) {
      final nextAttempt = entry.attemptCount + 1;
      final isPermanent = nextAttempt >= maxAttempts;
      final nextRetryAt = isPermanent
          ? null
          : currentTime.add(computeBackoff(entry.attemptCount));

      final markResult = await _outboxPort.markFailed(
        id: entry.id,
        error: failure.message,
        nextRetryAt: nextRetryAt,
        permanent: isPermanent,
      );
      if (markResult case Err<void>(:final failure)) {
        return Err(failure);
      }

      if (isPermanent) {
        permanentCount++;
      } else {
        failedCount++;
      }
    }

    return Success(
      SyncResult(
        syncedCount: 0,
        failedCount: failedCount,
        permanentlyFailedCount: permanentCount,
      ),
    );
  }

  Duration computeBackoff(int previousAttempts) {
    final shift = previousAttempts.clamp(0, 10);
    final exponential = baseDelaySeconds * (1 << shift);
    final base = min(maxDelaySeconds, exponential);
    final jitter = (base * 0.2 * _random.nextDouble()).round();
    final seconds = min(maxDelaySeconds, base + jitter);
    return Duration(seconds: seconds);
  }
```

### Diagramme 5 — Patron Outbox et reprise exponentielle (`SyncMeasurements`)

```mermaid
sequenceDiagram
    participant WM as "WorkManager / Bouton Sync"
    participant SM as "SyncMeasurements"
    participant DS as "DeviceStatePort"
    participant OB as "OutboxPort (Drift WAL)"
    participant SB as "RemoteMeasurementStorePort (Supabase)"

    WM->>SM: "execute(isBenchmarkRunning, ignoreBackoff)"
    alt "Benchmark actif"
        SM-->>WM: "SyncResult(skippedReason='benchmark_running')"
    else "Benchmark inactif"
        SM->>DS: "current()"
        alt "Hors ligne ou pas en Wi-Fi"
            SM-->>WM: "SyncResult(skippedReason='offline' ou 'not_on_wifi')"
        else "Wi-Fi disponible"
            SM->>OB: "pendingBatch(limit=25, now)"
            OB-->>SM: "List<OutboxEntry>"
            SM->>SB: "upsertBatch(measurements) — idempotent sur UUIDv7"
            alt "Confirmation serveur (Success)"
                SB-->>SM: "Success(null)"
                SM->>OB: "markSent(ids)"
                SM-->>WM: "SyncResult(syncedCount=N)"
            else "Erreur reseau / serveur"
                SB-->>SM: "Err(Failure)"
                loop "Pour chaque entree du lot"
                    SM->>OB: "markFailed(nextRetryAt=30s*2^attempt+jitter, permanent>=10)"
                end
                SM-->>WM: "SyncResult(failedCount, permanentlyFailedCount)"
            end
        end
    end
```

---

## 9. Tableau récapitulatif et preuves par tests automatisés

| Composant / Cas d'usage | Fichier source | Invariant critique | Suites de tests de référence |
| --- | --- | --- | --- |
| **Filtrage confidentialité** | [privacy_policy.dart](file:///c:/dev/edge_assistant/packages/domain/lib/src/rules/privacy_policy.dart) | 6 catégories `PrivacySignal` + doute → local | [privacy_policy_test.dart](file:///c:/dev/edge_assistant/packages/domain/test/privacy_policy_test.dart) |
| **Routeur 6 règles** | [request_router.dart](file:///c:/dev/edge_assistant/packages/application/lib/src/routing/request_router.dart) | `privacy` avant `testMode` | [request_router_test.dart](file:///c:/dev/edge_assistant/packages/application/test/request_router_test.dart) |
| **Filtrage Intents FR** | [rule_based_intent_classifier_adapter.dart](file:///c:/dev/edge_assistant/packages/adapters/lib/src/intent_classifier/rule_based_intent_classifier_adapter.dart) | Questions prioritaires avant commandes | [intent_classifier_adapter_test.dart](file:///c:/dev/edge_assistant/packages/adapters/test/intent_classifier_adapter_test.dart) |
| **Liste blanche Intents** | [android_phone_action_adapter.dart](file:///c:/dev/edge_assistant/packages/adapters/lib/src/intents/android_phone_action_adapter.dart) | 33 alias → 13 cibles + bornes alarme | [android_phone_action_adapter_test.dart](file:///c:/dev/edge_assistant/packages/adapters/test/android_phone_action_adapter_test.dart) |
| **US-A2 `ExecuteCommand`** | [execute_command.dart](file:///c:/dev/edge_assistant/packages/application/lib/src/use_cases/execute_command.dart) | Zéro dépendance `LlmPort`, 3 `CommandType` | [execute_command_test.dart](file:///c:/dev/edge_assistant/packages/application/test/execute_command_test.dart) |
| **US-A1/A3/A6 `AskQuestion`** | [ask_question.dart](file:///c:/dev/edge_assistant/packages/application/lib/src/use_cases/ask_question.dart) | `enableThinking == false`, 0 octet si privé | [ask_question_test.dart](file:///c:/dev/edge_assistant/packages/application/test/ask_question_test.dart) |
| **Pipeline vocal + TTS** | [voice_pipeline.dart](file:///c:/dev/edge_assistant/packages/application/lib/src/pipeline/voice_pipeline.dart) | Bifurcation commande/LLM + décimaux `5.7` | [voice_pipeline_test.dart](file:///c:/dev/edge_assistant/packages/application/test/voice_pipeline_test.dart) |
| **US-V1/V2 `ClassifyImage`** | [classify_image.dart](file:///c:/dev/edge_assistant/packages/application/lib/src/use_cases/classify_image.dart) | Repli `fallback` auto si réseau coupé | [classify_image_test.dart](file:///c:/dev/edge_assistant/packages/application/test/classify_image_test.dart) |
| **US-A7 `RunBenchmark`** | [run_benchmark.dart](file:///c:/dev/edge_assistant/packages/application/lib/src/use_cases/run_benchmark.dart) | Chronomètre hors `MetricsPort.record` | [run_benchmark_test.dart](file:///c:/dev/edge_assistant/packages/application/test/run_benchmark_test.dart) |
| **US-T3 `SyncMeasurements`** | [sync_measurements.dart](file:///c:/dev/edge_assistant/packages/application/lib/src/use_cases/sync_measurements.dart) | Suppression outbox uniquement après ACK | [sync_measurements_test.dart](file:///c:/dev/edge_assistant/packages/application/test/sync_measurements_test.dart) |
| **Verrou réseau cloud** | [cloud_llm_adapter.dart](file:///c:/dev/edge_assistant/packages/adapters/lib/src/cloud/cloud_llm_adapter.dart) | Refus `PrivacyViolationFailure` avant HTTP | [cloud_llm_adapter_test.dart](file:///c:/dev/edge_assistant/packages/adapters/test/cloud_llm_adapter_test.dart) |
