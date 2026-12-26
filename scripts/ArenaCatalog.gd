extends RefCounted
class_name ArenaCatalog

const RANDOM_ID: String = "random"
const DEFAULT_ARENA_ID: String = "ciel_eternel"

# ==============================================================================
# MAWA RIVALS — 6 HARMONIZED AAA ARENA PALETTES (MATTE NATURAL STONE & BALANCED GRADING)
# Calibrated for crisp cast shadows, visible organic stone veining, warm natural
# lighting, and ZERO abusive specular glare or radioactive neon bloom.
# ==============================================================================

const ARENAS: Array[Dictionary] = [
	{
		"id": "ciel_eternel",
		"name": "Ciel Éternel",
		"short_name": "Ciel Éternel",
		"badge": "☁",
		"tagline": "Travertin sculpté, ardoise antique & temples célestes",
		"backdrop_path": "res://assets/ui/arenas/bg_ciel_eternel.jpg",
		"backdrop_tint": Color(1.00, 0.99, 0.98, 1.0),
		"backdrop_sat": 1.00,
		"ui_color": Color(0.24, 0.54, 0.88),
		"ui_accent": Color(0.94, 0.78, 0.34),
		"bg_color": Color(0.32, 0.48, 0.74, 1.0),
		"ambient_color": Color(0.92, 0.90, 0.86, 1.0),
		"ambient_energy": 0.44,
		"dir_light_color": Color(1.0, 0.95, 0.86, 1.0),
		"dir_light_energy": 1.38,
		"tile_a": Color(0.83, 0.79, 0.72),
		"tile_b": Color(0.49, 0.48, 0.46),
		"grout_color": Color(0.18, 0.16, 0.15),
		"island_top_color": Color(0.54, 0.50, 0.44),
		"island_bottom_color": Color(0.36, 0.33, 0.29),
		"rim_color": Color(0.64, 0.59, 0.50),
		"border_glow_color": Color(0.88, 0.72, 0.34),
		"border_glow_energy": 0.0,
		"pillar_color": Color(0.68, 0.64, 0.57),
		"corner_prop_type": "brazier",
		"corner_glow_color": Color(1.0, 0.68, 0.20),
		"corner_light_color": Color(1.0, 0.80, 0.44),
		"corner_light_energy": 0.45,
		"mote_color": Color(1.0, 0.92, 0.68, 0.65),
		"mote_emission": Color(0.95, 0.80, 0.42),
		"mote_motion": "rise",
		"mote_count": 12,
		"bgm_path": "res://assets/audio/bgm_ciel_eternel.ogg",
	},
	{
		"id": "mont_volcanique",
		"name": "Mont Volcanique",
		"short_name": "Volcan",
		"badge": "🔥",
		"tagline": "Pierre cendrée, basalte mat & fines braises d'ambre",
		"backdrop_path": "res://assets/ui/arenas/bg_mont_volcanique.jpg",
		"backdrop_tint": Color(0.96, 0.94, 0.93, 1.0),
		"backdrop_sat": 0.90,
		"ui_color": Color(0.86, 0.42, 0.18),
		"ui_accent": Color(0.96, 0.76, 0.28),
		"bg_color": Color(0.20, 0.16, 0.16, 1.0),
		"ambient_color": Color(0.88, 0.84, 0.80, 1.0),
		"ambient_energy": 0.43,
		"dir_light_color": Color(1.0, 0.93, 0.83, 1.0),
		"dir_light_energy": 1.40,
		"tile_a": Color(0.58, 0.55, 0.52),
		"tile_b": Color(0.33, 0.31, 0.31),
		"grout_color": Color(0.14, 0.11, 0.10),
		"island_top_color": Color(0.34, 0.32, 0.31),
		"island_bottom_color": Color(0.20, 0.18, 0.18),
		"rim_color": Color(0.42, 0.39, 0.38),
		"border_glow_color": Color(0.92, 0.58, 0.18),
		"border_glow_energy": 0.0,
		"pillar_color": Color(0.46, 0.43, 0.41),
		"corner_prop_type": "brazier",
		"corner_glow_color": Color(1.0, 0.58, 0.16),
		"corner_light_color": Color(1.0, 0.72, 0.36),
		"corner_light_energy": 0.48,
		"mote_color": Color(1.0, 0.72, 0.28, 0.68),
		"mote_emission": Color(0.95, 0.55, 0.14),
		"mote_motion": "rise",
		"mote_count": 14,
		"bgm_path": "res://assets/audio/bgm_mont_volcanique.ogg",
	},
	{
		"id": "neo_metropolis",
		"name": "Neo-Metropolis",
		"short_name": "Neo-Metropolis",
		"badge": "🌃",
		"tagline": "Béton-titane sablé, graphite mat & gravures cyan",
		"backdrop_path": "res://assets/ui/arenas/bg_neo_metropolis.jpg",
		"backdrop_tint": Color(0.92, 0.95, 0.99, 1.0),
		"backdrop_sat": 0.80,
		"ui_color": Color(0.32, 0.52, 0.82),
		"ui_accent": Color(0.32, 0.86, 0.94),
		"bg_color": Color(0.14, 0.17, 0.28, 1.0),
		"ambient_color": Color(0.84, 0.88, 0.95, 1.0),
		"ambient_energy": 0.44,
		"dir_light_color": Color(0.97, 0.98, 1.0, 1.0),
		"dir_light_energy": 1.36,
		"tile_a": Color(0.64, 0.67, 0.73),
		"tile_b": Color(0.38, 0.41, 0.48),
		"grout_color": Color(0.15, 0.17, 0.22),
		"island_top_color": Color(0.32, 0.35, 0.42),
		"island_bottom_color": Color(0.18, 0.20, 0.26),
		"rim_color": Color(0.45, 0.48, 0.56),
		"border_glow_color": Color(0.32, 0.82, 0.92),
		"border_glow_energy": 0.0,
		"pillar_color": Color(0.48, 0.51, 0.58),
		"corner_prop_type": "brazier",
		"corner_glow_color": Color(0.38, 0.86, 0.96),
		"corner_light_color": Color(0.64, 0.88, 0.98),
		"corner_light_energy": 0.44,
		"mote_color": Color(0.62, 0.90, 0.98, 0.62),
		"mote_emission": Color(0.30, 0.82, 0.94),
		"mote_motion": "drift",
		"mote_count": 12,
		"bgm_path": "res://assets/audio/bgm_neo_metropolis.ogg",
	},
	{
		"id": "royaume_glace",
		"name": "Royaume Glacé",
		"short_name": "Glace",
		"badge": "❄",
		"tagline": "Marbre polaire givré, ardoise nordique & givre mat",
		"backdrop_path": "res://assets/ui/arenas/bg_royaume_glace.jpg",
		"backdrop_tint": Color(0.96, 0.98, 1.00, 1.0),
		"backdrop_sat": 0.88,
		"ui_color": Color(0.22, 0.64, 0.88),
		"ui_accent": Color(0.56, 0.90, 0.98),
		"bg_color": Color(0.24, 0.44, 0.66, 1.0),
		"ambient_color": Color(0.88, 0.93, 0.98, 1.0),
		"ambient_energy": 0.44,
		"dir_light_color": Color(1.0, 0.98, 0.94, 1.0),
		"dir_light_energy": 1.34,
		"tile_a": Color(0.81, 0.85, 0.89),
		"tile_b": Color(0.47, 0.55, 0.64),
		"grout_color": Color(0.18, 0.24, 0.31),
		"island_top_color": Color(0.52, 0.60, 0.69),
		"island_bottom_color": Color(0.30, 0.38, 0.48),
		"rim_color": Color(0.58, 0.65, 0.73),
		"border_glow_color": Color(0.48, 0.86, 0.96),
		"border_glow_energy": 0.0,
		"pillar_color": Color(0.64, 0.71, 0.78),
		"corner_prop_type": "brazier",
		"corner_glow_color": Color(0.52, 0.88, 0.98),
		"corner_light_color": Color(0.72, 0.92, 1.0),
		"corner_light_energy": 0.42,
		"mote_color": Color(0.88, 0.96, 1.0, 0.68),
		"mote_emission": Color(0.58, 0.88, 0.96),
		"mote_motion": "fall",
		"mote_count": 14,
		"bgm_path": "res://assets/audio/bgm_royaume_glace.ogg",
	},
	{
		"id": "jungle_royale",
		"name": "Jungle Royale",
		"short_name": "Jungle",
		"badge": "🌿",
		"tagline": "Calcaire maya doré, pierre jade & mousse naturelle",
		"backdrop_path": "res://assets/ui/arenas/bg_jungle_royale.jpg",
		"backdrop_tint": Color(0.98, 0.98, 0.94, 1.0),
		"backdrop_sat": 0.90,
		"ui_color": Color(0.24, 0.68, 0.36),
		"ui_accent": Color(0.94, 0.80, 0.30),
		"bg_color": Color(0.18, 0.36, 0.24, 1.0),
		"ambient_color": Color(0.90, 0.92, 0.84, 1.0),
		"ambient_energy": 0.44,
		"dir_light_color": Color(1.0, 0.96, 0.85, 1.0),
		"dir_light_energy": 1.38,
		"tile_a": Color(0.78, 0.73, 0.60),
		"tile_b": Color(0.46, 0.48, 0.40),
		"grout_color": Color(0.17, 0.20, 0.14),
		"island_top_color": Color(0.44, 0.48, 0.36),
		"island_bottom_color": Color(0.30, 0.28, 0.22),
		"rim_color": Color(0.58, 0.55, 0.44),
		"border_glow_color": Color(0.88, 0.74, 0.30),
		"border_glow_energy": 0.0,
		"pillar_color": Color(0.63, 0.60, 0.49),
		"corner_prop_type": "brazier",
		"corner_glow_color": Color(1.0, 0.70, 0.20),
		"corner_light_color": Color(1.0, 0.82, 0.44),
		"corner_light_energy": 0.45,
		"mote_color": Color(0.84, 0.96, 0.52, 0.64),
		"mote_emission": Color(0.68, 0.88, 0.34),
		"mote_motion": "drift",
		"mote_count": 12,
		"bgm_path": "res://assets/audio/bgm_jungle_royale.ogg",
	},
	{
		"id": "arene_galactique",
		"name": "Arène Galactique",
		"short_name": "Galactique",
		"badge": "🪐",
		"tagline": "Pierre météorite adoucie, basalte astral & filets stellaires",
		"backdrop_path": "res://assets/ui/arenas/bg_arene_galactique.jpg",
		"backdrop_tint": Color(0.93, 0.95, 0.99, 1.0),
		"backdrop_sat": 0.82,
		"ui_color": Color(0.36, 0.42, 0.82),
		"ui_accent": Color(0.38, 0.86, 0.96),
		"bg_color": Color(0.12, 0.14, 0.26, 1.0),
		"ambient_color": Color(0.84, 0.88, 0.96, 1.0),
		"ambient_energy": 0.44,
		"dir_light_color": Color(0.97, 0.98, 1.0, 1.0),
		"dir_light_energy": 1.36,
		"tile_a": Color(0.60, 0.62, 0.70),
		"tile_b": Color(0.35, 0.37, 0.45),
		"grout_color": Color(0.14, 0.16, 0.23),
		"island_top_color": Color(0.30, 0.32, 0.42),
		"island_bottom_color": Color(0.18, 0.19, 0.27),
		"rim_color": Color(0.44, 0.46, 0.56),
		"border_glow_color": Color(0.38, 0.82, 0.94),
		"border_glow_energy": 0.0,
		"pillar_color": Color(0.48, 0.50, 0.60),
		"corner_prop_type": "brazier",
		"corner_glow_color": Color(0.44, 0.86, 0.98),
		"corner_light_color": Color(0.66, 0.88, 1.0),
		"corner_light_energy": 0.44,
		"mote_color": Color(0.76, 0.92, 1.0, 0.64),
		"mote_emission": Color(0.36, 0.80, 0.94),
		"mote_motion": "orbit",
		"mote_count": 12,
		"bgm_path": "res://assets/audio/bgm_arene_galactique.ogg",
	},
]

static func normalize_arena_id(arena_id: String) -> String:
	if arena_id == "neo_city" or arena_id == "neo_metropolis":
		return "neo_metropolis"
	return arena_id

static func get_all_arenas() -> Array[Dictionary]:
	return ARENAS

static func is_valid_arena_id(arena_id: String) -> bool:
	var norm := normalize_arena_id(arena_id)
	for a in ARENAS:
		if str(a["id"]) == norm:
			return true
	return false

static func get_arena(arena_id: String) -> Dictionary:
	var norm := normalize_arena_id(arena_id)
	for a in ARENAS:
		if str(a["id"]) == norm:
			return a
	return ARENAS[0]

static func pick_random_arena(exclude_id: String = "") -> Dictionary:
	var norm_ex := normalize_arena_id(exclude_id)
	var pool: Array[Dictionary] = []
	for a in ARENAS:
		if str(a["id"]) != norm_ex:
			pool.append(a)
	if pool.is_empty():
		pool = ARENAS
	return pool[randi() % pool.size()]
