extends RefCounted
class_name BotAI

static func choose_action(logic: BoardLogic, bot_id: int) -> Dictionary:
	var bot := logic.players[bot_id]
	var my_path := logic.shortest_path_to_goal(bot_id)
	var my_dist := my_path.size() - 1 if not my_path.is_empty() else 99
	var wall_aggr := float(bot.get("wall_aggression", 0.56))
	var trap_ch := float(bot.get("trap_chance", 0.72))
	var skill := float(bot.get("ai_skill", 0.80))

	# 1. If we can win immediately by moving, do it!
	var valid_moves := logic.get_valid_moves(bot_id)
	for m in valid_moves:
		if logic.is_goal_tile(bot_id, m):
			return {"type": "move", "target": m}

	# Identify the leading OBSERVABLE unfinished rival (bots CANNOT see invisible stealthed ninjas!)
	var leader_id := -1
	var leader_dist := 999
	var leader_path: Array[Vector2i] = []
	for pl in logic.players:
		if pl["id"] == bot_id or bool(pl.get("finished", false)):
			continue
		if logic.is_player_hidden_from(int(pl["id"]), bot_id):
			continue
		var p := logic.shortest_path_to_goal(pl["id"])
		var d := p.size() - 1 if not p.is_empty() else 99
		if d < leader_dist:
			leader_dist = d
			leader_id = pl["id"]
			leader_path = p

	# 2. Consider using a held power strategically
	var powers: Array = bot["powers"]
	if not powers.is_empty():
		for p_idx in range(powers.size()):
			var pid: String = powers[p_idx]
			if pid == "hammer":
				var adj_walls := logic.get_adjacent_walls(bot["pos"])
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
			elif pid == "dynamite" and leader_id >= 0 and randf() < trap_ch:
				var leader_pos: Vector2i = logic.players[leader_id]["pos"]
				if logic.is_in_bounds(leader_pos) and leader_pos != bot["pos"]:
					return {"type": "power", "power_index": p_idx, "power_id": "dynamite", "tile": leader_pos}
			elif pid == "swap" and leader_id >= 0:
				var rival_pos: Vector2i = logic.players[leader_id]["pos"]
				var old_pos: Vector2i = bot["pos"]
				bot["pos"] = rival_pos
				var swapped_dist := logic.shortest_distance_to_goal(bot_id)
				bot["pos"] = old_pos
				if swapped_dist >= 0 and swapped_dist + 2 <= my_dist:
					return {"type": "power", "power_index": p_idx, "power_id": "swap", "rival_id": leader_id}
			elif pid == "ninja" and bot["stealth_turns"] <= 0 and randf() < 0.48:
				return {"type": "power", "power_index": p_idx, "power_id": "ninja"}
			elif (pid == "banana" or pid == "blackhole" or pid == "turret") and leader_path.size() >= 2 and randf() < trap_ch:
				if pid == "turret":
					var leader_pos: Vector2i = logic.players[leader_id]["pos"]
					for dx in [-1, 0, 1]:
						for dy in [-1, 0, 1]:
							if dx == 0 and dy == 0:
								continue
							var t_tile := leader_pos + Vector2i(dx, dy)
							if logic.can_place_trap_at(t_tile):
								return {"type": "power", "power_index": p_idx, "power_id": "turret", "tile": t_tile}
				for step_i in range(1, mini(leader_path.size(), 4)):
					var trap_tile := leader_path[step_i]
					if logic.can_place_trap_at(trap_tile):
						return {"type": "power", "power_index": p_idx, "power_id": pid, "tile": trap_tile}

	# 3. Consider retrieving one of our own walls when reserve == 0 and leader is getting close!
	if int(bot["walls_left"]) == 0 and leader_id >= 0 and leader_dist <= 4 and my_dist >= 3:
		var my_walls := logic.get_player_walls(bot_id)
		if not my_walls.is_empty() and randf() < wall_aggr * 0.65:
			# Pick a wall that doesn't shorten leader's path when removed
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

	# 4. Consider placing a wall if leader is ahead or close to winning
	var should_consider_wall: bool = int(bot["walls_left"]) > 0 and leader_id >= 0 and (
		leader_dist <= 3
		or (leader_dist < my_dist and randf() < wall_aggr)
		or randf() < (wall_aggr * 0.45)
	)
	if should_consider_wall and leader_path.size() >= 2:
		var best_wall_action: Dictionary = {}
		var best_score := 0.5
		var tested: Dictionary = {}
		for step_i in range(mini(leader_path.size() - 1, 3)):
			var cell := leader_path[step_i]
			for wx in range(maxi(0, cell.x - 1), mini(BoardLogic.WALL_GRID, cell.x + 2)):
				for wy in range(maxi(0, cell.y - 1), mini(BoardLogic.WALL_GRID, cell.y + 2)):
					for horiz in [true, false]:
						var tag := "%d_%d_%s" % [wx, wy, str(horiz)]
						if tested.has(tag):
							continue
						tested[tag] = true
						var check := logic.can_place_wall(wx, wy, horiz, bot_id)
						if not check["ok"]:
							continue
						var k := Vector2i(wx, wy)
						if horiz:
							logic.h_walls[k] = bot_id
						else:
							logic.v_walls[k] = bot_id
						var new_leader_d := logic.shortest_distance_to_goal(leader_id)
						var new_my_d := logic.shortest_distance_to_goal(bot_id)
						if horiz:
							logic.h_walls.erase(k)
						else:
							logic.v_walls.erase(k)
						var gain := float(new_leader_d - leader_dist) - float(new_my_d - my_dist) * 1.15
						if gain > best_score:
							best_score = gain
							best_wall_action = {"type": "wall", "wx": wx, "wy": wy, "horizontal": horiz}
		if not best_wall_action.is_empty():
			return best_wall_action

	# 5. Otherwise pick best valid move (preferring shortest path, loving gifts!)
	if valid_moves.is_empty():
		return {"type": "pass"}

	var best_move := valid_moves[0]
	var best_move_score := -9999.0
	var old_pos: Vector2i = bot["pos"]
	var noise := lerpf(1.4, 0.25, clampf(skill, 0.0, 1.0))
	for m in valid_moves:
		bot["pos"] = m
		var d := logic.shortest_distance_to_goal(bot_id)
		var score := -float(d) * 10.0
		if logic.gifts.has(m) and bot["powers"].size() < GameState.MAX_POWERS_HELD:
			score += 14.0
		score += randf_range(-noise, noise)
		if score > best_move_score:
			best_move_score = score
			best_move = m
	bot["pos"] = old_pos
	return {"type": "move", "target": best_move}
