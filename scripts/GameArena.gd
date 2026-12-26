extends Node3D

const TILE_SPACING: float = 1.12
const TILE_BASE_Y: float = -0.055
const TILE_HEIGHT: float = 0.34
const TILE_OCCUPIED_SINK: float = 0.165
const TILE_IMPACT_OVERSHOOT: float = 0.225
const PAWN_SCENE: PackedScene = preload("res://scenes/Pawn3D.tscn")
const ARENA_BOARD_SHADER: Shader = preload("res://shaders/arena_board_pbr.gdshader")
const ARENA_WORLD_BLUR_SHADER: Shader = preload("res://shaders/arena_world_blur.gdshader")
const ACCESSORY_PBR_SHADER: Shader = preload("res://shaders/accessory_pbr.gdshader")
const CIRCLE_AVATAR_SHADER: Shader = preload("res://shaders/circle_avatar.gdshader")
const LIVING_WORLD_SCRIPT: Script = preload("res://scripts/ArenaLivingWorld3D.gd")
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

var _active_arena: Dictionary = {}
var logic: BoardLogic = BoardLogic.new()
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

# Camera base, dynamic micro-zoom focus & impact shake
var _cam_base_pos: Vector3 = Vector3(0.0, 18.2, 13.4)
var _cam_base_look: Vector3 = Vector3(0.0, -0.35, 0.85)
var _cam_shake_time: float = 0.0
var _cam_shake_duration: float = 0.26
var _cam_shake_strength: float = 0.0
var _cam_focus_world: Vector3 = Vector3.ZERO
var _cam_focus_timer: float = 0.0
var _cam_focus_duration: float = 0.55
var _cam_focus_strength: float = 0.0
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
var quit_confirm_panel: Control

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
	_apply_arena_environment()
	_init_containers()
	_build_board_3d()
	_build_sky_backdrop_3d()
	_build_ambient_motes()
	_build_hud()
	_build_pause_menu()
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
	_start_match()

func _exit_tree() -> void:
	Engine.time_scale = 1.0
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
	var fx_qual: String = GraphicsQualityManager.normalize_quality(str(GameState.app_settings.get("fx_quality", "medium")))
	var qprof: Dictionary = GraphicsQualityManager.get_profile(fx_qual)
	var use_low: bool = (fx_qual == "low")
	var use_ultra: bool = (fx_qual == "high")
	GraphicsQualityManager.apply_to_viewport(get_viewport(), fx_qual)

	if world_env != null and world_env.environment != null:
		var env: Environment = world_env.environment.duplicate()
		env.background_mode = Environment.BG_COLOR
		env.background_color = _active_arena["bg_color"]

		# High-Contrast Sculpted Studio Arena Environment (crisp colors, deep readable shadows, vivid effects!)
		var amb_col: Color = _active_arena["ambient_color"]
		var sky := Sky.new()
		var sky_mat := ProceduralSkyMaterial.new()
		sky_mat.sky_top_color = amb_col.lerp(Color(0.50, 0.56, 0.72), 0.45)
		sky_mat.sky_horizon_color = amb_col.lerp(Color(0.42, 0.48, 0.64), 0.42)
		sky_mat.ground_horizon_color = amb_col.darkened(0.62)
		sky_mat.ground_bottom_color = amb_col.darkened(0.86)
		sky_mat.sun_angle_max = 32.0
		sky.sky_material = sky_mat
		env.sky = sky
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		# Restrained ambient fill so directional sunlight & cast drop shadows sculpt deep unmistakable 3D depth!
		env.ambient_light_energy = clampf(float(_active_arena["ambient_energy"]) * (0.36 if use_low else 0.30), 0.16, 0.26)
		env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

		# Adaptive Hardware SSAO (deeper grounded contact occlusion under pawns, walls & tile bevels!)
		env.ssao_enabled = bool(qprof["ssao_enabled"])
		env.ssao_radius = 0.76
		env.ssao_intensity = float(qprof.get("ssao_intensity", 1.85))
		env.ssao_power = 1.60
		env.ssao_detail = 0.78
		env.ssao_horizon = 0.05

		# Hardware SSIL & SSR (Ultra only)
		env.ssil_enabled = bool(qprof["ssil_enabled"])
		env.ssil_radius = 2.8
		env.ssil_intensity = 0.60
		env.ssil_sharpness = 0.90

		env.ssr_enabled = bool(qprof["ssr_enabled"])
		env.ssr_max_steps = 48
		env.ssr_fade_in = 0.14
		env.ssr_fade_out = 1.65
		env.ssr_depth_tolerance = 0.28

		# Godot 4.5 AgX Filmic Color Science + Punchy High-Contrast Readability!
		env.tonemap_mode = Environment.TONE_MAPPER_AGX
		env.tonemap_exposure = 1.04
		env.adjustment_enabled = true
		env.adjustment_brightness = 1.00
		env.adjustment_contrast = 1.24
		env.adjustment_saturation = 1.32

		# Tight, disciplined HDR Glow (ONLY genuine emissives bloom — board, shadows & pawns stay 100% tack-sharp!)
		env.glow_enabled = bool(qprof["glow_enabled"])
		env.glow_normalized = true
		env.glow_intensity = float(qprof["glow_intensity"])
		env.glow_bloom = float(qprof["glow_bloom"])
		env.glow_hdr_threshold = 1.38
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
		env.set_glow_level(0, 0.20)
		env.set_glow_level(1, 0.64)
		env.set_glow_level(2, 0.74)
		env.set_glow_level(3, 0.36 if not use_low else 0.0)
		env.set_glow_level(4, 0.12 if use_ultra else 0.0)

		env.volumetric_fog_enabled = false
		env.fog_enabled = false
		world_env.environment = env

	# ReflectionProbe centered over the 9x9 arena (Medium / Ultra only)
	var existing_rp := get_node_or_null("ArenaReflectionProbe")
	if bool(qprof["reflection_probe"]):
		if existing_rp == null:
			var rp := ReflectionProbe.new()
			rp.name = "ArenaReflectionProbe"
			rp.size = Vector3(18.0, 12.0, 18.0)
			rp.position = Vector3(0.0, 3.2, 0.0)
			rp.intensity = 0.80
			rp.box_projection = true
			rp.update_mode = ReflectionProbe.UPDATE_ONCE
			add_child(rp)
	elif existing_rp != null:
		existing_rp.queue_free()

	# 2 Subtle Accent Rim SpotLights (Medium / Ultra only — saves GPU passes on low-end devices!)
	var sp_l := get_node_or_null("VolumetricSpotL")
	var sp_r := get_node_or_null("VolumetricSpotR")
	if bool(qprof["extra_spots"]) and sp_l == null:
		var aid_v: String = ArenaCatalog.normalize_arena_id(str(_active_arena.get("id", "ciel_eternel")))
		var beam_l_col := Color(0.32, 0.80, 1.0)
		var beam_r_col := Color(1.0, 0.84, 0.42)
		match aid_v:
			"mont_volcanique":
				beam_l_col = Color(0.76, 0.86, 1.0); beam_r_col = Color(1.0, 0.80, 0.44)
			"neo_metropolis":
				beam_l_col = Color(0.14, 0.92, 1.0); beam_r_col = Color(1.0, 0.22, 0.88)
			"royaume_glace":
				beam_l_col = Color(0.36, 0.90, 1.0); beam_r_col = Color(0.68, 0.96, 1.0)
			"jungle_royale":
				beam_l_col = Color(1.0, 0.92, 0.56); beam_r_col = Color(0.56, 0.96, 0.44)
			"arene_galactique":
				beam_l_col = Color(0.24, 0.78, 1.0); beam_r_col = Color(0.76, 0.34, 1.0)

		for bspec in [
			["VolumetricSpotL", Vector3(-6.2, 13.5, -5.2), Vector3(-1.4, 0.0, -0.8), beam_l_col],
			["VolumetricSpotR", Vector3(6.4, 13.5, -5.0), Vector3(1.6, 0.0, -0.6), beam_r_col],
		]:
			var sp := SpotLight3D.new()
			sp.name = bspec[0]
			sp.light_color = bspec[3]
			sp.light_energy = 0.22
			sp.spot_range = 20.0
			sp.spot_angle = 22.0
			sp.spot_attenuation = 1.95
			sp.shadow_enabled = false
			add_child(sp)
			sp.look_at_from_position(bspec[1], bspec[2], Vector3.UP)
	elif not bool(qprof["extra_spots"]):
		if sp_l != null:
			sp_l.queue_free()
		if sp_r != null:
			sp_r.queue_free()

	# Selective Far-Only Depth-of-Field (starts at 35m behind the 9x9 board — disabled on Low/Eco for crisp speed!)
	if camera != null:
		var cam_attr := CameraAttributesPractical.new()
		cam_attr.dof_blur_far_enabled = bool(qprof["dof_enabled"])
		cam_attr.dof_blur_far_distance = 35.0
		cam_attr.dof_blur_far_transition = 24.0
		cam_attr.dof_blur_amount = 0.075
		cam_attr.dof_blur_near_enabled = false
		camera.attributes = cam_attr

	if dir_light != null:
		# FULL-BOARD CRISP CAST SHADOWS (46m reach covers entire 9x9 board + walls + pawns + gifts + bleachers!)
		dir_light.light_color = (_active_arena["dir_light_color"] as Color).lerp(Color(1.0, 0.98, 0.90), 0.42)
		dir_light.light_energy = clampf(float(_active_arena["dir_light_energy"]) * 1.98, 2.05, 2.48)
		dir_light.light_angular_distance = 0.55
		dir_light.rotation_degrees = Vector3(-44.0, 36.0, 0.0)
		dir_light.shadow_enabled = bool(qprof["shadow_enabled"])
		dir_light.shadow_blur = float(qprof["shadow_blur"])
		dir_light.shadow_opacity = float(qprof["shadow_opacity"])
		dir_light.shadow_bias = 0.008
		dir_light.shadow_normal_bias = 0.18
		dir_light.directional_shadow_mode = int(qprof["shadow_mode"]) as DirectionalLight3D.ShadowMode
		dir_light.directional_shadow_max_distance = float(qprof["shadow_max_distance"])
		dir_light.directional_shadow_blend_splits = not use_low

	# Subtle back-rim directional accent carving hero silhouettes without washing out cast shadows
	if get_node_or_null("ArenaRimLight") == null:
		var rim := DirectionalLight3D.new()
		rim.name = "ArenaRimLight"
		rim.light_color = Color(0.84, 0.93, 1.0)
		rim.light_energy = 0.22
		rim.shadow_enabled = false
		rim.rotation_degrees = Vector3(-16, -142, 0)
		add_child(rim)

func _get_board_theme_index() -> int:
	var aid: String = ArenaCatalog.normalize_arena_id(str(_active_arena.get("id", "ciel_eternel")))
	match aid:
		"mont_volcanique":
			return 1
		"neo_metropolis":
			return 2
		"royaume_glace":
			return 3
		"jungle_royale":
			return 4
		"arene_galactique":
			return 5
		_:
			return 0

