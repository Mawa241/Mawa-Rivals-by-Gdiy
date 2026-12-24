extends Node3D
class_name ArenaLivingWorld3D

# ==============================================================================
# MAWA RIVALS — HIGH-CRAFT LIVING ANIMATED 3D DIORAMA WORLDS (ALL 6 ARENAS)
# Sculpted organic multi-tier floating islands, visible top-to-bottom flowing
# turquoise waterfalls & molten lava cascades, golden temple shrines, glowing
# warm braziers, multi-tone wind-swaying trees & blossoms, cyber speeders,
# waving polar auroras & drifting clouds — framed cleanly in Forward+ DoF bokeh!
# ==============================================================================

const WATER_SHADER: Shader = preload("res://shaders/flowing_water.gdshader")
const FOLIAGE_SHADER: Shader = preload("res://shaders/animated_foliage.gdshader")
const BOARD_STONE_SHADER: Shader = preload("res://shaders/arena_board_pbr.gdshader")
const ACCESSORY_SHADER: Shader = preload("res://shaders/accessory_pbr.gdshader")

var _arena_id: String = "ciel_eternel"
var _time: float = 0.0
var _floaters: Array[Dictionary] = []
var _mist_puffs: Array[Dictionary] = []
var _clouds: Array[Dictionary] = []
var _traffic: Array[Dictionary] = []
var _orbiters: Array[Dictionary] = []
var _leaves: Array[Dictionary] = []
var _flames: Array[Dictionary] = []

func setup(arena_id: String, half_span: float) -> void:
	_arena_id = ArenaCatalog.normalize_arena_id(arena_id)
	_time = 0.0
	for c in get_children():
		c.queue_free()
	_floaters.clear()
	_mist_puffs.clear()
	_clouds.clear()
	_traffic.clear()
	_orbiters.clear()
	_leaves.clear()
	_flames.clear()

	match _arena_id:
		"ciel_eternel":
			_build_ciel_eternel_world(half_span)
		"mont_volcanique":
			_build_volcanic_world(half_span)
		"neo_metropolis":
			_build_cyber_world(half_span)
		"royaume_glace":
			_build_ice_world(half_span)
		"jungle_royale":
			_build_jungle_world(half_span)
		"arene_galactique":
			_build_galactic_world(half_span)
		_:
			_build_ciel_eternel_world(half_span)

# --- MATERIAL HELPERS ---

func _make_stone_mat(col: Color, rough: float = 0.64) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = BOARD_STONE_SHADER
	sm.set_shader_parameter("albedo_color", col)
	sm.set_shader_parameter("vein_color", col.darkened(0.32))
	sm.set_shader_parameter("base_roughness", rough)
	sm.set_shader_parameter("metallic_val", 0.03)
	sm.set_shader_parameter("tile_half_size", 0.0)
	sm.set_shader_parameter("bevel_ao_strength", 0.0)
	sm.set_shader_parameter("grain_scale", 8.0)
	sm.set_shader_parameter("relief_strength", 0.025)
	return sm

func _make_gold_mat(col: Color = Color(0.96, 0.76, 0.20)) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = ACCESSORY_SHADER
	sm.set_shader_parameter("albedo_color", col)
	sm.set_shader_parameter("material_class", 4)
	sm.set_shader_parameter("pattern_scale", 90.0)
	sm.set_shader_parameter("relief_strength", 0.04)
	sm.set_shader_parameter("roughness_val", 0.28)
	sm.set_shader_parameter("metallic_val", 0.88)
	return sm

func _make_water_mat(deep: Color, foam: Color, speed: float = 1.45, wave: float = 0.055, foam_amt: float = 0.46, emit: float = 0.34) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = WATER_SHADER
	sm.set_shader_parameter("deep_color", deep)
	sm.set_shader_parameter("foam_color", foam)
	sm.set_shader_parameter("flow_speed", speed)
	sm.set_shader_parameter("wave_amp", wave)
	sm.set_shader_parameter("foam_amount", foam_amt)
	sm.set_shader_parameter("emission_boost", emit)
	return sm

func _make_foliage_mat(base_col: Color, sun_col: Color, shade_col: Color, w_str: float = 0.11, w_spd: float = 1.65) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = FOLIAGE_SHADER
	sm.set_shader_parameter("leaf_color", base_col)
	sm.set_shader_parameter("sunlit_color", sun_col)
	sm.set_shader_parameter("shadow_color", shade_col)
	sm.set_shader_parameter("wind_strength", w_str)
	sm.set_shader_parameter("wind_speed", w_spd)
	return sm

func _add_mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE, cast_sh: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

# --- SCULPTED ORGANIC FLOATING ISLANDS (NO FLAT OCTAGONAL PLATES!) ---

