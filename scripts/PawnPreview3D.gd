extends SubViewportContainer
class_name PawnPreview3D

signal hero_clicked

const PAWN_SCENE: PackedScene = preload("res://scenes/Pawn3D.tscn")
const SOFT_SHADOW_SHADER: Shader = preload("res://shaders/soft_ground_shadow.gdshader")

var _viewport: SubViewport
var _world_root: Node3D
var _camera: Camera3D
var _pawn: Pawn3D
var _podium_3d: Node3D
var _shadow_disc: MeshInstance3D
var _studio_env: Environment
var _studio_sky_mat: ProceduralSkyMaterial
var _key_light: DirectionalLight3D
var _fill_light: DirectionalLight3D
var _rim_light: DirectionalLight3D
var _last_tod_phase: float = -1.0
var _rot_angle: float = 0.25
var _auto_spin: bool = true
var _home_hero_mode: bool = false
var _allow_drag: bool = true
var _allow_zoom: bool = false
var _is_dragging: bool = false
var _drag_moved_px: float = 0.0
var _last_drag_x: float = 0.0
var _user_yaw: float = 0.0
var _has_user_rotated: bool = false
var _current_char_id: String = ""
var _viewport_size_px: int = 320

# Smooth interactive studio zoom & focus camera rig (Full Body / Face / Back / Feet!)
var _cam_dist: float = 3.32
var _cam_target_dist: float = 3.32
var _cam_y: float = 0.62
var _cam_target_y: float = 0.62
var _cam_look_y: float = 0.56
var _cam_target_look_y: float = 0.56
var _cam_dist_min: float = 1.68
var _cam_dist_max: float = 4.35
var _touch_points: Dictionary = {}
var _pinch_start_dist: float = 0.0
var _pinch_start_cam_dist: float = 3.32

func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_STOP if _allow_drag else Control.MOUSE_FILTER_IGNORE
	_build_stage()
	if GameState != null and not GameState.settings_changed.is_connected(_apply_quality_budget):
		GameState.settings_changed.connect(_apply_quality_budget)

func _exit_tree() -> void:
	if _viewport != null and is_instance_valid(_viewport):
		_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if GameState != null and GameState.settings_changed.is_connected(_apply_quality_budget):
		GameState.settings_changed.disconnect(_apply_quality_budget)

func configure_preview(size_px: int = 320, allow_drag: bool = true, allow_zoom: bool = false) -> void:
	_viewport_size_px = clampi(size_px, 96, 640)
	_allow_drag = allow_drag
	_allow_zoom = allow_zoom
	mouse_filter = Control.MOUSE_FILTER_STOP if (_allow_drag or _allow_zoom) else Control.MOUSE_FILTER_IGNORE
	_apply_quality_budget()

func _apply_quality_budget() -> void:
	if _viewport == null:
		return
	var fq := str(GameState.app_settings.get("fx_quality", "medium")) if GameState != null else "medium"
	GraphicsQualityManager.apply_to_subviewport(_viewport, _viewport_size_px, fq)
	_sync_viewport_update_mode(true)

func _sync_viewport_update_mode(force_render_once: bool = false) -> void:
	if _viewport == null:
		return
	if not is_visible_in_tree():
		_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	var is_static := (not _auto_spin and not _allow_drag and not _allow_zoom and not _home_hero_mode)
	if is_static:
		if force_render_once:
			_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	else:
		_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE

func _build_stage() -> void:
	_viewport = SubViewport.new()
	_viewport.transparent_bg = true
	_viewport.own_world_3d = true
	# CRITICAL FOR VULKAN FORWARD+ ALPHA: NEVER enable use_taa/ssao/BG_COLOR on a transparent SubViewport (causes opaque black square!)
	_viewport.use_taa = false
	var fq := str(GameState.app_settings.get("fx_quality", "medium")) if GameState != null else "medium"
	GraphicsQualityManager.apply_to_subviewport(_viewport, _viewport_size_px, fq)
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(_viewport)

	_world_root = Node3D.new()
	_viewport.add_child(_world_root)

	# Vulkan Forward+ Pixar Collector HDR Studio Environment (100% pure alpha background + Softbox IBL + Filmic!)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.sky = MawaStudioIBL.get_studio_hdr_sky()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.28
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ssao_enabled = false
	env.ssil_enabled = false
	env.glow_enabled = false
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.94
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.00
	env.adjustment_contrast = 1.05
	env.adjustment_saturation = 1.04
	we.environment = env
	_studio_env = env
	_studio_sky_mat = null
	_world_root.add_child(we)

	# Dominant upper-left warm studio key softbox (rich sculpted Pixar 3D volume, zero over-bright blowout!)
	var key_light := DirectionalLight3D.new()
	key_light.light_color = Color(1.0, 0.985, 0.94)
	key_light.light_energy = 1.18
	key_light.light_angular_distance = 1.2
	key_light.shadow_enabled = true
	key_light.shadow_blur = 1.15
	key_light.shadow_opacity = 0.72
	key_light.shadow_bias = 0.014
	key_light.shadow_normal_bias = 0.65
	key_light.directional_shadow_max_distance = 8.0
	key_light.rotation_degrees = Vector3(-36, 38, 0)
	_key_light = key_light
	_world_root.add_child(key_light)

	# Cool-sapphire studio fill light
	var fill_light := DirectionalLight3D.new()
	fill_light.light_color = Color(0.74, 0.88, 1.0)
	fill_light.light_energy = 0.36
	fill_light.shadow_enabled = false
	fill_light.rotation_degrees = Vector3(-12, -68, 0)
	_fill_light = fill_light
	_world_root.add_child(fill_light)

	# Crisp back-rim separation light
	var rim_light := DirectionalLight3D.new()
	rim_light.light_color = Color(1.0, 0.96, 0.88)
	rim_light.light_energy = 0.58
	rim_light.shadow_enabled = false
	rim_light.rotation_degrees = Vector3(-18, -145, 0)
	_rim_light = rim_light
	_world_root.add_child(rim_light)
	_apply_time_of_day_lighting()

	# Virtual ~80mm portrait studio lens (FOV 25 deg)
	_camera = Camera3D.new()
	_camera.fov = 25.0
	_apply_camera_transform()
	_camera.current = true
	_world_root.add_child(_camera)

	_pawn = PAWN_SCENE.instantiate()
	_world_root.add_child(_pawn)

	# Subtle feathered Gaussian contact-shadow disc for the AAA Home podium hero (ZERO hard black oval!)
	_shadow_disc = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1.02, 0.96)
	_shadow_disc.mesh = qm
	var sm := ShaderMaterial.new()
	sm.shader = SOFT_SHADOW_SHADER
	sm.set_shader_parameter("shadow_color", Color(0.04, 0.02, 0.12, 0.44))
	sm.set_shader_parameter("softness", 4.6)
	_shadow_disc.material_override = sm
	_shadow_disc.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	_shadow_disc.position = Vector3(0.0, 0.002, 0.0)
	_shadow_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadow_disc.visible = false
	_world_root.add_child(_shadow_disc)

	# True 3D Luxury Royal Gold & Indigo Podium (top surface strictly at Y = 0.000 -> feet NEVER float or drift!)
	_podium_3d = _build_3d_podium()
	_podium_3d.visible = false
	_world_root.add_child(_podium_3d)

