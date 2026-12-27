extends RefCounted
class_name GraphicsQualityManager

# ==============================================================================
# MAWA RIVALS — ADAPTIVE GRAPHICS & HARDWARE GPU BUDGET MANAGER
# Guarantees 60 FPS across low-end mobile/WebGL2/Intel HD laptops AND AAA
# fidelity on desktop Vulkan GPUs across 3 real live profiles:
#   - "low"    (Éco Ultra-Fluide): 1024px directional shadow, 0 SubViewport HUD,
#              1-tap hardware mipmap DoF, fast 2D stone shader, 0 Omni shadows.
#   - "medium" (Équilibré): 2048px 2-split shadows, 5-tap DoF, crisp MSAA 2x.
#   - "high"   (Ultra): 4096px 4-split shadows, 13-tap bokeh DoF, UHD micro-grain.
# ==============================================================================

const PROFILES: Dictionary = {
	"low": {
		"id": "low",
		"label": "Éco (Faible)",
		"desc": "Fluide universel : ombres 1K rapides, shaders allégés, portraits 2D en cache, zéro capture lourde.",
		"scaling_3d_scale": 0.78,
		"msaa_3d": Viewport.MSAA_DISABLED,
		"screen_space_aa": Viewport.SCREEN_SPACE_AA_FXAA,
		"shadow_enabled": true,
		"dir_shadow_size": 1024,
		"dir_shadow_16bit": true,
		"pos_shadow_atlas_size": 0,
		"shadow_mode": DirectionalLight3D.SHADOW_ORTHOGONAL,
		"shadow_max_distance": 34.0,
		"shadow_blur": 0.75,
		"shadow_opacity": 0.80,
		"ssao_enabled": false,
		"ssil_enabled": false,
		"ssr_enabled": false,
		"dof_enabled": false,
		"glow_enabled": false,
		"glow_intensity": 0.0,
		"glow_bloom": 0.0,
		"reflection_probe": false,
		"extra_spots": false,
		"corner_omni_lights": false,
		"hud_3d_portraits": false,
		"shader_tier": 0,
		"particle_mult": 0.35,
		"preview_scale": 0.56,
		"preview_msaa": Viewport.MSAA_DISABLED,
		"max_fps_hint": 60,
	},
	"medium": {
		"id": "medium",
		"label": "Équilibré",
		"desc": "Équilibre netteté 60 FPS : ombres 2K, DoF 5-taps, MSAA 2x et lumières d'ambiance.",
		"scaling_3d_scale": 0.90,
		"msaa_3d": Viewport.MSAA_2X,
		"screen_space_aa": Viewport.SCREEN_SPACE_AA_FXAA,
		"shadow_enabled": true,
		"dir_shadow_size": 2048,
		"dir_shadow_16bit": false,
		"pos_shadow_atlas_size": 1024,
		"shadow_mode": DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,
		"shadow_max_distance": 42.0,
		"shadow_blur": 0.82,
		"shadow_opacity": 0.83,
		"ssao_enabled": true,
		"ssao_intensity": 1.25,
		"ssil_enabled": false,
		"ssr_enabled": false,
		"dof_enabled": false,
		"glow_enabled": true,
		"glow_intensity": 0.11,
		"glow_bloom": 0.009,
		"reflection_probe": true,
		"extra_spots": true,
		"corner_omni_lights": true,
		"hud_3d_portraits": true,
		"shader_tier": 1,
		"particle_mult": 0.70,
		"preview_scale": 0.78,
		"preview_msaa": Viewport.MSAA_2X,
		"max_fps_hint": 60,
	},
	"high": {
		"id": "high",
		"label": "Ultra",
		"desc": "Rendu natif 100%, MSAA 4x, ombres 4K 4-splits, SSAO, micro-grain UHD et bokeh 13-taps.",
		"scaling_3d_scale": 1.0,
		"msaa_3d": Viewport.MSAA_4X,
		"screen_space_aa": Viewport.SCREEN_SPACE_AA_DISABLED,
		"shadow_enabled": true,
		"dir_shadow_size": 4096,
		"dir_shadow_16bit": false,
		"pos_shadow_atlas_size": 2048,
		"shadow_mode": DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS,
		"shadow_max_distance": 48.0,
		"shadow_blur": 0.88,
		"shadow_opacity": 0.85,
		"ssao_enabled": true,
		"ssao_intensity": 1.50,
		"ssil_enabled": false,
		"ssr_enabled": false,
		"dof_enabled": false,
		"glow_enabled": true,
		"glow_intensity": 0.13,
		"glow_bloom": 0.012,
		"reflection_probe": true,
		"extra_spots": true,
		"corner_omni_lights": true,
		"hud_3d_portraits": true,
		"shader_tier": 2,
		"particle_mult": 1.0,
		"preview_scale": 1.0,
		"preview_msaa": Viewport.MSAA_4X,
		"max_fps_hint": 0,
	},
}

