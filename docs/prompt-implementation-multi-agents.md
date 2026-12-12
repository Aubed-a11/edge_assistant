# Prompt — Implémentation multi-agents de « Edge Assistant » (nom provisoire)

> À donner à l'orchestrateur de l'environnement multi-agents, avec les livrables du design system (`tokens.json`, table Flutter `EaTokens`, maquettes, décisions de design).
> Le développement avance **par incréments**. Aucun incrément ne commence tant que le précédent n'a pas passé sa **porte de qualité**.

---

## 0. Mission

Construire une application Android Flutter qui prouve, **par des mesures**, ce qu'apporte l'IA embarquée (edge AI) face au cloud, sur un téléphone d'entrée de gamme.

**Deux cas d'usage seulement :**
1. **Assistant vocal** : l'utilisateur appuie pour parler ; l'assistant exécute une **commande du téléphone** ou répond à une **question générale**, en local ou dans le cloud selon un routeur.
2. **Classification d'images** : une photo → un libellé et un score de confiance, en local ou dans le cloud.

> **Répartition pour la vision :** l'utilisateur réalise **lui-même** le moteur de vision (modèle, compression, adaptateurs TFLite local et cloud, package `engine_tflite`). Les agents livrent le **contrat `VisionPort`**, son **faux adaptateur**, sa **suite de tests de contrat**, le cas d'usage `ClassifyImage`, l'écran Vision branché sur le faux, et le point de branchement dans `app`. Les agents **ne modifient pas** `engine_tflite`.

**Le produit n'est pas une démo marketing.** Chaque réponse affiche sa provenance (local / cloud), la raison du routage et ses mesures. Toute fonctionnalité hors de ces deux cas d'usage est **interdite** dans cette phase.

---

## 1. Organisation des agents

### 1.1 Rôles

| Rôle | Responsabilités | Peut modifier |
|---|---|---|
| **Product Owner** | Tient le backlog (section 5), écrit les critères d'acceptation, valide fonctionnellement chaque incrément, refuse toute fonctionnalité hors périmètre | `docs/backlog.md` |
| **Architecte** | Garant des règles de la section 3. Fige les **contrats (ports)** avant tout développement, rédige les ADR, relit chaque changement, **rejette** toute violation de dépendance | `packages/domain` (contrats), `docs/adr/`, scripts de CI |
| **Dev Cœur** | Domaine et application : entités, cas d'usage, routeur | `packages/domain`, `packages/application` |
| **Dev Moteurs** | Adaptateurs natifs : llama.cpp, Vosk | `packages/engine_llamacpp`, `packages/engine_vosk` |
| **Dev Adaptateurs** | Adaptateurs légers : stockage, mesures, plateforme Android, cloud | `packages/adapters` |
| **Dev UI** | Design system et écrans, à partir des livrables de design | `packages/ui` |
| **Dev Données** | Schéma Supabase, politiques de sécurité, Edge Function proxy, back-office Streamlit | `supabase/`, `tools/backoffice/` |
| **Testeur** | Écrit les tests **à partir des critères d'acceptation et des contrats, avant ou en même temps que le code** : unitaires, de contrat, d'intégration, de bout en bout | `**/test/`, `integration_test/` |
| **QA** | Exécute les portes de qualité (section 7), mesure les budgets de performance sur l'appareil, vérifie l'accessibilité et le protocole de mesure | `docs/qa/` |

### 1.2 Règles de collaboration

1. **Contrat d'abord.** Au début de chaque incrément, l'Architecte fige les interfaces des ports concernés. Ensuite seulement, développeurs et testeurs travaillent **en parallèle** : les testeurs contre le contrat, les développeurs derrière.
2. **Propriété des packages.** Un agent ne modifie que ses packages (tableau 1.1). Un changement de contrat du domaine passe obligatoirement par l'Architecte, avec un ADR.
3. **Faux adaptateurs.** Chaque port a un faux adaptateur (`Fake…`) livré avec le contrat. Le cœur et l'UI avancent sans attendre les moteurs réels.
4. **Pas de fusion sans porte verte** (section 7).
5. **Rapport de fin de tâche** de chaque agent : ce qui est fait, les tests ajoutés, les écarts au contrat, les risques.

