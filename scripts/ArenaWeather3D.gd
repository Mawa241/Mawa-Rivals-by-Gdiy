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

	if rim_glow_mat != null:
		_pulse_materials.append({
			"mat": rim_glow_mat,
			"base": rim_glow_mat.emission_energy_multiplier,
			"amp": 0.28 if _arena_id in ["neo_metropolis", "mont_volcanique", "arene_galactique"] else 0.16,
			"speed": 3.4 if _arena_id == "neo_metropolis" else 2.0,
			"phase": 0.0,
		})
	if grout_mat != null and _arena_id == "mont_volcanique":
		_pulse_materials.append({
			"mat": grout_mat,
			"base": 0.42,
			"amp": 0.28,
			"speed": 2.4,
			"phase": 1.1,
		})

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
# 1. CIEL ÉTERNEL: Sunbeams, drifting clouds, golden sky motes & wind-swept petals
# ==============================================================================
func _build_ciel_eternel() -> void:
	# Soft diagonal golden sunbeam shafts framing upper left & right
	var beam_mesh := CylinderMesh.new()
	beam_mesh.top_radius = 0.55
	beam_mesh.bottom_radius = 1.65
	beam_mesh.height = 13.0
	beam_mesh.radial_segments = 12
	var beam_mat := _make_unshaded_mat(Color(1.0, 0.90, 0.52, 0.12), 1.25, true)
	var beam_specs := [
		[Vector3(-7.4, 5.2, -5.8), Vector3(12, 0, -24)],
		[Vector3(-2.6, 5.6, -7.2), Vector3(10, 0, -20)],
		[Vector3(6.8, 5.0, -5.6), Vector3(14, 0, -22)],
	]
	for i in range(beam_specs.size()):
		var bm := _spawn_mesh(beam_mesh, beam_mat, beam_specs[i][0], beam_specs[i][1])
		_ribbons.append({
			"node": bm,
			"base_pos": beam_specs[i][0],
			"base_rot": beam_specs[i][1],
			"phase": float(i) * 1.9,
			"kind": "sunbeam",
		})

	# Soft sky motes & subtle sunbeams complement ArenaLivingWorld3D's real shaded 3D clouds, waterfalls & swaying trees!
	var mote_mesh := SphereMesh.new()
	mote_mesh.radius = 0.065
	mote_mesh.height = 0.13
	mote_mesh.radial_segments = 8
	mote_mesh.rings = 5
	var mote_mat := _make_unshaded_mat(Color(1.0, 0.92, 0.48, 0.85), 1.35, true)

	var petal_mesh := BoxMesh.new()
	petal_mesh.size = Vector3(0.18, 0.025, 0.11)
	var petal_mat := _make_unshaded_mat(Color(1.0, 0.78, 0.88, 0.82), 1.1, false)

	for i in range(18):
		var ang := float(i) * TAU / 18.0
		var rad := randf_range(5.8, 8.6)
		var p := Vector3(cos(ang) * rad, randf_range(0.4, 5.2), sin(ang) * rad)
		var n := _spawn_mesh(mote_mesh, mote_mat, p)
		_particles.append({
			"node": n, "kind": "rise_sway",
			"base_x": p.x, "base_y": p.y, "base_z": p.z,
			"speed": randf_range(0.35, 0.75), "phase": float(i) * 0.9,
			"y_min": 0.2, "y_max": 5.8, "sway": 0.48,
		})

	for i in range(16):
		var px := randf_range(-10.0, 10.0)
		var py := randf_range(1.2, 6.2)
		var pz := randf_range(-7.5, 7.5)
		if absf(px) < 4.5 and absf(pz) < 4.5:
			py = randf_range(3.6, 6.4)
		var n := _spawn_mesh(petal_mesh, petal_mat, Vector3(px, py, pz))
		_particles.append({
			"node": n, "kind": "wind_petal",
			"base_x": px, "base_y": py, "base_z": pz,
			"speed": randf_range(1.2, 2.2), "phase": float(i) * 1.15,
			"spin": randf_range(1.8, 3.6),
		})

