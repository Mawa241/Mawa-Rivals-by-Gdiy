extends Node

# ==============================================================================
# MAWA RIVALS — RENDERING CORE ORCHESTRATOR (AUTOLOAD: RenderingManager)
# Central hub implementing the top-to-bottom "MAWA RIVALS — Rendering Core"
# architecture:
#   1. Rendering Manager (Global config, GPU & Backend detection, Dual Profiles)
#      ├── EnvironmentManager
#      ├── LightingManager
#      └── PostProcessingManager
#   2. Global Shader Tier synchronization (`mawa_shader_tier` = 2 High Quality,
#      1 Performance, 0 Software Fallback)
#   3. Live Frame-Time / Draw-Call / Primitive / VRAM Profiler + Optional
#      Thermal / Low-FPS Auto-Guard (< 28 FPS sustained fallback).
# ==============================================================================

signal profile_changed(profile_id: String, shader_tier: int)
signal auto_fallback_triggered(from_profile: String, to_profile: String, avg_fps: float)

const PROFILER_SAMPLE_INTERVAL_SEC: float = 0.50
const AUTO_GUARD_FPS_THRESHOLD: float = 27.0
const AUTO_GUARD_SUSTAINED_SEC: float = 4.5

var environment_manager: EnvironmentManager = EnvironmentManager.new()
var lighting_manager: LightingManager = LightingManager.new()
var post_processing_manager: PostProcessingManager = PostProcessingManager.new()
var optimization_layer: OptimizationLayer = OptimizationLayer.new()

var active_profile: String = GraphicsQualityManager.PROFILE_HIGH_QUALITY
var active_shader_tier: int = 2
var backend_method: String = "forward_plus"
var is_headless: bool = false
var is_software_rasterizer: bool = false
var auto_fps_guard_enabled: bool = true

var _prof_accum_sec: float = 0.0
var _low_fps_accum_sec: float = 0.0
var _auto_fallback_done: bool = false
var _last_metrics: Dictionary = {
	"fps": 60.0,
	"frame_time_ms": 16.67,
	"draw_calls": 0,
	"primitives": 0,
	"objects_in_frame": 0,
	"vram_mb": 0.0,
	"profile": "high_quality",
	"shader_tier": 2,
	"backend": "forward_plus",
}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var disp := DisplayServer.get_name().to_lower()
	is_headless = (disp == "headless" or disp == "dummy")
	backend_method = GraphicsQualityManager.get_backend_method()
	if GpuDiagnostics != null:
		is_software_rasterizer = GpuDiagnostics.is_software_fallback()
	else:
		is_software_rasterizer = GraphicsQualityManager.is_software_adapter()

	var initial_q := GraphicsQualityManager.detect_recommended_quality()
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		if gs.app_settings is Dictionary and str(gs.app_settings.get("fx_quality", "")) != "":
			initial_q = GraphicsQualityManager.normalize_quality(str(gs.app_settings.get("fx_quality", initial_q)))
			gs.app_settings["fx_quality"] = initial_q
		if gs.has_signal("settings_changed") and not gs.is_connected("settings_changed", _on_game_state_settings_changed):
			gs.connect("settings_changed", _on_game_state_settings_changed)
		if gs.has_signal("profile_loaded") and not gs.is_connected("profile_loaded", _on_game_state_settings_changed):
			gs.connect("profile_loaded", _on_game_state_settings_changed)

	apply_profile(initial_q, false)

func _on_game_state_settings_changed() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null or not (gs.app_settings is Dictionary):
		return
	var target_q := GraphicsQualityManager.normalize_quality(str(gs.app_settings.get("fx_quality", active_profile)))
	gs.app_settings["fx_quality"] = target_q
	if target_q != active_profile:
		apply_profile(target_q, false)
	else:
		GraphicsQualityManager.apply_to_viewport(get_viewport(), active_profile)

func apply_profile(quality_id: String, persist_to_settings: bool = true) -> void:
	var norm_q := GraphicsQualityManager.normalize_quality(quality_id)
	var changed := (norm_q != active_profile)
	active_profile = norm_q
	active_shader_tier = GraphicsQualityManager.get_shader_tier(norm_q)
	backend_method = GraphicsQualityManager.get_backend_method()

	GraphicsQualityManager.apply_global_rendering_budget(norm_q)
	if get_viewport() != null:
		GraphicsQualityManager.apply_to_viewport(get_viewport(), norm_q)

	# Tune Texture Streaming VRAM LRU cap dynamically per graphic profile
	ArenaAssetLoader.set_max_cached_textures(GraphicsQualityManager.get_lru_texture_cap(norm_q))

	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.app_settings is Dictionary:
		gs.app_settings["fx_quality"] = norm_q
		if persist_to_settings and gs.has_method("save_app_settings"):
			gs.save_app_settings()

	_last_metrics["profile"] = active_profile
	_last_metrics["shader_tier"] = active_shader_tier
	_last_metrics["backend"] = backend_method

	if changed:
		_low_fps_accum_sec = 0.0
		profile_changed.emit(active_profile, active_shader_tier)

func toggle_profile(persist_to_settings: bool = true) -> String:
	var nxt := GraphicsQualityManager.toggle_quality(active_profile)
	apply_profile(nxt, persist_to_settings)
	return active_profile

func get_active_profile() -> String:
	return active_profile

func get_active_profile_dict() -> Dictionary:
	return GraphicsQualityManager.get_profile(active_profile)

func is_high_quality() -> bool:
	return GraphicsQualityManager.is_high_quality(active_profile)

func is_performance() -> bool:
	return GraphicsQualityManager.is_performance(active_profile)

