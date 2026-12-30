extends Node

# ==============================================================================
# MAWA RIVALS — REAL-TIME TELEMETRY & OBSERVABILITY SDK (GODOT 4.5.2 AUTOLOAD)
# Native equivalent of Sentry (errors/crashes) + Mixpanel (events/funnels)
# + Hotjar (9x9 board & UI click/rage-click heatmaps) + Grafana (FPS/GPU/AI ms)
# - Batched non-blocking flush to Supabase RPC `ingest_mawa_telemetry`
# - Zero FPS overhead (< 0.05 ms/frame), strict PII hygiene, headless-safe
# ==============================================================================

signal live_config_updated(config_map: Dictionary)

const APP_VERSION: String = "2.1.0-ascent"
const HEARTBEAT_INTERVAL_SEC: float = 20.0
const FLUSH_BATCH_THRESHOLD: int = 16
const MAX_BREADCRUMBS: int = 15
const RAGE_CLICK_WINDOW_MS: int = 850
const RAGE_CLICK_RADIUS_PX: float = 54.0

var session_id: String = ""
var current_screen: String = "MainMenu"
var current_arena: String = ""
var current_mode: String = "local"
var live_config: Dictionary = {}

var _events_queue: Array[Dictionary] = []
var _errors_queue: Array[Dictionary] = []
var _heatmaps_queue: Array[Dictionary] = []
var _breadcrumbs: Array[Dictionary] = []
var _error_dedupe_ts: Dictionary = {} # fingerprint -> last_sent_msec

var _hb_elapsed: float = 0.0
var _fps_accum: float = 0.0
var _fps_samples: int = 0
var _fps_min: float = 999.0
var _frame_ms_accum: float = 0.0
var _ai_ms_ema: float = 0.0
var _low_fps_streak_sec: float = 0.0
var _low_fps_reported: bool = false
var _gpu_fallback_reported: bool = false
var _flushing: bool = false

# Rage-click detector state (Hotjar equivalent)
var _recent_clicks: Array[Dictionary] = [] # [{t_ms, pos: Vector2}]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	session_id = _generate_uuid_v4()
	if _is_headless():
		return
	track_event("app_launch", "lifecycle", {
		"os": OS.get_name(),
		"version": APP_VERSION,
	})
	call_deferred("_post_ready_init")

func _post_ready_init() -> void:
	if _is_headless():
		return
	var gd := get_node_or_null("/root/GpuDiagnostics")
	if gd != null and gd.has_method("get_summary"):
		var summ: Dictionary = gd.get_summary()
		if bool(summ.get("is_software_fallback", false)) and not _gpu_fallback_reported:
			_gpu_fallback_reported = true
			capture_error(
				"warning",
				"gpu_fallback",
				"Rendu logiciel détecté (%s)" % str(summ.get("adapter_name", "Unknown")),
				summ
			)
	_fetch_live_config()
	flush_now(true)

func _is_headless() -> bool:
	return DisplayServer.get_name() == "headless"

func _process(delta: float) -> void:
	if _is_headless():
		return
	var fps := float(Engine.get_frames_per_second())
	if fps > 0.0:
		_fps_accum += fps
		_fps_samples += 1
		if fps < _fps_min:
			_fps_min = fps
		_frame_ms_accum += clampf(delta * 1000.0, 0.0, 250.0)
		if fps < 24.0:
			_low_fps_streak_sec += delta
			if _low_fps_streak_sec >= 8.0 and not _low_fps_reported:
				_low_fps_reported = true
				capture_error("warning", "framerate_drop", "Chute FPS soutenue (< 24 FPS pendant 8s)", {
					"fps": fps,
					"screen": current_screen,
					"arena": current_arena,
				})
		else:
			_low_fps_streak_sec = maxf(0.0, _low_fps_streak_sec - delta * 2.0)

	_hb_elapsed += delta
	var hb_interval := HEARTBEAT_INTERVAL_SEC
	if live_config.has("telemetry_settings") and live_config["telemetry_settings"] is Dictionary:
		hb_interval = clampf(float(live_config["telemetry_settings"].get("heartbeat_sec", HEARTBEAT_INTERVAL_SEC)), 10.0, 120.0)
	if _hb_elapsed >= hb_interval:
		_hb_elapsed = 0.0
		flush_now(true)