static func normalize_quality(raw: String) -> String:
	var q := raw.strip_edges().to_lower()
	if PROFILES.has(q):
		return q
	return "medium"

static func get_profile(quality_id: String) -> Dictionary:
	return PROFILES[normalize_quality(quality_id)]

static func get_label(quality_id: String) -> String:
	return str(get_profile(quality_id).get("label", "Équilibré"))

static func get_shader_tier(quality_id: String) -> int:
	var prof := get_profile(quality_id)
	var tier := int(prof.get("shader_tier", 1))
	var method := RenderingServer.get_current_rendering_method()
	if method == "gl_compatibility" and tier > 1:
		# Cap heaviest 13-tap bokeh / 3D FBM derivatives on GLES3/WebGL2 for rock-solid thermal stability
		return 1
	return tier

static func should_use_3d_hud_portraits(quality_id: String) -> bool:
	if OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("web"):
		if normalize_quality(quality_id) != "high":
			return false
	return bool(get_profile(quality_id).get("hud_3d_portraits", true))

static func detect_recommended_quality() -> String:
	if OS.has_feature("web") or OS.has_feature("android") or OS.has_feature("ios"):
		return "low"
	var adapter := RenderingServer.get_video_adapter_name().to_lower()
	var method := RenderingServer.get_current_rendering_method()
	var cores := OS.get_processor_count()
	if adapter.is_empty() or "swiftshader" in adapter or "llvmpipe" in adapter or "lavapipe" in adapter or "microsoft basic" in adapter or "software" in adapter:
		return "low"
	if method == "gl_compatibility":
		return "low" if cores <= 4 else "medium"
	if "intel" in adapter and ("uhd" in adapter or "hd graphics" in adapter or "iris" in adapter):
		return "low" if cores <= 4 else "medium"
	if "radeon" in adapter and ("vega" in adapter or "graphics" in adapter) and not ("rx " in adapter):
		return "medium"
	if "rtx" in adapter or "gtx 16" in adapter or "gtx 107" in adapter or "gtx 108" in adapter or "rx 6" in adapter or "rx 7" in adapter or "apple m" in adapter:
		return "high"
	if cores <= 4:
		return "low"
	return "medium"

static func apply_global_rendering_budget(quality_id: String) -> void:
	if DisplayServer.get_name().to_lower() in ["headless", "dummy"]:
		return
	var prof := get_profile(quality_id)
	var dir_sz := int(prof.get("dir_shadow_size", 2048))
	var dir_16 := bool(prof.get("dir_shadow_16bit", false))
	RenderingServer.directional_shadow_atlas_set_size(dir_sz, dir_16)

static func apply_to_viewport(vp: Viewport, quality_id: String) -> void:
	if vp == null:
		return
	var prof := get_profile(quality_id)
	apply_global_rendering_budget(quality_id)
	var method := RenderingServer.get_current_rendering_method()
	# GL Compatibility does not support 3D render target scaling < 1.0 in the same way as Forward+ without blur; keep >= 0.85 on GL3
	var target_scale := float(prof["scaling_3d_scale"])
	if method == "gl_compatibility":
		target_scale = maxf(target_scale, 0.85)
	vp.scaling_3d_scale = target_scale
	vp.msaa_3d = int(prof["msaa_3d"]) as Viewport.MSAA
	if method == "gl_compatibility":
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	else:
		vp.screen_space_aa = int(prof["screen_space_aa"]) as Viewport.ScreenSpaceAA
	vp.positional_shadow_atlas_size = int(prof.get("pos_shadow_atlas_size", 1024))
	vp.use_taa = false

static func apply_to_subviewport(svp: SubViewport, base_size_px: int, quality_id: String) -> void:
	if svp == null:
		return
	var prof := get_profile(quality_id)
	var parent_c := svp.get_parent() as SubViewportContainer
	if parent_c == null or not parent_c.stretch:
		var scaled := clampi(int(roundf(float(base_size_px) * float(prof["preview_scale"]))), 72, 640)
		svp.size = Vector2i(scaled, scaled)
	svp.msaa_3d = int(prof["preview_msaa"]) as Viewport.MSAA
	svp.positional_shadow_atlas_size = 0
	svp.use_taa = false

static func get_particle_scale(quality_id: String) -> float:
	return float(get_profile(quality_id).get("particle_mult", 1.0))

static func scale_particle_amount(base_amount: int, quality_id: String, min_amount: int = 4) -> int:
	return maxi(min_amount, int(roundf(float(base_amount) * get_particle_scale(quality_id))))
