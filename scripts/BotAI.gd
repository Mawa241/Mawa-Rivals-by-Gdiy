extends RefCounted
class_name BotAI

# ==============================================================================
# MAWA RIVALS — GRANDMASTER ADVERSARIAL, PSYCHOLOGICAL & COALITION AI ENGINE
# - Scales smoothly from Bronze (learnable, human-like) to Légende MAWA (ruthless
#   2-3 ply lookahead Quoridor Grandmaster + 12-power tactical mastery)
# - 6 Distinct Archetypes via BotDiplomacyDirector:
#     SPRINTER, TORMENTOR, SCHEMER, CHAOS, VENGEFUL, PREDATOR
# - Multi-bot Coalition Pincer Wall/Trap coordination (2 bots box you in!)
# - Adversarial Corridor Vulnerability Check (avoids walkable dead-end traps!)
# - Clutch Wall Conservation ("Save-for-Kill") & Anti-Pattern Bluff Variance
# - Strict < 2 ms per turn mobile/old-PC performance budget
# ==============================================================================

static func _get_diff_profile(bot: Dictionary, diplomacy: BotDiplomacyDirector) -> Dictionary:
	if diplomacy != null:
		var bp := diplomacy.get_bot_profile(int(bot.get("id", 0)))
		var tp := diplomacy.table_profile
		var d: int = int(bp.get("depth", tp.get("depth", 2)))
		return {
			"id": "league_%d" % int(tp.get("league_index", 1)),
			"skill": float(bp.get("skill", tp.get("skill", 0.80))),
			"depth": d,
			"depth2": d >= 2,
			"depth3": d >= 3,
			"wall_mult": float(tp.get("wall_mult", 1.05)),
			"trap_mult": float(tp.get("trap_mult", 1.12)),
		}
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		var gs := tree.root.get_node_or_null("GameState")
		if gs != null and gs.has_method("get_bot_difficulty_profile"):
			return gs.get_bot_difficulty_profile()
	return {"id": "stratege", "skill": float(bot.get("ai_skill", 0.88)), "depth": 2, "depth2": true, "depth3": false, "wall_mult": 1.08, "trap_mult": 1.15}

static func _is_protected_partner(logic: BoardLogic, bot_id: int, other_id: int, diplomacy: BotDiplomacyDirector) -> bool:
	if logic.are_allies(bot_id, other_id):
		return true
	if diplomacy != null and diplomacy.is_in_coalition(bot_id) and diplomacy.is_in_coalition(other_id):
		return true
	return false

# Pick the bot's primary tactical victim based on Archetype, Coalition, Grudge & Threat!
static func _select_primary_target(
	logic: BoardLogic,
	bot_id: int,
	diplomacy: BotDiplomacyDirector,
	arch_id: String,
	cruelty: float
) -> Dictionary:
	# 1. Active Coalition overrides target (focus fire together!)
	if diplomacy != null and diplomacy.is_in_coalition(bot_id):
		var ctarget := diplomacy.coalition_target
		if ctarget >= 0 and ctarget < logic.players.size() and ctarget != bot_id:
			if not bool(logic.players[ctarget].get("finished", false)) and not logic.is_player_hidden_from(ctarget, bot_id):
				var cp := logic.shortest_path_to_goal(ctarget)
				if not cp.is_empty():
					return {"id": ctarget, "dist": cp.size() - 1, "path": cp, "reason": "coalition"}

	# 2. VENGEFUL archetype prioritizes sworn grudge enemy unless someone else is 1 step from winning!
	var grudge_id := diplomacy.get_top_grudge_target(bot_id, logic) if diplomacy != null else -1

	var best_id := -1
	var best_threat := -9999.0
	var best_dist := 999
	var best_path: Array[Vector2i] = []

	for pl in logic.players:
		var oid: int = int(pl["id"])
		if oid == bot_id or bool(pl.get("finished", false)) or logic.are_allies(bot_id, oid):
			continue
		if logic.is_player_hidden_from(oid, bot_id):
			continue
		var p := logic.shortest_path_to_goal(oid)
		var d := (p.size() - 1) if not p.is_empty() else 99
		var is_human := not bool(pl.get("is_bot", true))

		# Base threat = proximity to winning
		var threat := 30.0 - float(d) * 3.4
		if d <= 2:
			threat += 18.0 # Emergency match-point threat ALWAYS commands respect!
		elif d == 3:
			threat += 7.0

		# Personality target skewing
		var gr := diplomacy.get_grudge(bot_id, oid) if diplomacy != null else 0.0
		if arch_id == "TORMENTOR":
			# Tormentor LOVES tormenting the human (and high-value targets) even if another bot is 1 tile closer!
			if is_human:
				threat += 9.5 + cruelty * 4.0
			threat += gr * 1.4
		elif arch_id == "VENGEFUL":
			if oid == grudge_id:
				threat += 14.0 + gr * 2.2
			else:
				threat += gr * 1.6
		elif arch_id == "SCHEMER":
			if is_human and d <= 6:
				threat += 4.5
			threat += float((pl.get("powers", []) as Array).size()) * 1.6
		elif arch_id == "CHAOS":
			threat += randf_range(-4.5, 7.5)
		elif arch_id == "PREDATOR":
			# Evaluates real danger: proximity + walls remaining + powers held!
			threat += float(int(pl.get("walls_left", 0))) * 0.45 + float((pl.get("powers", []) as Array).size()) * 1.2
			if is_human and diplomacy != null and bool(diplomacy.table_profile.get("player_is_hot", false)):
				threat += 3.5

		# Temporary coalition partner receives reduced hostility while pact holds
		if _is_protected_partner(logic, bot_id, oid, diplomacy):
			threat -= 16.0

		if threat > best_threat:
			best_threat = threat
			best_id = oid
			best_dist = d
			best_path = p

	return {"id": best_id, "dist": best_dist, "path": best_path, "reason": arch_id.to_lower()}

