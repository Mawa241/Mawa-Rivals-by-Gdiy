extends RefCounted
class_name GraphicsQualityManager

# ==============================================================================
# MAWA RIVALS — DUAL CANONICAL GRAPHICS PROFILES (HIGH QUALITY & PERFORMANCE)
# Designed from the ground up around two flagship profiles that preserve the
# exact same AAA artistic identity (AgX filmic color grading, rich chromatic
# shadows, Organic Velvet Satin character pigment, readable cast shadows):
#   - "high_quality" : Native 100% 3D scale, MSAA 4x, 4096px 4-split shadows,
#                      Forward+ SSAO, 5-stage HDR Glow, ReflectionProbe,
#                      3-octave 3D micro-relief normals, 13-tap DoF bokeh,
#                      live 3D HUD & speech portraits.
#   - "performance"  : Crisp 88% 3D scale + FXAA, 2048px 2-split shadows
#                      (1024px orthogonal on GL Compatibility / low-VRAM),
#                      0 positional shadow maps, 2-stage lightweight HDR Glow,
#                      analytical sky IBL reflections, fast shader tier keeping
#                      100% of baked AO / SSS / rim / color grading, cached 3D
#                      portraits, and reduced MultiMesh particle density for
#                      locked 60 FPS across PC, mobile, and WebGL2.
# Legacy saved keys ("high", "medium", "low") normalize seamlessly.
# ==============================================================================

const PROFILE_HIGH_QUALITY: String = "high_quality"
const PROFILE_PERFORMANCE: String = "performance"

const PROFILES: Dictionary = {
	"performance": {
		"id": "performance",
		"label": "Performance",
		"badge": "PERFORMANCE • 60 FPS",
		"desc": "Fluidité maximale 60 FPS avec identité visuelle premium intégrale : étalonnage AgX identique, ombres nettes 2K, FXAA, shaders allégés sans perte de relief AO/SSS, portraits 3D en cache et instanciation GPU.",
		"scaling_3d_scale": 0.88,
		"msaa_3d": Viewport.MSAA_DISABLED,
		"screen_space_aa": Viewport.SCREEN_SPACE_AA_FXAA,
		"shadow_enabled": true,
		"dir_shadow_size": 2048,
		"dir_shadow_size_compat": 1024,
		"dir_shadow_16bit": true,
		"pos_shadow_atlas_size": 0,
		"shadow_mode": DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,
		"shadow_mode_compat": DirectionalLight3D.SHADOW_ORTHOGONAL,
		"shadow_max_distance": 26.0,
		"shadow_blur": 1.45,
		"shadow_opacity": 0.84,
		"blend_splits": false,
		"ssao_enabled": false,
		"ssao_intensity": 0.0,
		"ssil_enabled": false,
		"ssr_enabled": false,
		"dof_enabled": false,
		"glow_enabled": true,
		"glow_intensity": 0.10,
		"glow_bloom": 0.008,
		"glow_max_level": 2,
		"reflection_probe": false,
		"extra_spots": false,
		"corner_omni_lights": true,
		"corner_omni_shadows": false,
		"corner_omni_range_mul": 0.82,
		"hud_3d_portraits": false,
		"shader_tier": 1,
		"backdrop_dof_tier": 1,
		"particle_mult": 0.50,
		"preview_scale": 0.68,
		"preview_msaa": Viewport.MSAA_DISABLED,
		"anisotropic_level": 2,
		"lru_texture_cap": 4,
		"lod_decor_distance": 24.0,
		"cull_secondary_shadows": true,
		"max_fps_hint": 60,
	},
	"high_quality": {
		"id": "high_quality",
		"label": "High Quality",
		"badge": "HIGH QUALITY • ULTRA",
		"desc": "Rendu natif 100%, MSAA 4x, ombres 4K 4-splits adoucies, occlusion ambiante SSAO, micro-relief 3D multi-octaves, reflets locaux, bokeh optique 13-taps et portraits 3D temps réel.",
		"scaling_3d_scale": 1.0,
		"msaa_3d": Viewport.MSAA_4X,
		"screen_space_aa": Viewport.SCREEN_SPACE_AA_DISABLED,
		"shadow_enabled": true,
		"dir_shadow_size": 4096,
		"dir_shadow_size_compat": 2048,
		"dir_shadow_16bit": false,
		"pos_shadow_atlas_size": 2048,
		"shadow_mode": DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS,
		"shadow_mode_compat": DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,
		"shadow_max_distance": 28.0,
		"shadow_blur": 1.58,
		"shadow_opacity": 0.86,
		"blend_splits": true,
		"ssao_enabled": true,
		"ssao_intensity": 0.85,
		"ssil_enabled": false,
		"ssr_enabled": false,
		"dof_enabled": false,
		"glow_enabled": true,
		"glow_intensity": 0.13,
		"glow_bloom": 0.012,
		"glow_max_level": 4,
		"reflection_probe": true,
		"extra_spots": true,
		"corner_omni_lights": true,
		"corner_omni_shadows": false,
		"corner_omni_range_mul": 1.0,
		"hud_3d_portraits": true,
		"shader_tier": 2,
		"backdrop_dof_tier": 2,
		"particle_mult": 1.0,
		"preview_scale": 1.0,
		"preview_msaa": Viewport.MSAA_4X,
		"anisotropic_level": 4,
		"lru_texture_cap": 8,
		"lod_decor_distance": 46.0,
		"cull_secondary_shadows": false,
		"max_fps_hint": 0,
	},
}

