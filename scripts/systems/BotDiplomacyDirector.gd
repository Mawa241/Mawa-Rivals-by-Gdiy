extends RefCounted
class_name BotDiplomacyDirector

# ==============================================================================
# MAWA RIVALS — PSYCHOLOGICAL BOT ARCHETYPES, COALITIONS, BOSSES & ADAPTATION
# - 6 Core Archetypes: SPRINTER, TORMENTOR, SCHEMER, CHAOS, VENGEFUL, PREDATOR
# - Mythique/GOD/Ascension: DOUBLE HYBRID ARCHETYPES (e.g., Maître-Sadique)
# - Live 2v1 Coalitions & 3v1 "Chasse Royale" (Légende+) + Explosive Disputes
# - League Boss Guardian (Division 1 Gate) & Procedural Rival Némésis (Émeraude+)
# - Inter-Race Grudge Memory across the 10-race tour (Maître+)
# - 5-Axis Player Habit Profiling passed to BotAI (Obsidienne+)
# ==============================================================================

const ARCHETYPES: Dictionary = {
	"SPRINTER": {
		"id": "SPRINTER", "label": "Flèche", "icon": "⚡", "color": Color(0.28, 0.90, 1.0),
		"wall_bias": 0.72, "trap_bias": 0.76, "cruelty": 0.28,
		"alliance_willing": 0.42, "betrayal_rate": 0.58, "clutch_save_walls": 1, "bluff_rate": 0.25,
	},
	"TORMENTOR": {
		"id": "TORMENTOR", "label": "Sadique", "icon": "😈", "color": Color(1.0, 0.26, 0.46),
		"wall_bias": 1.38, "trap_bias": 1.52, "cruelty": 0.98,
		"alliance_willing": 0.74, "betrayal_rate": 0.45, "clutch_save_walls": 0, "bluff_rate": 0.32,
	},
	"SCHEMER": {
		"id": "SCHEMER", "label": "Machiavel", "icon": "🎭", "color": Color(0.86, 0.38, 1.0),
		"wall_bias": 1.18, "trap_bias": 1.24, "cruelty": 0.72,
		"alliance_willing": 0.95, "betrayal_rate": 0.82, "clutch_save_walls": 2, "bluff_rate": 0.45,
	},
	"CHAOS": {
		"id": "CHAOS", "label": "Chaos", "icon": "🔥", "color": Color(1.0, 0.56, 0.16),
		"wall_bias": 1.08, "trap_bias": 1.36, "cruelty": 0.80,
		"alliance_willing": 0.52, "betrayal_rate": 0.90, "clutch_save_walls": 0, "bluff_rate": 0.65,
	},
	"VENGEFUL": {
		"id": "VENGEFUL", "label": "Rancunier", "icon": "💢", "color": Color(1.0, 0.32, 0.22),
		"wall_bias": 1.24, "trap_bias": 1.30, "cruelty": 0.88,
		"alliance_willing": 0.66, "betrayal_rate": 0.52, "clutch_save_walls": 1, "bluff_rate": 0.28,
	},
	"PREDATOR": {
		"id": "PREDATOR", "label": "Maître", "icon": "🧠", "color": Color(1.0, 0.86, 0.24),
		"wall_bias": 1.26, "trap_bias": 1.28, "cruelty": 0.68,
		"alliance_willing": 0.78, "betrayal_rate": 0.76, "clutch_save_walls": 2, "bluff_rate": 0.40,
	},
}

# Per-match live psychological & diplomatic state
var table_profile: Dictionary = {}
var bot_profiles: Dictionary = {}      # bot_id -> {archetype, secondary_archetype, label, icon, skill, ...}
var grudges: Dictionary = {}           # bot_id -> {other_id: float (0..10)}
var player_habits: Dictionary = {}
var allow_habit_counter: bool = false
var allow_power_anticipation: bool = false
var allow_3v1_royal_hunt: bool = false

var boss_slot_id: int = -1
var boss_info: Dictionary = {}
var nemesis_slot_id: int = -1
var nemesis_info: Dictionary = {}

