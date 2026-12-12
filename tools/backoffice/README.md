# Back-office Streamlit (Edge Assistant)

Le back-office Streamlit (lecture seule sur Supabase) sera implémenté lors de
l'incrément **I4** (US-T4).

## Configuration locale des secrets

1. Copier `.streamlit/secrets.example.toml` vers `.streamlit/secrets.toml`
   (ce fichier est ignoré par Git).
2. Renseigner `url` et `service_role_key` pour l'accès en lecture seule.
3. En production (Streamlit Community Cloud), renseigner ces valeurs dans
   **Settings -> Secrets** et ne jamais committer de secrets dans le dépôt.
