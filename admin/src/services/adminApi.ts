import type { RealtimeChannel } from '@supabase/supabase-js';
import { supabase } from '../lib/supabase';
import type {
  AdminMemberRow,
  AdminSnapshotBundle,
  AdminUserStatus,
  AuditLogRow,
  DashboardOverview,
  ErrorStatus,
  HeatmapPoint,
  LiveConfigRow,
  LiveMatchRow,
  PlayerProfileRow,
  TelemetryError,
  TelemetryEvent,
  TelemetrySession,
  TimeWindowHours,
} from '../types/telemetry';

export async function checkAdminStatus(): Promise<AdminUserStatus> {
  const { data, error } = await supabase.rpc('get_mawa_admin_status');
  if (error) {
    throw new Error(error.message || 'Impossible de vérifier le rôle administrateur.');
  }
  const res = (data ?? {}) as Record<string, unknown>;
  return {
    is_admin: Boolean(res.is_admin),
    role: (String(res.role ?? '') as AdminUserStatus['role']) || '',
    email: String(res.email ?? ''),
    display_name: String(res.display_name ?? 'Admin'),
    needs_bootstrap: Boolean(res.needs_bootstrap),
  };
}

export async function claimFirstOwner(displayName: string): Promise<{ ok: boolean; error?: string }> {
  const { data, error } = await supabase.rpc('bootstrap_first_mawa_owner', {
    p_display_name: displayName.trim() || 'Propriétaire MAWA',
  });
  if (error) {
    return { ok: false, error: error.message };
  }
  const res = (data ?? {}) as Record<string, unknown>;
  return {
    ok: Boolean(res.ok),
    error: res.error ? String(res.error) : undefined,
  };
}

export async function fetchLiveAdminBundle(
  windowHours: TimeWindowHours,
): Promise<AdminSnapshotBundle> {
  const sinceIso = new Date(Date.now() - windowHours * 3_600_000).toISOString();

  const [
    overviewRes,
    sessionsRes,
    eventsRes,
    errorsRes,
    heatmapsRes,
    playersRes,
    matchesRes,
    configRes,
    auditRes,
    adminsRes,
  ] = await Promise.all([
    supabase.rpc('admin_get_dashboard_overview', { p_hours: windowHours }),
    supabase
      .from('mawa_telemetry_sessions')
      .select('*')
      .gte('last_heartbeat_at', sinceIso)
      .order('last_heartbeat_at', { ascending: false })
      .limit(100),
    supabase
      .from('mawa_telemetry_events')
      .select('*')
      .gte('created_at', sinceIso)
      .order('created_at', { ascending: false })
      .limit(200),
    supabase
      .from('mawa_telemetry_errors')
      .select('*')
      .order('created_at', { ascending: false })
      .limit(200),
    supabase
      .from('mawa_telemetry_heatmaps')
      .select('*')
      .gte('created_at', sinceIso)
      .order('created_at', { ascending: false })
      .limit(600),
    supabase
      .from('mawa_profiles')
      .select(
        'id, pseudo, username, avatar, elo, trophies, xp, mawa_coins, wins, games_played, global_step, league_label, season_races, season_points, legend_crowns, platform, app_version, is_banned, ban_reason, last_seen_at, updated_at',
      )
      .order('global_step', { ascending: false })
      .order('trophies', { ascending: false })
      .limit(200),
    supabase
      .from('matches')
      .select(
        'id, room_code, status, mode, rules_preset, theme_id, protocol_version, player_count, current_turn, move_count, created_at, updated_at',
      )
      .order('updated_at', { ascending: false })
      .limit(50),
    supabase.from('mawa_live_config').select('*').order('key', { ascending: true }),
    supabase
      .from('mawa_admin_audit_log')
      .select('*')
      .order('created_at', { ascending: false })
      .limit(100),
    supabase.from('mawa_admins').select('user_id, email, display_name, role, created_at'),
  ]);

  if (overviewRes.error) {
    throw new Error(`Erreur RPC overview : ${overviewRes.error.message}`);
  }
  const ovRaw = (overviewRes.data ?? {}) as Record<string, unknown>;
  if (ovRaw.ok === false) {
    throw new Error(String(ovRaw.error ?? 'Accès administrateur refusé.'));
  }

  const overview: DashboardOverview = {
    window_hours: Number(ovRaw.window_hours ?? windowHours),
    kpis: (ovRaw.kpis as DashboardOverview['kpis']) ?? {
      ccu: 0,
      dau: 0,
      total_players: 0,
      matches_window: 0,
      live_matches: 0,
      open_errors: 0,
      fatal_errors: 0,
      avg_fps: 60,
      p95_ai_ms: 0,
      crash_free_pct: 100,
    },
    platforms: (ovRaw.platforms as DashboardOverview['platforms']) ?? [],
    top_arenas: (ovRaw.top_arenas as DashboardOverview['top_arenas']) ?? [],
    timeseries: (ovRaw.timeseries as DashboardOverview['timeseries']) ?? [],
    funnel: (ovRaw.funnel as DashboardOverview['funnel']) ?? [],
  };

  return {
    overview,
    sessions: (sessionsRes.data ?? []) as TelemetrySession[],
    events: (eventsRes.data ?? []) as TelemetryEvent[],
    errors: (errorsRes.data ?? []) as TelemetryError[],
    heatmaps: (heatmapsRes.data ?? []) as HeatmapPoint[],
    players: (playersRes.data ?? []) as PlayerProfileRow[],
    matches: (matchesRes.data ?? []) as LiveMatchRow[],
    liveConfig: (configRes.data ?? []) as LiveConfigRow[],
    auditLogs: (auditRes.data ?? []) as AuditLogRow[],
    admins: (adminsRes.data ?? []) as AdminMemberRow[],
    fetchedAt: new Date().toISOString(),
  };
}

