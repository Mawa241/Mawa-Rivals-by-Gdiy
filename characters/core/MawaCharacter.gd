extends Node3D
class_name MawaCharacter

# ==============================================================================
# MAWA RIVALS — CANONICAL SINGLE-BASE MODULAR 3D CHARACTER CONTROLLER
# Single shared Base Mesh (mawa_base.glb) + Skeleton3D + Vinyl Toy PBR Shader
# + Normalized Sockets + SpringBoneSimulator3D + Unified Expressions & Animations
# Ground origin strictly at Y = 0.0 under sneaker soles; total height = 1.60 m.
# ==============================================================================

const BASE_MODEL_SCENE: PackedScene = preload("res://assets/characters/base/mawa_base.glb")
const SKIN_SHADER: Shader = preload("res://characters/shaders/mawa_skin.gdshader")
const SOFT_SHADOW_SHADER: Shader = preload("res://shaders/soft_ground_shadow.gdshader")
const DEFAULT_SNEAKER_DATA: MawaAccessoryData = preload("res://characters/accessories/sneakers_hightop.tres")

@export var initial_config: MawaCharacterConfig

var _model_root: Node3D
var _skeleton: Skeleton3D
var _anim_player: AnimationPlayer
var _body_mesh: MeshInstance3D
var _skin_meshes: Array[MeshInstance3D] = []
var _skin_mat: ShaderMaterial
var _arm_skin_mat: ShaderMaterial
var _leg_skin_mat: ShaderMaterial
var _flash_tween: Tween
var _shadow_disc: MeshInstance3D

var socket_system: MawaSocketSystem
var facial_controller: MawaFacialController

# Live state (used by Customizer & .tres exporter)
var current_config_id: StringName = &"custom_mawa"
var current_display_name: String = "Mawa Hero"
var current_skin_primary: Color = Color(0.0, 0.482, 1.0, 1.0)
var current_skin_shadow: Color = Color(0.0, 0.227, 0.608, 1.0)
var current_skin_secondary: Color = Color(0.28, 0.86, 1.0, 1.0)
var current_skin_mode: int = 0
var current_skin_roughness: float = 0.50
var current_brow_color: Color = Color(0.094, 0.094, 0.102, 1.0)
var current_spikes_enabled: bool = true
var current_spike_scale: float = 1.0
var current_sneaker_upper: Color = Color(0.0, 0.482, 1.0, 1.0)
var current_sneaker_stripe: Color = Color(1.0, 1.0, 1.0, 1.0)
var current_sneaker_laces: Color = Color(1.0, 1.0, 1.0, 1.0)
var current_sneaker_sole: Color = Color(0.96, 0.96, 0.96, 1.0)
var current_sneaker_stripe_metallic: float = 0.0
var current_expression: MawaAccessoryData.ExpressionType = MawaAccessoryData.ExpressionType.IDLE
var current_idle_mood: StringName = &"cool"
var current_anim: StringName = &"idle_relaxed"

var _initialized: bool = false
var _stealth_ghost_active: bool = false
var _stealth_ghost_mat: Material = null
var _stealth_cached_overrides: Array[Dictionary] = []
var _external_eyewear_occludes: bool = false

func _ready() -> void:
	_ensure_initialized()
	if initial_config != null:
		apply_config(initial_config)

