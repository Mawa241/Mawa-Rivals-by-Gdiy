extends CanvasLayer

# ==============================================================================
# MAWA RIVALS — ZERO-FLASH SMOOTH SCENE TRANSITION CURTAIN (LAYER 128)
# Eliminates Godot's 1-2 frame grey clear-color flash between MainMenu,
# GameArena, and VictoryScreen by keeping a silky dark-indigo veil active until
# the destination scene has finished building and rendering its first frames.
# ==============================================================================

var _curtain: ColorRect
var _is_transitioning: bool = false

func _ready() -> void:
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS
	_curtain = ColorRect.new()
	_curtain.name = "TransitionCurtain"
	_curtain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_curtain.color = Color(0.051, 0.027, 0.141, 0.0)
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curtain.visible = false
	add_child(_curtain)

func is_transitioning() -> bool:
	return _is_transitioning

func transition_to(scene_path: String, fade_out_sec: float = 0.16, fade_in_sec: float = 0.22) -> void:
	if _is_transitioning:
		return
	if DisplayServer.get_name() == "headless":
		get_tree().change_scene_to_file(scene_path)
		return
	_is_transitioning = true
	_curtain.visible = true
	_curtain.mouse_filter = Control.MOUSE_FILTER_STOP
	_curtain.color.a = 0.0

	var tw_in := create_tween()
	tw_in.tween_property(_curtain, "color:a", 1.0, fade_out_sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await tw_in.finished

	# Ensure scene tree, time scale, audio & recorder are never left paused across a scene swap
	Engine.time_scale = 1.0
	get_tree().paused = false
	if AudioManager != null and AudioManager.has_method("set_game_paused"):
		AudioManager.set_game_paused(false)
	if ReplayRecorder != null and ReplayRecorder.has_method("set_paused"):
		ReplayRecorder.set_paused(false)
	var err := get_tree().change_scene_to_file(scene_path)
	if err != OK:
		push_error("SceneTransition failed to load: %s (err=%d)" % [scene_path, err])

	# Wait 3 rendered frames so the new scene's 3D backdrop, lights & SubViewports draw completely!
	for _i in range(3):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw

	var tw_out := create_tween()
	tw_out.tween_property(_curtain, "color:a", 0.0, fade_in_sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw_out.finished

	_curtain.visible = false
	_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_is_transitioning = false
