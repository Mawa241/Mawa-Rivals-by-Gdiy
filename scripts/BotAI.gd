extends RefCounted
class_name BotAI

static func _get_diff_profile(bot: Dictionary) -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		var gs := tree.root.get_node_or_null("GameState")
		if gs != null and gs.has_method("get_bot_difficulty_profile"):
			return gs.get_bot_difficulty_profile()
	return {"id": "stratege", "skill": float(bot.get("ai_skill", 0.85)), "depth2": true, "wall_mult": 1.0, "trap_mult": 1.0}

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
	var best_score: float = 0.65 if not is_laser else 1.15
	var tested: Dictionary = {}

	# Evaluate walls along leader's path AND secondary threats in 3-4 player matches
	var focus_cells: Array[Vector2i] = []
	for step_i in range(mini(leader_path.size() - 1, 4 if use_depth2 else 3)):
		focus_cells.append(leader_path[step_i])

	var ally_id := logic.get_ally_id(bot_id)
	var ally_dist := logic.shortest_distance_to_goal(ally_id) if ally_id >= 0 else -1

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
					var gain := float(new_leader_d - leader_dist) - float(new_my_d - my_dist) * 1.18
					# 2v2 Cooperative Intelligence: NEVER sabotage our teammate's route!
					if ally_id >= 0 and ally_dist >= 0:
						var new_ally_d := logic.shortest_distance_to_goal(ally_id)
						if new_ally_d > ally_dist:
							gain -= float(new_ally_d - ally_dist) * 1.55
					# Match-Point Clutch Urgency: bonus value when stopping a rival at <= 2 tiles from victory!
					if leader_dist <= 2 and new_leader_d > leader_dist:
						gain += 1.65

					# Multi-leader bonus in 3-4 player games + Trap/Turret funneling synergy (Stratège/Légende)!
					if use_depth2 and gain > 0.0:
						for step_p in range(1, mini(new_leader_path.size(), 5)):
							var pt: Vector2i = new_leader_path[step_p]
							if logic.traps.has(pt) and (int(logic.traps[pt].get("owner", -1)) == bot_id or logic.are_allies(bot_id, int(logic.traps[pt].get("owner", -1)))):
								gain += 2.2
							for tpos in logic.turrets:
								var towner: int = int(logic.turrets[tpos].get("owner", -1))
								if towner == bot_id or logic.are_allies(bot_id, towner):
									if absi(pt.x - tpos.x) <= 1 and absi(pt.y - tpos.y) <= 1:
										gain += 1.6
						# Extra reward if it ALSO slows another observable enemy close to winning
						for other in logic.players:
							var oid: int = int(other["id"])
							if oid == bot_id or oid == leader_id or oid == ally_id or bool(other.get("finished", false)):
								continue
							if logic.is_player_hidden_from(oid, bot_id):
								continue
							var od_after := logic.shortest_distance_to_goal(oid)
							if od_after >= 0 and od_after <= 4:
								gain += 0.35

					if horiz:
						logic.h_walls.erase(k)
					else:
						logic.v_walls.erase(k)

					if gain > best_score:
						best_score = gain
						best_wall = {"wx": wx, "wy": wy, "horizontal": horiz, "score": gain}
	return best_wall