var coalition_active: bool = false
var coalition_is_royal_hunt: bool = false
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
	player_habits = (table_profile.get("player_habits", {}) as Dictionary).duplicate(true)
	allow_habit_counter = bool(table_profile.get("allow_habit_counter", false))
	allow_power_anticipation = bool(table_profile.get("allow_power_anticipation", false))
	allow_3v1_royal_hunt = bool(table_profile.get("allow_3v1_royal_hunt", false))
	var allow_hybrids := bool(table_profile.get("allow_hybrid_archetypes", false))

	boss_slot_id = -1
	boss_info = {}
	nemesis_slot_id = -1
	nemesis_info = {}
	coalition_active = false
	coalition_is_royal_hunt = false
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
		pool = ["SPRINTER", "TORMENTOR", "SCHEMER", "CHAOS", "VENGEFUL"]
	pool.shuffle()

	var bot_ids: Array[int] = []
	var human_id := -1
	for pl in players:
		var pid: int = int(pl["id"])
		grudges[pid] = {}
		if bool(pl.get("is_bot", false)):
			bot_ids.append(pid)
		elif human_id < 0:
			human_id = pid

	# Designate Boss Guardian (slot 1 / first bot) OR Rival Némésis if active on this race!
	var is_boss_match := bool(table_profile.get("is_boss_match", false)) and not is_team_2v2
	var bdef: Dictionary = table_profile.get("boss_guardian", {}) if is_boss_match else {}
	var inc_nem := bool(table_profile.get("include_nemesis", false)) and not is_boss_match and not is_team_2v2
	var ndef: Dictionary = table_profile.get("nemesis", {}) if inc_nem else {}

	if is_boss_match and not bdef.is_empty() and not bot_ids.is_empty():
		boss_slot_id = bot_ids[0]
		boss_info = bdef.duplicate(true)
	elif inc_nem and not ndef.is_empty() and not bot_ids.is_empty():
		nemesis_slot_id = bot_ids[0]
		nemesis_info = ndef.duplicate(true)

	var season_grudges: Dictionary = table_profile.get("season_grudges", {}) if table_profile.get("season_grudges") is Dictionary else {}
	var recall_emitted := false

	var fi := 0
	var pi := 0
	for i in range(bot_ids.size()):
		var bid := bot_ids[i]
		var is_boss := (bid == boss_slot_id)
		var is_nem := (bid == nemesis_slot_id)
		var arch_id := ""
		var sec_arch_id := ""

		if is_boss and not boss_info.is_empty():
			arch_id = str(boss_info.get("archetype", "PREDATOR"))
			sec_arch_id = str(boss_info.get("secondary", "TORMENTOR"))
		elif is_nem:
			arch_id = "VENGEFUL" if league_idx < 7 else "PREDATOR"
			if allow_hybrids:
				sec_arch_id = "TORMENTOR"
		else:
			if fi < forced.size() and ARCHETYPES.has(str(forced[fi])):
				arch_id = str(forced[fi])
				fi += 1
			else:
				arch_id = pool[pi % pool.size()]
				pi += 1
			if allow_hybrids:
				sec_arch_id = pool[(pi + 2) % pool.size()]
				if sec_arch_id == arch_id:
					sec_arch_id = "TORMENTOR" if arch_id != "TORMENTOR" else "SCHEMER"

		var spread := randf_range(-0.07, 0.07)
		if is_boss:
			spread = 0.08
		elif is_nem or arch_id == "PREDATOR":
			spread += 0.05
		elif arch_id == "CHAOS":
			spread += randf_range(-0.06, 0.06)

		var b_skill := clampf(base_skill + spread, 0.34, 1.0)
		var arch: Dictionary = ARCHETYPES.get(arch_id, ARCHETYPES["PREDATOR"])
		var label_str := str(arch["label"])
		var icon_str := str(arch["icon"])
		if is_boss:
			label_str = "BOSS"
			icon_str = "👑"
		elif is_nem:
			label_str = "NÉMÉSIS"
			icon_str = "☠️"
		elif not sec_arch_id.is_empty() and ARCHETYPES.has(sec_arch_id):
			var s_arch: Dictionary = ARCHETYPES[sec_arch_id]
			label_str = "%s-%s" % [str(arch["label"]), str(s_arch["label"])]
			icon_str = "%s%s" % [str(arch["icon"]), str(s_arch["icon"])]

		bot_profiles[bid] = {
			"archetype": arch_id,
			"secondary_archetype": sec_arch_id,
			"label": label_str,
			"icon": icon_str,
			"color": Color(1.0, 0.84, 0.24) if is_boss else (Color(1.0, 0.28, 0.42) if is_nem else arch["color"]),
			"skill": b_skill,
			"depth": clampi(int(table_profile.get("depth", 2)) + (1 if (is_boss or (arch_id == "PREDATOR" and league_idx >= 2)) else 0), 1, 3),
			"revealed": is_boss or is_nem,
			"is_boss": is_boss,
			"is_nemesis": is_nem,
			"prefers_human_torment": is_boss or is_nem or (arch_id in ["TORMENTOR", "SCHEMER"]) or bool(table_profile.get("player_is_hot", false)),
			"infighting": float(table_profile.get("infighting", 0.18)),
		}

		# Pre-load Inter-Race Grudge Memory against the human!
		if human_id >= 0 and not is_team_2v2:
			var b_cid := str(players[bid].get("char_id", ""))
			var prev_g := float(season_grudges.get(b_cid, 0.0))
			if is_nem:
				prev_g = maxf(prev_g, 3.8)
			elif is_boss:
				prev_g = maxf(prev_g, 4.5)
			if prev_g >= 2.2 and league_idx >= 2:
				var carry := prev_g * (0.85 if league_idx >= 7 else 0.55)
				grudges[bid][human_id] = clampf(carry, 0.0, 8.5)
				if not recall_emitted and not is_boss and league_idx >= 4 and prev_g >= 3.0:
					recall_emitted = true
					mark_personality_revealed(bid)
					pending_drama_events.append({
						"kind": "grudge_recall",
						"actor_id": bid,
						"partner_id": -1,
						"target_id": human_id,
						"line1": "T'as cru que j'avais oublié la course d'avant ?! Tu vas payer !",
						"line2": "",
					})

		if float(table_profile.get("infighting", 0.18)) >= 0.34 and not is_team_2v2 and not is_boss:
			for other_b in bot_ids:
				if other_b != bid and other_b != boss_slot_id and randf() < 0.55:
					grudges[bid][other_b] = randf_range(1.6, 3.2)

	# Emit Boss Guardian opening challenge!
	if boss_slot_id >= 0 and not boss_info.is_empty():
		pending_drama_events.append({
			"kind": "boss_intro",
			"actor_id": boss_slot_id,
			"partner_id": -1,
			"target_id": human_id,
			"title": "⚔️ GARDIEN DE LIGUE : %s" % str(boss_info.get("name", "Boss")),
			"line1": str(boss_info.get("intro", "Prouve que tu mérites la ligue supérieure !")),
			"line2": "",
		})