func _build_sculpted_island(parent: Node3D, pos: Vector3, radius: float, rock_mat: Material, rock_dark: Material, turf_mat: Material, bob_phase: float) -> Node3D:
	var isl := Node3D.new()
	isl.position = pos
	parent.add_child(isl)

	# 1. Organic layered cliff underside composed of staggered beveled rock spires & boulders
	var main_spire := CylinderMesh.new()
	main_spire.top_radius = radius * 0.88
	main_spire.bottom_radius = radius * 0.16
	main_spire.height = radius * 1.65
	main_spire.radial_segments = 12
	_add_mesh(isl, main_spire, rock_mat, Vector3(0, -radius * 0.86, 0), Vector3(0, 14, 0), Vector3(1.12, 1.0, 0.92))

	var crag_m := SphereMesh.new()
	crag_m.radius = radius * 0.44
	crag_m.height = radius * 0.92
	crag_m.radial_segments = 10
	crag_m.rings = 6
	var crags := [
		[Vector3(-radius * 0.56, -radius * 0.34, radius * 0.24), Vector3(1.05, 0.85, 0.92), rock_dark],
		[Vector3(radius * 0.58, -radius * 0.38, -radius * 0.14), Vector3(0.96, 0.92, 0.88), rock_mat],
		[Vector3(radius * 0.14, -radius * 0.44, radius * 0.54), Vector3(0.92, 0.78, 0.85), rock_dark],
		[Vector3(-radius * 0.26, -radius * 0.46, -radius * 0.50), Vector3(1.02, 0.82, 0.94), rock_mat],
	]
	for cr in crags:
		_add_mesh(isl, crag_m, cr[2], cr[0], Vector3(10, 22, -8), cr[1])

	# 2. Soft contoured multi-mound rolling grass / snow / basalt turf (replaces flat single cylinder!)
	var mound_m := SphereMesh.new()
	mound_m.radius = radius * 0.86
	mound_m.height = radius * 0.56
	mound_m.radial_segments = 18
	mound_m.rings = 10
	_add_mesh(isl, mound_m, turf_mat, Vector3(0.0, -0.02, 0.0), Vector3.ZERO, Vector3(1.18, 0.78, 0.98))
	_add_mesh(isl, mound_m, turf_mat, Vector3(-radius * 0.36, 0.12, -radius * 0.22), Vector3.ZERO, Vector3(0.72, 0.74, 0.68))
	_add_mesh(isl, mound_m, turf_mat, Vector3(radius * 0.34, 0.08, -radius * 0.18), Vector3.ZERO, Vector3(0.68, 0.68, 0.66))

	# Small mossy perimeter rock outcrops framing the ledge
	var rock_b := SphereMesh.new()
	rock_b.radius = radius * 0.18
	rock_b.height = radius * 0.22
	rock_b.radial_segments = 8
	rock_b.rings = 5
	for rp in [Vector3(-radius * 0.78, 0.08, radius * 0.32), Vector3(radius * 0.76, 0.06, radius * 0.28), Vector3(-radius * 0.18, 0.14, -radius * 0.70)]:
		_add_mesh(isl, rock_b, rock_dark, rp, Vector3(0, 25, 0), Vector3(1.25, 0.75, 1.05))

	_floaters.append({"node": isl, "base_y": pos.y, "phase": bob_phase, "amp": 0.14 + radius * 0.025, "speed": 0.58})
	return isl

func _build_sculpted_tree(parent: Node3D, pos: Vector3, scl: float, trunk_mat: Material, leaf_a: Material, leaf_b: Material, blossom_mat: Material = null) -> void:
	var tr := Node3D.new()
	tr.position = pos
	tr.scale = Vector3.ONE * scl
	parent.add_child(tr)

	# Curved tapered trunk + secondary branch
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.09
	trunk.bottom_radius = 0.20
	trunk.height = 1.32
	trunk.radial_segments = 8
	_add_mesh(tr, trunk, trunk_mat, Vector3(0, 0.62, 0), Vector3(4, 0, 6))
	var branch := CylinderMesh.new()
	branch.top_radius = 0.05
	branch.bottom_radius = 0.09
	branch.height = 0.65
	branch.radial_segments = 6
	_add_mesh(tr, branch, trunk_mat, Vector3(0.22, 0.94, 0.08), Vector3(12, 0, -34))

	# Multi-layered, multi-shade wind-swaying Nintendo foliage cluster!
	var lobe := SphereMesh.new()
	lobe.radius = 0.50
	lobe.height = 0.84
	lobe.radial_segments = 14
	lobe.rings = 9
	var puffs := [
		[Vector3(0.0, 1.62, 0.0), Vector3(1.18, 0.92, 1.12), leaf_a],
		[Vector3(-0.46, 1.30, 0.26), Vector3(0.88, 0.76, 0.86), leaf_b],
		[Vector3(0.50, 1.34, -0.14), Vector3(0.92, 0.78, 0.86), leaf_a],
		[Vector3(0.14, 1.38, 0.44), Vector3(0.80, 0.70, 0.80), leaf_b],
		[Vector3(-0.18, 1.88, -0.06), Vector3(0.76, 0.66, 0.76), blossom_mat if blossom_mat != null else leaf_b],
	]
	for pf in puffs:
		_add_mesh(tr, lobe, pf[2], pf[0], Vector3.ZERO, pf[1])