func _make_board_pbr_mat(col: Color, rough: float = 0.46, metal: float = 0.04, half_sz: float = 0.49, bevel_ao: float = 0.32, grain: float = 18.0, emit: float = 0.0) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = ARENA_BOARD_SHADER
	sm.set_shader_parameter("albedo_color", col)
	sm.set_shader_parameter("vein_color", col.darkened(0.28))
	sm.set_shader_parameter("theme_accent", _active_arena.get("border_glow_color", Color(0.96, 0.78, 0.24)))
	sm.set_shader_parameter("board_theme", _get_board_theme_index())
	sm.set_shader_parameter("base_roughness", rough)
	sm.set_shader_parameter("metallic_val", metal)
	sm.set_shader_parameter("tile_half_size", half_sz)
	sm.set_shader_parameter("bevel_ao_strength", bevel_ao)
	sm.set_shader_parameter("grain_scale", grain)
	sm.set_shader_parameter("relief_strength", 0.062)
	sm.set_shader_parameter("emission_strength", emit)
	return sm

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

	# Base slab under tiles (deep recessed grout channels so sunken tiles reveal rich 3D wall depth!)
	var base_mesh := BoxMesh.new()
	base_mesh.size = Vector3(TILE_SPACING * 9.0 + 0.35, 0.34, TILE_SPACING * 9.0 + 0.35)
	var base_mat := StandardMaterial3D.new()
	base_mat.albedo_color = arena["grout_color"]
	base_mat.roughness = 0.62
	if str(arena["id"]) == "mont_volcanique":
		base_mat.emission_enabled = true
		base_mat.emission = Color(0.95, 0.44, 0.08)
		base_mat.emission_energy_multiplier = 0.16
	_grout_mat = base_mat
	var base_mi := MeshInstance3D.new()
	base_mi.mesh = base_mesh
	base_mi.material_override = base_mat
	base_mi.position = Vector3(0, -0.32, 0)
	board_root.add_child(base_mi)

	# Tapered floating island underside themed per arena
	var under_mat_1 := StandardMaterial3D.new()
	under_mat_1.albedo_color = arena["island_top_color"]
	under_mat_1.roughness = 0.68
	var under_mi_1 := MeshInstance3D.new()
	var under_m1 := BoxMesh.new()
	under_m1.size = Vector3(TILE_SPACING * 9.2, 0.72, TILE_SPACING * 9.2)
	under_mi_1.mesh = under_m1
	under_mi_1.material_override = under_mat_1
	under_mi_1.position = Vector3(0, -0.66, 0)
	under_mi_1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	board_root.add_child(under_mi_1)

	var under_mat_2 := StandardMaterial3D.new()
	under_mat_2.albedo_color = arena["island_bottom_color"]
	under_mat_2.roughness = 0.78
	var under_mi_2 := MeshInstance3D.new()
	var under_m2 := CylinderMesh.new()
	under_m2.top_radius = TILE_SPACING * 4.5
	under_m2.bottom_radius = TILE_SPACING * 1.4
	under_m2.height = 2.4
	under_m2.radial_segments = 8
	under_mi_2.mesh = under_m2
	under_mi_2.material_override = under_mat_2
	under_mi_2.position = Vector3(0, -2.18, 0)
	under_mi_2.rotation_degrees = Vector3(0, 22.5, 0)
	under_mi_2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	board_root.add_child(under_mi_2)

	# 9x9 AAA Thick Chamfered Beveled Stone/Ceramic Tiles — deep physical depression travel & crisp checker contrast!
	var tile_w := TILE_SPACING - 0.11
	var tile_mesh := _build_beveled_box_mesh(Vector3(tile_w, TILE_HEIGHT, tile_w), 0.056)
	var mat_a := _make_board_pbr_mat((arena["tile_a"] as Color).lightened(0.05), 0.36, 0.06, tile_w * 0.5, 0.38, 24.0)
	var mat_b := _make_board_pbr_mat((arena["tile_b"] as Color), 0.42, 0.05, tile_w * 0.5, 0.40, 28.0)
	_tile_meshes.clear()
	_tile_depressed_state.clear()
	_tile_base_mats = [mat_a, mat_b]

	for gx in range(BoardLogic.GRID_SIZE):
		for gy in range(BoardLogic.GRID_SIZE):
			var tm := MeshInstance3D.new()
			tm.mesh = tile_mesh
			tm.material_override = mat_a if (gx + gy) % 2 == 0 else mat_b
			tm.position = Vector3((float(gx) - 4.0) * TILE_SPACING, TILE_BASE_Y, (float(gy) - 4.0) * TILE_SPACING)
			tm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			board_root.add_child(tm)
			_tile_meshes[Vector2i(gx, gy)] = tm

	# Sculpted beveled stone border rim (vibrant jewel-toned frame matching arena theme)
	var rim_mat := _make_board_pbr_mat((arena["rim_color"] as Color), 0.42, 0.12, 0.0, 0.0, 20.0)
	var half_span := TILE_SPACING * 4.5 + 0.36
	var long_len := TILE_SPACING * 9.0 + 1.05

	var rim_specs := [
		[Vector3(0, 0.18, -half_span), Vector3(long_len, 0.52, 0.46)],
		[Vector3(0, 0.18, half_span), Vector3(long_len, 0.52, 0.46)],
		[Vector3(-half_span, 0.18, 0), Vector3(0.46, 0.52, long_len)],
		[Vector3(half_span, 0.18, 0), Vector3(0.46, 0.52, long_len)],
	]
	for spec in rim_specs:
		var rm := MeshInstance3D.new()
		rm.mesh = _build_beveled_box_mesh(spec[1], 0.055)
		rm.material_override = rim_mat
		rm.position = spec[0]
		rm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		board_root.add_child(rm)

	# Luminous Electric Arena Cornice Trim pulsing under board rim!
	var glow_col: Color = arena["border_glow_color"]
	var rim_glow_mat := StandardMaterial3D.new()
	rim_glow_mat.albedo_color = glow_col
	rim_glow_mat.metallic = 0.65
	rim_glow_mat.roughness = 0.24
	rim_glow_mat.emission_enabled = true
	rim_glow_mat.emission = glow_col
	rim_glow_mat.emission_energy_multiplier = clampf(float(arena.get("border_glow_energy", 1.5)) * 0.72, 0.85, 1.55)
	_rim_glow_mat = rim_glow_mat
	var glow_outer := half_span + 0.24
	var glow_len := long_len + 0.14
	var glow_specs := [
		[Vector3(0, -0.05, -glow_outer), Vector3(glow_len, 0.08, 0.08)],
		[Vector3(0, -0.05, glow_outer), Vector3(glow_len, 0.08, 0.08)],
		[Vector3(-glow_outer, -0.05, 0), Vector3(0.08, 0.08, glow_len)],
		[Vector3(glow_outer, -0.05, 0), Vector3(0.08, 0.08, glow_len)],
	]
	for gs in glow_specs:
		var gm := MeshInstance3D.new()
		gm.mesh = _build_beveled_box_mesh(gs[1], 0.02)
		gm.material_override = rim_glow_mat
		gm.position = gs[0]
		gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		board_root.add_child(gm)

	# 4 Sculpted Stone Corner Temple Pedestals + Brushed Gold Finials + Radiant Crystal Beacons!
	var pillar_mat := _make_board_pbr_mat((arena["pillar_color"] as Color), 0.40, 0.10, 0.0, 0.0, 22.0)
	var gold_finial_mat := ShaderMaterial.new()
	gold_finial_mat.shader = ACCESSORY_PBR_SHADER
	gold_finial_mat.set_shader_parameter("albedo_color", Color(1.0, 0.82, 0.16))
	gold_finial_mat.set_shader_parameter("material_class", 4)
	gold_finial_mat.set_shader_parameter("pattern_scale", 130.0)
	gold_finial_mat.set_shader_parameter("relief_strength", 0.06)
	gold_finial_mat.set_shader_parameter("roughness_val", 0.24)
	gold_finial_mat.set_shader_parameter("metallic_val", 0.90)
	gold_finial_mat.set_shader_parameter("emission_strength", 0.12)

	var prop_glow_col: Color = arena["corner_glow_color"]
	var prop_mat := StandardMaterial3D.new()
	prop_mat.albedo_color = prop_glow_col
	prop_mat.roughness = 0.14
	prop_mat.metallic = 0.14
	prop_mat.emission_enabled = true
	prop_mat.emission = prop_glow_col
	prop_mat.emission_energy_multiplier = 1.45
	var prop_type: String = str(arena.get("corner_prop_type", "torch"))

	var corners := [
		Vector3(-half_span - 0.18, 0.0, -half_span - 0.18),
		Vector3(half_span + 0.18, 0.0, -half_span - 0.18),
		Vector3(-half_span - 0.18, 0.0, half_span + 0.18),
		Vector3(half_span + 0.18, 0.0, half_span + 0.18),
	]
	for cpos in corners:
		var plinth := MeshInstance3D.new()
		plinth.mesh = _build_beveled_box_mesh(Vector3(0.62, 0.78, 0.62), 0.055)
		plinth.material_override = pillar_mat
		plinth.position = cpos + Vector3(0, 0.34, 0)
		board_root.add_child(plinth)

		var gold_cap := MeshInstance3D.new()
		gold_cap.mesh = _build_beveled_box_mesh(Vector3(0.54, 0.12, 0.54), 0.03)
		gold_cap.material_override = gold_finial_mat
		gold_cap.position = cpos + Vector3(0, 0.77, 0)
		board_root.add_child(gold_cap)

		var topper := MeshInstance3D.new()
		if prop_type == "ice_crystal":
			var icm := PrismMesh.new()
			icm.size = Vector3(0.32, 0.52, 0.32)
			topper.mesh = icm
			topper.position = cpos + Vector3(0, 1.06, 0)
		elif prop_type == "neon_beacon":
			var nbm := CylinderMesh.new()
			nbm.top_radius = 0.11
			nbm.bottom_radius = 0.13
			nbm.height = 0.44
			nbm.radial_segments = 8
			topper.mesh = nbm
			topper.position = cpos + Vector3(0, 1.04, 0)
		else:
			var fm := SphereMesh.new()
			fm.radius = 0.15
			fm.height = 0.30
			fm.radial_segments = 16
			topper.mesh = fm
			topper.position = cpos + Vector3(0, 0.98, 0)
		topper.material_override = prop_mat
		topper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		board_root.add_child(topper)
		torch_flames.append(topper)

		var light := OmniLight3D.new()
		light.light_color = arena["corner_light_color"]
		light.light_energy = clampf(float(arena["corner_light_energy"]) * 0.78, 0.55, 1.15)
		light.omni_range = 5.4
		light.position = cpos + Vector3(0, 1.25, 0)
		board_root.add_child(light)
		_corner_lights.append(light)

	_build_arena_decor_3d(half_span, arena)

	# Frame camera so the full 9x9 board + corner props sit cleanly between top and bottom HUD
	_cam_base_pos = Vector3(0.0, 18.2, 13.4)
	camera.position = _cam_base_pos
	camera.fov = 37.0
	camera.look_at(Vector3(0.0, -0.35, 0.85), Vector3.UP)

func _build_arena_decor_3d(half_span: float, arena: Dictionary) -> void:
	# Clean, uncluttered board silhouette: NO floating side islands or distracting flank props —
	# the crisp full-screen arena world backdrop + ArenaWeather3D particles carry the atmosphere!
	var aid: String = ArenaCatalog.normalize_arena_id(str(arena["id"]))
	var decor_root := Node3D.new()
	decor_root.name = "ArenaDecorRoot"
	board_root.add_child(decor_root)

	if aid == "mont_volcanique":
		# Subtle integrated lava glow veins directly under the main board edges
		var lava_mat := StandardMaterial3D.new()
		lava_mat.albedo_color = Color(1.0, 0.42, 0.06)
		lava_mat.emission_enabled = true
		lava_mat.emission = Color(1.0, 0.34, 0.04)
		lava_mat.emission_energy_multiplier = 1.6
		for sx in [-1.0, 1.0]:
			var lv := MeshInstance3D.new()
			var lvm := BoxMesh.new()
			lvm.size = Vector3(0.14, 0.14, TILE_SPACING * 5.6)
			lv.mesh = lvm
			lv.material_override = lava_mat
			lv.position = Vector3(sx * (half_span + 0.30), -0.52, 0.0)
			lv.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			decor_root.add_child(lv)
	elif aid == "arene_galactique":
		# Sleek orbital energy halo hugging the main board underside (zero floating rocks)
		var ring_mat := StandardMaterial3D.new()
		ring_mat.albedo_color = Color(0.24, 0.78, 1.0)
		ring_mat.emission_enabled = true
		ring_mat.emission = Color(0.22, 0.72, 1.0)
		ring_mat.emission_energy_multiplier = 1.45
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = half_span + 0.95
		tm.outer_radius = half_span + 1.10
		tm.rings = 40
		tm.ring_segments = 12
		ring.mesh = tm
		ring.material_override = ring_mat
		ring.position = Vector3(0, -0.72, 0)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		decor_root.add_child(ring)

func _build_sky_backdrop_3d() -> void:
	var bp: String = str(_active_arena.get("backdrop_path", "res://assets/ui/bg_arena_sky.jpg"))
	if not ResourceLoader.exists(bp):
		bp = "res://assets/ui/bg_arena_sky.jpg"
	if not ResourceLoader.exists(bp):
		return
	var tex: Texture2D = load(bp)
	if tex == null:
		return
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	var mat := ShaderMaterial.new()
	mat.shader = ARENA_WORLD_BLUR_SHADER
	mat.set_shader_parameter("backdrop_tex", tex)
	mat.set_shader_parameter("tint_color", _active_arena.get("backdrop_tint", Color(0.95, 0.93, 1.0, 1.0)))
	# Subtle optical bokeh blur detaching the distant world cleanly from the tack-sharp 9x9 arena!
	mat.set_shader_parameter("blur_radius", 0.0044)
	mat.set_shader_parameter("vignette_strength", 0.12)
	mat.set_shader_parameter("sat_boost", 0.95)

	_sky_backdrop_quad = MeshInstance3D.new()
	_sky_backdrop_quad.name = "SkyBackdropQuad"
	_sky_backdrop_quad.mesh = quad
	_sky_backdrop_quad.material_override = mat
	_sky_backdrop_quad.position = Vector3(0.0, 0.0, -85.0)
	_sky_backdrop_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	camera.add_child(_sky_backdrop_quad)
	_update_sky_backdrop_scale()

func _update_sky_backdrop_scale() -> void:
	if _sky_backdrop_quad == null:
		return
	var vp_size := get_viewport().get_visible_rect().size
	if vp_size.x < 10.0 or vp_size.y < 10.0 or vp_size == _sky_backdrop_last_vp:
		return
	_sky_backdrop_last_vp = vp_size
	var dist := 85.0
	var frustum_h := 2.0 * dist * tan(deg_to_rad(camera.fov * 0.5))
	var vp_aspect := vp_size.x / vp_size.y
	var frustum_w := frustum_h * vp_aspect
	var tex_aspect := 1376.0 / 768.0
	var quad_w: float
	var quad_h: float
	if vp_aspect >= tex_aspect:
		quad_w = frustum_w * 1.04
		quad_h = quad_w / tex_aspect
	else:
		quad_h = frustum_h * 1.04
		quad_w = quad_h * tex_aspect
	_sky_backdrop_quad.scale = Vector3(quad_w, quad_h, 1.0)

