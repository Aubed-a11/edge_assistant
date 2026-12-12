# Contrastes WCAG 2.1 AA

Fond de calcul du verre : `surface-glass` posé sur le pic le plus clair d'un halo (`halo-violet` à 45 % sur `bg-base` = `#3c2a73`), soit `#1b162b`. Sur le fond nu, le verre vaut `#13101b`. Chaque texte est vérifié sur le pire cas.

## Texte (seuil 4,5:1)

| Texte | Fond | Ratio | |
|---|---|---|---|
| `text-primary` | `bg-base` | 18.20:1 | ✓ |
| `text-primary` | `surface-glass (sur halo, pire cas)` | 15.82:1 | ✓ |
| `text-primary` | `surface-raised` | 15.53:1 | ✓ |
| `text-secondary` | `bg-base` | 10.42:1 | ✓ |
| `text-secondary` | `surface-glass (sur halo, pire cas)` | 9.06:1 | ✓ |
| `text-secondary` | `surface-raised` | 8.89:1 | ✓ |
| `text-tertiary` | `bg-base` | 6.96:1 | ✓ |
| `text-tertiary` | `surface-glass (sur halo, pire cas)` | 6.05:1 | ✓ |
| `text-tertiary` | `surface-raised` | 5.94:1 | ✓ |
| `brand-text` | `bg-base` | 9.89:1 | ✓ |
| `brand-text` | `surface-glass (sur halo, pire cas)` | 8.60:1 | ✓ |
| `brand-text` | `surface-raised` | 8.44:1 | ✓ |
| `provenance-local` | `bg-base` | 9.89:1 | ✓ |
| `provenance-local` | `surface-glass (sur halo, pire cas)` | 8.60:1 | ✓ |
| `provenance-local` | `surface-raised` | 8.44:1 | ✓ |
| `provenance-cloud` | `bg-base` | 13.32:1 | ✓ |
| `provenance-cloud` | `surface-glass (sur halo, pire cas)` | 11.58:1 | ✓ |
| `provenance-cloud` | `surface-raised` | 11.36:1 | ✓ |
| `success` | `bg-base` | 12.90:1 | ✓ |
| `success` | `surface-glass (sur halo, pire cas)` | 11.21:1 | ✓ |
| `success` | `surface-raised` | 11.01:1 | ✓ |
| `warning` | `bg-base` | 18.20:1 | ✓ |
| `warning` | `surface-glass (sur halo, pire cas)` | 15.82:1 | ✓ |
| `warning` | `surface-raised` | 15.53:1 | ✓ |
| `error` | `bg-base` | 9.94:1 | ✓ |
| `error` | `surface-glass (sur halo, pire cas)` | 8.64:1 | ✓ |
| `error` | `surface-raised` | 8.48:1 | ✓ |
| `mode-test` | `bg-base` | 13.00:1 | ✓ |
| `mode-test` | `surface-glass (sur halo, pire cas)` | 11.30:1 | ✓ |
| `mode-test` | `surface-raised` | 11.09:1 | ✓ |
| `thermal-normal` | `bg-base` | 10.42:1 | ✓ |
| `thermal-normal` | `surface-glass (sur halo, pire cas)` | 9.06:1 | ✓ |
| `thermal-normal` | `surface-raised` | 8.89:1 | ✓ |
| `thermal-warm` | `bg-base` | 12.95:1 | ✓ |
| `thermal-warm` | `surface-glass (sur halo, pire cas)` | 11.26:1 | ✓ |
| `thermal-warm` | `surface-raised` | 11.04:1 | ✓ |
| `thermal-hot` | `bg-base` | 9.94:1 | ✓ |
| `thermal-hot` | `surface-glass (sur halo, pire cas)` | 8.64:1 | ✓ |
| `thermal-hot` | `surface-raised` | 8.48:1 | ✓ |
| `network-offline` | `bg-base` | 18.20:1 | ✓ |
| `network-offline` | `surface-glass (sur halo, pire cas)` | 15.82:1 | ✓ |
| `network-offline` | `surface-raised` | 15.53:1 | ✓ |
| `on-inverse` | `surface-inverse (bouton principal)` | 18.20:1 | ✓ |
| `on-brand-container` | `brand-container (étiquette de marque)` | 11.92:1 | ✓ |
| `provenance-local` | `provenance-local-container (badge Local)` | 8.44:1 | ✓ |
| `provenance-cloud` | `provenance-cloud-container (badge Cloud)` | 9.85:1 | ✓ |
| `success` | `success-container (message succès)` | 9.35:1 | ✓ |
| `warning` | `warning-container (avertissement)` | 14.06:1 | ✓ |
| `error` | `error-container (erreur)` | 8.02:1 | ✓ |
| `mode-test` | `mode-test-container (étiquette mode test)` | 9.47:1 | ✓ |
| `thermal-warm` | `thermal-warm-container (étiquette Tiède)` | 9.63:1 | ✓ |
| `thermal-hot` | `thermal-hot-container (étiquette Chaud)` | 8.02:1 | ✓ |
| `text-secondary` | `surface-pressed (puce sur fond pressé)` | 8.05:1 | ✓ |

## Marques non textuelles (seuil 3:1 : contours de contrôle, focus, icônes porteuses de sens)

| Marque | Fond | Ratio | |
|---|---|---|---|
| `brand` | `bg-base` | 6.54:1 | ✓ |
| `brand` | `surface-raised` | 5.58:1 | ✓ |
| `focus-ring` | `surface-glass (sur halo, pire cas)` | 8.60:1 | ✓ |
| `stroke-strong` | `bg-base` | 3.75:1 | ✓ |
| `stroke-strong` | `surface-glass (sur halo, pire cas)` | 3.79:1 | ✓ |
| `provenance-cloud-accent` | `bg-base` | 4.60:1 | ✓ |
| `provenance-local-accent` | `bg-base` | 7.22:1 | ✓ |

`stroke-hairline` (liseré des cartes, environ 1,4:1) est décoratif : la carte se distingue par son fond et son contenu, pas par son bord. Il ne délimite jamais un contrôle seul ; un contrôle a `stroke-strong`.

`text-disabled` est exempté (WCAG 1.4.3) et toujours accompagné d'un état explicite.
