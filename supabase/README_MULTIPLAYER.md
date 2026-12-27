# MAWA RIVALS — Multijoueur Cross-Play Autoritaire (Supabase)

MAWA RIVALS s'appuie sur **Supabase Auth (Comptes & Anonymous Sign-Ins) + Postgres (RLS stricte + Verrouillage `FOR UPDATE`) + Validation Serveur Autoritaire 9×9 (Pathfinding BFS + Edge Function `submit-move`) + Realtime WebSockets (Broadcast, Presence & Resync Wi-Fi/4G)** pour le cross-play universel entre **Mobile (Android/iOS), Desktop (Windows/macOS) et Web PWA**.

## Architecture de Sécurité & Autorité Serveur

- **Zéro clé secrète côté client** : seule la clé publique `sb_publishable_...` (ou `anon`) est utilisée par le jeu. `SupabaseClient.is_key_forbidden()` bloque toute clé `sb_secret_` ou `service_role`.
- **Zéro confiance client** : les tables compétitives (`public.matches`, `public.match_players`, `public.match_moves`, et les colonnes `elo`/`wins`/`games_played` de `public.profiles`) n'acceptent **aucune écriture directe PostgREST** depuis le client.
- **Validation serveur 9×9** (`public.submit_authoritative_move` & `supabase/functions/submit-move/index.ts`) :
  - Vérifie `protocol_version = 2` à l'entrée du salon.
  - Vérifie `(select auth.uid())` et le tour actif (`current_turn`).
  - Valide la géométrie des déplacements, sauts droits/diagonaux, poses de murs (`0..7` sans croisement ni chevauchement) et exécute un **parcours BFS 9×9 complet** garantissant qu'aucun des 2 à 4 joueurs n'est enfermé.
  - Stocke les coordonnées secrètes du **Fumigène Ninja** dans le schéma privé non exposé `mawa_internal.match_stealth_positions` afin qu'aucune requête `SELECT` adverse ne puisse localiser un joueur invisible.
- **Reprise mobile instantanée (Wi-Fi ↔ 4G/5G & mise en veille)** : au retour au premier plan (`PlatformService.app_resumed`), le client reconnecte le WebSocket Phoenix et appelle `public.get_authoritative_match_resync` pour resynchroniser `board_state` et les `match_moves` manqués.

## Déploiement Supabase (SQL + Edge Function)

1. **Activer Anonymous Sign-Ins** dans **Authentication → Providers → Anonymous Sign-Ins**.
2. **Appliquer les migrations SQL dans l'ordre** via **SQL Editor** (ou `supabase db push`) :
   - `supabase/migrations/20261225000000_mawa_rivals_multiplayer.sql`
   - `supabase/migrations/20261228000000_authoritative_crossplay.sql`
3. *(Optionnel)* **Déployer l'Edge Function `submit-move`** :
   ```bash
   supabase functions deploy submit-move
   ```
4. **Provisionner la configuration publique** via `ADMIN_CONFIGURER_CLES.bat` (génère `config/supabase_config.json`, ignoré par Git) ou via les variables d'environnement `MAWA_SUPABASE_URL` et `MAWA_SUPABASE_PUBLISHABLE_KEY`.