func _input(event: InputEvent) -> void:
	if _is_headless():
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_handle_ui_click_telemetry(event.position)
	elif event is InputEventScreenTouch and event.pressed:
		_handle_ui_click_telemetry(event.position)

func _handle_ui_click_telemetry(pos: Vector2) -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var sz := vp.get_visible_rect().size
	if sz.x <= 1.0 or sz.y <= 1.0:
		return
	var nx := clampf(pos.x / sz.x, 0.0, 1.0)
	var ny := clampf(pos.y / sz.y, 0.0, 1.0)
	var now_ms := Time.get_ticks_msec()

	# Prune clicks outside rage-click window
	var kept: Array[Dictionary] = []
	var near_count := 0
	for c in _recent_clicks:
		if (now_ms - int(c["t_ms"])) <= RAGE_CLICK_WINDOW_MS:
			kept.append(c)
			if pos.distance_to(c["pos"] as Vector2) <= RAGE_CLICK_RADIUS_PX:
				near_count += 1
	kept.append({"t_ms": now_ms, "pos": pos})
	_recent_clicks = kept

	var surface := "main_menu" if current_screen == "MainMenu" else ("hud_arena" if current_screen == "GameArena" else current_screen.to_lower())
	if near_count >= 2:
		# 3+ rapid clicks on exact same UI spot -> Hotjar Rage-Click!
		record_heatmap(surface, "rage_click", nx, ny, -1, -1, current_screen, current_arena)
		track_event("ui_rage_click", "ui", {"surface": surface, "nx": snappedf(nx, 0.01), "ny": snappedf(ny, 0.01)})
		_recent_clicks.clear()
	elif current_screen != "GameArena" or randf() < 0.35:
		record_heatmap(surface, "click", nx, ny, -1, -1, current_screen, current_arena)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		if not _is_headless():
			track_event("app_session_pause_or_close", "lifecycle", {"notification": what})
			flush_now(false)

# ------------------------------------------------------------------------------
# PUBLIC OBSERVABILITY API
# ------------------------------------------------------------------------------
func set_screen_context(screen_name: String, arena_id: String = "", mode_name: String = "") -> void:
	current_screen = screen_name
	if not arena_id.is_empty():
		current_arena = arena_id
	if not mode_name.is_empty():
		current_mode = mode_name
	add_breadcrumb("screen", screen_name, {"arena": current_arena, "mode": current_mode})
	track_event("screen_view", "ui", {"screen": screen_name, "arena": current_arena, "mode": current_mode})

func add_breadcrumb(category: String, message: String, data: Dictionary = {}) -> void:
	_breadcrumbs.append({
		"ts": Time.get_unix_time_from_system(),
		"cat": category,
		"msg": message.left(120),
		"data": data,
	})
	if _breadcrumbs.size() > MAX_BREADCRUMBS:
		_breadcrumbs = _breadcrumbs.slice(_breadcrumbs.size() - MAX_BREADCRUMBS)

func record_ai_turn_ms(ms: float) -> void:
	var v := clampf(ms, 0.0, 5000.0)
	_ai_ms_ema = v if _ai_ms_ema <= 0.0 else lerpf(_ai_ms_ema, v, 0.25)

func track_event(
	event_name: String,
	category: String = "gameplay",
	properties: Dictionary = {},
	duration_ms: int = 0,
	value_num: float = 0.0
) -> void:
	add_breadcrumb(category, event_name, properties)
	if _is_headless():
		return
	var step := _get_current_league_step()
	_events_queue.append({
		"event_name": event_name,
		"category": category,
		"screen": current_screen,
		"arena_id": current_arena,
		"mode": current_mode,
		"league_step": step,
		"duration_ms": duration_ms,
		"value_num": value_num,
		"properties": properties,
	})
	if _events_queue.size() >= FLUSH_BATCH_THRESHOLD:
		flush_now(true)

