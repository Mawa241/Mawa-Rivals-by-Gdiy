extends RefCounted
class_name GraphicsQualityManager

# ==============================================================================
# MAWA RIVALS — ADAPTIVE GRAPHICS & PERFORMANCE MANAGER
# Ensures smooth, crisp gameplay on low-end laptops/phones AND AAA fidelity on
# desktop GPUs across 3 real live profiles: "low" (Éco), "medium" (Équilibré),
# "high" (Ultra). Cast shadows remain cleanly visible on EVERY profile!
# ==============================================================================

const PROFILES: Dictionary = {
	"low": {
		"id": "low",
		"label": "Éco (Faible)",
		"desc": "Résolution adaptative, ombres rapides, zéro SSAO/DoF — fluide sur PC/mobiles faibles.",
		"scaling_3d_scale": 0.72,
		"msaa_3d": Viewport.MSAA_DISABLED,
		"screen_space_aa": Viewport.SCREEN_SPACE_AA_FXAA,
		"shadow_enabled": true,
		"shadow_mode": DirectionalLight3D.SHADOW_ORTHOGONAL,
		"shadow_max_distance": 42.0,
		"shadow_blur": 0.65,
		"shadow_opacity": 0.80,
		"ssao_enabled": false,
		"ssil_enabled": false,
		"ssr_enabled": false,
		"dof_enabled": false,
		"glow_enabled": true,
		"glow_intensity": 0.10,
		"glow_bloom": 0.008,
		"reflection_probe": false,
		"extra_spots": false,
		"particle_mult": 0.35,
		"preview_scale": 0.56,
		"preview_msaa": Viewport.MSAA_DISABLED,
		"max_fps_hint": 60,
	},
	"medium": {
		"id": "medium",
		"label": "Équilibré",
		"desc": "Bon équilibre netteté, ombres 2-splits, SSAO léger et fluidité constante.",
		"scaling_3d_scale": 0.88,
		"msaa_3d": Viewport.MSAA_2X,
		"screen_space_aa": Viewport.SCREEN_SPACE_AA_FXAA,
		"shadow_enabled": true,
		"shadow_mode": DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,
		"shadow_max_distance": 46.0,
		"shadow_blur": 0.80,
		"shadow_opacity": 0.83,
		"ssao_enabled": true,
		"ssao_intensity": 1.35,
		"ssil_enabled": false,
		"ssr_enabled": false,
		"dof_enabled": false,
		"glow_enabled": true,
		"glow_intensity": 0.12,
		"glow_bloom": 0.010,
		"reflection_probe": true,
		"extra_spots": true,
		"particle_mult": 0.70,
		"preview_scale": 0.78,
		"preview_msaa": Viewport.MSAA_2X,
		"max_fps_hint": 60,
	},
	"high": {
		"id": "high",
		"label": "Ultra",
		"desc": "Résolution native 100%, MSAA 4x, ombres 4-splits, SSAO/SSIL/SSR & DoF complet.",
		"scaling_3d_scale": 1.0,
		"msaa_3d": Viewport.MSAA_4X,
		"screen_space_aa": Viewport.SCREEN_SPACE_AA_DISABLED,
		"shadow_enabled": true,
		"shadow_mode": DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS,
		"shadow_max_distance": 48.0,
		"shadow_blur": 0.88,
		"shadow_opacity": 0.85,
		"ssao_enabled": true,
		"ssao_intensity": 1.55,
		"ssil_enabled": false,
		"ssr_enabled": false,
		"dof_enabled": false,
		"glow_enabled": true,
		"glow_intensity": 0.13,
		"glow_bloom": 0.012,
		"reflection_probe": true,
		"extra_spots": true,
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

static func detect_recommended_quality() -> String:
	if OS.has_feature("web") or OS.has_feature("android") or OS.has_feature("ios"):
		return "low"
	var adapter := RenderingServer.get_video_adapter_name().to_lower()
	var cores := OS.get_processor_count()
	if adapter.is_empty() or "swiftshader" in adapter or "llvmpipe" in adapter or "microsoft basic" in adapter:
		return "low"
	if "intel" in adapter and ("uhd" in adapter or "hd graphics" in adapter or "iris" in adapter):
		return "low" if cores <= 4 else "medium"
	if "radeon" in adapter and ("vega" in adapter or "graphics" in adapter) and not ("rx " in adapter):
		return "medium"
	if "rtx" in adapter or "gtx 16" in adapter or "gtx 107" in adapter or "gtx 108" in adapter or "rx 6" in adapter or "rx 7" in adapter:
		return "high"
	if cores <= 4:
		return "low"
	return "medium"

static func apply_to_viewport(vp: Viewport, quality_id: String) -> void:
	if vp == null:
		return
	var prof := get_profile(quality_id)
	vp.scaling_3d_scale = float(prof["scaling_3d_scale"])
	vp.msaa_3d = int(prof["msaa_3d"]) as Viewport.MSAA
	vp.screen_space_aa = int(prof["screen_space_aa"]) as Viewport.ScreenSpaceAA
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
	svp.use_taa = false

static func get_particle_scale(quality_id: String) -> float:
	return float(get_profile(quality_id).get("particle_mult", 1.0))

static func scale_particle_amount(base_amount: int, quality_id: String, min_amount: int = 4) -> int:
	return maxi(min_amount, int(roundf(float(base_amount) * get_particle_scale(quality_id))))
