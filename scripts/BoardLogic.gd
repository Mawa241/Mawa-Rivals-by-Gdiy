extends RefCounted
class_name BoardLogic

const GRID_SIZE: int = 9
const WALL_GRID: int = 8

# Wall sets: Dictionary mapping Vector2i(wx, wy) -> owner_id (int)
# Horizontal wall at (wx, wy): sits between row wy and wy+1, spanning cols wx and wx+1
# Vertical wall at (wx, wy): sits between col wx and wx+1, spanning rows wy and wy+1
var h_walls: Dictionary = {}
var v_walls: Dictionary = {}
# Temporary energy Laser Walls: tag ("h_x_y"|"v_x_y") -> {"key": Vector2i, "horizontal": bool, "owner": int, "turns_left": int}
var laser_walls: Dictionary = {}

# Players: Array of Dictionary:
# {id, name, display_name, color, accent, avatar, is_bot, pos: Vector2i, start_pos: Vector2i,
#  goal_axis: String ("y" or "x"), goal_val: int (0 or 8), walls_left: int,
#  powers: Array[String], stealth_turns: int, walls_placed: int, traps_triggered: int, powers_used: int}
var players: Array[Dictionary] = []
var finish_order: Array[int] = []

# Gifts: Dictionary mapping Vector2i -> String ("" = mystery gift, or specific power_id if revealed)
var gifts: Dictionary = {}

# Traps: Dictionary mapping Vector2i -> { "type": String ("banana"|"blackhole"), "owner": int }
var traps: Dictionary = {}

# Auto-Turrets (Mitrailleuses): Dictionary mapping Vector2i -> { "owner": int, "ammo": int }
var turrets: Dictionary = {}

# Living Arena Special Modifiers (optional per-arena signature mechanics!)
# Vector2i -> { "type": String, "pair": Vector2i, "active": bool, "used_by": Dictionary }
var arena_id: String = "ciel_eternel"
var arena_modifiers_enabled: bool = false
var team_mode: String = "ffa" # "ffa" | "2v2_cross" | "2v2_camp"
var team_mode_2v2: bool = false
var camp_rotation: int = 0 # 0=N->S, 1=E->W, 2=S->N, 3=W->E for Seat 0 / Team 0
var camp_mirror: bool = false
var arena_specials: Dictionary = {}
var modifier_turn_counter: int = 0
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var wall_placed_turn: Dictionary = {} # wall_tag -> turn_counter
var turn_counter: int = 0
var _stagnant_turns: int = 0
var _best_min_dist: int = 99
var wall_erosion_turns: int = 18
var stealth_bonus_turns: int = 0
var cursed_gifts_enabled: bool = false
var midgame_cataclysm_enabled: bool = false
var midgame_cataclysm_fired: bool = false
var _bfs_seen: PackedInt32Array = PackedInt32Array()
var _bfs_dist: PackedInt32Array = PackedInt32Array()
var _bfs_queue: PackedInt32Array = PackedInt32Array()
var _bfs_gen: int = 0

const DIRS: Array[Vector2i] = [
	Vector2i(0, -1), # Up / North
	Vector2i(0, 1),  # Down / South
	Vector2i(-1, 0), # Left / West
	Vector2i(1, 0),  # Right / East
]

static func rotate_grid_coord_cw(p: Vector2i, rot: int) -> Vector2i:
	match posmod(rot, 4):
		1:
			return Vector2i(GRID_SIZE - 1 - p.y, p.x)
		2:
			return Vector2i(GRID_SIZE - 1 - p.x, GRID_SIZE - 1 - p.y)
		3:
			return Vector2i(p.y, GRID_SIZE - 1 - p.x)
		_:
			return p

static func compute_camp_starts(
	slot_count: int,
	p_team_mode: String = "ffa",
	p_camp_rotation: int = 0,
	p_camp_mirror: bool = false
) -> Array[Dictionary]:
	var rot := posmod(p_camp_rotation, 4)
	var base_starts: Array[Dictionary]
	if p_team_mode == "2v2_camp" and slot_count >= 4:
		# 2v2 MÊME CAMP: 2 teammates start side-by-side on the SAME edge & share the SAME opposite finish side!
		# Turn cycle 0 -> 1 -> 2 -> 3 naturally alternates Team 0 -> Team 1 -> Team 0 -> Team 1 across all 4 rotated edges!
		base_starts = [
			{"pos": Vector2i(2, 0), "goal_axis": "y", "goal_val": 8},
			{"pos": Vector2i(2, 8), "goal_axis": "y", "goal_val": 0},
			{"pos": Vector2i(6, 0), "goal_axis": "y", "goal_val": 8},
			{"pos": Vector2i(6, 8), "goal_axis": "y", "goal_val": 0},
		]
	else:
		base_starts = [
			{"pos": Vector2i(4, 0), "goal_axis": "y", "goal_val": 8},
			{"pos": Vector2i(4, 8), "goal_axis": "y", "goal_val": 0},
			{"pos": Vector2i(0, 4), "goal_axis": "x", "goal_val": 8},
			{"pos": Vector2i(8, 4), "goal_axis": "x", "goal_val": 0},
		]
		if p_camp_mirror and p_team_mode == "ffa":
			var tmp := base_starts[2]
			base_starts[2] = base_starts[3]
			base_starts[3] = tmp

	var out: Array[Dictionary] = []
	var count := clampi(slot_count, 1, 4)
	for i in range(count):
		var b: Dictionary = base_starts[i]
		var rpos := rotate_grid_coord_cw(b["pos"] as Vector2i, rot)
		var gaxis := str(b["goal_axis"])
		var gval := int(b["goal_val"])
		var sample_goal := Vector2i(4, gval) if gaxis == "y" else Vector2i(gval, 4)
		var rgoal := rotate_grid_coord_cw(sample_goal, rot)
		var new_axis := gaxis if (rot % 2 == 0) else ("x" if gaxis == "y" else "y")
		var new_val := rgoal.y if new_axis == "y" else rgoal.x
		out.append({
			"pos": rpos,
			"goal_axis": new_axis,
			"goal_val": new_val,
		})
	return out

static func format_goal_edge_label(goal_axis: String, goal_val: int) -> String:
	if goal_axis == "y":
		return "Bord Sud" if goal_val == 8 else "Bord Nord"
	return "Bord Est" if goal_val == 8 else "Bord Ouest"

static func format_goal_arrow_label(goal_axis: String, goal_val: int) -> String:
	if goal_axis == "y":
		return "Bord Sud ▼" if goal_val == 8 else "Bord Nord ▲"
	return "Bord Est ▶" if goal_val == 8 else "Bord Ouest ◀"

static func format_start_side_label(goal_axis: String, goal_val: int) -> String:
	if goal_axis == "y":
		return "Nord (Haut)" if goal_val == 8 else "Sud (Bas)"
	return "Ouest (Gauche)" if goal_val == 8 else "Est (Droite)"

static func infer_camp_rotation_from_start(_start_pos: Vector2i, goal_axis: String, goal_val: int) -> int:
	if goal_axis == "y":
		return 0 if goal_val == 8 else 2
	return 1 if goal_val == 0 else 3

