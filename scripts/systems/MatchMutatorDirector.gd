extends RefCounted
class_name MatchMutatorDirector

# ==============================================================================
# MAWA RIVALS — PROCEDURAL ARENA MUTATORS & MID-MATCH CATACLYSM ENGINE
# Every major league tier unlocks & combines fair-play rule twists so no two
# tours or high-tier races ever feel static or repetitive!
# ==============================================================================

const MUTATORS: Dictionary = {
	"rapid_erosion": {
		"id": "rapid_erosion",
		"name": "Érosion Rapide",
		"short": "Érosion",
		"icon": "🌪️",
		"min_tier": 2,
		"color": Color(0.96, 0.72, 0.24),
		"desc": "Les vieux murs s'effondrent au bout de 10 tours : impossible de camper !",
	},
	"gift_rain": {
		"id": "gift_rain",
		"name": "Pluie de Cadeaux",
		"short": "Cadeaux+",
		"icon": "🎁",
		"min_tier": 2,
		"color": Color(0.32, 0.94, 0.62),
		"desc": "+4 caisses mystères sur l'arène — guerre totale pour les bonus !",
	},
	"cursed_gifts": {
		"id": "cursed_gifts",
		"name": "Cadeaux Maudits",
		"short": "Maudits",
		"icon": "💣",
		"min_tier": 3,
		"color": Color(1.0, 0.34, 0.42),
		"desc": "35% des caisses explosent ou offrent un double pouvoir surprise !",
	},
	"blitz_clock": {
		"id": "blitz_clock",
		"name": "Chrono Blitz",
		"short": "Blitz",
		"icon": "⏱️",
		"min_tier": 2,
		"color": Color(1.0, 0.56, 0.16),
		"desc": "Temps par tour réduit : réfléchis vite sous pression !",
	},
	"wall_scarcity": {
		"id": "wall_scarcity",
		"name": "Pénurie de Murs",
		"short": "3 Murs",
		"icon": "🧱",
		"min_tier": 3,
		"color": Color(0.92, 0.46, 0.32),
		"desc": "Moins de murs au départ — chaque mur devient chirurgical.",
		"conflicts": ["fortress_walls"],
	},
	"fortress_walls": {
		"id": "fortress_walls",
		"name": "Forteresse",
		"short": "Murs+",
		"icon": "🏰",
		"min_tier": 4,
		"color": Color(0.46, 0.78, 1.0),
		"desc": "+2 murs au départ — labyrinthes impénétrables en perspective.",
		"conflicts": ["wall_scarcity"],
	},
	"eternal_eclipse": {
		"id": "eternal_eclipse",
		"name": "Éclipse Nocturne",
		"short": "Éclipse",
		"icon": "🌑",
		"min_tier": 5,
		"color": Color(0.68, 0.44, 1.0),
		"desc": "Nuit tactique permanente — les Fumigènes durent +1 tour.",
	},
	"midgame_cataclysm": {
		"id": "midgame_cataclysm",
		"name": "Coup de Grâce T10",
		"short": "T10 Chaos",
		"icon": "⚡",
		"min_tier": 5,
		"color": Color(1.0, 0.88, 0.24),
		"desc": "Au Tour 10, un événement frappe toute l'arène (Tempête / Coffre / Surcharge) !",
	},
}

static func get_mutator_count_for_tier(tier_index: int) -> int:
	if tier_index < 2:
		return 0 # Bronze & Argent stay clean & readable
	if tier_index <= 6:
		return 1 # Or -> Obsidienne: 1 procedural twist per race
	if tier_index <= 9:
		return 2 if (tier_index >= 8) else 1 # Maître: 1, Grand Maître/Légende: 2
	if tier_index <= 11:
		return 2 # Mythique & GOD: 2 active mutators
	# Infinite Ascension ★1+: 2 to 3 mutators scaling procedurally!
	return 3 if (tier_index >= 13) else 2

static func roll_mutators_for_match(
	tier_index: int,
	global_step: int,
	season_number: int,
	race_number: int,
	manual_difficulty_id: String = "auto_league"
) -> Array[Dictionary]:
	var count := get_mutator_count_for_tier(tier_index)
	if manual_difficulty_id == "detente":
		return []
	if manual_difficulty_id == "chaos":
		count = maxi(count, 2)
	if count <= 0:
		return []

	var rng := RandomNumberGenerator.new()
	rng.seed = int(season_number * 9973 + global_step * 313 + race_number * 97 + tier_index * 19 + 41)

	var pool: Array[String] = []
	for mid in MUTATORS:
		var m: Dictionary = MUTATORS[mid]
		if tier_index >= int(m.get("min_tier", 0)) or manual_difficulty_id == "chaos":
			pool.append(str(mid))

	# Deterministic Fisher-Yates shuffle
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := pool[i]
		pool[i] = pool[j]
		pool[j] = tmp

	var picked: Array[Dictionary] = []
	var picked_ids: Array[String] = []

	# Guarantee Turn-10 Midgame Cataclysm in Mythique/GOD/Ascension!
	if tier_index >= 10 and MUTATORS.has("midgame_cataclysm"):
		picked.append(MUTATORS["midgame_cataclysm"].duplicate(true))
		picked_ids.append("midgame_cataclysm")

	for mid in pool:
		if picked.size() >= count:
			break
		if mid in picked_ids:
			continue
		var m: Dictionary = MUTATORS[mid]
		var conflicts: Array = m.get("conflicts", [])
		var blocked := false
		for c in conflicts:
			if str(c) in picked_ids:
				blocked = true
				break
		if blocked:
			continue
		picked.append(m.duplicate(true))
		picked_ids.append(mid)

	return picked

static func has_mutator(mutators: Array, mutator_id: String) -> bool:
	for m in mutators:
		if m is Dictionary and str(m.get("id", "")) == mutator_id:
			return true
	return false

static func compute_starting_walls(base_walls: int, mutators: Array) -> int:
	if has_mutator(mutators, "wall_scarcity"):
		return maxi(3, base_walls - 2)
	if has_mutator(mutators, "fortress_walls"):
		return mini(8, base_walls + 2)
	return base_walls

static func compute_turn_duration(base_duration: float, tier_index: int, mutators: Array) -> float:
	var d := base_duration
	if has_mutator(mutators, "blitz_clock"):
		d = minf(d, 10.0 if tier_index >= 7 else 12.0)
	return clampf(d, 9.0, 30.0)

static func format_mutator_strip(mutators: Array) -> String:
	if mutators.is_empty():
		return ""
	var parts: Array[String] = []
	for m in mutators:
		if m is Dictionary:
			parts.append("%s %s" % [str(m.get("icon", "⚡")), str(m.get("short", m.get("name", "")))])
	return "  •  ".join(parts)
