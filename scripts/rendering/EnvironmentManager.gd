extends RefCounted
class_name EnvironmentManager

# ==============================================================================
# MAWA RIVALS — RENDERING CORE: ENVIRONMENT & REFLECTION IBL MANAGER
# Translates "Environment Manager" & "Reflection System" into concrete Godot 4.5
# structures:
# - Preserves 100% identical AgX Filmic tone mapping, warm contrast, saturation,
#   and ProceduralSkyMaterial IBL across BOTH "high_quality" and "performance"
#   so Performance mode NEVER looks washed out, grey, or visually downgraded.
# - Manages Forward+ box-projected ReflectionProbe ("high_quality") vs zero-cost
#   analytical Sky IBL reflection fallback ("performance" / Mobile / GL Compat).
# ==============================================================================

const AGX_EXPOSURE_DEFAULT: float = 0.98
const AGX_CONTRAST: float = 1.07
const AGX_SATURATION: float = 1.05
const REFLECTION_PROBE_INTENSITY: float = 0.28

func configure_arena_environment(
	world_env: WorldEnvironment,
	arena_cfg: Dictionary,
	_profile: Dictionary,
	_backend_method: String
) -> Dictionary:
	if world_env == null:
		return {"environment": null, "sky_material": null}

	var base_env: Environment = world_env.environment
	var env: Environment = base_env.duplicate() if base_env != null else Environment.new()

	env.background_mode = Environment.BG_COLOR
	env.background_color = arena_cfg.get("bg_color", Color(0.08, 0.06, 0.16, 1.0)) as Color

	# Balanced Natural Daylight / Golden-Hour Sky IBL Fill (crisp stone veining, zero plastic glare)
	var amb_col: Color = arena_cfg.get("ambient_color", Color(0.92, 0.90, 0.86)) as Color
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = amb_col.lerp(Color(0.56, 0.68, 0.86), 0.38)
	sky_mat.sky_horizon_color = amb_col.lerp(Color(0.84, 0.82, 0.78), 0.36)
	sky_mat.ground_horizon_color = amb_col.darkened(0.46)
	sky_mat.ground_bottom_color = amb_col.darkened(0.68)
	sky_mat.sun_angle_max = 28.0
	sky.sky_material = sky_mat

	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	var base_amb_e := float(arena_cfg.get("ambient_energy", 0.44))
	env.ambient_light_energy = clampf(base_amb_e * 0.66, 0.26, 0.32)
	# Analytical Sky Reflection stays active on BOTH profiles so metallic gold & crystal walls gleam even without ReflectionProbe!
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	# Identical Filmic AgX Color Grading on BOTH High Quality & Performance!
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = AGX_EXPOSURE_DEFAULT
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.00
	env.adjustment_contrast = AGX_CONTRAST
	env.adjustment_saturation = AGX_SATURATION

	# Crisp optical clarity across foreground plateau (background detachment handled by dedicated optical DoF backdrop shader)
	env.volumetric_fog_enabled = false
	env.fog_enabled = false

	world_env.environment = env
	return {
		"environment": env,
		"sky_material": sky_mat,
	}

func sync_reflection_system(arena_root: Node, profile: Dictionary, backend_method: String, is_software: bool) -> ReflectionProbe:
	if arena_root == null:
		return null
	var want_probe := bool(profile.get("reflection_probe", false)) and backend_method == "forward_plus" and not is_software
	var existing_rp := arena_root.get_node_or_null("ArenaReflectionProbe") as ReflectionProbe
	if want_probe:
		if existing_rp == null:
			var rp := ReflectionProbe.new()
			rp.name = "ArenaReflectionProbe"
			rp.size = Vector3(18.0, 12.0, 18.0)
			rp.position = Vector3(0.0, 3.2, 0.0)
			rp.intensity = REFLECTION_PROBE_INTENSITY
			rp.box_projection = true
			rp.update_mode = ReflectionProbe.UPDATE_ONCE
			rp.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
			arena_root.add_child(rp)
			return rp
		existing_rp.intensity = REFLECTION_PROBE_INTENSITY
		existing_rp.update_mode = ReflectionProbe.UPDATE_ONCE
		return existing_rp
	if existing_rp != null:
		arena_root.remove_child(existing_rp)
		existing_rp.queue_free()
	return null

func apply_time_of_day(env: Environment, sky_mat: ProceduralSkyMaterial, tod_sample: Dictionary) -> void:
	if sky_mat != null:
		sky_mat.sky_top_color = tod_sample.get("sky_top", sky_mat.sky_top_color) as Color
		sky_mat.sky_horizon_color = tod_sample.get("sky_horizon", sky_mat.sky_horizon_color) as Color
	if env != null:
		env.ambient_light_energy = float(tod_sample.get("ambient_energy", 0.34)) * 0.88
		env.tonemap_exposure = float(tod_sample.get("exposure", AGX_EXPOSURE_DEFAULT))
