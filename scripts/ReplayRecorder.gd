extends Node

signal recording_ready
signal recording_discarded

const IDLE_CAPTURE_INTERVAL: float = 0.72
const MIN_CAPTURE_GAP: float = 0.28
const MAX_NATIVE_FRAMES: int = 180
const NATIVE_FRAME_W: int = 640
const NATIVE_FRAME_H: int = 360
const TEMP_REPLAY_DIR: String = "user://replay_tmp"

var is_recording: bool = false
var has_recording: bool = false
var was_auto_deleted: bool = false
var recorded_duration: float = 0.0
var last_saved_video_path: String = ""

# Web MediaRecorder state (zero eval(), 100% CSP-safe)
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

# Desktop / Native zero-hitch frame recorder (background WorkerThreadPool resize + JPEG encoding)
var _animation_busy: bool = false
var _time_since_capture: float = 0.0
var _pending_beat: bool = false
var _capture_mutex: Mutex = Mutex.new()
var _pending_tasks: Array[int] = []
var _native_frames: Array[Image] = []
var _native_jpegs: Array[PackedByteArray] = []
var _native_textures: Array[ImageTexture] = []
var _capture_session_id: int = 0

# Recorded match events (metadata / timeline)
var match_events: Array[Dictionary] = []

func _exit_tree() -> void:
	is_recording = false
	_capture_session_id += 1
	_wait_for_pending_tasks()

func _process(delta: float) -> void:
	if not is_recording:
		return
	recorded_duration += delta
	if OS.has_feature("web") or DisplayServer.get_name() == "headless":
		return

	_time_since_capture += delta
	# Never grab viewport mid-hop while a pawn jump animation is flying!
	# Wait until the quiescent frame right after the hop lands (or safety cap 1.35s)
	if _pending_beat and (not _animation_busy or _time_since_capture >= 1.35):
		if _time_since_capture >= MIN_CAPTURE_GAP:
			_pending_beat = false
			_time_since_capture = 0.0
			_capture_native_frame_async()
			return

	if not _animation_busy and _time_since_capture >= IDLE_CAPTURE_INTERVAL:
		_time_since_capture = 0.0
		_capture_native_frame_async()

func set_animation_busy(busy: bool) -> void:
	_animation_busy = busy

func capture_beat() -> void:
	if not is_recording or OS.has_feature("web") or DisplayServer.get_name() == "headless":
		return
	_pending_beat = true

func start_recording() -> void:
	discard_recording(false)
	_capture_session_id += 1
	is_recording = true
	has_recording = false
	was_auto_deleted = false
	recorded_duration = 0.0
	last_saved_video_path = ""
	_animation_busy = false
	_time_since_capture = 0.0
	_pending_beat = true
	match_events.clear()

	if OS.has_feature("web"):
		_start_web_recording()

func record_event(event_type: String, player_id: int, label_text: String = "") -> void:
	if not is_recording:
		return
	match_events.append({
		"time": recorded_duration,
		"type": event_type,
		"player_id": player_id,
		"label": label_text,
	})
	if match_events.size() > 200:
		match_events.pop_front()
	capture_beat()

func stop_recording() -> void:
	if not is_recording:
		return
	if not OS.has_feature("web") and DisplayServer.get_name() != "headless":
		_capture_native_frame_async()
	is_recording = false
	_pending_beat = false

	if OS.has_feature("web") and _is_web_recording:
		_stop_web_recording()
	else:
		_wait_for_pending_tasks()
		_rebuild_native_textures()
		has_recording = not _native_textures.is_empty()
		recording_ready.emit()

func is_web_video_ready() -> bool:
	return OS.has_feature("web") and has_recording and _web_blob_url != "" and _web_blob != null

func get_native_frame_count() -> int:
	return _native_textures.size()

func get_native_frame_texture(index: int) -> ImageTexture:
	if index < 0 or index >= _native_textures.size():
		return null
	return _native_textures[index]

func get_effective_duration() -> float:
	if not _native_textures.is_empty():
		# Show crisp 3 fps highlight playback on native desktop replay modal
		return clampf(float(_native_textures.size()) / 3.0, 3.0, 45.0)
	if recorded_duration > 0.5:
		return recorded_duration
	return 8.0

func get_file_extension() -> String:
	if OS.has_feature("web"):
		if _web_mime_type.contains("mp4"):
			return "mp4"
		return "webm"
	return "mp4"