# ==============================================================================
# 2. MONT VOLCANIQUE: Rising glowing embers, drifting volcanic ash, heat shimmer
# ==============================================================================
func _build_mont_volcanique() -> void:
	# Glowing rising volcanic embers
	var ember_mesh := SphereMesh.new()
	ember_mesh.radius = 0.068
	ember_mesh.height = 0.136
	ember_mesh.radial_segments = 8
	ember_mesh.rings = 5
	var ember_hot_mat := _make_unshaded_mat(Color(1.0, 0.62, 0.14, 0.95), 1.5, true)
	var ember_red_mat := _make_unshaded_mat(Color(1.0, 0.26, 0.06, 0.90), 1.4, true)

	for i in range(28):
		var ang := float(i) * TAU / 28.0 + randf_range(-0.15, 0.15)
		var rad := randf_range(5.4, 8.8)
		var p := Vector3(cos(ang) * rad, randf_range(-1.2, 5.4), sin(ang) * rad)
		var mat := ember_hot_mat if i % 2 == 0 else ember_red_mat
		var n := _spawn_mesh(ember_mesh, mat, p, Vector3.ZERO, Vector3.ONE * randf_range(0.65, 1.35))
		_particles.append({
			"node": n, "kind": "ember",
			"base_x": p.x, "base_y": p.y, "base_z": p.z,
			"speed": randf_range(0.95, 2.15), "phase": float(i) * 0.72,
			"y_min": -1.4, "y_max": 6.4, "sway": 0.55,
		})

	# Drifting dark volcanic ash flakes
	var ash_mesh := BoxMesh.new()
	ash_mesh.size = Vector3(0.14, 0.025, 0.12)
	var ash_mat := _make_unshaded_mat(Color(0.24, 0.18, 0.18, 0.68), 1.0, false)
	for i in range(18):
		var ax := randf_range(-9.5, 9.5)
		var ay := randf_range(0.8, 6.2)
		var az := randf_range(-7.5, 7.5)
		if absf(ax) < 4.6 and absf(az) < 4.6:
			ay = randf_range(3.8, 6.5)
		var n := _spawn_mesh(ash_mesh, ash_mat, Vector3(ax, ay, az))
		_particles.append({
			"node": n, "kind": "ash",
			"base_x": ax, "base_y": ay, "base_z": az,
			"speed": randf_range(0.45, 0.95), "phase": float(i) * 1.3,
			"spin": randf_range(1.4, 3.0),
		})

	# Lava haze & billowing smoke are handled cleanly by ArenaLivingWorld3D's animated molten lava falls (no giant flat spheres overlapping the board!)

# ==============================================================================
# 3. NEO-METROPOLIS: Neon rain streaks, digital data motes, pulsing neon glow
# ==============================================================================
func _build_neo_metropolis() -> void:
	# Slanted glowing cyan & magenta neon rain streaks
	var rain_mesh := BoxMesh.new()
	rain_mesh.size = Vector3(0.032, 0.85, 0.032)
	var cyan_rain_mat := _make_unshaded_mat(Color(0.18, 0.92, 1.0, 0.52), 1.35, true)
	var mag_rain_mat := _make_unshaded_mat(Color(1.0, 0.24, 0.88, 0.46), 1.35, true)

	for i in range(32):
		var rx := randf_range(-10.5, 10.5)
		var rz := randf_range(-8.2, 8.2)
		# Keep center board mostly clear so gameplay stays crisp
		if absf(rx) < 5.0 and absf(rz) < 5.0:
			rx = (5.6 + randf_range(0.0, 4.2)) * (1.0 if i % 2 == 0 else -1.0)
		var ry := randf_range(0.0, 8.5)
		var mat := cyan_rain_mat if i % 2 == 0 else mag_rain_mat
		var n := _spawn_mesh(rain_mesh, mat, Vector3(rx, ry, rz), Vector3(0, 0, -10))
		_particles.append({
			"node": n, "kind": "neon_rain",
			"base_x": rx, "base_y": ry, "base_z": rz,
			"speed": randf_range(6.5, 10.5), "phase": float(i) * 0.45,
		})

	# Rising digital holographic data motes
	var bit_mesh := BoxMesh.new()
	bit_mesh.size = Vector3(0.15, 0.15, 0.04)
	var bit_cyan := _make_unshaded_mat(Color(0.22, 0.96, 1.0, 0.82), 1.4, true)
	var bit_mag := _make_unshaded_mat(Color(1.0, 0.30, 0.92, 0.82), 1.4, true)
	for i in range(16):
		var ang := float(i) * TAU / 16.0
		var rad := randf_range(6.0, 8.2)
		var p := Vector3(cos(ang) * rad, randf_range(0.2, 4.8), sin(ang) * rad)
		var n := _spawn_mesh(bit_mesh, bit_cyan if i % 2 == 0 else bit_mag, p)
		_particles.append({
			"node": n, "kind": "data_mote",
			"base_x": p.x, "base_y": p.y, "base_z": p.z,
			"speed": randf_range(0.75, 1.45), "phase": float(i) * 0.95,
		})