func _add_goal_edge_strips() -> void:
	if _goal_camps_root != null and is_instance_valid(_goal_camps_root):
		_goal_camps_root.queue_free()
	_goal_camps_root = Node3D.new()
	_goal_camps_root.name = "GoalCampsRoot"
	board_root.add_child(_goal_camps_root)
	_goal_camp_pulse_mats.clear()

	# Reset all 81 beveled stone tiles to their base arena materials before coloring Victory Camp rows directly!
	if _tile_base_mats.size() >= 2:
		for gkey in _tile_meshes:
			var coord: Vector2i = gkey
			var tmi: MeshInstance3D = _tile_meshes[gkey]
			tmi.material_override = _tile_base_mats[(coord.x + coord.y) % 2]

	var half_span := TILE_SPACING * 4.5 + 0.36
	var half_inner := TILE_SPACING * 4.5 + 0.08
	var strip_len := TILE_SPACING * 8.85
	var tile_w := TILE_SPACING - 0.11
	var is_same_camp := (logic.team_mode == "2v2_camp")
	var has_four_sides := (logic.players.size() > 2) and not is_same_camp
	var built_sides: Dictionary = {}

	# Shared brushed cast-gold architectural trim for Nintendo Mario Party luxury!
	var gold_trim_mat := ShaderMaterial.new()
	gold_trim_mat.shader = ACCESSORY_PBR_SHADER
	gold_trim_mat.set_shader_parameter("albedo_color", Color(0.96, 0.76, 0.20))
	gold_trim_mat.set_shader_parameter("material_class", 4)
	gold_trim_mat.set_shader_parameter("pattern_scale", 135.0)
	gold_trim_mat.set_shader_parameter("relief_strength", 0.06)
	gold_trim_mat.set_shader_parameter("roughness_val", 0.28)
	gold_trim_mat.set_shader_parameter("metallic_val", 0.88)

	var chevron_mat := ShaderMaterial.new()
	chevron_mat.shader = ACCESSORY_PBR_SHADER
	chevron_mat.set_shader_parameter("albedo_color", Color(0.96, 0.94, 0.88))
	chevron_mat.set_shader_parameter("material_class", 2)
	chevron_mat.set_shader_parameter("pattern_scale", 120.0)
	chevron_mat.set_shader_parameter("relief_strength", 0.04)
	chevron_mat.set_shader_parameter("roughness_val", 0.40)
	chevron_mat.set_shader_parameter("metallic_val", 0.12)
	chevron_mat.set_shader_parameter("emission_strength", 0.12)

	for pl in logic.players:
		var pid: int = int(pl["id"])
		var col: Color = pl.get("team_color", pl["color"]) if is_same_camp else pl["color"]
		var deep_col := col.darkened(0.20)
		var is_y_goal: bool = (str(pl["goal_axis"]) == "y")
		var gval: int = int(pl["goal_val"])
		var dir_sign: float = 1.0 if gval == 8 else -1.0
		var side_key := "%s_%d" % [str(pl["goal_axis"]), gval]

		# Always draw each player's subtle home-pad ring on their starting tile
		var sp_world := grid_to_world(pl["start_pos"])
		var sp_ring := MeshInstance3D.new()
		var sp_tm := TorusMesh.new()
		sp_tm.inner_radius = 0.30
		sp_tm.outer_radius = 0.36
		var sp_mat := StandardMaterial3D.new()
		sp_mat.albedo_color = Color(col.r, col.g, col.b, 0.48 if is_same_camp else 0.38)
		sp_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sp_ring.mesh = sp_tm
		sp_ring.material_override = sp_mat
		sp_ring.position = Vector3(sp_world.x, 0.116, sp_world.z)
		sp_ring.scale = Vector3(1.0, 0.22, 1.0)
		sp_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_goal_camps_root.add_child(sp_ring)

		# In 2v2 Même Camp, both teammates share ONE unified goal side (ONLY 2 colored borders on the board!)
		if built_sides.has(side_key):
			_goal_camp_pulse_mats[pid] = built_sides[side_key]
			continue

		# 1. Vibrant Sculpted PBR Victory Bastion + Vivid Beveled Goal Tiles!
		var bastion_mat := _make_board_pbr_mat(col.darkened(0.06), 0.36, 0.08, 0.0, 0.0, 26.0, 0.14)
		var rail_mat := _make_board_pbr_mat(col.lightened(0.10), 0.28, 0.14, 0.0, 0.0, 30.0, 0.42)
		var tile_camp_a := _make_board_pbr_mat(col.lightened(0.04), 0.34, 0.06, tile_w * 0.5, 0.32, 24.0, 0.18)
		var tile_camp_b := _make_board_pbr_mat(col.darkened(0.08), 0.38, 0.05, tile_w * 0.5, 0.34, 28.0, 0.12)

		var mats_entry := [rail_mat, tile_camp_a, tile_camp_b]
		_goal_camp_pulse_mats[pid] = mats_entry
		built_sides[side_key] = mats_entry

		# 2. Full-side Beveled Stone Victory Bastion + Sculpted Hero Finish Rail + Brushed Gold Threshold Trim
		var bastion_sz := Vector3(strip_len, 0.54, 0.48) if is_y_goal else Vector3(0.48, 0.54, strip_len)
		var bastion_mi := MeshInstance3D.new()
		bastion_mi.mesh = _build_beveled_box_mesh(bastion_sz, 0.055)
		bastion_mi.material_override = bastion_mat
		bastion_mi.position = Vector3(0, 0.21, dir_sign * half_span) if is_y_goal else Vector3(dir_sign * half_span, 0.21, 0)
		_goal_camps_root.add_child(bastion_mi)

		var rail_sz := Vector3(strip_len - 0.14, 0.12, 0.20) if is_y_goal else Vector3(0.20, 0.12, strip_len - 0.14)
		var rail_mi := MeshInstance3D.new()
		rail_mi.mesh = _build_beveled_box_mesh(rail_sz, 0.028)
		rail_mi.material_override = rail_mat
		rail_mi.position = Vector3(0, 0.52, dir_sign * (half_span - 0.06)) if is_y_goal else Vector3(dir_sign * (half_span - 0.06), 0.52, 0)
		_goal_camps_root.add_child(rail_mi)

		var thresh_sz := Vector3(strip_len, 0.055, 0.11) if is_y_goal else Vector3(0.11, 0.055, strip_len)
		var thresh_mi := MeshInstance3D.new()
		thresh_mi.mesh = _build_beveled_box_mesh(thresh_sz, 0.018)
		thresh_mi.material_override = gold_trim_mat
		thresh_mi.position = Vector3(0, 0.132, dir_sign * half_inner) if is_y_goal else Vector3(dir_sign * half_inner, 0.132, 0)
		thresh_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_goal_camps_root.add_child(thresh_mi)

		# 3. Sculpted Nintendo Victory Archway with Brushed Gold Crossbar + Avatar Crest positioned cleanly OUTSIDE the rim!
		var gate_root := Node3D.new()
		if is_y_goal:
			gate_root.position = Vector3(0, 0.48, dir_sign * (half_span + 0.10))
		else:
			gate_root.position = Vector3(dir_sign * (half_span + 0.10), 0.48, 0)
			gate_root.rotation_degrees.y = 90.0
		_goal_camps_root.add_child(gate_root)

		var post_m := CylinderMesh.new()
		post_m.top_radius = 0.095
		post_m.bottom_radius = 0.125
		post_m.height = 0.56
		post_m.radial_segments = 14
		for px in [-0.88, 0.88]:
			var post := MeshInstance3D.new()
			post.mesh = post_m
			post.material_override = bastion_mat
			post.position = Vector3(px, 0.26, 0)
			gate_root.add_child(post)
		var crossbar := MeshInstance3D.new()
		crossbar.mesh = _build_beveled_box_mesh(Vector3(2.04, 0.14, 0.20), 0.032)
		crossbar.material_override = gold_trim_mat
		crossbar.position = Vector3(0, 0.56, 0)
		gate_root.add_child(crossbar)

		# Architectural Team Crystal Crest on the Victory Crossbar (ZERO character image before real arrival!)
		var gem_mat := StandardMaterial3D.new()
		gem_mat.albedo_color = col.lightened(0.18)
		gem_mat.roughness = 0.16
		gem_mat.metallic = 0.35
		gem_mat.emission_enabled = true
		gem_mat.emission = col
		gem_mat.emission_energy_multiplier = 1.25
		var gem := MeshInstance3D.new()
		var gm_box := _build_beveled_box_mesh(Vector3(0.24, 0.24, 0.12), 0.04)
		gem.mesh = gm_box
		gem.material_override = gem_mat
		gem.position = Vector3(0, 0.72, 0.0)
		gem.rotation_degrees = Vector3(0, 0, 45.0)
		gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gate_root.add_child(gem)

		# 4. Directly color the ACTUAL 3D Beveled Stone Goal-Row Tiles (preserves carved stone grooves, veining & shadows!)
		var start_idx := 1 if has_four_sides else 0
		var end_idx := 7 if has_four_sides else 8
		for idx in range(start_idx, end_idx + 1):
			var gtile := Vector2i(idx, gval) if is_y_goal else Vector2i(gval, idx)
			if _tile_meshes.has(gtile):
				var tmi: MeshInstance3D = _tile_meshes[gtile]
				tmi.material_override = tile_camp_a if ((gtile.x + gtile.y) % 2 == 0) else tile_camp_b

		if has_four_sides:
			var inner_bar_sz := Vector3(TILE_SPACING - 0.20, 0.032, 0.11) if is_y_goal else Vector3(0.11, 0.032, TILE_SPACING - 0.20)
			var inner_bar_m := _build_beveled_box_mesh(inner_bar_sz, 0.012)
			for c_idx in [0, 8]:
				var ctile := Vector2i(c_idx, gval) if is_y_goal else Vector2i(gval, c_idx)
				var cw_pos := grid_to_world(ctile)
				var cbar := MeshInstance3D.new()
				cbar.mesh = inner_bar_m
				cbar.material_override = rail_mat
				if is_y_goal:
					cbar.position = Vector3(cw_pos.x, 0.122 + float(pid) * 0.001, cw_pos.z + dir_sign * 0.40)
				else:
					cbar.position = Vector3(cw_pos.x + dir_sign * 0.40, 0.122 + float(pid) * 0.001, cw_pos.z)
				cbar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_goal_camps_root.add_child(cbar)

		# 5. 5 Sculpted Inlaid Satin Ivory-Gold Directional Chevrons pointing into this Victory Camp!
		var wing_m := _build_beveled_box_mesh(Vector3(0.26, 0.030, 0.078), 0.012)
		var yaw_deg := 0.0
		if is_y_goal:
			yaw_deg = 0.0 if gval == 8 else 180.0
		else:
			yaw_deg = 90.0 if gval == 8 else -90.0

		for ch_idx in [-3, -1, 0, 1, 3]:
			var chev := Node3D.new()
			var lateral := float(ch_idx) * TILE_SPACING
			if is_y_goal:
				chev.position = Vector3(lateral, 0.124, (float(gval) - 4.0) * TILE_SPACING - dir_sign * 0.06)
			else:
				chev.position = Vector3((float(gval) - 4.0) * TILE_SPACING - dir_sign * 0.06, 0.124, lateral)
			chev.rotation_degrees.y = yaw_deg
			_goal_camps_root.add_child(chev)

			var wl := MeshInstance3D.new()
			wl.mesh = wing_m
			wl.material_override = chevron_mat
			wl.position = Vector3(-0.082, 0, 0)
			wl.rotation_degrees.y = -36.0
			wl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			chev.add_child(wl)

			var wr := MeshInstance3D.new()
			wr.mesh = wing_m
			wr.material_override = chevron_mat
			wr.position = Vector3(0.082, 0, 0)
			wr.rotation_degrees.y = 36.0
			wr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			chev.add_child(wr)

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
	logic.setup_game(slots, walls_per_player, GameState.powers_enabled, aid_active, mods_on, match_seed, is_2v2, t_mode)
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
	ReplayRecorder.start_recording()
	ReplayRecorder.capture_beat()
	_begin_turn(0)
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
		if stype == "star_portal" or stype == "wind_boost":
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
	turn_timer = GameState.get_turn_duration()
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

	# Check if player was stunned by a turret while cornered
	if int(pl.get("stunned_turns", 0)) > 0:
		pl["stunned_turns"] -= 1
		is_busy = true
		_show_toast("%s est étourdi par la Mitrailleuse et passe son tour !" % pl["display_name"], Color(1.0, 0.52, 0.22))
		_spawn_emote_bubble(current_player_id, "Aïe, ma tête...", "dizzy")
		pawn_nodes[current_player_id].set_expression("dizzy", 2.0)
		await get_tree().create_timer(1.05).timeout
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
	await get_tree().create_timer(think_delay).timeout
	if not is_inside_tree() or match_over:
		return
	var decision := BotAI.choose_action(logic, current_player_id)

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
		elif pid == "banana" or pid == "blackhole":
			if broadcast_online:
				var tt: Vector2i = decision["tile"]
				OnlineMultiplayer.submit_match_action({"type": "power_trap", "actor_slot": current_player_id, "power_index": p_idx, "trap_type": pid, "tile": [tt.x, tt.y]})
			await _execute_power_trap(current_player_id, p_idx, pid, decision["tile"])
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
	_cam_focus_world = world_pos
	_cam_focus_strength = clampf(strength, 0.0, 0.42)
	_cam_focus_duration = maxf(0.20, duration)
	_cam_focus_timer = _cam_focus_duration

func _trigger_hitstop(duration_sec: float = 0.042) -> void:
	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	Engine.time_scale = 0.05
	await get_tree().create_timer(duration_sec, true, false, true).timeout
	if is_inside_tree():
		Engine.time_scale = 1.0