# ==============================================================================
# WEB MEDIARECORDER (CSP-SAFE: get_interface / create_object / create_callback)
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

	var stream = canvas.captureStream(30)
	if stream == null:
		return

	var mime_type := "video/webm"
	var candidates: Array[String] = [
		"video/mp4",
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
	opts.videoBitsPerSecond = 2500000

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
# WEB HTML5 <video> OVERLAY FOR IN-MODAL REPLAY PLAYBACK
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
# NATIVE / DESKTOP ZERO-HITCH FRAME CAPTURE (OFF-THREAD RESIZE + JPEG ENCODE)
# ==============================================================================

func _prune_completed_tasks() -> void:
	var still_running: Array[int] = []
	for tid in _pending_tasks:
		if WorkerThreadPool.is_task_completed(tid):
			WorkerThreadPool.wait_for_task_completion(tid)
		else:
			still_running.append(tid)
	_pending_tasks = still_running

func _wait_for_pending_tasks() -> void:
	for tid in _pending_tasks:
		WorkerThreadPool.wait_for_task_completion(tid)
	_pending_tasks.clear()

func _capture_native_frame_async() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_prune_completed_tasks()
	# Avoid piling up worker tasks on slow CPUs
	if _pending_tasks.size() >= 3:
		return
	var vp := get_viewport()
	if vp == null:
		return
	var tex := vp.get_texture()
	if tex == null:
		return
	var raw_img := tex.get_image()
	if raw_img == null or raw_img.is_empty():
		return

	var sess_id := _capture_session_id
	var task_id := WorkerThreadPool.add_task(func() -> void:
		raw_img.resize(NATIVE_FRAME_W, NATIVE_FRAME_H, Image.INTERPOLATE_BILINEAR)
		var jpg_bytes := raw_img.save_jpg_to_buffer(0.84)
		_capture_mutex.lock()
		if sess_id == _capture_session_id:
			_native_frames.append(raw_img)
			_native_jpegs.append(jpg_bytes)
			if _native_frames.size() > MAX_NATIVE_FRAMES:
				_native_frames.pop_front()
				_native_jpegs.pop_front()
		_capture_mutex.unlock()
	)
	_pending_tasks.append(task_id)

func _rebuild_native_textures() -> void:
	_native_textures.clear()
	_capture_mutex.lock()
	var frames_copy := _native_frames.duplicate()
	_capture_mutex.unlock()
	for img in frames_copy:
		if img != null and not img.is_empty():
			_native_textures.append(ImageTexture.create_from_image(img))

# ==============================================================================
# DOWNLOAD / EXPORT SOCIAL-MEDIA READY VIDEO (.mp4 via FFmpeg + .avi fallback)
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
			return {"ok": false, "path": "", "message": "Aucune vidéo enregistrée disponible."}
		var doc = JavaScriptBridge.get_interface("document")
		if doc == null or doc.body == null:
			return {"ok": false, "path": "", "message": "Navigateur indisponible pour le téléchargement."}
		var a = doc.createElement("a")
		a.href = _web_blob_url
		a.download = "mawa-rivals-replay.%s" % get_file_extension()
		a.style.display = "none"
		doc.body.appendChild(a)
		a.click()
		doc.body.removeChild(a)
		return {"ok": true, "path": "", "message": "Téléchargement de mawa-rivals-replay.%s lancé !" % get_file_extension()}

	_wait_for_pending_tasks()
	_capture_mutex.lock()
	var jpegs_copy: Array[PackedByteArray] = _native_jpegs.duplicate()
	_capture_mutex.unlock()

	if jpegs_copy.is_empty():
		return {"ok": false, "path": "", "message": "Aucune séquence enregistrée pour ce replay."}

	var export_dir := _get_export_directory()
	var tmp_abs := ProjectSettings.globalize_path(TEMP_REPLAY_DIR)
	DirAccess.make_dir_recursive_absolute(tmp_abs)
	_clear_temp_dir()

	for i in range(jpegs_copy.size()):
		var fp := "%s/frame_%04d.jpg" % [tmp_abs, i]
		var f := FileAccess.open(fp, FileAccess.WRITE)
		if f != null:
			f.store_buffer(jpegs_copy[i])
			f.close()

	var ts := int(Time.get_unix_time_from_system())
	var input_fps := clampf(float(jpegs_copy.size()) / maxf(4.0, get_effective_duration()), 2.0, 6.0)
	var out_mp4 := export_dir.path_join("mawa-rivals-replay-%d.mp4" % ts)

	# 1. Social-media ready H.264 MP4 (TikTok, Instagram, X, WhatsApp, YouTube Shorts)
	var ff_out: Array = []
	var ff_code := OS.execute("ffmpeg", [
		"-y",
		"-framerate", "%.2f" % input_fps,
		"-i", "%s/frame_%%04d.jpg" % tmp_abs,
		"-c:v", "libx264",
		"-pix_fmt", "yuv420p",
		"-preset", "ultrafast",
		"-crf", "22",
		"-vf", "scale=trunc(iw/2)*2:trunc(ih/2)*2,fps=24",
		"-movflags", "+faststart",
		out_mp4,
	], ff_out, true)
	if ff_code == 0 and FileAccess.file_exists(out_mp4):
		_clear_temp_dir()
		last_saved_video_path = out_mp4
		return {
			"ok": true,
			"path": out_mp4,
			"message": "Vidéo MP4 prête pour tes réseaux sociaux !\n%s" % out_mp4,
		}

	# 2. Pure-GDScript Motion-JPEG AVI fallback (zero external tools required!)
	var out_avi := export_dir.path_join("mawa-rivals-replay-%d.avi" % ts)
	if _write_mjpg_avi(out_avi, jpegs_copy, NATIVE_FRAME_W, NATIVE_FRAME_H, maxi(2, roundi(input_fps))):
		_clear_temp_dir()
		last_saved_video_path = out_avi
		return {
			"ok": true,
			"path": out_avi,
			"message": "Vidéo AVI sauvegardée :\n%s" % out_avi,
		}

	_clear_temp_dir()
	return {"ok": false, "path": "", "message": "Impossible d'écrire le fichier vidéo."}

func _put_u32_le(buf: PackedByteArray, val: int) -> void:
	buf.append(val & 0xFF)
	buf.append((val >> 8) & 0xFF)
	buf.append((val >> 16) & 0xFF)
	buf.append((val >> 24) & 0xFF)

func _put_u16_le(buf: PackedByteArray, val: int) -> void:
	buf.append(val & 0xFF)
	buf.append((val >> 8) & 0xFF)

func _put_fourcc(buf: PackedByteArray, tag: String) -> void:
	buf.append_array(tag.to_ascii_buffer())

func _write_mjpg_avi(path: String, jpegs: Array[PackedByteArray], w: int, h: int, fps: int) -> bool:
	var n := jpegs.size()
	if n <= 0:
		return false
	var usec_per_frame := int(1000000 / maxi(1, fps))

	# Build movi payload + idx1 entries
	var movi_chunks := PackedByteArray()
	var idx1_data := PackedByteArray()
	var movi_offset := 4
	var max_frame_size := 0
	for jpg in jpegs:
		var sz := jpg.size()
		if sz > max_frame_size:
			max_frame_size = sz
		_put_fourcc(movi_chunks, "00dc")
		_put_u32_le(movi_chunks, sz)
		movi_chunks.append_array(jpg)
		if (sz & 1) == 1:
			movi_chunks.append(0)
		_put_fourcc(idx1_data, "00dc")
		_put_u32_le(idx1_data, 0x10)
		_put_u32_le(idx1_data, movi_offset)
		_put_u32_le(idx1_data, sz)
		movi_offset += 8 + sz + (sz & 1)

	# avih chunk (56 bytes)
	var avih := PackedByteArray()
	_put_u32_le(avih, usec_per_frame)
	_put_u32_le(avih, max_frame_size * fps)
	_put_u32_le(avih, 0)
	_put_u32_le(avih, 0x10) # AVIF_HASINDEX
	_put_u32_le(avih, n)
	_put_u32_le(avih, 0)
	_put_u32_le(avih, 1)
	_put_u32_le(avih, max_frame_size)
	_put_u32_le(avih, w)
	_put_u32_le(avih, h)
	for _r in range(4):
		_put_u32_le(avih, 0)

	# strh chunk (56 bytes)
	var strh := PackedByteArray()
	_put_fourcc(strh, "vids")
	_put_fourcc(strh, "MJPG")
	_put_u32_le(strh, 0)
	_put_u16_le(strh, 0)
	_put_u16_le(strh, 0)
	_put_u32_le(strh, 0)
	_put_u32_le(strh, 1)
	_put_u32_le(strh, maxi(1, fps))
	_put_u32_le(strh, 0)
	_put_u32_le(strh, n)
	_put_u32_le(strh, max_frame_size)
	_put_u32_le(strh, 0)
	_put_u32_le(strh, 0)
	_put_u16_le(strh, 0)
	_put_u16_le(strh, 0)
	_put_u16_le(strh, w)
	_put_u16_le(strh, h)

	# strf BITMAPINFOHEADER (40 bytes)
	var strf := PackedByteArray()
	_put_u32_le(strf, 40)
	_put_u32_le(strf, w)
	_put_u32_le(strf, h)
	_put_u16_le(strf, 1)
	_put_u16_le(strf, 24)
	_put_fourcc(strf, "MJPG")
	_put_u32_le(strf, w * h * 3)
	for _z in range(4):
		_put_u32_le(strf, 0)

	var strl := PackedByteArray()
	_put_fourcc(strl, "strl")
	_put_fourcc(strl, "strh")
	_put_u32_le(strl, strh.size())
	strl.append_array(strh)
	_put_fourcc(strl, "strf")
	_put_u32_le(strl, strf.size())
	strl.append_array(strf)

	var hdrl := PackedByteArray()
	_put_fourcc(hdrl, "hdrl")
	_put_fourcc(hdrl, "avih")
	_put_u32_le(hdrl, avih.size())
	hdrl.append_array(avih)
	_put_fourcc(hdrl, "LIST")
	_put_u32_le(hdrl, strl.size())
	hdrl.append_array(strl)

	var avi_body := PackedByteArray()
	_put_fourcc(avi_body, "AVI ")
	_put_fourcc(avi_body, "LIST")
	_put_u32_le(avi_body, hdrl.size())
	avi_body.append_array(hdrl)
	_put_fourcc(avi_body, "LIST")
	_put_u32_le(avi_body, 4 + movi_chunks.size())
	_put_fourcc(avi_body, "movi")
	avi_body.append_array(movi_chunks)
	_put_fourcc(avi_body, "idx1")
	_put_u32_le(avi_body, idx1_data.size())
	avi_body.append_array(idx1_data)

	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	var riff := PackedByteArray()
	_put_fourcc(riff, "RIFF")
	_put_u32_le(riff, avi_body.size())
	f.store_buffer(riff)
	f.store_buffer(avi_body)
	f.close()
	return FileAccess.file_exists(path)

# ==============================================================================
# AUTO-DELETE ON CLOSE
# ==============================================================================

func discard_recording(mark_deleted: bool = true) -> void:
	is_recording = false
	_pending_beat = false
	_capture_session_id += 1
	_wait_for_pending_tasks()
	unmount_web_video_overlay()

	if OS.has_feature("web"):
		if _web_recorder != null:
			var st := str(_web_recorder.state)
			if st != "inactive":
				_web_recorder.ondataavailable = null
				_web_recorder.onstop = null
				_web_recorder.stop()
		_stop_web_stream_tracks()
		if _web_blob_url != "":
			var url_iface = JavaScriptBridge.get_interface("URL")
			if url_iface != null:
				url_iface.revokeObjectURL(_web_blob_url)
		_web_blob_url = ""
		_web_blob = null
		_web_chunks = null
		_web_recorder = null
		_is_web_recording = false
		_js_on_data_cb = null
		_js_on_stop_cb = null

	_capture_mutex.lock()
	_native_frames.clear()
	_native_jpegs.clear()
	_capture_mutex.unlock()
	_native_textures.clear()
	_clear_temp_dir()
	match_events.clear()
	recorded_duration = 0.0
	has_recording = false

	if mark_deleted:
		was_auto_deleted = true
		recording_discarded.emit()

func _clear_temp_dir() -> void:
	var abs_dir := ProjectSettings.globalize_path(TEMP_REPLAY_DIR)
	if not DirAccess.dir_exists_absolute(abs_dir):
		return
	var dir := DirAccess.open(abs_dir)
	if dir == null:
		return
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir():
			dir.remove(fname)
		fname = dir.get_next()
	dir.list_dir_end()