# ==============================================================================
# 4. ROYAUME GLACÉ: Glittering snowflakes, icy mist, undulating polar aurora
# ==============================================================================
func _build_royaume_glace() -> void:
	# Glittering falling snowflakes
	var flake_mesh := SphereMesh.new()
	flake_mesh.radius = 0.068
	flake_mesh.height = 0.055
	flake_mesh.radial_segments = 6
	flake_mesh.rings = 4
	var snow_mat := _make_unshaded_mat(Color(0.92, 0.98, 1.0, 0.92), 1.3, true)
	var glint_mat := _make_unshaded_mat(Color(0.54, 0.94, 1.0, 0.92), 1.45, true)

	for i in range(34):
		var sx := randf_range(-10.0, 10.0)
		var sz := randf_range(-8.0, 8.0)
		var sy := randf_range(0.4, 7.6)
		var mat := snow_mat if i % 3 != 0 else glint_mat
		var n := _spawn_mesh(flake_mesh, mat, Vector3(sx, sy, sz), Vector3.ZERO, Vector3.ONE * randf_range(0.75, 1.45))
		_particles.append({
			"node": n, "kind": "snow",
			"base_x": sx, "base_y": sy, "base_z": sz,
			"speed": randf_range(0.85, 1.75), "phase": float(i) * 0.8,
			"sway": randf_range(0.45, 0.95),
		})

	# Low drifting icy mist around the island edges
	var mist_mesh := SphereMesh.new()
	mist_mesh.radius = 1.25
	mist_mesh.height = 0.85
	mist_mesh.radial_segments = 10
	mist_mesh.rings = 6
	var mist_mat := _make_unshaded_mat(Color(0.72, 0.94, 1.0, 0.16), 1.0, false)
	for i in range(6):
		var ang := float(i) * TAU / 6.0
		var p := Vector3(cos(ang) * 7.2, -0.35, sin(ang) * 7.2)
		var n := _spawn_mesh(mist_mesh, mist_mat, p, Vector3.ZERO, Vector3(1.6, 0.6, 1.6))
		_clouds.append({
			"node": n, "speed": randf_range(0.25, 0.48),
			"base_y": p.y, "phase": float(i) * 1.4, "wrap": 12.0,
		})

	# Polar Aurora shimmer ribbons high in the background sky
	var aur_mesh := QuadMesh.new()
	aur_mesh.size = Vector2(14.0, 2.2)
	var aur_cyan := _make_unshaded_mat(Color(0.22, 0.96, 0.78, 0.13), 1.3, true)
	var aur_viol := _make_unshaded_mat(Color(0.46, 0.62, 1.0, 0.11), 1.2, true)
	var aur_specs := [
		[Vector3(-3.5, 6.2, -10.5), Vector3(18, 12, 8), aur_cyan],
		[Vector3(3.8, 6.8, -11.2), Vector3(16, -10, -7), aur_viol],
	]
	for i in range(aur_specs.size()):
		var an := _spawn_mesh(aur_mesh, aur_specs[i][2], aur_specs[i][0], aur_specs[i][1])
		_ribbons.append({
			"node": an, "base_pos": aur_specs[i][0], "base_rot": aur_specs[i][1],
			"phase": float(i) * 2.1, "kind": "aurora",
		})