func _process(delta: float) -> void:
	anim_time += delta
	_update_sky_backdrop_scale()

	# Living diorama parallax + dynamic cinematic micro-zoom focus + impact shake!
	var sway_off := Vector3(
		sin(anim_time * 0.34) * 0.22,
		sin(anim_time * 0.48) * 0.09,
		cos(anim_time * 0.28) * 0.14
	)
	var focus_t := 0.0
	if _cam_focus_timer > 0.0:
		_cam_focus_timer = maxf(0.0, _cam_focus_timer - delta)
		var norm := 1.0 - (_cam_focus_timer / maxf(0.01, _cam_focus_duration))
		# Fast punch-in (first 25%) + smooth glide back to tactical overview!
		var env_curve := sin(clampf(norm, 0.0, 1.0) * PI)
		focus_t = env_curve * _cam_focus_strength
	var focus_cam_pos := _cam_base_pos.lerp(_cam_focus_world + Vector3(0.0, 9.2, 6.8), focus_t)
	var focus_look := _cam_base_look.lerp(_cam_focus_world, focus_t * 0.65)
	if _cam_shake_time > 0.0:
		_cam_shake_time = maxf(0.0, _cam_shake_time - delta)
		var amt := _cam_shake_strength * (_cam_shake_time / _cam_shake_duration)
		camera.position = focus_cam_pos + sway_off + Vector3(randf_range(-amt, amt), randf_range(-amt, amt), randf_range(-amt, amt))
		if _cam_shake_time <= 0.0:
			_cam_shake_strength = 0.0
	else:
		camera.position = focus_cam_pos + sway_off
	camera.look_at(focus_look, Vector3.UP)

	# Animate torch flames
	for i in range(torch_flames.size()):
		var f := torch_flames[i]
		var s := 1.0 + 0.14 * sin(anim_time * 9.0 + float(i) * 1.7)
		f.scale = Vector3(s, 1.0 + 0.18 * cos(anim_time * 11.0 + float(i)), s)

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
					elif stype == "star_portal" or stype == "wind_boost":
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

	# Animate gifts & revealed power-ups (bob + spin)
	for gpos in gift_nodes:
		var gn: Node3D = gift_nodes[gpos]
		gn.rotation.y += delta * 1.8
		gn.position.y = 0.42 + 0.08 * sin(anim_time * 3.4 + float(gpos.x + gpos.y))

	# Animate blackhole traps (swirl)
	for tpos in trap_nodes:
		var tn: Node3D = trap_nodes[tpos]
		if tn.has_meta("trap_type") and tn.get_meta("trap_type") == "blackhole":
			tn.rotation.y += delta * 3.2

	# Animate auto-turrets (scanning head sweep)
	for tpos in turret_nodes:
		var tur: Node3D = turret_nodes[tpos]
		if tur.has_meta("head") and not bool(tur.get_meta("firing", false)):
			var head: Node3D = tur.get_meta("head")
			head.rotation.y = sin(anim_time * 2.2 + float(tpos.x + tpos.y)) * 1.25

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

	# Subtle pulse on highlighted move tiles / walls
	var hi_pulse := 1.0 + 0.04 * sin(anim_time * 6.0)
	for h in highlights_root.get_children():
		h.scale = Vector3(hi_pulse, 1.0, hi_pulse)

	# Pulse active player's Victory Camp stone tiles & rail gently (deep rich pigment, zero neon washout!)
	var camp_pulse := 0.5 * (1.0 + sin(anim_time * 4.2))
	for pid in _goal_camp_pulse_mats:
		var mats: Array = _goal_camp_pulse_mats[pid]
		var is_cur := (int(pid) == current_player_id)
		if mats.size() >= 3:
			var r_mat: ShaderMaterial = mats[0]
			var ta_mat: ShaderMaterial = mats[1]
			var tb_mat: ShaderMaterial = mats[2]
			r_mat.set_shader_parameter("emission_strength", (0.10 + 0.08 * camp_pulse) if is_cur else 0.04)
			ta_mat.set_shader_parameter("emission_strength", (0.06 + 0.06 * camp_pulse) if is_cur else 0.02)
			tb_mat.set_shader_parameter("emission_strength", (0.04 + 0.05 * camp_pulse) if is_cur else 0.015)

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
	if event.is_action_pressed("pause_game"):
		_toggle_pause()
		return

	if match_over or is_busy or get_tree().paused:
		return
	if not _is_current_turn_local_human():
		return
	var pl := logic.players[current_player_id]

	# Keyboard shortcuts (always supported alongside touch!)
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
	elif event.is_action_pressed("toggle_wall"):
		var cur_w := int(pl["walls_left"])
		if cur_w <= 0:
			_set_action_mode(ActionMode.WALL_REMOVE if action_mode != ActionMode.WALL_REMOVE else ActionMode.MOVE)
		else:
			_set_action_mode(ActionMode.WALL if action_mode != ActionMode.WALL else ActionMode.MOVE)
		return
	elif event.is_action_pressed("rotate_wall"):
		if action_mode == ActionMode.WALL or action_mode == ActionMode.POWER_LASER_WALL:
			_toggle_wall_orientation()
		return
	elif event.is_action_pressed("toggle_emotes"):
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
					_update_wall_preview_at_screen(event.position + Vector2(0.0, -26.0))
					if hovered_wall_key != Vector2i(-1, -1):
						selected_wall_key = hovered_wall_key
						_update_hud()
		elif event.index == _active_touch_id:
			_active_touch_id = -1
			var drag_vec: Vector2 = event.position - _touch_start_pos
			if action_mode == ActionMode.MOVE:
				if drag_vec.length() >= 38.0:
					var swipe_dir := Vector2i.ZERO
					if absf(drag_vec.x) >= absf(drag_vec.y):
						swipe_dir = Vector2i(1, 0) if drag_vec.x > 0.0 else Vector2i(-1, 0)
					else:
						swipe_dir = Vector2i(0, 1) if drag_vec.y > 0.0 else Vector2i(0, -1)
					_try_direction_move(swipe_dir)
				else:
					_handle_board_tap(event.position, true)
			elif action_mode == ActionMode.WALL or action_mode == ActionMode.POWER_LASER_WALL:
				if _touch_moved:
					_update_wall_preview_at_screen(event.position + Vector2(0.0, -26.0))
					if hovered_wall_key != Vector2i(-1, -1):
						selected_wall_key = hovered_wall_key
					_update_hud()
				else:
					_handle_board_tap(event.position, true)
			else:
				_handle_board_tap(event.position, true)
		return
	elif event is InputEventScreenDrag:
		if event.index == _active_touch_id:
			_last_touch_time_msec = Time.get_ticks_msec()
			if (event.position - _touch_start_pos).length() >= 14.0:
				_touch_moved = true
			if action_mode == ActionMode.WALL or action_mode == ActionMode.POWER_LASER_WALL:
				_update_wall_preview_at_screen(event.position + Vector2(0.0, -26.0))
				if hovered_wall_key != Vector2i(-1, -1):
					selected_wall_key = hovered_wall_key
					_update_hud()
		return

	# Pointer hover & tap/click on 3D board (ignore emulated mouse events right after touch)
	if (Time.get_ticks_msec() - _last_touch_time_msec) < 350:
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
	if absf(ray_dir.y) < 0.0001:
		return {"hit": false}
	var t := (0.11 - ray_origin.y) / ray_dir.y
	if t <= 0.0:
		return {"hit": false}
	var pt := ray_origin + ray_dir * t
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
			# Generous finger snap to closest valid highlighted move tile
			var best_m := Vector2i(-1, -1)
			var best_d := TILE_SPACING * 0.85
			for m in valid_moves:
				var mw := grid_to_world(m)
				var d := Vector2(pt.x - mw.x, pt.z - mw.z).length()
				if d < best_d:
					best_d = d
					best_m = m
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
		if active_power_id == "dynamite":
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
			var sw_check := logic.can_swap_with_rival(current_player_id, rival_id)
			if bool(sw_check["ok"]):
				_player_commit_power_swap(rival_id)
			else:
				AudioManager.play_sfx("click", 0.0)
				_show_toast(str(sw_check["reason"]), Color(1.0, 0.72, 0.22))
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
			# ANTI-CHEAT FUMIGÈNE NINJA: ZERO secret coordinates transmitted!
			OnlineMultiplayer.submit_match_action({
				"type": "stealth_move",
				"actor_slot": actor_slot,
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

	var hostile_event := event_key in ["wall_block", "laser_wall_block", "trap_hit_banana", "trap_hit_blackhole", "turret_hit", "dynamite_hit", "swap_used"]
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
		await get_tree().create_timer(0.24).timeout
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
			pawn_nodes[player_id].position = grid_to_world(final_target)
		_sync_tile_depressions()
		await get_tree().create_timer(0.22).timeout
		if not is_inside_tree():
			return
	else:
		AudioManager.play_sfx("move")
		# Immediately release the tile the pawn just jumped OFF so it springs back up naturally!
		_release_tile_if_vacated(old_pos, player_id)
		var from_w := grid_to_world_seated(old_pos)
		var to_w := grid_to_world_seated(final_target)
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
		# Tactile weighted touchdown: tile slams deeply (-0.175) then settles firmly under pawn weight (-0.115)!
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

	# Spectators on the bleachers track the live move inside the arena!
	var move_focus_world := grid_to_world(final_target)
	for fin_pl in logic.players:
		var fpid: int = int(fin_pl["id"])
		if bool(fin_pl.get("finished", false)) and pawn_nodes.has(fpid):
			pawn_nodes[fpid].spectate_watch_point(move_focus_world)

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
			GameState.record_stat("gifts_collected", 1)
			_track_human_mission("gift_collected", 1)
		AudioManager.play_sfx("gift")
		_spawn_burst_vfx(grid_to_world(final_target), pinfo.get("color", Color(1.0, 0.84, 0.16)))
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
				AudioManager.play_sfx("banana")
				_trigger_camera_shake(0.14, 0.20)
				if had_baited_gift:
					dialogue_director.propose_direct_line(trap_owner, "Cadeau piégé ! Surprise sous le ruban !", "smug", "Piège Cadeau", Color(1.0, 0.86, 0.16), DialogueDirector.Priority.P1_CRITICAL, logic.players, true)
				else:
					_trigger_rivalry_exchange("banana_slip", trap_owner, player_id, "happy", "dizzy", true)
				_spawn_burst_vfx(grid_to_world(final_target), Color(1.0, 0.88, 0.18))
				var slip_target := logic.compute_banana_slip_target(player_id, 3)
				pl["pos"] = slip_target
				_release_tile_if_vacated(final_target, player_id)
				await pawn_nodes[player_id].animate_slip_to(grid_to_world_seated(slip_target))
				_sync_tile_depressions(slip_target)
			elif ttype == "blackhole":
				AudioManager.play_sfx("blackhole")
				_trigger_camera_shake(0.24, 0.28)
				var bh_w := grid_to_world(final_target)
				VFX_LAB.call("spawn_explosion_energy", vfx_root, bh_w, Color(0.76, 0.20, 1.0), Color(0.22, 0.84, 1.0), 1.05)
				VFX_LAB.call("spawn_lightning_strike", vfx_root, bh_w + Vector3(0, 5.2, 0), bh_w, Color(0.96, 0.98, 1.0), Color(0.74, 0.18, 1.0))
				if had_baited_gift:
					dialogue_director.propose_direct_line(trap_owner, "Trou Noir sous le cadeau ! Bon voyage !", "smug", "Piège Cadeau", Color(0.84, 0.34, 1.0), DialogueDirector.Priority.P1_CRITICAL, logic.players, true)
				else:
					_trigger_rivalry_exchange("black_hole", trap_owner, player_id, "smug", "surprised", true)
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
				AudioManager.play_sfx("swap" if sp_type == "star_portal" else ("dynamite" if sp_type == "magma_geyser" else "gift"), 0.05, 0.82)
				GameState.trigger_haptic(26)
				_spawn_burst_vfx(grid_to_world(pl["pos"]), sp_col)
				_show_toast(str(sp_res.get("toast", "%s active l'arène !")) % pl["display_name"], sp_col)
			if sp_dest != pl["pos"]:
				var prev_sp_pos: Vector2i = pl["pos"]
				pl["pos"] = sp_dest
				if hidden_from_viewer:
					if pawn_nodes.has(player_id):
						pawn_nodes[player_id].position = grid_to_world(sp_dest)
					_sync_tile_depressions()
				else:
					_release_tile_if_vacated(prev_sp_pos, player_id)
					if sp_type == "star_portal":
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
			await get_tree().create_timer(0.32).timeout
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
	AudioManager.play_sfx("wall")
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
	if blocked_id >= 0:
		if player_id == 0 and worst_delta >= 2:
			_track_human_mission("wall_block_detour", 1)
		_trigger_rivalry_exchange("wall_block", player_id, blocked_id, "smug", "angry", true, {"detour": worst_delta})
	elif int(pl.get("walls_left", 0)) == 0:
		dialogue_director.propose_event("last_wall", player_id, -1, logic.players, _build_banter_context())
	else:
		dialogue_director.propose_event("wall_placed", player_id, -1, logic.players, _build_banter_context())
	if player_id == 0:
		_advance_tutorial_if_step(2)

	await get_tree().create_timer(0.28).timeout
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
	await get_tree().create_timer(0.28).timeout

func _execute_power_ninja(player_id: int, power_index: int) -> void:
	var pl := logic.players[player_id]
	pl["powers"].remove_at(power_index)
	pl["stealth_turns"] = GameState.NINJA_DURATION_TURNS
	pl["stealth_last_known_pos"] = pl["pos"]
	pl["powers_used"] += 1
	total_powers_used += 1
	if player_id == 0:
		GameState.record_stat("powers_used", 1)
		GameState.record_stat("ninja_used", 1)
		_track_human_mission("ninja_used", 1)
		_advance_tutorial_if_step(3)
	AudioManager.play_sfx("ninja")
	var nw := grid_to_world(pl["pos"])
	VFX_LAB.call("spawn_ninja_smoke_vanish", vfx_root, nw, Color(0.68, 0.34, 1.0))
	_trigger_camera_shake(0.10, 0.16)
	# Immediately vanish completely from all opponents' view (only the owner can see their translucent ghost!)
	_sync_stealth_visibility()
	if pawn_nodes.has(player_id):
		pawn_nodes[player_id].set_expression("smug", 2.2)
	_update_hud()
	var nearby := _find_nearest_rival(player_id, 6)
	_trigger_rivalry_exchange("ninja_used", player_id, nearby, "smug", "surprised", false)
	await get_tree().create_timer(0.42).timeout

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
		dialogue_director.propose_event("wall_placed", player_id, -1, logic.players, _build_banter_context())
	await get_tree().create_timer(0.30).timeout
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
		await get_tree().create_timer(0.28).timeout
		return
	logic.traps[tile] = {"type": trap_type, "owner": player_id, "ttl": 10}
	_spawn_trap_visual(tile, trap_type, pl["color"])
	_sync_trap_visibility()
	AudioManager.play_sfx("gift" if trap_type == "banana" else "blackhole")
	GameState.trigger_haptic(22)
	var pname: String = GameState.get_power_info(trap_type).get("name", "Piège")
	var under_gift := logic.gifts.has(tile)
	if under_gift and not bool(pl.get("is_bot", true)):
		_show_action_hint("✓ %s dissimulé SOUS le cadeau ! Le prochain rival va tomber dedans !" % pname, Color(1.0, 0.86, 0.18))
	var nearby := _find_nearest_rival(player_id, 5)
	if under_gift:
		dialogue_director.propose_direct_line(player_id, "Un petit cadeau surprise pour le prochain gourmand…", "smug", "Cadeau Piégé", Color(1.0, 0.84, 0.18), DialogueDirector.Priority.P2_IMPORTANT, logic.players, false)
	else:
		_trigger_rivalry_exchange("trap_placed", player_id, nearby, "smug", "surprised", false)
	await get_tree().create_timer(0.28).timeout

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
		await get_tree().create_timer(0.28).timeout
		return
	logic.turrets[tile] = {"owner": player_id, "ammo": 3, "ttl": 8}
	_spawn_turret_visual(tile, pl["color"], pl["accent"])
	AudioManager.play_sfx("turret_place")
	GameState.trigger_haptic(26)
	_spawn_burst_vfx(grid_to_world(tile), Color(0.16, 0.92, 0.86))
	_show_toast("Mitrailleuse déployée par %s ! Gare aux 1 case autour !" % pl["display_name"], Color(0.18, 0.94, 0.86))
	var rivals := logic.get_rivals_in_turret_range(tile, player_id)
	if rivals.is_empty():
		var nearby := _find_nearest_rival(player_id, 5)
		_trigger_rivalry_exchange("turret_placed", player_id, nearby, "smug", "surprised", false)
	await get_tree().create_timer(0.26).timeout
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

	AudioManager.play_sfx("dynamite")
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
	# Knock back any unfinished ENEMY on or within 1 tile of the blast (2v2 allies protected!)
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
			var kb := logic.compute_turret_knockback(oid, tile)
			logic.players[oid]["pos"] = kb
			logic.players[oid]["traps_triggered"] += 1
			await pawn_nodes[oid].animate_turret_hit(grid_to_world(kb))
	elif broken_count > 0:
		_show_toast("BOUM ! La Dynamite de %s pulvérise %d mur(s) !" % [pl["display_name"], broken_count], Color(1.0, 0.40, 0.16))
		dialogue_director.propose_event("hammer_smash", player_id, -1, logic.players, _build_banter_context())
	else:
		_show_toast("BOUM ! Dynamite lancée par %s !" % pl["display_name"], Color(1.0, 0.40, 0.16))
	await get_tree().create_timer(0.28).timeout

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

	# Aim turret head toward target
	if turret_nodes.has(turret_tile):
		var tnode: Node3D = turret_nodes[turret_tile]
		tnode.set_meta("firing", true)
		if tnode.has_meta("head"):
			var head: Node3D = tnode.get_meta("head")
			var dir := target_world - turret_world
			dir.y = 0.0
			if dir.length() > 0.01:
				head.rotation.y = atan2(dir.x, dir.z)

	AudioManager.play_sfx("turret_fire")
	_trigger_camera_shake(0.20, 0.26)
	VFX_LAB.call("spawn_plasma_projectile", vfx_root, turret_world, target_world, Color(0.18, 0.94, 1.0), 0.22)
	await get_tree().create_timer(0.24).timeout
	if not is_inside_tree():
		return

	AudioManager.play_sfx("turret_hit")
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
		await pawn_nodes[target_player_id].animate_turret_hit(grid_to_world(kb_tile))
	else:
		target_pl["stunned_turns"] = 1
		_show_toast("RAT-TAT-TAT ! %s est étourdi pour 1 tour !" % target_pl["display_name"], Color(1.0, 0.48, 0.18))
		_trigger_rivalry_exchange("turret_hit", owner_id, target_player_id, "smug", "dizzy", true)
		await pawn_nodes[target_player_id].animate_turret_hit(grid_to_world(old_pos))

	# Consume 1 ammo; remove turret when empty
	if logic.turrets.has(turret_tile):
		tinfo["ammo"] = int(tinfo["ammo"]) - 1
		if turret_nodes.has(turret_tile):
			turret_nodes[turret_tile].set_meta("firing", false)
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
	await get_tree().create_timer(0.28).timeout
	if not is_inside_tree():
		return

	if logic.remove_wall(k, horiz):
		AudioManager.play_sfx("hammer")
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
	await get_tree().create_timer(0.32).timeout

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

	AudioManager.play_sfx("swap")
	GameState.trigger_haptic(34)
	_trigger_cam_focus((grid_to_world(p_pos) + grid_to_world(r_pos)) * 0.5, 0.22, 0.52)
	_trigger_camera_shake(0.18, 0.24)
	_show_toast("Échange ! %s et %s inversent leurs positions !" % [pl["display_name"], rv["display_name"]], Color(0.22, 0.90, 1.0))
	var pw := grid_to_world(p_pos)
	var rw := grid_to_world(r_pos)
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
	var half_span: float = TILE_SPACING * 4.5 + 0.36
	var is_y_goal := str(pl.get("goal_axis", "y")) == "y"
	var dir_sign := 1.0 if int(pl.get("goal_val", 8)) == 8 else -1.0
	if is_y_goal:
		return Vector3(0.0, 0.56, dir_sign * half_span)
	return Vector3(dir_sign * half_span, 0.56, 0.0)

func _on_player_finished_camp(player_id: int) -> void:
	if match_over or logic.is_player_finished(player_id):
		return
	var pl := logic.players[player_id]
	var arrival_world := grid_to_world(pl["pos"])
	var rank := logic.mark_player_finished(player_id)
	var rank_lbl := _format_rank_label(rank)

	if rank == 1:
		AudioManager.play_sfx("victory", 0.0)
		GameState.trigger_haptic(70)
		_trigger_cam_focus(arrival_world, 0.34, 0.95)
		if DisplayServer.get_name() != "headless":
			Engine.time_scale = 0.42
			await get_tree().create_timer(0.34, true, false, true).timeout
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

	var shout := "1er ! VICTOIRE !" if rank == 1 else ("%s place ! Arrivé !" % rank_lbl)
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
		await get_tree().create_timer(0.60).timeout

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
		return "Balance ton %s maintenant !" % pname

	# Check nearby mystery gift crate (<= 2 Manhattan distance)
	for gtile in logic.gifts:
		var gt: Vector2i = gtile
		if absi(gt.x - ppos.x) + absi(gt.y - ppos.y) <= 2:
			return "Chope le cadeau (?) juste à côté !"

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
		return "Bloque %s avec un mur (%d cases) !" % [str(logic.players[closest_rival]["name"]), closest_rd]

	var camp_dir := "SUD"
	if str(pl.get("goal_axis", "y")) == "y":
		camp_dir = "SUD" if int(pl.get("goal_val", 8)) == 8 else "NORD"
	else:
		camp_dir = "EST" if int(pl.get("goal_val", 8)) == 8 else "OUEST"
	if my_d <= 2:
		return "Plus que %d cases vers le %s, fonce !" % [my_d, camp_dir]
	return "Fonce tout droit vers le %s !" % camp_dir

func _assign_bot_finisher_stance(finisher_id: int, unfinished: Array[int]) -> void:
	# Finished bots stay QUIET after their arrival celebration so they never pollute active match dialogue!
	var fpl := logic.players[finisher_id]
	var cid: String = str(fpl.get("char_id", "bleu"))
	var laugh_chance := 0.65 if cid in ["jaune", "bleu"] else 0.38
	if randf() < laugh_chance or unfinished.is_empty():
		_cheer_stances[finisher_id] = {"mode": "laugh", "target_id": -1}
	else:
		var pick := unfinished[randi() % unfinished.size()]
		_cheer_stances[finisher_id] = {"mode": "cheer", "target_id": pick}

func _emit_finisher_line(finisher_id: int, mode: String, target_id: int, is_tip: bool) -> void:
	if match_over or finisher_id < 0 or finisher_id >= logic.players.size():
		return
	var line := ""
	var expr := "happy"
	var tag := "Supporter"
	var col := Color(1.0, 0.86, 0.24)
	if mode == "laugh" or target_id < 0 or logic.is_player_finished(target_id):
		var roasts := [
			"Battez-vous pour la 2e place ! 😂",
			"Popcorn prêt, continuez ! 🍿",
			"Vous êtes encore là-bas ?! 😂",
			"Je bronze sur le podium moi !",
			"Allez les tortues, plus vite !",
		]
		line = roasts[randi() % roasts.size()]
		expr = "smug"
		tag = "Moquerie"
		col = Color(1.0, 0.62, 0.18)
		if pawn_nodes.has(finisher_id):
			pawn_nodes[finisher_id].animate_laugh()
	elif is_tip:
		var tname: String = str(logic.players[target_id]["name"])
		line = "%s : %s" % [tname, _generate_tactical_tip(target_id)]
		expr = "smug"
		tag = "Astuce !"
		col = Color(0.24, 0.90, 1.0)
	else:
		var tname: String = str(logic.players[target_id]["name"])
		var cheers := [
			"Allez %s, écrase-les !" % tname,
			"Je suis avec toi %s ! 💪" % tname,
			"Montre-leur %s, tu vas gérer !" % tname,
			"Go %s ! Fais-les rager !" % tname,
		]
		line = cheers[randi() % cheers.size()]
		expr = "happy"
		tag = "Supporter"
		col = Color(0.26, 0.94, 0.44)
		if pawn_nodes.has(finisher_id):
			pawn_nodes[finisher_id].animate_celebrate()

	dialogue_director.propose_direct_line(
		finisher_id, line, expr, tag, col,
		DialogueDirector.Priority.P3_FUN, logic.players, false
	)
	# Supported racer reacts happily to encouragement or tactical advice!
	if mode == "cheer" and target_id >= 0 and not logic.is_player_finished(target_id) and pawn_nodes.has(target_id):
		pawn_nodes[target_id].set_expression("happy" if not is_tip else "smug", 2.0)

func _maybe_trigger_finished_spectator_banter() -> void:
	# Intentionally silent: finished players must NEVER spam or interrupt active racers' dialogue!
	return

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
	if GameState.game_mode == "ranked":
		ranked_res = GameState.record_ranked_result(human_won, human_rank, total_p)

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
		"key_moment": key_msg,
		"key_actor_char_id": key_cid,
		"key_actor_name": key_actor,
	}
	if OnlineMultiplayer != null and OnlineMultiplayer.is_online_match:
		OnlineMultiplayer.mark_online_match_finished()
	await get_tree().create_timer(0.75).timeout
	if not is_inside_tree():
		return
	ReplayRecorder.stop_recording()
	await get_tree().create_timer(0.45).timeout
	if is_inside_tree():
		get_tree().change_scene_to_file("res://scenes/VictoryScreen.tscn")

# ==============================================================================
# 3D VISUALS: WALLS, GIFTS, TRAPS, HIGHLIGHTS, VFX
# ==============================================================================

func _spawn_laser_wall_visual(wx: int, wy: int, horizontal: bool, owner_col: Color) -> void:
	var tag := BoardLogic.make_wall_tag(Vector2i(wx, wy), horizontal)
	var root := Node3D.new()
	root.position = wall_to_world(wx, wy)
	walls_root.add_child(root)
	wall_nodes[tag] = root

	var wall_len := TILE_SPACING * 2.0 - 0.16
	var neon_col := Color(0.12, 0.94, 1.0).lerp(owner_col, 0.22)
	var post_mat := ShaderMaterial.new()
	post_mat.shader = ACCESSORY_PBR_SHADER
	post_mat.set_shader_parameter("albedo_color", Color(0.14, 0.16, 0.24))
	post_mat.set_shader_parameter("material_class", 4)
	post_mat.set_shader_parameter("pattern_scale", 130.0)
	post_mat.set_shader_parameter("relief_strength", 0.06)
	post_mat.set_shader_parameter("roughness_val", 0.26)
	post_mat.set_shader_parameter("metallic_val", 0.92)

	var core_mat := StandardMaterial3D.new()
	core_mat.albedo_color = Color(neon_col.r, neon_col.g, neon_col.b, 0.38)
	core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	core_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	core_mat.emission_enabled = true
	core_mat.emission = neon_col
	core_mat.emission_energy_multiplier = 2.2
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var beam_mat := StandardMaterial3D.new()
	beam_mat.albedo_color = Color(0.86, 0.99, 1.0)
	beam_mat.emission_enabled = true
	beam_mat.emission = neon_col.lightened(0.32)
	beam_mat.emission_energy_multiplier = 3.2
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	# Translucent laser energy curtain
	var curtain := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(wall_len - 0.14, 0.56, 0.06) if horizontal else Vector3(0.06, 0.56, wall_len - 0.14)
	curtain.mesh = cm
	curtain.material_override = core_mat
	curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(curtain)

	# 3 crisp horizontal laser emitter beams
	var beam_m := CylinderMesh.new()
	beam_m.top_radius = 0.022
	beam_m.bottom_radius = 0.022
	beam_m.height = wall_len - 0.12
	for by in [-0.18, 0.02, 0.22]:
		var bm := MeshInstance3D.new()
		bm.mesh = beam_m
		bm.material_override = beam_mat
		bm.position = Vector3(0, float(by), 0)
		bm.rotation_degrees = Vector3(0, 0, 90) if horizontal else Vector3(90, 0, 0)
		bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(bm)

	# Armored Cyber Laser Emitter End-Posts with glowing tops
	var post_m := CylinderMesh.new()
	post_m.top_radius = 0.11
	post_m.bottom_radius = 0.13
	post_m.height = 0.72
	var cap_m := SphereMesh.new()
	cap_m.radius = 0.08
	cap_m.height = 0.14
	for end_s in [-1.0, 1.0]:
		var es: float = float(end_s)
		var ppos := Vector3(es * (wall_len * 0.48), 0.02, 0.0) if horizontal else Vector3(0.0, 0.02, es * (wall_len * 0.48))
		var post := MeshInstance3D.new()
		post.mesh = post_m
		post.material_override = post_mat
		post.position = ppos
		root.add_child(post)
		var cap := MeshInstance3D.new()
		cap.mesh = cap_m
		cap.material_override = beam_mat
		cap.position = ppos + Vector3(0, 0.36, 0)
		cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(cap)

	root.scale = Vector3(1.0, 0.08, 1.0)
	var tw := create_tween()
	tw.tween_property(root, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	VFX_LAB.call("spawn_shockwave", vfx_root, Vector3(root.position.x, 0.14, root.position.z), neon_col, 1.65, 0.34)

func _spawn_wall_visual(wx: int, wy: int, horizontal: bool, col: Color, accent: Color) -> void:
	var tag := ("h_%d_%d" if horizontal else "v_%d_%d") % [wx, wy]
	var root := Node3D.new()
	root.position = wall_to_world(wx, wy)
	walls_root.add_child(root)
	wall_nodes[tag] = root

	var wall_len := TILE_SPACING * 2.0 - 0.16
	var main_sz := Vector3(wall_len, 0.64, 0.18) if horizontal else Vector3(0.18, 0.64, wall_len)
	var rim_sz := Vector3(wall_len - 0.08, 0.08, 0.12) if horizontal else Vector3(0.12, 0.08, wall_len - 0.08)

	# Sculpted vibrant hero armored barrier body + glowing accent energy crest + brushed metallic end-posts!
	var main_mat := _make_board_pbr_mat(col, 0.34, 0.12, 0.0, 0.0, 34.0, 0.16)
	var post_mat := ShaderMaterial.new()
	post_mat.shader = ACCESSORY_PBR_SHADER
	post_mat.set_shader_parameter("albedo_color", Color(0.86, 0.90, 0.96))
	post_mat.set_shader_parameter("material_class", 4)
	post_mat.set_shader_parameter("pattern_scale", 130.0)
	post_mat.set_shader_parameter("relief_strength", 0.06)
	post_mat.set_shader_parameter("roughness_val", 0.26)
	post_mat.set_shader_parameter("metallic_val", 0.88)

	var rim_mat := ShaderMaterial.new()
	rim_mat.shader = ACCESSORY_PBR_SHADER
	rim_mat.set_shader_parameter("albedo_color", accent.lerp(Color(1.0, 0.88, 0.28), 0.25))
	rim_mat.set_shader_parameter("material_class", 4)
	rim_mat.set_shader_parameter("pattern_scale", 130.0)
	rim_mat.set_shader_parameter("relief_strength", 0.06)
	rim_mat.set_shader_parameter("roughness_val", 0.22)
	rim_mat.set_shader_parameter("metallic_val", 0.84)
	rim_mat.set_shader_parameter("emission_strength", 0.58)

	var mi := MeshInstance3D.new()
	mi.mesh = _build_beveled_box_mesh(main_sz, 0.042)
	mi.material_override = main_mat
	root.add_child(mi)

	var rim := MeshInstance3D.new()
	rim.mesh = _build_beveled_box_mesh(rim_sz, 0.022)
	rim.material_override = rim_mat
	rim.position = Vector3(0, 0.34, 0)
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(rim)

	# Metallic sculpted end-posts grounding each barrier cleanly into the grout intersections
	var post_m := CylinderMesh.new()
	post_m.top_radius = 0.105
	post_m.bottom_radius = 0.120
	post_m.height = 0.70
	post_m.radial_segments = 14
	for end_s in [-1.0, 1.0]:
		var es: float = float(end_s)
		var post := MeshInstance3D.new()
		post.mesh = post_m
		post.material_override = post_mat
		post.position = Vector3(es * (wall_len * 0.48), 0.02, 0.0) if horizontal else Vector3(0.0, 0.02, es * (wall_len * 0.48))
		root.add_child(post)

	# Weighty Nintendo sky-slam impact with elastic bounce & radial dust shockwave!
	var final_pos := root.position
	root.position = final_pos + Vector3(0.0, 1.45, 0.0)
	root.scale = Vector3(0.92, 1.18, 0.92)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(root, "position", final_pos, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(root, "scale", Vector3(1.08, 0.84, 1.08), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func() -> void:
		if is_inside_tree():
			_spawn_landing_dust_vfx(Vector3(final_pos.x, 0.13, final_pos.z), col, 1.45)
			VFX_LAB.call("spawn_shockwave", vfx_root, Vector3(final_pos.x, 0.12, final_pos.z), col, 1.55, 0.30)
			VFX_LAB.call("spawn_impact_decal", vfx_root, Vector3(final_pos.x, 0.12, final_pos.z), Color(0.18, 0.14, 0.22), 0.95, 7.0)
	)
	tw.tween_property(root, "scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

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
	var puff_m := SphereMesh.new()
	puff_m.radius = 0.085 * radius_mult
	puff_m.height = 0.12 * radius_mult
	puff_m.radial_segments = 8
	puff_m.rings = 5
	var dust_mat := StandardMaterial3D.new()
	dust_mat.albedo_color = tint.lerp(Color(0.96, 0.95, 1.0), 0.72)
	dust_mat.albedo_color.a = 0.68
	dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust_mat.roughness = 0.92
	for i in range(6):
		var ang := float(i) * TAU / 6.0 + randf_range(-0.2, 0.2)
		var p := MeshInstance3D.new()
		p.mesh = puff_m
		p.material_override = dust_mat
		p.position = Vector3(world_pos.x, 0.14, world_pos.z) + Vector3(cos(ang) * 0.16 * radius_mult, 0.0, sin(ang) * 0.16 * radius_mult)
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vfx_root.add_child(p)
		var dest := p.position + Vector3(cos(ang) * 0.42 * radius_mult, randf_range(0.08, 0.22), sin(ang) * 0.42 * radius_mult)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(p, "position", dest, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(p, "scale", Vector3(0.04, 0.04, 0.04), 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(p.queue_free)

func _spawn_confetti_vfx(world_pos: Vector3) -> void:
	var conf_m := BoxMesh.new()
	conf_m.size = Vector3(0.11, 0.025, 0.08)
	var palette := [Color(1.0, 0.84, 0.14), Color(0.18, 0.76, 1.0), Color(1.0, 0.24, 0.44), Color(0.26, 0.94, 0.36)]
	for i in range(14):
		var cm := StandardMaterial3D.new()
		cm.albedo_color = palette[i % palette.size()]
		cm.roughness = 0.35
		cm.emission_enabled = true
		cm.emission = cm.albedo_color
		cm.emission_energy_multiplier = 0.35
		var c := MeshInstance3D.new()
		c.mesh = conf_m
		c.material_override = cm
		c.position = world_pos
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vfx_root.add_child(c)
		var ang := float(i) * TAU / 14.0 + randf_range(-0.25, 0.25)
		var apex := world_pos + Vector3(cos(ang) * randf_range(0.55, 1.25), randf_range(0.75, 1.45), sin(ang) * randf_range(0.55, 1.25))
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(c, "position", apex, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "rotation_degrees", Vector3(randf_range(-420, 420), randf_range(-420, 420), randf_range(-420, 420)), 0.56)
		tw.chain().set_parallel(true)
		tw.tween_property(c, "position:y", 0.14, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(c, "scale", Vector3(0.02, 0.02, 0.02), 0.28)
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

func _sync_gift_visuals() -> void:
	for existing in gift_nodes.keys():
		if not logic.gifts.has(existing):
			gift_nodes[existing].queue_free()
			gift_nodes.erase(existing)
	for gpos in logic.gifts:
		if gift_nodes.has(gpos):
			continue
		var preset_power: String = str(logic.gifts[gpos])
		var gn := Node3D.new()
		gn.position = grid_to_world(gpos) + Vector3(0, 0.32, 0)
		gifts_root.add_child(gn)
		gift_nodes[gpos] = gn

		if preset_power != "":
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
			# AAA Nintendo/Mario-style Beveled Radiant Mystery Gift Crate (?) with real cast shadows + grounded AO!
			var box_mat := _make_board_pbr_mat(Color(0.56, 0.14, 0.96), 0.26, 0.12, 0.20, 0.24, 34.0, 0.22)
			var ribbon_mat := ShaderMaterial.new()
			ribbon_mat.shader = ACCESSORY_PBR_SHADER
			ribbon_mat.set_shader_parameter("albedo_color", Color(1.0, 0.82, 0.12))
			ribbon_mat.set_shader_parameter("material_class", 4)
			ribbon_mat.set_shader_parameter("pattern_scale", 140.0)
			ribbon_mat.set_shader_parameter("relief_strength", 0.06)
			ribbon_mat.set_shader_parameter("roughness_val", 0.22)
			ribbon_mat.set_shader_parameter("metallic_val", 0.92)
			ribbon_mat.set_shader_parameter("emission_strength", 0.34)

			var cube := MeshInstance3D.new()
			cube.mesh = _build_beveled_box_mesh(Vector3(0.48, 0.48, 0.48), 0.055)
			cube.material_override = box_mat
			cube.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			gn.add_child(cube)

			var r1 := MeshInstance3D.new()
			r1.mesh = _build_beveled_box_mesh(Vector3(0.51, 0.51, 0.11), 0.018)
			r1.material_override = ribbon_mat
			r1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			gn.add_child(r1)

			var r2 := MeshInstance3D.new()
			r2.mesh = _build_beveled_box_mesh(Vector3(0.11, 0.51, 0.51), 0.018)
			r2.material_override = ribbon_mat
			r2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			gn.add_child(r2)

			var bow := MeshInstance3D.new()
			var bow_m := TorusMesh.new()
			bow_m.inner_radius = 0.055
			bow_m.outer_radius = 0.125
			bow.mesh = bow_m
			bow.material_override = ribbon_mat
			bow.position = Vector3(0, 0.27, 0)
			bow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			gn.add_child(bow)

			# Grounded contact shadow directly beneath the hovering gift crate!
			var gsh := MeshInstance3D.new()
			var gsh_m := CylinderMesh.new()
			gsh_m.top_radius = 0.34
			gsh_m.bottom_radius = 0.34
			gsh_m.height = 0.012
			gsh_m.radial_segments = 20
			var gsh_mat := StandardMaterial3D.new()
			gsh_mat.albedo_color = Color(0.03, 0.02, 0.10, 0.36)
			gsh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			gsh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			gsh.mesh = gsh_m
			gsh.material_override = gsh_mat
			gsh.position = Vector3(0.0, -0.30, 0.0)
			gsh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			gn.add_child(gsh)

func _spawn_turret_visual(tile: Vector2i, owner_col: Color, accent_col: Color) -> void:
	_remove_turret_visual(tile)
	var root := Node3D.new()
	root.position = grid_to_world(tile) + Vector3(0, 0.04, 0)
	root.set_meta("firing", false)
	turrets_root.add_child(root)
	turret_nodes[tile] = root

	var metal_mat := StandardMaterial3D.new()
	metal_mat.albedo_color = Color(0.24, 0.28, 0.36)
	metal_mat.metallic = 0.65
	metal_mat.roughness = 0.26

	var team_mat := StandardMaterial3D.new()
	team_mat.albedo_color = owner_col
	team_mat.roughness = 0.24
	team_mat.emission_enabled = true
	team_mat.emission = accent_col
	team_mat.emission_energy_multiplier = 0.35

	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = Color(0.14, 0.96, 0.92)
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(0.14, 0.96, 0.92)
	glow_mat.emission_energy_multiplier = 1.4

	# Subtle 1-tile range indicator ring on floor
	var range_ring := MeshInstance3D.new()
	var rtm := TorusMesh.new()
	rtm.inner_radius = 0.42
	rtm.outer_radius = 0.47
	var range_mat := StandardMaterial3D.new()
	range_mat.albedo_color = Color(0.14, 0.94, 0.88, 0.55)
	range_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	range_mat.emission_enabled = true
	range_mat.emission = Color(0.14, 0.94, 0.88)
	range_mat.emission_energy_multiplier = 0.9
	range_ring.mesh = rtm
	range_ring.material_override = range_mat
	range_ring.scale = Vector3(1.0, 0.22, 1.0)
	range_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(range_ring)

	# Tripod base
	var base := MeshInstance3D.new()
	var bcm := CylinderMesh.new()
	bcm.top_radius = 0.14
	bcm.bottom_radius = 0.28
	bcm.height = 0.22
	base.mesh = bcm
	base.material_override = metal_mat
	base.position = Vector3(0, 0.12, 0)
	root.add_child(base)

	# Rotating turret head + twin barrels
	var head := Node3D.new()
	head.position = Vector3(0, 0.34, 0)
	root.add_child(head)
	root.set_meta("head", head)

	var body := MeshInstance3D.new()
	var bbm := BoxMesh.new()
	bbm.size = Vector3(0.32, 0.24, 0.36)
	body.mesh = bbm
	body.material_override = team_mat
	head.add_child(body)

	var sensor := MeshInstance3D.new()
	var ssm := SphereMesh.new()
	ssm.radius = 0.08
	ssm.height = 0.16
	sensor.mesh = ssm
	sensor.material_override = glow_mat
	sensor.position = Vector3(0, 0.14, 0.04)
	head.add_child(sensor)

	var barrel_m := CylinderMesh.new()
	barrel_m.top_radius = 0.042
	barrel_m.bottom_radius = 0.048
	barrel_m.height = 0.42
	for bx in [-0.085, 0.085]:
		var b := MeshInstance3D.new()
		b.mesh = barrel_m
		b.material_override = metal_mat
		b.position = Vector3(bx, 0.0, 0.28)
		b.rotation_degrees = Vector3(90, 0, 0)
		head.add_child(b)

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
	if unmasked:
		GameState.trigger_haptic(40)
		_trigger_cam_focus(grid_to_world(pl["pos"]), 0.24, 0.50)
		dialogue_director.propose_direct_line(
			player_id,
			"DÉMASQUÉ !! Oups !",
			"surprised",
			"Démasqué !",
			Color(1.0, 0.42, 0.22),
			DialogueDirector.Priority.P1_CRITICAL,
			logic.players,
			false
		)
	else:
		dialogue_director.propose_direct_line(
			player_id,
			"Coucou, je suis là !",
			"smug",
			"Réapparition !",
			pl["accent"],
			DialogueDirector.Priority.P2_IMPORTANT,
			logic.players,
			false
		)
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
		var allow_gift := (active_power_id != "turret")
		var col := Color(1.0, 0.32, 0.16) if active_power_id == "dynamite" else (Color(0.16, 0.94, 0.88) if active_power_id == "turret" else (Color(1.0, 0.86, 0.18) if active_power_id == "banana" else Color(0.84, 0.30, 1.0)))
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
				var sw_ok: bool = bool(logic.can_swap_with_rival(current_player_id, oid)["ok"])
				_add_tile_highlight(other["pos"], Color(0.24, 0.94, 1.0) if sw_ok else Color(1.0, 0.72, 0.22), 0.72 if sw_ok else 0.45)
	elif action_mode == ActionMode.POWER_WALL:
		var adj := logic.get_adjacent_walls(pl["pos"], false)
		for w in adj:
			_add_wall_highlight(w["key"], w["horizontal"], Color(1.0, 0.50, 0.14))

func _add_tile_highlight(tile: Vector2i, col: Color, alpha: float = 0.65) -> void:
	var holder := Node3D.new()
	holder.position = grid_to_world(tile) + Vector3(0, 0.032, 0)
	highlights_root.add_child(holder)

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(TILE_SPACING - 0.16, 0.045, TILE_SPACING - 0.16)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(col.r, col.g, col.b, clampf(alpha * 0.88, 0.28, 0.86))
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.25
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 0.72
	mi.mesh = bm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mi)

	# Crisp dark-contrasted neon border ring so valid tiles POP vividly on any arena floor!
	var rim := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 0.36
	rm.outer_radius = 0.43
	rm.rings = 16
	rm.ring_segments = 8
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = col.lightened(0.35)
	rmat.emission_enabled = true
	rmat.emission = col.lightened(0.25)
	rmat.emission_energy_multiplier = 1.25
	rim.mesh = rm
	rim.material_override = rmat
	rim.position = Vector3(0.0, 0.026, 0.0)
	rim.scale = Vector3(1.0, 0.22, 1.0)
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(rim)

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
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 1.8
	var sm := SphereMesh.new()
	sm.radius = 0.09
	sm.height = 0.18
	for i in range(10):
		var p := MeshInstance3D.new()
		p.mesh = sm
		p.material_override = mat
		p.position = world_pos + Vector3(0, 0.35, 0)
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vfx_root.add_child(p)
		var ang := float(i) * TAU / 10.0
		var dest := world_pos + Vector3(cos(ang) * 0.95, randf_range(0.6, 1.35), sin(ang) * 0.95)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(p, "position", dest, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(p, "scale", Vector3(0.02, 0.02, 0.02), 0.42)
		tw.chain().tween_callback(p.queue_free)

# ==============================================================================
# MOBILE-FIRST RESPONSIVE HUD & EXPRESSION EMOTE BUBBLES
# ==============================================================================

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
	root_margin.add_theme_constant_override("margin_left", 14)
	root_margin.add_theme_constant_override("margin_right", 14)
	root_margin.add_theme_constant_override("margin_top", 10)
	root_margin.add_theme_constant_override("margin_bottom", 10)
	hud_layer.add_child(root_margin)

	var outer_vbox := VBoxContainer.new()
	outer_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer_vbox.add_theme_constant_override("separation", 6)
	root_margin.add_child(outer_vbox)

	# --- TOP BAR: PLAYER CARDS + TIMER + PAUSE ---
	var top_bar := HBoxContainer.new()
	top_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	top_bar.add_theme_constant_override("separation", 8)
	outer_vbox.add_child(top_bar)

	var cards_holder := HBoxContainer.new()
	cards_holder.name = "CardsHolder"
	cards_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cards_holder.add_theme_constant_override("separation", 6)
	top_bar.add_child(cards_holder)

	var top_spacer := Control.new()
	top_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(top_spacer)

	# Online / LAN live connection status badge (visible only in real multiplayer matches)
	_online_badge_panel = PanelContainer.new()
	_online_badge_panel.visible = false
	_online_badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_online_badge_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_online_badge_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.08, 0.24, 0.22, 0.94), Color(0.24, 0.96, 0.64), 14, 2, 10, 5, 4
	))
	top_bar.add_child(_online_badge_panel)
	_online_badge_lbl = Label.new()
	_online_badge_lbl.text = "✓ EN LIGNE"
	_online_badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_label_style(_online_badge_lbl, 12, Color(0.54, 1.0, 0.74), true, 2)
	_online_badge_panel.add_child(_online_badge_lbl)

	# AAA Glossy Turn & Timer Pill
	var timer_panel := PanelContainer.new()
	timer_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	timer_panel.custom_minimum_size = Vector2(214, 0)
	timer_panel.add_theme_stylebox_override("panel", UITheme.make_aaa_9slice("card_side_gold.png", 26.0, 22.0, 14.0, 7.0, 14.0, 9.0))
	top_bar.add_child(timer_panel)

	var tv := VBoxContainer.new()
	tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_theme_constant_override("separation", 3)
	timer_panel.add_child(tv)

	var tr_top := HBoxContainer.new()
	tr_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tv.add_child(tr_top)

	turn_label = Label.new()
	turn_label.text = "Tour de Bleu"
	turn_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_label_style(turn_label, 15, Color.WHITE, true, 3)
	tr_top.add_child(turn_label)

	timer_label = Label.new()
	timer_label.text = "%ds" % int(GameState.get_turn_duration())
	UITheme.apply_label_style(timer_label, 18, Color(0.45, 0.96, 1.0), true, 3)
	tr_top.add_child(timer_label)

	timer_bar = ProgressBar.new()
	timer_bar.min_value = 0.0
	timer_bar.max_value = GameState.get_turn_duration()
	timer_bar.value = GameState.get_turn_duration()
	timer_bar.show_percentage = false
	timer_bar.custom_minimum_size = Vector2(0, 10)
	timer_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t_bg := StyleBoxFlat.new()
	t_bg.bg_color = Color(0.08, 0.04, 0.24, 0.95)
	t_bg.set_corner_radius_all(5)
	var t_fill := StyleBoxFlat.new()
	t_fill.bg_color = Color(0.18, 0.88, 1.0, 1.0)
	t_fill.set_corner_radius_all(5)
	timer_bar.add_theme_stylebox_override("background", t_bg)
	timer_bar.add_theme_stylebox_override("fill", t_fill)
	tv.add_child(timer_bar)

	# AAA Circular Action Buttons matching Home Screen top-right design language!
	var chat_btn := _make_hud_circle_btn("💬", 50, func():
		AudioManager.play_sfx("click")
		_rebuild_emotes_popup()
		emotes_popup.visible = not emotes_popup.visible
	)
	top_bar.add_child(chat_btn)

	var pause_btn := _make_hud_circle_btn("||", 50, _toggle_pause)
	top_bar.add_child(pause_btn)

	var exit_btn := _make_hud_circle_btn("←", 50, _open_quit_confirmation)
	top_bar.add_child(exit_btn)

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

	# Open transparent center spacer so the 3D arena is 100% unobstructed (dialogues ONLY, zero commentary banners!)
	var mid_arena_spacer := Control.new()
	mid_arena_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_arena_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer_vbox.add_child(mid_arena_spacer)

	# In-world sequential Speech Bubble anchored directly above the active speaker's 3D head!
	speech_bubble = SpeechBubble3D.new()
	bubble_layer.add_child(speech_bubble)

	# Compact non-intrusive Action Feedback Hint Pill (explains button actions, gift-traps & Pass-and-Play turns!)
	_action_hint_panel = PanelContainer.new()
	_action_hint_panel.visible = false
	_action_hint_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_action_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_action_hint_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.10, 0.06, 0.30, 0.96), UITheme.COL_BORDER_GOLD, 16, 2, 18, 7, 8
	))
	outer_vbox.add_child(_action_hint_panel)
	_action_hint_lbl = Label.new()
	_action_hint_lbl.text = ""
	_action_hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_label_style(_action_hint_lbl, 14, Color(1.0, 0.95, 0.72), true, 2)
	_action_hint_panel.add_child(_action_hint_lbl)

	# Floating Tactical Wall Detour Pill (ONLY visible while previewing a Wall or Laser Wall!)
	_wall_tactic_pill = PanelContainer.new()
	_wall_tactic_pill.visible = false
	_wall_tactic_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_wall_tactic_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wall_tactic_pill.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.10, 0.06, 0.30, 0.95), Color(0.22, 0.92, 1.0), 14, 2, 16, 6, 6
	))
	outer_vbox.add_child(_wall_tactic_pill)
	_wall_tactic_lbl = Label.new()
	_wall_tactic_lbl.text = ""
	_wall_tactic_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_label_style(_wall_tactic_lbl, 14, Color(1.0, 0.92, 0.32), true, 2)
	_wall_tactic_pill.add_child(_wall_tactic_lbl)

	# Emotes Popover (with character expression portraits!)
	emotes_popup = PanelContainer.new()
	emotes_popup.visible = false
	emotes_popup.size_flags_horizontal = Control.SIZE_SHRINK_END
	emotes_popup.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.14, 0.07, 0.32, 0.96),
		Color(1.0, 0.78, 0.22),
		16, 2, 10, 8, 8
	))
	outer_vbox.add_child(emotes_popup)

	emotes_row = HBoxContainer.new()
	emotes_row.add_theme_constant_override("separation", 8)
	emotes_popup.add_child(emotes_row)

	# --- AAA GLOSSY BOTTOM ACTION DOCK ---
	var bottom_dock := PanelContainer.new()
	bottom_dock.add_theme_stylebox_override("panel", UITheme.make_aaa_9slice("card_profile.png", 30.0, 24.0, 14.0, 8.0, 14.0, 10.0))
	outer_vbox.add_child(bottom_dock)

	var dock_stack := VBoxContainer.new()
	dock_stack.add_theme_constant_override("separation", 0)
	bottom_dock.add_child(dock_stack)

	var dock_row := HBoxContainer.new()
	dock_row.add_theme_constant_override("separation", 10)
	dock_row.alignment = BoxContainer.ALIGNMENT_CENTER
	dock_stack.add_child(dock_row)
	_dock_play_row = dock_row

	_human_cheer_bar = HBoxContainer.new()
	_human_cheer_bar.add_theme_constant_override("separation", 8)
	_human_cheer_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_human_cheer_bar.visible = false
	dock_stack.add_child(_human_cheer_bar)

	# 1. Bouger (Move mode)
	btn_move_mode = Button.new()
	btn_move_mode.text = "Bouger"
	btn_move_mode.custom_minimum_size = Vector2(114, 56)
	btn_move_mode.pressed.connect(func(): _set_action_mode(ActionMode.MOVE))
	dock_row.add_child(btn_move_mode)

	# 2. Mur / Retirer mur + Contextual Rotate + Confirm + Cancel
	btn_wall_mode = Button.new()
	btn_wall_mode.text = "Mur"
	btn_wall_mode.custom_minimum_size = Vector2(126, 56)
	btn_wall_mode.pressed.connect(_on_wall_mode_pressed)
	dock_row.add_child(btn_wall_mode)

	btn_wall_orient = Button.new()
	btn_wall_orient.text = "Pivoter (H)"
	btn_wall_orient.custom_minimum_size = Vector2(130, 56)
	btn_wall_orient.visible = false
	UITheme.style_button(btn_wall_orient, Color(0.32, 0.18, 0.64), Color(0.75, 0.56, 1.0), 14, 17)
	btn_wall_orient.pressed.connect(_toggle_wall_orientation)
	dock_row.add_child(btn_wall_orient)

	btn_wall_confirm = Button.new()
	btn_wall_confirm.text = "✓ Poser"
	btn_wall_confirm.custom_minimum_size = Vector2(120, 56)
	btn_wall_confirm.visible = false
	UITheme.style_button(btn_wall_confirm, Color(0.14, 0.72, 0.34), Color(0.62, 1.0, 0.74), 14, 18)
	btn_wall_confirm.pressed.connect(_on_confirm_wall_pressed)
	dock_row.add_child(btn_wall_confirm)

	btn_mode_cancel = Button.new()
	btn_mode_cancel.text = "✕"
	btn_mode_cancel.tooltip_text = "Annuler"
	btn_mode_cancel.custom_minimum_size = Vector2(56, 56)
	btn_mode_cancel.visible = false
	UITheme.style_red_button(btn_mode_cancel, 20, 14)
	btn_mode_cancel.pressed.connect(func(): _set_action_mode(ActionMode.MOVE))
	dock_row.add_child(btn_mode_cancel)

	# 3. Pouvoirs Inventory
	power_slots_box = HBoxContainer.new()
	power_slots_box.add_theme_constant_override("separation", 8)
	power_slots_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	power_slots_box.alignment = BoxContainer.ALIGNMENT_CENTER
	dock_row.add_child(power_slots_box)

	# 4. Emotes Button (AAA Glossy Gold Bevel Pill)
	var emote_btn := Button.new()
	emote_btn.text = "Emotes"
	emote_btn.custom_minimum_size = Vector2(118, 54)
	UITheme.style_gold_button(emote_btn, 17, 18)
	emote_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_rebuild_emotes_popup()
		emotes_popup.visible = not emotes_popup.visible
	)
	dock_row.add_child(emote_btn)

	# Pass-and-Play Anti-Peek Stealth Privacy Curtain (shown ONLY when 2–4 humans share 1 device & Fumigène is active!)
	_pass_privacy_panel = Control.new()
	_pass_privacy_panel.visible = false
	_pass_privacy_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pass_privacy_panel.theme = UITheme.build_theme()
	hud_layer.add_child(_pass_privacy_panel)

	var p_dim := ColorRect.new()
	p_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p_dim.color = Color(0.03, 0.01, 0.12, 0.92)
	_pass_privacy_panel.add_child(p_dim)

	var p_center := CenterContainer.new()
	p_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pass_privacy_panel.add_child(p_center)

	var p_card := PanelContainer.new()
	p_card.custom_minimum_size = Vector2(540, 260)
	p_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.12, 0.06, 0.34, 0.99), UITheme.COL_BORDER_GOLD, 26, 3, 28, 22, 18
	))
	p_center.add_child(p_card)

	var p_v := VBoxContainer.new()
	p_v.alignment = BoxContainer.ALIGNMENT_CENTER
	p_v.add_theme_constant_override("separation", 14)
	p_card.add_child(p_v)

	_pass_privacy_title = Label.new()
	_pass_privacy_title.text = "🥷 PASSE L'APPAREIL"
	_pass_privacy_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_label_style(_pass_privacy_title, 26, Color(1.0, 0.90, 0.28), true, 4)
	p_v.add_child(_pass_privacy_title)

	_pass_privacy_sub = Label.new()
	_pass_privacy_sub.text = "Fumigène Ninja actif ! Seul le joueur concerné doit regarder l'écran."
	_pass_privacy_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pass_privacy_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_label_style(_pass_privacy_sub, 15, Color(0.88, 0.94, 1.0), false, 2)
	p_v.add_child(_pass_privacy_sub)

	var p_go := Button.new()
	p_go.text = "✓  JE SUIS PRÊT — JOUER MON TOUR"
	p_go.custom_minimum_size = Vector2(360, 56)
	p_go.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UITheme.style_gold_button(p_go, 17, 22)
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
	var sb_n := StyleBoxFlat.new()
	sb_n.bg_color = Color(0.14, 0.08, 0.42, 0.94)
	sb_n.border_color = Color(0.64, 0.52, 0.98, 0.94)
	sb_n.set_border_width_all(2)
	sb_n.set_corner_radius_all(diameter / 2)
	sb_n.shadow_color = Color(0.03, 0.01, 0.14, 0.65)
	sb_n.shadow_size = 5
	sb_n.shadow_offset = Vector2(0, 3)
	var sb_h := sb_n.duplicate()
	sb_h.bg_color = Color(0.28, 0.15, 0.68, 0.98)
	sb_h.border_color = UITheme.COL_BORDER_GOLD
	btn.add_theme_stylebox_override("normal", sb_n)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_n)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_font_override("font", UITheme.get_display_font())
	btn.add_theme_font_size_override("font_size", 19)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_constant_override("outline_size", 2)
	btn.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.16, 0.90))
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
		eb.custom_minimum_size = Vector2(168, 48)
		UITheme.style_button(eb, Color(0.32, 0.16, 0.66), Color(0.84, 0.64, 1.0), 14, 15)
		eb.pressed.connect(_on_emote_chosen.bind(em["text"], em["expr"]))
		emotes_row.add_child(eb)