func setup_game(
	slots: Array[Dictionary],
	walls_per_player: int,
	powers_enabled: bool = true,
	p_arena_id: String = "ciel_eternel",
	p_modifiers_enabled: bool = false,
	p_rng_seed: int = 0,
	p_team_mode_2v2: bool = false,
	p_team_mode: String = "",
	p_camp_rotation: int = 0,
	p_camp_mirror: bool = false
) -> void:
	if p_rng_seed != 0:
		rng.seed = p_rng_seed
	else:
		rng.randomize()
	h_walls.clear()
	v_walls.clear()
	laser_walls.clear()
	wall_placed_turn.clear()
	turn_counter = 0
	_stagnant_turns = 0
	_best_min_dist = 99
	wall_erosion_turns = 18
	stealth_bonus_turns = 0
	cursed_gifts_enabled = false
	midgame_cataclysm_enabled = false
	midgame_cataclysm_fired = false
	players.clear()
	finish_order.clear()
	gifts.clear()
	traps.clear()
	turrets.clear()
	arena_specials.clear()
	arena_id = p_arena_id
	arena_modifiers_enabled = p_modifiers_enabled
	var resolved_tm := p_team_mode
	if resolved_tm.is_empty():
		resolved_tm = "2v2_cross" if p_team_mode_2v2 else "ffa"
	if slots.size() < 4 or not (resolved_tm in ["ffa", "2v2_cross", "2v2_camp"]):
		resolved_tm = "ffa"
	team_mode = resolved_tm
	team_mode_2v2 = (team_mode != "ffa")
	camp_rotation = posmod(p_camp_rotation, 4)
	camp_mirror = p_camp_mirror and (team_mode == "ffa")
	modifier_turn_counter = 0

	var starts := compute_camp_starts(slots.size(), team_mode, camp_rotation, camp_mirror)

	for i in range(slots.size()):
		var s := slots[i]
		var st := starts[i]
		var tid: int = (i % 2) if team_mode_2v2 else -1
		var tcol: Color = s.get("color", Color.WHITE)
		if team_mode == "2v2_camp" and tid >= 0:
			tcol = GameState.get_team_info(tid)["color"]
		players.append({
			"id": i,
			"team_id": tid,
			"team_color": tcol,
			"char_id": s.get("char_id", "bleu"),
			"name": s.get("name", "Joueur %d" % (i + 1)),
			"display_name": s.get("display_name", "Joueur %d" % (i + 1)),
			"color": s.get("color", Color.WHITE),
			"accent": s.get("accent", Color.WHITE),
			"avatar": s.get("avatar", ""),
			"is_bot": bool(s.get("is_bot", false)),
			"country": s.get("country", ""),
			"trophies": int(s.get("trophies", 0)),
			"ai_skill": float(s.get("ai_skill", 0.80)),
			"think_min": float(s.get("think_min", 0.65)),
			"think_max": float(s.get("think_max", 1.05)),
			"reply_min": float(s.get("reply_min", 0.50)),
			"reply_max": float(s.get("reply_max", 0.85)),
			"anim_tempo": float(s.get("anim_tempo", 1.0)),
			"wall_aggression": float(s.get("wall_aggression", 0.55)),
			"trap_chance": float(s.get("trap_chance", 0.72)),
			"cosmetics": (s.get("cosmetics", {}) as Dictionary).duplicate(true),
			"pos": st["pos"],
			"start_pos": st["pos"],
			"goal_axis": st["goal_axis"],
			"goal_val": st["goal_val"],
			"walls_left": walls_per_player,
			"powers": [],
			"stealth_turns": 0,
			"stealth_last_known_pos": st["pos"],
			"stunned_turns": 0,
			"frozen_turns": 0,
			"walls_placed": 0,
			"traps_triggered": 0,
			"powers_used": 0,
			"finished": false,
			"finish_rank": 0,
			"recent_positions": [st["pos"]],
		})

	if arena_modifiers_enabled:
		_init_arena_specials()

	if powers_enabled:
		spawn_initial_gifts(8)

func _init_arena_specials() -> void:
	arena_specials.clear()
	match arena_id:
		"ciel_eternel":
			for p in [Vector2i(2, 4), Vector2i(6, 4)]:
				arena_specials[p] = {"type": "wind_boost", "pair": Vector2i(-1, -1), "active": true, "used_by": {}, "max_uses": 3, "uses_left": 3}
		"mont_volcanique":
			arena_specials[Vector2i(3, 4)] = {"type": "magma_geyser", "pair": Vector2i(-1, -1), "active": true, "used_by": {}, "max_uses": 3, "uses_left": 3}
			arena_specials[Vector2i(5, 4)] = {"type": "magma_geyser", "pair": Vector2i(-1, -1), "active": false, "used_by": {}, "max_uses": 3, "uses_left": 3}
		"neo_metropolis":
			for p in [Vector2i(2, 2), Vector2i(6, 6)]:
				arena_specials[p] = {"type": "cyber_charge", "pair": Vector2i(-1, -1), "active": true, "used_by": {}, "max_uses": 2, "uses_left": 2}
		"royaume_glace":
			for p in [Vector2i(4, 2), Vector2i(4, 6)]:
				arena_specials[p] = {"type": "mirror_ice", "pair": Vector2i(-1, -1), "active": true, "used_by": {}, "max_uses": 3, "uses_left": 3}
		"jungle_royale":
			for p in [Vector2i(2, 6), Vector2i(6, 2)]:
				arena_specials[p] = {"type": "spring_vine", "pair": Vector2i(-1, -1), "active": true, "used_by": {}, "max_uses": 3, "uses_left": 3}
		"arene_galactique":
			arena_specials[Vector2i(1, 4)] = {"type": "star_portal", "pair": Vector2i(7, 4), "active": true, "used_by": {}, "max_uses": 3, "uses_left": 3}
			arena_specials[Vector2i(7, 4)] = {"type": "star_portal", "pair": Vector2i(1, 4), "active": true, "used_by": {}, "max_uses": 3, "uses_left": 3}
		"sanctuaire_sakura":
			for p in [Vector2i(2, 3), Vector2i(6, 5)]:
				arena_specials[p] = {"type": "sakura_breeze", "pair": Vector2i(-1, -1), "active": true, "used_by": {}, "max_uses": 3, "uses_left": 3}
		"machu_picchu":
			for p in [Vector2i(2, 4), Vector2i(6, 4)]:
				arena_specials[p] = {"type": "inca_terrace", "pair": Vector2i(-1, -1), "active": true, "used_by": {}, "max_uses": 3, "uses_left": 3}
		"pyramides_gizeh":
			for p in [Vector2i(3, 3), Vector2i(5, 5)]:
				arena_specials[p] = {"type": "pharaoh_seal", "pair": Vector2i(-1, -1), "active": true, "used_by": {}, "max_uses": 2, "uses_left": 2}
		"grande_muraille":
			for p in [Vector2i(2, 2), Vector2i(6, 6)]:
				arena_specials[p] = {"type": "dragon_bastion", "pair": Vector2i(-1, -1), "active": true, "used_by": {}, "max_uses": 2, "uses_left": 2}
		"taj_mahal":
			for p in [Vector2i(2, 5), Vector2i(6, 3)]:
				arena_specials[p] = {"type": "mughal_oasis", "pair": Vector2i(-1, -1), "active": true, "used_by": {}, "max_uses": 3, "uses_left": 3}
		"paris_eiffel":
			for p in [Vector2i(4, 2), Vector2i(4, 6)]:
				arena_specials[p] = {"type": "eiffel_spark", "pair": Vector2i(-1, -1), "active": true, "used_by": {}, "max_uses": 3, "uses_left": 3}
		"colisee_rome":
			for p in [Vector2i(3, 5), Vector2i(5, 3)]:
				arena_specials[p] = {"type": "gladiator_charge", "pair": Vector2i(-1, -1), "active": true, "used_by": {}, "max_uses": 2, "uses_left": 2}
		"canyon_petra":
			for p in [Vector2i(2, 6), Vector2i(6, 2)]:
				arena_specials[p] = {"type": "oasis_surge", "pair": Vector2i(-1, -1), "active": true, "used_by": {}, "max_uses": 3, "uses_left": 3}
		"cite_steampunk":
			for p in [Vector2i(2, 4), Vector2i(6, 4)]:
				arena_specials[p] = {"type": "steam_boost", "pair": Vector2i(-1, -1), "active": true, "used_by": {}, "max_uses": 3, "uses_left": 3}
		"observatoire_celeste", "archive_astrale", "vaisseau_amiral", "station_supernova":
			arena_specials[Vector2i(1, 4)] = {"type": "astral_portal", "pair": Vector2i(7, 4), "active": true, "used_by": {}, "max_uses": 3, "uses_left": 3}
			arena_specials[Vector2i(7, 4)] = {"type": "astral_portal", "pair": Vector2i(1, 4), "active": true, "used_by": {}, "max_uses": 3, "uses_left": 3}
		"atlantis_abysses", "cite_emeraude", "lagon_pirates", "atoll_corail":
			for p in [Vector2i(2, 5), Vector2i(6, 3)]:
				arena_specials[p] = {"type": "oasis_surge", "pair": Vector2i(-1, -1), "active": true, "used_by": {}, "max_uses": 3, "uses_left": 3}
		"base_lunaire", "colonie_mars":
			for p in [Vector2i(2, 4), Vector2i(6, 4)]:
				arena_specials[p] = {"type": "wind_boost", "pair": Vector2i(-1, -1), "active": true, "used_by": {}, "max_uses": 3, "uses_left": 3}
		"grotte_cristal", "bibliotheque_magique", "laboratoire_alchimie":
			for p in [Vector2i(2, 2), Vector2i(6, 6)]:
				arena_specials[p] = {"type": "cyber_charge", "pair": Vector2i(-1, -1), "active": true, "used_by": {}, "max_uses": 2, "uses_left": 2}
		"grotte_magma":
			arena_specials[Vector2i(3, 4)] = {"type": "magma_geyser", "pair": Vector2i(-1, -1), "active": true, "used_by": {}, "max_uses": 3, "uses_left": 3}
			arena_specials[Vector2i(5, 4)] = {"type": "magma_geyser", "pair": Vector2i(-1, -1), "active": false, "used_by": {}, "max_uses": 3, "uses_left": 3}
		"fjord_boreal":
			for p in [Vector2i(4, 2), Vector2i(4, 6)]:
				arena_specials[p] = {"type": "mirror_ice", "pair": Vector2i(-1, -1), "active": true, "used_by": {}, "max_uses": 3, "uses_left": 3}
		"sanctuaire_automne", "patisserie_royale", "table_festin":
			for p in [Vector2i(2, 3), Vector2i(6, 5)]:
				arena_specials[p] = {"type": "sakura_breeze", "pair": Vector2i(-1, -1), "active": true, "used_by": {}, "max_uses": 3, "uses_left": 3}
		"venise_canaux", "venise_carnaval", "olympe_soleil":
			for p in [Vector2i(4, 2), Vector2i(4, 6)]:
				arena_specials[p] = {"type": "eiffel_spark", "pair": Vector2i(-1, -1), "active": true, "used_by": {}, "max_uses": 3, "uses_left": 3}
		"chateau_royal", "savane_soleil", "canyon_rubis":
			for p in [Vector2i(3, 5), Vector2i(5, 3)]:
				arena_specials[p] = {"type": "gladiator_charge", "pair": Vector2i(-1, -1), "active": true, "used_by": {}, "max_uses": 2, "uses_left": 2}
		"temple_maya":
			for p in [Vector2i(2, 6), Vector2i(6, 2)]:
				arena_specials[p] = {"type": "spring_vine", "pair": Vector2i(-1, -1), "active": true, "used_by": {}, "max_uses": 3, "uses_left": 3}