func _build_sanctuary_shrine(parent: Node3D, pos: Vector3, marble_mat: Material, gold_mat: Material, flame_mat: Material, rot_y: float = 0.0, scl: float = 1.0) -> void:
	var ru := Node3D.new()
	ru.position = pos
	ru.rotation_degrees.y = rot_y
	ru.scale = Vector3.ONE * scl
	parent.add_child(ru)

	# 2-tier carved marble temple steps
	var step1 := BoxMesh.new()
	step1.size = Vector3(2.35, 0.22, 1.75)
	_add_mesh(ru, step1, marble_mat, Vector3(0, 0.11, 0))
	var step2 := BoxMesh.new()
	step2.size = Vector3(2.00, 0.20, 1.40)
	_add_mesh(ru, step2, marble_mat, Vector3(0, 0.30, 0))

	# 6 slender marble columns in 2 rows
	var col_m := CylinderMesh.new()
	col_m.top_radius = 0.10
	col_m.bottom_radius = 0.13
	col_m.height = 1.32
	col_m.radial_segments = 10
	for cx in [-0.74, 0.0, 0.74]:
		for cz in [-0.42, 0.42]:
			_add_mesh(ru, col_m, marble_mat, Vector3(cx, 1.02, cz))

	# Sculpted cornice roof + pitched golden-trimmed temple pediment!
	var roof_base := BoxMesh.new()
	roof_base.size = Vector3(2.18, 0.20, 1.34)
	_add_mesh(ru, roof_base, marble_mat, Vector3(0, 1.74, 0))
	var roof_peak := PrismMesh.new()
	roof_peak.size = Vector3(2.24, 0.54, 1.38)
	_add_mesh(ru, roof_peak, gold_mat, Vector3(0, 2.08, 0))

	# Glowing golden sanctuary brazier flame centered under the portico!
	var brazier := CylinderMesh.new()
	brazier.top_radius = 0.22
	brazier.bottom_radius = 0.14
	brazier.height = 0.32
	_add_mesh(ru, brazier, gold_mat, Vector3(0, 0.56, 0.0))
	var fl_m := SphereMesh.new()
	fl_m.radius = 0.17
	fl_m.height = 0.42
	var fl := _add_mesh(ru, fl_m, flame_mat, Vector3(0, 0.88, 0.0))
	_flames.append({"node": fl, "phase": pos.x + rot_y * 0.1})

func _build_visible_waterfall(parent: Node3D, top_pos: Vector3, stream_len: float, width: float, drop_height: float, rot_y: float, water_mat: Material, mist_col: Color) -> void:
	# Builds a COMPLETE visible stream: sparkling river pool ON TOP of the island -> curved lip -> cascading animated waterfall -> billowing mist cloud!
	var wf := Node3D.new()
	wf.position = top_pos
	wf.rotation_degrees.y = rot_y
	parent.add_child(wf)

	# 1. Top glowing river channel visibly flowing across the island grass toward the cliff edge!
	var stream := PlaneMesh.new()
	stream.size = Vector2(width * 1.06, stream_len)
	stream.subdivide_width = 6
	stream.subdivide_depth = 10
	_add_mesh(wf, stream, water_mat, Vector3(0, 0.05, -stream_len * 0.5), Vector3(0, 180, 0))

	# 2. Curved crest pouring over the cliff edge
	var lip := CylinderMesh.new()
	lip.top_radius = 0.26
	lip.bottom_radius = 0.26
	lip.height = width
	lip.radial_segments = 12
	_add_mesh(wf, lip, water_mat, Vector3(0, -0.06, 0.06), Vector3(0, 0, 90), Vector3(0.8, 1.0, 0.8))

	# 3. High-subdivision vertical cascade pouring cleanly DOWN toward the clouds!
	var fall := PlaneMesh.new()
	fall.size = Vector2(width, drop_height)
	fall.subdivide_width = 8
	fall.subdivide_depth = 20
	_add_mesh(wf, fall, water_mat, Vector3(0, -drop_height * 0.5 - 0.08, 0.26), Vector3(84, 0, 0))

	# 4. Animated billowing spray/mist puffs at splash lip & base
	var mist_mat := StandardMaterial3D.new()
	mist_mat.albedo_color = mist_col
	mist_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mist_mat.roughness = 0.92
	mist_mat.emission_enabled = true
	mist_mat.emission = Color(mist_col.r, mist_col.g, mist_col.b)
	mist_mat.emission_energy_multiplier = 0.30
	var puff_m := SphereMesh.new()
	puff_m.radius = width * 0.44
	puff_m.height = width * 0.72
	puff_m.radial_segments = 10
	puff_m.rings = 6
	for mi_i in range(5):
		var mp := _add_mesh(wf, puff_m, mist_mat, Vector3(lerpf(-width * 0.40, width * 0.40, float(mi_i) / 4.0), -drop_height * 0.72, 0.44))
		_mist_puffs.append({
			"node": mp,
			"base_pos": mp.position,
			"phase": float(mi_i) * 1.35 + top_pos.x * 0.4,
			"rise": 1.15,
			"speed": 1.25 + float(mi_i % 2) * 0.35,
		})