# Fast O(1) geometric wall availability check (0 BFS!)
static func _is_wall_geom_free(logic: BoardLogic, wx: int, wy: int, horiz: bool) -> bool:
	if wx < 0 or wx >= BoardLogic.WALL_GRID or wy < 0 or wy >= BoardLogic.WALL_GRID:
		return false
	var k := Vector2i(wx, wy)
	if horiz:
		return not logic.h_walls.has(k) and not logic.h_walls.has(Vector2i(wx - 1, wy)) and not logic.h_walls.has(Vector2i(wx + 1, wy)) and not logic.v_walls.has(k)
	return not logic.v_walls.has(k) and not logic.v_walls.has(Vector2i(wx, wy - 1)) and not logic.v_walls.has(Vector2i(wx, wy + 1)) and not logic.h_walls.has(k)

# Collect the exact 2 walls that directly sever a single orthogonal step a -> b!
static func _append_blocking_walls_for_edge(a: Vector2i, b: Vector2i, out: Array[Dictionary], seen: Dictionary) -> void:
	if a.y == b.y:
		var mx := mini(a.x, b.x)
		for wy: int in [a.y - 1, a.y]:
			if mx >= 0 and mx < BoardLogic.WALL_GRID and wy >= 0 and wy < BoardLogic.WALL_GRID:
				var tag := "v_%d_%d" % [mx, wy]
				if not seen.has(tag):
					seen[tag] = true
					out.append({"wx": mx, "wy": wy, "horizontal": false})
	elif a.x == b.x:
		var my := mini(a.y, b.y)
		for wx: int in [a.x - 1, a.x]:
			if wx >= 0 and wx < BoardLogic.WALL_GRID and my >= 0 and my < BoardLogic.WALL_GRID:
				var tag := "h_%d_%d" % [wx, my]
				if not seen.has(tag):
					seen[tag] = true
					out.append({"wx": wx, "wy": my, "horizontal": true})

# Fast Depth-2/3 Adversarial Corridor Vulnerability Probe:
# Checks how badly a single rival wall severing the next 2 steps ahead can hurt `subject_id` (<= 4 walls)!
static func _worst_single_wall_detour_against(logic: BoardLogic, subject_id: int, base_dist: int) -> int:
	var sp := logic.shortest_path_to_goal(subject_id)
	if sp.size() < 2:
		return 0
	var worst := 0
	var edge_walls: Array[Dictionary] = []
	var tested: Dictionary = {}
	for si in range(mini(2, sp.size() - 1)):
		_append_blocking_walls_for_edge(sp[si], sp[si + 1], edge_walls, tested)
	for ew in edge_walls:
		var wx: int = int(ew["wx"])
		var wy: int = int(ew["wy"])
		var horiz: bool = bool(ew["horizontal"])
		if not _is_wall_geom_free(logic, wx, wy, horiz):
			continue
		var k := Vector2i(wx, wy)
		if horiz:
			logic.h_walls[k] = -2
		else:
			logic.v_walls[k] = -2
		var nd := logic.shortest_distance_to_goal(subject_id)
		if horiz:
			logic.h_walls.erase(k)
		else:
			logic.v_walls.erase(k)
		if nd > 0:
			var det := nd - base_dist
			if det > worst:
				worst = det
	return worst

