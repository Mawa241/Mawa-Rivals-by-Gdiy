extends SubViewportContainer
class_name PawnPreview3D

const PAWN_SCENE: PackedScene = preload("res://scenes/Pawn3D.tscn")

var _viewport: SubViewport
var _world_root: Node3D
var _camera: Camera3D
var _pawn: Pawn3D
var _rot_angle: float = 0.25
var _auto_spin: bool = true
var _allow_drag: bool = true
var _is_dragging: bool = false
var _last_drag_x: float = 0.0
var _user_yaw: float = 0.0
var _has_user_rotated: bool = false
var _current_char_id: String = ""
var _viewport_size_px: int = 320

func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_STOP if _allow_drag else Control.MOUSE_FILTER_IGNORE
	_build_stage()

func configure_preview(size_px: int = 320, allow_drag: bool = true) -> void:
	_viewport_size_px = clampi(size_px, 96, 512)
	_allow_drag = allow_drag
	mouse_filter = Control.MOUSE_FILTER_STOP if _allow_drag else Control.MOUSE_FILTER_IGNORE
	if _viewport != null:
		_viewport.size = Vector2i(_viewport_size_px, _viewport_size_px)

func _build_stage() -> void:
	_viewport = SubViewport.new()
	_viewport.transparent_bg = true
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	# CRITICAL FOR VULKAN FORWARD+ ALPHA: NEVER enable use_taa/ssao/BG_COLOR on a transparent SubViewport (causes opaque black square!)
	_viewport.use_taa = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_viewport.size = Vector2i(_viewport_size_px, _viewport_size_px)
	add_child(_viewport)

	_world_root = Node3D.new()
	_viewport.add_child(_world_root)

	# Vulkan Forward+ Transparent Studio Environment (100% pure alpha background + Sky IBL + AgX Color Grading!)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.56, 0.60, 0.72)
	sky_mat.sky_horizon_color = Color(0.44, 0.48, 0.60)
	sky_mat.ground_horizon_color = Color(0.18, 0.16, 0.24)
	sky_mat.ground_bottom_color = Color(0.07, 0.06, 0.11)
	sky_mat.sun_angle_max = 32.0
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.18
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ssao_enabled = false
	env.ssil_enabled = false
	env.glow_enabled = false
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.02
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.05
	env.adjustment_saturation = 1.12
	we.environment = env
	_world_root.add_child(we)

	# Dominant upper-left studio softbox key light with real 4K PCSS physical shadows!
	var key_light := DirectionalLight3D.new()
	key_light.light_color = Color(1.0, 0.985, 0.955)
	key_light.light_energy = 1.24
	key_light.light_angular_distance = 1.8
	key_light.shadow_enabled = true
	key_light.shadow_blur = 2.0
	key_light.shadow_opacity = 0.76
	key_light.shadow_bias = 0.014
	key_light.shadow_normal_bias = 0.75
	key_light.directional_shadow_max_distance = 8.0
	key_light.rotation_degrees = Vector3(-34, 38, 0)
	_world_root.add_child(key_light)

	# Restrained cool studio fill (preserves dramatic Toad shadow core!)
	var fill_light := DirectionalLight3D.new()
	fill_light.light_color = Color(0.84, 0.90, 1.0)
	fill_light.light_energy = 0.16
	fill_light.shadow_enabled = false
	fill_light.rotation_degrees = Vector3(-12, -68, 0)
	_world_root.add_child(fill_light)

	# Clean subtle back-rim contour separation
	var rim_light := DirectionalLight3D.new()
	rim_light.light_color = Color(1.0, 0.98, 0.94)
	rim_light.light_energy = 0.34
	rim_light.shadow_enabled = false
	rim_light.rotation_degrees = Vector3(-18, -145, 0)
	_world_root.add_child(rim_light)

	# Virtual ~80mm portrait studio lens (FOV 25 deg) at eye-level height — zero perspective distortion!
	_camera = Camera3D.new()
	_camera.fov = 25.0
	_camera.look_at_from_position(Vector3(0.0, 0.62, 3.38), Vector3(0.0, 0.56, 0.0), Vector3.UP)
	_camera.current = true
	_world_root.add_child(_camera)

	_pawn = PAWN_SCENE.instantiate()
	_world_root.add_child(_pawn)

func set_preview_character(char_id: String, cosmetics: Dictionary = {}, show_ring: bool = false, auto_spin: bool = true) -> void:
	_auto_spin = auto_spin
	if _pawn == null:
		return
	var ch := GameState.get_character_by_id(char_id)
	if _current_char_id == str(ch["char_id"]):
		_pawn.apply_cosmetics(cosmetics)
	else:
		_current_char_id = str(ch["char_id"])
		_pawn.setup(0, ch["char_id"], ch["color"], ch["accent"], float(ch.get("anim_tempo", 1.0)), cosmetics)
	_pawn.set_active_turn(false)
	_pawn.set_ring_visible(show_ring)

func set_victory_celebrating(active: bool) -> void:
	if _pawn != null and active:
		_pawn.animate_victory_dance()

func rotate_by_degrees(deg: float) -> void:
	if _pawn == null:
		return
	_has_user_rotated = true
	_user_yaw += deg_to_rad(deg)
	_pawn.rotation.y = _user_yaw

func reset_rotation() -> void:
	_has_user_rotated = false
	_user_yaw = 0.0
	_rot_angle = 0.0
	if _pawn != null:
		_pawn.rotation.y = 0.0

func play_equip_reaction(expr: String = "happy") -> void:
	if _pawn != null:
		_pawn.play_emote_reaction(expr)

func _process(delta: float) -> void:
	if _pawn == null or not is_visible_in_tree():
		return
	if _auto_spin and not _is_dragging and not _has_user_rotated:
		_rot_angle += delta * 0.52
		# Gentle three-quarter showcase sway around classic 3/4 front angle
		_pawn.rotation.y = -0.26 + sin(_rot_angle) * 0.34

func _gui_input(event: InputEvent) -> void:
	if not _allow_drag or _pawn == null:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_is_dragging = true
			_has_user_rotated = true
			_last_drag_x = event.position.x
			_user_yaw = _pawn.rotation.y
		else:
			_is_dragging = false
	elif event is InputEventMouseMotion and _is_dragging:
		var dx: float = event.position.x - _last_drag_x
		_last_drag_x = event.position.x
		_user_yaw += dx * 0.015
		_pawn.rotation.y = _user_yaw
	elif event is InputEventScreenTouch:
		if event.pressed:
			_is_dragging = true
			_has_user_rotated = true
			_last_drag_x = event.position.x
			_user_yaw = _pawn.rotation.y
		else:
			_is_dragging = false
	elif event is InputEventScreenDrag and _is_dragging:
		_user_yaw += event.relative.x * 0.015
		_pawn.rotation.y = _user_yaw