# ==============================================================================
# 5. JUNGLE ROYALE: Emerald fireflies, falling jungle leaves, warm sunlit spores
# ==============================================================================
func _build_jungle_royale() -> void:
	# Glowing emerald-gold fireflies with organic figure-8 bobbing & blinking
	var fly_mesh := SphereMesh.new()
	fly_mesh.radius = 0.072
	fly_mesh.height = 0.144
	fly_mesh.radial_segments = 8
	fly_mesh.rings = 5
	var fly_mat := _make_unshaded_mat(Color(0.76, 1.0, 0.30, 0.92), 1.45, true)

	for i in range(22):
		var ang := float(i) * TAU / 22.0
		var rad := randf_range(5.4, 8.6)
		var p := Vector3(cos(ang) * rad, randf_range(0.5, 4.2), sin(ang) * rad)
		var n := _spawn_mesh(fly_mesh, fly_mat, p)
		_particles.append({
			"node": n, "kind": "firefly",
			"base_x": p.x, "base_y": p.y, "base_z": p.z,
			"speed": randf_range(0.85, 1.55), "phase": float(i) * 1.25,
		})

	# Fluttering falling jungle leaves
	var leaf_mesh := BoxMesh.new()
	leaf_mesh.size = Vector3(0.24, 0.025, 0.13)
	var leaf_mat_1 := _make_unshaded_mat(Color(0.24, 0.78, 0.28, 0.86), 1.05, false)
	var leaf_mat_2 := _make_unshaded_mat(Color(0.46, 0.86, 0.22, 0.84), 1.05, false)
	for i in range(16):
		var lx := randf_range(-9.5, 9.5)
		var lz := randf_range(-7.5, 7.5)
		if absf(lx) < 4.5 and absf(lz) < 4.5:
			lx = (5.4 + randf_range(0.0, 3.6)) * (1.0 if i % 2 == 0 else -1.0)
		var ly := randf_range(0.8, 6.8)
		var n := _spawn_mesh(leaf_mesh, leaf_mat_1 if i % 2 == 0 else leaf_mat_2, Vector3(lx, ly, lz))
		_particles.append({
			"node": n, "kind": "leaf",
			"base_x": lx, "base_y": ly, "base_z": lz,
			"speed": randf_range(0.65, 1.25), "phase": float(i) * 1.05,
			"spin": randf_range(1.6, 3.2),
		})

	# Warm canopy sunbeams
	var beam_mesh := CylinderMesh.new()
	beam_mesh.top_radius = 0.50
	beam_mesh.bottom_radius = 1.45
	beam_mesh.height = 12.0
	beam_mesh.radial_segments = 10
	var beam_mat := _make_unshaded_mat(Color(1.0, 0.94, 0.56, 0.075), 1.15, true)
	for i in range(2):
		var bx := -6.4 if i == 0 else 6.6
		var p := Vector3(bx, 4.8, -5.5)
		var r := Vector3(14, 0, -18 if i == 0 else -12)
		var bn := _spawn_mesh(beam_mesh, beam_mat, p, r)
		_ribbons.append({
			"node": bn, "base_pos": p, "base_rot": r,
			"phase": float(i) * 2.4, "kind": "sunbeam",
		})

# ==============================================================================
# 6. ARÈNE GALACTIQUE: Starfield/nebula dust, shooting stars, cosmic energy motes
# ==============================================================================
func _build_arene_galactique() -> void:
	# Orbiting cosmic energy motes & twinkling starfield dust
	var star_mesh := SphereMesh.new()
	star_mesh.radius = 0.068
	star_mesh.height = 0.136
	star_mesh.radial_segments = 8
	star_mesh.rings = 5
	var cyan_star := _make_unshaded_mat(Color(0.38, 0.88, 1.0, 0.92), 1.45, true)
	var viol_star := _make_unshaded_mat(Color(0.76, 0.46, 1.0, 0.90), 1.40, true)

	for i in range(26):
		var ang := float(i) * TAU / 26.0
		var rad := randf_range(6.2, 10.2)
		var py := randf_range(-0.6, 5.2)
		var p := Vector3(cos(ang) * rad, py, sin(ang) * rad)
		var n := _spawn_mesh(star_mesh, cyan_star if i % 2 == 0 else viol_star, p)
		_particles.append({
			"node": n, "kind": "cosmic_orbit",
			"radius": rad, "base_y": py,
			"speed": randf_range(0.18, 0.42), "phase": ang,
		})

	# Soft drifting translucent nebula dust puffs
	var neb_mesh := SphereMesh.new()
	neb_mesh.radius = 1.45
	neb_mesh.height = 1.15
	neb_mesh.radial_segments = 10
	neb_mesh.rings = 6
	var neb_mat := _make_unshaded_mat(Color(0.54, 0.26, 0.96, 0.11), 1.2, true)
	for i in range(4):
		var ang := float(i) * TAU / 4.0 + 0.4
		var p := Vector3(cos(ang) * 9.2, randf_range(1.2, 4.2), sin(ang) * 8.4)
		var n := _spawn_mesh(neb_mesh, neb_mat, p, Vector3.ZERO, Vector3(1.8, 0.9, 1.4))
		_ribbons.append({
			"node": n, "base_pos": p, "base_rot": Vector3.ZERO,
			"phase": float(i) * 1.7, "kind": "nebula",
		})

	# Shooting stars zipping periodically across the upper background sky
	var meteor_mesh := BoxMesh.new()
	meteor_mesh.size = Vector3(1.8, 0.055, 0.055)
	var meteor_mat := _make_unshaded_mat(Color(0.86, 0.96, 1.0, 0.95), 1.5, true)
	for i in range(3):
		var mn := _spawn_mesh(meteor_mesh, meteor_mat, Vector3(-16.0, 7.0, -9.5), Vector3(0, 0, -18))
		mn.visible = false
		_shooting_stars.append({
			"node": mn,
			"timer": randf_range(0.8, 3.8) + float(i) * 2.4,
			"active": false,
			"progress": 0.0,
			"start": Vector3(-14.0, 7.5, -10.0),
			"end": Vector3(14.0, 2.5, -9.0),
			"duration": 0.65,
		})

