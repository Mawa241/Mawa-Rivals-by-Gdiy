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

static func has_portrait(char_id: String) -> bool:
	return _cache.has(char_id) and _cache[char_id] != null

static func get_cached_portrait(char_id: String) -> Texture2D:
	return _cache.get(char_id, null)

static func clear_cache() -> void:
	_cache.clear()
	_is_rendering = false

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
	if _is_rendering:
		return
	_is_rendering = true

	var vp := SubViewport.new()
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.use_taa = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.size = Vector2i(160, 160)
	host_node.add_child(vp)

	var root3d := Node3D.new()
	vp.add_child(root3d)

	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	var sky := Sky.new()
	var smat := ProceduralSkyMaterial.new()
	smat.sky_top_color = Color(0.54, 0.64, 0.92)
	smat.sky_horizon_color = Color(0.46, 0.56, 0.84)
	smat.ground_horizon_color = Color(0.20, 0.16, 0.36)
	smat.ground_bottom_color = Color(0.08, 0.06, 0.18)
	sky.sky_material = smat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.28
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.12
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.14
	env.adjustment_saturation = 1.28
	we.environment = env
	root3d.add_child(we)

	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.985, 0.94)
	key.light_energy = 1.62
	key.shadow_enabled = true
	key.shadow_opacity = 0.80
	key.rotation_degrees = Vector3(-34, 36, 0)
	root3d.add_child(key)

	var rim := DirectionalLight3D.new()
	rim.light_color = Color(0.92, 0.96, 1.0)
	rim.light_energy = 0.52
	rim.shadow_enabled = false
	rim.rotation_degrees = Vector3(-18, -144, 0)
	root3d.add_child(rim)

	var cam := Camera3D.new()
	cam.fov = 25.0
	cam.current = true
	root3d.add_child(cam)
	cam.look_at_from_position(Vector3(0.0, 0.64, 2.75), Vector3(0.0, 0.56, 0.0), Vector3.UP)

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
		vp.queue_free()
	_is_rendering = false
	if on_ready.is_valid() and is_instance_valid(host_node) and host_node.is_inside_tree():
		on_ready.call()
