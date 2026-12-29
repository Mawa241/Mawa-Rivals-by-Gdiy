extends RefCounted
class_name BotDiplomacyDirector

# ==============================================================================
# MAWA RIVALS — PSYCHOLOGICAL BOT ARCHETYPES, COALITIONS, GRUDGES & BETRAYALS
# Gives every AI bot a distinct, unpredictable, wickedly cunning personality:
#   1. SPRINTER  ("Flèche Froide")   — Pure speed, surgical blocks only on direct threats
#   2. TORMENTOR ("Sadique")         — Doesn't care about winning first; lives to ruin YOU!
#   3. SCHEMER   ("Machiavel")       — Forms anti-leader coalitions, coordinates pincers, then betrays!
#   4. CHAOS     ("Pyromane")        — Unpredictable wildcards, swaps, dynamites & table drama
#   5. VENGEFUL  ("Rancunier")       — Remembers every wall/trap/shot and hunts you relentlessly
#   6. PREDATOR  ("Grand Maître")    — Cold 3-ply minimax traps, clutch wall saving, killer instinct
#
# Supports real-time multi-bot coalitions against the leading human (or leader),
# shared pincer wall/trap coordination, AND hilarious live infighting/disputes
# when the alliance fails to stop the target!
# ==============================================================================

const ARCHETYPES: Dictionary = {
	"SPRINTER": {
		"id": "SPRINTER",
		"label": "Flèche",
		"icon": "⚡",
		"color": Color(0.28, 0.90, 1.0),
		"wall_bias": 0.72,
		"trap_bias": 0.76,
		"cruelty": 0.28,
		"alliance_willing": 0.42,
		"betrayal_rate": 0.58,
		"clutch_save_walls": 1,
		"bluff_rate": 0.25,
	},
	"TORMENTOR": {
		"id": "TORMENTOR",
		"label": "Sadique",
		"icon": "😈",
		"color": Color(1.0, 0.26, 0.46),
		"wall_bias": 1.38,
		"trap_bias": 1.52,
		"cruelty": 0.98,
		"alliance_willing": 0.74,
		"betrayal_rate": 0.45,
		"clutch_save_walls": 0,
		"bluff_rate": 0.32,
	},
	"SCHEMER": {
		"id": "SCHEMER",
		"label": "Machiavel",
		"icon": "🎭",
		"color": Color(0.86, 0.38, 1.0),
		"wall_bias": 1.18,
		"trap_bias": 1.24,
		"cruelty": 0.72,
		"alliance_willing": 0.95,
		"betrayal_rate": 0.82,
		"clutch_save_walls": 2,
		"bluff_rate": 0.45,
	},
	"CHAOS": {
		"id": "CHAOS",
		"label": "Chaos",
		"icon": "🔥",
		"color": Color(1.0, 0.56, 0.16),
		"wall_bias": 1.08,
		"trap_bias": 1.36,
		"cruelty": 0.80,
		"alliance_willing": 0.52,
		"betrayal_rate": 0.90,
		"clutch_save_walls": 0,
		"bluff_rate": 0.65,
	},
	"VENGEFUL": {
		"id": "VENGEFUL",
		"label": "Rancunier",
		"icon": "💢",
		"color": Color(1.0, 0.32, 0.22),
		"wall_bias": 1.24,
		"trap_bias": 1.30,
		"cruelty": 0.88,
		"alliance_willing": 0.66,
		"betrayal_rate": 0.52,
		"clutch_save_walls": 1,
		"bluff_rate": 0.28,
	},
	"PREDATOR": {
		"id": "PREDATOR",
		"label": "Maître",
		"icon": "🧠",
		"color": Color(1.0, 0.86, 0.24),
		"wall_bias": 1.26,
		"trap_bias": 1.28,
		"cruelty": 0.68,
		"alliance_willing": 0.78,
		"betrayal_rate": 0.76,
		"clutch_save_walls": 2,
		"bluff_rate": 0.40,
	},
}

# Per-match live psychological & diplomatic state
var table_profile: Dictionary = {}
var bot_profiles: Dictionary = {}      # bot_id -> {archetype, skill, revealed, temp_target, chaos_tick}
var grudges: Dictionary = {}           # bot_id -> {other_id: float (0..10)}
var coalition_active: bool = false
var coalition_members: Array[int] = []
var coalition_target: int = -1
var coalition_turns_left: int = 0
var coalition_frustration: int = 0
var coalition_target_start_dist: int = 99
var coalition_last_wall_cell: Vector2i = Vector2i(-1, -1)
var coalition_cooldown_turns: int = 0
var human_was_coalition_target: bool = false
var human_broke_coalition: bool = false
var pending_drama_events: Array[Dictionary] = []

