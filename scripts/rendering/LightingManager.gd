extends RefCounted
class_name LightingManager

# ==============================================================================
# MAWA RIVALS — RENDERING CORE: LIGHTING & SHADOW BUDGET MANAGER
# Translates "Lighting Manager" into concrete Godot 4.5 Directional & Positional
# light budgets across Forward+, Mobile, and GL Compatibility backends:
# - High Quality : 4096px 4-split blended directional shadows + full corner Omnis.
# - Performance  : 2048px 2-split directional shadows (1024px orthogonal on GL
#                  Compatibility / software rasterizer) with identical rich
#                  shadow_opacity (0.84..0.88) and anti-acne bias calibration,
#                  plus distance-faded shadowless corner Omnis.
# ==============================================================================

const KEY_LIGHT_DEFAULT_POS := Vector3(-11.2, 11.4, -9.6)
const RIM_LIGHT_DEFAULT_POS := Vector3(7.4, 6.2, 8.0)

func configure_arena_lighting(
	arena_root: Node3D,
	key_light: DirectionalLight3D,
	arena_cfg: Dictionary,
	profile: Dictionary,
	backend_method: String,
	is_software: bool,
	corner_lights: Array = []
) -> DirectionalLight3D:
	var use_compat := (backend_method != "forward_plus" or is_software)

	if key_light != null:
		var base_col: Color = arena_cfg.get("dir_light_color", Color.WHITE) as Color
		key_light.light_color = base_col.lerp(Color(1.0, 0.97, 0.90), 0.35)
		key_light.light_energy = clampf(float(arena_cfg.get("dir_light_energy", 1.38)) * 1.08, 1.38, 1.54)
		key_light.light_angular_distance = 0.65
		key_light.look_at_from_position(KEY_LIGHT_DEFAULT_POS, Vector3.ZERO, Vector3.UP)

		key_light.shadow_enabled = bool(profile.get("shadow_enabled", true))
		key_light.shadow_blur = maxf(float(profile.get("shadow_blur", 1.45)), 1.35)
		# Keep strong, crisp cast-shadow readability on BOTH High Quality and Performance!
		key_light.shadow_opacity = clampf(float(profile.get("shadow_opacity", 0.85)) + 0.02, 0.80, 0.88)
		# Calibrated anti-acne biases -> ZERO stripe artifacts on the floating stone plateau
		key_light.shadow_bias = 0.065 if not use_compat else 0.08
		key_light.shadow_normal_bias = 1.35 if not use_compat else 1.55

		var mode_key := "shadow_mode_compat" if use_compat else "shadow_mode"
		key_light.directional_shadow_mode = int(profile.get(mode_key, DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS)) as DirectionalLight3D.ShadowMode
		key_light.directional_shadow_max_distance = minf(float(profile.get("shadow_max_distance", 26.0)), 28.0)
		key_light.directional_shadow_blend_splits = bool(profile.get("blend_splits", false)) and not use_compat

	var rim: DirectionalLight3D = null
	if arena_root != null:
		rim = arena_root.get_node_or_null("ArenaRimLight") as DirectionalLight3D
		if rim == null:
			rim = DirectionalLight3D.new()
			rim.name = "ArenaRimLight"
			arena_root.add_child(rim)
		rim.light_color = Color(0.86, 0.92, 1.0)
		rim.light_energy = 0.08
		rim.shadow_enabled = false
		rim.look_at_from_position(RIM_LIGHT_DEFAULT_POS, Vector3.ZERO, Vector3.UP)

		# Ensure legacy overhead SpotLights stay removed so board colors stay pure
		for legacy_spot: String in ["VolumetricSpotL", "VolumetricSpotR"]:
			var sp := arena_root.get_node_or_null(legacy_spot)
			if sp != null:
				sp.queue_free()

	apply_corner_light_budget(corner_lights, profile, is_software)
	return rim

func apply_corner_light_budget(corner_lights: Array, profile: Dictionary, is_software: bool) -> void:
	var show_omnis := bool(profile.get("corner_omni_lights", true)) and not is_software
	var allow_shadows := bool(profile.get("corner_omni_shadows", false)) and not is_software
	var range_mul := float(profile.get("corner_omni_range_mul", 1.0))
	for cl_v in corner_lights:
		var cl := cl_v as OmniLight3D
		if cl == null or not is_instance_valid(cl):
			continue
		cl.visible = show_omnis
		cl.shadow_enabled = allow_shadows
		cl.distance_fade_enabled = true
		cl.distance_fade_begin = 20.0 * range_mul
		cl.distance_fade_length = 6.0
		if not cl.has_meta("base_range"):
			cl.set_meta("base_range", cl.omni_range)
		var base_r := float(cl.get_meta("base_range", 3.9))
		cl.omni_range = base_r * range_mul
