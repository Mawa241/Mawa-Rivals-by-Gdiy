extends RefCounted
class_name MissionManager

# ==============================================================================
# MAWA RIVALS — DAILY MISSIONS & MATCH CHALLENGES SYSTEM
# 10 real gameplay-tracked missions feeding Mawa Coins + XP progression.
# Always keeps 3 active missions persisted in player_profile["missions"].
# ==============================================================================

const MAX_ACTIVE_MISSIONS: int = 3

const MISSION_POOL: Array[Dictionary] = [
	{
		"id": "M_WALL_BLOCK",
		"event": "wall_block_detour",
		"goal": 3,
		"coins": 140,
		"xp": 95,
		"icon": "res://assets/ui/icon_wall.png",
		"color": Color(1.0, 0.62, 0.14),
		"title": {"Français": "Architecte du Labyrinthe", "English": "Maze Architect", "Español": "Arquitecto del Laberinto"},
		"desc": {"Français": "Bloque un rival d'au moins +2 cases avec un mur (%d/%d).", "English": "Delay a rival by +2 tiles with a wall (%d/%d).", "Español": "Retrasa a un rival +2 casillas con un muro (%d/%d)."},
	},
	{
		"id": "M_LASER_WALL",
		"event": "laser_wall_used",
		"goal": 1,
		"coins": 150,
		"xp": 90,
		"icon": "res://assets/ui/icon_wall.png",
		"color": Color(0.14, 0.94, 1.0),
		"title": {"Français": "Haute Tension", "English": "High Voltage", "Español": "Alta Tensión"},
		"desc": {"Français": "Déploie un Mur Laser en match (%d/%d).", "English": "Deploy a Laser Wall in a match (%d/%d).", "Español": "Despliega un Muro Láser en partida (%d/%d)."},
	},
	{
		"id": "M_NINJA_SMOKE",
		"event": "ninja_used",
		"goal": 1,
		"coins": 130,
		"xp": 85,
		"icon": "res://assets/ui/icon_ninja.png",
		"color": Color(0.72, 0.36, 1.0),
		"title": {"Français": "Ombre Invisible", "English": "Invisible Shadow", "Español": "Sombra Invisible"},
		"desc": {"Français": "Disparais grâce au Fumigène Ninja (%d/%d).", "English": "Vanish using Ninja Smoke Bomb (%d/%d).", "Español": "Desaparece con el Humo Ninja (%d/%d)."},
	},
	{
		"id": "M_GIFT_HUNTER",
		"event": "gift_collected",
		"goal": 4,
		"coins": 120,
		"xp": 80,
		"icon": "res://assets/ui/icon_xp.png",
		"color": Color(1.0, 0.82, 0.14),
		"title": {"Français": "Chasseur de Cadeaux", "English": "Gift Hunter", "Español": "Cazador de Regalos"},
		"desc": {"Français": "Ramasse 4 cadeaux mystères (?) en arène (%d/%d).", "English": "Collect 4 mystery gifts (?) in arena (%d/%d).", "Español": "Recoge 4 regalos misteriosos (?) (%d/%d)."},
	},
	{
		"id": "M_DEMOLITION",
		"event": "wall_smashed",
		"goal": 2,
		"coins": 145,
		"xp": 95,
		"icon": "res://assets/ui/icon_hammer.png",
		"color": Color(1.0, 0.38, 0.14),
		"title": {"Français": "Démolisseur Pro", "English": "Pro Demolisher", "Español": "Demoledor Pro"},
		"desc": {"Français": "Fracasse 2 murs au Marteau ou à la Dynamite (%d/%d).", "English": "Smash 2 walls with Hammer or Dynamite (%d/%d).", "Español": "Destruye 2 muros con Martillo o Dinamita (%d/%d)."},
	},
	{
		"id": "M_WIN_MATCH",
		"event": "match_won",
		"goal": 1,
		"coins": 220,
		"xp": 140,
		"icon": "res://assets/ui/icon_trophy.png",
		"color": Color(1.0, 0.86, 0.12),
		"title": {"Français": "Roi de l'Arène", "English": "Arena Champion", "Español": "Rey de la Arena"},
		"desc": {"Français": "Remporte 1 victoire en match (%d/%d).", "English": "Win 1 match in any arena (%d/%d).", "Español": "Gana 1 partida en cualquier arena (%d/%d)."},
	},
	{
		"id": "M_LIVING_ARENA",
		"event": "arena_modifier_triggered",
		"goal": 2,
		"coins": 155,
		"xp": 100,
		"icon": "res://assets/ui/icon_swap.png",
		"color": Color(0.22, 0.92, 0.78),
		"title": {"Français": "Maître des Éléments", "English": "Element Master", "Español": "Maestro Elemental"},
		"desc": {"Français": "Active 2 cases spéciales d'Arène Vivante (%d/%d).", "English": "Trigger 2 Living Arena special tiles (%d/%d).", "Español": "Activa 2 casillas de Arena Viva (%d/%d)."},
	},
	{
		"id": "M_TRAP_MASTER",
		"event": "trap_placed",
		"goal": 2,
		"coins": 140,
		"xp": 90,
		"icon": "res://assets/ui/icon_banana.png",
		"color": Color(1.0, 0.84, 0.18),
		"title": {"Français": "Piégeur Fourbe", "English": "Sneaky Trapper", "Español": "Trampero Astuto"},
		"desc": {"Français": "Déploie 2 pièges ou tourelles en match (%d/%d).", "English": "Deploy 2 traps or turrets in matches (%d/%d).", "Español": "Coloca 2 trampas o torretas (%d/%d)."},
	},
	{
		"id": "M_PLAY_MATCHES",
		"event": "match_played",
		"goal": 3,
		"coins": 175,
		"xp": 115,
		"icon": "res://assets/ui/icon_play_sword.png",
		"color": Color(0.24, 0.72, 1.0),
		"title": {"Français": "Endurance MAWA", "English": "MAWA Endurance", "Español": "Resistencia MAWA"},
		"desc": {"Français": "Termine 3 matchs complets (%d/%d).", "English": "Finish 3 full matches (%d/%d).", "Español": "Completa 3 partidas (%d/%d)."},
	},
	{
		"id": "M_UNMASK_OR_SWAP",
		"event": "swap_or_unmask",
		"goal": 1,
		"coins": 165,
		"xp": 105,
		"icon": "res://assets/ui/icon_blackhole.png",
		"color": Color(0.84, 0.28, 1.0),
		"title": {"Français": "Coup de Théâtre", "English": "Plot Twist", "Español": "Giro Épico"},
		"desc": {"Français": "Réussis un Échange ou démasque un Ninja (%d/%d).", "English": "Pull off a Swap or unmask a Ninja (%d/%d).", "Español": "Haz un Intercambio o desenmascara a un Ninja (%d/%d)."},
	},
]