func get_bot_profile(bot_id: int) -> Dictionary:
	return bot_profiles.get(bot_id, {
		"archetype": "SPRINTER",
		"secondary_archetype": "",
		"label": "Flèche",
		"icon": "⚡",
		"color": Color(0.28, 0.90, 1.0),
		"skill": float(table_profile.get("skill", 0.78)),
		"depth": int(table_profile.get("depth", 2)),
		"revealed": false,
		"is_boss": false,
		"is_nemesis": false,
		"prefers_human_torment": false,
		"infighting": 0.18,
	})

func get_archetype_def(bot_id: int) -> Dictionary:
	var bp := get_bot_profile(bot_id)
	return ARCHETYPES.get(str(bp.get("archetype", "SPRINTER")), ARCHETYPES["SPRINTER"])

func get_effective_archetype_traits(bot_id: int) -> Dictionary:
	var bp := get_bot_profile(bot_id)
	var a1: Dictionary = ARCHETYPES.get(str(bp.get("archetype", "SPRINTER")), ARCHETYPES["SPRINTER"])
	var sec_id := str(bp.get("secondary_archetype", ""))
	if sec_id.is_empty() or not ARCHETYPES.has(sec_id):
		return a1
	var a2: Dictionary = ARCHETYPES[sec_id]
	return {
		"id": str(a1["id"]),
		"secondary_id": sec_id,
		"wall_bias": lerpf(float(a1["wall_bias"]), float(a2["wall_bias"]), 0.42),
		"trap_bias": lerpf(float(a1["trap_bias"]), float(a2["trap_bias"]), 0.42),
		"cruelty": maxf(float(a1["cruelty"]), float(a2["cruelty"]) * 0.92),
		"alliance_willing": maxf(float(a1["alliance_willing"]), float(a2["alliance_willing"]) * 0.90),
		"betrayal_rate": lerpf(float(a1["betrayal_rate"]), float(a2["betrayal_rate"]), 0.40),
		"clutch_save_walls": maxi(int(a1["clutch_save_walls"]), int(a2["clutch_save_walls"])),
		"bluff_rate": maxf(float(a1["bluff_rate"]), float(a2["bluff_rate"]) * 0.85),
	}

func mark_personality_revealed(bot_id: int) -> void:
	if bot_profiles.has(bot_id):
		bot_profiles[bot_id]["revealed"] = true

func is_boss_slot(bot_id: int) -> bool:
	return bot_id >= 0 and bot_id == boss_slot_id

