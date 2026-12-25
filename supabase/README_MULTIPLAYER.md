# MAWA RIVALS — Configuration du Multijoueur En Ligne (Supabase)

MAWA RIVALS fonctionne avec **Supabase Auth (Anonymous Sign-Ins) + Postgres (RLS) + Realtime WebSockets (Broadcast & Presence)** — 100 % natif dans Godot 4.5.2, sans serveur dédié à maintenir et sans ouverture de ports.

## Mise en place en 3 étapes (2 minutes)

1. **Crée un projet gratuit** sur [supabase.com](https://supabase.com).
2. **Active la connexion anonyme** :
   - Va dans **Authentication → Providers → Anonymous Sign-Ins** et active **Enable Anonymous Sign-Ins**.
   - *(Chaque joueur reçoit automatiquement un identifiant cryptographique `auth.uid()` sécurisé par RLS, sans compte obligatoire !)*
3. **Exécute la migration SQL** :
   - Ouvre **SQL Editor** dans Supabase, colle le contenu de `supabase/migrations/20261225000000_mawa_rivals_multiplayer.sql` et clique sur **Run**.
   - *(Tu peux aussi copier ce SQL en 1 clic depuis la fenêtre **⚙ Serveur Cloud (Supabase)** dans le jeu !)*
4. **Connecte le jeu** :
   - Dans **Project Settings → API Keys**, copie :
     - **Project URL** (`https://<ton-projet>.supabase.co`)
     - **Publishable key** (`sb_publishable_...`) — **JAMAIS** la clé `service_role` / `sb_secret_...` !
   - Dans MAWA RIVALS, ouvre **Créer un salon** ou **Paramètres → ⚙ Serveur Cloud (Supabase)**, colle les deux valeurs et clique sur **Tester & Connecter**.

> **Astuce développeur :** Tu peux aussi placer ces deux valeurs dans `config/supabase_config.json` (ignoré par Git) :
> ```json
> {
>   "url": "https://<ref>.supabase.co",
>   "publishable_key": "sb_publishable_..."
> }
> ```
> Ou dans les variables d'environnement `MAWA_SUPABASE_URL` et `MAWA_SUPABASE_PUBLISHABLE_KEY`.

## Mode Réseau Local (Wi-Fi / LAN / Multi-fenêtre PC)

Sans même configurer Supabase, tu peux choisir **📡 Wi-Fi / LAN** dans **Créer un salon** pour héberger une vraie partie multijoueur WebSocket en réseau local (ou entre 2 fenêtres MAWA RIVALS sur le même PC), avec un vrai QR Code scannable (`mawarivals://join?code=XXXX&lan=IP:PORT`) !