static func get_mission_def(mission_id: String) -> Dictionary:
	for m in MISSION_POOL:
		if str(m["id"]) == mission_id:
			return m
	return {}

static func get_default_active_missions() -> Array[Dictionary]:
	# Curated vibrant starter trio: Gift Hunter, Maze Architect, High Voltage (Laser Wall)
	return [
		{"id": "M_GIFT_HUNTER", "progress": 0, "claimed": false},
		{"id": "M_WALL_BLOCK", "progress": 0, "claimed": false},
		{"id": "M_LASER_WALL", "progress": 0, "claimed": false},
	]

static func normalize_missions(raw: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var seen: Dictionary = {}
	if raw is Array:
		for item in raw:
			if item is Dictionary:
				var mid := str(item.get("id", ""))
				if not get_mission_def(mid).is_empty() and not seen.has(mid):
					seen[mid] = true
					out.append({
						"id": mid,
						"progress": maxi(0, int(item.get("progress", 0))),
						"claimed": bool(item.get("claimed", false)),
					})
	while out.size() < MAX_ACTIVE_MISSIONS:
		var next_id := _pick_next_mission_id(seen)
		seen[next_id] = true
		out.append({"id": next_id, "progress": 0, "claimed": false})
	if out.size() > MAX_ACTIVE_MISSIONS:
		out = out.slice(0, MAX_ACTIVE_MISSIONS)
	return out

static func _pick_next_mission_id(exclude: Dictionary) -> String:
	var cands: Array[String] = []
	for m in MISSION_POOL:
		var mid := str(m["id"])
		if not exclude.has(mid):
			cands.append(mid)
	if cands.is_empty():
		return str(MISSION_POOL[0]["id"])
	return cands[randi() % cands.size()]

static func record_event(missions: Array[Dictionary], event_key: String, amount: int = 1) -> Array[Dictionary]:
	var newly_completed: Array[Dictionary] = []
	for entry in missions:
		if bool(entry.get("claimed", false)):
			continue
		var def := get_mission_def(str(entry.get("id", "")))
		if def.is_empty() or str(def.get("event", "")) != event_key:
			continue
		var goal := int(def.get("goal", 1))
		var prev := int(entry.get("progress", 0))
		if prev >= goal:
			continue
		var nxt := mini(goal, prev + amount)
		entry["progress"] = nxt
		if nxt >= goal and prev < goal:
			newly_completed.append(def)
	return newly_completed

static func get_claimable_count(missions: Array[Dictionary]) -> int:
	var n := 0
	for entry in missions:
		if bool(entry.get("claimed", false)):
			continue
		var def := get_mission_def(str(entry.get("id", "")))
		if not def.is_empty() and int(entry.get("progress", 0)) >= int(def.get("goal", 1)):
			n += 1
	return n

static func claim_and_rotate(missions: Array[Dictionary], index: int) -> Dictionary:
	if index < 0 or index >= missions.size():
		return {"ok": false}
	var entry: Dictionary = missions[index]
	var def := get_mission_def(str(entry.get("id", "")))
	if def.is_empty():
		return {"ok": false}
	var goal := int(def.get("goal", 1))
	if bool(entry.get("claimed", false)) or int(entry.get("progress", 0)) < goal:
		return {"ok": false}
	var coins := int(def.get("coins", 100))
	var xp := int(def.get("xp", 80))
	# Immediately rotate in a fresh active mission not currently on the board!
	var exclude: Dictionary = {}
	for m in missions:
		exclude[str(m.get("id", ""))] = true
	var next_id := _pick_next_mission_id(exclude)
	missions[index] = {"id": next_id, "progress": 0, "claimed": false}
	return {"ok": true, "coins": coins, "xp": xp, "title": get_localized_title(def)}

static func get_localized_title(def: Dictionary) -> String:
	var lang := Localization.get_lang()
	var tdict: Dictionary = def.get("title", {})
	return str(tdict.get(lang, tdict.get("Français", str(def.get("id", "")))))

static func get_localized_desc(def: Dictionary, progress: int) -> String:
	var lang := Localization.get_lang()
	var ddict: Dictionary = def.get("desc", {})
	var tmpl := str(ddict.get(lang, ddict.get("Français", "")))
	var goal := int(def.get("goal", 1))
	return tmpl % [mini(progress, goal), goal]
