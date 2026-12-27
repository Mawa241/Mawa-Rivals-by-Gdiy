extends RefCounted
class_name BotAI

# ==============================================================================
# MAWA RIVALS — RUTHLESS TACTICAL AI ENGINE (V12)
# - Multi-rival threat radar (never lets ANY rival walk in uncontested!)
# - Gift-Baiting Ambush Logic: plants Banana & Black Hole traps UNDER Gift Crates
# - Smart Dynamite multi-target scoring (shatter blocking walls + blast leader!)
# - Clutch Swap denial, Laser Wall lockdowns, Turret choke-point control
# - Trap/Turret funneling wall synergy & 2v2 strict teammate protection
# ==============================================================================

static func _get_diff_profile(bot: Dictionary) -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		var gs := tree.root.get_node_or_null("GameState")
		if gs != null and gs.has_method("get_bot_difficulty_profile"):
			return gs.get_bot_difficulty_profile()
	return {"id": "stratege", "skill": float(bot.get("ai_skill", 0.88)), "depth2": true, "wall_mult": 1.08, "trap_mult": 1.15}

static func _find_best_wall_for_target(
	logic: BoardLogic,
	bot_id: int,
	leader_id: int,
	leader_dist: int,
	leader_path: Array[Vector2i],
	my_dist: int,
	is_laser: bool,
	use_depth2: bool
) -> Dictionary:
	var best_wall: Dictionary = {}
	var best_score: float = 0.55 if not is_laser else 0.95
	var tested: Dictionary = {}

	# Evaluate walls along leader's next 5 steps AND secondary near-victory threats!
	var focus_cells: Array[Vector2i] = []
	for step_i in range(mini(leader_path.size() - 1, 5 if use_depth2 else 3)):
		focus_cells.append(leader_path[step_i])

	var ally_id := logic.get_ally_id(bot_id)
	var ally_dist := logic.shortest_distance_to_goal(ally_id) if ally_id >= 0 else -1

	for other in logic.players:
		var oid: int = int(other["id"])
		if oid == bot_id or oid == leader_id or oid == ally_id or bool(other.get("finished", false)):
			continue
		if logic.is_player_hidden_from(oid, bot_id):
			continue
		var op := logic.shortest_path_to_goal(oid)
		if op.size() >= 2 and (op.size() - 1) <= 3:
			focus_cells.append(op[0])
			focus_cells.append(op[1])

	for cell in focus_cells:
		for wx in range(maxi(0, cell.x - 1), mini(BoardLogic.WALL_GRID, cell.x + 2)):
			for wy in range(maxi(0, cell.y - 1), mini(BoardLogic.WALL_GRID, cell.y + 2)):
				for horiz in [true, false]:
					var tag := "%d_%d_%s" % [wx, wy, str(horiz)]
					if tested.has(tag):
						continue
					tested[tag] = true
					var check := logic.can_place_wall(wx, wy, horiz, bot_id, is_laser)
					if not check["ok"]:
						continue
					var k := Vector2i(wx, wy)
					if horiz:
						logic.h_walls[k] = bot_id
					else:
						logic.v_walls[k] = bot_id

					var new_leader_path := logic.shortest_path_to_goal(leader_id)
					var new_leader_d := (new_leader_path.size() - 1) if not new_leader_path.is_empty() else 99
					var new_my_d := logic.shortest_distance_to_goal(bot_id)
					var detour := new_leader_d - leader_dist
					var self_cost := new_my_d - my_dist
					var gain := float(detour) * 1.15 - float(self_cost) * 1.25

					# 2v2 Cooperative Intelligence: NEVER sabotage our teammate's route!
					if ally_id >= 0 and ally_dist >= 0:
						var new_ally_d := logic.shortest_distance_to_goal(ally_id)
						if new_ally_d > ally_dist:
							gain -= float(new_ally_d - ally_dist) * 1.65

					# Match-Point Clutch Urgency: massive priority when stopping a rival at <= 2 tiles!
					if leader_dist <= 2 and detour > 0:
						gain += 2.6 + float(detour) * 0.45
					elif leader_dist == 3 and detour >= 2:
						gain += 1.2

					# Trap / Gift-Trap / Turret / Magma Funneling Synergy!
					if use_depth2 and detour > 0:
						for step_p in range(1, mini(new_leader_path.size(), 6)):
							var pt: Vector2i = new_leader_path[step_p]
							if logic.traps.has(pt):
								var towner := int(logic.traps[pt].get("owner", -1))
								if towner == bot_id or logic.are_allies(bot_id, towner):
									gain += 2.6
							for tpos in logic.turrets:
								var tur_owner: int = int(logic.turrets[tpos].get("owner", -1))
								if tur_owner == bot_id or logic.are_allies(bot_id, tur_owner):
									if absi(pt.x - tpos.x) <= 1 and absi(pt.y - tpos.y) <= 1:
										gain += 1.8
							if logic.arena_modifiers_enabled and logic.arena_specials.has(pt):
								if str(logic.arena_specials[pt].get("type", "")) == "magma_geyser":
									gain += 0.9
						# Bonus if the same wall slows multiple unfinished rivals simultaneously!
						for other in logic.players:
							var oid: int = int(other["id"])
							if oid == bot_id or oid == leader_id or oid == ally_id or bool(other.get("finished", false)):
								continue
							if logic.is_player_hidden_from(oid, bot_id):
								continue
							var od_after := logic.shortest_distance_to_goal(oid)
							if od_after >= 0 and od_after <= 5:
								gain += 0.45

					if horiz:
						logic.h_walls.erase(k)
					else:
						logic.v_walls.erase(k)

					if gain > best_score:
						best_score = gain
						best_wall = {"wx": wx, "wy": wy, "horizontal": horiz, "score": gain}
	return best_wall