---

## 2. Contexte technique vérifié (ne pas réinventer)

### 2.1 Appareil cible (mesuré)
- **Tecno Spark 10**, Android 13, Helio G37 (8 × Cortex-A53 : 4 à 2,3 GHz + 4 à 1,7 GHz), GPU PowerVR GE8320 faible, **8 Go de RAM physique** (les 5 Go « virtuels » ne comptent pas). Écran 720 × 1612 px → **360 × 806 dp**.
- Appareil secondaire de mesure : Galaxy S8, Android 9 (API 28), 4 Go de RAM.
- **Budget mémoire de l'appli : 2 à 3 Go maximum.**

### 2.2 Mesures déjà obtenues (référence pour les tests de performance)
- Qwen3.5-0.8B Q4_K_M (542 Mo) via llama.cpp : **lecture du prompt ≈ 13 à 18 t/s**, **génération ≈ 5 à 7 t/s**.
- Dans Flutter (spike, `fllama_cpp`) : **≈ 5,7 t/s à chaud** ; **le 1er appel à froid inclut ≈ 15 s de chargement** du modèle.
- **La chauffe du processeur pèse plus que le nombre de threads** (jusqu'à −30 % en fin de série). Le nombre de threads est un **paramètre du profil matériel**, jamais une constante.

### 2.3 Pile retenue
- **Flutter 3.50.3 / Dart 3.14.3.** `package:flutter/material.dart` est déprécié : utiliser `package:material_ui/material_ui.dart`.
- **LLM local** : `fllama_cpp` 1.5.1 (validé par le spike).
  - `fllamaChat(OpenAiRequest, callback)` renvoie un `requestId` ; `fllamaCancelInference(requestId)` annule.
  - `OpenAiRequest(enableThinking: false)` **obligatoire** : le mode réflexion de Qwen3.5 est trop lent sur cet appareil.
  - Le nombre de threads n'est **pas** exposé par `fllamaChat` ; il l'est par l'API bas niveau `fllamaInference(FllamaInferenceRequest, …)`.
  - `numGpuLayers: 0` (CPU uniquement), `contextSize: 2048`.
- **Voix → texte** : Vosk, modèle français léger (`vosk-model-small-fr`), en streaming. Vérifier la maintenance du plugin Flutter avant adoption ; sinon, plugin maison via `MethodChannel`.
- **Texte → voix** : synthèse native Android (`flutter_tts`).
- **Commandes** : Intents Android (`android_intent_plus`) : ouvrir une appli, régler une alarme, ouvrir le panneau Wi-Fi (une appli ne peut plus activer le Wi-Fi elle-même depuis Android 10).
- **Vision locale** : EfficientNet-Lite0 int8 en TFLite (`tflite_flutter`), **réalisée par l'utilisateur**.
- **Stockage** : `drift` + SQLite en mode WAL (cache, mesures).
- **Injection** : Riverpod, **uniquement** dans `app` et `ui`.
- **Cloud (comparaison)** : **le même moteur et le même modèle** que sur le téléphone, pour isoler l'effet de la compression : `llama-server` (llama.cpp) servant **Qwen3.5-0.8B en F16 GGUF**, API compatible OpenAI, en streaming. Hébergement : Hugging Face Inference Endpoints (moteur llama.cpp, à vérifier) ou une VM (par exemple OCI). La vision cloud sert la version float32 du même modèle. L'appli n'appelle **jamais** l'endpoint directement : elle passe par un **proxy Supabase Edge Function**, qui garde la clé côté serveur, limite les requêtes et ajoute le temps serveur à la réponse.
- **Temps serveur** : l'endpoint cloud renvoie (ou journalise) son propre temps de calcul, pour séparer le temps réseau du temps de calcul dans l'analyse.
- **Supabase** (service géré) : Postgres pour les mesures, Edge Function proxy pour le cloud. L'appli n'embarque que l'URL et la clé publique `anon`, protégées par des politiques RLS.
- **Back-office** : Streamlit (Python), qui lit Supabase en lecture seule.
- **Synchronisation** : `workmanager` côté Android, `supabase_flutter` pour l'envoi.
- **Polices** : Outfit et JetBrains Mono **embarquées en assets**. `google_fonts` est interdit, parce que l'appli doit fonctionner hors ligne.

---

## 3. Règles d'architecture (non négociables)

### 3.1 Style et règle de dépendance
Architecture **hexagonale (ports et adaptateurs)**. **Les dépendances du code ne pointent que vers l'intérieur.** Le domaine ne dépend de rien. Aucun adaptateur ne dépend d'un autre adaptateur. Le graphe des packages est **acyclique**.

### 3.2 Structure du monorepo (pub workspace)

```
edge_assistant/
├── packages/
│   ├── domain/            # Dart pur : entités, objets valeur, ports, règles. Pas de Flutter dans le pubspec.
│   ├── application/       # dépend de domain seul : cas d'usage, pipeline vocal, routeur
│   ├── engine_llamacpp/   # fllama_cpp → LlmPort
│   ├── engine_vosk/       # Vosk → SpeechToTextPort
│   ├── engine_tflite/     # TFLite → VisionPort — RÉSERVÉ À L'UTILISATEUR, les agents n'y touchent pas
│   ├── adapters/          # adaptateurs légers : drift, Intents, TTS, état de l'appareil, cloud HTTP, règles d'intention
│   └── ui/                # design system (EaTokens, composants Ea*) + écrans
├── app/                   # racine de composition : instancie, décore, injecte (Riverpod), main.dart
├── supabase/              # migrations SQL, politiques RLS, functions/llm-proxy
├── tools/                 # scripts Python (hors app) ; tools/backoffice = Streamlit
└── docs/                  # adr/, backlog.md, qa/
```

### 3.3 Contenu du domaine (MVP)
- **Entités et valeurs** : `Utterance`, `Intent`, `Command`, `Answer`, `Token`, `ImageLabel`, `Measurement`, `RouteDecision` (avec la règle décisive et sa raison), `DeviceState`, `Provenance` (local, cloud, repli).
- **Erreurs typées** : classes `sealed` (`Failure`). Aucune exception ne traverse un port.
- **Ports secondaires** :

| Port | Signature indicative | Adaptateurs MVP |
|---|---|---|
| `WakeWordPort` | `Stream<WakeEvent> events()`, `start()`, `stop()` | **Contrat + faux seulement** (déclenchement par bouton dans le MVP) |
| `SpeechToTextPort` | `Stream<Transcript> listen()`, `stop()` | Vosk ; faux |
| `IntentClassifierPort` | `Future<Intent?> classify(String text)` | Classifieur à règles ; faux |
| `LlmPort` | `Stream<Token> generate(Prompt, GenerationParams, CancelToken)` | llama.cpp (local) ; cloud ; faux |
| `TextToSpeechPort` | `Future<void> speak(String sentence)`, `stop()` | TTS Android ; faux |
| `PhoneActionPort` | `Future<ActionResult> execute(Command)` | Intents Android ; faux |
| `VisionPort` | `Future<ImageLabel> classify(ImageBytes)` | Faux (agents) ; TFLite local et cloud **par l'utilisateur** |
| `CachePort` | `read`, `write`, `invalidate` | LRU mémoire, puis drift ; faux |
| `MetricsPort` | `Future<void> record(Measurement)` (écrit la mesure **et** sa ligne d'outbox dans la même transaction), `exportCsv()` en secours | drift ; faux |
| `OutboxPort` | `pendingBatch(limit)`, `markSent(ids)`, `markFailed(id, error, nextRetryAt)` | drift ; faux |
| `RemoteMeasurementStorePort` | `Future<void> upsertBatch(List<Measurement>)` (idempotent sur l'UUIDv7) | Supabase ; faux |
| `DeviceStatePort` | `Stream<DeviceState>` (réseau, thermique, RAM libre) | Android ; faux |
| `ConfigPort` | `Config current()` (threads, seuils, mode) | valeurs locales ; faux |

- **Règles pures** : `PrivacyPolicy` (détection de données personnelles : numéros, e-mails, noms, mots-clés ; **en cas de doute → local**), politique de priorité du routeur.

**Hors MVP (ne pas implémenter) :** adaptateur réel du mot d'éveil (le port `WakeWordPort` est déclaré pour que son ajout futur soit une simple extension), Whisper, Piper, fog, authentification des utilisateurs.

### 3.4 Application
- **Cas d'usage (ports primaires)** : `AskQuestion`, `ExecuteCommand`, `ClassifyImage`, `RunBenchmark`, `SyncMeasurements`.
- **`SyncMeasurements` (patron Outbox)** : lit un lot de `OutboxPort`, l'envoie par `RemoteMeasurementStorePort`, marque les lignes envoyées **uniquement après confirmation du serveur**, sinon programme une nouvelle tentative (backoff exponentiel avec jitter : 30 s, doublé à chaque échec, plafond 1 h ; échec définitif après 10 tentatives). Les deux adaptateurs ne se connaissent pas : seul le cas d'usage les relie.
- **Routeur = chaîne de responsabilité**, dans cet ordre exact :
  1. **Confidentialité** : donnée sensible ou doute → local (s'applique **toujours**, même en mode test) ;
  2. **Mode** : mode test → la requête du jeu de test part en local **et** dans le cloud ;
  3. **Disponibilité** : pas de réseau ou disjoncteur ouvert → local ;
  4. **État thermique** : téléphone chaud et réseau disponible → cloud ;
  5. **Complexité** : question longue ou complexe → cloud ;
  6. **Défaut** : local.

  Chaque décision est enregistrée avec la règle qui l'a prise. Les seuils viennent de `ConfigPort`.
- **Stratégies** de routage interchangeables : normal / test (patron Stratégie).
- **Pipeline vocal** : appui → transcription → classification d'intention → **commande** (exécution directe, sans LLM) **ou question** (routeur → LLM en streaming → découpage en phrases → synthèse vocale phrase par phrase).

### 3.5 Racine de composition et décorateurs
- `app` est le **seul** endroit qui connaît toutes les implémentations.
- Chaque adaptateur secondaire est enveloppé, dans cet ordre : `Metered` (chronomètre + état thermique → `MetricsPort`) → `Cached` (réponses stables seulement) → `CircuitBreaker` (cloud uniquement) → `Fallback` (cloud → local).
- **Le chronomètre n'entoure que l'inférence**, jamais l'I/O de stockage ni l'UI.
- Profil matériel au démarrage : RAM libre → choix du modèle ; nombre de threads lu dans la configuration.
- **Préchargement** du modèle LLM en arrière-plan dès le démarrage (le chargement à froid coûte ≈ 15 s), avec un état « modèle en chargement » visible dans l'UI.

### 3.6 Exécution et concurrence
1. **Aucun calcul lourd ni appel FFI sur le main isolate.**
2. **Un seul modèle lourd à la fois** (file FIFO) : pas de LLM et de vision en parallèle sur les 8 cœurs A53.
3. L'**annulation** se propage jusqu'au moteur (`fllamaCancelInference`).
4. Les tokens remontent par `Stream`. L'UI ne reconstruit que la bulle concernée.
5. SQLite en **WAL**, un seul écrivain. Le worker WorkManager (autre isolate) ouvre la base en WAL.
6. **Synchronisation** déclenchée par WorkManager avec contraintes **Wi-Fi + appareil au repos**, et **suspendue pendant toute série de mesures** (reprise à la fin). L'envoi n'est jamais dans le chronomètre.

### 3.7 Principes appliqués
- **SOLID** : une responsabilité par classe ; ajout de moteur = nouvel adaptateur sans modifier le cœur ; adaptateurs d'un même port substituables sans `if` ; ports fins ; inversion des dépendances.
- **Principes de composants** : REP, CCP, CRP, ADP, SDP, SAP. Le domaine est le package le plus stable et le plus abstrait.
- **Injection par constructeur** dans le domaine et l'application. Pas de localisateur de services.

---

## 4. Design system

- Respecter **à la lettre** les livrables de design : `tokens.json`, `ThemeExtension EaTokens`, composants `Ea*`, maquettes, décisions de design.
- **Aucune valeur codée en dur** dans les widgets : tout passe par un token.
- Interdits : `BackdropFilter`, ombres larges, dégradés animés, `InkSparkle` (utiliser `InkRipple`), `google_fonts`.
- **Sphère (`EaVoiceOrb`)** : sprite PNG animé en rotation, échelle et opacité, ≤ 64 points ; 60 i/s au repos, **≤ 30 i/s pendant la génération**, **statique en mode test** et si « réduire les animations » est activé.
- Navigation : **2 onglets, Assistant et Vision**, plus une feuille Réglages.
- Textes de l'interface **en français**, via les fichiers de localisation (ARB). Code et identifiants en anglais.

---

## 5. Backlog (Product Owner)

Format des critères : **Étant donné / Quand / Alors**. Chaque histoire est testée par au moins un test automatisé.

### Assistant vocal
- **US-A1 — Poser une question à voix.** Quand j'appuie, parle et relâche, la transcription s'affiche en direct, puis la réponse arrive **en streaming** et est **lue à voix haute phrase par phrase**, avec un badge de provenance et le temps avant le 1er mot.
- **US-A2 — Exécuter une commande.** « Ouvre WhatsApp », « mets une alarme à 7 h », « ouvre le Wi-Fi » : la commande est exécutée **sans appeler le LLM**, en **moins de 200 ms après la transcription** (hors temps de l'appli cible). Commande non reconnue → message clair. Seules les commandes de la liste blanche sont exécutables.
- **US-A3 — Confidentialité.** Une question contenant une donnée personnelle (numéro, e-mail, nom) **ne quitte jamais le téléphone**, et une mention « Gardé en local » s'affiche. Vérifié par un test qui compte les octets envoyés : **zéro**.
- **US-A4 — Hors ligne.** En mode avion, l'assistant répond en local ; le cloud apparaît comme indisponible, sans message d'erreur alarmant.
- **US-A5 — « Pourquoi local ? ».** Depuis une réponse, une feuille du bas affiche la trace du routeur (règle décisive) et les mesures complètes.
- **US-A6 — Annuler.** Pendant une réponse, « Annuler » arrête la génération et la voix en moins de 500 ms.
- **US-A7 — Mode test.** Un jeu de questions fixe est envoyé **en local et dans le cloud** ; la sphère est statique ; chaque résultat est enregistré. Les questions du jeu de test ne contiennent aucune donnée personnelle.

### Vision (moteur réalisé par l'utilisateur, intégration par les agents)
- **US-V1 — Classifier une photo.** Je prends une photo : le libellé et le score s'affichent avec la provenance et la latence. En local, l'inférence prend moins de 200 ms sur le Tecno (à vérifier par la QA).
- **US-V2 — Vision hors ligne.** En mode avion, la classification fonctionne en local.

### Transverses
- **US-T1 — Mesures.** Chaque inférence enregistre : identifiant (UUIDv7), cas d'usage, provenance, modèle, quantification, threads, temps avant le 1er token, temps total, tokens générés, t/s, temps serveur (cloud), réseau, état thermique, règle de routage, identifiant de série. Export CSV disponible en secours.
- **US-T3 — Synchronisation hors ligne d'abord.** Hors ligne, les mesures s'accumulent dans l'outbox. Dès que le Wi-Fi revient (et hors série de mesures), elles partent par lots vers Supabase. Un lot rejoué ne crée **aucun doublon** (upsert sur l'UUIDv7). Une ligne n'est supprimée de l'outbox qu'après confirmation du serveur. Le réglage affiche le nombre de mesures en attente et le dernier envoi réussi. Test : coupure réseau en plein envoi → reprise sans perte ni doublon.
- **US-T4 — Back-office Streamlit.** Pages : latence (p50/p95, local contre cloud, temps avant le 1er mot), précision, disponibilité (taux de réponses et de replis), octets envoyés hors du téléphone, courbe latence selon la longueur de réponse. Lecture seule ; n'affiche que les séries au statut « terminée » ; données rafraîchies toutes les 30 s ; tri par date de mesure (contenue dans l'UUIDv7), jamais par date d'arrivée. Déployable sur Streamlit Community Cloud avec les secrets hors du code.
- **US-T2 — Démarrage.** Au lancement, le profil matériel est détecté, le modèle LLM se précharge en arrière-plan, et l'UI reste utilisable pendant ce temps.

---

## 6. Incréments (dans cet ordre)

| # | Incrément | Contenu | Porte de sortie |
|---|---|---|---|
| **I0** | Socle | Monorepo et pub workspace, 7 packages, lints `very_good_analysis`, script de CI (analyse, tests, contrôle des dépendances), squelette `app` | La CI passe ; le domaine ne compile pas s'il importe Flutter ; aucun cycle détecté |
| **I1** | Cœur | Entités, ports et faux adaptateurs, `PrivacyPolicy`, routeur, 4 cas d'usage | Tests unitaires de chaque règle du routeur et de chaque cas d'usage ; couverture domaine + application ≥ 90 % |
| **I2** | UI sur faux adaptateurs | `EaTokens`, composants `Ea*`, écrans Assistant, « Pourquoi local ? », Vision, Réglages | Tests de widgets et tests *golden* des composants ; toutes les maquettes reproduites |
| **I3** | Moteurs locaux | llama.cpp (préchargement, streaming, annulation, sans réflexion), Vosk, TTS, Intents. Pour la vision : contrat, faux et **suite de tests de contrat de `VisionPort` livrée à l'utilisateur** | Tests de contrat verts sur les vrais adaptateurs ; tests d'intégration sur le Tecno ; US-A1, A2, A3, A4, A6 validées. US-V1 et V2 validées quand l'utilisateur branche son adaptateur et que la suite de contrat passe |
| **I4** | Mesures et synchronisation | drift (cache, mesures, outbox), décorateur `Metered`, mode test, `SyncMeasurements` + WorkManager, schéma Supabase (`measurements` : `id uuid` clé primaire, `payload jsonb`, `received_at timestamptz default now()` ; `benchmark_runs` avec statut), politiques RLS (l'appli peut seulement insérer ; Streamlit lit avec une clé de service hors du code), back-office Streamlit | US-T1, T3, T4 et A7 validées ; le chronomètre n'inclut ni SQLite ni l'envoi (vérifié par test) ; test d'idempotence : le même lot envoyé deux fois = une seule ligne |
| **I5** | Cloud | Edge Function proxy (clé serveur, limite de requêtes, temps serveur), adaptateur LLM cloud, disjoncteur, repli (la vision cloud est réalisée par l'utilisateur) | US-A5 validée ; aucune clé du fournisseur cloud dans l'APK ; test de coupure réseau en pleine requête → repli local sans blocage |
| **I6** | Durcissement | Scénarios de bout en bout, budgets de performance, accessibilité, essai à blanc du protocole de mesure | Porte finale (section 7) verte |

---

## 7. Stratégie de test et portes de qualité

### 7.1 Pyramide de tests
1. **Unitaires** (`test`, `mocktail`) : domaine et application, en Dart pur, rapides.
2. **Tests de contrat** : **une même suite par port**, exécutée contre le faux adaptateur **et** contre chaque vrai adaptateur. Elle garantit la substitution de Liskov.
3. **Widgets et golden** (`flutter_test`) : chaque composant `Ea*` dans tous ses états, thème sombre.
4. **Intégration sur appareil** (`integration_test`) : moteurs réels sur le Tecno.
5. **Bout en bout** (`patrol`) : permissions Android, parcours US-A1 à A7 et V1–V2. La voix est injectée par un faux `SpeechToTextPort` dans une configuration de test dédiée.
6. **Performance** (QA, sur le Tecno, en `--profile`) : t/s, temps avant le 1er mot, pic de RAM, images perdues pendant la génération.

### 7.2 Porte de qualité de chaque incrément (Definition of Done)
- [ ] `dart analyze` et `flutter analyze` : zéro erreur, zéro avertissement.
- [ ] Tous les tests verts ; couverture domaine + application ≥ 90 %, adaptateurs ≥ 70 %.
- [ ] Contrôle des dépendances : aucun cycle (`lakos`), le domaine sans Flutter, aucun adaptateur → adaptateur.
- [ ] Aucune valeur de design codée en dur ; aucun secret dans le code ; aucun fichier de modèle dans le dépôt.
- [ ] Critères d'acceptation des histoires de l'incrément validés par le Product Owner.
- [ ] ADR à jour pour toute décision nouvelle.
- [ ] Rapport QA pour les incréments I3 à I6 : mesures sur le Tecno.

### 7.3 Budgets de performance (vérifiés par la QA sur le Tecno)
| Mesure | Budget |
|---|---|
| Génération LLM locale à chaud | ≥ 5 t/s (référence llama-bench, ±15 %) |
| Commande, de la fin de transcription à l'Intent | < 200 ms |
| Vision locale | < 200 ms |
| Annulation | < 500 ms |
| UI pendant la génération | pas de gel > 100 ms ; sphère ≤ 30 i/s |
| Mémoire de l'appli | < 3 Go en pic |

---

## 8. Interdits

- Toute fonctionnalité hors des deux cas d'usage.
- Appeler un moteur, `fllama_cpp` ou `drift` depuis `ui` ou `application`.
- Riverpod ou Flutter dans `domain` ou `application`.
- Un adaptateur qui importe un autre adaptateur.
- Activer le mode réflexion du LLM.
- Coder en dur le nombre de threads ou les seuils du routeur.
- Envoyer au cloud une requête signalée par `PrivacyPolicy`, quel que soit le mode.
- Embarquer une clé du fournisseur cloud ou la clé de service Supabase dans l'appli. L'appli ne contient que l'URL Supabase et la clé `anon` (via `--dart-define-from-file`, fichier ignoré par Git).
- Écrire dans Supabase depuis Streamlit (lecture seule) ; modifier une mesure côté serveur. Un seul écrivain par donnée : le téléphone pour les mesures.
- `BackdropFilter`, `google_fonts`, animations lourdes.

---

## 9. Format de compte rendu (chaque agent, à chaque tâche)

1. **Fait** : fichiers et packages touchés.
2. **Tests** : ajoutés, résultat, couverture.
3. **Écarts** : par rapport au contrat ou aux règles, avec justification. Tout écart non approuvé par l'Architecte est un échec.
4. **Risques et questions ouvertes.**

L'orchestrateur ne lance l'incrément suivant qu'après la porte de qualité verte et la validation explicite de l'utilisateur.