func _build_3d_podium() -> Node3D:
	var pod := Node3D.new()
	pod.name = "LuxuryGoldPodium3D"

	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color("FFC700")
	gold_mat.metallic = 0.78
	gold_mat.roughness = 0.28

	var dark_gold_mat := StandardMaterial3D.new()
	dark_gold_mat.albedo_color = Color("C48A10")
	dark_gold_mat.metallic = 0.82
	dark_gold_mat.roughness = 0.34

	var deck_mat := StandardMaterial3D.new()
	deck_mat.albedo_color = Color(0.18, 0.12, 0.36)
	deck_mat.metallic = 0.16
	deck_mat.roughness = 0.52

	var base_mat := StandardMaterial3D.new()
	base_mat.albedo_color = Color(0.12, 0.09, 0.26)
	base_mat.metallic = 0.28
	base_mat.roughness = 0.44

	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = Color(0.62, 0.34, 1.0)
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(0.58, 0.28, 1.0)
	glow_mat.emission_energy_multiplier = 1.25
	glow_mat.roughness = 0.20

	# 1. Upper Golden Pedestal Slab (top surface at EXACTLY Y = 0.000!)
	var top_cyl := MeshInstance3D.new()
	var tcm := CylinderMesh.new()
	tcm.top_radius = 0.56
	tcm.bottom_radius = 0.59
	tcm.height = 0.085
	tcm.radial_segments = 48
	top_cyl.mesh = tcm
	top_cyl.material_override = gold_mat
	top_cyl.position = Vector3(0.0, -0.0425, 0.0)
	top_cyl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pod.add_child(top_cyl)

	# 2. Inner Deep-Violet Satin Center Medallion (flush at Y = 0.000 for crisp sneaker contrast & shadow reception!)
	var disc := MeshInstance3D.new()
	var dcm := CylinderMesh.new()
	dcm.top_radius = 0.47
	dcm.bottom_radius = 0.47
	dcm.height = 0.008
	dcm.radial_segments = 48
	disc.mesh = dcm
	disc.material_override = deck_mat
	disc.position = Vector3(0.0, -0.003, 0.0)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pod.add_child(disc)

	# 3. Beveled Gold Upper Rim Molding
	var rim_top := MeshInstance3D.new()
	var rtm := TorusMesh.new()
	rtm.inner_radius = 0.525
	rtm.outer_radius = 0.578
	rtm.rings = 48
	rtm.ring_segments = 16
	rim_top.mesh = rtm
	rim_top.material_override = gold_mat
	rim_top.position = Vector3(0.0, -0.008, 0.0)
	rim_top.scale = Vector3(1.0, 0.42, 1.0)
	rim_top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pod.add_child(rim_top)

	# 4. Mid Glowing Violet-Gold Accent Strip
	var mid_glow := MeshInstance3D.new()
	var mgm := TorusMesh.new()
	mgm.inner_radius = 0.58
	mgm.outer_radius = 0.625
	mgm.rings = 48
	mgm.ring_segments = 14
	mid_glow.mesh = mgm
	mid_glow.material_override = glow_mat
	mid_glow.position = Vector3(0.0, -0.090, 0.0)
	mid_glow.scale = Vector3(1.0, 0.55, 1.0)
	mid_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pod.add_child(mid_glow)

	# 5. Lower Broad Stepped Royal Plinth + Gold Base Trim
	var low_cyl := MeshInstance3D.new()
	var lcm := CylinderMesh.new()
	lcm.top_radius = 0.66
	lcm.bottom_radius = 0.73
	lcm.height = 0.13
	lcm.radial_segments = 48
	low_cyl.mesh = lcm
	low_cyl.material_override = base_mat
	low_cyl.position = Vector3(0.0, -0.155, 0.0)
	low_cyl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pod.add_child(low_cyl)

	var bot_trim := MeshInstance3D.new()
	var btm := TorusMesh.new()
	btm.inner_radius = 0.695
	btm.outer_radius = 0.745
	btm.rings = 48
	btm.ring_segments = 14
	bot_trim.mesh = btm
	bot_trim.material_override = dark_gold_mat
	bot_trim.position = Vector3(0.0, -0.212, 0.0)
	bot_trim.scale = Vector3(1.0, 0.45, 1.0)
	bot_trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pod.add_child(bot_trim)

	return pod

func set_3d_podium_enabled(enabled: bool) -> void:
	if _podium_3d != null:
		_podium_3d.visible = enabled
	if _shadow_disc != null:
		_shadow_disc.visible = enabled
	if enabled:
		_cam_dist = 3.56
		_cam_target_dist = 3.56
		_cam_y = 0.68
		_cam_target_y = 0.68
		_cam_look_y = 0.44
		_cam_target_look_y = 0.44
		_apply_camera_transform()
		_sync_viewport_update_mode(true)

func _apply_camera_transform() -> void:
	if _camera == null:
		return
	_camera.look_at_from_position(Vector3(0.0, _cam_y, _cam_dist), Vector3(0.0, _cam_look_y, 0.0), Vector3.UP)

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
	_sync_viewport_update_mode(true)

func set_zoom(dist: float) -> void:
	_cam_target_dist = clampf(dist, _cam_dist_min, _cam_dist_max)

func adjust_zoom(delta_dist: float) -> void:
	set_zoom(_cam_target_dist + delta_dist)

func get_zoom_normalized() -> float:
	return clampf(1.0 - (_cam_target_dist - _cam_dist_min) / maxf(0.01, _cam_dist_max - _cam_dist_min), 0.0, 1.0)

func set_zoom_normalized(t: float) -> void:
	set_zoom(lerpf(_cam_dist_max, _cam_dist_min, clampf(t, 0.0, 1.0)))

