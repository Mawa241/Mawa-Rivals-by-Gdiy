extends Node3D
class_name ArenaWeather3D

# ==============================================================================
# MAWA RIVALS — AAA ORGANIC ATMOSPHERIC PARTICLE ENGINE (16 ARENAS + DAY/NIGHT)
# - High-resolution procedural RGBA particle sprites (soft bokeh, notched sakura
#   petals, 6-point crystal snowflakes, tapered incandescent embers, veined leaves,
#   4-point celestial star glints, billowing soft steam wisps, rain needles)
# - 100% stochastic spawning (ZERO uniform rings or robotic patterns!)
# - Multi-axis 3D curl-gust turbulence, organic lifetime fade-in / fade-out,
#   varied scales & 3-axis tumbling + dynamic Night firefly / lantern awakening!
# ==============================================================================

var _arena_id: String = "ciel_eternel"
var _time: float = 0.0
var _swarms: Array[Dictionary] = []
var _shooting_stars: Array[Dictionary] = []
var _pulse_lights: Array[OmniLight3D] = []
var _pulse_light_bases: Array[float] = []
var _gust_phase: float = 0.0
var _gust_dir: Vector2 = Vector2(1.0, 0.35)

func _ready() -> void:
	if RenderingManager != null and not RenderingManager.profile_changed.is_connected(_on_rendering_profile_changed):
		RenderingManager.profile_changed.connect(_on_rendering_profile_changed)

func _on_rendering_profile_changed(_profile_id: String, _shader_tier: int) -> void:
	if not _arena_id.is_empty() and is_inside_tree():
		setup(_arena_id, _pulse_lights)

func get_multimesh_swarm_count() -> int:
	return _swarms.size()

func get_total_particle_instances() -> int:
	var total := 0
	for sw: Dictionary in _swarms:
		var mm := sw.get("multimesh", null) as MultiMesh
		if mm != null:
			total += mm.instance_count
	return total

static var _tex_cache: Dictionary = {}

static func _get_particle_texture(kind: String) -> ImageTexture:
	if _tex_cache.has(kind):
		return _tex_cache[kind]
	var sz := 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz - 1) * 0.5
	for y in range(sz):
		for x in range(sz):
			var u := (float(x) - half) / half # -1..1
			var v := (float(y) - half) / half # -1..1
			var r := sqrt(u * u + v * v)
			var ang := atan2(v, u)
			var a := 0.0
			var br := 1.0
			match kind:
				"bokeh":
					# Luminous soft orb with hot center and gentle bokeh halo
					var core := exp(-r * r * 5.2)
					var halo := clampf(1.0 - smoothstep(0.32, 1.0, r), 0.0, 1.0) * 0.48
					a = clampf(core + halo, 0.0, 1.0)
					br = 0.85 + core * 0.45
				"petal":
					# Organic notched sakura petal silhouette
					var px := u * 1.18
					var py := v * 0.92
					var pr := sqrt(px * px + py * py)
					var notch := 0.24 * exp(-pow(px * 4.2, 2.0)) * clampf(-py * 1.4, 0.0, 1.0)
					var taper := 1.0 - 0.34 * clampf(py, 0.0, 1.0)
					var d := pr / maxf(0.18, taper) + notch
					a = clampf(1.0 - smoothstep(0.68, 0.96, d), 0.0, 1.0)
					br = 0.90 + 0.18 * (1.0 - r)
				"leaf":
					# Tapered pointed autumn/jungle leaf with central midrib highlight
					var lx := u * 1.65
					var ly := v * 0.96
					var width_env := maxf(0.05, cos(ly * PI * 0.5))
					var edge := absf(lx) / width_env
					var inside := clampf(1.0 - smoothstep(0.70, 0.98, edge), 0.0, 1.0) * clampf(1.0 - smoothstep(0.86, 1.0, absf(ly)), 0.0, 1.0)
					var vein := exp(-pow(lx * 7.5, 2.0)) * 0.16
					a = inside
					br = 0.84 + vein + 0.14 * (1.0 - absf(ly))
				"snowflake":
					# 6-point crystalline star snowflake with delicate radial frost branches
					var hex := absf(cos(ang * 3.0))
					var arms := pow(hex, 8.0) * clampf(1.0 - smoothstep(0.25, 0.98, r), 0.0, 1.0)
					var sub := pow(absf(cos((ang + PI / 6.0) * 3.0)), 6.0) * clampf(1.0 - smoothstep(0.15, 0.56, r), 0.0, 1.0) * 0.72
					var core := exp(-r * r * 14.0)
					a = clampf(core + arms * 0.92 + sub, 0.0, 1.0)
					br = 0.95 + core * 0.25
				"star":
					# Crisp 4-point Pixar sparkle glint
					var ax := exp(-absf(u) * 8.5) * clampf(1.0 - absf(v), 0.0, 1.0)
					var ay := exp(-absf(v) * 8.5) * clampf(1.0 - absf(u), 0.0, 1.0)
					var core := exp(-r * r * 9.0)
					a = clampf(core + (ax + ay) * 0.85, 0.0, 1.0)
					br = 0.90 + core * 0.40
				"ember":
					# Hot tapered ember teardrop with fiery bright core
					var ex := u * 1.55
					var ey := v * 0.95
					var er := sqrt(ex * ex + ey * ey)
					var core := exp(-er * er * 6.5)
					var glow := clampf(1.0 - smoothstep(0.25, 0.98, er), 0.0, 1.0) * 0.65
					a = clampf(core + glow, 0.0, 1.0)
					br = 0.82 + core * 0.60
				"steam":
					# Ultra-soft volumetric steam / mist puff
					var f := clampf(1.0 - smoothstep(0.12, 0.98, r), 0.0, 1.0)
					a = f * f * 0.65
					br = 0.92 + 0.08 * (1.0 - r)
				"rain":
					# Sleek diagonal specular rain needle
					var rx := absf(u) * 5.8
					var ry := absf(v)
					a = clampf(1.0 - smoothstep(0.35, 1.0, rx), 0.0, 1.0) * clampf(1.0 - smoothstep(0.55, 1.0, ry), 0.0, 1.0)
					br = 1.0
				_:
					a = clampf(1.0 - smoothstep(0.2, 1.0, r), 0.0, 1.0)
			img.set_pixel(x, y, Color(br, br, br, clampf(a, 0.0, 1.0)))
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[kind] = tex
	return tex

