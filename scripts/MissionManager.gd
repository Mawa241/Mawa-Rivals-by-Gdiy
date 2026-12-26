extends RefCounted
class_name MissionManager

# ==============================================================================
# MAWA RIVALS — STRUCTURED & SECURED 3-TIER MISSIONS SYSTEM
# 1. Quotidiennes (3 fixed missions/UTC day — NO infinite rotation farming!)
# 2. Hebdomadaires (2 high-stakes missions/UTC week)
# 3. Exploits / Carrière (6 permanent one-time milestones)
# All claims pass through ProgressionSecurity's atomic idempotent claim ledger.
# ==============================================================================

const MAX_DAILY_MISSIONS: int = 3
const MAX_WEEKLY_MISSIONS: int = 2
const MAX_ACTIVE_MISSIONS: int = 3

const MISSION_POOL: Array[Dictionary] = [
	{
		"id": "M_WALL_BLOCK",
		"tier": "daily",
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
		"tier": "daily",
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
		"tier": "daily",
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
		"tier": "daily",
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
		"tier": "daily",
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
		"tier": "daily",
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
		"tier": "daily",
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
		"tier": "daily",
		"event": "trap_placed",
		"goal": 2,
		"coins": 140,
		"xp": 90,
		"icon": "res://assets/ui/icon_banana.png",
		"color": Color(1.0, 0.84, 0.18),
		"title": {"Français": "Piégeur Fourbe", "English": "Sneaky Trapper", "Español": "Trampero Astuto"},
		"desc": {"Français": "Déploie 2 pièges (ou pièges sous cadeau !) en match (%d/%d).", "English": "Deploy 2 traps or gift-traps in matches (%d/%d).", "Español": "Coloca 2 trampas o regalos trampa (%d/%d)."},
	},
	{
		"id": "M_PLAY_MATCHES",
		"tier": "daily",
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
		"tier": "daily",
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

const WEEKLY_POOL: Array[Dictionary] = [
	{
		"id": "W_WIN_FIVE",
		"tier": "weekly",
		"event": "match_won",
		"goal": 5,
		"coins": 480,
		"xp": 320,
		"icon": "res://assets/ui/icon_trophy.png",
		"color": Color(1.0, 0.84, 0.16),
		"title": {"Français": "Domination Hebdomadaire", "English": "Weekly Domination", "Español": "Dominación Semanal"},
		"desc": {"Français": "Remporte 5 victoires cette semaine (%d/%d).", "English": "Win 5 matches this week (%d/%d).", "Español": "Gana 5 partidas esta semana (%d/%d)."},
	},
	{
		"id": "W_TRAP_AMBUSH",
		"tier": "weekly",
		"event": "trap_placed",
		"goal": 8,
		"coins": 380,
		"xp": 240,
		"icon": "res://assets/ui/icon_banana.png",
		"color": Color(1.0, 0.56, 0.16),
		"title": {"Français": "Stratège Implacable", "English": "Ruthless Strategist", "Español": "Estratega Implacable"},
		"desc": {"Français": "Pose 8 pièges ou cadeaux piégés cette semaine (%d/%d).", "English": "Plant 8 traps or baited gifts this week (%d/%d).", "Español": "Coloca 8 trampas esta semana (%d/%d)."},
	},
	{
		"id": "W_WALL_LOCK",
		"tier": "weekly",
		"event": "wall_block_detour",
		"goal": 12,
		"coins": 420,
		"xp": 260,
		"icon": "res://assets/ui/icon_wall.png",
		"color": Color(0.18, 0.90, 1.0),
		"title": {"Français": "Forteresse Imprenable", "English": "Unbreakable Fortress", "Español": "Fortaleza Inexpugnable"},
		"desc": {"Français": "Ralentis tes rivaux 12 fois avec des murs (+2 cases) (%d/%d).", "English": "Block rivals 12 times with +2 detour walls (%d/%d).", "Español": "Bloquea rivales 12 veces con muros (%d/%d)."},
	},
	{
		"id": "W_GIFT_RAID",
		"tier": "weekly",
		"event": "gift_collected",
		"goal": 15,
		"coins": 350,
		"xp": 220,
		"icon": "res://assets/ui/icon_xp.png",
		"color": Color(0.84, 0.36, 1.0),
		"title": {"Français": "Pilleur d'Arène", "English": "Arena Raider", "Español": "Saqueador de Arena"},
		"desc": {"Français": "Récupère 15 cadeaux mystères cette semaine (%d/%d).", "English": "Collect 15 mystery gifts this week (%d/%d).", "Español": "Recoge 15 regalos misteriosos esta semana (%d/%d)."},
	},
]

const CAREER_MILESTONES: Array[Dictionary] = [
	{
		"id": "C_FIRST_WIN",
		"stat": "wins",
		"goal": 1,
		"coins": 250,
		"xp": 150,
		"icon": "res://assets/ui/icon_trophy.png",
		"color": Color(1.0, 0.86, 0.16),
		"title": {"Français": "Première Couronne", "English": "First Crown", "Español": "Primera Corona"},
		"desc": {"Français": "Remporte ta 1re victoire officielle (%d/%d).", "English": "Win your first official match (%d/%d).", "Español": "Gana tu primera partida oficial (%d/%d)."},
	},
	{
		"id": "C_TEN_WINS",
		"stat": "wins",
		"goal": 10,
		"coins": 650,
		"xp": 450,
		"icon": "res://assets/ui/icon_trophy.png",
		"color": Color(1.0, 0.72, 0.14),
		"title": {"Français": "Vétéran des Arènes", "English": "Arena Veteran", "Español": "Veterano de Arena"},
		"desc": {"Français": "Cumule 10 victoires en carrière (%d/%d).", "English": "Reach 10 career victories (%d/%d).", "Español": "Alcanza 10 victorias (%d/%d)."},
	},
	{
		"id": "C_WALL_MASTER",
		"stat": "walls_placed",
		"goal": 50,
		"coins": 400,
		"xp": 280,
		"icon": "res://assets/ui/icon_wall.png",
		"color": Color(0.22, 0.88, 1.0),
		"title": {"Français": "Maître Bâtisseur", "English": "Master Builder", "Español": "Maestro Constructor"},
		"desc": {"Français": "Pose 50 murs tactiques en match (%d/%d).", "English": "Place 50 tactical walls in matches (%d/%d).", "Español": "Coloca 50 muros tácticos (%d/%d)."},
	},
	{
		"id": "C_TRAP_LEGEND",
		"stat": "traps_placed",
		"goal": 20,
		"coins": 420,
		"xp": 290,
		"icon": "res://assets/ui/icon_banana.png",
		"color": Color(1.0, 0.80, 0.16),
		"title": {"Français": "Génie du Piège", "English": "Trap Mastermind", "Español": "Genio de Trampas"},
		"desc": {"Français": "Déploie 20 pièges ou cadeaux piégés (%d/%d).", "English": "Deploy 20 traps or baited gifts (%d/%d).", "Español": "Despliega 20 trampas (%d/%d)."},
	},
	{
		"id": "C_POWER_SURGE",
		"stat": "powers_used",
		"goal": 30,
		"coins": 450,
		"xp": 300,
		"icon": "res://assets/ui/icon_dynamite.png",
		"color": Color(0.92, 0.34, 1.0),
		"title": {"Français": "Arsenal Complet", "English": "Full Arsenal", "Español": "Arsenal Completo"},
		"desc": {"Français": "Utilise 30 pouvoirs mystères en arène (%d/%d).", "English": "Use 30 mystery powers in arena (%d/%d).", "Español": "Usa 30 poderes misteriosos (%d/%d)."},
	},
	{
		"id": "C_COLLECTOR",
		"stat": "owned_cosmetics",
		"goal": 12,
		"coins": 550,
		"xp": 360,
		"icon": "res://assets/ui/icon_xp.png",
		"color": Color(0.32, 0.96, 0.62),
		"title": {"Français": "Icône de Style", "English": "Style Icon", "Español": "Ícono de Estilo"},
		"desc": {"Français": "Possède 12 objets cosmétiques 3D (%d/%d).", "English": "Own 12 3D cosmetic items (%d/%d).", "Español": "Posee 12 cosméticos 3D (%d/%d)."},
	},
]

static func get_mission_def(mission_id: String) -> Dictionary:
	for m in MISSION_POOL:
		if str(m["id"]) == mission_id:
			return m
	for w in WEEKLY_POOL:
		if str(w["id"]) == mission_id:
			return w
	for c in CAREER_MILESTONES:
		if str(c["id"]) == mission_id:
			return c
	return {}

static func _pick_deterministic_ids(pool: Array[Dictionary], seed_str: String, count: int) -> Array[String]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(seed_str)
	var indices: Array[int] = []
	for i in range(pool.size()):
		indices.append(i)
	for i in range(indices.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := indices[i]
		indices[i] = indices[j]
		indices[j] = tmp
	var out: Array[String] = []
	for k in range(mini(count, indices.size())):
		out.append(str(pool[indices[k]]["id"]))
	return out

static func get_default_active_missions(day_key: String = "") -> Array[Dictionary]:
	var dk := day_key if not day_key.is_empty() else ProgressionSecurity.get_utc_day_key()
	var ids := _pick_deterministic_ids(MISSION_POOL, "DAILY_" + dk, MAX_DAILY_MISSIONS)
	var out: Array[Dictionary] = []
	for mid in ids:
		out.append({"id": mid, "progress": 0, "claimed": false, "period_key": dk})
	return out

static func get_default_weekly_missions(week_key: String = "") -> Array[Dictionary]:
	var wk := week_key if not week_key.is_empty() else ProgressionSecurity.get_utc_week_key()
	var ids := _pick_deterministic_ids(WEEKLY_POOL, "WEEKLY_" + wk, MAX_WEEKLY_MISSIONS)
	var out: Array[Dictionary] = []
	for mid in ids:
		out.append({"id": mid, "progress": 0, "claimed": false, "period_key": wk})
	return out

static func normalize_missions(raw: Variant, day_key: String = "") -> Array[Dictionary]:
	var dk := day_key if not day_key.is_empty() else ProgressionSecurity.get_utc_day_key()
	var expected_ids := _pick_deterministic_ids(MISSION_POOL, "DAILY_" + dk, MAX_DAILY_MISSIONS)
	var existing_by_id: Dictionary = {}
	if raw is Array:
		for item in raw:
			if item is Dictionary:
				var pkey := str(item.get("period_key", ""))
				var mid := str(item.get("id", ""))
				if pkey == dk and not mid.is_empty():
					existing_by_id[mid] = item
	var out: Array[Dictionary] = []
	for mid in expected_ids:
		if existing_by_id.has(mid):
			var ex: Dictionary = existing_by_id[mid]
			var def := get_mission_def(mid)
			var goal := int(def.get("goal", 1))
			out.append({
				"id": mid,
				"progress": clampi(int(ex.get("progress", 0)), 0, goal),
				"claimed": bool(ex.get("claimed", false)),
				"period_key": dk,
			})
		else:
			out.append({"id": mid, "progress": 0, "claimed": false, "period_key": dk})
	return out

static func normalize_weekly_missions(raw: Variant, week_key: String = "") -> Array[Dictionary]:
	var wk := week_key if not week_key.is_empty() else ProgressionSecurity.get_utc_week_key()
	var expected_ids := _pick_deterministic_ids(WEEKLY_POOL, "WEEKLY_" + wk, MAX_WEEKLY_MISSIONS)
	var existing_by_id: Dictionary = {}
	if raw is Array:
		for item in raw:
			if item is Dictionary:
				var pkey := str(item.get("period_key", ""))
				var mid := str(item.get("id", ""))
				if pkey == wk and not mid.is_empty():
					existing_by_id[mid] = item
	var out: Array[Dictionary] = []
	for mid in expected_ids:
		if existing_by_id.has(mid):
			var ex: Dictionary = existing_by_id[mid]
			var def := get_mission_def(mid)
			var goal := int(def.get("goal", 1))
			out.append({
				"id": mid,
				"progress": clampi(int(ex.get("progress", 0)), 0, goal),
				"claimed": bool(ex.get("claimed", false)),
				"period_key": wk,
			})
		else:
			out.append({"id": mid, "progress": 0, "claimed": false, "period_key": wk})
	return out

static func record_event(missions: Array[Dictionary], event_key: String, amount: int = 1) -> Array[Dictionary]:
	var newly_completed: Array[Dictionary] = []
	var clamped_amt := clampi(amount, 1, 20)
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
		var nxt := mini(goal, prev + clamped_amt)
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

static func get_career_progress(def: Dictionary, profile: Dictionary, ranked: Dictionary) -> int:
	var stat_k := str(def.get("stat", ""))
	if stat_k == "wins":
		return maxi(0, int(ranked.get("wins", 0)))
	if stat_k == "owned_cosmetics":
		var arr: Variant = profile.get("owned_cosmetics", [])
		return (arr as Array).size() if arr is Array else 0
	var stats: Dictionary = profile.get("stats", {}) if profile.get("stats") is Dictionary else {}
	return maxi(0, int(stats.get(stat_k, 0)))

static func get_claimable_career_count(profile: Dictionary, ranked: Dictionary) -> int:
	var n := 0
	for def in CAREER_MILESTONES:
		var cid := str(def["id"])
		if ProgressionSecurity.has_claimed(profile, "career:" + cid):
			continue
		if get_career_progress(def, profile, ranked) >= int(def.get("goal", 1)):
			n += 1
	return n

static func claim_mission_strict(missions: Array[Dictionary], index: int, profile: Dictionary, tier_prefix: String) -> Dictionary:
	if index < 0 or index >= missions.size():
		return {"ok": false, "error": "Mission invalide."}
	if ProgressionSecurity.is_clock_rollback_detected(profile):
		return {"ok": false, "error": "Horloge système incohérente — réclamation refusée."}
	var entry: Dictionary = missions[index]
	var mid := str(entry.get("id", ""))
	var def := get_mission_def(mid)
	if def.is_empty():
		return {"ok": false, "error": "Mission introuvable."}
	var goal := int(def.get("goal", 1))
	if bool(entry.get("claimed", false)) or int(entry.get("progress", 0)) < goal:
		return {"ok": false, "error": "Objectif non atteint ou déjà réclamé."}
	var pkey := str(entry.get("period_key", ProgressionSecurity.get_utc_day_key()))
	var claim_key := "%s:%s:%s" % [tier_prefix, pkey, mid]
	var coins := int(def.get("coins", 100))
	var xp := int(def.get("xp", 80))
	if not ProgressionSecurity.record_claim(profile, claim_key, coins, xp):
		entry["claimed"] = true
		return {"ok": false, "error": "Récompense déjà enregistrée dans le registre."}
	entry["claimed"] = true
	return {"ok": true, "coins": coins, "xp": xp, "title": get_localized_title(def), "claim_key": claim_key}

static func claim_career_milestone_strict(milestone_id: String, profile: Dictionary, ranked: Dictionary) -> Dictionary:
	var def := get_mission_def(milestone_id)
	if def.is_empty() or not def.has("stat"):
		return {"ok": false, "error": "Exploit introuvable."}
	var claim_key := "career:" + milestone_id
	if ProgressionSecurity.has_claimed(profile, claim_key):
		return {"ok": false, "error": "Exploit déjà réclamé."}
	var prog := get_career_progress(def, profile, ranked)
	var goal := int(def.get("goal", 1))
	if prog < goal:
		return {"ok": false, "error": "Exploit non débloqué (%d/%d)." % [prog, goal]}
	var coins := int(def.get("coins", 200))
	var xp := int(def.get("xp", 120))
	if not ProgressionSecurity.record_claim(profile, claim_key, coins, xp):
		return {"ok": false, "error": "Exploit déjà enregistré."}
	return {"ok": true, "coins": coins, "xp": xp, "title": get_localized_title(def), "claim_key": claim_key}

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
