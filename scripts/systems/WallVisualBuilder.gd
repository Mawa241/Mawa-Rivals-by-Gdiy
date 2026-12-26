extends RefCounted
class_name WallVisualBuilder

# ==============================================================================
# MAWA RIVALS — MODULAR ARENA-THEMED 3D WALL BUILDER (DA SHEETS 1 & 2)
# Builds authentic, diorama-grade 3D walls matching each of the 8 arenas:
#   ciel_eternel      -> Mur Royal (Ashlar Stone + Team Royal Crown Banners)
#   mont_volcanique   -> Mur Magma (Craggy Volcanic Basalt + Glowing Lava Veins)
#   neo_metropolis    -> Mur Cyber (Armored Titanium Panel + Neon Circuit Traces)
#   royaume_glace     -> Mur Glace (Faceted Sapphire Ice + Thick Sculpted Snow Cap)
#   jungle_royale     -> Mur Jungle (Framed Timber Planks + Lush 3D Tropical Fronds)
#   arene_galactique  -> Mur Force (Hexagonal Plasma Forcefield + Emitter Pillars)
#   la_concorde       -> Mur Marbre (Honed Carrara Veined Marble + Presidential Crest)
#   sanctuaire_sakura -> Mur Bambou & Fleuri (3D Bamboo Stalks + Leaves + Sakura)
#   [Power]           -> Mur Laser (Twin Metal Emitter Posts + 4 LEDs + 5 Laser Beams)
# ==============================================================================

const WALL_PBR_SHADER: Shader = preload("res://shaders/wall_theme_pbr.gdshader")
const WALL_FORCE_SHADER: Shader = preload("res://shaders/wall_force_energy.gdshader")
const ACCESSORY_PBR_SHADER: Shader = preload("res://shaders/accessory_pbr.gdshader")

static var _mesh_cache: Dictionary = {}

static func get_wall_style_for_arena(arena_id: String) -> String:
	var aid := ArenaCatalog.normalize_arena_id(arena_id)
	match aid:
		"ciel_eternel":
			return "royal"
		"mont_volcanique":
			return "magma"
		"neo_metropolis":
			return "cyber"
		"royaume_glace":
			return "ice"
		"jungle_royale":
			return "jungle"
		"arene_galactique":
			return "force"
		"la_concorde":
			return "marble"
		"sanctuaire_sakura":
			return "bamboo"
		"machu_picchu":
			return "stone_moss"
		"pyramides_gizeh":
			return "antique_gold"
		"grande_muraille":
			return "brick_fortress"
		"taj_mahal":
			return "marble_taj"
		"paris_eiffel":
			return "metal_eiffel"
		"colisee_rome":
			return "roman_travertine"
		"canyon_petra":
			return "desert_petra"
		"cite_steampunk":
			return "steampunk_vent"
		"observatoire_celeste":
			return "crystal_astral"
		_:
			return "royal"

static func _get_beveled_box(sz: Vector3, bevel: float = 0.036) -> ArrayMesh:
	var key := "bb_%.3f_%.3f_%.3f_%.3f" % [sz.x, sz.y, sz.z, bevel]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hx := sz.x * 0.5
	var hy := sz.y * 0.5
	var hz := sz.z * 0.5
	var bx := minf(bevel, hx * 0.35)
	var by := minf(bevel, hy * 0.42)
	var bz := minf(bevel, hz * 0.35)

	var top_in: Array[Vector3] = [
		Vector3(-(hx - bx), hy, -(hz - bz)),
		Vector3((hx - bx), hy, -(hz - bz)),
		Vector3((hx - bx), hy, (hz - bz)),
		Vector3(-(hx - bx), hy, (hz - bz)),
	]
	var top_out: Array[Vector3] = [
		Vector3(-hx, hy - by, -hz),
		Vector3(hx, hy - by, -hz),
		Vector3(hx, hy - by, hz),
		Vector3(-hx, hy - by, hz),
	]
	var bot_out: Array[Vector3] = [
		Vector3(-hx, -hy, -hz),
		Vector3(hx, -hy, -hz),
		Vector3(hx, -hy, hz),
		Vector3(-hx, -hy, hz),
	]

	st.add_vertex(top_in[0]); st.add_vertex(top_in[1]); st.add_vertex(top_in[2])
	st.add_vertex(top_in[0]); st.add_vertex(top_in[2]); st.add_vertex(top_in[3])
	for i in range(4):
		var n := (i + 1) % 4
		st.add_vertex(top_in[i]); st.add_vertex(top_out[i]); st.add_vertex(top_out[n])
		st.add_vertex(top_in[i]); st.add_vertex(top_out[n]); st.add_vertex(top_in[n])
		st.add_vertex(top_out[i]); st.add_vertex(bot_out[i]); st.add_vertex(bot_out[n])
		st.add_vertex(top_out[i]); st.add_vertex(bot_out[n]); st.add_vertex(top_out[n])
	st.generate_normals()
	var m := st.commit()
	_mesh_cache[key] = m
	return m

static func _make_wall_shader_mat(style_idx: int, col_a: Color, col_b: Color, acc: Color, rough: float = 0.76, metal: float = 0.0, emit: float = 0.0, seed_v: float = 0.0) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = WALL_PBR_SHADER
	sm.set_shader_parameter("wall_style", style_idx)
	sm.set_shader_parameter("primary_color", col_a)
	sm.set_shader_parameter("secondary_color", col_b)
	sm.set_shader_parameter("accent_color", acc)
	sm.set_shader_parameter("base_roughness", rough)
	sm.set_shader_parameter("metallic_val", metal)
	sm.set_shader_parameter("emit_power", emit)
	sm.set_shader_parameter("seed_offset", seed_v)
	return sm