func _get_goal_compass_badge(pl: Dictionary) -> String:
	if str(pl.get("goal_axis", "y")) == "y":
		return "▼ SUD" if int(pl.get("goal_val", 8)) == 8 else "▲ NORD"
	return "► EST" if int(pl.get("goal_val", 8)) == 8 else "◄ OUEST"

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

	var wall_tex: Texture2D = GameState.get_cached_texture("res://assets/ui/icon_wall.png")

	for pl in logic.players:
		var card := PanelContainer.new()
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.custom_minimum_size = Vector2(182, 64)
		cards_holder.add_child(card)
		player_cards.append(card)

		var hbox := HBoxContainer.new()
		hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_theme_constant_override("separation", 6)
		card.add_child(hbox)

		# AAA Circular Ringed LIVE 3D MAWA Portrait (matching the Home Screen circular gold-ring avatar!)
		var av_ring_holder := Control.new()
		av_ring_holder.custom_minimum_size = Vector2(52, 52)
		av_ring_holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		av_ring_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(av_ring_holder)

		var av_ring_bg := PanelContainer.new()
		av_ring_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		av_ring_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var av_col: Color = pl.get("team_color", pl["color"]) if logic.team_mode == "2v2_camp" else pl["color"]
		var av_sb := StyleBoxFlat.new()
		av_sb.bg_color = av_col.darkened(0.32)
		av_sb.border_color = av_col.lightened(0.35)
		av_sb.set_border_width_all(3)
		av_sb.set_corner_radius_all(26)
		av_ring_bg.add_theme_stylebox_override("panel", av_sb)
		av_ring_holder.add_child(av_ring_bg)

		var av := PawnPreview3D.new()
		av.configure_preview(144, false, false)
		av.position = Vector2(3, 3)
		av.size = Vector2(46, 46)
		av.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var av_sh := ShaderMaterial.new()
		av_sh.shader = CIRCLE_AVATAR_SHADER
		av.material = av_sh
		av_ring_holder.add_child(av)
		var pl_cos: Dictionary = pl.get("cosmetics", GameState.get_cosmetics_for_slot_index(int(pl["id"])))
		av.set_preview_character(str(pl["char_id"]), CustomizationCatalog.normalize_loadout(pl_cos), false, false)
		av.set_portrait_mode()
		player_avatars.append(av)

		var info_v := VBoxContainer.new()
		info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info_v.add_theme_constant_override("separation", 2)
		hbox.add_child(info_v)

		var top_name_row := HBoxContainer.new()
		top_name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_name_row.add_theme_constant_override("separation", 4)
		info_v.add_child(top_name_row)

		var name_l := Label.new()
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_l.clip_text = true
		name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var cb_prefix := ("%s " % GameState.get_colorblind_symbol(int(pl["id"]))) if GameState.is_colorblind_enabled() else ""
		var team_prefix := ""
		if logic.team_mode_2v2:
			team_prefix = "A•" if int(pl.get("team_id", 0)) == 0 else "F•"
		var country_tag := str(pl.get("country", ""))
		if GameState.game_mode == "ranked" and country_tag != "" and pl["is_bot"]:
			name_l.text = "%s[%s] %s" % [cb_prefix, country_tag, pl["name"]]
		else:
			name_l.text = team_prefix + cb_prefix + pl["name"] + (" (IA)" if pl["is_bot"] else "")
		UITheme.apply_label_style(name_l, 12, pl["accent"], true, 3)
		top_name_row.add_child(name_l)

		var goal_tag := Label.new()
		goal_tag.text = _get_goal_compass_badge(pl)
		var g_col: Color = pl.get("team_color", pl["color"]) if logic.team_mode == "2v2_camp" else pl["color"]
		UITheme.apply_label_style(goal_tag, 11, g_col.lightened(0.28), true, 2)
		top_name_row.add_child(goal_tag)

		var stats_h := HBoxContainer.new()
		stats_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stats_h.add_theme_constant_override("separation", 4)
		info_v.add_child(stats_h)

		var wi := TextureRect.new()
		wi.texture = wall_tex
		wi.custom_minimum_size = Vector2(15, 15)
		wi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		wi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		wi.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stats_h.add_child(wi)

		var wl := Label.new()
		wl.text = str(pl["walls_left"])
		UITheme.apply_label_style(wl, 13, Color.WHITE, true, 2)
		stats_h.add_child(wl)
		player_wall_labels.append(wl)

		var dl := Label.new()
		dl.text = "• 8c"
		UITheme.apply_label_style(dl, 12, Color(0.82, 0.94, 1.0), false, 2)
		stats_h.add_child(dl)
		player_dist_labels.append(dl)

		var sl := Label.new()
		sl.text = ""
		UITheme.apply_label_style(sl, 11, Color(0.80, 0.65, 1.0), false, 2)
		stats_h.add_child(sl)
		player_status_labels.append(sl)

		# Distance-to-goal progress bar
		var dbar := ProgressBar.new()
		dbar.min_value = 0.0
		dbar.max_value = 8.0
		dbar.value = 0.0
		dbar.show_percentage = false
		dbar.custom_minimum_size = Vector2(0, 6)
		dbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var fill_sb := StyleBoxFlat.new()
		fill_sb.bg_color = (pl.get("team_color", pl["accent"]) as Color).lightened(0.18) if logic.team_mode == "2v2_camp" else pl["accent"]
		fill_sb.set_corner_radius_all(3)
		dbar.add_theme_stylebox_override("fill", fill_sb)
		info_v.add_child(dbar)
		player_dist_bars.append(dbar)