func setup_match(players: Array[Dictionary], p_table_profile: Dictionary, is_team_2v2: bool = false) -> void:
	table_profile = p_table_profile.duplicate(true)
	bot_profiles.clear()
	grudges.clear()
	coalition_active = false
	coalition_members.clear()
	coalition_target = -1
	coalition_turns_left = 0
	coalition_frustration = 0
	coalition_target_start_dist = 99
	coalition_last_wall_cell = Vector2i(-1, -1)
	coalition_cooldown_turns = 2
	human_was_coalition_target = false
	human_broke_coalition = false
	pending_drama_events.clear()

	var base_skill: float = float(table_profile.get("skill", 0.78))
	var league_idx: int = int(table_profile.get("league_index", 1))
	var forced: Array = table_profile.get("forced_archetypes", [])
	var pool: Array[String] = ["SPRINTER", "TORMENTOR", "SCHEMER", "CHAOS", "VENGEFUL", "PREDATOR"]
	if league_idx <= 0:
		# Bronze: keep PREDATOR rare so Bronze feels genuinely learnable yet lively!
		pool = ["SPRINTER", "TORMENTOR", "SCHEMER", "CHAOS", "VENGEFUL"]
	pool.shuffle()

	var bot_ids: Array[int] = []
	for pl in players:
		var pid: int = int(pl["id"])
		grudges[pid] = {}
		if bool(pl.get("is_bot", false)):
			bot_ids.append(pid)

	var fi := 0
	var pi := 0
	for i in range(bot_ids.size()):
		var bid := bot_ids[i]
		var arch_id := ""
		if fi < forced.size() and ARCHETYPES.has(str(forced[fi])):
			arch_id = str(forced[fi])
			fi += 1
		else:
			while pi < pool.size() and pool[pi] == arch_id:
				pi += 1
			arch_id = pool[pi % pool.size()]
			pi += 1

		# Individual bot skill spread around the league baseline -> NEVER identical bots!
		var spread := randf_range(-0.08, 0.08)
		if arch_id == "PREDATOR":
			spread += 0.05
		elif arch_id == "CHAOS":
			spread += randf_range(-0.06, 0.06)
		var b_skill := clampf(base_skill + spread, 0.34, 1.0)
		var arch: Dictionary = ARCHETYPES[arch_id]
		bot_profiles[bid] = {
			"archetype": arch_id,
			"label": str(arch["label"]),
			"icon": str(arch["icon"]),
			"color": arch["color"],
			"skill": b_skill,
			"depth": int(table_profile.get("depth", 2)) + (1 if arch_id == "PREDATOR" and league_idx >= 2 else 0),
			"revealed": false,
			"prefers_human_torment": (arch_id in ["TORMENTOR", "SCHEMER"]) or bool(table_profile.get("player_is_hot", false)),
			"infighting": float(table_profile.get("infighting", 0.18)),
		}

		# Seed initial rival friction if Civil War mood!
		if float(table_profile.get("infighting", 0.18)) >= 0.34 and not is_team_2v2:
			for other_b in bot_ids:
				if other_b != bid and randf() < 0.55:
					grudges[bid][other_b] = randf_range(1.6, 3.2)

func get_bot_profile(bot_id: int) -> Dictionary:
	return bot_profiles.get(bot_id, {
		"archetype": "SPRINTER",
		"label": "Flèche",
		"icon": "⚡",
		"color": Color(0.28, 0.90, 1.0),
		"skill": float(table_profile.get("skill", 0.78)),
		"depth": int(table_profile.get("depth", 2)),
		"revealed": false,
		"prefers_human_torment": false,
		"infighting": 0.18,
	})

func get_archetype_def(bot_id: int) -> Dictionary:
	var bp := get_bot_profile(bot_id)
	return ARCHETYPES.get(str(bp.get("archetype", "SPRINTER")), ARCHETYPES["SPRINTER"])

func mark_personality_revealed(bot_id: int) -> void:
	if bot_profiles.has(bot_id):
		bot_profiles[bot_id]["revealed"] = true

func is_in_coalition(bot_id: int) -> bool:
	return coalition_active and (bot_id in coalition_members)