func _ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true

	_model_root = BASE_MODEL_SCENE.instantiate() as Node3D
	_model_root.name = "MawaBaseInstance"
	add_child(_model_root)

	_skeleton = _find_node_of_type(_model_root, Skeleton3D) as Skeleton3D
	_anim_player = _find_node_of_type(_model_root, AnimationPlayer) as AnimationPlayer
	_body_mesh = _model_root.find_child("MawaBaseBody", true, false) as MeshInstance3D

	# Configure looping ONLY on continuous cyclical animations; waiting fidgets & combat actions stay one-shot!
	if _anim_player != null:
		for aname in [&"idle_relaxed", &"idle_a_pose", &"idle_fighter", &"run", &"victory"]:
			if _anim_player.has_animation(aname):
				var anim := _anim_player.get_animation(aname)
				if anim != null:
					anim.loop_mode = Animation.LOOP_LINEAR
		for oneshot_name in [&"idle_look_around", &"idle_warmup", &"idle_taunt_wave", &"idle_bored", &"react_laugh", &"react_angry", &"react_dance", &"react_pout", &"jump", &"attack", &"hurt"]:
			if _anim_player.has_animation(oneshot_name):
				var oanim := _anim_player.get_animation(oneshot_name)
				if oanim != null:
					oanim.loop_mode = Animation.LOOP_NONE

	# Bind Organic Velvet Satin ShaderMaterial with tailored AO modes for Body (0), Arms (1), Legs (2)!
	_skin_mat = ShaderMaterial.new()
	_skin_mat.shader = SKIN_SHADER
	_skin_mat.set_shader_parameter("ao_is_limb", 0.0)

	_arm_skin_mat = ShaderMaterial.new()
	_arm_skin_mat.shader = SKIN_SHADER
	_arm_skin_mat.set_shader_parameter("ao_is_limb", 1.0)

	_leg_skin_mat = ShaderMaterial.new()
	_leg_skin_mat.shader = SKIN_SHADER
	_leg_skin_mat.set_shader_parameter("ao_is_limb", 2.0)

	_skin_meshes.clear()
	for entry in [
		["MawaBaseBody", _skin_mat],
		["MawaArm_L", _arm_skin_mat],
		["MawaArm_R", _arm_skin_mat],
		["MawaLeg_L", _leg_skin_mat],
		["MawaLeg_R", _leg_skin_mat],
	]:
		var mi := _model_root.find_child(str(entry[0]), true, false) as MeshInstance3D
		if mi != null:
			mi.material_override = entry[1] as Material
			_skin_meshes.append(mi)

	# Grounded studio Gaussian contact shadow directly beneath sneaker soles (Y = 0.002)
	_shadow_disc = MeshInstance3D.new()
	_shadow_disc.name = "SoftContactShadow"
	var qm := QuadMesh.new()
	qm.size = Vector2(1.26, 1.26)
	_shadow_disc.mesh = qm
	_shadow_disc.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	_shadow_disc.position = Vector3(0.0, 0.003, -0.02)
	_shadow_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sm_sh := ShaderMaterial.new()
	sm_sh.shader = SOFT_SHADOW_SHADER
	sm_sh.set_shader_parameter("shadow_color", Color(0.01, 0.01, 0.04, 0.56))
	sm_sh.set_shader_parameter("softness", 4.6)
	_shadow_disc.material_override = sm_sh
	add_child(_shadow_disc)

	# Initialize modular Socket System & Unified Facial Controller
	socket_system = MawaSocketSystem.new()
	socket_system.name = "MawaSocketSystem"
	add_child(socket_system)
	socket_system.setup(_skeleton)
	socket_system.accessory_changed.connect(_on_accessory_changed)

	facial_controller = MawaFacialController.new()
	facial_controller.name = "MawaFacialController"
	add_child(facial_controller)
	facial_controller.setup(_model_root, _skeleton)

	# Always equip canonical high-top sneakers by default so soles sit on ground Y=0.0
	if DEFAULT_SNEAKER_DATA != null:
		socket_system.equip_accessory(DEFAULT_SNEAKER_DATA)

	set_skin_palette(current_skin_primary, current_skin_shadow, current_skin_roughness)
	set_sneaker_palette(current_sneaker_upper, current_sneaker_stripe, current_sneaker_laces, current_sneaker_sole, current_sneaker_stripe_metallic)
	set_spikes(current_spikes_enabled, current_spike_scale)
	set_expression(current_expression)
	play_anim(current_anim)

func _find_node_of_type(root: Node, target_type: Variant) -> Node:
	if is_instance_of(root, target_type):
		return root
	for c in root.get_children():
		var found := _find_node_of_type(c, target_type)
		if found != null:
			return found
	return null

