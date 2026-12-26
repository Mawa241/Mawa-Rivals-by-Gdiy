extends RefCounted
class_name TimeOfDaySystem

# ==============================================================================
# MAWA RIVALS — ADAPTIVE RANDOM DAY / SUNSET / NIGHT CYCLE SYSTEM (MAWA_V17)
# Drives unified, physically harmonized lighting across EVERY scene:
# - GameArena 3D (sun/moon arc, shadow angle, sky IBL, adaptive corner lamps/braziers, DoF backdrop)
# - MainMenu & VictoryScreen (adaptive stadium backdrop + 3D PawnPreview3D stage)
# - CustomizationStudio (live adaptive 3D studio lighting)
# ==============================================================================

const PHASE_DAY: float = 0.18
const PHASE_SUNSET: float = 0.455
const PHASE_NIGHT: float = 0.70

static var _phase_01: float = PHASE_DAY
static var _initialized: bool = false
static var _cycle_speed_sec: float = 165.0 # Full smooth 24h cycle in ~2m45s
static var _last_tick_msec: int = -1

static func ensure_initialized() -> void:
	if not _initialized:
		randomize_for_scene(-1)

static func randomize_for_scene(seed_val: int = -1) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	if seed_val >= 0:
		rng.seed = seed_val
	else:
		rng.randomize()
	var roll := rng.randf()
	# Balanced variety: ~38% Sunny Day, ~24% Golden Hour / Dawn, ~38% Luminous Starlit Night
	if roll < 0.38:
		_phase_01 = rng.randf_range(0.06, 0.33)
	elif roll < 0.62:
		_phase_01 = rng.randf_range(0.41, 0.49) if rng.randf() < 0.72 else rng.randf_range(0.90, 0.96)
	else:
		_phase_01 = rng.randf_range(0.58, 0.82)
	_initialized = true
	_last_tick_msec = Time.get_ticks_msec()
	return get_phase_weights()

static func set_phase_01(p: float) -> void:
	_phase_01 = fposmod(p, 1.0)
	_initialized = true
	_last_tick_msec = Time.get_ticks_msec()

static func get_phase_01() -> float:
	ensure_initialized()
	return _phase_01

static func step_next_phase() -> Dictionary:
	ensure_initialized()
	var w := get_phase_weights()
	var pname := str(w["name"])
	if pname == "day":
		set_phase_01(PHASE_SUNSET)
	elif pname == "sunset" or pname == "dawn":
		set_phase_01(PHASE_NIGHT)
	else:
		set_phase_01(PHASE_DAY)
	return get_phase_weights()

static func advance(delta: float) -> void:
	ensure_initialized()
	if delta <= 0.0:
		return
	# Guard against double-advancing within the same frame if multiple nodes call advance()
	var now_ms := Time.get_ticks_msec()
	if _last_tick_msec >= 0 and (now_ms - _last_tick_msec) < 4:
		return
	_last_tick_msec = now_ms
	_phase_01 = fposmod(_phase_01 + clampf(delta, 0.0, 0.25) / _cycle_speed_sec, 1.0)