func get_coalition_partner(bot_id: int) -> int:
	if not is_in_coalition(bot_id):
		return -1
	for m in coalition_members:
		if m != bot_id:
			return m
	return -1

func get_grudge(bot_id: int, target_id: int) -> float:
	if not grudges.has(bot_id):
		return 0.0
	return float((grudges[bot_id] as Dictionary).get(target_id, 0.0))

func add_grudge(victim_id: int, offender_id: int, amount: float, players: Array[Dictionary] = []) -> void:
	if victim_id == offender_id or victim_id < 0 or offender_id < 0:
		return
	if not grudges.has(victim_id):
		grudges[victim_id] = {}
	var mult := 1.0
	if bot_profiles.has(victim_id):
		var arch := str(bot_profiles[victim_id].get("archetype", ""))
		if arch == "VENGEFUL":
			mult = 1.65
		elif arch == "TORMENTOR":
			mult = 1.35
		elif arch == "CHAOS":
			mult = 1.15
	var cur: float = float((grudges[victim_id] as Dictionary).get(offender_id, 0.0))
	(grudges[victim_id] as Dictionary)[offender_id] = clampf(cur + amount * mult, 0.0, 10.0)

	# Friendly-fire inside an active coalition -> INSTANT ARGUMENT & BREAKUP!
	if coalition_active and (victim_id in coalition_members) and (offender_id in coalition_members) and amount >= 1.5:
		_break_coalition_with_dispute(victim_id, offender_id, players, "friendly_fire")

func get_top_grudge_target(bot_id: int, logic: BoardLogic) -> int:
	if not grudges.has(bot_id):
		return -1
	var best_id := -1
	var best_val := 2.4
	var gmap: Dictionary = grudges[bot_id]
	for k in gmap:
		var oid := int(k)
		if oid == bot_id or oid < 0 or oid >= logic.players.size():
			continue
		if bool(logic.players[oid].get("finished", false)) or logic.are_allies(bot_id, oid):
			continue
		if logic.is_player_hidden_from(oid, bot_id):
			continue
		var v := float(gmap[k])
		if v > best_val:
			best_val = v
			best_id = oid
	return best_id

func pop_drama_events() -> Array[Dictionary]:
	if pending_drama_events.is_empty():
		return []
	var out := pending_drama_events.duplicate(true)
	pending_drama_events.clear()
	return out