# ==============================================================================
# PUBLIC CANONICAL API
# ==============================================================================
func apply_config(config: MawaCharacterConfig) -> void:
	_ensure_initialized()
	if config == null:
		return
	current_config_id = config.character_id
	current_display_name = config.display_name
	current_idle_mood = config.idle_mood
	current_brow_color = config.brow_color

	set_skin_palette(config.skin_primary_color, config.skin_shadow_color, config.skin_roughness)
	set_skin_finish(config.skin_mode, config.skin_secondary_color)
	facial_controller.set_brow_color(config.brow_color)
	facial_controller.set_idle_mood(config.idle_mood)
	set_sneaker_palette(
		config.sneaker_upper_color,
		config.sneaker_stripe_color,
		config.sneaker_laces_color,
		config.sneaker_sole_color,
		config.sneaker_stripe_metallic
	)

	socket_system.clear_all(false)
	var has_feet := false
	for slot_raw in config.accessories:
		var item: MawaAccessoryData = config.accessories[slot_raw]
		if item != null:
			socket_system.equip_accessory(item)
			if item.slot == MawaAccessoryData.SocketSlot.FEET:
				has_feet = true
	if not has_feet and DEFAULT_SNEAKER_DATA != null:
		socket_system.equip_accessory(DEFAULT_SNEAKER_DATA)

	set_spikes(config.spikes_enabled, config.spike_scale)
	set_expression(config.default_expression)
	play_anim(config.default_pose)

func equip_accessory(item: MawaAccessoryData) -> void:
	_ensure_initialized()
	if item == null:
		return
	socket_system.equip_accessory(item)

func unequip_slot(slot: MawaAccessoryData.SocketSlot) -> void:
	_ensure_initialized()
	socket_system.unequip_slot(int(slot))

func set_skin_palette(primary: Color, shadow: Color, roughness: float = 0.50) -> void:
	_ensure_initialized()
	current_skin_primary = primary
	current_skin_shadow = shadow
	current_skin_roughness = clampf(roughness, 0.36, 0.88)
	for sm in [_skin_mat, _arm_skin_mat, _leg_skin_mat]:
		if sm != null:
			sm.set_shader_parameter("primary_color", current_skin_primary)
			sm.set_shader_parameter("shadow_tint_color", current_skin_shadow)
			sm.set_shader_parameter("roughness_val", current_skin_roughness)

func set_skin_finish(mode: int, secondary: Color = Color(0.28, 0.86, 1.0, 1.0)) -> void:
	_ensure_initialized()
	current_skin_mode = clampi(mode, 0, 8)
	current_skin_secondary = secondary
	for sm in [_skin_mat, _arm_skin_mat, _leg_skin_mat]:
		if sm != null:
			sm.set_shader_parameter("skin_mode", current_skin_mode)
			sm.set_shader_parameter("secondary_color", current_skin_secondary)