func get_backend_capabilities() -> Dictionary:
	var fwd := (backend_method == "forward_plus") and not is_software_rasterizer
	var mob := (backend_method == "mobile") and not is_software_rasterizer
	return {
		"backend_method": backend_method,
		"is_forward_plus": fwd,
		"is_mobile_vulkan": mob,
		"is_gl_compatibility": backend_method == "gl_compatibility",
		"is_software_rasterizer": is_software_rasterizer,
		"supports_ssao": fwd,
		"supports_4_split_shadows": fwd,
		"supports_reflection_probe_box": fwd or mob,
		"supports_multimesh_instancing": true,
		"active_profile": active_profile,
		"active_shader_tier": active_shader_tier,
	}

func apply_arena_pipeline(
	arena_root: Node3D,
	world_env: WorldEnvironment,
	key_light: DirectionalLight3D,
	camera: Camera3D,
	backdrop_mat: ShaderMaterial,
	board_mats: Array,
	corner_lights: Array,
	arena_cfg: Dictionary
) -> Dictionary:
	var gs := get_node_or_null("/root/GameState")
	if gs != null and gs.app_settings is Dictionary:
		var saved_q := GraphicsQualityManager.normalize_quality(str(gs.app_settings.get("fx_quality", active_profile)))
		if saved_q != active_profile:
			active_profile = saved_q
			active_shader_tier = GraphicsQualityManager.get_shader_tier(saved_q)
		gs.app_settings["fx_quality"] = active_profile

	var prof := GraphicsQualityManager.get_profile(active_profile)
	if arena_root != null and arena_root.get_viewport() != null:
		GraphicsQualityManager.apply_to_viewport(arena_root.get_viewport(), active_profile)
	else:
		GraphicsQualityManager.apply_global_rendering_budget(active_profile)

	ArenaAssetLoader.set_max_cached_textures(GraphicsQualityManager.get_lru_texture_cap(active_profile))

	for bm_v in board_mats:
		var bm := bm_v as ShaderMaterial
		if bm != null:
			bm.set_shader_parameter("quality_tier", active_shader_tier)

	var env_bundle := environment_manager.configure_arena_environment(world_env, arena_cfg, prof, backend_method)
	var env := env_bundle.get("environment", null) as Environment
	var sky_mat := env_bundle.get("sky_material", null) as ProceduralSkyMaterial

	var probe := environment_manager.sync_reflection_system(arena_root, prof, backend_method, is_software_rasterizer)
	var rim_light := lighting_manager.configure_arena_lighting(
		arena_root, key_light, arena_cfg, prof, backend_method, is_software_rasterizer, corner_lights
	)
	post_processing_manager.apply_post_processing(
		env, camera, backdrop_mat, active_profile, prof, backend_method, is_software_rasterizer
	)

	return {
		"profile": active_profile,
		"shader_tier": active_shader_tier,
		"environment": env,
		"sky_material": sky_mat,
		"rim_light": rim_light,
		"reflection_probe": probe,
	}

func _process(delta: float) -> void:
	# Drive asynchronous texture streaming completion quietly off the main render hitch path
	ArenaAssetLoader.poll_pending_into_cache()

	if is_headless:
		return
	_prof_accum_sec += delta
	if _prof_accum_sec < PROFILER_SAMPLE_INTERVAL_SEC:
		return
	var elapsed := _prof_accum_sec
	_prof_accum_sec = 0.0
	_sample_rendering_metrics(elapsed)

func _sample_rendering_metrics(elapsed_sec: float) -> void:
	var fps := float(Engine.get_frames_per_second())
	if fps <= 0.1:
		fps = 60.0
	var frame_ms := 1000.0 / maxf(1.0, fps)
	var draw_calls := int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	var primitives := int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	var objects := int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME))
	var vram_bytes := int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED))

	_last_metrics = {
		"fps": snappedf(fps, 0.1),
		"frame_time_ms": snappedf(frame_ms, 0.05),
		"draw_calls": draw_calls,
		"primitives": primitives,
		"objects_in_frame": objects,
		"vram_mb": snappedf(float(vram_bytes) / 1048576.0, 0.1),
		"profile": active_profile,
		"shader_tier": active_shader_tier,
		"backend": backend_method,
	}

	# Non-intrusive Auto-Guard: if running High Quality and sustained FPS drops < 27 FPS for 4.5s while unpaused, degrade smoothly to Performance!
	if auto_fps_guard_enabled and not _auto_fallback_done and is_high_quality() and not get_tree().paused:
		if Engine.get_frames_drawn() > 180 and fps < AUTO_GUARD_FPS_THRESHOLD:
			_low_fps_accum_sec += elapsed_sec
			if _low_fps_accum_sec >= AUTO_GUARD_SUSTAINED_SEC:
				_auto_fallback_done = true
				_low_fps_accum_sec = 0.0
				var prev := active_profile
				apply_profile(GraphicsQualityManager.PROFILE_PERFORMANCE, true)
				auto_fallback_triggered.emit(prev, active_profile, fps)
				var tc := get_node_or_null("/root/TelemetryClient")
				if tc != null and tc.has_method("track_event"):
					tc.track_event("rendering", "auto_profile_fallback", {
						"from": prev,
						"to": active_profile,
						"avg_fps": snappedf(fps, 0.1),
						"draw_calls": draw_calls,
					})
		else:
			_low_fps_accum_sec = maxf(0.0, _low_fps_accum_sec - elapsed_sec * 0.5)

func optimize_arena_geometry(
	board_root: Node3D,
	arena_cfg: Dictionary,
	protected_nodes: Array
) -> Dictionary:
	return optimization_layer.optimize_arena_scene(board_root, arena_cfg, active_profile, protected_nodes)

func get_live_metrics() -> Dictionary:
	var out := _last_metrics.duplicate()
	out["optimization"] = optimization_layer.get_optimization_summary()
	return out