func _consume_arena_special_charge(tile: Vector2i) -> Dictionary:
	if not arena_specials.has(tile):
		return {"uses_left": 0, "broken": false, "broken_tiles": []}
	var sp: Dictionary = arena_specials[tile]
	var rem: int = maxi(0, int(sp.get("uses_left", 1)) - 1)
	sp["uses_left"] = rem
	var pair: Vector2i = sp.get("pair", Vector2i(-1, -1))
	if pair != Vector2i(-1, -1) and arena_specials.has(pair):
		arena_specials[pair]["uses_left"] = rem
	var broken := (rem <= 0)
	var broken_tiles: Array[Vector2i] = []
	if broken:
		arena_specials.erase(tile)
		broken_tiles.append(tile)
		if pair != Vector2i(-1, -1) and arena_specials.has(pair):
			arena_specials.erase(pair)
			broken_tiles.append(pair)
	return {"uses_left": rem, "broken": broken, "broken_tiles": broken_tiles}

func record_player_move(player_id: int, pos: Vector2i) -> void:
	if player_id < 0 or player_id >= players.size():
		return
	var hist: Array = players[player_id].get("recent_positions", [])
	hist.append(pos)
	while hist.size() > 4:
		hist.pop_front()
	players[player_id]["recent_positions"] = hist

func tick_board_lifespans() -> Dictionary:
	turn_counter += 1
	var expired_traps: Array[Vector2i] = []
	var expired_turrets: Array[Vector2i] = []
	var eroded_walls: Array[Dictionary] = []

	# 1. Tick untriggered Traps lifespan (auto-expire after 10 turns so board never clogs!)
	for tpos in traps.keys():
		var tinfo: Dictionary = traps[tpos]
		var ttl: int = int(tinfo.get("ttl", 10)) - 1
		tinfo["ttl"] = ttl
		if ttl <= 0:
			traps.erase(tpos)
			expired_traps.append(tpos)

	# 2. Tick idle Turrets lifespan (auto-expire after 8 turns in addition to 3 ammo!)
	for tpos in turrets.keys():
		var tur: Dictionary = turrets[tpos]
		var ttl: int = int(tur.get("ttl", 8)) - 1
		tur["ttl"] = ttl
		if ttl <= 0:
			turrets.erase(tpos)
			expired_turrets.append(tpos)

	# 3. Anti-Stalemate Classic Wall Erosion:
	# Track progress; if players stagnate in a dense maze or a classic wall outlives 18 turns with >=10 walls,
	# the oldest classic wall erodes cleanly so NO match can EVER stall in a stalemate!
	var cur_min_dist := 99
	for pl in players:
		if bool(pl.get("finished", false)):
			continue
		var d := shortest_distance_to_goal(int(pl["id"]))
		if d >= 0 and d < cur_min_dist:
			cur_min_dist = d
	if cur_min_dist < _best_min_dist:
		_best_min_dist = cur_min_dist
		_stagnant_turns = 0
	else:
		_stagnant_turns += 1

	var classic_wall_count := 0
	var oldest_tag := ""
	var oldest_turn := 999999
	var oldest_key := Vector2i(-1, -1)
	var oldest_horiz := true
	for k in h_walls:
		var tag := make_wall_tag(k, true)
		if laser_walls.has(tag):
			continue
		classic_wall_count += 1
		var pt := int(wall_placed_turn.get(tag, 0))
		if pt < oldest_turn:
			oldest_turn = pt
			oldest_tag = tag
			oldest_key = k
			oldest_horiz = true
	for k in v_walls:
		var tag := make_wall_tag(k, false)
		if laser_walls.has(tag):
			continue
		classic_wall_count += 1
		var pt := int(wall_placed_turn.get(tag, 0))
		if pt < oldest_turn:
			oldest_turn = pt
			oldest_tag = tag
			oldest_key = k
			oldest_horiz = false

	var min_walls_erode := 4 if wall_erosion_turns <= 12 else 10
	var should_erode := (
		not oldest_tag.is_empty()
		and (
			(_stagnant_turns >= 6 and classic_wall_count >= 6)
			or (classic_wall_count >= min_walls_erode and (turn_counter - oldest_turn) >= wall_erosion_turns)
		)
	)
	if should_erode:
		remove_wall(oldest_key, oldest_horiz)
		eroded_walls.append({"key": oldest_key, "horizontal": oldest_horiz, "tag": oldest_tag})
		_stagnant_turns = 0

	return {
		"expired_traps": expired_traps,
		"expired_turrets": expired_turrets,
		"eroded_walls": eroded_walls,
	}

func apply_mutators(mutators: Array) -> void:
	wall_erosion_turns = 18
	stealth_bonus_turns = 0
	cursed_gifts_enabled = false
	midgame_cataclysm_enabled = false
	midgame_cataclysm_fired = false
	if mutators.is_empty():
		return
	if MatchMutatorDirector.has_mutator(mutators, "rapid_erosion"):
		wall_erosion_turns = 10
	if MatchMutatorDirector.has_mutator(mutators, "eternal_eclipse"):
		stealth_bonus_turns = 1
	if MatchMutatorDirector.has_mutator(mutators, "cursed_gifts"):
		cursed_gifts_enabled = true
	if MatchMutatorDirector.has_mutator(mutators, "midgame_cataclysm"):
		midgame_cataclysm_enabled = true
	if MatchMutatorDirector.has_mutator(mutators, "gift_rain"):
		for _i in range(4):
			spawn_single_gift()