static func choose_action(logic: BoardLogic, bot_id: int) -> Dictionary:
	var bot := logic.players[bot_id]
	var diff := _get_diff_profile(bot)
	var diff_skill: float = float(diff.get("skill", 0.80))
	var use_depth2: bool = bool(diff.get("depth2", true))
	var wall_mult: float = float(diff.get("wall_mult", 1.0))
	var trap_mult: float = float(diff.get("trap_mult", 1.0))

	var my_path := logic.shortest_path_to_goal(bot_id)
	var my_dist := my_path.size() - 1 if not my_path.is_empty() else 99
	var wall_aggr := clampf(float(bot.get("wall_aggression", 0.56)) * wall_mult, 0.15, 0.96)
	var trap_ch := clampf(float(bot.get("trap_chance", 0.72)) * trap_mult, 0.25, 0.98)
	var skill := clampf(lerpf(float(bot.get("ai_skill", 0.80)), diff_skill, 0.72), 0.18, 1.0)

	# 1. Immediate winning move ALWAYS takes priority!
	var valid_moves := logic.get_valid_moves(bot_id, true)
	for m in valid_moves:
		if logic.is_goal_tile(bot_id, m):
			return {"type": "move", "target": m}

	# Identify the leading OBSERVABLE unfinished ENEMY (2v2 allies are NEVER targeted; invisible ninjas NEVER leaked!)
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

	# 2. Strategic Power Evaluation (all 8 Mystery Powers including Mur Laser!)
	var powers: Array = bot["powers"]
	if not powers.is_empty():
		for p_idx in range(powers.size()):
			var pid: String = powers[p_idx]
			if pid == "hammer":
				var adj_walls := logic.get_adjacent_walls(bot["pos"], false)
				if not adj_walls.is_empty() and my_dist >= 3:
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
				if leader_dist <= 4 or randf() < wall_aggr:
					var lw := _find_best_wall_for_target(logic, bot_id, leader_id, leader_dist, leader_path, my_dist, true, use_depth2)
					if not lw.is_empty():
						return {"type": "power", "power_index": p_idx, "power_id": "laser_wall", "wx": lw["wx"], "wy": lw["wy"], "horizontal": lw["horizontal"]}
			elif pid == "dynamite" and leader_id >= 0 and randf() < trap_ch:
				var leader_pos: Vector2i = logic.players[leader_id]["pos"]
				if logic.is_in_bounds(leader_pos) and leader_pos != bot["pos"]:
					return {"type": "power", "power_index": p_idx, "power_id": "dynamite", "tile": leader_pos}
			elif pid == "swap" and leader_id >= 0:
				if logic.can_swap_with_rival(bot_id, leader_id)["ok"]:
					var rival_pos: Vector2i = logic.players[leader_id]["pos"]
					var old_pos: Vector2i = bot["pos"]
					bot["pos"] = rival_pos
					var swapped_dist := logic.shortest_distance_to_goal(bot_id)
					bot["pos"] = old_pos
					if swapped_dist >= 0 and swapped_dist + 2 <= my_dist:
						return {"type": "power", "power_index": p_idx, "power_id": "swap", "rival_id": leader_id}
			elif pid == "ninja" and int(bot["stealth_turns"]) <= 0 and randf() < (0.55 if use_depth2 else 0.42):
				return {"type": "power", "power_index": p_idx, "power_id": "ninja"}
			elif (pid == "banana" or pid == "blackhole" or pid == "turret") and leader_path.size() >= 2 and randf() < trap_ch:
				if pid == "turret":
					var leader_pos: Vector2i = logic.players[leader_id]["pos"]
					for dx in [-1, 0, 1]:
						for dy in [-1, 0, 1]:
							if dx == 0 and dy == 0:
								continue
							var t_tile := leader_pos + Vector2i(dx, dy)
							if logic.can_place_trap_at(t_tile, bot_id):
								return {"type": "power", "power_index": p_idx, "power_id": "turret", "tile": t_tile}
				for step_i in range(1, mini(leader_path.size(), 4)):
					var trap_tile := leader_path[step_i]
					if logic.can_place_trap_at(trap_tile, bot_id):
						return {"type": "power", "power_index": p_idx, "power_id": pid, "tile": trap_tile}

	# 3. Consider retrieving one of our own walls when reserve == 0 and leader is threatening!
	if int(bot["walls_left"]) == 0 and leader_id >= 0 and leader_dist <= 4 and my_dist >= 3:
		var my_walls := logic.get_player_walls(bot_id)
		if not my_walls.is_empty() and randf() < wall_aggr * 0.68:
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

	# 4. Consider placing a regular wall if leader is ahead or on Match Point (<= 2 tiles)!
	var ally_id := logic.get_ally_id(bot_id)
	var ally_ahead := (ally_id >= 0 and logic.shortest_distance_to_goal(ally_id) < my_dist)
	var should_consider_wall: bool = int(bot["walls_left"]) > 0 and leader_id >= 0 and (
		leader_dist <= 2
		or leader_dist <= 3
		or (ally_ahead and leader_dist <= 5 and randf() < wall_aggr * 1.15)
		or (leader_dist < my_dist and randf() < wall_aggr)
		or randf() < (wall_aggr * 0.42)
	)
	if should_consider_wall and leader_path.size() >= 2:
		var bw := _find_best_wall_for_target(logic, bot_id, leader_id, leader_dist, leader_path, my_dist, false, use_depth2)
		if not bw.is_empty():
			return {"type": "wall", "wx": bw["wx"], "wy": bw["wy"], "horizontal": bw["horizontal"]}

	# 5. Otherwise pick best valid move (shortest path + safe gifts + avoid enemy turrets!)
	if valid_moves.is_empty():
		return {"type": "pass"}

	var best_move := valid_moves[0]
	var best_move_score := -9999.0
	var old_pos: Vector2i = bot["pos"]
	var recent_hist: Array = bot.get("recent_positions", [])
	var prev_tile: Vector2i = recent_hist[recent_hist.size() - 2] if recent_hist.size() >= 2 else Vector2i(-99, -99)
	var noise := lerpf(5.8, 0.12, skill)
	for m in valid_moves:
		bot["pos"] = m
		var d := logic.shortest_distance_to_goal(bot_id)
		var score := -float(d) * 10.0
		# Anti-oscillation guard: avoid ping-ponging A -> B -> A unless it strictly advances toward goal!
		if m == prev_tile and d >= my_dist:
			score -= 16.0
		elif m in recent_hist and d >= my_dist:
			score -= 7.5
		if logic.gifts.has(m) and bot["powers"].size() < GameState.MAX_POWERS_HELD:
			score += 15.0 if use_depth2 else 11.0
		# Smart bots avoid stepping into visible enemy auto-turret fire radius (unless stealthed!)
		if use_depth2 and int(bot.get("stealth_turns", 0)) <= 0:
			var turret_danger := logic.get_turrets_in_range(m, bot_id)
			if not turret_danger.is_empty():
				score -= 16.0
		# Living Arena Modifier awareness: avoid erupting Magma Geysers, grab Cyber Overcharge / Wind Boost!
		if logic.arena_modifiers_enabled and logic.arena_specials.has(m):
			var sp: Dictionary = logic.arena_specials[m]
			var stype: String = str(sp.get("type", ""))
			if stype == "magma_geyser" and bool(sp.get("active", false)):
				score -= 18.0 if use_depth2 else 8.0
			elif stype == "cyber_charge" and not (sp["used_by"] as Dictionary).has(bot_id):
				score += 12.0 if use_depth2 else 6.0
			elif stype == "wind_boost" or stype == "spring_vine":
				score += 8.0 if use_depth2 else 4.0
		# Slight bonus for advancing toward center when distances tie (more tactical wall options)
		if use_depth2:
			score -= float(absi(m.x - 4) + absi(m.y - 4)) * 0.18
		score += randf_range(-noise, noise)
		if score > best_move_score:
			best_move_score = score
			best_move = m
	bot["pos"] = old_pos
	return {"type": "move", "target": best_move}