func _build_shaded_cloud_deck(cloud_col: Color, y_min: float, y_max: float, count: int) -> void:
	var c_mat := StandardMaterial3D.new()
	c_mat.albedo_color = cloud_col
	c_mat.roughness = 0.94
	c_mat.metallic = 0.0
	var sp := SphereMesh.new()
	sp.radius = 1.65
	sp.height = 1.75
	sp.radial_segments = 12
	sp.rings = 8
	for i in range(count):
		var croot := Node3D.new()
		var side_z := -12.5 - float(i % 3) * 3.2 if i % 2 == 0 else 6.8 + float(i % 2) * 2.6
		var cx := lerpf(-20.0, 20.0, float(i) / maxf(1.0, float(count - 1)))
		var cy := lerpf(y_min, y_max, float(i % 3) * 0.45)
		croot.position = Vector3(cx, cy, side_z)
		add_child(croot)
		for pf in [
			[Vector3(-1.55, -0.18, 0.0), Vector3(1.22, 0.56, 0.95)],
			[Vector3(0.0, 0.24, 0.25), Vector3(1.48, 0.72, 1.05)],
			[Vector3(1.48, -0.12, -0.15), Vector3(1.16, 0.54, 0.90)],
		]:
			_add_mesh(croot, sp, c_mat, pf[0], Vector3.ZERO, pf[1])
		_clouds.append({
			"node": croot,
			"speed": 0.38 + float(i % 4) * 0.14,
			"base_y": cy,
			"phase": float(i) * 1.1,
			"wrap": 24.0,
		})

func _spawn_drifting_leaves(col_a: Color, col_b: Color, count: int, half_span: float) -> void:
	var leaf_m := QuadMesh.new()
	leaf_m.size = Vector2(0.24, 0.14)
	var m_a := StandardMaterial3D.new()
	m_a.albedo_color = col_a
	m_a.cull_mode = BaseMaterial3D.CULL_DISABLED
	m_a.roughness = 0.62
	m_a.emission_enabled = true
	m_a.emission = col_a
	m_a.emission_energy_multiplier = 0.24
	var m_b := StandardMaterial3D.new()
	m_b.albedo_color = col_b
	m_b.cull_mode = BaseMaterial3D.CULL_DISABLED
	m_b.roughness = 0.62
	m_b.emission_enabled = true
	m_b.emission = col_b
	m_b.emission_energy_multiplier = 0.24
	for i in range(count):
		var side := -1.0 if i % 2 == 0 else 1.0
		var lx := side * randf_range(half_span + 1.8, half_span + 9.5)
		var ly := randf_range(0.5, 5.2)
		var lz := randf_range(-9.0, 4.5)
		var lm := _add_mesh(self, leaf_m, m_a if i % 2 == 0 else m_b, Vector3(lx, ly, lz))
		_leaves.append({
			"node": lm,
			"base_x": lx,
			"base_y": ly,
			"base_z": lz,
			"speed": randf_range(0.55, 1.15),
			"phase": randf_range(0.0, TAU),
		})