func trigger_midgame_cataclysm() -> Dictionary:
	if not midgame_cataclysm_enabled or midgame_cataclysm_fired or turn_counter < 10:
		return {"triggered": false}
	midgame_cataclysm_fired = true
	var classic_walls: Array[Dictionary] = []
	for k in h_walls:
		var tg := make_wall_tag(k, true)
		if not laser_walls.has(tg):
			classic_walls.append({"key": k, "horizontal": true, "tag": tg})
	for k in v_walls:
		var tg := make_wall_tag(k, false)
		if not laser_walls.has(tg):
			classic_walls.append({"key": k, "horizontal": false, "tag": tg})

	var roll := rng.randi_range(0, 2)
	if roll == 0 and classic_walls.size() >= 2:
		var shattered: Array[Dictionary] = []
		for _n in range(mini(2, classic_walls.size())):
			var pick_i := rng.randi_range(0, classic_walls.size() - 1)
			var w: Dictionary = classic_walls[pick_i]
			classic_walls.remove_at(pick_i)
			remove_wall(w["key"], bool(w["horizontal"]))
			shattered.append(w)
		return {
			"triggered": true,
			"kind": "storm_shatter",
			"title": "⚡ TEMPÊTE D'ARÈNE (TOUR 10) !",
			"desc": "%d murs classiques volent en éclats !" % shattered.size(),
			"shattered_walls": shattered,
		}
	elif roll == 1:
		var center_cands: Array[Vector2i] = [Vector2i(4, 4), Vector2i(3, 4), Vector2i(5, 4), Vector2i(4, 3), Vector2i(4, 5)]
		var spawned := Vector2i(-1, -1)
		for cc in center_cands:
			if not gifts.has(cc) and not traps.has(cc) and not turrets.has(cc) and not is_tile_occupied(cc):
				gifts[cc] = ""
				spawned = cc
				break
		if spawned == Vector2i(-1, -1):
			spawned = spawn_single_gift()
		return {
			"triggered": true,
			"kind": "legendary_vault",
			"title": "🎁 COFFRE DU MILIEU (TOUR 10) !",
			"desc": "Un cadeau bonus surgit au cœur de l'arène !",
			"spawned_gift": spawned,
		}
	else:
		for pl in players:
			if not bool(pl.get("finished", false)):
				pl["walls_left"] = int(pl.get("walls_left", 0)) + 1
		return {
			"triggered": true,
			"kind": "tactical_surge",
			"title": "🧱 SURCHARGE TACTIQUE (TOUR 10) !",
			"desc": "Tous les joueurs en course reçoivent +1 Mur gratuit !",
		}

func tick_arena_modifiers() -> bool:
	if not arena_modifiers_enabled or arena_specials.is_empty():
		return false
	modifier_turn_counter += 1
	var changed := false
	if (arena_id == "mont_volcanique" or arena_id == "grotte_magma") and modifier_turn_counter % 2 == 0:
		for k in arena_specials:
			arena_specials[k]["active"] = not bool(arena_specials[k]["active"])
		changed = true
	return changed

func resolve_arena_special(player_id: int, tile: Vector2i, move_dir: Vector2i) -> Dictionary:
	if not arena_modifiers_enabled or not arena_specials.has(tile):
		return {"triggered": false}
	var sp: Dictionary = arena_specials[tile]
	var stype: String = str(sp.get("type", ""))
	var pl := players[player_id]
	var goal_dir := Vector2i.ZERO
	if str(pl["goal_axis"]) == "y":
		goal_dir = Vector2i(0, 1) if int(pl["goal_val"]) == 8 else Vector2i(0, -1)
	else:
		goal_dir = Vector2i(1, 0) if int(pl["goal_val"]) == 8 else Vector2i(-1, 0)

	var res: Dictionary = {"triggered": false}
	match stype:
		"wind_boost":
			var nxt := tile + goal_dir
			if is_in_bounds(nxt) and not is_blocked_between(tile, nxt) and not is_tile_occupied(nxt, player_id):
				res = {"triggered": true, "type": stype, "new_pos": nxt, "wall_bonus": 0, "spawn_gift": false, "color": Color(0.28, 0.94, 1.0), "toast": "💨 Vent Ascendant ! %s bondit de +1 case !"}
		"magma_geyser":
			if bool(sp.get("active", false)):
				# STRICT RULE: Magma Explosion ALWAYS knocks the victim BACK 3 tiles!
				var back := compute_pushback_tiles(player_id, 3)
				if back != tile:
					res = {"triggered": true, "type": stype, "new_pos": back, "wall_bonus": 0, "spawn_gift": false, "color": Color(1.0, 0.36, 0.08), "toast": "🌋 Explosion Magma ! %s recule de 3 cases !"}
		"cyber_charge":
			var used: Dictionary = sp["used_by"]
			if not used.has(player_id):
				used[player_id] = true
				pl["walls_left"] = int(pl["walls_left"]) + 1
				res = {"triggered": true, "type": stype, "new_pos": tile, "wall_bonus": 1, "spawn_gift": false, "color": Color(0.14, 0.94, 1.0), "toast": "⚡ Surcharge Cyber ! %s gagne +1 Mur gratuit !"}
		"mirror_ice":
			var slide_dir := Vector2i(signi(move_dir.x), signi(move_dir.y))
			if slide_dir.x != 0 and slide_dir.y != 0:
				slide_dir = goal_dir
			if slide_dir == Vector2i.ZERO:
				slide_dir = goal_dir
			var nxt := tile + slide_dir
			if is_in_bounds(nxt) and not is_blocked_between(tile, nxt) and not is_tile_occupied(nxt, player_id):
				res = {"triggered": true, "type": stype, "new_pos": nxt, "wall_bonus": 0, "spawn_gift": false, "color": Color(0.38, 0.94, 1.0), "toast": "❄ Glace Miroir ! %s glisse d'1 case supplémentaire !"}
		"spring_vine":
			var nxt := tile + goal_dir
			var dest := nxt if (is_in_bounds(nxt) and not is_blocked_between(tile, nxt) and not is_tile_occupied(nxt, player_id)) else tile
			res = {"triggered": true, "type": stype, "new_pos": dest, "wall_bonus": 0, "spawn_gift": true, "color": Color(0.24, 0.96, 0.38), "toast": "🌿 Liane Ressort ! %s rebondit et fait éclore un cadeau !"}
		"star_portal":
			var pair: Vector2i = sp.get("pair", Vector2i(-1, -1))
			if is_in_bounds(pair) and not is_tile_occupied(pair, player_id):
				res = {"triggered": true, "type": stype, "new_pos": pair, "wall_bonus": 0, "spawn_gift": false, "color": Color(0.76, 0.30, 1.0), "toast": "🪐 Portail Stellaire ! %s se téléporte de l'autre côté !"}
		"sakura_breeze":
			var nxt_s := tile + goal_dir
			var dest_s := nxt_s if (is_in_bounds(nxt_s) and not is_blocked_between(tile, nxt_s) and not is_tile_occupied(nxt_s, player_id)) else tile
			res = {"triggered": true, "type": stype, "new_pos": dest_s, "wall_bonus": 0, "spawn_gift": true, "color": Color(1.0, 0.58, 0.78), "toast": "🌸 Souffle Sakura ! %s glisse sur les pétales et fait éclore un cadeau !"}
		"inca_terrace":
			var nxt_i := tile + goal_dir
			if is_in_bounds(nxt_i) and not is_blocked_between(tile, nxt_i) and not is_tile_occupied(nxt_i, player_id):
				res = {"triggered": true, "type": stype, "new_pos": nxt_i, "wall_bonus": 0, "spawn_gift": false, "color": Color(0.32, 0.90, 0.44), "toast": "⛰ Élan des Andes ! %s gravit +1 case vers son camp !"}
		"pharaoh_seal":
			var used_p: Dictionary = sp["used_by"]
			var wg_p := 0
			if not used_p.has(player_id):
				used_p[player_id] = true
				pl["walls_left"] = int(pl["walls_left"]) + 1
				wg_p = 1
			var nxt_p := tile + goal_dir
			var dest_p := nxt_p if (is_in_bounds(nxt_p) and not is_blocked_between(tile, nxt_p) and not is_tile_occupied(nxt_p, player_id)) else tile
			if wg_p > 0 or dest_p != tile:
				res = {"triggered": true, "type": stype, "new_pos": dest_p, "wall_bonus": wg_p, "spawn_gift": false, "color": Color(0.98, 0.78, 0.24), "toast": "🏜 Sceau du Pharaon ! %s reçoit un mur doré et avance !"}
		"dragon_bastion":
			var used_d: Dictionary = sp["used_by"]
			if not used_d.has(player_id):
				used_d[player_id] = true
				pl["walls_left"] = int(pl["walls_left"]) + 1
				res = {"triggered": true, "type": stype, "new_pos": tile, "wall_bonus": 1, "spawn_gift": false, "color": Color(0.96, 0.48, 0.20), "toast": "🏯 Bastion du Dragon ! %s fortifie son stock (+1 Mur) !"}
		"mughal_oasis":
			var nxt_m := tile + goal_dir
			var dest_m := nxt_m if (is_in_bounds(nxt_m) and not is_blocked_between(tile, nxt_m) and not is_tile_occupied(nxt_m, player_id)) else tile
			res = {"triggered": true, "type": stype, "new_pos": dest_m, "wall_bonus": 0, "spawn_gift": true, "color": Color(0.98, 0.88, 0.54), "toast": "🕌 Bassin du Taj ! %s glisse et révèle un cadeau royal !"}
		"eiffel_spark":
			var nxt_e := tile + goal_dir
			if is_in_bounds(nxt_e) and not is_blocked_between(tile, nxt_e) and not is_tile_occupied(nxt_e, player_id):
				res = {"triggered": true, "type": stype, "new_pos": nxt_e, "wall_bonus": 0, "spawn_gift": false, "color": Color(0.98, 0.80, 0.30), "toast": "🗼 Éclat de Paris ! %s accélère de +1 case !"}
		"gladiator_charge":
			var used_r: Dictionary = sp["used_by"]
			var wg_r := 0
			if not used_r.has(player_id):
				used_r[player_id] = true
				pl["walls_left"] = int(pl["walls_left"]) + 1
				wg_r = 1
			var nxt_r := tile + goal_dir
			var dest_r := nxt_r if (is_in_bounds(nxt_r) and not is_blocked_between(tile, nxt_r) and not is_tile_occupied(nxt_r, player_id)) else tile
			if wg_r > 0 or dest_r != tile:
				res = {"triggered": true, "type": stype, "new_pos": dest_r, "wall_bonus": wg_r, "spawn_gift": false, "color": Color(0.95, 0.64, 0.24), "toast": "🏟 Charge du Colisée ! %s fonce avec +1 Mur !"}
		"oasis_surge":
			var nxt_o := tile + goal_dir
			var dest_o := nxt_o if (is_in_bounds(nxt_o) and not is_blocked_between(tile, nxt_o) and not is_tile_occupied(nxt_o, player_id)) else tile
			res = {"triggered": true, "type": stype, "new_pos": dest_o, "wall_bonus": 0, "spawn_gift": true, "color": Color(0.24, 0.90, 0.84), "toast": "🏺 Source de Pétra ! %s rebondit et fait surgir un cadeau !"}
		"steam_boost":
			var nxt_st := tile + goal_dir
			if is_in_bounds(nxt_st) and not is_blocked_between(tile, nxt_st) and not is_tile_occupied(nxt_st, player_id):
				res = {"triggered": true, "type": stype, "new_pos": nxt_st, "wall_bonus": 0, "spawn_gift": false, "color": Color(0.96, 0.72, 0.24), "toast": "⚙ Poussée Vapeur ! %s bondit de +1 case !"}
		"astral_portal":
			var pair_a: Vector2i = sp.get("pair", Vector2i(-1, -1))
			if is_in_bounds(pair_a) and not is_tile_occupied(pair_a, player_id):
				res = {"triggered": true, "type": stype, "new_pos": pair_a, "wall_bonus": 0, "spawn_gift": false, "color": Color(0.36, 0.76, 1.0), "toast": "🔭 Portail Astral ! %s traverse les constellations !"}

	if bool(res.get("triggered", false)):
		var dur := _consume_arena_special_charge(tile)
		res["uses_left"] = int(dur["uses_left"])
		res["broken"] = bool(dur["broken"])
		res["broken_tiles"] = dur["broken_tiles"]
	return res

