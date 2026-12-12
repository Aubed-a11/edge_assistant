Edge Assistant est un assistant IA qui tourne sur le téléphone, avec le cloud en renfort, et un outil qui mesure chaque requête en local et dans le cloud. Ce système décrit une application Android (Flutter, Material 3), en thème sombre uniquement, sur un cadre de 360 × 806 dp (Tecno Spark 10). 1 px dans ce système = 1 dp dans l'app.

Trois règles priment sur toutes les autres :

1. **Le texte se pose toujours sur une surface unie** (`bg-base`, `surface-glass`, `surface-raised`). Jamais directement sur un halo.
2. **Aucun effet calculé à chaque image.** Pas de `BackdropFilter`, pas de flou, pas de dégradé animé, pas d'ombre large. Le modèle de langage occupe 6 des 8 cœurs pendant qu'il répond ; chaque effet coûteux ralentit la réponse et fausse les mesures.
3. **La couleur ne porte jamais seule un sens.** Provenance, statut, thermique, réseau et mode ont toujours une icône et un mot.

## Couches de tokens

- **Primitifs** (`neutral-*`, `violet-*`, `cyan-*`, `teal-*`, `amber-*`, `coral-*`, `green-*`, `white-a*`, `black-a*`) : la palette brute. Aucun écran ni composant ne les emploie.
- **Sémantiques** (`bg-*`, `surface-*`, `text-*`, `stroke-*`, `brand*`, `provenance-*`, `privacy-*`, `thermal-*`, `network-*`, `mode-*`, statuts, `halo-*`) : le sens. Les écrans emploient ceux-là.
- **Composants** (`pill-*`, `glass-card-*`, `icon-tile-*`, `nav-*`, `orb-*`) : n'aliasent que des sémantiques, jamais un primitif.

Chaque token porte sa couche au début de sa note d'usage. Le fichier W3C `project/handoff/tokens.json` garde ces trois couches en groupes `primitive`, `semantic`, `component` (chemins à points : `provenance.local`, `thermal.warm`…). Les noms CSS remplacent les points par des tirets.

## Couleur

