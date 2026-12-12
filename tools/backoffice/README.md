# Back-office Streamlit (Edge Assistant — US-T4)

Application Python Streamlit **strictement en lecture seule** connectée à Supabase (`completed_measurements_v` et `benchmark_runs` au statut `completed`), triée chronologiquement par l'horodatage encodé dans l'UUIDv7 (jamais `received_at`) et rafraîchie toutes les 30 secondes.

## Pages analytiques (US-T4)

1. **Latence** : p50 / p95, Local vs Cloud vs Fallback, temps avant le 1er mot (`firstTokenMs`), décomposition serveur/réseau.
2. **Précision** : complétude des réponses, tokens moyens et score annoté éventuel par modèle et quantification.
3. **Disponibilité** : taux de réponses, taux de replis (`fallback`), répartition par règle de routage et couple réseau/thermique.
4. **Confidentialité & octets** : vérification de l'invariant `0 o` envoyé hors du téléphone en local et sous règle `privacy`.
5. **Latence vs longueur** : évolution de `totalMs` selon `generatedTokens`.

## Installation locale (environnement virtuel ignoré par Git)

```powershell
python -m venv tools/backoffice/.venv
tools/backoffice/.venv/Scripts/pip.exe install -r tools/backoffice/requirements.txt
tools/backoffice/.venv/Scripts/pytest.exe tools/backoffice/tests/test_backoffice.py -v
```

## Configuration des secrets (lecture seule)

1. Copier `.streamlit/secrets.example.toml` vers `.streamlit/secrets.toml` (ignoré par Git).
2. Renseigner `url` et `service_role_key` (ne jamais l'embarquer dans l'app mobile ni la committer).
3. Lancer en local :

```powershell
tools/backoffice/.venv/Scripts/streamlit.exe run tools/backoffice/app.py
```

## Déploiement Streamlit Community Cloud

- Dépôt : ce monorepo, **Main file path** = `tools/backoffice/app.py`.
- Renseigner `[supabase]` (`url`, `service_role_key`) dans **Settings -> Secrets** avec le contenu du modèle `.streamlit/secrets.example.toml`.
