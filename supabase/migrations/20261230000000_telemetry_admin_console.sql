-- =============================================================================
-- MAWA RIVALS — REAL-TIME TELEMETRY, OBSERVABILITY (SENTRY + MIXPANEL + HOTJAR
-- + GRAFANA) & SECURE ADMIN COMMAND CENTER SCHEMA
-- Migration: 20261230000000_telemetry_admin_console.sql
-- Strictly isolated on public.mawa_* tables (NEVER touches public.profiles!).
-- =============================================================================

begin;

-- 0. Extend public.mawa_profiles with Ascent ladder & moderation fields
alter table public.mawa_profiles
  add column if not exists global_step integer not null default 0 check (global_step >= 0),
  add column if not exists league_label text not null default 'Bronze 10',
  add column if not exists season_races smallint not null default 0 check (season_races between 0 and 10),
  add column if not exists season_points integer not null default 0 check (season_points >= 0),
  add column if not exists legend_crowns integer not null default 0 check (legend_crowns >= 0),
  add column if not exists platform text not null default 'desktop',
  add column if not exists app_version text not null default '1.0.0',
  add column if not exists is_banned boolean not null default false,
  add column if not exists ban_reason text not null default '',
  add column if not exists last_seen_at timestamptz not null default now();

create index if not exists idx_mawa_profiles_global_step_desc
  on public.mawa_profiles (global_step desc, season_points desc, trophies desc);
create index if not exists idx_mawa_profiles_last_seen_desc
  on public.mawa_profiles (last_seen_at desc);

-- Protect is_banned / ban_reason from client self-modification inside existing trigger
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
  new.last_seen_at := now();

  if current_setting('mawa.server_authority', true) is distinct from '1' then
    if tg_op = 'INSERT' then
      new.elo := 1000;
      new.games_played := 0;
      new.wins := 0;
      new.is_banned := false;
      new.ban_reason := '';
    elsif tg_op = 'UPDATE' then
      new.elo := old.elo;
      new.games_played := old.games_played;
      new.wins := old.wins;
      new.is_banned := old.is_banned;
      new.ban_reason := old.ban_reason;
    end if;
  end if;
  return new;
end;
$$;

-- -----------------------------------------------------------------------------
-- 1. PUBLIC.MAWA_ADMINS — Strict Owner / Admin / Analyst RBAC
-- -----------------------------------------------------------------------------
create table if not exists public.mawa_admins (
  user_id uuid primary key references auth.users(id) on delete cascade,
  email text not null unique,
  display_name text not null default 'Admin',
  role text not null default 'admin' check (role in ('owner', 'admin', 'analyst')),
  created_at timestamptz not null default now(),
  created_by uuid references auth.users(id) on delete set null
);

alter table public.mawa_admins enable row level security;
revoke all on public.mawa_admins from public, anon, authenticated;
grant select on public.mawa_admins to authenticated;

-- Internal non-recursive admin predicate (checks mawa_admins OR server-only app_metadata claim)
create or replace function mawa_internal.is_mawa_admin(p_uid uuid)
returns boolean
language sql
stable
security definer
set search_path = public, mawa_internal
as $$
  select
    p_uid is not null
    and (
      exists (select 1 from public.mawa_admins ma where ma.user_id = p_uid)
      or coalesce((auth.jwt() -> 'app_metadata' ->> 'mawa_role'), '') in ('owner', 'admin', 'analyst')
    );
$$;

create or replace function mawa_internal.is_mawa_owner(p_uid uuid)
returns boolean
language sql
stable
security definer
set search_path = public, mawa_internal
as $$
  select
    p_uid is not null
    and (
      exists (select 1 from public.mawa_admins ma where ma.user_id = p_uid and ma.role = 'owner')
      or coalesce((auth.jwt() -> 'app_metadata' ->> 'mawa_role'), '') = 'owner'
    );
$$;

drop policy if exists "mawa_admins_select_admins" on public.mawa_admins;
create policy "mawa_admins_select_admins"
  on public.mawa_admins
  for select
  to authenticated
  using (mawa_internal.is_mawa_admin((select auth.uid())));

-- -----------------------------------------------------------------------------
-- 2. PUBLIC.MAWA_TELEMETRY_SESSIONS — Real-Time CCU, FPS, GPU & System Metrics (Grafana)
-- -----------------------------------------------------------------------------
create table if not exists public.mawa_telemetry_sessions (
  session_id uuid primary key,
  user_id uuid references auth.users(id) on delete set null,
  pseudo text not null default 'Joueur',
  platform text not null default 'desktop' check (platform in ('desktop', 'web', 'android', 'ios', 'unknown')),
  os_name text not null default '',
  app_version text not null default '1.0.0',
  gpu_adapter text not null default 'Unknown',
  gpu_driver text not null default '',
  gpu_status text not null default 'HARDWARE_GPU_OK',
  quality_tier text not null default 'high',
  current_screen text not null default 'MainMenu',
  current_arena text not null default '',
  current_mode text not null default 'local',
  league_step integer not null default 0,
  league_label text not null default 'Bronze 10',
  fps_avg real not null default 60.0,
  fps_min real not null default 60.0,
  frame_time_ms real not null default 16.6,
  ai_turn_ms real not null default 0.0,
  memory_mb real not null default 0.0,
  ping_ms integer not null default 0,
  is_active boolean not null default true,
  started_at timestamptz not null default now(),
  last_heartbeat_at timestamptz not null default now(),
  ended_at timestamptz
);

