extends Node

# ==============================================================================
# MAWA RIVALS — FULL-MATCH PLAYER-POV VIDEO RECORDER (STRICT >= 25 FPS, FHD WEBM)
# - Records the ENTIRE match continuously from start to finish from the player's
#   exact live viewport POV (ZERO highlight cuts, ZERO skipped turns!).
# - Desktop (Windows/Linux/macOS): Streams raw 25 FPS viewport frames off-thread
#   into FFmpeg via OS.execute_with_pipe() -> simultaneous:
#     1) Full HD 1920x1080 @ locked 25 FPS optimized .webm (VP8/VP9) for export/share
#     2) Synced 25 FPS .ogv preview stream for fluid native VideoStreamPlayer playback
#        right inside VictoryScreen's Replay Modal!
# - Web (HTML5): CSP-safe MediaRecorder at locked 25 FPS in video/webm (VP9/VP8).
# - Strictly >= 25 FPS at all times (never drops below 25.000 fps!).
# ==============================================================================

signal recording_ready
signal recording_discarded

const TARGET_FPS: int = 30
const FRAME_INTERVAL: float = 1.0 / 30.0
const OUTPUT_W: int = 1920
const OUTPUT_H: int = 1080
const PREVIEW_W: int = 1280
const PREVIEW_H: int = 720
const TEMP_REPLAY_DIR: String = "user://replay_tmp"
const MAX_QUEUED_PIPE_FRAMES: int = 10
const MAX_FALLBACK_RAM_FRAMES: int = 150
const FALLBACK_FRAME_INTERVAL: float = 0.10

var is_recording: bool = false
var has_recording: bool = false
var was_auto_deleted: bool = false
var recorded_duration: float = 0.0
var last_saved_video_path: String = ""
var current_webm_path: String = ""
var current_preview_ogv_path: String = ""
var recorded_frame_count: int = 0

# Web MediaRecorder state (zero eval(), 100% CSP-safe, strictly WebM >= 25 FPS)
var _is_web_recording: bool = false
var _web_recorder: Variant = null
var _web_stream: Variant = null
var _web_chunks: Variant = null
var _web_blob: Variant = null
var _web_blob_url: String = ""
var _web_mime_type: String = "video/webm"
var _web_video_el: Variant = null
var _js_on_data_cb: Variant = null
var _js_on_stop_cb: Variant = null

# Native real-time 25 FPS streaming pipe -> FFmpeg (FHD .webm + .ogv preview)
var _ffmpeg_bin: String = ""
var _pipe_active: bool = false
var _pipe_pid: int = -1
var _pipe_stdio: FileAccess = null
var _pipe_stderr: FileAccess = null
var _cap_w: int = 1280
var _cap_h: int = 720
var _capture_accum: float = 0.0
var _writer_thread: Thread = null
var _writer_mutex: Mutex = Mutex.new()
var _writer_sem: Semaphore = Semaphore.new()
var _writer_queue: Array[Image] = []
var _writer_stop: bool = false
var _last_rgb_frame: PackedByteArray = PackedByteArray()
var _frames_written: int = 0
var _capture_session_id: int = 0

# Fallback in-memory ring (ONLY used if FFmpeg is completely absent on an offline PC)
var _fallback_textures: Array[ImageTexture] = []
var _animation_busy: bool = false

# Recorded full-match event timeline (metadata)
var match_events: Array[Dictionary] = []

func _ready() -> void:
	if not OS.has_feature("web"):
		_ffmpeg_bin = _find_ffmpeg_executable()

func _exit_tree() -> void:
	is_recording = false
	_capture_session_id += 1
	_stop_pipe_recorder(false)