# ==============================================================================
# 1. CIEL ÉTERNEL — Sculpted Temple Sanctuaries, Visible Waterfalls & Blossom Trees
# ==============================================================================
func _build_ciel_eternel_world(half_span: float) -> void:
	var cliff_mat := _make_stone_mat(Color(0.58, 0.43, 0.33), 0.78)
	var cliff_dark := _make_stone_mat(Color(0.42, 0.31, 0.26), 0.82)
	var grass_mat := _make_foliage_mat(Color(0.24, 0.60, 0.22), Color(0.52, 0.84, 0.28), Color(0.10, 0.34, 0.14), 0.015, 1.0)
	var marble_mat := _make_stone_mat(Color(0.92, 0.88, 0.80), 0.44)
	var gold_mat := _make_gold_mat(Color(0.98, 0.78, 0.20))
	var trunk_mat := _make_stone_mat(Color(0.42, 0.26, 0.15), 0.84)
	var leaf_a := _make_foliage_mat(Color(0.16, 0.58, 0.20), Color(0.46, 0.84, 0.26), Color(0.07, 0.30, 0.12), 0.12, 1.75)
	var leaf_b := _make_foliage_mat(Color(0.28, 0.68, 0.20), Color(0.68, 0.90, 0.28), Color(0.12, 0.40, 0.14), 0.14, 2.05)
	var blossom := _make_foliage_mat(Color(0.96, 0.66, 0.78), Color(1.0, 0.88, 0.92), Color(0.72, 0.34, 0.52), 0.16, 2.2)
	var water_mat := _make_water_mat(Color(0.08, 0.68, 0.96, 0.95), Color(0.92, 0.99, 1.0, 1.0), 1.65, 0.06, 0.48, 0.38)
	var flame_mat := StandardMaterial3D.new()
	flame_mat.albedo_color = Color(1.0, 0.78, 0.22)
	flame_mat.emission_enabled = true
	flame_mat.emission = Color(1.0, 0.64, 0.12)
	flame_mat.emission_energy_multiplier = 1.65
	var mist_col := Color(0.90, 0.97, 1.0, 0.50)

	# Left Sanctuary Island (midground DoF edge — visible turquoise river pouring over front +Z cliff!)
	var isl_l := _build_sculpted_island(self, Vector3(-(half_span + 5.6), -2.35, -1.6), 3.15, cliff_mat, cliff_dark, grass_mat, 0.0)
	_build_sanctuary_shrine(isl_l, Vector3(-0.65, 0.56, -0.85), marble_mat, gold_mat, flame_mat, 24.0, 0.96)
	_build_sculpted_tree(isl_l, Vector3(1.45, 0.42, -1.10), 1.15, trunk_mat, leaf_a, leaf_b)
	_build_sculpted_tree(isl_l, Vector3(-1.85, 0.44, 0.65), 1.02, trunk_mat, leaf_a, leaf_b, blossom)
	_build_visible_waterfall(isl_l, Vector3(0.52, 0.42, 2.38), 2.55, 1.25, 6.2, 16.0, water_mat, mist_col)

	# Right Sanctuary Island (mirror balance with cherry blossom & golden shrine!)
	var isl_r := _build_sculpted_island(self, Vector3(half_span + 5.7, -2.15, -2.2), 3.25, cliff_mat, cliff_dark, grass_mat, 2.2)
	_build_sanctuary_shrine(isl_r, Vector3(0.68, 0.56, -0.78), marble_mat, gold_mat, flame_mat, -26.0, 1.00)
	_build_sculpted_tree(isl_r, Vector3(-1.55, 0.44, -1.05), 1.18, trunk_mat, leaf_a, leaf_b, blossom)
	_build_sculpted_tree(isl_r, Vector3(1.80, 0.42, 0.70), 0.98, trunk_mat, leaf_a, leaf_b)
	_build_visible_waterfall(isl_r, Vector3(-0.55, 0.42, 2.42), 2.60, 1.32, 6.4, -18.0, water_mat, mist_col)

	# Distant Sky-Horizon Sanctuary Islands (deep in Forward+ bokeh for majestic aerial depth!)
	var isl_bl := _build_sculpted_island(self, Vector3(-9.6, 0.45, -12.6), 3.4, cliff_mat, cliff_dark, grass_mat, 4.1)
	_build_sanctuary_shrine(isl_bl, Vector3(0.0, 0.56, -0.3), marble_mat, gold_mat, flame_mat, 14.0, 1.15)
	_build_sculpted_tree(isl_bl, Vector3(-1.95, 0.44, 0.3), 1.18, trunk_mat, leaf_a, leaf_b)
	_build_visible_waterfall(isl_bl, Vector3(0.75, 0.42, 2.65), 2.2, 1.45, 7.0, 8.0, water_mat, mist_col)

	var isl_br := _build_sculpted_island(self, Vector3(9.8, 0.65, -12.8), 3.3, cliff_mat, cliff_dark, grass_mat, 5.4)
	_build_sanctuary_shrine(isl_br, Vector3(0.2, 0.56, -0.3), marble_mat, gold_mat, flame_mat, -14.0, 1.12)
	_build_sculpted_tree(isl_br, Vector3(1.90, 0.44, 0.35), 1.15, trunk_mat, leaf_a, leaf_b, blossom)
	_build_visible_waterfall(isl_br, Vector3(-0.70, 0.42, 2.55), 2.2, 1.40, 7.0, -8.0, water_mat, mist_col)

	_build_shaded_cloud_deck(Color(0.95, 0.94, 0.99), -7.6, -4.8, 8)
	_spawn_drifting_leaves(Color(1.0, 0.80, 0.86), Color(1.0, 0.88, 0.42), 22, half_span)

# ==============================================================================
# 2. MONT VOLCANIQUE — Basalt Crags, Visible Molten Lava Rivers & Rising Embers
# ==============================================================================
func _build_volcanic_world(half_span: float) -> void:
	var basalt := _make_stone_mat(Color(0.16, 0.11, 0.13), 0.74)
	var basalt_d := _make_stone_mat(Color(0.10, 0.06, 0.08), 0.80)
	var crust := _make_stone_mat(Color(0.26, 0.12, 0.09), 0.66)
	var lava_mat := _make_water_mat(Color(0.95, 0.20, 0.02, 0.98), Color(1.0, 0.88, 0.18, 1.0), 0.92, 0.045, 0.54, 1.45)
	var smoke_col := Color(0.98, 0.42, 0.12, 0.38)

	for spec in [
		[Vector3(-(half_span + 5.4), -2.2, -1.8), 3.1, 18.0, 0.0],
		[Vector3(half_span + 5.5, -2.0, -2.2), 3.2, -18.0, 2.2],
		[Vector3(-9.4, 0.4, -12.4), 3.5, 10.0, 4.1],
		[Vector3(9.6, 0.6, -12.6), 3.4, -10.0, 5.4],
	]:
		var isl := _build_sculpted_island(self, spec[0], spec[1], basalt, basalt_d, crust, spec[3])
		var pk := PrismMesh.new()
		pk.size = Vector3(1.6, 3.6, 1.6)
		_add_mesh(isl, pk, basalt, Vector3(-0.4, 1.6, -0.6), Vector3(6, 20, -10))
		_add_mesh(isl, pk, basalt_d, Vector3(0.9, 1.2, -0.7), Vector3(-8, -28, 12), Vector3(0.74, 0.78, 0.74))
		_build_visible_waterfall(isl, Vector3(0.15, 0.42, spec[1] * 0.74), 2.4, 1.35, 6.4, spec[2], lava_mat, smoke_col)

	_build_shaded_cloud_deck(Color(0.24, 0.13, 0.15), -7.4, -4.8, 7)
	_spawn_drifting_leaves(Color(1.0, 0.56, 0.10), Color(1.0, 0.24, 0.04), 26, half_span)