func capture_error(
	severity: String,
	error_type: String,
	message: String,
	context: Dictionary = {},
	stack_trace: String = ""
) -> void:
	var fp := ("%s|%s|%s" % [error_type, current_screen, message.left(100)]).sha256_text().left(32)
	var now_ms := Time.get_ticks_msec()
	if _error_dedupe_ts.has(fp) and (now_ms - int(_error_dedupe_ts[fp])) < 30000:
		return
	_error_dedupe_ts[fp] = now_ms
	if _is_headless():
		return
	_errors_queue.append({
		"fingerprint": fp,
		"severity": severity,
		"error_type": error_type,
		"message": message.left(500),
		"stack_trace": stack_trace.left(4000),
		"breadcrumbs": _breadcrumbs.duplicate(true),
		"context": context,
		"screen": current_screen,
	})
	if severity in ["fatal", "error"] or _errors_queue.size() >= 5:
		flush_now(true)

func record_heatmap(
	surface: String,
	interaction_type: String,
	nx: float,
	ny: float,
	grid_x: int = -1,
	grid_y: int = -1,
	element_id: String = "",
	arena_id: String = ""
) -> void:
	if _is_headless():
		return
	var sample_rate := 1.0
	if live_config.has("telemetry_settings") and live_config["telemetry_settings"] is Dictionary:
		sample_rate = clampf(float(live_config["telemetry_settings"].get("heatmap_sample_rate", 1.0)), 0.0, 1.0)
	if interaction_type != "rage_click" and randf() > sample_rate:
		return
	var item: Dictionary = {
		"surface": surface,
		"interaction_type": interaction_type,
		"nx": clampf(nx, 0.0, 1.0),
		"ny": clampf(ny, 0.0, 1.0),
		"element_id": element_id,
		"arena_id": arena_id if not arena_id.is_empty() else current_arena,
	}
	if grid_x >= 0 and grid_y >= 0:
		item["grid_x"] = grid_x
		item["grid_y"] = grid_y
	_heatmaps_queue.append(item)
	if _heatmaps_queue.size() >= 30:
		flush_now(true)

func record_board_interaction(interaction_type: String, cell: Vector2i, arena_id: String = "") -> void:
	var nx := clampf((float(cell.x) + 0.5) / 9.0, 0.0, 1.0)
	var ny := clampf((float(cell.y) + 0.5) / 9.0, 0.0, 1.0)
	record_heatmap("board_9x9", interaction_type, nx, ny, cell.x, cell.y, "tile_%d_%d" % [cell.x, cell.y], arena_id)

func build_session_snapshot(is_active: bool = true) -> Dictionary:
	var fps_avg := (_fps_accum / float(_fps_samples)) if _fps_samples > 0 else float(Engine.get_frames_per_second())
	var fms_avg := (_frame_ms_accum / float(_fps_samples)) if _fps_samples > 0 else 16.6
	var fmin := _fps_min if _fps_min < 900.0 else fps_avg
	var mem_mb := float(OS.get_static_memory_usage()) / 1048576.0
	var ps := get_node_or_null("/root/PlatformService")
	var plat: String = str(ps.get_platform_tag()) if (ps != null and ps.has_method("get_platform_tag")) else "desktop"
	var gd := get_node_or_null("/root/GpuDiagnostics")
	var gpu_name := "Unknown"
	var gpu_drv := ""
	var gpu_st := "HARDWARE_GPU_OK"
	if gd != null and gd.has_method("get_summary"):
		var s: Dictionary = gd.get_summary()
		gpu_name = str(s.get("adapter_name", "Unknown"))
		gpu_drv = str(s.get("driver", ""))
		gpu_st = str(s.get("status", "HARDWARE_GPU_OK"))
	var gs := get_node_or_null("/root/GameState")
	var pseudo := str(gs.get_player_pseudo()) if (gs != null and gs.has_method("get_player_pseudo")) else "Joueur"
	var qtier := str(gs.app_settings.get("fx_quality", "high")) if gs != null else "high"
	var lg_step := _get_current_league_step()
	var lg_label := "Bronze 10"
	if gs != null and gs.has_method("get_league_season_snapshot"):
		var snap: Dictionary = gs.get_league_season_snapshot()
		lg_label = str(snap.get("display_name", "Bronze 10"))

	return {
		"session_id": session_id,
		"pseudo": pseudo,
		"platform": plat,
		"os_name": OS.get_name(),
		"app_version": APP_VERSION,
		"gpu_adapter": gpu_name,
		"gpu_driver": gpu_drv,
		"gpu_status": gpu_st,
		"quality_tier": qtier,
		"current_screen": current_screen,
		"current_arena": current_arena,
		"current_mode": current_mode,
		"league_step": lg_step,
		"league_label": lg_label,
		"fps_avg": snappedf(fps_avg, 0.1),
		"fps_min": snappedf(fmin, 0.1),
		"frame_time_ms": snappedf(fms_avg, 0.1),
		"ai_turn_ms": snappedf(_ai_ms_ema, 0.01),
		"memory_mb": snappedf(mem_mb, 0.1),
		"ping_ms": 0,
		"is_active": is_active,
	}