func setup(arena_id: String, corner_lights: Array[OmniLight3D] = [], _rim_glow_mat: StandardMaterial3D = null, _grout_mat: StandardMaterial3D = null) -> void:
	_arena_id = ArenaCatalog.normalize_arena_id(arena_id)
	_time = randf_range(0.0, 40.0)
	_gust_phase = randf_range(0.0, TAU)
	var g_ang := randf_range(0.0, TAU)
	_gust_dir = Vector2(cos(g_ang), sin(g_ang))
	for c in get_children():
		c.queue_free()
	_swarms.clear()
	_shooting_stars.clear()
	_pulse_lights = corner_lights.duplicate()
	_pulse_light_bases.clear()
	for lt in _pulse_lights:
		if is_instance_valid(lt):
			_pulse_light_bases.append(float(lt.get_meta("base_energy", lt.light_energy)))
		else:
			_pulse_light_bases.append(0.4)

	var fq_id := str(GameState.app_settings.get("fx_quality", GraphicsQualityManager.PROFILE_HIGH_QUALITY)) if GameState != null else GraphicsQualityManager.PROFILE_HIGH_QUALITY
	var pmult := GraphicsQualityManager.get_particle_scale(fq_id)

	match _arena_id:
		"ciel_eternel":
			_spawn_swarm("bokeh", _scaled(26, pmult), "rise_sway", [Color(1.0, 0.95, 0.68, 0.72), Color(0.84, 0.96, 1.0, 0.62), Color(1.0, 0.86, 0.52, 0.68)], 0.14, 0.30, true, true)
			_spawn_swarm("star", _scaled(12, pmult), "firefly", [Color(1.0, 0.96, 0.74, 0.85), Color(0.72, 0.95, 1.0, 0.82)], 0.16, 0.32, true, true, true)
		"mont_volcanique":
			_spawn_swarm("ember", _scaled(34, pmult), "ember", [Color(1.0, 0.76, 0.22, 0.92), Color(1.0, 0.44, 0.10, 0.88), Color(1.0, 0.92, 0.48, 0.95)], 0.14, 0.32, true, true)
			_spawn_swarm("steam", _scaled(12, pmult), "rise_sway", [Color(0.32, 0.24, 0.22, 0.34), Color(0.45, 0.28, 0.20, 0.28)], 0.42, 0.82, false, true)
		"neo_metropolis":
			_spawn_swarm("rain", _scaled(34, pmult), "neon_rain", [Color(0.42, 0.92, 1.0, 0.52), Color(0.92, 0.42, 1.0, 0.42)], 0.28, 0.56, true, false)
			_spawn_swarm("star", _scaled(18, pmult), "firefly", [Color(0.24, 0.94, 1.0, 0.88), Color(1.0, 0.32, 0.86, 0.80)], 0.14, 0.28, true, true)
		"royaume_glace":
			_spawn_swarm("snowflake", _scaled(38, pmult), "snow", [Color(0.95, 0.99, 1.0, 0.88), Color(0.78, 0.94, 1.0, 0.82)], 0.14, 0.30, false, false)
			_spawn_swarm("star", _scaled(14, pmult), "firefly", [Color(0.76, 0.96, 1.0, 0.86), Color(0.92, 0.98, 1.0, 0.82)], 0.14, 0.28, true, true, true)
		"jungle_royale":
			_spawn_swarm("leaf", _scaled(18, pmult), "leaf", [Color(0.44, 0.86, 0.32, 0.84), Color(0.78, 0.92, 0.28, 0.80), Color(0.28, 0.72, 0.26, 0.82)], 0.18, 0.34, false, false)
			_spawn_swarm("bokeh", _scaled(26, pmult), "firefly", [Color(0.88, 1.0, 0.36, 0.88), Color(1.0, 0.92, 0.44, 0.84), Color(0.52, 1.0, 0.62, 0.82)], 0.14, 0.30, true, true)
		"arene_galactique", "observatoire_celeste":
			_spawn_swarm("star", _scaled(30, pmult), "cosmic_orbit", [Color(0.66, 0.92, 1.0, 0.90), Color(1.0, 0.90, 0.68, 0.88), Color(0.86, 0.72, 1.0, 0.84)], 0.16, 0.34, true, true)
			_spawn_swarm("bokeh", _scaled(14, pmult), "firefly", [Color(0.46, 0.88, 1.0, 0.72), Color(0.92, 0.64, 1.0, 0.68)], 0.20, 0.38, true, true)
			_build_shooting_stars(_scaled(3, pmult))
		"sanctuaire_sakura":
			_spawn_swarm("petal", _scaled(36, pmult), "leaf", [Color(1.0, 0.78, 0.88, 0.90), Color(0.98, 0.64, 0.78, 0.86), Color(1.0, 0.90, 0.94, 0.88)], 0.16, 0.32, false, false)
			_spawn_swarm("bokeh", _scaled(16, pmult), "firefly", [Color(1.0, 0.86, 0.46, 0.84), Color(1.0, 0.72, 0.42, 0.80)], 0.16, 0.32, true, true, true)
		"machu_picchu", "canyon_petra":
			_spawn_swarm("bokeh", _scaled(24, pmult), "rise_sway", [Color(1.0, 0.92, 0.64, 0.68), Color(0.84, 0.96, 0.94, 0.58)], 0.14, 0.28, true, true)
			_spawn_swarm("leaf", _scaled(10, pmult), "leaf", [Color(0.76, 0.88, 0.42, 0.76), Color(0.96, 0.78, 0.42, 0.74)], 0.16, 0.28, false, false)
		"pyramides_gizeh", "colisee_rome", "taj_mahal":
			_spawn_swarm("bokeh", _scaled(26, pmult), "rise_sway", [Color(1.0, 0.88, 0.52, 0.72), Color(1.0, 0.96, 0.76, 0.64)], 0.14, 0.28, true, true)
			_spawn_swarm("ember", _scaled(12, pmult), "firefly", [Color(1.0, 0.78, 0.30, 0.84), Color(1.0, 0.90, 0.54, 0.82)], 0.14, 0.26, true, true, true)
		"grande_muraille", "paris_eiffel":
			_spawn_swarm("leaf", _scaled(26, pmult), "leaf", [Color(0.98, 0.74, 0.24, 0.88), Color(0.90, 0.42, 0.18, 0.84), Color(0.96, 0.58, 0.20, 0.86)], 0.16, 0.32, false, false)
			_spawn_swarm("bokeh", _scaled(14, pmult), "firefly", [Color(1.0, 0.84, 0.42, 0.84), Color(1.0, 0.70, 0.32, 0.78)], 0.16, 0.30, true, true, true)
		"cite_steampunk", "laboratoire_alchimie":
			_spawn_swarm("ember", _scaled(22, pmult), "ember", [Color(1.0, 0.80, 0.30, 0.90), Color(0.46, 0.98, 0.62, 0.84)], 0.14, 0.28, true, true)
			_spawn_swarm("steam", _scaled(18, pmult), "rise_sway", [Color(0.86, 0.94, 0.90, 0.36), Color(0.68, 0.88, 0.96, 0.30)], 0.46, 0.86, false, true)
		"atlantis_abysses", "cite_emeraude", "atoll_corail", "lagon_pirates":
			_spawn_swarm("bokeh", _scaled(28, pmult), "rise_sway", [Color(0.56, 0.96, 1.0, 0.78), Color(0.32, 0.98, 0.84, 0.72), Color(0.92, 0.99, 1.0, 0.66)], 0.12, 0.28, true, true)
			_spawn_swarm("star", _scaled(14, pmult), "firefly", [Color(0.44, 0.98, 0.96, 0.86), Color(1.0, 0.94, 0.68, 0.80)], 0.14, 0.26, true, true, true)
		"base_lunaire", "colonie_mars":
			_spawn_swarm("star", _scaled(26, pmult), "cosmic_orbit", [Color(0.88, 0.96, 1.0, 0.88), Color(0.46, 0.90, 1.0, 0.82), Color(1.0, 0.82, 0.62, 0.76)], 0.14, 0.28, true, true)
			_spawn_swarm("bokeh", _scaled(14, pmult), "rise_sway", [Color(0.84, 0.86, 0.94, 0.46), Color(0.96, 0.68, 0.52, 0.44)], 0.16, 0.30, false, true)
			_build_shooting_stars(_scaled(2, pmult))
		"vaisseau_amiral", "station_supernova", "archive_astrale":
			_spawn_swarm("star", _scaled(32, pmult), "cosmic_orbit", [Color(0.36, 0.92, 1.0, 0.92), Color(0.94, 0.56, 1.0, 0.88), Color(1.0, 0.94, 0.72, 0.88)], 0.14, 0.32, true, true)
			_spawn_swarm("bokeh", _scaled(14, pmult), "firefly", [Color(0.28, 0.90, 1.0, 0.76), Color(0.96, 0.48, 0.92, 0.74)], 0.18, 0.34, true, true)
			_build_shooting_stars(_scaled(3, pmult))
		"grotte_cristal", "grotte_magma":
			_spawn_swarm("star", _scaled(26, pmult), "firefly", [Color(0.76, 0.54, 1.0, 0.90), Color(0.36, 0.96, 1.0, 0.88), Color(1.0, 0.64, 0.30, 0.86)], 0.14, 0.30, true, true)
			_spawn_swarm("ember", _scaled(18, pmult), "ember", [Color(1.0, 0.68, 0.24, 0.86), Color(0.88, 0.42, 1.0, 0.82)], 0.12, 0.26, true, true)
		"table_festin", "patisserie_royale", "bibliotheque_magique", "chateau_royal":
			_spawn_swarm("bokeh", _scaled(24, pmult), "rise_sway", [Color(1.0, 0.90, 0.58, 0.76), Color(1.0, 0.78, 0.84, 0.70), Color(1.0, 0.96, 0.78, 0.68)], 0.12, 0.26, true, true)
			_spawn_swarm("star", _scaled(14, pmult), "firefly", [Color(1.0, 0.88, 0.42, 0.88), Color(0.96, 0.74, 1.0, 0.82)], 0.14, 0.28, true, true, true)
		"venise_canaux", "venise_carnaval", "olympe_soleil":
			_spawn_swarm("bokeh", _scaled(26, pmult), "rise_sway", [Color(1.0, 0.90, 0.56, 0.76), Color(0.72, 0.94, 1.0, 0.68), Color(1.0, 0.78, 0.44, 0.72)], 0.14, 0.28, true, true)
			_spawn_swarm("star", _scaled(14, pmult), "firefly", [Color(1.0, 0.86, 0.38, 0.88), Color(1.0, 0.66, 0.42, 0.82)], 0.14, 0.28, true, true, true)
		"savane_soleil", "canyon_rubis":
			_spawn_swarm("bokeh", _scaled(26, pmult), "rise_sway", [Color(1.0, 0.84, 0.44, 0.74), Color(1.0, 0.66, 0.34, 0.66)], 0.14, 0.28, true, true)
			_spawn_swarm("leaf", _scaled(14, pmult), "leaf", [Color(0.96, 0.78, 0.30, 0.80), Color(0.88, 0.52, 0.24, 0.78)], 0.14, 0.26, false, false)
		"temple_maya":
			_spawn_swarm("leaf", _scaled(20, pmult), "leaf", [Color(0.36, 0.86, 0.42, 0.84), Color(0.86, 0.82, 0.26, 0.82)], 0.16, 0.32, false, false)
			_spawn_swarm("bokeh", _scaled(22, pmult), "firefly", [Color(0.94, 1.0, 0.42, 0.88), Color(0.42, 0.96, 0.68, 0.84)], 0.14, 0.28, true, true)
		"sanctuaire_automne":
			_spawn_swarm("leaf", _scaled(34, pmult), "leaf", [Color(1.0, 0.54, 0.16, 0.92), Color(0.94, 0.28, 0.14, 0.88), Color(1.0, 0.78, 0.22, 0.88)], 0.18, 0.34, false, false)
			_spawn_swarm("bokeh", _scaled(14, pmult), "firefly", [Color(1.0, 0.82, 0.36, 0.84), Color(1.0, 0.62, 0.24, 0.80)], 0.16, 0.30, true, true, true)
		"fjord_boreal":
			_spawn_swarm("snowflake", _scaled(34, pmult), "snow", [Color(0.92, 0.99, 1.0, 0.88), Color(0.68, 0.98, 0.90, 0.82)], 0.14, 0.30, false, false)
			_spawn_swarm("star", _scaled(18, pmult), "firefly", [Color(0.32, 0.98, 0.78, 0.90), Color(0.56, 0.88, 1.0, 0.86)], 0.16, 0.32, true, true, true)
		_:
			_spawn_swarm("bokeh", _scaled(22, pmult), "rise_sway", [Color(1.0, 0.92, 0.64, 0.68)], 0.14, 0.28, true, true)