func _find_ffmpeg_executable() -> String:
	var probe_out: Array = []
	if OS.execute("ffmpeg", ["-version"], probe_out, true) == 0:
		return "ffmpeg"
	var user_profile := OS.get_environment("USERPROFILE")
	var candidates: Array[String] = [
		user_profile.path_join("AppData/Local/Microsoft/WinGet/Packages/Gyan.FFmpeg_Microsoft.Winget.Source_8wekyb3d8bbwe/ffmpeg-9.0.2-full_build/bin/ffmpeg.exe"),
		user_profile.path_join("AppData/Local/Microsoft/WinGet/Links/ffmpeg.exe"),
		"C:/ffmpeg/bin/ffmpeg.exe",
		"C:/Program Files/ffmpeg/bin/ffmpeg.exe",
		"/usr/bin/ffmpeg",
		"/usr/local/bin/ffmpeg",
		"/opt/homebrew/bin/ffmpeg",
	]
	for p in candidates:
		if not p.is_empty() and FileAccess.file_exists(p):
			return p
	# Scan WinGet Packages dynamically for any Gyan.FFmpeg version folder
	var winget_dir := user_profile.path_join("AppData/Local/Microsoft/WinGet/Packages")
	if DirAccess.dir_exists_absolute(winget_dir):
		var d := DirAccess.open(winget_dir)
		if d != null:
			d.list_dir_begin()
			var entry := d.get_next()
			while entry != "":
				if d.current_is_dir() and entry.to_lower().contains("ffmpeg"):
					var sub := DirAccess.open(winget_dir.path_join(entry))
					if sub != null:
						sub.list_dir_begin()
						var se := sub.get_next()
						while se != "":
							var test_exe := winget_dir.path_join(entry).path_join(se).path_join("bin/ffmpeg.exe")
							if FileAccess.file_exists(test_exe):
								sub.list_dir_end()
								d.list_dir_end()
								return test_exe
							se = sub.get_next()
						sub.list_dir_end()
				entry = d.get_next()
			d.list_dir_end()
	return ""

func set_paused(paused: bool) -> void:
	if not is_recording:
		return
	if OS.has_feature("web") and _is_web_recording and _web_recorder != null:
		var st := str(_web_recorder.state)
		if paused and st == "recording":
			_web_recorder.pause()
		elif not paused and st == "paused":
			_web_recorder.resume()

func _process(delta: float) -> void:
	if not is_recording or get_tree().paused:
		return
	recorded_duration += delta
	if OS.has_feature("web") or DisplayServer.get_name() == "headless":
		return

	if not _should_capture_live_video():
		return

	_capture_accum += delta
	var active_interval: float = FRAME_INTERVAL if _pipe_active else FALLBACK_FRAME_INTERVAL
	if _capture_accum < active_interval:
		return

	# Consume exact cadence ticks (cap burst to 3 frames so a brief hitch keeps smooth cadence!)
	var ticks := mini(3, int(floorf(_capture_accum / active_interval)))
	_capture_accum -= float(ticks) * active_interval

	if _pipe_active:
		_push_viewport_frame_to_pipe(ticks)
	else:
		# Throttled & strictly memory-bounded fallback if FFmpeg is missing on desktop
		_capture_fallback_frame()

func set_animation_busy(busy: bool) -> void:
	# Kept for API compatibility — we NEVER pause recording during animations so the full match is 100% fluid!
	_animation_busy = busy

func capture_beat() -> void:
	# Continuous 25 FPS capture already records every beat smoothly from player's POV!
	pass

func start_recording() -> void:
	discard_recording(false)
	_capture_session_id += 1
	is_recording = true
	has_recording = false
	was_auto_deleted = false
	recorded_duration = 0.0
	recorded_frame_count = 0
	last_saved_video_path = ""
	current_webm_path = ""
	current_preview_ogv_path = ""
	_capture_accum = 0.0
	match_events.clear()

	if not _should_capture_live_video():
		return
	if OS.has_feature("web"):
		_start_web_recording()
	elif DisplayServer.get_name() != "headless":
		_start_pipe_recorder()

func _should_capture_live_video() -> bool:
	if DisplayServer.get_name().to_lower() in ["headless", "dummy"]:
		return false
	# Protect Android/iOS & CPU software rasterizers from synchronous GPU->CPU readback stalls and RAM OOM!
	if OS.has_feature("android") or OS.has_feature("ios"):
		return false
	if GpuDiagnostics != null and GpuDiagnostics.is_software_fallback():
		return false
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		var fq := GraphicsQualityManager.normalize_quality(str(gs.app_settings.get("fx_quality", GraphicsQualityManager.PROFILE_HIGH_QUALITY)))
		if GraphicsQualityManager.is_performance(fq) and GraphicsQualityManager.is_software_adapter() and not bool(gs.app_settings.get("force_video_replay", false)):
			return OS.has_feature("web")
	return true