**Fond et surfaces**
- Pose chaque écran sur `bg-base` (quasi noir).
- Pose le contenu dans une carte en verre : fond `surface-glass` (85 % d'opacité, uni) + liseré `stroke-hairline` de 1 dp. C'est l'unique façon de faire du « verre ».
- Feuilles du bas, menus, barre de navigation : `surface-raised` (opaque).
- Champs et pistes de graphique : `surface-sunken`. État pressé : `surface-pressed`.

**Texte**
- `text-primary` pour les titres et les réponses ; `text-secondary` pour le texte atténué ; `text-tertiary` pour l'heure, les unités et les métadonnées, jamais pour une consigne.
- `brand-text` pour les liens.

**Actions**
- Action principale : bouton pilule `pill-primary-bg` (blanc) + `pill-primary-fg`. Une seule par écran.
- Action secondaire : pilule transparente, contour `pill-secondary-border` 1 dp (3,75:1).
- `brand` (violet) colore l'état actif : onglet, interrupteur, curseur. Jamais un fond de bouton.

**Halos**
- `halo-violet`, `halo-magenta`, `halo-blue` n'existent que dans des **images de fond pré-rendues** (PNG/WebP 360 × 806) ou un `RadialGradient` statique.
- Place les halos en haut de l'écran et derrière la sphère. Une zone de halo ne reçoit que des cartes en verre.

**Sens métier**

| Sens | Token | Icône obligatoire | Mot |
|---|---|---|---|
| Réponse locale | `provenance-local` (violet), reflet `provenance-local-accent` (magenta) | puce | Local |
| Réponse cloud | `provenance-cloud` (cyan), reflet `provenance-cloud-accent` (bleu) | nuage | Cloud |
| Gardé en local (confidentialité) | `privacy-protected` (violet) | cadenas | Gardé en local |
| Thermique | `thermal-normal` (neutre), `thermal-warm` (ambre), `thermal-hot` (corail) + leurs `*-container` | thermomètre | Normal / Tiède / Chaud |
| Réseau | `network-wifi`, `network-cellular`, `network-offline` (tous neutres) | Wi-Fi / antenne / Wi-Fi barré | Wi-Fi / 4G / Hors ligne |
| Mode | `mode-normal` (neutre), `mode-test` (vert labo) | fiole | Test |
| Statuts | `success` (vert bleuté), `warning` (neutre clair), `error` (corail), `info` (neutre) | coche / triangle / croix / i | — |

- Local = violet/magenta, cloud = cyan/bleu : deux familles qui diffèrent par la teinte **et** la clarté.
- Le bleu est réservé au cloud. `info` reste donc neutre.
- `success` penche vers le bleu-vert pour ne pas former une paire rouge-vert avec `error`.
- **Le jaune (ambre) est réservé au thermique** : `thermal-warm` est son seul usage. Aucun autre état, avertissement ou réseau n'est jaune.
- `mode-test` est vert (≈ 118°), loin de l'ambre (≈ 40°) et du corail (≈ 6°) thermiques.
- Les états « normaux » (Wi-Fi, 4G, thermique normal, mode normal) sont neutres : le bandeau ne colore que ce qui change.
- Hors ligne n'est pas une erreur : texte clair + Wi-Fi barré, aucune couleur d'alarme.
- `warning` (avertissement non thermique : synchro en attente, empreinte à vérifier) se distingue par le triangle et le texte clair sur `warning-container`, pas par une couleur.
- Chaque couleur de statut a son conteneur (`*-container`) pour un fond de badge ou de message.

## Typographie

- **Outfit** (géométrique, OFL) pour toute l'interface : 300 pour les grands titres légers, 400 pour le texte, 500 pour les titres de carte et les libellés.
- **JetBrains Mono** (OFL) pour **tous** les chiffres de mesure : latence, 1er mot, t/s, pourcentages, tailles de modèle. Chiffres tabulaires obligatoires, pour que les colonnes ne bougent pas pendant le streaming.
- Un seul `display-l` par écran. La réponse de l'assistant est en `body-l`. Les raisons du routeur sont en `body-s`.
- Rien sous 12 dp pour du texte courant. `label-s` (11 dp) est réservé au bandeau d'état, toujours avec une icône.
- Grands titres : interlettrage −0,02 em, comme la référence. Libellés : +0,01 à +0,03 em.

## Espacement, rayons, tailles

- Grille de 4 dp : `space-1` (4) à `space-16` (64).
- Marge d'écran et marge intérieure des cartes : `space-4` (16). Feuilles du bas : `space-5` (20). Entre cartes : `space-2` à `space-3` ; entre sections : `space-6`.
- Rayons : `radius-s` 12 (tuiles d'icône, champs, barres), `radius-m` 20 (cartes), `radius-l` 28 (feuilles du bas, grandes cartes), `radius-pill` (boutons, étiquettes, badges).
- Cible tactile minimale : `size-touch` (48). Une pilule plus basse garde une zone de toucher de 48.
- Icônes : `size-icon-s` 16 dans une pilule, `size-icon-m` 20 dans une tuile `size-icon-tile` (40, `radius-s`, fond `icon-tile-bg` + liseré).

## Élévation

- Par défaut `elevation-0` : le liseré sépare, pas l'ombre.
- `elevation-1` seulement pour la feuille du bas et la barre du bas.

## Mouvement et budget d'animation

- Trois durées : `duration-fast` (100 ms, retour au toucher), `duration-base` (150 ms, changement d'état), `duration-slow` (200 ms, feuille, onglet). Aucune transition plus longue.
- Deux courbes : `easing-standard` pour les changements d'état, `easing-decelerate` pour les entrées.
- Chaque toucher répond visuellement en moins de 100 ms, même si le modèle met plusieurs secondes.

| Phase | Sphère | Budget |
|---|---|---|
| Repos, écoute | animée | `fps-idle` : 60 images/s |
| Le modèle génère | animation simplifiée (pas de calcul par point) | `fps-generating` : 30 images/s max |
| Mode test (mesures) | statique | `fps-test` : 0 |
| « Réduire les animations » activé dans Android | statique, transitions instantanées | 0 |

- La lueur de la sphère est un **sprite PNG pré-rendu**, animé seulement en rotation, échelle et opacité, isolé dans un `RepaintBoundary`.
- Les points réactifs au son : 64 au plus, dessinés comme de simples cercles, pilotés par l'amplitude audio.

## Accessibilité

- Tous les couples texte/fond tiennent au moins 4,5:1, vérifiés sur le pire cas (verre posé sur le pic d'un halo). Tableau dans la section Contrastes ; démonstration vivante dans la carte « Contrastes » (ratios recalculés depuis les couleurs peintes).
- Contours de contrôle, anneau de focus et icônes porteuses de sens : 3:1 minimum.
- Anneau de focus : `focus-ring`, plein, 2 dp (`size-focus`), sur toutes les surfaces.
- États Material : couche `opacity-hover` (8 %), `opacity-pressed` (12 %), contenu désactivé `opacity-disabled` (38 %).

## Iconographie

- **Material Symbols Rounded**, graisse 300, grade −25, remplissage 0 : le trait fin de la référence. En Flutter : paquet `material_symbols_icons` (icônes embarquées, pas de réseau).
- Couleur par défaut `text-primary` ; `text-secondary` pour une icône d'appoint.
- Icônes fixes : puce (local), nuage (cloud), cadenas (confidentialité), thermomètre, Wi-Fi, antenne, Wi-Fi barré (hors ligne), fiole (mode test), synchronisation.
- Pas d'émoji.

**Illustrations 3D** (groupe d'assets « Illustrations ») : 11 images WebP 192 px, à afficher à 64 ou 96 dp.
- Emplacements : accueil et permissions (`profil-materiel`, `confidentialite`), états vides et erreurs (`erreur`, `cloud`, `thermique-chaud`), Modèles (`modele-ia`, `telechargement`), Mesures (`mesures`, `latence`, `banc-de-mesure`), Vision (`vision`).
- Jamais dans un badge, le bandeau, la barre du bas ou un bouton : à 16–24 dp, l'icône fine reste la règle.
- Une illustration ne porte jamais seule un sens : un titre l'accompagne toujours.
- `thermique-chaud` (soleil orange) n'apparaît que pour l'état thermique chaud : c'est le seul jaune-orangé illustré.
- Flutter : `Image.asset(..., cacheWidth: 192)` pour décoder à la taille utile, jamais le PNG source.

## Contenu

- Français, phrases courtes à la voix active.
- Les états parlent de ce qui se passe : « J'écoute », « Je réfléchis… », « Gardé en local : données personnelles détectées ».
- Une seule unité de débit : **t/s** (tokens par seconde). Jamais « mots/s ».
- Le temps avant le premier mot s'écrit **« 1er mot »**. Jamais « TTFT ».
- Les chiffres gardent leur unité en mono, espace fine insécable avant : `2,4 s`, `5,3 t/s`, `92 %`.
- Aucune promesse marketing.