func _process(delta: float) -> void:
	_time += delta

	# Dynamic lighting & emissive pulses
	for i in range(_pulse_lights.size()):
		var lt := _pulse_lights[i]
		if not is_instance_valid(lt):
			continue
		var base_e := _pulse_light_bases[i]
		if _arena_id == "mont_volcanique":
			lt.light_energy = base_e * (0.86 + 0.26 * sin(_time * 6.5 + float(i) * 1.7) + 0.10 * cos(_time * 13.0 + float(i)))
		elif _arena_id == "neo_metropolis":
			lt.light_energy = base_e * (0.82 + 0.30 * sin(_time * 4.2 + float(i) * 1.57))
		elif _arena_id == "royaume_glace":
			lt.light_energy = base_e * (0.90 + 0.16 * sin(_time * 2.4 + float(i) * 1.2))
		else:
			lt.light_energy = base_e * (0.92 + 0.12 * sin(_time * 3.0 + float(i) * 1.5))

	for pm in _pulse_materials:
		var mat: StandardMaterial3D = pm["mat"]
		if mat != null:
			mat.emission_energy_multiplier = float(pm["base"]) + float(pm["amp"]) * sin(_time * float(pm["speed"]) + float(pm["phase"]))

	# Animate particles
	for p in _particles:
		var n: Node3D = p["node"]
		var kind: String = str(p["kind"])
		var ph: float = float(p["phase"])
		var spd: float = float(p["speed"])
		match kind:
			"rise_sway":
				n.position.y += spd * delta
				n.position.x = float(p["base_x"]) + sin(_time * 1.4 + ph) * float(p["sway"])
				n.position.z = float(p["base_z"]) + cos(_time * 1.1 + ph) * (float(p["sway"]) * 0.65)
				var sc := 0.72 + 0.35 * sin(_time * 2.6 + ph)
				n.scale = Vector3.ONE * sc
				if n.position.y > float(p["y_max"]):
					n.position.y = float(p["y_min"])
			"wind_petal":
				n.position.x += spd * delta
				n.position.y -= spd * 0.24 * delta
				n.position.z = float(p["base_z"]) + sin(_time * 1.8 + ph) * 0.75
				n.rotation.x += float(p["spin"]) * delta
				n.rotation.z += float(p["spin"]) * 0.7 * delta
				if n.position.x > 11.5 or n.position.y < 0.2:
					n.position.x = -11.0
					n.position.y = randf_range(3.2, 6.8)
			"ember":
				n.position.y += spd * delta
				n.position.x = float(p["base_x"]) + sin(_time * 2.6 + ph) * float(p["sway"])
				n.position.z = float(p["base_z"]) + cos(_time * 2.2 + ph) * float(p["sway"])
				var flick := 0.55 + 0.55 * absf(sin(_time * 5.2 + ph))
				n.scale = Vector3.ONE * flick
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
				n.rotation.y = _time * 1.8 + ph
				var pulse := 0.75 + 0.35 * sin(_time * 4.0 + ph)
				n.scale = Vector3.ONE * pulse
				if n.position.y > 5.4:
					n.position.y = 0.0
			"snow":
				n.position.y -= spd * delta
				n.position.x = float(p["base_x"]) + sin(_time * 1.5 + ph) * float(p["sway"])
				n.position.z = float(p["base_z"]) + cos(_time * 1.2 + ph) * (float(p["sway"]) * 0.5)
				var tw := 0.72 + 0.38 * sin(_time * 3.8 + ph)
				n.scale = Vector3.ONE * tw
				if n.position.y < -0.6:
					n.position.y = 7.6
			"firefly":
				n.position.x = float(p["base_x"]) + sin(_time * spd + ph) * 0.95
				n.position.y = float(p["base_y"]) + sin(_time * spd * 1.7 + ph) * 0.55
				n.position.z = float(p["base_z"]) + cos(_time * spd * 0.85 + ph) * 0.85
				var blink := 0.35 + 0.85 * pow(0.5 + 0.5 * sin(_time * 3.2 + ph), 2.0)
				n.scale = Vector3.ONE * blink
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
