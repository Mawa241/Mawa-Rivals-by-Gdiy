extends Node3D

const TILE_SPACING: float = 1.12
const TILE_BASE_Y: float = -0.055
const TILE_HEIGHT: float = 0.34
const TILE_OCCUPIED_SINK: float = 0.165
const TILE_IMPACT_OVERSHOOT: float = 0.225
const PAWN_SCENE: PackedScene = preload("res://scenes/Pawn3D.tscn")
const MYSTERY_GIFT_SCENE: PackedScene = preload("res://assets/props/mystery_gift_box.glb")
const AUTO_TURRET_SCENE: PackedScene = preload("res://assets/props/auto_sentry_turret.glb")
const ARENA_BOARD_SHADER: Shader = preload("res://shaders/arena_board_pbr.gdshader")
const ARENA_WORLD_BLUR_SHADER: Shader = preload("res://shaders/arena_world_blur.gdshader")
const ACCESSORY_PBR_SHADER: Shader = preload("res://shaders/accessory_pbr.gdshader")
const PROP_PBR_SHADER: Shader = preload("res://shaders/mawa_prop_pbr.gdshader")
const SOFT_SHADOW_SHADER: Shader = preload("res://shaders/soft_ground_shadow.gdshader")
const CIRCLE_AVATAR_SHADER: Shader = preload("res://shaders/circle_avatar.gdshader")
const VFX_LAB: Script = preload("res://scripts/MawaVFXLab.gd")

enum ActionMode {
	MOVE,
	WALL,
	WALL_REMOVE,
	POWER_TILE,
	POWER_WALL,
	POWER_RIVAL,
	POWER_LASER_WALL,
}

@onready var camera: Camera3D = $Camera3D
@onready var board_root: Node3D = $BoardRoot
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var dir_light: DirectionalLight3D = $DirectionalLight3D

static var _tactical_move_icon_tex: Texture2D = null
static var _tactical_wall_icon_tex: Texture2D = null

var _active_arena: Dictionary = {}
var logic: BoardLogic = BoardLogic.new()
var diplomacy: BotDiplomacyDirector = BotDiplomacyDirector.new()
var _match_table_profile: Dictionary = {}
var _active_mutators: Array[Dictionary] = []
var _match_turn_duration: float = GameState.TURN_DURATION
var _human_habits_live: Dictionary = {"moves": 0, "center": 0, "right": 0, "gifts": 0, "early_walls": 0, "weapons": 0}
var current_player_id: int = 0
var turn_timer: float = GameState.TURN_DURATION
var last_tick_sec: int = 12
var action_mode: ActionMode = ActionMode.MOVE
var wall_horizontal: bool = true
var active_power_index: int = -1
var active_power_id: String = ""
var is_busy: bool = false
var match_over: bool = false

# Match statistics
var total_turns: int = 0
var total_walls_placed: int = 0
var total_traps_triggered: int = 0
var total_powers_used: int = 0
var _combo_count: int = 0

# Camera base, interactive free zoom/pan, dynamic micro-zoom focus & impact shake
var _cam_base_pos: Vector3 = Vector3(0.0, 18.6, 14.1)
var _cam_base_look: Vector3 = Vector3(0.0, -0.42, 0.74)
var _cam_zoom: float = 1.0
var _cam_zoom_target: float = 1.0
var _cam_pan: Vector2 = Vector2.ZERO
var _cam_pan_target: Vector2 = Vector2.ZERO
var _cam_panning_drag: bool = false
var _cam_pan_last_mouse: Vector2 = Vector2.ZERO
var _cam_pinch_points: Dictionary = {}
var _cam_pinch_prev_dist: float = 0.0
var _cam_pinch_prev_mid: Vector2 = Vector2.ZERO
var _cam_reset_btn: Button
var _audio_listener: AudioListener3D
var _night_dialogue_announced: bool = false
var _cam_shake_time: float = 0.0
var _cam_shake_duration: float = 0.26
var _cam_shake_strength: float = 0.0
var _cam_focus_world: Vector3 = Vector3.ZERO
var _cam_focus_timer: float = 0.0
var _cam_focus_duration: float = 0.55
var _cam_focus_strength: float = 0.0
var _cam_transform_dirty: bool = true
var _wall_tactic_pill: PanelContainer
var _wall_tactic_lbl: Label
var _colorblind_badges_3d: Dictionary = {} # player_id -> Label3D
var _specials_root: Node3D
var _special_nodes: Dictionary = {} # Vector2i -> Node3D
var _tutorial_overlay: TutorialOverlay
var _tutorial_step: int = 0

# 3D visual containers & lookups
var pawns_root: Node3D
var walls_root: Node3D
var gifts_root: Node3D
var traps_root: Node3D
var turrets_root: Node3D
var highlights_root: Node3D
var vfx_root: Node3D

var pawn_nodes: Dictionary = {} # player_id -> Pawn3D
var frozen_ice_nodes: Dictionary = {} # player_id -> Node3D (3D translucent ice cube from Boule de Neige!)
var wall_nodes: Dictionary = {} # "h_x_y" or "v_x_y" -> Node3D
var gift_nodes: Dictionary = {} # Vector2i -> Node3D
var trap_nodes: Dictionary = {} # Vector2i -> Node3D
var turret_nodes: Dictionary = {} # Vector2i -> Node3D
var torch_flames: Array[Node3D] = []
var _ambient_motes: Array[Dictionary] = []
var _decor_orbiters: Array[Dictionary] = []
var _corner_lights: Array[OmniLight3D] = []
var _rim_glow_mat: StandardMaterial3D
var _grout_mat: StandardMaterial3D
var _arena_weather: ArenaWeather3D
var _goal_camps_root: Node3D
var _goal_camp_pulse_mats: Dictionary = {} # player_id -> Array[ShaderMaterial]
var _tile_meshes: Dictionary = {} # Vector2i -> MeshInstance3D
var _tile_base_mats: Array[ShaderMaterial] = []
var _floating_board_mats: Array[ShaderMaterial] = []
var _corner_emissive_mats: Array[Dictionary] = []
var _arena_env: Environment
var _arena_sky_mat: ProceduralSkyMaterial
var _arena_rim_light: DirectionalLight3D
var _sky_backdrop_mat: ShaderMaterial
var _tod_btn: Button
var _last_tod_icon: String = ""
var _tile_depressed_state: Dictionary = {} # Vector2i -> bool
var _tile_tweens: Dictionary = {} # Vector2i -> Tween
var _last_emotes_char_id: String = ""
var _panic_announced: Dictionary = {}
var _match_point_spotlight: SpotLight3D
var _match_point_ring: MeshInstance3D
var _match_point_ring_mat: StandardMaterial3D
var _match_point_target_id: int = -1
var _match_point_announced: Dictionary = {}

var wall_preview_node: MeshInstance3D
var wall_preview_mat: StandardMaterial3D
var hovered_wall_key: Vector2i = Vector2i(-1, -1)
var hovered_wall_valid: bool = false
var selected_wall_key: Vector2i = Vector2i(-1, -1)
var _mouse_hovered_wall: bool = false
var _active_touch_id: int = -1
var _touch_start_pos: Vector2 = Vector2.ZERO
var _touch_moved: bool = false
var _last_touch_time_msec: int = 0

# UI nodes
var hud_layer: CanvasLayer
var pause_layer: CanvasLayer
var bubble_layer: Control

var player_cards: Array[PanelContainer] = []
var player_avatars: Array[PawnPreview3D] = []
var player_wall_labels: Array[Label] = []
var player_status_labels: Array[Label] = []
var player_dist_bars: Array[ProgressBar] = []
var player_dist_labels: Array[Label] = []
var _player_turn_badges: Array[PanelContainer] = []
var _player_turn_badge_lbls: Array[Label] = []
var turn_label: Label
var timer_label: Label
var timer_bar: ProgressBar
var mode_hint_label: Label

var btn_move_mode: Button
var btn_wall_mode: Button
var btn_wall_orient: Button
var btn_wall_confirm: Button
var btn_mode_cancel: Button
var power_slots_box: HBoxContainer
var emotes_popup: PanelContainer
var emotes_row: HBoxContainer
var toast_panel: PanelContainer
var toast_label: Label
var toast_tween: Tween
var combo_panel: PanelContainer
var combo_label: Label
var combo_tween: Tween
var pause_panel: Control
var pause_rules_panel: PanelContainer
var _pause_status_lbl: Label
var _pause_header_holder: Control
var quit_confirm_panel: Control

class _PauseInputCatcher extends Node:
	var owner_arena: Node = null
	func _unhandled_input(event: InputEvent) -> void:
		if owner_arena != null and is_instance_valid(owner_arena) and event.is_action_pressed("pause_game"):
			owner_arena.call("_toggle_pause")
			get_viewport().set_input_as_handled()

# In-World Speech Bubble & Independent Intelligent DialogueDirector
var speech_bubble: SpeechBubble3D
var dialogue_director: DialogueDirector
var speaking_player_id: int = -1
var _last_observable_suspect_id: int = -1
var _human_turn_elapsed: float = 0.0

# Snitching, alliance, revenge & lead-change drama state
var _active_alliance: Dictionary = {} # {"a": int, "b": int, "target": int, "turns_left": int}
var _grudge_map: Dictionary = {} # victim_id -> {"attacker": int, "turn": int}
var _prev_leader_id: int = -1
var _last_snitch_turn: int = -10
var _last_alliance_turn: int = -10
var _snitched_leader_dist: Dictionary = {} # player_id -> lowest dist already snitched

# 2v2 Tactical Team Coordination, Orders & Music Jukebox
var _music_cycle_btn: Button
var _team_orders_bar: HBoxContainer
var _team_directives: Dictionary = {} # team_id -> {"order": String, "turns_left": int, "issuer": int}
var _last_team_coord_turn: int = -4

# Finished-player Spectator Cheering, Tactical Tips & Finish-Line Laughing system!
var _cheer_stances: Dictionary = {} # finisher_pid -> {"mode": "cheer"|"laugh", "target_id": int}
var _dock_play_row: HBoxContainer
var _human_cheer_bar: HBoxContainer
var _cheer_target_btns: Dictionary = {} # target_pid -> Button
var _cheer_laugh_btn: Button
var _cheer_tip_btn: Button
var _cheer_shout_btn: Button
var _last_finish_banter_turn: int = -5

var anim_time: float = 0.0
var last_key_moment: String = ""
var last_key_actor_char_id: String = "bleu"
var last_key_actor_name: String = ""
var _sky_backdrop_quad: MeshInstance3D
var _sky_backdrop_last_vp: Vector2 = Vector2.ZERO
var _sky_backdrop_tex_aspect: float = 1.777778
var _hud_root_margin: MarginContainer
var _hud_last_safe_vp: Vector2 = Vector2.ZERO
var _hud_last_safe_sim: Vector4i = Vector4i(-1, -1, -1, -1)
var _remote_action_queue: Array[Dictionary] = []
var _executing_remote: bool = false
var _online_badge_panel: PanelContainer
var _online_badge_lbl: Label
var _action_hint_panel: PanelContainer
var _action_hint_lbl: Label
var _action_hint_tween: Tween
var _pass_privacy_panel: Control
var _pass_privacy_title: Label
var _pass_privacy_sub: Label
var _pass_privacy_active: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	PillowfortGamepad.clear_controls()
	_active_arena = GameState.get_active_arena()
	AudioManager.play_arena_bgm(str(_active_arena["id"]))
	dialogue_director = get_node_or_null("DialogueDirector") as DialogueDirector
	if dialogue_director == null:
		dialogue_director = DialogueDirector.new()
		dialogue_director.name = "DialogueDirector"
		add_child(dialogue_director)
	dialogue_director.bubble_requested.connect(_on_director_bubble_requested)
	dialogue_director.bubble_ended.connect(_on_director_bubble_ended)
	dialogue_director.silent_reaction_requested.connect(_on_director_silent_reaction)
	# Every match ALWAYS starts in bright, crisp Day mode, then naturally transitions toward Sunset & Night!
	TimeOfDaySystem.set_phase_01(TimeOfDaySystem.PHASE_DAY)
	_night_dialogue_announced = false
	# Mount active 3D AudioListener directly on Camera3D for real 3D/4D stereo panning & zoom attenuation!
	if camera != null:
		_audio_listener = AudioListener3D.new()
		_audio_listener.name = "CameraAudioListener3D"
		camera.add_child(_audio_listener)
		_audio_listener.make_current()
	_apply_arena_environment()
	_init_containers()
	_build_board_3d()
	_build_sky_backdrop_3d()
	_build_ambient_motes()
	_build_hud()
	_build_pause_menu()
	_apply_time_of_day_lighting()
	if not GameState.settings_changed.is_connected(_on_runtime_settings_changed):
		GameState.settings_changed.connect(_on_runtime_settings_changed)
	if OnlineMultiplayer != null:
		if not OnlineMultiplayer.remote_action_received.is_connected(_on_online_remote_action):
			OnlineMultiplayer.remote_action_received.connect(_on_online_remote_action)
		if not OnlineMultiplayer.remote_emote_received.is_connected(_on_online_remote_emote):
			OnlineMultiplayer.remote_emote_received.connect(_on_online_remote_emote)
		if not OnlineMultiplayer.connection_state_changed.is_connected(_on_online_conn_changed):
			OnlineMultiplayer.connection_state_changed.connect(_on_online_conn_changed)
		if not OnlineMultiplayer.slot_bot_takeover.is_connected(_on_online_slot_takeover):
			OnlineMultiplayer.slot_bot_takeover.connect(_on_online_slot_takeover)
		if not OnlineMultiplayer.slot_connection_changed.is_connected(_on_online_slot_conn_changed):
			OnlineMultiplayer.slot_connection_changed.connect(_on_online_slot_conn_changed)
		if not OnlineMultiplayer.authoritative_state_resynced.is_connected(_on_online_authoritative_resync):
			OnlineMultiplayer.authoritative_state_resynced.connect(_on_online_authoritative_resync)
	_start_match()

func _exit_tree() -> void:
	Engine.time_scale = 1.0
	if get_tree() != null:
		get_tree().paused = false
	if AudioManager != null and AudioManager.has_method("set_game_paused"):
		AudioManager.set_game_paused(false)
	if ReplayRecorder != null and ReplayRecorder.has_method("set_paused"):
		ReplayRecorder.set_paused(false)
	if GameState != null and GameState.settings_changed.is_connected(_on_runtime_settings_changed):
		GameState.settings_changed.disconnect(_on_runtime_settings_changed)
	if OnlineMultiplayer != null:
		if OnlineMultiplayer.remote_action_received.is_connected(_on_online_remote_action):
			OnlineMultiplayer.remote_action_received.disconnect(_on_online_remote_action)
		if OnlineMultiplayer.remote_emote_received.is_connected(_on_online_remote_emote):
			OnlineMultiplayer.remote_emote_received.disconnect(_on_online_remote_emote)
		if OnlineMultiplayer.connection_state_changed.is_connected(_on_online_conn_changed):
			OnlineMultiplayer.connection_state_changed.disconnect(_on_online_conn_changed)
		if OnlineMultiplayer.slot_bot_takeover.is_connected(_on_online_slot_takeover):
			OnlineMultiplayer.slot_bot_takeover.disconnect(_on_online_slot_takeover)
		if OnlineMultiplayer.slot_connection_changed.is_connected(_on_online_slot_conn_changed):
			OnlineMultiplayer.slot_connection_changed.disconnect(_on_online_slot_conn_changed)
		if OnlineMultiplayer.authoritative_state_resynced.is_connected(_on_online_authoritative_resync):
			OnlineMultiplayer.authoritative_state_resynced.disconnect(_on_online_authoritative_resync)
	for tw_k in _tile_tweens:
		var tw_v: Tween = _tile_tweens[tw_k]
		if tw_v != null and tw_v.is_valid():
			tw_v.kill()
	_tile_tweens.clear()
	_tile_depressed_state.clear()
	_colorblind_badges_3d.clear()
	_special_nodes.clear()
	_goal_camp_pulse_mats.clear()
	_tile_meshes.clear()
	_tile_base_mats.clear()
	_floating_board_mats.clear()
	_corner_emissive_mats.clear()
	torch_flames.clear()
	_ambient_motes.clear()
	_decor_orbiters.clear()
	_corner_lights.clear()

func _on_runtime_settings_changed() -> void:
	if not is_inside_tree():
		return
	_apply_arena_environment()
	_sync_colorblind_visuals()
	_rebuild_player_cards()
	_update_hud()

func _apply_arena_environment() -> void:
	if _active_arena.is_empty():
		_active_arena = GameState.get_active_arena()
	if RenderingManager != null:
		var bundle := RenderingManager.apply_arena_pipeline(
			self,
			world_env,
			dir_light,
			camera,
			_sky_backdrop_mat,
			_floating_board_mats,
			_corner_lights,
			_active_arena
		)
		_arena_env = bundle.get("environment", null) as Environment
		_arena_sky_mat = bundle.get("sky_material", null) as ProceduralSkyMaterial
		_arena_rim_light = bundle.get("rim_light", null) as DirectionalLight3D
		_apply_time_of_day_lighting()
		return

	var fx_qual: String = GraphicsQualityManager.normalize_quality(str(GameState.app_settings.get("fx_quality", GraphicsQualityManager.PROFILE_HIGH_QUALITY)))
	var env_mgr := EnvironmentManager.new()
	var light_mgr := LightingManager.new()
	var post_mgr := PostProcessingManager.new()
	var qprof: Dictionary = GraphicsQualityManager.get_profile(fx_qual)
	var backend := GraphicsQualityManager.get_backend_method()
	var is_sw := GraphicsQualityManager.is_software_adapter()
	GraphicsQualityManager.apply_to_viewport(get_viewport(), fx_qual)
	var shader_tier: int = GraphicsQualityManager.get_shader_tier(fx_qual)
	for bm in _floating_board_mats:
		if bm != null:
			bm.set_shader_parameter("quality_tier", shader_tier)
	var e_res := env_mgr.configure_arena_environment(world_env, _active_arena, qprof, backend)
	_arena_env = e_res.get("environment", null) as Environment
	_arena_sky_mat = e_res.get("sky_material", null) as ProceduralSkyMaterial
	env_mgr.sync_reflection_system(self, qprof, backend, is_sw)
	_arena_rim_light = light_mgr.configure_arena_lighting(self, dir_light, _active_arena, qprof, backend, is_sw, _corner_lights)
	post_mgr.apply_post_processing(_arena_env, camera, _sky_backdrop_mat, fx_qual, qprof, backend, is_sw)
	_apply_time_of_day_lighting()

func _get_board_theme_index() -> int:
	var aid: String = ArenaCatalog.normalize_arena_id(str(_active_arena.get("id", "ciel_eternel")))
	match aid:
		"mont_volcanique", "grotte_magma":
			return 1
		"neo_metropolis", "vaisseau_amiral", "station_supernova", "base_lunaire", "colonie_mars":
			return 2
		"royaume_glace", "fjord_boreal", "atlantis_abysses", "cite_emeraude":
			return 3
		"jungle_royale", "temple_maya", "lagon_pirates", "atoll_corail":
			return 4
		"arene_galactique", "grotte_cristal":
			return 5
		"taj_mahal", "venise_canaux", "venise_carnaval", "olympe_soleil":
			return 6
		"sanctuaire_sakura", "sanctuaire_automne", "table_festin", "patisserie_royale":
			return 7
		"pyramides_gizeh", "canyon_petra", "savane_soleil", "canyon_rubis":
			return 8
		"paris_eiffel", "chateau_royal":
			return 9
		"cite_steampunk", "laboratoire_alchimie":
			return 10
		"observatoire_celeste", "bibliotheque_magique", "archive_astrale":
			return 11
		_:
			return 0

func _make_board_pbr_mat(col: Color, rough: float = 0.74, metal: float = 0.0, half_sz: float = 0.49, bevel_ao: float = 0.38, grain: float = 20.0, emit: float = 0.0, custom_vein: Color = Color(0, 0, 0, 0)) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = ARENA_BOARD_SHADER
	sm.set_shader_parameter("albedo_color", col)
	var v_col := custom_vein if custom_vein.a > 0.01 else col.darkened(0.24)
	sm.set_shader_parameter("vein_color", v_col)
	sm.set_shader_parameter("theme_accent", _active_arena.get("border_glow_color", Color(0.88, 0.72, 0.34)))
	sm.set_shader_parameter("board_theme", _get_board_theme_index())
	var cur_fx_q := GraphicsQualityManager.normalize_quality(str(GameState.app_settings.get("fx_quality", "medium"))) if GameState != null else "medium"
	sm.set_shader_parameter("quality_tier", GraphicsQualityManager.get_shader_tier(cur_fx_q))
	sm.set_shader_parameter("base_roughness", rough)
	sm.set_shader_parameter("metallic_val", metal)
	sm.set_shader_parameter("tile_half_size", half_sz)
	sm.set_shader_parameter("bevel_ao_strength", bevel_ao)
	sm.set_shader_parameter("grain_scale", grain)
	sm.set_shader_parameter("relief_strength", 0.042)
	sm.set_shader_parameter("emission_strength", emit)
	if board_root != null:
		sm.set_shader_parameter("board_inv_xform", board_root.global_transform.affine_inverse())
	_floating_board_mats.append(sm)
	return sm

func _make_antique_bronze_mat(albedo: Color = Color(0.76, 0.58, 0.25), rough: float = 0.45, metal: float = 0.68) -> ShaderMaterial:
	var bm := ShaderMaterial.new()
	bm.shader = ACCESSORY_PBR_SHADER
	bm.set_shader_parameter("albedo_color", albedo)
	bm.set_shader_parameter("material_class", 4)
	bm.set_shader_parameter("pattern_scale", 125.0)
	bm.set_shader_parameter("relief_strength", 0.045)
	bm.set_shader_parameter("roughness_val", rough)
	bm.set_shader_parameter("metallic_val", metal)
	bm.set_shader_parameter("emission_strength", 0.0)
	return bm

func _build_curb_side_with_bronze_handle(parent: Node3D, stone_mat: Material, bronze_mat: Material, dark_bronze_mat: Material, is_y_side: bool, dir_sign: float, half_span: float, strip_len: float) -> void:
	# 3 Segmented Matte Chiseled Stone Curb Slabs with visible carved stone joints (exact Image 4 architecture!)
	var gap := 0.075
	var seg_len := (strip_len - gap * 2.0) / 3.0
	var seg_mesh := _build_beveled_box_mesh(Vector3(seg_len, 0.50, 0.50) if is_y_side else Vector3(0.50, 0.50, seg_len), 0.052)
	for s_idx in [-1, 0, 1]:
		var lat := float(s_idx) * (seg_len + gap)
		var smi := MeshInstance3D.new()
		smi.mesh = seg_mesh
		smi.material_override = stone_mat
		smi.position = Vector3(lat, 0.16, dir_sign * half_span) if is_y_side else Vector3(dir_sign * half_span, 0.16, lat)
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		parent.add_child(smi)

	# Low-profile Sculpted Antique-Bronze Center Clasp & Architectural Handle (replacing old floating crystal gates!)
	var handle_root := Node3D.new()
	if is_y_side:
		handle_root.position = Vector3(0.0, 0.16, dir_sign * half_span)
		handle_root.rotation_degrees.y = 0.0 if dir_sign > 0.0 else 180.0
	else:
		handle_root.position = Vector3(dir_sign * half_span, 0.16, 0.0)
		handle_root.rotation_degrees.y = 90.0 if dir_sign > 0.0 else -90.0
	parent.add_child(handle_root)

	# Flush inlaid bronze center joint band + sleek U-shaped horizontal bronze grip handle (exact Image 4 silhouette!)
	var saddle := MeshInstance3D.new()
	saddle.mesh = _build_beveled_box_mesh(Vector3(0.24, 0.52, 0.53), 0.024)
	saddle.material_override = bronze_mat
	handle_root.add_child(saddle)

	var seam := MeshInstance3D.new()
	seam.mesh = _build_beveled_box_mesh(Vector3(0.055, 0.53, 0.54), 0.010)
	seam.material_override = dark_bronze_mat
	handle_root.add_child(seam)

	# Left & Right sturdy bronze handle brackets + sleek horizontal grip bar + central peaked triangular crest
	var riser_m := _build_beveled_box_mesh(Vector3(0.13, 0.22, 0.24), 0.022)
	for rx in [-0.76, 0.76]:
		var riser := MeshInstance3D.new()
		riser.mesh = riser_m
		riser.material_override = bronze_mat
		riser.position = Vector3(float(rx), 0.27, 0.08)
		handle_root.add_child(riser)

	var bar := MeshInstance3D.new()
	bar.mesh = _build_beveled_box_mesh(Vector3(1.68, 0.11, 0.13), 0.022)
	bar.material_override = bronze_mat
	bar.position = Vector3(0.0, 0.37, 0.12)
	handle_root.add_child(bar)

	var peak := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(0.30, 0.12, 0.14)
	peak.mesh = pm
	peak.material_override = bronze_mat
	peak.position = Vector3(0.0, 0.46, 0.12)
	handle_root.add_child(peak)

func _build_beveled_box_mesh(sz: Vector3, bevel: float = 0.048) -> ArrayMesh:
	# Chamfered Nintendo-style 3D pillow-beveled prism catching crisp specular studio highlights on all edges!
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hx := sz.x * 0.5
	var hy := sz.y * 0.5
	var hz := sz.z * 0.5
	var bx := minf(bevel, hx * 0.35)
	var by := minf(bevel, hy * 0.42)
	var bz := minf(bevel, hz * 0.35)

	# 4 vertical profiles: bottom-outer, mid-bottom, mid-top, top-inset
	var top_in: Array[Vector3] = [
		Vector3(-(hx - bx), hy, -(hz - bz)),
		Vector3((hx - bx), hy, -(hz - bz)),
		Vector3((hx - bx), hy, (hz - bz)),
		Vector3(-(hx - bx), hy, (hz - bz)),
	]
	var top_out: Array[Vector3] = [
		Vector3(-hx, hy - by, -hz),
		Vector3(hx, hy - by, -hz),
		Vector3(hx, hy - by, hz),
		Vector3(-hx, hy - by, hz),
	]
	var bot_out: Array[Vector3] = [
		Vector3(-hx, -hy, -hz),
		Vector3(hx, -hy, -hz),
		Vector3(hx, -hy, hz),
		Vector3(-hx, -hy, hz),
	]

	# Top flat face (normal +Y -> CW looking from +Y: 0->1->2, 0->2->3)
	st.add_vertex(top_in[0]); st.add_vertex(top_in[1]); st.add_vertex(top_in[2])
	st.add_vertex(top_in[0]); st.add_vertex(top_in[2]); st.add_vertex(top_in[3])

	# 4 Chamfer bevel strips + 4 Vertical side walls
	for i in range(4):
		var n := (i + 1) % 4
		# Bevel face (facing outward & up)
		st.add_vertex(top_in[i]); st.add_vertex(top_out[i]); st.add_vertex(top_out[n])
		st.add_vertex(top_in[i]); st.add_vertex(top_out[n]); st.add_vertex(top_in[n])
		# Side wall (facing outward)
		st.add_vertex(top_out[i]); st.add_vertex(bot_out[i]); st.add_vertex(bot_out[n])
		st.add_vertex(top_out[i]); st.add_vertex(bot_out[n]); st.add_vertex(top_out[n])

	st.generate_normals()
	return st.commit()

func _init_containers() -> void:
	pawns_root = Node3D.new()
	pawns_root.name = "PawnsRoot"
	board_root.add_child(pawns_root)

	walls_root = Node3D.new()
	walls_root.name = "WallsRoot"
	board_root.add_child(walls_root)

	gifts_root = Node3D.new()
	gifts_root.name = "GiftsRoot"
	board_root.add_child(gifts_root)

	traps_root = Node3D.new()
	traps_root.name = "TrapsRoot"
	board_root.add_child(traps_root)

	turrets_root = Node3D.new()
	turrets_root.name = "TurretsRoot"
	board_root.add_child(turrets_root)

	highlights_root = Node3D.new()
	highlights_root.name = "HighlightsRoot"
	board_root.add_child(highlights_root)

	vfx_root = Node3D.new()
	vfx_root.name = "VFXRoot"
	board_root.add_child(vfx_root)

	_specials_root = Node3D.new()
	_specials_root.name = "ArenaSpecialsRoot"
	board_root.add_child(_specials_root)

	# Wall preview mesh
	wall_preview_node = MeshInstance3D.new()
	wall_preview_node.name = "WallPreview"
	wall_preview_mat = StandardMaterial3D.new()
	wall_preview_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wall_preview_mat.albedo_color = Color(0.25, 0.95, 0.65, 0.58)
	wall_preview_mat.emission_enabled = true
	wall_preview_mat.emission = Color(0.25, 0.95, 0.65)
	wall_preview_mat.emission_energy_multiplier = 0.95
	wall_preview_node.material_override = wall_preview_mat
	wall_preview_node.visible = false
	wall_preview_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	board_root.add_child(wall_preview_node)

func _to_global_arena(local_pos: Vector3) -> Vector3:
	return board_root.to_global(local_pos) if board_root != null else local_pos

func _reset_free_camera() -> void:
	_cam_zoom_target = 1.0
	_cam_pan_target = Vector2.ZERO
	_cam_transform_dirty = true
	AudioManager.play_sfx("click", 0.03, 0.55)

func _adjust_camera_zoom(delta_zoom: float) -> void:
	_cam_zoom_target = clampf(_cam_zoom_target + delta_zoom, 0.45, 1.18)
	_cam_transform_dirty = true

func _clear_frozen_ice_visual(player_id: int, shatter: bool = false) -> void:
	if not frozen_ice_nodes.has(player_id):
		return
	var ice: Node3D = frozen_ice_nodes[player_id]
	frozen_ice_nodes.erase(player_id)
	if is_instance_valid(ice):
		if shatter and pawn_nodes.has(player_id):
			var wpos: Vector3 = pawn_nodes[player_id].position
			AudioManager.play_sfx_3d("ice_shatter", _to_global_arena(wpos))
			_spawn_wall_shatter_vfx(wpos + Vector3(0.0, 0.42, 0.0), Color(0.56, 0.94, 1.0))
			_spawn_burst_vfx(wpos + Vector3(0.0, 0.35, 0.0), Color(0.72, 0.96, 1.0))
		ice.queue_free()

func _spawn_frozen_ice_visual(player_id: int) -> void:
	_clear_frozen_ice_visual(player_id, false)
	if not pawn_nodes.has(player_id):
		return
	var pawn: Pawn3D = pawn_nodes[player_id]
	var ice_root := Node3D.new()
	ice_root.name = "FrozenIceCube"
	pawn.add_child(ice_root)
	frozen_ice_nodes[player_id] = ice_root

	var block := MeshInstance3D.new()
	block.mesh = _build_beveled_box_mesh(Vector3(0.94, 1.18, 0.94), 0.11)
	var ice_mat := StandardMaterial3D.new()
	ice_mat.albedo_color = Color(0.56, 0.92, 1.0, 0.54)
	ice_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ice_mat.roughness = 0.14
	ice_mat.metallic = 0.08
	ice_mat.emission_enabled = true
	ice_mat.emission = Color(0.32, 0.86, 1.0)
	ice_mat.emission_energy_multiplier = 0.45
	block.material_override = ice_mat
	block.position = Vector3(0.0, 0.56, 0.0)
	block.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	ice_root.add_child(block)

	# Frost crystal shards crowning the ice cube
	var shard_m := PrismMesh.new()
	shard_m.size = Vector3(0.18, 0.28, 0.18)
	var shard_mat := StandardMaterial3D.new()
	shard_mat.albedo_color = Color(0.84, 0.98, 1.0, 0.84)
	shard_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shard_mat.roughness = 0.12
	shard_mat.emission_enabled = true
	shard_mat.emission = Color(0.56, 0.94, 1.0)
	shard_mat.emission_energy_multiplier = 0.55
	for sp in [
		[Vector3(-0.34, 1.05, -0.28), Vector3(14, 20, 22)],
		[Vector3(0.34, 1.02, 0.24), Vector3(-16, -30, -18)],
		[Vector3(0.28, 0.30, -0.36), Vector3(-28, 10, -24)],
	]:
		var sh := MeshInstance3D.new()
		sh.mesh = shard_m
		sh.material_override = shard_mat
		sh.position = sp[0]
		sh.rotation_degrees = sp[1]
		ice_root.add_child(sh)

	ice_root.scale = Vector3(0.15, 0.15, 0.15)
	var tw := create_tween()
	tw.tween_property(ice_root, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func grid_to_world(g: Vector2i) -> Vector3:
	return Vector3((float(g.x) - 4.0) * TILE_SPACING, 0.11, (float(g.y) - 4.0) * TILE_SPACING)

func grid_to_world_seated(g: Vector2i) -> Vector3:
	# Grounded resting Y directly on top of a visibly depressed occupied stone tile!
	return Vector3((float(g.x) - 4.0) * TILE_SPACING, 0.11 - TILE_OCCUPIED_SINK, (float(g.y) - 4.0) * TILE_SPACING)

func wall_to_world(wx: int, wy: int) -> Vector3:
	return Vector3((float(wx) - 3.5) * TILE_SPACING, 0.44, (float(wy) - 3.5) * TILE_SPACING)

func _build_board_3d() -> void:
	var arena := _active_arena
	torch_flames.clear()
	_decor_orbiters.clear()
	_corner_lights.clear()
	_floating_board_mats.clear()
	_corner_emissive_mats.clear()
	_rim_glow_mat = null

	# Deep matte recessed mortar bed under the 9x9 stone slabs
	var base_mesh := BoxMesh.new()
	base_mesh.size = Vector3(TILE_SPACING * 9.0 + 0.36, 0.34, TILE_SPACING * 9.0 + 0.36)
	var base_mat := StandardMaterial3D.new()
	base_mat.albedo_color = arena["grout_color"]
	base_mat.roughness = 0.88
	base_mat.metallic = 0.0
	if str(arena["id"]) == "mont_volcanique":
		base_mat.emission_enabled = true
		base_mat.emission = Color(0.86, 0.38, 0.08)
		base_mat.emission_energy_multiplier = 0.06
	_grout_mat = base_mat
	var base_mi := MeshInstance3D.new()
	base_mi.mesh = base_mesh
	base_mi.material_override = base_mat
	base_mi.position = Vector3(0, -0.32, 0)
	base_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	board_root.add_child(base_mi)

	# Stepped Carved Architectural Stone Table Deck (replaces old floating island cone & neon under-rim tubes!)
	var deck_mat := _make_board_pbr_mat((arena["island_top_color"] as Color), 0.78, 0.0, 0.0, 0.0, 18.0)
	var deck_low_mat := _make_board_pbr_mat((arena["island_bottom_color"] as Color), 0.82, 0.0, 0.0, 0.0, 16.0)
	var under_mi_1 := MeshInstance3D.new()
	under_mi_1.mesh = _build_beveled_box_mesh(Vector3(TILE_SPACING * 9.0 + 1.18, 0.56, TILE_SPACING * 9.0 + 1.18), 0.055)
	under_mi_1.material_override = deck_mat
	under_mi_1.position = Vector3(0, -0.44, 0)
	under_mi_1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	board_root.add_child(under_mi_1)

	var under_cornice := MeshInstance3D.new()
	var cornice_span := TILE_SPACING * 9.0 + 0.62
	under_cornice.mesh = _build_beveled_box_mesh(Vector3(cornice_span, 0.24, cornice_span), 0.042)
	under_cornice.material_override = deck_low_mat
	under_cornice.position = Vector3(0, -0.78, 0)
	under_cornice.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	board_root.add_child(under_cornice)

	# 9x9 Honed Natural Veined Stone Slabs — warm cream travertine vs weathered mineral-veined slate!
	var tile_w := TILE_SPACING - 0.064
	var tile_mesh := _build_beveled_box_mesh(Vector3(tile_w, TILE_HEIGHT, tile_w), 0.044)
	var col_a: Color = arena["tile_a"]
	var col_b: Color = arena["tile_b"]
	var mat_a := _make_board_pbr_mat(col_a, 0.74, 0.0, tile_w * 0.5, 0.34, 20.0, 0.0, col_a.darkened(0.28))
	var mat_b := _make_board_pbr_mat(col_b, 0.78, 0.0, tile_w * 0.5, 0.36, 22.0, 0.0, col_b.lightened(0.26))
	_tile_meshes.clear()
	_tile_depressed_state.clear()
	_tile_base_mats = [mat_a, mat_b]

	for gx in range(BoardLogic.GRID_SIZE):
		for gy in range(BoardLogic.GRID_SIZE):
			var tm := MeshInstance3D.new()
			tm.mesh = tile_mesh
			tm.material_override = mat_a if (gx + gy) % 2 == 0 else mat_b
			tm.position = Vector3((float(gx) - 4.0) * TILE_SPACING, TILE_BASE_Y, (float(gy) - 4.0) * TILE_SPACING)
			# Flat floor slabs RECEIVE shadows from pawns/walls/gifts/pillars without self-shadowing acne stripes!
			tm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			board_root.add_child(tm)
			_tile_meshes[Vector2i(gx, gy)] = tm

	# Inner Honed Stone Threshold Lip framing the 9x9 grid cleanly inside the outer curbs
	var half_span := TILE_SPACING * 4.5 + 0.37
	var half_lip := TILE_SPACING * 4.5 + 0.07
	var lip_len := TILE_SPACING * 9.0 + 0.22
	var lip_mat := _make_board_pbr_mat((arena["pillar_color"] as Color).lightened(0.10), 0.74, 0.0, 0.0, 0.0, 22.0)
	for lspec in [
		[Vector3(0, 0.105, -half_lip), Vector3(lip_len, 0.14, 0.12)],
		[Vector3(0, 0.105, half_lip), Vector3(lip_len, 0.14, 0.12)],
		[Vector3(-half_lip, 0.105, 0), Vector3(0.12, 0.14, lip_len)],
		[Vector3(half_lip, 0.105, 0), Vector3(0.12, 0.14, lip_len)],
	]:
		var lmi := MeshInstance3D.new()
		lmi.mesh = _build_beveled_box_mesh(lspec[1], 0.022)
		lmi.material_override = lip_mat
		lmi.position = lspec[0]
		lmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		board_root.add_child(lmi)

	# 4 Monumental Carved Architectural Stone Corner Columns + Capitals + Antique-Bronze Fire Braziers!
	var pillar_mat := _make_board_pbr_mat((arena["pillar_color"] as Color), 0.75, 0.0, 0.0, 0.0, 20.0)
	var pillar_dark_mat := _make_board_pbr_mat((arena["pillar_color"] as Color).darkened(0.24), 0.80, 0.0, 0.0, 0.0, 22.0)
	var bronze_mat := _make_antique_bronze_mat(Color(0.76, 0.58, 0.25), 0.44, 0.68)
	var dark_bronze_mat := _make_antique_bronze_mat(Color(0.22, 0.18, 0.13), 0.62, 0.42)
	var rune_gold_mat := _make_antique_bronze_mat(Color(0.88, 0.68, 0.28), 0.40, 0.74)

	var ember_mat := StandardMaterial3D.new()
	ember_mat.albedo_color = Color(0.24, 0.09, 0.03)
	ember_mat.roughness = 0.88
	ember_mat.emission_enabled = true
	ember_mat.emission = Color(0.95, 0.36, 0.06)
	ember_mat.emission_energy_multiplier = 0.38

	var prop_glow_col: Color = arena["corner_glow_color"]
	var flame_outer_mat := StandardMaterial3D.new()
	flame_outer_mat.albedo_color = Color(prop_glow_col.r, prop_glow_col.g, prop_glow_col.b, 0.88)
	flame_outer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flame_outer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame_outer_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	flame_outer_mat.albedo_color = Color(
		minf(1.22, prop_glow_col.r * 1.16),
		minf(1.15, prop_glow_col.g * 1.08),
		minf(1.10, prop_glow_col.b * 0.95),
		0.86
	)

	var flame_core_col := prop_glow_col.lerp(Color(1.0, 0.95, 0.66), 0.62)
	var flame_core_mat := StandardMaterial3D.new()
	flame_core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flame_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame_core_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	flame_core_mat.albedo_color = Color(
		minf(1.30, flame_core_col.r * 1.22),
		minf(1.26, flame_core_col.g * 1.18),
		minf(1.18, flame_core_col.b * 1.08),
		0.94
	)

	var corners := [
		Vector3(-half_span - 0.14, 0.0, -half_span - 0.14),
		Vector3(half_span + 0.14, 0.0, -half_span - 0.14),
		Vector3(-half_span - 0.14, 0.0, half_span + 0.14),
		Vector3(half_span + 0.14, 0.0, half_span + 0.14),
	]
	var col_cap_hi_mesh := _build_beveled_box_mesh(Vector3(0.96, 0.28, 0.96), 0.038)
	var col_cap_lo_mesh := _build_beveled_box_mesh(Vector3(0.84, 0.20, 0.84), 0.032)
	var col_plinth_mesh := _build_beveled_box_mesh(Vector3(0.84, 0.68, 0.84), 0.052)
	var col_seat_mesh := _build_beveled_box_mesh(Vector3(0.62, 0.07, 0.62), 0.020)

	var flame_halo_mat := StandardMaterial3D.new()
	flame_halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flame_halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame_halo_mat.albedo_color = Color(prop_glow_col.r, prop_glow_col.g * 0.85, prop_glow_col.b * 0.5, 0.22)

	var prop_type: String = str(arena.get("corner_prop_type", "brazier"))
	var pagoda_wood_mat := _make_board_pbr_mat(Color(0.32, 0.16, 0.11), 0.72, 0.0, 0.0, 0.0, 24.0)
	var pagoda_roof_mat := _make_board_pbr_mat(Color(0.34, 0.35, 0.37), 0.70, 0.0, 0.0, 0.0, 24.0)
	var shoji_glow_mat := StandardMaterial3D.new()
	shoji_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shoji_glow_mat.albedo_color = Color(1.24, 0.92, 0.40, 1.0)

	# Register corner emissives so braziers, street lamps, pagoda lanterns & armillary orbs glow warmly at Dusk/Night!
	_corner_emissive_mats.append({"mat": flame_outer_mat, "base": flame_outer_mat.albedo_color, "alpha_boost": 0.08})
	_corner_emissive_mats.append({"mat": flame_core_mat, "base": flame_core_mat.albedo_color, "alpha_boost": 0.04})
	_corner_emissive_mats.append({"mat": flame_halo_mat, "base": flame_halo_mat.albedo_color, "alpha_boost": 0.22})
	_corner_emissive_mats.append({"mat": shoji_glow_mat, "base": shoji_glow_mat.albedo_color, "alpha_boost": 0.0})

	for cpos in corners:
		# 1. Clean Floating Corner Base Cap (NO long legs descending beneath the plateau!)
		var cap_hi := MeshInstance3D.new()
		cap_hi.mesh = col_cap_hi_mesh
		cap_hi.material_override = pillar_mat
		cap_hi.position = cpos + Vector3(0, -0.22, 0)
		board_root.add_child(cap_hi)

		var cap_lo := MeshInstance3D.new()
		cap_lo.mesh = col_cap_lo_mesh
		cap_lo.material_override = pillar_dark_mat
		cap_lo.position = cpos + Vector3(0, -0.45, 0)
		board_root.add_child(cap_lo)

		# 2. Square Carved Stone Corner Capital Plinth + Recessed Stone Seat
		var plinth := MeshInstance3D.new()
		plinth.mesh = col_plinth_mesh
		plinth.material_override = pillar_mat
		plinth.position = cpos + Vector3(0, 0.28, 0)
		board_root.add_child(plinth)

		var inset_seat := MeshInstance3D.new()
		inset_seat.mesh = col_seat_mesh
		inset_seat.material_override = pillar_dark_mat
		inset_seat.position = cpos + Vector3(0, 0.63, 0)
		board_root.add_child(inset_seat)

		if prop_type == "pagoda_lantern":
			# 3A. Sculpted 3D Japanese Stone & Timber Toro Pagoda Lantern (Sanctuaire Sakura reference!)
			var lantern_root := Node3D.new()
			lantern_root.position = cpos + Vector3(0, 0.64, 0)
			if cpos.z > 0.0:
				lantern_root.rotation_degrees.x = -12.0
			board_root.add_child(lantern_root)

			var l_base := MeshInstance3D.new()
			l_base.mesh = _build_beveled_box_mesh(Vector3(0.50, 0.09, 0.50), 0.022)
			l_base.material_override = pillar_mat
			l_base.position = Vector3(0, 0.04, 0)
			lantern_root.add_child(l_base)

			var l_neck := MeshInstance3D.new()
			l_neck.mesh = _build_beveled_box_mesh(Vector3(0.38, 0.08, 0.38), 0.018)
			l_neck.material_override = pillar_dark_mat
			l_neck.position = Vector3(0, 0.11, 0)
			lantern_root.add_child(l_neck)

			# Warm glowing shoji lantern core + soft amber lantern halo + 4 dark wooden corner posts + 4-pane lattice grid
			var shoji := MeshInstance3D.new()
			var shoji_bm := BoxMesh.new()
			shoji_bm.size = Vector3(0.30, 0.34, 0.30)
			shoji.mesh = shoji_bm
			shoji.material_override = shoji_glow_mat
			shoji.position = Vector3(0, 0.31, 0)
			shoji.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			lantern_root.add_child(shoji)

			var l_halo := MeshInstance3D.new()
			var lh_m := SphereMesh.new()
			lh_m.radius = 0.29
			lh_m.height = 0.48
			lh_m.radial_segments = 12
			lh_m.rings = 8
			l_halo.mesh = lh_m
			l_halo.material_override = flame_halo_mat
			l_halo.position = Vector3(0, 0.31, 0)
			l_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			lantern_root.add_child(l_halo)

			var post_bm := BoxMesh.new()
			post_bm.size = Vector3(0.044, 0.36, 0.044)
			for px_s in [-1.0, 1.0]:
				for pz_s in [-1.0, 1.0]:
					var lpost := MeshInstance3D.new()
					lpost.mesh = post_bm
					lpost.material_override = pagoda_wood_mat
					lpost.position = Vector3(float(px_s) * 0.152, 0.31, float(pz_s) * 0.152)
					lantern_root.add_child(lpost)

			var h_mull := MeshInstance3D.new()
			var hm_b := BoxMesh.new()
			hm_b.size = Vector3(0.325, 0.024, 0.325)
			h_mull.mesh = hm_b
			h_mull.material_override = pagoda_wood_mat
			h_mull.position = Vector3(0, 0.31, 0)
			lantern_root.add_child(h_mull)

			for v_rot in [0.0, 90.0]:
				var v_mull := MeshInstance3D.new()
				var vm_b := BoxMesh.new()
				vm_b.size = Vector3(0.024, 0.34, 0.325)
				v_mull.mesh = vm_b
				v_mull.material_override = pagoda_wood_mat
				v_mull.position = Vector3(0, 0.31, 0)
				v_mull.rotation_degrees.y = float(v_rot)
				lantern_root.add_child(v_mull)

			# Tiered sweeping Japanese Pagoda Roof (Kasa) + Houju Finial
			var roof_eave := MeshInstance3D.new()
			roof_eave.mesh = _build_beveled_box_mesh(Vector3(0.56, 0.065, 0.56), 0.024)
			roof_eave.material_override = pagoda_roof_mat
			roof_eave.position = Vector3(0, 0.51, 0)
			lantern_root.add_child(roof_eave)

			var roof_mid := MeshInstance3D.new()
			roof_mid.mesh = _build_beveled_box_mesh(Vector3(0.42, 0.075, 0.42), 0.024)
			roof_mid.material_override = pagoda_roof_mat
			roof_mid.position = Vector3(0, 0.575, 0)
			lantern_root.add_child(roof_mid)

			var roof_top := MeshInstance3D.new()
			roof_top.mesh = _build_beveled_box_mesh(Vector3(0.26, 0.075, 0.26), 0.022)
			roof_top.material_override = pagoda_roof_mat
			roof_top.position = Vector3(0, 0.64, 0)
			lantern_root.add_child(roof_top)

			var finial := MeshInstance3D.new()
			var fin_m := CylinderMesh.new()
			fin_m.top_radius = 0.012
			fin_m.bottom_radius = 0.068
			fin_m.height = 0.13
			fin_m.radial_segments = 12
			finial.mesh = fin_m
			finial.material_override = pillar_mat
			finial.position = Vector3(0, 0.72, 0)
			lantern_root.add_child(finial)
		elif prop_type == "paris_lamp":
			# 3C. Classic Wrought-Iron Parisian Street Lantern (Paris Lumière reference!)
			var lamp_root := Node3D.new()
			lamp_root.position = cpos + Vector3(0, 0.64, 0)
			if cpos.z > 0.0:
				lamp_root.rotation_degrees.x = -12.0
			board_root.add_child(lamp_root)

			var iron_mat := _make_antique_bronze_mat(Color(0.20, 0.22, 0.25), 0.46, 0.64)
			var lp_base := MeshInstance3D.new()
			var lpb_m := CylinderMesh.new()
			lpb_m.top_radius = 0.14
			lpb_m.bottom_radius = 0.24
			lpb_m.height = 0.16
			lpb_m.radial_segments = 12
			lp_base.mesh = lpb_m
			lp_base.material_override = iron_mat
			lp_base.position = Vector3(0, 0.08, 0)
			lamp_root.add_child(lp_base)

			var lp_glass := MeshInstance3D.new()
			var lpg_m := CylinderMesh.new()
			lpg_m.top_radius = 0.17
			lpg_m.bottom_radius = 0.12
			lpg_m.height = 0.34
			lpg_m.radial_segments = 6
			lp_glass.mesh = lpg_m
			lp_glass.material_override = shoji_glow_mat
			lp_glass.position = Vector3(0, 0.33, 0)
			lp_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			lamp_root.add_child(lp_glass)

			var lp_halo := MeshInstance3D.new()
			var lph_m := SphereMesh.new()
			lph_m.radius = 0.28
			lph_m.height = 0.44
			lph_m.radial_segments = 12
			lph_m.rings = 8
			lp_halo.mesh = lph_m
			lp_halo.material_override = flame_halo_mat
			lp_halo.position = Vector3(0, 0.33, 0)
			lp_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			lamp_root.add_child(lp_halo)

			var lp_cap := MeshInstance3D.new()
			var lpc_m := CylinderMesh.new()
			lpc_m.top_radius = 0.02
			lpc_m.bottom_radius = 0.23
			lpc_m.height = 0.18
			lpc_m.radial_segments = 6
			lp_cap.mesh = lpc_m
			lp_cap.material_override = iron_mat
			lp_cap.position = Vector3(0, 0.58, 0)
			lamp_root.add_child(lp_cap)

			var lp_fin := MeshInstance3D.new()
			var lpf_m := SphereMesh.new()
			lpf_m.radius = 0.045
			lpf_m.height = 0.09
			lp_fin.mesh = lpf_m
			lp_fin.material_override = bronze_mat
			lp_fin.position = Vector3(0, 0.69, 0)
			lamp_root.add_child(lp_fin)
		elif prop_type == "steampunk_lantern":
			# 3D. Victorian Brass & Copper Boiler Steam Lantern (Cité Steampunk reference!)
			var st_root := Node3D.new()
			st_root.position = cpos + Vector3(0, 0.64, 0)
			if cpos.z > 0.0:
				st_root.rotation_degrees.x = -12.0
			board_root.add_child(st_root)

			var st_base := MeshInstance3D.new()
			var stb_m := CylinderMesh.new()
			stb_m.top_radius = 0.22
			stb_m.bottom_radius = 0.26
			stb_m.height = 0.14
			stb_m.radial_segments = 14
			st_base.mesh = stb_m
			st_base.material_override = bronze_mat
			st_base.position = Vector3(0, 0.07, 0)
			st_root.add_child(st_base)

			var st_core := MeshInstance3D.new()
			var stc_m := CylinderMesh.new()
			stc_m.top_radius = 0.16
			stc_m.bottom_radius = 0.16
			stc_m.height = 0.34
			stc_m.radial_segments = 12
			st_core.mesh = stc_m
			st_core.material_override = shoji_glow_mat
			st_core.position = Vector3(0, 0.30, 0)
			st_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			st_root.add_child(st_core)

			var st_cage_m := CylinderMesh.new()
			st_cage_m.top_radius = 0.022
			st_cage_m.bottom_radius = 0.022
			st_cage_m.height = 0.36
			st_cage_m.radial_segments = 6
			for bi in range(4):
				var ang_b := float(bi) * PI * 0.5 + 0.785
				var bar_mi := MeshInstance3D.new()
				bar_mi.mesh = st_cage_m
				bar_mi.material_override = dark_bronze_mat
				bar_mi.position = Vector3(cos(ang_b) * 0.19, 0.30, sin(ang_b) * 0.19)
				st_root.add_child(bar_mi)

			var st_dome := MeshInstance3D.new()
			var std_m := SphereMesh.new()
			std_m.radius = 0.22
			std_m.height = 0.22
			std_m.radial_segments = 14
			std_m.rings = 8
			st_dome.mesh = std_m
			st_dome.material_override = bronze_mat
			st_dome.position = Vector3(0, 0.49, 0)
			st_root.add_child(st_dome)

			var st_chim := MeshInstance3D.new()
			var stch_m := CylinderMesh.new()
			stch_m.top_radius = 0.055
			stch_m.bottom_radius = 0.075
			stch_m.height = 0.14
			st_chim.mesh = stch_m
			st_chim.material_override = dark_bronze_mat
			st_chim.position = Vector3(0, 0.64, 0)
			st_root.add_child(st_chim)
		elif prop_type == "armillary_orb":
			# 3E. Golden Celestial Armillary Astrolabe Sphere (Observatoire Céleste reference!)
			var arm_root := Node3D.new()
			arm_root.position = cpos + Vector3(0, 0.64, 0)
			board_root.add_child(arm_root)

			var arm_ped := MeshInstance3D.new()
			var ap_m := CylinderMesh.new()
			ap_m.top_radius = 0.14
			ap_m.bottom_radius = 0.22
			ap_m.height = 0.14
			ap_m.radial_segments = 14
			arm_ped.mesh = ap_m
			arm_ped.material_override = rune_gold_mat
			arm_ped.position = Vector3(0, 0.07, 0)
			arm_root.add_child(arm_ped)

			var star_core := MeshInstance3D.new()
			var sc_m := SphereMesh.new()
			sc_m.radius = 0.105
			sc_m.height = 0.21
			sc_m.radial_segments = 12
			sc_m.rings = 8
			star_core.mesh = sc_m
			star_core.material_override = shoji_glow_mat
			star_core.position = Vector3(0, 0.42, 0)
			star_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			arm_root.add_child(star_core)

			var arm_halo := MeshInstance3D.new()
			var ah_m := SphereMesh.new()
			ah_m.radius = 0.25
			ah_m.height = 0.50
			ah_m.radial_segments = 12
			ah_m.rings = 8
			arm_halo.mesh = ah_m
			arm_halo.material_override = flame_halo_mat
			arm_halo.position = Vector3(0, 0.42, 0)
			arm_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			arm_root.add_child(arm_halo)

			var ring_tm := TorusMesh.new()
			ring_tm.inner_radius = 0.24
			ring_tm.outer_radius = 0.285
			ring_tm.rings = 18
			ring_tm.ring_segments = 8
			for r_rot in [Vector3(0, 0, 0), Vector3(90, 25, 0), Vector3(58, -35, 42)]:
				var r_mi := MeshInstance3D.new()
				r_mi.mesh = ring_tm
				r_mi.material_override = rune_gold_mat
				r_mi.position = Vector3(0, 0.42, 0)
				r_mi.rotation_degrees = r_rot
				arm_root.add_child(r_mi)
		else:
			# 3B. Sculpted Antique-Bronze Brazier Bowl + Ember Bed + Visible Multi-Tongue Contained Warm Fire
			var b_foot := MeshInstance3D.new()
			var b_foot_m := CylinderMesh.new()
			b_foot_m.top_radius = 0.16
			b_foot_m.bottom_radius = 0.21
			b_foot_m.height = 0.09
			b_foot_m.radial_segments = 16
			b_foot.mesh = b_foot_m
			b_foot.material_override = bronze_mat
			b_foot.position = cpos + Vector3(0, 0.69, 0)
			board_root.add_child(b_foot)

			var b_bowl := MeshInstance3D.new()
			var b_bowl_m := CylinderMesh.new()
			b_bowl_m.top_radius = 0.30
			b_bowl_m.bottom_radius = 0.16
			b_bowl_m.height = 0.18
			b_bowl_m.radial_segments = 18
			b_bowl.mesh = b_bowl_m
			b_bowl.material_override = bronze_mat
			b_bowl.position = cpos + Vector3(0, 0.81, 0)
			board_root.add_child(b_bowl)

			var b_rim := MeshInstance3D.new()
			var b_rim_m := TorusMesh.new()
			b_rim_m.inner_radius = 0.24
			b_rim_m.outer_radius = 0.315
			b_rim_m.rings = 18
			b_rim_m.ring_segments = 10
			b_rim.mesh = b_rim_m
			b_rim.material_override = bronze_mat
			b_rim.position = cpos + Vector3(0, 0.90, 0)
			b_rim.scale = Vector3(1.0, 0.44, 1.0)
			board_root.add_child(b_rim)

			var embers := MeshInstance3D.new()
			var emb_m := CylinderMesh.new()
			emb_m.top_radius = 0.24
			emb_m.bottom_radius = 0.21
			emb_m.height = 0.04
			emb_m.radial_segments = 14
			embers.mesh = emb_m
			embers.material_override = ember_mat
			embers.position = cpos + Vector3(0, 0.89, 0)
			embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			board_root.add_child(embers)

			var flame_holder := Node3D.new()
			flame_holder.position = cpos + Vector3(0, 0.90, 0)
			if cpos.z > 0.0:
				flame_holder.rotation_degrees.x = -24.0
			board_root.add_child(flame_holder)
			torch_flames.append(flame_holder)

			var halo_mi := MeshInstance3D.new()
			var halo_m := SphereMesh.new()
			halo_m.radius = 0.30
			halo_m.height = 0.56
			halo_m.radial_segments = 12
			halo_m.rings = 8
			halo_mi.mesh = halo_m
			halo_mi.material_override = flame_halo_mat
			halo_mi.position = Vector3(0, 0.22, 0)
			halo_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			flame_holder.add_child(halo_mi)

			var main_cone := MeshInstance3D.new()
			var mc_m := CylinderMesh.new()
			mc_m.top_radius = 0.014
			mc_m.bottom_radius = 0.19
			mc_m.height = 0.54
			mc_m.radial_segments = 12
			main_cone.mesh = mc_m
			main_cone.material_override = flame_outer_mat
			main_cone.position = Vector3(0, 0.26, 0)
			main_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			flame_holder.add_child(main_cone)

			for tongue_spec in [
				[Vector3(-0.09, 0.19, 0.04), Vector3(10.0, 0.0, 18.0), 0.76],
				[Vector3(0.09, 0.18, -0.04), Vector3(-10.0, 0.0, -17.0), 0.74],
				[Vector3(0.02, 0.20, 0.09), Vector3(16.0, 0.0, -6.0), 0.70],
				[Vector3(-0.02, 0.19, -0.09), Vector3(-18.0, 0.0, 7.0), 0.72],
			]:
				var tg := MeshInstance3D.new()
				tg.mesh = mc_m
				tg.material_override = flame_outer_mat
				tg.position = tongue_spec[0]
				tg.rotation_degrees = tongue_spec[1]
				var tsc: float = float(tongue_spec[2])
				tg.scale = Vector3(tsc, tsc, tsc)
				tg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				flame_holder.add_child(tg)

			var core_cone := MeshInstance3D.new()
			var cc_m := CylinderMesh.new()
			cc_m.top_radius = 0.012
			cc_m.bottom_radius = 0.125
			cc_m.height = 0.38
			cc_m.radial_segments = 10
			core_cone.mesh = cc_m
			core_cone.material_override = flame_core_mat
			core_cone.position = Vector3(0, 0.19, 0)
			core_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			flame_holder.add_child(core_cone)

			var spark_m := SphereMesh.new()
			spark_m.radius = 0.024
			spark_m.height = 0.048
			for sp_off in [Vector3(-0.07, 0.44, -0.03), Vector3(0.06, 0.52, 0.02), Vector3(0.0, 0.58, -0.04)]:
				var spk := MeshInstance3D.new()
				spk.mesh = spark_m
				spk.material_override = flame_core_mat
				spk.position = sp_off
				spk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				flame_holder.add_child(spk)

		var light := OmniLight3D.new()
		light.light_color = arena["corner_light_color"]
		light.light_energy = clampf(float(arena["corner_light_energy"]), 0.30, 0.52)
		light.set_meta("base_energy", light.light_energy)
		light.set_meta("tod_mul", 1.0)
		light.omni_range = 3.9
		light.position = cpos + Vector3(0, 1.18, 0)
		var init_fx_q := GraphicsQualityManager.normalize_quality(str(GameState.app_settings.get("fx_quality", "medium")))
		light.visible = bool(GraphicsQualityManager.get_profile(init_fx_q).get("corner_omni_lights", true))
		board_root.add_child(light)
		_corner_lights.append(light)

	_build_arena_decor_3d(half_span, arena)

	# Compact repeated static architectural ornaments into GPU MultiMesh batches & apply LOD / shadow culling
	if RenderingManager != null:
		var protected_board_nodes: Array = [
			pawns_root, walls_root, gifts_root, traps_root, turrets_root,
			highlights_root, vfx_root, _specials_root, _goal_camps_root, wall_preview_node,
		]
		for tm_v in _tile_meshes.values():
			protected_board_nodes.append(tm_v)
		for tf_v in torch_flames:
			protected_board_nodes.append(tf_v)
		for orb_v: Dictionary in _decor_orbiters:
			if orb_v.has("node"):
				protected_board_nodes.append(orb_v["node"])
		RenderingManager.optimize_arena_geometry(board_root, arena, protected_board_nodes)

	# Frame camera so the legless floating 9x9 plateau hovers gracefully over the surrounding DoF world!
	_cam_base_pos = Vector3(0.0, 18.2, 13.7)
	_cam_base_look = Vector3(0.0, -0.18, 0.42)
	camera.position = _cam_base_pos
	camera.fov = 38.0
	camera.look_at(_cam_base_look, Vector3.UP)

func _build_arena_decor_3d(_half_span: float, _arena: Dictionary) -> void:
	# Pure architectural stone silhouette: ZERO floating side islands, ZERO neon under-rings or lava bars!
	var decor_root := Node3D.new()
	decor_root.name = "ArenaDecorRoot"
	board_root.add_child(decor_root)

func _build_sky_backdrop_3d() -> void:
	var bp: String = str(_active_arena.get("backdrop_path", "res://assets/ui/bg_arena_sky.jpg"))
	if not ResourceLoader.exists(bp):
		bp = "res://assets/ui/bg_arena_sky.jpg"
	if not ResourceLoader.exists(bp):
		return
	var tex: Texture2D = ArenaAssetLoader.get_or_load_texture(bp)
	if tex == null:
		return
	_sky_backdrop_tex_aspect = float(maxi(1, tex.get_width())) / float(maxi(1, tex.get_height()))
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	var mat := ShaderMaterial.new()
	mat.shader = ARENA_WORLD_BLUR_SHADER
	mat.set_shader_parameter("backdrop_tex", tex)
	var cur_fx_q := GraphicsQualityManager.normalize_quality(str(GameState.app_settings.get("fx_quality", GraphicsQualityManager.PROFILE_HIGH_QUALITY)))
	mat.set_shader_parameter("quality_tier", GraphicsQualityManager.get_backdrop_dof_tier(cur_fx_q))
	# Bind dedicated pixel-aligned Night Vista painting (bg_<arena>_night.jpg) for genuine Day -> Sunset -> Starlit Night transition!
	var night_bp: String = str(_active_arena.get("night_backdrop_path", bp.replace(".jpg", "_night.jpg")))
	if ResourceLoader.exists(night_bp):
		var night_tex: Texture2D = ArenaAssetLoader.get_or_load_texture(night_bp)
		if night_tex != null:
			mat.set_shader_parameter("night_backdrop_tex", night_tex)
			mat.set_shader_parameter("has_night_tex", 1.0)
	else:
		mat.set_shader_parameter("has_night_tex", 0.0)
	mat.set_shader_parameter("tint_color", _active_arena.get("backdrop_tint", Color(1.0, 1.0, 1.0, 1.0)))
	mat.set_shader_parameter("blur_radius", float(_active_arena.get("backdrop_blur", 0.0024)))
	mat.set_shader_parameter("dof_depth_gradient", 0.55)
	mat.set_shader_parameter("bg_contrast_sep", 0.045)
	mat.set_shader_parameter("vignette_strength", 0.08)
	mat.set_shader_parameter("sat_boost", float(_active_arena.get("backdrop_sat", 0.98)))
	mat.set_shader_parameter("uv_scale", _active_arena.get("backdrop_uv_scale", Vector2.ONE))
	mat.set_shader_parameter("uv_offset", _active_arena.get("backdrop_uv_offset", Vector2.ZERO))
	mat.set_shader_parameter("aspect_uv_scale", Vector2.ONE)

	_sky_backdrop_mat = mat
	_sky_backdrop_quad = MeshInstance3D.new()
	_sky_backdrop_quad.name = "SkyBackdropQuad"
	_sky_backdrop_quad.mesh = quad
	_sky_backdrop_quad.material_override = mat
	_sky_backdrop_quad.position = Vector3(0.0, 0.0, -85.0)
	_sky_backdrop_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	camera.add_child(_sky_backdrop_quad)
	_sky_backdrop_last_vp = Vector2.ZERO
	_update_sky_backdrop_scale()
	_apply_time_of_day_lighting()

func _update_sky_backdrop_scale() -> void:
	if _sky_backdrop_quad == null or camera == null:
		return
	var vp := get_viewport()
	if vp == null:
		return
	var vp_size := vp.get_visible_rect().size
	if vp_size.x < 10.0 or vp_size.y < 10.0:
		return
	if vp_size != _sky_backdrop_last_vp:
		_sky_backdrop_last_vp = vp_size
		var framing := ArenaInputController.compute_16_9_arena_framing(
			vp_size,
			_sky_backdrop_tex_aspect,
			ArenaInputController.REF_VERTICAL_FOV_DEG,
			ArenaInputController.BACKDROP_DISTANCE
		)
		camera.fov = float(framing["fov"])
		_sky_backdrop_quad.scale = framing["quad_scale"] as Vector3
		if _sky_backdrop_mat != null:
			_sky_backdrop_mat.set_shader_parameter("aspect_uv_scale", framing["aspect_uv_scale"] as Vector2)
	_update_hud_safe_area_margins(vp)

func _update_hud_safe_area_margins(vp: Viewport) -> void:
	if _hud_root_margin == null or vp == null:
		return
	var vp_size := vp.get_visible_rect().size
	if vp_size == _hud_last_safe_vp and ArenaInputController.simulated_safe_insets == _hud_last_safe_sim:
		return
	_hud_last_safe_vp = vp_size
	_hud_last_safe_sim = ArenaInputController.simulated_safe_insets
	var m := ArenaInputController.compute_safe_margins(vp, 18, 12, 18, 0)
	_hud_root_margin.add_theme_constant_override("margin_left", int(m["left"]))
	_hud_root_margin.add_theme_constant_override("margin_top", int(m["top"]))
	_hud_root_margin.add_theme_constant_override("margin_right", int(m["right"]))
	_hud_root_margin.add_theme_constant_override("margin_bottom", int(m["bottom"]))

func _add_goal_edge_strips() -> void:
	if _goal_camps_root != null and is_instance_valid(_goal_camps_root):
		_goal_camps_root.queue_free()
	_goal_camps_root = Node3D.new()
	_goal_camps_root.name = "GoalCampsRoot"
	board_root.add_child(_goal_camps_root)
	_goal_camp_pulse_mats.clear()

	# Reset all 81 stone slabs to their base veined stone materials (leaving 4 corner slabs neutral in 4-side mode!)
	if _tile_base_mats.size() >= 2:
		for gkey in _tile_meshes:
			var coord: Vector2i = gkey
			var tmi: MeshInstance3D = _tile_meshes[gkey]
			tmi.material_override = _tile_base_mats[(coord.x + coord.y) % 2]

	var half_span := TILE_SPACING * 4.5 + 0.37
	var strip_len := TILE_SPACING * 8.66
	var tile_w := TILE_SPACING - 0.10
	var is_same_camp := (logic.team_mode == "2v2_camp")
	var has_four_sides := (logic.players.size() > 2) and not is_same_camp
	var built_sides: Dictionary = {}

	var bronze_mat := _make_antique_bronze_mat(Color(0.76, 0.58, 0.25), 0.44, 0.68)
	var dark_bronze_mat := _make_antique_bronze_mat(Color(0.22, 0.18, 0.13), 0.62, 0.42)
	var rim_col: Color = _active_arena["rim_color"]
	var neutral_curb_mat := _make_board_pbr_mat(rim_col, 0.74, 0.0, 0.0, 0.0, 20.0, 0.0, rim_col.darkened(0.24))
	var use_uniform_curbs: bool = bool(_active_arena.get("uniform_curbs", false))

	for pl in logic.players:
		var pid: int = int(pl["id"])
		var raw_col: Color = pl.get("team_color", pl["color"]) if is_same_camp else pl["color"]
		# Harmonize saturated team colors into natural matte mineral-pigmented architectural stone!
		var stone_col := raw_col.lerp(Color(0.56, 0.53, 0.48), 0.22)
		var is_y_goal: bool = (str(pl["goal_axis"]) == "y")
		var gval: int = int(pl["goal_val"])
		var dir_sign: float = 1.0 if gval == 8 else -1.0
		var side_key := "%s_%d" % [str(pl["goal_axis"]), gval]

		# Subtle home-pad inlay ring on starting tile
		var sp_world := grid_to_world(pl["start_pos"])
		var sp_ring := MeshInstance3D.new()
		var sp_tm := TorusMesh.new()
		sp_tm.inner_radius = 0.29
		sp_tm.outer_radius = 0.34
		var sp_mat := StandardMaterial3D.new()
		sp_mat.albedo_color = Color(raw_col.r, raw_col.g, raw_col.b, 0.44 if is_same_camp else 0.36)
		sp_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sp_mat.emission_enabled = true
		sp_mat.emission = raw_col
		sp_mat.emission_energy_multiplier = 0.45
		sp_mat.roughness = 0.48
		sp_ring.mesh = sp_tm
		sp_ring.material_override = sp_mat
		sp_ring.position = Vector3(sp_world.x, 0.115, sp_world.z)
		sp_ring.scale = Vector3(1.0, 0.20, 1.0)
		sp_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_goal_camps_root.add_child(sp_ring)

		if built_sides.has(side_key):
			_goal_camp_pulse_mats[pid] = built_sides[side_key]
			continue

		# 1. Matte Pigmented Architectural Stone Materials (or Uniform Civic Marble / Redwood Curbs when uniform_curbs is true!)
		var curb_stone_mat: ShaderMaterial = neutral_curb_mat if use_uniform_curbs else _make_board_pbr_mat(stone_col.darkened(0.06), 0.75, 0.0, 0.0, 0.0, 22.0, 0.0, stone_col.darkened(0.28))
		var tile_camp_a := _make_board_pbr_mat(stone_col.lightened(0.03), 0.74, 0.0, tile_w * 0.5, 0.36, 20.0, 0.0, stone_col.darkened(0.22))
		var tile_camp_b := _make_board_pbr_mat(stone_col.darkened(0.05), 0.76, 0.0, tile_w * 0.5, 0.38, 22.0, 0.0, stone_col.lightened(0.18))

		var mats_entry := [tile_camp_a if use_uniform_curbs else curb_stone_mat, tile_camp_a, tile_camp_b]
		_goal_camp_pulse_mats[pid] = mats_entry
		built_sides[side_key] = mats_entry

		# 2. 3 Segmented Matte Stone/Timber Curb Slabs + Antique-Bronze Center Handle & Clasp
		_build_curb_side_with_bronze_handle(_goal_camps_root, curb_stone_mat, bronze_mat, dark_bronze_mat, is_y_goal, dir_sign, half_span, strip_len)

		# 3. Color the 7 Goal-Row Stone Slabs (1..7 in 4-side mode -> 4 corner tiles stay neutral travertine!)
		var start_idx := 1 if has_four_sides else 0
		var end_idx := 7 if has_four_sides else 8
		for idx in range(start_idx, end_idx + 1):
			var gtile := Vector2i(idx, gval) if is_y_goal else Vector2i(gval, idx)
			if _tile_meshes.has(gtile):
				var tmi: MeshInstance3D = _tile_meshes[gtile]
				tmi.material_override = tile_camp_a if ((gtile.x + gtile.y) % 2 == 0) else tile_camp_b

		# 4. Crisp Inlaid Directional Chevrons across EVERY Goal Slab (all 7 slabs in 4-side mode!)
		var chev_tint := Color(0.97, 0.96, 0.94).lerp(raw_col.lightened(0.55), 0.32)
		var chev_mat := StandardMaterial3D.new()
		chev_mat.albedo_color = chev_tint
		chev_mat.roughness = 0.48
		chev_mat.metallic = 0.05
		chev_mat.emission_enabled = true
		chev_mat.emission = chev_tint
		chev_mat.emission_energy_multiplier = 0.24

		var wing_m := _build_beveled_box_mesh(Vector3(0.25, 0.026, 0.074), 0.010)
		var yaw_deg := 0.0
		if is_y_goal:
			yaw_deg = 0.0 if gval == 8 else 180.0
		else:
			yaw_deg = 90.0 if gval == 8 else -90.0

		var chev_start := -3 if has_four_sides else -4
		var chev_end := 3 if has_four_sides else 4
		for ch_idx in range(chev_start, chev_end + 1):
			var chev := Node3D.new()
			var lateral := float(ch_idx) * TILE_SPACING
			if is_y_goal:
				chev.position = Vector3(lateral, 0.121, (float(gval) - 4.0) * TILE_SPACING - dir_sign * 0.04)
			else:
				chev.position = Vector3((float(gval) - 4.0) * TILE_SPACING - dir_sign * 0.04, 0.121, lateral)
			chev.rotation_degrees.y = yaw_deg
			_goal_camps_root.add_child(chev)

			var wl := MeshInstance3D.new()
			wl.mesh = wing_m
			wl.material_override = chev_mat
			wl.position = Vector3(-0.080, 0, 0)
			wl.rotation_degrees.y = -36.0
			wl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			chev.add_child(wl)

			var wr := MeshInstance3D.new()
			wr.mesh = wing_m
			wr.material_override = chev_mat
			wr.position = Vector3(0.080, 0, 0)
			wr.rotation_degrees.y = 36.0
			wr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			chev.add_child(wr)

	# 5. Build neutral carved stone 3-segment curbs + antique-bronze handles on any non-goal sides (1v1 / 2v2 Même Camp)
	for side_def in [
		["y_0", true, -1.0],
		["y_8", true, 1.0],
		["x_0", false, -1.0],
		["x_8", false, 1.0],
	]:
		if not built_sides.has(str(side_def[0])):
			_build_curb_side_with_bronze_handle(_goal_camps_root, neutral_curb_mat, bronze_mat, dark_bronze_mat, bool(side_def[1]), float(side_def[2]), half_span, strip_len)

	# 6. Inlaid Carved Corner Tile Medallions on the 4 neutral corner slabs (La Concorde 8-pointed Star & Sanctuaire Sakura 5-petal Crest!)
	var med_kind: String = str(_active_arena.get("corner_medallion", ""))
	if has_four_sides and not med_kind.is_empty():
		_build_corner_tile_medallions(med_kind, bronze_mat)

func _build_corner_tile_medallions(med_kind: String, bronze_mat: Material) -> void:
	var corner_coords: Array[Vector2i] = [
		Vector2i(0, 0), Vector2i(8, 0), Vector2i(0, 8), Vector2i(8, 8)
	]
	var ring_m := TorusMesh.new()
	ring_m.inner_radius = 0.31
	ring_m.outer_radius = 0.355
	ring_m.rings = 24
	ring_m.ring_segments = 8

	var sakura_stone_mat := _make_antique_bronze_mat(Color(0.54, 0.48, 0.40), 0.62, 0.34)
	var use_mat: Material = sakura_stone_mat if med_kind == "sakura_crest" else bronze_mat

	for cc in corner_coords:
		var holder := Node3D.new()
		holder.position = grid_to_world(cc) + Vector3(0.0, 0.011, 0.0)
		_goal_camps_root.add_child(holder)

		var rmi := MeshInstance3D.new()
		rmi.mesh = ring_m
		rmi.material_override = use_mat
		rmi.scale = Vector3(1.0, 0.18, 1.0)
		rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(rmi)

		if med_kind == "star_rosette":
			# 8-pointed Presidential Compass Star Rosette (La Concorde reference!)
			var ray_long := _build_beveled_box_mesh(Vector3(0.56, 0.018, 0.085), 0.008)
			var ray_diag := _build_beveled_box_mesh(Vector3(0.42, 0.016, 0.070), 0.008)
			for r_ang in [0.0, 90.0]:
				var rl := MeshInstance3D.new()
				rl.mesh = ray_long
				rl.material_override = use_mat
				rl.rotation_degrees.y = float(r_ang)
				rl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				holder.add_child(rl)
			for d_ang in [45.0, 135.0]:
				var rd := MeshInstance3D.new()
				rd.mesh = ray_diag
				rd.material_override = use_mat
				rd.rotation_degrees.y = float(d_ang)
				rd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				holder.add_child(rd)
			var boss := MeshInstance3D.new()
			var bm := CylinderMesh.new()
			bm.top_radius = 0.085
			bm.bottom_radius = 0.105
			bm.height = 0.024
			bm.radial_segments = 16
			boss.mesh = bm
			boss.material_override = use_mat
			boss.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(boss)
		elif med_kind == "sakura_crest":
			# 5-Petal Carved Japanese Sakura Cherry-Blossom Mon Crest (Sanctuaire Sakura reference!)
			var petal_m := CylinderMesh.new()
			petal_m.top_radius = 0.088
			petal_m.bottom_radius = 0.095
			petal_m.height = 0.018
			petal_m.radial_segments = 12
			for pi in range(5):
				var ang := float(pi) * TAU / 5.0 - PI * 0.5
				var pet := MeshInstance3D.new()
				pet.mesh = petal_m
				pet.material_override = use_mat
				pet.position = Vector3(cos(ang) * 0.165, 0.0, sin(ang) * 0.165)
				pet.rotation.y = -ang
				pet.scale = Vector3(1.22, 1.0, 0.78)
				pet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				holder.add_child(pet)
			var stamen := MeshInstance3D.new()
			var stm := TorusMesh.new()
			stm.inner_radius = 0.036
			stm.outer_radius = 0.062
			stm.rings = 14
			stm.ring_segments = 6
			stamen.mesh = stm
			stamen.material_override = use_mat
			stamen.scale = Vector3(1.0, 0.25, 1.0)
			stamen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(stamen)

func _start_match() -> void:
	var is_online := (OnlineMultiplayer != null and OnlineMultiplayer.is_online_match)
	if not is_online:
		GameState.sync_profile_to_slot0()
		GameState.ensure_unique_slot_characters()
	var slots := GameState.get_active_slots()
	var walls_per_player := GameState.get_starting_walls_per_player()
	var aid_active := str(_active_arena.get("id", "ciel_eternel"))
	var mods_on := GameState.arena_modifiers_enabled and not GameState.tutorial_match_active
	var match_seed := OnlineMultiplayer.get_match_rng_seed() if is_online else 0
	var is_2v2 := GameState.team_mode_2v2 and slots.size() >= 4
	var t_mode := GameState.team_mode if slots.size() >= 4 else "ffa"

	_match_table_profile = GameState.roll_match_table_profile()
	_active_mutators.clear()
	_match_turn_duration = GameState.get_turn_duration()
	var apply_league_twists := (not is_online) and (not GameState.tutorial_match_active) and (not is_2v2) and (GameState.game_mode in ["ranked", "local", "solo"])
	if apply_league_twists:
		var raw_muts: Array = _match_table_profile.get("mutators", [])
		for rm in raw_muts:
			if rm is Dictionary:
				_active_mutators.append(rm)
		if GameState.salon_walls_override <= 0:
			walls_per_player = MatchMutatorDirector.compute_starting_walls(walls_per_player, _active_mutators)
		var base_t := float(_match_table_profile.get("turn_time", GameState.get_turn_duration()))
		_match_turn_duration = MatchMutatorDirector.compute_turn_duration(base_t, int(_match_table_profile.get("league_index", 0)), _active_mutators)
		var boss_g: Dictionary = _match_table_profile.get("boss_guardian", {}) if bool(_match_table_profile.get("is_boss_match", false)) else {}
		var nem_g: Dictionary = _match_table_profile.get("nemesis", {}) if bool(_match_table_profile.get("include_nemesis", false)) else {}
		if not boss_g.is_empty() and slots.size() >= 2 and bool(slots[1].get("is_bot", false)):
			var bname := str(boss_g.get("name", "Gardien"))
			slots[1]["name"] = "👑 %s" % bname
			slots[1]["display_name"] = "👑 %s" % bname
		elif not nem_g.is_empty() and slots.size() >= 2 and bool(slots[1].get("is_bot", false)):
			var nname := str(nem_g.get("name", "Némésis"))
			slots[1]["name"] = "☠️ %s" % nname
			slots[1]["display_name"] = "☠️ %s" % nname

	var camp_layout := GameState.consume_match_camp_layout(
		is_online,
		OnlineMultiplayer.get_match_camp_rotation() if is_online else 0,
		OnlineMultiplayer.get_match_camp_mirror() if is_online else false
	)
	logic.setup_game(
		slots, walls_per_player, GameState.powers_enabled, aid_active, mods_on, match_seed, is_2v2, t_mode,
		int(camp_layout.get("rotation", 0)), bool(camp_layout.get("mirror", false))
	)
	if not _active_mutators.is_empty():
		logic.apply_mutators(_active_mutators)
		if MatchMutatorDirector.has_mutator(_active_mutators, "eternal_eclipse"):
			TimeOfDaySystem.set_phase_01(TimeOfDaySystem.PHASE_NIGHT)
	diplomacy.setup_match(logic.players, _match_table_profile, is_2v2)
	_human_habits_live = {"moves": 0, "center": 0, "right": 0, "gifts": 0, "early_walls": 0, "weapons": 0}
	TelemetryClient.set_screen_context("GameArena", aid_active, GameState.game_mode)
	TelemetryClient.track_event("match_start", "gameplay", {
		"arena": aid_active,
		"players": slots.size(),
		"mode": GameState.game_mode,
		"team_mode": t_mode,
		"is_boss": bool(_match_table_profile.get("is_boss_match", false)),
		"mutators": _active_mutators.size(),
	})
	_remote_action_queue.clear()
	_executing_remote = false
	_update_online_badge()
	_add_goal_edge_strips()
	_spawn_arena_special_visuals()
	_setup_match_point_rig()
	if GameState.tutorial_match_active:
		_tutorial_step = 1
		logic.gifts[Vector2i(4, 1)] = ""
	else:
		_tutorial_step = 0

	total_turns = 0
	total_walls_placed = 0
	total_traps_triggered = 0
	total_powers_used = 0
	_night_dialogue_announced = false
	_cam_zoom = 1.0
	_cam_zoom_target = 1.0
	_cam_pan = Vector2.ZERO
	_cam_pan_target = Vector2.ZERO
	_cam_transform_dirty = true
	for fpid in frozen_ice_nodes.keys():
		_clear_frozen_ice_visual(int(fpid), false)
	frozen_ice_nodes.clear()
	_panic_announced.clear()
	_match_point_announced.clear()
	_match_point_target_id = -1
	_active_alliance.clear()
	_grudge_map.clear()
	_prev_leader_id = -1
	_last_snitch_turn = -10
	_last_alliance_turn = -10
	_snitched_leader_dist.clear()
	_cheer_stances.clear()
	_last_finish_banter_turn = -5
	if _dock_play_row != null:
		_dock_play_row.visible = true
	if _human_cheer_bar != null:
		_human_cheer_bar.visible = false
	dialogue_director.reset_match()
	speaking_player_id = -1
	_last_observable_suspect_id = -1
	_human_turn_elapsed = 0.0
	if speech_bubble:
		speech_bubble.visible = false
	match_over = false
	is_busy = false

	# Spawn 3D pawns with their chosen character identity, facing directly toward their target Victory Camp!
	for pl in logic.players:
		var pawn: Pawn3D = PAWN_SCENE.instantiate()
		pawns_root.add_child(pawn)
		var cosmetics: Dictionary = pl.get("cosmetics", GameState.get_cosmetics_for_slot_index(int(pl["id"])))
		pawn.setup(pl["id"], pl["char_id"], pl["color"], pl["accent"], float(pl.get("anim_tempo", 1.0)), cosmetics)
		pawn.position = grid_to_world_seated(pl["pos"])
		var goal_center := Vector2i(4, int(pl["goal_val"])) if str(pl["goal_axis"]) == "y" else Vector2i(int(pl["goal_val"]), 4)
		pawn.set_initial_facing(grid_to_world(goal_center))
		pawn.expression_changed.connect(_on_pawn_expression_changed)
		pawn_nodes[pl["id"]] = pawn
		# In 2v2 Même Camp, add a permanent glowing shared Team-Color base ring under both teammates' feet!
		if logic.team_mode == "2v2_camp":
			var tcol: Color = pl.get("team_color", pl["color"])
			var tr_mi := MeshInstance3D.new()
			tr_mi.name = "TeamCampRing3D"
			var tr_m := TorusMesh.new()
			tr_m.inner_radius = 0.34
			tr_m.outer_radius = 0.44
			tr_mi.mesh = tr_m
			var tr_mat := StandardMaterial3D.new()
			tr_mat.albedo_color = tcol
			tr_mat.emission_enabled = true
			tr_mat.emission = tcol
			tr_mat.emission_energy_multiplier = 1.45
			tr_mat.roughness = 0.22
			tr_mi.material_override = tr_mat
			tr_mi.position = Vector3(0.0, 0.032, 0.0)
			tr_mi.scale = Vector3(1.0, 0.24, 1.0)
			tr_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pawn.add_child(tr_mi)
		# Clean uncluttered 3D character heads: NO ugly floating icons/badges above characters!
		# (Colorblind geometric symbols remain cleanly displayed in the top HUD player cards.)
		# Planche 07 Custom Spawn Entrance FX!
		var norm_cos := CustomizationCatalog.normalize_loadout(cosmetics)
		var sp_id: String = str(norm_cos.get("spawn_fx", "none"))
		if sp_id != "none" and not sp_id.is_empty():
			var sp_item := CustomizationCatalog.get_item(sp_id)
			if not sp_item.is_empty():
				var sp_v := CustomizationCatalog.get_variant(sp_item, str((norm_cos.get("variants", {}) as Dictionary).get("spawn_fx", "")))
				VFX_LAB.call("spawn_custom_spawn_fx", vfx_root, pawn.position, str(sp_item.get("mesh_key", "spawn_beam")), sp_v.get("color", pl["accent"]), sp_v.get("color2", pl["color"]))

	_sync_gift_visuals()
	_sync_colorblind_visuals()
	_sync_tile_depressions(Vector2i(-1, -1), true)
	_rebuild_player_cards()
	if _tutorial_overlay != null:
		_tutorial_overlay.visible = GameState.tutorial_match_active
		if GameState.tutorial_match_active:
			_tutorial_overlay.set_step(1)
	_team_directives.clear()
	_last_team_coord_turn = -4
	if _team_orders_bar != null:
		_team_orders_bar.visible = logic.team_mode_2v2
	ReplayRecorder.start_recording()
	ReplayRecorder.capture_beat()
	_begin_turn(0)
	if logic.team_mode_2v2:
		_trigger_team_kickoff_briefing()
	if is_online and not OnlineMultiplayer.pending_replay_actions.is_empty():
		for ra in OnlineMultiplayer.pending_replay_actions:
			_remote_action_queue.append(ra)
		OnlineMultiplayer.pending_replay_actions.clear()
		_drain_remote_action_queue()

func _track_human_mission(event_key: String, amount: int = 1) -> void:
	var completed := GameState.record_mission_event(event_key, amount)
	for def in completed:
		var mtitle := MissionManager.get_localized_title(def)
		_show_toast("🎯 Mission : %s (+%d Coins !)" % [mtitle, int(def.get("coins", 100))], Color(1.0, 0.88, 0.20))

func _advance_tutorial_if_step(expected_step: int) -> void:
	if not GameState.tutorial_match_active or _tutorial_overlay == null:
		return
	if _tutorial_step != expected_step:
		return
	_tutorial_step += 1
	if _tutorial_step == 3:
		var p0 := logic.players[0]
		if (p0["powers"] as Array).is_empty():
			p0["powers"].append("laser_wall")
		_update_hud()
	if _tutorial_step >= 4:
		var first_time := GameState.complete_tutorial(true)
		GameState.tutorial_match_active = false
		_tutorial_overlay.set_step(4)
		AudioManager.play_sfx("victory", 0.0)
		GameState.trigger_haptic(50)
		if pawn_nodes.has(0):
			_spawn_confetti_vfx(pawn_nodes[0].position + Vector3(0, 0.8, 0))
		if first_time:
			_show_toast("🎓 Tutoriel terminé ! +100 Mawa Coins offerts !", Color(1.0, 0.88, 0.22))
	else:
		AudioManager.play_sfx("gift", 0.05, 0.85)
		_tutorial_overlay.set_step(_tutorial_step)

func _spawn_arena_special_visuals() -> void:
	if _specials_root == null:
		return
	for c in _specials_root.get_children():
		c.queue_free()
	_special_nodes.clear()
	if not logic.arena_modifiers_enabled or logic.arena_specials.is_empty():
		return
	for tile in logic.arena_specials:
		var sp: Dictionary = logic.arena_specials[tile]
		var stype: String = str(sp.get("type", ""))
		var root := Node3D.new()
		root.position = grid_to_world(tile) + Vector3(0, 0.03, 0)
		root.set_meta("special_type", stype)
		_specials_root.add_child(root)
		_special_nodes[tile] = root

		var col := Color(0.28, 0.94, 1.0)
		match stype:
			"wind_boost":
				col = Color(1.0, 0.86, 0.22)
			"magma_geyser":
				col = Color(1.0, 0.34, 0.06)
			"cyber_charge":
				col = Color(0.14, 0.94, 1.0)
			"mirror_ice":
				col = Color(0.42, 0.96, 1.0)
			"spring_vine":
				col = Color(0.22, 0.96, 0.34)
			"star_portal":
				col = Color(0.76, 0.26, 1.0)
			"sakura_breeze":
				col = Color(1.0, 0.56, 0.76)
			"inca_terrace":
				col = Color(0.32, 0.90, 0.44)
			"pharaoh_seal":
				col = Color(0.98, 0.78, 0.24)
			"dragon_bastion":
				col = Color(0.96, 0.48, 0.20)
			"mughal_oasis":
				col = Color(0.98, 0.88, 0.54)
			"eiffel_spark":
				col = Color(0.98, 0.80, 0.30)
			"gladiator_charge":
				col = Color(0.95, 0.64, 0.24)
			"oasis_surge":
				col = Color(0.24, 0.90, 0.84)
			"steam_boost":
				col = Color(0.96, 0.72, 0.24)
			"astral_portal":
				col = Color(0.36, 0.76, 1.0)

		# High-contrast dark obsidian backing collar so bright glowing specials POP on every tile!
		var backing_m := CylinderMesh.new()
		backing_m.top_radius = 0.44
		backing_m.bottom_radius = 0.46
		backing_m.height = 0.032
		var backing_mat := StandardMaterial3D.new()
		backing_mat.albedo_color = Color(0.06, 0.05, 0.14)
		backing_mat.roughness = 0.42
		backing_mat.metallic = 0.55
		var bmi := MeshInstance3D.new()
		bmi.mesh = backing_m
		bmi.material_override = backing_mat
		bmi.position = Vector3(0.0, -0.004, 0.0)
		bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(bmi)

		var ring_m := TorusMesh.new()
		ring_m.inner_radius = 0.29
		ring_m.outer_radius = 0.41
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = col.darkened(0.08)
		rmat.emission_enabled = true
		rmat.emission = col
		rmat.emission_energy_multiplier = 0.98
		rmat.roughness = 0.24
		rmat.metallic = 0.28
		var rmi := MeshInstance3D.new()
		rmi.mesh = ring_m
		rmi.material_override = rmat
		rmi.scale = Vector3(1.0, 0.30, 1.0)
		rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(rmi)
		root.set_meta("ring_mat", rmat)

		var core := MeshInstance3D.new()
		if stype in ["star_portal", "astral_portal", "wind_boost", "sakura_breeze", "inca_terrace", "eiffel_spark", "steam_boost"]:
			var cm := TorusMesh.new()
			cm.inner_radius = 0.14
			cm.outer_radius = 0.22
			core.mesh = cm
			core.position = Vector3(0, 0.14, 0)
			core.scale = Vector3(1.0, 0.35, 1.0)
		elif stype == "magma_geyser":
			var sm := SphereMesh.new()
			sm.radius = 0.24
			sm.height = 0.28
			core.mesh = sm
			core.position = Vector3(0, 0.08, 0)
		else:
			var bm := CylinderMesh.new()
			bm.top_radius = 0.24
			bm.bottom_radius = 0.26
			bm.height = 0.045
			core.mesh = bm
			core.position = Vector3(0, 0.03, 0)
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = Color(col.r * 0.85, col.g * 0.85, col.b * 0.85, 0.72)
		cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cmat.emission_enabled = true
		cmat.emission = col
		cmat.emission_energy_multiplier = 0.82
		core.material_override = cmat
		core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(core)
		root.set_meta("core_node", core)
		root.set_meta("core_mat", cmat)

		# 3D Durability Charge Pips orbiting the tile ring (crisp countable gold gems shifting to crimson-orange on last charge!)
		var max_u: int = int(sp.get("max_uses", 3))
		var pip_nodes: Array[MeshInstance3D] = []
		var pip_mats: Array[StandardMaterial3D] = []
		var pip_m := SphereMesh.new()
		pip_m.radius = 0.072
		pip_m.height = 0.144
		var collar_m := CylinderMesh.new()
		collar_m.top_radius = 0.088
		collar_m.bottom_radius = 0.095
		collar_m.height = 0.045
		var collar_mat := StandardMaterial3D.new()
		collar_mat.albedo_color = Color(0.06, 0.05, 0.12)
		collar_mat.roughness = 0.35
		collar_mat.metallic = 0.65
		for pi in range(max_u):
			var ang := float(pi) * TAU / float(maxi(1, max_u)) - PI * 0.5
			var pmat := StandardMaterial3D.new()
			pmat.albedo_color = Color(1.0, 0.90, 0.26)
			pmat.emission_enabled = true
			pmat.emission = Color(1.0, 0.84, 0.16)
			pmat.emission_energy_multiplier = 1.45
			var pip_holder := Node3D.new()
			pip_holder.position = Vector3(cos(ang) * 0.43, 0.14, sin(ang) * 0.43)
			var cmi := MeshInstance3D.new()
			cmi.mesh = collar_m
			cmi.material_override = collar_mat
			cmi.position = Vector3(0.0, -0.045, 0.0)
			cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pip_holder.add_child(cmi)
			var pmi := MeshInstance3D.new()
			pmi.mesh = pip_m
			pmi.material_override = pmat
			pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pip_holder.add_child(pmi)
			root.add_child(pip_holder)
			pip_nodes.append(pmi)
			pip_mats.append(pmat)
		root.set_meta("pip_nodes", pip_nodes)
		root.set_meta("pip_mats", pip_mats)
	_sync_arena_special_visuals()

func _shatter_arena_special_visual(tile: Vector2i, col: Color) -> void:
	if not _special_nodes.has(tile):
		return
	var node: Node3D = _special_nodes[tile]
	_special_nodes.erase(tile)
	var wp := grid_to_world(tile)
	_spawn_wall_shatter_vfx(wp + Vector3(0, 0.14, 0), col)
	VFX_LAB.call("spawn_shockwave", vfx_root, wp + Vector3(0, 0.08, 0), col, 1.25, 0.28)
	if is_instance_valid(node):
		node.queue_free()

func _sync_arena_special_visuals() -> void:
	for tile in _special_nodes.keys():
		if not logic.arena_specials.has(tile):
			_shatter_arena_special_visual(tile, Color(1.0, 0.72, 0.22))
			continue
		var node: Node3D = _special_nodes[tile]
		if not is_instance_valid(node):
			continue
		var sp: Dictionary = logic.arena_specials[tile]
		var is_act := bool(sp.get("active", true))
		var uses_left: int = int(sp.get("uses_left", 3))
		if node.has_meta("core_node"):
			var cn: Node3D = node.get_meta("core_node")
			cn.visible = is_act
		if node.has_meta("ring_mat"):
			var rm: StandardMaterial3D = node.get_meta("ring_mat")
			rm.emission_energy_multiplier = 1.05 if is_act else 0.22
		if node.has_meta("pip_nodes") and node.has_meta("pip_mats"):
			var pnodes: Array = node.get_meta("pip_nodes")
			var pmats: Array = node.get_meta("pip_mats")
			for pi in range(pnodes.size()):
				var pmi: MeshInstance3D = pnodes[pi]
				if is_instance_valid(pmi):
					var holder := pmi.get_parent() as Node3D
					if holder != null:
						holder.visible = (pi < uses_left)
					else:
						pmi.visible = (pi < uses_left)
				if pi < pmats.size() and uses_left == 1:
					var pm: StandardMaterial3D = pmats[pi]
					pm.albedo_color = Color(1.0, 0.34, 0.08)
					pm.emission = Color(1.0, 0.24, 0.04)
					pm.emission_energy_multiplier = 2.6

func _sync_colorblind_visuals() -> void:
	var cb_on := GameState.is_colorblind_enabled()
	for pid in _colorblind_badges_3d:
		var lbl: Label3D = _colorblind_badges_3d[pid]
		if is_instance_valid(lbl):
			lbl.visible = cb_on and _is_pawn_visible_to_viewer(int(pid))

func _on_pawn_expression_changed(player_id: int, expr: String) -> void:
	if player_id < 0 or player_id >= player_avatars.size() or player_id >= logic.players.size():
		return
	var av: PawnPreview3D = player_avatars[player_id]
	if is_instance_valid(av):
		av.set_expression(expr, 2.2)

func _begin_turn(player_id: int) -> void:
	if match_over:
		return
	if logic.is_player_finished(player_id):
		_advance_to_next_player()
		return
	current_player_id = player_id
	total_turns += 1
	_human_turn_elapsed = 0.0
	dialogue_director.on_turn_changed(total_turns)
	dialogue_director.set_focus_mode(false)
	if not _active_alliance.is_empty():
		_active_alliance["turns_left"] = int(_active_alliance.get("turns_left", 0)) - 1
		if int(_active_alliance["turns_left"]) <= 0:
			_active_alliance.clear()
	if not logic.team_mode_2v2 and not GameState.tutorial_match_active:
		diplomacy.on_turn_tick(logic, current_player_id)
		_dispatch_diplomacy_drama()
	if total_turns == 1 and not GameState.tutorial_match_active:
		var local_pid := OnlineMultiplayer.local_slot_index if (OnlineMultiplayer != null and OnlineMultiplayer.is_online_match) else 0
		var camp_prefix := ""
		if local_pid >= 0 and local_pid < logic.players.size():
			var hpl: Dictionary = logic.players[local_pid]
			var s_lbl := BoardLogic.format_start_side_label(str(hpl["goal_axis"]), int(hpl["goal_val"]))
			var g_lbl := BoardLogic.format_goal_arrow_label(str(hpl["goal_axis"]), int(hpl["goal_val"]))
			camp_prefix = "🧭 Départ %s → %s" % [s_lbl, g_lbl]
		if not _match_table_profile.is_empty():
			var snap := GameState.get_league_season_snapshot()
			var mut_str := MatchMutatorDirector.format_mutator_strip(_active_mutators)
			var extra_tag := (" • " + mut_str) if not mut_str.is_empty() else (" • %s %s" % [str(_match_table_profile.get("mood_icon", "⚖")), str(_match_table_profile.get("mood_label", "Table Équilibrée"))])
			var lead_sep := (camp_prefix + "  •  ") if not camp_prefix.is_empty() else ""
			if bool(_match_table_profile.get("is_boss_match", false)):
				var bn := str((_match_table_profile.get("boss_guardian", {}) as Dictionary).get("name", "Gardien"))
				_show_action_hint("%s⚔️ BOSS (%s) • %s • Course 10/10%s" % [lead_sep, bn, str(snap["display_name"]), extra_tag], Color(1.0, 0.84, 0.24))
			else:
				_show_action_hint(
					"%s%s %s • Course %d/%d (%d/%d pts)%s" % [
						lead_sep,
						str(snap["icon"]), str(snap["display_name"]),
						int(snap["races_played"]) + 1, int(snap["races_total"]),
						int(snap["points"]), int(snap["promote_pts"]), extra_tag
					],
					snap["color"]
				)
		elif not camp_prefix.is_empty():
			_show_action_hint(camp_prefix, logic.players[local_pid]["accent"])
	turn_timer = _match_turn_duration
	if timer_bar != null:
		timer_bar.max_value = turn_timer
	last_tick_sec = int(ceilf(turn_timer))
	action_mode = ActionMode.MOVE
	active_power_index = -1
	active_power_id = ""
	selected_wall_key = Vector2i(-1, -1)
	hovered_wall_key = Vector2i(-1, -1)
	_mouse_hovered_wall = false
	wall_preview_node.visible = false
	emotes_popup.visible = false

	var pl := logic.players[current_player_id]
	# Tick temporary Laser Walls owned by current player (auto-dissolve after 3 turns!)
	var expired_lasers := logic.tick_laser_walls(current_player_id)
	for lw in expired_lasers:
		var ltag := BoardLogic.make_wall_tag(lw["key"], bool(lw["horizontal"]))
		if wall_nodes.has(ltag):
			var wn: Node3D = wall_nodes[ltag]
			wall_nodes.erase(ltag)
			var lpos := wall_to_world(lw["key"].x, lw["key"].y)
			_spawn_burst_vfx(lpos, Color(0.14, 0.94, 1.0))
			if is_instance_valid(wn):
				wn.queue_free()
	if not expired_lasers.is_empty():
		AudioManager.play_sfx("swap", 0.06, 0.65)
		_show_toast("Mur Laser dissipé !", Color(0.24, 0.92, 1.0))
		var lex_obs := _pick_uninvolved_observer(current_player_id)
		if lex_obs >= 0:
			dialogue_director.propose_situation("laser_expire", lex_obs, logic.players, {"priority": DialogueDirector.Priority.P3_FUN})

	if logic.tick_arena_modifiers():
		_sync_arena_special_visuals()

	# Tick finite lifespans on traps, turrets & anti-stalemate classic wall erosion (ZERO DEADLOCKS!)
	var lifespans := logic.tick_board_lifespans()
	for et in (lifespans["expired_traps"] as Array):
		_remove_trap_visual(et)
	for etur in (lifespans["expired_turrets"] as Array):
		_remove_turret_visual(etur)
		_spawn_burst_vfx(grid_to_world(etur), Color(0.60, 0.80, 0.96))
	var eroded: Array = lifespans["eroded_walls"]
	for ew in eroded:
		var etag: String = str(ew["tag"])
		if wall_nodes.has(etag):
			var wn: Node3D = wall_nodes[etag]
			wall_nodes.erase(etag)
			var wpos := wall_to_world(ew["key"].x, ew["key"].y)
			_spawn_wall_shatter_vfx(wpos, Color(0.28, 0.92, 1.0))
			if is_instance_valid(wn):
				wn.queue_free()
	if not eroded.is_empty():
		AudioManager.play_sfx("hammer", 0.06, 0.60)
		dialogue_director.propose_event("wall_eroded", -1, -1, logic.players, _build_banter_context())

	# Procedural Turn-10 Midgame Cataclysm (Diamant/Mythique/GOD/Ascension!)
	var cata := logic.trigger_midgame_cataclysm()
	if bool(cata.get("triggered", false)):
		AudioManager.play_sfx("dynamite", 0.08, 0.72)
		_trigger_camera_shake(0.18, 0.26)
		var ckind := str(cata.get("kind", ""))
		if ckind == "storm_shatter":
			for sw in (cata.get("shattered_walls", []) as Array):
				var stag := str(sw["tag"])
				if wall_nodes.has(stag):
					var swn: Node3D = wall_nodes[stag]
					wall_nodes.erase(stag)
					_spawn_wall_shatter_vfx(wall_to_world(sw["key"].x, sw["key"].y), Color(1.0, 0.86, 0.24))
					if is_instance_valid(swn):
						swn.queue_free()
		elif ckind == "legendary_vault":
			_sync_gift_visuals()
			var sg_pos: Vector2i = cata.get("spawned_gift", Vector2i(4, 4))
			if sg_pos != Vector2i(-1, -1):
				_spawn_burst_vfx(grid_to_world(sg_pos), Color(1.0, 0.88, 0.24))
				var gs_obs := _pick_uninvolved_observer(-1)
				if gs_obs >= 0:
					dialogue_director.propose_situation("gift_spawn", gs_obs, logic.players, {"priority": DialogueDirector.Priority.P2_IMPORTANT})
		_show_action_hint("%s %s" % [str(cata.get("title", "⚡ CATACLYSME !")), str(cata.get("desc", ""))], Color(1.0, 0.86, 0.24))

	if GameState.tutorial_match_active and current_player_id == 0:
		turn_timer = 99.0

	for pid in pawn_nodes:
		pawn_nodes[pid].set_active_turn(pid == current_player_id and not logic.is_player_finished(pid))

	_sync_stealth_visibility()
	_sync_colorblind_visuals()
	_sync_trap_visibility()
	_update_panic_states()
	_update_match_point_drama()
	_update_dynamic_music_intensity()
	_maybe_trigger_table_scheme()
	_rebuild_emotes_popup()
	_update_hud()
	_refresh_highlights()

	# Check if player was FROZEN by a Boule de Neige (skips 1 full turn inside 3D ice cube, then shatters!)
	if int(pl.get("frozen_turns", 0)) > 0:
		pl["frozen_turns"] = maxi(0, int(pl["frozen_turns"]) - 1)
		is_busy = true
		_show_action_hint("❄️ %s est gelé par la Boule de Neige et passe son tour !" % pl["display_name"], Color(0.46, 0.92, 1.0))
		var unfrozen_obs := _pick_uninvolved_observer(current_player_id)
		if unfrozen_obs >= 0:
			dialogue_director.propose_situation("ice_others_advance", unfrozen_obs, logic.players, {"priority": DialogueDirector.Priority.P2_IMPORTANT})
		if pawn_nodes.has(current_player_id):
			pawn_nodes[current_player_id].set_expression("dizzy", 2.0)
			var p_shiver: Pawn3D = pawn_nodes[current_player_id]
			var bx := p_shiver.position.x
			var stw := create_tween()
			for _si in range(4):
				stw.tween_property(p_shiver, "position:x", bx + 0.08, 0.06)
				stw.tween_property(p_shiver, "position:x", bx - 0.08, 0.06)
			stw.tween_property(p_shiver, "position:x", bx, 0.05)
		await _gameplay_timer(0.85).timeout
		if not is_inside_tree():
			return
		_clear_frozen_ice_visual(current_player_id, true)
		_update_hud()
		await _gameplay_timer(0.32).timeout
		is_busy = false
		if not match_over and is_inside_tree():
			_advance_to_next_player()
		return

	# Check if player was stunned by a turret while cornered
	if int(pl.get("stunned_turns", 0)) > 0:
		pl["stunned_turns"] -= 1
		is_busy = true
		_show_toast("%s est étourdi par la Mitrailleuse et passe son tour !" % pl["display_name"], Color(1.0, 0.52, 0.22))
		_spawn_emote_bubble(current_player_id, "Aïe, ma tête...", "dizzy")
		pawn_nodes[current_player_id].set_expression("dizzy", 2.0)
		await _gameplay_timer(1.05).timeout
		is_busy = false
		if not match_over and is_inside_tree():
			_advance_to_next_player()
		return

	# Pass-and-Play Same-Device (2–4 local humans): show turn handoff & Fumigène stealth privacy curtain!
	if not pl["is_bot"] and _get_local_human_count() >= 2:
		if int(pl.get("stealth_turns", 0)) > 0:
			_open_pass_privacy_curtain(pl)
		else:
			_show_action_hint("👤 À TOI DE JOUER : %s !" % str(pl["name"]).to_upper(), pl["accent"])

	# Snappy, joyful turn-start pop on the active hero (ONLY if visible to current viewer!)
	if pawn_nodes.has(current_player_id) and not logic.is_player_finished(current_player_id) and _is_pawn_visible_to_viewer(current_player_id):
		pawn_nodes[current_player_id].animate_turn_ready()

	if pl["is_bot"]:
		if not (OnlineMultiplayer != null and OnlineMultiplayer.is_online_match) or OnlineMultiplayer.is_host:
			_run_bot_turn()
	elif OnlineMultiplayer != null and OnlineMultiplayer.is_online_match and not _remote_action_queue.is_empty():
		_drain_remote_action_queue()

func _update_dynamic_music_intensity() -> void:
	if match_over or logic == null or logic.players.is_empty():
		AudioManager.set_dynamic_intensity(0.0)
		return
	var min_dist := 99
	for pl in logic.players:
		if bool(pl.get("finished", false)):
			continue
		var d := logic.shortest_distance_to_goal(int(pl["id"]))
		if d >= 0 and d < min_dist:
			min_dist = d
	var intensity := 0.0
	if min_dist <= 1:
		intensity = 1.0
	elif min_dist == 2:
		intensity = 0.78
	elif min_dist == 3:
		intensity = 0.48
	elif total_turns >= 16:
		intensity = 0.25
	if not is_busy and turn_timer <= 4.0:
		intensity = minf(1.0, intensity + 0.25)
	AudioManager.set_dynamic_intensity(intensity)

func _run_bot_turn() -> void:
	is_busy = true
	var pl := logic.players[current_player_id]
	# Distinct per-character thinking/reaction speed!
	var think_min := float(pl.get("think_min", 0.65))
	var think_max := float(pl.get("think_max", 1.05))
	var think_delay := randf_range(think_min, think_max)
	await _gameplay_timer(think_delay).timeout
	if not is_inside_tree() or match_over:
		return
	var team_dir := _consume_team_directive_for_bot(current_player_id)
	var _ai_t0 := Time.get_ticks_usec()
	var decision := BotAI.choose_action(logic, current_player_id, team_dir, diplomacy)
	TelemetryClient.record_ai_turn_ms(float(Time.get_ticks_usec() - _ai_t0) / 1000.0)
	if logic.team_mode_2v2:
		_maybe_trigger_team_coordination(current_player_id, decision)
	elif str(decision.get("type", "")) in ["wall", "power"]:
		var d_tgt: int = int(decision.get("target_rival_id", -1))
		if d_tgt >= 0 and str(decision.get("archetype", "")) in ["TORMENTOR", "SCHEMER", "CHAOS", "VENGEFUL"]:
			diplomacy.mark_personality_revealed(current_player_id)
	if str(decision.get("type", "")) == "wall":
		diplomacy.record_coalition_wall_placed(current_player_id, int(decision.get("wx", -1)), int(decision.get("wy", -1)))
		diplomacy.record_target_blocked_by_coalition(current_player_id, int(decision.get("target_rival_id", -1)), int(decision.get("detour", 0)))

	var dtype: String = decision.get("type", "pass")
	var broadcast_online := (OnlineMultiplayer != null and OnlineMultiplayer.is_online_match and OnlineMultiplayer.is_host and not _executing_remote)
	if dtype == "move":
		if broadcast_online:
			var tgt: Vector2i = decision["target"]
			if int(pl.get("stealth_turns", 0)) > 0:
				var will_reveal := (int(pl["stealth_turns"]) <= 1) or logic.is_goal_tile(current_player_id, tgt) or logic.traps.has(tgt)
				if will_reveal:
					var old_p: Vector2i = pl["pos"]
					OnlineMultiplayer.submit_match_action({
						"type": "stealth_reveal",
						"actor_slot": current_player_id,
						"from_pos": [old_p.x, old_p.y],
						"target": [tgt.x, tgt.y],
						"unmasked": false,
					})
				else:
					OnlineMultiplayer.submit_match_action({
						"type": "stealth_move",
						"actor_slot": current_player_id,
						"target": [tgt.x, tgt.y],
						"remaining_turns": int(pl["stealth_turns"]) - 1,
						"gift_tile": [tgt.x, tgt.y] if logic.gifts.has(tgt) else [],
					})
			else:
				OnlineMultiplayer.submit_match_action({"type": "move", "actor_slot": current_player_id, "target": [tgt.x, tgt.y]})
		await _execute_move(current_player_id, decision["target"])
	elif dtype == "wall":
		if broadcast_online:
			OnlineMultiplayer.submit_match_action({"type": "wall", "actor_slot": current_player_id, "wx": int(decision["wx"]), "wy": int(decision["wy"]), "horizontal": bool(decision["horizontal"])})
		await _execute_wall_placement(current_player_id, decision["wx"], decision["wy"], decision["horizontal"])
	elif dtype == "retrieve_wall":
		if broadcast_online:
			var wk: Vector2i = decision["wall"]["key"]
			OnlineMultiplayer.submit_match_action({"type": "retrieve_wall", "actor_slot": current_player_id, "wx": wk.x, "wy": wk.y, "horizontal": bool(decision["wall"]["horizontal"])})
		await _execute_wall_retrieve(current_player_id, decision["wall"])
	elif dtype == "power":
		var pid: String = decision["power_id"]
		var p_idx: int = decision["power_index"]
		if pid == "ninja":
			if broadcast_online:
				OnlineMultiplayer.submit_match_action({"type": "power_ninja", "actor_slot": current_player_id, "power_index": p_idx})
			await _execute_power_ninja(current_player_id, p_idx)
		elif pid == "banana" or pid == "blackhole" or pid == "hole":
			if broadcast_online:
				var tt: Vector2i = decision["tile"]
				OnlineMultiplayer.submit_match_action({"type": "power_trap", "actor_slot": current_player_id, "power_index": p_idx, "trap_type": pid, "tile": [tt.x, tt.y]})
			await _execute_power_trap(current_player_id, p_idx, pid, decision["tile"])
		elif pid == "teleport":
			if broadcast_online:
				var tp_t: Vector2i = decision["tile"]
				OnlineMultiplayer.submit_match_action({"type": "power_teleport", "actor_slot": current_player_id, "power_index": p_idx, "tile": [tp_t.x, tp_t.y]})
			await _execute_power_teleport(current_player_id, p_idx, decision["tile"])
		elif pid == "snowball":
			if broadcast_online:
				OnlineMultiplayer.submit_match_action({"type": "power_snowball", "actor_slot": current_player_id, "power_index": p_idx, "rival_id": int(decision["rival_id"])})
			await _execute_power_snowball(current_player_id, p_idx, int(decision["rival_id"]))
		elif pid == "pistol":
			if broadcast_online:
				OnlineMultiplayer.submit_match_action({"type": "power_pistol", "actor_slot": current_player_id, "power_index": p_idx, "rival_id": int(decision["rival_id"])})
			await _execute_power_pistol(current_player_id, p_idx, int(decision["rival_id"]))
		elif pid == "turret":
			if broadcast_online:
				var tt2: Vector2i = decision["tile"]
				OnlineMultiplayer.submit_match_action({"type": "power_turret", "actor_slot": current_player_id, "power_index": p_idx, "tile": [tt2.x, tt2.y]})
			await _execute_power_turret(current_player_id, p_idx, decision["tile"])
		elif pid == "dynamite":
			if broadcast_online:
				var tt3: Vector2i = decision["tile"]
				OnlineMultiplayer.submit_match_action({"type": "power_dynamite", "actor_slot": current_player_id, "power_index": p_idx, "tile": [tt3.x, tt3.y]})
			await _execute_power_dynamite(current_player_id, p_idx, decision["tile"])
		elif pid == "hammer":
			if broadcast_online:
				var hwk: Vector2i = decision["wall"]["key"]
				OnlineMultiplayer.submit_match_action({"type": "power_hammer", "actor_slot": current_player_id, "power_index": p_idx, "wx": hwk.x, "wy": hwk.y, "horizontal": bool(decision["wall"]["horizontal"])})
			await _execute_power_hammer(current_player_id, p_idx, decision["wall"])
		elif pid == "swap":
			if broadcast_online:
				OnlineMultiplayer.submit_match_action({"type": "power_swap", "actor_slot": current_player_id, "power_index": p_idx, "rival_id": int(decision["rival_id"])})
			await _execute_power_swap(current_player_id, p_idx, decision["rival_id"])
		elif pid == "laser_wall":
			if broadcast_online:
				OnlineMultiplayer.submit_match_action({"type": "laser_wall", "actor_slot": current_player_id, "power_index": p_idx, "wx": int(decision["wx"]), "wy": int(decision["wy"]), "horizontal": bool(decision["horizontal"])})
			await _execute_power_laser_wall(current_player_id, p_idx, int(decision["wx"]), int(decision["wy"]), bool(decision["horizontal"]))
	else:
		_show_toast("%s passe son tour." % pl["display_name"], pl["accent"])

	is_busy = false
	if not match_over:
		_advance_to_next_player()

func _advance_to_next_player() -> void:
	if match_over:
		return
	var unfinished := logic.get_unfinished_player_ids()
	if unfinished.size() <= 1:
		if unfinished.size() == 1:
			logic.mark_player_finished(unfinished[0])
		_trigger_match_end()
		return
	if GameState.powers_enabled:
		var respawned := logic.maybe_respawn_gift()
		if respawned != Vector2i(-1, -1):
			_sync_gift_visuals()
			if randf() < 0.45:
				var gs_pid := _pick_uninvolved_observer(-1)
				if gs_pid >= 0:
					dialogue_director.propose_situation("gift_spawn", gs_pid, logic.players, {"priority": DialogueDirector.Priority.P3_FUN})
	_update_panic_states()
	_maybe_trigger_finished_spectator_banter()

	var total_p := logic.players.size()
	var next_id := unfinished[0]
	for step in range(1, total_p + 1):
		var cand := (current_player_id + step) % total_p
		if not logic.is_player_finished(cand):
			next_id = cand
			break
	_begin_turn(next_id)

func _trigger_camera_shake(strength: float = 0.22, duration: float = 0.26) -> void:
	_cam_shake_strength = maxf(_cam_shake_strength, strength)
	_cam_shake_duration = maxf(0.08, duration)
	_cam_shake_time = duration

func _trigger_cam_focus(world_pos: Vector3, strength: float = 0.28, duration: float = 0.56) -> void:
	_cam_focus_world = board_root.to_global(world_pos) if board_root != null else world_pos
	_cam_focus_strength = clampf(strength, 0.0, 0.42)
	_cam_focus_duration = maxf(0.20, duration)
	_cam_focus_timer = _cam_focus_duration

func _gameplay_timer(duration_sec: float, ignore_time_scale: bool = false) -> SceneTreeTimer:
	# Strictly pausable (process_always = false) so bots, turns, moves,
	# weapon timers & hitstops freeze 100% solid whenever the game is paused!
	return get_tree().create_timer(duration_sec, false, false, ignore_time_scale)

func _trigger_hitstop(duration_sec: float = 0.042) -> void:
	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	Engine.time_scale = 0.05
	await _gameplay_timer(duration_sec, true).timeout
	if is_inside_tree():
		Engine.time_scale = 1.0

func _cycle_time_of_day_manual() -> void:
	AudioManager.play_sfx("click")
	var w := TimeOfDaySystem.step_next_phase()
	_apply_time_of_day_lighting()
	_show_toast("%s Ambiance : %s" % [str(w["icon"]), str(w["label"])], Color(0.98, 0.86, 0.42) if str(w["name"]) != "night" else Color(0.56, 0.78, 1.0))

func _cycle_arena_music_manual() -> void:
	AudioManager.play_sfx("click")
	var label := AudioManager.cycle_arena_music()
	if _music_cycle_btn != null and not label.is_empty():
		_music_cycle_btn.tooltip_text = "♪ Musique : %s (cliquer pour changer)" % label
	if not label.is_empty():
		_show_toast("♪ Musique : %s" % label, Color(0.46, 0.94, 1.0))

func _get_team_key(pid: int) -> int:
	if logic == null or pid < 0 or pid >= logic.players.size():
		return -1
	return int(logic.players[pid].get("team", pid % 2))

func _consume_team_directive_for_bot(bot_id: int) -> String:
	if not logic.team_mode_2v2:
		return ""
	var tk := _get_team_key(bot_id)
	if not _team_directives.has(tk):
		return ""
	var d: Dictionary = _team_directives[tk]
	var order: String = str(d.get("order", ""))
	var left: int = int(d.get("turns_left", 0)) - 1
	if left <= 0:
		_team_directives.erase(tk)
	else:
		d["turns_left"] = left
		_team_directives[tk] = d
	return order

func _trigger_team_kickoff_briefing() -> void:
	if not logic.team_mode_2v2 or logic.players.size() < 4:
		return
	var p0_ally := logic.get_ally_id(0)
	if p0_ally < 0:
		return
	var openers := [
		["Je fonce, bloque les rivaux !", "Compris, je tiens la ligne !"],
		["On joue soudés pour la victoire !", "Reçu, je couvre ta route !"],
		["Prépare tes murs, j'attaque !", "C'est parti, équipe de choc !"],
	]
	var pair: Array = openers[randi() % openers.size()]
	dialogue_director.propose_team_exchange(0, p0_ally, str(pair[0]), str(pair[1]), "smug", "happy", logic.players, "Plan 2v2", false)

func _issue_human_team_order(order_id: String) -> void:
	if not logic.team_mode_2v2 or match_over:
		return
	var speaker_id := current_player_id if (current_player_id >= 0 and current_player_id < logic.players.size() and bool(logic.players[current_player_id].get("is_human", false))) else 0
	var ally_id := logic.get_ally_id(speaker_id)
	if ally_id < 0:
		return
	var tk := _get_team_key(speaker_id)
	_team_directives[tk] = {"order": order_id, "turns_left": 3, "issuer": speaker_id}
	AudioManager.play_team_order()

	var sender_line := ""
	var ally_reply := ""
	var toast_txt := ""
	match order_id:
		"attack":
			sender_line = "Fonce vers la ligne, j'assure !"
			ally_reply = "Reçu, j'accélère à fond !"
			toast_txt = "Ordre d'équipe : Ton allié passe en mode ATTAQUE !"
		"block":
			sender_line = "Bloque le leader maintenant !"
			ally_reply = "Compris, je verrouille sa route !"
			toast_txt = "Ordre d'équipe : Ton allié passe en mode BLOCAGE !"
		"cover":
			sender_line = "Couvre mon couloir, je passe !"
			ally_reply = "T'inquiète, je protège ta voie !"
			toast_txt = "Ordre d'équipe : Ton allié couvre ta progression !"
		"bonus":
			sender_line = "Chasse les cadeaux pour l'équipe !"
			ally_reply = "J'y cours, je prends les bonus !"
			toast_txt = "Ordre d'équipe : Ton allié chasse les cadeaux !"
		_:
			return

	_show_toast("📡 " + toast_txt, Color(0.28, 0.92, 1.0))
	dialogue_director.propose_team_exchange(speaker_id, ally_id, sender_line, ally_reply, "smug", "happy", logic.players, "Ordre 2v2", true)

func _maybe_trigger_team_coordination(actor_id: int, decision: Dictionary) -> void:
	if not logic.team_mode_2v2 or total_turns - _last_team_coord_turn < 3:
		return
	var ally_id := logic.get_ally_id(actor_id)
	if ally_id < 0 or logic.is_player_finished(ally_id):
		return
	var intent: String = str(decision.get("team_intent", ""))
	if intent.is_empty():
		return
	var rival_id: int = int(decision.get("target_rival_id", -1))
	var rival_name: String = str(logic.players[rival_id]["display_name"]) if (rival_id >= 0 and rival_id < logic.players.size()) else "le leader"
	var sender_line := ""
	var ally_reply := ""
	var s_expr := "smug"
	var a_expr := "happy"

	match intent:
		"cover_ally_wall":
			var lines := [
				["Je bloque %s, fonce !" % rival_name, "Bien vu, j'y vais !"],
				["Route coupée pour %s !" % rival_name, "Parfait, voie libre !"],
				["Mur posé, profite de l'avance !", "Merci partenaire !"],
			]
			var pick: Array = lines[randi() % lines.size()]
			sender_line = str(pick[0])
			ally_reply = str(pick[1])
		"cover_ally_turret":
			sender_line = "Tourelle posée pour te couvrir !"
			ally_reply = "Super soutien, personne passe !"
		"bait_for_team":
			sender_line = "Piège tendu sur leur route !"
			ally_reply = "Bien joué, ils vont tomber dedans !"
		"stealth_flank":
			sender_line = "Fumigène actif, couvre mes arrières !"
			ally_reply = "Reçu, je retiens les rivaux !"
		"runner_push":
			var my_d := logic.shortest_distance_to_goal(actor_id)
			if my_d <= 3:
				sender_line = "Plus que %d cases, bloque %s !" % [my_d, rival_name]
				ally_reply = "Je m'en charge, file gagner !"
			else:
				return
		"gift_hunt":
			sender_line = "Je prends le bonus pour nous !"
			ally_reply = "Top, ramène un bon pouvoir !"
		"blast_for_team":
			sender_line = "Je fais sauter leur barrage !"
			ally_reply = "Bouuum ! En avant !"
		_:
			return

	if dialogue_director.propose_team_exchange(actor_id, ally_id, sender_line, ally_reply, s_expr, a_expr, logic.players, "Tactique 2v2", false):
		_last_team_coord_turn = total_turns
		AudioManager.play_team_order()

func _apply_time_of_day_lighting() -> void:
	if _active_arena.is_empty():
		return
	var aid: String = str(_active_arena.get("id", "ciel_eternel"))
	var tod := TimeOfDaySystem.sample_arena_lighting(
		aid,
		_active_arena.get("dir_light_color", Color.WHITE),
		float(_active_arena.get("dir_light_energy", 1.38)),
		_active_arena.get("ambient_color", Color(0.92, 0.90, 0.86)),
		float(_active_arena.get("ambient_energy", 0.44))
	)
	var w: Dictionary = tod["weights"]

	if dir_light != null:
		dir_light.light_color = tod["dir_color"]
		dir_light.light_energy = float(tod["dir_energy"])
		dir_light.look_at_from_position(tod["dir_pos"], Vector3.ZERO, Vector3.UP)

	if _arena_sky_mat != null:
		_arena_sky_mat.sky_top_color = tod["sky_top"]
		_arena_sky_mat.sky_horizon_color = tod["sky_horizon"]
	if _arena_env != null:
		_arena_env.ambient_light_energy = float(tod["ambient_energy"]) * 0.88
		_arena_env.tonemap_exposure = float(tod["exposure"])
	if _arena_rim_light != null:
		_arena_rim_light.light_color = tod["rim_color"]
		_arena_rim_light.light_energy = float(tod["rim_energy"])

	# Adaptive corner firelights, street lamps, pagoda lanterns & armillary orbs blaze brightly at night!
	var c_mul: float = float(tod["corner_energy_mul"])
	var c_rng: float = float(tod["corner_range"])
	for lt in _corner_lights:
		if is_instance_valid(lt):
			lt.set_meta("tod_mul", c_mul)
			lt.omni_range = c_rng
			var base_e := float(lt.get_meta("base_energy", 0.44))
			lt.light_energy = base_e * c_mul

	var f_br: float = float(tod["flame_brightness"])
	var n_amt: float = float(w["night"])
	for em_rec in _corner_emissive_mats:
		var m: StandardMaterial3D = em_rec["mat"]
		if m != null:
			var bc: Color = em_rec["base"]
			var ab: float = float(em_rec["alpha_boost"])
			m.albedo_color = Color(bc.r * f_br, bc.g * f_br, bc.b * f_br, clampf(bc.a + ab * n_amt, 0.0, 1.0))

	# Adaptive world backdrop Day-for-Night & Golden-Hour shader grading
	if _sky_backdrop_mat != null:
		_sky_backdrop_mat.set_shader_parameter("night_amount", float(tod["bg_night"]))
		_sky_backdrop_mat.set_shader_parameter("sunset_amount", float(tod["bg_sunset"]))
		_sky_backdrop_mat.set_shader_parameter("star_strength", float(tod["bg_stars"]))
		_sky_backdrop_mat.set_shader_parameter("warm_light_boost", float(tod["bg_warm_boost"]))

	# Gently lift goal-camp arrow strips at night so target camps remain effortlessly readable!
	var n_emit: float = float(tod["night_emissive_boost"])
	for pid_k in _goal_camp_pulse_mats:
		for gm in (_goal_camp_pulse_mats[pid_k] as Array):
			if gm is ShaderMaterial:
				(gm as ShaderMaterial).set_shader_parameter("emission_strength", 0.08 + n_emit)

	# Keep HUD Day/Night pill icon synchronized + trigger comedic "La nuit tombe, dépêchons !" once per match!
	if _tod_btn != null and is_instance_valid(_tod_btn):
		var icon_s: String = str(w["icon"])
		if icon_s != _last_tod_icon:
			_last_tod_icon = icon_s
			_tod_btn.text = icon_s
			_tod_btn.tooltip_text = "Cycle Jour/Nuit : %s (cliquer pour changer)" % str(w["label"])
	if n_amt >= 0.42 and not _night_dialogue_announced and not match_over and dialogue_director != null and logic != null and not logic.players.is_empty():
		_night_dialogue_announced = true
		var spk := current_player_id if (current_player_id >= 0 and current_player_id < logic.players.size() and not logic.is_player_finished(current_player_id)) else 0
		dialogue_director.propose_event("night_falling", spk, -1, logic.players, _build_banter_context())

func _process(delta: float) -> void:
	if get_tree().paused:
		return
	anim_time += delta
	_update_sky_backdrop_scale()

	# Smooth organic random Day / Golden Sunset / Moonlit Night cycle
	TimeOfDaySystem.advance(delta)
	_apply_time_of_day_lighting()

	# Gentle enchanting floating levitation on the arena plateau (textures locked via board_inv_xform + ultra-smooth tilt -> ZERO shimmer or crawl!)
	if board_root != null:
		var fl_y := sin(anim_time * 0.85) * 0.115 + sin(anim_time * 0.42) * 0.022
		var fl_rx := sin(anim_time * 0.52) * 0.16
		var fl_rz := cos(anim_time * 0.44) * 0.18
		board_root.position.y = fl_y
		board_root.rotation_degrees = Vector3(fl_rx, 0.0, fl_rz)
		var inv_board := board_root.global_transform.affine_inverse()
		for bm in _floating_board_mats:
			if bm != null:
				bm.set_shader_parameter("board_inv_xform", inv_board)

	# Interactive Free Camera Pan (IJKL or Shift+Arrows/WASD) + Smooth Zoom/Pan Interpolation!
	if not match_over and not get_tree().paused:
		var pan_inp := Vector2.ZERO
		var shift_held := Input.is_key_pressed(KEY_SHIFT)
		if Input.is_key_pressed(KEY_J) or (shift_held and (Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A))):
			pan_inp.x -= 1.0
		if Input.is_key_pressed(KEY_L) or (shift_held and (Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D))):
			pan_inp.x += 1.0
		if Input.is_key_pressed(KEY_I) or (shift_held and (Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W))):
			pan_inp.y -= 1.0
		if Input.is_key_pressed(KEY_K) or (shift_held and (Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S))):
			pan_inp.y += 1.0
		if pan_inp.length_squared() > 0.001:
			pan_inp = pan_inp.normalized()
			var pan_spd := 7.2 * clampf(_cam_zoom, 0.55, 1.15)
			_cam_pan_target.x = clampf(_cam_pan_target.x + pan_inp.x * pan_spd * delta, -5.2, 5.2)
			_cam_pan_target.y = clampf(_cam_pan_target.y + pan_inp.y * pan_spd * delta, -4.8, 4.8)
			_cam_transform_dirty = true

	var zoom_diff := absf(_cam_zoom - _cam_zoom_target)
	var pan_diff := _cam_pan.distance_to(_cam_pan_target)
	if zoom_diff > 0.0005 or pan_diff > 0.0008:
		var k_cam := clampf(delta * 11.0, 0.0, 1.0)
		_cam_zoom = lerpf(_cam_zoom, _cam_zoom_target, k_cam)
		_cam_pan = _cam_pan.lerp(_cam_pan_target, k_cam)
		if absf(_cam_zoom - _cam_zoom_target) <= 0.0005:
			_cam_zoom = _cam_zoom_target
		if _cam_pan.distance_to(_cam_pan_target) <= 0.0008:
			_cam_pan = _cam_pan_target
		_cam_transform_dirty = true

	# Rock-solid static camera when idle -> eliminates shadow-cascade swimming, bevel crawl & arena shimmer!
	# Smoothly applies Interactive Free Zoom + Pan + Cinematic Focus + Impact Shake, then snaps cleanly.
	if _cam_focus_timer > 0.0 or _cam_shake_time > 0.0 or _cam_transform_dirty:
		var focus_t := 0.0
		if _cam_focus_timer > 0.0:
			_cam_focus_timer = maxf(0.0, _cam_focus_timer - delta)
			var norm := 1.0 - (_cam_focus_timer / maxf(0.01, _cam_focus_duration))
			focus_t = sin(clampf(norm, 0.0, 1.0) * PI) * _cam_focus_strength
		var pan_offset := Vector3(_cam_pan.x, 0.0, _cam_pan.y)
		var base_look_panned := _cam_base_look + pan_offset
		var base_vec := _cam_base_pos - _cam_base_look
		var zoomed_cam_pos := base_look_panned + base_vec * _cam_zoom
		var focus_cam_pos := zoomed_cam_pos.lerp(_cam_focus_world + Vector3(0.0, 9.2, 6.8), focus_t)
		var focus_look := base_look_panned.lerp(_cam_focus_world, focus_t * 0.65)
		if _cam_shake_time > 0.0:
			_cam_shake_time = maxf(0.0, _cam_shake_time - delta)
			var amt := _cam_shake_strength * (_cam_shake_time / _cam_shake_duration)
			camera.position = focus_cam_pos + Vector3(randf_range(-amt, amt), randf_range(-amt, amt), randf_range(-amt, amt))
			if _cam_shake_time <= 0.0:
				_cam_shake_strength = 0.0
		else:
			camera.position = focus_cam_pos
		camera.look_at(focus_look, Vector3.UP)
		if _sky_backdrop_mat != null:
			var base_uv_s: Vector2 = _active_arena.get("backdrop_uv_scale", Vector2.ONE)
			var base_uv_o: Vector2 = _active_arena.get("backdrop_uv_offset", Vector2.ZERO)
			var z_coupled := lerpf(1.0, clampf(_cam_zoom, 0.45, 1.18), 0.85)
			var pan_uv := Vector2(_cam_pan.x * 0.034, _cam_pan.y * 0.036) * z_coupled
			_sky_backdrop_mat.set_shader_parameter("uv_scale", base_uv_s * z_coupled)
			_sky_backdrop_mat.set_shader_parameter("uv_offset", base_uv_o + pan_uv)
		_cam_transform_dirty = (
			_cam_focus_timer > 0.0
			or _cam_shake_time > 0.0
			or absf(_cam_zoom - _cam_zoom_target) > 0.0005
			or _cam_pan.distance_to(_cam_pan_target) > 0.0008
		)
		if _cam_reset_btn != null:
			var is_custom := (absf(_cam_zoom_target - 1.0) > 0.03 or _cam_pan_target.length() > 0.15)
			_cam_reset_btn.text = "🎯" if not is_custom else "%d%%" % int(roundf(100.0 / maxf(0.45, _cam_zoom_target)))

	# Calm, organic torch flame breathing (gentle natural sway, zero jitter!)
	for i in range(torch_flames.size()):
		var f := torch_flames[i]
		var s := 1.0 + 0.045 * sin(anim_time * 3.6 + float(i) * 1.7)
		f.scale = Vector3(s, 1.0 + 0.065 * cos(anim_time * 4.2 + float(i)), s)

	# Animate Living Arena Special Tiles (portals, wind spirals, erupting geysers!)
	for stile in _special_nodes:
		var sn: Node3D = _special_nodes[stile]
		if is_instance_valid(sn):
			sn.rotation.y += delta * 1.9
			if sn.has_meta("core_node"):
				var cn: Node3D = sn.get_meta("core_node")
				if cn.visible:
					var stype: String = str(sn.get_meta("special_type", ""))
					if stype == "magma_geyser":
						var p := 1.0 + 0.18 * sin(anim_time * 7.5)
						cn.scale = Vector3(p, 0.8 + 0.4 * sin(anim_time * 7.5), p)
					elif stype in ["star_portal", "astral_portal", "wind_boost", "sakura_breeze", "inca_terrace", "eiffel_spark", "steam_boost"]:
						cn.position.y = 0.14 + 0.06 * sin(anim_time * 4.5)

	# Animate Final Stretch Match-Point Stadium Beacon Ring!
	if _match_point_ring != null and _match_point_ring.visible and _match_point_target_id >= 0 and pawn_nodes.has(_match_point_target_id):
		var mp_p: Pawn3D = pawn_nodes[_match_point_target_id]
		if is_instance_valid(mp_p) and _is_pawn_visible_to_viewer(_match_point_target_id):
			var mp_pos := mp_p.position
			_match_point_ring.position = Vector3(mp_pos.x, 0.14, mp_pos.z)
			var pulse_mp := 1.0 + 0.16 * sin(anim_time * 7.5)
			_match_point_ring.scale = Vector3(pulse_mp, 0.35, pulse_mp)
			_match_point_ring.rotation.y += delta * 2.8
			if _match_point_spotlight != null:
				_match_point_spotlight.position = Vector3(mp_pos.x, 8.6, mp_pos.z + 1.4)
				_match_point_spotlight.look_at(mp_pos + Vector3(0.0, 0.35, 0.0), Vector3.UP)
		else:
			_match_point_ring.visible = false
			if _match_point_spotlight != null:
				_match_point_spotlight.visible = false

	# Animate gifts & revealed power-ups (restrained float while floor contact shadow stays glued to tile!)
	for gpos in gift_nodes:
		var gn: Node3D = gift_nodes[gpos]
		var bob_y: float = 0.075 + 0.036 * sin(anim_time * 2.6 + float(gpos.x + gpos.y))
		gn.rotation.y += delta * 1.15
		if bool(gn.get_meta("is_orb", false)):
			gn.position.y = 0.34 + 0.040 * sin(anim_time * 2.8 + float(gpos.x + gpos.y))
		else:
			gn.position.y = bob_y
			if gn.has_meta("shadow_disc"):
				var gsh_v: Variant = gn.get_meta("shadow_disc")
				if is_instance_valid(gsh_v) and gsh_v is Node3D:
					(gsh_v as Node3D).position.y = -bob_y + 0.006

	# Animate blackhole traps (swirl)
	for tpos in trap_nodes:
		var tn: Node3D = trap_nodes[tpos]
		if tn.has_meta("trap_type") and tn.get_meta("trap_type") == "blackhole":
			tn.rotation.y += delta * 3.2

	# Animate auto-turrets (scanning head sweep + rotary 6-barrel minigun spin!)
	for tpos in turret_nodes:
		var tur: Node3D = turret_nodes[tpos]
		var is_firing_tur: bool = bool(tur.get_meta("firing", false))
		if tur.has_meta("head") and not is_firing_tur:
			var head: Node3D = tur.get_meta("head")
			head.rotation.y = sin(anim_time * 2.0 + float(tpos.x + tpos.y)) * 1.15
		if tur.has_meta("barrel"):
			var bar_v: Variant = tur.get_meta("barrel")
			if is_instance_valid(bar_v) and bar_v is Node3D:
				(bar_v as Node3D).rotation.z += delta * (24.0 if is_firing_tur else 1.4)

	for d in _decor_orbiters:
		var dn: Node3D = d["node"]
		var dmode: String = str(d.get("mode", "bob"))
		if dmode == "orbit":
			var dang: float = float(d["angle"]) + anim_time * float(d["speed"])
			var drad: float = float(d["radius"])
			dn.position.x = cos(dang) * drad
			dn.position.z = sin(dang) * drad
			dn.position.y = float(d["base_y"]) + sin(anim_time * 1.2 + float(d["angle"])) * 0.16
			dn.rotation.y += delta * 0.45
		else:
			dn.position.y = float(d["base_y"]) + sin(anim_time * 1.4 + float(d["phase"])) * float(d["amp"])

	# Calm, subtle breath on highlighted move tiles / walls (zero shimmer)
	var hi_pulse := 1.0 + 0.015 * sin(anim_time * 2.4)
	for h in highlights_root.get_children():
		h.scale = Vector3(hi_pulse, 1.0, hi_pulse)

	# Goal camp stone slabs stay 100% calm matte (zero continuous emission flicker!)

	# Update Rivalry Broadcast Dialogue Banner & tiny 3D speaking indicator
	_update_dialogue_system(delta)
	_sync_recorder_anim_state()

	# Turn countdown timer with escalating tick-tock urgency!
	if not match_over and not is_busy and not get_tree().paused and not _pass_privacy_active:
		turn_timer = maxf(0.0, turn_timer - delta)
		var sec := int(ceilf(turn_timer))
		if sec != last_tick_sec:
			last_tick_sec = sec
			if sec <= 4 and sec > 0:
				var urgent_pitch := 1.0 + float(4 - sec) * 0.10
				AudioManager.play_sfx_pitched("tick_urgent", urgent_pitch, 0.90)
				if sec <= 3:
					GameState.trigger_haptic(16)
				_update_dynamic_music_intensity()
			elif sec <= 7 and sec > 4:
				AudioManager.play_sfx_pitched("tick", 1.0, 0.45)
		_update_timer_ui()
		if turn_timer <= 0.0:
			_on_turn_timeout()

func _on_turn_timeout() -> void:
	if is_busy or match_over:
		return
	if not _is_current_turn_local_human():
		return
	var pl := logic.players[current_player_id]
	is_busy = true
	_show_toast("Temps écoulé ! Déplacement automatique.", Color(1.0, 0.42, 0.24))
	dialogue_director.propose_event("turn_timeout", current_player_id, -1, logic.players, _build_banter_context())
	var moves := logic.get_valid_moves(current_player_id)
	if not moves.is_empty():
		var best := moves[0]
		var best_d := 999
		var old_p: Vector2i = pl["pos"]
		for m in moves:
			pl["pos"] = m
			var d := logic.shortest_distance_to_goal(current_player_id)
			if d >= 0 and d < best_d:
				best_d = d
				best = m
		pl["pos"] = old_p
		_broadcast_local_move(current_player_id, best)
		await _execute_move(current_player_id, best)
	is_busy = false
	if not match_over:
		_advance_to_next_player()

# ==============================================================================
# INPUT & MOBILE-FIRST BOARD PICKING
# ==============================================================================

func _unhandled_input(event: InputEvent) -> void:
	if match_over or get_tree().paused or _is_pause_overlay_open():
		return

	# === FREE INTERACTIVE CAMERA ZOOM & PAN (Works anytime during live play & bot turns!) ===
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_adjust_camera_zoom(-0.085)
			get_viewport().set_input_as_handled()
			return
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_adjust_camera_zoom(0.085)
			get_viewport().set_input_as_handled()
			return
		elif mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			_cam_panning_drag = mb.pressed
			_cam_pan_last_mouse = mb.position
			get_viewport().set_input_as_handled()
			return
	elif event is InputEventMouseMotion and _cam_panning_drag:
		var mm := event as InputEventMouseMotion
		var d_px := mm.position - _cam_pan_last_mouse
		_cam_pan_last_mouse = mm.position
		var drag_scale := 0.0145 * clampf(_cam_zoom, 0.45, 1.18)
		_cam_pan_target.x = clampf(_cam_pan_target.x - d_px.x * drag_scale, -5.2, 5.2)
		_cam_pan_target.y = clampf(_cam_pan_target.y - d_px.y * drag_scale, -4.8, 4.8)
		_cam_transform_dirty = true
		get_viewport().set_input_as_handled()
		return
	elif event is InputEventMagnifyGesture:
		var mg := event as InputEventMagnifyGesture
		if mg.factor > 0.01:
			_cam_zoom_target = clampf(_cam_zoom_target / mg.factor, 0.45, 1.18)
			_cam_transform_dirty = true
			get_viewport().set_input_as_handled()
			return
	elif event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		if ke.keycode == KEY_EQUAL or ke.keycode == KEY_KP_ADD:
			_adjust_camera_zoom(-0.10)
			return
		elif ke.keycode == KEY_MINUS or ke.keycode == KEY_KP_SUBTRACT:
			_adjust_camera_zoom(0.10)
			return
		elif ke.keycode == KEY_C or ke.keycode == KEY_HOME:
			_reset_free_camera()
			return

	# Mobile 2-finger pinch-to-zoom & 2-finger pan
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_cam_pinch_points[st.index] = st.position
			if _cam_pinch_points.size() == 2:
				var pts := _cam_pinch_points.values()
				_cam_pinch_prev_dist = (pts[0] as Vector2).distance_to(pts[1] as Vector2)
				_cam_pinch_prev_mid = ((pts[0] as Vector2) + (pts[1] as Vector2)) * 0.5
				_active_touch_id = -1
				return
		else:
			_cam_pinch_points.erase(st.index)
			if _cam_pinch_points.size() < 2:
				_cam_pinch_prev_dist = 0.0
	elif event is InputEventScreenDrag and _cam_pinch_points.size() >= 2:
		var sd := event as InputEventScreenDrag
		_cam_pinch_points[sd.index] = sd.position
		var pts := _cam_pinch_points.values()
		if pts.size() >= 2:
			var cur_dist := (pts[0] as Vector2).distance_to(pts[1] as Vector2)
			var cur_mid := ((pts[0] as Vector2) + (pts[1] as Vector2)) * 0.5
			if _cam_pinch_prev_dist > 10.0:
				var ratio := _cam_pinch_prev_dist / maxf(10.0, cur_dist)
				_cam_zoom_target = clampf(_cam_zoom_target * ratio, 0.45, 1.18)
				var md := cur_mid - _cam_pinch_prev_mid
				var pscale := 0.015 * _cam_zoom
				_cam_pan_target.x = clampf(_cam_pan_target.x - md.x * pscale, -5.2, 5.2)
				_cam_pan_target.y = clampf(_cam_pan_target.y - md.y * pscale, -4.8, 4.8)
				_cam_transform_dirty = true
			_cam_pinch_prev_dist = cur_dist
			_cam_pinch_prev_mid = cur_mid
			return

	if is_busy:
		return
	if not _is_current_turn_local_human():
		return
	var pl := logic.players[current_player_id]

	# Keyboard shortcuts (always supported alongside touch — AZERTY & QWERTY safe! Shift+WASD/Arrows pans camera)
	if action_mode != ActionMode.MOVE and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_Q or event.physical_keycode == KEY_Q or event.keycode == KEY_B:
			_set_action_mode(ActionMode.MOVE)
			return
	if not Input.is_key_pressed(KEY_SHIFT):
		if event.is_action_pressed("move_up"):
			_try_direction_move(Vector2i(0, -1))
			return
		elif event.is_action_pressed("move_down"):
			_try_direction_move(Vector2i(0, 1))
			return
		elif event.is_action_pressed("move_left"):
			_try_direction_move(Vector2i(-1, 0))
			return
		elif event.is_action_pressed("move_right"):
			_try_direction_move(Vector2i(1, 0))
			return
	if event.is_action_pressed("toggle_wall"):
		var cur_w := int(pl["walls_left"])
		if cur_w <= 0:
			_set_action_mode(ActionMode.WALL_REMOVE if action_mode != ActionMode.WALL_REMOVE else ActionMode.MOVE)
		else:
			_set_action_mode(ActionMode.WALL if action_mode != ActionMode.WALL else ActionMode.MOVE)
		return
	elif event.is_action_pressed("rotate_wall"):
		if action_mode == ActionMode.WALL or action_mode == ActionMode.POWER_LASER_WALL:
			_toggle_wall_orientation()
		elif (pl["powers"] as Array).size() >= 1:
			_on_power_slot_clicked(0)
		return
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_1 or event.physical_keycode == KEY_1:
			if (pl["powers"] as Array).size() >= 1:
				_on_power_slot_clicked(0)
				return
		elif event.keycode == KEY_2 or event.physical_keycode == KEY_2 or event.keycode == KEY_F or event.physical_keycode == KEY_F:
			if (pl["powers"] as Array).size() >= 2:
				_on_power_slot_clicked(1)
				return
	if event.is_action_pressed("toggle_emotes"):
		_rebuild_emotes_popup()
		emotes_popup.visible = not emotes_popup.visible
		AudioManager.play_sfx("click")
		return

	# Touch / Finger gestures (Mobile-first: tap-to-move, swipe-to-move, finger drag-to-place wall!)
	if event is InputEventScreenTouch:
		_last_touch_time_msec = Time.get_ticks_msec()
		if event.pressed:
			if _active_touch_id == -1:
				_active_touch_id = event.index
				_touch_start_pos = event.position
				_touch_moved = false
				if action_mode == ActionMode.WALL or action_mode == ActionMode.POWER_LASER_WALL:
					_update_wall_preview_at_screen(ArenaInputController.apply_wall_touch_offset(event.position, true))
					if hovered_wall_key != Vector2i(-1, -1):
						selected_wall_key = hovered_wall_key
						_update_hud()
		elif event.index == _active_touch_id:
			_active_touch_id = -1
			var drag_vec: Vector2 = event.position - _touch_start_pos
			if action_mode == ActionMode.MOVE:
				if drag_vec.length() >= ArenaInputController.TOUCH_SWIPE_MIN_PX:
					var swipe_dir := Vector2i.ZERO
					if absf(drag_vec.x) >= absf(drag_vec.y):
						swipe_dir = Vector2i(1, 0) if drag_vec.x > 0.0 else Vector2i(-1, 0)
					else:
						swipe_dir = Vector2i(0, 1) if drag_vec.y > 0.0 else Vector2i(0, -1)
					_try_direction_move(swipe_dir)
				else:
					_handle_board_tap(event.position, true)
			elif action_mode == ActionMode.WALL or action_mode == ActionMode.POWER_LASER_WALL:
				var wall_tap_pos := ArenaInputController.apply_wall_touch_offset(event.position, true)
				if _touch_moved:
					_update_wall_preview_at_screen(wall_tap_pos)
					if hovered_wall_key != Vector2i(-1, -1):
						selected_wall_key = hovered_wall_key
					_update_hud()
				else:
					_handle_board_tap(wall_tap_pos, true)
			else:
				_handle_board_tap(event.position, true)
		return
	elif event is InputEventScreenDrag:
		if event.index == _active_touch_id:
			_last_touch_time_msec = Time.get_ticks_msec()
			if (event.position - _touch_start_pos).length() >= ArenaInputController.TOUCH_DRAG_DEADZONE_PX:
				_touch_moved = true
			if action_mode == ActionMode.WALL or action_mode == ActionMode.POWER_LASER_WALL:
				_update_wall_preview_at_screen(ArenaInputController.apply_wall_touch_offset(event.position, true))
				if hovered_wall_key != Vector2i(-1, -1):
					selected_wall_key = hovered_wall_key
					_update_hud()
		return

	# Pointer hover & tap/click on 3D board (ignore emulated mouse events right after touch)
	if (Time.get_ticks_msec() - _last_touch_time_msec) < ArenaInputController.EMULATED_MOUSE_GUARD_MSEC:
		return
	if event is InputEventMouseMotion:
		if (action_mode == ActionMode.WALL or action_mode == ActionMode.POWER_LASER_WALL) and selected_wall_key == Vector2i(-1, -1):
			_mouse_hovered_wall = true
			_update_wall_preview_at_screen(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_handle_board_tap(event.position, false)

func _screen_to_board_point(screen_pos: Vector2) -> Dictionary:
	var ray_origin := camera.project_ray_origin(screen_pos)
	var ray_dir := camera.project_ray_normal(screen_pos)
	# Transform ray into floating board_root local space so tile & wall picking stays 100% pixel-exact!
	var inv_xf := board_root.global_transform.affine_inverse() if board_root != null else Transform3D.IDENTITY
	var local_origin := inv_xf * ray_origin
	var local_dir := (inv_xf.basis * ray_dir).normalized()
	if absf(local_dir.y) < 0.0001:
		return {"hit": false}
	var t := (0.11 - local_origin.y) / local_dir.y
	if t <= 0.0:
		return {"hit": false}
	var pt := local_origin + local_dir * t
	return {"hit": true, "point": pt}

func _show_wall_preview_at_key(wx: int, wy: int) -> void:
	hovered_wall_key = Vector2i(wx, wy)
	var is_laser := (action_mode == ActionMode.POWER_LASER_WALL)
	var impact := logic.evaluate_wall_tactical_impact(wx, wy, wall_horizontal, current_player_id, is_laser)
	hovered_wall_valid = bool(impact["ok"])

	var bm := BoxMesh.new()
	if wall_horizontal:
		bm.size = Vector3(TILE_SPACING * 2.0 - 0.14, 0.68, 0.18)
	else:
		bm.size = Vector3(0.18, 0.68, TILE_SPACING * 2.0 - 0.14)
	wall_preview_node.mesh = bm
	wall_preview_node.position = wall_to_world(wx, wy)
	var valid_col := Color(0.14, 0.94, 1.0, 0.72) if is_laser else Color(0.24, 0.96, 0.62, 0.68)
	var col := valid_col if hovered_wall_valid else Color(1.0, 0.24, 0.24, 0.68)
	wall_preview_mat.albedo_color = col
	wall_preview_mat.emission = Color(col.r, col.g, col.b)
	wall_preview_node.visible = true
	_update_wall_tactic_pill(impact, is_laser)

func _update_wall_tactic_pill(impact: Dictionary, is_laser: bool) -> void:
	if _wall_tactic_pill == null or _wall_tactic_lbl == null:
		return
	_wall_tactic_pill.visible = true
	if not bool(impact.get("ok", false)):
		_wall_tactic_lbl.text = "✕ " + str(impact.get("reason", "Emplacement invalide"))
		UITheme.apply_label_style(_wall_tactic_lbl, 14, Color(1.0, 0.44, 0.42), true, 2)
		return
	var r_id: int = int(impact.get("best_rival_id", -1))
	var r_delta: int = int(impact.get("rival_delta", 0))
	var s_delta: int = int(impact.get("self_delta", 0))
	var prefix := "⚡ MUR LASER (3 tours) • " if is_laser else "🧱 MUR • "
	if r_id >= 0 and r_delta > 0:
		var rname := str(logic.players[r_id]["name"])
		var extra := (" (attention : +%dc pour toi)" % s_delta) if s_delta > 0 else ""
		_wall_tactic_lbl.text = "%sBloque %s : +%d case%s !%s" % [prefix, rname, r_delta, "s" if r_delta > 1 else "", extra]
		UITheme.apply_label_style(_wall_tactic_lbl, 14, Color(1.0, 0.92, 0.30) if s_delta <= 0 else Color(1.0, 0.72, 0.32), true, 2)
	elif s_delta > 0:
		_wall_tactic_lbl.text = "%sAttention : te rallonge de +%d case%s !" % [prefix, s_delta, "s" if s_delta > 1 else ""]
		UITheme.apply_label_style(_wall_tactic_lbl, 14, Color(1.0, 0.68, 0.28), true, 2)
	else:
		_wall_tactic_lbl.text = "%sPosition valide (aucun détour immédiat)" % prefix
		UITheme.apply_label_style(_wall_tactic_lbl, 14, Color(0.76, 0.96, 1.0), true, 2)

func _hide_wall_tactic_pill() -> void:
	if _wall_tactic_pill != null:
		_wall_tactic_pill.visible = false

func _update_wall_preview_at_screen(screen_pos: Vector2) -> void:
	var res := _screen_to_board_point(screen_pos)
	if not res["hit"]:
		wall_preview_node.visible = false
		hovered_wall_key = Vector2i(-1, -1)
		_hide_wall_tactic_pill()
		return
	var pt: Vector3 = res["point"]
	var raw_wx := pt.x / TILE_SPACING + 3.5
	var raw_wy := pt.z / TILE_SPACING + 3.5
	if raw_wx < -0.6 or raw_wx > 7.6 or raw_wy < -0.6 or raw_wy > 7.6:
		wall_preview_node.visible = false
		hovered_wall_key = Vector2i(-1, -1)
		_hide_wall_tactic_pill()
		return
	var wx := clampi(roundi(raw_wx), 0, BoardLogic.WALL_GRID - 1)
	var wy := clampi(roundi(raw_wy), 0, BoardLogic.WALL_GRID - 1)
	_show_wall_preview_at_key(wx, wy)

func _handle_board_tap(screen_pos: Vector2, is_touch: bool = false) -> void:
	var res := _screen_to_board_point(screen_pos)
	if not res["hit"]:
		return
	var pt: Vector3 = res["point"]
	var gx := roundi(pt.x / TILE_SPACING + 4.0)
	var gy := roundi(pt.z / TILE_SPACING + 4.0)
	var tile := Vector2i(gx, gy)

	if action_mode == ActionMode.MOVE:
		var valid_moves := logic.get_valid_moves(current_player_id, true)
		if valid_moves.has(tile):
			_player_commit_move(tile)
		elif is_touch and not valid_moves.is_empty():
			var best_m := ArenaInputController.snap_touch_move_tile(pt, valid_moves, TILE_SPACING)
			if best_m != Vector2i(-1, -1):
				_player_commit_move(best_m)
	elif action_mode == ActionMode.WALL or action_mode == ActionMode.POWER_LASER_WALL:
		var is_laser := (action_mode == ActionMode.POWER_LASER_WALL)
		var raw_wx := pt.x / TILE_SPACING + 3.5
		var raw_wy := pt.z / TILE_SPACING + 3.5
		if raw_wx < -0.6 or raw_wx > 7.6 or raw_wy < -0.6 or raw_wy > 7.6:
			return
		var wx := clampi(roundi(raw_wx), 0, BoardLogic.WALL_GRID - 1)
		var wy := clampi(roundi(raw_wy), 0, BoardLogic.WALL_GRID - 1)
		var tapped_key := Vector2i(wx, wy)

		if tapped_key == selected_wall_key or (not is_touch and _mouse_hovered_wall and selected_wall_key == Vector2i(-1, -1)):
			var check := logic.can_place_wall(wx, wy, wall_horizontal, current_player_id, is_laser)
			if check["ok"]:
				if is_laser:
					_player_commit_power_laser_wall(wx, wy, wall_horizontal)
				else:
					_player_commit_wall(wx, wy, wall_horizontal)
			else:
				selected_wall_key = tapped_key
				_show_wall_preview_at_key(wx, wy)
				AudioManager.play_sfx("click", 0.0)
				_update_hud()
		else:
			selected_wall_key = tapped_key
			_show_wall_preview_at_key(wx, wy)
			AudioManager.play_sfx("click")
			_update_hud()
	elif action_mode == ActionMode.WALL_REMOVE:
		var own_walls := logic.get_player_walls(current_player_id)
		var closest_w: Dictionary = {}
		var best_dist := 1.90 if is_touch else 1.45
		for w in own_walls:
			var wpos := wall_to_world(w["key"].x, w["key"].y)
			var d := Vector2(pt.x - wpos.x, pt.z - wpos.z).length()
			if d < best_dist:
				best_dist = d
				closest_w = w
		if not closest_w.is_empty():
			_player_commit_wall_retrieve(closest_w)
	elif action_mode == ActionMode.POWER_TILE:
		if active_power_id == "teleport":
			var tp_tiles := logic.get_valid_teleport_tiles(current_player_id, 3)
			if tp_tiles.has(tile):
				_player_commit_power_teleport(tile)
			elif not tp_tiles.is_empty():
				var best_tp := Vector2i(-1, -1)
				var best_d := TILE_SPACING * (0.92 if is_touch else 0.68)
				for cand_tp in tp_tiles:
					var tw := grid_to_world(cand_tp)
					var d := Vector2(pt.x - tw.x, pt.z - tw.z).length()
					if d < best_d:
						best_d = d
						best_tp = cand_tp
				if best_tp != Vector2i(-1, -1):
					_player_commit_power_teleport(best_tp)
				else:
					AudioManager.play_sfx("click", 0.0)
					_show_action_hint("⚡ Clique sur l'une des cases à portail lumineux (1 à 3 cases Haut/Bas/Gauche/Droite) !", Color(0.22, 0.96, 1.0))
		elif active_power_id == "dynamite":
			if logic.is_in_bounds(tile) and tile != logic.players[current_player_id]["pos"]:
				_player_commit_power_trap(tile)
		elif logic.can_place_trap_at(tile, current_player_id, active_power_id != "turret"):
			_player_commit_power_trap(tile)
	elif action_mode == ActionMode.POWER_RIVAL:
		var rival_id := logic.get_player_at(tile)
		if rival_id >= 0 and logic.is_player_hidden_from(rival_id, current_player_id):
			rival_id = -1
		if (rival_id < 0 or rival_id == current_player_id) and is_touch:
			var best_d := TILE_SPACING * 0.95
			for other in logic.players:
				var oid: int = int(other["id"])
				if oid == current_player_id or bool(other.get("finished", false)):
					continue
				if logic.is_player_hidden_from(oid, current_player_id):
					continue
				var rw := grid_to_world(other["pos"])
				var d := Vector2(pt.x - rw.x, pt.z - rw.z).length()
				if d < best_d:
					best_d = d
					rival_id = oid
		if rival_id >= 0 and rival_id != current_player_id:
			if active_power_id == "snowball":
				var sb_chk := logic.can_target_rival_weapon(current_player_id, rival_id)
				if bool(sb_chk["ok"]):
					_player_commit_power_snowball(rival_id)
				else:
					AudioManager.play_sfx("click", 0.0)
					_show_action_hint(str(sb_chk["reason"]), Color(0.56, 0.92, 1.0))
			elif active_power_id == "pistol":
				var ps_chk := logic.can_target_rival_weapon(current_player_id, rival_id)
				if bool(ps_chk["ok"]):
					_player_commit_power_pistol(rival_id)
				else:
					AudioManager.play_sfx("click", 0.0)
					_show_action_hint(str(ps_chk["reason"]), Color(1.0, 0.56, 0.24))
			else:
				var sw_check := logic.can_swap_with_rival(current_player_id, rival_id)
				if bool(sw_check["ok"]):
					_player_commit_power_swap(rival_id)
				else:
					AudioManager.play_sfx("click", 0.0)
					_show_action_hint(str(sw_check["reason"]), Color(1.0, 0.72, 0.22))
	elif action_mode == ActionMode.POWER_WALL:
		var adj := logic.get_adjacent_walls(logic.players[current_player_id]["pos"], false)
		var closest_w: Dictionary = {}
		var best_dist := 1.90 if is_touch else 1.45
		for w in adj:
			var wpos := wall_to_world(w["key"].x, w["key"].y)
			var d := Vector2(pt.x - wpos.x, pt.z - wpos.z).length()
			if d < best_dist:
				best_dist = d
				closest_w = w
		if not closest_w.is_empty():
			_player_commit_power_hammer(closest_w)

func _on_confirm_wall_pressed() -> void:
	if (action_mode != ActionMode.WALL and action_mode != ActionMode.POWER_LASER_WALL) or is_busy or match_over:
		return
	var is_laser := (action_mode == ActionMode.POWER_LASER_WALL)
	var key := selected_wall_key if selected_wall_key != Vector2i(-1, -1) else hovered_wall_key
	if key == Vector2i(-1, -1):
		_show_toast("Touche d'abord un emplacement sur le plateau !", Color(1.0, 0.78, 0.24))
		return
	var check := logic.can_place_wall(key.x, key.y, wall_horizontal, current_player_id, is_laser)
	if check["ok"]:
		if is_laser:
			_player_commit_power_laser_wall(key.x, key.y, wall_horizontal)
		else:
			_player_commit_wall(key.x, key.y, wall_horizontal)
	else:
		AudioManager.play_sfx("click", 0.0)
		_show_toast(check["reason"], Color(1.0, 0.36, 0.32))

func _try_direction_move(dir: Vector2i) -> void:
	if action_mode != ActionMode.MOVE:
		_set_action_mode(ActionMode.MOVE)
	var origin: Vector2i = logic.players[current_player_id]["pos"]
	var valid_moves := logic.get_valid_moves(current_player_id, true)
	if valid_moves.has(origin + dir):
		_player_commit_move(origin + dir)
		return
	if valid_moves.has(origin + dir * 2):
		_player_commit_move(origin + dir * 2)
		return
	for m in valid_moves:
		var delta := m - origin
		if (dir.x != 0 and signi(delta.x) == signi(dir.x)) or (dir.y != 0 and signi(delta.y) == signi(dir.y)):
			_player_commit_move(m)
			return

# ==============================================================================
# ACTION EXECUTION (HUMAN + BOT SHARED)
# ==============================================================================

func _broadcast_local_move(actor_slot: int, target: Vector2i) -> void:
	if OnlineMultiplayer == null or not OnlineMultiplayer.is_online_match or _executing_remote:
		return
	var pl := logic.players[actor_slot]
	if int(pl.get("stealth_turns", 0)) > 0:
		var will_reveal := (int(pl["stealth_turns"]) <= 1) or logic.is_goal_tile(actor_slot, target) or logic.traps.has(target)
		if will_reveal:
			var old_p: Vector2i = pl["pos"]
			OnlineMultiplayer.submit_match_action({
				"type": "stealth_reveal",
				"actor_slot": actor_slot,
				"from_pos": [old_p.x, old_p.y],
				"target": [target.x, target.y],
				"unmasked": false,
			})
		else:
			# Server receives target over TLS to validate 9x9 geometry into mawa_internal vault;
			# OnlineMultiplayer.sanitize_action_for_network() strips target before Realtime broadcast!
			OnlineMultiplayer.submit_match_action({
				"type": "stealth_move",
				"actor_slot": actor_slot,
				"target": [target.x, target.y],
				"remaining_turns": int(pl["stealth_turns"]) - 1,
				"gift_tile": [target.x, target.y] if logic.gifts.has(target) else [],
			})
	else:
		OnlineMultiplayer.submit_match_action({
			"type": "move",
			"actor_slot": actor_slot,
			"target": [target.x, target.y],
		})

func _player_commit_move(target: Vector2i) -> void:
	if is_busy or match_over:
		return
	is_busy = true
	_clear_highlights()
	_broadcast_local_move(current_player_id, target)
	await _execute_move(current_player_id, target)
	is_busy = false
	if not match_over:
		_advance_to_next_player()

func _player_commit_wall(wx: int, wy: int, horizontal: bool) -> void:
	if is_busy or match_over:
		return
	is_busy = true
	selected_wall_key = Vector2i(-1, -1)
	wall_preview_node.visible = false
	_hide_wall_tactic_pill()
	_clear_highlights()
	if OnlineMultiplayer != null and OnlineMultiplayer.is_online_match and not _executing_remote:
		OnlineMultiplayer.submit_match_action({"type": "wall", "actor_slot": current_player_id, "wx": wx, "wy": wy, "horizontal": horizontal})
	await _execute_wall_placement(current_player_id, wx, wy, horizontal)
	is_busy = false
	if not match_over:
		_advance_to_next_player()

func _player_commit_power_laser_wall(wx: int, wy: int, horizontal: bool) -> void:
	if is_busy or match_over:
		return
	is_busy = true
	selected_wall_key = Vector2i(-1, -1)
	wall_preview_node.visible = false
	_hide_wall_tactic_pill()
	_clear_highlights()
	if OnlineMultiplayer != null and OnlineMultiplayer.is_online_match and not _executing_remote:
		OnlineMultiplayer.submit_match_action({"type": "laser_wall", "actor_slot": current_player_id, "power_index": active_power_index, "wx": wx, "wy": wy, "horizontal": horizontal})
	await _execute_power_laser_wall(current_player_id, active_power_index, wx, wy, horizontal)
	is_busy = false
	if not match_over:
		_advance_to_next_player()

func _player_commit_wall_retrieve(wall_dict: Dictionary) -> void:
	if is_busy or match_over:
		return
	is_busy = true
	_clear_highlights()
	if OnlineMultiplayer != null and OnlineMultiplayer.is_online_match and not _executing_remote:
		var wk: Vector2i = wall_dict["key"]
		OnlineMultiplayer.submit_match_action({"type": "retrieve_wall", "actor_slot": current_player_id, "wx": wk.x, "wy": wk.y, "horizontal": bool(wall_dict["horizontal"])})
	await _execute_wall_retrieve(current_player_id, wall_dict)
	is_busy = false
	if not match_over:
		_advance_to_next_player()

func _player_commit_power_trap(tile: Vector2i) -> void:
	if is_busy or match_over:
		return
	is_busy = true
	_clear_highlights()
	if active_power_id == "turret":
		if OnlineMultiplayer != null and OnlineMultiplayer.is_online_match and not _executing_remote:
			OnlineMultiplayer.submit_match_action({"type": "power_turret", "actor_slot": current_player_id, "power_index": active_power_index, "tile": [tile.x, tile.y]})
		await _execute_power_turret(current_player_id, active_power_index, tile)
	elif active_power_id == "dynamite":
		if OnlineMultiplayer != null and OnlineMultiplayer.is_online_match and not _executing_remote:
			OnlineMultiplayer.submit_match_action({"type": "power_dynamite", "actor_slot": current_player_id, "power_index": active_power_index, "tile": [tile.x, tile.y]})
		await _execute_power_dynamite(current_player_id, active_power_index, tile)
	else:
		if OnlineMultiplayer != null and OnlineMultiplayer.is_online_match and not _executing_remote:
			OnlineMultiplayer.submit_match_action({"type": "power_trap", "actor_slot": current_player_id, "power_index": active_power_index, "trap_type": active_power_id, "tile": [tile.x, tile.y]})
		await _execute_power_trap(current_player_id, active_power_index, active_power_id, tile)
	is_busy = false
	if not match_over:
		_advance_to_next_player()

func _player_commit_power_swap(rival_id: int) -> void:
	if is_busy or match_over:
		return
	is_busy = true
	_clear_highlights()
	if OnlineMultiplayer != null and OnlineMultiplayer.is_online_match and not _executing_remote:
		OnlineMultiplayer.submit_match_action({"type": "power_swap", "actor_slot": current_player_id, "power_index": active_power_index, "rival_id": rival_id})
	await _execute_power_swap(current_player_id, active_power_index, rival_id)
	is_busy = false
	if not match_over:
		_advance_to_next_player()

func _player_commit_power_snowball(rival_id: int) -> void:
	if is_busy or match_over:
		return
	is_busy = true
	_clear_highlights()
	if OnlineMultiplayer != null and OnlineMultiplayer.is_online_match and not _executing_remote:
		OnlineMultiplayer.submit_match_action({"type": "power_snowball", "actor_slot": current_player_id, "power_index": active_power_index, "rival_id": rival_id})
	await _execute_power_snowball(current_player_id, active_power_index, rival_id)
	is_busy = false
	if not match_over:
		_advance_to_next_player()

func _player_commit_power_pistol(rival_id: int) -> void:
	if is_busy or match_over:
		return
	is_busy = true
	_clear_highlights()
	if OnlineMultiplayer != null and OnlineMultiplayer.is_online_match and not _executing_remote:
		OnlineMultiplayer.submit_match_action({"type": "power_pistol", "actor_slot": current_player_id, "power_index": active_power_index, "rival_id": rival_id})
	await _execute_power_pistol(current_player_id, active_power_index, rival_id)
	is_busy = false
	if not match_over:
		_advance_to_next_player()

func _player_commit_power_teleport(dest_tile: Vector2i) -> void:
	if is_busy or match_over:
		return
	is_busy = true
	_clear_highlights()
	if OnlineMultiplayer != null and OnlineMultiplayer.is_online_match and not _executing_remote:
		OnlineMultiplayer.submit_match_action({"type": "power_teleport", "actor_slot": current_player_id, "power_index": active_power_index, "tile": [dest_tile.x, dest_tile.y]})
	await _execute_power_teleport(current_player_id, active_power_index, dest_tile)
	is_busy = false
	if not match_over:
		_advance_to_next_player()

func _player_commit_power_hammer(wall_dict: Dictionary) -> void:
	if is_busy or match_over:
		return
	is_busy = true
	_clear_highlights()
	if OnlineMultiplayer != null and OnlineMultiplayer.is_online_match and not _executing_remote:
		var wk: Vector2i = wall_dict["key"]
		OnlineMultiplayer.submit_match_action({"type": "power_hammer", "actor_slot": current_player_id, "power_index": active_power_index, "wx": wk.x, "wy": wk.y, "horizontal": bool(wall_dict["horizontal"])})
	await _execute_power_hammer(current_player_id, active_power_index, wall_dict)
	is_busy = false
	if not match_over:
		_advance_to_next_player()

# ==============================================================================
# CONTEXTUAL CALL & RESPONSE RIVALRY DIALOGUE ENGINE
# ==============================================================================

func _find_nearest_rival(player_id: int, max_manhattan: int = 99) -> int:
	var origin: Vector2i = logic.players[player_id]["pos"]
	var best_id := -1
	var best_d := max_manhattan + 1
	for other in logic.players:
		var oid: int = int(other["id"])
		if oid == player_id or bool(other.get("finished", false)):
			continue
		var d := absi(other["pos"].x - origin.x) + absi(other["pos"].y - origin.y)
		if d < best_d:
			best_d = d
			best_id = oid
	return best_id

func _find_leader_info() -> Dictionary:
	var leader_id := -1
	var best_dist := 999
	var dists: Dictionary = {}
	for pl in logic.players:
		var pid: int = int(pl["id"])
		if bool(pl.get("finished", false)):
			continue
		var d := logic.shortest_distance_to_goal(pid)
		if d < 0:
			d = 99
		dists[pid] = d
		if d < best_dist:
			best_dist = d
			leader_id = pid
	var others: Array[int] = []
	for pl in logic.players:
		var pid: int = int(pl["id"])
		if pid != leader_id and not bool(pl.get("finished", false)):
			others.append(pid)
	return {"leader_id": leader_id, "leader_dist": best_dist, "others": others, "dists": dists}

func _get_goal_direction_label(player_id: int) -> String:
	if player_id < 0 or player_id >= logic.players.size():
		return "bord opposé"
	var pl := logic.players[player_id]
	if str(pl.get("goal_axis", "y")) == "y":
		return "Sud" if int(pl.get("goal_val", 8)) == 8 else "Nord"
	return "Est" if int(pl.get("goal_val", 8)) == 8 else "Ouest"

func _get_dialogue_tag_for_event(event_key: String, is_reply: bool) -> Dictionary:
	if is_reply:
		match event_key:
			"alliance_betrayal":
				return {"tag": "Trahison", "color": Color(1.0, 0.28, 0.56)}
			"snitch_leader", "near_win_reply":
				return {"tag": "Panique", "color": Color(1.0, 0.68, 0.18)}
			"snitch_item":
				return {"tag": "Démasqué", "color": Color(1.0, 0.52, 0.26)}
			"alliance_reply", "tactical_alliance_reply":
				return {"tag": "Alliance", "color": Color(1.0, 0.84, 0.24)}
			"near_win_leader":
				return {"tag": "Taunt", "color": Color(0.32, 0.94, 1.0)}
			_:
				return {"tag": "Réplique", "color": Color(0.76, 0.86, 1.0)}
	else:
		match event_key:
			"snitch_leader":
				return {"tag": "Dénonciation", "color": Color(1.0, 0.36, 0.22)}
			"near_win_call":
				return {"tag": "Panique", "color": Color(1.0, 0.36, 0.22)}
			"snitch_item":
				return {"tag": "Alerte bonus", "color": Color(1.0, 0.64, 0.16)}
			"alliance_propose", "tactical_alliance_wall", "tactical_alliance_item":
				return {"tag": "Alliance", "color": Color(1.0, 0.84, 0.22)}
			"tactical_sabotage_tip":
				return {"tag": "Conseil fourbe", "color": Color(0.92, 0.52, 1.0)}
			"alliance_betrayal":
				return {"tag": "Trahison", "color": Color(1.0, 0.28, 0.56)}
			"trap_hit_banana", "trap_hit_blackhole", "turret_hit", "dynamite_hit":
				return {"tag": "Coup bas", "color": Color(1.0, 0.52, 0.20)}
			"wall_block":
				return {"tag": "Blocage", "color": Color(1.0, 0.72, 0.22)}
			"laser_wall_block":
				return {"tag": "Mur Laser", "color": Color(0.14, 0.94, 1.0)}
			"swap_used":
				return {"tag": "Hold-up", "color": Color(0.24, 0.94, 1.0)}
			"hammer_smash":
				return {"tag": "Démolition", "color": Color(1.0, 0.48, 0.16)}
			"gift_steal":
				return {"tag": "Vol de cadeau", "color": Color(1.0, 0.82, 0.26)}
			"ninja_used":
				return {"tag": "Furtif", "color": Color(0.76, 0.56, 1.0)}
			_:
				return {"tag": "Taunt", "color": Color(0.86, 0.76, 1.0)}

func _is_alliance_betrayal(actor_id: int, target_id: int) -> Dictionary:
	# Case 1: Direct betrayal of an active alliance partner!
	if not _active_alliance.is_empty():
		var a: int = int(_active_alliance.get("a", -1))
		var b: int = int(_active_alliance.get("b", -1))
		var lid: int = int(_active_alliance.get("target", -1))
		if (actor_id == a and target_id == b) or (actor_id == b and target_id == a):
			_active_alliance.clear()
			var l_name := str(logic.players[lid]["name"]) if (lid >= 0 and lid < logic.players.size()) else "le premier"
			return {"betrayal": true, "leader_name": l_name}
	# Case 2: Attacking a rival while ANOTHER player is <= 3 tiles from winning!
	var info := _find_leader_info()
	var leader_id: int = int(info["leader_id"])
	var leader_dist: int = int(info["leader_dist"])
	if leader_id >= 0 and leader_id != actor_id and leader_id != target_id and leader_dist <= 3:
		return {"betrayal": true, "leader_name": str(logic.players[leader_id]["name"])}
	return {"betrayal": false, "leader_name": ""}

func _build_banter_context() -> Dictionary:
	var info := _find_leader_info()
	var suspect_id := _last_observable_suspect_id
	if suspect_id < 0:
		# Check if any player is observably holding a dangerous power
		for pl in logic.players:
			if not (pl.get("powers", []) as Array).is_empty():
				suspect_id = int(pl["id"])
				break
	if suspect_id < 0 and int(info["leader_dist"]) <= 4:
		suspect_id = int(info["leader_id"])
	return {
		"leader_id": int(info["leader_id"]),
		"leader_dist": int(info["leader_dist"]),
		"observable_suspect_id": suspect_id,
	}

func _trigger_rivalry_exchange(
	event_key: String,
	actor_id: int,
	target_id: int,
	_actor_expr: String = "smug",
	_target_expr: String = "angry",
	_actor_taunt_anim: bool = false,
	extra_ctx: Dictionary = {}
) -> void:
	if actor_id >= 0 and actor_id < logic.players.size():
		if event_key in ["wall_block", "laser_wall_block", "trap_placed", "turret_placed", "trap_hit_banana", "trap_hit_blackhole", "turret_hit", "dynamite_hit", "swap_used", "ninja_used"]:
			_last_observable_suspect_id = actor_id

	var hostile_event := event_key in ["wall_block", "laser_wall_block", "trap_hit_banana", "trap_hit_blackhole", "turret_hit", "dynamite_hit", "swap_used", "snowball_hit", "pistol_hit"]
	if hostile_event and diplomacy != null and target_id >= 0 and actor_id >= 0 and actor_id != target_id:
		var g_amt := 3.2 if event_key in ["trap_hit_blackhole", "swap_used", "dynamite_hit", "pistol_hit"] else (2.4 if event_key in ["snowball_hit", "turret_hit", "trap_hit_banana"] else 1.5)
		diplomacy.add_grudge(target_id, actor_id, g_amt, logic.players)
		if actor_id == 0 and not bool(logic.players[0].get("is_bot", true)):
			if event_key in ["pistol_hit", "snowball_hit", "dynamite_hit", "swap_used"]:
				_human_habits_live["weapons"] = int(_human_habits_live.get("weapons", 0)) + 1
			if bool(logic.players[target_id].get("is_bot", false)):
				GameState.record_season_grudge(str(logic.players[target_id].get("char_id", "")), g_amt * 0.65)
		_dispatch_diplomacy_drama()
	var effective_key := event_key
	if hostile_event and target_id >= 0 and target_id != actor_id:
		# Check personal revenge memory first: did target recently block/trap actor within last 7 turns?
		var my_grudge: Dictionary = _grudge_map.get(actor_id, {})
		if int(my_grudge.get("attacker", -1)) == target_id and (total_turns - int(my_grudge.get("turn", -99))) <= 7:
			effective_key = "revenge_hit"
			_grudge_map.erase(actor_id)
		else:
			var bet := _is_alliance_betrayal(actor_id, target_id)
			if bool(bet["betrayal"]):
				effective_key = "alliance_betrayal"
		# Record new grudge so the victim can deliver a genuine revenge line later!
		_grudge_map[target_id] = {"attacker": actor_id, "turn": total_turns}

	var ctx := _build_banter_context()
	for k in extra_ctx:
		ctx[k] = extra_ctx[k]
	var t_world := grid_to_world(logic.players[target_id]["pos"]) if (target_id >= 0 and target_id < logic.players.size()) else Vector3.ZERO
	dialogue_director.propose_event(effective_key, actor_id, target_id, logic.players, ctx, t_world)

func _trigger_item_snitch(holder_id: int, _power_id: String) -> void:
	if holder_id < 0 or holder_id >= logic.players.size():
		return
	_last_observable_suspect_id = holder_id
	dialogue_director.propose_event("snitch_item", holder_id, -1, logic.players, _build_banter_context())
	_last_snitch_turn = total_turns

func _trigger_alliance_scheme(proposer_id: int, ally_id: int, leader_id: int, _include_leader_taunt: bool = false) -> void:
	if proposer_id < 0 or ally_id < 0 or leader_id < 0:
		return
	if proposer_id == ally_id or proposer_id == leader_id or ally_id == leader_id:
		return
	_active_alliance = {"a": proposer_id, "b": ally_id, "target": leader_id, "turns_left": 6}
	_last_alliance_turn = total_turns
	dialogue_director.propose_event("near_win", leader_id, proposer_id, logic.players, _build_banter_context())

func _maybe_trigger_table_scheme() -> void:
	# Strictly contextual: ONLY alert when a leader is actually close to winning!
	if match_over or total_turns < 2:
		return
	if dialogue_director.has_active_bubble():
		return
	var info := _find_leader_info()
	var leader_id: int = int(info["leader_id"])
	var leader_dist: int = int(info["leader_dist"])
	var others: Array[int] = info["others"]

	if others.size() >= 2 and leader_dist <= 3 and (total_turns - _last_alliance_turn) >= 5:
		others.shuffle()
		_trigger_alliance_scheme(others[0], others[1], leader_id, true)

func _execute_move(player_id: int, target: Vector2i) -> void:
	var pl := logic.players[player_id]
	var old_pos: Vector2i = pl["pos"]
	var final_target: Vector2i = target

	# Check if moving onto an invisible stealthed rival -> DÉMASQUÉ ambush reveal!
	var hidden_occ := logic.get_player_at(final_target)
	if hidden_occ >= 0 and hidden_occ != player_id and int(logic.players[hidden_occ].get("stealth_turns", 0)) > 0:
		_reveal_stealth_pawn(hidden_occ, true)
		if player_id == 0:
			_track_human_mission("swap_or_unmask", 1)
		var dir := final_target - old_pos
		var vault_tile := final_target + dir
		if logic.is_in_bounds(vault_tile) and not logic.is_blocked_between(final_target, vault_tile) and not logic.is_tile_occupied(vault_tile, player_id):
			final_target = vault_tile
		else:
			var fallback_moves := logic.get_valid_moves(player_id, false)
			if not fallback_moves.is_empty():
				final_target = fallback_moves[0]
			else:
				final_target = old_pos
		await _gameplay_timer(0.24).timeout
		if not is_inside_tree():
			return

	var jumped_rival_id := -1
	if absi(final_target.x - old_pos.x) + absi(final_target.y - old_pos.y) >= 2:
		var mid := Vector2i((old_pos.x + final_target.x) / 2, (old_pos.y + final_target.y) / 2)
		jumped_rival_id = logic.get_player_at(mid)
		if jumped_rival_id < 0:
			jumped_rival_id = _find_nearest_rival(player_id, 2)

	var is_stealthed_mover := int(pl.get("stealth_turns", 0)) > 0
	var hidden_from_viewer := not _is_pawn_visible_to_viewer(player_id)
	pl["pos"] = final_target

	if hidden_from_viewer:
		# TRUE INVISIBILITY: rivals NEVER see the stealthed pawn move, hop, depress tiles, or drop dust!
		if pawn_nodes.has(player_id):
			pawn_nodes[player_id].position = grid_to_world_seated(final_target)
		_sync_tile_depressions()
		if randf() < 0.48:
			var ghost_obs := _pick_uninvolved_observer(player_id)
			if ghost_obs >= 0:
				dialogue_director.propose_situation("fumigene_invisible", ghost_obs, logic.players, {"priority": DialogueDirector.Priority.P3_FUN})
		await _gameplay_timer(0.22).timeout
		if not is_inside_tree():
			return
	else:
		var from_w := grid_to_world_seated(old_pos)
		var to_w := grid_to_world_seated(final_target)
		AudioManager.play_jump_whoosh(_to_global_arena(from_w))
		# Immediately release the tile the pawn just jumped OFF so it springs back up naturally!
		_release_tile_if_vacated(old_pos, player_id)
		var pl_cos: Dictionary = CustomizationCatalog.normalize_loadout(pl.get("cosmetics", {}))
		var pvars: Dictionary = pl_cos.get("variants", {}) if pl_cos.get("variants") is Dictionary else {}
		var trail_id: String = str(pl_cos.get("trail", "none"))
		if trail_id != "none" and not trail_id.is_empty() and not is_stealthed_mover:
			var t_item := CustomizationCatalog.get_item(trail_id)
			var t_mk: String = str(t_item.get("mesh_key", "trail_flame")) if not t_item.is_empty() else trail_id
			var t_v := CustomizationCatalog.get_variant(t_item, str(pvars.get("trail", ""))) if not t_item.is_empty() else {}
			VFX_LAB.call("spawn_movement_trail", vfx_root, from_w, to_w, t_mk, t_v.get("color", pl["accent"]), t_v.get("color2", pl["color"]))
		await pawn_nodes[player_id].animate_hop_to(to_w)
		if not is_inside_tree():
			return
		# Tactile weighted touchdown: surface-matched 3D spatial footstep + carved-stone tile thump!
		AudioManager.play_footstep(str(_active_arena.get("id", "ciel_eternel")), _to_global_arena(to_w))
		_sync_tile_depressions(final_target)
		_spawn_landing_dust_vfx(grid_to_world(final_target), pl["color"])
		var imp_id: String = str(pl_cos.get("impact_fx", "none"))
		if imp_id != "none" and not imp_id.is_empty() and absi(final_target.x - old_pos.x) + absi(final_target.y - old_pos.y) >= 2 and not is_stealthed_mover:
			var imp_item := CustomizationCatalog.get_item(imp_id)
			var imp_v := CustomizationCatalog.get_variant(imp_item, str(pvars.get("impact_fx", ""))) if not imp_item.is_empty() else {}
			var imp_style: String = "impact_" + str(imp_v.get("id", "fire"))
			VFX_LAB.call("spawn_custom_impact_fx", vfx_root, grid_to_world(final_target), imp_style, imp_v.get("color", pl["accent"]), imp_v.get("color2", pl["color"]))

	# Check if player jumped over a rival -> contextual reaction (only if visible!)
	if jumped_rival_id >= 0 and jumped_rival_id != player_id and not hidden_from_viewer:
		_trigger_rivalry_exchange("jump_over", player_id, jumped_rival_id, "smug", "surprised", true)
		_maybe_trigger_bleacher_spectacular(player_id)
	elif not hidden_from_viewer and not logic.gifts.has(final_target):
		# Detect player stepping right next to a Mystery Gift crate -> occasional contextual `gift_approach`
		for gtile in logic.gifts:
			var gt: Vector2i = gtile
			if absi(gt.x - final_target.x) + absi(gt.y - final_target.y) == 1:
				if randf() < 0.34:
					var g_obs := _pick_uninvolved_observer(player_id)
					if g_obs >= 0:
						dialogue_director.propose_situation("gift_approach", g_obs, logic.players, {"priority": DialogueDirector.Priority.P3_FUN})
				break

	# Spectators on the bleachers track the live move inside the arena!
	var move_focus_world := grid_to_world(final_target)
	for fin_pl in logic.players:
		var fpid: int = int(fin_pl["id"])
		if bool(fin_pl.get("finished", false)) and pawn_nodes.has(fpid):
			pawn_nodes[fpid].spectate_watch_point(move_focus_world)

	if not bool(pl.get("is_bot", true)) and player_id == 0:
		_human_habits_live["moves"] = int(_human_habits_live.get("moves", 0)) + 1
		if final_target.x >= 3 and final_target.x <= 5:
			_human_habits_live["center"] = int(_human_habits_live.get("center", 0)) + 1
		if final_target.x >= 5:
			_human_habits_live["right"] = int(_human_habits_live.get("right", 0)) + 1
		TelemetryClient.record_board_interaction("move", final_target, str(_active_arena.get("id", "")))

	# 1A. Collect Mystery / Revealed Gift on landed tile FIRST (so a hidden trap planted UNDER the gift
	#     is dramatically exposed and immediately springs on the greedy rival!)
	var had_baited_gift := false
	if logic.gifts.has(final_target):
		had_baited_gift = logic.traps.has(final_target)
		var preset_power: String = str(logic.gifts[final_target])
		logic.gifts.erase(final_target)
		_sync_gift_visuals()
		var new_power := preset_power if preset_power != "" else logic.pick_random_power_id(GameState.POWER_KEYS)
		var pinfo := GameState.get_power_info(new_power)
		if pl["powers"].size() < GameState.MAX_POWERS_HELD:
			pl["powers"].append(new_power)
		else:
			pl["powers"][0] = new_power
		if player_id == 0:
			_human_habits_live["gifts"] = int(_human_habits_live.get("gifts", 0)) + 1
			GameState.record_stat("gifts_collected", 1)
			_track_human_mission("gift_collected", 1)
		AudioManager.play_sfx("gift")
		_spawn_burst_vfx(grid_to_world(final_target), pinfo.get("color", Color(1.0, 0.84, 0.16)))
		# Cursed Gifts Mutator (Platine+): 35% surprise (Cursed Knockback OR Double-Power Jackpot!)
		if logic.cursed_gifts_enabled and not had_baited_gift and logic.rng.randf() < 0.35:
			if logic.rng.randf() < 0.50 and not logic.is_goal_tile(player_id, final_target):
				var curse_pos := logic.compute_pushback_tiles(player_id, 2)
				if curse_pos != final_target:
					pl["pos"] = curse_pos
					AudioManager.play_sfx("dynamite", 0.08, 0.72)
					_spawn_burst_vfx(grid_to_world(final_target), Color(1.0, 0.28, 0.42))
					_show_toast("💣 CADEAU MAUDIT ! %s recule de 2 cases !" % str(pl["display_name"]), Color(1.0, 0.34, 0.44))
					if pawn_nodes.has(player_id):
						await pawn_nodes[player_id].animate_move_to(grid_to_world_seated(curse_pos))
					final_target = curse_pos
			else:
				var bonus_pw := logic.pick_random_power_id(GameState.POWER_KEYS)
				if pl["powers"].size() < GameState.MAX_POWERS_HELD:
					pl["powers"].append(bonus_pw)
				_show_toast("✨ JACKPOT MAUDIT ! Double pouvoir pour %s !" % str(pl["display_name"]), Color(1.0, 0.88, 0.24))
		if not had_baited_gift and not hidden_from_viewer:
			dialogue_director.propose_event("gift_grabbed", player_id, -1, logic.players, _build_banter_context())

	# 1B. Check Trap on landed tile (including traps hidden UNDER a gift! Own & ally traps NEVER trigger on teammates!)
	if logic.traps.has(final_target):
		var trap: Dictionary = logic.traps[final_target]
		var t_owner := int(trap["owner"])
		if t_owner != player_id and not logic.are_allies(t_owner, player_id):
			if int(pl.get("stealth_turns", 0)) > 0:
				_reveal_stealth_pawn(player_id, true)
			var ttype: String = trap["type"]
			var trap_owner: int = trap["owner"]
			logic.traps.erase(final_target)
			_remove_trap_visual(final_target)
			total_traps_triggered += 1
			pl["traps_triggered"] += 1
			_combo_count += 1

			if ttype == "banana":
				if trap_owner == 0:
					GameState.record_stat("bananas_triggered", 1)
				AudioManager.play_sfx_3d("banana", _to_global_arena(grid_to_world(final_target)))
				_trigger_camera_shake(0.14, 0.20)
				if had_baited_gift:
					dialogue_director.propose_situation("banana_trigger", trap_owner, logic.players, {"priority": DialogueDirector.Priority.P1_CRITICAL, "tag": "Piège Cadeau", "interrupt": true})
				else:
					_trigger_rivalry_exchange("banana_slip", trap_owner, player_id, "happy", "dizzy", true)
				_spawn_burst_vfx(grid_to_world(final_target), Color(1.0, 0.88, 0.18))
				var slip_target := logic.compute_banana_slip_target(player_id, 3)
				pl["pos"] = slip_target
				_release_tile_if_vacated(final_target, player_id)
				await pawn_nodes[player_id].animate_slip_to(grid_to_world_seated(slip_target))
				_sync_tile_depressions(slip_target)
			elif ttype == "blackhole" or ttype == "hole":
				var bh_w := grid_to_world(final_target)
				AudioManager.play_sfx_3d("hole_fall" if ttype == "hole" else "blackhole", _to_global_arena(bh_w))
				_trigger_camera_shake(0.24, 0.28)
				var fx_c1 := Color(0.95, 0.36, 0.14) if ttype == "hole" else Color(0.76, 0.20, 1.0)
				var fx_c2 := Color(0.24, 0.12, 0.08) if ttype == "hole" else Color(0.22, 0.84, 1.0)
				VFX_LAB.call("spawn_explosion_energy", vfx_root, bh_w, fx_c1, fx_c2, 1.05)
				if ttype == "blackhole":
					VFX_LAB.call("spawn_lightning_strike", vfx_root, bh_w + Vector3(0, 5.2, 0), bh_w, Color(0.96, 0.98, 1.0), Color(0.74, 0.18, 1.0))
				if had_baited_gift:
					dialogue_director.propose_situation("hole_start", trap_owner, logic.players, {"priority": DialogueDirector.Priority.P1_CRITICAL, "tag": "Piège Cadeau", "interrupt": true})
				else:
					_trigger_rivalry_exchange("black_hole", trap_owner, player_id, "smug", "surprised", true)
				# STRICT RULE: Falling into ANY Hole / Black Hole ALWAYS returns victim to their exact starting tile!
				var warp_target := logic.compute_blackhole_target(player_id)
				pl["pos"] = warp_target
				_release_tile_if_vacated(final_target, player_id)
				await pawn_nodes[player_id].animate_warp_to(grid_to_world_seated(warp_target))
				_sync_tile_depressions(warp_target)

	# 2. Check Auto-Turrets (Mitrailleuses) within 1-tile radius! (Stealthed ninjas sneak silently past turrets!)
	if int(pl.get("stealth_turns", 0)) <= 0:
		await _check_and_fire_turrets_at(player_id)
		if not is_inside_tree():
			return

	# 3. Check Mystery / Revealed Gift on final displaced tile (if pushed/slipped onto another gift!)
	var cur_pos: Vector2i = pl["pos"]
	if cur_pos != final_target and logic.gifts.has(cur_pos):
		var preset_power: String = str(logic.gifts[cur_pos])
		logic.gifts.erase(cur_pos)
		_sync_gift_visuals()
		var new_power := preset_power if preset_power != "" else logic.pick_random_power_id(GameState.POWER_KEYS)
		var pinfo := GameState.get_power_info(new_power)
		if pl["powers"].size() < GameState.MAX_POWERS_HELD:
			pl["powers"].append(new_power)
		else:
			pl["powers"][0] = new_power
		if player_id == 0:
			_track_human_mission("gift_collected", 1)
		if not hidden_from_viewer:
			AudioManager.play_sfx("gift")
			_spawn_burst_vfx(grid_to_world(cur_pos), Color(1.0, 0.84, 0.24))
			_spawn_confetti_vfx(grid_to_world(cur_pos) + Vector3(0, 0.55, 0))
			_trigger_camera_shake(0.08, 0.14)
			_show_toast("Cadeau ! %s obtient : %s" % [pl["display_name"], pinfo["name"]], Color(1.0, 0.86, 0.25))
			var jealous_rival := _find_nearest_rival(player_id, 4)
			_trigger_rivalry_exchange("gift_opened", player_id, jealous_rival, "happy", "pout", false)
			await pawn_nodes[player_id].animate_celebrate()

	# 3b. Resolve Living Arena Special Tile Modifier (with finite durability & shattering!)
	if not logic.is_goal_tile(player_id, pl["pos"]):
		var move_dir := final_target - old_pos
		var sp_res := logic.resolve_arena_special(player_id, pl["pos"], move_dir)
		if bool(sp_res.get("triggered", false)):
			var sp_col: Color = sp_res.get("color", Color(0.24, 0.94, 1.0))
			var sp_dest: Vector2i = sp_res.get("new_pos", pl["pos"])
			var sp_type: String = str(sp_res.get("type", ""))
			var sp_broke: bool = bool(sp_res.get("broken", false))
			if player_id == 0:
				_track_human_mission("arena_modifier_triggered", 1)
			if not hidden_from_viewer:
				if sp_type in ["star_portal", "astral_portal"]:
					AudioManager.play_sfx("swap", 0.05, 0.84)
				elif sp_type == "magma_geyser":
					AudioManager.play_sfx("dynamite", 0.05, 0.84)
					AudioManager.play_crowd_gasp()
				else:
					AudioManager.play_spring_boing()
				GameState.trigger_haptic(26)
				_spawn_burst_vfx(grid_to_world(pl["pos"]), sp_col)
				_show_toast(str(sp_res.get("toast", "%s active l'arène !")) % pl["display_name"], sp_col)
			if sp_dest != pl["pos"]:
				var prev_sp_pos: Vector2i = pl["pos"]
				pl["pos"] = sp_dest
				if hidden_from_viewer:
					if pawn_nodes.has(player_id):
						pawn_nodes[player_id].position = grid_to_world_seated(sp_dest)
					_sync_tile_depressions()
				else:
					_release_tile_if_vacated(prev_sp_pos, player_id)
					if sp_type in ["star_portal", "astral_portal"]:
						VFX_LAB.call("spawn_explosion_energy", vfx_root, grid_to_world(sp_dest), sp_col, Color(0.24, 0.94, 1.0), 0.78)
						await pawn_nodes[player_id].animate_warp_to(grid_to_world_seated(sp_dest))
					else:
						await pawn_nodes[player_id].animate_hop_to(grid_to_world_seated(sp_dest), 0.22)
					if not is_inside_tree():
						return
					_sync_tile_depressions(sp_dest)
			if bool(sp_res.get("spawn_gift", false)):
				var spawned_g := logic.maybe_respawn_gift()
				if spawned_g != Vector2i(-1, -1):
					_sync_gift_visuals()
			# Update 3D durability pips OR shatter depleted spring/portal!
			if sp_broke:
				for bt in (sp_res.get("broken_tiles", []) as Array):
					_shatter_arena_special_visual(bt, sp_col)
				if not hidden_from_viewer:
					AudioManager.play_sfx("hammer", 0.06, 0.65)
					dialogue_director.propose_event("arena_special_broke", player_id, -1, logic.players, _build_banter_context())
			else:
				_sync_arena_special_visuals()
				if not hidden_from_viewer:
					var sp_ev := "arena_special_hazard" if sp_type == "magma_geyser" else "arena_special_boost"
					dialogue_director.propose_event(sp_ev, player_id, -1, logic.players, _build_banter_context())
			_update_hud()

	# Track recent position for anti-oscillation + detect thrilling lead overtake!
	logic.record_player_move(player_id, pl["pos"])
	if not hidden_from_viewer and not logic.is_goal_tile(player_id, pl["pos"]):
		var lead_now := _find_leader_info()
		var cur_lead_id: int = int(lead_now["leader_id"])
		var cur_lead_dist: int = int(lead_now["leader_dist"])
		if cur_lead_id == player_id and _prev_leader_id >= 0 and _prev_leader_id != player_id and cur_lead_dist <= 4:
			var overtake_ctx := _build_banter_context()
			overtake_ctx["dist"] = cur_lead_dist
			dialogue_director.propose_event("lead_overtake", player_id, _prev_leader_id, logic.players, overtake_ctx)
		if cur_lead_id >= 0:
			_prev_leader_id = cur_lead_id

	# 4. Tick down Fumigène Ninja moves AFTER moving -> dramatic smoke reappearance on 0!
	if is_stealthed_mover and int(pl.get("stealth_turns", 0)) > 0 and not logic.is_goal_tile(player_id, pl["pos"]):
		pl["stealth_turns"] = maxi(0, int(pl["stealth_turns"]) - 1)
		if int(pl["stealth_turns"]) <= 0:
			_reveal_stealth_pawn(player_id, false)
			await _gameplay_timer(0.32).timeout
		else:
			_sync_stealth_visibility()

	# 5. Check Victory Camp arrival (always reveals stealthed player dramatically!)
	if player_id == 0:
		_advance_tutorial_if_step(1)
	ReplayRecorder.capture_beat()
	if logic.is_goal_tile(player_id, pl["pos"]):
		if int(pl.get("stealth_turns", 0)) > 0:
			_reveal_stealth_pawn(player_id, false)
		await _on_player_finished_camp(player_id)

func _execute_wall_placement(player_id: int, wx: int, wy: int, horizontal: bool) -> void:
	# Snapshot rival shortest distances before wall to detect who got blocked!
	var prev_dists: Dictionary = {}
	for other in logic.players:
		if other["id"] != player_id:
			prev_dists[other["id"]] = logic.shortest_distance_to_goal(other["id"])

	if not logic.place_wall(wx, wy, horizontal, player_id):
		return
	total_walls_placed += 1
	if player_id == 0:
		GameState.record_stat("walls_placed", 1)
	AudioManager.play_wall_build(str(_active_arena.get("id", "ciel_eternel")), _to_global_arena(wall_to_world(wx, wy)))
	GameState.trigger_haptic(20)
	var pl := logic.players[player_id]
	if pawn_nodes.has(player_id):
		pawn_nodes[player_id].animate_wall_cast(wall_to_world(wx, wy))
	var w_base_col: Color = pl.get("team_color", pl["color"]) if logic.team_mode == "2v2_camp" else pl["color"]
	var w_acc_col: Color = w_base_col.lightened(0.28) if logic.team_mode == "2v2_camp" else pl["accent"]
	_spawn_wall_visual(wx, wy, horizontal, w_base_col, w_acc_col)
	_trigger_camera_shake(0.11, 0.16)
	_update_hud()

	# Trigger contextual reaction on the rival whose path got blocked, or a wall_placed reaction!
	var blocked_id := -1
	var worst_delta := 0
	for other in logic.players:
		var oid: int = other["id"]
		if oid == player_id:
			continue
		var new_d := logic.shortest_distance_to_goal(oid)
		var delta := new_d - int(prev_dists.get(oid, 0))
		if delta > worst_delta:
			worst_delta = delta
			blocked_id = oid
	if player_id == 0 and not bool(logic.players[0].get("is_bot", true)):
		TelemetryClient.record_board_interaction("wall_place", Vector2i(wx, wy), str(_active_arena.get("id", "")))
		if total_turns <= 12:
			_human_habits_live["early_walls"] = int(_human_habits_live.get("early_walls", 0)) + 1
	if blocked_id >= 0:
		diplomacy.add_grudge(blocked_id, player_id, clampf(float(worst_delta) * 0.9, 1.2, 4.5), logic.players)
		if player_id == 0 and not bool(logic.players[0].get("is_bot", true)) and bool(logic.players[blocked_id].get("is_bot", false)) and worst_delta >= 2:
			GameState.record_season_grudge(str(logic.players[blocked_id].get("char_id", "")), clampf(float(worst_delta) * 0.55, 1.0, 3.0))
		diplomacy.record_target_blocked_by_coalition(player_id, blocked_id, worst_delta)
		_dispatch_diplomacy_drama()
		if player_id == 0 and worst_delta >= 2:
			_track_human_mission("wall_block_detour", 1)
		if diplomacy != null and diplomacy.is_in_coalition(player_id) and blocked_id == diplomacy.coalition_target_id and worst_delta >= 2 and randf() < 0.65:
			dialogue_director.propose_situation("alliance_success", player_id, logic.players, {"priority": DialogueDirector.Priority.P2_IMPORTANT})
		else:
			_trigger_rivalry_exchange("wall_block", player_id, blocked_id, "smug", "angry", true, {"detour": worst_delta})
	elif int(pl.get("walls_left", 0)) == 0:
		dialogue_director.propose_event("last_wall", player_id, -1, logic.players, _build_banter_context())
	else:
		dialogue_director.propose_event("wall_placed", player_id, -1, logic.players, _build_banter_context())
	if player_id == 0:
		_advance_tutorial_if_step(2)

	await _gameplay_timer(0.28).timeout
	ReplayRecorder.capture_beat()

func _execute_wall_retrieve(player_id: int, wall_dict: Dictionary) -> void:
	var k: Vector2i = wall_dict["key"]
	var horiz: bool = wall_dict["horizontal"]
	if not logic.retrieve_own_wall(k, horiz, player_id):
		return
	var pl := logic.players[player_id]
	var tag := ("h_%d_%d" if horiz else "v_%d_%d") % [k.x, k.y]
	var wall_world := wall_to_world(k.x, k.y)
	if wall_nodes.has(tag):
		var wn: Node3D = wall_nodes[tag]
		wall_nodes.erase(tag)
		var tw := create_tween()
		tw.tween_property(wn, "scale", Vector3(0.05, 0.05, 0.05), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		tw.tween_callback(wn.queue_free)
	AudioManager.play_sfx("swap", 0.06, 0.78)
	_spawn_burst_vfx(wall_world, Color(0.24, 0.94, 1.0))
	_show_toast("%s récupère un de ses murs (+1 mur en réserve) !" % pl["display_name"], Color(0.24, 0.94, 1.0))
	_trigger_rivalry_exchange("wall_recycle", player_id, -1)
	pawn_nodes[player_id].set_expression("smug", 1.8)
	_update_hud()
	await _gameplay_timer(0.28).timeout

func _execute_power_ninja(player_id: int, power_index: int) -> void:
	var pl := logic.players[player_id]
	pl["powers"].remove_at(power_index)
	pl["stealth_turns"] = GameState.NINJA_DURATION_TURNS + logic.stealth_bonus_turns
	pl["stealth_last_known_pos"] = pl["pos"]
	pl["powers_used"] += 1
	total_powers_used += 1
	if player_id == 0:
		GameState.record_stat("powers_used", 1)
		GameState.record_stat("ninja_used", 1)
		_track_human_mission("ninja_used", 1)
		_advance_tutorial_if_step(3)
	var nw := grid_to_world(pl["pos"])
	AudioManager.play_smoke_poof(_to_global_arena(nw))
	VFX_LAB.call("spawn_ninja_smoke_vanish", vfx_root, nw, Color(0.68, 0.34, 1.0))
	_trigger_camera_shake(0.10, 0.16)
	# Immediately vanish completely from all opponents' view (only the owner can see their translucent ghost!)
	_sync_stealth_visibility()
	if pawn_nodes.has(player_id):
		pawn_nodes[player_id].set_expression("smug", 2.2)
	_update_hud()
	var nearby := _find_nearest_rival(player_id, 6)
	_trigger_rivalry_exchange("ninja_used", player_id, nearby, "smug", "surprised", false)
	await _gameplay_timer(0.42).timeout

func _execute_power_laser_wall(player_id: int, power_index: int, wx: int, wy: int, horizontal: bool) -> void:
	var pl := logic.players[player_id]
	var prev_dists: Dictionary = {}
	for other in logic.players:
		var oid: int = int(other["id"])
		if oid != player_id and not bool(other.get("finished", false)):
			prev_dists[oid] = logic.shortest_distance_to_goal(oid)
	if not logic.place_laser_wall(wx, wy, horizontal, player_id, 3):
		return
	pl["powers"].remove_at(power_index)
	pl["powers_used"] += 1
	total_powers_used += 1
	total_walls_placed += 1
	if player_id == 0:
		GameState.record_stat("powers_used", 1)
		GameState.record_stat("walls_placed", 1)
		_track_human_mission("laser_wall_used", 1)
		_advance_tutorial_if_step(3)
	var wall_world := wall_to_world(wx, wy)
	if pawn_nodes.has(player_id) and _is_pawn_visible_to_viewer(player_id):
		pawn_nodes[player_id].animate_wall_cast(wall_world)
	_spawn_laser_wall_visual(wx, wy, horizontal, pl["color"])
	AudioManager.play_sfx("wall", 0.08, 1.0)
	AudioManager.play_sfx("swap", 0.06, 0.72)
	GameState.trigger_haptic(32)
	_trigger_camera_shake(0.18, 0.22)
	_trigger_cam_focus(wall_world, 0.18, 0.44)
	_show_toast("⚡ MUR LASER déployé par %s (indestructible au Marteau • 3 tours) !" % pl["display_name"], Color(0.14, 0.94, 1.0))
	var blocked_id := -1
	var worst_delta := 0
	for other in logic.players:
		var oid: int = int(other["id"])
		if oid == player_id or bool(other.get("finished", false)):
			continue
		var d := logic.shortest_distance_to_goal(oid) - int(prev_dists.get(oid, 0))
		if d > worst_delta:
			worst_delta = d
			blocked_id = oid
	if blocked_id >= 0:
		_trigger_rivalry_exchange("laser_wall_block", player_id, blocked_id, "smug", "angry", true)
	else:
		dialogue_director.propose_situation("laser_deploy", player_id, logic.players, {"priority": DialogueDirector.Priority.P3_FUN})
	await _gameplay_timer(0.30).timeout
	ReplayRecorder.capture_beat()

func _execute_power_trap(player_id: int, power_index: int, trap_type: String, tile: Vector2i) -> void:
	var pl := logic.players[player_id]
	pl["powers"].remove_at(power_index)
	pl["powers_used"] += 1
	total_powers_used += 1
	if player_id == 0:
		GameState.record_stat("powers_used", 1)
		GameState.record_stat("traps_placed", 1)
		_track_human_mission("trap_placed", 1)
		_advance_tutorial_if_step(3)
		if trap_type == "blackhole":
			GameState.record_stat("blackholes_used", 1)
	# If placed blindly on top of an invisible stealthed ninja -> instant DÉMASQUÉ ambush!
	var hidden_pid := logic.get_player_at(tile)
	if hidden_pid >= 0 and hidden_pid != player_id and logic.is_player_hidden_from(hidden_pid, player_id):
		_reveal_stealth_pawn(hidden_pid, true)
		_show_combo_callout("DÉMASQUÉ !", "Piège posé pile sur le ninja !", Color(1.0, 0.42, 0.22))
		await _gameplay_timer(0.28).timeout
		return
	logic.traps[tile] = {"type": trap_type, "owner": player_id, "ttl": 10}
	if pawn_nodes.has(player_id) and _is_pawn_visible_to_viewer(player_id):
		pawn_nodes[player_id].animate_power_attack(grid_to_world(tile))
	_spawn_trap_visual(tile, trap_type, pl["color"])
	_sync_trap_visibility()
	AudioManager.play_sfx("gift" if trap_type == "banana" else "blackhole")
	GameState.trigger_haptic(22)
	var pname: String = GameState.get_power_info(trap_type).get("name", "Piège")
	var under_gift := logic.gifts.has(tile)
	if under_gift and not bool(pl.get("is_bot", true)):
		_show_action_hint("✓ %s dissimulé SOUS le cadeau ! Le prochain rival va tomber dedans !" % pname, Color(1.0, 0.86, 0.18))
	var trap_sit := "banana_place" if trap_type == "banana" else "hole_place"
	if under_gift:
		dialogue_director.propose_situation(trap_sit, player_id, logic.players, {"priority": DialogueDirector.Priority.P2_IMPORTANT, "tag": "Cadeau Piégé"})
	else:
		dialogue_director.propose_situation(trap_sit, player_id, logic.players, {"priority": DialogueDirector.Priority.P3_FUN})
	await _gameplay_timer(0.28).timeout

func _execute_power_turret(player_id: int, power_index: int, tile: Vector2i) -> void:
	var pl := logic.players[player_id]
	pl["powers"].remove_at(power_index)
	pl["powers_used"] += 1
	total_powers_used += 1
	if player_id == 0:
		GameState.record_stat("powers_used", 1)
		GameState.record_stat("traps_placed", 1)
		_track_human_mission("trap_placed", 1)
		_advance_tutorial_if_step(3)
	# If deployed directly on a hidden stealthed ninja -> instant DÉMASQUÉ!
	var hidden_pid := logic.get_player_at(tile)
	if hidden_pid >= 0 and hidden_pid != player_id and logic.is_player_hidden_from(hidden_pid, player_id):
		_reveal_stealth_pawn(hidden_pid, true)
		_show_combo_callout("DÉMASQUÉ !", "Tourelle larguée sur le ninja !", Color(1.0, 0.42, 0.22))
		await _gameplay_timer(0.28).timeout
		return
	logic.turrets[tile] = {"owner": player_id, "ammo": 3, "ttl": 8}
	if pawn_nodes.has(player_id) and _is_pawn_visible_to_viewer(player_id):
		pawn_nodes[player_id].animate_power_attack(grid_to_world(tile))
	_spawn_turret_visual(tile, pl["color"], pl["accent"])
	AudioManager.play_sfx("turret_place")
	GameState.trigger_haptic(26)
	_spawn_burst_vfx(grid_to_world(tile), pl["color"])
	_show_toast("Mitrailleuse déployée par %s ! Gare aux 1 case autour !" % pl["display_name"], Color(0.18, 0.94, 0.86))
	var rivals := logic.get_rivals_in_turret_range(tile, player_id)
	if rivals.is_empty():
		var nearby := _find_nearest_rival(player_id, 5)
		_trigger_rivalry_exchange("turret_placed", player_id, nearby, "smug", "surprised", false)
	await _gameplay_timer(0.26).timeout
	if not is_inside_tree():
		return
	# Immediately fire at any visible rival already within 1-tile radius!
	for rid in rivals:
		if logic.turrets.has(tile):
			await _fire_single_turret(tile, rid)

func _execute_power_dynamite(player_id: int, power_index: int, tile: Vector2i) -> void:
	var pl := logic.players[player_id]
	pl["powers"].remove_at(power_index)
	pl["powers_used"] += 1
	total_powers_used += 1
	if player_id == 0:
		GameState.record_stat("powers_used", 1)
		GameState.record_stat("traps_placed", 1)
		_advance_tutorial_if_step(3)
	var blast_world := grid_to_world(tile)
	if pawn_nodes.has(player_id) and _is_pawn_visible_to_viewer(player_id):
		pawn_nodes[player_id].animate_power_attack(blast_world)
		await _gameplay_timer(0.18).timeout
		if not is_inside_tree():
			return

	AudioManager.play_sfx_3d("dynamite", _to_global_arena(blast_world))
	GameState.trigger_haptic(55)
	_trigger_cam_focus(blast_world, 0.30, 0.62)
	await _trigger_hitstop(0.045)
	if not is_inside_tree():
		return
	_trigger_camera_shake(0.38, 0.40)
	VFX_LAB.call("spawn_explosion_fire", vfx_root, blast_world, 1.18)

	# Destroy adjacent walls (including Laser Walls!) around target tile!
	var adj_walls := logic.get_adjacent_walls(tile, true)
	var broken_count := 0
	for w in adj_walls:
		var k: Vector2i = w["key"]
		var h: bool = w["horizontal"]
		if logic.remove_wall(k, h):
			broken_count += 1
			var tag := ("h_%d_%d" if h else "v_%d_%d") % [k.x, k.y]
			if wall_nodes.has(tag):
				wall_nodes[tag].queue_free()
				wall_nodes.erase(tag)
			_spawn_wall_shatter_vfx(wall_to_world(k.x, k.y), Color(1.0, 0.45, 0.16))

	if broken_count > 0 and player_id == 0:
		_track_human_mission("wall_smashed", broken_count)
	# STRICT RULE: Explosion ALWAYS knocks back any unfinished ENEMY on/within 1 tile BACK 3 TILES!
	var hit_rivals: Array[int] = []
	for other in logic.players:
		var oid: int = int(other["id"])
		if oid == player_id or bool(other.get("finished", false)) or logic.are_allies(player_id, oid):
			continue
		var opos: Vector2i = other["pos"]
		if absi(opos.x - tile.x) <= 1 and absi(opos.y - tile.y) <= 1:
			hit_rivals.append(oid)

	if not hit_rivals.is_empty():
		total_traps_triggered += hit_rivals.size()
		_show_combo_callout("KABOUM !", "Dynamite explosive de %s !" % pl["name"], Color(1.0, 0.34, 0.16))
		_trigger_rivalry_exchange("dynamite_hit", player_id, hit_rivals[0], "happy", "dizzy", true)
		for oid in hit_rivals:
			var old_op: Vector2i = logic.players[oid]["pos"]
			var kb := logic.compute_pushback_tiles(oid, 3)
			logic.players[oid]["pos"] = kb
			logic.players[oid]["traps_triggered"] += 1
			_release_tile_if_vacated(old_op, oid)
			await pawn_nodes[oid].animate_turret_hit(grid_to_world_seated(kb))
			_sync_tile_depressions(kb)
	elif broken_count > 0:
		_show_toast("BOUM ! La Dynamite de %s pulvérise %d mur(s) !" % [pl["display_name"], broken_count], Color(1.0, 0.40, 0.16))
		dialogue_director.propose_event("hammer_smash", player_id, -1, logic.players, _build_banter_context())
	else:
		_show_toast("BOUM ! Dynamite lancée par %s !" % pl["display_name"], Color(1.0, 0.40, 0.16))
	await _gameplay_timer(0.28).timeout

func _check_and_fire_turrets_at(target_player_id: int) -> void:
	var pl := logic.players[target_player_id]
	var in_range := logic.get_turrets_in_range(pl["pos"], target_player_id)
	if in_range.is_empty():
		return
	await _fire_single_turret(in_range[0], target_player_id)

func _fire_single_turret(turret_tile: Vector2i, target_player_id: int) -> void:
	if not logic.turrets.has(turret_tile) or not pawn_nodes.has(target_player_id):
		return
	var tinfo: Dictionary = logic.turrets[turret_tile]
	var owner_id: int = int(tinfo["owner"])
	var target_pl := logic.players[target_player_id]
	var turret_world := grid_to_world(turret_tile) + Vector3(0, 0.42, 0)
	var target_world := grid_to_world(target_pl["pos"]) + Vector3(0, 0.45, 0)

	# Aim turret head toward target & switch Targeting Visor + Base LED ring to ALERT RED!
	var turret_glow_mat: ShaderMaterial = null
	var scan_glow_col := Color("#00E5FF")
	var alert_glow_col := Color("#FF2A3B")
	if turret_nodes.has(turret_tile):
		var tnode: Node3D = turret_nodes[turret_tile]
		tnode.set_meta("firing", true)
		if tnode.has_meta("glow_mat"):
			turret_glow_mat = tnode.get_meta("glow_mat") as ShaderMaterial
			scan_glow_col = tnode.get_meta("scan_glow", scan_glow_col) as Color
			alert_glow_col = tnode.get_meta("alert_glow", alert_glow_col) as Color
			if turret_glow_mat != null:
				turret_glow_mat.set_shader_parameter("albedo_color", alert_glow_col)
				turret_glow_mat.set_shader_parameter("emission_color", alert_glow_col)
				turret_glow_mat.set_shader_parameter("emission_strength", 3.4)
		if tnode.has_meta("head"):
			var head: Node3D = tnode.get_meta("head")
			var dir := target_world - turret_world
			dir.y = 0.0
			if dir.length() > 0.01:
				head.rotation.y = atan2(dir.x, dir.z)

	AudioManager.play_sfx_3d("turret_fire", _to_global_arena(turret_world))
	_trigger_camera_shake(0.20, 0.26)
	_spawn_turret_tracers(turret_world, target_world)
	VFX_LAB.call("spawn_plasma_projectile", vfx_root, turret_world, target_world, alert_glow_col.lerp(Color(1.0, 0.85, 0.25), 0.45), 0.22)
	await _gameplay_timer(0.24).timeout
	if not is_inside_tree():
		return

	AudioManager.play_sfx_3d("turret_hit", _to_global_arena(target_world))
	total_traps_triggered += 1
	target_pl["traps_triggered"] += 1
	VFX_LAB.call("spawn_lightning_strike", vfx_root, target_world + Vector3(0, 4.2, 0), target_world - Vector3(0, 0.34, 0), Color(0.95, 1.0, 1.0), Color(0.22, 0.88, 1.0))
	_show_combo_callout("COUP BAS !", "Mitrailleuse de %s !" % logic.players[owner_id]["name"], Color(0.18, 0.94, 0.88))

	# Knockback target 1-2 tiles away; if cornered (can't move), stun 1 turn!
	var old_pos: Vector2i = target_pl["pos"]
	var kb_tile := logic.compute_turret_knockback(target_player_id, turret_tile)
	if kb_tile != old_pos:
		target_pl["pos"] = kb_tile
		_show_toast("RAT-TAT-TAT ! La Mitrailleuse repousse %s !" % target_pl["display_name"], Color(1.0, 0.48, 0.18))
		_trigger_rivalry_exchange("turret_hit", owner_id, target_player_id, "smug", "dizzy", true)
		_release_tile_if_vacated(old_pos, target_player_id)
		await pawn_nodes[target_player_id].animate_turret_hit(grid_to_world_seated(kb_tile))
		_sync_tile_depressions(kb_tile)
	else:
		target_pl["stunned_turns"] = 1
		_show_toast("RAT-TAT-TAT ! %s est étourdi pour 1 tour !" % target_pl["display_name"], Color(1.0, 0.48, 0.18))
		_trigger_rivalry_exchange("turret_hit", owner_id, target_player_id, "smug", "dizzy", true)
		await pawn_nodes[target_player_id].animate_turret_hit(grid_to_world_seated(old_pos))
		_sync_tile_depressions(old_pos)

	# Consume 1 ammo; remove turret when empty (or return visor back to Scan Cyan)
	if logic.turrets.has(turret_tile):
		tinfo["ammo"] = int(tinfo["ammo"]) - 1
		if turret_nodes.has(turret_tile):
			turret_nodes[turret_tile].set_meta("firing", false)
			if turret_glow_mat != null:
				turret_glow_mat.set_shader_parameter("albedo_color", scan_glow_col)
				turret_glow_mat.set_shader_parameter("emission_color", scan_glow_col)
				turret_glow_mat.set_shader_parameter("emission_strength", 2.2)
		if int(tinfo["ammo"]) <= 0:
			logic.turrets.erase(turret_tile)
			_remove_turret_visual(turret_tile)
			_spawn_burst_vfx(turret_world, Color(0.75, 0.85, 0.95))

func _update_panic_states() -> void:
	if match_over:
		return
	var threat_ids: Array[int] = []
	var early_snitch_id := -1
	var early_snitch_dist := 99
	for pl in logic.players:
		var pid: int = int(pl["id"])
		if bool(pl.get("finished", false)):
			continue
		var d := logic.shortest_distance_to_goal(pid)
		if d >= 1 and d <= 2:
			threat_ids.append(pid)
		if d >= 1 and d <= 3:
			var prev_d: int = int(_snitched_leader_dist.get(pid, 99))
			if d < prev_d and d < early_snitch_dist:
				early_snitch_dist = d
				early_snitch_id = pid
		elif d >= 5 and _snitched_leader_dist.has(pid):
			_snitched_leader_dist.erase(pid)

	var newly_panicking: Array[int] = []
	for pl in logic.players:
		var pid: int = pl["id"]
		if not pawn_nodes.has(pid):
			continue
		if bool(pl.get("finished", false)):
			pawn_nodes[pid].set_panic(false)
			continue
		var should_panic := false
		for tid in threat_ids:
			if tid != pid:
				should_panic = true
				break
		var was_panicking: bool = pawn_nodes[pid].is_panicking
		pawn_nodes[pid].set_panic(should_panic)
		if should_panic and not was_panicking:
			if not _panic_announced.has(pid):
				_panic_announced[pid] = true
				newly_panicking.append(pid)
		elif not should_panic and _panic_announced.has(pid):
			_panic_announced.erase(pid)

	# Full panic drama when a leader hits 1-2 tiles from the finish line!
	if not newly_panicking.is_empty() and not threat_ids.is_empty():
		AudioManager.play_sfx("panic", 0.08, 0.72)
		var leader_id := threat_ids[0]
		var l_dist := maxi(1, logic.shortest_distance_to_goal(leader_id))
		_snitched_leader_dist[leader_id] = mini(l_dist, int(_snitched_leader_dist.get(leader_id, 99)))
		if newly_panicking.size() >= 2:
			_active_alliance = {"a": newly_panicking[0], "b": newly_panicking[1], "target": leader_id, "turns_left": 6}
			_last_alliance_turn = total_turns
		dialogue_director.propose_event("near_win", leader_id, newly_panicking[0], logic.players, _build_banter_context())
		_last_snitch_turn = total_turns
	elif early_snitch_id >= 0 and early_snitch_dist == 3:
		# Early tension when a leader sneaks to 3 tiles from victory!
		_snitched_leader_dist[early_snitch_id] = 3
		var others: Array[int] = []
		for pl in logic.players:
			if int(pl["id"]) != early_snitch_id:
				others.append(int(pl["id"]))
		if not others.is_empty():
			if others.size() >= 2:
				_active_alliance = {"a": others[0], "b": others[1], "target": early_snitch_id, "turns_left": 5}
			dialogue_director.propose_event("near_win", early_snitch_id, others[0], logic.players, _build_banter_context())
			_last_snitch_turn = total_turns

func _setup_match_point_rig() -> void:
	if _match_point_spotlight != null and is_instance_valid(_match_point_spotlight):
		_match_point_spotlight.queue_free()
	if _match_point_ring != null and is_instance_valid(_match_point_ring):
		_match_point_ring.queue_free()

	_match_point_spotlight = SpotLight3D.new()
	_match_point_spotlight.name = "MatchPointSpotlight"
	_match_point_spotlight.light_color = Color(1.0, 0.78, 0.18)
	_match_point_spotlight.light_energy = 4.2
	_match_point_spotlight.spot_range = 14.0
	_match_point_spotlight.spot_angle = 14.5
	_match_point_spotlight.spot_attenuation = 1.15
	_match_point_spotlight.shadow_enabled = false
	_match_point_spotlight.visible = false
	board_root.add_child(_match_point_spotlight)

	_match_point_ring = MeshInstance3D.new()
	_match_point_ring.name = "MatchPointBeaconRing"
	var tm := TorusMesh.new()
	tm.inner_radius = 0.44
	tm.outer_radius = 0.54
	_match_point_ring.mesh = tm
	_match_point_ring_mat = StandardMaterial3D.new()
	_match_point_ring_mat.albedo_color = Color(1.0, 0.34, 0.14)
	_match_point_ring_mat.emission_enabled = true
	_match_point_ring_mat.emission = Color(1.0, 0.28, 0.10)
	_match_point_ring_mat.emission_energy_multiplier = 2.2
	_match_point_ring.material_override = _match_point_ring_mat
	_match_point_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_match_point_ring.visible = false
	board_root.add_child(_match_point_ring)

func _update_match_point_drama() -> void:
	if match_over or logic == null:
		if _match_point_spotlight != null:
			_match_point_spotlight.visible = false
		if _match_point_ring != null:
			_match_point_ring.visible = false
		_match_point_target_id = -1
		return
	# Find the closest VISIBLE unfinished player at <= 2 tiles from victory (NEVER leaks invisible ninjas!)
	var best_id := -1
	var best_d := 99
	for pl in logic.players:
		var pid: int = int(pl["id"])
		if bool(pl.get("finished", false)) or not _is_pawn_visible_to_viewer(pid):
			continue
		var d := logic.shortest_distance_to_goal(pid)
		if d >= 1 and d <= 2 and d < best_d:
			best_d = d
			best_id = pid

	_match_point_target_id = best_id
	if best_id < 0:
		if _match_point_spotlight != null:
			_match_point_spotlight.visible = false
		if _match_point_ring != null:
			_match_point_ring.visible = false
		return

	var mpl := logic.players[best_id]
	var col: Color = mpl.get("accent", Color(1.0, 0.82, 0.18))
	if _match_point_spotlight != null:
		_match_point_spotlight.light_color = col.lerp(Color(1.0, 0.86, 0.24), 0.55)
		_match_point_spotlight.visible = true
	if _match_point_ring != null and _match_point_ring_mat != null:
		_match_point_ring_mat.albedo_color = col
		_match_point_ring_mat.emission = Color(1.0, 0.30, 0.10) if best_d == 1 else col
		_match_point_ring.visible = true

	var prev_announced: int = int(_match_point_announced.get(best_id, 99))
	if best_d < prev_announced:
		_match_point_announced[best_id] = best_d
		var case_word := "1 CASE" if best_d == 1 else ("%d CASES" % best_d)
		_show_combo_callout("🔥 BALLE DE MATCH !", "%s est à %s de la victoire !" % [str(mpl["name"]), case_word], Color(1.0, 0.34, 0.14))
		AudioManager.play_sfx("panic", 0.04, 0.78)
		var mp_ctx := _build_banter_context()
		mp_ctx["dist"] = best_d
		dialogue_director.propose_event("match_point", best_id, -1, logic.players, mp_ctx)

func _execute_power_hammer(player_id: int, power_index: int, wall_dict: Dictionary) -> void:
	var pl := logic.players[player_id]
	pl["powers"].remove_at(power_index)
	pl["powers_used"] += 1
	total_powers_used += 1
	if player_id == 0:
		GameState.record_stat("powers_used", 1)
		GameState.record_stat("walls_smashed", 1)
		_track_human_mission("wall_smashed", 1)
		_advance_tutorial_if_step(3)
	var k: Vector2i = wall_dict["key"]
	var horiz: bool = wall_dict["horizontal"]
	var wall_owner: int = int(wall_dict.get("owner", -1))
	var wall_world := wall_to_world(k.x, k.y)

	# Dramatic 3D hammer swing animation!
	pawn_nodes[player_id].animate_hammer_smash(wall_world)
	await _gameplay_timer(0.28).timeout
	if not is_inside_tree():
		return

	if logic.remove_wall(k, horiz):
		AudioManager.play_sfx_3d("hammer", _to_global_arena(wall_world))
		GameState.trigger_haptic(45)
		_trigger_cam_focus(wall_world, 0.26, 0.54)
		await _trigger_hitstop(0.038)
		if not is_inside_tree():
			return
		_trigger_camera_shake(0.30, 0.30)
		var tag := ("h_%d_%d" if horiz else "v_%d_%d") % [k.x, k.y]
		var w_col: Color = pl["color"]
		if wall_nodes.has(tag):
			wall_nodes[tag].queue_free()
			wall_nodes.erase(tag)
		_spawn_wall_shatter_vfx(wall_world, w_col)
		VFX_LAB.call("spawn_explosion_fire", vfx_root, wall_world, 0.82)
		_show_toast("BOUM ! %s fracasse un mur avec le Marteau !" % pl["display_name"], Color(1.0, 0.50, 0.16))
		if wall_owner >= 0 and wall_owner != player_id:
			_trigger_rivalry_exchange("hammer_smash", player_id, wall_owner, "smug", "angry", false)
		else:
			dialogue_director.propose_event("hammer_smash", player_id, -1, logic.players, _build_banter_context())
	await _gameplay_timer(0.32).timeout

func _execute_power_swap(player_id: int, power_index: int, rival_id: int) -> void:
	var pl := logic.players[player_id]
	var rv := logic.players[rival_id]
	pl["powers"].remove_at(power_index)
	pl["powers_used"] += 1
	total_powers_used += 1
	if player_id == 0:
		GameState.record_stat("powers_used", 1)
		_track_human_mission("swap_or_unmask", 1)
		_advance_tutorial_if_step(3)

	var p_pos: Vector2i = pl["pos"]
	var r_pos: Vector2i = rv["pos"]
	pl["pos"] = r_pos
	rv["pos"] = p_pos

	AudioManager.play_sfx_3d("swap", _to_global_arena((grid_to_world(p_pos) + grid_to_world(r_pos)) * 0.5))
	GameState.trigger_haptic(34)
	_trigger_cam_focus((grid_to_world(p_pos) + grid_to_world(r_pos)) * 0.5, 0.22, 0.52)
	_trigger_camera_shake(0.18, 0.24)
	_show_toast("Échange ! %s et %s inversent leurs positions !" % [pl["display_name"], rv["display_name"]], Color(0.22, 0.90, 1.0))
	var pw := grid_to_world(p_pos)
	var rw := grid_to_world(r_pos)
	if pawn_nodes.has(player_id) and _is_pawn_visible_to_viewer(player_id):
		pawn_nodes[player_id].animate_power_attack(rw)
	VFX_LAB.call("spawn_electric_trail", vfx_root, pw, rw, Color(0.22, 0.90, 1.0))
	VFX_LAB.call("spawn_explosion_energy", vfx_root, pw, Color(0.22, 0.90, 1.0), Color(0.62, 0.22, 1.0), 0.85)
	VFX_LAB.call("spawn_explosion_energy", vfx_root, rw, Color(1.0, 0.84, 0.22), Color(0.22, 0.90, 1.0), 0.85)
	_trigger_rivalry_exchange("swap_used", player_id, rival_id, "smug", "surprised", false)

	pawn_nodes[player_id].animate_warp_to(grid_to_world_seated(r_pos))
	await pawn_nodes[rival_id].animate_warp_to(grid_to_world_seated(p_pos))
	_sync_tile_depressions()
	ReplayRecorder.capture_beat()

	if logic.is_goal_tile(player_id, pl["pos"]):
		await _on_player_finished_camp(player_id)
	if not match_over and not logic.is_player_finished(rival_id) and logic.is_goal_tile(rival_id, rv["pos"]):
		await _on_player_finished_camp(rival_id)

func _execute_power_snowball(player_id: int, power_index: int, rival_id: int) -> void:
	var pl := logic.players[player_id]
	var rv := logic.players[rival_id]
	pl["powers"].remove_at(power_index)
	pl["powers_used"] += 1
	total_powers_used += 1
	if player_id == 0:
		GameState.record_stat("powers_used", 1)
		_advance_tutorial_if_step(3)
	var from_w := grid_to_world(pl["pos"]) + Vector3(0.0, 0.65, 0.0)
	var to_w := grid_to_world(rv["pos"]) + Vector3(0.0, 0.60, 0.0)
	if pawn_nodes.has(player_id) and _is_pawn_visible_to_viewer(player_id):
		pawn_nodes[player_id].animate_power_attack(to_w)
	AudioManager.play_sfx_3d("snowball_throw", _to_global_arena(from_w))

	# Flying 3D Snowball Projectile with Frost Glow
	var ball := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.21
	sm.height = 0.42
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.92, 0.98, 1.0)
	bmat.roughness = 0.35
	bmat.emission_enabled = true
	bmat.emission = Color(0.46, 0.90, 1.0)
	bmat.emission_energy_multiplier = 0.72
	ball.mesh = sm
	ball.material_override = bmat
	ball.position = from_w
	vfx_root.add_child(ball)
	var mid_w := (from_w + to_w) * 0.5 + Vector3(0.0, 1.35, 0.0)
	var tw := create_tween()
	tw.tween_property(ball, "position", mid_w, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(ball, "position", to_w, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	if is_instance_valid(ball):
		ball.queue_free()
	if not is_inside_tree():
		return

	# Impact Freeze! Target loses 1 full turn trapped inside a 3D translucent ice cube!
	rv["frozen_turns"] = int(rv.get("frozen_turns", 0)) + 1
	rv["traps_triggered"] += 1
	total_traps_triggered += 1
	AudioManager.play_sfx_3d("ice_freeze", _to_global_arena(to_w))
	GameState.trigger_haptic(34)
	_trigger_camera_shake(0.18, 0.24)
	_trigger_cam_focus(to_w, 0.22, 0.50)
	_spawn_burst_vfx(to_w, Color(0.56, 0.94, 1.0))
	VFX_LAB.call("spawn_shockwave", vfx_root, Vector3(to_w.x, 0.16, to_w.z), Color(0.46, 0.92, 1.0), 1.45, 0.32)
	_spawn_frozen_ice_visual(rival_id)
	if pawn_nodes.has(rival_id):
		pawn_nodes[rival_id].flash_impact(Color(0.68, 0.96, 1.0, 1.0), 0.09)
		pawn_nodes[rival_id].set_expression("dizzy", 3.0)
	_trigger_rivalry_exchange("snowball_hit", player_id, rival_id, "happy", "dizzy", true)
	_update_hud()
	await _gameplay_timer(0.36).timeout
	ReplayRecorder.capture_beat()

func _execute_power_pistol(player_id: int, power_index: int, rival_id: int) -> void:
	var pl := logic.players[player_id]
	var rv := logic.players[rival_id]
	pl["powers"].remove_at(power_index)
	pl["powers_used"] += 1
	total_powers_used += 1
	if player_id == 0:
		GameState.record_stat("powers_used", 1)
		_advance_tutorial_if_step(3)
	var from_w := grid_to_world(pl["pos"]) + Vector3(0.0, 0.62, 0.0)
	var to_w := grid_to_world(rv["pos"]) + Vector3(0.0, 0.58, 0.0)
	if pawn_nodes.has(player_id) and _is_pawn_visible_to_viewer(player_id):
		pawn_nodes[player_id].animate_power_attack(to_w)
	AudioManager.play_sfx_3d("pistol_shot", _to_global_arena(from_w))
	_spawn_turret_tracers(from_w, to_w)
	VFX_LAB.call("spawn_plasma_projectile", vfx_root, from_w, to_w, Color(1.0, 0.52, 0.16), 0.18)
	await _gameplay_timer(0.20).timeout
	if not is_inside_tree():
		return

	# STRICT RULE: Pistol Choc ALWAYS knocks the target BACK 3 TILES!
	var old_rp: Vector2i = rv["pos"]
	var kb := logic.compute_pushback_tiles(rival_id, 3)
	rv["pos"] = kb
	rv["traps_triggered"] += 1
	total_traps_triggered += 1
	AudioManager.play_sfx_3d("turret_hit", _to_global_arena(to_w))
	GameState.trigger_haptic(42)
	_trigger_cam_focus(to_w, 0.24, 0.52)
	await _trigger_hitstop(0.035)
	if not is_inside_tree():
		return
	_trigger_camera_shake(0.28, 0.30)
	VFX_LAB.call("spawn_explosion_energy", vfx_root, to_w, Color(1.0, 0.48, 0.14), Color(1.0, 0.88, 0.24), 0.95)
	_trigger_rivalry_exchange("pistol_hit", player_id, rival_id, "smug", "angry", true)
	_release_tile_if_vacated(old_rp, rival_id)
	await pawn_nodes[rival_id].animate_turret_hit(grid_to_world_seated(kb))
	if not is_inside_tree():
		return
	_sync_tile_depressions(kb)
	_update_hud()
	ReplayRecorder.capture_beat()

func _execute_power_teleport(player_id: int, power_index: int, dest_tile: Vector2i) -> void:
	var pl := logic.players[player_id]
	var old_pos: Vector2i = pl["pos"]
	pl["powers"].remove_at(power_index)
	pl["powers_used"] += 1
	total_powers_used += 1
	if player_id == 0:
		GameState.record_stat("powers_used", 1)
		_advance_tutorial_if_step(3)
	var from_w := grid_to_world(old_pos)
	var to_w := grid_to_world(dest_tile)
	AudioManager.play_sfx_3d("teleport_warp", _to_global_arena(from_w))
	GameState.trigger_haptic(30)
	_trigger_camera_shake(0.14, 0.20)
	VFX_LAB.call("spawn_electric_trail", vfx_root, from_w + Vector3(0, 0.45, 0), to_w + Vector3(0, 0.45, 0), Color(0.18, 0.96, 1.0))
	VFX_LAB.call("spawn_explosion_energy", vfx_root, from_w, Color(0.18, 0.96, 1.0), Color(0.56, 0.24, 1.0), 0.82)
	VFX_LAB.call("spawn_explosion_energy", vfx_root, to_w, Color(0.18, 0.96, 1.0), Color(1.0, 0.92, 0.36), 0.90)

	# Unmask stealthed rival if warping right onto their hidden tile!
	var hidden_occ := logic.get_player_at(dest_tile)
	if hidden_occ >= 0 and hidden_occ != player_id and int(logic.players[hidden_occ].get("stealth_turns", 0)) > 0:
		_reveal_stealth_pawn(hidden_occ, true)

	pl["pos"] = dest_tile
	_release_tile_if_vacated(old_pos, player_id)
	await pawn_nodes[player_id].animate_warp_to(grid_to_world_seated(dest_tile))
	if not is_inside_tree():
		return
	_sync_tile_depressions(dest_tile)
	dialogue_director.propose_event("teleport_used", player_id, -1, logic.players, _build_banter_context())
	_maybe_trigger_bleacher_spectacular(player_id)

	# Collect gift on warped tile if present
	if logic.gifts.has(dest_tile):
		var preset_p: String = str(logic.gifts[dest_tile])
		logic.gifts.erase(dest_tile)
		_sync_gift_visuals()
		var np := preset_p if preset_p != "" else logic.pick_random_power_id(GameState.POWER_KEYS)
		if (pl["powers"] as Array).size() < GameState.MAX_POWERS_HELD:
			pl["powers"].append(np)
		else:
			pl["powers"][0] = np
		AudioManager.play_sfx_3d("gift", _to_global_arena(to_w))
		_spawn_burst_vfx(to_w, Color(1.0, 0.86, 0.24))

	# Trigger trap on warped tile if enemy trap is waiting!
	if logic.traps.has(dest_tile):
		var trap: Dictionary = logic.traps[dest_tile]
		var t_owner := int(trap["owner"])
		if t_owner != player_id and not logic.are_allies(t_owner, player_id):
			var ttype: String = str(trap["type"])
			logic.traps.erase(dest_tile)
			_remove_trap_visual(dest_tile)
			total_traps_triggered += 1
			pl["traps_triggered"] += 1
			if ttype == "banana":
				AudioManager.play_sfx_3d("banana", _to_global_arena(to_w))
				var slip_t := logic.compute_banana_slip_target(player_id, 3)
				pl["pos"] = slip_t
				_release_tile_if_vacated(dest_tile, player_id)
				await pawn_nodes[player_id].animate_slip_to(grid_to_world_seated(slip_t))
				_sync_tile_depressions(slip_t)
			elif ttype == "blackhole" or ttype == "hole":
				AudioManager.play_sfx_3d("hole_fall" if ttype == "hole" else "blackhole", _to_global_arena(to_w))
				_trigger_rivalry_exchange("black_hole", t_owner, player_id, "smug", "surprised", true)
				var warp_t := logic.compute_blackhole_target(player_id)
				pl["pos"] = warp_t
				_release_tile_if_vacated(dest_tile, player_id)
				await pawn_nodes[player_id].animate_warp_to(grid_to_world_seated(warp_t))
				_sync_tile_depressions(warp_t)

	_update_hud()
	ReplayRecorder.capture_beat()
	if logic.is_goal_tile(player_id, pl["pos"]):
		await _on_player_finished_camp(player_id)

func _is_any_pawn_animating() -> bool:
	for pid in pawn_nodes:
		var p: Pawn3D = pawn_nodes[pid]
		if is_instance_valid(p) and p.is_busy_animating():
			return true
	return false

func _sync_recorder_anim_state() -> void:
	ReplayRecorder.set_animation_busy(_is_any_pawn_animating())

func _format_rank_label(rank: int) -> String:
	match rank:
		1:
			return "1er"
		2:
			return "2e"
		3:
			return "3e"
		_:
			return "%de" % rank

func _get_victory_podium_pos(pl: Dictionary) -> Vector3:
	# Exact top surface of the 0.50m-tall stone bleacher curb positioned at y=0.16 -> 0.16 + 0.25 = 0.41m (ZERO floating!)
	var half_span: float = TILE_SPACING * 4.5 + 0.36
	var is_y_goal := str(pl.get("goal_axis", "y")) == "y"
	var dir_sign := 1.0 if int(pl.get("goal_val", 8)) == 8 else -1.0
	if is_y_goal:
		return Vector3(0.0, 0.41, dir_sign * half_span)
	return Vector3(dir_sign * half_span, 0.41, 0.0)

func _on_player_finished_camp(player_id: int) -> void:
	if match_over or logic.is_player_finished(player_id):
		return
	var pl := logic.players[player_id]
	var arrival_world := grid_to_world(pl["pos"])
	var rank := logic.mark_player_finished(player_id)
	var rank_lbl := _format_rank_label(rank)

	if rank == 1:
		AudioManager.play_sfx("victory", 0.0)
		AudioManager.play_crowd_cheer()
		GameState.trigger_haptic(70)
		_trigger_cam_focus(arrival_world, 0.34, 0.95)
		if DisplayServer.get_name() != "headless":
			Engine.time_scale = 0.42
			await _gameplay_timer(0.34, true).timeout
			if is_inside_tree():
				Engine.time_scale = 1.0
	else:
		AudioManager.play_sfx("gift", 0.0)
		GameState.trigger_haptic(30)
	VFX_LAB.call("spawn_explosion_energy", vfx_root, arrival_world, pl["accent"], Color(1.0, 0.86, 0.18), 1.12)
	var fin_cos := CustomizationCatalog.normalize_loadout(pl.get("cosmetics", {}))
	var vic_id: String = str(fin_cos.get("victory_fx", "none"))
	if vic_id != "none" and not vic_id.is_empty():
		var vic_item := CustomizationCatalog.get_item(vic_id)
		if not vic_item.is_empty():
			var vic_v := CustomizationCatalog.get_variant(vic_item, str((fin_cos.get("variants", {}) as Dictionary).get("victory_fx", "")))
			VFX_LAB.call("spawn_custom_victory_fx", vfx_root, arrival_world, "victory_" + str(vic_v.get("id", "gold")), vic_v.get("color", pl["accent"]), vic_v.get("color2", pl["color"]))
	_spawn_confetti_vfx(arrival_world + Vector3(0, 0.75, 0))

	var shout := dialogue_director.pick_mawa_line("victory_win" if rank == 1 else "victory_final_rank", player_id, logic.players)
	if shout.is_empty():
		shout = "1er ! VICTOIRE !" if rank == 1 else ("%s place ! Arrivé !" % rank_lbl)
	dialogue_director.propose_direct_line(
		player_id,
		shout,
		"happy",
		"Arrivée %s" % rank_lbl,
		Color(1.0, 0.88, 0.22) if rank == 1 else pl["accent"],
		DialogueDirector.Priority.P1_CRITICAL,
		logic.players,
		true
	)

	if pawn_nodes.has(player_id):
		var pawn: Pawn3D = pawn_nodes[player_id]
		pawn.set_active_turn(false)
		pawn.set_panic(false)
		pawn.set_stealth(false)
		var podium_pos := _get_victory_podium_pos(pl)
		await pawn.animate_hop_to(podium_pos, 0.28)
		if not is_inside_tree():
			return
		# Lock facing strictly INWARD toward the arena center so arrived players watch the live match!
		pawn.enter_spectator_bleachers(Vector3(0.0, 0.11, 0.0))
		pawn.animate_victory_dance()

	ReplayRecorder.record_event("finish_rank", player_id, "%s termine %s !" % [pl["display_name"], rank_lbl])
	_update_hud()

	# 2v2 TEAM MODE: First teammate to cross the finish line wins IMMEDIATELY for the whole team!
	if logic.team_mode_2v2:
		var ally_id := logic.get_ally_id(player_id)
		if ally_id >= 0 and not logic.is_player_finished(ally_id):
			logic.mark_player_finished(ally_id)
			if pawn_nodes.has(ally_id):
				pawn_nodes[ally_id].animate_victory_dance()
		_trigger_match_end()
		return

	var unfinished := logic.get_unfinished_player_ids()
	if unfinished.size() <= 1:
		if unfinished.size() == 1:
			logic.mark_player_finished(unfinished[0])
		_trigger_match_end()
	else:
		# Initialize Finish-Line Spectator Cheer / Tactical Tips / Laughing Stance!
		if not bool(pl.get("is_bot", true)):
			_cheer_stances[player_id] = {"mode": "cheer", "target_id": unfinished[0]}
			_show_human_cheer_bar()
		else:
			_assign_bot_finisher_stance(player_id, unfinished)
		await _gameplay_timer(0.60).timeout

# ==============================================================================
# FINISH-LINE SPECTATOR SYSTEM: CHEER, LIVE TACTICAL TIPS & LAUGH/TROLL!
# ==============================================================================

func _generate_tactical_tip(recipient_id: int) -> String:
	if recipient_id < 0 or recipient_id >= logic.players.size():
		return "Fonce vers ton camp !"
	var pl := logic.players[recipient_id]
	var ppos: Vector2i = pl["pos"]
	var my_d := logic.shortest_distance_to_goal(recipient_id)
	var powers: Array = pl.get("powers", [])
	if not powers.is_empty():
		var pname: String = str(GameState.get_power_info(str(powers[0])).get("name", "pouvoir"))
		return "Utilise %s vite !" % pname

	# Check nearby mystery gift crate (<= 2 Manhattan distance)
	for gtile in logic.gifts:
		var gt: Vector2i = gtile
		if absi(gt.x - ppos.x) + absi(gt.y - ppos.y) <= 2:
			return "Prends le cadeau à côté !"

	# Check if a racing rival is ahead and player still has walls
	var closest_rival := -1
	var closest_rd := 99
	for other in logic.players:
		var oid: int = int(other["id"])
		if oid == recipient_id or bool(other.get("finished", false)):
			continue
		var od := logic.shortest_distance_to_goal(oid)
		if od < closest_rd:
			closest_rd = od
			closest_rival = oid
		if absi(other["pos"].x - ppos.x) + absi(other["pos"].y - ppos.y) == 1:
			return "Saute par-dessus %s !" % str(other["name"])

	if closest_rival >= 0 and closest_rd <= my_d and int(pl.get("walls_left", 0)) > 0:
		return "Bloque %s (%dc) !" % [str(logic.players[closest_rival]["name"]), closest_rd]

	var camp_dir := "SUD"
	if str(pl.get("goal_axis", "y")) == "y":
		camp_dir = "SUD" if int(pl.get("goal_val", 8)) == 8 else "NORD"
	else:
		camp_dir = "EST" if int(pl.get("goal_val", 8)) == 8 else "OUEST"
	if my_d <= 2:
		return "Plus que %dc vers %s !" % [my_d, camp_dir]
	return "Fonce vers le %s !" % camp_dir

func _assign_bot_finisher_stance(finisher_id: int, unfinished: Array[int]) -> void:
	# Finished bots pick a playful bleacher stance (tease/mock OR cheer) for occasional tasteful commentary!
	var fpl := logic.players[finisher_id]
	var cid: String = str(fpl.get("char_id", "bleu"))
	var laugh_chance := 0.65 if cid in ["jaune", "bleu"] else 0.42
	if randf() < laugh_chance or unfinished.is_empty():
		_cheer_stances[finisher_id] = {"mode": "laugh", "target_id": -1}
	else:
		var pick := unfinished[randi() % unfinished.size()]
		_cheer_stances[finisher_id] = {"mode": "cheer", "target_id": pick}

func _pick_uninvolved_observer(exclude_a: int, exclude_b: int = -1) -> int:
	var pool: Array[int] = []
	for pl in logic.players:
		var pid: int = int(pl.get("id", -1))
		if pid < 0 or pid == exclude_a or pid == exclude_b or bool(pl.get("finished", false)):
			continue
		pool.append(pid)
	if pool.is_empty():
		return -1
	return pool[randi() % pool.size()]

func _maybe_trigger_bleacher_spectacular(actor_id: int) -> void:
	# Rare, tasteful reaction from a finished bleacher spectator after a spectacular move (NEVER spams!)
	if match_over or dialogue_director == null or dialogue_director.has_active_bubble():
		return
	if (total_turns - _last_finish_banter_turn) < 4:
		return
	var finishers: Array[int] = []
	for pl in logic.players:
		if bool(pl.get("finished", false)) and bool(pl.get("is_bot", false)) and int(pl["id"]) != actor_id:
			finishers.append(int(pl["id"]))
	if finishers.is_empty() or randf() > 0.35:
		return
	_last_finish_banter_turn = total_turns
	var fid: int = finishers[randi() % finishers.size()]
	dialogue_director.propose_situation("victory_spectacular", fid, logic.players, {"priority": DialogueDirector.Priority.P3_FUN})

func _emit_finisher_line(finisher_id: int, mode: String, target_id: int, is_tip: bool) -> void:
	if match_over or finisher_id < 0 or finisher_id >= logic.players.size():
		return
	var line := ""
	var expr := "happy"
	var tag := "Supporter"
	var col := Color(1.0, 0.86, 0.24)
	if mode == "laugh" or target_id < 0 or logic.is_player_finished(target_id):
		var sit_l := "victory_misdirect" if randf() < 0.32 else "victory_mock"
		line = dialogue_director.pick_mawa_line(sit_l, finisher_id, logic.players)
		if line.is_empty():
			line = "Le podium est si doux !"
		expr = "smug"
		tag = "Gradins"
		col = Color(1.0, 0.62, 0.18)
		if pawn_nodes.has(finisher_id):
			if randf() < 0.55:
				pawn_nodes[finisher_id].animate_laugh()
			else:
				pawn_nodes[finisher_id].animate_dance()
	elif is_tip:
		line = dialogue_director.pick_mawa_line("victory_misdirect" if randf() < 0.38 else "victory_encourage", finisher_id, logic.players)
		if line.is_empty():
			var tname: String = str(logic.players[target_id]["name"])
			line = "%s : %s" % [tname, _generate_tactical_tip(target_id)]
		expr = "smug"
		tag = "Astuce !"
		col = Color(0.24, 0.90, 1.0)
	else:
		line = dialogue_director.pick_mawa_line("victory_encourage", finisher_id, logic.players)
		if line.is_empty():
			line = "Allez %s, lâche rien !" % str(logic.players[target_id]["name"])
		expr = "happy"
		tag = "Gradins"
		col = Color(0.26, 0.94, 0.44)
		if pawn_nodes.has(finisher_id):
			pawn_nodes[finisher_id].animate_dance()

	dialogue_director.propose_direct_line(
		finisher_id, line, expr, tag, col,
		DialogueDirector.Priority.P3_FUN, logic.players, false
	)
	# Supported racer reacts happily to encouragement or tactical advice!
	if mode == "cheer" and target_id >= 0 and not logic.is_player_finished(target_id) and pawn_nodes.has(target_id):
		pawn_nodes[target_id].set_expression("happy" if not is_tip else "smug", 2.0)

func _maybe_trigger_finished_spectator_banter() -> void:
	# Balanced bleacher banter: winners can occasionally tease, mock, or cheer without EVER spamming!
	if match_over or dialogue_director == null:
		return
	if dialogue_director.has_active_bubble():
		return
	if (total_turns - _last_finish_banter_turn) < 4:
		return
	var finishers: Array[int] = []
	var unfinished: Array[int] = logic.get_unfinished_player_ids()
	if unfinished.is_empty():
		return
	for pl in logic.players:
		if bool(pl.get("finished", false)):
			var fid: int = int(pl["id"])
			# Only AI finishers auto-speak; human finisher speaks via their Cheer Bar buttons!
			if bool(pl.get("is_bot", false)):
				finishers.append(fid)
	if finishers.is_empty():
		return
	# Tasteful ~34% trigger chance once every >= 4 turns -> lively, never intrusive!
	if randf() > 0.34:
		return
	_last_finish_banter_turn = total_turns
	var speaker_id: int = finishers[randi() % finishers.size()]
	var st: Dictionary = _cheer_stances.get(speaker_id, {"mode": "laugh", "target_id": -1})
	var mode: String = str(st.get("mode", "laugh"))
	var tid: int = int(st.get("target_id", -1))
	if mode == "cheer" and not (tid in unfinished):
		tid = unfinished[randi() % unfinished.size()]
		st["target_id"] = tid
		_cheer_stances[speaker_id] = st
	var do_tip: bool = (mode == "cheer" and randf() < 0.30)
	_emit_finisher_line(speaker_id, mode, tid, do_tip)

func _show_human_cheer_bar() -> void:
	if _dock_play_row == null or _human_cheer_bar == null:
		return
	_dock_play_row.visible = false
	_human_cheer_bar.visible = true
	_rebuild_human_cheer_bar()

func _rebuild_human_cheer_bar() -> void:
	if _human_cheer_bar == null:
		return
	for c in _human_cheer_bar.get_children():
		c.queue_free()
	_cheer_target_btns.clear()

	var unfinished := logic.get_unfinished_player_ids()
	var st: Dictionary = _cheer_stances.get(0, {"mode": "laugh", "target_id": -1})
	var cur_mode: String = str(st.get("mode", "laugh"))
	var cur_tid: int = int(st.get("target_id", -1))
	if cur_mode == "cheer" and not (cur_tid in unfinished) and not unfinished.is_empty():
		cur_tid = unfinished[0]
		st["target_id"] = cur_tid
		_cheer_stances[0] = st

	var title_lbl := Label.new()
	title_lbl.text = "ARRIVÉ !"
	UITheme.apply_label_style(title_lbl, 15, Color(1.0, 0.88, 0.24), true, 3)
	_human_cheer_bar.add_child(title_lbl)

	for uid in unfinished:
		var rpl := logic.players[uid]
		var rb := Button.new()
		rb.text = "📣 %s" % str(rpl["name"])
		rb.custom_minimum_size = Vector2(118, 50)
		var is_sel := (cur_mode == "cheer" and cur_tid == uid)
		var rcol: Color = rpl["color"]
		UITheme.style_button(rb, rcol if is_sel else rcol.darkened(0.45), Color.WHITE if is_sel else rcol, 14, 15)
		var cap_uid: int = uid
		rb.pressed.connect(func():
			AudioManager.play_sfx("click")
			_cheer_stances[0] = {"mode": "cheer", "target_id": cap_uid}
			_rebuild_human_cheer_bar()
			_emit_finisher_line(0, "cheer", cap_uid, false)
		)
		_human_cheer_bar.add_child(rb)
		_cheer_target_btns[uid] = rb

	_cheer_laugh_btn = Button.new()
	_cheer_laugh_btn.text = "😂 Personne"
	_cheer_laugh_btn.custom_minimum_size = Vector2(124, 50)
	UITheme.style_button(_cheer_laugh_btn, Color(0.92, 0.46, 0.12) if cur_mode == "laugh" else Color(0.24, 0.14, 0.48), Color(1.0, 0.86, 0.34), 14, 15)
	_cheer_laugh_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_cheer_stances[0] = {"mode": "laugh", "target_id": -1}
		_rebuild_human_cheer_bar()
		_emit_finisher_line(0, "laugh", -1, false)
	)
	_human_cheer_bar.add_child(_cheer_laugh_btn)

	_cheer_tip_btn = Button.new()
	_cheer_tip_btn.text = "💡 Astuce"
	_cheer_tip_btn.custom_minimum_size = Vector2(114, 50)
	_cheer_tip_btn.visible = (cur_mode == "cheer" and cur_tid >= 0)
	UITheme.style_cyan_button(_cheer_tip_btn, 16, 14)
	_cheer_tip_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		var c_st: Dictionary = _cheer_stances.get(0, {})
		_emit_finisher_line(0, "cheer", int(c_st.get("target_id", -1)), true)
	)
	_human_cheer_bar.add_child(_cheer_tip_btn)

	_cheer_shout_btn = Button.new()
	_cheer_shout_btn.text = "🎉 Encourager" if cur_mode == "cheer" else "😂 Rigoler"
	_cheer_shout_btn.custom_minimum_size = Vector2(132, 50)
	UITheme.style_gold_button(_cheer_shout_btn, 16, 14)
	_cheer_shout_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		var c_st: Dictionary = _cheer_stances.get(0, {"mode": "laugh", "target_id": -1})
		_emit_finisher_line(0, str(c_st.get("mode", "laugh")), int(c_st.get("target_id", -1)), false)
	)
	_human_cheer_bar.add_child(_cheer_shout_btn)

func _trigger_match_end() -> void:
	if match_over:
		return
	match_over = true
	for pid in pawn_nodes:
		pawn_nodes[pid].set_active_turn(false)
		pawn_nodes[pid].set_panic(false)

	var total_p := logic.players.size()
	# Ensure every player has a valid rank in finish_order
	for pl in logic.players:
		if not bool(pl.get("finished", false)):
			logic.mark_player_finished(int(pl["id"]))

	var rankings: Array[Dictionary] = []
	for idx in range(logic.finish_order.size()):
		var pid := logic.finish_order[idx]
		var p_dict: Dictionary = logic.players[pid].duplicate(true)
		var r := idx + 1
		if logic.team_mode_2v2 and not logic.finish_order.is_empty():
			var w_tid: int = int(logic.players[logic.finish_order[0]].get("team_id", -1))
			r = 1 if int(p_dict.get("team_id", -2)) == w_tid else 2
		p_dict["finish_rank"] = r
		p_dict["rank_label"] = _format_rank_label(r)
		p_dict["xp_earned"] = GameState.compute_rank_xp(
			r, total_p, int(p_dict.get("walls_placed", 0)), int(p_dict.get("powers_used", 0))
		)
		rankings.append(p_dict)

	var winner_id: int = logic.finish_order[0] if not logic.finish_order.is_empty() else 0
	var pl := logic.players[winner_id]
	var winning_team_id: int = int(pl.get("team_id", -1)) if logic.team_mode_2v2 else -1
	var partner_id: int = logic.get_ally_id(winner_id) if logic.team_mode_2v2 else -1

	var is_all_bots := true
	var human_rank := total_p
	var human_id := -1
	for r_item in rankings:
		if not bool(r_item.get("is_bot", false)):
			is_all_bots = false
			var r_val := int(r_item.get("finish_rank", total_p))
			if logic.team_mode_2v2 and int(r_item.get("team_id", -2)) == winning_team_id:
				r_val = 1
			if r_val < human_rank or human_id == -1:
				human_rank = r_val
				human_id = int(r_item.get("id", 0))
	if is_all_bots:
		human_rank = 1

	var human_won := (not is_all_bots) and (human_rank == 1)
	if not is_all_bots:
		GameState.record_mission_event("match_played", 1)
		if human_won:
			GameState.record_mission_event("match_won", 1)
	GameState.tutorial_match_active = false
	ReplayRecorder.record_event("victory", winner_id, "Classement final — 1er : %s !" % pl["display_name"])

	var h_walls := int(logic.players[human_id].get("walls_placed", 0)) if human_id >= 0 else 0
	var h_powers := int(logic.players[human_id].get("powers_used", 0)) if human_id >= 0 else 0
	var action_bonus_xp := mini(120, h_walls * 8 + h_powers * 15)
	var reward_res := GameState.record_match_rewards_ranked(human_rank, total_p, action_bonus_xp)
	var mastery_res: Dictionary = {}
	if not is_all_bots and human_id >= 0:
		var h_cid := str(logic.players[human_id].get("char_id", "bleu"))
		var m_xp := (95 if human_won else 45) + mini(35, h_walls * 4 + h_powers * 8)
		mastery_res = GameState.add_hero_mastery_xp(h_cid, m_xp)
	var xp_gained: int = int(reward_res.get("xp_gained", GameState.compute_rank_xp(human_rank, total_p, h_walls, h_powers)))
	var winner_cosmetics: Dictionary = pl.get("cosmetics", GameState.get_cosmetics_for_slot_index(winner_id))

	var ranked_res: Dictionary = {}
	var counts_for_league := (
		not is_all_bots
		and not GameState.tutorial_match_active
		and (GameState.game_mode in ["ranked", "local", "solo"])
	)
	if counts_for_league:
		var broke_coal := diplomacy.human_was_coalition_target and (human_won or diplomacy.human_broke_coalition)
		var def_boss := (diplomacy.boss_slot_id >= 0 and human_won)
		var nem_rank := -1
		if diplomacy.nemesis_slot_id >= 0:
			for rk_i in range(rankings.size()):
				if int(rankings[rk_i].get("id", -1)) == diplomacy.nemesis_slot_id:
					nem_rank = rk_i + 1
					break
		ranked_res = GameState.record_ranked_result(human_won, human_rank, total_p, false, broke_coal, def_boss, nem_rank)
		# Update 5-axis Player Habit Profiler for adaptive Obsidienne+ AI!
		var mv_n := maxi(1, int(_human_habits_live.get("moves", 0)))
		var w_tot := maxi(1, h_walls)
		GameState.update_player_match_habits({
			"center_rush": float(_human_habits_live.get("center", 0)) / float(mv_n),
			"gift_greed": clampf(float(_human_habits_live.get("gifts", 0)) / 3.0, 0.0, 1.0),
			"early_wall": float(_human_habits_live.get("early_walls", 0)) / float(w_tot),
			"weapon_aggr": clampf(float(_human_habits_live.get("weapons", 0)) / 2.5, 0.0, 1.0),
			"right_flank_bias": float(_human_habits_live.get("right", 0)) / float(mv_n),
		})

	var key_msg := last_key_moment
	if key_msg.is_empty():
		key_msg = "%s décroche la 1re place de l'arène !" % str(pl["display_name"])
	var key_cid := last_key_actor_char_id if not last_key_moment.is_empty() else str(pl["char_id"])
	var key_actor := last_key_actor_name if not last_key_moment.is_empty() else str(pl["display_name"])

	var mode_lbl := ("2v2 Même Camp" if logic.team_mode == "2v2_camp" else "Équipes 2v2") if logic.team_mode_2v2 else ("Combat de Bots (%dJ)" % total_p if is_all_bots else "Partie Rapide (%dJ)" % total_p)
	if GameState.game_mode == "ranked":
		mode_lbl = "Mode Classé (%dJ)" % total_p
	elif GameState.game_mode == "salon":
		var tm_tag := "2v2 Camp" if logic.team_mode == "2v2_camp" else ("2v2" if logic.team_mode_2v2 else ("%dJ" % total_p))
		mode_lbl = "Salon %s (%s)" % [GameState.salon_room_code, tm_tag]

	var partner_pl: Dictionary = logic.players[partner_id] if (partner_id >= 0 and partner_id < logic.players.size()) else {}
	var team_info: Dictionary = GameState.get_team_info(winning_team_id) if winning_team_id >= 0 else {}

	GameState.record_match_history({
		"mode_label": mode_lbl,
		"winner_name": str(team_info.get("name", pl["display_name"])) if logic.team_mode_2v2 else pl["display_name"],
		"winner_char_id": pl["char_id"],
		"human_won": human_won,
		"human_rank": human_rank,
		"turns_played": total_turns,
		"walls_placed": total_walls_placed,
		"xp_gained": xp_gained,
	})

	GameState.last_match_stats = {
		"winner_id": winner_id,
		"winner_char_id": pl["char_id"],
		"winner_name": pl["display_name"],
		"winner_color": pl["color"],
		"winner_avatar": pl["avatar"],
		"winner_cosmetics": winner_cosmetics,
		"team_mode": logic.team_mode,
		"team_mode_2v2": logic.team_mode_2v2,
		"winning_team_id": winning_team_id,
		"winning_team_name": str(team_info.get("name", "")),
		"winning_team_color": team_info.get("color", pl["accent"]),
		"partner_name": str(partner_pl.get("display_name", "")),
		"partner_char_id": str(partner_pl.get("char_id", "")),
		"partner_cosmetics": partner_pl.get("cosmetics", {}),
		"mastery_result": mastery_res,
		"human_won": human_won,
		"human_rank": human_rank,
		"total_players": total_p,
		"all_bots": is_all_bots,
		"xp_gained": xp_gained,
		"coins_gained": int(reward_res.get("coins_gained", 80)),
		"old_level": int(reward_res.get("old_level", 1)),
		"new_level": int(reward_res.get("new_level", 1)),
		"newly_unlocked_cosmetics": reward_res.get("newly_unlocked", []),
		"turns_played": total_turns,
		"walls_placed": total_walls_placed,
		"traps_triggered": total_traps_triggered,
		"powers_used": total_powers_used,
		"players": rankings,
		"rankings": rankings,
		"game_mode": GameState.game_mode,
		"ranked_result": ranked_res,
		"mutators": _active_mutators.duplicate(true),
		"is_boss_match": bool(_match_table_profile.get("is_boss_match", false)),
		"boss_name": str((_match_table_profile.get("boss_guardian", {}) as Dictionary).get("name", "")),
		"key_moment": key_msg,
		"key_actor_char_id": key_cid,
		"key_actor_name": key_actor,
	}
	TelemetryClient.track_event("match_end", "gameplay", {
		"human_won": human_won,
		"human_rank": human_rank,
		"total_players": total_p,
		"turns": total_turns,
		"walls": total_walls_placed,
		"powers": total_powers_used,
		"traps": total_traps_triggered,
		"arena": str(_active_arena.get("id", "")),
	}, 0, float(xp_gained))
	TelemetryClient.flush_now(true)
	if OnlineMultiplayer != null and OnlineMultiplayer.is_online_match:
		OnlineMultiplayer.mark_online_match_finished()
	await _gameplay_timer(0.75).timeout
	if not is_inside_tree():
		return
	ReplayRecorder.stop_recording()
	await _gameplay_timer(0.35).timeout
	if is_inside_tree():
		SceneTransition.transition_to("res://scenes/VictoryScreen.tscn")

# ==============================================================================
# 3D VISUALS: WALLS, GIFTS, TRAPS, HIGHLIGHTS, VFX
# ==============================================================================

func _spawn_laser_wall_visual(wx: int, wy: int, horizontal: bool, owner_col: Color) -> void:
	var tag := BoardLogic.make_wall_tag(Vector2i(wx, wy), horizontal)
	var wall_len := TILE_SPACING * 2.0 - 0.14
	var root := WallVisualBuilder.build_laser_wall(wall_len, horizontal, owner_col)
	root.position = wall_to_world(wx, wy)
	walls_root.add_child(root)
	wall_nodes[tag] = root

	var laser_col := Color(1.0, 0.18, 0.38).lerp(owner_col, 0.28)
	root.scale = Vector3(1.0, 0.08, 1.0)
	var tw := create_tween()
	tw.tween_property(root, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	VFX_LAB.call("spawn_shockwave", vfx_root, Vector3(root.position.x, 0.14, root.position.z), laser_col, 1.55, 0.32)

func _spawn_wall_visual(wx: int, wy: int, horizontal: bool, col: Color, accent: Color) -> void:
	var tag := ("h_%d_%d" if horizontal else "v_%d_%d") % [wx, wy]
	var wall_len := TILE_SPACING * 2.0 - 0.14
	var aid: String = str(_active_arena.get("id", "ciel_eternel"))
	var seed_v := float(wx * 13 + wy * 7 + (1 if horizontal else 3))
	var root := WallVisualBuilder.build_themed_wall(aid, wall_len, horizontal, col, accent, seed_v)
	root.position = wall_to_world(wx, wy)
	walls_root.add_child(root)
	wall_nodes[tag] = root

	var final_pos := root.position
	root.position = final_pos + Vector3(0.0, 1.32, 0.0)
	root.scale = Vector3(0.94, 1.14, 0.94)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(root, "position", final_pos, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(root, "scale", Vector3(1.06, 0.88, 1.06), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func() -> void:
		if is_inside_tree():
			_spawn_landing_dust_vfx(Vector3(final_pos.x, 0.13, final_pos.z), col, 1.25)
			VFX_LAB.call("spawn_shockwave", vfx_root, Vector3(final_pos.x, 0.12, final_pos.z), accent, 1.38, 0.28)
	)
	tw.tween_property(root, "scale", Vector3.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _kill_tile_tween(coord: Vector2i) -> void:
	if _tile_tweens.has(coord):
		var old_tw: Tween = _tile_tweens[coord]
		if old_tw != null and old_tw.is_valid():
			old_tw.kill()
		_tile_tweens.erase(coord)

func _release_tile_if_vacated(coord: Vector2i, leaving_player_id: int) -> void:
	if not _tile_meshes.has(coord):
		return
	# Keep depressed if another visible active player still stands on this tile
	for pl in logic.players:
		var pid: int = int(pl["id"])
		if pid == leaving_player_id or bool(pl.get("finished", false)):
			continue
		if pl["pos"] == coord and _is_pawn_visible_to_viewer(pid):
			return
	var tm: MeshInstance3D = _tile_meshes[coord]
	if not is_instance_valid(tm):
		return
	_tile_depressed_state[coord] = false
	_kill_tile_tween(coord)
	var tw := create_tween()
	tw.tween_property(tm, "position:y", TILE_BASE_Y, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tile_tweens[coord] = tw

func _sync_tile_depressions(impact_coord: Vector2i = Vector2i(-1, -1), instant: bool = false) -> void:
	# Compute all tiles currently carrying a visible active player (anti-cheat: hidden ninjas NEVER sink tiles!)
	var occupied: Dictionary = {}
	for pl in logic.players:
		var pid: int = int(pl["id"])
		if bool(pl.get("finished", false)):
			continue
		if not _is_pawn_visible_to_viewer(pid):
			continue
		var c: Vector2i = pl["pos"]
		occupied[c] = pid
		# Keep visible pawn smoothly seated right on its depressed tile surface
		if pawn_nodes.has(pid) and is_instance_valid(pawn_nodes[pid]):
			var pn: Pawn3D = pawn_nodes[pid]
			var seated_y := 0.11 - TILE_OCCUPIED_SINK
			if instant:
				pn.position.y = seated_y
			elif c == impact_coord:
				var ptw := create_tween()
				ptw.tween_property(pn, "position:y", 0.11 - TILE_IMPACT_OVERSHOOT, 0.065).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				ptw.tween_property(pn, "position:y", seated_y, 0.17).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			elif absf(pn.position.y - seated_y) > 0.015:
				var ptw2 := create_tween()
				ptw2.tween_property(pn, "position:y", seated_y, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	for gkey in _tile_meshes:
		var coord: Vector2i = gkey
		var tm: MeshInstance3D = _tile_meshes[coord]
		if not is_instance_valid(tm):
			continue
		var should_sink := occupied.has(coord)
		var was_sunk := bool(_tile_depressed_state.get(coord, false))
		var target_y := (TILE_BASE_Y - TILE_OCCUPIED_SINK) if should_sink else TILE_BASE_Y

		if instant:
			_kill_tile_tween(coord)
			tm.position.y = target_y
			_tile_depressed_state[coord] = should_sink
		elif should_sink and coord == impact_coord:
			# Dramatic physical weight impact slam + elastic settle!
			_kill_tile_tween(coord)
			var tw := create_tween()
			tw.tween_property(tm, "position:y", TILE_BASE_Y - TILE_IMPACT_OVERSHOOT, 0.065).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(tm, "position:y", target_y, 0.17).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_tile_tweens[coord] = tw
			_tile_depressed_state[coord] = true
		elif should_sink != was_sunk or absf(tm.position.y - target_y) > 0.01:
			_kill_tile_tween(coord)
			var tw2 := create_tween()
			tw2.tween_property(tm, "position:y", target_y, 0.22 if not should_sink else 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_tile_tweens[coord] = tw2
			_tile_depressed_state[coord] = should_sink

func _pulse_tile_impact(coord: Vector2i) -> void:
	_sync_tile_depressions(coord, false)

func _spawn_landing_dust_vfx(world_pos: Vector3, tint: Color, radius_mult: float = 1.0) -> void:
	# AAA randomized billboard dust cloud + micro ground sparks (ZERO uniform sphere ring!)
	var dust_tex := ArenaWeather3D._get_particle_texture("steam")
	var spark_tex := ArenaWeather3D._get_particle_texture("bokeh")
	var quad := QuadMesh.new()
	quad.size = Vector2(0.28 * radius_mult, 0.28 * radius_mult)
	var count := randi_range(8, 12)
	for i in range(count):
		var is_spark := (i >= count - 3)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_texture = spark_tex if is_spark else dust_tex
		var c := tint.lightened(0.25) if is_spark else tint.lerp(Color(0.96, 0.95, 1.0), randf_range(0.55, 0.84))
		c.a = randf_range(0.62, 0.88) if is_spark else randf_range(0.42, 0.68)
		mat.albedo_color = c
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.billboard_keep_scale = true
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		if is_spark:
			mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		var p := MeshInstance3D.new()
		p.mesh = quad
		p.material_override = mat
		var ang := randf_range(0.0, TAU)
		var start_r := randf_range(0.06, 0.22) * radius_mult
		p.position = Vector3(world_pos.x + cos(ang) * start_r, 0.14 + randf_range(0.0, 0.06), world_pos.z + sin(ang) * start_r)
		var sc0 := randf_range(0.32, 0.65) if is_spark else randf_range(0.55, 1.15)
		p.scale = Vector3.ONE * sc0
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vfx_root.add_child(p)
		var travel := randf_range(0.34, 0.72) * radius_mult
		var dest := p.position + Vector3(cos(ang) * travel, randf_range(0.12, 0.44), sin(ang) * travel)
		var dur := randf_range(0.24, 0.44)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(p, "position", dest, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(p, "scale", Vector3.ONE * (sc0 * (0.15 if is_spark else 1.75)), dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(mat, "albedo_color:a", 0.0, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(p.queue_free)

func _spawn_confetti_vfx(world_pos: Vector3) -> void:
	# Organic high-variety fluttering metallic confetti + star sparkles!
	var palette := [
		Color(1.0, 0.86, 0.14), Color(0.16, 0.78, 1.0), Color(1.0, 0.24, 0.48),
		Color(0.24, 0.94, 0.40), Color(0.98, 0.52, 0.14), Color(0.76, 0.44, 1.0),
	]
	var count := randi_range(20, 26)
	for _i in range(count):
		var conf_m := BoxMesh.new()
		conf_m.size = Vector3(randf_range(0.08, 0.15), 0.016, randf_range(0.05, 0.10))
		var cm := StandardMaterial3D.new()
		cm.albedo_color = palette[randi() % palette.size()]
		cm.roughness = 0.28
		cm.metallic = 0.35
		cm.emission_enabled = true
		cm.emission = cm.albedo_color
		cm.emission_energy_multiplier = 0.45
		var c := MeshInstance3D.new()
		c.mesh = conf_m
		c.material_override = cm
		c.position = world_pos + Vector3(randf_range(-0.18, 0.18), randf_range(0.0, 0.18), randf_range(-0.18, 0.18))
		c.rotation_degrees = Vector3(randf_range(0, 360), randf_range(0, 360), randf_range(0, 360))
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vfx_root.add_child(c)
		var ang := randf_range(0.0, TAU)
		var rad := randf_range(0.42, 1.65)
		var apex := world_pos + Vector3(cos(ang) * rad, randf_range(0.72, 1.85), sin(ang) * rad)
		var drift := Vector3(cos(ang + randf_range(-0.6, 0.6)) * randf_range(0.2, 0.65), 0.0, sin(ang + randf_range(-0.6, 0.6)) * randf_range(0.2, 0.65))
		var up_t := randf_range(0.32, 0.54)
		var dn_t := randf_range(0.38, 0.68)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(c, "position", apex, up_t).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "rotation_degrees", c.rotation_degrees + Vector3(randf_range(-580, 580), randf_range(-580, 580), randf_range(-580, 580)), up_t + dn_t)
		tw.chain().set_parallel(true)
		tw.tween_property(c, "position", Vector3(apex.x + drift.x, 0.14, apex.z + drift.z), dn_t).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.tween_property(c, "scale", Vector3(0.02, 0.02, 0.02), dn_t).set_delay(dn_t * 0.45)
		tw.chain().tween_callback(c.queue_free)

func _spawn_wall_shatter_vfx(world_pos: Vector3, col: Color) -> void:
	var chunk_mat := StandardMaterial3D.new()
	chunk_mat.albedo_color = col.lightened(0.18)
	chunk_mat.emission_enabled = true
	chunk_mat.emission = Color(1.0, 0.56, 0.18)
	chunk_mat.emission_energy_multiplier = 0.65
	var bm := BoxMesh.new()
	bm.size = Vector3(0.22, 0.22, 0.22)
	for i in range(12):
		var c := MeshInstance3D.new()
		c.mesh = bm
		c.material_override = chunk_mat
		c.position = world_pos + Vector3(randf_range(-0.4, 0.4), randf_range(0.0, 0.3), randf_range(-0.4, 0.4))
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vfx_root.add_child(c)
		var ang := float(i) * TAU / 12.0 + randf_range(-0.2, 0.2)
		var dest := world_pos + Vector3(cos(ang) * randf_range(0.9, 1.6), randf_range(0.7, 1.5), sin(ang) * randf_range(0.9, 1.6))
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(c, "position", dest, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "rotation_degrees", Vector3(randf_range(-360, 360), randf_range(-360, 360), randf_range(-360, 360)), 0.45)
		tw.tween_property(c, "scale", Vector3(0.02, 0.02, 0.02), 0.45)
		tw.chain().tween_callback(c.queue_free)

func _make_prop_pbr_mat(albedo: Color, shadow: Color, rough: float, metal: float, ao_str: float = 0.68, emit_col: Color = Color.BLACK, emit_str: float = 0.0) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = PROP_PBR_SHADER
	sm.set_shader_parameter("albedo_color", albedo)
	sm.set_shader_parameter("shadow_tint", shadow)
	sm.set_shader_parameter("roughness_val", rough)
	sm.set_shader_parameter("metallic_val", metal)
	sm.set_shader_parameter("ao_strength", ao_str)
	sm.set_shader_parameter("fresnel_strength", 0.14 if metal > 0.5 else 0.08)
	sm.set_shader_parameter("emission_color", emit_col)
	sm.set_shader_parameter("emission_strength", emit_str)
	return sm

func _apply_arena_prop_materials(root_node: Node, mat_map: Dictionary) -> void:
	if root_node is MeshInstance3D:
		var mi := root_node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if mi.mesh != null:
			for s_idx in range(mi.mesh.get_surface_count()):
				var surf_mat: Material = mi.mesh.surface_get_material(s_idx)
				var mname: String = surf_mat.resource_name if surf_mat != null else ""
				for key in mat_map:
					if mname.begins_with(str(key)):
						mi.set_surface_override_material(s_idx, mat_map[key] as Material)
						break
	for ch in root_node.get_children():
		_apply_arena_prop_materials(ch, mat_map)

func _make_prop_contact_shadow(sz: Vector2, alpha: float = 0.46) -> MeshInstance3D:
	var sh := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = sz
	sh.mesh = qm
	sh.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sm := ShaderMaterial.new()
	sm.shader = SOFT_SHADOW_SHADER
	sm.set_shader_parameter("shadow_color", Color(0.02, 0.02, 0.07, alpha))
	sm.set_shader_parameter("softness", 3.8)
	sh.material_override = sm
	return sh

func _sync_gift_visuals() -> void:
	for existing in gift_nodes.keys():
		if not logic.gifts.has(existing):
			gift_nodes[existing].queue_free()
			gift_nodes.erase(existing)
	var aid: String = str(_active_arena.get("id", "ciel_eternel"))
	var pal: Dictionary = ArenaCatalog.get_arena_prop_palette(aid)
	for gpos in logic.gifts:
		if gift_nodes.has(gpos):
			continue
		var preset_power: String = str(logic.gifts[gpos])
		var gn := Node3D.new()
		gn.position = grid_to_world(gpos) + Vector3(0.0, 0.075, 0.0)
		gifts_root.add_child(gn)
		gift_nodes[gpos] = gn

		if preset_power != "":
			gn.set_meta("is_orb", true)
			gn.position.y = 0.34
			# Directly revealed power-up tile (crisp 3D crystal orb + cast shadow, ZERO ugly floating 2D Sprite3D!)
			var pinfo := GameState.get_power_info(preset_power)
			var pcol: Color = pinfo.get("color", Color(0.20, 0.92, 0.90))
			var ped_mat := StandardMaterial3D.new()
			ped_mat.albedo_color = pcol
			ped_mat.roughness = 0.22
			ped_mat.metallic = 0.35
			ped_mat.emission_enabled = true
			ped_mat.emission = pcol
			ped_mat.emission_energy_multiplier = 1.15
			var ring := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.24
			tm.outer_radius = 0.35
			ring.mesh = tm
			ring.material_override = ped_mat
			ring.position = Vector3(0, -0.20, 0)
			ring.scale = Vector3(1.0, 0.32, 1.0)
			ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			gn.add_child(ring)

			var orb := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.23
			sm.height = 0.46
			orb.mesh = sm
			orb.material_override = ped_mat
			orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			gn.add_child(orb)
		else:
			gn.set_meta("is_orb", false)
			# Pixar 3D Mystery Gift Box (Blender 5.2 GLB: beveled chest, 8 corner brackets, Crown Latch + Keyhole, Top Bow & Mini Crown!)
			# Dynamically re-skinned to match the active arena's color & material world!
			var gift_inst := MYSTERY_GIFT_SCENE.instantiate() as Node3D
			gift_inst.name = "PixarMysteryGift"
			var c_scl: Vector3 = pal.get("crown_scale", Vector3.ONE) as Vector3
			gift_inst.scale = Vector3(0.98 * c_scl.x, 0.98 * lerpf(1.0, c_scl.y, 0.45), 0.98 * c_scl.z)
			gn.add_child(gift_inst)

			var g_body: Color = pal["gift_body"]
			var g_shad: Color = pal["gift_shadow"]
			var g_trim: Color = pal["gift_trim"]
			var g_glow: Color = pal["gift_glow"]
			var g_metal: float = float(pal.get("gift_trim_metal", 0.90))
			var mat_map := {
				"Mat_PropBody": _make_prop_pbr_mat(g_body, g_shad, 0.42, 0.06, 0.72),
				"Mat_PropTrim": _make_prop_pbr_mat(g_trim, g_trim.darkened(0.45), 0.24, g_metal, 0.65),
				"Mat_PropGlow": _make_prop_pbr_mat(g_glow, g_glow.darkened(0.25), 0.14, 0.0, 0.10, g_glow, 2.2),
				"Mat_PropDark": _make_prop_pbr_mat(Color(0.08, 0.06, 0.12), Color(0.02, 0.02, 0.05), 0.55, 0.25, 0.40),
			}
			_apply_arena_prop_materials(gift_inst, mat_map)

			# Grounded soft Gaussian contact shadow strictly pinned onto the stone tile below!
			var gsh := _make_prop_contact_shadow(Vector2(0.76, 0.76), 0.46)
			gsh.position = Vector3(0.0, -0.069, 0.0)
			gn.add_child(gsh)
			gn.set_meta("shadow_disc", gsh)

func _spawn_turret_visual(tile: Vector2i, owner_col: Color, accent_col: Color) -> void:
	_remove_turret_visual(tile)
	var root := Node3D.new()
	# Turret rests on un-depressed stone top so all 4 articulated spider legs + gold feet plant flush on the tile!
	root.position = grid_to_world(tile) + Vector3(0.0, 0.002, 0.0)
	root.set_meta("firing", false)
	turrets_root.add_child(root)
	turret_nodes[tile] = root

	# OWNER-COLORED AUTO-SENTRY TURRET: Armor chassis strictly adopts the deploying character's color!
	var aid: String = str(_active_arena.get("id", "ciel_eternel"))
	var pal: Dictionary = ArenaCatalog.get_arena_prop_palette(aid)
	var t_body: Color = owner_col
	var t_shad: Color = owner_col.darkened(0.56)
	var t_trim: Color = Color(1.0, 0.80, 0.12).lerp(accent_col, 0.25)
	var t_metal: Color = Color(0.18, 0.20, 0.28)
	var scan_col: Color = pal["turret_scan_glow"]
	var alert_col: Color = pal["turret_alert_glow"]
	var t_trim_metal: float = 0.88

	# Subtle owner-tinted tactical range indicator ring flat on floor so owner identity is instant!
	var range_ring := MeshInstance3D.new()
	var rtm := TorusMesh.new()
	rtm.inner_radius = 0.40
	rtm.outer_radius = 0.46
	var range_mat := StandardMaterial3D.new()
	var ring_c: Color = owner_col.lerp(accent_col, 0.35)
	range_mat.albedo_color = Color(ring_c.r, ring_c.g, ring_c.b, 0.62)
	range_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	range_mat.emission_enabled = true
	range_mat.emission = ring_c
	range_mat.emission_energy_multiplier = 0.78
	range_ring.mesh = rtm
	range_ring.material_override = range_mat
	range_ring.position = Vector3(0.0, 0.012, 0.0)
	range_ring.scale = Vector3(1.0, 0.20, 1.0)
	range_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(range_ring)

	# Soft grounded contact shadow right beneath the 4 armored spider feet!
	var tsh := _make_prop_contact_shadow(Vector2(0.84, 0.84), 0.54)
	tsh.position = Vector3(0.0, 0.004, 0.0)
	root.add_child(tsh)

	# Pixar 3D Auto-Sentry Turret (Blender 5.2 GLB: 4 articulated spider legs + glowing LED ring + rotating Crowned Head + 6-barrel Rotary Minigun!)
	var turret_inst := AUTO_TURRET_SCENE.instantiate() as Node3D
	turret_inst.name = "PixarAutoSentry"
	turret_inst.scale = Vector3.ONE * 0.96
	root.add_child(turret_inst)

	var glow_mat := _make_prop_pbr_mat(scan_col, scan_col.darkened(0.25), 0.12, 0.0, 0.08, scan_col, 2.2)
	var mat_map := {
		"Mat_PropBody": _make_prop_pbr_mat(t_body, t_shad, 0.38, 0.10, 0.72),
		"Mat_PropTrim": _make_prop_pbr_mat(t_trim, t_trim.darkened(0.45), 0.22, t_trim_metal, 0.64),
		"Mat_PropMetal": _make_prop_pbr_mat(t_metal, t_metal.darkened(0.55), 0.34, 0.74, 0.66),
		"Mat_PropGlow": glow_mat,
		"Mat_PropDark": _make_prop_pbr_mat(Color(0.06, 0.07, 0.12), Color(0.02, 0.02, 0.05), 0.42, 0.32, 0.35),
	}
	_apply_arena_prop_materials(turret_inst, mat_map)

	var head_node := turret_inst.find_child("TurretHead", true, false) as Node3D
	var barrel_node := turret_inst.find_child("RotaryBarrel", true, false) as Node3D
	if head_node != null:
		root.set_meta("head", head_node)
	if barrel_node != null:
		root.set_meta("barrel", barrel_node)
	root.set_meta("glow_mat", glow_mat)
	root.set_meta("scan_glow", scan_col)
	root.set_meta("alert_glow", alert_col)

	root.scale = Vector3(0.1, 0.1, 0.1)
	var tw := create_tween()
	tw.tween_property(root, "scale", Vector3.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _remove_turret_visual(tile: Vector2i) -> void:
	if turret_nodes.has(tile):
		turret_nodes[tile].queue_free()
		turret_nodes.erase(tile)

func _spawn_turret_tracers(from_world: Vector3, to_world: Vector3) -> void:
	# Muzzle flash + 3 rapid golden tracer bolts
	var flash_mat := StandardMaterial3D.new()
	flash_mat.albedo_color = Color(1.0, 0.92, 0.30)
	flash_mat.emission_enabled = true
	flash_mat.emission = Color(1.0, 0.68, 0.14)
	flash_mat.emission_energy_multiplier = 2.6

	var flash := MeshInstance3D.new()
	var fm := SphereMesh.new()
	fm.radius = 0.18
	fm.height = 0.36
	flash.mesh = fm
	flash.material_override = flash_mat
	flash.position = from_world + (to_world - from_world).normalized() * 0.36
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vfx_root.add_child(flash)
	var ftw := create_tween()
	ftw.tween_property(flash, "scale", Vector3(1.6, 1.6, 1.6), 0.06)
	ftw.tween_property(flash, "scale", Vector3(0.05, 0.05, 0.05), 0.16)
	ftw.tween_callback(flash.queue_free)

	var bullet_m := SphereMesh.new()
	bullet_m.radius = 0.075
	bullet_m.height = 0.15
	for i in range(3):
		var b := MeshInstance3D.new()
		b.mesh = bullet_m
		b.material_override = flash_mat
		b.position = from_world + Vector3(randf_range(-0.06, 0.06), 0.02, randf_range(-0.06, 0.06))
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vfx_root.add_child(b)
		var tw := create_tween()
		tw.tween_interval(float(i) * 0.065)
		tw.tween_property(b, "position", to_world, 0.12).set_trans(Tween.TRANS_LINEAR)
		tw.tween_callback(b.queue_free)

# ==============================================================================
# AMBIENT ARENA MOTES
# ==============================================================================

func _build_ambient_motes() -> void:
	_ambient_motes.clear()
	if _arena_weather != null and is_instance_valid(_arena_weather):
		_arena_weather.queue_free()
	_arena_weather = ArenaWeather3D.new()
	_arena_weather.name = "ArenaWeather3D"
	board_root.add_child(_arena_weather)
	_arena_weather.setup(str(_active_arena["id"]), _corner_lights, _rim_glow_mat, _grout_mat)

func _spawn_trap_visual(tile: Vector2i, trap_type: String, owner_col: Color) -> void:
	_remove_trap_visual(tile)
	var tn := Node3D.new()
	var under_gift := logic.gifts.has(tile)
	tn.position = grid_to_world(tile) + Vector3(0, 0.025 if under_gift else 0.04, 0)
	if under_gift:
		tn.scale = Vector3(0.92, 0.72, 0.92)
	tn.set_meta("trap_type", trap_type)
	traps_root.add_child(tn)
	trap_nodes[tile] = tn

	if trap_type == "banana":
		var y_mat := StandardMaterial3D.new()
		y_mat.albedo_color = Color(1.0, 0.88, 0.12, 0.85)
		y_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		y_mat.emission_enabled = true
		y_mat.emission = Color(1.0, 0.80, 0.10)
		y_mat.emission_energy_multiplier = 0.45
		for ang in [0.0, 120.0, 240.0]:
			var peel := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.12, 0.06, 0.34)
			peel.mesh = pm
			peel.material_override = y_mat
			var rad := deg_to_rad(ang)
			peel.position = Vector3(sin(rad) * 0.14, 0.08, cos(rad) * 0.14)
			peel.rotation_degrees = Vector3(24, ang, 0)
			tn.add_child(peel)
	elif trap_type == "hole":
		# Crisp 3D Dark Pitfall Hole with rocky crimson-amber warning rim!
		var pit := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.36
		pm.bottom_radius = 0.28
		pm.height = 0.045
		var pit_mat := StandardMaterial3D.new()
		pit_mat.albedo_color = Color(0.03, 0.02, 0.04, 0.96)
		pit_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pit_mat.roughness = 0.95
		pit.mesh = pm
		pit.material_override = pit_mat
		tn.add_child(pit)

		var rim_h := MeshInstance3D.new()
		var rtm := TorusMesh.new()
		rtm.inner_radius = 0.30
		rtm.outer_radius = 0.41
		var rim_mat := StandardMaterial3D.new()
		rim_mat.albedo_color = Color(0.92, 0.36, 0.14, 0.90)
		rim_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rim_mat.emission_enabled = true
		rim_mat.emission = Color(0.95, 0.38, 0.12)
		rim_mat.emission_energy_multiplier = 0.85
		rim_h.mesh = rtm
		rim_h.material_override = rim_mat
		rim_h.scale = Vector3(1.0, 0.28, 1.0)
		rim_h.position = Vector3(0.0, 0.03, 0.0)
		tn.add_child(rim_h)
	else:
		var disc := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.36
		cm.bottom_radius = 0.36
		cm.height = 0.05
		var dark_mat := StandardMaterial3D.new()
		dark_mat.albedo_color = Color(0.10, 0.02, 0.20, 0.88)
		dark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		disc.mesh = cm
		disc.material_override = dark_mat
		tn.add_child(disc)

		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.28
		tm.outer_radius = 0.40
		var ring_mat := StandardMaterial3D.new()
		ring_mat.albedo_color = Color(0.84, 0.24, 1.0, 0.85)
		ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ring_mat.emission_enabled = true
		ring_mat.emission = Color(0.84, 0.24, 1.0)
		ring_mat.emission_energy_multiplier = 1.4
		ring.mesh = tm
		ring.material_override = ring_mat
		ring.scale = Vector3(1.0, 0.3, 1.0)
		ring.position = Vector3(0, 0.04, 0)
		tn.add_child(ring)

	var o_ring := MeshInstance3D.new()
	var om := TorusMesh.new()
	om.inner_radius = 0.38
	om.outer_radius = 0.43
	var o_mat := StandardMaterial3D.new()
	o_mat.albedo_color = Color(owner_col.r, owner_col.g, owner_col.b, 0.55)
	o_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	o_ring.mesh = om
	o_ring.material_override = o_mat
	o_ring.scale = Vector3(1.0, 0.25, 1.0)
	tn.add_child(o_ring)

func _remove_trap_visual(tile: Vector2i) -> void:
	if trap_nodes.has(tile):
		trap_nodes[tile].queue_free()
		trap_nodes.erase(tile)

func _get_stealth_viewer_id() -> int:
	if OnlineMultiplayer != null and OnlineMultiplayer.is_online_match:
		return OnlineMultiplayer.local_slot_index
	var humans: Array[int] = []
	for pl in logic.players:
		if not bool(pl.get("is_bot", true)):
			humans.append(int(pl["id"]))
	if humans.is_empty():
		return -1
	if humans.size() == 1:
		return humans[0]
	# Multi-human local game: ONLY the currently acting human sees their own stealthed pawn!
	if current_player_id >= 0 and current_player_id < logic.players.size() and not bool(logic.players[current_player_id].get("is_bot", true)):
		return current_player_id
	return -1

func _is_pawn_visible_to_viewer(player_id: int) -> bool:
	if player_id < 0 or player_id >= logic.players.size():
		return false
	if int(logic.players[player_id].get("stealth_turns", 0)) <= 0:
		return true
	return player_id == _get_stealth_viewer_id()

func _sync_stealth_visibility() -> void:
	var viewer_id := _get_stealth_viewer_id()
	for pl in logic.players:
		var pid: int = int(pl["id"])
		if not pawn_nodes.has(pid):
			continue
		var is_st := int(pl.get("stealth_turns", 0)) > 0
		var vis_to_viewer := (not is_st) or (pid == viewer_id)
		pawn_nodes[pid].set_stealth_visibility(is_st, vis_to_viewer)
	_sync_tile_depressions()

func _reveal_stealth_pawn(player_id: int, unmasked: bool = false) -> void:
	if player_id < 0 or player_id >= logic.players.size():
		return
	var pl := logic.players[player_id]
	pl["stealth_turns"] = 0
	pl["stealth_last_known_pos"] = pl["pos"]
	_sync_stealth_visibility()
	AudioManager.play_sfx("ninja", 0.08, 0.92)
	var rw := grid_to_world(pl["pos"])
	VFX_LAB.call("spawn_ninja_smoke_reveal", vfx_root, rw, pl["color"])
	if pawn_nodes.has(player_id):
		var pn: Pawn3D = pawn_nodes[player_id]
		pn.position = rw
		pn.scale = Vector3(0.25, 0.25, 0.25)
		var tw := create_tween()
		tw.tween_property(pn, "scale", Vector3.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		pn.set_expression("surprised" if unmasked else "smug", 2.0)
	var ret_obs := _pick_uninvolved_observer(player_id)
	var ret_spk := ret_obs if ret_obs >= 0 else player_id
	if unmasked:
		GameState.trigger_haptic(40)
		_trigger_cam_focus(grid_to_world(pl["pos"]), 0.24, 0.50)
		dialogue_director.propose_situation("fumigene_return", ret_spk, logic.players, {
			"priority": DialogueDirector.Priority.P1_CRITICAL,
			"tag": "Démasqué !",
			"color": Color(1.0, 0.42, 0.22),
			"interrupt": false,
		})
	else:
		dialogue_director.propose_situation("fumigene_return", ret_spk, logic.players, {
			"priority": DialogueDirector.Priority.P2_IMPORTANT,
			"tag": "Réapparition !",
			"color": pl["accent"],
			"interrupt": false,
		})
	_sync_colorblind_visuals()
	_update_hud()

func _sync_trap_visibility() -> void:
	var viewer_id := current_player_id
	if OnlineMultiplayer != null and OnlineMultiplayer.is_online_match:
		viewer_id = OnlineMultiplayer.local_slot_index
	elif logic.players[viewer_id]["is_bot"]:
		viewer_id = 0 if not logic.players[0]["is_bot"] else -1
	for tile in trap_nodes:
		if logic.traps.has(tile):
			var owner_id: int = logic.traps[tile]["owner"]
			trap_nodes[tile].visible = (owner_id == viewer_id)

func _clear_highlights() -> void:
	for c in highlights_root.get_children():
		c.queue_free()

func _refresh_highlights() -> void:
	_clear_highlights()
	if match_over:
		return
	if not _is_current_turn_local_human():
		return
	var pl := logic.players[current_player_id]

	if action_mode == ActionMode.MOVE:
		var moves := logic.get_valid_moves(current_player_id, true)
		for m in moves:
			var col: Color = Color(1.0, 0.88, 0.20) if logic.is_goal_tile(current_player_id, m) else pl["accent"]
			_add_tile_highlight(m, col, 0.68)
	elif action_mode == ActionMode.WALL_REMOVE:
		var own_walls := logic.get_player_walls(current_player_id)
		for w in own_walls:
			_add_wall_highlight(w["key"], w["horizontal"], Color(0.20, 0.94, 1.0))
	elif action_mode == ActionMode.POWER_TILE:
		if active_power_id == "teleport":
			var tp_tiles := logic.get_valid_teleport_tiles(current_player_id, 3)
			for t in tp_tiles:
				var is_win_t := logic.is_goal_tile(current_player_id, t)
				var col_tp: Color = Color(1.0, 0.88, 0.20) if is_win_t else Color(0.16, 0.96, 1.0)
				_add_tile_highlight(t, col_tp, 0.90)
				_add_teleport_portal_beacon(t, col_tp)
		else:
			var allow_gift := (active_power_id != "turret")
			var col := Color(1.0, 0.32, 0.16) if active_power_id == "dynamite" else (Color(0.95, 0.38, 0.14) if active_power_id == "hole" else (Color(0.16, 0.94, 0.88) if active_power_id == "turret" else (Color(1.0, 0.86, 0.18) if active_power_id == "banana" else Color(0.84, 0.30, 1.0))))
			for gx in range(BoardLogic.GRID_SIZE):
				for gy in range(BoardLogic.GRID_SIZE):
					var t := Vector2i(gx, gy)
					if active_power_id == "dynamite":
						if t != pl["pos"]:
							_add_tile_highlight(t, col, 0.42)
					elif logic.can_place_trap_at(t, current_player_id, allow_gift):
						# Highlight gift-bait tiles with extra bright golden emphasis so players know traps hide under gifts!
						if logic.gifts.has(t):
							_add_tile_highlight(t, Color(1.0, 0.92, 0.22), 0.78)
						else:
							_add_tile_highlight(t, col, 0.44)
	elif action_mode == ActionMode.POWER_RIVAL:
		for other in logic.players:
			var oid: int = int(other["id"])
			if oid != current_player_id and not bool(other.get("finished", false)) and not logic.is_player_hidden_from(oid, current_player_id):
				if active_power_id == "snowball":
					if bool(logic.can_target_rival_weapon(current_player_id, oid)["ok"]):
						_add_tile_highlight(other["pos"], Color(0.44, 0.92, 1.0), 0.80)
				elif active_power_id == "pistol":
					if bool(logic.can_target_rival_weapon(current_player_id, oid)["ok"]):
						_add_tile_highlight(other["pos"], Color(1.0, 0.42, 0.18), 0.82)
				else:
					var sw_ok: bool = bool(logic.can_swap_with_rival(current_player_id, oid)["ok"])
					_add_tile_highlight(other["pos"], Color(0.24, 0.94, 1.0) if sw_ok else Color(1.0, 0.72, 0.22), 0.72 if sw_ok else 0.45)
	elif action_mode == ActionMode.POWER_WALL:
		var adj := logic.get_adjacent_walls(pl["pos"], false)
		for w in adj:
			_add_wall_highlight(w["key"], w["horizontal"], Color(1.0, 0.50, 0.14))

func _add_tile_highlight(tile: Vector2i, col: Color, alpha: float = 0.65) -> void:
	var holder := Node3D.new()
	holder.position = grid_to_world(tile) + Vector3(0, 0.026, 0)
	highlights_root.add_child(holder)

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(TILE_SPACING - 0.16, 0.028, TILE_SPACING - 0.16)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(col.r, col.g, col.b, clampf(alpha * 0.46, 0.16, 0.46))
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.55
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 0.32
	mi.mesh = bm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mi)

	# Sleek refined luminous ring on valid move tiles (visible stone veining preserved underneath!)
	var rim := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 0.36
	rm.outer_radius = 0.415
	rm.rings = 18
	rm.ring_segments = 8
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(col.lightened(0.32).r, col.lightened(0.32).g, col.lightened(0.32).b, 0.85)
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.emission_enabled = true
	rmat.emission = col.lightened(0.24)
	rmat.emission_energy_multiplier = 0.62
	rim.mesh = rm
	rim.material_override = rmat
	rim.position = Vector3(0.0, 0.020, 0.0)
	rim.scale = Vector3(1.0, 0.18, 1.0)
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(rim)

func _add_teleport_portal_beacon(tile: Vector2i, col: Color) -> void:
	var holder := Node3D.new()
	holder.position = grid_to_world(tile) + Vector3(0.0, 0.065, 0.0)
	highlights_root.add_child(holder)

	var outer_ring := MeshInstance3D.new()
	var orm := TorusMesh.new()
	orm.inner_radius = 0.24
	orm.outer_radius = 0.31
	orm.rings = 20
	orm.ring_segments = 10
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(col.r, col.g, col.b, 0.92)
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	outer_ring.mesh = orm
	outer_ring.material_override = pmat
	outer_ring.scale = Vector3(1.0, 0.22, 1.0)
	outer_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(outer_ring)

	var core_disc := MeshInstance3D.new()
	var cdm := CylinderMesh.new()
	cdm.top_radius = 0.13
	cdm.bottom_radius = 0.13
	cdm.height = 0.022
	cdm.radial_segments = 16
	var cmat := StandardMaterial3D.new()
	var hot_col := col.lerp(Color.WHITE, 0.45)
	cmat.albedo_color = Color(hot_col.r, hot_col.g, hot_col.b, 0.88)
	cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_disc.mesh = cdm
	core_disc.material_override = cmat
	core_disc.position = Vector3(0.0, 0.015, 0.0)
	core_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(core_disc)

func _add_wall_highlight(k: Vector2i, horizontal: bool, col: Color = Color(1.0, 0.50, 0.14)) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	if horizontal:
		bm.size = Vector3(TILE_SPACING * 2.0 - 0.04, 0.78, 0.28)
	else:
		bm.size = Vector3(0.28, 0.78, TILE_SPACING * 2.0 - 0.04)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(col.r, col.g, col.b, 0.72)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 1.55
	mi.mesh = bm
	mi.material_override = mat
	mi.position = wall_to_world(k.x, k.y)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	highlights_root.add_child(mi)

func _spawn_burst_vfx(world_pos: Vector3, col: Color) -> void:
	# Organic randomized star-glint & glowing bokeh burst (ZERO uniform 10-sphere ring!)
	var star_tex := ArenaWeather3D._get_particle_texture("star")
	var bokeh_tex := ArenaWeather3D._get_particle_texture("bokeh")
	var quad := QuadMesh.new()
	quad.size = Vector2(0.32, 0.32)
	var count := randi_range(14, 18)
	for i in range(count):
		var use_star := (i % 2 == 0)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_texture = star_tex if use_star else bokeh_tex
		var c := col.lightened(randf_range(0.05, 0.42)) if use_star else col.lerp(Color(1.0, 0.96, 0.78), randf_range(0.10, 0.45))
		c.a = randf_range(0.78, 1.0)
		mat.albedo_color = c
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.billboard_keep_scale = true
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		var p := MeshInstance3D.new()
		p.mesh = quad
		p.material_override = mat
		p.position = world_pos + Vector3(randf_range(-0.14, 0.14), randf_range(0.22, 0.48), randf_range(-0.14, 0.14))
		var sc0 := randf_range(0.45, 1.25)
		p.scale = Vector3.ONE * sc0
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vfx_root.add_child(p)
		var ang := randf_range(0.0, TAU)
		var rad := randf_range(0.55, 1.45)
		var dest := world_pos + Vector3(cos(ang) * rad, randf_range(0.45, 1.65), sin(ang) * rad)
		var dur := randf_range(0.34, 0.62)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(p, "position", dest, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(p, "scale", Vector3.ONE * (sc0 * 0.08), dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(mat, "albedo_color:a", 0.0, dur).set_delay(dur * 0.25)
		tw.chain().tween_callback(p.queue_free)

# ==============================================================================
# SLEEK DARK-SLATE TACTICAL HUD (MATCHED TO REFERENCE LAYER V13)
# ==============================================================================

static func _get_tactical_move_icon() -> Texture2D:
	if _tactical_move_icon_tex != null:
		return _tactical_move_icon_tex
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := 31.5
	for y in range(sz):
		for x in range(sz):
			var dx := absf(float(x) - c)
			var dy := absf(float(y) - c)
			var alpha := 0.0
			# Central cross shafts (stopping before arrowheads)
			if (dx <= 2.3 and dy <= 17.5) or (dy <= 2.3 and dx <= 17.5):
				alpha = 1.0
			# North / South triangular arrowheads
			if dy >= 15.0 and dy <= 27.5:
				var span_ns := (27.5 - dy) * 0.78
				if dx <= span_ns:
					alpha = maxf(alpha, clampf((span_ns - dx) * 1.2, 0.0, 1.0))
			# East / West triangular arrowheads
			if dx >= 15.0 and dx <= 27.5:
				var span_ew := (27.5 - dx) * 0.78
				if dy <= span_ew:
					alpha = maxf(alpha, clampf((span_ew - dy) * 1.2, 0.0, 1.0))
			if alpha > 0.01:
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(alpha, 0.0, 1.0)))
	_tactical_move_icon_tex = ImageTexture.create_from_image(img)
	return _tactical_move_icon_tex

static func _get_tactical_wall_icon() -> Texture2D:
	if _tactical_wall_icon_tex != null:
		return _tactical_wall_icon_tex
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	# 3 staggered courses of crisp architectural masonry bricks
	var bricks := [
		Rect2i(8, 11, 22, 11),
		Rect2i(34, 11, 22, 11),
		Rect2i(8, 26, 13, 11),
		Rect2i(25, 26, 14, 11),
		Rect2i(43, 26, 13, 11),
		Rect2i(8, 41, 22, 11),
		Rect2i(34, 41, 22, 11),
	]
	for b in bricks:
		var r: Rect2i = b
		for y in range(r.position.y, r.position.y + r.size.y):
			for x in range(r.position.x, r.position.x + r.size.x):
				var corner := ((x == r.position.x or x == r.position.x + r.size.x - 1) and (y == r.position.y or y == r.position.y + r.size.y - 1))
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, 0.45 if corner else 0.96))
	_tactical_wall_icon_tex = ImageTexture.create_from_image(img)
	return _tactical_wall_icon_tex

func _make_slate_panel_style(bg: Color, border: Color, radius: int = 13, border_w: int = 1, pad_h: int = 10, pad_v: int = 6, glow_col: Color = Color(0, 0, 0, 0), glow_sz: int = 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = float(pad_h)
	sb.content_margin_right = float(pad_h)
	sb.content_margin_top = float(pad_v)
	sb.content_margin_bottom = float(pad_v)
	if glow_sz > 0 and glow_col.a > 0.01:
		sb.shadow_color = glow_col
		sb.shadow_size = glow_sz
		sb.shadow_offset = Vector2.ZERO
	else:
		sb.shadow_color = Color(0.02, 0.04, 0.07, 0.42)
		sb.shadow_size = 5
		sb.shadow_offset = Vector2(0, 3)
	return sb

func _configure_tactical_card_btn(btn: Button, title_txt: String, key_txt: String, icon_tex: Texture2D, is_active: bool, accent_tint: Color = Color(1.0, 0.88, 0.56)) -> void:
	btn.text = ""
	btn.icon = null
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(110, 86)

	var sb_n := StyleBoxFlat.new()
	if is_active:
		sb_n.bg_color = Color(0.28, 0.27, 0.23, 0.95).lerp(accent_tint.darkened(0.56), 0.35)
		sb_n.border_color = accent_tint.lerp(Color(1.0, 0.94, 0.76), 0.45)
		sb_n.border_width_top = 3
		sb_n.border_width_left = 2
		sb_n.border_width_right = 2
		sb_n.border_width_bottom = 2
		sb_n.shadow_color = Color(accent_tint.r, accent_tint.g, accent_tint.b, 0.46)
		sb_n.shadow_size = 11
		sb_n.shadow_offset = Vector2(0, -1)
	else:
		sb_n.bg_color = Color(0.18, 0.22, 0.28, 0.93)
		sb_n.border_color = Color(0.39, 0.45, 0.53, 0.80)
		sb_n.border_width_top = 2
		sb_n.border_width_left = 1
		sb_n.border_width_right = 1
		sb_n.border_width_bottom = 1
		sb_n.shadow_color = Color(0.02, 0.04, 0.07, 0.46)
		sb_n.shadow_size = 5
		sb_n.shadow_offset = Vector2(0, 2)
	sb_n.corner_radius_top_left = 11
	sb_n.corner_radius_top_right = 11
	sb_n.corner_radius_bottom_left = 8
	sb_n.corner_radius_bottom_right = 8

	var sb_h := sb_n.duplicate()
	sb_h.bg_color = sb_n.bg_color.lightened(0.09)
	sb_h.border_color = Color(1.0, 0.90, 0.60, 0.96)

	var sb_d := sb_n.duplicate()
	sb_d.bg_color = Color(0.13, 0.16, 0.21, 0.76)
	sb_d.border_color = Color(0.28, 0.33, 0.40, 0.55)
	sb_d.shadow_size = 0

	btn.add_theme_stylebox_override("normal", sb_n)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_n)
	btn.add_theme_stylebox_override("disabled", sb_d)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	var holder := btn.get_node_or_null("CardVBox") as VBoxContainer
	var ic_rect: TextureRect
	var title_lbl: Label
	var key_panel: PanelContainer
	var key_lbl: Label
	if holder == null:
		holder = VBoxContainer.new()
		holder.name = "CardVBox"
		holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		holder.alignment = BoxContainer.ALIGNMENT_CENTER
		holder.add_theme_constant_override("separation", 3)
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(holder)

		ic_rect = TextureRect.new()
		ic_rect.name = "IconRect"
		ic_rect.custom_minimum_size = Vector2(26, 26)
		ic_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ic_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(ic_rect)

		title_lbl = Label.new()
		title_lbl.name = "TitleLbl"
		title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(title_lbl)

		key_panel = PanelContainer.new()
		key_panel.name = "KeyCap"
		key_panel.custom_minimum_size = Vector2(21, 16)
		key_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		key_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(key_panel)

		key_lbl = Label.new()
		key_lbl.name = "KeyLbl"
		key_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		key_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		key_panel.add_child(key_lbl)
	else:
		ic_rect = holder.get_node("IconRect") as TextureRect
		title_lbl = holder.get_node("TitleLbl") as Label
		key_panel = holder.get_node("KeyCap") as PanelContainer
		key_lbl = key_panel.get_node("KeyLbl") as Label

	ic_rect.texture = icon_tex
	ic_rect.visible = (icon_tex != null)
	if is_active:
		ic_rect.modulate = Color(1.0, 0.92, 0.68, 1.0) if not btn.disabled else Color(0.55, 0.58, 0.62, 0.65)
	else:
		ic_rect.modulate = Color(0.84, 0.89, 0.95, 0.94) if not btn.disabled else Color(0.52, 0.56, 0.62, 0.58)

	title_lbl.text = title_txt.to_upper()
	var txt_col := Color(1.0, 0.98, 0.92) if is_active else Color(0.93, 0.95, 0.98)
	if btn.disabled:
		txt_col = Color(0.58, 0.62, 0.68, 0.72)
	UITheme.apply_label_style(title_lbl, 12, txt_col, true, 1)

	key_panel.visible = not key_txt.is_empty()
	var k_sb := StyleBoxFlat.new()
	k_sb.bg_color = Color(0.98, 0.90, 0.66, 0.96) if is_active else Color(0.76, 0.81, 0.87, 0.88)
	if btn.disabled:
		k_sb.bg_color = Color(0.42, 0.46, 0.52, 0.55)
	k_sb.set_corner_radius_all(4)
	k_sb.content_margin_left = 5
	k_sb.content_margin_right = 5
	k_sb.content_margin_top = 0
	k_sb.content_margin_bottom = 0
	key_panel.add_theme_stylebox_override("panel", k_sb)
	key_lbl.text = key_txt
	UITheme.apply_label_style(key_lbl, 10, Color(0.11, 0.14, 0.19), true, 0)

func _style_slate_pill_btn(btn: Button, bg: Color, border: Color, font_sz: int = 13, radius: int = 11) -> void:
	var sb_n := _make_slate_panel_style(bg, border, radius, 1, 14, 8)
	var sb_h := _make_slate_panel_style(bg.lightened(0.10), Color(1.0, 0.88, 0.55, 0.95), radius, 2, 14, 8)
	var sb_d := _make_slate_panel_style(Color(0.13, 0.16, 0.20, 0.70), Color(0.28, 0.32, 0.38, 0.50), radius, 1, 14, 8)
	btn.add_theme_stylebox_override("normal", sb_n)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_n)
	btn.add_theme_stylebox_override("disabled", sb_d)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_font_override("font", UITheme.get_display_font())
	btn.add_theme_font_size_override("font_size", font_sz)
	btn.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	btn.add_theme_color_override("font_disabled_color", Color(0.55, 0.60, 0.66))
	btn.add_theme_constant_override("outline_size", 1)
	btn.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.10, 0.85))
	btn.focus_mode = Control.FOCUS_NONE

func _build_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.layer = 10
	add_child(hud_layer)

	bubble_layer = Control.new()
	bubble_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bubble_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(bubble_layer)

	var root_margin := MarginContainer.new()
	root_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_margin.theme = UITheme.build_theme()
	root_margin.add_theme_constant_override("margin_left", 18)
	root_margin.add_theme_constant_override("margin_right", 18)
	root_margin.add_theme_constant_override("margin_top", 12)
	root_margin.add_theme_constant_override("margin_bottom", 0)
	hud_layer.add_child(root_margin)
	_hud_root_margin = root_margin
	_hud_last_safe_vp = Vector2.ZERO
	_update_hud_safe_area_margins(get_viewport())

	var outer_vbox := VBoxContainer.new()
	outer_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer_vbox.add_theme_constant_override("separation", 6)
	root_margin.add_child(outer_vbox)

	# --- TOP BAR: 4 FROSTED DARK-SLATE PLAYER CARDS + TURN TIMER PILL + 5 UTILITY CIRCLE BUTTONS ---
	var top_bar := HBoxContainer.new()
	top_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	top_bar.add_theme_constant_override("separation", 6)
	outer_vbox.add_child(top_bar)

	var cards_holder := HBoxContainer.new()
	cards_holder.name = "CardsHolder"
	cards_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cards_holder.add_theme_constant_override("separation", 8)
	top_bar.add_child(cards_holder)

	var top_spacer := Control.new()
	top_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(top_spacer)

	# Online / LAN live connection status badge (visible only in real multiplayer matches)
	_online_badge_panel = PanelContainer.new()
	_online_badge_panel.visible = false
	_online_badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_online_badge_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_online_badge_panel.add_theme_stylebox_override("panel", _make_slate_panel_style(
		Color(0.10, 0.22, 0.22, 0.90), Color(0.28, 0.88, 0.64, 0.85), 12, 1, 10, 6
	))
	top_bar.add_child(_online_badge_panel)
	_online_badge_lbl = Label.new()
	_online_badge_lbl.text = "✓ EN LIGNE"
	_online_badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_label_style(_online_badge_lbl, 11, Color(0.62, 0.98, 0.78), true, 1)
	_online_badge_panel.add_child(_online_badge_lbl)

	# Sleek Frosted Dark-Slate Turn & Timer Capsule
	var timer_panel := PanelContainer.new()
	timer_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	timer_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	timer_panel.custom_minimum_size = Vector2(182, 46)
	timer_panel.add_theme_stylebox_override("panel", _make_slate_panel_style(
		Color(0.15, 0.19, 0.25, 0.88), Color(0.38, 0.44, 0.52, 0.76), 12, 1, 11, 6
	))
	top_bar.add_child(timer_panel)

	var tv := VBoxContainer.new()
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	tv.add_theme_constant_override("separation", 5)
	timer_panel.add_child(tv)

	var tr_top := HBoxContainer.new()
	tr_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_child(tr_top)

	turn_label = Label.new()
	turn_label.text = "TOUR DE BLEU"
	turn_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_label_style(turn_label, 12, Color(0.95, 0.97, 1.0), true, 1)
	tr_top.add_child(turn_label)

	timer_label = Label.new()
	timer_label.text = "%ds" % int(GameState.get_turn_duration())
	UITheme.apply_label_style(timer_label, 13, Color(0.96, 0.98, 1.0), true, 1)
	tr_top.add_child(timer_label)

	timer_bar = ProgressBar.new()
	timer_bar.min_value = 0.0
	timer_bar.max_value = GameState.get_turn_duration()
	timer_bar.value = GameState.get_turn_duration()
	timer_bar.show_percentage = false
	timer_bar.custom_minimum_size = Vector2(0, 6)
	timer_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t_bg := StyleBoxFlat.new()
	t_bg.bg_color = Color(0.08, 0.10, 0.14, 0.92)
	t_bg.set_corner_radius_all(3)
	var t_fill := StyleBoxFlat.new()
	t_fill.bg_color = Color(0.92, 0.36, 0.32, 1.0)
	t_fill.set_corner_radius_all(3)
	t_fill.shadow_color = Color(1.0, 0.56, 0.42, 0.45)
	t_fill.shadow_size = 4
	timer_bar.add_theme_stylebox_override("background", t_bg)
	timer_bar.add_theme_stylebox_override("fill", t_fill)
	tv.add_child(timer_bar)

	# 5 Matte Frosted Dark-Slate Circular Utility Buttons (>=44x44 px WCAG mobile touch ergonomics!)
	_music_cycle_btn = _make_hud_circle_btn("♪", 44, _cycle_arena_music_manual)
	_music_cycle_btn.tooltip_text = "♪ Musique : %s (cliquer pour changer)" % AudioManager.get_current_track_label()
	top_bar.add_child(_music_cycle_btn)

	var tod_w := TimeOfDaySystem.get_phase_weights()
	_tod_btn = _make_hud_circle_btn(str(tod_w["icon"]), 44, _cycle_time_of_day_manual)
	_tod_btn.tooltip_text = "Cycle Jour/Nuit : %s (cliquer pour changer)" % str(tod_w["label"])
	_last_tod_icon = str(tod_w["icon"])
	top_bar.add_child(_tod_btn)

	var chat_btn := _make_hud_circle_btn("💬", 44, func():
		AudioManager.play_sfx("click")
		_rebuild_emotes_popup()
		emotes_popup.visible = not emotes_popup.visible
	)
	chat_btn.tooltip_text = "Emotes & Répliques (T)"
	top_bar.add_child(chat_btn)

	var pause_btn := _make_hud_circle_btn("||", 44, _toggle_pause)
	pause_btn.tooltip_text = "Pause (Échap)"
	top_bar.add_child(pause_btn)

	var settings_btn := _make_hud_circle_btn("⚙", 44, _toggle_pause)
	settings_btn.tooltip_text = "Options & Paramètres"
	top_bar.add_child(settings_btn)

	# Interactive 3-Step Tutorial Coach Overlay (visible ONLY during tutorial matches!)
	_tutorial_overlay = TutorialOverlay.new()
	_tutorial_overlay.visible = GameState.tutorial_match_active
	_tutorial_overlay.skip_requested.connect(func():
		GameState.tutorial_match_active = false
		GameState.complete_tutorial(false)
		_tutorial_overlay.visible = false
		turn_timer = GameState.get_turn_duration()
		_update_hud()
	)
	outer_vbox.add_child(_tutorial_overlay)

	# Open transparent center spacer so the 3D arena & world islands stay 100% unobstructed!
	var mid_arena_spacer := Control.new()
	mid_arena_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_arena_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer_vbox.add_child(mid_arena_spacer)

	# In-world sequential Speech Bubble anchored directly above the active speaker's 3D head!
	speech_bubble = SpeechBubble3D.new()
	bubble_layer.add_child(speech_bubble)

	# Compact Dark-Slate Action Feedback Hint Pill
	_action_hint_panel = PanelContainer.new()
	_action_hint_panel.visible = false
	_action_hint_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_action_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_action_hint_panel.add_theme_stylebox_override("panel", _make_slate_panel_style(
		Color(0.12, 0.16, 0.21, 0.94), Color(0.96, 0.82, 0.44, 0.92), 12, 2, 16, 7
	))
	outer_vbox.add_child(_action_hint_panel)
	_action_hint_lbl = Label.new()
	_action_hint_lbl.text = ""
	_action_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_label_style(_action_hint_lbl, 13, Color(1.0, 0.95, 0.78), true, 1)
	_action_hint_panel.add_child(_action_hint_lbl)

	# Floating Tactical Wall Detour Pill (ONLY visible while previewing a Wall or Laser Wall!)
	_wall_tactic_pill = PanelContainer.new()
	_wall_tactic_pill.visible = false
	_wall_tactic_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_wall_tactic_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wall_tactic_pill.add_theme_stylebox_override("panel", _make_slate_panel_style(
		Color(0.12, 0.16, 0.22, 0.94), Color(0.32, 0.86, 0.94, 0.88), 12, 1, 16, 6
	))
	outer_vbox.add_child(_wall_tactic_pill)
	_wall_tactic_lbl = Label.new()
	_wall_tactic_lbl.text = ""
	_wall_tactic_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_label_style(_wall_tactic_lbl, 13, Color(0.98, 0.92, 0.62), true, 1)
	_wall_tactic_pill.add_child(_wall_tactic_lbl)

	# Emotes Popover (anchored right above the bottom-right EMOTES button in dark-slate style)
	var emotes_margin := MarginContainer.new()
	emotes_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	emotes_margin.size_flags_horizontal = Control.SIZE_SHRINK_END
	emotes_margin.add_theme_constant_override("margin_bottom", 4)
	outer_vbox.add_child(emotes_margin)

	emotes_popup = PanelContainer.new()
	emotes_popup.visible = false
	emotes_popup.add_theme_stylebox_override("panel", _make_slate_panel_style(
		Color(0.13, 0.17, 0.23, 0.95), Color(0.44, 0.52, 0.62, 0.85), 14, 1, 10, 8
	))
	emotes_margin.add_child(emotes_popup)

	emotes_row = HBoxContainer.new()
	emotes_row.add_theme_constant_override("separation", 8)
	emotes_popup.add_child(emotes_row)

	# --- OPEN-CORNER BOTTOM STRIP: CENTERED TACTICAL PEDESTAL + BOTTOM-RIGHT EMOTES PILL ---
	# Leaves bottom-left & bottom-right 100% open so the carved stone columns & waterfalls remain visible!
	var bottom_strip := Control.new()
	bottom_strip.custom_minimum_size = Vector2(0, 98)
	bottom_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer_vbox.add_child(bottom_strip)

	var pedestal_center := CenterContainer.new()
	pedestal_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pedestal_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom_strip.add_child(pedestal_center)

	var pedestal_holder := Control.new()
	pedestal_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pedestal_holder.size_flags_vertical = Control.SIZE_SHRINK_END
	pedestal_center.add_child(pedestal_holder)

	# Low-profile chamfered dark-slate architectural pedestal base behind the lower half of the cards
	var dock_wrapper := MarginContainer.new()
	dock_wrapper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock_wrapper.add_theme_constant_override("margin_left", 0)
	dock_wrapper.add_theme_constant_override("margin_right", 0)
	dock_wrapper.add_theme_constant_override("margin_top", 0)
	dock_wrapper.add_theme_constant_override("margin_bottom", 0)
	pedestal_center.remove_child(pedestal_holder)
	pedestal_holder.queue_free()
	pedestal_center.add_child(dock_wrapper)

	var base_align := VBoxContainer.new()
	base_align.mouse_filter = Control.MOUSE_FILTER_IGNORE
	base_align.alignment = BoxContainer.ALIGNMENT_END
	dock_wrapper.add_child(base_align)

	var base_spacer := Control.new()
	base_spacer.custom_minimum_size = Vector2(0, 52)
	base_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	base_align.add_child(base_spacer)

	var pedestal_plate := Panel.new()
	pedestal_plate.custom_minimum_size = Vector2(0, 44)
	pedestal_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ped_sb := StyleBoxFlat.new()
	ped_sb.bg_color = Color(0.08, 0.11, 0.15, 0.92)
	ped_sb.border_color = Color(0.32, 0.76, 0.84, 0.62)
	ped_sb.border_width_top = 2
	ped_sb.border_width_left = 2
	ped_sb.border_width_right = 2
	ped_sb.border_width_bottom = 0
	ped_sb.corner_radius_top_left = 24
	ped_sb.corner_radius_top_right = 24
	ped_sb.shadow_color = Color(0.01, 0.03, 0.06, 0.55)
	ped_sb.shadow_size = 8
	pedestal_plate.add_theme_stylebox_override("panel", ped_sb)
	base_align.add_child(pedestal_plate)

	var cards_pad := MarginContainer.new()
	cards_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cards_pad.add_theme_constant_override("margin_left", 30)
	cards_pad.add_theme_constant_override("margin_right", 30)
	cards_pad.add_theme_constant_override("margin_bottom", 8)
	cards_pad.add_theme_constant_override("margin_top", 4)
	dock_wrapper.add_child(cards_pad)

	var dock_stack := VBoxContainer.new()
	dock_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock_stack.alignment = BoxContainer.ALIGNMENT_END
	dock_stack.add_theme_constant_override("separation", 0)
	cards_pad.add_child(dock_stack)

	var dock_row := HBoxContainer.new()
	dock_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock_row.add_theme_constant_override("separation", 10)
	dock_row.alignment = BoxContainer.ALIGNMENT_CENTER
	dock_stack.add_child(dock_row)
	_dock_play_row = dock_row

	_human_cheer_bar = HBoxContainer.new()
	_human_cheer_bar.add_theme_constant_override("separation", 8)
	_human_cheer_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_human_cheer_bar.visible = false
	dock_stack.add_child(_human_cheer_bar)

	# 1. BOUGER Tactical Card
	btn_move_mode = Button.new()
	btn_move_mode.tooltip_text = "Mode Déplacement (Q / Flèches / ZQSD)"
	btn_move_mode.pressed.connect(func(): _set_action_mode(ActionMode.MOVE))
	dock_row.add_child(btn_move_mode)

	# 2. MUR Tactical Card + Contextual Rotate / Confirm / Cancel Cards
	btn_wall_mode = Button.new()
	btn_wall_mode.tooltip_text = "Poser ou retirer un mur (E / M)"
	btn_wall_mode.pressed.connect(_on_wall_mode_pressed)
	dock_row.add_child(btn_wall_mode)

	btn_wall_orient = Button.new()
	btn_wall_orient.text = "↻ Pivoter (H)"
	btn_wall_orient.custom_minimum_size = Vector2(106, 62)
	btn_wall_orient.size_flags_vertical = Control.SIZE_SHRINK_END
	btn_wall_orient.visible = false
	_style_slate_pill_btn(btn_wall_orient, Color(0.19, 0.24, 0.32, 0.94), Color(0.45, 0.68, 0.88, 0.85), 12, 10)
	btn_wall_orient.pressed.connect(_toggle_wall_orientation)
	dock_row.add_child(btn_wall_orient)

	btn_wall_confirm = Button.new()
	btn_wall_confirm.text = "✓ Poser"
	btn_wall_confirm.custom_minimum_size = Vector2(102, 62)
	btn_wall_confirm.size_flags_vertical = Control.SIZE_SHRINK_END
	btn_wall_confirm.visible = false
	_style_slate_pill_btn(btn_wall_confirm, Color(0.15, 0.44, 0.28, 0.95), Color(0.42, 0.92, 0.62, 0.90), 13, 10)
	btn_wall_confirm.pressed.connect(_on_confirm_wall_pressed)
	dock_row.add_child(btn_wall_confirm)

	btn_mode_cancel = Button.new()
	btn_mode_cancel.text = "✕"
	btn_mode_cancel.tooltip_text = "Annuler (Q)"
	btn_mode_cancel.custom_minimum_size = Vector2(46, 62)
	btn_mode_cancel.size_flags_vertical = Control.SIZE_SHRINK_END
	btn_mode_cancel.visible = false
	_style_slate_pill_btn(btn_mode_cancel, Color(0.38, 0.16, 0.18, 0.94), Color(0.92, 0.42, 0.42, 0.88), 15, 10)
	btn_mode_cancel.pressed.connect(func(): _set_action_mode(ActionMode.MOVE))
	dock_row.add_child(btn_mode_cancel)

	# 3. Held Powers Tactical Cards (auto-hidden when empty so the pedestal stays compact!)
	power_slots_box = HBoxContainer.new()
	power_slots_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	power_slots_box.add_theme_constant_override("separation", 10)
	power_slots_box.alignment = BoxContainer.ALIGNMENT_CENTER
	power_slots_box.visible = false
	dock_row.add_child(power_slots_box)

	# 4a. 2v2 Team Tactical Orders Bar anchored cleanly at Bottom-Left (visible ONLY in team matches!)
	_team_orders_bar = HBoxContainer.new()
	_team_orders_bar.visible = logic != null and logic.team_mode_2v2
	_team_orders_bar.add_theme_constant_override("separation", 6)
	_team_orders_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_team_orders_bar.offset_left = 0.0
	_team_orders_bar.offset_top = -54.0
	_team_orders_bar.offset_right = 376.0
	_team_orders_bar.offset_bottom = -12.0
	bottom_strip.add_child(_team_orders_bar)

	for ord_def in [
		{"id": "attack", "lbl": "⚔ FONCE", "tip": "Ordonner à ton allié de foncer vers la victoire"},
		{"id": "block",  "lbl": "🧱 BLOQUE", "tip": "Ordonner à ton allié de bloquer le leader ennemi"},
		{"id": "cover",  "lbl": "🛡 COUVRE", "tip": "Ordonner à ton allié de couvrir ta voie"},
		{"id": "bonus",  "lbl": "🎁 BONUS",  "tip": "Ordonner à ton allié de récupérer les cadeaux"},
	]:
		var oid: String = str(ord_def["id"])
		var ob := Button.new()
		ob.text = str(ord_def["lbl"])
		ob.tooltip_text = str(ord_def["tip"])
		ob.custom_minimum_size = Vector2(88, 44)
		_style_slate_pill_btn(ob, Color(0.12, 0.22, 0.34, 0.92), Color(0.28, 0.84, 1.0, 0.84), 11, 10)
		ob.pressed.connect(func(): _issue_human_team_order(oid))
		_team_orders_bar.add_child(ob)

	# 4b. Bottom-Right Controls: Compact Free Camera Zoom/Recenter Mini-Pill (− 🎯 +) + Sleek Dark-Slate EMOTES Pill (>=44px touch!)
	var br_controls := HBoxContainer.new()
	br_controls.add_theme_constant_override("separation", 6)
	br_controls.alignment = BoxContainer.ALIGNMENT_END
	br_controls.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	br_controls.offset_left = -298.0
	br_controls.offset_top = -56.0
	br_controls.offset_right = 0.0
	br_controls.offset_bottom = -10.0
	bottom_strip.add_child(br_controls)

	var zoom_out_btn := _make_hud_circle_btn("−", 44, func(): _adjust_camera_zoom(0.12))
	zoom_out_btn.tooltip_text = "Dézoomer (Molette bas / -)"
	zoom_out_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	br_controls.add_child(zoom_out_btn)

	_cam_reset_btn = _make_hud_circle_btn("🎯", 44, _reset_free_camera)
	_cam_reset_btn.custom_minimum_size = Vector2(56, 44)
	_cam_reset_btn.tooltip_text = "Recentrer caméra (C • Clic droit ou IJKL pour explorer)"
	_cam_reset_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	br_controls.add_child(_cam_reset_btn)

	var zoom_in_btn := _make_hud_circle_btn("+", 44, func(): _adjust_camera_zoom(-0.12))
	zoom_in_btn.tooltip_text = "Zoomer sur le plateau (Molette haut / +)"
	zoom_in_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	br_controls.add_child(zoom_in_btn)

	var emote_btn := Button.new()
	emote_btn.text = "😊  EMOTES"
	emote_btn.tooltip_text = "Emotes & Provocations (T)"
	emote_btn.custom_minimum_size = Vector2(124, 44)
	emote_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_style_slate_pill_btn(emote_btn, Color(0.16, 0.20, 0.26, 0.92), Color(0.38, 0.44, 0.52, 0.80), 12, 11)
	emote_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_rebuild_emotes_popup()
		emotes_popup.visible = not emotes_popup.visible
	)
	br_controls.add_child(emote_btn)

	# Pass-and-Play Anti-Peek Stealth Privacy Curtain (shown ONLY when 2–4 humans share 1 device & Fumigène is active!)
	_pass_privacy_panel = Control.new()
	_pass_privacy_panel.visible = false
	_pass_privacy_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pass_privacy_panel.theme = UITheme.build_theme()
	hud_layer.add_child(_pass_privacy_panel)

	var p_dim := ColorRect.new()
	p_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p_dim.color = Color(0.04, 0.06, 0.09, 0.92)
	_pass_privacy_panel.add_child(p_dim)

	var p_center := CenterContainer.new()
	p_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pass_privacy_panel.add_child(p_center)

	var p_card := PanelContainer.new()
	p_card.custom_minimum_size = Vector2(540, 260)
	p_card.add_theme_stylebox_override("panel", _make_slate_panel_style(
		Color(0.13, 0.17, 0.23, 0.98), Color(0.96, 0.82, 0.42, 0.92), 20, 2, 28, 22
	))
	p_center.add_child(p_card)

	var p_v := VBoxContainer.new()
	p_v.alignment = BoxContainer.ALIGNMENT_CENTER
	p_v.add_theme_constant_override("separation", 14)
	p_card.add_child(p_v)

	_pass_privacy_title = Label.new()
	_pass_privacy_title.text = "🥷 PASSE L'APPAREIL"
	_pass_privacy_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_label_style(_pass_privacy_title, 24, Color(1.0, 0.90, 0.44), true, 2)
	p_v.add_child(_pass_privacy_title)

	_pass_privacy_sub = Label.new()
	_pass_privacy_sub.text = "Fumigène Ninja actif ! Seul le joueur concerné doit regarder l'écran."
	_pass_privacy_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pass_privacy_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_label_style(_pass_privacy_sub, 14, Color(0.88, 0.92, 0.97), false, 1)
	p_v.add_child(_pass_privacy_sub)

	var p_go := Button.new()
	p_go.text = "✓  JE SUIS PRÊT — JOUER MON TOUR"
	p_go.custom_minimum_size = Vector2(360, 52)
	p_go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UITheme.style_gold_button(p_go, 16, 18)
	p_go.pressed.connect(func():
		AudioManager.play_sfx("click")
		_pass_privacy_active = false
		_pass_privacy_panel.visible = false
		_sync_stealth_visibility()
		_sync_trap_visibility()
	)
	p_v.add_child(p_go)

func _make_hud_circle_btn(label_txt: String, diameter: int, on_press: Callable) -> Button:
	var btn := Button.new()
	btn.text = label_txt
	btn.custom_minimum_size = Vector2(diameter, diameter)
	btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var sb_n := StyleBoxFlat.new()
	sb_n.bg_color = Color(0.16, 0.20, 0.26, 0.90)
	sb_n.border_color = Color(0.40, 0.46, 0.54, 0.78)
	sb_n.set_border_width_all(1)
	sb_n.set_corner_radius_all(diameter / 2)
	sb_n.shadow_color = Color(0.02, 0.04, 0.07, 0.45)
	sb_n.shadow_size = 5
	sb_n.shadow_offset = Vector2(0, 2)
	var sb_h := sb_n.duplicate()
	sb_h.bg_color = Color(0.24, 0.29, 0.37, 0.96)
	sb_h.border_color = Color(1.0, 0.88, 0.54, 0.95)
	sb_h.set_border_width_all(2)
	btn.add_theme_stylebox_override("normal", sb_n)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_n)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_font_override("font", UITheme.get_display_font())
	btn.add_theme_font_size_override("font_size", 17)
	btn.add_theme_color_override("font_color", Color(0.92, 0.95, 0.99))
	btn.add_theme_constant_override("outline_size", 1)
	btn.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.11, 0.85))
	btn.focus_mode = Control.FOCUS_NONE
	btn.pressed.connect(on_press)
	return btn

func _on_wall_mode_pressed() -> void:
	if is_busy or match_over:
		return
	if not _is_current_turn_local_human():
		return
	var cur := logic.players[current_player_id]
	if int(cur["walls_left"]) <= 0:
		_set_action_mode(ActionMode.WALL_REMOVE if action_mode != ActionMode.WALL_REMOVE else ActionMode.MOVE)
	else:
		_set_action_mode(ActionMode.WALL if action_mode != ActionMode.WALL else ActionMode.MOVE)

func _rebuild_emotes_popup() -> void:
	var speaker_id := current_player_id
	if logic.players[speaker_id]["is_bot"]:
		speaker_id = 0
	var char_id: String = logic.players[speaker_id]["char_id"]
	if char_id == _last_emotes_char_id and emotes_row.get_child_count() > 0:
		return
	_last_emotes_char_id = char_id
	for c in emotes_row.get_children():
		c.queue_free()
	var expr_badges := {"happy": "😄", "smug": "😎", "angry": "😡", "surprised": "😮", "dizzy": "😵"}
	for em in GameState.EMOTES:
		var eb := Button.new()
		var badge: String = str(expr_badges.get(str(em["expr"]), "✨"))
		eb.text = "%s  %s" % [badge, str(em["text"])]
		eb.custom_minimum_size = Vector2(158, 42)
		_style_slate_pill_btn(eb, Color(0.18, 0.23, 0.30, 0.94), Color(0.42, 0.50, 0.60, 0.82), 13, 10)
		eb.pressed.connect(_on_emote_chosen.bind(em["text"], em["expr"]))
		emotes_row.add_child(eb)

func _get_goal_compass_badge(pl: Dictionary) -> String:
	if str(pl.get("goal_axis", "y")) == "y":
		return "• SUD" if int(pl.get("goal_val", 8)) == 8 else "• NORD"
	return "▸ EST" if int(pl.get("goal_val", 8)) == 8 else "◂ OUEST"

func _get_player_shape_glyph(slot_idx: int) -> String:
	match slot_idx % 4:
		0:
			return "◆"
		1:
			return "▲"
		2:
			return "♦"
		_:
			return "★"

func _rebuild_player_cards() -> void:
	var cards_holder: HBoxContainer = hud_layer.find_child("CardsHolder", true, false)
	for c in cards_holder.get_children():
		c.queue_free()
	player_cards.clear()
	player_avatars.clear()
	player_wall_labels.clear()
	player_status_labels.clear()
	player_dist_bars.clear()
	player_dist_labels.clear()
	_player_turn_badges.clear()
	_player_turn_badge_lbls.clear()

	var wall_tex: Texture2D = GameState.get_cached_texture("res://assets/ui/icon_wall.png")
	var fx_qual := GraphicsQualityManager.normalize_quality(str(GameState.app_settings.get("fx_quality", "medium")))
	var use_3d_portraits := GraphicsQualityManager.should_use_3d_hud_portraits(fx_qual)
	var card_w: float = 172.0 if logic.players.size() > 2 else 188.0

	for pl in logic.players:
		var pid: int = int(pl["id"])
		var slot_wrap := Control.new()
		slot_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_wrap.custom_minimum_size = Vector2(card_w, 66)
		cards_holder.add_child(slot_wrap)

		var card := PanelContainer.new()
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.position = Vector2.ZERO
		card.custom_minimum_size = Vector2(card_w, 56)
		slot_wrap.add_child(card)
		player_cards.append(card)

		var hbox := HBoxContainer.new()
		hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_theme_constant_override("separation", 8)
		card.add_child(hbox)

		# Sleek Circular Ringed MAWA Portrait (Live 3D SubViewport on Balanced/Ultra; 0-SubViewport Cached 2D on Eco/Mobile!)
		var av_ring_holder := Control.new()
		av_ring_holder.custom_minimum_size = Vector2(46, 46)
		av_ring_holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		av_ring_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(av_ring_holder)

		var av_ring_bg := PanelContainer.new()
		av_ring_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		av_ring_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var av_col: Color = pl.get("team_color", pl["color"]) if logic.team_mode == "2v2_camp" else pl["color"]
		var av_sb := StyleBoxFlat.new()
		av_sb.bg_color = av_col.darkened(0.36)
		av_sb.border_color = av_col.lightened(0.28)
		av_sb.set_border_width_all(2)
		av_sb.set_corner_radius_all(23)
		av_ring_bg.add_theme_stylebox_override("panel", av_sb)
		av_ring_holder.add_child(av_ring_bg)

		var av_sh := ShaderMaterial.new()
		av_sh.shader = CIRCLE_AVATAR_SHADER
		var cid_str := str(pl["char_id"])
		if use_3d_portraits:
			var av := PawnPreview3D.new()
			av.configure_preview(136, false, false)
			av.position = Vector2(2, 2)
			av.size = Vector2(42, 42)
			av.mouse_filter = Control.MOUSE_FILTER_IGNORE
			av.material = av_sh
			av_ring_holder.add_child(av)
			var pl_cos: Dictionary = pl.get("cosmetics", GameState.get_cosmetics_for_slot_index(pid))
			av.set_preview_character(cid_str, CustomizationCatalog.normalize_loadout(pl_cos), false, false)
			av.set_portrait_mode()
			player_avatars.append(av)
		else:
			var tr_av := TextureRect.new()
			tr_av.position = Vector2(2, 2)
			tr_av.size = Vector2(42, 42)
			tr_av.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr_av.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			tr_av.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tr_av.material = av_sh
			var cached_p := PortraitCache3D.get_cached_portrait(cid_str)
			if cached_p != null:
				tr_av.texture = cached_p
			else:
				var needed_ids: Array[String] = []
				for p_entry in logic.players:
					needed_ids.append(str(p_entry["char_id"]))
				var tr_weak: WeakRef = weakref(tr_av)
				PortraitCache3D.render_portraits_for_ids(self, needed_ids, func():
					var target_tr := tr_weak.get_ref() as TextureRect
					if target_tr != null and is_instance_valid(target_tr):
						var ready_tex := PortraitCache3D.get_cached_portrait(cid_str)
						if ready_tex != null:
							target_tr.texture = ready_tex
				)
			av_ring_holder.add_child(tr_av)
			player_avatars.append(null)

		var info_v := VBoxContainer.new()
		info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_v.alignment = BoxContainer.ALIGNMENT_CENTER
		info_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info_v.add_theme_constant_override("separation", 2)
		hbox.add_child(info_v)

		var top_name_row := HBoxContainer.new()
		top_name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_name_row.add_theme_constant_override("separation", 4)
		info_v.add_child(top_name_row)

		var shape_l := Label.new()
		shape_l.text = _get_player_shape_glyph(pid)
		var g_col: Color = pl.get("team_color", pl["color"]) if logic.team_mode == "2v2_camp" else pl["color"]
		UITheme.apply_label_style(shape_l, 10, g_col.lightened(0.28), true, 1)
		top_name_row.add_child(shape_l)

		var name_l := Label.new()
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_l.clip_text = true
		name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var team_prefix := ""
		if logic.team_mode_2v2:
			team_prefix = "A•" if int(pl.get("team_id", 0)) == 0 else "F•"
		var country_tag := str(pl.get("country", ""))
		if GameState.game_mode == "ranked" and country_tag != "" and pl["is_bot"]:
			name_l.text = "[%s] %s" % [country_tag, pl["name"]]
		else:
			name_l.text = team_prefix + str(pl["name"])
		UITheme.apply_label_style(name_l, 12, Color(0.95, 0.97, 1.0), true, 1)
		top_name_row.add_child(name_l)

		var goal_tag := Label.new()
		goal_tag.text = _get_goal_compass_badge(pl)
		UITheme.apply_label_style(goal_tag, 10, g_col.lightened(0.32), true, 1)
		top_name_row.add_child(goal_tag)

		var stats_h := HBoxContainer.new()
		stats_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stats_h.add_theme_constant_override("separation", 4)
		info_v.add_child(stats_h)

		var wi := TextureRect.new()
		wi.texture = wall_tex
		wi.custom_minimum_size = Vector2(14, 14)
		wi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		wi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		wi.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stats_h.add_child(wi)

		var wl := Label.new()
		wl.text = str(pl["walls_left"])
		UITheme.apply_label_style(wl, 12, Color.WHITE, true, 1)
		stats_h.add_child(wl)
		player_wall_labels.append(wl)

		var dl := Label.new()
		dl.text = "• 8c"
		UITheme.apply_label_style(dl, 12, Color(0.84, 0.89, 0.95), false, 1)
		stats_h.add_child(dl)
		player_dist_labels.append(dl)

		var sl := Label.new()
		sl.text = ""
		UITheme.apply_label_style(sl, 10, Color(0.80, 0.68, 0.98), false, 1)
		stats_h.add_child(sl)
		player_status_labels.append(sl)

		# Sleek thin Distance-to-Goal progress bar
		var dbar := ProgressBar.new()
		dbar.min_value = 0.0
		dbar.max_value = 8.0
		dbar.value = 0.0
		dbar.show_percentage = false
		dbar.custom_minimum_size = Vector2(0, 4)
		dbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bg_sb := StyleBoxFlat.new()
		bg_sb.bg_color = Color(0.07, 0.09, 0.13, 0.88)
		bg_sb.set_corner_radius_all(2)
		var fill_sb := StyleBoxFlat.new()
		fill_sb.bg_color = (pl.get("team_color", pl["accent"]) as Color).lightened(0.16) if logic.team_mode == "2v2_camp" else pl["accent"]
		fill_sb.set_corner_radius_all(2)
		dbar.add_theme_stylebox_override("background", bg_sb)
		dbar.add_theme_stylebox_override("fill", fill_sb)
		info_v.add_child(dbar)
		player_dist_bars.append(dbar)

		# Compact Bottom-Rim Active Turn Badge ("TON TOUR" / "EN TOUR", matching Image 3!)
		var t_badge := PanelContainer.new()
		t_badge.visible = false
		t_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t_badge.custom_minimum_size = Vector2(78, 16)
		t_badge.position = Vector2(55, 48)
		var tb_sb := StyleBoxFlat.new()
		tb_sb.bg_color = av_col.darkened(0.10)
		tb_sb.border_color = av_col.lightened(0.32)
		tb_sb.set_border_width_all(1)
		tb_sb.set_corner_radius_all(8)
		tb_sb.content_margin_left = 8
		tb_sb.content_margin_right = 8
		tb_sb.content_margin_top = 1
		tb_sb.content_margin_bottom = 1
		t_badge.add_theme_stylebox_override("panel", tb_sb)
		slot_wrap.add_child(t_badge)
		_player_turn_badges.append(t_badge)

		var tb_lbl := Label.new()
		tb_lbl.text = "TON TOUR"
		tb_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tb_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UITheme.apply_label_style(tb_lbl, 9, Color.WHITE, true, 1)
		t_badge.add_child(tb_lbl)
		_player_turn_badge_lbls.append(tb_lbl)

func _update_hud() -> void:
	if logic.players.is_empty():
		return
	var cur := logic.players[current_player_id]
	var is_human: bool = _is_current_turn_local_human()
	turn_label.text = Localization.tf("hud_turn", [str(cur["name"]).to_upper()], "TOUR DE %s").to_upper()
	turn_label.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	_update_timer_ui()

	for i in range(logic.players.size()):
		var pl := logic.players[i]
		var is_fin := bool(pl.get("finished", false))
		var fin_rank := int(pl.get("finish_rank", 0))
		player_wall_labels[i].text = str(pl["walls_left"])
		if is_fin:
			var medal := "🥇" if fin_rank == 1 else ("🥈" if fin_rank == 2 else ("🥉" if fin_rank == 3 else "🏁"))
			player_status_labels[i].text = "%s %s" % [medal, _format_rank_label(fin_rank)]
			player_status_labels[i].add_theme_color_override("font_color", Color(1.0, 0.90, 0.34) if fin_rank == 1 else Color(0.78, 0.94, 1.0))
			if i < player_dist_bars.size():
				player_dist_bars[i].value = 8.0
			if i < player_dist_labels.size():
				player_dist_labels[i].text = "• Arrivé"
				player_dist_labels[i].add_theme_color_override("font_color", Color(0.48, 0.96, 0.68))
		else:
			var st_turns: int = int(pl.get("stealth_turns", 0))
			var hidden_from_me := logic.is_player_hidden_from(i, _get_stealth_viewer_id())
			if hidden_from_me:
				player_status_labels[i].text = "💨 Furtif"
				player_status_labels[i].add_theme_color_override("font_color", Color(0.84, 0.66, 1.0))
				if i < player_dist_labels.size():
					player_dist_labels[i].text = "• ?c"
					player_dist_labels[i].add_theme_color_override("font_color", Color(0.80, 0.68, 0.98))
			else:
				var fr_turns: int = int(pl.get("frozen_turns", 0))
				if fr_turns > 0:
					player_status_labels[i].text = "❄️ Gelé"
					player_status_labels[i].add_theme_color_override("font_color", Color(0.50, 0.94, 1.0))
				elif st_turns > 0:
					player_status_labels[i].text = "💨 (%d)" % st_turns
					player_status_labels[i].add_theme_color_override("font_color", Color(0.80, 0.68, 0.98))
				elif bool(pl.get("is_bot", false)) and diplomacy != null and diplomacy.is_in_coalition(i):
					player_status_labels[i].text = "👑 3v1 CHASSE" if diplomacy.coalition_is_royal_hunt else "🤝 PACTE"
					player_status_labels[i].add_theme_color_override("font_color", Color(1.0, 0.82, 0.24) if diplomacy.coalition_is_royal_hunt else Color(1.0, 0.42, 0.78))
				elif bool(pl.get("is_bot", false)) and diplomacy != null and bool(diplomacy.get_bot_profile(i).get("revealed", false)):
					var bp := diplomacy.get_bot_profile(i)
					player_status_labels[i].text = "%s %s" % [str(bp.get("icon", "")), str(bp.get("label", ""))]
					player_status_labels[i].add_theme_color_override("font_color", bp.get("color", Color(0.85, 0.88, 1.0)))
				else:
					player_status_labels[i].text = ""
					player_status_labels[i].add_theme_color_override("font_color", Color(0.80, 0.68, 0.98))

				var dist := logic.shortest_distance_to_goal(i)
				if dist < 0:
					dist = 8
				var progress := clampf(8.0 - float(dist), 0.0, 8.0)
				if i < player_dist_bars.size():
					player_dist_bars[i].value = progress
				if i < player_dist_labels.size():
					if dist <= 2:
						player_dist_labels[i].text = "• %dc !" % dist
						player_dist_labels[i].add_theme_color_override("font_color", Color(1.0, 0.52, 0.36))
					else:
						player_dist_labels[i].text = "• %dc" % dist
						player_dist_labels[i].add_theme_color_override("font_color", Color(0.86, 0.90, 0.96))

		var is_active := (i == current_player_id and not is_fin)
		var card_col: Color = pl.get("team_color", pl["color"]) if logic.team_mode == "2v2_camp" else pl["color"]
		var card_acc: Color = card_col.lightened(0.24) if logic.team_mode == "2v2_camp" else pl["accent"]
		if is_active:
			var act_bg := Color(0.17, 0.21, 0.27, 0.93).lerp(card_col.darkened(0.42), 0.34)
			var act_glow := Color(card_acc.r, card_acc.g, card_acc.b, 0.54)
			player_cards[i].add_theme_stylebox_override("panel", _make_slate_panel_style(
				act_bg, card_acc, 13, 2, 9, 5, act_glow, 11
			))
		elif is_fin and fin_rank == 1:
			player_cards[i].add_theme_stylebox_override("panel", _make_slate_panel_style(
				Color(0.18, 0.21, 0.24, 0.90), Color(0.96, 0.80, 0.34, 0.88), 13, 2, 9, 5
			))
		else:
			player_cards[i].add_theme_stylebox_override("panel", _make_slate_panel_style(
				Color(0.14, 0.18, 0.23, 0.88), Color(0.36, 0.42, 0.50, 0.72), 13, 1, 9, 5
			))

		if i < _player_turn_badges.size():
			_player_turn_badges[i].visible = is_active
			if is_active and i < _player_turn_badge_lbls.size():
				_player_turn_badge_lbls[i].text = "TON TOUR" if is_human else "EN TOUR"

	var own_walls := logic.get_player_walls(current_player_id)
	var can_retrieve: bool = (int(cur["walls_left"]) <= 0 and not own_walls.is_empty())

	btn_move_mode.disabled = not is_human
	var wall_title: String
	if int(cur["walls_left"]) > 0:
		btn_wall_mode.disabled = not is_human
		wall_title = Localization.tf("hud_wall", [cur["walls_left"]], "MUR (%d)")
	elif can_retrieve:
		btn_wall_mode.disabled = not is_human
		wall_title = Localization.t("hud_wall_retrieve", "RETIRER")
	else:
		btn_wall_mode.disabled = true
		wall_title = Localization.tf("hud_wall", [0], "MUR (0)")

	var in_wall_mode := ((action_mode == ActionMode.WALL or action_mode == ActionMode.POWER_LASER_WALL) and is_human)
	btn_wall_orient.visible = in_wall_mode
	btn_wall_orient.disabled = not in_wall_mode
	btn_wall_orient.text = "↻ " + Localization.tf("hud_rotate", ["H" if wall_horizontal else "V"], "Pivoter (%s)")
	btn_wall_confirm.visible = in_wall_mode and selected_wall_key != Vector2i(-1, -1)
	btn_wall_confirm.disabled = not (in_wall_mode and selected_wall_key != Vector2i(-1, -1) and hovered_wall_valid)
	btn_wall_confirm.text = Localization.t("hud_place_laser", "⚡ Poser") if action_mode == ActionMode.POWER_LASER_WALL else Localization.t("hud_place", "✓ Poser")
	if not in_wall_mode:
		_hide_wall_tactic_pill()
	if btn_mode_cancel != null:
		btn_mode_cancel.visible = is_human and action_mode != ActionMode.MOVE

	_configure_tactical_card_btn(
		btn_move_mode,
		Localization.t("hud_move", "BOUGER"),
		"Q",
		_get_tactical_move_icon(),
		action_mode == ActionMode.MOVE,
		Color(1.0, 0.90, 0.60)
	)
	_configure_tactical_card_btn(
		btn_wall_mode,
		wall_title,
		"E",
		_get_tactical_wall_icon(),
		action_mode == ActionMode.WALL or action_mode == ActionMode.WALL_REMOVE,
		Color(1.0, 0.88, 0.54)
	)

	# Rebuild Held Power Tactical Cards (In online matches, ALWAYS display local player's own powers!)
	for c in power_slots_box.get_children():
		c.queue_free()

	var is_online_m := (OnlineMultiplayer != null and OnlineMultiplayer.is_online_match)
	var hand_owner_idx := OnlineMultiplayer.local_slot_index if is_online_m else current_player_id
	var hand_pl := logic.players[hand_owner_idx] if (hand_owner_idx >= 0 and hand_owner_idx < logic.players.size()) else cur
	var powers: Array = hand_pl["powers"]
	if powers.is_empty():
		power_slots_box.visible = false
	else:
		power_slots_box.visible = true
		var key_labels: Array[String] = ["R", "F", "3"]
		for idx in range(powers.size()):
			var pid: String = powers[idx]
			var pinfo := GameState.get_power_info(pid)
			var pb := Button.new()
			pb.disabled = not is_human
			pb.tooltip_text = pinfo.get("desc", "")
			var icon_path: String = pinfo.get("icon", "")
			var icon_tex := GameState.get_cached_texture(icon_path)
			var is_sel := (idx == active_power_index and action_mode in [ActionMode.POWER_TILE, ActionMode.POWER_WALL, ActionMode.POWER_RIVAL, ActionMode.POWER_LASER_WALL])
			var kcap := key_labels[mini(idx, key_labels.size() - 1)]
			_configure_tactical_card_btn(
				pb,
				str(pinfo.get("short_name", pid)),
				kcap,
				icon_tex,
				is_sel,
				Color(1.0, 0.88, 0.56)
			)
			pb.pressed.connect(_on_power_slot_clicked.bind(idx))
			power_slots_box.add_child(pb)

func _update_timer_ui() -> void:
	var sec := int(ceilf(turn_timer))
	timer_label.text = "%ds" % sec
	timer_bar.value = turn_timer
	if sec <= 3:
		timer_label.add_theme_color_override("font_color", Color(1.0, 0.42, 0.36))
	elif sec <= 5:
		timer_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.38))
	else:
		timer_label.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))

func _set_action_mode(new_mode: ActionMode) -> void:
	if is_busy or match_over:
		return
	if not _is_current_turn_local_human():
		return
	var cur := logic.players[current_player_id]
	if new_mode == ActionMode.WALL and int(cur["walls_left"]) <= 0:
		if not logic.get_player_walls(current_player_id).is_empty():
			new_mode = ActionMode.WALL_REMOVE
		else:
			_show_action_hint("Tu n'as plus de murs en réserve !", Color(1.0, 0.40, 0.30))
			return
	if new_mode == ActionMode.WALL_REMOVE and logic.get_player_walls(current_player_id).is_empty():
		_show_action_hint("Tu n'as aucun mur sur le plateau à récupérer !", Color(1.0, 0.50, 0.26))
		return
	AudioManager.play_sfx("click")
	action_mode = new_mode
	active_power_index = -1
	active_power_id = ""
	selected_wall_key = Vector2i(-1, -1)
	_mouse_hovered_wall = false
	wall_preview_node.visible = false
	_update_hud()
	_refresh_highlights()

func _toggle_wall_orientation() -> void:
	AudioManager.play_sfx("click")
	wall_horizontal = not wall_horizontal
	if action_mode != ActionMode.WALL and action_mode != ActionMode.POWER_LASER_WALL and logic.players[current_player_id]["walls_left"] > 0:
		action_mode = ActionMode.WALL
	if selected_wall_key != Vector2i(-1, -1):
		_show_wall_preview_at_key(selected_wall_key.x, selected_wall_key.y)
	elif hovered_wall_key != Vector2i(-1, -1):
		_show_wall_preview_at_key(hovered_wall_key.x, hovered_wall_key.y)
	_update_hud()
	_refresh_highlights()

func _on_power_slot_clicked(idx: int) -> void:
	if is_busy or match_over:
		return
	if not _is_current_turn_local_human():
		return
	var cur := logic.players[current_player_id]
	if idx < 0 or idx >= cur["powers"].size():
		return
	var pid: String = cur["powers"][idx]
	var pinfo := GameState.get_power_info(pid)
	var target_mode: String = str(pinfo.get("target", "instant"))
	AudioManager.play_sfx("click")

	# Clicking the already-armed targeted power toggles cleanly back to normal Move mode
	if action_mode in [ActionMode.POWER_TILE, ActionMode.POWER_WALL, ActionMode.POWER_LASER_WALL, ActionMode.POWER_RIVAL] and active_power_index == idx:
		_set_action_mode(ActionMode.MOVE)
		return

	if target_mode == "instant":
		is_busy = true
		_clear_highlights()
		if OnlineMultiplayer != null and OnlineMultiplayer.is_online_match and not _executing_remote:
			OnlineMultiplayer.submit_match_action({"type": "power_ninja", "actor_slot": current_player_id, "power_index": idx})
		await _execute_power_ninja(current_player_id, idx)
		is_busy = false
		if not match_over:
			_advance_to_next_player()
	elif target_mode == "tile" or target_mode == "teleport":
		if pid == "teleport":
			var tp_cands := logic.get_valid_teleport_tiles(current_player_id, 3)
			if tp_cands.is_empty():
				_show_action_hint("Aucune case libre à 3 cases autour de toi !", Color(1.0, 0.56, 0.24))
				return
		active_power_index = idx
		active_power_id = pid
		action_mode = ActionMode.POWER_TILE
		selected_wall_key = Vector2i(-1, -1)
		wall_preview_node.visible = false
		if pid == "teleport":
			_show_action_hint("⚡ Téléportation : choisis une case libre (3 cases max Haut/Bas/Gauche/Droite, traverse les murs) !", Color(0.20, 0.96, 1.0))
		elif pid == "hole":
			_show_action_hint("🕳️ Trou Piège : clique sur une case libre OU sous un cadeau (?) — renvoie le rival au départ !", Color(0.98, 0.44, 0.16))
		elif pid == "banana" or pid == "blackhole":
			_show_action_hint("Astuce : clique sur une case libre OU directement SOUS un cadeau (?) pour le piéger !", Color(1.0, 0.88, 0.22))
		elif pid == "turret":
			_show_action_hint("Choisis une case libre où déployer ta Mitrailleuse !", Color(0.18, 0.94, 0.88))
		elif pid == "dynamite":
			_show_action_hint("Choisis la case centrale à faire exploser à la Dynamite (repousse de 3 cases) !", Color(1.0, 0.38, 0.18))
		_update_hud()
		_refresh_highlights()
	elif target_mode == "wall":
		var adj := logic.get_adjacent_walls(cur["pos"], false)
		if adj.is_empty():
			var all_adj := logic.get_adjacent_walls(cur["pos"], true)
			if not all_adj.is_empty():
				_show_action_hint("Mur Laser indestructible au Marteau ! Utilise une Dynamite.", Color(0.22, 0.94, 1.0))
			else:
				_show_action_hint("Place-toi à côté d'un mur classique pour utiliser le Marteau !", Color(1.0, 0.52, 0.20))
			return
		active_power_index = idx
		active_power_id = pid
		action_mode = ActionMode.POWER_WALL
		selected_wall_key = Vector2i(-1, -1)
		wall_preview_node.visible = false
		_show_action_hint("Clique sur un mur orange adjacent pour le fracasser !", Color(1.0, 0.54, 0.16))
		_update_hud()
		_refresh_highlights()
	elif target_mode == "laser_wall":
		active_power_index = idx
		active_power_id = pid
		action_mode = ActionMode.POWER_LASER_WALL
		selected_wall_key = Vector2i(-1, -1)
		wall_preview_node.visible = false
		_show_action_hint("⚡ Choisis où poser ton Mur Laser gratuit (indestructible 3 tours) !", Color(0.14, 0.94, 1.0))
		_update_hud()
		_refresh_highlights()
	elif target_mode == "rival":
		var any_valid := false
		for other in logic.players:
			var oid: int = int(other["id"])
			if oid != current_player_id:
				var ok_t: bool = bool(logic.can_target_rival_weapon(current_player_id, oid)["ok"]) if (pid == "snowball" or pid == "pistol") else bool(logic.can_swap_with_rival(current_player_id, oid)["ok"])
				if ok_t:
					any_valid = true
					break
		if not any_valid:
			var empty_msg := "Aucun rival visible à viser !" if (pid == "snowball" or pid == "pistol") else "Aucun rival échangeable (les joueurs à 1 case de la victoire sont protégés) !"
			_show_action_hint(empty_msg, Color(1.0, 0.74, 0.24))
			return
		active_power_index = idx
		active_power_id = pid
		action_mode = ActionMode.POWER_RIVAL
		selected_wall_key = Vector2i(-1, -1)
		wall_preview_node.visible = false
		if pid == "snowball":
			_show_action_hint("❄️ Boule de Neige : clique sur un rival pour le geler 1 tour !", Color(0.46, 0.94, 1.0))
		elif pid == "pistol":
			_show_action_hint("🔫 Pistolet Choc : clique sur un rival pour le repousser de 3 cases !", Color(1.0, 0.46, 0.18))
		else:
			_show_action_hint("Clique sur un rival en surbrillance pour échanger vos positions !", Color(0.24, 0.94, 1.0))
		_update_hud()
		_refresh_highlights()

func _on_emote_chosen(em_text: String, expr: String) -> void:
	emotes_popup.visible = false
	var speaker_id := current_player_id
	if OnlineMultiplayer != null and OnlineMultiplayer.is_online_match:
		speaker_id = OnlineMultiplayer.local_slot_index
		OnlineMultiplayer.submit_emote(em_text, expr)
	elif logic.players[speaker_id]["is_bot"]:
		speaker_id = 0
	if pawn_nodes.has(speaker_id):
		pawn_nodes[speaker_id].play_emote_reaction(expr)
	dialogue_director.propose_player_emote(speaker_id, em_text, expr, logic.players)

# ==============================================================================
# ONLINE MULTIPLAYER SYNC HANDLERS (SUPABASE REALTIME + LAN WEBSOCKET)
# ==============================================================================

func _is_current_turn_local_human() -> bool:
	if logic == null or logic.players.is_empty():
		return false
	if current_player_id < 0 or current_player_id >= logic.players.size():
		return false
	var cur := logic.players[current_player_id]
	if bool(cur.get("is_bot", false)) or bool(cur.get("finished", false)):
		return false
	if OnlineMultiplayer != null and OnlineMultiplayer.is_online_match:
		return current_player_id == OnlineMultiplayer.local_slot_index
	return true

func _update_online_badge() -> void:
	if _online_badge_panel == null or _online_badge_lbl == null:
		return
	if OnlineMultiplayer == null or not OnlineMultiplayer.is_online_match:
		_online_badge_panel.visible = false
		return
	_online_badge_panel.visible = true
	_online_badge_lbl.text = "%s • %s" % [OnlineMultiplayer.get_connection_badge_text(), OnlineMultiplayer.room_code]

func _on_online_conn_changed(_st: int, _lbl: String) -> void:
	_update_online_badge()

func _on_online_remote_emote(slot_index: int, text: String, expr: String) -> void:
	if slot_index < 0 or slot_index >= logic.players.size():
		return
	if pawn_nodes.has(slot_index) and _is_pawn_visible_to_viewer(slot_index):
		pawn_nodes[slot_index].play_emote_reaction(expr)
	dialogue_director.propose_player_emote(slot_index, text, expr, logic.players)

func _on_online_slot_conn_changed(slot_index: int, connected: bool, grace_sec: int) -> void:
	if slot_index < 0 or slot_index >= logic.players.size():
		return
	var pname := str(logic.players[slot_index]["name"])
	if connected:
		dialogue_director.propose_direct_line(slot_index, "Me revoilà !", "happy", "Reconnecté", Color(0.32, 0.96, 0.62), DialogueDirector.Priority.P2_IMPORTANT, logic.players, false)
	elif grace_sec == int(OnlineMultiplayer.DISCONNECT_GRACE_SEC):
		dialogue_director.propose_direct_line(slot_index, "%s déconnecté (%ds)..." % [pname, grace_sec], "surprised", "Réseau", Color(1.0, 0.78, 0.24), DialogueDirector.Priority.P2_IMPORTANT, logic.players, false)

func _on_online_slot_takeover(slot_index: int, _pseudo: String) -> void:
	if slot_index < 0 or slot_index >= logic.players.size():
		return
	logic.players[slot_index]["is_bot"] = true
	_rebuild_player_cards()
	_update_hud()
	if current_player_id == slot_index and not is_busy and not match_over:
		if OnlineMultiplayer.is_host:
			_run_bot_turn()

func _on_online_remote_action(action: Dictionary) -> void:
	if match_over or not is_inside_tree():
		return
	_remote_action_queue.append(action)
	_drain_remote_action_queue()

func _on_online_authoritative_resync(board_state: Dictionary, server_turn: int) -> void:
	if match_over or not is_inside_tree() or logic == null or board_state.is_empty():
		return
	var srv_players: Variant = board_state.get("players", [])
	if srv_players is Array:
		for p_v in (srv_players as Array):
			if not (p_v is Dictionary):
				continue
			var sp: Dictionary = p_v
			var seat := int(sp.get("seat", -1))
			if seat < 0 or seat >= logic.players.size():
				continue
			var lp: Dictionary = logic.players[seat]
			lp["walls_left"] = int(sp.get("walls_left", lp["walls_left"]))
			lp["finished"] = bool(sp.get("finished", lp.get("finished", false)))
			lp["finish_rank"] = int(sp.get("finish_rank", lp.get("finish_rank", 0)))
			var st_turns := int(sp.get("stealth_turns", 0))
			lp["stealth_turns"] = st_turns
			if not bool(lp["finished"]) and (st_turns == 0 or seat == OnlineMultiplayer.local_slot_index):
				var sx := int(sp.get("x", lp["pos"].x))
				var sy := int(sp.get("y", lp["pos"].y))
				if sx >= 0 and sx < BoardLogic.GRID_SIZE and sy >= 0 and sy < BoardLogic.GRID_SIZE:
					var new_p := Vector2i(sx, sy)
					lp["pos"] = new_p
					if pawn_nodes.has(seat) and is_instance_valid(pawn_nodes[seat]):
						pawn_nodes[seat].position = grid_to_world_seated(new_p)
	if not is_busy and server_turn >= 0 and server_turn < logic.players.size() and server_turn != current_player_id:
		_begin_turn(server_turn)
	else:
		_sync_stealth_visibility()
		_update_hud()

func _drain_remote_action_queue() -> void:
	if is_busy or match_over or _executing_remote or _remote_action_queue.is_empty():
		return
	var act: Dictionary = _remote_action_queue.pop_front()
	_apply_remote_action(act)

func _apply_remote_action(act: Dictionary) -> void:
	if match_over or not is_inside_tree():
		return
	var actor: int = int(act.get("actor_slot", current_player_id))
	var atype: String = str(act.get("type", ""))
	if actor < 0 or actor >= logic.players.size():
		return

	# Special out-of-turn ambush reveal when a visible player stepped onto a hidden local ninja!
	if atype == "stealth_reveal" and bool(act.get("unmasked", false)) and act.has("pos"):
		var pos_arr: Array = act["pos"]
		if pos_arr.size() >= 2:
			logic.players[actor]["pos"] = Vector2i(int(pos_arr[0]), int(pos_arr[1]))
			_reveal_stealth_pawn(actor, true)
		_drain_remote_action_queue()
		return

	_executing_remote = true
	is_busy = true
	_clear_highlights()
	var advance_turn := true

	match atype:
		"move":
			var t_arr: Array = act.get("target", [])
			if t_arr.size() >= 2:
				var tgt := Vector2i(int(t_arr[0]), int(t_arr[1]))
				# Check if remote visible player just stepped onto OUR locally-hidden stealthed ninja!
				var my_slot := OnlineMultiplayer.local_slot_index
				if my_slot != actor and my_slot >= 0 and my_slot < logic.players.size():
					var my_pl := logic.players[my_slot]
					if int(my_pl.get("stealth_turns", 0)) > 0 and my_pl["pos"] == tgt:
						OnlineMultiplayer.submit_match_action({
							"type": "stealth_reveal",
							"actor_slot": my_slot,
							"pos": [tgt.x, tgt.y],
							"unmasked": true,
						})
				await _execute_move(actor, tgt)
		"stealth_move":
			# Remote ninja moved in total secrecy — ZERO coordinates received!
			var pl := logic.players[actor]
			pl["stealth_turns"] = maxi(1, int(act.get("remaining_turns", int(pl.get("stealth_turns", 1)) - 1)))
			var gt: Array = act.get("gift_tile", [])
			if gt.size() >= 2:
				var gpos := Vector2i(int(gt[0]), int(gt[1]))
				if logic.gifts.has(gpos):
					var preset_p: String = str(logic.gifts[gpos])
					logic.gifts.erase(gpos)
					_sync_gift_visuals()
					var np := preset_p if preset_p != "" else logic.pick_random_power_id(GameState.POWER_KEYS)
					if (pl["powers"] as Array).size() < GameState.MAX_POWERS_HELD:
						pl["powers"].append(np)
					else:
						pl["powers"][0] = np
			_sync_stealth_visibility()
			_update_hud()
			await _gameplay_timer(0.24).timeout
		"stealth_reveal":
			var pl := logic.players[actor]
			var fp: Array = act.get("from_pos", [])
			if fp.size() >= 2:
				pl["pos"] = Vector2i(int(fp[0]), int(fp[1]))
			var tp: Array = act.get("target", [])
			if tp.size() >= 2:
				pl["stealth_turns"] = mini(1, int(pl.get("stealth_turns", 1)))
				await _execute_move(actor, Vector2i(int(tp[0]), int(tp[1])))
			else:
				_reveal_stealth_pawn(actor, false)
		"wall":
			await _execute_wall_placement(actor, int(act.get("wx", 0)), int(act.get("wy", 0)), bool(act.get("horizontal", true)))
		"laser_wall":
			await _execute_power_laser_wall(actor, int(act.get("power_index", 0)), int(act.get("wx", 0)), int(act.get("wy", 0)), bool(act.get("horizontal", true)))
		"retrieve_wall":
			await _execute_wall_retrieve(actor, {"key": Vector2i(int(act.get("wx", 0)), int(act.get("wy", 0))), "horizontal": bool(act.get("horizontal", true))})
		"power_ninja":
			await _execute_power_ninja(actor, int(act.get("power_index", 0)))
		"power_trap":
			var tt: Array = act.get("tile", [4, 4])
			await _execute_power_trap(actor, int(act.get("power_index", 0)), str(act.get("trap_type", "banana")), Vector2i(int(tt[0]), int(tt[1])))
		"power_turret":
			var tt2: Array = act.get("tile", [4, 4])
			await _execute_power_turret(actor, int(act.get("power_index", 0)), Vector2i(int(tt2[0]), int(tt2[1])))
		"power_dynamite":
			var tt3: Array = act.get("tile", [4, 4])
			await _execute_power_dynamite(actor, int(act.get("power_index", 0)), Vector2i(int(tt3[0]), int(tt3[1])))
		"power_hammer":
			var hk := Vector2i(int(act.get("wx", 0)), int(act.get("wy", 0)))
			var h_bool := bool(act.get("horizontal", true))
			var owner_id: int = int(logic.h_walls.get(hk, -1)) if h_bool else int(logic.v_walls.get(hk, -1))
			await _execute_power_hammer(actor, int(act.get("power_index", 0)), {"key": hk, "horizontal": h_bool, "owner": owner_id})
		"power_swap":
			await _execute_power_swap(actor, int(act.get("power_index", 0)), int(act.get("rival_id", 0)))
		"power_snowball":
			await _execute_power_snowball(actor, int(act.get("power_index", 0)), int(act.get("rival_id", 0)))
		"power_pistol":
			await _execute_power_pistol(actor, int(act.get("power_index", 0)), int(act.get("rival_id", 0)))
		"power_teleport":
			var ttp: Array = act.get("tile", [4, 4])
			await _execute_power_teleport(actor, int(act.get("power_index", 0)), Vector2i(int(ttp[0]), int(ttp[1])))
		_:
			advance_turn = false

	is_busy = false
	_executing_remote = false
	if not match_over and is_inside_tree():
		if advance_turn:
			_advance_to_next_player()
		elif not _remote_action_queue.is_empty():
			_drain_remote_action_queue()

func _spawn_emote_bubble(player_id: int, text: String, expr: String = "happy") -> void:
	var is_vic := (text == "VICTOIRE !")
	var tag := "Victoire" if is_vic else "Arène"
	var col := Color(1.0, 0.88, 0.22) if is_vic else Color(0.84, 0.78, 1.0)
	var prio := DialogueDirector.Priority.P1_CRITICAL if is_vic else DialogueDirector.Priority.P3_FUN
	dialogue_director.propose_direct_line(player_id, text, expr, tag, col, prio, logic.players, is_vic)

func _on_director_bubble_requested(entry: Dictionary) -> void:
	var pid: int = int(entry.get("player_id", -1))
	if pid < 0 or pid >= logic.players.size():
		return
	# Never reveal an invisible stealthed rival's live 3D position with a floating speech bubble!
	if not _is_pawn_visible_to_viewer(pid):
		var etag: String = str(entry.get("tag", ""))
		if etag != "Furtif":
			return
	speaking_player_id = pid
	var pl := logic.players[pid]
	var expr: String = str(entry.get("expr", "happy"))
	var tag_col: Color = entry.get("tag_color", Color(0.84, 0.78, 1.0))
	var prio: int = int(entry.get("priority", DialogueDirector.Priority.P3_FUN))

	# Synchronized 3D Spatial gibberish voice positioned right at the speaking hero's 3D head!
	if bool(entry.get("play_voice", true)):
		var spk_w: Vector3 = (pawn_nodes[pid] as Node3D).global_position if pawn_nodes.has(pid) else Vector3.INF
		AudioManager.play_gibberish(pl["char_id"], expr, spk_w)

	# Synchronized 3D pawn facial acting + talking lip-sync + expressive camera glance!
	if pawn_nodes.has(pid):
		var cam_pos := camera.global_position if camera != null else Vector3(0, 18.2, 13.4)
		pawn_nodes[pid].start_talking(expr, 2.5, cam_pos)
		var anim_act: String = str(entry.get("anim_action", ""))
		if anim_act == "taunt":
			pawn_nodes[pid].animate_taunt(entry.get("anim_target_world", Vector3.ZERO))
		elif anim_act == "angry_steam":
			pawn_nodes[pid].animate_angry_steam()
		elif anim_act == "pout":
			pawn_nodes[pid].animate_pout()
		elif anim_act == "cry":
			pawn_nodes[pid].animate_cry()
		elif anim_act == "laugh":
			pawn_nodes[pid].animate_laugh()
		elif anim_act == "panic":
			pawn_nodes[pid].animate_panic_burst()

	# Show expressive comic Speech Bubble with LIVE 3D TALKING FACE-CAM PORTRAIT above the speaker!
	if speech_bubble != null:
		var pl_col: Color = pl["color"]
		var border_col: Color = tag_col if prio <= DialogueDirector.Priority.P1_CRITICAL else pl_col
		var pl_cos: Dictionary = pl.get("cosmetics", {})
		if pl_cos.is_empty() and pawn_nodes.has(pid):
			pl_cos = pawn_nodes[pid].equipped_cosmetics
		speech_bubble.show_message(
			str(pl["name"]),
			pl_col,
			str(entry.get("tag", "Réaction")),
			tag_col,
			str(entry.get("text", "")),
			border_col,
			dialogue_director.get_pending_count(),
			str(pl["char_id"]),
			expr,
			"",
			pl_cos
		)
		_position_speech_bubble()

func _on_director_bubble_ended() -> void:
	if speaking_player_id >= 0 and pawn_nodes.has(speaking_player_id):
		pawn_nodes[speaking_player_id].stop_talking()
	speaking_player_id = -1
	if speech_bubble != null:
		speech_bubble.hide_bubble()

func _on_director_silent_reaction(player_id: int, expr: String, anim_action: String, anim_target_world: Vector3) -> void:
	# Pure visual expression/animation reaction — NO text bubble and NO voice!
	if not pawn_nodes.has(player_id):
		return
	if anim_action == "taunt":
		pawn_nodes[player_id].animate_taunt(anim_target_world)
	elif anim_action == "angry_steam":
		pawn_nodes[player_id].animate_angry_steam()
	elif anim_action == "pout":
		pawn_nodes[player_id].animate_pout()
	elif anim_action == "cry":
		pawn_nodes[player_id].animate_cry()
	elif anim_action == "laugh":
		pawn_nodes[player_id].animate_laugh()
	elif anim_action == "panic":
		pawn_nodes[player_id].animate_panic_burst()
	else:
		pawn_nodes[player_id].set_expression(expr, 2.2)

func _position_speech_bubble() -> void:
	if speech_bubble == null or speaking_player_id < 0 or not pawn_nodes.has(speaking_player_id):
		return
	var vp_size := get_viewport().get_visible_rect().size
	var bob := sin(anim_time * 5.0) * 0.03
	var anchor_pos: Vector3 = pawn_nodes[speaking_player_id].global_position
	if not _is_pawn_visible_to_viewer(speaking_player_id) and speaking_player_id < logic.players.size():
		# Anchor above last-known smoke cloud position so speech bubble NEVER leaks a hidden ninja's secret location!
		var local_smoke := grid_to_world(logic.players[speaking_player_id].get("stealth_last_known_pos", Vector2i(4, 4)))
		anchor_pos = board_root.to_global(local_smoke) if board_root != null else local_smoke
	var wpos: Vector3 = anchor_pos + Vector3(0, 1.42 + bob, 0)
	var head_screen := camera.unproject_position(wpos)
	speech_bubble.update_head_anchor(head_screen, vp_size)

func _update_dialogue_system(delta: float) -> void:
	if dialogue_director == null or logic == null or logic.players.is_empty():
		return

	# Automatic Concentration (focus_mode) detection when the human player is actively planning/aiming
	var is_human_thinking := (
		not match_over
		and not is_busy
		and not get_tree().paused
		and current_player_id >= 0
		and current_player_id < logic.players.size()
		and not bool(logic.players[current_player_id]["is_bot"])
	)
	if is_human_thinking:
		_human_turn_elapsed += delta
		var is_aiming_tactical := action_mode in [
			ActionMode.WALL,
			ActionMode.WALL_REMOVE,
			ActionMode.POWER_TILE,
			ActionMode.POWER_WALL,
			ActionMode.POWER_RIVAL,
		]
		dialogue_director.set_focus_mode(is_aiming_tactical or _human_turn_elapsed >= 2.5)
	else:
		_human_turn_elapsed = 0.0
		dialogue_director.set_focus_mode(false)

	# Strictly NO spontaneous random banter — only real gameplay events!
	dialogue_director.tick(delta, logic.players, _build_banter_context(), false)

	if dialogue_director.has_active_bubble() and speech_bubble != null:
		speech_bubble.set_progress(dialogue_director.get_active_progress())
		_position_speech_bubble()

func _show_action_hint(msg: String, border_col: Color = Color(0.96, 0.82, 0.44)) -> void:
	if _action_hint_panel == null or _action_hint_lbl == null:
		return
	_action_hint_lbl.text = msg
	_action_hint_panel.add_theme_stylebox_override("panel", _make_slate_panel_style(
		Color(0.12, 0.16, 0.22, 0.95), border_col, 12, 2, 16, 7
	))
	_action_hint_panel.visible = true
	_action_hint_panel.modulate.a = 1.0
	if _action_hint_tween != null and _action_hint_tween.is_valid():
		_action_hint_tween.kill()
	_action_hint_tween = create_tween()
	_action_hint_tween.tween_interval(2.4)
	_action_hint_tween.tween_property(_action_hint_panel, "modulate:a", 0.0, 0.32)
	_action_hint_tween.tween_callback(func():
		if _action_hint_panel != null:
			_action_hint_panel.visible = false
	)

func _get_local_human_count() -> int:
	if OnlineMultiplayer != null and OnlineMultiplayer.is_online_match:
		return 1
	var n := 0
	for pl in logic.players:
		if not bool(pl.get("is_bot", true)) and not bool(pl.get("finished", false)):
			n += 1
	return n

func _open_pass_privacy_curtain(pl: Dictionary) -> void:
	if _pass_privacy_panel == null:
		return
	_pass_privacy_active = true
	_pass_privacy_title.text = "🥷 PASSE L'APPAREIL À %s" % str(pl["name"]).to_upper()
	_pass_privacy_sub.text = "Fumigène Ninja actif (%d tour(s)) ! Seul %s doit regarder l'écran pour déplacer son pion invisible." % [
		int(pl.get("stealth_turns", 1)), str(pl["name"])
	]
	_pass_privacy_panel.visible = true

func _show_combo_callout(_title_txt: String, _sub_txt: String, _border_col: Color) -> void:
	# Commentary banners intentionally disabled — character speech bubbles ONLY!
	return

func _show_toast(_msg: String, _border_col: Color = Color(1.0, 0.82, 0.22)) -> void:
	# Commentary toast lines intentionally disabled — direct user feedback uses _show_action_hint!
	return

# ==============================================================================
# PAUSE MENU OVERLAY
# ==============================================================================

func _build_pause_menu() -> void:
	pause_layer = CanvasLayer.new()
	pause_layer.layer = 20
	pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(pause_layer)

	var esc_catcher := _PauseInputCatcher.new()
	esc_catcher.name = "PauseEscapeCatcher"
	esc_catcher.owner_arena = self
	pause_layer.add_child(esc_catcher)

	# --- PAUSE / SETTINGS OVERLAY ---
	pause_panel = Control.new()
	pause_panel.visible = false
	pause_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_panel.theme = UITheme.build_theme()
	pause_layer.add_child(pause_panel)

	var dimmer := ColorRect.new()
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0.03, 0.05, 0.09, 0.78)
	pause_panel.add_child(dimmer)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_panel.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(480, 0)
	card.add_theme_stylebox_override("panel", _make_slate_panel_style(
		Color(0.13, 0.17, 0.23, 0.97),
		Color(0.42, 0.50, 0.60, 0.88),
		22, 2, 28, 22
	))
	center.add_child(card)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 14)
	card.add_child(pv)

	_pause_header_holder = VBoxContainer.new()
	_pause_header_holder.add_theme_constant_override("separation", 4)
	pv.add_child(_pause_header_holder)
	_pause_header_holder.add_child(UITheme.make_banner_header("", "PAUSE", 32))
	_pause_status_lbl = Label.new()
	_pause_status_lbl.text = "Partie en pause — chrono, IA et animations figés"
	_pause_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_label_style(_pause_status_lbl, 13, Color(0.62, 0.90, 1.0), false, 2)
	_pause_header_holder.add_child(_pause_status_lbl)

	var resume_btn := Button.new()
	resume_btn.text = "REPRENDRE LA PARTIE"
	resume_btn.custom_minimum_size = Vector2(0, 56)
	UITheme.style_gold_button(resume_btn, 22, 28)
	resume_btn.pressed.connect(_toggle_pause)
	pv.add_child(resume_btn)

	# Global Sound ON/OFF Toggle
	var snd_row := HBoxContainer.new()
	snd_row.add_theme_constant_override("separation", 12)
	pv.add_child(snd_row)
	var snd_lbl := Label.new()
	snd_lbl.text = "Son"
	snd_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_label_style(snd_lbl, 17, Color.WHITE, false, 2)
	snd_row.add_child(snd_lbl)
	var snd_btn := Button.new()
	snd_btn.custom_minimum_size = Vector2(118, 38)
	UITheme.style_toggle_button(snd_btn, GameState.sound_enabled, "ON", "OFF", 16)
	snd_btn.pressed.connect(func():
		GameState.sound_enabled = not GameState.sound_enabled
		GameState.save_app_settings()
		UITheme.style_toggle_button(snd_btn, GameState.sound_enabled, "ON", "OFF", 16)
		AudioManager.play_sfx("click")
	)
	snd_row.add_child(snd_btn)

	# Music Slider
	var m_row := HBoxContainer.new()
	m_row.add_theme_constant_override("separation", 12)
	pv.add_child(m_row)
	var m_lbl := Label.new()
	m_lbl.text = "Musique"
	m_lbl.custom_minimum_size = Vector2(126, 0)
	UITheme.apply_label_style(m_lbl, 17, Color.WHITE, false, 2)
	m_row.add_child(m_lbl)
	var m_slider := HSlider.new()
	m_slider.min_value = 0.0
	m_slider.max_value = 1.0
	m_slider.step = 0.05
	m_slider.value = GameState.music_volume
	m_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m_slider.value_changed.connect(func(v: float):
		GameState.music_volume = v
		GameState.save_app_settings()
	)
	m_row.add_child(m_slider)

	# SFX Slider
	var s_row := HBoxContainer.new()
	s_row.add_theme_constant_override("separation", 12)
	pv.add_child(s_row)
	var s_lbl := Label.new()
	s_lbl.text = "Effets sonores"
	s_lbl.custom_minimum_size = Vector2(138, 0)
	UITheme.apply_label_style(s_lbl, 16, Color.WHITE, false, 2)
	s_row.add_child(s_lbl)
	var s_slider := HSlider.new()
	s_slider.min_value = 0.0
	s_slider.max_value = 1.0
	s_slider.step = 0.05
	s_slider.value = GameState.sfx_volume
	s_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s_slider.value_changed.connect(func(v: float):
		GameState.sfx_volume = v
		GameState.save_app_settings()
		AudioManager.play_sfx("click", 0.0)
	)
	s_row.add_child(s_slider)

	# Ambience Slider
	var a_row := HBoxContainer.new()
	a_row.add_theme_constant_override("separation", 12)
	pv.add_child(a_row)
	var a_lbl := Label.new()
	a_lbl.text = "Ambiance"
	a_lbl.custom_minimum_size = Vector2(138, 0)
	UITheme.apply_label_style(a_lbl, 16, Color.WHITE, false, 2)
	a_row.add_child(a_lbl)
	var a_slider := HSlider.new()
	a_slider.min_value = 0.0
	a_slider.max_value = 1.0
	a_slider.step = 0.05
	a_slider.value = GameState.ambience_volume
	a_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a_slider.value_changed.connect(func(v: float):
		GameState.ambience_volume = v
		GameState.save_app_settings()
	)
	a_row.add_child(a_slider)

	# Character Voices Slider
	var voice_vol_row := HBoxContainer.new()
	voice_vol_row.add_theme_constant_override("separation", 12)
	pv.add_child(voice_vol_row)
	var voice_vol_lbl := Label.new()
	voice_vol_lbl.text = "Voix persos"
	voice_vol_lbl.custom_minimum_size = Vector2(138, 0)
	UITheme.apply_label_style(voice_vol_lbl, 16, Color.WHITE, false, 2)
	voice_vol_row.add_child(voice_vol_lbl)
	var voice_vol_slider := HSlider.new()
	voice_vol_slider.min_value = 0.0
	voice_vol_slider.max_value = 1.0
	voice_vol_slider.step = 0.05
	voice_vol_slider.value = GameState.voice_volume
	voice_vol_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	voice_vol_slider.value_changed.connect(func(v: float):
		GameState.voice_volume = v
		GameState.save_app_settings()
	)
	voice_vol_slider.drag_ended.connect(func(_changed: bool):
		AudioManager.play_gibberish("bleu", "happy")
	)
	voice_vol_row.add_child(voice_vol_slider)

	# Quick Chatter Personality Cycle (Discret / Équilibré / Très bavard)
	var ch_row := HBoxContainer.new()
	ch_row.add_theme_constant_override("separation", 12)
	pv.add_child(ch_row)
	var ch_lbl := Label.new()
	ch_lbl.text = "Bavardage"
	ch_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_label_style(ch_lbl, 17, Color.WHITE, false, 2)
	ch_row.add_child(ch_lbl)
	var ch_btn := Button.new()
	ch_btn.custom_minimum_size = Vector2(148, 38)
	var _sync_pause_chatter := func():
		match GameState.chatter_level:
			"discret":
				ch_btn.text = "Discret"
				UITheme.style_purple_button(ch_btn, 15, 18)
			"tres_bavard":
				ch_btn.text = "Très bavard"
				UITheme.style_gold_button(ch_btn, 15, 18)
			_:
				ch_btn.text = "Équilibré"
				UITheme.style_cyan_button(ch_btn, 15, 18)
	_sync_pause_chatter.call()
	ch_btn.pressed.connect(func():
		var order: Array[String] = ["discret", "equilibre", "tres_bavard"]
		var idx := order.find(GameState.chatter_level)
		GameState.chatter_level = order[(idx + 1) % order.size()]
		GameState.save_app_settings()
		_sync_pause_chatter.call()
		AudioManager.play_sfx("click")
	)
	ch_row.add_child(ch_btn)

	# Quick Graphics Profile Toggle inside Pause Menu (High Quality / Performance — live!)
	var gq_row := HBoxContainer.new()
	gq_row.add_theme_constant_override("separation", 12)
	pv.add_child(gq_row)
	var gq_lbl := Label.new()
	gq_lbl.text = "Profil Graphique"
	gq_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_label_style(gq_lbl, 17, Color.WHITE, false, 2)
	gq_row.add_child(gq_lbl)
	var gq_btn := Button.new()
	gq_btn.custom_minimum_size = Vector2(158, 38)
	var _sync_pause_gq := func():
		var cur_gq := GraphicsQualityManager.normalize_quality(str(GameState.app_settings.get("fx_quality", GraphicsQualityManager.PROFILE_HIGH_QUALITY)))
		gq_btn.text = GraphicsQualityManager.get_label(cur_gq)
		gq_btn.tooltip_text = str(GraphicsQualityManager.get_profile(cur_gq).get("desc", ""))
		if GraphicsQualityManager.is_high_quality(cur_gq):
			UITheme.style_gold_button(gq_btn, 14, 18)
		else:
			UITheme.style_cyan_button(gq_btn, 14, 18)
	_sync_pause_gq.call()
	gq_btn.pressed.connect(func():
		var cur_gq := GraphicsQualityManager.normalize_quality(str(GameState.app_settings.get("fx_quality", GraphicsQualityManager.PROFILE_HIGH_QUALITY)))
		var nxt_gq := GraphicsQualityManager.toggle_quality(cur_gq)
		if RenderingManager != null:
			RenderingManager.apply_profile(nxt_gq, true)
		else:
			GameState.app_settings["fx_quality"] = nxt_gq
			GameState.save_app_settings()
		_apply_arena_environment()
		_rebuild_player_cards()
		_sync_pause_gq.call()
		AudioManager.play_sfx("click")
	)
	gq_row.add_child(gq_btn)

	# Quick Character Voices Toggle
	var v_row := HBoxContainer.new()
	v_row.add_theme_constant_override("separation", 12)
	pv.add_child(v_row)
	var v_lbl := Label.new()
	v_lbl.text = "Voix"
	v_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_label_style(v_lbl, 17, Color.WHITE, false, 2)
	v_row.add_child(v_lbl)
	var v_btn := Button.new()
	v_btn.custom_minimum_size = Vector2(148, 38)
	UITheme.style_toggle_button(v_btn, GameState.character_voices_enabled, "Activées", "Désactivées", 15)
	v_btn.pressed.connect(func():
		GameState.character_voices_enabled = not GameState.character_voices_enabled
		GameState.save_app_settings()
		UITheme.style_toggle_button(v_btn, GameState.character_voices_enabled, "Activées", "Désactivées", 15)
		AudioManager.play_sfx("click")
	)
	v_row.add_child(v_btn)

	# Quick Rules Toggle
	var rules_btn := Button.new()
	rules_btn.text = "RÈGLES DU JEU"
	rules_btn.custom_minimum_size = Vector2(0, 48)
	UITheme.style_purple_button(rules_btn, 18, 24)
	rules_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		pause_rules_panel.visible = not pause_rules_panel.visible
	)
	pv.add_child(rules_btn)

	pause_rules_panel = PanelContainer.new()
	pause_rules_panel.visible = false
	pause_rules_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.09, 0.04, 0.24, 0.95), Color(0.50, 0.36, 0.92), 14, 2, 14, 10, 0
	))
	pv.add_child(pause_rules_panel)
	var prl := Label.new()
	prl.text = "• Atteins le bord opposé en premier pour gagner ! Caméra libre : Molette (+/-) Zoom, Clic Droit ou IJKL Explorer, C Recentrer.\n• Règles strictes : Trou = retour case départ • Explosion / Pistolet = recul de 3 cases • Boule de Neige = gelé 1 tour • Téléportation = 3 cases max.\n• 12 Pouvoirs Cadeaux (?) : Boule de Neige, Pistolet Choc, Trou Piège, Téléportation, Fumigène Ninja, Banane, Trou Noir, Mur Laser, Dynamite, Échange, Marteau & Mitrailleuse !"
	prl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_label_style(prl, 14, Color(0.92, 0.94, 1.0), false, 2)
	pause_rules_panel.add_child(prl)

	# Quit to Menu -> opens Quit Confirmation modal!
	var quit_btn := Button.new()
	quit_btn.text = "QUITTER LA PARTIE"
	quit_btn.custom_minimum_size = Vector2(0, 54)
	UITheme.style_red_button(quit_btn, 20, 26)
	quit_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		pause_panel.visible = false
		quit_confirm_panel.visible = true
	)
	pv.add_child(quit_btn)

	# --- QUIT CONFIRMATION MODAL (Mockup: image_5ad8ec42.jpg) ---
	quit_confirm_panel = Control.new()
	quit_confirm_panel.visible = false
	quit_confirm_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	quit_confirm_panel.theme = UITheme.build_theme()
	pause_layer.add_child(quit_confirm_panel)

	var q_dim := ColorRect.new()
	q_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	q_dim.color = Color(0.05, 0.02, 0.16, 0.82)
	quit_confirm_panel.add_child(q_dim)

	var q_center := CenterContainer.new()
	q_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	quit_confirm_panel.add_child(q_center)

	var q_outer := VBoxContainer.new()
	q_outer.alignment = BoxContainer.ALIGNMENT_CENTER
	q_outer.add_theme_constant_override("separation", 14)
	q_center.add_child(q_outer)

	var q_card := PanelContainer.new()
	q_card.custom_minimum_size = Vector2(540, 0)
	q_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.14, 0.07, 0.36, 0.98),
		UITheme.COL_BORDER_LAVENDER,
		26, 3, 26, 22, 18
	))
	q_outer.add_child(q_card)

	var qv := VBoxContainer.new()
	qv.alignment = BoxContainer.ALIGNMENT_CENTER
	qv.add_theme_constant_override("separation", 14)
	q_card.add_child(qv)

	qv.add_child(UITheme.make_banner_header("CONFIRMATION", "DE QUITTER", 28))

	var pseudo_lbl := Label.new()
	pseudo_lbl.text = GameState.get_player_pseudo()
	pseudo_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_label_style(pseudo_lbl, 20, Color.WHITE, true, 3)
	qv.add_child(pseudo_lbl)

	# Inner question box with ? badge
	var q_inner := PanelContainer.new()
	q_inner.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.20, 0.12, 0.46, 0.95), Color(0.56, 0.42, 0.96, 0.85), 18, 2, 20, 14, 4
	))
	qv.add_child(q_inner)

	var qiv := VBoxContainer.new()
	qiv.alignment = BoxContainer.ALIGNMENT_CENTER
	qiv.add_theme_constant_override("separation", 6)
	q_inner.add_child(qiv)

	var q_badge := Label.new()
	q_badge.text = "?"
	q_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_label_style(q_badge, 26, Color(0.84, 0.76, 1.0), true, 3)
	qiv.add_child(q_badge)

	var q_msg := Label.new()
	q_msg.text = "Veux-tu abandonner ou\nreprendre la partie en cours ?"
	q_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_label_style(q_msg, 21, Color.WHITE, true, 3)
	qiv.add_child(q_msg)

	# Side-by-side ABANDONNER (Red) & REPRENDRE (Gold)
	var q_btns := HBoxContainer.new()
	q_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	q_btns.add_theme_constant_override("separation", 16)
	qv.add_child(q_btns)

	var abandon_btn := Button.new()
	abandon_btn.text = "ABANDONNER"
	abandon_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	abandon_btn.custom_minimum_size = Vector2(215, 58)
	UITheme.style_red_button(abandon_btn, 22, 28)
	abandon_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		ReplayRecorder.discard_recording(false)
		var is_online_m := (OnlineMultiplayer != null and OnlineMultiplayer.is_in_room)
		if is_online_m:
			OnlineMultiplayer.leave_room("Abandon")
		elif not match_over and not GameState.tutorial_match_active and (GameState.game_mode in ["ranked", "local", "solo"]):
			var has_hum := false
			for pl_a in logic.players:
				if not bool(pl_a.get("is_bot", true)):
					has_hum = true
					break
			if has_hum:
				GameState.record_ranked_result(false, logic.players.size(), logic.players.size(), true, false)
		_set_match_paused(false)
		Engine.time_scale = 1.0
		SceneTransition.transition_to("res://scenes/MainMenu.tscn")
	)
	q_btns.add_child(abandon_btn)

	var resume2_btn := Button.new()
	resume2_btn.text = "REPRENDRE"
	resume2_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resume2_btn.custom_minimum_size = Vector2(215, 58)
	UITheme.style_gold_button(resume2_btn, 22, 28)
	resume2_btn.pressed.connect(_close_pause_and_resume)
	q_btns.add_child(resume2_btn)

	# Red ! warning text
	var warn_lbl := Label.new()
	var mode_note := "partie classée" if GameState.game_mode == "ranked" else "partie non classée"
	warn_lbl.text = "!  Une partie abandonnée comptera comme\nune défaite (%s)." % mode_note
	warn_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_label_style(warn_lbl, 15, Color(1.0, 0.78, 0.78), false, 2)
	qv.add_child(warn_lbl)

	# Bottom purple ANNULER pill
	var cancel_btn := Button.new()
	cancel_btn.text = "ANNULER"
	cancel_btn.custom_minimum_size = Vector2(230, 52)
	cancel_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UITheme.style_purple_button(cancel_btn, 22, 26)
	cancel_btn.pressed.connect(_close_pause_and_resume)
	q_outer.add_child(cancel_btn)

func _dispatch_diplomacy_drama() -> void:
	if diplomacy == null or dialogue_director == null or logic == null or logic.players.is_empty():
		return
	var evs := diplomacy.pop_drama_events()
	if evs.is_empty():
		return
	for ev in evs:
		var kind := str(ev.get("kind", ""))
		var a_id: int = int(ev.get("actor_id", -1))
		var p_id: int = int(ev.get("partner_id", -1))
		var t_id: int = int(ev.get("target_id", -1))
		var l1 := str(ev.get("line1", ""))
		var l2 := str(ev.get("line2", ""))
		var a_name := str(logic.players[a_id].get("name", "Bot")) if (a_id >= 0 and a_id < logic.players.size()) else "Bot"
		var p_name := str(logic.players[p_id].get("name", "Bot")) if (p_id >= 0 and p_id < logic.players.size()) else "Bot"
		var t_name := str(logic.players[t_id].get("name", "Leader")) if (t_id >= 0 and t_id < logic.players.size()) else "Leader"
		match kind:
			"boss_intro":
				AudioManager.play_sfx("victory", 0.06, 0.72)
				_show_action_hint(str(ev.get("title", "⚔️ GARDIEN DE LIGUE !")), Color(1.0, 0.86, 0.24))
				if a_id >= 0:
					dialogue_director.propose_direct_line(a_id, l1, "smug", "Gardien Boss", Color(1.0, 0.84, 0.22), DialogueDirector.Priority.P1_CRITICAL, logic.players, true)
			"royal_hunt":
				AudioManager.play_sfx("panic", 0.06, 0.82)
				_show_action_hint(str(ev.get("title", "👑 CHASSE ROYALE 3v1 !")), Color(1.0, 0.26, 0.42))
				var rh_beats: Array[Dictionary] = []
				if a_id >= 0:
					rh_beats.append({"situation_id": "alliance_focus_target", "speaker_pid": a_id, "tag": "Chasse 3v1", "color": Color(1.0, 0.24, 0.42)})
				if t_id >= 0 and t_id != a_id:
					rh_beats.append({"situation_id": "alliance_observed", "speaker_pid": t_id, "tag": "Ciblé !", "color": Color(1.0, 0.64, 0.18)})
				elif p_id >= 0:
					rh_beats.append({"situation_id": "alliance_coordinate", "speaker_pid": p_id, "tag": "Meute", "color": Color(1.0, 0.64, 0.18)})
				if not dialogue_director.propose_situation_exchange(rh_beats, logic.players, true):
					if a_id >= 0:
						dialogue_director.propose_direct_line(a_id, l1, "angry", "Chasse 3v1", Color(1.0, 0.24, 0.42), DialogueDirector.Priority.P1_CRITICAL, logic.players, true)
			"grudge_recall":
				if a_id >= 0:
					dialogue_director.propose_direct_line(a_id, l1, "angry", "Rancune", Color(1.0, 0.34, 0.24), DialogueDirector.Priority.P1_CRITICAL, logic.players, true)
			"coalition_formed":
				AudioManager.play_team_order()
				_show_action_hint("🤝 COALITION ! %s & %s s'allient contre %s !" % [a_name, p_name, t_name], Color(1.0, 0.36, 0.72))
				var cf_beats: Array[Dictionary] = []
				if a_id >= 0:
					cf_beats.append({"situation_id": "alliance_form", "speaker_pid": a_id, "tag": "Pacte", "color": Color(0.94, 0.36, 0.96)})
				if t_id >= 0 and t_id != a_id and t_id != p_id and randf() < 0.50:
					cf_beats.append({"situation_id": "alliance_observed", "speaker_pid": t_id, "tag": "Complot !", "color": Color(1.0, 0.56, 0.24)})
				elif p_id >= 0:
					cf_beats.append({"situation_id": "alliance_coordinate" if randf() < 0.60 else "alliance_focus_target", "speaker_pid": p_id, "tag": "Allié", "color": Color(1.0, 0.56, 0.24)})
				if not dialogue_director.propose_situation_exchange(cf_beats, logic.players, true):
					if a_id >= 0:
						dialogue_director.propose_direct_line(a_id, l1, "smug", "Pacte", Color(0.94, 0.36, 0.96), DialogueDirector.Priority.P1_CRITICAL, logic.players, true)
			"coalition_dispute":
				AudioManager.play_sfx("panic", 0.06, 0.65)
				_show_action_hint("💥 DISPUTE ! L'alliance entre %s & %s explose !" % [a_name, p_name], Color(1.0, 0.54, 0.18))
				var cd_beats: Array[Dictionary] = []
				if a_id >= 0:
					cd_beats.append({"situation_id": "betrayal_justify", "speaker_pid": a_id, "tag": "Dispute", "color": Color(1.0, 0.32, 0.24)})
				if p_id >= 0:
					cd_beats.append({"situation_id": "betrayal_switch", "speaker_pid": p_id, "tag": "Rupture", "color": Color(1.0, 0.64, 0.18)})
				if not dialogue_director.propose_situation_exchange(cd_beats, logic.players, true):
					if a_id >= 0:
						dialogue_director.propose_direct_line(a_id, l1, "angry", "Dispute", Color(1.0, 0.32, 0.24), DialogueDirector.Priority.P1_CRITICAL, logic.players, true)
			"coalition_betrayal":
				AudioManager.play_sfx("swap", 0.06, 0.72)
				_show_action_hint("🗡 TRAHISON ! %s poignarde %s dans le dos !" % [a_name, p_name], Color(0.96, 0.26, 0.64))
				var cb_beats: Array[Dictionary] = []
				if a_id >= 0:
					cb_beats.append({"situation_id": "betrayal_action", "speaker_pid": a_id, "tag": "Trahison", "color": Color(0.96, 0.28, 0.84)})
				if p_id >= 0:
					cb_beats.append({"situation_id": "betrayal_victim", "speaker_pid": p_id, "tag": "Trahi !", "color": Color(1.0, 0.24, 0.24)})
				var bet_obs := _pick_uninvolved_observer(a_id, p_id)
				if bet_obs >= 0 and randf() < 0.55:
					cb_beats.append({"situation_id": "betrayal_observers", "speaker_pid": bet_obs, "tag": "Drame", "color": Color(1.0, 0.80, 0.22)})
				if not dialogue_director.propose_situation_exchange(cb_beats, logic.players, true):
					if a_id >= 0:
						dialogue_director.propose_direct_line(a_id, l1, "smug", "Trahison", Color(0.96, 0.28, 0.84), DialogueDirector.Priority.P1_CRITICAL, logic.players, true)
			"refused_alliance":
				if a_id >= 0:
					dialogue_director.propose_direct_line(a_id, l1, "surprised", "Appel", Color(1.0, 0.76, 0.26), DialogueDirector.Priority.P2_IMPORTANT, logic.players, true)
				if p_id >= 0:
					dialogue_director.propose_direct_line(p_id, l2, "angry", "Refus", Color(1.0, 0.34, 0.28), DialogueDirector.Priority.P2_IMPORTANT, logic.players, true)
	_update_hud()

func _is_online_live_match() -> bool:
	return OnlineMultiplayer != null and OnlineMultiplayer.is_online_match

func _is_pause_overlay_open() -> bool:
	return (pause_panel != null and pause_panel.visible) or (quit_confirm_panel != null and quit_confirm_panel.visible)

func _refresh_pause_banner() -> void:
	if _pause_header_holder == null or _pause_status_lbl == null:
		return
	var is_online := _is_online_live_match()
	if _pause_header_holder.get_child_count() > 0:
		var old_hdr := _pause_header_holder.get_child(0)
		if old_hdr != _pause_status_lbl:
			_pause_header_holder.remove_child(old_hdr)
			old_hdr.queue_free()
	var hdr := UITheme.make_banner_header("", "OPTIONS EN LIGNE" if is_online else "PAUSE", 28 if is_online else 32)
	_pause_header_holder.add_child(hdr)
	_pause_header_holder.move_child(hdr, 0)
	if is_online:
		_pause_status_lbl.text = "Match en ligne en cours — le chrono serveur continue"
		_pause_status_lbl.add_theme_color_override("font_color", Color(1.0, 0.80, 0.36))
	else:
		_pause_status_lbl.text = "Partie en pause — chrono, IA et animations figés"
		_pause_status_lbl.add_theme_color_override("font_color", Color(0.62, 0.90, 1.0))

func _set_match_paused(should_pause: bool) -> void:
	var freeze_world := should_pause and not _is_online_live_match()
	if should_pause:
		_cam_panning_drag = false
		if emotes_popup != null:
			emotes_popup.visible = false
	if get_tree() != null:
		get_tree().paused = freeze_world
	if AudioManager != null and AudioManager.has_method("set_game_paused"):
		AudioManager.set_game_paused(freeze_world)
	if ReplayRecorder != null and ReplayRecorder.has_method("set_paused"):
		ReplayRecorder.set_paused(freeze_world)

func _open_quit_confirmation() -> void:
	if match_over:
		return
	AudioManager.play_sfx("click")
	_set_match_paused(true)
	pause_panel.visible = false
	quit_confirm_panel.visible = true

func _close_pause_and_resume() -> void:
	AudioManager.play_sfx("click")
	pause_panel.visible = false
	quit_confirm_panel.visible = false
	_set_match_paused(false)

func _toggle_pause() -> void:
	if match_over:
		return
	AudioManager.play_sfx("click")
	if quit_confirm_panel.visible:
		_close_pause_and_resume()
		return
	var open_now := not pause_panel.visible
	if open_now:
		_refresh_pause_banner()
		pause_panel.visible = true
		quit_confirm_panel.visible = false
		_set_match_paused(true)
	else:
		_close_pause_and_resume()