func _update_hud() -> void:
	if logic.players.is_empty():
		return
	var cur := logic.players[current_player_id]
	turn_label.text = Localization.tf("hud_turn", [cur["name"]], "Tour de %s")
	turn_label.add_theme_color_override("font_color", cur["accent"])
	btn_move_mode.text = Localization.t("hud_move", "Bouger")
	_update_timer_ui()

	for i in range(logic.players.size()):
		var pl := logic.players[i]
		var is_fin := bool(pl.get("finished", false))
		var fin_rank := int(pl.get("finish_rank", 0))
		player_wall_labels[i].text = str(pl["walls_left"])
		if is_fin:
			var medal := "🥇" if fin_rank == 1 else ("🥈" if fin_rank == 2 else ("🥉" if fin_rank == 3 else "🏁"))
			player_status_labels[i].text = "%s %s" % [medal, _format_rank_label(fin_rank)]
			player_status_labels[i].add_theme_color_override("font_color", Color(1.0, 0.90, 0.26) if fin_rank == 1 else Color(0.78, 0.96, 1.0))
			if i < player_dist_bars.size():
				player_dist_bars[i].value = 8.0
			if i < player_dist_labels.size():
				player_dist_labels[i].text = "• Arrivé"
				player_dist_labels[i].add_theme_color_override("font_color", Color(0.45, 1.0, 0.65))
		else:
			var st_turns: int = int(pl.get("stealth_turns", 0))
			var hidden_from_me := logic.is_player_hidden_from(i, _get_stealth_viewer_id())
			if hidden_from_me:
				player_status_labels[i].text = "💨 Invisible"
				player_status_labels[i].add_theme_color_override("font_color", Color(0.84, 0.56, 1.0))
				if i < player_dist_labels.size():
					player_dist_labels[i].text = "• ? c"
					player_dist_labels[i].add_theme_color_override("font_color", Color(0.80, 0.64, 1.0))
			else:
				player_status_labels[i].text = ("💨 Furtif (%d)" % st_turns) if st_turns > 0 else ""
				player_status_labels[i].add_theme_color_override("font_color", Color(0.80, 0.65, 1.0))

				# Update distance-to-goal bar & tension readout
				var dist := logic.shortest_distance_to_goal(i)
				if dist < 0:
					dist = 8
				var progress := clampf(8.0 - float(dist), 0.0, 8.0)
				if i < player_dist_bars.size():
					player_dist_bars[i].value = progress
				if i < player_dist_labels.size():
					if dist <= 2:
						player_dist_labels[i].text = "• %dc !" % dist
						player_dist_labels[i].add_theme_color_override("font_color", Color(1.0, 0.42, 0.28))
					else:
						player_dist_labels[i].text = "• %dc" % dist
						player_dist_labels[i].add_theme_color_override("font_color", Color(0.82, 0.94, 1.0))

		var is_active := (i == current_player_id and not is_fin)
		var card_col: Color = pl.get("team_color", pl["color"]) if logic.team_mode == "2v2_camp" else pl["color"]
		var card_acc: Color = card_col.lightened(0.22) if logic.team_mode == "2v2_camp" else pl["accent"]
		if is_active or (is_fin and fin_rank == 1):
			player_cards[i].add_theme_stylebox_override("panel", UITheme.make_aaa_9slice("card_side_gold.png", 24.0, 20.0, 9.0, 6.0, 10.0, 7.0))
		else:
			var bg_col := Color(0.11, 0.18, 0.30, 0.90) if is_fin else Color(0.11, 0.06, 0.32, 0.90)
			var b_col: Color = Color(card_acc.r, card_acc.g, card_acc.b, 0.78 if logic.team_mode == "2v2_camp" else 0.58)
			player_cards[i].add_theme_stylebox_override("panel", UITheme.make_panel_style(
				bg_col, b_col, 16, 2, 9, 6, 4
			))

	var is_human: bool = _is_current_turn_local_human()
	var own_walls := logic.get_player_walls(current_player_id)
	var can_retrieve: bool = (int(cur["walls_left"]) <= 0 and not own_walls.is_empty())

	btn_move_mode.disabled = not is_human
	if int(cur["walls_left"]) > 0:
		btn_wall_mode.disabled = not is_human
		btn_wall_mode.text = Localization.tf("hud_wall", [cur["walls_left"]], "Mur (%d)")
	elif can_retrieve:
		btn_wall_mode.disabled = not is_human
		btn_wall_mode.text = Localization.t("hud_wall_retrieve", "Retirer mur")
	else:
		btn_wall_mode.disabled = true
		btn_wall_mode.text = Localization.tf("hud_wall", [0], "Mur (0)")

	var in_wall_mode := ((action_mode == ActionMode.WALL or action_mode == ActionMode.POWER_LASER_WALL) and is_human)
	btn_wall_orient.visible = in_wall_mode
	btn_wall_orient.disabled = not in_wall_mode
	btn_wall_orient.text = Localization.tf("hud_rotate", ["H" if wall_horizontal else "V"], "Pivoter (%s)")
	btn_wall_confirm.visible = in_wall_mode and selected_wall_key != Vector2i(-1, -1)
	btn_wall_confirm.disabled = not (in_wall_mode and selected_wall_key != Vector2i(-1, -1) and hovered_wall_valid)
	btn_wall_confirm.text = Localization.t("hud_place_laser", "⚡ Poser Laser") if action_mode == ActionMode.POWER_LASER_WALL else Localization.t("hud_place", "✓ Poser")
	if not in_wall_mode:
		_hide_wall_tactic_pill()
	if btn_mode_cancel != null:
		btn_mode_cancel.visible = is_human and action_mode != ActionMode.MOVE

	if action_mode == ActionMode.MOVE:
		UITheme.style_cyan_button(btn_move_mode, 17, 16)
	else:
		UITheme.style_purple_button(btn_move_mode, 17, 16)

	if action_mode == ActionMode.WALL:
		UITheme.style_gold_button(btn_wall_mode, 17, 16)
	elif action_mode == ActionMode.WALL_REMOVE:
		UITheme.style_cyan_button(btn_wall_mode, 16, 16)
	elif can_retrieve:
		UITheme.style_cyan_button(btn_wall_mode, 16, 16)
	else:
		UITheme.style_purple_button(btn_wall_mode, 17, 16)

	# Rebuild Power Buttons (In online matches, ALWAYS display local player's own powers — never leak rivals' hands!)
	for c in power_slots_box.get_children():
		c.queue_free()

	var is_online_m := (OnlineMultiplayer != null and OnlineMultiplayer.is_online_match)
	var hand_owner_idx := OnlineMultiplayer.local_slot_index if is_online_m else current_player_id
	var hand_pl := logic.players[hand_owner_idx] if (hand_owner_idx >= 0 and hand_owner_idx < logic.players.size()) else cur
	if is_online_m and not is_human:
		var wait_lbl := Label.new()
		wait_lbl.text = "⏳ Tour de %s..." % str(cur["name"])
		UITheme.apply_label_style(wait_lbl, 15, Color(1.0, 0.90, 0.42), true, 2)
		power_slots_box.add_child(wait_lbl)
	var powers: Array = hand_pl["powers"]
	if powers.is_empty():
		if not (is_online_m and not is_human):
			var empty_lbl := Label.new()
			empty_lbl.text = Localization.t("hud_bonus_hint", "Bonus : marche sur un cadeau (?)")
			UITheme.apply_label_style(empty_lbl, 15, Color(0.76, 0.72, 0.94), false, 2)
			power_slots_box.add_child(empty_lbl)
	else:
		for idx in range(powers.size()):
			var pid: String = powers[idx]
			var pinfo := GameState.get_power_info(pid)
			var pb := Button.new()
			pb.text = pinfo.get("short_name", pid)
			pb.custom_minimum_size = Vector2(136, 54)
			pb.disabled = not is_human
			pb.tooltip_text = pinfo.get("desc", "")
			var icon_path: String = pinfo.get("icon", "")
			var icon_tex := GameState.get_cached_texture(icon_path)
			if icon_tex != null:
				pb.icon = icon_tex
				pb.expand_icon = true
			var is_sel := (idx == active_power_index and action_mode in [ActionMode.POWER_TILE, ActionMode.POWER_WALL, ActionMode.POWER_RIVAL, ActionMode.POWER_LASER_WALL])
			var pcol: Color = pinfo.get("color", Color(0.75, 0.35, 1.0))
			UITheme.style_button(
				pb,
				pcol.darkened(0.12) if is_sel else Color(0.28, 0.14, 0.56),
				Color.WHITE if is_sel else pcol,
				14, 17
			)
			pb.pressed.connect(_on_power_slot_clicked.bind(idx))
			power_slots_box.add_child(pb)