static func normalize_quality(raw: String) -> String:
	var q := raw.strip_edges().to_lower()
	match q:
		"high_quality", "high", "ultra", "hq":
			return PROFILE_HIGH_QUALITY
		"performance", "perf", "medium", "low", "eco":
			return PROFILE_PERFORMANCE
		_:
			return detect_recommended_quality()

static func is_high_quality(quality_id: String) -> bool:
	return normalize_quality(quality_id) == PROFILE_HIGH_QUALITY

static func is_performance(quality_id: String) -> bool:
	return normalize_quality(quality_id) == PROFILE_PERFORMANCE

static func toggle_quality(quality_id: String) -> String:
	return PROFILE_PERFORMANCE if is_high_quality(quality_id) else PROFILE_HIGH_QUALITY

static func get_profile(quality_id: String) -> Dictionary:
	return PROFILES[normalize_quality(quality_id)]

static func get_label(quality_id: String) -> String:
	return str(get_profile(quality_id).get("label", "High Quality"))

static func get_badge(quality_id: String) -> String:
	return str(get_profile(quality_id).get("badge", "HIGH QUALITY • ULTRA"))

static func get_backend_method() -> String:
	var m := RenderingServer.get_current_rendering_method()
	if m.is_empty():
		return "forward_plus"
	return m

static func is_software_adapter() -> bool:
	var adapter := RenderingServer.get_video_adapter_name().to_lower()
	if adapter.is_empty():
		return false
	return (
		"swiftshader" in adapter
		or "llvmpipe" in adapter
		or "lavapipe" in adapter
		or "microsoft basic" in adapter
		or "software" in adapter
	)

static func get_shader_tier(quality_id: String) -> int:
	if is_software_adapter():
		return 0
	var prof := get_profile(quality_id)
	var tier := int(prof.get("shader_tier", 1))
	var method := get_backend_method()
	if method == "gl_compatibility" and tier > 1:
		# Cap heaviest 3D FBM finite-difference derivatives on GLES3/WebGL2 for thermal stability
		return 1
	return tier

static func get_backdrop_dof_tier(quality_id: String) -> int:
	if is_software_adapter():
		return 0
	var method := get_backend_method()
	if is_performance(quality_id):
		if method == "gl_compatibility" or OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("web"):
			return 0
		return 1
	if method == "gl_compatibility":
		return 1
	return 2

static func should_use_3d_hud_portraits(quality_id: String) -> bool:
	if is_software_adapter():
		return false
	if OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("web"):
		return is_high_quality(quality_id) and get_backend_method() != "gl_compatibility"
	return bool(get_profile(quality_id).get("hud_3d_portraits", false))