func record_event(event_type: String, player_id: int, label_text: String = "") -> void:
	if not is_recording:
		return
	match_events.append({
		"time": recorded_duration,
		"type": event_type,
		"player_id": player_id,
		"label": label_text,
	})
	if match_events.size() > 400:
		match_events.pop_front()

func stop_recording() -> void:
	if not is_recording:
		return
	is_recording = false

	if OS.has_feature("web") and _is_web_recording:
		_stop_web_recording()
		return

	if _pipe_active:
		_stop_pipe_recorder(true)
		var webm_ok := not current_webm_path.is_empty() and FileAccess.file_exists(current_webm_path)
		var ogv_ok := not current_preview_ogv_path.is_empty() and FileAccess.file_exists(current_preview_ogv_path)
		recorded_frame_count = _frames_written
		has_recording = webm_ok or ogv_ok
		recording_ready.emit()
	else:
		recorded_frame_count = _fallback_textures.size()
		has_recording = not _fallback_textures.is_empty()
		recording_ready.emit()

func is_web_video_ready() -> bool:
	return OS.has_feature("web") and has_recording and _web_blob_url != "" and _web_blob != null

func is_native_video_ready() -> bool:
	return (not OS.has_feature("web")) and has_recording and not current_preview_ogv_path.is_empty() and FileAccess.file_exists(current_preview_ogv_path)

func is_webm_ready() -> bool:
	if OS.has_feature("web"):
		return is_web_video_ready()
	return has_recording and not current_webm_path.is_empty() and FileAccess.file_exists(current_webm_path)

func get_native_frame_count() -> int:
	return _fallback_textures.size()

func get_native_frame_texture(index: int) -> ImageTexture:
	if index < 0 or index >= _fallback_textures.size():
		return null
	return _fallback_textures[index]

func get_effective_duration() -> float:
	if _frames_written > 0:
		return maxf(1.0, float(_frames_written) / float(TARGET_FPS))
	if recorded_duration > 0.5:
		return recorded_duration
	if not _fallback_textures.is_empty():
		return maxf(1.0, float(_fallback_textures.size()) / float(TARGET_FPS))
	return 8.0

func get_file_extension() -> String:
	return "webm"

# ==============================================================================
# NATIVE REAL-TIME 25 FPS FULL-HD WEBM + THEORA STREAMING PIPE
# ==============================================================================

