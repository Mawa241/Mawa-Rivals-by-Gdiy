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
const DEFAULT_SNEAKER_DATA: MawaAccessoryData = preload("res://characters/accessories/sneakers_hightop.tres")

@export var initial_config: MawaCharacterConfig

var _model_root: Node3D
var _skeleton: Skeleton3D
var _anim_player: AnimationPlayer
var _body_mesh: MeshInstance3D
var _skin_meshes: Array[MeshInstance3D] = []
var _skin_mat: ShaderMaterial

var socket_system: MawaSocketSystem
var facial_controller: MawaFacialController

# Live state (used by Customizer & .tres exporter)
var current_config_id: StringName = &"custom_mawa"
var current_display_name: String = "Mawa Hero"
var current_skin_primary: Color = Color(0.0, 0.482, 1.0, 1.0)
var current_skin_shadow: Color = Color(0.0, 0.227, 0.608, 1.0)
var current_skin_roughness: float = 0.35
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
var current_anim: StringName = &"idle_a_pose"

var _initialized: bool = false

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

	# Configure looping on cyclical animations cleanly
	if _anim_player != null:
		for aname in [&"idle_a_pose", &"idle_crossed_arms", &"idle_fighter", &"run", &"victory"]:
			if _anim_player.has_animation(aname):
				var anim := _anim_player.get_animation(aname)
				if anim != null:
					anim.loop_mode = Animation.LOOP_LINEAR

	# Bind unique vinyl-toy ShaderMaterial across Body + Arms + Legs (single shared base mesh!)
	_skin_mat = ShaderMaterial.new()
	_skin_mat.shader = SKIN_SHADER
	_skin_meshes.clear()
	for mname in ["MawaBaseBody", "MawaArm_L", "MawaArm_R", "MawaLeg_L", "MawaLeg_R"]:
		var mi := _model_root.find_child(mname, true, false) as MeshInstance3D
		if mi != null:
			mi.material_override = _skin_mat
			_skin_meshes.append(mi)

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

func set_skin_palette(primary: Color, shadow: Color, roughness: float = 0.35) -> void:
	_ensure_initialized()
	current_skin_primary = primary
	current_skin_shadow = shadow
	current_skin_roughness = clampf(roughness, 0.12, 0.85)
	if _skin_mat != null:
		_skin_mat.set_shader_parameter("primary_color", current_skin_primary)
		_skin_mat.set_shader_parameter("shadow_tint_color", current_skin_shadow)
		_skin_mat.set_shader_parameter("roughness_val", current_skin_roughness)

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
	if facial_controller != null:
		facial_controller.set_expression(int(expr))
	if socket_system != null:
		socket_system.apply_expression_rules(int(expr))

func play_anim(anim_name: StringName) -> void:
	_ensure_initialized()
	current_anim = anim_name
	if _anim_player == null:
		return
	if _anim_player.has_animation(anim_name):
		_anim_player.play(anim_name, 0.16)
	elif _anim_player.has_animation(&"idle_a_pose"):
		_anim_player.play(&"idle_a_pose", 0.16)
	# Re-apply expression rules after animation switch so Bone_Glasses override stays synced
	if socket_system != null:
		socket_system.apply_expression_rules(int(current_expression))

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

func export_current_config(custom_name: String = "Custom Mawa") -> MawaCharacterConfig:
	_ensure_initialized()
	var cfg := MawaCharacterConfig.new()
	cfg.character_id = StringName(custom_name.to_lower().replace(" ", "_"))
	cfg.display_name = custom_name
	cfg.skin_primary_color = current_skin_primary
	cfg.skin_shadow_color = current_skin_shadow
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