export async function updateErrorGroupStatus(
  fingerprint: string,
  status: ErrorStatus,
): Promise<{ ok: boolean; error?: string }> {
  const { data, error } = await supabase.rpc('admin_resolve_error_group', {
    p_fingerprint: fingerprint,
    p_status: status,
  });
  if (error) return { ok: false, error: error.message };
  const res = (data ?? {}) as Record<string, unknown>;
  return { ok: Boolean(res.ok), error: res.error ? String(res.error) : undefined };
}

export async function moderatePlayerBan(
  playerId: string,
  banned: boolean,
  reason: string,
): Promise<{ ok: boolean; error?: string }> {
  const { data, error } = await supabase.rpc('admin_set_player_ban', {
    p_player_id: playerId,
    p_banned: banned,
    p_reason: reason,
  });
  if (error) return { ok: false, error: error.message };
  const res = (data ?? {}) as Record<string, unknown>;
  return { ok: Boolean(res.ok), error: res.error ? String(res.error) : undefined };
}

export async function saveLiveConfig(
  key: string,
  value: Record<string, unknown>,
  description?: string,
): Promise<{ ok: boolean; error?: string }> {
  const { data, error } = await supabase.rpc('admin_set_live_config', {
    p_key: key,
    p_value: value,
    p_description: description ?? null,
  });
  if (error) return { ok: false, error: error.message };
  const res = (data ?? {}) as Record<string, unknown>;
  return { ok: Boolean(res.ok), error: res.error ? String(res.error) : undefined };
}

export function subscribeRealtimeTelemetry(onChange: (table: string) => void): RealtimeChannel {
  return supabase
    .channel('mawa-admin-live-stream')
    .on(
      'postgres_changes',
      { event: '*', schema: 'public', table: 'mawa_telemetry_sessions' },
      () => onChange('mawa_telemetry_sessions'),
    )
    .on(
      'postgres_changes',
      { event: 'INSERT', schema: 'public', table: 'mawa_telemetry_events' },
      () => onChange('mawa_telemetry_events'),
    )
    .on(
      'postgres_changes',
      { event: '*', schema: 'public', table: 'mawa_telemetry_errors' },
      () => onChange('mawa_telemetry_errors'),
    )
    .on(
      'postgres_changes',
      { event: '*', schema: 'public', table: 'matches' },
      () => onChange('matches'),
    )
    .on(
      'postgres_changes',
      { event: '*', schema: 'public', table: 'mawa_live_config' },
      () => onChange('mawa_live_config'),
    )
    .subscribe();
}