func _scaled(base_n: int, pmult: float) -> int:
	return maxi(4, int(roundf(float(base_n) * pmult)))

func _random_perimeter_point(y_min: float, y_max: float) -> Vector3:
	# Organic stochastic distribution around the floating arena perimeter (keeps board center crystal clear!)
	var ang := randf_range(0.0, TAU)
	var rad := lerpf(5.8, 10.6, pow(randf(), 0.78))
	var jitter_x := randf_range(-0.9, 0.9)
	var jitter_z := randf_range(-0.9, 0.9)
	return Vector3(cos(ang) * rad + jitter_x, randf_range(y_min, y_max), sin(ang) * rad + jitter_z)

func _spawn_swarm(
	tex_kind: String,
	count: int,
	motion_kind: String,
	palette: Array[Color],
	size_min: float,
	size_max: float,
	additive: bool,
	billboard: bool,
	night_boost: bool = false
) -> void:
	if count <= 0:
		return
	var tex := _get_particle_texture(tex_kind)
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	if tex_kind == "rain":
		quad.size = Vector2(0.16, 1.45)

	# Single shared GPU-instanced material for the entire swarm (1 draw call via MultiMeshInstance3D!)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = tex
	mat.albedo_color = Color.WHITE
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_fog = true
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	if additive:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	if billboard:
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.billboard_keep_scale = true

	var mmi := ProceduralInstancer3D.create_dynamic_particle_batch(
		self,
		"WeatherSwarm_%s_%d" % [tex_kind, _swarms.size()],
		quad,
		mat,
		count
	)
	if mmi == null or mmi.multimesh == null:
		return
	var mm := mmi.multimesh

	var items: Array[Dictionary] = []
	var y_min := -0.8 if motion_kind in ["ember", "rise_sway"] else 0.0
	var y_max := 6.8 if motion_kind in ["snow", "leaf", "neon_rain"] else 5.2

	for i in range(count):
		var col: Color = palette[randi() % palette.size()]
		col = Color(
			clampf(col.r + randf_range(-0.06, 0.06), 0.0, 1.25),
			clampf(col.g + randf_range(-0.06, 0.06), 0.0, 1.25),
			clampf(col.b + randf_range(-0.06, 0.06), 0.0, 1.25),
			col.a
		)
		var p := _random_perimeter_point(y_min, y_max)
		var base_sz := randf_range(size_min, size_max)
		var init_rot := Vector3.ZERO if billboard else Vector3(randf_range(0.0, TAU), randf_range(0.0, TAU), randf_range(0.0, TAU))

		var basis := Basis.IDENTITY.scaled(Vector3.ONE * base_sz) if billboard else Basis.from_euler(init_rot).scaled(Vector3.ONE * base_sz)
		mm.set_instance_transform(i, Transform3D(basis, p))
		mm.set_instance_color(i, Color(col.r, col.g, col.b, 0.0))

		var life_dur := randf_range(4.2, 9.8) if motion_kind != "neon_rain" else randf_range(1.1, 2.2)
		var spd := 1.0
		match motion_kind:
			"neon_rain":
				spd = randf_range(6.8, 11.2)
			"ember":
				spd = randf_range(0.65, 1.75)
			"snow":
				spd = randf_range(0.55, 1.45)
			"leaf":
				spd = randf_range(0.45, 1.18)
			"cosmic_orbit":
				spd = randf_range(0.10, 0.36) * (1.0 if randf() > 0.35 else -1.0)
			"firefly":
				spd = randf_range(0.55, 1.40)
			_:
				spd = randf_range(0.22, 0.65)

		items.append({
			"base_color": col,
			"base_alpha": col.a,
			"base_pos": p,
			"rot": init_rot,
			"base_size": base_sz,
			"radius": Vector2(p.x, p.z).length(),
			"angle": atan2(p.z, p.x),
			"speed": spd,
			"age": randf_range(0.0, life_dur),
			"life": life_dur,
			"y_min": y_min,
			"y_max": y_max,
			"freq1": randf_range(0.45, 1.45),
			"freq2": randf_range(0.85, 2.30),
			"phase1": randf_range(0.0, TAU),
			"phase2": randf_range(0.0, TAU),
			"sway": randf_range(0.32, 1.25),
			"spin": Vector3(randf_range(-2.6, 2.6), randf_range(-2.6, 2.6), randf_range(-2.6, 2.6)),
		})

	_swarms.append({
		"mmi": mmi,
		"multimesh": mm,
		"kind": motion_kind,
		"billboard": billboard,
		"night_boost": night_boost,
		"items": items,
	})

