@tool
extends Resource
class_name MawaCharacterConfig

@export var character_id: StringName = &"custom_mawa"
@export var display_name: String = "Mawa Rivals Hero"

@export_group("Skin Palette & Organic Velvet Satin PBR")
@export var skin_primary_color: Color = Color(0.0, 0.482, 1.0, 1.0)
@export var skin_shadow_color: Color = Color(0.0, 0.227, 0.608, 1.0)
@export var skin_secondary_color: Color = Color(0.28, 0.86, 1.0, 1.0)
@export_range(0, 8, 1) var skin_mode: int = 0
@export_range(0.36, 0.88, 0.01) var skin_roughness: float = 0.50
@export var brow_color: Color = Color(0.094, 0.094, 0.102, 1.0)

@export_group("Cranial Spikes")
@export var spikes_enabled: bool = true
@export_range(0.0, 1.4, 0.05) var spike_scale: float = 1.0

@export_group("High-Top Sneakers Multi-Zone Palette")
@export var sneaker_upper_color: Color = Color(0.0, 0.482, 1.0, 1.0)
@export var sneaker_stripe_color: Color = Color(1.0, 1.0, 1.0, 1.0)
@export var sneaker_laces_color: Color = Color(1.0, 1.0, 1.0, 1.0)
@export var sneaker_sole_color: Color = Color(0.96, 0.96, 0.96, 1.0)
@export_range(0.0, 0.95, 0.05) var sneaker_stripe_metallic: float = 0.0

@export_group("Pose & Expression")
@export var default_pose: StringName = &"idle_crossed_arms"
@export var default_expression: MawaAccessoryData.ExpressionType = MawaAccessoryData.ExpressionType.IDLE
@export var idle_mood: StringName = &"cool" # &"cool" (smile/smirk) or &"determined" (stern brow & mouth)

@export_group("Modular Accessories (SocketSlot -> MawaAccessoryData)")
@export var accessories: Dictionary = {}