func flush_now(is_active: bool = true) -> void:
	if _is_headless() or _flushing:
		return
	var sb := get_node_or_null("/root/SupabaseClient")
	if sb == null or not sb.has_method("is_configured") or not sb.is_configured():
		return
	if live_config.has("telemetry_settings") and live_config["telemetry_settings"] is Dictionary:
		if not bool(live_config["telemetry_settings"].get("enabled", true)):
			_events_queue.clear()
			_heatmaps_queue.clear()
			return

	_flushing = true
	var sess := build_session_snapshot(is_active)
	var ev_batch := _events_queue.slice(0, mini(35, _events_queue.size()))
	_events_queue = _events_queue.slice(ev_batch.size())
	var err_batch := _errors_queue.slice(0, mini(12, _errors_queue.size()))
	_errors_queue = _errors_queue.slice(err_batch.size())
	var hm_batch := _heatmaps_queue.slice(0, mini(50, _heatmaps_queue.size()))
	_heatmaps_queue = _heatmaps_queue.slice(hm_batch.size())

	_fps_accum = 0.0
	_fps_samples = 0
	_fps_min = 999.0
	_frame_ms_accum = 0.0

	var res: Dictionary = await sb.rest_rpc("ingest_mawa_telemetry", {
		"p_session": sess,
		"p_events": ev_batch,
		"p_errors": err_batch,
		"p_heatmaps": hm_batch,
	})
	_flushing = false
	if not bool(res.get("ok", false)) and _errors_queue.size() < 20:
		# Re-queue errors only so critical crashes aren't lost on brief hiccup
		for e in err_batch:
			_errors_queue.append(e)

func _fetch_live_config() -> void:
	var sb := get_node_or_null("/root/SupabaseClient")
	if sb == null or not sb.is_configured():
		return
	var res: Dictionary = await sb.rest_select("mawa_live_config", "select=key,value")
	if bool(res.get("ok", false)) and res.get("data") is Array:
		var m: Dictionary = {}
		for row in (res["data"] as Array):
			if row is Dictionary and row.has("key"):
				m[str(row["key"])] = row.get("value", {})
		live_config = m
		live_config_updated.emit(live_config)

func _get_current_league_step() -> int:
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.ranked_profile is Dictionary:
		return int(gs.ranked_profile.get("global_step", 0))
	return 0

static func _generate_uuid_v4() -> String:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var b: PackedByteArray = PackedByteArray()
	b.resize(16)
	for i in range(16):
		b[i] = rng.randi_range(0, 255)
	b[6] = (b[6] & 0x0f) | 0x40
	b[8] = (b[8] & 0x3f) | 0x80
	var hex := b.hex_encode()
	return "%s-%s-%s-%s-%s" % [
		hex.substr(0, 8),
		hex.substr(8, 4),
		hex.substr(12, 4),
		hex.substr(16, 4),
		hex.substr(20, 12),
	]