create index if not exists idx_mawa_tel_sessions_active_hb
  on public.mawa_telemetry_sessions (is_active, last_heartbeat_at desc);
create index if not exists idx_mawa_tel_sessions_started
  on public.mawa_telemetry_sessions (started_at desc);
create index if not exists idx_mawa_tel_sessions_user
  on public.mawa_telemetry_sessions (user_id, last_heartbeat_at desc);

alter table public.mawa_telemetry_sessions enable row level security;
revoke all on public.mawa_telemetry_sessions from public, anon, authenticated;
grant select on public.mawa_telemetry_sessions to authenticated;

drop policy if exists "mawa_tel_sessions_admin_select" on public.mawa_telemetry_sessions;
create policy "mawa_tel_sessions_admin_select"
  on public.mawa_telemetry_sessions
  for select
  to authenticated
  using (mawa_internal.is_mawa_admin((select auth.uid())));

-- -----------------------------------------------------------------------------
-- 3. PUBLIC.MAWA_TELEMETRY_EVENTS — Product Analytics, Funnels & Economy (Mixpanel)
-- -----------------------------------------------------------------------------
create table if not exists public.mawa_telemetry_events (
  id bigint generated always as identity primary key,
  session_id uuid,
  user_id uuid references auth.users(id) on delete set null,
  pseudo text not null default 'Joueur',
  event_name text not null,
  category text not null default 'gameplay'
    check (category in ('lifecycle', 'gameplay', 'progression', 'economy', 'multiplayer', 'ui', 'performance', 'security')),
  screen text not null default '',
  arena_id text not null default '',
  mode text not null default '',
  platform text not null default 'desktop',
  league_step integer not null default 0,
  duration_ms integer not null default 0,
  value_num double precision not null default 0,
  properties jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index if not exists idx_mawa_tel_events_created_desc
  on public.mawa_telemetry_events (created_at desc);
create index if not exists idx_mawa_tel_events_name_created
  on public.mawa_telemetry_events (event_name, created_at desc);
create index if not exists idx_mawa_tel_events_user_created
  on public.mawa_telemetry_events (user_id, created_at desc);
create index if not exists idx_mawa_tel_events_cat_created
  on public.mawa_telemetry_events (category, created_at desc);

alter table public.mawa_telemetry_events enable row level security;
revoke all on public.mawa_telemetry_events from public, anon, authenticated;
grant select on public.mawa_telemetry_events to authenticated;

drop policy if exists "mawa_tel_events_admin_select" on public.mawa_telemetry_events;
create policy "mawa_tel_events_admin_select"
  on public.mawa_telemetry_events
  for select
  to authenticated
  using (mawa_internal.is_mawa_admin((select auth.uid())));

-- -----------------------------------------------------------------------------
-- 4. PUBLIC.MAWA_TELEMETRY_ERRORS — Crash, Script Error & Anomaly Tracker (Sentry)
-- -----------------------------------------------------------------------------
create table if not exists public.mawa_telemetry_errors (
  id bigint generated always as identity primary key,
  fingerprint text not null,
  severity text not null default 'error' check (severity in ('fatal', 'error', 'warning', 'info')),
  error_type text not null default 'runtime_error',
  message text not null,
  stack_trace text not null default '',
  breadcrumbs jsonb not null default '[]'::jsonb,
  context jsonb not null default '{}'::jsonb,
  session_id uuid,
  user_id uuid references auth.users(id) on delete set null,
  pseudo text not null default 'Joueur',
  platform text not null default 'desktop',
  app_version text not null default '1.0.0',
  screen text not null default '',
  gpu_adapter text not null default '',
  status text not null default 'open' check (status in ('open', 'investigating', 'resolved', 'ignored')),
  resolved_by uuid references auth.users(id) on delete set null,
  resolved_at timestamptz,
  created_at timestamptz not null default now()
);

create index if not exists idx_mawa_tel_errors_status_created
  on public.mawa_telemetry_errors (status, created_at desc);
create index if not exists idx_mawa_tel_errors_fingerprint_created
  on public.mawa_telemetry_errors (fingerprint, created_at desc);
create index if not exists idx_mawa_tel_errors_user
  on public.mawa_telemetry_errors (user_id, created_at desc);

alter table public.mawa_telemetry_errors enable row level security;
revoke all on public.mawa_telemetry_errors from public, anon, authenticated;
grant select, update on public.mawa_telemetry_errors to authenticated;

drop policy if exists "mawa_tel_errors_admin_select" on public.mawa_telemetry_errors;
create policy "mawa_tel_errors_admin_select"
  on public.mawa_telemetry_errors
  for select
  to authenticated
  using (mawa_internal.is_mawa_admin((select auth.uid())));

drop policy if exists "mawa_tel_errors_admin_update" on public.mawa_telemetry_errors;
create policy "mawa_tel_errors_admin_update"
  on public.mawa_telemetry_errors
  for update
  to authenticated
  using (mawa_internal.is_mawa_admin((select auth.uid())))
  with check (mawa_internal.is_mawa_admin((select auth.uid())));

-- -----------------------------------------------------------------------------
-- 5. PUBLIC.MAWA_TELEMETRY_HEATMAPS — 9x9 Board & UI Click / Rage-Click Maps (Hotjar)
-- -----------------------------------------------------------------------------
create table if not exists public.mawa_telemetry_heatmaps (
  id bigint generated always as identity primary key,
  session_id uuid,
  user_id uuid references auth.users(id) on delete set null,
  surface text not null default 'board_9x9',
  interaction_type text not null default 'click'
    check (interaction_type in ('click', 'move', 'wall_place', 'trap_place', 'power_target', 'rage_click')),
  nx real not null default 0.5 check (nx >= 0.0 and nx <= 1.0),
  ny real not null default 0.5 check (ny >= 0.0 and ny <= 1.0),
  grid_x smallint,
  grid_y smallint,
  element_id text not null default '',
  arena_id text not null default '',
  created_at timestamptz not null default now()
);

create index if not exists idx_mawa_tel_heatmaps_surface_created
  on public.mawa_telemetry_heatmaps (surface, interaction_type, created_at desc);

alter table public.mawa_telemetry_heatmaps enable row level security;
revoke all on public.mawa_telemetry_heatmaps from public, anon, authenticated;
grant select on public.mawa_telemetry_heatmaps to authenticated;

drop policy if exists "mawa_tel_heatmaps_admin_select" on public.mawa_telemetry_heatmaps;
create policy "mawa_tel_heatmaps_admin_select"
  on public.mawa_telemetry_heatmaps
  for select
  to authenticated
  using (mawa_internal.is_mawa_admin((select auth.uid())));

-- -----------------------------------------------------------------------------
-- 6. PUBLIC.MAWA_LIVE_CONFIG — Remote Live-Ops Flags, Banners & Kill Switches
-- -----------------------------------------------------------------------------
create table if not exists public.mawa_live_config (
  key text primary key,
  value jsonb not null default '{}'::jsonb,
  description text not null default '',
  updated_by uuid references auth.users(id) on delete set null,
  updated_at timestamptz not null default now()
);

alter table public.mawa_live_config enable row level security;
revoke all on public.mawa_live_config from public, anon, authenticated;
grant select on public.mawa_live_config to authenticated;
grant insert, update, delete on public.mawa_live_config to authenticated;

drop policy if exists "mawa_live_config_select_authenticated" on public.mawa_live_config;
create policy "mawa_live_config_select_authenticated"
  on public.mawa_live_config
  for select
  to authenticated
  using (true);

drop policy if exists "mawa_live_config_admin_write" on public.mawa_live_config;
create policy "mawa_live_config_admin_write"
  on public.mawa_live_config
  for all
  to authenticated
  using (mawa_internal.is_mawa_admin((select auth.uid())))
  with check (mawa_internal.is_mawa_admin((select auth.uid())));

-- Seed sensible defaults idempotently
insert into public.mawa_live_config (key, value, description)
values
  ('maintenance_banner', '{"enabled": false, "message": "", "severity": "info"}'::jsonb, 'Bannière globale affichée aux joueurs dans le menu principal.'),
  ('double_xp_event', '{"enabled": false, "multiplier": 2.0, "label": "Week-End Double XP"}'::jsonb, 'Active un multiplicateur XP / Coins sur toutes les courses.'),
  ('telemetry_settings', '{"enabled": true, "heartbeat_sec": 20, "heatmap_sample_rate": 1.0}'::jsonb, 'Contrôle dynamique du taux d''échantillonnage télémétrie client.'),
  ('matchmaking_rules', '{"min_protocol_version": 2, "allow_crossplay": true, "ranked_enabled": true}'::jsonb, 'Paramètres temps réel du multijoueur autoritaire cross-play.')
on conflict (key) do nothing;

-- -----------------------------------------------------------------------------
-- 7. PUBLIC.MAWA_ADMIN_AUDIT_LOG — Immutable Governance Trail
-- -----------------------------------------------------------------------------
create table if not exists public.mawa_admin_audit_log (
  id bigint generated always as identity primary key,
  admin_id uuid references auth.users(id) on delete set null,
  admin_email text not null default '',
  action text not null,
  target_type text not null default '',
  target_id text not null default '',
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index if not exists idx_mawa_audit_created_desc
  on public.mawa_admin_audit_log (created_at desc);

alter table public.mawa_admin_audit_log enable row level security;
revoke all on public.mawa_admin_audit_log from public, anon, authenticated;
grant select on public.mawa_admin_audit_log to authenticated;

drop policy if exists "mawa_audit_admin_select" on public.mawa_admin_audit_log;
create policy "mawa_audit_admin_select"
  on public.mawa_admin_audit_log
  for select
  to authenticated
  using (mawa_internal.is_mawa_admin((select auth.uid())));

-- =============================================================================
-- 8. SECURE RPCs — CLIENT BATCH INGESTION & ADMIN ANALYTICS / GOVERNANCE
-- =============================================================================

-- 8A. Batched Telemetry Ingestion RPC (callable by any authenticated game client!)
create or replace function public.ingest_mawa_telemetry(
  p_session jsonb default '{}'::jsonb,
  p_events jsonb default '[]'::jsonb,
  p_errors jsonb default '[]'::jsonb,
  p_heatmaps jsonb default '[]'::jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = public, mawa_internal
as $$
declare
  v_uid uuid := (select auth.uid());
  v_sid uuid;
  v_pseudo text;
  v_platform text;
  v_app_ver text;
  v_gpu text;
  v_ev jsonb;
  v_err jsonb;
  v_hm jsonb;
  v_ev_count int := 0;
  v_err_count int := 0;
  v_hm_count int := 0;
  v_cat text;
  v_sev text;
  v_itype text;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'error', 'ERR_UNAUTHENTICATED');
  end if;

  v_pseudo := left(coalesce(nullif(btrim(p_session->>'pseudo'), ''), 'Joueur'), 24);
  v_platform := coalesce(nullif(p_session->>'platform', ''), 'desktop');
  if v_platform not in ('desktop', 'web', 'android', 'ios', 'unknown') then
    v_platform := 'unknown';
  end if;
  v_app_ver := left(coalesce(nullif(p_session->>'app_version', ''), '1.0.0'), 32);
  v_gpu := left(coalesce(nullif(p_session->>'gpu_adapter', ''), 'Unknown'), 120);

  if p_session is not null and (p_session->>'session_id') ~* '^[0-9a-f-]{36}$' then
    v_sid := (p_session->>'session_id')::uuid;
    insert into public.mawa_telemetry_sessions (
      session_id, user_id, pseudo, platform, os_name, app_version,
      gpu_adapter, gpu_driver, gpu_status, quality_tier,
      current_screen, current_arena, current_mode,
      league_step, league_label,
      fps_avg, fps_min, frame_time_ms, ai_turn_ms, memory_mb, ping_ms,
      is_active, last_heartbeat_at, ended_at
    )
    values (
      v_sid, v_uid, v_pseudo, v_platform,
      left(coalesce(p_session->>'os_name', ''), 48),
      v_app_ver, v_gpu,
      left(coalesce(p_session->>'gpu_driver', ''), 48),
      left(coalesce(p_session->>'gpu_status', 'HARDWARE_GPU_OK'), 32),
      left(coalesce(p_session->>'quality_tier', 'high'), 24),
      left(coalesce(p_session->>'current_screen', 'MainMenu'), 48),
      left(coalesce(p_session->>'current_arena', ''), 48),
      left(coalesce(p_session->>'current_mode', 'local'), 24),
      greatest(0, coalesce((p_session->>'league_step')::int, 0)),
      left(coalesce(p_session->>'league_label', 'Bronze 10'), 40),
      greatest(0.0, least(360.0, coalesce((p_session->>'fps_avg')::real, 60.0))),
      greatest(0.0, least(360.0, coalesce((p_session->>'fps_min')::real, 60.0))),
      greatest(0.0, least(1000.0, coalesce((p_session->>'frame_time_ms')::real, 16.6))),
      greatest(0.0, least(5000.0, coalesce((p_session->>'ai_turn_ms')::real, 0.0))),
      greatest(0.0, least(32768.0, coalesce((p_session->>'memory_mb')::real, 0.0))),
      greatest(0, least(9999, coalesce((p_session->>'ping_ms')::int, 0))),
      coalesce((p_session->>'is_active')::boolean, true),
      now(),
      case when coalesce((p_session->>'is_active')::boolean, true) = false then now() else null end
    )
    on conflict (session_id) do update set
      user_id = v_uid,
      pseudo = excluded.pseudo,
      current_screen = excluded.current_screen,
      current_arena = excluded.current_arena,
      current_mode = excluded.current_mode,
      league_step = excluded.league_step,
      league_label = excluded.league_label,
      fps_avg = excluded.fps_avg,
      fps_min = least(mawa_telemetry_sessions.fps_min, excluded.fps_min),
      frame_time_ms = excluded.frame_time_ms,
      ai_turn_ms = case when excluded.ai_turn_ms > 0 then excluded.ai_turn_ms else mawa_telemetry_sessions.ai_turn_ms end,
      memory_mb = excluded.memory_mb,
      ping_ms = excluded.ping_ms,
      is_active = excluded.is_active,
      last_heartbeat_at = now(),
      ended_at = case when excluded.is_active = false then now() else null end;

    -- Keep mawa_profiles ascent snapshot fresh
    update public.mawa_profiles
    set
      global_step = greatest(global_step, greatest(0, coalesce((p_session->>'league_step')::int, 0))),
      league_label = left(coalesce(nullif(p_session->>'league_label', ''), league_label), 40),
      platform = v_platform,
      app_version = v_app_ver,
      last_seen_at = now()
    where id = v_uid;
  end if;

  -- Ingest up to 40 events per batch (abuse-proof cap)
  if jsonb_typeof(p_events) = 'array' then
    for v_ev in select value from jsonb_array_elements(p_events) limit 40 loop
      v_cat := coalesce(v_ev->>'category', 'gameplay');
      if v_cat not in ('lifecycle', 'gameplay', 'progression', 'economy', 'multiplayer', 'ui', 'performance', 'security') then
        v_cat := 'gameplay';
      end if;
      insert into public.mawa_telemetry_events (
        session_id, user_id, pseudo, event_name, category,
        screen, arena_id, mode, platform, league_step,
        duration_ms, value_num, properties
      )
      values (
        v_sid, v_uid, v_pseudo,
        left(coalesce(nullif(v_ev->>'event_name', ''), 'unknown_event'), 64),
        v_cat,
        left(coalesce(v_ev->>'screen', ''), 48),
        left(coalesce(v_ev->>'arena_id', ''), 48),
        left(coalesce(v_ev->>'mode', ''), 24),
        v_platform,
        greatest(0, coalesce((v_ev->>'league_step')::int, 0)),
        greatest(0, least(3600000, coalesce((v_ev->>'duration_ms')::int, 0))),
        coalesce((v_ev->>'value_num')::double precision, 0),
        coalesce(v_ev->'properties', '{}'::jsonb)
      );
      v_ev_count := v_ev_count + 1;
    end loop;
  end if;

  -- Ingest up to 15 error reports per batch
  if jsonb_typeof(p_errors) = 'array' then
    for v_err in select value from jsonb_array_elements(p_errors) limit 15 loop
      v_sev := coalesce(v_err->>'severity', 'error');
      if v_sev not in ('fatal', 'error', 'warning', 'info') then
        v_sev := 'error';
      end if;
      insert into public.mawa_telemetry_errors (
        fingerprint, severity, error_type, message, stack_trace,
        breadcrumbs, context, session_id, user_id, pseudo,
        platform, app_version, screen, gpu_adapter
      )
      values (
        left(coalesce(nullif(v_err->>'fingerprint', ''), md5(coalesce(v_err->>'error_type', '') || ':' || left(coalesce(v_err->>'message', ''), 120))), 64),
        v_sev,
        left(coalesce(nullif(v_err->>'error_type', ''), 'runtime_error'), 48),
        left(coalesce(nullif(v_err->>'message', ''), 'Unknown error'), 500),
        left(coalesce(v_err->>'stack_trace', ''), 4000),
        coalesce(v_err->'breadcrumbs', '[]'::jsonb),
        coalesce(v_err->'context', '{}'::jsonb),
        v_sid, v_uid, v_pseudo, v_platform, v_app_ver,
        left(coalesce(v_err->>'screen', ''), 48),
        v_gpu
      );
      v_err_count := v_err_count + 1;
    end loop;
  end if;

  -- Ingest up to 60 heatmap points per batch
  if jsonb_typeof(p_heatmaps) = 'array' then
    for v_hm in select value from jsonb_array_elements(p_heatmaps) limit 60 loop
      v_itype := coalesce(v_hm->>'interaction_type', 'click');
      if v_itype not in ('click', 'move', 'wall_place', 'trap_place', 'power_target', 'rage_click') then
        v_itype := 'click';
      end if;
      insert into public.mawa_telemetry_heatmaps (
        session_id, user_id, surface, interaction_type,
        nx, ny, grid_x, grid_y, element_id, arena_id
      )
      values (
        v_sid, v_uid,
        left(coalesce(nullif(v_hm->>'surface', ''), 'board_9x9'), 40),
        v_itype,
        greatest(0.0, least(1.0, coalesce((v_hm->>'nx')::real, 0.5))),
        greatest(0.0, least(1.0, coalesce((v_hm->>'ny')::real, 0.5))),
        case when v_hm ? 'grid_x' and (v_hm->>'grid_x') ~ '^-?[0-9]+$' then (v_hm->>'grid_x')::smallint else null end,
        case when v_hm ? 'grid_y' and (v_hm->>'grid_y') ~ '^-?[0-9]+$' then (v_hm->>'grid_y')::smallint else null end,
        left(coalesce(v_hm->>'element_id', ''), 64),
        left(coalesce(v_hm->>'arena_id', ''), 48)
      );
      v_hm_count := v_hm_count + 1;
    end loop;
  end if;

  return jsonb_build_object(
    'ok', true,
    'ingested_events', v_ev_count,
    'ingested_errors', v_err_count,
    'ingested_heatmaps', v_hm_count
  );
end;
$$;

revoke all on function public.ingest_mawa_telemetry(jsonb, jsonb, jsonb, jsonb) from public, anon;
grant execute on function public.ingest_mawa_telemetry(jsonb, jsonb, jsonb, jsonb) to authenticated;

-- 8B. One-Time Owner Bootstrap RPC (ONLY succeeds if mawa_admins has ZERO rows!)
create or replace function public.bootstrap_first_mawa_owner(p_display_name text default 'Propriétaire MAWA')
returns jsonb
language plpgsql
security definer
set search_path = public, mawa_internal
as $$
declare
  v_uid uuid := (select auth.uid());
  v_email text := coalesce(auth.jwt() ->> 'email', '');
  v_cnt int;
begin
  if v_uid is null or v_email = '' then
    return jsonb_build_object('ok', false, 'error', 'Connecte-toi avec un compte Email/Mot de passe réel.');
  end if;

  lock table public.mawa_admins in share row exclusive mode;
  select count(*) into v_cnt from public.mawa_admins;

  if v_cnt > 0 then
    if exists (select 1 from public.mawa_admins where user_id = v_uid) then
      return jsonb_build_object('ok', true, 'already_admin', true);
    end if;
    return jsonb_build_object('ok', false, 'error', 'Un propriétaire existe déjà. Demande-lui une invitation admin.');
  end if;

  insert into public.mawa_admins (user_id, email, display_name, role, created_by)
  values (v_uid, lower(v_email), left(coalesce(nullif(btrim(p_display_name), ''), 'Propriétaire MAWA'), 40), 'owner', v_uid);

  insert into public.mawa_admin_audit_log (admin_id, admin_email, action, target_type, target_id, details)
  values (v_uid, lower(v_email), 'owner_bootstrapped', 'admin', v_uid::text, jsonb_build_object('email', lower(v_email)));

  return jsonb_build_object('ok', true, 'role', 'owner', 'email', lower(v_email));
end;
$$;

revoke all on function public.bootstrap_first_mawa_owner(text) from public, anon;
grant execute on function public.bootstrap_first_mawa_owner(text) to authenticated;

-- 8C. Check Current Admin Status RPC (also reports whether bootstrap is available)
create or replace function public.get_mawa_admin_status()
returns jsonb
language plpgsql
security definer
set search_path = public, mawa_internal
as $$
declare
  v_uid uuid := (select auth.uid());
  v_row public.mawa_admins%rowtype;
  v_total int;
begin
  if v_uid is null then
    return jsonb_build_object('ok', false, 'is_admin', false, 'needs_bootstrap', false);
  end if;

  select count(*) into v_total from public.mawa_admins;
  select * into v_row from public.mawa_admins where user_id = v_uid;

  if found then
    return jsonb_build_object(
      'ok', true,
      'is_admin', true,
      'role', v_row.role,
      'email', v_row.email,
      'display_name', v_row.display_name,
      'needs_bootstrap', false
    );
  end if;

  return jsonb_build_object(
    'ok', true,
    'is_admin', mawa_internal.is_mawa_admin(v_uid),
    'role', coalesce(auth.jwt() -> 'app_metadata' ->> 'mawa_role', ''),
    'email', coalesce(auth.jwt() ->> 'email', ''),
    'needs_bootstrap', (v_total = 0)
  );
end;
$$;

revoke all on function public.get_mawa_admin_status() from public, anon;
grant execute on function public.get_mawa_admin_status() to authenticated;

-- 8D. Admin Dashboard Overview Aggregation RPC (Grafana + Mixpanel KPIs in 1 query!)
create or replace function public.admin_get_dashboard_overview(p_hours integer default 24)
returns jsonb
language plpgsql
security definer
set search_path = public, mawa_internal
as $$
declare
  v_uid uuid := (select auth.uid());
  v_h int := greatest(1, least(720, coalesce(p_hours, 24)));
  v_since timestamptz := now() - make_interval(hours => v_h);
  v_ccu int := 0;
  v_dau int := 0;
  v_total_players int := 0;
  v_matches_window int := 0;
  v_live_matches int := 0;
  v_open_errors int := 0;
  v_fatal_errors int := 0;
  v_avg_fps real := 60.0;
  v_p95_ai_ms real := 0.0;
  v_crash_free_pct real := 100.0;
  v_platforms jsonb := '[]'::jsonb;
  v_arenas jsonb := '[]'::jsonb;
  v_timeseries jsonb := '[]'::jsonb;
  v_funnel jsonb := '[]'::jsonb;
begin
  if not mawa_internal.is_mawa_admin(v_uid) then
    return jsonb_build_object('ok', false, 'error', 'ERR_FORBIDDEN');
  end if;

  select count(*) into v_ccu
  from public.mawa_telemetry_sessions
  where is_active = true and last_heartbeat_at >= now() - interval '90 seconds';

  select count(distinct user_id) into v_dau
  from public.mawa_telemetry_sessions
  where last_heartbeat_at >= v_since and user_id is not null;

  select count(*) into v_total_players from public.mawa_profiles;

  select count(*) into v_matches_window
  from public.mawa_telemetry_events
  where event_name in ('match_start', 'match_end') and created_at >= v_since;

  select count(*) into v_live_matches
  from public.matches
  where status in ('waiting', 'playing') and expires_at > now();

  select
    count(*) filter (where status in ('open', 'investigating')),
    count(*) filter (where status in ('open', 'investigating') and severity = 'fatal')
  into v_open_errors, v_fatal_errors
  from public.mawa_telemetry_errors
  where created_at >= v_since;

  select
    coalesce(avg(fps_avg), 60.0)::real,
    coalesce(percentile_cont(0.95) within group (order by ai_turn_ms) filter (where ai_turn_ms > 0), 0.0)::real
  into v_avg_fps, v_p95_ai_ms
  from public.mawa_telemetry_sessions
  where last_heartbeat_at >= v_since;

  -- Crash-free session ratio
  with s as (
    select count(*) as total_s from public.mawa_telemetry_sessions where started_at >= v_since
  ),
  e as (
    select count(distinct session_id) as err_s
    from public.mawa_telemetry_errors
    where created_at >= v_since and severity in ('fatal', 'error') and session_id is not null
  )
  select case when s.total_s > 0 then greatest(0.0, (1.0 - (e.err_s::real / s.total_s::real)) * 100.0) else 100.0 end
  into v_crash_free_pct
  from s, e;

  select coalesce(jsonb_agg(jsonb_build_object('platform', platform, 'sessions', cnt, 'avg_fps', round(afps::numeric, 1))), '[]'::jsonb)
  into v_platforms
  from (
    select platform, count(*) as cnt, avg(fps_avg) as afps
    from public.mawa_telemetry_sessions
    where last_heartbeat_at >= v_since
    group by platform
    order by cnt desc
  ) p;

  select coalesce(jsonb_agg(jsonb_build_object('arena_id', arena_id, 'matches', cnt)), '[]'::jsonb)
  into v_arenas
  from (
    select arena_id, count(*) as cnt
    from public.mawa_telemetry_events
    where event_name = 'match_start' and arena_id <> '' and created_at >= v_since
    group by arena_id
    order by cnt desc
    limit 10
  ) a;

  select coalesce(jsonb_agg(jsonb_build_object(
    'bucket', to_char(bucket, 'HH24:MI'),
    'events', ev_cnt,
    'errors', err_cnt,
    'sessions', ses_cnt
  ) order by bucket), '[]'::jsonb)
  into v_timeseries
  from (
    select
      date_trunc('hour', gs) as bucket,
      (select count(*) from public.mawa_telemetry_events ev where ev.created_at >= gs and ev.created_at < gs + interval '1 hour') as ev_cnt,
      (select count(*) from public.mawa_telemetry_errors er where er.created_at >= gs and er.created_at < gs + interval '1 hour') as err_cnt,
      (select count(*) from public.mawa_telemetry_sessions se where se.last_heartbeat_at >= gs and se.last_heartbeat_at < gs + interval '1 hour') as ses_cnt
    from generate_series(date_trunc('hour', now() - interval '11 hours'), date_trunc('hour', now()), interval '1 hour') gs
  ) ts;

  select jsonb_build_array(
    jsonb_build_object('step', 'Lancement App', 'users', (select count(distinct user_id) from public.mawa_telemetry_events where event_name = 'app_launch' and created_at >= v_since)),
    jsonb_build_object('step', 'Match Lancé', 'users', (select count(distinct user_id) from public.mawa_telemetry_events where event_name = 'match_start' and created_at >= v_since)),
    jsonb_build_object('step', 'Match Terminé', 'users', (select count(distinct user_id) from public.mawa_telemetry_events where event_name = 'match_end' and created_at >= v_since)),
    jsonb_build_object('step', 'Promotion Ligue', 'users', (select count(distinct user_id) from public.mawa_telemetry_events where event_name = 'league_promoted' and created_at >= v_since)),
    jsonb_build_object('step', 'Salon En Ligne', 'users', (select count(distinct user_id) from public.mawa_telemetry_events where event_name in ('salon_created', 'salon_joined') and created_at >= v_since))
  ) into v_funnel;

  return jsonb_build_object(
    'ok', true,
    'window_hours', v_h,
    'kpis', jsonb_build_object(
      'ccu', v_ccu,
      'dau', v_dau,
      'total_players', v_total_players,
      'matches_window', v_matches_window,
      'live_matches', v_live_matches,
      'open_errors', v_open_errors,
      'fatal_errors', v_fatal_errors,
      'avg_fps', round(v_avg_fps::numeric, 1),
      'p95_ai_ms', round(v_p95_ai_ms::numeric, 2),
      'crash_free_pct', round(v_crash_free_pct::numeric, 2)
    ),
    'platforms', v_platforms,
    'top_arenas', v_arenas,
    'timeseries', v_timeseries,
    'funnel', v_funnel
  );
end;
$$;

revoke all on function public.admin_get_dashboard_overview(integer) from public, anon;
grant execute on function public.admin_get_dashboard_overview(integer) to authenticated;

-- 8E. Admin Resolve Error Group (Sentry Workflow + Audit Trail)
create or replace function public.admin_resolve_error_group(
  p_fingerprint text,
  p_status text
)
returns jsonb
language plpgsql
security definer
set search_path = public, mawa_internal
as $$
declare
  v_uid uuid := (select auth.uid());
  v_email text := coalesce(auth.jwt() ->> 'email', '');
  v_updated int;
begin
  if not mawa_internal.is_mawa_admin(v_uid) then
    return jsonb_build_object('ok', false, 'error', 'ERR_FORBIDDEN');
  end if;
  if p_status not in ('open', 'investigating', 'resolved', 'ignored') then
    return jsonb_build_object('ok', false, 'error', 'Statut invalide.');
  end if;

  update public.mawa_telemetry_errors
  set
    status = p_status,
    resolved_by = case when p_status in ('resolved', 'ignored') then v_uid else null end,
    resolved_at = case when p_status in ('resolved', 'ignored') then now() else null end
  where fingerprint = p_fingerprint;

  get diagnostics v_updated = row_count;

  insert into public.mawa_admin_audit_log (admin_id, admin_email, action, target_type, target_id, details)
  values (v_uid, v_email, 'error_status_changed', 'error_group', p_fingerprint, jsonb_build_object('status', p_status, 'rows_affected', v_updated));

  return jsonb_build_object('ok', true, 'updated', v_updated, 'status', p_status);
end;
$$;

revoke all on function public.admin_resolve_error_group(text, text) from public, anon;
grant execute on function public.admin_resolve_error_group(text, text) to authenticated;

-- 8F. Admin Moderate Player (Ban / Unban + Audit Trail)
create or replace function public.admin_set_player_ban(
  p_player_id uuid,
  p_banned boolean,
  p_reason text default ''
)
returns jsonb
language plpgsql
security definer
set search_path = public, mawa_internal
as $$
declare
  v_uid uuid := (select auth.uid());
  v_email text := coalesce(auth.jwt() ->> 'email', '');
begin
  if not mawa_internal.is_mawa_admin(v_uid) then
    return jsonb_build_object('ok', false, 'error', 'ERR_FORBIDDEN');
  end if;

  perform set_config('mawa.server_authority', '1', true);
  update public.mawa_profiles
  set
    is_banned = p_banned,
    ban_reason = case when p_banned then left(coalesce(p_reason, ''), 200) else '' end
  where id = p_player_id;

  insert into public.mawa_admin_audit_log (admin_id, admin_email, action, target_type, target_id, details)
  values (v_uid, v_email, case when p_banned then 'player_banned' else 'player_unbanned' end, 'player', p_player_id::text, jsonb_build_object('reason', left(coalesce(p_reason, ''), 200)));

  return jsonb_build_object('ok', true, 'player_id', p_player_id, 'is_banned', p_banned);
end;
$$;

revoke all on function public.admin_set_player_ban(uuid, boolean, text) from public, anon;
grant execute on function public.admin_set_player_ban(uuid, boolean, text) to authenticated;

-- 8G. Admin Upsert Live-Ops Config + Audit Trail
create or replace function public.admin_set_live_config(
  p_key text,
  p_value jsonb,
  p_description text default null
)
returns jsonb
language plpgsql
security definer
set search_path = public, mawa_internal
as $$
declare
  v_uid uuid := (select auth.uid());
  v_email text := coalesce(auth.jwt() ->> 'email', '');
begin
  if not mawa_internal.is_mawa_admin(v_uid) then
    return jsonb_build_object('ok', false, 'error', 'ERR_FORBIDDEN');
  end if;

  insert into public.mawa_live_config (key, value, description, updated_by, updated_at)
  values (p_key, p_value, coalesce(p_description, ''), v_uid, now())
  on conflict (key) do update set
    value = excluded.value,
    description = coalesce(nullif(excluded.description, ''), mawa_live_config.description),
    updated_by = v_uid,
    updated_at = now();

  insert into public.mawa_admin_audit_log (admin_id, admin_email, action, target_type, target_id, details)
  values (v_uid, v_email, 'live_config_updated', 'live_config', p_key, jsonb_build_object('value', p_value));

  return jsonb_build_object('ok', true, 'key', p_key);
end;
$$;

revoke all on function public.admin_set_live_config(text, jsonb, text) from public, anon;
grant execute on function public.admin_set_live_config(text, jsonb, text) to authenticated;

-- 8H. Enable Supabase Realtime on live observability tables idempotently
do $$
declare
  v_tbl text;
begin
  foreach v_tbl in array array[
    'mawa_telemetry_sessions',
    'mawa_telemetry_events',
    'mawa_telemetry_errors',
    'mawa_live_config',
    'matches'
  ] loop
    if not exists (
      select 1
      from pg_publication_tables
      where pubname = 'supabase_realtime'
        and schemaname = 'public'
        and tablename = v_tbl
    ) then
      execute format('alter publication supabase_realtime add table public.%I', v_tbl);
    end if;
  end loop;
end;
$$;

commit;