func _update_timer_ui() -> void:
	var sec := int(ceilf(turn_timer))
	timer_label.text = "%ds" % sec
	timer_bar.value = turn_timer
	if sec <= 3:
		timer_label.add_theme_color_override("font_color", Color(1.0, 0.32, 0.28))
	elif sec <= 5:
		timer_label.add_theme_color_override("font_color", Color(1.0, 0.80, 0.20))
	else:
		timer_label.add_theme_color_override("font_color", Color(0.45, 0.96, 1.0))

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
	var target_mode: String = pinfo.get("target", "instant")
	AudioManager.play_sfx("click")

	if target_mode == "instant":
		is_busy = true
		_clear_highlights()
		if OnlineMultiplayer != null and OnlineMultiplayer.is_online_match and not _executing_remote:
			OnlineMultiplayer.submit_match_action({"type": "power_ninja", "actor_slot": current_player_id, "power_index": idx})
		await _execute_power_ninja(current_player_id, idx)
		is_busy = false
		if not match_over:
			_advance_to_next_player()
	elif target_mode == "tile":
		active_power_index = idx
		active_power_id = pid
		action_mode = ActionMode.POWER_TILE
		selected_wall_key = Vector2i(-1, -1)
		wall_preview_node.visible = false
		if pid == "banana" or pid == "blackhole":
			_show_action_hint("Astuce : clique sur une case libre OU directement SOUS un cadeau (?) pour le piéger !", Color(1.0, 0.88, 0.22))
		elif pid == "turret":
			_show_action_hint("Choisis une case libre où déployer ta Mitrailleuse !", Color(0.18, 0.94, 0.88))
		elif pid == "dynamite":
			_show_action_hint("Choisis la case centrale à faire exploser à la Dynamite !", Color(1.0, 0.38, 0.18))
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
			if oid != current_player_id and bool(logic.can_swap_with_rival(current_player_id, oid)["ok"]):
				any_valid = true
				break
		if not any_valid:
			_show_action_hint("Aucun rival échangeable (les joueurs à 1 case de la victoire sont protégés) !", Color(1.0, 0.74, 0.24))
			return
		active_power_index = idx
		active_power_id = pid
		action_mode = ActionMode.POWER_RIVAL
		selected_wall_key = Vector2i(-1, -1)
		wall_preview_node.visible = false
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
			await get_tree().create_timer(0.24).timeout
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

	# Synchronized gibberish voice (only when character voices are enabled!)
	if bool(entry.get("play_voice", true)):
		AudioManager.play_gibberish(pl["char_id"], expr)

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
		anchor_pos = grid_to_world(logic.players[speaking_player_id].get("stealth_last_known_pos", Vector2i(4, 4)))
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

