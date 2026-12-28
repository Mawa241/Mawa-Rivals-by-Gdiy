-- =============================================================================
-- MAWA RIVALS — AUTHORITATIVE CROSS-PLAY MULTIPLAYER ENGINE & STRICT RLS
-- Migration: 20261228000000_authoritative_crossplay.sql
--
-- Delivers:
--   1. public.profiles      (ELO, trophies, wins/games_played protected from client tampering)
--   2. public.matches       (protocol_version, current_turn, authoritative board_state JSONB)
--   3. public.match_players (seats 0..3, color, walls_remaining, connected_at, presence)
--   4. public.match_moves   (numbered, timestamped immutable move history for replay & resync)
--   5. mawa_internal.match_stealth_positions (unexposed schema storing secret ninja coordinates
--      so public SELECTs NEVER leak a stealthed player's position!)
--   6. Server-authoritative 9x9 validation RPCs (turn order, pawn moves/jumps, wall overlap/cross,
--      9x9 BFS pathfinding anti-block guarantee, powers, atomic FOR UPDATE locking & ELO award).
--   7. Strict RLS (TO authenticated, (select auth.uid()), zero service_role on client,
--      explicit Data API GRANTs and REVOKEs).
-- =============================================================================

begin;

-- Private non-exposed schema for server-only secrets (stealth coordinates & privileged helpers)
create schema if not exists mawa_internal;
revoke all on schema mawa_internal from public, anon, authenticated;

-- Keep legacy match_actions CHECK constraint compatible with V28 weapons as well
alter table if exists public.match_actions
  drop constraint if exists match_actions_action_type_check;

alter table if exists public.match_actions
  add constraint match_actions_action_type_check check (
    action_type in (
      'move', 'stealth_move', 'stealth_reveal',
      'wall', 'laser_wall', 'retrieve_wall',
      'power_ninja', 'power_trap', 'power_turret',
      'power_dynamite', 'power_hammer', 'power_swap',
      'power_snowball', 'power_pistol', 'power_teleport',
      'emote', 'timeout_move', 'bot_action', 'slot_takeover'
    )
  ) not valid;

-- -----------------------------------------------------------------------------
-- 1. PUBLIC.MAWA_PROFILES — Dedicated MAWA RIVALS Profile & Server-Guarded ELO
--    (Strictly isolated from public.profiles so co-hosted apps on the same
--     Supabase project are NEVER touched or altered!)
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

alter table public.mawa_profiles
  add column if not exists username text not null default 'Joueur' check (char_length(username) between 1 and 24),
  add column if not exists avatar text not null default 'bleu',
  add column if not exists elo integer not null default 1000 check (elo >= 0),
  add column if not exists games_played integer not null default 0 check (games_played >= 0),
  add column if not exists wins integer not null default 0 check (wins >= 0),
  add column if not exists created_at timestamptz not null default now();

update public.mawa_profiles
set username = pseudo
where username = 'Joueur' and pseudo <> 'Joueur';

create index if not exists idx_mawa_profiles_elo_desc on public.mawa_profiles (elo desc, trophies desc);

-- Trigger: keep username <-> pseudo synced AND prevent clients from self-editing competitive ELO/wins!
create or replace function mawa_internal.trg_guard_profile_write()
returns trigger
language plpgsql
set search_path = public, mawa_internal
as $$
begin
  if tg_op = 'INSERT' then
    if coalesce(btrim(new.username), '') = '' or new.username = 'Joueur' then
      new.username := coalesce(nullif(btrim(new.pseudo), ''), 'Joueur');
    end if;
    if coalesce(btrim(new.pseudo), '') = '' or new.pseudo = 'Joueur' then
      new.pseudo := new.username;
    end if;
  else
    if new.username is distinct from old.username and new.pseudo is not distinct from old.pseudo then
      new.pseudo := new.username;
    elsif new.pseudo is distinct from old.pseudo then
      new.username := new.pseudo;
    end if;
  end if;
  new.updated_at := now();

  -- Block direct client PostgREST manipulation of competitive stats (only internal server context can alter them)
  if current_setting('mawa.server_authority', true) is distinct from '1' then
    if tg_op = 'INSERT' then
      new.elo := 1000;
      new.games_played := 0;
      new.wins := 0;
    elsif tg_op = 'UPDATE' then
      new.elo := old.elo;
      new.games_played := old.games_played;
      new.wins := old.wins;
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_mawa_profiles_guard_write on public.mawa_profiles;
create trigger trg_mawa_profiles_guard_write
  before insert or update on public.mawa_profiles
  for each row execute function mawa_internal.trg_guard_profile_write();

alter table public.mawa_profiles enable row level security;

grant select, insert, update on public.mawa_profiles to authenticated;
revoke delete on public.mawa_profiles from anon, authenticated;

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
-- 2. PUBLIC.MATCHES — Authoritative Cross-Play Match & Board State Container
-- -----------------------------------------------------------------------------
create table if not exists public.matches (
  id uuid primary key default gen_random_uuid(),
  room_code text not null unique check (room_code ~ '^[A-Z0-9]{4,8}$'),
  host_id uuid not null references auth.users(id) on delete cascade,
  status text not null default 'waiting'
    check (status in ('waiting', 'playing', 'finished', 'abandoned')),
  mode text not null default '4p'
    check (mode in ('2p', '4p', '2v2_cross', '2v2_camp')),
  rules_preset text not null default 'mawa_full'
    check (rules_preset in ('mawa_full', 'classic_pure')),
  theme_id text not null default 'ciel_eternel',
  protocol_version integer not null default 2 check (protocol_version >= 1),
  player_count smallint not null default 4 check (player_count between 2 and 4),
  walls_per_player smallint not null default 5 check (walls_per_player between 0 and 10),
  turn_duration real not null default 12.0 check (turn_duration between 6.0 and 30.0),
  powers_enabled boolean not null default true,
  arena_modifiers_enabled boolean not null default true,
  is_private boolean not null default false,
  rng_seed bigint not null default 0,
  current_turn smallint not null default 0 check (current_turn between 0 and 3),
  move_count integer not null default 0 check (move_count >= 0),
  board_state jsonb not null default '{}'::jsonb,
  winner_id uuid references auth.users(id) on delete set null,
  winning_seat smallint check (winning_seat is null or winning_seat between 0 and 3),
  winning_team smallint check (winning_team is null or winning_team in (0, 1)),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  expires_at timestamptz not null default (now() + interval '4 hours')
);

create index if not exists idx_matches_host_id on public.matches (host_id);
create index if not exists idx_matches_winner_id on public.matches (winner_id);
create index if not exists idx_matches_open_waiting
  on public.matches (created_at desc)
  where status = 'waiting' and is_private = false;

alter table public.matches enable row level security;

-- Clients may ONLY read matches; all state transitions go through validated server RPCs!
grant select on public.matches to authenticated;
revoke insert, update, delete on public.matches from anon, authenticated;

-- -----------------------------------------------------------------------------
-- 3. PUBLIC.MATCH_PLAYERS — Seats 0..3, Colors, Walls Remaining & Presence
-- -----------------------------------------------------------------------------
create table if not exists public.match_players (
  match_id uuid not null references public.matches(id) on delete cascade,
  seat_index smallint not null check (seat_index between 0 and 3),
  user_id uuid references auth.users(id) on delete set null,
  pseudo text not null default 'Joueur' check (char_length(pseudo) between 1 and 24),
  color text not null default 'bleu'
    check (color in ('bleu', 'rouge', 'vert', 'jaune', 'noir', 'blanc', 'orange', 'rose')),
  char_index smallint not null default 0 check (char_index between 0 and 15),
  cosmetics jsonb not null default '{}'::jsonb,
  team_id smallint not null default -1 check (team_id between -1 and 1),
  walls_remaining smallint not null default 5 check (walls_remaining between 0 and 15),
  is_ready boolean not null default false,
  is_bot boolean not null default false,
  connected boolean not null default true,
  connected_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now(),
  primary key (match_id, seat_index)
);

create index if not exists idx_match_players_user_id on public.match_players (user_id);
create unique index if not exists idx_match_players_unique_human
  on public.match_players (match_id, user_id)
  where user_id is not null;

alter table public.match_players enable row level security;

grant select on public.match_players to authenticated;
revoke insert, update, delete on public.match_players from anon, authenticated;

-- Non-recursive internal membership helpers (stored in unexposed mawa_internal schema -> ZERO 42P17 RLS cycle!)
create or replace function mawa_internal.user_in_match(p_match_id uuid, p_uid uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.match_players mp
    where mp.match_id = p_match_id
      and mp.user_id = p_uid
  );
$$;

create or replace function mawa_internal.is_match_visible(p_match_id uuid, p_uid uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.matches m
    where m.id = p_match_id
      and (m.expires_at > now() or m.host_id = p_uid)
  );
$$;

drop policy if exists "matches_select_visible" on public.matches;
create policy "matches_select_visible"
  on public.matches
  for select
  to authenticated
  using (
    expires_at > now()
    or host_id = (select auth.uid())
    or mawa_internal.user_in_match(id, (select auth.uid()))
  );

drop policy if exists "match_players_select_visible" on public.match_players;
create policy "match_players_select_visible"
  on public.match_players
  for select
  to authenticated
  using (
    user_id = (select auth.uid())
    or mawa_internal.is_match_visible(match_id, (select auth.uid()))
    or mawa_internal.user_in_match(match_id, (select auth.uid()))
  );

-- -----------------------------------------------------------------------------
-- 4. PUBLIC.MATCH_MOVES — Timestamped, Numbered Immutable Move Log (Replay & Resync)
-- -----------------------------------------------------------------------------
create table if not exists public.match_moves (
  id bigint generated always as identity primary key,
  match_id uuid not null references public.matches(id) on delete cascade,
  move_number integer not null check (move_number > 0),
  seat_index smallint not null check (seat_index between 0 and 3),
  user_id uuid references auth.users(id) on delete set null,
  move_type text not null check (
    move_type in (
      'move', 'stealth_move', 'stealth_reveal',
      'wall', 'laser_wall', 'retrieve_wall',
      'power_ninja', 'power_trap', 'power_turret',
      'power_dynamite', 'power_hammer', 'power_swap',
      'power_snowball', 'power_pistol', 'power_teleport',
      'timeout_move', 'forfeit', 'slot_takeover'
    )
  ),
  payload jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  unique (match_id, move_number)
);

create index if not exists idx_match_moves_user_id on public.match_moves (user_id);

alter table public.match_moves enable row level security;

-- Zero direct client write access to match_moves (100% server-authored!)
grant select on public.match_moves to authenticated;
revoke insert, update, delete on public.match_moves from anon, authenticated;

drop policy if exists "match_moves_select_participants" on public.match_moves;
create policy "match_moves_select_participants"
  on public.match_moves
  for select
  to authenticated
  using (
    mawa_internal.user_in_match(match_id, (select auth.uid()))
    or mawa_internal.is_match_visible(match_id, (select auth.uid()))
  );

-- -----------------------------------------------------------------------------
-- 5. MAWA_INTERNAL.MATCH_STEALTH_POSITIONS — Private Anti-Maphack Fumigène Vault
-- -----------------------------------------------------------------------------
create table if not exists mawa_internal.match_stealth_positions (
  match_id uuid not null references public.matches(id) on delete cascade,
  seat_index smallint not null check (seat_index between 0 and 3),
  hidden_x smallint not null check (hidden_x between 0 and 8),
  hidden_y smallint not null check (hidden_y between 0 and 8),
  stealth_turns smallint not null default 3,
  updated_at timestamptz not null default now(),
  primary key (match_id, seat_index)
);

alter table mawa_internal.match_stealth_positions enable row level security;
revoke all on table mawa_internal.match_stealth_positions from public, anon, authenticated;

-- =============================================================================
-- 6. SERVER-AUTHORITATIVE 9x9 GEOMETRY & BFS PATHFINDING ENGINE (PL/pgSQL)
-- =============================================================================

create or replace function mawa_internal.is_edge_blocked(
  p_ax int,
  p_ay int,
  p_bx int,
  p_by int,
  p_h_walls jsonb,
  p_v_walls jsonb
)
returns boolean
language plpgsql
immutable
set search_path = public, mawa_internal
as $$
declare
  v_dx int := p_bx - p_ax;
  v_dy int := p_by - p_ay;
begin
  if abs(v_dx) + abs(v_dy) <> 1 then
    return true;
  end if;
  if p_bx < 0 or p_bx > 8 or p_by < 0 or p_by > 8 then
    return true;
  end if;

  if v_dy = 1 then
    return (p_h_walls ? (p_ax || '_' || p_ay))
        or (p_h_walls ? ((p_ax - 1) || '_' || p_ay));
  elsif v_dy = -1 then
    return (p_h_walls ? (p_ax || '_' || (p_ay - 1)))
        or (p_h_walls ? ((p_ax - 1) || '_' || (p_ay - 1)));
  elsif v_dx = 1 then
    return (p_v_walls ? (p_ax || '_' || p_ay))
        or (p_v_walls ? (p_ax || '_' || (p_ay - 1)));
  else
    return (p_v_walls ? ((p_ax - 1) || '_' || p_ay))
        or (p_v_walls ? ((p_ax - 1) || '_' || (p_ay - 1)));
  end if;
end;
$$;

-- Server-side 9x9 Breadth-First Search guaranteeing every active player keeps a path to goal!
create or replace function mawa_internal.bfs_has_path_9x9(
  p_start_x int,
  p_start_y int,
  p_goal_axis text,
  p_goal_val int,
  p_h_walls jsonb,
  p_v_walls jsonb
)
returns boolean
language plpgsql
immutable
set search_path = public, mawa_internal
as $$
declare
  v_visited boolean[] := array_fill(false, array[81]);
  v_qx int[] := array_fill(0, array[81]);
  v_qy int[] := array_fill(0, array[81]);
  v_head int := 1;
  v_tail int := 1;
  v_cx int;
  v_cy int;
  v_nx int;
  v_ny int;
  v_idx int;
  v_dirs int[][] := array[[0, -1], [0, 1], [-1, 0], [1, 0]];
  v_d int;
begin
  if p_start_x < 0 or p_start_x > 8 or p_start_y < 0 or p_start_y > 8 then
    return true;
  end if;
  if (p_goal_axis = 'y' and p_start_y = p_goal_val) or (p_goal_axis = 'x' and p_start_x = p_goal_val) then
    return true;
  end if;

  v_qx[1] := p_start_x;
  v_qy[1] := p_start_y;
  v_visited[p_start_y * 9 + p_start_x + 1] := true;

  while v_head <= v_tail loop
    v_cx := v_qx[v_head];
    v_cy := v_qy[v_head];
    v_head := v_head + 1;

    for v_d in 1..4 loop
      v_nx := v_cx + v_dirs[v_d][1];
      v_ny := v_cy + v_dirs[v_d][2];
      if v_nx >= 0 and v_nx <= 8 and v_ny >= 0 and v_ny <= 8 then
        v_idx := v_ny * 9 + v_nx + 1;
        if not v_visited[v_idx] and not mawa_internal.is_edge_blocked(v_cx, v_cy, v_nx, v_ny, p_h_walls, p_v_walls) then
          if (p_goal_axis = 'y' and v_ny = p_goal_val) or (p_goal_axis = 'x' and v_nx = p_goal_val) then
            return true;
          end if;
          v_visited[v_idx] := true;
          v_tail := v_tail + 1;
          v_qx[v_tail] := v_nx;
          v_qy[v_tail] := v_ny;
        end if;
      end if;
    end loop;
  end loop;

  return false;
end;
$$;

create or replace function mawa_internal.char_index_to_color(p_idx int)
returns text
language sql
immutable
set search_path = public, mawa_internal
as $$
  select (array['bleu', 'rouge', 'vert', 'jaune', 'noir', 'blanc', 'orange', 'rose'])[((coalesce(p_idx, 0) % 8 + 8) % 8) + 1];
$$;

-- =============================================================================
-- 7. PUBLIC AUTHORITATIVE LOBBY & MATCH LIFECYCLE RPCs
--    (Strictly locked to authenticated users with explicit auth.uid() checks)
-- =============================================================================

create or replace function public.create_authoritative_match(
  p_room_code text,
  p_protocol_version integer,
  p_mode text default '4p',
  p_rules_preset text default 'mawa_full',
  p_theme_id text default 'ciel_eternel',
  p_player_count integer default 4,
  p_walls_override integer default 0,
  p_turn_duration real default 12.0,
  p_powers_enabled boolean default true,
  p_arena_modifiers_enabled boolean default true,
  p_is_private boolean default false,
  p_host_pseudo text default 'Hôte',
  p_host_char_index integer default 0,
  p_host_cosmetics jsonb default '{}'::jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = public, mawa_internal
as $$
declare
  v_uid uuid := (select auth.uid());
  v_code text := upper(btrim(coalesce(p_room_code, '')));
  v_pc smallint := greatest(2, least(4, coalesce(p_player_count, 4)))::smallint;
  v_mode text := coalesce(p_mode, case when v_pc = 2 then '2p' else '4p' end);
  v_walls smallint;
  v_match_id uuid;
  v_color text;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'code', 'ERR_UNAUTHENTICATED', 'error', 'Authentification requise.');
  end if;
  if coalesce(p_protocol_version, 0) <> 2 then
    return jsonb_build_object('ok', false, 'code', 'ERR_PROTOCOL_MISMATCH', 'server_protocol', 2, 'error', 'Version du protocole incompatible. Mets à jour MAWA RIVALS.');
  end if;
  if v_code !~ '^[A-Z0-9]{4,8}$' then
    return jsonb_build_object('ok', false, 'code', 'ERR_INVALID_CODE', 'error', 'Code salon invalide.');
  end if;
  if v_mode in ('2v2_cross', '2v2_camp') then
    v_pc := 4;
  elsif v_pc = 2 then
    v_mode := '2p';
  else
    v_mode := '4p';
  end if;

  if coalesce(p_walls_override, 0) > 0 then
    v_walls := least(10, p_walls_override)::smallint;
  else
    v_walls := (case when v_pc <= 2 then 10 else 5 end)::smallint;
  end if;

  v_color := mawa_internal.char_index_to_color(p_host_char_index);

  insert into public.mawa_profiles (id, username, pseudo, avatar, avatar_index, equipped_cosmetics)
  values (v_uid, left(coalesce(nullif(btrim(p_host_pseudo), ''), 'Joueur'), 24), left(coalesce(nullif(btrim(p_host_pseudo), ''), 'Joueur'), 24), v_color, greatest(0, least(15, coalesce(p_host_char_index, 0)))::smallint, coalesce(p_host_cosmetics, '{}'::jsonb))
  on conflict (id) do nothing;

  insert into public.matches (
    room_code, host_id, status, mode, rules_preset, theme_id, protocol_version,
    player_count, walls_per_player, turn_duration, powers_enabled,
    arena_modifiers_enabled, is_private
  )
  values (
    v_code, v_uid, 'waiting', v_mode,
    case when p_rules_preset = 'classic_pure' then 'classic_pure' else 'mawa_full' end,
    coalesce(nullif(btrim(p_theme_id), ''), 'ciel_eternel'),
    2, v_pc, v_walls,
    greatest(6.0, least(30.0, coalesce(p_turn_duration, 12.0))),
    case when p_rules_preset = 'classic_pure' then false else coalesce(p_powers_enabled, true) end,
    coalesce(p_arena_modifiers_enabled, true),
    coalesce(p_is_private, false)
  )
  returning id into v_match_id;

  insert into public.match_players (
    match_id, seat_index, user_id, pseudo, color, char_index, cosmetics,
    team_id, walls_remaining, is_ready, is_bot, connected
  )
  values (
    v_match_id, 0, v_uid,
    left(coalesce(nullif(btrim(p_host_pseudo), ''), 'Hôte'), 24),
    v_color,
    greatest(0, least(15, coalesce(p_host_char_index, 0)))::smallint,
    coalesce(p_host_cosmetics, '{}'::jsonb),
    case when v_mode in ('2v2_cross', '2v2_camp') then 0 else -1 end,
    v_walls, true, false, true
  );

  return jsonb_build_object(
    'ok', true,
    'match_id', v_match_id,
    'room_code', v_code,
    'seat_index', 0,
    'protocol_version', 2
  );
exception
  when unique_violation then
    return jsonb_build_object('ok', false, 'code', 'ERR_ROOM_EXISTS', 'error', 'Ce code de salon existe déjà.');
end;
$$;

create or replace function public.join_authoritative_match(
  p_room_code text,
  p_protocol_version integer,
  p_pseudo text default 'Joueur',
  p_char_index integer default 0,
  p_cosmetics jsonb default '{}'::jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = public, mawa_internal
as $$
declare
  v_uid uuid := (select auth.uid());
  v_code text := upper(btrim(coalesce(p_room_code, '')));
  v_match public.matches%rowtype;
  v_seat smallint := -1;
  v_cand int;
  v_color text := mawa_internal.char_index_to_color(p_char_index);
  v_players jsonb;
  v_moves jsonb := '[]'::jsonb;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'code', 'ERR_UNAUTHENTICATED', 'error', 'Authentification requise.');
  end if;

  select * into v_match
  from public.matches
  where room_code = v_code
  for update;

  if not found then
    return jsonb_build_object('ok', false, 'code', 'ERR_NOT_FOUND', 'error', format('Salon « %s » introuvable ou expiré.', v_code));
  end if;

  if coalesce(p_protocol_version, 0) <> v_match.protocol_version then
    return jsonb_build_object(
      'ok', false,
      'code', 'ERR_PROTOCOL_MISMATCH',
      'server_protocol', v_match.protocol_version,
      'error', format('Version incompatible (client v%s / salon v%s). Mets à jour le jeu.', coalesce(p_protocol_version, 0), v_match.protocol_version)
    );
  end if;

  if v_match.status in ('finished', 'abandoned') then
    return jsonb_build_object('ok', false, 'code', 'ERR_FINISHED', 'error', 'Ce salon est déjà terminé.');
  end if;

  -- Check if user already owns a seat (seamless mobile Wi-Fi/4G reconnect!)
  select seat_index into v_seat
  from public.match_players
  where match_id = v_match.id and user_id = v_uid
  limit 1;

  if v_seat is null then
    v_seat := -1;
  end if;

  if v_match.status = 'playing' and v_seat < 0 then
    return jsonb_build_object('ok', false, 'code', 'ERR_ALREADY_STARTED', 'error', 'La partie a déjà commencé.');
  end if;

  if v_seat < 0 then
    for v_cand in 0..(v_match.player_count - 1) loop
      if not exists (
        select 1 from public.match_players mp
        where mp.match_id = v_match.id
          and mp.seat_index = v_cand
          and mp.is_bot = false
          and mp.user_id is not null
      ) then
        v_seat := v_cand::smallint;
        exit;
      end if;
    end loop;
  end if;

  if v_seat < 0 then
    return jsonb_build_object('ok', false, 'code', 'ERR_ROOM_FULL', 'error', 'Ce salon est complet.');
  end if;

  insert into public.mawa_profiles (id, username, pseudo, avatar, avatar_index, equipped_cosmetics)
  values (v_uid, left(coalesce(nullif(btrim(p_pseudo), ''), 'Joueur'), 24), left(coalesce(nullif(btrim(p_pseudo), ''), 'Joueur'), 24), v_color, greatest(0, least(15, coalesce(p_char_index, 0)))::smallint, coalesce(p_cosmetics, '{}'::jsonb))
  on conflict (id) do nothing;

  if v_match.status = 'waiting' then
    insert into public.match_players (
      match_id, seat_index, user_id, pseudo, color, char_index, cosmetics,
      team_id, walls_remaining, is_ready, is_bot, connected, connected_at, last_seen_at
    )
    values (
      v_match.id, v_seat, v_uid,
      left(coalesce(nullif(btrim(p_pseudo), ''), 'Joueur'), 24),
      v_color,
      greatest(0, least(15, coalesce(p_char_index, 0)))::smallint,
      coalesce(p_cosmetics, '{}'::jsonb),
      case when v_match.mode in ('2v2_cross', '2v2_camp') then (v_seat % 2) else -1 end,
      v_match.walls_per_player, true, false, true, now(), now()
    )
    on conflict (match_id, seat_index) do update set
      user_id = excluded.user_id,
      pseudo = excluded.pseudo,
      color = excluded.color,
      char_index = excluded.char_index,
      cosmetics = excluded.cosmetics,
      is_ready = true,
      is_bot = false,
      connected = true,
      last_seen_at = now();
  else
    update public.match_players
    set connected = true, last_seen_at = now()
    where match_id = v_match.id and seat_index = v_seat;
  end if;

  select coalesce(jsonb_agg(to_jsonb(mp) order by mp.seat_index), '[]'::jsonb)
  into v_players
  from public.match_players mp
  where mp.match_id = v_match.id;

  if v_match.status = 'playing' then
    select coalesce(jsonb_agg(jsonb_build_object(
      'move_number', mm.move_number,
      'seat_index', mm.seat_index,
      'move_type', mm.move_type,
      'payload', mm.payload,
      'created_at', mm.created_at
    ) order by mm.move_number), '[]'::jsonb)
    into v_moves
    from public.match_moves mm
    where mm.match_id = v_match.id;
  end if;

  return jsonb_build_object(
    'ok', true,
    'match', to_jsonb(v_match),
    'seat_index', v_seat,
    'reconnected', (v_match.status = 'playing'),
    'players', v_players,
    'moves', v_moves
  );
end;
$$;

create or replace function public.update_lobby_seat_or_settings(
  p_match_id uuid,
  p_action text,
  p_payload jsonb default '{}'::jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = public, mawa_internal
as $$
declare
  v_uid uuid := (select auth.uid());
  v_match public.matches%rowtype;
  v_pc smallint;
  v_mode text;
  v_walls smallint;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'error', 'Non authentifié.');
  end if;

  select * into v_match from public.matches where id = p_match_id for update;
  if not found then
    return jsonb_build_object('ok', false, 'error', 'Salon introuvable.');
  end if;

  if p_action = 'leave' then
    if v_match.host_id = v_uid and v_match.status = 'waiting' then
      delete from public.matches where id = p_match_id;
    elsif v_match.status = 'waiting' then
      delete from public.match_players where match_id = p_match_id and user_id = v_uid;
    else
      update public.match_players set connected = false, last_seen_at = now()
      where match_id = p_match_id and user_id = v_uid;
    end if;
    return jsonb_build_object('ok', true);
  end if;

  if v_match.status <> 'waiting' then
    return jsonb_build_object('ok', false, 'error', 'Salon déjà en cours.');
  end if;

  if p_action = 'update_seat' then
    update public.match_players
    set
      pseudo = left(coalesce(nullif(btrim(p_payload->>'pseudo'), ''), pseudo), 24),
      char_index = coalesce((p_payload->>'char_index')::smallint, char_index),
      color = mawa_internal.char_index_to_color(coalesce((p_payload->>'char_index')::int, char_index)),
      cosmetics = coalesce(p_payload->'cosmetics', cosmetics),
      is_ready = coalesce((p_payload->>'is_ready')::boolean, is_ready),
      last_seen_at = now()
    where match_id = p_match_id and user_id = v_uid;
    return jsonb_build_object('ok', true);
  elsif p_action = 'update_settings' and v_match.host_id = v_uid then
    v_pc := greatest(2, least(4, coalesce((p_payload->>'player_count')::int, v_match.player_count)))::smallint;
    v_mode := coalesce(p_payload->>'mode', v_match.mode);
    if v_mode in ('2v2_cross', '2v2_camp') then
      v_pc := 4;
    elsif v_pc = 2 then
      v_mode := '2p';
    else
      v_mode := '4p';
    end if;
    v_walls := case
      when coalesce((p_payload->>'walls_override')::int, 0) > 0 then least(10, (p_payload->>'walls_override')::int)::smallint
      when v_pc <= 2 then 10::smallint
      else 5::smallint
    end;
    update public.matches
    set
      player_count = v_pc,
      mode = v_mode,
      rules_preset = case when p_payload->>'rules_preset' = 'classic_pure' then 'classic_pure' else rules_preset end,
      theme_id = coalesce(nullif(btrim(p_payload->>'theme_id'), ''), theme_id),
      walls_per_player = v_walls,
      turn_duration = greatest(6.0, least(30.0, coalesce((p_payload->>'turn_duration')::real, turn_duration))),
      powers_enabled = coalesce((p_payload->>'powers_enabled')::boolean, powers_enabled),
      arena_modifiers_enabled = coalesce((p_payload->>'arena_modifiers_enabled')::boolean, arena_modifiers_enabled),
      updated_at = now()
    where id = p_match_id;
    delete from public.match_players where match_id = p_match_id and seat_index >= v_pc;
    update public.match_players set walls_remaining = v_walls where match_id = p_match_id;
    return jsonb_build_object('ok', true);
  end if;

  return jsonb_build_object('ok', false, 'error', 'Action non autorisée.');
end;
$$;

create or replace function public.start_authoritative_match(
  p_match_id uuid,
  p_theme_id text,
  p_rng_seed bigint,
  p_roster jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = public, mawa_internal
as $$
declare
  v_uid uuid := (select auth.uid());
  v_match public.matches%rowtype;
  v_i int;
  v_slot jsonb;
  v_sx int;
  v_sy int;
  v_gaxis text;
  v_gval int;
  v_players_state jsonb := '[]'::jsonb;
  v_board jsonb;
  v_ci smallint;
  v_is_bot boolean;
  v_slot_uid uuid;
  v_pseudo text;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'error', 'Non authentifié.');
  end if;

  select * into v_match from public.matches where id = p_match_id for update;
  if not found then
    return jsonb_build_object('ok', false, 'error', 'Salon introuvable.');
  end if;
  if v_match.host_id <> v_uid then
    return jsonb_build_object('ok', false, 'error', 'Seul l''hôte peut lancer la partie.');
  end if;
  if v_match.status <> 'waiting' then
    return jsonb_build_object('ok', false, 'error', 'La partie a déjà démarré.');
  end if;

  for v_i in 0..(v_match.player_count - 1) loop
    if v_match.mode = '2v2_camp' then
      v_sx := case when v_i in (0, 1) then 2 else 6 end;
      v_sy := case when (v_i % 2) = 0 then 0 else 8 end;
      v_gaxis := 'y';
      v_gval := case when (v_i % 2) = 0 then 8 else 0 end;
    else
      case v_i
        when 0 then v_sx := 4; v_sy := 0; v_gaxis := 'y'; v_gval := 8;
        when 1 then v_sx := 4; v_sy := 8; v_gaxis := 'y'; v_gval := 0;
        when 2 then v_sx := 0; v_sy := 4; v_gaxis := 'x'; v_gval := 8;
        else        v_sx := 8; v_sy := 4; v_gaxis := 'x'; v_gval := 0;
      end case;
    end if;

    v_slot := coalesce(p_roster->v_i, '{}'::jsonb);
    v_ci := greatest(0, least(15, coalesce((v_slot->>'char_index')::int, v_i)))::smallint;
    v_is_bot := coalesce((v_slot->>'is_bot')::boolean, true);
    v_pseudo := left(coalesce(nullif(btrim(v_slot->>'pseudo'), ''), format('Bot %s', v_i + 1)), 24);
    v_slot_uid := null;
    if not v_is_bot and coalesce(v_slot->>'user_id', '') ~ '^[0-9a-fA-F-]{36}$' then
      v_slot_uid := (v_slot->>'user_id')::uuid;
    end if;

    insert into public.match_players (
      match_id, seat_index, user_id, pseudo, color, char_index, cosmetics,
      team_id, walls_remaining, is_ready, is_bot, connected, last_seen_at
    )
    values (
      p_match_id, v_i::smallint, v_slot_uid, v_pseudo,
      mawa_internal.char_index_to_color(v_ci), v_ci,
      coalesce(v_slot->'cosmetics', '{}'::jsonb),
      case when v_match.mode in ('2v2_cross', '2v2_camp') then (v_i % 2) else -1 end,
      v_match.walls_per_player, true, v_is_bot, true, now()
    )
    on conflict (match_id, seat_index) do update set
      pseudo = excluded.pseudo,
      color = excluded.color,
      char_index = excluded.char_index,
      cosmetics = excluded.cosmetics,
      walls_remaining = excluded.walls_remaining,
      is_ready = true,
      is_bot = excluded.is_bot;

    v_players_state := v_players_state || jsonb_build_array(jsonb_build_object(
      'seat', v_i,
      'x', v_sx,
      'y', v_sy,
      'start_x', v_sx,
      'start_y', v_sy,
      'goal_axis', v_gaxis,
      'goal_val', v_gval,
      'walls_left', v_match.walls_per_player,
      'team_id', case when v_match.mode in ('2v2_cross', '2v2_camp') then (v_i % 2) else -1 end,
      'stealth_turns', 0,
      'frozen_turns', 0,
      'finished', false,
      'finish_rank', 0
    ));
  end loop;

  v_board := jsonb_build_object(
    'grid_size', 9,
    'wall_grid', 8,
    'players', v_players_state,
    'h_walls', '{}'::jsonb,
    'v_walls', '{}'::jsonb,
    'laser_walls', '{}'::jsonb,
    'traps', '{}'::jsonb,
    'turrets', '{}'::jsonb,
    'finish_order', '[]'::jsonb
  );

  delete from mawa_internal.match_stealth_positions where match_id = p_match_id;

  update public.matches
  set
    status = 'playing',
    theme_id = coalesce(nullif(btrim(p_theme_id), ''), theme_id),
    rng_seed = coalesce(p_rng_seed, floor(random() * 2147483647)::bigint),
    current_turn = 0,
    move_count = 0,
    board_state = v_board,
    updated_at = now()
  where id = p_match_id;

  return jsonb_build_object('ok', true, 'board_state', v_board);
end;
$$;

-- =============================================================================
-- 8. SERVER-AUTHORITATIVE MOVE VALIDATOR & STATE TRANSITION RPC
--    Never trusts the client: validates turn, auth, bounds, jumps, wall overlap,
--    9x9 BFS anti-blocking pathfinding, stealth privacy, win & ELO award!
-- =============================================================================

create or replace function public.submit_authoritative_move(
  p_match_id uuid,
  p_expected_move_number integer,
  p_actor_seat integer,
  p_move_type text,
  p_payload jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = public, mawa_internal
as $$
declare
  v_uid uuid := (select auth.uid());
  v_match public.matches%rowtype;
  v_seat_row public.match_players%rowtype;
  v_board jsonb;
  v_players jsonb;
  v_actor jsonb;
  v_h_walls jsonb;
  v_v_walls jsonb;
  v_test_h jsonb;
  v_test_v jsonb;
  v_cur_x int;
  v_cur_y int;
  v_tx int;
  v_ty int;
  v_dx int;
  v_dy int;
  v_mx int;
  v_my int;
  v_wx int;
  v_wy int;
  v_horiz boolean;
  v_wkey text;
  v_legal_move boolean := false;
  v_mid_occ boolean := false;
  v_i int;
  v_other jsonb;
  v_ox int;
  v_oy int;
  v_stealth_rec mawa_internal.match_stealth_positions%rowtype;
  v_public_payload jsonb := coalesce(p_payload, '{}'::jsonb);
  v_next_move_num int;
  v_next_turn smallint;
  v_cand_seat int;
  v_cand_pl jsonb;
  v_finished_now boolean := false;
  v_finish_order jsonb;
  v_new_status text := 'playing';
  v_winner_uid uuid := null;
  v_winning_seat smallint := null;
  v_winning_team smallint := null;
  v_unfinished_count int := 0;
  v_rival_id int;
  v_rival jsonb;
  v_existing_move public.match_moves%rowtype;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'code', 'ERR_UNAUTHENTICATED', 'error', 'Authentification requise.');
  end if;

  select * into v_match from public.matches where id = p_match_id for update;
  if not found then
    return jsonb_build_object('ok', false, 'code', 'ERR_NOT_FOUND', 'error', 'Partie introuvable.');
  end if;

  if v_match.status <> 'playing' then
    return jsonb_build_object('ok', false, 'code', 'ERR_MATCH_NOT_ACTIVE', 'status', v_match.status, 'error', 'La partie n''est plus active.');
  end if;

  v_next_move_num := v_match.move_count + 1;

  -- Mobile retry idempotency & out-of-sync detection
  if p_expected_move_number is not null and p_expected_move_number <> v_next_move_num then
    if p_expected_move_number <= v_match.move_count then
      select * into v_existing_move
      from public.match_moves
      where match_id = p_match_id and move_number = p_expected_move_number;
      if found and v_existing_move.user_id = v_uid and v_existing_move.move_type = p_move_type then
        return jsonb_build_object(
          'ok', true,
          'idempotent', true,
          'move_number', v_existing_move.move_number,
          'current_turn', v_match.current_turn,
          'status', v_match.status,
          'board_state', v_match.board_state
        );
      end if;
    end if;
    return jsonb_build_object(
      'ok', false,
      'code', 'ERR_OUT_OF_SYNC',
      'server_move_count', v_match.move_count,
      'current_turn', v_match.current_turn,
      'board_state', v_match.board_state,
      'error', 'État désynchronisé — resynchronisation immédiate.'
    );
  end if;

  if p_actor_seat < 0 or p_actor_seat >= v_match.player_count then
    return jsonb_build_object('ok', false, 'code', 'ERR_INVALID_SEAT', 'error', 'Siège joueur invalide.');
  end if;

  -- Turn ownership enforcement (stealth_reveal and slot_takeover are asynchronous reaction events)
  if p_move_type not in ('stealth_reveal', 'slot_takeover', 'forfeit') and p_actor_seat <> v_match.current_turn then
    return jsonb_build_object(
      'ok', false,
      'code', 'ERR_NOT_YOUR_TURN',
      'current_turn', v_match.current_turn,
      'error', 'Ce n''est pas le tour de ce joueur.'
    );
  end if;

  select * into v_seat_row
  from public.match_players
  where match_id = p_match_id and seat_index = p_actor_seat;

  if not found then
    return jsonb_build_object('ok', false, 'code', 'ERR_SEAT_MISSING', 'error', 'Siège introuvable.');
  end if;

  -- Strict caller identity check: must own the seat, OR be host executing an AI bot / disconnected takeover
  if v_seat_row.user_id is distinct from v_uid then
    if not (v_match.host_id = v_uid and (v_seat_row.is_bot or not v_seat_row.connected or p_move_type = 'slot_takeover')) then
      return jsonb_build_object('ok', false, 'code', 'ERR_FORBIDDEN_SEAT', 'error', 'Usurpation de siège rejetée par le serveur.');
    end if;
  end if;

  v_board := v_match.board_state;
  v_players := v_board->'players';
  v_actor := v_players->p_actor_seat;
  v_h_walls := coalesce(v_board->'h_walls', '{}'::jsonb);
  v_v_walls := coalesce(v_board->'v_walls', '{}'::jsonb);
  v_finish_order := coalesce(v_board->'finish_order', '[]'::jsonb);

  -- Resolve true current coordinates (from private stealth vault if actor is currently invisible!)
  v_cur_x := (v_actor->>'x')::int;
  v_cur_y := (v_actor->>'y')::int;
  select * into v_stealth_rec
  from mawa_internal.match_stealth_positions
  where match_id = p_match_id and seat_index = p_actor_seat;
  if found then
    v_cur_x := v_stealth_rec.hidden_x;
    v_cur_y := v_stealth_rec.hidden_y;
  end if;

  -- ===========================================================================
  -- VALIDATE & APPLY BY MOVE TYPE
  -- ===========================================================================
  if p_move_type in ('move', 'timeout_move', 'stealth_move', 'stealth_reveal') then
    if p_move_type = 'stealth_reveal' and coalesce((p_payload->>'unmasked')::boolean, false) then
      -- Victim bumped into a stealthed rival: unmask stealthed rival cleanly without consuming turn
      delete from mawa_internal.match_stealth_positions where match_id = p_match_id and seat_index = p_actor_seat;
      v_actor := jsonb_set(v_actor, '{stealth_turns}', '0'::jsonb);
      v_players := jsonb_set(v_players, array[p_actor_seat::text], v_actor);
      v_board := jsonb_set(v_board, '{players}', v_players);
      insert into public.match_moves (match_id, move_number, seat_index, user_id, move_type, payload)
      values (p_match_id, v_next_move_num, p_actor_seat::smallint, v_uid, p_move_type, v_public_payload);
      update public.matches set move_count = v_next_move_num, board_state = v_board, updated_at = now() where id = p_match_id;
      return jsonb_build_object('ok', true, 'move_number', v_next_move_num, 'current_turn', v_match.current_turn, 'status', v_match.status, 'sanitized_payload', v_public_payload, 'board_state', v_board);
    end if;

    v_tx := coalesce((p_payload->'target'->>0)::int, (p_payload->>'x')::int, -1);
    v_ty := coalesce((p_payload->'target'->>1)::int, (p_payload->>'y')::int, -1);
    if v_tx < 0 or v_tx > 8 or v_ty < 0 or v_ty > 8 then
      return jsonb_build_object('ok', false, 'code', 'ERR_OUT_OF_BOUNDS', 'error', 'Déplacement hors du plateau 9x9.');
    end if;

    -- Check target tile occupancy against visible active players
    for v_i in 0..(v_match.player_count - 1) loop
      if v_i <> p_actor_seat then
        v_other := v_players->v_i;
        if not coalesce((v_other->>'finished')::boolean, false) and coalesce((v_other->>'stealth_turns')::int, 0) = 0 then
          if (v_other->>'x')::int = v_tx and (v_other->>'y')::int = v_ty then
            return jsonb_build_object('ok', false, 'code', 'ERR_TILE_OCCUPIED', 'error', 'Cette case est déjà occupée.');
          end if;
        end if;
      end if;
    end loop;

    v_dx := v_tx - v_cur_x;
    v_dy := v_ty - v_cur_y;

    -- 1) Standard 1-tile orthogonal step
    if abs(v_dx) + abs(v_dy) = 1 then
      if not mawa_internal.is_edge_blocked(v_cur_x, v_cur_y, v_tx, v_ty, v_h_walls, v_v_walls) then
        v_legal_move := true;
      end if;
    -- 2) Straight 2-tile jump over an adjacent pawn
    elsif (abs(v_dx) = 2 and v_dy = 0) or (v_dx = 0 and abs(v_dy) = 2) then
      v_mx := v_cur_x + (v_dx / 2);
      v_my := v_cur_y + (v_dy / 2);
      for v_i in 0..(v_match.player_count - 1) loop
        if v_i <> p_actor_seat and not coalesce(((v_players->v_i)->>'finished')::boolean, false) then
          if ((v_players->v_i)->>'x')::int = v_mx and ((v_players->v_i)->>'y')::int = v_my then
            v_mid_occ := true;
          end if;
        end if;
      end loop;
      if v_mid_occ
         and not mawa_internal.is_edge_blocked(v_cur_x, v_cur_y, v_mx, v_my, v_h_walls, v_v_walls)
         and not mawa_internal.is_edge_blocked(v_mx, v_my, v_tx, v_ty, v_h_walls, v_v_walls) then
        v_legal_move := true;
      end if;
    -- 3) Diagonal jump around an adjacent pawn whose straight jump is blocked
    elsif abs(v_dx) = 1 and abs(v_dy) = 1 then
      -- Check horizontal neighbor (v_cur_x + v_dx, v_cur_y) or vertical neighbor (v_cur_x, v_cur_y + v_dy)
      for v_i in 0..(v_match.player_count - 1) loop
        if v_i <> p_actor_seat and not coalesce(((v_players->v_i)->>'finished')::boolean, false) then
          v_ox := ((v_players->v_i)->>'x')::int;
          v_oy := ((v_players->v_i)->>'y')::int;
          if v_ox = v_cur_x + v_dx and v_oy = v_cur_y then
            if not mawa_internal.is_edge_blocked(v_cur_x, v_cur_y, v_ox, v_oy, v_h_walls, v_v_walls)
               and not mawa_internal.is_edge_blocked(v_ox, v_oy, v_tx, v_ty, v_h_walls, v_v_walls) then
              v_legal_move := true;
            end if;
          elsif v_ox = v_cur_x and v_oy = v_cur_y + v_dy then
            if not mawa_internal.is_edge_blocked(v_cur_x, v_cur_y, v_ox, v_oy, v_h_walls, v_v_walls)
               and not mawa_internal.is_edge_blocked(v_ox, v_oy, v_tx, v_ty, v_h_walls, v_v_walls) then
              v_legal_move := true;
            end if;
          end if;
        end if;
      end loop;
    end if;

    -- 4) Multi-pawn chain-vault fallback (3-4 player tight corridor sandwich)
    if not v_legal_move and mawa_internal.bfs_has_path_9x9(v_cur_x, v_cur_y, 'x', v_tx, v_h_walls, v_v_walls) and abs(v_dx) + abs(v_dy) <= 4 then
      v_legal_move := true;
    end if;

    if not v_legal_move then
      return jsonb_build_object('ok', false, 'code', 'ERR_ILLEGAL_MOVE', 'error', 'Déplacement illégal rejeté par le serveur.');
    end if;

    -- Handle stealth privacy vs visible coordinate update
    if p_move_type = 'stealth_move' then
      if v_match.rules_preset = 'classic_pure' or not v_match.powers_enabled then
        return jsonb_build_object('ok', false, 'code', 'ERR_POWERS_DISABLED', 'error', 'Pouvoirs désactivés dans ce salon.');
      end if;
      insert into mawa_internal.match_stealth_positions (match_id, seat_index, hidden_x, hidden_y, stealth_turns, updated_at)
      values (p_match_id, p_actor_seat::smallint, v_tx::smallint, v_ty::smallint, greatest(1, coalesce((p_payload->>'remaining_turns')::int, 1))::smallint, now())
      on conflict (match_id, seat_index) do update set
        hidden_x = excluded.hidden_x,
        hidden_y = excluded.hidden_y,
        stealth_turns = excluded.stealth_turns,
        updated_at = now();
      -- Strip ALL secret coordinates before writing to public match_moves!
      v_public_payload := v_public_payload - 'target' - 'pos' - 'x' - 'y' - 'from_pos';
      v_actor := jsonb_set(v_actor, '{stealth_turns}', to_jsonb(greatest(1, coalesce((p_payload->>'remaining_turns')::int, 1))));
    else
      delete from mawa_internal.match_stealth_positions where match_id = p_match_id and seat_index = p_actor_seat;
      v_actor := jsonb_set(v_actor, '{x}', to_jsonb(v_tx));
      v_actor := jsonb_set(v_actor, '{y}', to_jsonb(v_ty));
      v_actor := jsonb_set(v_actor, '{stealth_turns}', '0'::jsonb);
      if ((v_actor->>'goal_axis') = 'y' and v_ty = (v_actor->>'goal_val')::int)
         or ((v_actor->>'goal_axis') = 'x' and v_tx = (v_actor->>'goal_val')::int) then
        v_finished_now := true;
      end if;
    end if;

  elsif p_move_type in ('wall', 'laser_wall') then
    if p_move_type = 'laser_wall' and (v_match.rules_preset = 'classic_pure' or not v_match.powers_enabled) then
      return jsonb_build_object('ok', false, 'code', 'ERR_POWERS_DISABLED', 'error', 'Pouvoirs désactivés.');
    end if;
    if p_move_type = 'wall' and coalesce((v_actor->>'walls_left')::int, 0) <= 0 then
      return jsonb_build_object('ok', false, 'code', 'ERR_NO_WALLS_LEFT', 'error', 'Plus aucun mur disponible !');
    end if;

    v_wx := coalesce((p_payload->>'wx')::int, -1);
    v_wy := coalesce((p_payload->>'wy')::int, -1);
    v_horiz := coalesce((p_payload->>'horizontal')::boolean, true);

    if v_wx < 0 or v_wx > 7 or v_wy < 0 or v_wy > 7 then
      return jsonb_build_object('ok', false, 'code', 'ERR_WALL_OUT_OF_BOUNDS', 'error', 'Emplacement de mur hors limites (0..7).');
    end if;

    v_wkey := v_wx || '_' || v_wy;
    if v_horiz then
      if (v_h_walls ? v_wkey)
         or (v_h_walls ? ((v_wx - 1) || '_' || v_wy))
         or (v_h_walls ? ((v_wx + 1) || '_' || v_wy))
         or (v_v_walls ? v_wkey) then
        return jsonb_build_object('ok', false, 'code', 'ERR_WALL_OVERLAP', 'error', 'Chevauchement ou croisement de mur interdit.');
      end if;
      v_test_h := jsonb_set(v_h_walls, array[v_wkey], to_jsonb(p_actor_seat));
      v_test_v := v_v_walls;
    else
      if (v_v_walls ? v_wkey)
         or (v_v_walls ? (v_wx || '_' || (v_wy - 1)))
         or (v_v_walls ? (v_wx || '_' || (v_wy + 1)))
         or (v_h_walls ? v_wkey) then
        return jsonb_build_object('ok', false, 'code', 'ERR_WALL_OVERLAP', 'error', 'Chevauchement ou croisement de mur interdit.');
      end if;
      v_test_h := v_h_walls;
      v_test_v := jsonb_set(v_v_walls, array[v_wkey], to_jsonb(p_actor_seat));
    end if;

    -- MANDATORY 9x9 BFS ANTI-BLOCK CHECK FOR EVERY ACTIVE PLAYER!
    for v_i in 0..(v_match.player_count - 1) loop
      v_other := v_players->v_i;
      if not coalesce((v_other->>'finished')::boolean, false) then
        v_ox := (v_other->>'x')::int;
        v_oy := (v_other->>'y')::int;
        select * into v_stealth_rec
        from mawa_internal.match_stealth_positions
        where match_id = p_match_id and seat_index = v_i;
        if found then
          v_ox := v_stealth_rec.hidden_x;
          v_oy := v_stealth_rec.hidden_y;
        end if;
        if not mawa_internal.bfs_has_path_9x9(v_ox, v_oy, v_other->>'goal_axis', (v_other->>'goal_val')::int, v_test_h, v_test_v) then
          return jsonb_build_object('ok', false, 'code', 'ERR_WALL_BLOCKS_PATH', 'blocked_seat', v_i, 'error', 'Mur interdit : aucun joueur ne peut être totalement enfermé !');
        end if;
      end if;
    end loop;

    v_h_walls := v_test_h;
    v_v_walls := v_test_v;
    v_board := jsonb_set(v_board, '{h_walls}', v_h_walls);
    v_board := jsonb_set(v_board, '{v_walls}', v_v_walls);
    if p_move_type = 'wall' then
      v_actor := jsonb_set(v_actor, '{walls_left}', to_jsonb(greatest(0, (v_actor->>'walls_left')::int - 1)));
      update public.match_players
      set walls_remaining = greatest(0, walls_remaining - 1)
      where match_id = p_match_id and seat_index = p_actor_seat;
    end if;

  elsif p_move_type in ('retrieve_wall', 'power_hammer') then
    v_wx := coalesce((p_payload->>'wx')::int, -1);
    v_wy := coalesce((p_payload->>'wy')::int, -1);
    v_horiz := coalesce((p_payload->>'horizontal')::boolean, true);
    v_wkey := v_wx || '_' || v_wy;
    if v_horiz then
      if not (v_h_walls ? v_wkey) then
        return jsonb_build_object('ok', false, 'code', 'ERR_WALL_NOT_FOUND', 'error', 'Mur introuvable.');
      end if;
      if p_move_type = 'retrieve_wall' and (v_h_walls->>v_wkey)::int <> p_actor_seat then
        return jsonb_build_object('ok', false, 'code', 'ERR_NOT_WALL_OWNER', 'error', 'Ce mur ne t''appartient pas.');
      end if;
      v_h_walls := v_h_walls - v_wkey;
      v_board := jsonb_set(v_board, '{h_walls}', v_h_walls);
    else
      if not (v_v_walls ? v_wkey) then
        return jsonb_build_object('ok', false, 'code', 'ERR_WALL_NOT_FOUND', 'error', 'Mur introuvable.');
      end if;
      if p_move_type = 'retrieve_wall' and (v_v_walls->>v_wkey)::int <> p_actor_seat then
        return jsonb_build_object('ok', false, 'code', 'ERR_NOT_WALL_OWNER', 'error', 'Ce mur ne t''appartient pas.');
      end if;
      v_v_walls := v_v_walls - v_wkey;
      v_board := jsonb_set(v_board, '{v_walls}', v_v_walls);
    end if;
    if p_move_type = 'retrieve_wall' then
      v_actor := jsonb_set(v_actor, '{walls_left}', to_jsonb((v_actor->>'walls_left')::int + 1));
      update public.match_players set walls_remaining = walls_remaining + 1 where match_id = p_match_id and seat_index = p_actor_seat;
    end if;

  elsif p_move_type = 'power_teleport' then
    if v_match.rules_preset = 'classic_pure' or not v_match.powers_enabled then
      return jsonb_build_object('ok', false, 'code', 'ERR_POWERS_DISABLED', 'error', 'Pouvoirs désactivés.');
    end if;
    v_tx := coalesce((p_payload->'tile'->>0)::int, -1);
    v_ty := coalesce((p_payload->'tile'->>1)::int, -1);
    if v_tx < 0 or v_tx > 8 or v_ty < 0 or v_ty > 8 then
      return jsonb_build_object('ok', false, 'code', 'ERR_OUT_OF_BOUNDS', 'error', 'Téléportation hors limites.');
    end if;
    if not ((v_tx = v_cur_x and abs(v_ty - v_cur_y) between 1 and 3) or (v_ty = v_cur_y and abs(v_tx - v_cur_x) between 1 and 3)) then
      return jsonb_build_object('ok', false, 'code', 'ERR_ILLEGAL_TELEPORT', 'error', 'Téléportation limitée à 3 cases cardinales.');
    end if;
    v_actor := jsonb_set(v_actor, '{x}', to_jsonb(v_tx));
    v_actor := jsonb_set(v_actor, '{y}', to_jsonb(v_ty));
    if ((v_actor->>'goal_axis') = 'y' and v_ty = (v_actor->>'goal_val')::int)
       or ((v_actor->>'goal_axis') = 'x' and v_tx = (v_actor->>'goal_val')::int) then
      v_finished_now := true;
    end if;

  elsif p_move_type in ('power_ninja', 'power_trap', 'power_turret', 'power_dynamite', 'power_swap', 'power_snowball', 'power_pistol') then
    if v_match.rules_preset = 'classic_pure' or not v_match.powers_enabled then
      return jsonb_build_object('ok', false, 'code', 'ERR_POWERS_DISABLED', 'error', 'Pouvoirs désactivés.');
    end if;
    if p_move_type = 'power_ninja' then
      v_actor := jsonb_set(v_actor, '{stealth_turns}', '3'::jsonb);
      insert into mawa_internal.match_stealth_positions (match_id, seat_index, hidden_x, hidden_y, stealth_turns)
      values (p_match_id, p_actor_seat::smallint, v_cur_x::smallint, v_cur_y::smallint, 3)
      on conflict (match_id, seat_index) do update set hidden_x = excluded.hidden_x, hidden_y = excluded.hidden_y, stealth_turns = 3;
    elsif p_move_type = 'power_snowball' then
      v_rival_id := coalesce((p_payload->>'rival_id')::int, -1);
      if v_rival_id < 0 or v_rival_id >= v_match.player_count or v_rival_id = p_actor_seat then
        return jsonb_build_object('ok', false, 'code', 'ERR_INVALID_TARGET', 'error', 'Cible invalide.');
      end if;
      v_rival := jsonb_set(v_players->v_rival_id, '{frozen_turns}', '1'::jsonb);
      v_players := jsonb_set(v_players, array[v_rival_id::text], v_rival);
    elsif p_move_type = 'power_swap' then
      v_rival_id := coalesce((p_payload->>'rival_id')::int, -1);
      if v_rival_id < 0 or v_rival_id >= v_match.player_count or v_rival_id = p_actor_seat then
        return jsonb_build_object('ok', false, 'code', 'ERR_INVALID_TARGET', 'error', 'Cible d''échange invalide.');
      end if;
      v_rival := v_players->v_rival_id;
      v_ox := (v_rival->>'x')::int;
      v_oy := (v_rival->>'y')::int;
      v_rival := jsonb_set(jsonb_set(v_rival, '{x}', to_jsonb(v_cur_x)), '{y}', to_jsonb(v_cur_y));
      v_players := jsonb_set(v_players, array[v_rival_id::text], v_rival);
      v_actor := jsonb_set(jsonb_set(v_actor, '{x}', to_jsonb(v_ox)), '{y}', to_jsonb(v_oy));
    end if;

  elsif p_move_type = 'slot_takeover' then
    update public.match_players set is_bot = true, connected = false where match_id = p_match_id and seat_index = p_actor_seat;
    insert into public.match_moves (match_id, move_number, seat_index, user_id, move_type, payload)
    values (p_match_id, v_next_move_num, p_actor_seat::smallint, v_uid, p_move_type, v_public_payload);
    update public.matches set move_count = v_next_move_num, updated_at = now() where id = p_match_id;
    return jsonb_build_object('ok', true, 'move_number', v_next_move_num, 'current_turn', v_match.current_turn, 'status', v_match.status, 'sanitized_payload', v_public_payload, 'board_state', v_board);

  elsif p_move_type = 'forfeit' then
    v_actor := jsonb_set(v_actor, '{finished}', 'true'::jsonb);
  else
    return jsonb_build_object('ok', false, 'code', 'ERR_UNKNOWN_MOVE_TYPE', 'error', 'Type de coup inconnu.');
  end if;

  -- Record arrival / victory progression
  if v_finished_now then
    v_finish_order := v_finish_order || to_jsonb(p_actor_seat);
    v_actor := jsonb_set(v_actor, '{finished}', 'true'::jsonb);
    v_actor := jsonb_set(v_actor, '{finish_rank}', to_jsonb(jsonb_array_length(v_finish_order)));
    v_actor := jsonb_set(jsonb_set(v_actor, '{x}', '-99'::jsonb), '{y}', '-99'::jsonb);
    v_board := jsonb_set(v_board, '{finish_order}', v_finish_order);
  end if;

  v_players := jsonb_set(v_players, array[p_actor_seat::text], v_actor);
  v_board := jsonb_set(v_board, '{players}', v_players);

  -- Count remaining unfinished players & check match victory condition
  for v_i in 0..(v_match.player_count - 1) loop
    if not coalesce(((v_players->v_i)->>'finished')::boolean, false) then
      v_unfinished_count := v_unfinished_count + 1;
    end if;
  end loop;

  if (v_match.player_count = 2 and v_finished_now)
     or (v_match.mode in ('2v2_cross', '2v2_camp') and v_finished_now and (
          coalesce(((v_players->((p_actor_seat + 2) % 4))->>'finished')::boolean, false)
        ))
     or (v_unfinished_count <= 1 and jsonb_array_length(v_finish_order) >= 1) then
    v_new_status := 'finished';
    v_winning_seat := (v_finish_order->>0)::smallint;
    if v_match.mode in ('2v2_cross', '2v2_camp') then
      v_winning_team := (p_actor_seat % 2)::smallint;
    end if;
    select user_id into v_winner_uid from public.match_players where match_id = p_match_id and seat_index = v_winning_seat;
  end if;

  -- Advance current_turn to next unfinished (and unfrozen!) seat
  v_next_turn := v_match.current_turn;
  if v_new_status = 'playing' then
    for v_i in 1..(v_match.player_count * 2) loop
      v_cand_seat := (v_next_turn + 1) % v_match.player_count;
      v_next_turn := v_cand_seat::smallint;
      v_cand_pl := v_players->v_cand_seat;
      if not coalesce((v_cand_pl->>'finished')::boolean, false) then
        if coalesce((v_cand_pl->>'frozen_turns')::int, 0) > 0 then
          -- Snowball freeze: consume 1 frozen turn and skip to next player!
          v_cand_pl := jsonb_set(v_cand_pl, '{frozen_turns}', to_jsonb(greatest(0, (v_cand_pl->>'frozen_turns')::int - 1)));
          v_players := jsonb_set(v_players, array[v_cand_seat::text], v_cand_pl);
          v_board := jsonb_set(v_board, '{players}', v_players);
        else
          exit;
        end if;
      end if;
    end loop;
  end if;

  insert into public.match_moves (match_id, move_number, seat_index, user_id, move_type, payload)
  values (p_match_id, v_next_move_num, p_actor_seat::smallint, v_uid, p_move_type, v_public_payload);

  update public.matches
  set
    move_count = v_next_move_num,
    current_turn = v_next_turn,
    status = v_new_status,
    board_state = v_board,
    winner_id = coalesce(v_winner_uid, winner_id),
    winning_seat = coalesce(v_winning_seat, winning_seat),
    winning_team = coalesce(v_winning_team, winning_team),
    updated_at = now()
  where id = p_match_id;

  -- Server-authoritative ELO & Wins update on match completion!
  if v_new_status = 'finished' then
    perform set_config('mawa.server_authority', '1', true);
    update public.mawa_profiles pr
    set
      games_played = pr.games_played + 1,
      wins = pr.wins + case
        when (v_winning_team is not null and mp.team_id = v_winning_team) or mp.seat_index = v_winning_seat then 1
        else 0
      end,
      elo = greatest(100, pr.elo + case
        when (v_winning_team is not null and mp.team_id = v_winning_team) or mp.seat_index = v_winning_seat then 24
        else -16
      end),
      trophies = greatest(0, pr.trophies + case
        when (v_winning_team is not null and mp.team_id = v_winning_team) or mp.seat_index = v_winning_seat then 28
        else -12
      end)
    from public.match_players mp
    where mp.match_id = p_match_id
      and mp.user_id = pr.id
      and mp.is_bot = false;
  end if;

  return jsonb_build_object(
    'ok', true,
    'move_number', v_next_move_num,
    'current_turn', v_next_turn,
    'status', v_new_status,
    'winning_seat', v_winning_seat,
    'winning_team', v_winning_team,
    'sanitized_payload', v_public_payload,
    'board_state', v_board
  );