func on_turn_tick(logic: BoardLogic, active_player_id: int) -> void:
	if logic == null or logic.team_mode_2v2:
		return

	# Slow natural grudge decay so old vendettas eventually cool down
	for bid in grudges:
		var gm: Dictionary = grudges[bid]
		for oid in gm.keys():
			gm[oid] = maxf(0.0, float(gm[oid]) - 0.08)

	if coalition_cooldown_turns > 0:
		coalition_cooldown_turns -= 1

	# 1. Manage an active Coalition: detect failure -> DISPUTES or BETRAYAL!
	if coalition_active:
		if coalition_target < 0 or coalition_target >= logic.players.size() or logic.is_player_finished(coalition_target):
			if coalition_target >= 0 and coalition_target < logic.players.size() and not bool(logic.players[coalition_target].get("is_bot", true)):
				human_broke_coalition = true
			if coalition_members.size() >= 2:
				_break_coalition_with_dispute(coalition_members[0], coalition_members[1], logic.players, "target_escaped")
			else:
				_clear_coalition()
			return

		# Check if target slipped closer to goal despite the coalition!
		if active_player_id == coalition_target:
			var cur_td := logic.shortest_distance_to_goal(coalition_target)
			if cur_td >= 0 and cur_td < coalition_target_start_dist:
				coalition_frustration += 1
				coalition_target_start_dist = cur_td
				if coalition_frustration >= 2 and coalition_members.size() >= 2:
					if not bool(logic.players[coalition_target].get("is_bot", true)):
						human_broke_coalition = true
					_break_coalition_with_dispute(coalition_members[0], coalition_members[1], logic.players, "failed_stop")
					return

		# Check if a SCHEMER/CHAOS ally decides to stab their partner in the back!
		if coalition_members.size() >= 2 and active_player_id in coalition_members:
			var partner := get_coalition_partner(active_player_id)
			if partner >= 0 and not logic.is_player_finished(partner):
				var p_dist := logic.shortest_distance_to_goal(partner)
				var my_dist := logic.shortest_distance_to_goal(active_player_id)
				var arch := get_archetype_def(active_player_id)
				var bet_rate := float(arch["betrayal_rate"]) * float(table_profile.get("betrayal_chance", 0.45))
				if (p_dist <= 3 and p_dist < my_dist) or (coalition_turns_left <= 1 and randf() < bet_rate * 0.65):
					_break_coalition_with_betrayal(active_player_id, partner, logic.players)
					return

		coalition_turns_left -= 1
		if coalition_turns_left <= 0:
			if coalition_members.size() >= 2 and randf() < 0.55:
				_break_coalition_with_betrayal(coalition_members[0], coalition_members[1], logic.players)
			else:
				_clear_coalition()
		return

	# 2. Try forming a fresh Anti-Human / Anti-Leader Coalition when 2+ unfinished bots exist!
	if coalition_cooldown_turns > 0:
		return
	var active_bots: Array[int] = []
	var leader_id := -1
	var leader_dist := 999
	var second_dist := 999
	for pl in logic.players:
		var pid := int(pl["id"])
		if bool(pl.get("finished", false)):
			continue
		var d := logic.shortest_distance_to_goal(pid)
		if bool(pl.get("is_bot", false)):
			active_bots.append(pid)
		if d >= 0 and d < leader_dist:
			second_dist = leader_dist
			leader_dist = d
			leader_id = pid
		elif d >= 0 and d < second_dist:
			second_dist = d

	if active_bots.size() < 2 or leader_id < 0:
		return

	# Strong coalition trigger: leader is a human ahead (or hot streak), OR anyone at <= 4 tiles!
	var leader_is_human := not bool(logic.players[leader_id].get("is_bot", true))
	var lead_gap := second_dist - leader_dist
	var hot_manhunt := leader_is_human and bool(table_profile.get("player_is_hot", false)) and logic.turn_counter >= 3
	var threat_trigger := (leader_dist <= 4) or (leader_is_human and (lead_gap >= 1 or leader_dist <= 5)) or hot_manhunt
	if not threat_trigger:
		return

	var base_ch := float(table_profile.get("coalition_chance", 0.50))
	if leader_is_human:
		base_ch = minf(0.96, base_ch + 0.14)
	if randf() > base_ch:
		coalition_cooldown_turns = 2
		return

	# Select 2 willing bots (preferring SCHEMER, TORMENTOR, PREDATOR, VENGEFUL) who aren't the target
	var candidates: Array[Dictionary] = []
	for bid in active_bots:
		if bid == leader_id:
			continue
		var adef := get_archetype_def(bid)
		var score := float(adef["alliance_willing"]) + get_grudge(bid, leader_id) * 0.12
		if str(adef["id"]) == "SCHEMER":
			score += 0.35
		elif str(adef["id"]) == "TORMENTOR" and leader_is_human:
			score += 0.30
		candidates.append({"id": bid, "score": score})
	if candidates.size() < 2:
		return
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["score"]) > float(b["score"]))

	var instigator: int = int(candidates[0]["id"])
	var partner: int = int(candidates[1]["id"])
	# If those two bots currently hate each other, they refuse to ally and argue instead!
	if get_grudge(instigator, partner) >= 3.5 or get_grudge(partner, instigator) >= 3.5:
		pending_drama_events.append({
			"kind": "refused_alliance",
			"actor_id": instigator,
			"partner_id": partner,
			"target_id": leader_id,
			"line1": "%s, aide-moi contre %s !" % [_pname(logic.players, partner), _pname(logic.players, leader_id)],
			"line2": "Jamais ! Je ne t'ai pas oublié, %s !" % _pname(logic.players, instigator),
		})
		coalition_cooldown_turns = 3
		return

	coalition_active = true
	coalition_members = [instigator, partner]
	coalition_target = leader_id
	coalition_turns_left = randi_range(4, 7)
	coalition_frustration = 0
	coalition_target_start_dist = leader_dist
	coalition_last_wall_cell = Vector2i(-1, -1)
	mark_personality_revealed(instigator)
	mark_personality_revealed(partner)
	if leader_is_human:
		human_was_coalition_target = true

	var tname := _pname(logic.players, leader_id)
	var pname := _pname(logic.players, partner)
	var form_pairs: Array = [
		["%s ! Pacte express contre %s !" % [pname, tname], "Marché conclu ! On l'enferme !"],
		["%s avance trop ! On le bloque ensemble ?" % tname, "D'accord ! Je prépare le piège !"],
		["Touche pas à moi %s, focus sur %s !" % [pname, tname], "Reçu ! Il va souffrir !"],
		["Alliance secrète contre %s !" % tname, "Ça va faire très mal ! Hahaha !"],
	]
	var chosen: Array = form_pairs[randi() % form_pairs.size()]
	pending_drama_events.append({
		"kind": "coalition_formed",
		"actor_id": instigator,
		"partner_id": partner,
		"target_id": leader_id,
		"line1": str(chosen[0]),
		"line2": str(chosen[1]),
	})