# ==============================================================================
# 3. NEO-METROPOLIS — Holo-Skyscrapers, Rotating Neon Rings & Flying Traffic
# ==============================================================================
func _build_cyber_world(half_span: float) -> void:
	var tower_mat := _make_stone_mat(Color(0.10, 0.07, 0.24), 0.34)
	var cyan_mat := StandardMaterial3D.new()
	cyan_mat.albedo_color = Color(0.14, 0.92, 1.0)
	cyan_mat.emission_enabled = true
	cyan_mat.emission = Color(0.14, 0.92, 1.0)
	cyan_mat.emission_energy_multiplier = 1.65
	var mag_mat := StandardMaterial3D.new()
	mag_mat.albedo_color = Color(1.0, 0.20, 0.86)
	mag_mat.emission_enabled = true
	mag_mat.emission = Color(1.0, 0.20, 0.86)
	mag_mat.emission_energy_multiplier = 1.55

	var towers := [
		[Vector3(-(half_span + 5.6), -3.8, -3.2), Vector3(2.4, 10.2, 2.4), true],
		[Vector3(half_span + 5.6, -3.6, -3.0), Vector3(2.5, 10.6, 2.5), false],
		[Vector3(-(half_span + 6.4), -4.2, 3.2), Vector3(2.1, 8.2, 2.1), false],
		[Vector3(half_span + 6.4, -4.0, 3.0), Vector3(2.2, 8.6, 2.2), true],
		[Vector3(-9.8, -2.6, -13.0), Vector3(3.0, 13.0, 3.0), false],
		[Vector3(10.0, -2.4, -13.2), Vector3(3.1, 13.4, 3.1), true],
	]
	for idx in range(towers.size()):
		var troot := Node3D.new()
		troot.position = towers[idx][0]
		add_child(troot)
		var sz: Vector3 = towers[idx][1]
		var bm := BoxMesh.new()
		bm.size = sz
		_add_mesh(troot, bm, tower_mat, Vector3.ZERO)
		var accent: Material = cyan_mat if towers[idx][2] else mag_mat
		for sy in [-0.26, 0.04, 0.30, 0.44]:
			var band := BoxMesh.new()
			band.size = Vector3(sz.x + 0.14, 0.18, sz.z + 0.14)
			_add_mesh(troot, band, accent, Vector3(0, sz.y * sy, 0))
		var ring := TorusMesh.new()
		ring.inner_radius = sz.x * 0.56
		ring.outer_radius = sz.x * 0.66
		var rmi := _add_mesh(troot, ring, accent, Vector3(0, sz.y * 0.55, 0), Vector3(18, 0, 0))
		_orbiters.append({"node": rmi, "rot_speed": 0.95 if idx % 2 == 0 else -0.85, "bob_y": sz.y * 0.55, "phase": float(idx)})

	var streak_m := CapsuleMesh.new()
	streak_m.radius = 0.09
	streak_m.height = 1.95
	for i in range(14):
		var dir_x := 1.0 if i % 2 == 0 else -1.0
		var tz := -11.5 + float(i % 4) * 3.6
		if absf(tz) < 6.0:
			tz = -8.8 - float(i % 3) * 2.0
		var ty := -2.2 + float(i % 5) * 1.15
		var sm := _add_mesh(self, streak_m, cyan_mat if i % 2 == 0 else mag_mat, Vector3(randf_range(-20.0, 20.0), ty, tz), Vector3(0, 0, 90))
		_traffic.append({"node": sm, "dir": dir_x, "speed": randf_range(8.0, 14.5), "wrap": 23.0})