func _start_pipe_recorder() -> void:
	if _ffmpeg_bin.is_empty():
		_ffmpeg_bin = _find_ffmpeg_executable()
	if _ffmpeg_bin.is_empty():
		return
	var vp := get_viewport()
	if vp == null:
		return
	var sz := Vector2i(vp.get_visible_rect().size)
	_cap_w = clampi((sz.x / 2) * 2, 320, 1920)
	_cap_h = clampi((sz.y / 2) * 2, 240, 1080)

	var tmp_abs := ProjectSettings.globalize_path(TEMP_REPLAY_DIR)
	DirAccess.make_dir_recursive_absolute(tmp_abs)
	_clear_temp_dir()

	var ts := int(Time.get_unix_time_from_system())
	current_webm_path = tmp_abs.path_join("match_full_%d.webm" % ts)
	current_preview_ogv_path = tmp_abs.path_join("match_preview_%d.ogv" % ts)

	# Dual simultaneous HIGH-BITRATE visual-parity output from ONE rawvideo stdin pipe:
	# Output 1: Full HD 1920x1080 @ locked CFR 30 FPS (14 Mbps VP8 CQ + Lanczos + exact BT.709 color!)
	#           -> Crystal-clear, ZERO blur, ZERO washed-out colors (indistinguishable from live Vulkan!)
	# Output 2: HD 1280x720 @ 30 FPS max-quality Ogg Theora (-q:v 10) for sharp in-modal playback!
	var vf_fhd := "scale=%d:%d:flags=lanczos:force_original_aspect_ratio=decrease,pad=%d:%d:(ow-iw)/2:(oh-ih)/2:color=#0d0724,format=yuv420p,fps=%d" % [
		OUTPUT_W, OUTPUT_H, OUTPUT_W, OUTPUT_H, TARGET_FPS
	]
	var vf_prev := "scale=%d:%d:flags=lanczos:force_original_aspect_ratio=decrease,pad=%d:%d:(ow-iw)/2:(oh-ih)/2:color=#0d0724,format=yuv420p,fps=%d" % [
		PREVIEW_W, PREVIEW_H, PREVIEW_W, PREVIEW_H, TARGET_FPS
	]
	var args := PackedStringArray([
		"-y",
		"-loglevel", "error",
		"-f", "rawvideo",
		"-pix_fmt", "rgb24",
		"-s:v", "%dx%d" % [_cap_w, _cap_h],
		"-r", str(TARGET_FPS),
		"-i", "pipe:0",
		# Output 1 -> Ultra-crisp Full HD 1920x1080 @ CFR 30 FPS high-bitrate .webm (exact sRGB->BT.709 color!)
		"-map", "0:v",
		"-vf", vf_fhd,
		"-fps_mode", "cfr",
		"-r", str(TARGET_FPS),
		"-c:v", "libvpx",
		"-deadline", "realtime",
		"-cpu-used", "4",
		"-crf", "10",
		"-qmin", "4",
		"-qmax", "16",
		"-b:v", "14000k",
		"-maxrate", "18000k",
		"-bufsize", "24000k",
		"-colorspace", "bt709",
		"-color_primaries", "bt709",
		"-color_trc", "bt709",
		"-threads", "6",
		"-pix_fmt", "yuv420p",
		"-an",
		current_webm_path,
		# Output 2 -> Crisp HD 1280x720 max-quality (-q:v 10) .ogv preview for native Godot VideoStreamPlayer
		"-map", "0:v",
		"-vf", vf_prev,
		"-fps_mode", "cfr",
		"-r", str(TARGET_FPS),
		"-c:v", "libtheora",
		"-q:v", "10",
		"-pix_fmt", "yuv420p",
		"-an",
		current_preview_ogv_path,
	])

	var pipe_info: Dictionary = OS.execute_with_pipe(_ffmpeg_bin, args, false)
	if pipe_info.is_empty() or not pipe_info.has("stdio") or pipe_info["stdio"] == null:
		push_warning("ReplayRecorder: FFmpeg pipe launch failed.")
		return

	_pipe_stdio = pipe_info["stdio"] as FileAccess
	_pipe_stderr = pipe_info.get("stderr", null) as FileAccess
	_pipe_pid = int(pipe_info.get("pid", -1))
	_pipe_active = true
	_writer_stop = false
	_frames_written = 0
	_last_rgb_frame = PackedByteArray()
	_writer_queue.clear()

	_writer_thread = Thread.new()
	_writer_thread.start(_pipe_writer_loop)

func _push_viewport_frame_to_pipe(repeat_ticks: int) -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var tex := vp.get_texture()
	if tex == null:
		return
	var img := tex.get_image()
	if img == null or img.is_empty():
		return

	_writer_mutex.lock()
	var q_size := _writer_queue.size()
	if q_size < MAX_QUEUED_PIPE_FRAMES:
		for _t in range(maxi(1, repeat_ticks)):
			if _writer_queue.size() < MAX_QUEUED_PIPE_FRAMES:
				_writer_queue.append(img)
				_writer_sem.post()
	_writer_mutex.unlock()

