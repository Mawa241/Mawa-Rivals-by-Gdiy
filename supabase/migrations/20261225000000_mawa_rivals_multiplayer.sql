-- =============================================================================
-- MAWA RIVALS — SUPABASE ONLINE MULTIPLAYER SCHEMA & STRICT RLS
-- Migration: 20261225000000_mawa_rivals_multiplayer.sql
--
-- Prerequisites in Supabase Dashboard:
--   1. Enable "Anonymous Sign-Ins" under Authentication -> Providers -> Anonymous Sign-Ins
--   2. Run this SQL in SQL Editor (or via `supabase db push`)
--   3. Configure Project URL + Publishable Key (`sb_publishable_...`) inside MAWA RIVALS
--      (NEVER expose `service_role` or `sb_secret_...` in the game client!)
-- =============================================================================

begin;

-- -----------------------------------------------------------------------------
-- 1. PUBLIC.MAWA_PROFILES — Cloud Player Profile, Cosmetics, Mastery & Trophies
-- -----------------------------------------------------------------------------
create table if not exists public.mawa_profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  pseudo text not null default 'Joueur' check (char_length(pseudo) between 1 and 24),
  avatar_index smallint not null default 0 check (avatar_index between 0 and 15),
  mawa_coins integer not null default 0 check (mawa_coins >= 0),
  xp integer not null default 0 check (xp >= 0),
  trophies integer not null default 120 check (trophies >= 0),
  equipped_cosmetics jsonb not null default '{}'::jsonb,
  saved_looks jsonb not null default '[]'::jsonb,
  hero_mastery jsonb not null default '{}'::jsonb,
  daily_spin_date text not null default '',
  updated_at timestamptz not null default now()
);

alter table public.mawa_profiles enable row level security;

drop policy if exists "mawa_profiles_select_authenticated" on public.mawa_profiles;
create policy "mawa_profiles_select_authenticated"
  on public.mawa_profiles
  for select
  to authenticated
  using (true);

drop policy if exists "mawa_profiles_insert_own" on public.mawa_profiles;
create policy "mawa_profiles_insert_own"
  on public.mawa_profiles
  for insert
  to authenticated
  with check ((select auth.uid()) = id);

drop policy if exists "mawa_profiles_update_own" on public.mawa_profiles;
create policy "mawa_profiles_update_own"
  on public.mawa_profiles
  for update
  to authenticated
  using ((select auth.uid()) = id)
  with check ((select auth.uid()) = id);

-- -----------------------------------------------------------------------------
-- 2. PUBLIC.ROOMS — Hosted Online Multiplayer Salons
-- -----------------------------------------------------------------------------
create table if not exists public.rooms (
  code text primary key check (code ~ '^[A-Z0-9]{4,8}$'),
  host_id uuid not null references auth.users(id) on delete cascade,
  status text not null default 'waiting' check (status in ('waiting', 'playing', 'finished')),
  player_count smallint not null default 4 check (player_count between 2 and 4),
  arena_id text not null default 'ciel_eternel',
  walls_override smallint not null default 0 check (walls_override between 0 and 10),
  turn_duration real not null default 12.0 check (turn_duration between 6.0 and 30.0),
  powers_enabled boolean not null default true,
  arena_modifiers_enabled boolean not null default true,
  team_mode text not null default 'ffa' check (team_mode in ('ffa', '2v2_cross', '2v2_camp')),
  rng_seed bigint not null default 0,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default (now() + interval '4 hours')
);

create index if not exists idx_rooms_host_id on public.rooms (host_id);
create index if not exists idx_rooms_waiting_expires on public.rooms (expires_at) where status = 'waiting';

alter table public.rooms enable row level security;

drop policy if exists "rooms_select_active" on public.rooms;
create policy "rooms_select_active"
  on public.rooms
  for select
  to authenticated
  using (expires_at > now() or (select auth.uid()) = host_id);