# ==============================================================================
# 4. ROYAUME GLACÉ — Glacier Spires, Waving Aurora Ribbons & Polar Flurries
# ==============================================================================
func _build_ice_world(half_span: float) -> void:
	var snow_mat := _make_stone_mat(Color(0.86, 0.94, 0.99), 0.50)
	var ice_mat := _make_stone_mat(Color(0.28, 0.70, 0.95), 0.24)
	var ice_dark := _make_stone_mat(Color(0.16, 0.44, 0.72), 0.30)
	var aurora_mat := _make_water_mat(Color(0.12, 0.94, 0.68, 0.56), Color(0.46, 0.74, 1.0, 0.80), 0.55, 0.24, 0.55, 1.35)

	for spec in [
		[Vector3(-(half_span + 5.5), -2.2, -1.8), 3.0, 0.0],
		[Vector3(half_span + 5.6, -2.0, -2.2), 3.1, 2.0],
		[Vector3(-9.5, 0.4, -12.4), 3.4, 3.8],
		[Vector3(9.7, 0.6, -12.6), 3.3, 5.1],
	]:
		var isl := _build_sculpted_island(self, spec[0], spec[1], ice_mat, ice_dark, snow_mat, spec[2])
		var spire := PrismMesh.new()
		spire.size = Vector3(1.25, 3.1, 1.25)
		_add_mesh(isl, spire, ice_mat, Vector3(-0.2, 1.5, -0.3), Vector3(4, 15, -8))
		_add_mesh(isl, spire, snow_mat, Vector3(0.95, 1.0, 0.4), Vector3(-6, -24, 14), Vector3(0.68, 0.70, 0.68))

	var curtain := PlaneMesh.new()
	curtain.size = Vector2(15.0, 4.5)
	curtain.subdivide_width = 18
	curtain.subdivide_depth = 8
	for ai in range(3):
		_add_mesh(self, curtain, aurora_mat, Vector3(lerpf(-9.5, 9.5, float(ai) * 0.5), 5.6 + float(ai % 2) * 1.4, -16.0 - float(ai) * 1.6), Vector3(78, lerpf(-18.0, 18.0, float(ai) * 0.5), 0))

	_build_shaded_cloud_deck(Color(0.84, 0.94, 1.0), -7.6, -4.8, 7)
	_spawn_drifting_leaves(Color(0.92, 0.98, 1.0), Color(0.62, 0.92, 1.0), 26, half_span)

# ==============================================================================
# 5. JUNGLE ROYALE — Mossy Sanctuaries, Visible Jungle Falls & Swaying Canopy
# ==============================================================================
func _build_jungle_world(half_span: float) -> void:
	var stone_mat := _make_stone_mat(Color(0.36, 0.38, 0.28), 0.76)
	var stone_d := _make_stone_mat(Color(0.24, 0.26, 0.18), 0.82)
	var moss_mat := _make_foliage_mat(Color(0.14, 0.50, 0.18), Color(0.38, 0.76, 0.22), Color(0.06, 0.28, 0.10), 0.02, 1.1)
	var gold_mat := _make_gold_mat(Color(0.92, 0.74, 0.20))
	var trunk_mat := _make_stone_mat(Color(0.38, 0.24, 0.14), 0.84)
	var leaf_a := _make_foliage_mat(Color(0.10, 0.52, 0.16), Color(0.42, 0.80, 0.22), Color(0.04, 0.24, 0.08), 0.14, 1.85)
	var leaf_b := _make_foliage_mat(Color(0.20, 0.62, 0.18), Color(0.56, 0.88, 0.26), Color(0.08, 0.32, 0.10), 0.16, 2.10)
	var water_mat := _make_water_mat(Color(0.08, 0.64, 0.76, 0.95), Color(0.88, 1.0, 0.96, 1.0), 1.65, 0.065, 0.48, 0.28)
	var flame_mat := StandardMaterial3D.new()
	flame_mat.albedo_color = Color(1.0, 0.68, 0.16)
	flame_mat.emission_enabled = true
	flame_mat.emission = Color(1.0, 0.54, 0.10)
	flame_mat.emission_energy_multiplier = 1.6
	var mist_col := Color(0.86, 0.98, 0.94, 0.46)

	for spec in [
		[Vector3(-(half_span + 5.5), -2.2, -1.8), 3.15, 18.0, 0.0],
		[Vector3(half_span + 5.6, -2.0, -2.2), 3.20, -18.0, 2.3],
		[Vector3(-9.5, 0.4, -12.5), 3.45, 10.0, 4.1],
		[Vector3(9.7, 0.6, -12.8), 3.35, -10.0, 5.5],
	]:
		var isl := _build_sculpted_island(self, spec[0], spec[1], stone_mat, stone_d, moss_mat, spec[3])
		_build_sanctuary_shrine(isl, Vector3(-0.35, 0.52, -0.75), stone_mat, gold_mat, flame_mat, spec[2] * 0.8, 0.94)
		_build_sculpted_tree(isl, Vector3(-1.55, 0.42, 0.45), 1.15, trunk_mat, leaf_a, leaf_b)
		_build_sculpted_tree(isl, Vector3(1.50, 0.42, -0.65), 1.08, trunk_mat, leaf_a, leaf_b)
		_build_visible_waterfall(isl, Vector3(0.45, 0.42, spec[1] * 0.74), 2.5, 1.24, 6.2, spec[2], water_mat, mist_col)

	_build_shaded_cloud_deck(Color(0.76, 0.88, 0.78), -7.6, -4.8, 7)
	_spawn_drifting_leaves(Color(0.68, 1.0, 0.32), Color(1.0, 0.88, 0.26), 24, half_span)