func set_camera_preset(preset: String) -> void:
	match preset:
		"head", "face":
			_cam_target_dist = 2.02
			_cam_target_y = 0.74
			_cam_target_look_y = 0.66
			_has_user_rotated = true
			_user_yaw = 0.0
			if _pawn != null:
				_pawn.rotation.y = 0.0
		"torso", "arms":
			_cam_target_dist = 2.58
			_cam_target_y = 0.58
			_cam_target_look_y = 0.52
			_has_user_rotated = true
			_user_yaw = 0.0
			if _pawn != null:
				_pawn.rotation.y = 0.0
		"back":
			_cam_target_dist = 3.22
			_cam_target_y = 0.64
			_cam_target_look_y = 0.54
			_has_user_rotated = true
			_user_yaw = PI
			if _pawn != null:
				_pawn.rotation.y = PI
		"feet", "legs":
			_cam_target_dist = 2.05
			_cam_target_y = 0.28
			_cam_target_look_y = 0.20
			_has_user_rotated = true
			_user_yaw = 0.0
			if _pawn != null:
				_pawn.rotation.y = 0.0
		_:
			var has_pod: bool = (_podium_3d != null and _podium_3d.visible)
			_cam_target_dist = 3.56 if has_pod else 3.24
			_cam_target_y = 0.68 if has_pod else 0.60
			_cam_target_look_y = 0.44 if has_pod else 0.52
			_has_user_rotated = false
			_user_yaw = 0.0
			if _pawn != null:
				_pawn.rotation.y = -0.18

func set_victory_celebrating(active: bool) -> void:
	var has_pod: bool = (_podium_3d != null and _podium_3d.visible)
	if active:
		_cam_dist = 3.74 if has_pod else 3.68
		_cam_target_dist = _cam_dist
		_cam_y = 0.72
		_cam_target_y = 0.72
		_cam_look_y = 0.46 if has_pod else 0.64
		_cam_target_look_y = _cam_look_y
		_apply_camera_transform()
	if _pawn != null and active:
		_pawn.animate_victory_dance(has_pod)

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
	set_camera_preset("full")
	if _pawn != null:
		_pawn.rotation.y = 0.0

func play_equip_reaction(expr: String = "happy") -> void:
	if _pawn != null:
		_pawn.play_emote_reaction(expr)

func set_portrait_mode() -> void:
	# Tight crisp bust/head portrait framing for HUD cards, Home badge & Leaderboards!
	_home_hero_mode = false
	_auto_spin = false
	if _shadow_disc != null:
		_shadow_disc.visible = false
	_cam_dist = 2.04
	_cam_target_dist = 2.04
	_cam_y = 0.66
	_cam_target_y = 0.66
	_cam_look_y = 0.59
	_cam_target_look_y = 0.59
	_apply_camera_transform()
	if _pawn != null:
		_pawn.rotation.y = -0.16
	_sync_viewport_update_mode(true)

func set_home_hero_mode() -> void:
	# Heroic AAA Brawl-Stars center podium framing with grounded contact shadow & confident sway!
	_home_hero_mode = true
	_auto_spin = true
	_has_user_rotated = false
	if _shadow_disc != null:
		_shadow_disc.visible = true
	_cam_dist = 3.10
	_cam_target_dist = 3.10
	_cam_y = 0.60
	_cam_target_y = 0.60
	_cam_look_y = 0.52
	_cam_target_look_y = 0.52
	_apply_camera_transform()
	if _pawn != null:
		_pawn.rotation.y = -0.16
	_sync_viewport_update_mode(true)

func set_expression(expr: String, duration: float = 2.2) -> void:
	if _pawn != null:
		_pawn.set_expression(expr, duration)
	_sync_viewport_update_mode(true)

func get_pawn() -> Pawn3D:
	return _pawn

