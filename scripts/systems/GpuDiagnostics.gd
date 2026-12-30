extends Node

# ==============================================================================
# MAWA RIVALS — HARDWARE GPU DIAGNOSTICS & SOFTWARE FALLBACK GUARD
# Logs the active hardware GPU adapter, vendor, rendering driver (Vulkan / D3D12
# / Metal / OpenGL3 / WebGL2) and rendering method (forward_plus / mobile /
# gl_compatibility) at boot, and detects CPU software rasterizer fallbacks
# (SwiftShader, llvmpipe, lavapipe, Microsoft Basic Render Driver, WARP).
# ==============================================================================

signal diagnostics_ready(report: Dictionary)

const SOFTWARE_RENDERER_TOKENS: Array[String] = [
	"swiftshader",
	"llvmpipe",
	"softpipe",
	"lavapipe",
	"microsoft basic",
	"basic render driver",
	"software rasterizer",
	"gdi generic",
	"d3d11 warp",
	"angle (software",
]

var adapter_name: String = ""
var adapter_vendor: String = ""
var api_version: String = ""
var rendering_method: String = ""
var rendering_driver: String = ""
var adapter_type: int = 0
var is_headless: bool = false
var software_fallback_detected: bool = false
var hardware_accelerated: bool = true
var compatibility_mode: bool = false
var boot_report: Dictionary = {}

func _ready() -> void:
	run_startup_probe()
	_enforce_mobile_landscape()
	call_deferred("_apply_post_boot_guards")

func run_startup_probe() -> Dictionary:
	var disp_name := DisplayServer.get_name().to_lower()
	is_headless = (disp_name == "headless" or disp_name == "dummy")

	adapter_name = RenderingServer.get_video_adapter_name().strip_edges()
	adapter_vendor = RenderingServer.get_video_adapter_vendor().strip_edges()
	api_version = RenderingServer.get_video_adapter_api_version().strip_edges()
	adapter_type = int(RenderingServer.get_video_adapter_type())
	rendering_method = RenderingServer.get_current_rendering_method().strip_edges()
	rendering_driver = RenderingServer.get_current_rendering_driver_name().strip_edges()

	if rendering_method.is_empty():
		rendering_method = str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "forward_plus"))

	compatibility_mode = (rendering_method == "gl_compatibility" or rendering_driver.begins_with("opengl"))

	software_fallback_detected = false
	if not is_headless:
		var lower_name := adapter_name.to_lower()
		var lower_vendor := adapter_vendor.to_lower()
		for tok in SOFTWARE_RENDERER_TOKENS:
			if lower_name.contains(tok) or lower_vendor.contains(tok):
				software_fallback_detected = true
				break
		if adapter_type == int(RenderingDevice.DEVICE_TYPE_CPU):
			software_fallback_detected = true
		if adapter_name.is_empty() and rendering_driver != "dummy":
			software_fallback_detected = true

	hardware_accelerated = (not software_fallback_detected) and (not is_headless)

	boot_report = {
		"adapter_name": adapter_name if not adapter_name.is_empty() else ("Headless Dummy" if is_headless else "Unknown GPU"),
		"adapter_vendor": adapter_vendor,
		"api_version": api_version,
		"rendering_method": rendering_method,
		"rendering_driver": rendering_driver,
		"adapter_type": adapter_type,
		"is_headless": is_headless,
		"software_fallback": software_fallback_detected,
		"hardware_accelerated": hardware_accelerated,
		"compatibility_mode": compatibility_mode,
		"platform": _detect_platform_tag(),
		"cpu_cores": OS.get_processor_count(),
	}

	if not is_headless:
		var accel_tag := "FALLBACK_SOFTWARE (CPU)" if software_fallback_detected else "HARDWARE_GPU_OK"
		print("[MAWA GPU] Adapter='%s' | Vendor='%s' | Driver='%s' (%s) | Method='%s' | Status=%s" % [
			str(boot_report["adapter_name"]),
			adapter_vendor,
			rendering_driver,
			api_version,
			rendering_method,
			accel_tag,
		])
		if software_fallback_detected:
			push_warning("[MAWA GPU] Software rasterizer detected (%s). Activating Eco Ultra-Fluid profile automatically." % adapter_name)

	diagnostics_ready.emit(boot_report)
	return boot_report

func _enforce_mobile_landscape() -> void:
	if is_headless:
		return
	if OS.has_feature("android") or OS.has_feature("ios"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)

func _apply_post_boot_guards() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return
	if software_fallback_detected:
		gs.app_settings["fx_quality"] = GraphicsQualityManager.PROFILE_PERFORMANCE
		if gs.has_signal("settings_changed"):
			gs.emit_signal("settings_changed")
	var cur_q := GraphicsQualityManager.normalize_quality(str(gs.app_settings.get("fx_quality", GraphicsQualityManager.PROFILE_HIGH_QUALITY)))
	GraphicsQualityManager.apply_global_rendering_budget(cur_q)
	GraphicsQualityManager.apply_to_viewport(get_viewport(), cur_q)

func is_software_fallback() -> bool:
	return software_fallback_detected

func is_compatibility_renderer() -> bool:
	return compatibility_mode

func is_mobile_or_web() -> bool:
	return OS.has_feature("web") or OS.has_feature("android") or OS.has_feature("ios")

func is_low_end_device() -> bool:
	if software_fallback_detected:
		return true
	if OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("web"):
		return OS.get_processor_count() <= 6 or compatibility_mode
	return GraphicsQualityManager.is_performance(GraphicsQualityManager.detect_recommended_quality())

func get_short_badge_text() -> String:
	if is_headless:
		return "Mode Headless CI"
	var short_gpu := adapter_name
	if short_gpu.length() > 34:
		short_gpu = short_gpu.substr(0, 31) + "..."
	if short_gpu.is_empty():
		short_gpu = "GPU Standard"
	var drv_label := rendering_driver.to_upper()
	if rendering_method == "gl_compatibility":
		drv_label = "WebGL2" if OS.has_feature("web") else "GL3 Compat"
	elif rendering_method == "forward_plus":
		drv_label = "Vulkan F+" if rendering_driver == "vulkan" else (drv_label + " F+")
	if software_fallback_detected:
		return "⚠ Rendu logiciel CPU (%s) — Activer l'accélération matérielle" % short_gpu
	return "✓ Accélération GPU active : %s (%s)" % [short_gpu, drv_label]

func _detect_platform_tag() -> String:
	if OS.has_feature("web"):
		return "web"
	if OS.has_feature("android"):
		return "android"
	if OS.has_feature("ios"):
		return "ios"
	if OS.has_feature("macos"):
		return "macos"
	if OS.has_feature("windows"):
		return "windows"
	if OS.has_feature("linux"):
		return "linux"
	return OS.get_name().to_lower()