static func _find_best_wall_for_target(
	logic: BoardLogic,
	bot_id: int,
	target_id: int,
	target_dist: int,
	target_path: Array[Vector2i],
	my_dist: int,
	is_laser: bool,
	depth: int,
	diplomacy: BotDiplomacyDirector,
	cruelty: float
) -> Dictionary:
	var use_depth2 := depth >= 2
	var use_depth3 := depth >= 3
	var best_wall: Dictionary = {}
	var best_score: float = (0.45 if cruelty >= 0.85 else 0.72) if not is_laser else 0.90

	var candidate_walls: Array[Dictionary] = []
	var seen_w: Dictionary = {}
	var max_steps := mini(target_path.size() - 1, 6 if use_depth3 else (5 if use_depth2 else 3))
	for step_i in range(max_steps):
		_append_blocking_walls_for_edge(target_path[step_i], target_path[step_i + 1], candidate_walls, seen_w)

	# Coalition Pincer Synergy: also test scissor walls chaining right next to partner's last wall!
	if diplomacy != null and diplomacy.is_in_coalition(bot_id) and diplomacy.coalition_last_wall_cell != Vector2i(-1, -1):
		var pc := diplomacy.coalition_last_wall_cell
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nwx := pc.x + d.x
			var nwy := pc.y + d.y
			if nwx >= 0 and nwx < BoardLogic.WALL_GRID and nwy >= 0 and nwy < BoardLogic.WALL_GRID:
				for h_flag: bool in [true, false]:
					var tg := "%s_%d_%d" % ["h" if h_flag else "v", nwx, nwy]
					if not seen_w.has(tg):
						seen_w[tg] = true
						candidate_walls.append({"wx": nwx, "wy": nwy, "horizontal": h_flag})

	var ally_id := logic.get_ally_id(bot_id)
	var ally_dist := logic.shortest_distance_to_goal(ally_id) if ally_id >= 0 else -1
	var coal_partner := diplomacy.get_coalition_partner(bot_id) if diplomacy != null else -1
	var coal_partner_dist := logic.shortest_distance_to_goal(coal_partner) if (coal_partner >= 0 and not logic.is_player_finished(coal_partner)) else -1

	# Secondary near-victory threats (stop multi-threat sprints with 1 master wall!)
	for other in logic.players:
		var oid: int = int(other["id"])
		if oid == bot_id or oid == target_id or _is_protected_partner(logic, bot_id, oid, diplomacy) or bool(other.get("finished", false)):
			continue
		if logic.is_player_hidden_from(oid, bot_id):
			continue
		var op := logic.shortest_path_to_goal(oid)
		if op.size() >= 2 and (op.size() - 1) <= 3:
			_append_blocking_walls_for_edge(op[0], op[1], candidate_walls, seen_w)

	var top_candidates: Array[Dictionary] = []
	var can_afford_wall := is_laser or int(logic.players[bot_id].get("walls_left", 0)) > 0
	if not can_afford_wall:
		return {}

	for cw in candidate_walls:
		var wx: int = int(cw["wx"])
		var wy: int = int(cw["wy"])
		var horiz: bool = bool(cw["horizontal"])
		if not _is_wall_geom_free(logic, wx, wy, horiz):
			continue
		var k := Vector2i(wx, wy)
		if horiz:
			logic.h_walls[k] = bot_id
		else:
			logic.v_walls[k] = bot_id

		# Fast pre-filter: check target distance FIRST (1 fast flat-array BFS!)
		var new_target_d := logic.shortest_distance_to_goal(target_id)
		if new_target_d < 0:
			if horiz:
				logic.h_walls.erase(k)
			else:
				logic.v_walls.erase(k)
			continue
		var detour := new_target_d - target_dist
		if detour <= 0 and target_dist > 3:
			if horiz:
				logic.h_walls.erase(k)
			else:
				logic.v_walls.erase(k)
			continue

		# Verify legal reachability for all other active players (while capturing new_my_d!)
		var new_my_d := logic.shortest_distance_to_goal(bot_id)
		var all_ok := (new_my_d >= 0)
		var multi_threat_bonus := 0.0
		if all_ok:
			for other in logic.players:
				var oid: int = int(other["id"])
				if oid == bot_id or oid == target_id or bool(other.get("finished", false)):
					continue
				var od_after := logic.shortest_distance_to_goal(oid)
				if od_after < 0:
					all_ok = false
					break
				if use_depth2 and detour > 0 and not _is_protected_partner(logic, bot_id, oid, diplomacy) and not logic.is_player_hidden_from(oid, bot_id):
					if od_after <= 5:
						multi_threat_bonus += 0.55

		if not all_ok:
			if horiz:
				logic.h_walls.erase(k)
			else:
				logic.v_walls.erase(k)
			continue

		var self_cost := new_my_d - my_dist
		var detour_w := 1.18 + cruelty * 0.48
		var self_w := lerpf(1.38, 0.82, cruelty)
		var gain := float(detour) * detour_w - float(self_cost) * self_w + multi_threat_bonus

		# 2v2 Teammate strict protection
		if ally_id >= 0 and ally_dist >= 0:
			var new_ally_d := logic.shortest_distance_to_goal(ally_id)
			if new_ally_d > ally_dist:
				gain -= float(new_ally_d - ally_dist) * 1.75

		# Temporary Coalition partner protection (avoid accidental friendly-fire during pact!)
		if coal_partner >= 0 and coal_partner_dist >= 0 and coal_partner != ally_id:
			var new_cp_d := logic.shortest_distance_to_goal(coal_partner)
			if new_cp_d > coal_partner_dist:
				gain -= float(new_cp_d - coal_partner_dist) * 1.25
			elif diplomacy != null and diplomacy.coalition_last_wall_cell != Vector2i(-1, -1):
				var d_pin := absi(wx - diplomacy.coalition_last_wall_cell.x) + absi(wy - diplomacy.coalition_last_wall_cell.y)
				if d_pin >= 1 and d_pin <= 3 and detour >= 2:
					gain += 1.45

		# Match-Point Clutch Urgency
		if target_dist <= 2 and detour > 0:
			gain += 3.2 + float(detour) * 0.65
		elif target_dist == 3 and detour >= 2:
			gain += 1.65

		# Obsidienne+ ADAPTIVE PLAYER HABIT COUNTERING: clamp center rushers & favored flank!
		if diplomacy != null and diplomacy.allow_habit_counter and detour > 0 and not bool(logic.players[target_id].get("is_bot", true)):
			var ph: Dictionary = diplomacy.player_habits
			if float(ph.get("center_rush", 0.45)) >= 0.58 and wx >= 2 and wx <= 5:
				gain += 0.95
			var rf := float(ph.get("right_flank_bias", 0.50))
			if rf >= 0.62 and wx >= 4:
				gain += 0.85
			elif rf <= 0.38 and wx <= 3:
				gain += 0.85

		# Grand Maître+ POWER-IN-HAND ANTICIPATION: don't hand a classic wall directly to a human holding Hammer!
		if diplomacy != null and diplomacy.allow_power_anticipation and not is_laser and detour > 0:
			var t_powers: Array = logic.players[target_id].get("powers", [])
			if "hammer" in t_powers:
				var tpos: Vector2i = logic.players[target_id]["pos"]
				if absi(wx - tpos.x) <= 1 and absi(wy - tpos.y) <= 1:
					gain -= 1.35

		# Trap / Gift-Trap / Turret / Magma Funneling Synergy! (only reconstruct path if hazards exist on board!)
		if use_depth2 and detour > 0 and (not logic.traps.is_empty() or not logic.turrets.is_empty() or (logic.arena_modifiers_enabled and not logic.arena_specials.is_empty())):
			var new_target_path := logic.shortest_path_to_goal(target_id)
			for step_p in range(1, mini(new_target_path.size(), 7)):
				var pt: Vector2i = new_target_path[step_p]
				if logic.traps.has(pt):
					var towner := int(logic.traps[pt].get("owner", -1))
					if towner == bot_id or _is_protected_partner(logic, bot_id, towner, diplomacy):
						gain += 3.2
				for tpos in logic.turrets:
					var tur_owner: int = int(logic.turrets[tpos].get("owner", -1))
					if tur_owner == bot_id or _is_protected_partner(logic, bot_id, tur_owner, diplomacy):
						if absi(pt.x - tpos.x) <= 1 and absi(pt.y - tpos.y) <= 1:
							gain += 2.2
				if logic.arena_modifiers_enabled and logic.arena_specials.has(pt):
					if str(logic.arena_specials[pt].get("type", "")) == "magma_geyser":
						gain += 1.1

		if horiz:
			logic.h_walls.erase(k)
		else:
			logic.v_walls.erase(k)

		if gain > best_score - 0.65:
			top_candidates.append({"wx": wx, "wy": wy, "horizontal": horiz, "score": gain, "detour": detour})

	if top_candidates.is_empty():
		return {}

	top_candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["score"]) > float(b["score"]))

	# Depth-3 Grandmaster Adversarial Counter-Check on Top 4 candidate walls:
	# Verifies whether placing this wall opens a devastating counter-wall against US OR sets up a 2-wall fork!
	var check_n := mini(4 if use_depth3 else 1, top_candidates.size())
	var target_has_walls := int(logic.players[target_id].get("walls_left", 0)) > 0
	for i in range(check_n):
		var cand: Dictionary = top_candidates[i]
		var sc: float = float(cand["score"])
		if use_depth3:
			var k := Vector2i(int(cand["wx"]), int(cand["wy"]))
			var h: bool = bool(cand["horizontal"])
			if h:
				logic.h_walls[k] = bot_id
			else:
				logic.v_walls[k] = bot_id
			# Check if our wall creates a nasty choke on the target (next wall can add even more!)
			var t_after := logic.shortest_distance_to_goal(target_id)
			var follow_detour := _worst_single_wall_detour_against(logic, target_id, t_after)
			if follow_detour >= 3:
				sc += 1.15
			# Penalize if this wall accidentally traps US in a vulnerable corridor against a rival with walls!
			if target_has_walls:
				var m_after := logic.shortest_distance_to_goal(bot_id)
				var counter_pain := _worst_single_wall_detour_against(logic, bot_id, m_after)
				if counter_pain >= 4:
					sc -= float(counter_pain - 2) * 0.45
			if h:
				logic.h_walls.erase(k)
			else:
				logic.v_walls.erase(k)
		if sc > best_score:
			best_score = sc
			best_wall = {"wx": cand["wx"], "wy": cand["wy"], "horizontal": cand["horizontal"], "score": sc, "detour": int(cand["detour"])}

	return best_wall

