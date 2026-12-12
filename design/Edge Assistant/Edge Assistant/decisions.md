# Décisions de design — étape 1

Chaque décision tient en une ligne de justification. **R** = repris des références, **P** = adapté pour la performance, **M** = propre au produit.

## Couleur

| # | Décision | Justification | |
|---|---|---|---|
| 1 | Fond `bg-base` #07060b, presque noir et légèrement violet | Ambiance de la référence ; le violet évite le noir pur, plus dur sur un écran IPS | R |
| 2 | Halos violet / magenta / bleu en images fixes ou `RadialGradient` statique | Aucun coût par image : le GPU PowerVR GE8320 est faible et le CPU sert au modèle | R · P |
| 3 | Verre = `surface-glass` uni à 85 % + liseré `stroke-hairline` 1 dp | Effet translucide sans `BackdropFilter` ; 85 % garde 6:1 et plus sur le pic d'un halo | R · P |
| 4 | Le texte se pose uniquement sur `bg-base`, `surface-glass` ou `surface-raised` | Le contraste reste vérifiable ; un halo varie trop pour garantir 4,5:1 | M |
| 5 | Tokens en trois couches, un composant n'aliase qu'un sémantique | On change une couleur de sens sans toucher aux composants | M |
| 6 | Local = violet/magenta, cloud = cyan/bleu | Deux familles qui diffèrent par la teinte et par la clarté ; reprend les trois tons de la sphère | R · M |
| 7 | Le bleu est réservé au cloud ; `info` est neutre | Un bleu « info » serait lu comme « cloud » | M |
| 8 | **Le jaune est réservé au thermique** (`thermal-warm` seul) | Correction 2 : le jaune signale la chauffe, rien d'autre | M |
| 9 | **`mode-test` en vert labo #8fe38a (≈ 118°)** | Correction 2 : loin de l'ambre (≈ 40°) et du corail (≈ 6°) thermiques ; 9,5:1 sur son conteneur | M |
| 10 | `thermal-normal`, `network-*` et `mode-normal` neutres | Le bandeau ne colore que ce qui change ; libère le vert pour le mode test | M |
| 11 | Hors ligne : texte clair + Wi-Fi barré, sans couleur | Pas une erreur : on informe sans alarmer, et le jaune reste au thermique | M |
| 12 | `warning` non thermique : texte clair + triangle sur `warning-container` | Respecte la réserve du jaune ; la forme porte l'avertissement | M |
| 13 | `success` vert bleuté, `error` corail | Pas de paire rouge-vert ; chaque statut a aussi une icône et un mot | M |
| 14 | `stroke-strong` à 40 % de blanc | Contour du bouton secondaire à 3,75:1 (seuil 3:1 des contrôles) | M |
| 15 | Bouton principal blanc en pilule, une seule action principale par écran | Langage de la référence ; le blanc sur noir désigne l'action sans ambiguïté | R |

## Typographie

| # | Décision | Justification | |
|---|---|---|---|
| 16 | Outfit (OFL), 300 pour les grands titres, −0,02 em | Géométrie légère la plus proche de la référence | R |
| 17 | Échelle resserrée (40 / 32 / 24 / 20 / 16 / 14 / 12) | Les tailles M3 « display » débordent sur 360 dp | M |
| 18 | JetBrains Mono, chiffres tabulaires, pour toutes les mesures | Les colonnes ne bougent pas pendant le streaming | M |
| 19 | **Une seule unité de débit : t/s ; « 1er mot » au lieu de TTFT** | Correction 3 : un seul vocabulaire, compréhensible sans jargon | M |
| 20 | 12 dp minimum pour le texte courant ; 11 dp seulement dans le bandeau, avec icône | Lisibilité sur un écran 720 px | M |
| 21 | Polices embarquées en assets, pas `google_fonts` | `google_fonts` télécharge à l'exécution : l'app doit marcher hors ligne | P |

## Espacement, rayons, élévation

| # | Décision | Justification | |
|---|---|---|---|
| 22 | Grille 4 dp, marge d'écran 16 dp | Standard M3 ; 328 dp utiles sur 360 | M |
| 23 | Rayons 12 / 20 / 28 dp + pilule | Coins très arrondis de la référence, ramenés à la grille | R |
| 24 | Élévation 0 par défaut, 1 au maximum | Les ombres larges coûtent du remplissage GPU ; le liseré les remplace | P |
| 25 | Cible tactile 48 dp, sphère 128 dp en bas au centre | Usage à une main, zone du pouce | M |

## Mouvement

| # | Décision | Justification | |
|---|---|---|---|
| 26 | Trois durées 100 / 150 / 200 ms, deux courbes M3 | Transitions courtes : l'attente réelle est celle du modèle, pas de l'interface | M |
| 27 | Sphère : 60 i/s au repos, ≤ 30 pendant la génération, 0 en mode test | Le modèle occupe 6 cœurs sur 8 ; une animation pleine ralentit la réponse et fausse les mesures | P |
| 28 | Lueur = sprite PNG animé en rotation, échelle, opacité ; ≤ 64 points | Pas de flou ni d'ombre calculés à chaque image | P |
| 29 | `InkRipple` au lieu de `InkSparkle` | L'effet M3 par défaut est un shader, trop coûteux sur ce GPU | P |
| 30 | « Réduire les animations » = sphère statique, transitions instantanées | Respect du réglage système | M |

## Icônes et illustrations

| # | Décision | Justification | |
|---|---|---|---|
| 31 | Icônes d'interface : Material Symbols Rounded, trait 300 | Trait fin de la référence ; lisible à 16–24 dp ; embarqué | R |
| 32 | Tes illustrations 3D comme **illustrations** (accueil, états vides, modèles, mesures, vision), pas comme icônes d'état | Leurs couleurs propres (vert, rouge, jaune) contrediraient les tokens de sens et la réserve du jaune ; à 16 dp une image 3D devient illisible | M |
| 33 | 11 illustrations retenues sur 140, en WebP 192 px (≈ 100 Ko au total contre 8 Mo) | Seules celles liées à l'app ; décodage à la taille utile pour ménager la RAM | P |
| 34 | Écartées : nourriture, livraison, personnages, icônes dont le nom ne correspond pas à l'image (Flame = cuisinier, Shield = soldat), cloche et clé jaunes | Hors sujet ou contraires à la réserve du jaune | M |
| 35 | Soleil orange gardé seulement pour « Téléphone trop chaud » | Seul usage cohérent avec le jaune-orangé thermique | M |

## Accessibilité

| # | Décision | Justification | |
|---|---|---|---|
| 36 | Contraste vérifié sur le pire cas (verre sur le pic d'un halo) | Si le pire cas passe, tous les cas passent | M |
| 37 | Carte « Contrastes » qui recalcule les ratios à partir des couleurs peintes | Correction 1 : chaque texte montré sur sa vraie surface, ratio toujours à jour | M |
| 38 | Focus 2 dp plein `focus-ring`, 8,6:1 sur le verre | Visible sur toutes les surfaces | M |