static func _pick_best_trap_tile(logic: BoardLogic, bot_id: int, leader_id: int, leader_path: Array[Vector2i], is_turret: bool) -> Dictionary:
	# Scores candidate tiles to trap — prioritizing BAITING GIFT CRATES near rivals AND leader choke tiles!
	var best_tile := Vector2i(-1, -1)
	var best_score := -1.0
	var is_gift_bait := false

	if is_turret:
		if leader_id < 0:
			return {}
		var leader_pos: Vector2i = logic.players[leader_id]["pos"]
		var candidates: Array[Vector2i] = []
		for step_i in range(0, mini(leader_path.size(), 3)):
			var base_p := leader_path[step_i]
			for dx in [-1, 0, 1]:
				for dy in [-1, 0, 1]:
					if dx == 0 and dy == 0:
						continue
					var c := base_p + Vector2i(dx, dy)
					if not (c in candidates):
						candidates.append(c)
		for t_tile in candidates:
			if not logic.can_place_trap_at(t_tile, bot_id, false):
				continue
			var sc := 0.0
			# Immediate hit on leader!
			if absi(t_tile.x - leader_pos.x) <= 1 and absi(t_tile.y - leader_pos.y) <= 1:
				sc += 4.5
			# Covers multiple steps of leader's path
			for step_i in range(1, mini(leader_path.size(), 5)):
				var lp := leader_path[step_i]
				if absi(t_tile.x - lp.x) <= 1 and absi(t_tile.y - lp.y) <= 1:
					sc += 1.6
			# Covers other visible enemies too
			for other in logic.players:
				var oid := int(other["id"])
				if oid == bot_id or oid == leader_id or bool(other.get("finished", false)) or logic.are_allies(bot_id, oid):
					continue
				if logic.is_player_hidden_from(oid, bot_id):
					continue
				var op: Vector2i = other["pos"]
				if absi(t_tile.x - op.x) <= 1 and absi(t_tile.y - op.y) <= 1:
					sc += 2.0
			if sc > best_score:
				best_score = sc
				best_tile = t_tile
		return {"tile": best_tile, "gift_bait": false} if best_tile != Vector2i(-1, -1) else {}

	# Hidden Traps (Banana / Black Hole): CAN BE PLANTED DIRECTLY UNDER GIFT CRATES!
	# 1. Check all active gift crates — baiting a gift near a rival is devilishly effective!
	for gpos in logic.gifts:
		if not logic.can_place_trap_at(gpos, bot_id, true):
			continue
		var sc := 2.2
		if gpos in leader_path:
			var idx := leader_path.find(gpos)
			if idx >= 1 and idx <= 4:
				sc += 7.5 - float(idx) * 0.8
		if leader_id >= 0:
			var lpos: Vector2i = logic.players[leader_id]["pos"]
			var mdist := absi(gpos.x - lpos.x) + absi(gpos.y - lpos.y)
			if mdist <= 2:
				sc += 5.2
			elif mdist <= 3:
				sc += 3.0
		# Any enemy within 2 steps of this gift crate is a prime bait target!
		for other in logic.players:
			var oid := int(other["id"])
			if oid == bot_id or bool(other.get("finished", false)) or logic.are_allies(bot_id, oid):
				continue
			if logic.is_player_hidden_from(oid, bot_id):
				continue
			var op: Vector2i = other["pos"]
			if absi(gpos.x - op.x) + absi(gpos.y - op.y) <= 2:
				sc += 2.6
		if sc > best_score:
			best_score = sc
			best_tile = gpos
			is_gift_bait = true

	# 2. Check leader's immediate next 1–3 steps (direct ambush on their optimal lane!)
	for step_i in range(1, mini(leader_path.size(), 4)):
		var pt := leader_path[step_i]
		if not logic.can_place_trap_at(pt, bot_id, true):
			continue
		var sc := 6.4 - float(step_i) * 1.1
		if logic.gifts.has(pt):
			sc += 3.2
		if sc > best_score:
			best_score = sc
			best_tile = pt
			is_gift_bait = logic.gifts.has(pt)

	return {"tile": best_tile, "gift_bait": is_gift_bait} if best_tile != Vector2i(-1, -1) else {}