static func _pick_best_trap_tile(
	logic: BoardLogic,
	bot_id: int,
	target_id: int,
	target_path: Array[Vector2i],
	is_turret: bool,
	diplomacy: BotDiplomacyDirector
) -> Dictionary:
	var best_tile := Vector2i(-1, -1)
	var best_score := -1.0
	var is_gift_bait := false

	if is_turret:
		if target_id < 0:
			return {}
		var target_pos: Vector2i = logic.players[target_id]["pos"]
		var candidates: Array[Vector2i] = []
		for step_i in range(0, mini(target_path.size(), 4)):
			var base_p := target_path[step_i]
			for dx: int in [-1, 0, 1]:
				for dy: int in [-1, 0, 1]:
					if dx == 0 and dy == 0:
						continue
					var c: Vector2i = base_p + Vector2i(dx, dy)
					if not (c in candidates):
						candidates.append(c)
		for t_tile in candidates:
			if not logic.can_place_trap_at(t_tile, bot_id, false):
				continue
			var sc := 0.0
			if absi(t_tile.x - target_pos.x) <= 1 and absi(t_tile.y - target_pos.y) <= 1:
				sc += 5.2
			for step_i in range(1, mini(target_path.size(), 6)):
				var lp := target_path[step_i]
				if absi(t_tile.x - lp.x) <= 1 and absi(t_tile.y - lp.y) <= 1:
					sc += 1.85
			for other in logic.players:
				var oid := int(other["id"])
				if oid == bot_id or oid == target_id or bool(other.get("finished", false)) or _is_protected_partner(logic, bot_id, oid, diplomacy):
					continue
				if logic.is_player_hidden_from(oid, bot_id):
					continue
				var op: Vector2i = other["pos"]
				if absi(t_tile.x - op.x) <= 1 and absi(t_tile.y - op.y) <= 1:
					sc += 2.2
			if sc > best_score:
				best_score = sc
				best_tile = t_tile
		return {"tile": best_tile, "gift_bait": false} if best_tile != Vector2i(-1, -1) else {}

	# Hidden Traps (Banana / Black Hole / Hole): Plant DIRECTLY UNDER GIFT CRATES or target's choke!
	var habit_gift_bonus := 0.0
	if diplomacy != null and diplomacy.allow_habit_counter and float(diplomacy.player_habits.get("gift_greed", 0.45)) >= 0.58:
		habit_gift_bonus = 3.8
	for gpos in logic.gifts:
		if not logic.can_place_trap_at(gpos, bot_id, true):
			continue
		var sc := 2.6 + habit_gift_bonus
		if gpos in target_path:
			var idx := target_path.find(gpos)
			if idx >= 1 and idx <= 5:
				sc += 8.5 - float(idx) * 0.75
		if target_id >= 0:
			var lpos: Vector2i = logic.players[target_id]["pos"]
			var mdist := absi(gpos.x - lpos.x) + absi(gpos.y - lpos.y)
			if mdist <= 2:
				sc += 5.8
			elif mdist <= 3:
				sc += 3.4
		for other in logic.players:
			var oid := int(other["id"])
			if oid == bot_id or bool(other.get("finished", false)) or _is_protected_partner(logic, bot_id, oid, diplomacy):
				continue
			if logic.is_player_hidden_from(oid, bot_id):
				continue
			var op: Vector2i = other["pos"]
			if absi(gpos.x - op.x) + absi(gpos.y - op.y) <= 2:
				sc += 2.8
		if sc > best_score:
			best_score = sc
			best_tile = gpos
			is_gift_bait = true

	for step_i in range(1, mini(target_path.size(), 4)):
		var pt := target_path[step_i]
		if not logic.can_place_trap_at(pt, bot_id, true):
			continue
		var sc := 7.0 - float(step_i) * 1.05
		if logic.gifts.has(pt):
			sc += 3.5
		if sc > best_score:
			best_score = sc
			best_tile = pt
			is_gift_bait = logic.gifts.has(pt)

	return {"tile": best_tile, "gift_bait": is_gift_bait} if best_tile != Vector2i(-1, -1) else {}