# ==============================================================================
# 6. ARÈNE GALACTIQUE — Dual Stargate Rings, Tumbling Asteroids & Nebula Streams
# ==============================================================================
func _build_galactic_world(half_span: float) -> void:
	var ast_mat := _make_stone_mat(Color(0.30, 0.22, 0.48), 0.72)
	var ring_a := StandardMaterial3D.new()
	ring_a.albedo_color = Color(0.18, 0.82, 1.0)
	ring_a.emission_enabled = true
	ring_a.emission = Color(0.18, 0.82, 1.0)
	ring_a.emission_energy_multiplier = 1.45
	var ring_b := StandardMaterial3D.new()
	ring_b.albedo_color = Color(0.74, 0.30, 1.0)
	ring_b.emission_enabled = true
	ring_b.emission = Color(0.74, 0.30, 1.0)
	ring_b.emission_energy_multiplier = 1.35

	var r1 := TorusMesh.new()
	r1.inner_radius = half_span + 2.6
	r1.outer_radius = half_span + 2.82
	r1.rings = 48
	var r1m := _add_mesh(self, r1, ring_a, Vector3(0, -1.5, 0), Vector3(8, 0, 12))
	_orbiters.append({"node": r1m, "rot_speed": 0.22, "bob_y": -1.5, "phase": 0.0})

	var r2 := TorusMesh.new()
	r2.inner_radius = half_span + 4.8
	r2.outer_radius = half_span + 5.00
	r2.rings = 48
	var r2m := _add_mesh(self, r2, ring_b, Vector3(0, -2.4, 0), Vector3(-12, 0, -8))
	_orbiters.append({"node": r2m, "rot_speed": -0.16, "bob_y": -2.4, "phase": 2.2})

	var ast_m := SphereMesh.new()
	ast_m.radius = 0.72
	ast_m.height = 1.15
	ast_m.radial_segments = 8
	ast_m.rings = 5
	for i in range(14):
		var ang := float(i) * TAU / 14.0
		var rad := half_span + 4.8 + float(i % 3) * 2.2
		var ay := -2.2 + float(i % 4) * 1.1
		var am := _add_mesh(self, ast_m, ast_mat, Vector3(cos(ang) * rad, ay, sin(ang) * rad), Vector3(i * 25, i * 40, 0), Vector3.ONE * (0.75 + float(i % 3) * 0.38))
		_floaters.append({"node": am, "base_y": ay, "phase": float(i) * 0.85, "amp": 0.28, "speed": 0.85})

	_spawn_drifting_leaves(Color(0.36, 0.88, 1.0), Color(0.84, 0.44, 1.0), 24, half_span)

# --- REAL-TIME CONTINUOUS ANIMATION LOOP ---

func _process(delta: float) -> void:
	_time += delta

	for fl in _floaters:
		var n: Node3D = fl["node"]
		n.position.y = float(fl["base_y"]) + sin(_time * float(fl["speed"]) + float(fl["phase"])) * float(fl["amp"])

	for fm in _flames:
		var n: Node3D = fm["node"]
		var ph: float = float(fm["phase"])
		n.scale = Vector3(1.0 + 0.14 * sin(_time * 10.0 + ph), 1.0 + 0.22 * cos(_time * 13.0 + ph), 1.0 + 0.14 * sin(_time * 10.0 + ph))

	for mp in _mist_puffs:
		var n: Node3D = mp["node"]
		var u := fmod(_time * float(mp["speed"]) + float(mp["phase"]), 1.0)
		var bp: Vector3 = mp["base_pos"]
		n.position = bp + Vector3(sin(u * TAU + float(mp["phase"])) * 0.24, u * float(mp["rise"]), u * 0.30)
		var s := 0.48 + sin(u * PI) * 0.98
		n.scale = Vector3.ONE * s

	for cl in _clouds:
		var n: Node3D = cl["node"]
		n.position.x += float(cl["speed"]) * delta
		var w: float = float(cl["wrap"])
		if n.position.x > w:
			n.position.x = -w
		n.position.y = float(cl["base_y"]) + sin(_time * 0.55 + float(cl["phase"])) * 0.22

	for tr in _traffic:
		var n: Node3D = tr["node"]
		n.position.x += float(tr["dir"]) * float(tr["speed"]) * delta
		var w: float = float(tr["wrap"])
		if n.position.x > w:
			n.position.x = -w
		elif n.position.x < -w:
			n.position.x = w

	for ob in _orbiters:
		var n: Node3D = ob["node"]
		n.rotation.y += float(ob["rot_speed"]) * delta
		n.position.y = float(ob["bob_y"]) + sin(_time * 0.9 + float(ob["phase"])) * 0.14

	for lf in _leaves:
		var n: Node3D = lf["node"]
		var ph: float = float(lf["phase"])
		var spd: float = float(lf["speed"])
		n.position.x = float(lf["base_x"]) + sin(_time * spd + ph) * 1.55
		n.position.y = float(lf["base_y"]) + cos(_time * spd * 0.72 + ph) * 0.65
		n.position.z = float(lf["base_z"]) + sin(_time * spd * 0.54 + ph * 1.3) * 1.15
		n.rotation_degrees = Vector3(_time * 42.0 + ph * 50.0, _time * 58.0, sin(_time * 2.4 + ph) * 35.0)