func _show_action_hint(msg: String, border_col: Color = Color(1.0, 0.86, 0.22)) -> void:
	if _action_hint_panel == null or _action_hint_lbl == null:
		return
	_action_hint_lbl.text = msg
	_action_hint_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.10, 0.06, 0.30, 0.96), border_col, 16, 2, 18, 7, 8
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

	# --- PAUSE / SETTINGS OVERLAY ---
	pause_panel = Control.new()
	pause_panel.visible = false
	pause_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_panel.theme = UITheme.build_theme()
	pause_layer.add_child(pause_panel)

	var dimmer := ColorRect.new()
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dimmer.color = Color(0.05, 0.02, 0.16, 0.78)
	pause_panel.add_child(dimmer)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_panel.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(480, 0)
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.14, 0.07, 0.36, 0.98),
		UITheme.COL_BORDER_LAVENDER,
		26, 3, 28, 22, 18
	))
	center.add_child(card)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 14)
	card.add_child(pv)

	pv.add_child(UITheme.make_banner_header("", "PAUSE", 32))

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
	s_lbl.custom_minimum_size = Vector2(126, 0)
	UITheme.apply_label_style(s_lbl, 17, Color.WHITE, false, 2)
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

	# Quick Graphics Quality Cycle inside Pause Menu (Éco / Équilibré / Ultra — live!)
	var gq_row := HBoxContainer.new()
	gq_row.add_theme_constant_override("separation", 12)
	pv.add_child(gq_row)
	var gq_lbl := Label.new()
	gq_lbl.text = "Graphismes"
	gq_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_label_style(gq_lbl, 17, Color.WHITE, false, 2)
	gq_row.add_child(gq_lbl)
	var gq_btn := Button.new()
	gq_btn.custom_minimum_size = Vector2(148, 38)
	var _sync_pause_gq := func():
		var cur_gq := GraphicsQualityManager.normalize_quality(str(GameState.app_settings.get("fx_quality", "medium")))
		gq_btn.text = GraphicsQualityManager.get_label(cur_gq)
		if cur_gq == "high":
			UITheme.style_gold_button(gq_btn, 14, 18)
		elif cur_gq == "medium":
			UITheme.style_cyan_button(gq_btn, 14, 18)
		else:
			UITheme.style_green_button(gq_btn, 14, 18)
	_sync_pause_gq.call()
	gq_btn.pressed.connect(func():
		var cur_gq := GraphicsQualityManager.normalize_quality(str(GameState.app_settings.get("fx_quality", "medium")))
		var nxt_gq := "medium" if cur_gq == "high" else ("low" if cur_gq == "medium" else "high")
		GameState.app_settings["fx_quality"] = nxt_gq
		GameState.save_app_settings()
		_apply_arena_environment()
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
	prl.text = "• Atteins le bord opposé en premier pour gagner !\n• 12s par tour : déplace ton pion, pose un mur, ou retire un de tes murs à 0.\n• Cases Mystères (?) : Fumigène Ninja, Peau de Banane, Trou Noir, Mur Laser, Dynamite, Échange, Marteau & Mitrailleuse !"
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
		if OnlineMultiplayer != null and OnlineMultiplayer.is_in_room:
			OnlineMultiplayer.leave_room("Abandon")
		get_tree().paused = false
		get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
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

func _open_quit_confirmation() -> void:
	if match_over:
		return
	AudioManager.play_sfx("click")
	get_tree().paused = true
	pause_panel.visible = false
	quit_confirm_panel.visible = true

func _close_pause_and_resume() -> void:
	AudioManager.play_sfx("click")
	get_tree().paused = false
	pause_panel.visible = false
	quit_confirm_panel.visible = false

func _toggle_pause() -> void:
	if match_over:
		return
	AudioManager.play_sfx("click")
	if quit_confirm_panel.visible:
		_close_pause_and_resume()
		return
	var now_paused := not get_tree().paused
	get_tree().paused = now_paused
	pause_panel.visible = now_paused
	quit_confirm_panel.visible = false