func spawn_initial_gifts(count: int) -> void:
	var candidates: Array[Vector2i] = []
	for x in range(1, GRID_SIZE - 1):
		for y in range(1, GRID_SIZE - 1):
			var p := Vector2i(x, y)
			if p == Vector2i(4, 4):
				continue
			if not is_tile_occupied(p) and not gifts.has(p) and not traps.has(p) and not turrets.has(p) and not arena_specials.has(p):
				candidates.append(p)
	# Always put one exciting center gift!
	gifts[Vector2i(4, 4)] = ""
	# Deterministic Fisher-Yates shuffle using seeded board RNG (100% synced online!)
	for i in range(candidates.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := candidates[i]
		candidates[i] = candidates[j]
		candidates[j] = tmp
	var added := 1
	for c in candidates:
		if added >= count:
			break
		gifts[c] = ""
		added += 1

func spawn_single_gift() -> Vector2i:
	var candidates: Array[Vector2i] = []
	for x in range(1, GRID_SIZE - 1):
		for y in range(1, GRID_SIZE - 1):
			var p := Vector2i(x, y)
			if not is_tile_occupied(p) and not gifts.has(p) and not traps.has(p) and not turrets.has(p) and not arena_specials.has(p):
				candidates.append(p)
	if candidates.is_empty():
		return Vector2i(-1, -1)
	var chosen := candidates[rng.randi_range(0, candidates.size() - 1)]
	gifts[chosen] = ""
	return chosen

func maybe_respawn_gift() -> Vector2i:
	if gifts.size() >= 4:
		return Vector2i(-1, -1)
	var candidates: Array[Vector2i] = []
	for x in range(1, GRID_SIZE - 1):
		for y in range(1, GRID_SIZE - 1):
			var p := Vector2i(x, y)
			if not is_tile_occupied(p) and not gifts.has(p) and not traps.has(p) and not turrets.has(p):
				candidates.append(p)
	if candidates.is_empty():
		return Vector2i(-1, -1)
	var chosen := candidates[rng.randi_range(0, candidates.size() - 1)]
	gifts[chosen] = ""
	return chosen

func pick_random_power_id(power_keys: Array) -> String:
	if power_keys.is_empty():
		return "banana"
	return str(power_keys[rng.randi_range(0, power_keys.size() - 1)])

func is_in_bounds(p: Vector2i) -> bool:
	return p.x >= 0 and p.x < GRID_SIZE and p.y >= 0 and p.y < GRID_SIZE

func is_player_finished(player_id: int) -> bool:
	if player_id < 0 or player_id >= players.size():
		return true
	return bool(players[player_id].get("finished", false))

func get_unfinished_player_ids() -> Array[int]:
	var ids: Array[int] = []
	for pl in players:
		if not bool(pl.get("finished", false)):
			ids.append(int(pl["id"]))
	return ids

func mark_player_finished(player_id: int) -> int:
	if player_id < 0 or player_id >= players.size():
		return 0
	var pl := players[player_id]
	if bool(pl.get("finished", false)):
		return int(pl.get("finish_rank", 0))
	pl["finished"] = true
	finish_order.append(player_id)
	var rank := finish_order.size()
	pl["finish_rank"] = rank
	# Move logical position off-grid so finished players never block remaining players!
	pl["pos"] = Vector2i(-99, -99)
	return rank

func are_allies(pid_a: int, pid_b: int) -> bool:
	if not team_mode_2v2 or pid_a == pid_b:
		return false
	if pid_a < 0 or pid_a >= players.size() or pid_b < 0 or pid_b >= players.size():
		return false
	var ta: int = int(players[pid_a].get("team_id", -1))
	return ta >= 0 and ta == int(players[pid_b].get("team_id", -2))

func get_ally_id(pid: int) -> int:
	if not team_mode_2v2 or pid < 0 or pid >= players.size():
		return -1
	for pl in players:
		var oid: int = int(pl["id"])
		if oid != pid and are_allies(pid, oid):
			return oid
	return -1

func is_player_hidden_from(target_id: int, viewer_id: int) -> bool:
	if target_id < 0 or target_id >= players.size():
		return false
	if target_id == viewer_id or are_allies(target_id, viewer_id):
		return false
	return int(players[target_id].get("stealth_turns", 0)) > 0

func is_tile_occupied(p: Vector2i, ignore_player_id: int = -1, ignore_stealthed_for_viewer: int = -2) -> bool:
	for pl in players:
		if bool(pl.get("finished", false)):
			continue
		var pid: int = int(pl["id"])
		if pid == ignore_player_id:
			continue
		if ignore_stealthed_for_viewer != -2 and is_player_hidden_from(pid, ignore_stealthed_for_viewer):
			continue
		if pl["pos"] == p:
			return true
	return false

func get_player_at(p: Vector2i) -> int:
	for pl in players:
		if bool(pl.get("finished", false)):
			continue
		if pl["pos"] == p:
			return pl["id"]
	return -1

func is_goal_tile(player_id: int, p: Vector2i) -> bool:
	var pl := players[player_id]
	if pl["goal_axis"] == "y":
		return p.y == pl["goal_val"]
	return p.x == pl["goal_val"]

func is_blocked_between(a: Vector2i, b: Vector2i) -> bool:
	var d := b - a
	if absi(d.x) + absi(d.y) != 1:
		return true
	if d.y == 1:
		# Moving South from (a.x, a.y) to (a.x, a.y+1): blocked by h_wall at (a.x, a.y) or (a.x-1, a.y)
		return h_walls.has(Vector2i(a.x, a.y)) or h_walls.has(Vector2i(a.x - 1, a.y))
	elif d.y == -1:
		# Moving North from (a.x, a.y) to (a.x, a.y-1): blocked by h_wall at (a.x, a.y-1) or (a.x-1, a.y-1)
		return h_walls.has(Vector2i(a.x, a.y - 1)) or h_walls.has(Vector2i(a.x - 1, a.y - 1))
	elif d.x == 1:
		# Moving East from (a.x, a.y) to (a.x+1, a.y): blocked by v_wall at (a.x, a.y) or (a.x, a.y-1)
		return v_walls.has(Vector2i(a.x, a.y)) or v_walls.has(Vector2i(a.x, a.y - 1))
	else:
		# Moving West from (a.x, a.y) to (a.x-1, a.y): blocked by v_wall at (a.x-1, a.y) or (a.x-1, a.y-1)
		return v_walls.has(Vector2i(a.x - 1, a.y)) or v_walls.has(Vector2i(a.x - 1, a.y - 1))

func get_valid_moves(player_id: int, hide_stealthed_rivals: bool = false) -> Array[Vector2i]:
	var moves: Array[Vector2i] = []
	var origin: Vector2i = players[player_id]["pos"]
	var stealth_viewer := player_id if hide_stealthed_rivals else -2

	for dir in DIRS:
		var nxt := origin + dir
		if not is_in_bounds(nxt):
			continue
		if is_blocked_between(origin, nxt):
			continue
		if not is_tile_occupied(nxt, player_id, stealth_viewer):
			if not moves.has(nxt):
				moves.append(nxt)
		else:
			# Jump over adjacent visible rival
			var jump := nxt + dir
			if is_in_bounds(jump) and not is_blocked_between(nxt, jump) and not is_tile_occupied(jump, player_id, stealth_viewer):
				if not moves.has(jump):
					moves.append(jump)
			else:
				# Diagonal side-step around blocked rival
				var side_dirs: Array[Vector2i] = []
				if dir.x == 0:
					side_dirs = [Vector2i(-1, 0), Vector2i(1, 0)]
				else:
					side_dirs = [Vector2i(0, -1), Vector2i(0, 1)]
				for sd in side_dirs:
					var diag := nxt + sd
					if is_in_bounds(diag) and not is_blocked_between(nxt, diag) and not is_tile_occupied(diag, player_id, stealth_viewer):
						if not moves.has(diag):
							moves.append(diag)

	# ZERO-DEADLOCK MATHEMATICAL GUARANTEE:
	# 1) If boxed in by a rare 3-4 player corner sandwich, allow chain-vaulting through adjacent pawns
	# along non-wall edges to the closest unoccupied tile(s) so a player NEVER gets stuck with 0 moves!
	if moves.is_empty():
		var bfs_q: Array[Vector2i] = [origin]
		var visited: Dictionary = {origin: true}
		var q_head := 0
		while q_head < bfs_q.size() and moves.size() < 4:
			var cur := bfs_q[q_head]
			q_head += 1
			for d in DIRS:
				var nb := cur + d
				if not is_in_bounds(nb) or visited.has(nb) or is_blocked_between(cur, nb):
					continue
				visited[nb] = true
				if not is_tile_occupied(nb, player_id, stealth_viewer):
					moves.append(nb)
				else:
					bfs_q.append(nb)
	# 2) Ultimate emergency wall-hop fallback if every non-wall neighbor in a sealed pocket is occupied:
	# guarantees get_valid_moves() can NEVER return empty under any board configuration!
	if moves.is_empty():
		var hop_q: Array[Vector2i] = [origin]
		var hop_vis: Dictionary = {origin: true}
		var h_head := 0
		while h_head < hop_q.size() and moves.size() < 4:
			var cur := hop_q[h_head]
			h_head += 1
			for d in DIRS:
				var nb := cur + d
				if not is_in_bounds(nb) or hop_vis.has(nb):
					continue
				hop_vis[nb] = true
				if not is_tile_occupied(nb, player_id, stealth_viewer):
					moves.append(nb)
				else:
					hop_q.append(nb)
	return moves

static func make_wall_tag(k: Vector2i, is_horizontal: bool) -> String:
	return ("h_%d_%d" if is_horizontal else "v_%d_%d") % [k.x, k.y]

func is_laser_wall(k: Vector2i, is_horizontal: bool) -> bool:
	return laser_walls.has(make_wall_tag(k, is_horizontal))

func can_place_wall(wx: int, wy: int, is_horizontal: bool, player_id: int, is_laser: bool = false) -> Dictionary:
	if not is_laser and players[player_id]["walls_left"] <= 0:
		return {"ok": false, "reason": "Plus de murs disponibles !"}
	if wx < 0 or wx >= WALL_GRID or wy < 0 or wy >= WALL_GRID:
		return {"ok": false, "reason": "Hors du plateau."}
	var key := Vector2i(wx, wy)
	if is_horizontal:
		if h_walls.has(key) or h_walls.has(Vector2i(wx - 1, wy)) or h_walls.has(Vector2i(wx + 1, wy)):
			return {"ok": false, "reason": "Un mur occupe déjà cet emplacement."}
		if v_walls.has(key):
			return {"ok": false, "reason": "Impossible de croiser un autre mur."}
	else:
		if v_walls.has(key) or v_walls.has(Vector2i(wx, wy - 1)) or v_walls.has(Vector2i(wx, wy + 1)):
			return {"ok": false, "reason": "Un mur occupe déjà cet emplacement."}
		if h_walls.has(key):
			return {"ok": false, "reason": "Impossible de croiser un autre mur."}

	# Temporarily place and verify BFS reachability for EVERY player
	if is_horizontal:
		h_walls[key] = player_id
	else:
		v_walls[key] = player_id

	var all_reachable := true
	for pl in players:
		if bool(pl.get("finished", false)):
			continue
		if shortest_distance_to_goal(pl["id"]) < 0:
			all_reachable = false
			break

	# Revert temporary wall
	if is_horizontal:
		h_walls.erase(key)
	else:
		v_walls.erase(key)

	if not all_reachable:
		return {"ok": false, "reason": "Chemin bloqué ! Chaque joueur doit garder un accès."}
	return {"ok": true, "reason": ""}

func place_wall(wx: int, wy: int, is_horizontal: bool, player_id: int) -> bool:
	var check := can_place_wall(wx, wy, is_horizontal, player_id, false)
	if not check["ok"]:
		return false
	var key := Vector2i(wx, wy)
	if is_horizontal:
		h_walls[key] = player_id
	else:
		v_walls[key] = player_id
	wall_placed_turn[make_wall_tag(key, is_horizontal)] = turn_counter
	players[player_id]["walls_left"] -= 1
	players[player_id]["walls_placed"] += 1
	return true

func place_laser_wall(wx: int, wy: int, is_horizontal: bool, player_id: int, duration_turns: int = 3) -> bool:
	var check := can_place_wall(wx, wy, is_horizontal, player_id, true)
	if not check["ok"]:
		return false
	var key := Vector2i(wx, wy)
	if is_horizontal:
		h_walls[key] = player_id
	else:
		v_walls[key] = player_id
	var tag := make_wall_tag(key, is_horizontal)
	laser_walls[tag] = {
		"key": key,
		"horizontal": is_horizontal,
		"owner": player_id,
		"turns_left": duration_turns,
	}
	players[player_id]["walls_placed"] += 1
	return true

func tick_laser_walls(owner_id: int) -> Array[Dictionary]:
	var expired: Array[Dictionary] = []
	var to_remove: Array[String] = []
	for tag in laser_walls:
		var info: Dictionary = laser_walls[tag]
		if int(info.get("owner", -1)) == owner_id:
			var tl: int = int(info.get("turns_left", 1)) - 1
			info["turns_left"] = tl
			if tl <= 0:
				to_remove.append(tag)
				expired.append(info.duplicate(true))
	for tag in to_remove:
		var info: Dictionary = laser_walls[tag]
		var k: Vector2i = info["key"]
		var h: bool = bool(info["horizontal"])
		if h:
			h_walls.erase(k)
		else:
			v_walls.erase(k)
		laser_walls.erase(tag)
	return expired

func evaluate_wall_tactical_impact(wx: int, wy: int, is_horizontal: bool, actor_id: int, is_laser: bool = false) -> Dictionary:
	var check := can_place_wall(wx, wy, is_horizontal, actor_id, is_laser)
	if not check["ok"]:
		return {"ok": false, "reason": check["reason"], "best_rival_id": -1, "rival_delta": 0, "self_delta": 0}
	var prev_self := shortest_distance_to_goal(actor_id)
	var prev_rivals: Dictionary = {}
	for pl in players:
		var pid: int = int(pl["id"])
		if pid == actor_id or bool(pl.get("finished", false)) or is_player_hidden_from(pid, actor_id):
			continue
		prev_rivals[pid] = shortest_distance_to_goal(pid)

	var key := Vector2i(wx, wy)
	if is_horizontal:
		h_walls[key] = actor_id
	else:
		v_walls[key] = actor_id

	var new_self := shortest_distance_to_goal(actor_id)
	var best_rival := -1
	var best_delta := 0
	for pid in prev_rivals:
		var nd := shortest_distance_to_goal(int(pid))
		var d := nd - int(prev_rivals[pid])
		if d > best_delta:
			best_delta = d
			best_rival = int(pid)

	if is_horizontal:
		h_walls.erase(key)
	else:
		v_walls.erase(key)
	return {
		"ok": true,
		"reason": "",
		"best_rival_id": best_rival,
		"rival_delta": best_delta,
		"self_delta": new_self - prev_self,
	}

func can_target_rival_weapon(actor_id: int, rival_id: int) -> Dictionary:
	if rival_id < 0 or rival_id >= players.size() or rival_id == actor_id:
		return {"ok": false, "reason": "Cible invalide."}
	if are_allies(actor_id, rival_id):
		return {"ok": false, "reason": "Tu ne peux pas attaquer ton coéquipier !"}
	if bool(players[rival_id].get("finished", false)):
		return {"ok": false, "reason": "Ce joueur a déjà franchi la ligne !"}
	if is_player_hidden_from(rival_id, actor_id):
		return {"ok": false, "reason": "Impossible de viser un ninja invisible !"}
	return {"ok": true, "reason": ""}

func get_valid_teleport_tiles(player_id: int, max_range: int = 3) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if player_id < 0 or player_id >= players.size():
		return result
	var pos: Vector2i = players[player_id]["pos"]
	for d in DIRS:
		for step in range(1, max_range + 1):
			var cand: Vector2i = pos + d * step
			if not is_in_bounds(cand):
				break
			# Strictly unoccupied by any visible pawn (and no turret seated there!)
			if not is_tile_occupied(cand, player_id, player_id) and not turrets.has(cand):
				result.append(cand)
	return result

func compute_pushback_tiles(player_id: int, steps: int = 3) -> Vector2i:
	# STRICT RULE: Explosions (Dynamite / Magma) & Pistol shots ALWAYS knock target BACK exact `steps` (3) tiles!
	var pl := players[player_id]
	var cur: Vector2i = pl["pos"]
	var back_dir := Vector2i.ZERO
	if pl["goal_axis"] == "y":
		back_dir = Vector2i(0, -1) if int(pl["goal_val"]) == 8 else Vector2i(0, 1)
	else:
		back_dir = Vector2i(-1, 0) if int(pl["goal_val"]) == 8 else Vector2i(1, 0)

	var alt_dirs: Array[Vector2i] = []
	if back_dir.x == 0:
		alt_dirs = [back_dir, Vector2i(-1, 0), Vector2i(1, 0)]
	else:
		alt_dirs = [back_dir, Vector2i(0, -1), Vector2i(0, 1)]

	for _i in range(steps):
		var moved := false
		# Knockback blasts fly cleanly over low obstacles if needed, preferring open backward steps first
		for d in alt_dirs:
			var nxt := cur + d
			if is_in_bounds(nxt) and not is_blocked_between(cur, nxt) and not is_tile_occupied(nxt, player_id) and not turrets.has(nxt):
				cur = nxt
				moved = true
				break
		if not moved:
			# Fallback: even if a wall is behind the blasted pawn, explosive shockwave still throws them back over it!
			var direct_back := cur + back_dir
			if is_in_bounds(direct_back) and not is_tile_occupied(direct_back, player_id) and not turrets.has(direct_back):
				cur = direct_back
				moved = true
		if not moved:
			break
	return cur

func can_swap_with_rival(actor_id: int, rival_id: int) -> Dictionary:
	if rival_id < 0 or rival_id >= players.size() or rival_id == actor_id:
		return {"ok": false, "reason": "Cible invalide."}
	if are_allies(actor_id, rival_id):
		return {"ok": false, "reason": "Tu ne peux pas échanger avec ton coéquipier !"}
	if bool(players[rival_id].get("finished", false)):
		return {"ok": false, "reason": "Ce joueur a déjà franchi la ligne !"}
	if is_player_hidden_from(rival_id, actor_id):
		return {"ok": false, "reason": "Impossible de cibler un ninja invisible !"}
	# Fair competitive counterplay: a player at 1 step from victory has Finish-Line Shield against Swap!
	var rdist := shortest_distance_to_goal(rival_id)
	if rdist >= 0 and rdist <= 1:
		return {"ok": false, "reason": "%s est protégé à 1 case de la victoire !" % str(players[rival_id]["name"])}
	return {"ok": true, "reason": ""}

func get_adjacent_walls(pos: Vector2i, include_laser: bool = true) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var seen: Dictionary = {}
	# Check horizontal walls touching pos (above: y-1, below: y)
	for dy in [-1, 0]:
		for dx in [-1, 0]:
			var k := Vector2i(pos.x + dx, pos.y + dy)
			if h_walls.has(k):
				var tag := "h_%d_%d" % [k.x, k.y]
				var is_las := laser_walls.has(tag)
				if not include_laser and is_las:
					continue
				if not seen.has(tag):
					seen[tag] = true
					result.append({"key": k, "horizontal": true, "owner": h_walls[k], "is_laser": is_las})
	# Check vertical walls touching pos (left: x-1, right: x)
	for dx in [-1, 0]:
		for dy in [-1, 0]:
			var k := Vector2i(pos.x + dx, pos.y + dy)
			if v_walls.has(k):
				var tag := "v_%d_%d" % [k.x, k.y]
				var is_las := laser_walls.has(tag)
				if not include_laser and is_las:
					continue
				if not seen.has(tag):
					seen[tag] = true
					result.append({"key": k, "horizontal": false, "owner": v_walls[k], "is_laser": is_las})
	return result

func remove_wall(key: Vector2i, is_horizontal: bool) -> bool:
	var tag := make_wall_tag(key, is_horizontal)
	laser_walls.erase(tag)
	wall_placed_turn.erase(tag)
	if is_horizontal and h_walls.has(key):
		h_walls.erase(key)
		return true
	if not is_horizontal and v_walls.has(key):
		v_walls.erase(key)
		return true
	return false

func get_player_walls(player_id: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for k in h_walls:
		if int(h_walls[k]) == player_id and not laser_walls.has(make_wall_tag(k, true)):
			result.append({"key": k, "horizontal": true, "owner": player_id})
	for k in v_walls:
		if int(v_walls[k]) == player_id and not laser_walls.has(make_wall_tag(k, false)):
			result.append({"key": k, "horizontal": false, "owner": player_id})
	return result

func retrieve_own_wall(key: Vector2i, is_horizontal: bool, player_id: int) -> bool:
	if player_id < 0 or player_id >= players.size():
		return false
	if int(players[player_id]["walls_left"]) > 0:
		return false
	if is_horizontal and h_walls.has(key) and int(h_walls[key]) == player_id:
		h_walls.erase(key)
		wall_placed_turn.erase(make_wall_tag(key, true))
		players[player_id]["walls_left"] += 1
		return true
	if not is_horizontal and v_walls.has(key) and int(v_walls[key]) == player_id:
		v_walls.erase(key)
		wall_placed_turn.erase(make_wall_tag(key, false))
		players[player_id]["walls_left"] += 1
		return true
	return false

func shortest_path_to_goal(player_id: int) -> Array[Vector2i]:
	if player_id < 0 or player_id >= players.size() or bool(players[player_id].get("finished", false)):
		return []
	var start: Vector2i = players[player_id]["pos"]
	if not is_in_bounds(start):
		return []
	if is_goal_tile(player_id, start):
		return [start]
	var queue: Array[Vector2i] = [start]
	var came_from: Dictionary = {start: start}
	var head := 0
	var goal_found := Vector2i(-1, -1)

	while head < queue.size():
		var cur := queue[head]
		head += 1
		if is_goal_tile(player_id, cur):
			goal_found = cur
			break
		for dir in DIRS:
			var nxt := cur + dir
			if not is_in_bounds(nxt):
				continue
			if came_from.has(nxt):
				continue
			if is_blocked_between(cur, nxt):
				continue
			came_from[nxt] = cur
			queue.append(nxt)

	if goal_found == Vector2i(-1, -1):
		return []

	var path: Array[Vector2i] = []
	var node := goal_found
	while node != start:
		path.append(node)
		node = came_from[node]
	path.append(start)
	path.reverse()
	return path

func shortest_distance_to_goal(player_id: int) -> int:
	if player_id < 0 or player_id >= players.size() or bool(players[player_id].get("finished", false)):
		return -1
	var pl: Dictionary = players[player_id]
	var start: Vector2i = pl["pos"]
	if start.x < 0 or start.x >= GRID_SIZE or start.y < 0 or start.y >= GRID_SIZE:
		return -1
	var goal_is_y: bool = (pl["goal_axis"] == "y")
	var goal_val: int = int(pl["goal_val"])
	if goal_is_y:
		if start.y == goal_val:
			return 0
		if h_walls.is_empty():
			return absi(start.y - goal_val)
	else:
		if start.x == goal_val:
			return 0
		if v_walls.is_empty():
			return absi(start.x - goal_val)

	if _bfs_seen.size() != 81:
		_bfs_seen.resize(81)
		_bfs_dist.resize(81)
		_bfs_queue.resize(81)
		_bfs_seen.fill(0)
		_bfs_gen = 0
	_bfs_gen += 1
	if _bfs_gen >= 2000000000:
		_bfs_seen.fill(0)
		_bfs_gen = 1
	var gen := _bfs_gen
	var start_idx := start.y * 9 + start.x
	_bfs_seen[start_idx] = gen
	_bfs_dist[start_idx] = 0
	_bfs_queue[0] = start_idx
	var head := 0
	var tail := 1
	var has_h := not h_walls.is_empty()
	var has_v := not v_walls.is_empty()

	while head < tail:
		var idx := _bfs_queue[head]
		head += 1
		var cx := idx % 9
		var cy := int(idx / 9)
		var nd := _bfs_dist[idx] + 1

		# South (cy + 1)
		if cy < 8:
			var nidx := idx + 9
			if _bfs_seen[nidx] != gen and (not has_h or (not h_walls.has(Vector2i(cx, cy)) and not h_walls.has(Vector2i(cx - 1, cy)))):
				if goal_is_y and (cy + 1) == goal_val:
					return nd
				_bfs_seen[nidx] = gen
				_bfs_dist[nidx] = nd
				_bfs_queue[tail] = nidx
				tail += 1
		# North (cy - 1)
		if cy > 0:
			var nidx := idx - 9
			if _bfs_seen[nidx] != gen and (not has_h or (not h_walls.has(Vector2i(cx, cy - 1)) and not h_walls.has(Vector2i(cx - 1, cy - 1)))):
				if goal_is_y and (cy - 1) == goal_val:
					return nd
				_bfs_seen[nidx] = gen
				_bfs_dist[nidx] = nd
				_bfs_queue[tail] = nidx
				tail += 1
		# East (cx + 1)
		if cx < 8:
			var nidx := idx + 1
			if _bfs_seen[nidx] != gen and (not has_v or (not v_walls.has(Vector2i(cx, cy)) and not v_walls.has(Vector2i(cx, cy - 1)))):
				if (not goal_is_y) and (cx + 1) == goal_val:
					return nd
				_bfs_seen[nidx] = gen
				_bfs_dist[nidx] = nd
				_bfs_queue[tail] = nidx
				tail += 1
		# West (cx - 1)
		if cx > 0:
			var nidx := idx - 1
			if _bfs_seen[nidx] != gen and (not has_v or (not v_walls.has(Vector2i(cx - 1, cy)) and not v_walls.has(Vector2i(cx - 1, cy - 1)))):
				if (not goal_is_y) and (cx - 1) == goal_val:
					return nd
				_bfs_seen[nidx] = gen
				_bfs_dist[nidx] = nd
				_bfs_queue[tail] = nidx
				tail += 1
	return -1

func compute_banana_slip_target(player_id: int, steps: int = 3) -> Vector2i:
	var pl := players[player_id]
	var cur: Vector2i = pl["pos"]
	var back_dir := Vector2i.ZERO
	if pl["goal_axis"] == "y":
		back_dir = Vector2i(0, -1) if pl["goal_val"] == 8 else Vector2i(0, 1)
	else:
		back_dir = Vector2i(-1, 0) if pl["goal_val"] == 8 else Vector2i(1, 0)

	var alt_dirs: Array[Vector2i] = []
	if back_dir.x == 0:
		alt_dirs = [back_dir, Vector2i(-1, 0), Vector2i(1, 0)]
	else:
		alt_dirs = [back_dir, Vector2i(0, -1), Vector2i(0, 1)]

	for _i in range(steps):
		var moved := false
		for d in alt_dirs:
			var nxt := cur + d
			if is_in_bounds(nxt) and not is_blocked_between(cur, nxt) and not is_tile_occupied(nxt, player_id):
				cur = nxt
				moved = true
				break
		if not moved:
			break
	return cur

func compute_blackhole_target(player_id: int, _max_pullback: int = 99) -> Vector2i:
	# STRICT RULE: Falling into ANY Hole or Black Hole ALWAYS returns the player to their exact starting tile!
	var pl := players[player_id]
	var start: Vector2i = pl["start_pos"]
	if not is_tile_occupied(start, player_id) and not turrets.has(start):
		return start
	# If starting tile is occupied, pick the nearest free tile on their starting edge
	var best := start
	var best_dist := 999
	for i in range(GRID_SIZE):
		var cand := Vector2i(i, start.y) if pl["goal_axis"] == "y" else Vector2i(start.x, i)
		if not is_tile_occupied(cand, player_id) and not turrets.has(cand):
			var dist := absi(cand.x - start.x) + absi(cand.y - start.y)
			if dist < best_dist:
				best_dist = dist
				best = cand
	return best

func can_place_trap_at(tile: Vector2i, viewer_id: int = -2, allow_under_gift: bool = true) -> bool:
	if not is_in_bounds(tile):
		return false
	# Ignore hidden stealthed ninjas when viewer_id >= 0 so trap hovering NEVER leaks ninja position!
	if is_tile_occupied(tile, -1, viewer_id):
		return false
	if traps.has(tile) or turrets.has(tile) or arena_specials.has(tile):
		return false
	if not allow_under_gift and gifts.has(tile):
		return false
	return true

func get_turrets_in_range(pos: Vector2i, target_player_id: int) -> Array[Vector2i]:
	var hits: Array[Vector2i] = []
	for tpos in turrets:
		var tinfo: Dictionary = turrets[tpos]
		var owner_id: int = int(tinfo["owner"])
		if owner_id == target_player_id or are_allies(owner_id, target_player_id):
			continue
		# Auto-turrets CANNOT lock onto an invisible stealthed ninja!
		if is_player_hidden_from(target_player_id, owner_id):
			continue
		if absi(pos.x - tpos.x) <= 1 and absi(pos.y - tpos.y) <= 1:
			hits.append(tpos)
	return hits

func get_rivals_in_turret_range(turret_tile: Vector2i, owner_id: int) -> Array[int]:
	var targets: Array[int] = []
	for pl in players:
		if bool(pl.get("finished", false)):
			continue
		var pid: int = int(pl["id"])
		if pid == owner_id or are_allies(owner_id, pid):
			continue
		# Auto-turrets CANNOT detect invisible stealthed ninjas!
		if is_player_hidden_from(pid, owner_id):
			continue
		var p: Vector2i = pl["pos"]
		if absi(p.x - turret_tile.x) <= 1 and absi(p.y - turret_tile.y) <= 1:
			targets.append(pid)
	return targets

func compute_turret_knockback(player_id: int, turret_tile: Vector2i) -> Vector2i:
	var pl := players[player_id]
	var cur: Vector2i = pl["pos"]
	var away := cur - turret_tile
	var pref_dirs: Array[Vector2i] = []
	if away.x != 0:
		pref_dirs.append(Vector2i(signi(away.x), 0))
	if away.y != 0:
		pref_dirs.append(Vector2i(0, signi(away.y)))
	# Also push back toward their starting edge as fallback
	if pl["goal_axis"] == "y":
		pref_dirs.append(Vector2i(0, -1) if pl["goal_val"] == 8 else Vector2i(0, 1))
	else:
		pref_dirs.append(Vector2i(-1, 0) if pl["goal_val"] == 8 else Vector2i(1, 0))
	for d in DIRS:
		if not pref_dirs.has(d):
			pref_dirs.append(d)

	# Try pushing 2 steps away from turret
	for _step in range(2):
		var moved := false
		for d in pref_dirs:
			var nxt := cur + d
			if is_in_bounds(nxt) and not is_blocked_between(cur, nxt) and not is_tile_occupied(nxt, player_id) and not turrets.has(nxt):
				cur = nxt
				moved = true
				break
		if not moved:
			break
	return cur