static func _pick_best_dynamite_tile(
	logic: BoardLogic,
	bot_id: int,
	target_id: int,
	my_path: Array[Vector2i],
	diplomacy: BotDiplomacyDirector
) -> Vector2i:
	var best_tile := Vector2i(-1, -1)
	var best_score := 1.4
	var bot_pos: Vector2i = logic.players[bot_id]["pos"]
	var cands: Array[Vector2i] = []
	if target_id >= 0:
		var lp: Vector2i = logic.players[target_id]["pos"]
		cands.append(lp)
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = lp + d
			if logic.is_in_bounds(n):
				cands.append(n)
	for step_i in range(1, mini(my_path.size(), 3)):
		if not (my_path[step_i] in cands):
			cands.append(my_path[step_i])

	for tile in cands:
		if not logic.is_in_bounds(tile) or tile == bot_pos:
			continue
		var sc := 0.0
		for other in logic.players:
			var oid := int(other["id"])
			if oid == bot_id or bool(other.get("finished", false)):
				continue
			if logic.is_player_hidden_from(oid, bot_id):
				continue
			var op: Vector2i = other["pos"]
			var dist := absi(op.x - tile.x) + absi(op.y - tile.y)
			if dist <= 1:
				if _is_protected_partner(logic, bot_id, oid, diplomacy):
					sc -= 5.5
				else:
					sc += 5.2 if oid == target_id else 3.2
		for tpos in logic.turrets:
			var towner := int(logic.turrets[tpos].get("owner", -1))
			if towner != bot_id and not _is_protected_partner(logic, bot_id, towner, diplomacy):
				if absi(tpos.x - tile.x) <= 1 and absi(tpos.y - tile.y) <= 1:
					sc += 3.2
		if sc > best_score:
			best_score = sc
			best_tile = tile
	return best_tile