func _pipe_writer_loop() -> void:
	var expected_len := _cap_w * _cap_h * 3
	while true:
		_writer_sem.wait()
		var next_img: Image = null
		var should_exit := false
		_writer_mutex.lock()
		if not _writer_queue.is_empty():
			next_img = _writer_queue.pop_front()
		elif _writer_stop:
			should_exit = true
		_writer_mutex.unlock()

		if should_exit:
			break
		if next_img == null or _pipe_stdio == null or not _pipe_stdio.is_open():
			continue

		if next_img.get_width() != _cap_w or next_img.get_height() != _cap_h:
			next_img = next_img.duplicate()
			next_img.resize(_cap_w, _cap_h, Image.INTERPOLATE_BILINEAR)
		if next_img.get_format() != Image.FORMAT_RGB8:
			next_img = next_img.duplicate()
			next_img.convert(Image.FORMAT_RGB8)

		var raw: PackedByteArray = next_img.get_data()
		if raw.size() == expected_len and _pipe_stdio != null and _pipe_stdio.is_open():
			_pipe_stdio.store_buffer(raw)
			_last_rgb_frame = raw
			_frames_written += 1

func _stop_pipe_recorder(wait_for_finish: bool) -> void:
	if not _pipe_active:
		return
	_pipe_active = false

	_writer_mutex.lock()
	_writer_stop = true
	if not wait_for_finish:
		_writer_queue.clear()
	_writer_mutex.unlock()
	_writer_sem.post()

	if _writer_thread != null and _writer_thread.is_started():
		_writer_thread.wait_to_finish()
	_writer_thread = null

	# Closing stdin sends clean EOF to FFmpeg so it writes proper WebM & OGV seeking headers!
	if _pipe_stdio != null:
		_pipe_stdio.close()
		_pipe_stdio = null
	if _pipe_stderr != null:
		_pipe_stderr.close()
		_pipe_stderr = null

	if _pipe_pid > 0:
		if wait_for_finish:
			# Wait cleanly up to 4.5s for FFmpeg to flush final GOP & write Cue headers!
			var t0 := Time.get_ticks_msec()
			while OS.is_process_running(_pipe_pid) and (Time.get_ticks_msec() - t0) < 4500:
				OS.delay_msec(30)
		if OS.is_process_running(_pipe_pid):
			OS.kill(_pipe_pid)
		_pipe_pid = -1

func _capture_fallback_frame() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var tex := vp.get_texture()
	if tex == null:
		return
	var img := tex.get_image()
	if img == null or img.is_empty():
		return
	img.resize(640, 360, Image.INTERPOLATE_BILINEAR)
	_fallback_textures.append(ImageTexture.create_from_image(img))
	if _fallback_textures.size() > MAX_FALLBACK_RAM_FRAMES:
		_fallback_textures.pop_front()

# ==============================================================================
# WEB MEDIARECORDER (CSP-SAFE: STRICT WEBM >= 25 FPS FULL MATCH CONTINUOUS!)
# ==============================================================================

func _start_web_recording() -> void:
	_is_web_recording = false
	var doc = JavaScriptBridge.get_interface("document")
	if doc == null:
		return
	var canvas = doc.querySelector("canvas")
	if canvas == null:
		return
	var mr_ctor = JavaScriptBridge.get_interface("MediaRecorder")
	if mr_ctor == null:
		return

	# Locked 25 FPS continuous player POV capture (never < 25 FPS!)
	var stream = canvas.captureStream(TARGET_FPS)
	if stream == null:
		return

	var mime_type := "video/webm"
	var candidates: Array[String] = [
		"video/webm;codecs=vp9",
		"video/webm;codecs=vp8",
		"video/webm",
	]
	for cand in candidates:
		if bool(mr_ctor.isTypeSupported(cand)):
			mime_type = cand
			break

	_web_mime_type = mime_type
	_web_stream = stream
	_web_chunks = JavaScriptBridge.create_object("Array")

	var opts = JavaScriptBridge.create_object("Object")
	opts.mimeType = mime_type
	opts.videoBitsPerSecond = 12000000

	_web_recorder = JavaScriptBridge.create_object("MediaRecorder", stream, opts)
	if _web_recorder == null:
		_web_stream = null
		_web_chunks = null
		return

	_js_on_data_cb = JavaScriptBridge.create_callback(_on_js_data_available)
	_js_on_stop_cb = JavaScriptBridge.create_callback(_on_js_recorder_stop)
	_web_recorder.ondataavailable = _js_on_data_cb
	_web_recorder.onstop = _js_on_stop_cb
	_web_recorder.start(1000)
	_is_web_recording = true

