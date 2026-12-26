extends Node3D
class_name ArenaWeather3D

# Dynamic 3D weather & ambient atmospheric effects tailored to each of the 6 arenas.
# Designed for crisp visibility (never obscuring the 9x9 grid) and smooth 60 FPS in WebGL2.

var _arena_id: String = "ciel_eternel"
var _time: float = 0.0
var _particles: Array[Dictionary] = []
var _ribbons: Array[Dictionary] = []
var _clouds: Array[Dictionary] = []
var _shooting_stars: Array[Dictionary] = []
var _pulse_lights: Array[OmniLight3D] = []
var _pulse_light_bases: Array[float] = []
var _pulse_materials: Array[Dictionary] = [] # {"mat": StandardMaterial3D, "base": float, "amp": float, "speed": float, "phase": float}

func setup(arena_id: String, corner_lights: Array[OmniLight3D] = [], rim_glow_mat: StandardMaterial3D = null, grout_mat: StandardMaterial3D = null) -> void:
	_arena_id = ArenaCatalog.normalize_arena_id(arena_id)
	_time = 0.0
	for c in get_children():
		c.queue_free()
	_particles.clear()
	_ribbons.clear()
	_clouds.clear()
	_shooting_stars.clear()
	_pulse_lights = corner_lights.duplicate()
	_pulse_light_bases.clear()
	for lt in _pulse_lights:
		_pulse_light_bases.append(lt.light_energy)
	_pulse_materials.clear()

	var fq_id := str(GameState.app_settings.get("fx_quality", "medium")) if GameState != null else "medium"
	match _arena_id:
		"ciel_eternel":
			_build_ciel_eternel()
		"mont_volcanique":
			_build_mont_volcanique()
		"neo_metropolis":
			_build_neo_metropolis()
		"royaume_glace":
			_build_royaume_glace()
		"jungle_royale":
			_build_jungle_royale()
		"arene_galactique":
			_build_arene_galactique()
		"la_concorde":
			_build_la_concorde()
		"sanctuaire_sakura":
			_build_sanctuaire_sakura()
		"machu_picchu", "canyon_petra":
			_build_mountain_breeze()
		"pyramides_gizeh", "colisee_rome", "taj_mahal":
			_build_golden_dust()
		"grande_muraille", "paris_eiffel":
			_build_autumn_leaves()
		"cite_steampunk":
			_build_steampunk_sparks()
		"observatoire_celeste":
			_build_arene_galactique()
		_:
			_build_ciel_eternel()
	# Adaptive Low/Medium GPU Budget: trim atmospheric particle count smoothly without losing arena identity!
	var pmult := GraphicsQualityManager.get_particle_scale(fq_id)
	if pmult < 0.99 and not _particles.is_empty():
		var keep_n := maxi(4, int(roundf(float(_particles.size()) * pmult)))
		while _particles.size() > keep_n:
			var dropped: Dictionary = _particles.pop_back()
			var dn: Node = dropped.get("node", null)
			if dn != null and is_instance_valid(dn):
				dn.queue_free()

