export type NavSection =
  | 'overview'
  | 'errors'
  | 'analytics'
  | 'heatmaps'
  | 'performance'
  | 'players'
  | 'matches'
  | 'liveops';

export type DataMode = 'live' | 'sandbox';

export type TimeWindowHours = 1 | 6 | 24 | 168 | 720;

export type ErrorSeverity = 'fatal' | 'error' | 'warning' | 'info';
export type ErrorStatus = 'open' | 'investigating' | 'resolved' | 'ignored';
export type PlatformTag = 'desktop' | 'web' | 'android' | 'ios' | 'unknown';
export type EventCategory =
  | 'lifecycle'
  | 'gameplay'
  | 'progression'
  | 'economy'
  | 'multiplayer'
  | 'ui'
  | 'performance'
  | 'security';

export type HeatmapInteractionType =
  | 'click'
  | 'move'
  | 'wall_place'
  | 'trap_place'
  | 'power_target'
  | 'rage_click';

export interface AdminUserStatus {
  is_admin: boolean;
  role: 'owner' | 'admin' | 'analyst' | '';
  email: string;
  display_name: string;
  needs_bootstrap: boolean;
}

export type AuthGateState =
  | { status: 'loading' }
  | { status: 'unauthenticated'; error: string | null }
  | { status: 'needs_bootstrap'; email: string }
  | { status: 'forbidden'; email: string }
  | { status: 'authenticated'; admin: AdminUserStatus; mode: DataMode };

export interface DashboardKpis {
  ccu: number;
  dau: number;
  total_players: number;
  matches_window: number;
  live_matches: number;
  open_errors: number;
  fatal_errors: number;
  avg_fps: number;
  p95_ai_ms: number;
  crash_free_pct: number;
}

export interface PlatformStat {
  platform: PlatformTag;
  sessions: number;
  avg_fps: number;
}

export interface ArenaPopularity {
  arena_id: string;
  matches: number;
}

export interface TimeseriesBucket {
  bucket: string;
  events: number;
  errors: number;
  sessions: number;
}

export interface FunnelStep {
  step: string;
  users: number;
}

export interface DashboardOverview {
  window_hours: number;
  kpis: DashboardKpis;
  platforms: PlatformStat[];
  top_arenas: ArenaPopularity[];
  timeseries: TimeseriesBucket[];
  funnel: FunnelStep[];
}

export interface TelemetrySession {
  session_id: string;
  user_id: string | null;
  pseudo: string;
  platform: PlatformTag;
  os_name: string;
  app_version: string;
  gpu_adapter: string;
  gpu_driver: string;
  gpu_status: string;
  quality_tier: string;
  current_screen: string;
  current_arena: string;
  current_mode: string;
  league_step: number;
  league_label: string;
  fps_avg: number;
  fps_min: number;
  frame_time_ms: number;
  ai_turn_ms: number;
  memory_mb: number;
  ping_ms: number;
  is_active: boolean;
  started_at: string;
  last_heartbeat_at: string;
  ended_at: string | null;
}

export interface TelemetryEvent {
  id: number;
  session_id: string | null;
  user_id: string | null;
  pseudo: string;
  event_name: string;
  category: EventCategory;
  screen: string;
  arena_id: string;
  mode: string;
  platform: PlatformTag;
  league_step: number;
  duration_ms: number;
  value_num: number;
  properties: Record<string, unknown>;
  created_at: string;
}

export interface BreadcrumbItem {
  ts: number;
  cat: string;
  msg: string;
  data?: Record<string, unknown>;
}

export interface TelemetryError {
  id: number;
  fingerprint: string;
  severity: ErrorSeverity;
  error_type: string;
  message: string;
  stack_trace: string;
  breadcrumbs: BreadcrumbItem[];
  context: Record<string, unknown>;
  session_id: string | null;
  user_id: string | null;
  pseudo: string;
  platform: PlatformTag;
  app_version: string;
  screen: string;
  gpu_adapter: string;
  status: ErrorStatus;
  resolved_by: string | null;
  resolved_at: string | null;
  created_at: string;
}

export interface GroupedErrorIssue {
  fingerprint: string;
  severity: ErrorSeverity;
  error_type: string;
  message: string;
  status: ErrorStatus;
  occurrences: number;
  affected_users: number;
  platforms: PlatformTag[];
  first_seen: string;
  last_seen: string;
  latest_sample: TelemetryError;
}

export interface HeatmapPoint {
  id: number;
  session_id: string | null;
  user_id: string | null;
  surface: string;
  interaction_type: HeatmapInteractionType;
  nx: number;
  ny: number;
  grid_x: number | null;
  grid_y: number | null;
  element_id: string;
  arena_id: string;
  created_at: string;
}

export interface PlayerProfileRow {
  id: string;
  pseudo: string;
  username: string;
  avatar: string;
  elo: number;
  trophies: number;
  xp: number;
  mawa_coins: number;
  wins: number;
  games_played: number;
  global_step: number;
  league_label: string;
  season_races: number;
  season_points: number;
  legend_crowns: number;
  platform: string;
  app_version: string;
  is_banned: boolean;
  ban_reason: string;
  last_seen_at: string;
  updated_at: string;
}

export interface LiveMatchRow {
  id: string;
  room_code: string;
  status: 'waiting' | 'playing' | 'finished' | 'abandoned';
  mode: string;
  rules_preset: string;
  theme_id: string;
  protocol_version: number;
  player_count: number;
  current_turn: number;
  move_count: number;
  created_at: string;
  updated_at: string;
}

export interface LiveConfigRow {
  key: string;
  value: Record<string, unknown>;
  description: string;
  updated_by: string | null;
  updated_at: string;
}

export interface AuditLogRow {
  id: number;
  admin_id: string | null;
  admin_email: string;
  action: string;
  target_type: string;
  target_id: string;
  details: Record<string, unknown>;
  created_at: string;
}

export interface AdminMemberRow {
  user_id: string;
  email: string;
  display_name: string;
  role: 'owner' | 'admin' | 'analyst';
  created_at: string;
}

export interface AdminSnapshotBundle {
  overview: DashboardOverview;
  sessions: TelemetrySession[];
  events: TelemetryEvent[];
  errors: TelemetryError[];
  heatmaps: HeatmapPoint[];
  players: PlayerProfileRow[];
  matches: LiveMatchRow[];
  liveConfig: LiveConfigRow[];
  auditLogs: AuditLogRow[];
  admins: AdminMemberRow[];
  fetchedAt: string;
}

export interface ToastNotice {
  id: string;
  tone: 'info' | 'success' | 'warning' | 'error';
  message: string;
}