static func detect_recommended_quality() -> String:
	if OS.has_feature("web") or OS.has_feature("android") or OS.has_feature("ios"):
		return PROFILE_PERFORMANCE
	if is_software_adapter():
		return PROFILE_PERFORMANCE
	var adapter := RenderingServer.get_video_adapter_name().to_lower()
	var method := get_backend_method()
	var cores := OS.get_processor_count()
	if method == "gl_compatibility":
		return PROFILE_PERFORMANCE
	if "intel" in adapter and ("uhd" in adapter or "hd graphics" in adapter):
		return PROFILE_PERFORMANCE
	if "radeon" in adapter and ("vega" in adapter or "graphics" in adapter) and not ("rx " in adapter):
		return PROFILE_PERFORMANCE if cores <= 6 else PROFILE_HIGH_QUALITY
	if "rtx" in adapter or "gtx 16" in adapter or "gtx 107" in adapter or "gtx 108" in adapter or "rx 6" in adapter or "rx 7" in adapter or "apple m" in adapter or "arc " in adapter:
		return PROFILE_HIGH_QUALITY
	if cores <= 4:
		return PROFILE_PERFORMANCE
	return PROFILE_HIGH_QUALITY

static func apply_global_rendering_budget(quality_id: String) -> void:
	var shader_tier := get_shader_tier(quality_id)
	RenderingServer.global_shader_parameter_set(&"mawa_shader_tier", shader_tier)
	if DisplayServer.get_name().to_lower() in ["headless", "dummy"]:
		return
	var prof := get_profile(quality_id)
	var method := get_backend_method()
	var use_compat := (method != "forward_plus" or is_software_adapter())
	var dir_sz := int(prof.get("dir_shadow_size_compat" if use_compat else "dir_shadow_size", 2048))
	var dir_16 := bool(prof.get("dir_shadow_16bit", false)) or use_compat
	RenderingServer.directional_shadow_atlas_set_size(dir_sz, dir_16)

static func apply_to_viewport(vp: Viewport, quality_id: String) -> void:
	if vp == null:
		return
	var norm_q := normalize_quality(quality_id)
	var prof := get_profile(norm_q)
	apply_global_rendering_budget(norm_q)
	var method := get_backend_method()
	var target_scale := float(prof["scaling_3d_scale"])
	if is_software_adapter():
		target_scale = minf(target_scale, 0.78)
	elif method == "gl_compatibility":
		target_scale = maxf(target_scale, 0.90)
	vp.scaling_3d_scale = target_scale
	if method == "gl_compatibility" or is_software_adapter():
		vp.msaa_3d = Viewport.MSAA_DISABLED if is_performance(norm_q) else Viewport.MSAA_2X
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	else:
		vp.msaa_3d = int(prof["msaa_3d"]) as Viewport.MSAA
		vp.screen_space_aa = int(prof["screen_space_aa"]) as Viewport.ScreenSpaceAA
	vp.positional_shadow_atlas_size = 0 if (method == "gl_compatibility" or is_software_adapter()) else int(prof.get("pos_shadow_atlas_size", 0))
	vp.use_taa = false

static func apply_to_subviewport(svp: SubViewport, base_size_px: int, quality_id: String) -> void:
	if svp == null:
		return
	var prof := get_profile(quality_id)
	var parent_c := svp.get_parent() as SubViewportContainer
	if parent_c == null or not parent_c.stretch:
		var scaled := clampi(int(roundf(float(base_size_px) * float(prof["preview_scale"]))), 84, 640)
		svp.size = Vector2i(scaled, scaled)
	var method := get_backend_method()
	if method == "gl_compatibility" or is_software_adapter():
		svp.msaa_3d = Viewport.MSAA_DISABLED
	else:
		svp.msaa_3d = int(prof["preview_msaa"]) as Viewport.MSAA
	svp.positional_shadow_atlas_size = 0
	svp.use_taa = false

static func get_particle_scale(quality_id: String) -> float:
	if is_software_adapter():
		return 0.30
	return float(get_profile(quality_id).get("particle_mult", 1.0))

static func scale_particle_amount(base_amount: int, quality_id: String, min_amount: int = 4) -> int:
	return maxi(min_amount, int(roundf(float(base_amount) * get_particle_scale(quality_id))))

static func get_lru_texture_cap(quality_id: String) -> int:
	if is_software_adapter() or OS.has_feature("web"):
		return 4
	return int(get_profile(quality_id).get("lru_texture_cap", 6))