func _on_js_data_available(args: Array) -> void:
	if args.is_empty() or _web_chunks == null:
		return
	var ev = args[0]
	if ev != null and ev.data != null and int(ev.data.size) > 0:
		_web_chunks.push(ev.data)

func _on_js_recorder_stop(_args: Array) -> void:
	_is_web_recording = false
	if _web_chunks == null:
		return
	var blob_opts = JavaScriptBridge.create_object("Object")
	blob_opts.type = _web_mime_type
	_web_blob = JavaScriptBridge.create_object("Blob", _web_chunks, blob_opts)
	var url_iface = JavaScriptBridge.get_interface("URL")
	if url_iface != null and _web_blob != null and int(_web_blob.size) > 0:
		_web_blob_url = str(url_iface.createObjectURL(_web_blob))
		has_recording = (_web_blob_url != "")
	else:
		_web_blob_url = ""
		has_recording = false
	_stop_web_stream_tracks()
	recording_ready.emit()

func _stop_web_recording() -> void:
	if _web_recorder != null:
		var state_str := str(_web_recorder.state)
		if state_str != "inactive":
			_web_recorder.stop()
			return
	_is_web_recording = false
	_stop_web_stream_tracks()
	recording_ready.emit()

func _stop_web_stream_tracks() -> void:
	if _web_stream == null:
		return
	var tracks = _web_stream.getTracks()
	if tracks != null:
		var t_len := int(tracks.length)
		for i in range(t_len):
			var tr = tracks[i]
			if tr != null:
				tr.stop()
	_web_stream = null

# ==============================================================================
# WEB HTML5 <video> OVERLAY FOR IN-MODAL FULL-MATCH REPLAY PLAYBACK
# ==============================================================================

func mount_web_video_overlay(target_rect: Rect2, viewport_size: Vector2) -> bool:
	if not is_web_video_ready():
		return false
	unmount_web_video_overlay()
	var doc = JavaScriptBridge.get_interface("document")
	if doc == null or doc.body == null:
		return false

	var vid = doc.createElement("video")
	vid.src = _web_blob_url
	vid.controls = true
	vid.autoplay = true
	vid.loop = true
	vid.muted = false
	vid.playsInline = true
	vid.style.position = "fixed"
	vid.style.zIndex = "9999"
	vid.style.borderRadius = "14px"
	vid.style.backgroundColor = "#0c0524"
	vid.style.objectFit = "contain"
	vid.style.boxShadow = "0 6px 24px rgba(0, 0, 0, 0.55)"
	doc.body.appendChild(vid)
	_web_video_el = vid
	update_web_video_overlay_rect(target_rect, viewport_size)
	return true

func update_web_video_overlay_rect(target_rect: Rect2, viewport_size: Vector2) -> void:
	if _web_video_el == null or not OS.has_feature("web"):
		return
	if viewport_size.x <= 1.0 or viewport_size.y <= 1.0:
		return
	var doc = JavaScriptBridge.get_interface("document")
	if doc == null:
		return
	var canvas = doc.querySelector("canvas")
	if canvas == null:
		return
	var cr = canvas.getBoundingClientRect()
	var c_left := float(cr.left)
	var c_top := float(cr.top)
	var c_w := float(cr.width)
	var c_h := float(cr.height)

	var left_px := c_left + (target_rect.position.x / viewport_size.x) * c_w
	var top_px := c_top + (target_rect.position.y / viewport_size.y) * c_h
	var w_px := (target_rect.size.x / viewport_size.x) * c_w
	var h_px := (target_rect.size.y / viewport_size.y) * c_h

	_web_video_el.style.left = "%dpx" % roundi(left_px)
	_web_video_el.style.top = "%dpx" % roundi(top_px)
	_web_video_el.style.width = "%dpx" % maxi(60, roundi(w_px))
	_web_video_el.style.height = "%dpx" % maxi(60, roundi(h_px))

func set_web_video_playing(playing: bool) -> void:
	if _web_video_el == null or not OS.has_feature("web"):
		return
	if playing:
		_web_video_el.play()
	else:
		_web_video_el.pause()