static func _pick_best_dynamite_tile(logic: BoardLogic, bot_id: int, leader_id: int, my_path: Array[Vector2i]) -> Vector2i:
	var best_tile := Vector2i(-1, -1)
	var best_score := 1.5
	var bot_pos: Vector2i = logic.players[bot_id]["pos"]
	var cands: Array[Vector2i] = []
	if leader_id >= 0:
		var lp: Vector2i = logic.players[leader_id]["pos"]
		cands.append(lp)
		var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
		for d in dirs:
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
				if logic.are_allies(bot_id, oid):
					sc -= 5.0 # Never dynamite our teammate!
				else:
					sc += 4.5 if oid == leader_id else 2.8
		# Bonus for smashing enemy turrets in blast radius
		for tpos in logic.turrets:
			var towner := int(logic.turrets[tpos].get("owner", -1))
			if towner != bot_id and not logic.are_allies(bot_id, towner):
				if absi(tpos.x - tile.x) <= 1 and absi(tpos.y - tile.y) <= 1:
					sc += 3.0
		if sc > best_score:
			best_score = sc
			best_tile = tile
	return best_tile

static func choose_action(logic: BoardLogic, bot_id: int, team_directive: String = "") -> Dictionary:
	var bot := logic.players[bot_id]
	var diff := _get_diff_profile(bot)
	var diff_skill: float = float(diff.get("skill", 0.86))
	var use_depth2: bool = bool(diff.get("depth2", true))
	var wall_mult: float = float(diff.get("wall_mult", 1.08))
	var trap_mult: float = float(diff.get("trap_mult", 1.15))

	var my_path := logic.shortest_path_to_goal(bot_id)
	var my_dist := my_path.size() - 1 if not my_path.is_empty() else 99
	var wall_aggr := clampf(float(bot.get("wall_aggression", 0.64)) * wall_mult, 0.25, 0.98)
	var trap_ch := clampf(float(bot.get("trap_chance", 0.82)) * trap_mult, 0.45, 0.99)
	var skill := clampf(lerpf(float(bot.get("ai_skill", 0.86)), diff_skill, 0.78), 0.30, 1.0)

	# --- 2v2 TEAM TACTICAL ROLE & DIRECTIVE ENGINE ---
	var ally_id := logic.get_ally_id(bot_id)
	var ally_active := (ally_id >= 0 and not logic.is_player_finished(ally_id))
	var ally_dist := logic.shortest_distance_to_goal(ally_id) if ally_active else 99
	var team_role := "solo" # "runner", "blocker", "support", "bonus"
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
				# Autonomous team role split: closer ally sprints ("runner"), trailing ally covers & blocks ("blocker")!
				if ally_dist < my_dist:
					team_role = "blocker"
					wall_aggr = clampf(wall_aggr * 1.32, 0.62, 0.98)
					trap_ch = clampf(trap_ch * 1.24, 0.68, 0.99)
				else:
					team_role = "runner"
					wall_aggr *= 0.72

	# 1. Immediate winning move ALWAYS takes priority!
	var valid_moves := logic.get_valid_moves(bot_id, true)
	for m in valid_moves:
		if logic.is_goal_tile(bot_id, m):
			return {"type": "move", "target": m, "team_intent": "finish_win" if ally_active else ""}

	# Identify the leading OBSERVABLE unfinished ENEMY (2v2 allies NEVER targeted; invisible ninjas NEVER leaked!)
	var leader_id := -1
	var leader_dist := 999
	var leader_path: Array[Vector2i] = []
	for pl in logic.players:
		var oid: int = int(pl["id"])
		if oid == bot_id or bool(pl.get("finished", false)) or logic.are_allies(bot_id, oid):
			continue
		if logic.is_player_hidden_from(oid, bot_id):
			continue
		var p := logic.shortest_path_to_goal(oid)
		var d := p.size() - 1 if not p.is_empty() else 99
		if d < leader_dist:
			leader_dist = d
			leader_id = oid
			leader_path = p

	# 2. Ruthless Power Evaluation (all 8 Mystery Powers + Gift-Baiting Traps!)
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
						return {"type": "power", "power_index": p_idx, "power_id": "hammer", "wall": best_wall}
			elif pid == "laser_wall" and leader_id >= 0 and leader_path.size() >= 2:
				if leader_dist <= 5 or team_role in ["blocker", "support"] or randf() < wall_aggr:
					var lw := _find_best_wall_for_target(logic, bot_id, leader_id, leader_dist, leader_path, my_dist, true, use_depth2)
					if not lw.is_empty():
						return {"type": "power", "power_index": p_idx, "power_id": "laser_wall", "wx": lw["wx"], "wy": lw["wy"], "horizontal": lw["horizontal"], "team_intent": "cover_ally_wall" if ally_active else "", "target_rival_id": leader_id}
			elif pid == "dynamite" and (leader_dist <= 4 or randf() < trap_ch):
				var dyn_t := _pick_best_dynamite_tile(logic, bot_id, leader_id, my_path)
				if dyn_t != Vector2i(-1, -1):
					return {"type": "power", "power_index": p_idx, "power_id": "dynamite", "tile": dyn_t, "team_intent": "blast_for_team" if ally_active else "", "target_rival_id": leader_id}
			elif pid == "swap" and leader_id >= 0:
				if logic.can_swap_with_rival(bot_id, leader_id)["ok"]:
					var rival_pos: Vector2i = logic.players[leader_id]["pos"]
					var old_pos: Vector2i = bot["pos"]
					bot["pos"] = rival_pos
					var swapped_dist := logic.shortest_distance_to_goal(bot_id)
					bot["pos"] = old_pos
					if swapped_dist >= 0 and (swapped_dist + 2 <= my_dist or (leader_dist <= 2 and swapped_dist <= my_dist)):
						return {"type": "power", "power_index": p_idx, "power_id": "swap", "rival_id": leader_id, "team_intent": "clutch_swap" if ally_active else "", "target_rival_id": leader_id}
			elif pid == "ninja" and int(bot["stealth_turns"]) <= 0:
				var near_turrets := not logic.get_turrets_in_range(bot["pos"], bot_id).is_empty()
				if near_turrets or my_dist <= 4 or team_role == "runner" or randf() < (0.68 if use_depth2 else 0.50):
					return {"type": "power", "power_index": p_idx, "power_id": "ninja", "team_intent": "stealth_flank" if ally_active else ""}
			elif pid == "teleport":
				var tp_tiles := logic.get_valid_teleport_tiles(bot_id, 3)
				var best_tp := Vector2i(-1, -1)
				var best_tp_dist := my_dist - 1
				var saved_pos: Vector2i = bot["pos"]
				for tp_t in tp_tiles:
					if logic.is_goal_tile(bot_id, tp_t):
						bot["pos"] = saved_pos
						return {"type": "power", "power_index": p_idx, "power_id": "teleport", "tile": tp_t, "team_intent": "finish_win" if ally_active else ""}
					bot["pos"] = tp_t
					var d_after := logic.shortest_distance_to_goal(bot_id)
					if d_after >= 0 and d_after < best_tp_dist:
						best_tp_dist = d_after
						best_tp = tp_t
				bot["pos"] = saved_pos
				if best_tp != Vector2i(-1, -1) and (best_tp_dist <= my_dist - 2 or my_dist <= 4):
					return {"type": "power", "power_index": p_idx, "power_id": "teleport", "tile": best_tp, "team_intent": "runner_push" if ally_active else ""}
			elif pid == "snowball" and leader_id >= 0:
				if logic.can_target_rival_weapon(bot_id, leader_id)["ok"] and int(logic.players[leader_id].get("frozen_turns", 0)) <= 0:
					if leader_dist <= 5 or team_role in ["blocker", "support"] or randf() < 0.72:
						return {"type": "power", "power_index": p_idx, "power_id": "snowball", "rival_id": leader_id, "team_intent": "cover_ally_wall" if ally_active else "", "target_rival_id": leader_id}
			elif pid == "pistol" and leader_id >= 0:
				if logic.can_target_rival_weapon(bot_id, leader_id)["ok"]:
					if leader_dist <= 5 or team_role in ["blocker", "support"] or randf() < 0.76:
						return {"type": "power", "power_index": p_idx, "power_id": "pistol", "rival_id": leader_id, "team_intent": "blast_for_team" if ally_active else "", "target_rival_id": leader_id}
			elif (pid == "banana" or pid == "blackhole" or pid == "hole" or pid == "turret") and (leader_dist <= 5 or team_role in ["blocker", "support"] or randf() < trap_ch):
				var pick := _pick_best_trap_tile(logic, bot_id, leader_id, leader_path, pid == "turret")
				if not pick.is_empty():
					return {
						"type": "power",
						"power_index": p_idx,
						"power_id": pid,
						"tile": pick["tile"],
						"gift_bait": bool(pick.get("gift_bait", false)),
						"team_intent": ("cover_ally_turret" if pid == "turret" else "bait_for_team") if ally_active else "",
						"target_rival_id": leader_id,
					}

	# 3. Smart wall recycling when reserve == 0 and a rival is threatening victory!
	if int(bot["walls_left"]) == 0 and leader_id >= 0 and leader_dist <= 4 and my_dist >= 2:
		var my_walls := logic.get_player_walls(bot_id)
		if not my_walls.is_empty() and randf() < wall_aggr * 0.78:
			var best_recycle: Dictionary = {}
			for w in my_walls:
				var k: Vector2i = w["key"]
				var h: bool = w["horizontal"]
				if h:
					logic.h_walls.erase(k)
				else:
					logic.v_walls.erase(k)
				var new_ld := logic.shortest_distance_to_goal(leader_id)
				if h:
					logic.h_walls[k] = bot_id
				else:
					logic.v_walls[k] = bot_id
				if new_ld >= leader_dist:
					best_recycle = w
					break
			if not best_recycle.is_empty():
				return {"type": "retrieve_wall", "wall": best_recycle}

	# 4. Ruthless Tactical Wall Blocking (stop leaders on Match Point, lock chokes, protect 2v2 lead!)
	var ally_ahead := (ally_active and ally_dist < my_dist)
	var should_consider_wall: bool = int(bot["walls_left"]) > 0 and leader_id >= 0 and (
		leader_dist <= 3
		or (team_role in ["blocker", "support"] and leader_dist <= 6 and randf() < wall_aggr)
		or (ally_ahead and leader_dist <= 5 and randf() < wall_aggr * 1.18)
		or (leader_dist <= my_dist and randf() < wall_aggr)
		or randf() < (wall_aggr * 0.48)
	)
	if should_consider_wall and leader_path.size() >= 2:
		var bw := _find_best_wall_for_target(logic, bot_id, leader_id, leader_dist, leader_path, my_dist, false, use_depth2)
		if not bw.is_empty():
			return {"type": "wall", "wx": bw["wx"], "wy": bw["wy"], "horizontal": bw["horizontal"], "team_intent": "cover_ally_wall" if ally_active else "", "target_rival_id": leader_id}

	# 5. Optimal Move Selection (shortest route + gift ambush + hazard avoidance!)
	if valid_moves.is_empty():
		return {"type": "pass"}

	var best_move := valid_moves[0]
	var best_move_score := -9999.0
	var old_pos: Vector2i = bot["pos"]
	var recent_hist: Array = bot.get("recent_positions", [])
	var prev_tile: Vector2i = recent_hist[recent_hist.size() - 2] if recent_hist.size() >= 2 else Vector2i(-99, -99)
	var noise := lerpf(3.2, 0.08, skill)
	for m in valid_moves:
		bot["pos"] = m
		var d := logic.shortest_distance_to_goal(bot_id)
		var score := -float(d) * 11.0
		# Anti-oscillation guard
		if m == prev_tile and d >= my_dist:
			score -= 18.0
		elif m in recent_hist and d >= my_dist:
			score -= 8.0
		# Grab nearby gifts aggressively if power bag has room (extra aggressive on "bonus" team directive!)
		if logic.gifts.has(m) and bot["powers"].size() < GameState.MAX_POWERS_HELD:
			var gift_w := 28.0 if team_role == "bonus" else (16.5 if (d <= my_dist + 1) else 7.0)
			score += gift_w
		# Avoid stepping into visible enemy auto-turret fire radius (unless stealthed!)
		if use_depth2 and int(bot.get("stealth_turns", 0)) <= 0:
			var turret_danger := logic.get_turrets_in_range(m, bot_id)
			if not turret_danger.is_empty():
				score -= 17.5
		# Living Arena Modifier awareness: dodge erupting Magma Geysers, exploit Wind Boost / Cyber Charge / Spring!
		if logic.arena_modifiers_enabled and logic.arena_specials.has(m):
			var sp: Dictionary = logic.arena_specials[m]
			var stype: String = str(sp.get("type", ""))
			if stype == "magma_geyser" and bool(sp.get("active", false)):
				score -= 20.0 if use_depth2 else 9.0
			elif stype in ["cyber_charge", "pharaoh_seal", "dragon_bastion", "gladiator_charge"] and not (sp["used_by"] as Dictionary).has(bot_id):
				score += 13.5 if use_depth2 else 7.0
			elif stype in ["wind_boost", "spring_vine", "sakura_breeze", "inca_terrace", "mughal_oasis", "eiffel_spark", "oasis_surge", "steam_boost"]:
				score += 9.0 if use_depth2 else 4.5
		if use_depth2:
			score -= float(absi(m.x - 4) + absi(m.y - 4)) * 0.16
		score += randf_range(-noise, noise)
		if score > best_move_score:
			best_move_score = score
			best_move = m
	bot["pos"] = old_pos
	var move_intent := ""
	if ally_active:
		if team_role == "bonus" and logic.gifts.has(best_move):
			move_intent = "gift_hunt"
		elif team_role == "runner" and my_dist <= 4:
			move_intent = "runner_push"
	return {"type": "move", "target": best_move, "team_intent": move_intent, "team_role": team_role, "target_rival_id": leader_id}