drop policy if exists "rooms_insert_host" on public.rooms;
create policy "rooms_insert_host"
  on public.rooms
  for insert
  to authenticated
  with check ((select auth.uid()) = host_id);

drop policy if exists "rooms_update_host" on public.rooms;
create policy "rooms_update_host"
  on public.rooms
  for update
  to authenticated
  using ((select auth.uid()) = host_id)
  with check ((select auth.uid()) = host_id);

drop policy if exists "rooms_delete_host" on public.rooms;
create policy "rooms_delete_host"
  on public.rooms
  for delete
  to authenticated
  using ((select auth.uid()) = host_id);

-- -----------------------------------------------------------------------------
-- 3. PUBLIC.ROOM_PLAYERS — Live Roster, Cosmetics & Ready State per Room Slot
-- -----------------------------------------------------------------------------
create table if not exists public.room_players (
  room_code text not null references public.rooms(code) on delete cascade,
  slot_index smallint not null check (slot_index between 0 and 3),
  user_id uuid references auth.users(id) on delete set null,
  pseudo text not null default 'Joueur' check (char_length(pseudo) between 1 and 24),
  char_index smallint not null default 0 check (char_index between 0 and 15),
  cosmetics jsonb not null default '{}'::jsonb,
  is_ready boolean not null default false,
  is_bot boolean not null default false,
  connected boolean not null default true,
  last_seen timestamptz not null default now(),
  primary key (room_code, slot_index)
);

create index if not exists idx_room_players_user_id on public.room_players (user_id);
create unique index if not exists idx_room_players_unique_member
  on public.room_players (room_code, user_id)
  where user_id is not null;

alter table public.room_players enable row level security;

drop policy if exists "room_players_select_authenticated" on public.room_players;
create policy "room_players_select_authenticated"
  on public.room_players
  for select
  to authenticated
  using (
    exists (
      select 1 from public.rooms r
      where r.code = room_players.room_code
        and (r.expires_at > now() or r.host_id = (select auth.uid()))
    )
  );

drop policy if exists "room_players_insert_self_or_host" on public.room_players;
create policy "room_players_insert_self_or_host"
  on public.room_players
  for insert
  to authenticated
  with check (
    user_id = (select auth.uid())
    or exists (
      select 1 from public.rooms r
      where r.code = room_players.room_code
        and r.host_id = (select auth.uid())
    )
  );

drop policy if exists "room_players_update_self_or_host" on public.room_players;
create policy "room_players_update_self_or_host"
  on public.room_players
  for update
  to authenticated
  using (
    user_id = (select auth.uid())
    or exists (
      select 1 from public.rooms r
      where r.code = room_players.room_code
        and r.host_id = (select auth.uid())
    )
  )
  with check (
    user_id = (select auth.uid())
    or exists (
      select 1 from public.rooms r
      where r.code = room_players.room_code
        and r.host_id = (select auth.uid())
    )
  );

drop policy if exists "room_players_delete_self_or_host" on public.room_players;
create policy "room_players_delete_self_or_host"
  on public.room_players
  for delete
  to authenticated
  using (
    user_id = (select auth.uid())
    or exists (
      select 1 from public.rooms r
      where r.code = room_players.room_code
        and r.host_id = (select auth.uid())
    )
  );

-- -----------------------------------------------------------------------------
-- 4. PUBLIC.MATCH_ACTIONS — Deterministic Turn Action Log for Reconnect Replay
-- -----------------------------------------------------------------------------
create table if not exists public.match_actions (
  id bigint generated always as identity primary key,
  room_code text not null references public.rooms(code) on delete cascade,
  seq integer not null check (seq >= 0),
  actor_slot smallint not null check (actor_slot between 0 and 3),
  actor_user_id uuid not null references auth.users(id) on delete cascade,
  action_type text not null check (
    action_type in (
      'move', 'stealth_move', 'stealth_reveal',
      'wall', 'laser_wall', 'retrieve_wall',
      'power_ninja', 'power_trap', 'power_turret',
      'power_dynamite', 'power_hammer', 'power_swap',
      'emote', 'timeout_move', 'bot_action', 'slot_takeover'
    )
  ),
  payload jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  unique (room_code, seq)
);

