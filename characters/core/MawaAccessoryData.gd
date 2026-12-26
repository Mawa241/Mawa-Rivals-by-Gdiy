@tool
extends Resource
class_name MawaAccessoryData

enum SocketSlot {
	HEAD_TOP = 0,
	FOREHEAD = 1,
	EARS = 2,
	EYES = 3,
	NECK = 4,
	NECK_PENDANT = 5,
	BACK = 6,
	WRISTS = 7,
	FEET = 8,
}

enum ExpressionType {
	IDLE = 0,
	LAUGH_VICTORY = 1,
	HURT_DAMAGE = 2,
	ATTACK_HYPE = 3,
}

@export var id: StringName = &""
@export var display_name: String = ""
@export var slot: SocketSlot = SocketSlot.HEAD_TOP
@export var mesh_scene: PackedScene
@export var mesh_scene_right: PackedScene
@export var exclusive_tags: Array[StringName] = []
@export var hide_on_expressions: Array[int] = []
@export var expression_offset_overrides: Dictionary = {}
@export var recolorable_zones: Dictionary = {}

@export_group("Socket Alignment")
@export var local_offset: Vector3 = Vector3.ZERO
@export var local_rotation_deg: Vector3 = Vector3.ZERO
@export var local_scale: Vector3 = Vector3.ONE
@export var tucks_crown_spikes: bool = false
@export var uses_led_pulse: bool = false
@export var led_color: Color = Color(0.0, 0.898, 1.0, 1.0)
@export var hide_neck_chain_if_equipped: bool = false

static func get_slot_label(s: SocketSlot) -> String:
	match s:
		SocketSlot.HEAD_TOP: return "HEAD_TOP"
		SocketSlot.FOREHEAD: return "FOREHEAD"
		SocketSlot.EARS: return "EARS"
		SocketSlot.EYES: return "EYES"
		SocketSlot.NECK: return "NECK"
		SocketSlot.NECK_PENDANT: return "NECK_PENDANT"
		SocketSlot.BACK: return "BACK"
		SocketSlot.WRISTS: return "WRISTS"
		SocketSlot.FEET: return "FEET"
	return "UNKNOWN"