static func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / maxf(0.0001, edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

static func get_phase_weights() -> Dictionary:
	ensure_initialized()
	var p := _phase_01
	# Smooth night factor: 0 during day (0.04..0.38), ramps up 0.40..0.55, full night 0.55..0.85, ramps down 0.85..0.98
	var night_in := _smoothstep(0.41, 0.56, p)
	var night_out := 1.0 - _smoothstep(0.84, 0.97, p)
	var night_amt := clampf(night_in * night_out, 0.0, 1.0)

	# Warm golden-hour sunset peak around 0.455 and warm rose-gold dawn peak around 0.925
	var dusk_peak := exp(-pow((p - 0.455) / 0.068, 2.0))
	var dawn_peak := exp(-pow((p - 0.925) / 0.058, 2.0)) * 0.85
	var sunset_amt := clampf(maxf(dusk_peak, dawn_peak), 0.0, 1.0)

	var day_amt := clampf(1.0 - maxf(night_amt, sunset_amt * 0.55), 0.0, 1.0)
	var phase_name := "day"
	var icon := "☀"
	var label := "Jour"
	if night_amt >= 0.55:
		phase_name = "night"
		icon = "🌙"
		label = "Nuit"
	elif sunset_amt >= 0.42:
		phase_name = "dawn" if p > 0.80 else "sunset"
		icon = "🌅"
		label = "Aube" if p > 0.80 else "Crépuscule"

	return {
		"phase_01": p,
		"day": day_amt,
		"sunset": sunset_amt,
		"night": night_amt,
		"name": phase_name,
		"icon": icon,
		"label": label,
	}

static func is_naturally_nocturnal_arena(arena_id: String) -> bool:
	var aid := ArenaCatalog.normalize_arena_id(arena_id)
	return aid in ["observatoire_celeste", "arene_galactique", "neo_metropolis"]

static func sample_arena_lighting(arena_id: String, base_dir_col: Color, base_dir_energy: float, base_amb_col: Color, base_amb_energy: float) -> Dictionary:
	var w := get_phase_weights()
	var n: float = float(w["night"])
	var s: float = float(w["sunset"])
	var p: float = float(w["phase_01"])
	var nocturnal := is_naturally_nocturnal_arena(arena_id)

	# 1. Directional Sun / Moon Light Color, Energy & Overhead Arc
	var day_col := base_dir_col.lerp(Color(1.0, 0.97, 0.90), 0.35)
	var sunset_col := Color(1.0, 0.68, 0.38)
	var night_col := Color(0.56, 0.74, 1.0)
	var dir_col := day_col.lerp(sunset_col, s * 0.82).lerp(night_col, n)

	var day_e := clampf(base_dir_energy * 1.08, 1.38, 1.54)
	var sunset_e := day_e * 0.92
	# Keep clear silver moonlight readability on tiles & pawns (0.86..0.94) so gameplay NEVER becomes dim!
	var night_e := 0.92 if nocturnal else 0.84
	var dir_energy := lerpf(lerpf(day_e, sunset_e, s), night_e, n)

	# Smooth celestial arc: sun sweeps left-to-right high during day, dips lower at dusk; moon illuminates from upper-right-back at night!
	var day_pos := Vector3(-11.2, 11.4, -9.6)
	var dusk_pos := Vector3(-13.8, 7.6, -8.4)
	var night_pos := Vector3(10.6, 11.8, -9.8)
	var dir_pos := day_pos.lerp(dusk_pos, s).lerp(night_pos, n)

	# 2. Sky IBL Ambient Fill
	var sky_top_day := base_amb_col.lerp(Color(0.56, 0.68, 0.86), 0.38)
	var sky_top_sunset := Color(0.36, 0.24, 0.44)
	var sky_top_night := Color(0.08, 0.13, 0.28)
	var sky_top := sky_top_day.lerp(sky_top_sunset, s).lerp(sky_top_night, n)

	var sky_hor_day := base_amb_col.lerp(Color(0.84, 0.82, 0.78), 0.36)
	var sky_hor_sunset := Color(0.92, 0.48, 0.26)
	var sky_hor_night := Color(0.16, 0.24, 0.44)
	var sky_hor := sky_hor_day.lerp(sky_hor_sunset, s).lerp(sky_hor_night, n)

	var amb_day := clampf(base_amb_energy * 0.74, 0.30, 0.36)
	var amb_energy := lerpf(lerpf(amb_day, amb_day * 0.86, s), 0.27 if nocturnal else 0.25, n)

	# 3. Opposite Rim Fill (cool moonlight bounce by day, warm lantern/city bounce by night!)
	var rim_col := Color(0.86, 0.92, 1.0).lerp(Color(1.0, 0.76, 0.48), s * 0.7).lerp(Color(0.38, 0.56, 0.92), n)
	var rim_energy := lerpf(0.08, 0.16, n)

	# 4. ADAPTIVE CORNER LIGHTS (Braziers, Parisian Street Lamps, Pagoda Lanterns, Steampunk Lanterns, Armillary Orbs!)
	# Subtle during bright day -> blazing warm inviting pools of light at Dusk & Night!
	var corner_energy_mul := lerpf(lerpf(1.0, 2.05, s), 3.45 if not nocturnal else 2.65, n)
	var corner_range := lerpf(lerpf(3.9, 5.4, s), 7.6, n)
	var flame_brightness := lerpf(lerpf(1.0, 1.18, s), 1.38, n)

	# 5. Adaptive Backdrop Shader Grading (preserves warm lamps/lava/aurora at night!)
	var bg_night := n * (0.42 if nocturnal else 0.88)
	var bg_sunset := s * (0.38 if nocturnal else 0.86)
	var bg_stars := clampf((n - 0.25) / 0.75, 0.0, 1.0) * (0.45 if nocturnal else 0.92)
	var bg_warm_boost := lerpf(lerpf(0.0, 0.26, s), 0.72, n)

	# 6. Exposure & Goal-Tile Emissive Adaptive Boost
	var exposure := lerpf(lerpf(0.98, 0.96, s), 0.94, n)
	var night_emissive_boost := lerpf(lerpf(0.0, 0.08, s), 0.22, n)

	return {
		"weights": w,
		"phase_01": p,
		"dir_color": dir_col,
		"dir_energy": dir_energy,
		"dir_pos": dir_pos,
		"sky_top": sky_top,
		"sky_horizon": sky_hor,
		"ambient_energy": amb_energy,
		"rim_color": rim_col,
		"rim_energy": rim_energy,
		"corner_energy_mul": corner_energy_mul,
		"corner_range": corner_range,
		"flame_brightness": flame_brightness,
		"bg_night": bg_night,
		"bg_sunset": bg_sunset,
		"bg_stars": bg_stars,
		"bg_warm_boost": bg_warm_boost,
		"exposure": exposure,
		"night_emissive_boost": night_emissive_boost,
	}

static func sample_studio_lighting() -> Dictionary:
	var w := get_phase_weights()
	var n: float = float(w["night"])
	var s: float = float(w["sunset"])

	var key_col := Color(1.0, 0.985, 0.94).lerp(Color(1.0, 0.80, 0.58), s * 0.75).lerp(Color(0.76, 0.86, 1.0), n * 0.82)
	var key_e := lerpf(lerpf(1.62, 1.54, s), 1.32, n)
	var fill_col := Color(0.74, 0.90, 1.0).lerp(Color(0.88, 0.62, 0.86), s * 0.55).lerp(Color(0.46, 0.68, 1.0), n * 0.75)
	var fill_e := lerpf(0.34, 0.44, n)
	# Warm golden floodlight rim pops dramatically at night on hero characters!
	var rim_col := Color(1.0, 0.94, 0.80).lerp(Color(1.0, 0.68, 0.34), s * 0.75).lerp(Color(1.0, 0.84, 0.42), n * 0.90)
	var rim_e := lerpf(lerpf(0.56, 0.76, s), 0.96, n)
	var sky_top := Color(0.56, 0.68, 0.94).lerp(Color(0.50, 0.32, 0.56), s).lerp(Color(0.14, 0.20, 0.44), n)
	var sky_hor := Color(0.48, 0.60, 0.86).lerp(Color(0.92, 0.54, 0.36), s).lerp(Color(0.22, 0.30, 0.58), n)
	var amb_e := lerpf(0.28, 0.24, n)

	return {
		"weights": w,
		"key_color": key_col,
		"key_energy": key_e,
		"fill_color": fill_col,
		"fill_energy": fill_e,
		"rim_color": rim_col,
		"rim_energy": rim_e,
		"sky_top": sky_top,
		"sky_horizon": sky_hor,
		"ambient_energy": amb_e,
	}

static func sample_stadium_grade() -> Dictionary:
	var w := get_phase_weights()
	var n: float = float(w["night"])
	var s: float = float(w["sunset"])
	return {
		"weights": w,
		"day_boost": clampf(float(w["day"]), 0.0, 1.0),
		"sunset_amount": s,
		"night_amount": n,
	}