func flash_hit(flash_color: Color = Color(1.0, 0.96, 0.88, 1.0), duration: float = 0.085) -> void:
	_ensure_initialized()
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	for sm in [_skin_mat, _arm_skin_mat, _leg_skin_mat]:
		if sm != null:
			sm.set_shader_parameter("hit_flash_color", flash_color)
			sm.set_shader_parameter("hit_flash_amount", 1.0)
	if not is_inside_tree():
		return
	_flash_tween = create_tween()
	_flash_tween.tween_method(func(v: float) -> void:
		for sm in [_skin_mat, _arm_skin_mat, _leg_skin_mat]:
			if sm != null:
				sm.set_shader_parameter("hit_flash_amount", v)
	, 1.0, 0.0, clampf(duration, 0.045, 0.25)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func set_sneaker_palette(upper: Color, stripe: Color, laces: Color, sole: Color, stripe_metal: float = 0.0) -> void:
	_ensure_initialized()
	current_sneaker_upper = upper
	current_sneaker_stripe = stripe
	current_sneaker_laces = laces
	current_sneaker_sole = sole
	current_sneaker_stripe_metallic = clampf(stripe_metal, 0.0, 0.95)
	if socket_system != null:
		socket_system.set_sneaker_palette(upper, stripe, laces, sole, current_sneaker_stripe_metallic)

func set_spikes(enabled: bool, scale_val: float = 1.0) -> void:
	_ensure_initialized()
	current_spikes_enabled = enabled
	current_spike_scale = clampf(scale_val, 0.0, 1.4)
	_sync_spike_blendshapes()

func set_expression(expr: MawaAccessoryData.ExpressionType) -> void:
	_ensure_initialized()
	current_expression = expr
	if socket_system != null:
		socket_system.apply_expression_rules(int(expr))
	if facial_controller != null:
		facial_controller.set_eyewear_occludes_eyes(_is_eyewear_currently_visible())
		facial_controller.set_expression(int(expr))

func play_anim(anim_name: StringName, blend_time: float = 0.16) -> void:
	_ensure_initialized()
	# Never use crossed arms — route any legacy alias cleanly to natural grounded idle_relaxed!
	var resolved_anim: StringName = &"idle_relaxed" if anim_name == &"idle_crossed_arms" else anim_name
	current_anim = resolved_anim
	if _anim_player == null:
		return
	if _anim_player.has_animation(resolved_anim):
		_anim_player.play(resolved_anim, blend_time)
	elif _anim_player.has_animation(&"idle_relaxed"):
		_anim_player.play(&"idle_relaxed", blend_time)
	elif _anim_player.has_animation(&"idle_a_pose"):
		_anim_player.play(&"idle_a_pose", blend_time)
	# Re-apply expression rules after animation switch so Bone_Glasses override stays synced
	if socket_system != null:
		socket_system.apply_expression_rules(int(current_expression))

func is_anim_playing() -> bool:
	return _anim_player != null and _anim_player.is_playing()

func get_skeleton() -> Skeleton3D:
	_ensure_initialized()
	return _skeleton

func get_base_body_mesh() -> MeshInstance3D:
	_ensure_initialized()
	return _body_mesh

func get_available_animations() -> PackedStringArray:
	_ensure_initialized()
	if _anim_player == null:
		return PackedStringArray()
	return _anim_player.get_animation_list()

func set_contact_shadow_visible(vis: bool) -> void:
	_ensure_initialized()
	if _shadow_disc != null:
		_shadow_disc.visible = vis

func set_idle_mood(mood: StringName) -> void:
	_ensure_initialized()
	current_idle_mood = mood
	if facial_controller != null:
		facial_controller.set_idle_mood(mood)

func set_brow_color(col: Color) -> void:
	_ensure_initialized()
	current_brow_color = col
	if facial_controller != null:
		facial_controller.set_brow_color(col)

func set_external_eyewear_occluding(occluded: bool) -> void:
	_ensure_initialized()
	_external_eyewear_occludes = occluded
	if facial_controller != null:
		facial_controller.set_eyewear_occludes_eyes(_is_eyewear_currently_visible())

func get_active_mouth_node() -> Node3D:
	if facial_controller == null:
		return null
	return facial_controller.get_active_mouth_node()

func set_stealth_ghost(active: bool, ghost_mat: Material = null) -> void:
	_ensure_initialized()
	if active:
		if _stealth_ghost_active:
			_restore_stealth_overrides()
		_stealth_ghost_active = true
		_stealth_ghost_mat = ghost_mat
		_stealth_cached_overrides.clear()
		if _model_root != null:
			_apply_stealth_ghost_recursive(_model_root, ghost_mat)
		if socket_system != null:
			for n in socket_system.get_all_equipped_nodes():
				_apply_stealth_ghost_recursive(n, ghost_mat)
	else:
		_stealth_ghost_active = false
		_stealth_ghost_mat = null
		_restore_stealth_overrides()

func _apply_stealth_ghost_recursive(node: Node, ghost_mat: Material) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi != _shadow_disc:
			_stealth_cached_overrides.append({
				"mesh": mi,
				"override": mi.material_override,
				"cast_shadow": mi.cast_shadow,
			})
			if ghost_mat != null:
				mi.material_override = ghost_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in node.get_children():
		_apply_stealth_ghost_recursive(c, ghost_mat)

func _restore_stealth_overrides() -> void:
	for entry in _stealth_cached_overrides:
		var raw_mi: Variant = entry.get("mesh", null)
		if is_instance_valid(raw_mi) and raw_mi is MeshInstance3D:
			var mi := raw_mi as MeshInstance3D
			var raw_ov: Variant = entry.get("override", null)
			mi.material_override = (raw_ov as Material) if is_instance_valid(raw_ov) else null
			mi.cast_shadow = int(entry.get("cast_shadow", GeometryInstance3D.SHADOW_CASTING_SETTING_ON))
	_stealth_cached_overrides.clear()

func export_current_config(custom_name: String = "Custom Mawa") -> MawaCharacterConfig:
	_ensure_initialized()
	var cfg := MawaCharacterConfig.new()
	cfg.character_id = StringName(custom_name.to_lower().replace(" ", "_"))
	cfg.display_name = custom_name
	cfg.skin_primary_color = current_skin_primary
	cfg.skin_shadow_color = current_skin_shadow
	cfg.skin_secondary_color = current_skin_secondary
	cfg.skin_mode = current_skin_mode
	cfg.skin_roughness = current_skin_roughness
	cfg.brow_color = current_brow_color
	cfg.spikes_enabled = current_spikes_enabled
	cfg.spike_scale = current_spike_scale
	cfg.sneaker_upper_color = current_sneaker_upper
	cfg.sneaker_stripe_color = current_sneaker_stripe
	cfg.sneaker_laces_color = current_sneaker_laces
	cfg.sneaker_sole_color = current_sneaker_sole
	cfg.sneaker_stripe_metallic = current_sneaker_stripe_metallic
	cfg.default_pose = current_anim
	cfg.default_expression = current_expression
	cfg.idle_mood = current_idle_mood
	cfg.accessories = socket_system.get_all_equipped() if socket_system != null else {}
	return cfg

func _on_accessory_changed(_slot: int, _item: MawaAccessoryData) -> void:
	_sync_spike_blendshapes()
	_sync_contact_ao_uniforms()
	if facial_controller != null:
		facial_controller.set_eyewear_occludes_eyes(_is_eyewear_currently_visible())

func _is_eyewear_currently_visible() -> bool:
	if _external_eyewear_occludes and current_expression != MawaAccessoryData.ExpressionType.LAUGH_VICTORY:
		return true
	if socket_system == null:
		return false
	var item := socket_system.get_equipped_item(int(MawaAccessoryData.SocketSlot.EYES))
	if item == null:
		return false
	return not item.hide_on_expressions.has(int(current_expression))

func _sync_contact_ao_uniforms() -> void:
	if _skin_mat == null or socket_system == null:
		return
	var has_crown := socket_system.get_equipped_item(int(MawaAccessoryData.SocketSlot.HEAD_TOP)) != null or socket_system.get_equipped_item(int(MawaAccessoryData.SocketSlot.FOREHEAD)) != null
	var has_glasses := socket_system.get_equipped_item(int(MawaAccessoryData.SocketSlot.EYES)) != null
	var has_collar := socket_system.get_equipped_item(int(MawaAccessoryData.SocketSlot.NECK)) != null or socket_system.get_equipped_item(int(MawaAccessoryData.SocketSlot.BACK)) != null
	_skin_mat.set_shader_parameter("ao_crown_amount", 1.0 if has_crown else 0.0)
	_skin_mat.set_shader_parameter("ao_glasses_amount", 1.0 if has_glasses else 0.0)
	_skin_mat.set_shader_parameter("ao_collar_amount", 1.0 if has_collar else 0.0)

func _sync_spike_blendshapes() -> void:
	if _body_mesh == null or _body_mesh.mesh == null:
		return
	var hide_idx := _body_mesh.find_blend_shape_by_name(&"spikes_hide")
	var crown_idx := _body_mesh.find_blend_shape_by_name(&"spike_crown_tuck")
	if hide_idx >= 0:
		var hide_w := 1.0 if not current_spikes_enabled else clampf(1.0 - current_spike_scale, -0.4, 1.0)
		_body_mesh.set_blend_shape_value(hide_idx, hide_w)
	if crown_idx >= 0:
		var tuck_w := 1.0 if (current_spikes_enabled and socket_system != null and socket_system.requires_crown_spike_tuck()) else 0.0
		_body_mesh.set_blend_shape_value(crown_idx, tuck_w)