static func choose_action(
	logic: BoardLogic,
	bot_id: int,
	team_directive: String = "",
	diplomacy: BotDiplomacyDirector = null
) -> Dictionary:
	var bot := logic.players[bot_id]
	var diff := _get_diff_profile(bot, diplomacy)
	var diff_skill: float = float(diff.get("skill", 0.86))
	var depth: int = int(diff.get("depth", 2 if bool(diff.get("depth2", true)) else 1))
	var use_depth2: bool = depth >= 2
	var use_depth3: bool = depth >= 3
	var wall_mult: float = float(diff.get("wall_mult", 1.08))
	var trap_mult: float = float(diff.get("trap_mult", 1.15))

	var arch_def: Dictionary = diplomacy.get_effective_archetype_traits(bot_id) if diplomacy != null else BotDiplomacyDirector.ARCHETYPES["PREDATOR"]
	var arch_id: String = str(arch_def.get("id", "PREDATOR"))
	var cruelty: float = float(arch_def.get("cruelty", 0.65))
	var wall_bias: float = float(arch_def.get("wall_bias", 1.0))
	var trap_bias: float = float(arch_def.get("trap_bias", 1.0))
	var clutch_save: int = int(arch_def.get("clutch_save_walls", 1))
	var bluff_rate: float = float(arch_def.get("bluff_rate", 0.30))
	var in_coalition: bool = (diplomacy != null and diplomacy.is_in_coalition(bot_id))

	var my_path := logic.shortest_path_to_goal(bot_id)
	var my_dist := my_path.size() - 1 if not my_path.is_empty() else 99
	var wall_aggr := clampf(float(bot.get("wall_aggression", 0.64)) * wall_mult * wall_bias, 0.22, 0.99)
	var trap_ch := clampf(float(bot.get("trap_chance", 0.82)) * trap_mult * trap_bias, 0.38, 0.99)
	var skill := clampf(diff_skill, 0.34, 1.0)
	if in_coalition:
		wall_aggr = clampf(wall_aggr * 1.24, 0.55, 0.99)
		trap_ch = clampf(trap_ch * 1.25, 0.65, 0.99)

	# --- 2v2 TEAM TACTICAL ROLE & DIRECTIVE ENGINE ---
	var ally_id := logic.get_ally_id(bot_id)
	var ally_active := (ally_id >= 0 and not logic.is_player_finished(ally_id))
	var ally_dist := logic.shortest_distance_to_goal(ally_id) if ally_active else 99
	var team_role := "solo"
	if ally_active:
		match team_directive:
			"attack":
				team_role = "runner"
				wall_aggr *= 0.42
				trap_ch *= 0.65
			"block":
				team_role = "blocker"
				wall_aggr = clampf(wall_aggr * 1.48, 0.72, 0.99)
				trap_ch = clampf(trap_ch * 1.32, 0.75, 0.99)
			"cover":
				team_role = "support"
				wall_aggr = clampf(wall_aggr * 1.30, 0.68, 0.98)
				trap_ch = clampf(trap_ch * 1.38, 0.78, 0.99)
			"bonus":
				team_role = "bonus"
				wall_aggr *= 0.58
			_:
				if ally_dist < my_dist:
					team_role = "blocker"
					wall_aggr = clampf(wall_aggr * 1.32, 0.62, 0.98)
					trap_ch = clampf(trap_ch * 1.24, 0.68, 0.99)
				else:
					team_role = "runner"
					wall_aggr *= 0.72

	# 1. Immediate winning move ALWAYS takes priority (even a Tormentor finishes if right on the line — unless another victim can be humiliated? No, always win on step 1!)
	var valid_moves := logic.get_valid_moves(bot_id, true)
	for m in valid_moves:
		if logic.is_goal_tile(bot_id, m):
			return {"type": "move", "target": m, "team_intent": "finish_win" if ally_active else "", "archetype": arch_id}

	# 2. Identify tactical primary target (incorporating Coalition, Grudges & Archetype!)
	var tgt_info := _select_primary_target(logic, bot_id, diplomacy, arch_id, cruelty)
	var target_id: int = int(tgt_info["id"])
	var target_dist: int = int(tgt_info["dist"])
	var target_path: Array[Vector2i] = tgt_info["path"]

	# 3. Ruthless Power Evaluation (all 12 Powers + Archetype-specific sadism & clutch combos!)
	var powers: Array = bot["powers"]
	if not powers.is_empty():
		for p_idx in range(powers.size()):
			var pid: String = powers[p_idx]
			if pid == "hammer":
				var adj_walls := logic.get_adjacent_walls(bot["pos"], false)
				if not adj_walls.is_empty() and my_dist >= 2:
					var best_wall: Dictionary = {}
					var best_new_dist := my_dist
					for w in adj_walls:
						var k: Vector2i = w["key"]
						var h: bool = w["horizontal"]
						var old_owner: int = w["owner"]
						if h:
							logic.h_walls.erase(k)
						else:
							logic.v_walls.erase(k)
						var nd := logic.shortest_distance_to_goal(bot_id)
						if h:
							logic.h_walls[k] = old_owner
						else:
							logic.v_walls[k] = old_owner
						if nd >= 0 and nd < best_new_dist:
							best_new_dist = nd
							best_wall = w
					if not best_wall.is_empty():
						return {"type": "power", "power_index": p_idx, "power_id": "hammer", "wall": best_wall, "archetype": arch_id}

			elif pid == "teleport":
				var tp_tiles := logic.get_valid_teleport_tiles(bot_id, 3)
				var best_tp := Vector2i(-1, -1)
				var best_tp_dist := my_dist - 1
				var saved_pos: Vector2i = bot["pos"]
				for tp_t in tp_tiles:
					if logic.is_goal_tile(bot_id, tp_t):
						bot["pos"] = saved_pos
						return {"type": "power", "power_index": p_idx, "power_id": "teleport", "tile": tp_t, "team_intent": "finish_win" if ally_active else "", "archetype": arch_id}
					bot["pos"] = tp_t
					var d_after := logic.shortest_distance_to_goal(bot_id)
					if d_after >= 0 and d_after < best_tp_dist:
						best_tp_dist = d_after
						best_tp = tp_t
				bot["pos"] = saved_pos
				if best_tp != Vector2i(-1, -1) and (best_tp_dist <= my_dist - 2 or my_dist <= 4 or (arch_id == "SPRINTER" and best_tp_dist < my_dist)):
					return {"type": "power", "power_index": p_idx, "power_id": "teleport", "tile": best_tp, "team_intent": "runner_push" if ally_active else "", "archetype": arch_id}

			elif pid == "swap" and target_id >= 0:
				if logic.can_swap_with_rival(bot_id, target_id)["ok"]:
					var rival_pos: Vector2i = logic.players[target_id]["pos"]
					var old_pos: Vector2i = bot["pos"]
					bot["pos"] = rival_pos
					var swapped_dist := logic.shortest_distance_to_goal(bot_id)
					bot["pos"] = old_pos
					# Clutch Denial Swap: ruin a rival on match point OR steal a huge positional jump (Chaos/Tormentor loves nasty swaps!)
					var clutch_deny := (target_dist <= 2 and swapped_dist <= my_dist + (2 if cruelty >= 0.8 else 1))
					var value_swap := (swapped_dist >= 0 and swapped_dist + 2 <= my_dist)
					var chaos_swap := (arch_id in ["CHAOS", "TORMENTOR"] and target_dist <= 4 and swapped_dist <= my_dist + 1 and randf() < 0.65)
					if clutch_deny or value_swap or chaos_swap:
						return {"type": "power", "power_index": p_idx, "power_id": "swap", "rival_id": target_id, "team_intent": "clutch_swap" if ally_active else "", "target_rival_id": target_id, "archetype": arch_id}

			elif pid == "laser_wall" and target_id >= 0 and target_path.size() >= 2:
				if target_dist <= 5 or in_coalition or arch_id == "TORMENTOR" or team_role in ["blocker", "support"] or randf() < wall_aggr:
					var lw := _find_best_wall_for_target(logic, bot_id, target_id, target_dist, target_path, my_dist, true, depth, diplomacy, cruelty)
					if not lw.is_empty():
						return {"type": "power", "power_index": p_idx, "power_id": "laser_wall", "wx": lw["wx"], "wy": lw["wy"], "horizontal": lw["horizontal"], "detour": int(lw.get("detour", 0)), "team_intent": "cover_ally_wall" if ally_active else "", "target_rival_id": target_id, "archetype": arch_id}

			elif pid == "snowball" and target_id >= 0:
				if logic.can_target_rival_weapon(bot_id, target_id)["ok"] and int(logic.players[target_id].get("frozen_turns", 0)) <= 0:
					if target_dist <= 5 or in_coalition or arch_id in ["TORMENTOR", "VENGEFUL"] or team_role in ["blocker", "support"] or randf() < 0.72:
						return {"type": "power", "power_index": p_idx, "power_id": "snowball", "rival_id": target_id, "team_intent": "cover_ally_wall" if ally_active else "", "target_rival_id": target_id, "archetype": arch_id}

			elif pid == "pistol" and target_id >= 0:
				if logic.can_target_rival_weapon(bot_id, target_id)["ok"]:
					if target_dist <= 5 or in_coalition or arch_id in ["TORMENTOR", "VENGEFUL", "CHAOS"] or team_role in ["blocker", "support"] or randf() < 0.76:
						return {"type": "power", "power_index": p_idx, "power_id": "pistol", "rival_id": target_id, "team_intent": "blast_for_team" if ally_active else "", "target_rival_id": target_id, "archetype": arch_id}

			elif pid == "dynamite" and (target_dist <= 5 or in_coalition or arch_id in ["CHAOS", "TORMENTOR"] or randf() < trap_ch):
				var dyn_t := _pick_best_dynamite_tile(logic, bot_id, target_id, my_path, diplomacy)
				if dyn_t != Vector2i(-1, -1):
					return {"type": "power", "power_index": p_idx, "power_id": "dynamite", "tile": dyn_t, "team_intent": "blast_for_team" if ally_active else "", "target_rival_id": target_id, "archetype": arch_id}

			elif pid == "ninja" and int(bot["stealth_turns"]) <= 0:
				var near_turrets := not logic.get_turrets_in_range(bot["pos"], bot_id).is_empty()
				# Smart stealth: dodge enemy turrets, dodge incoming Pistol/Snowball, or cloak on final sprint!
				var rival_has_weapon := false
				for opl in logic.players:
					if int(opl["id"]) != bot_id and not bool(opl.get("finished", false)):
						for pw in (opl.get("powers", []) as Array):
							if str(pw) in ["pistol", "snowball", "swap"]:
								rival_has_weapon = true
								break
				var habit_stealth := (diplomacy != null and diplomacy.allow_habit_counter and float(diplomacy.player_habits.get("weapon_aggr", 0.40)) >= 0.52 and rival_has_weapon)
				if near_turrets or habit_stealth or (rival_has_weapon and my_dist <= 5) or my_dist <= 4 or arch_id == "SPRINTER" or team_role == "runner" or randf() < (0.68 if use_depth2 else 0.45):
					return {"type": "power", "power_index": p_idx, "power_id": "ninja", "team_intent": "stealth_flank" if ally_active else "", "archetype": arch_id}

			elif (pid == "banana" or pid == "blackhole" or pid == "hole" or pid == "turret") and (target_dist <= 6 or in_coalition or arch_id in ["TORMENTOR", "SCHEMER", "VENGEFUL"] or team_role in ["blocker", "support"] or randf() < trap_ch):
				var pick := _pick_best_trap_tile(logic, bot_id, target_id, target_path, pid == "turret", diplomacy)
				if not pick.is_empty():
					return {
						"type": "power",
						"power_index": p_idx,
						"power_id": pid,
						"tile": pick["tile"],
						"gift_bait": bool(pick.get("gift_bait", false)),
						"team_intent": ("cover_ally_turret" if pid == "turret" else "bait_for_team") if ally_active else "",
						"target_rival_id": target_id,
						"archetype": arch_id,
					}

	# 4. Smart Wall Recycling when walls_left == 0 and a rival is threatening victory!
	if int(bot["walls_left"]) == 0 and target_id >= 0 and target_dist <= 4 and my_dist >= 2:
		var my_walls := logic.get_player_walls(bot_id)
		if not my_walls.is_empty() and randf() < wall_aggr * 0.85:
			var best_recycle: Dictionary = {}
			for w in my_walls:
				var k: Vector2i = w["key"]
				var h: bool = w["horizontal"]
				if h:
					logic.h_walls.erase(k)
				else:
					logic.v_walls.erase(k)
				var new_ld := logic.shortest_distance_to_goal(target_id)
				if h:
					logic.h_walls[k] = bot_id
				else:
					logic.v_walls[k] = bot_id
				if new_ld >= target_dist:
					best_recycle = w
					break
			if not best_recycle.is_empty():
				return {"type": "retrieve_wall", "wall": best_recycle, "archetype": arch_id}

	# 5. Ruthless Tactical Wall Blocking + Clutch Wall Conservation ("Save-for-Kill")!
	var walls_left: int = int(bot["walls_left"])
	var ally_ahead := (ally_active and ally_dist < my_dist)
	var save_wall_threshold := clutch_save if (use_depth2 and not in_coalition and target_dist > 3 and arch_id != "TORMENTOR") else 0
	var should_consider_wall: bool = walls_left > 0 and target_id >= 0 and (
		target_dist <= 3
		or in_coalition
		or (arch_id == "TORMENTOR" and target_dist <= 7 and randf() < 0.86)
		or (team_role in ["blocker", "support"] and target_dist <= 6 and randf() < wall_aggr)
		or (ally_ahead and target_dist <= 5 and randf() < wall_aggr * 1.18)
		or (walls_left > save_wall_threshold and target_dist <= my_dist + 1 and randf() < wall_aggr)
		or (walls_left > save_wall_threshold and randf() < (wall_aggr * 0.50))
	)
	if should_consider_wall and target_path.size() >= 2:
		var bw := _find_best_wall_for_target(logic, bot_id, target_id, target_dist, target_path, my_dist, false, depth, diplomacy, cruelty)
		if not bw.is_empty():
			var bw_detour: int = int(bw.get("detour", 0))
			var bw_score: float = float(bw.get("score", 0.0))
			# Clutch Conservation: don't burn our last saved wall on a measly +1 detour when target is far!
			var worth_spending := (walls_left > save_wall_threshold) or (target_dist <= 3) or (bw_detour >= 3) or (bw_score >= 3.8)
			if worth_spending:
				return {"type": "wall", "wx": bw["wx"], "wy": bw["wy"], "horizontal": bw["horizontal"], "detour": bw_detour, "team_intent": "cover_ally_wall" if ally_active else "", "target_rival_id": target_id, "archetype": arch_id}

	# 6. Grandmaster Move Selection (Shortest Path + Adversarial Corridor Defense + Bluff Variance!)
	if valid_moves.is_empty():
		return {"type": "pass", "archetype": arch_id}

	var old_pos: Vector2i = bot["pos"]
	var recent_hist: Array = bot.get("recent_positions", [])
	var prev_tile: Vector2i = recent_hist[recent_hist.size() - 2] if recent_hist.size() >= 2 else Vector2i(-99, -99)
	var any_enemy_has_walls := false
	for opl in logic.players:
		if int(opl["id"]) != bot_id and not bool(opl.get("finished", false)) and not _is_protected_partner(logic, bot_id, int(opl["id"]), diplomacy):
			if int(opl.get("walls_left", 0)) > 0:
				any_enemy_has_walls = true
				break

	# Lower skill (Bronze) has genuine human-like noise; Grandmaster has razor-sharp scoring + intentional bluff ties!
	var noise := lerpf(3.4, 0.14, skill)
	var scored_moves: Array[Dictionary] = []

	for m in valid_moves:
		bot["pos"] = m
		var d := logic.shortest_distance_to_goal(bot_id)
		var score := -float(d) * 11.5

		# Anti-oscillation guard
		if m == prev_tile and d >= my_dist:
			score -= 19.0
		elif m in recent_hist and d >= my_dist:
			score -= 8.5

		# Grab mystery gifts (extra greedy for Tormentor/Schemer/Chaos OR to steal from an approaching rival!)
		if logic.gifts.has(m) and bot["powers"].size() < GameState.MAX_POWERS_HELD:
			var gift_w := 28.0 if team_role == "bonus" else (19.5 if arch_id in ["TORMENTOR", "CHAOS", "SCHEMER"] else 16.0)
			if d > my_dist + 1:
				gift_w *= 0.48
			# Steal-denial bonus if a rival is right next to this gift!
			if target_id >= 0:
				var tp_pos: Vector2i = logic.players[target_id]["pos"]
				if absi(tp_pos.x - m.x) + absi(tp_pos.y - m.y) <= 2:
					gift_w += 7.5
			score += gift_w

		# Avoid stepping into visible enemy auto-turret fire radius (unless stealthed!)
		if use_depth2 and int(bot.get("stealth_turns", 0)) <= 0:
			var turret_danger := logic.get_turrets_in_range(m, bot_id)
			if not turret_danger.is_empty():
				score -= 19.0

		# Avoid own traps? Traps don't trigger on owner, and enemy traps are hidden -> ZERO cheating!
		# Living Arena Modifier awareness
		if logic.arena_modifiers_enabled and logic.arena_specials.has(m):
			var sp: Dictionary = logic.arena_specials[m]
			var stype: String = str(sp.get("type", ""))
			if stype == "magma_geyser" and bool(sp.get("active", false)):
				score -= 22.0 if use_depth2 else 9.0
			elif stype in ["cyber_charge", "pharaoh_seal", "dragon_bastion", "gladiator_charge"] and not (sp["used_by"] as Dictionary).has(bot_id):
				score += 14.5 if use_depth2 else 7.0
			elif stype in ["wind_boost", "spring_vine", "sakura_breeze", "inca_terrace", "mughal_oasis", "eiffel_spark", "oasis_surge", "steam_boost"]:
				score += 9.5 if use_depth2 else 4.5

		# Depth-2/3 GRANDMASTER CORRIDOR VULNERABILITY CHECK:
		# Don't step into a narrow trap corridor that a rival with walls can slam shut for +6 detour!
		if use_depth2 and any_enemy_has_walls and d >= 2 and d <= my_dist + 1:
			var vuln := _worst_single_wall_detour_against(logic, bot_id, d)
			score -= float(vuln) * (2.6 if use_depth3 else 1.4)

		# Center control favors multiple exit routes (classic Quoridor master principle)
		if use_depth2:
			score -= float(absi(m.x - 4) + absi(m.y - 4)) * 0.22

		score += randf_range(-noise, noise)
		scored_moves.append({"move": m, "score": score, "dist": d})

	bot["pos"] = old_pos
	scored_moves.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["score"]) > float(b["score"]))

	# Controlled Unpredictability / Bluff Tie-Breaker:
	# If the 2nd-best move is within ~1.4 pts of best (same strategic value, different flank!), occasionally take it to throw off human wall predictions!
	var chosen_move: Vector2i = scored_moves[0]["move"]
	if scored_moves.size() >= 2 and float(scored_moves[0]["score"]) - float(scored_moves[1]["score"]) <= 1.45:
		if randf() < bluff_rate * 0.55:
			chosen_move = scored_moves[1]["move"]

	var move_intent := ""
	if ally_active:
		if team_role == "bonus" and logic.gifts.has(chosen_move):
			move_intent = "gift_hunt"
		elif team_role == "runner" and my_dist <= 4:
			move_intent = "runner_push"
	return {"type": "move", "target": chosen_move, "team_intent": move_intent, "team_role": team_role, "target_rival_id": target_id, "archetype": arch_id}
