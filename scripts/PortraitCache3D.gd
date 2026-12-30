extends RefCounted
class_name PortraitCache3D

# ==============================================================================
# MAWA RIVALS — UNIFIED 3D CHARACTER PORTRAIT GENERATOR & CACHE
# Renders crisp 160x160 4x MSAA studio portraits directly from the ONE true
# unified Pawn3D.tscn model so EVERY menu card & character picker matches the
# exact in-game 3D artistic direction (ZERO mismatched legacy 2D PNGs!).
# ==============================================================================

const PAWN_SCENE: PackedScene = preload("res://scenes/Pawn3D.tscn")

static var _cache: Dictionary = {} # char_id -> ImageTexture
static var _is_rendering: bool = false
static var _pending_callbacks: Array[Callable] = []

static func has_portrait(char_id: String) -> bool:
	return _cache.has(char_id) and _cache[char_id] != null

static func get_cached_portrait(char_id: String) -> Texture2D:
	return _cache.get(char_id, null)

static func clear_cache() -> void:
	_cache.clear()
	_is_rendering = false
	_pending_callbacks.clear()

static func render_portraits_for_ids(host_node: Node, char_ids: Array[String], on_ready: Callable = Callable()) -> void:
	if host_node == null or not host_node.is_inside_tree():
		return
	var missing: Array[Dictionary] = []
	var seen: Dictionary = {}
	for cid in char_ids:
		if seen.has(cid) or has_portrait(cid):
			continue
		seen[cid] = true
		missing.append(GameState.get_character_by_id(cid))
	if missing.is_empty():
		if on_ready.is_valid():
			on_ready.call()
		return
	_enqueue_and_render(host_node, missing, on_ready)

static func render_all_base_portraits(host_node: Node, on_ready: Callable = Callable()) -> void:
	if host_node == null or not host_node.is_inside_tree():
		return
	var missing: Array[Dictionary] = []
	for ch in GameState.CHARACTERS:
		var cid := str(ch["char_id"])
		if not has_portrait(cid):
			missing.append(ch)
	if missing.is_empty():
		if on_ready.is_valid():
			on_ready.call()
		return
	_enqueue_and_render(host_node, missing, on_ready)

static func _enqueue_and_render(host_node: Node, missing: Array[Dictionary], on_ready: Callable) -> void:
	if DisplayServer.get_name().to_lower() in ["headless", "dummy"]:
		if on_ready.is_valid():
			on_ready.call()
		return
	if on_ready.is_valid():
		_pending_callbacks.append(on_ready)
	if _is_rendering:
		return
	_is_rendering = true

	var vp := SubViewport.new()
	vp.transparent_bg = true
	vp.own_world_3d = true
	var is_compat := (RenderingServer.get_current_rendering_method() == "gl_compatibility")
	vp.msaa_3d = Viewport.MSAA_2X if is_compat else Viewport.MSAA_4X
	vp.positional_shadow_atlas_size = 0
	vp.use_taa = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.size = Vector2i(160, 160) if is_compat else Vector2i(192, 192)
	host_node.add_child(vp)

	var root3d := Node3D.new()
	vp.add_child(root3d)

	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.sky = MawaStudioIBL.get_studio_hdr_sky()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.28
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.ssao_enabled = false
	env.ssil_enabled = false
	env.glow_enabled = false
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.94
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.05
	env.adjustment_saturation = 1.04
	we.environment = env
	root3d.add_child(we)

	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.985, 0.94)
	key.light_energy = 1.18
	key.shadow_enabled = true
	key.shadow_opacity = 0.72
	key.rotation_degrees = Vector3(-34, 36, 0)
	root3d.add_child(key)

	var fill := DirectionalLight3D.new()
	fill.light_color = Color(0.74, 0.88, 1.0)
	fill.light_energy = 0.36
	fill.shadow_enabled = false
	fill.rotation_degrees = Vector3(-12, -68, 0)
	root3d.add_child(fill)

	var rim := DirectionalLight3D.new()
	rim.light_color = Color(1.0, 0.96, 0.88)
	rim.light_energy = 0.58
	rim.shadow_enabled = false
	rim.rotation_degrees = Vector3(-18, -144, 0)
	root3d.add_child(rim)

	var cam := Camera3D.new()
	cam.fov = 25.0
	cam.current = true
	root3d.add_child(cam)
	cam.look_at_from_position(Vector3(0.0, 0.65, 2.38), Vector3(0.0, 0.58, 0.0), Vector3.UP)

	var pawn: Pawn3D = PAWN_SCENE.instantiate()
	root3d.add_child(pawn)
	pawn.rotation.y = -0.18

	var tree := host_node.get_tree()
	for ch in missing:
		if not is_instance_valid(host_node) or not host_node.is_inside_tree():
			break
		var cid := str(ch["char_id"])
		var def_cos := GameState.get_default_outfit_for_char(cid)
		pawn.setup(0, cid, ch["color"], ch["accent"], 1.0, def_cos)
		pawn.set_active_turn(false)
		pawn.set_ring_visible(false)
		pawn.rotation.y = -0.18
		await tree.process_frame
		await tree.process_frame
		if not is_instance_valid(vp):
			break
		var img := vp.get_texture().get_image()
		if img != null and not img.is_empty():
			_cache[cid] = ImageTexture.create_from_image(img)

	if is_instance_valid(vp):
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		vp.queue_free()
	_is_rendering = false
	var cbs := _pending_callbacks.duplicate()
	_pending_callbacks.clear()
	for cb_v in cbs:
		var cb: Callable = cb_v
		if cb.is_valid():
			cb.call()
