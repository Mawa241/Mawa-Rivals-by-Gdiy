extends RefCounted
class_name PostProcessingManager

# ==============================================================================
# MAWA RIVALS — RENDERING CORE: POST-PROCESSING, AA & OPTICAL DoF MANAGER
# Translates "Post Processing Manager" into concrete Godot 4.5 post-process &
# viewport stages with backend capability guards (Forward+ / Mobile / GL Compat):
# - High Quality : Native 100% scale, MSAA 4x, Forward+ contact SSAO, 5-level
#                  disciplined HDR Glow (threshold 1.52), 13-tap 2-ring DoF.
# - Performance  : Crisp 88% scale + FXAA, 0-cost baked/analytical AO (SSAO off),
#                  2-level lightweight emissive HDR Glow, 5-tap (or 1-tap GL3)
#                  hardware-mipmap DoF preserving identical background detachment.
# ==============================================================================

const HDR_GLOW_THRESHOLD: float = 1.52

func apply_post_processing(
	env: Environment,
	camera: Camera3D,
	backdrop_mat: ShaderMaterial,
	quality_id: String,
	profile: Dictionary,
	backend_method: String,
	is_software: bool
) -> void:
	var is_fwd_plus := (backend_method == "forward_plus") and not is_software
	var is_hq := GraphicsQualityManager.is_high_quality(quality_id) and not is_software

	if env != null:
		# 1. Grounded Contact Ambient Occlusion (Forward+ only; cleanly bypassed in Performance & Mobile/GL3)
		env.ssao_enabled = bool(profile.get("ssao_enabled", false)) and is_fwd_plus
		env.ssao_radius = 0.58
		env.ssao_intensity = minf(float(profile.get("ssao_intensity", 0.85)), 0.85)
		env.ssao_power = 1.35
		env.ssao_detail = 0.28
		env.ssao_horizon = 0.18

		# 2. Strictly disable stochastic SSIL & wet-floor SSR -> guarantees ZERO temporal shimmer on stone slabs!
		env.ssil_enabled = false
		env.ssr_enabled = false

		# 3. Disciplined HDR Glow (threshold 1.52 -> zero bloom wash on stone tiles/characters, rich emissive LEDs/flames!)
		var allow_glow := bool(profile.get("glow_enabled", true)) and not is_software
		env.glow_enabled = allow_glow
		env.glow_normalized = true
		env.glow_intensity = float(profile.get("glow_intensity", 0.11))
		env.glow_bloom = float(profile.get("glow_bloom", 0.010))
		env.glow_hdr_threshold = HDR_GLOW_THRESHOLD
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
		var max_lvl := int(profile.get("glow_max_level", 4 if is_hq else 2))
		env.set_glow_level(0, 0.18)
		env.set_glow_level(1, 0.52)
		env.set_glow_level(2, 0.46 if max_lvl >= 2 else 0.0)
		env.set_glow_level(3, 0.20 if max_lvl >= 3 else 0.0)
		env.set_glow_level(4, 0.06 if max_lvl >= 4 else 0.0)

	# 4. Keep 3D foreground camera attributes tack-sharp (DoF detachment runs exclusively on the 16:9 world backdrop!)
	if camera != null:
		var cam_attr := camera.attributes as CameraAttributesPractical
		if cam_attr == null:
			cam_attr = CameraAttributesPractical.new()
			camera.attributes = cam_attr
		cam_attr.dof_blur_far_enabled = false
		cam_attr.dof_blur_near_enabled = false

	# 5. Synchronize optical DoF bokeh sampling tier on the 16:9 background vista shader
	if backdrop_mat != null:
		var dof_tier := GraphicsQualityManager.get_backdrop_dof_tier(quality_id)
		backdrop_mat.set_shader_parameter("quality_tier", dof_tier)