create index if not exists idx_match_actions_actor_user_id on public.match_actions (actor_user_id);

alter table public.match_actions enable row level security;

drop policy if exists "match_actions_select_room_member" on public.match_actions;
create policy "match_actions_select_room_member"
  on public.match_actions
  for select
  to authenticated
  using (
    exists (
      select 1 from public.room_players rp
      where rp.room_code = match_actions.room_code
        and rp.user_id = (select auth.uid())
    )
  );

drop policy if exists "match_actions_insert_room_member" on public.match_actions;
create policy "match_actions_insert_room_member"
  on public.match_actions
  for insert
  to authenticated
  with check (
    actor_user_id = (select auth.uid())
    and exists (
      select 1 from public.room_players rp
      where rp.room_code = match_actions.room_code
        and rp.user_id = (select auth.uid())
    )
  );

-- -----------------------------------------------------------------------------
-- 5. PUBLIC.MATCHMAKING_QUEUE — Global Online Ranked Matchmaking Queue
-- -----------------------------------------------------------------------------
create table if not exists public.matchmaking_queue (
  user_id uuid primary key references auth.users(id) on delete cascade,
  pseudo text not null check (char_length(pseudo) between 1 and 24),
  trophies integer not null default 120 check (trophies >= 0),
  player_count smallint not null default 4 check (player_count between 2 and 4),
  char_index smallint not null default 0 check (char_index between 0 and 15),
  cosmetics jsonb not null default '{}'::jsonb,
  assigned_room_code text references public.rooms(code) on delete set null,
  joined_at timestamptz not null default now()
);

create index if not exists idx_matchmaking_waiting
  on public.matchmaking_queue (player_count, trophies, joined_at)
  where assigned_room_code is null;

create index if not exists idx_matchmaking_assigned_room
  on public.matchmaking_queue (assigned_room_code)
  where assigned_room_code is not null;

alter table public.matchmaking_queue enable row level security;

drop policy if exists "matchmaking_select_authenticated" on public.matchmaking_queue;
create policy "matchmaking_select_authenticated"
  on public.matchmaking_queue
  for select
  to authenticated
  using (true);

drop policy if exists "matchmaking_insert_own" on public.matchmaking_queue;
create policy "matchmaking_insert_own"
  on public.matchmaking_queue
  for insert
  to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "matchmaking_update_own_or_match_host" on public.matchmaking_queue;
create policy "matchmaking_update_own_or_match_host"
  on public.matchmaking_queue
  for update
  to authenticated
  using (
    (select auth.uid()) = user_id
    or assigned_room_code is null
  )
  with check (
    (select auth.uid()) = user_id
    or (
      assigned_room_code is not null
      and exists (
        select 1 from public.rooms r
        where r.code = matchmaking_queue.assigned_room_code
          and r.host_id = (select auth.uid())
      )
    )
  );

drop policy if exists "matchmaking_delete_own" on public.matchmaking_queue;
create policy "matchmaking_delete_own"
  on public.matchmaking_queue
  for delete
  to authenticated
  using ((select auth.uid()) = user_id);

-- -----------------------------------------------------------------------------
-- 6. EXPLICIT DATA API GRANTS (Authenticated role only; never anon!)
-- -----------------------------------------------------------------------------
grant usage on schema public to authenticated;
grant select, insert, update, delete on public.mawa_profiles to authenticated;
grant select, insert, update, delete on public.rooms to authenticated;
grant select, insert, update, delete on public.room_players to authenticated;
grant select, insert on public.match_actions to authenticated;
grant select, insert, update, delete on public.matchmaking_queue to authenticated;

commit;