func _apply_time_of_day_lighting() -> void:
	var p := TimeOfDaySystem.get_phase_01()
	if _last_tod_phase >= 0.0 and absf(p - _last_tod_phase) < 0.0005:
		return
	_last_tod_phase = p
	var st := TimeOfDaySystem.sample_studio_lighting()
	if _key_light != null:
		var kc: Color = st["key_color"]
		_key_light.light_color = Color(1.0, 0.985, 0.94).lerp(kc, 0.25)
		_key_light.light_energy = clampf(float(st["key_energy"]) * 0.78, 1.08, 1.28)
	if _fill_light != null:
		var fc: Color = st["fill_color"]
		_fill_light.light_color = Color(0.74, 0.88, 1.0).lerp(fc, 0.28)
		_fill_light.light_energy = clampf(float(st["fill_energy"]), 0.30, 0.42)
	if _rim_light != null:
		var rc: Color = st["rim_color"]
		_rim_light.light_color = Color(1.0, 0.96, 0.88).lerp(rc, 0.28)
		_rim_light.light_energy = clampf(float(st["rim_energy"]), 0.50, 0.68)
	if _studio_env != null:
		_studio_env.ambient_light_energy = clampf(float(st["ambient_energy"]) + 0.04, 0.24, 0.34)

func _process(delta: float) -> void:
	if _pawn == null:
		return
	var vis := is_visible_in_tree()
	if not vis:
		if _viewport != null and _viewport.render_target_update_mode != SubViewport.UPDATE_DISABLED:
			_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	var is_static := (not _auto_spin and not _allow_drag and not _allow_zoom and not _home_hero_mode)
	if not is_static:
		_apply_time_of_day_lighting()
		if _viewport != null and _viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED:
			_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	var k := clampf(delta * 10.0, 0.0, 1.0)
	if absf(_cam_dist - _cam_target_dist) > 0.002 or absf(_cam_y - _cam_target_y) > 0.002 or absf(_cam_look_y - _cam_target_look_y) > 0.002:
		_cam_dist = lerpf(_cam_dist, _cam_target_dist, k)
		_cam_y = lerpf(_cam_y, _cam_target_y, k)
		_cam_look_y = lerpf(_cam_look_y, _cam_target_look_y, k)
		_apply_camera_transform()
	if _auto_spin and not _is_dragging and not _has_user_rotated:
		if _home_hero_mode:
			_rot_angle += delta * 0.75
			_pawn.rotation.y = -0.16 + sin(_rot_angle) * 0.16
		else:
			_rot_angle += delta * 0.52
			_pawn.rotation.y = -0.26 + sin(_rot_angle) * 0.34

func _gui_input(event: InputEvent) -> void:
	if (not _allow_drag and not _allow_zoom) or _pawn == null:
		return
	if _allow_zoom and event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			adjust_zoom(-0.24)
			accept_event()
			return
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			adjust_zoom(0.24)
			accept_event()
			return
	if not _allow_drag:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_is_dragging = true
			_drag_moved_px = 0.0
			_last_drag_x = event.position.x
			_user_yaw = _pawn.rotation.y
		else:
			if _is_dragging and _drag_moved_px < 8.0:
				play_equip_reaction("happy")
				hero_clicked.emit()
			_is_dragging = false
	elif event is InputEventMouseMotion and _is_dragging:
		var dx: float = event.position.x - _last_drag_x
		_drag_moved_px += absf(dx)
		if _drag_moved_px >= 6.0:
			_has_user_rotated = true
		_last_drag_x = event.position.x
		_user_yaw += dx * 0.015
		_pawn.rotation.y = _user_yaw
	elif event is InputEventScreenTouch:
		if event.pressed:
			_touch_points[event.index] = event.position
			if _touch_points.size() == 1:
				_is_dragging = true
				_has_user_rotated = true
				_last_drag_x = event.position.x
				_user_yaw = _pawn.rotation.y
			elif _allow_zoom and _touch_points.size() == 2:
				var ks := _touch_points.keys()
				_pinch_start_dist = (_touch_points[ks[0]] as Vector2).distance_to(_touch_points[ks[1]] as Vector2)
				_pinch_start_cam_dist = _cam_target_dist
		else:
			_touch_points.erase(event.index)
			if _touch_points.is_empty():
				_is_dragging = false
	elif event is InputEventScreenDrag:
		_touch_points[event.index] = event.position
		if _allow_zoom and _touch_points.size() == 2:
			var ks := _touch_points.keys()
			var cur_d := (_touch_points[ks[0]] as Vector2).distance_to(_touch_points[ks[1]] as Vector2)
			if _pinch_start_dist > 10.0:
				var scale_ratio := _pinch_start_dist / maxf(10.0, cur_d)
				set_zoom(_pinch_start_cam_dist * scale_ratio)
		elif _is_dragging:
			_user_yaw += event.relative.x * 0.015
			_pawn.rotation.y = _user_yaw