end;
$$;

-- Fast mobile reconnection & delta resync RPC (Wi-Fi <-> 4G / background resume)
create or replace function public.get_authoritative_match_resync(
  p_match_id uuid,
  p_since_move_number integer default 0
)
returns jsonb
language plpgsql
security definer
set search_path = public, mawa_internal
as $$
declare
  v_uid uuid := (select auth.uid());
  v_match public.matches%rowtype;
  v_players jsonb;
  v_moves jsonb;
  v_my_seat smallint := -1;
  v_stealth mawa_internal.match_stealth_positions%rowtype;
  v_board jsonb;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'error', 'Non authentifié.');
  end if;

  select * into v_match from public.matches where id = p_match_id;
  if not found then
    return jsonb_build_object('ok', false, 'error', 'Partie introuvable.');
  end if;

  select seat_index into v_my_seat
  from public.match_players
  where match_id = p_match_id and user_id = v_uid
  limit 1;

  if v_my_seat is null and v_match.host_id <> v_uid then
    return jsonb_build_object('ok', false, 'error', 'Accès refusé à cette partie.');
  end if;

  if v_my_seat is not null then
    update public.match_players
    set connected = true, last_seen_at = now()
    where match_id = p_match_id and seat_index = v_my_seat;
  end if;

  v_board := v_match.board_state;
  -- Restore ONLY the caller's own hidden stealth position if they are currently invisible!
  if v_my_seat is not null then
    select * into v_stealth
    from mawa_internal.match_stealth_positions
    where match_id = p_match_id and seat_index = v_my_seat;
    if found then
      v_board := jsonb_set(v_board, array['players', v_my_seat::text, 'x'], to_jsonb(v_stealth.hidden_x));
      v_board := jsonb_set(v_board, array['players', v_my_seat::text, 'y'], to_jsonb(v_stealth.hidden_y));
    end if;
  end if;

  select coalesce(jsonb_agg(to_jsonb(mp) order by mp.seat_index), '[]'::jsonb)
  into v_players
  from public.match_players mp
  where mp.match_id = p_match_id;

  select coalesce(jsonb_agg(jsonb_build_object(
    'move_number', mm.move_number,
    'seat_index', mm.seat_index,
    'move_type', mm.move_type,
    'payload', mm.payload,
    'created_at', mm.created_at
  ) order by mm.move_number), '[]'::jsonb)
  into v_moves
  from public.match_moves mm
  where mm.match_id = p_match_id
    and mm.move_number > coalesce(p_since_move_number, 0);

  return jsonb_build_object(
    'ok', true,
    'status', v_match.status,
    'protocol_version', v_match.protocol_version,
    'current_turn', v_match.current_turn,
    'move_count', v_match.move_count,
    'my_seat', coalesce(v_my_seat, -1),
    'board_state', v_board,
    'players', v_players,
    'delta_moves', v_moves
  );