func _make_unshaded_mat(col: Color, emission_boost: float = 1.0, additive: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(
		minf(1.5, col.r * emission_boost),
		minf(1.5, col.g * emission_boost),
		minf(1.5, col.b * emission_boost),
		col.a
	)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true
	return m

func _spawn_mesh(mesh: Mesh, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

# ==============================================================================
# 1. CIEL ÉTERNEL: Subtle warm golden dust motes around periphery (crisp backdrop!)
# ==============================================================================
func _build_ciel_eternel() -> void:
	var mote_mesh := SphereMesh.new()
	mote_mesh.radius = 0.036
	mote_mesh.height = 0.072
	mote_mesh.radial_segments = 8
	mote_mesh.rings = 5
	var mote_mat := _make_unshaded_mat(Color(1.0, 0.92, 0.64, 0.55), 1.0, false)

	for i in range(12):
		var ang := float(i) * TAU / 12.0
		var rad := randf_range(6.4, 8.8)
		var p := Vector3(cos(ang) * rad, randf_range(0.4, 4.6), sin(ang) * rad)
		var n := _spawn_mesh(mote_mesh, mote_mat, p)
		_particles.append({
			"node": n, "kind": "rise_sway",
			"base_x": p.x, "base_y": p.y, "base_z": p.z,
			"speed": randf_range(0.28, 0.56), "phase": float(i) * 0.9,
			"y_min": 0.2, "y_max": 5.2, "sway": 0.36,
		})

# ==============================================================================
# 2. MONT VOLCANIQUE: Delicate warm embers & fine ash motes (zero red haze!)
# ==============================================================================
func _build_mont_volcanique() -> void:
	var ember_mesh := SphereMesh.new()
	ember_mesh.radius = 0.040
	ember_mesh.height = 0.080
	ember_mesh.radial_segments = 8
	ember_mesh.rings = 5
	var ember_hot_mat := _make_unshaded_mat(Color(1.0, 0.68, 0.22, 0.72), 1.15, false)
	var ember_red_mat := _make_unshaded_mat(Color(0.96, 0.44, 0.14, 0.65), 1.10, false)

	for i in range(16):
		var ang := float(i) * TAU / 16.0 + randf_range(-0.15, 0.15)
		var rad := randf_range(6.2, 8.8)
		var p := Vector3(cos(ang) * rad, randf_range(-0.8, 4.8), sin(ang) * rad)
		var mat := ember_hot_mat if i % 2 == 0 else ember_red_mat
		var n := _spawn_mesh(ember_mesh, mat, p, Vector3.ZERO, Vector3.ONE * randf_range(0.65, 1.15))
		_particles.append({
			"node": n, "kind": "ember",
			"base_x": p.x, "base_y": p.y, "base_z": p.z,
			"speed": randf_range(0.75, 1.55), "phase": float(i) * 0.72,
			"y_min": -1.0, "y_max": 5.6, "sway": 0.42,
		})

# ==============================================================================
# 3. NEO-METROPOLIS: Subtle peripheral rain streaks & crisp cyan micro-motes
# ==============================================================================
func _build_neo_metropolis() -> void:
	var rain_mesh := BoxMesh.new()
	rain_mesh.size = Vector3(0.018, 0.55, 0.018)
	var cyan_rain_mat := _make_unshaded_mat(Color(0.56, 0.86, 0.96, 0.30), 1.0, false)

	for i in range(18):
		var rx := (6.4 + randf_range(0.0, 3.8)) * (1.0 if i % 2 == 0 else -1.0)
		var rz := randf_range(-7.5, 7.5)
		var ry := randf_range(0.0, 7.8)
		var n := _spawn_mesh(rain_mesh, cyan_rain_mat, Vector3(rx, ry, rz), Vector3(0, 0, -8))
		_particles.append({
			"node": n, "kind": "neon_rain",
			"base_x": rx, "base_y": ry, "base_z": rz,
			"speed": randf_range(6.0, 9.0), "phase": float(i) * 0.45,
		})

	var bit_mesh := SphereMesh.new()
	bit_mesh.radius = 0.036
	bit_mesh.height = 0.072
	var bit_cyan := _make_unshaded_mat(Color(0.42, 0.88, 0.96, 0.58), 1.05, false)
	for i in range(10):
		var ang := float(i) * TAU / 10.0
		var rad := randf_range(6.4, 8.4)
		var p := Vector3(cos(ang) * rad, randf_range(0.4, 4.4), sin(ang) * rad)
		var n := _spawn_mesh(bit_mesh, bit_cyan, p)
		_particles.append({
			"node": n, "kind": "data_mote",
			"base_x": p.x, "base_y": p.y, "base_z": p.z,
			"speed": randf_range(0.55, 1.05), "phase": float(i) * 0.95,
		})

# ==============================================================================
# 4. ROYAUME GLACÉ: Delicate crisp snowflakes (zero giant mist spheres or quads!)
# ==============================================================================
func _build_royaume_glace() -> void:
	var flake_mesh := SphereMesh.new()
	flake_mesh.radius = 0.038
	flake_mesh.height = 0.036
	flake_mesh.radial_segments = 6
	flake_mesh.rings = 4
	var snow_mat := _make_unshaded_mat(Color(0.94, 0.98, 1.0, 0.72), 1.0, false)

	for i in range(20):
		var ang := float(i) * TAU / 20.0
		var rad := randf_range(6.0, 9.2)
		var sx := cos(ang) * rad
		var sz := sin(ang) * rad
		var sy := randf_range(0.4, 7.2)
		var n := _spawn_mesh(flake_mesh, snow_mat, Vector3(sx, sy, sz), Vector3.ZERO, Vector3.ONE * randf_range(0.70, 1.20))
		_particles.append({
			"node": n, "kind": "snow",
			"base_x": sx, "base_y": sy, "base_z": sz,
			"speed": randf_range(0.75, 1.45), "phase": float(i) * 0.8,
			"sway": randf_range(0.35, 0.75),
		})

# ==============================================================================
# 5. JUNGLE ROYALE: Subtle golden-emerald fireflies & peripheral leaves
# ==============================================================================
func _build_jungle_royale() -> void:
	var fly_mesh := SphereMesh.new()
	fly_mesh.radius = 0.040
	fly_mesh.height = 0.080
	fly_mesh.radial_segments = 8
	fly_mesh.rings = 5
	var fly_mat := _make_unshaded_mat(Color(0.86, 0.98, 0.44, 0.68), 1.10, false)

	for i in range(14):
		var ang := float(i) * TAU / 14.0
		var rad := randf_range(6.2, 8.6)
		var p := Vector3(cos(ang) * rad, randf_range(0.5, 4.0), sin(ang) * rad)
		var n := _spawn_mesh(fly_mesh, fly_mat, p)
		_particles.append({
			"node": n, "kind": "firefly",
			"base_x": p.x, "base_y": p.y, "base_z": p.z,
			"speed": randf_range(0.75, 1.35), "phase": float(i) * 1.25,
		})

# ==============================================================================
# 6. ARÈNE GALACTIQUE: Crisp peripheral starlight dust (zero purple nebula blobs!)
# ==============================================================================
func _build_arene_galactique() -> void:
	var star_mesh := SphereMesh.new()
	star_mesh.radius = 0.038
	star_mesh.height = 0.076
	star_mesh.radial_segments = 8
	star_mesh.rings = 5
	var cyan_star := _make_unshaded_mat(Color(0.68, 0.90, 1.0, 0.68), 1.05, false)
	var warm_star := _make_unshaded_mat(Color(0.96, 0.90, 0.76, 0.64), 1.05, false)

	for i in range(16):
		var ang := float(i) * TAU / 16.0
		var rad := randf_range(6.4, 9.8)
		var py := randf_range(-0.4, 4.8)
		var p := Vector3(cos(ang) * rad, py, sin(ang) * rad)
		var n := _spawn_mesh(star_mesh, cyan_star if i % 2 == 0 else warm_star, p)
		_particles.append({
			"node": n, "kind": "cosmic_orbit",
			"radius": rad, "base_y": py,
			"speed": randf_range(0.16, 0.34), "phase": ang,
		})

# ==============================================================================
# 7. LA CONCORDE: Sunlit coastal golden breeze motes around seaside esplanade
# ==============================================================================
func _build_la_concorde() -> void:
	var mote_mesh := SphereMesh.new()
	mote_mesh.radius = 0.035
	mote_mesh.height = 0.070
	mote_mesh.radial_segments = 8
	mote_mesh.rings = 5
	var gold_mote := _make_unshaded_mat(Color(1.0, 0.94, 0.70, 0.54), 1.0, false)
	var sea_mote := _make_unshaded_mat(Color(0.86, 0.96, 1.0, 0.48), 1.0, false)

	for i in range(14):
		var ang := float(i) * TAU / 14.0
		var rad := randf_range(6.4, 9.0)
		var p := Vector3(cos(ang) * rad, randf_range(0.4, 4.6), sin(ang) * rad)
		var n := _spawn_mesh(mote_mesh, gold_mote if i % 2 == 0 else sea_mote, p)
		_particles.append({
			"node": n, "kind": "rise_sway",
			"base_x": p.x, "base_y": p.y, "base_z": p.z,
			"speed": randf_range(0.24, 0.52), "phase": float(i) * 0.85,
			"y_min": 0.2, "y_max": 5.2, "sway": 0.38,
		})

# ==============================================================================
# 8. SANCTUAIRE SAKURA: Delicate fluttering pink cherry-blossom petals & lantern motes
# ==============================================================================
func _build_sanctuaire_sakura() -> void:
	var petal_mesh := CylinderMesh.new()
	petal_mesh.top_radius = 0.065
	petal_mesh.bottom_radius = 0.055
	petal_mesh.height = 0.014
	petal_mesh.radial_segments = 8
	var petal_soft := _make_unshaded_mat(Color(1.0, 0.76, 0.85, 0.82), 1.0, false)
	var petal_rose := _make_unshaded_mat(Color(0.98, 0.64, 0.78, 0.78), 1.0, false)

	for i in range(18):
		var ang := float(i) * TAU / 18.0
		var rad := randf_range(6.2, 9.4)
		var px := cos(ang) * rad
		var pz := sin(ang) * rad
		var py := randf_range(0.5, 6.8)
		var n := _spawn_mesh(petal_mesh, petal_soft if i % 2 == 0 else petal_rose, Vector3(px, py, pz), Vector3(24.0, float(i) * 20.0, 14.0), Vector3(1.25, 1.0, 0.78))
		_particles.append({
			"node": n, "kind": "leaf",
			"base_x": px, "base_y": py, "base_z": pz,
			"speed": randf_range(0.55, 1.05), "phase": float(i) * 1.05,
			"spin": randf_range(1.4, 2.6),
		})

	var lantern_mote := SphereMesh.new()
	lantern_mote.radius = 0.036
	lantern_mote.height = 0.072
	var lantern_mat := _make_unshaded_mat(Color(1.0, 0.88, 0.52, 0.60), 1.05, false)
	for i in range(8):
		var ang := float(i) * TAU / 8.0 + 0.35
		var rad := randf_range(6.4, 8.6)
		var p := Vector3(cos(ang) * rad, randf_range(0.6, 3.8), sin(ang) * rad)
		var n := _spawn_mesh(lantern_mote, lantern_mat, p)
		_particles.append({
			"node": n, "kind": "firefly",
			"base_x": p.x, "base_y": p.y, "base_z": p.z,
			"speed": randf_range(0.65, 1.15), "phase": float(i) * 1.3,
		})

func _build_mountain_breeze() -> void:
	var mote_mesh := SphereMesh.new()
	mote_mesh.radius = 0.036
	mote_mesh.height = 0.072
	var m_warm := _make_unshaded_mat(Color(1.0, 0.92, 0.68, 0.56), 1.0, false)
	var m_mist := _make_unshaded_mat(Color(0.86, 0.96, 0.94, 0.48), 1.0, false)
	for i in range(14):
		var ang := float(i) * TAU / 14.0
		var rad := randf_range(6.4, 9.2)
		var p := Vector3(cos(ang) * rad, randf_range(0.5, 4.8), sin(ang) * rad)
		var n := _spawn_mesh(mote_mesh, m_warm if i % 2 == 0 else m_mist, p)
		_particles.append({
			"node": n, "kind": "rise_sway",
			"base_x": p.x, "base_y": p.y, "base_z": p.z,
			"speed": randf_range(0.24, 0.50), "phase": float(i) * 0.85,
			"y_min": 0.2, "y_max": 5.2, "sway": 0.42,
		})

func _build_golden_dust() -> void:
	var mote_mesh := SphereMesh.new()
	mote_mesh.radius = 0.035
	mote_mesh.height = 0.070
	var gold_m := _make_unshaded_mat(Color(1.0, 0.90, 0.58, 0.58), 1.05, false)
	for i in range(14):
		var ang := float(i) * TAU / 14.0
		var rad := randf_range(6.4, 9.0)
		var p := Vector3(cos(ang) * rad, randf_range(0.4, 4.6), sin(ang) * rad)
		var n := _spawn_mesh(mote_mesh, gold_m, p)
		_particles.append({
			"node": n, "kind": "rise_sway",
			"base_x": p.x, "base_y": p.y, "base_z": p.z,
			"speed": randf_range(0.22, 0.46), "phase": float(i) * 0.92,
			"y_min": 0.2, "y_max": 5.0, "sway": 0.36,
		})

func _build_autumn_leaves() -> void:
	var leaf_mesh := CylinderMesh.new()
	leaf_mesh.top_radius = 0.068
	leaf_mesh.bottom_radius = 0.052
	leaf_mesh.height = 0.014
	leaf_mesh.radial_segments = 6
	var leaf_gold := _make_unshaded_mat(Color(0.96, 0.72, 0.24, 0.82), 1.0, false)
	var leaf_rust := _make_unshaded_mat(Color(0.88, 0.40, 0.18, 0.80), 1.0, false)
	for i in range(16):
		var ang := float(i) * TAU / 16.0
		var rad := randf_range(6.2, 9.4)
		var px := cos(ang) * rad
		var pz := sin(ang) * rad
		var py := randf_range(0.6, 6.8)
		var n := _spawn_mesh(leaf_mesh, leaf_gold if i % 2 == 0 else leaf_rust, Vector3(px, py, pz), Vector3(22.0, float(i) * 18.0, 14.0), Vector3(1.25, 1.0, 0.78))
		_particles.append({
			"node": n, "kind": "leaf",
			"base_x": px, "base_y": py, "base_z": pz,
			"speed": randf_range(0.55, 1.02), "phase": float(i) * 1.1,
			"spin": randf_range(1.2, 2.2),
		})

func _build_steampunk_sparks() -> void:
	var spark_m := SphereMesh.new()
	spark_m.radius = 0.038
	spark_m.height = 0.076
	var brass_sp := _make_unshaded_mat(Color(1.0, 0.78, 0.32, 0.70), 1.10, false)
	var steam_p := _make_unshaded_mat(Color(0.94, 0.90, 0.82, 0.36), 1.0, false)
	for i in range(16):
		var ang := float(i) * TAU / 16.0
		var rad := randf_range(6.2, 8.8)
		var p := Vector3(cos(ang) * rad, randf_range(-0.4, 4.6), sin(ang) * rad)
		var n := _spawn_mesh(spark_m, brass_sp if i % 2 == 0 else steam_p, p, Vector3.ZERO, Vector3.ONE * (0.95 if i % 2 == 0 else 1.45))
		_particles.append({
			"node": n, "kind": "ember",
			"base_x": p.x, "base_y": p.y, "base_z": p.z,
			"speed": randf_range(0.58, 1.15), "phase": float(i) * 0.78,
			"y_min": -0.6, "y_max": 5.4, "sway": 0.34,
		})

func _process(delta: float) -> void:
	_time += delta

	# Calm, steady corner light warmth scaled dynamically by the adaptive Day/Night cycle!
	for i in range(_pulse_lights.size()):
		var lt := _pulse_lights[i]
		if not is_instance_valid(lt):
			continue
		var base_e := _pulse_light_bases[i]
		var tod_mul := float(lt.get_meta("tod_mul", 1.0))
		lt.light_energy = base_e * tod_mul * (0.985 + 0.015 * sin(_time * 1.4 + float(i) * 1.5))

	for pm in _pulse_materials:
		var mat: StandardMaterial3D = pm["mat"]
		if mat != null:
			mat.emission_energy_multiplier = float(pm["base"]) + float(pm["amp"]) * sin(_time * float(pm["speed"]) + float(pm["phase"]))

	# Animate particles smoothly (NO rapid scale blinking / twinkling shimmer!)
	for p in _particles:
		var n: Node3D = p["node"]
		var kind: String = str(p["kind"])
		var ph: float = float(p["phase"])
		var spd: float = float(p["speed"])
		match kind:
			"rise_sway":
				n.position.y += spd * delta
				n.position.x = float(p["base_x"]) + sin(_time * 0.9 + ph) * float(p["sway"])
				n.position.z = float(p["base_z"]) + cos(_time * 0.8 + ph) * (float(p["sway"]) * 0.65)
				if n.position.y > float(p["y_max"]):
					n.position.y = float(p["y_min"])
			"wind_petal":
				n.position.x += spd * delta
				n.position.y -= spd * 0.24 * delta
				n.position.z = float(p["base_z"]) + sin(_time * 1.2 + ph) * 0.75
				n.rotation.x += float(p["spin"]) * delta
				n.rotation.z += float(p["spin"]) * 0.7 * delta
				if n.position.x > 11.5 or n.position.y < 0.2:
					n.position.x = -11.0
					n.position.y = randf_range(3.2, 6.8)
			"ember":
				n.position.y += spd * delta
				n.position.x = float(p["base_x"]) + sin(_time * 1.5 + ph) * float(p["sway"])
				n.position.z = float(p["base_z"]) + cos(_time * 1.3 + ph) * float(p["sway"])
				if n.position.y > float(p["y_max"]):
					n.position.y = float(p["y_min"])
			"ash":
				n.position.y -= spd * 0.55 * delta
				n.position.x += sin(_time * 1.1 + ph) * 0.65 * delta
				n.rotation.x += float(p["spin"]) * delta
				n.rotation.y += float(p["spin"]) * 0.8 * delta
				if n.position.y < -0.5:
					n.position.y = 6.6
					n.position.x = float(p["base_x"])
			"neon_rain":
				n.position.y -= spd * delta
				n.position.x += spd * 0.17 * delta
				if n.position.y < -1.5:
					n.position.y = 8.6
					n.position.x = float(p["base_x"]) - 1.2
			"data_mote":
				n.position.y += spd * delta
				n.rotation.y = _time * 1.2 + ph
				if n.position.y > 5.4:
					n.position.y = 0.0
			"snow":
				n.position.y -= spd * delta
				n.position.x = float(p["base_x"]) + sin(_time * 1.1 + ph) * float(p["sway"])
				n.position.z = float(p["base_z"]) + cos(_time * 0.9 + ph) * (float(p["sway"]) * 0.5)
				if n.position.y < -0.6:
					n.position.y = 7.6
			"firefly":
				n.position.x = float(p["base_x"]) + sin(_time * spd * 0.75 + ph) * 0.85
				n.position.y = float(p["base_y"]) + sin(_time * spd * 1.1 + ph) * 0.45
				n.position.z = float(p["base_z"]) + cos(_time * spd * 0.65 + ph) * 0.75
				var glow_sc := 0.86 + 0.14 * sin(_time * 1.6 + ph)
				n.scale = Vector3.ONE * glow_sc
			"leaf":
				n.position.y -= spd * delta
				n.position.x = float(p["base_x"]) + sin(_time * 1.8 + ph) * 1.15
				n.rotation.x = sin(_time * 2.4 + ph) * 0.9
				n.rotation.z = cos(_time * 2.0 + ph) * 1.1
				n.rotation.y += float(p["spin"]) * 0.5 * delta
				if n.position.y < -0.5:
					n.position.y = 7.0
			"cosmic_orbit":
				var ang := ph + _time * spd
				var rad: float = float(p["radius"])
				n.position.x = cos(ang) * rad
				n.position.z = sin(ang) * rad
				n.position.y = float(p["base_y"]) + sin(_time * 1.5 + ph) * 0.45
				var tw := 0.65 + 0.48 * sin(_time * 4.2 + ph * 2.0)
				n.scale = Vector3.ONE * tw

	# Animate drifting clouds / icy mist
	for c in _clouds:
		var cn: Node3D = c["node"]
		cn.position.x += float(c["speed"]) * delta
		cn.position.y = float(c["base_y"]) + sin(_time * 0.9 + float(c["phase"])) * 0.18
		var w: float = float(c["wrap"])
		if cn.position.x > w:
			cn.position.x = -w

	# Animate ribbons / sunbeams / aurora / heat haze / nebula
	for r in _ribbons:
		var rn: Node3D = r["node"]
		var ph: float = float(r["phase"])
		var bp: Vector3 = r["base_pos"]
		var kind: String = str(r["kind"])
		if kind == "sunbeam":
			rn.position.x = bp.x + sin(_time * 0.55 + ph) * 0.85
			var s := 0.90 + 0.14 * sin(_time * 1.1 + ph)
			rn.scale = Vector3(s, 1.0, s)
		elif kind == "aurora":
			rn.position.y = bp.y + sin(_time * 0.75 + ph) * 0.55
			rn.rotation_degrees.z = (r["base_rot"] as Vector3).z + sin(_time * 0.65 + ph) * 4.5
			rn.scale = Vector3(1.0 + 0.08 * sin(_time * 0.9 + ph), 1.0 + 0.18 * cos(_time * 1.1 + ph), 1.0)
		elif kind == "heat_haze":
			rn.position.y = bp.y + fmod(_time * 0.85 + ph, 2.6)
			var hs := 1.1 + 0.35 * sin(_time * 2.2 + ph)
			rn.scale = Vector3(hs, hs * 1.3, hs)
		elif kind == "nebula":
			rn.position.y = bp.y + sin(_time * 0.6 + ph) * 0.45
			rn.rotation.y += delta * 0.15

	# Animate shooting stars (Arène Galactique)
	for st in _shooting_stars:
		var sn: Node3D = st["node"]
		if not bool(st["active"]):
			st["timer"] = float(st["timer"]) - delta
			if float(st["timer"]) <= 0.0:
				st["active"] = true
				st["progress"] = 0.0
				var sy := randf_range(5.2, 8.8)
				var ey := sy - randf_range(2.2, 4.4)
				var dir_x := 1.0 if randf() > 0.5 else -1.0
				st["start"] = Vector3(-13.5 * dir_x, sy, randf_range(-11.5, -8.5))
				st["end"] = Vector3(13.5 * dir_x, ey, randf_range(-11.5, -8.5))
				sn.rotation_degrees = Vector3(0, 0, -16.0 * dir_x)
				sn.position = st["start"]
				sn.visible = true
		else:
			st["progress"] = float(st["progress"]) + delta / float(st["duration"])
			var t := float(st["progress"])
			if t >= 1.0:
				st["active"] = false
				st["timer"] = randf_range(2.6, 5.8)
				sn.visible = false
			else:
				sn.position = (st["start"] as Vector3).lerp(st["end"] as Vector3, t)
				var sc := sin(t * PI)
				sn.scale = Vector3(0.6 + sc * 0.9, 1.0, 1.0)
