extends Node

# ==============================================================================
# MAWA RIVALS — CROSS-PLATFORM RUNTIME ABSTRACTION (WEB + MOBILE + DESKTOP)
# Single source of truth for platform capabilities without duplicating game code:
# - Platform detection: "web", "ios", "android", "desktop" (+ OS detail)
# - Lifecycle events: app_paused / app_resumed / network_online_changed (mobile
#   backgrounding, lockscreen, Wi-Fi <-> 4G/5G switch, Web tab visibilitychange)
# - Fullscreen management (Desktop F11 + Web Fullscreen API)
# - Calibrated light/medium/heavy mobile & Web PWA haptics
# - Web URL query (?room=CODE) & native mawarivals:// deep-link extraction
# - Clean static RID cache teardown on exit (zero leaked GL/Vulkan textures)
# ==============================================================================

signal app_paused
signal app_resumed(paused_duration_sec: float)
signal network_online_changed(is_online: bool)
signal fullscreen_changed(is_fullscreen: bool)

enum PlatformFamily {
	WEB,
	ANDROID,
	IOS,
	DESKTOP,
}

var platform_family: PlatformFamily = PlatformFamily.DESKTOP
var platform_tag: String = "desktop" # Strictly one of: "web", "ios", "android", "desktop"
var os_detail_tag: String = "windows"
var is_app_in_background: bool = false
var is_network_online: bool = true

var _paused_at_msec: int = 0
var _js_vis_cb: Variant = null
var _js_online_cb: Variant = null
var _js_offline_cb: Variant = null

func _ready() -> void:
	_detect_platform()
	_setup_orientation_and_window()
	if platform_family == PlatformFamily.WEB:
		_install_web_lifecycle_hooks()
	_forward_web_invite_if_present()

func _exit_tree() -> void:
	_cleanup_static_gpu_caches()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		_handle_pause()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		_handle_resume()
	elif what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and is_mobile():
		_handle_pause()
	elif what == NOTIFICATION_WM_WINDOW_FOCUS_IN and is_mobile():
		_handle_resume()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		_cleanup_static_gpu_caches()

func _unhandled_key_input(event: InputEvent) -> void:
	if not can_toggle_fullscreen():
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo and ke.keycode == KEY_F11:
			toggle_fullscreen()
			get_viewport().set_input_as_handled()

func _detect_platform() -> void:
	if OS.has_feature("web"):
		platform_family = PlatformFamily.WEB
		platform_tag = "web"
		if OS.has_feature("web_ios"):
			os_detail_tag = "web_ios"
		elif OS.has_feature("web_android"):
			os_detail_tag = "web_android"
		else:
			os_detail_tag = "web_desktop"
	elif OS.has_feature("ios"):
		platform_family = PlatformFamily.IOS
		platform_tag = "ios"
		os_detail_tag = "ios"
	elif OS.has_feature("android"):
		platform_family = PlatformFamily.ANDROID
		platform_tag = "android"
		os_detail_tag = "android"
	else:
		platform_family = PlatformFamily.DESKTOP
		platform_tag = "desktop"
		if OS.has_feature("macos"):
			os_detail_tag = "macos"
		elif OS.has_feature("linux"):
			os_detail_tag = "linux"
		else:
			os_detail_tag = "windows"

func get_platform_tag() -> String:
	return platform_tag

func is_web() -> bool:
	return platform_family == PlatformFamily.WEB

func is_ios() -> bool:
	return platform_family == PlatformFamily.IOS or os_detail_tag == "web_ios"

func is_android() -> bool:
	return platform_family == PlatformFamily.ANDROID or os_detail_tag == "web_android"

func is_mobile() -> bool:
	return platform_family == PlatformFamily.ANDROID or platform_family == PlatformFamily.IOS or os_detail_tag in ["web_ios", "web_android"]

func is_desktop() -> bool:
	return platform_family == PlatformFamily.DESKTOP

func _setup_orientation_and_window() -> void:
	if DisplayServer.get_name().to_lower() in ["headless", "dummy"]:
		return
	if platform_family == PlatformFamily.ANDROID or platform_family == PlatformFamily.IOS:
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
		DisplayServer.screen_set_keep_on(true)

func can_toggle_fullscreen() -> bool:
	if DisplayServer.get_name().to_lower() in ["headless", "dummy"]:
		return false
	# Native iOS/Android run immersive fullscreen natively; Web iOS Safari restricts programmatic fullscreen
	if platform_family == PlatformFamily.ANDROID or platform_family == PlatformFamily.IOS or os_detail_tag == "web_ios":
		return false
	return true

func is_fullscreen() -> bool:
	if DisplayServer.get_name().to_lower() in ["headless", "dummy"]:
		return false
	var mode := DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN

func set_fullscreen(enabled: bool) -> void:
	if not can_toggle_fullscreen():
		return
	var target := DisplayServer.WINDOW_MODE_FULLSCREEN if enabled else DisplayServer.WINDOW_MODE_WINDOWED
	DisplayServer.window_set_mode(target)
	fullscreen_changed.emit(is_fullscreen())

func toggle_fullscreen() -> bool:
	var next_state := not is_fullscreen()
	set_fullscreen(next_state)
	return is_fullscreen()

func trigger_haptic(preset: String = "light", custom_ms: int = -1) -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null and not bool(gs.app_settings.get("vibrations", true)):
		return
	if not is_mobile():
		return
	var dur := custom_ms
	if dur <= 0:
		match preset:
			"heavy":
				dur = 46
			"medium":
				dur = 26
			_:
				dur = 14
	dur = clampi(dur, 8, 120)
	if platform_family == PlatformFamily.ANDROID or platform_family == PlatformFamily.IOS:
		Input.vibrate_handheld(dur)
	elif platform_family == PlatformFamily.WEB:
		var nav = JavaScriptBridge.get_interface("navigator")
		if nav != null and os_detail_tag == "web_android":
			nav.vibrate(dur)

func _handle_pause() -> void:
	if is_app_in_background:
		return
	is_app_in_background = true
	_paused_at_msec = Time.get_ticks_msec()
	app_paused.emit()

func _handle_resume() -> void:
	if not is_app_in_background:
		return
	is_app_in_background = false
	var elapsed_sec := 0.0
	if _paused_at_msec > 0:
		elapsed_sec = maxf(0.0, float(Time.get_ticks_msec() - _paused_at_msec) / 1000.0)
	_paused_at_msec = 0
	app_resumed.emit(elapsed_sec)

func _install_web_lifecycle_hooks() -> void:
	var doc = JavaScriptBridge.get_interface("document")
	var win = JavaScriptBridge.get_interface("window")
	if doc != null:
		_js_vis_cb = JavaScriptBridge.create_callback(_on_web_visibility_change)
		doc.addEventListener("visibilitychange", _js_vis_cb)
	if win != null:
		_js_online_cb = JavaScriptBridge.create_callback(_on_web_online)
		_js_offline_cb = JavaScriptBridge.create_callback(_on_web_offline)
		win.addEventListener("online", _js_online_cb)
		win.addEventListener("offline", _js_offline_cb)

func _on_web_visibility_change(_args: Array) -> void:
	var doc = JavaScriptBridge.get_interface("document")
	if doc == null:
		return
	if bool(doc.hidden):
		_handle_pause()
	else:
		_handle_resume()

func _on_web_online(_args: Array) -> void:
	is_network_online = true
	network_online_changed.emit(true)
	_handle_resume()

func _on_web_offline(_args: Array) -> void:
	is_network_online = false
	network_online_changed.emit(false)

func extract_web_url_invite_code() -> String:
	if platform_family != PlatformFamily.WEB:
		return ""
	var win = JavaScriptBridge.get_interface("window")
	if win == null or win.location == null:
		return ""
	var found_invite := ""
	var search_str := str(win.location.search)
	if not search_str.is_empty():
		var params = JavaScriptBridge.create_object("URLSearchParams", search_str)
		if params != null:
			var code := ""
			for key in ["room", "join", "code"]:
				if bool(params.has(key)):
					var val := str(params.get(key)).strip_edges().to_upper()
					if val.length() >= 4:
						code = val
						break
			if not code.is_empty():
				var lan_val := str(params.get("lan")).strip_edges() if bool(params.has("lan")) else ""
				found_invite = ("%s@%s" % [code, lan_val]) if not lan_val.is_empty() else code
	if found_invite.is_empty():
		var hash_str := str(win.location.hash).trim_prefix("#")
		if hash_str.begins_with("room=") or hash_str.begins_with("join=") or hash_str.begins_with("code="):
			var eq := hash_str.find("=")
			if eq > 0:
				found_invite = hash_str.substr(eq + 1).strip_edges().to_upper()
	# Clean ?room=... from browser bar after capture so a refresh does not rejoin an expired salon
	if not found_invite.is_empty() and win.history != null:
		var clean_path := str(win.location.pathname)
		win.history.replaceState(null, "", clean_path)
	return found_invite

func _forward_web_invite_if_present() -> void:
	var web_code := extract_web_url_invite_code()
	if web_code.is_empty():
		return
	var omp := get_node_or_null("/root/OnlineMultiplayer")
	if omp != null and str(omp.get("pending_startup_invite")).is_empty():
		omp.set("pending_startup_invite", web_code)

func _cleanup_static_gpu_caches() -> void:
	MawaStudioIBL.clear_cache()
	PortraitCache3D.clear_cache()
	ArenaAssetLoader.clear_all()