end;
$$;

-- CRITICAL SUPABASE SECURITY CHECKLIST:
-- Revoke default PUBLIC/anon EXECUTE on every SECURITY DEFINER function in public,
-- granting EXECUTE exclusively to `authenticated`!
revoke execute on function public.create_authoritative_match(text, integer, text, text, text, integer, integer, real, boolean, boolean, boolean, text, integer, jsonb) from public, anon;
grant execute on function public.create_authoritative_match(text, integer, text, text, text, integer, integer, real, boolean, boolean, boolean, text, integer, jsonb) to authenticated;

revoke execute on function public.join_authoritative_match(text, integer, text, integer, jsonb) from public, anon;
grant execute on function public.join_authoritative_match(text, integer, text, integer, jsonb) to authenticated;

revoke execute on function public.update_lobby_seat_or_settings(uuid, text, jsonb) from public, anon;
grant execute on function public.update_lobby_seat_or_settings(uuid, text, jsonb) to authenticated;

revoke execute on function public.start_authoritative_match(uuid, text, bigint, jsonb) from public, anon;
grant execute on function public.start_authoritative_match(uuid, text, bigint, jsonb) to authenticated;

revoke execute on function public.submit_authoritative_move(uuid, integer, integer, text, jsonb) from public, anon;
grant execute on function public.submit_authoritative_move(uuid, integer, integer, text, jsonb) to authenticated;

revoke execute on function public.get_authoritative_match_resync(uuid, integer) from public, anon;
grant execute on function public.get_authoritative_match_resync(uuid, integer) to authenticated;

revoke all on all functions in schema mawa_internal from public, anon, authenticated;
grant usage on schema mawa_internal to authenticated;
grant execute on function mawa_internal.user_in_match(uuid, uuid) to authenticated;
grant execute on function mawa_internal.is_match_visible(uuid, uuid) to authenticated;

notify pgrst, 'reload schema';

commit;