static func _make_matte_mat(col: Color, rough: float = 0.78, metal: float = 0.0, emit_col: Color = Color(0, 0, 0, 0), emit_e: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	if emit_e > 0.001:
		m.emission_enabled = true
		m.emission = emit_col
		m.emission_energy_multiplier = emit_e
	return m

static func _make_bronze_mat(albedo: Color = Color(0.78, 0.60, 0.24), rough: float = 0.44, metal: float = 0.68) -> ShaderMaterial:
	var bm := ShaderMaterial.new()
	bm.shader = ACCESSORY_PBR_SHADER
	bm.set_shader_parameter("albedo_color", albedo)
	bm.set_shader_parameter("material_class", 4)
	bm.set_shader_parameter("pattern_scale", 115.0)
	bm.set_shader_parameter("relief_strength", 0.03)
	bm.set_shader_parameter("roughness_val", rough)
	bm.set_shader_parameter("metallic_val", metal)
	bm.set_shader_parameter("emission_strength", 0.0)
	return bm

static func _add_mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE, cast_sh: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func _add_plinth_with_owner_trim(root: Node3D, wall_len: float, plinth_col: Color, owner_col: Color, include_owner_trim: bool = true) -> void:
	var plinth_mat := _make_matte_mat(plinth_col, 0.80, 0.05)
	_add_mesh(root, _get_beveled_box(Vector3(wall_len + 0.06, 0.085, 0.27), 0.022), plinth_mat, Vector3(0.0, -0.288, 0.0), Vector3.ZERO, Vector3.ONE, true)
	if include_owner_trim:
		# Clean recessed matte team-colored ownership stripe on front & back of the plinth
		var trim_col := owner_col.lerp(Color(0.50, 0.48, 0.46), 0.14)
		var trim_mat := _make_matte_mat(trim_col, 0.56, 0.12)
		_add_mesh(root, _get_beveled_box(Vector3(wall_len - 0.18, 0.028, 0.284), 0.008), trim_mat, Vector3(0.0, -0.292, 0.0), Vector3.ZERO, Vector3.ONE, false)

# ==============================================================================
# PUBLIC ENTRYPOINT: BUILD ARENA-THEMED 3D WALL
# ==============================================================================
static func build_themed_wall(arena_id: String, wall_len: float, horizontal: bool, owner_col: Color, owner_accent: Color, seed_v: float = 0.0) -> Node3D:
	var root := Node3D.new()
	root.rotation_degrees.y = 0.0 if horizontal else 90.0
	var style := get_wall_style_for_arena(arena_id)
	match style:
		"royal":
			_build_mur_royal(root, wall_len, owner_col, seed_v)
		"magma":
			_build_mur_magma(root, wall_len, owner_col, seed_v)
		"cyber":
			_build_mur_cyber(root, wall_len, owner_col, owner_accent, seed_v)
		"ice":
			_build_mur_glace(root, wall_len, owner_col, seed_v)
		"jungle":
			_build_mur_jungle(root, wall_len, owner_col, seed_v)
		"force":
			_build_mur_force(root, wall_len, owner_col, owner_accent)
		"marble":
			_build_mur_marbre(root, wall_len, owner_col, seed_v)
		"bamboo":
			_build_mur_bambou_sakura(root, wall_len, owner_col, seed_v)
		"stone_moss":
			_build_mur_pierre(root, wall_len, owner_col, seed_v)
		"antique_gold":
			_build_mur_antique(root, wall_len, owner_col, seed_v, false)
		"desert_petra":
			_build_mur_antique(root, wall_len, owner_col, seed_v, true)
		"brick_fortress":
			_build_mur_brique(root, wall_len, owner_col, seed_v)
		"marble_taj":
			_build_mur_marbre_taj(root, wall_len, owner_col, seed_v)
		"metal_eiffel":
			_build_mur_metal_eiffel(root, wall_len, owner_col, seed_v)
		"roman_travertine":
			_build_mur_romain(root, wall_len, owner_col, seed_v)
		"steampunk_vent":
			_build_mur_steampunk(root, wall_len, owner_col, seed_v)
		"crystal_astral":
			_build_mur_cristal(root, wall_len, owner_col, owner_accent, seed_v)
		_:
			_build_mur_royal(root, wall_len, owner_col, seed_v)
	return root

# ==============================================================================
# PUBLIC ENTRYPOINT: BUILD MUR LASER POWER WALL (SHEET 1 ROW 1 COL 5)
# Twin Armored Metal Emitter Posts + 4 Glowing LED Nodes + 5 Crisp Laser Beams!
# ==============================================================================
static func build_laser_wall(wall_len: float, horizontal: bool, owner_col: Color) -> Node3D:
	var root := Node3D.new()
	root.rotation_degrees.y = 0.0 if horizontal else 90.0

	var steel_mat := _make_matte_mat(Color(0.20, 0.22, 0.28), 0.44, 0.62)
	var steel_dark := _make_matte_mat(Color(0.12, 0.13, 0.18), 0.56, 0.55)
	var laser_col := Color(1.0, 0.14, 0.34).lerp(owner_col, 0.28)

	# Heavy beveled dark-steel plinth
	_add_mesh(root, _get_beveled_box(Vector3(wall_len + 0.06, 0.085, 0.27), 0.022), steel_dark, Vector3(0.0, -0.288, 0.0))

	# Twin beveled armored industrial emitter posts with 4 glowing circular LEDs on each post (front & back!)
	var post_x := wall_len * 0.47
	var post_m := _get_beveled_box(Vector3(0.18, 0.64, 0.21), 0.028)
	var cap_m := _get_beveled_box(Vector3(0.22, 0.065, 0.24), 0.018)
	var led_m := SphereMesh.new()
	led_m.radius = 0.036
	led_m.height = 0.072
	led_m.radial_segments = 10
	led_m.rings = 6

	var led_mat := StandardMaterial3D.new()
	led_mat.albedo_color = laser_col.lightened(0.32)
	led_mat.emission_enabled = true
	led_mat.emission = laser_col
	led_mat.emission_energy_multiplier = 1.42
	led_mat.roughness = 0.22

	for sx in [-1.0, 1.0]:
		var px := float(sx) * post_x
		_add_mesh(root, post_m, steel_mat, Vector3(px, 0.02, 0.0))
		_add_mesh(root, cap_m, steel_dark, Vector3(px, 0.34, 0.0))
		for ly in [-0.18, -0.055, 0.07, 0.195]:
			for sz in [-1.0, 1.0]:
				_add_mesh(root, led_m, led_mat, Vector3(px, float(ly), float(sz) * 0.105), Vector3.ZERO, Vector3.ONE, false)

	# 5 Crisp Horizontal Laser Energy Beams (exact Sheet 1 Mur Laser look — zero blinding bloom!)
	var beam_len := wall_len - 0.18
	var core_cyl := CylinderMesh.new()
	core_cyl.top_radius = 0.016
	core_cyl.bottom_radius = 0.016
	core_cyl.height = beam_len
	core_cyl.radial_segments = 10

	var halo_cyl := CylinderMesh.new()
	halo_cyl.top_radius = 0.034
	halo_cyl.bottom_radius = 0.034
	halo_cyl.height = beam_len
	halo_cyl.radial_segments = 10

	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.albedo_color = Color(1.0, 0.94, 0.96).lerp(laser_col.lightened(0.45), 0.35)

	var halo_mat := StandardMaterial3D.new()
	halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_mat.albedo_color = Color(laser_col.r * 1.18, laser_col.g * 1.18, laser_col.b * 1.18, 0.46)

	for by in [-0.19, -0.095, 0.0, 0.095, 0.19]:
		_add_mesh(root, core_cyl, core_mat, Vector3(0.0, float(by), 0.0), Vector3(0.0, 0.0, 90.0), Vector3.ONE, false)
		_add_mesh(root, halo_cyl, halo_mat, Vector3(0.0, float(by), 0.0), Vector3(0.0, 0.0, 90.0), Vector3.ONE, false)

	# Subtle translucent laser field haze between beams
	var veil_m := BoxMesh.new()
	veil_m.size = Vector3(beam_len, 0.44, 0.03)
	var veil_mat := StandardMaterial3D.new()
	veil_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	veil_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	veil_mat.albedo_color = Color(laser_col.r, laser_col.g, laser_col.b, 0.18)
	_add_mesh(root, veil_m, veil_mat, Vector3(0.0, 0.0, 0.0), Vector3.ZERO, Vector3.ONE, false)

	return root

# ==============================================================================
# 1. CIEL ÉTERNEL — MUR ROYAL (Ashlar Castle Stone + Team Royal Crown Banners)
# ==============================================================================
static func _build_mur_royal(root: Node3D, wall_len: float, owner_col: Color, seed_v: float) -> void:
	_add_plinth_with_owner_trim(root, wall_len, Color(0.32, 0.30, 0.29), owner_col, false)

	var stone_mat := _make_wall_shader_mat(0, Color(0.75, 0.72, 0.67), Color(0.38, 0.36, 0.34), Color(0.88, 0.72, 0.30), 0.78, 0.0, 0.0, seed_v)
	var cap_mat := _make_matte_mat(Color(0.82, 0.79, 0.73), 0.74, 0.0)
	_add_mesh(root, _get_beveled_box(Vector3(wall_len - 0.02, 0.56, 0.20), 0.028), stone_mat, Vector3(0.0, 0.02, 0.0))
	_add_mesh(root, _get_beveled_box(Vector3(wall_len + 0.03, 0.055, 0.23), 0.018), cap_mat, Vector3(0.0, 0.315, 0.0))

	# Dual Royal Pennant Banners in owner's rich velvet color + gold trim & miniature golden crowns (Sheet 2 Mur Royal!)
	var banner_col := owner_col.lerp(Color(0.45, 0.42, 0.40), 0.14)
	var banner_mat := _make_matte_mat(banner_col, 0.82, 0.0)
	var gold_mat := _make_bronze_mat(Color(0.92, 0.74, 0.24), 0.36, 0.76)

	var body_m := _get_beveled_box(Vector3(0.34, 0.34, 0.028), 0.008)
	var tip_m := PrismMesh.new()
	tip_m.size = Vector3(0.34, 0.14, 0.028)
	var rod_m := _get_beveled_box(Vector3(0.40, 0.040, 0.044), 0.010)
	var crown_base_m := _get_beveled_box(Vector3(0.14, 0.055, 0.022), 0.006)
	var crown_pt_m := PrismMesh.new()
	crown_pt_m.size = Vector3(0.044, 0.055, 0.022)

	for bx in [-0.48, 0.48]:
		for sz in [-1.0, 1.0]:
			var z_off := float(sz) * 0.108
			_add_mesh(root, rod_m, gold_mat, Vector3(float(bx), 0.26, z_off), Vector3.ZERO, Vector3.ONE, false)
			_add_mesh(root, body_m, banner_mat, Vector3(float(bx), 0.08, z_off), Vector3.ZERO, Vector3.ONE, false)
			_add_mesh(root, tip_m, banner_mat, Vector3(float(bx), -0.155, z_off), Vector3(0.0, 0.0, 180.0), Vector3.ONE, false)
			# Golden crown crest centered on each royal pennant
			var cz := z_off + float(sz) * 0.015
			_add_mesh(root, crown_base_m, gold_mat, Vector3(float(bx), 0.05, cz), Vector3.ZERO, Vector3.ONE, false)
			for cx in [-0.046, 0.0, 0.046]:
				_add_mesh(root, crown_pt_m, gold_mat, Vector3(float(bx) + float(cx), 0.098, cz), Vector3.ZERO, Vector3.ONE, false)

# ==============================================================================
# 2. MONT VOLCANIQUE — MUR MAGMA / LAVE (Craggy Volcanic Rock + Glowing Magma Cracks)
# ==============================================================================
static func _build_mur_magma(root: Node3D, wall_len: float, owner_col: Color, seed_v: float) -> void:
	_add_plinth_with_owner_trim(root, wall_len, Color(0.15, 0.13, 0.15), owner_col, true)

	var magma_mat := _make_wall_shader_mat(1, Color(0.21, 0.17, 0.20), Color(0.10, 0.08, 0.11), Color(1.0, 0.44, 0.06), 0.86, 0.0, 0.92, seed_v)
	_add_mesh(root, _get_beveled_box(Vector3(wall_len - 0.04, 0.52, 0.21), 0.044), magma_mat, Vector3(0.0, 0.005, 0.0))

	# Sculpted irregular dark basalt crags breaking the top & front silhouettes (exact Sheet 1 Mur Magma!)
	var crag_specs := [
		[Vector3(-0.74, 0.24, 0.01), Vector3(0.46, 0.22, 0.22), Vector3(4.0, 6.0, -7.0)],
		[Vector3(-0.24, 0.27, -0.01), Vector3(0.50, 0.24, 0.23), Vector3(-5.0, -4.0, 5.0)],
		[Vector3(0.30, 0.25, 0.02), Vector3(0.48, 0.22, 0.22), Vector3(3.0, 5.0, -5.0)],
		[Vector3(0.76, 0.23, -0.01), Vector3(0.44, 0.21, 0.21), Vector3(-4.0, -6.0, 8.0)],
		[Vector3(-0.46, -0.06, 0.0), Vector3(0.44, 0.28, 0.24), Vector3(0.0, 4.0, 3.0)],
		[Vector3(0.44, -0.05, 0.0), Vector3(0.46, 0.28, 0.24), Vector3(0.0, -4.0, -3.0)],
	]
	for cs in crag_specs:
		_add_mesh(root, _get_beveled_box(cs[1], 0.048), magma_mat, cs[0], cs[2])

# ==============================================================================
# 3. NEO-METROPOLIS — MUR CYBER / FUTURISTE (Armored Titanium + Neon Circuit Traces)
# ==============================================================================
static func _build_mur_cyber(root: Node3D, wall_len: float, owner_col: Color, owner_accent: Color, seed_v: float) -> void:
	_add_plinth_with_owner_trim(root, wall_len, Color(0.14, 0.16, 0.22), owner_col, true)

	var neon_acc := Color(0.16, 0.84, 1.0).lerp(Color(0.76, 0.26, 1.0), 0.45).lerp(owner_accent, 0.25)
	var cyber_mat := _make_wall_shader_mat(2, Color(0.16, 0.18, 0.27), Color(0.09, 0.10, 0.17), neon_acc, 0.48, 0.42, 0.95, seed_v)
	var frame_mat := _make_matte_mat(Color(0.26, 0.30, 0.39), 0.44, 0.58)
	var rivet_mat := _make_matte_mat(Color(0.62, 0.68, 0.78), 0.34, 0.75)
	var top_glow_mat := _make_matte_mat(neon_acc, 0.28, 0.12, neon_acc, 0.95)

	_add_mesh(root, _get_beveled_box(Vector3(wall_len - 0.14, 0.56, 0.19), 0.024), cyber_mat, Vector3(0.0, 0.02, 0.0))

	# Heavy chamfered armored side pillars + top/bottom titanium frame rails + corner bolts (Sheet 1 Mur Futuriste / Cyber)
	var side_m := _get_beveled_box(Vector3(0.15, 0.60, 0.23), 0.026)
	var bolt_m := CylinderMesh.new()
	bolt_m.top_radius = 0.026
	bolt_m.bottom_radius = 0.026
	bolt_m.height = 0.245
	bolt_m.radial_segments = 10

	for sx in [-1.0, 1.0]:
		var px := float(sx) * (wall_len * 0.475)
		_add_mesh(root, side_m, frame_mat, Vector3(px, 0.03, 0.0))
		for by in [-0.17, 0.21]:
			_add_mesh(root, bolt_m, rivet_mat, Vector3(px, float(by), 0.0), Vector3(90.0, 0.0, 0.0), Vector3.ONE, false)

	_add_mesh(root, _get_beveled_box(Vector3(wall_len + 0.02, 0.055, 0.23), 0.016), frame_mat, Vector3(0.0, 0.315, 0.0))
	_add_mesh(root, _get_beveled_box(Vector3(wall_len - 0.24, 0.022, 0.06), 0.008), top_glow_mat, Vector3(0.0, 0.342, 0.0), Vector3.ZERO, Vector3.ONE, false)

# ==============================================================================
# 4. ROYAUME GLACÉ — MUR GLACE (Faceted Sapphire Ice + Thick Sculpted Snow Cap)
# ==============================================================================
static func _build_mur_glace(root: Node3D, wall_len: float, owner_col: Color, seed_v: float) -> void:
	_add_plinth_with_owner_trim(root, wall_len, Color(0.46, 0.54, 0.64), owner_col, true)

	var ice_mat := _make_wall_shader_mat(3, Color(0.20, 0.60, 0.92), Color(0.76, 0.93, 1.0), Color(0.86, 0.97, 1.0), 0.38, 0.04, 0.08, seed_v)
	var snow_mat := _make_matte_mat(Color(0.93, 0.96, 0.99), 0.88, 0.0)

	_add_mesh(root, _get_beveled_box(Vector3(wall_len - 0.04, 0.52, 0.20), 0.034), ice_mat, Vector3(0.0, 0.0, 0.0))

	# Subtle faceted crystal ribs across the glacial wall
	for rx in [-0.58, 0.0, 0.58]:
		_add_mesh(root, _get_beveled_box(Vector3(0.32, 0.44, 0.23), 0.045), ice_mat, Vector3(float(rx), -0.02, 0.0), Vector3(0.0, 0.0, 4.0 if rx < 0.0 else -4.0))

	# Signature Sheet 1 Thick Sculpted Matte White Snowdrift Blanket crowning the top edge + base snow drifts!
	var snow_puff := SphereMesh.new()
	snow_puff.radius = 0.20
	snow_puff.height = 0.24
	snow_puff.radial_segments = 14
	snow_puff.rings = 8
	var top_puffs := [
		[Vector3(-0.82, 0.275, 0.0), Vector3(1.18, 0.72, 0.72)],
		[Vector3(-0.42, 0.295, 0.01), Vector3(1.35, 0.82, 0.78)],
		[Vector3(0.02, 0.280, -0.01), Vector3(1.32, 0.74, 0.74)],
		[Vector3(0.45, 0.298, 0.01), Vector3(1.36, 0.84, 0.78)],
		[Vector3(0.83, 0.270, 0.0), Vector3(1.16, 0.70, 0.72)],
	]
	for tp in top_puffs:
		_add_mesh(root, snow_puff, snow_mat, tp[0], Vector3.ZERO, tp[1])

	# Soft overhanging snow drips on front/back + base snow mounds
	for dx in [-0.62, 0.14, 0.70]:
		for sz in [-1.0, 1.0]:
			_add_mesh(root, snow_puff, snow_mat, Vector3(float(dx), 0.21, float(sz) * 0.085), Vector3.ZERO, Vector3(0.62, 0.74, 0.42), false)
	for bx in [-0.72, 0.66]:
		_add_mesh(root, snow_puff, snow_mat, Vector3(float(bx), -0.22, 0.0), Vector3.ZERO, Vector3(1.05, 0.45, 0.82), false)

# ==============================================================================
# 5. JUNGLE ROYALE — MUR JUNGLE (Framed Vertical Wood Planks + 3D Tropical Fronds)
# ==============================================================================
static func _build_mur_jungle(root: Node3D, wall_len: float, owner_col: Color, seed_v: float) -> void:
	_add_plinth_with_owner_trim(root, wall_len, Color(0.30, 0.34, 0.24), owner_col, true)

	var plank_mat := _make_wall_shader_mat(4, Color(0.78, 0.52, 0.23), Color(0.48, 0.29, 0.12), Color(0.26, 0.62, 0.20), 0.78, 0.0, 0.0, seed_v)
	var beam_mat := _make_matte_mat(Color(0.56, 0.34, 0.14), 0.80, 0.0)
	var leaf_dark := _make_matte_mat(Color(0.18, 0.58, 0.16), 0.74, 0.0)
	var leaf_bright := _make_matte_mat(Color(0.32, 0.74, 0.22), 0.72, 0.0)

	_add_mesh(root, _get_beveled_box(Vector3(wall_len - 0.16, 0.54, 0.16), 0.020), plank_mat, Vector3(0.0, 0.015, 0.0))

	# Heavy rustic timber frame (top beam, bottom beam, side corner posts)
	_add_mesh(root, _get_beveled_box(Vector3(wall_len + 0.02, 0.075, 0.22), 0.020), beam_mat, Vector3(0.0, 0.30, 0.0))
	for sx in [-1.0, 1.0]:
		_add_mesh(root, _get_beveled_box(Vector3(0.14, 0.60, 0.22), 0.024), beam_mat, Vector3(float(sx) * (wall_len * 0.47), 0.03, 0.0))

	# Signature Sheet 1 Sculpted 3D Tropical Jungle Palm/Fern Fronds draping top & corners!
	var frond_m := _get_beveled_box(Vector3(0.34, 0.028, 0.13), 0.012)
	var clusters := [
		[Vector3(-0.74, 0.30, 0.0), -1.0],
		[Vector3(0.68, 0.28, 0.0), 1.0],
		[Vector3(-0.56, -0.10, 0.0), -1.0],
		[Vector3(0.62, -0.06, 0.0), 1.0],
	]
	for cl in clusters:
		var cpos: Vector3 = cl[0]
		var side_s: float = float(cl[1])
		for sz in [-1.0, 1.0]:
			for fi in range(4):
				var ang_z := (float(fi) - 1.5) * 26.0 * side_s
				var mat_l := leaf_bright if fi % 2 == 0 else leaf_dark
				var off := Vector3(side_s * 0.06 * float(fi % 2), 0.03 * float(fi % 2), float(sz) * 0.125)
				_add_mesh(root, frond_m, mat_l, cpos + off, Vector3(float(sz) * 22.0, float(sz) * 14.0 * side_s, ang_z), Vector3(1.0, 1.0, 0.92), false)

# ==============================================================================
# 6. ARÈNE GALACTIQUE — MUR FORCE / ÉNERGIE (Glowing Hexagonal Forcefield Shield!)
# ==============================================================================
static func _build_mur_force(root: Node3D, wall_len: float, owner_col: Color, owner_accent: Color) -> void:
	var base_mat := _make_matte_mat(Color(0.14, 0.17, 0.25), 0.46, 0.62)
	var cap_col := Color(0.12, 0.74, 1.0).lerp(owner_accent, 0.20)
	var cap_mat := _make_matte_mat(cap_col, 0.28, 0.18, cap_col, 1.05)

	_add_plinth_with_owner_trim(root, wall_len, Color(0.14, 0.16, 0.24), owner_col, true)

	# Sleek armored emitter end-pillars flanking the hexagonal plasma shield (Sheet 1 Mur Force!)
	var post_m := _get_beveled_box(Vector3(0.14, 0.60, 0.18), 0.026)
	var strip_m := _get_beveled_box(Vector3(0.045, 0.56, 0.20), 0.012)
	for sx in [-1.0, 1.0]:
		var px := float(sx) * (wall_len * 0.475)
		_add_mesh(root, post_m, base_mat, Vector3(px, 0.03, 0.0))
		_add_mesh(root, strip_m, cap_mat, Vector3(px - float(sx) * 0.055, 0.03, 0.0), Vector3.ZERO, Vector3.ONE, false)

	# Top glowing energy bridge rail
	_add_mesh(root, _get_beveled_box(Vector3(wall_len - 0.12, 0.036, 0.095), 0.012), cap_mat, Vector3(0.0, 0.315, 0.0), Vector3.ZERO, Vector3.ONE, false)

	# Translucent Hexagonal Energy Barrier Sheet
	var shield_mat := ShaderMaterial.new()
	shield_mat.shader = WALL_FORCE_SHADER
	shield_mat.set_shader_parameter("energy_color", cap_col)
	shield_mat.set_shader_parameter("core_tint", cap_col.lightened(0.45))
	shield_mat.set_shader_parameter("panel_half_size", Vector2((wall_len - 0.18) * 0.5, 0.27))

	var shield_m := BoxMesh.new()
	shield_m.size = Vector3(wall_len - 0.18, 0.54, 0.075)
	_add_mesh(root, shield_m, shield_mat, Vector3(0.0, 0.025, 0.0), Vector3.ZERO, Vector3.ONE, false)

# ==============================================================================
# 7. LA CONCORDE — MUR MARBRE (Honed Presidential Carrara Marble + Bronze Crest)
# ==============================================================================
static func _build_mur_marbre(root: Node3D, wall_len: float, owner_col: Color, seed_v: float) -> void:
	_add_plinth_with_owner_trim(root, wall_len, Color(0.24, 0.25, 0.28), owner_col, true)

	var marble_mat := _make_wall_shader_mat(6, Color(0.90, 0.89, 0.86), Color(0.46, 0.45, 0.44), Color(0.84, 0.68, 0.30), 0.60, 0.0, 0.0, seed_v)
	var bronze_mat := _make_bronze_mat(Color(0.80, 0.62, 0.26), 0.42, 0.72)

	# Monolithic honed Carrara marble slab with crisp chamfer bevel (exact Sheet 1 Mur Marbre!)
	_add_mesh(root, _get_beveled_box(Vector3(wall_len - 0.02, 0.58, 0.21), 0.032), marble_mat, Vector3(0.0, 0.03, 0.0))

	# Subtle antique-bronze plinth collar & small central presidential crest bar on top edge
	_add_mesh(root, _get_beveled_box(Vector3(wall_len + 0.01, 0.024, 0.23), 0.008), bronze_mat, Vector3(0.0, -0.245, 0.0), Vector3.ZERO, Vector3.ONE, false)
	_add_mesh(root, _get_beveled_box(Vector3(0.32, 0.045, 0.225), 0.012), bronze_mat, Vector3(0.0, 0.32, 0.0), Vector3.ZERO, Vector3.ONE, false)

# ==============================================================================
# 8. SANCTUAIRE SAKURA — MUR BAMBOU & FLEURI (3D Bamboo Stalks + Leaves + Sakura)
# ==============================================================================
static func _build_mur_bambou_sakura(root: Node3D, wall_len: float, owner_col: Color, seed_v: float) -> void:
	_add_plinth_with_owner_trim(root, wall_len, Color(0.34, 0.32, 0.31), owner_col, true)

	var bam_a := _make_wall_shader_mat(7, Color(0.76, 0.64, 0.28), Color(0.46, 0.38, 0.14), Color(0.34, 0.56, 0.20), 0.64, 0.0, 0.0, seed_v)
	var bam_b := _make_wall_shader_mat(7, Color(0.68, 0.58, 0.24), Color(0.42, 0.35, 0.12), Color(0.34, 0.56, 0.20), 0.66, 0.0, 0.0, seed_v + 2.3)
	var cord_mat := _make_matte_mat(Color(0.36, 0.17, 0.12), 0.78, 0.0)
	var leaf_mat := _make_matte_mat(Color(0.24, 0.56, 0.18), 0.74, 0.0)
	var sakura_mat := _make_matte_mat(Color(0.98, 0.68, 0.80), 0.70, 0.0)

	# 11 Real 3D Vertical Bamboo Culms packed tight across the 2-tile span (Sheet 2 Mur Bambou!)
	var stalk_count := 11
	var step_x := (wall_len - 0.20) / float(stalk_count - 1)
	var base_stalk_m := CylinderMesh.new()
	base_stalk_m.top_radius = 0.088
	base_stalk_m.bottom_radius = 0.094
	base_stalk_m.height = 0.58
	base_stalk_m.radial_segments = 12

	var ring_m := TorusMesh.new()
	ring_m.inner_radius = 0.072
	ring_m.outer_radius = 0.098
	ring_m.rings = 12
	ring_m.ring_segments = 6

	for i in range(stalk_count):
		var sx := -0.5 * (wall_len - 0.20) + float(i) * step_x
		var h_var := 0.94 + 0.13 * absf(sin(float(i) * 1.9 + seed_v * 3.1))
		var mat_s := bam_a if i % 2 == 0 else bam_b
		var sy := -0.245 + (0.29 * h_var)
		_add_mesh(root, base_stalk_m, mat_s, Vector3(sx, sy, 0.0), Vector3.ZERO, Vector3(1.0, h_var, 1.0))
		for ny in [-0.08, 0.12]:
			_add_mesh(root, ring_m, cord_mat, Vector3(sx, float(ny), 0.0), Vector3.ZERO, Vector3(1.0, 0.42, 1.0), false)

	# Twin horizontal lacquered-redwood binding rails tying the bamboo fence together
	var rail_m := _get_beveled_box(Vector3(wall_len - 0.02, 0.052, 0.21), 0.016)
	_add_mesh(root, rail_m, cord_mat, Vector3(0.0, -0.14, 0.0))
	_add_mesh(root, rail_m, cord_mat, Vector3(0.0, 0.16, 0.0))

	# Lush bamboo leaves & delicate pink sakura blossoms along base & upper edges (Mur Bambou + Mur Fleuri!)
	var leaf_m := _get_beveled_box(Vector3(0.22, 0.024, 0.085), 0.010)
	var blossom_m := SphereMesh.new()
	blossom_m.radius = 0.068
	blossom_m.height = 0.072
	blossom_m.radial_segments = 10
	blossom_m.rings = 6

	for lpos in [Vector3(-0.72, -0.18, 0.0), Vector3(0.08, -0.18, 0.0), Vector3(0.68, 0.22, 0.0)]:
		for sz in [-1.0, 1.0]:
			var zf := float(sz) * 0.118
			_add_mesh(root, leaf_m, leaf_mat, lpos + Vector3(-0.07, 0.02, zf), Vector3(float(sz) * 18.0, 0.0, 26.0), Vector3.ONE, false)
			_add_mesh(root, leaf_m, leaf_mat, lpos + Vector3(0.08, 0.01, zf), Vector3(float(sz) * 18.0, 0.0, -24.0), Vector3.ONE, false)
			_add_mesh(root, blossom_m, sakura_mat, lpos + Vector3(0.0, 0.04, zf + float(sz) * 0.012), Vector3.ZERO, Vector3.ONE, false)

# ==============================================================================
# 9. MACHU PICCHU — MUR PIERRE (Sheet 1: Stacked Ancient Temple Stones + Moss)
# ==============================================================================
static func _build_mur_pierre(root: Node3D, wall_len: float, owner_col: Color, seed_v: float) -> void:
	_add_plinth_with_owner_trim(root, wall_len, Color(0.32, 0.31, 0.27), owner_col, true)
	var stone_mat := _make_wall_shader_mat(8, Color(0.58, 0.56, 0.49), Color(0.24, 0.23, 0.20), Color(0.28, 0.54, 0.20), 0.82, 0.0, 0.0, seed_v)
	var moss_mat := _make_matte_mat(Color(0.24, 0.52, 0.18), 0.84, 0.0)
	_add_mesh(root, _get_beveled_box(Vector3(wall_len - 0.02, 0.55, 0.22), 0.036), stone_mat, Vector3(0.0, 0.02, 0.0))
	# Sculpted irregular projecting stone courses & emerald moss tufts along top ridge
	var puff_m := SphereMesh.new()
	puff_m.radius = 0.14
	puff_m.height = 0.14
	puff_m.radial_segments = 10
	puff_m.rings = 6
	for mx in [-0.66, -0.18, 0.34, 0.72]:
		_add_mesh(root, puff_m, moss_mat, Vector3(float(mx), 0.285, 0.01 if mx > 0.0 else -0.01), Vector3.ZERO, Vector3(1.2, 0.52, 0.75), false)

# ==============================================================================
# 10 & 15. GIZEH / PÉTRA — MUR ANTIQUE / DÉSERT (Sheets 1 & 2: Carved Sandstone)
# ==============================================================================
static func _build_mur_antique(root: Node3D, wall_len: float, owner_col: Color, seed_v: float, is_petra: bool) -> void:
	var plinth_c := Color(0.36, 0.24, 0.18) if is_petra else Color(0.38, 0.31, 0.22)
	_add_plinth_with_owner_trim(root, wall_len, plinth_c, owner_col, true)
	var col_a := Color(0.82, 0.56, 0.36) if is_petra else Color(0.86, 0.72, 0.44)
	var col_b := Color(0.56, 0.33, 0.20) if is_petra else Color(0.58, 0.44, 0.22)
	var acc := Color(0.96, 0.78, 0.32)
	var sand_mat := _make_wall_shader_mat(9, col_a, col_b, acc, 0.80, 0.0, 0.0, seed_v)
	var trim_mat := _make_matte_mat(col_a.lightened(0.06), 0.78, 0.0)
	var gold_mat := _make_bronze_mat(Color(0.90, 0.72, 0.26), 0.40, 0.72)

	_add_mesh(root, _get_beveled_box(Vector3(wall_len - 0.04, 0.56, 0.21), 0.032), sand_mat, Vector3(0.0, 0.02, 0.0))
	# Stepped carved cornice & corner pilasters + central relief tablet
	_add_mesh(root, _get_beveled_box(Vector3(wall_len + 0.04, 0.065, 0.25), 0.020), trim_mat, Vector3(0.0, 0.315, 0.0))
	for sx in [-1.0, 1.0]:
		_add_mesh(root, _get_beveled_box(Vector3(0.16, 0.58, 0.24), 0.026), trim_mat, Vector3(float(sx) * (wall_len * 0.465), 0.025, 0.0))
	_add_mesh(root, _get_beveled_box(Vector3(0.36, 0.28, 0.235), 0.018), gold_mat, Vector3(0.0, 0.03, 0.0), Vector3.ZERO, Vector3.ONE, false)
	_add_mesh(root, _get_beveled_box(Vector3(0.24, 0.18, 0.248), 0.014), sand_mat, Vector3(0.0, 0.03, 0.0), Vector3.ZERO, Vector3.ONE, false)

# ==============================================================================
# 11. GRANDE MURAILLE — MUR BRIQUE (Sheet 1: Fortified Masonry Bricks + Battlements)
# ==============================================================================
static func _build_mur_brique(root: Node3D, wall_len: float, owner_col: Color, seed_v: float) -> void:
	_add_plinth_with_owner_trim(root, wall_len, Color(0.28, 0.25, 0.23), owner_col, true)
	var brick_mat := _make_wall_shader_mat(10, Color(0.66, 0.42, 0.30), Color(0.30, 0.26, 0.23), Color(0.54, 0.34, 0.24), 0.82, 0.0, 0.0, seed_v)
	var merlon_mat := _make_matte_mat(Color(0.64, 0.59, 0.53), 0.78, 0.0)

	_add_mesh(root, _get_beveled_box(Vector3(wall_len - 0.02, 0.52, 0.21), 0.026), brick_mat, Vector3(0.0, 0.005, 0.0))
	# Great Wall stone crenellation merlons across the top edge
	var merlon_m := _get_beveled_box(Vector3(0.28, 0.11, 0.23), 0.020)
	for mx in [-0.74, -0.25, 0.25, 0.74]:
		_add_mesh(root, merlon_m, merlon_mat, Vector3(float(mx), 0.31, 0.0))

# ==============================================================================
# 12. PALAIS TAJ MAHAL — MUR MARBRE TAJ (Honed Ivory Marble + Mughal Gold Crown)
# ==============================================================================
static func _build_mur_marbre_taj(root: Node3D, wall_len: float, owner_col: Color, seed_v: float) -> void:
	_add_plinth_with_owner_trim(root, wall_len, Color(0.52, 0.28, 0.23), owner_col, true)
	var marble_mat := _make_wall_shader_mat(6, Color(0.93, 0.91, 0.87), Color(0.66, 0.62, 0.56), Color(0.92, 0.76, 0.32), 0.56, 0.0, 0.0, seed_v)
	var gold_mat := _make_bronze_mat(Color(0.92, 0.75, 0.28), 0.36, 0.76)

	_add_mesh(root, _get_beveled_box(Vector3(wall_len - 0.04, 0.56, 0.20), 0.030), marble_mat, Vector3(0.0, 0.02, 0.0))
	_add_mesh(root, _get_beveled_box(Vector3(wall_len + 0.02, 0.042, 0.225), 0.012), gold_mat, Vector3(0.0, 0.31, 0.0), Vector3.ZERO, Vector3.ONE, false)
	# Twin miniature marble minaret finials flanking a golden Mughal crest dome
	var dome_m := SphereMesh.new()
	dome_m.radius = 0.085
	dome_m.height = 0.16
	dome_m.radial_segments = 12
	dome_m.rings = 8
	_add_mesh(root, dome_m, marble_mat, Vector3(0.0, 0.36, 0.0), Vector3.ZERO, Vector3(1.25, 0.90, 0.95), false)
	var tip_m := CylinderMesh.new()
	tip_m.top_radius = 0.008
	tip_m.bottom_radius = 0.025
	tip_m.height = 0.085
	_add_mesh(root, tip_m, gold_mat, Vector3(0.0, 0.45, 0.0), Vector3.ZERO, Vector3.ONE, false)

# ==============================================================================
# 13. PARIS LUMIÈRE — MUR MÉTAL EIFFEL (Sheet 1: Riveted Iron X-Brace + Brass Bolts)
# ==============================================================================
static func _build_mur_metal_eiffel(root: Node3D, wall_len: float, owner_col: Color, seed_v: float) -> void:
	_add_plinth_with_owner_trim(root, wall_len, Color(0.18, 0.20, 0.23), owner_col, true)
	var steel_mat := _make_wall_shader_mat(11, Color(0.42, 0.47, 0.56), Color(0.24, 0.28, 0.36), Color(0.90, 0.74, 0.34), 0.48, 0.34, 0.0, seed_v)
	var strut_mat := _make_matte_mat(Color(0.32, 0.36, 0.44), 0.46, 0.38)
	var brass_mat := _make_bronze_mat(Color(0.92, 0.76, 0.34), 0.36, 0.74)

	_add_mesh(root, _get_beveled_box(Vector3(wall_len - 0.04, 0.56, 0.18), 0.024), steel_mat, Vector3(0.0, 0.02, 0.0))
	# Heavy wrought-iron outer frame & iconic Eiffel X-bracing bars on front & back (Sheet 1 Mur Métal!)
	_add_mesh(root, _get_beveled_box(Vector3(wall_len + 0.02, 0.065, 0.23), 0.016), strut_mat, Vector3(0.0, 0.31, 0.0))
	for sx in [-1.0, 1.0]:
		_add_mesh(root, _get_beveled_box(Vector3(0.12, 0.58, 0.23), 0.020), strut_mat, Vector3(float(sx) * (wall_len * 0.47), 0.02, 0.0))
	var diag_m := _get_beveled_box(Vector3(0.84, 0.055, 0.215), 0.012)
	for dx in [-0.44, 0.44]:
		_add_mesh(root, diag_m, strut_mat, Vector3(float(dx), 0.02, 0.0), Vector3(0.0, 0.0, 32.0), Vector3.ONE, false)
		_add_mesh(root, diag_m, strut_mat, Vector3(float(dx), 0.02, 0.0), Vector3(0.0, 0.0, -32.0), Vector3.ONE, false)
	var rivet_m := SphereMesh.new()
	rivet_m.radius = 0.026
	rivet_m.height = 0.052
	for rx in [-0.84, 0.0, 0.84]:
		for ry in [-0.18, 0.22]:
			for sz in [-1.0, 1.0]:
				_add_mesh(root, rivet_m, brass_mat, Vector3(float(rx), float(ry), float(sz) * 0.105), Vector3.ZERO, Vector3.ONE, false)

# ==============================================================================
# 14. COLISÉE DE ROME — MUR CLASSIQUE ROMAIN (Sheet 1: Dressed Travertine + Laurel)
# ==============================================================================
static func _build_mur_romain(root: Node3D, wall_len: float, owner_col: Color, seed_v: float) -> void:
	_add_plinth_with_owner_trim(root, wall_len, Color(0.38, 0.34, 0.29), owner_col, true)
	var trav_mat := _make_wall_shader_mat(12, Color(0.85, 0.80, 0.71), Color(0.48, 0.43, 0.37), Color(0.88, 0.70, 0.28), 0.74, 0.0, 0.0, seed_v)
	var cap_mat := _make_matte_mat(Color(0.89, 0.84, 0.75), 0.72, 0.0)
	var bronze_mat := _make_bronze_mat(Color(0.84, 0.66, 0.26), 0.40, 0.72)

	_add_mesh(root, _get_beveled_box(Vector3(wall_len - 0.02, 0.56, 0.21), 0.030), trav_mat, Vector3(0.0, 0.02, 0.0))
	_add_mesh(root, _get_beveled_box(Vector3(wall_len + 0.04, 0.068, 0.245), 0.020), cap_mat, Vector3(0.0, 0.318, 0.0))
	# Roman bronze shield medallion centered on front & back faces
	var shield_m := CylinderMesh.new()
	shield_m.top_radius = 0.14
	shield_m.bottom_radius = 0.15
	shield_m.height = 0.245
	shield_m.radial_segments = 16
	_add_mesh(root, shield_m, bronze_mat, Vector3(0.0, 0.03, 0.0), Vector3(90.0, 0.0, 0.0), Vector3.ONE, false)

# ==============================================================================
# 16. CITÉ STEAMPUNK — MUR VENTILÉ / INDUSTRIEL (Sheet 2: Riveted Brass + Turbine)
# ==============================================================================
static func _build_mur_steampunk(root: Node3D, wall_len: float, owner_col: Color, seed_v: float) -> void:
	_add_plinth_with_owner_trim(root, wall_len, Color(0.22, 0.18, 0.14), owner_col, true)
	var iron_mat := _make_wall_shader_mat(11, Color(0.46, 0.42, 0.38), Color(0.26, 0.22, 0.19), Color(0.94, 0.74, 0.30), 0.50, 0.34, 0.0, seed_v)
	var brass_mat := _make_bronze_mat(Color(0.92, 0.72, 0.30), 0.36, 0.74)
	var dark_vent := _make_matte_mat(Color(0.11, 0.10, 0.10), 0.78, 0.25)

	_add_mesh(root, _get_beveled_box(Vector3(wall_len - 0.06, 0.56, 0.20), 0.024), iron_mat, Vector3(0.0, 0.02, 0.0))
	# Copper pipe top beam + side brass brackets
	var pipe_m := CylinderMesh.new()
	pipe_m.top_radius = 0.048
	pipe_m.bottom_radius = 0.048
	pipe_m.height = wall_len + 0.04
	pipe_m.radial_segments = 12
	_add_mesh(root, pipe_m, brass_mat, Vector3(0.0, 0.32, 0.0), Vector3(0.0, 0.0, 90.0))

	# Signature Sheet 2 Circular Steampunk Turbine Housing + Brass Gear Blades in center!
	var rim_m := TorusMesh.new()
	rim_m.inner_radius = 0.18
	rim_m.outer_radius = 0.23
	rim_m.rings = 16
	rim_m.ring_segments = 8
	var well_m := CylinderMesh.new()
	well_m.top_radius = 0.19
	well_m.bottom_radius = 0.19
	well_m.height = 0.225
	well_m.radial_segments = 16
	var blade_m := _get_beveled_box(Vector3(0.34, 0.048, 0.242), 0.010)
	_add_mesh(root, well_m, dark_vent, Vector3(0.0, 0.02, 0.0), Vector3(90.0, 0.0, 0.0), Vector3.ONE, false)
	for sz in [-1.0, 1.0]:
		_add_mesh(root, rim_m, brass_mat, Vector3(0.0, 0.02, float(sz) * 0.105), Vector3(90.0, 0.0, 0.0), Vector3.ONE, false)
	for b_ang in [0.0, 45.0, 90.0, 135.0]:
		_add_mesh(root, blade_m, brass_mat, Vector3(0.0, 0.02, 0.0), Vector3(0.0, 0.0, float(b_ang)), Vector3.ONE, false)

# ==============================================================================
# 17. OBSERVATOIRE CÉLESTE — MUR CRISTAL (Sheet 2: Faceted Sapphire Crystal Spires)
# ==============================================================================
static func _build_mur_cristal(root: Node3D, wall_len: float, owner_col: Color, owner_accent: Color, seed_v: float) -> void:
	_add_plinth_with_owner_trim(root, wall_len, Color(0.18, 0.22, 0.34), owner_col, true)
	var crys_col := Color(0.24, 0.56, 0.96).lerp(owner_accent, 0.16)
	var crys_mat := _make_wall_shader_mat(3, crys_col, Color(0.76, 0.92, 1.0), Color(0.96, 0.84, 0.42), 0.32, 0.08, 0.14, seed_v)
	var gold_mat := _make_bronze_mat(Color(0.92, 0.76, 0.32), 0.34, 0.80)

	# Solid low crystal base core + 7 dramatic angled 3D hexagonal sapphire crystal spires (Sheet 2 Mur Cristal!)
	_add_mesh(root, _get_beveled_box(Vector3(wall_len - 0.14, 0.26, 0.18), 0.032), crys_mat, Vector3(0.0, -0.11, 0.0))
	var spire_specs := [
		[Vector3(-0.78, 0.04, 0.0), 0.13, 0.48, Vector3(4.0, 12.0, 18.0)],
		[Vector3(-0.48, 0.10, 0.02), 0.15, 0.62, Vector3(-5.0, 22.0, 9.0)],
		[Vector3(-0.18, 0.14, -0.02), 0.16, 0.68, Vector3(4.0, -14.0, 4.0)],
		[Vector3(0.14, 0.12, 0.01), 0.15, 0.64, Vector3(-4.0, 18.0, -5.0)],
		[Vector3(0.46, 0.10, -0.01), 0.15, 0.60, Vector3(5.0, -18.0, -11.0)],
		[Vector3(0.76, 0.03, 0.0), 0.13, 0.46, Vector3(-4.0, 10.0, -19.0)],
	]
	for sp in spire_specs:
		var cm := CylinderMesh.new()
		cm.top_radius = 0.018
		cm.bottom_radius = float(sp[1])
		cm.height = float(sp[2])
		cm.radial_segments = 6
		_add_mesh(root, cm, crys_mat, sp[0], sp[3])

	# Delicate golden astronomical collar hugging the base of the crystal cluster
	_add_mesh(root, _get_beveled_box(Vector3(wall_len - 0.02, 0.028, 0.235), 0.008), gold_mat, Vector3(0.0, -0.235, 0.0), Vector3.ZERO, Vector3.ONE, false)