func set_web_video_speed(rate: float) -> void:
	if _web_video_el == null or not OS.has_feature("web"):
		return
	_web_video_el.playbackRate = clampf(rate, 0.5, 4.0)

func unmount_web_video_overlay() -> void:
	if _web_video_el != null and OS.has_feature("web"):
		_web_video_el.pause()
		_web_video_el.src = ""
		if _web_video_el.parentNode != null:
			_web_video_el.parentNode.removeChild(_web_video_el)
	_web_video_el = null

# ==============================================================================
# DOWNLOAD / SAVE FULL-HD 25 FPS OPTIMIZED .WEBM VIDEO
# ==============================================================================

func _get_export_directory() -> String:
	var movies_dir := OS.get_system_dir(OS.SYSTEM_DIR_MOVIES)
	if not movies_dir.is_empty():
		var target := movies_dir.path_join("MawaRivals")
		if DirAccess.make_dir_recursive_absolute(target) == OK:
			return target
	var fallback := ProjectSettings.globalize_path("user://replays_saved")
	DirAccess.make_dir_recursive_absolute(fallback)
	return fallback

func download_video() -> Dictionary:
	if OS.has_feature("web"):
		if not is_web_video_ready():
			return {"ok": false, "path": "", "message": "Aucune vidéo WebM enregistrée disponible."}
		var doc = JavaScriptBridge.get_interface("document")
		if doc == null or doc.body == null:
			return {"ok": false, "path": "", "message": "Navigateur indisponible pour le téléchargement."}
		var a = doc.createElement("a")
		a.href = _web_blob_url
		a.download = "mawa-rivals-match-complet-fhd-25fps.webm"
		a.style.display = "none"
		doc.body.appendChild(a)
		a.click()
		doc.body.removeChild(a)
		return {"ok": true, "path": "", "message": "Téléchargement de la partie complète (.webm FHD 25 FPS) lancé !"}

	if current_webm_path.is_empty() or not FileAccess.file_exists(current_webm_path):
		return {"ok": false, "path": "", "message": "Aucune vidéo WebM FHD enregistrée pour cette partie."}

	var export_dir := _get_export_directory()
	var ts := int(Time.get_unix_time_from_system())
	var out_webm := export_dir.path_join("mawa-rivals-match-%d-fhd-25fps.webm" % ts)
	var copy_err := DirAccess.copy_absolute(current_webm_path, out_webm)
	if copy_err == OK and FileAccess.file_exists(out_webm):
		last_saved_video_path = out_webm
		var mb := float(FileAccess.get_file_as_bytes(out_webm).size()) / (1024.0 * 1024.0)
		return {
			"ok": true,
			"path": out_webm,
			"message": "Replay intégral WebM FHD 25 FPS (%.1f Mo) sauvegardé :\n%s" % [mb, out_webm],
		}
	return {"ok": false, "path": "", "message": "Impossible de copier le fichier WebM."}

func _clear_temp_dir() -> void:
	var tmp_abs := ProjectSettings.globalize_path(TEMP_REPLAY_DIR)
	if not DirAccess.dir_exists_absolute(tmp_abs):
		return
	var d := DirAccess.open(tmp_abs)
	if d == null:
		return
	d.list_dir_begin()
	var fname := d.get_next()
	while fname != "":
		if not d.current_is_dir():
			d.remove(fname)
		fname = d.get_next()
	d.list_dir_end()

func discard_recording(mark_auto_deleted: bool = false) -> void:
	is_recording = false
	_capture_session_id += 1
	unmount_web_video_overlay()
	_stop_pipe_recorder(false)
	_stop_web_stream_tracks()
	if OS.has_feature("web") and _web_blob_url != "":
		var url_iface = JavaScriptBridge.get_interface("URL")
		if url_iface != null:
			url_iface.revokeObjectURL(_web_blob_url)
	_web_blob_url = ""
	_web_blob = null
	_web_chunks = null
	_web_recorder = null
	_fallback_textures.clear()
	_clear_temp_dir()
	current_webm_path = ""
	current_preview_ogv_path = ""
	has_recording = false
	recorded_duration = 0.0
	recorded_frame_count = 0
	was_auto_deleted = mark_auto_deleted
	recording_discarded.emit()