func _build_shooting_stars(count: int) -> void:
	var star_tex := _get_particle_texture("rain")
	var quad := QuadMesh.new()
	quad.size = Vector2(0.14, 1.6)
	for _i in range(count):
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_texture = star_tex
		mat.albedo_color = Color(0.90, 0.96, 1.0, 0.92)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.disable_fog = true
		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.material_override = mat
		mi.visible = false
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_shooting_stars.append({
			"node": mi,
			"active": false,
			"timer": randf_range(1.5, 5.5),
			"progress": 0.0,
			"duration": randf_range(0.55, 0.95),
			"start": Vector3.ZERO,
			"end": Vector3.ZERO,
		})

func _respawn_particle(p: Dictionary, kind: String) -> void:
	var y_min: float = float(p["y_min"])
	var y_max: float = float(p["y_max"])
	var np := _random_perimeter_point(y_min, y_max)
	if kind in ["snow", "leaf", "neon_rain"]:
		np.y = randf_range(y_max * 0.78, y_max * 1.15)
	elif kind in ["ember", "rise_sway"]:
		np.y = randf_range(y_min, y_min + 1.2)
	p["base_pos"] = np
	p["radius"] = Vector2(np.x, np.z).length()
	p["angle"] = atan2(np.z, np.x)
	p["age"] = 0.0
	p["life"] = randf_range(4.2, 9.8) if kind != "neon_rain" else randf_range(1.0, 2.0)
	p["phase1"] = randf_range(0.0, TAU)
	p["phase2"] = randf_range(0.0, TAU)