func is_nemesis_slot(bot_id: int) -> bool:
	return bot_id >= 0 and bot_id == nemesis_slot_id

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
		if arch == "VENGEFUL" or bool(bot_profiles[victim_id].get("is_nemesis", false)):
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

	for bid in grudges:
		var gm: Dictionary = grudges[bid]
		for oid in gm.keys():
			gm[oid] = maxf(0.0, float(gm[oid]) - 0.08)

	if coalition_cooldown_turns > 0:
		coalition_cooldown_turns -= 1

	# 1. Manage active Coalition (2v1 OR 3v1 Chasse Royale)
	if coalition_active:
		if coalition_target < 0 or coalition_target >= logic.players.size() or logic.is_player_finished(coalition_target):
			if coalition_target >= 0 and coalition_target < logic.players.size() and not bool(logic.players[coalition_target].get("is_bot", true)):
				human_broke_coalition = true
			if coalition_members.size() >= 2:
				_break_coalition_with_dispute(coalition_members[0], coalition_members[1], logic.players, "target_escaped")
			else:
				_clear_coalition()
			return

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

		if coalition_members.size() >= 2 and active_player_id in coalition_members:
			var partner := get_coalition_partner(active_player_id)
			if partner >= 0 and not logic.is_player_finished(partner):
				var p_dist := logic.shortest_distance_to_goal(partner)
				var my_dist := logic.shortest_distance_to_goal(active_player_id)
				var arch := get_effective_archetype_traits(active_player_id)
				var bet_rate := float(arch["betrayal_rate"]) * float(table_profile.get("betrayal_chance", 0.45))
				if (p_dist <= 3 and p_dist < my_dist) or (coalition_turns_left <= 1 and randf() < bet_rate * 0.65):
					_break_coalition_with_betrayal(active_player_id, partner, logic.players)
					return

		coalition_turns_left -= 1
		if coalition_turns_left <= 0:
			if coalition_members.size() >= 2 and randf() < 0.60:
				_break_coalition_with_betrayal(coalition_members[0], coalition_members[1], logic.players)
			else:
				_clear_coalition()
		return

	# 2. Form a fresh 2v1 Coalition OR 3v1 "Chasse Royale" (Légende+)!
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

	var leader_is_human := not bool(logic.players[leader_id].get("is_bot", true))
	var lead_gap := second_dist - leader_dist
	var hot_manhunt := leader_is_human and bool(table_profile.get("player_is_hot", false)) and logic.turn_counter >= 3
	var threat_trigger := (leader_dist <= 4) or (leader_is_human and (lead_gap >= 1 or leader_dist <= 5)) or hot_manhunt
	if not threat_trigger:
		return

	var base_ch := float(table_profile.get("coalition_chance", 0.50))
	if leader_is_human:
		base_ch = minf(0.98, base_ch + 0.14)
	if randf() > base_ch:
		coalition_cooldown_turns = 2
		return

	var candidates: Array[Dictionary] = []
	for bid in active_bots:
		if bid == leader_id:
			continue
		var adef := get_effective_archetype_traits(bid)
		var score := float(adef["alliance_willing"]) + get_grudge(bid, leader_id) * 0.12
		if is_boss_slot(bid) or is_nemesis_slot(bid):
			score += 0.45
		elif str(adef["id"]) == "SCHEMER":
			score += 0.35
		elif str(adef["id"]) == "TORMENTOR" and leader_is_human:
			score += 0.30
		candidates.append({"id": bid, "score": score})
	if candidates.size() < 2:
		return
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["score"]) > float(b["score"]))

	# Légende / Mythique / GOD+: 3v1 CHASSE ROYALE when human is leading decisively!
	if allow_3v1_royal_hunt and leader_is_human and candidates.size() >= 3 and (lead_gap >= 2 or leader_dist <= 3) and randf() < 0.65:
		coalition_active = true
		coalition_is_royal_hunt = true
		coalition_members = [int(candidates[0]["id"]), int(candidates[1]["id"]), int(candidates[2]["id"])]
		coalition_target = leader_id
		coalition_turns_left = 4
		coalition_frustration = 0
		coalition_target_start_dist = leader_dist
		coalition_last_wall_cell = Vector2i(-1, -1)
		for cm in coalition_members:
			mark_personality_revealed(cm)
		human_was_coalition_target = true
		var tname3 := _pname(logic.players, leader_id)
		pending_drama_events.append({
			"kind": "royal_hunt",
			"actor_id": coalition_members[0],
			"partner_id": coalition_members[1],
			"target_id": leader_id,
			"title": "👑 CHASSE ROYALE 3v1 CONTRE %s !" % tname3.to_upper(),
			"line1": "ALERTE ROUGE ! Tout le monde bloque %s maintenant !" % tname3,
			"line2": "Reçu 5/5 ! Personne ne le laisse passer !",
		})
		return

	var instigator: int = int(candidates[0]["id"])
	var partner: int = int(candidates[1]["id"])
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
	coalition_is_royal_hunt = false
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
	coalition_is_royal_hunt = false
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