func record_coalition_wall_placed(bot_id: int, wx: int, wy: int) -> void:
	if is_in_coalition(bot_id):
		coalition_last_wall_cell = Vector2i(wx, wy)

func record_target_blocked_by_coalition(bot_id: int, target_id: int, detour_gain: int) -> void:
	if is_in_coalition(bot_id) and target_id == coalition_target and detour_gain >= 2:
		coalition_frustration = maxi(0, coalition_frustration - 1)

func _break_coalition_with_dispute(bot_a: int, bot_b: int, players: Array[Dictionary], reason: String) -> void:
	var aname := _pname(players, bot_a)
	var bname := _pname(players, bot_b)
	var tname := _pname(players, coalition_target)
	var pairs: Array = []
	if reason == "friendly_fire":
		pairs = [
			["Hey %s ! Tu m'as bloqué moi !!" % bname, "Pousse-toi ! Pacte annulé !"],
			["%s, t'es de mon côté ou pas ?!" % bname, "Oups ! Trop tard, chacun pour soi !"],
		]
	elif reason == "target_escaped":
		pairs = [
			["%s s'est échappé par TA faute, %s !" % [tname, bname], "N'importe quoi ! C'est toi qui dors !"],
			["Bravo %s, tu l'as laissé passer !" % bname, "Arrête de râler, %s !" % aname],
		]
	else:
		pairs = [
			["T'avais UN boulot, %s : bloquer %s !" % [bname, tname], "Et toi t'as posé un mur inutile !!"],
			["Notre plan est nul, %s !!" % bname, "Débrouille-toi tout seul alors !"],
			["%s avance encore ! Fais quelque chose !" % tname, "Fais-le toi-même, %s ! Fin du pacte !" % aname],
		]
	var chosen: Array = pairs[randi() % pairs.size()]
	pending_drama_events.append({
		"kind": "coalition_dispute",
		"actor_id": bot_a,
		"partner_id": bot_b,
		"target_id": coalition_target,
		"line1": str(chosen[0]),
		"line2": str(chosen[1]),
	})
	# Mutual grudge after a blown alliance -> they start sabotaging EACH OTHER!
	if grudges.has(bot_a):
		(grudges[bot_a] as Dictionary)[bot_b] = clampf(get_grudge(bot_a, bot_b) + 3.2, 0.0, 10.0)
	if grudges.has(bot_b):
		(grudges[bot_b] as Dictionary)[bot_a] = clampf(get_grudge(bot_b, bot_a) + 3.2, 0.0, 10.0)
	_clear_coalition()

func _break_coalition_with_betrayal(traitor_id: int, victim_id: int, players: Array[Dictionary]) -> void:
	var vname := _pname(players, victim_id)
	var pairs: Array = [
		["Désolé %s, l'alliance est finie ! Salut !" % vname, "TRAÎTRE !! Je vais te détruire !"],
		["Merci pour les murs %s, je prends la tête !" % vname, "Coup bas !! Tu vas le payer !"],
	]
	var chosen: Array = pairs[randi() % pairs.size()]
	pending_drama_events.append({
		"kind": "coalition_betrayal",
		"actor_id": traitor_id,
		"partner_id": victim_id,
		"target_id": coalition_target,
		"line1": str(chosen[0]),
		"line2": str(chosen[1]),
	})
	if grudges.has(victim_id):
		(grudges[victim_id] as Dictionary)[traitor_id] = clampf(get_grudge(victim_id, traitor_id) + 5.0, 0.0, 10.0)
	_clear_coalition()

func _clear_coalition() -> void:
	coalition_active = false
	coalition_members.clear()
	coalition_target = -1
	coalition_turns_left = 0
	coalition_frustration = 0
	coalition_last_wall_cell = Vector2i(-1, -1)
	coalition_cooldown_turns = randi_range(4, 6)

func _pname(players: Array[Dictionary], pid: int) -> String:
	if pid >= 0 and pid < players.size():
		return str(players[pid].get("name", players[pid].get("display_name", "Rival")))
	return "Rival"