func _process(delta: float) -> void:
	_time += delta
	_gust_phase += delta * 0.22
	var gust_strength := 0.55 + 0.45 * sin(_gust_phase) * cos(_gust_phase * 0.63)
	var gust_vec := Vector2(cos(_gust_phase * 0.31), sin(_gust_phase * 0.27)) * gust_strength

	# Check current Night weight from TimeOfDaySystem so night fireflies & star glints bloom dynamically!
	var night_w := 0.0
	if TimeOfDaySystem != null:
		var tw: Dictionary = TimeOfDaySystem.get_phase_weights()
		night_w = clampf(float(tw.get("night", 0.0)) + float(tw.get("sunset", 0.0)) * 0.45, 0.0, 1.0)

	# Calm, steady corner light warmth scaled dynamically by adaptive Day/Night cycle
	for i in range(_pulse_lights.size()):
		var lt := _pulse_lights[i]
		if not is_instance_valid(lt):
			continue
		var base_e := _pulse_light_bases[i]
		var tod_mul := float(lt.get_meta("tod_mul", 1.0))
		lt.light_energy = base_e * tod_mul * (0.98 + 0.02 * sin(_time * 1.6 + float(i) * 1.7))

	var use_simple_curl := (RenderingManager != null and RenderingManager.is_performance())

	for sw: Dictionary in _swarms:
		var mm := sw.get("multimesh", null) as MultiMesh
		if mm == null:
			continue
		var kind: String = str(sw["kind"])
		var billboard: bool = bool(sw["billboard"])
		var night_boost: bool = bool(sw["night_boost"])
		var items: Array = sw["items"]
		var count: int = items.size()

		for idx in range(count):
			var p: Dictionary = items[idx]
			var age: float = float(p["age"]) + delta
			var life: float = float(p["life"])
			if age >= life:
				_respawn_particle(p, kind)
				age = 0.0
			p["age"] = age

			var t01 := clampf(age / maxf(0.1, life), 0.0, 1.0)
			var env := smoothstep(0.0, 0.18, t01) * (1.0 - smoothstep(0.76, 1.0, t01))
			var f1: float = float(p["freq1"])
			var f2: float = float(p["freq2"])
			var ph1: float = float(p["phase1"])
			var ph2: float = float(p["phase2"])
			var spd: float = float(p["speed"])
			var sway: float = float(p["sway"])
			var bpos: Vector3 = p["base_pos"]
			var base_sz: float = float(p["base_size"])

			var curl_x := sin(_time * f1 + ph1) * sway + gust_vec.x * 0.38
			var curl_z := cos(_time * f1 * 0.9 + ph2) * sway + gust_vec.y * 0.38
			if not use_simple_curl:
				curl_x = (sin(_time * f1 + ph1) * 0.65 + cos(_time * f2 * 1.3 + ph2) * 0.35) * sway + gust_vec.x * 0.38
				curl_z = (cos(_time * f1 * 0.9 + ph2) * 0.65 + sin(_time * f2 * 1.1 + ph1) * 0.35) * sway + gust_vec.y * 0.38

			var draw_pos := bpos
			var draw_scale := base_sz
			var rot: Vector3 = p["rot"]

			match kind:
				"rise_sway", "ember":
					bpos.y += spd * delta
					bpos.x += gust_vec.x * 0.18 * delta
					bpos.z += gust_vec.y * 0.18 * delta
					p["base_pos"] = bpos
					draw_pos = Vector3(bpos.x + curl_x, bpos.y, bpos.z + curl_z)
					if kind == "ember":
						var ember_pulse := 0.78 + 0.28 * sin(_time * f2 * 3.1 + ph1)
						draw_scale = base_sz * (0.65 + 0.45 * env) * ember_pulse
					else:
						draw_scale = base_sz * (0.72 + 0.38 * env)
				"snow":
					bpos.y -= spd * delta
					bpos.x += gust_vec.x * 0.45 * delta
					bpos.z += gust_vec.y * 0.45 * delta
					p["base_pos"] = bpos
					draw_pos = Vector3(bpos.x + curl_x * 0.85, bpos.y, bpos.z + curl_z * 0.85)
					rot += (p["spin"] as Vector3) * 0.45 * delta
					p["rot"] = rot
					draw_scale = base_sz * (0.75 + 0.30 * env)
				"leaf":
					bpos.y -= spd * delta
					bpos.x += gust_vec.x * 0.72 * delta
					bpos.z += gust_vec.y * 0.72 * delta
					p["base_pos"] = bpos
					var flutter_y := sin(_time * f2 * 1.8 + ph1) * 0.18
					draw_pos = Vector3(bpos.x + curl_x * 1.15, bpos.y + flutter_y, bpos.z + curl_z * 1.15)
					var spv: Vector3 = p["spin"]
					rot.x += (spv.x + sin(_time * f1 + ph2) * 1.4) * delta
					rot.y += spv.y * delta
					rot.z += (spv.z + cos(_time * f2 + ph1) * 1.6) * delta
					p["rot"] = rot
					draw_scale = base_sz * (0.80 + 0.25 * env)
				"neon_rain":
					bpos.y -= spd * delta
					bpos.x += spd * 0.14 * delta
					p["base_pos"] = bpos
					draw_pos = bpos
					rot = Vector3(0.0, 0.0, deg_to_rad(-8.5))
					p["rot"] = rot
					draw_scale = base_sz
				"firefly":
					draw_pos = Vector3(
						bpos.x + curl_x * 1.1,
						bpos.y + sin(_time * f1 * 1.15 + ph1) * 0.55 + cos(_time * f2 * 0.7 + ph2) * 0.25,
						bpos.z + curl_z * 1.1
					)
					var blink := 0.55 + 0.45 * sin(_time * f2 * 1.6 + ph1)
					draw_scale = base_sz * (0.65 + 0.50 * blink)
				"cosmic_orbit":
					var ang: float = float(p["angle"]) + spd * delta
					p["angle"] = ang
					var rad: float = float(p["radius"]) + sin(_time * f1 + ph1) * 0.35
					draw_pos = Vector3(
						cos(ang) * rad,
						bpos.y + sin(_time * f2 * 0.8 + ph2) * 0.52,
						sin(ang) * rad
					)
					draw_scale = base_sz * (0.72 + 0.35 * sin(_time * f2 * 1.4 + ph1))

			var sc_vec := Vector3.ONE * maxf(0.001, draw_scale)
			var inst_basis := Basis.IDENTITY.scaled(sc_vec) if billboard else Basis.from_euler(rot).scaled(sc_vec)
			mm.set_instance_transform(idx, Transform3D(inst_basis, draw_pos))

			var alpha_mult := env
			if night_boost:
				alpha_mult *= lerpf(0.28, 1.15, night_w)
			var bc: Color = p["base_color"]
			mm.set_instance_color(idx, Color(bc.r, bc.g, bc.b, clampf(float(p["base_alpha"]) * alpha_mult, 0.0, 1.0)))

	# Animate shooting stars (Arène Galactique / Observatoire Céleste)
	for st in _shooting_stars:
		var sn: Node3D = st["node"]
		if not bool(st["active"]):
			st["timer"] = float(st["timer"]) - delta
			if float(st["timer"]) <= 0.0:
				st["active"] = true
				st["progress"] = 0.0
				var sy := randf_range(5.2, 8.8)
				var ey := sy - randf_range(2.2, 4.6)
				var dir_x := 1.0 if randf() > 0.5 else -1.0
				st["start"] = Vector3(-13.5 * dir_x, sy, randf_range(-11.5, -8.5))
				st["end"] = Vector3(13.5 * dir_x, ey, randf_range(-11.5, -8.5))
				sn.rotation_degrees = Vector3(0, 0, 74.0 * dir_x)
				sn.position = st["start"]
				sn.visible = true
		else:
			st["progress"] = float(st["progress"]) + delta / float(st["duration"])
			var t := float(st["progress"])
			if t >= 1.0:
				st["active"] = false
				st["timer"] = randf_range(2.2, 5.8)
				sn.visible = false
			else:
				sn.position = (st["start"] as Vector3).lerp(st["end"] as Vector3, t)
				var sc := sin(t * PI)
				sn.scale = Vector3(0.55 + sc * 0.9, 0.7 + sc * 0.8, 1.0)
