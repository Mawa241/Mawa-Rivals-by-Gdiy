extends RefCounted
class_name LeagueSeasonSystem

# ==============================================================================
# MAWA RIVALS — "L'ASCENSION INFINIE" PROCEDURAL LEAGUE & DIVISION ENGINE
# - 12 Major Prestige Leagues x 10 Divisions (10 -> 1) = 120 Structured Rungs
#     Bronze -> Argent -> Or -> Platine -> Émeraude -> Diamant -> Obsidienne
#     -> Maître -> Grand Maître -> Légende -> Mythique -> GOD
# - Beyond GOD 1 (global_step >= 120): 100% PROCEDURAL INFINITE ASCENSION
#     CELESTIAL ★1 -> TITAN ★2 -> OMNI-GOD ★3 -> SINGULARITÉ ★4 -> ... ★∞
# - Strict 10-race competitive tours with:
#     * Promotion (+1), Super-Saut (+2), Blitz (+3) merit division jumps
#     * Optional Early Lock-In ("Sécuriser +1 vs Doubler la mise pour +2/+3")
#     * Arrival Shield on first tour of a newly unlocked Major Tier
#     * Boss Guardian Gate on Division 1 -> Next Major Tier
#     * Procedural Rival Némésis across the 10-race tour (Émeraude+)
#     * Inter-Race Grudge Memory & 5-Axis Player Habit Profiler (Obsidienne+)
# ==============================================================================

const RACES_PER_SEASON: int = 10
const DIVISIONS_PER_TIER: int = 10
const BASE_TIER_COUNT: int = 12
const BASE_MAX_STEP: int = BASE_TIER_COUNT * DIVISIONS_PER_TIER # 120 = Ascension ★1

# ==============================================================================
# AAA CHARTED 40-WORLD DISCOVERY ROAD (ZERO MANUAL ARENA OR LEAGUE PICKING!)
# Players start in Ciel Éternel (Bronze 10, step 0) and progressively discover
# all 40 worlds by winning 10-race League Tours and climbing divisions!
# ==============================================================================
const WORLD_PROGRESSION_ROAD: Array[Dictionary] = [
	{"world_num": 1,  "unlock_step": 0,   "arena_id": "ciel_eternel"},
	{"world_num": 2,  "unlock_step": 1,   "arena_id": "sanctuaire_sakura"},
	{"world_num": 3,  "unlock_step": 2,   "arena_id": "jungle_royale"},
	{"world_num": 4,  "unlock_step": 4,   "arena_id": "pyramides_gizeh"},
	{"world_num": 5,  "unlock_step": 6,   "arena_id": "lagon_pirates"},
	{"world_num": 6,  "unlock_step": 8,   "arena_id": "savane_soleil"},
	{"world_num": 7,  "unlock_step": 9,   "arena_id": "mont_volcanique"},
	{"world_num": 8,  "unlock_step": 10,  "arena_id": "royaume_glace"},
	{"world_num": 9,  "unlock_step": 13,  "arena_id": "machu_picchu"},
	{"world_num": 10, "unlock_step": 16,  "arena_id": "table_festin"},
	{"world_num": 11, "unlock_step": 19,  "arena_id": "colisee_rome"},
	{"world_num": 12, "unlock_step": 20,  "arena_id": "taj_mahal"},
	{"world_num": 13, "unlock_step": 23,  "arena_id": "venise_canaux"},
	{"world_num": 14, "unlock_step": 26,  "arena_id": "grande_muraille"},
	{"world_num": 15, "unlock_step": 29,  "arena_id": "canyon_petra"},
	{"world_num": 16, "unlock_step": 30,  "arena_id": "paris_eiffel"},
	{"world_num": 17, "unlock_step": 33,  "arena_id": "temple_maya"},
	{"world_num": 18, "unlock_step": 36,  "arena_id": "atoll_corail"},
	{"world_num": 19, "unlock_step": 39,  "arena_id": "fjord_boreal"},
	{"world_num": 20, "unlock_step": 40,  "arena_id": "chateau_royal"},
	{"world_num": 21, "unlock_step": 43,  "arena_id": "sanctuaire_automne"},
	{"world_num": 22, "unlock_step": 46,  "arena_id": "patisserie_royale"},
	{"world_num": 23, "unlock_step": 49,  "arena_id": "cite_emeraude"},
	{"world_num": 24, "unlock_step": 50,  "arena_id": "grotte_cristal"},
	{"world_num": 25, "unlock_step": 53,  "arena_id": "venise_carnaval"},
	{"world_num": 26, "unlock_step": 56,  "arena_id": "bibliotheque_magique"},
	{"world_num": 27, "unlock_step": 59,  "arena_id": "atlantis_abysses"},
	{"world_num": 28, "unlock_step": 60,  "arena_id": "cite_steampunk"},
	{"world_num": 29, "unlock_step": 64,  "arena_id": "laboratoire_alchimie"},
	{"world_num": 30, "unlock_step": 69,  "arena_id": "canyon_rubis"},
	{"world_num": 31, "unlock_step": 70,  "arena_id": "grotte_magma"},
	{"world_num": 32, "unlock_step": 75,  "arena_id": "neo_metropolis"},
	{"world_num": 33, "unlock_step": 79,  "arena_id": "base_lunaire"},
	{"world_num": 34, "unlock_step": 80,  "arena_id": "colonie_mars"},
	{"world_num": 35, "unlock_step": 86,  "arena_id": "vaisseau_amiral"},
	{"world_num": 36, "unlock_step": 90,  "arena_id": "olympe_soleil"},
	{"world_num": 37, "unlock_step": 96,  "arena_id": "observatoire_celeste"},
	{"world_num": 38, "unlock_step": 100, "arena_id": "station_supernova"},
	{"world_num": 39, "unlock_step": 107, "arena_id": "archive_astrale"},
	{"world_num": 40, "unlock_step": 110, "arena_id": "arene_galactique"},
]

static func get_peak_step(ranked_profile: Dictionary) -> int:
	ensure_season_fields(ranked_profile)
	var cur := maxi(0, int(ranked_profile.get("global_step", 0)))
	var hi := maxi(cur, int(ranked_profile.get("highest_step", cur)))
	ranked_profile["highest_step"] = hi
	return hi

static func get_unlocked_worlds(ranked_profile: Dictionary) -> Array[Dictionary]:
	var peak := get_peak_step(ranked_profile)
	var out: Array[Dictionary] = []
	for entry: Dictionary in WORLD_PROGRESSION_ROAD:
		if int(entry["unlock_step"]) <= peak:
			out.append(entry)
	if out.is_empty():
		out.append(WORLD_PROGRESSION_ROAD[0])
	return out

static func is_arena_unlocked(ranked_profile: Dictionary, arena_id: String) -> bool:
	var norm_id := ArenaCatalog.normalize_arena_id(arena_id)
	var peak := get_peak_step(ranked_profile)
	for entry: Dictionary in WORLD_PROGRESSION_ROAD:
		if str(entry["arena_id"]) == norm_id:
			return int(entry["unlock_step"]) <= peak
	return norm_id == ArenaCatalog.DEFAULT_ARENA_ID

static func get_current_stage_world(ranked_profile: Dictionary) -> Dictionary:
	ensure_season_fields(ranked_profile)
	var cur_step := maxi(0, int(ranked_profile.get("global_step", 0)))
	var current_entry: Dictionary = WORLD_PROGRESSION_ROAD[0]
	for entry: Dictionary in WORLD_PROGRESSION_ROAD:
		if int(entry["unlock_step"]) <= cur_step:
			current_entry = entry
		else:
			break
	return current_entry

static func get_next_locked_world(ranked_profile: Dictionary) -> Dictionary:
	var peak := get_peak_step(ranked_profile)
	for entry: Dictionary in WORLD_PROGRESSION_ROAD:
		if int(entry["unlock_step"]) > peak:
			var req_info := describe_step(int(entry["unlock_step"]))
			var enriched := entry.duplicate(true)
			enriched["unlock_rank_name"] = str(req_info["display_name"])
			enriched["unlock_rank_icon"] = str(req_info["icon"])
			return enriched
	return {}

static func resolve_charted_arena_id(ranked_profile: Dictionary, last_played_arena_id: String = "") -> String:
	ensure_season_fields(ranked_profile)
	var cur_step := maxi(0, int(ranked_profile.get("global_step", 0)))
	var races_played := clampi(int(ranked_profile.get("season_races", 0)), 0, RACES_PER_SEASON)
	var stage_entry := get_current_stage_world(ranked_profile)
	var stage_id := str(stage_entry["arena_id"])
	var unlocked := get_unlocked_worlds(ranked_profile)

	# Beyond GOD 1 (Ascension ★1..∞): all 40 worlds conquered -> deterministic varied Pantheon tour!
	if cur_step >= BASE_MAX_STEP and unlocked.size() >= 2:
		var pantheon_idx := posmod(cur_step * 7 + races_played * 11 + int(ranked_profile.get("season_number", 1)) * 3, unlocked.size())
		var cand_id := str(unlocked[pantheon_idx]["arena_id"])
		if cand_id == last_played_arena_id:
			cand_id = str(unlocked[(pantheon_idx + 1) % unlocked.size()]["arena_id"])
		return cand_id

	# On Race 1 of a division, Boss Race 10, or whenever only 1 world is unlocked, ALWAYS spotlight the Stage World!
	if unlocked.size() <= 1 or races_played == 0 or races_played == RACES_PER_SEASON - 1 or last_played_arena_id != stage_id:
		return stage_id

	# On intermediate races (e.g. Race 4 or Race 7) after already playing the Stage World, revisit a conquered world for variety (never a locked world!)
	if races_played in [3, 6, 8]:
		var rev_idx := posmod(cur_step + races_played, unlocked.size() - 1)
		var rev_id := str(unlocked[rev_idx]["arena_id"])
		if rev_id != stage_id:
			return rev_id
	return stage_id

static func get_newly_discovered_worlds(old_highest_step: int, new_highest_step: int) -> Array[Dictionary]:
	var discovered: Array[Dictionary] = []
	if new_highest_step <= old_highest_step:
		return discovered
	for entry: Dictionary in WORLD_PROGRESSION_ROAD:
		var u_step := int(entry["unlock_step"])
		if u_step > old_highest_step and u_step <= new_highest_step:
			var arena := ArenaCatalog.get_arena(str(entry["arena_id"]))
			var item := entry.duplicate(true)
			item["name"] = str(arena.get("name", entry["arena_id"]))
			item["badge"] = str(arena.get("badge", "🌍"))
			discovered.append(item)
	return discovered

const LEAGUE_TIERS: Array[Dictionary] = [
	{
		"index": 0, "id": "bronze", "name": "Bronze", "icon": "🥉",
		"color": Color(0.84, 0.54, 0.28), "accent": Color(1.0, 0.78, 0.50),
		"promote_pts": 40, "stay_pts": 0, "min_trophies": 0, "next_trophies": 250,
		"ai_skill": 0.44, "ai_depth": 1, "wall_mult": 0.70, "trap_mult": 0.74,
		"coalition_chance": 0.20, "betrayal_chance": 0.25, "turn_time": 16.0,
		"fail_xp_loss": 40, "fail_trophy_loss": 14, "relegate_xp_loss": 75, "relegate_trophy_loss": 28,
		"promote_coins": 240, "promote_xp": 160, "promote_trophies": 36,
		"unlock_feature": "Apprentissage tactique • Premiers pièges & personnalités IA",
		"desc": "L'Éveil du Labyrinthe — apprivoise les murs et les pièges.",
	},
	{
		"index": 1, "id": "argent", "name": "Argent", "icon": "🥈",
		"color": Color(0.78, 0.85, 0.94), "accent": Color(0.95, 0.98, 1.0),
		"promote_pts": 46, "stay_pts": 22, "min_trophies": 250, "next_trophies": 520,
		"ai_skill": 0.56, "ai_depth": 2, "wall_mult": 0.88, "trap_mult": 0.92,
		"coalition_chance": 0.36, "betrayal_chance": 0.32, "turn_time": 15.0,
		"fail_xp_loss": 55, "fail_trophy_loss": 18, "relegate_xp_loss": 100, "relegate_trophy_loss": 38,
		"promote_coins": 310, "promote_xp": 200, "promote_trophies": 42,
		"unlock_feature": "Premiers Pactes 2v1 • Usage actif des armes & cadeaux piégés",
		"desc": "Les Premiers Pactes — les bots commencent à se liguer contre toi.",
	},
	{
		"index": 2, "id": "or", "name": "Or", "icon": "🥇",
		"color": Color(1.0, 0.84, 0.20), "accent": Color(1.0, 0.96, 0.60),
		"promote_pts": 52, "stay_pts": 26, "min_trophies": 520, "next_trophies": 840,
		"ai_skill": 0.66, "ai_depth": 2, "wall_mult": 1.00, "trap_mult": 1.06,
		"coalition_chance": 0.48, "betrayal_chance": 0.38, "turn_time": 15.0,
		"fail_xp_loss": 70, "fail_trophy_loss": 22, "relegate_xp_loss": 125, "relegate_trophy_loss": 46,
		"promote_coins": 390, "promote_xp": 245, "promote_trophies": 48,
		"unlock_feature": "1 Mutateur procédural par course • Rancunes intra-match",
		"desc": "Guerre des Murs — l'arène mute et les rancunes s'allument.",
	},
	{
		"index": 3, "id": "platine", "name": "Platine", "icon": "💠",
		"color": Color(0.36, 0.94, 0.88), "accent": Color(0.76, 1.0, 0.98),
		"promote_pts": 56, "stay_pts": 30, "min_trophies": 840, "next_trophies": 1220,
		"ai_skill": 0.74, "ai_depth": 2, "wall_mult": 1.10, "trap_mult": 1.16,
		"coalition_chance": 0.58, "betrayal_chance": 0.44, "turn_time": 14.0,
		"fail_xp_loss": 85, "fail_trophy_loss": 26, "relegate_xp_loss": 150, "relegate_trophy_loss": 54,
		"promote_coins": 480, "promote_xp": 290, "promote_trophies": 54,
		"unlock_feature": "Save-for-Kill (économie de murs) • Coups de bluff sur flancs",
		"desc": "Pièges & Trahisons — les bots gardent leurs murs pour t'achever.",
	},
	{
		"index": 4, "id": "emeraude", "name": "Émeraude", "icon": "💚",
		"color": Color(0.18, 0.88, 0.46), "accent": Color(0.64, 1.0, 0.78),
		"promote_pts": 60, "stay_pts": 33, "min_trophies": 1220, "next_trophies": 1650,
		"ai_skill": 0.80, "ai_depth": 2, "wall_mult": 1.18, "trap_mult": 1.24,
		"coalition_chance": 0.66, "betrayal_chance": 0.48, "turn_time": 14.0,
		"fail_xp_loss": 100, "fail_trophy_loss": 30, "relegate_xp_loss": 175, "relegate_trophy_loss": 62,
		"promote_coins": 580, "promote_xp": 340, "promote_trophies": 60,
		"unlock_feature": "Rival Némésis officiel sur 10 courses • Prime Némésis",
		"desc": "Machiavélisme Pur — un Rival Némésis te traque toute la tournée.",
	},
	{
		"index": 5, "id": "diamant", "name": "Diamant", "icon": "💎",
		"color": Color(0.32, 0.82, 1.0), "accent": Color(0.76, 0.94, 1.0),
		"promote_pts": 64, "stay_pts": 36, "min_trophies": 1650, "next_trophies": 2150,
		"ai_skill": 0.86, "ai_depth": 3, "wall_mult": 1.24, "trap_mult": 1.30,
		"coalition_chance": 0.74, "betrayal_chance": 0.52, "turn_time": 13.5,
		"fail_xp_loss": 115, "fail_trophy_loss": 34, "relegate_xp_loss": 200, "relegate_trophy_loss": 70,
		"promote_coins": 700, "promote_xp": 400, "promote_trophies": 68,
		"unlock_feature": "IA 3 coups d'avance • Tenailles en ciseaux & Événement Tour 10",
		"desc": "Calcul Grand Maître — double-murs, fourchettes et chaos au tour 10.",
	},
	{
		"index": 6, "id": "obsidienne", "name": "Obsidienne", "icon": "🖤",
		"color": Color(0.68, 0.34, 0.96), "accent": Color(0.92, 0.68, 1.0),
		"promote_pts": 67, "stay_pts": 39, "min_trophies": 2150, "next_trophies": 2700,
		"ai_skill": 0.90, "ai_depth": 3, "wall_mult": 1.28, "trap_mult": 1.36,
		"coalition_chance": 0.80, "betrayal_chance": 0.55, "turn_time": 13.0,
		"fail_xp_loss": 130, "fail_trophy_loss": 38, "relegate_xp_loss": 225, "relegate_trophy_loss": 78,
		"promote_coins": 840, "promote_xp": 460, "promote_trophies": 75,
		"unlock_feature": "IA Adaptative : les bots profilent TES habitudes de jeu !",
		"desc": "Chasse Impitoyable — l'IA lit ton style et contre tes réflexes.",
	},
	{
		"index": 7, "id": "maitre", "name": "Maître", "icon": "🔥",
		"color": Color(1.0, 0.44, 0.18), "accent": Color(1.0, 0.80, 0.46),
		"promote_pts": 70, "stay_pts": 42, "min_trophies": 2700, "next_trophies": 3350,
		"ai_skill": 0.93, "ai_depth": 3, "wall_mult": 1.32, "trap_mult": 1.40,
		"coalition_chance": 0.85, "betrayal_chance": 0.58, "turn_time": 12.0,
		"fail_xp_loss": 145, "fail_trophy_loss": 44, "relegate_xp_loss": 250, "relegate_trophy_loss": 88,
		"promote_coins": 1000, "promote_xp": 530, "promote_trophies": 84,
		"unlock_feature": "Mémoire Inter-Courses (10 courses) • Chrono nerveux 12s",
		"desc": "Les Tenailles Infernales — les bots se souviennent de ta course d'avant.",
	},
	{
		"index": 8, "id": "grand_maitre", "name": "Grand Maître", "icon": "👑",
		"color": Color(1.0, 0.24, 0.42), "accent": Color(1.0, 0.68, 0.78),
		"promote_pts": 73, "stay_pts": 45, "min_trophies": 3350, "next_trophies": 4100,
		"ai_skill": 0.96, "ai_depth": 3, "wall_mult": 1.36, "trap_mult": 1.44,
		"coalition_chance": 0.89, "betrayal_chance": 0.62, "turn_time": 12.0,
		"fail_xp_loss": 165, "fail_trophy_loss": 50, "relegate_xp_loss": 280, "relegate_trophy_loss": 98,
		"promote_coins": 1200, "promote_xp": 610, "promote_trophies": 94,
		"unlock_feature": "Lecture des pouvoirs en main • 1 à 2 Mutateurs cumulés",
		"desc": "Guerre Psychologique Totale — l'IA anticipe ton Marteau et ton Swap.",
	},
	{
		"index": 9, "id": "legende", "name": "Légende", "icon": "⚡",
		"color": Color(1.0, 0.88, 0.22), "accent": Color(1.0, 0.98, 0.72),
		"promote_pts": 76, "stay_pts": 47, "min_trophies": 4100, "next_trophies": 5000,
		"ai_skill": 0.98, "ai_depth": 3, "wall_mult": 1.40, "trap_mult": 1.48,
		"coalition_chance": 0.93, "betrayal_chance": 0.65, "turn_time": 11.5,
		"fail_xp_loss": 185, "fail_trophy_loss": 56, "relegate_xp_loss": 310, "relegate_trophy_loss": 110,
		"promote_coins": 1450, "promote_xp": 700, "promote_trophies": 106,
		"unlock_feature": "Chasse Royale 3v1 possible • Pression maximale",
		"desc": "Le Panthéon MAWA — si tu domines, toute la table s'unit contre toi.",
	},
	{
		"index": 10, "id": "mythique", "name": "Mythique", "icon": "🌌",
		"color": Color(0.76, 0.26, 1.0), "accent": Color(0.42, 0.96, 1.0),
		"promote_pts": 78, "stay_pts": 49, "min_trophies": 5000, "next_trophies": 6200,
		"ai_skill": 0.99, "ai_depth": 3, "wall_mult": 1.44, "trap_mult": 1.52,
		"coalition_chance": 0.95, "betrayal_chance": 0.68, "turn_time": 11.0,
		"fail_xp_loss": 210, "fail_trophy_loss": 64, "relegate_xp_loss": 350, "relegate_trophy_loss": 124,
		"promote_coins": 1750, "promote_xp": 820, "promote_trophies": 120,
		"unlock_feature": "Bots Hybrides (Double Archétype) • 2 Mutateurs + Cataclysme",
		"desc": "Règles Mutantes — des cerveaux hybrides (Maître-Sadique, Machiavel-Flèche).",
	},
	{
		"index": 11, "id": "god", "name": "GOD", "icon": "☀️",
		"color": Color(1.0, 0.94, 0.56), "accent": Color(1.0, 0.42, 0.88),
		"promote_pts": 80, "stay_pts": 51, "min_trophies": 6200, "next_trophies": 8000,
		"ai_skill": 1.00, "ai_depth": 3, "wall_mult": 1.48, "trap_mult": 1.56,
		"coalition_chance": 0.97, "betrayal_chance": 0.72, "turn_time": 10.0,
		"fail_xp_loss": 240, "fail_trophy_loss": 72, "relegate_xp_loss": 400, "relegate_trophy_loss": 140,
		"promote_coins": 2200, "promote_xp": 980, "promote_trophies": 140,
		"unlock_feature": "Chrono Blitz 10s • 2-3 Mutateurs • Porte de l'Ascension Infinie",
		"desc": "L'Arène des Dieux — seul le génie tactique pur survit ici.",
	},
]

# Procedural Infinite Ascension Cosmic Archetypes (beyond GOD 1 -> ★1, ★2, ★3, ... ★∞)
const ASCENSION_NAMES: Array[Dictionary] = [
	{"name": "Céleste", "icon": "✨", "hue": 0.54},
	{"name": "Titan", "icon": "🔱", "hue": 0.08},
	{"name": "Omni-God", "icon": "🌟", "hue": 0.14},
	{"name": "Singularité", "icon": "🕳️", "hue": 0.78},
	{"name": "Archonte", "icon": "👁️", "hue": 0.88},
	{"name": "Éternel", "icon": "♾️", "hue": 0.46},
	{"name": "Souverain", "icon": "👑", "hue": 0.02},
]

# Handcrafted League Boss Guardians for Division 1 gates (tiers 0..11)
const TIER_BOSS_GUARDIANS: Array[Dictionary] = [
	{"name": "Forge-Fer", "title": "Gardien de Bronze", "char_id": "rouge", "archetype": "PREDATOR", "secondary": "SPRINTER", "intro": "Tu veux entrer en Argent ? Passe-moi dessus d'abord !"},
	{"name": "Baron d'Argent", "title": "Sentinelle d'Argent", "char_id": "bleu", "archetype": "SCHEMER", "secondary": "PREDATOR", "intro": "L'Or se mérite par la ruse. Mes murs sont déjà prêts !"},
	{"name": "L'Architecte Doré", "title": "Gardien d'Or", "char_id": "jaune", "archetype": "TORMENTOR", "secondary": "SCHEMER", "intro": "Chaque cadeau sur ce plateau est un piège rien que pour toi !"},
	{"name": "L'Ombre de Jade", "title": "Gardien de Platine", "char_id": "vert", "archetype": "SCHEMER", "secondary": "SPRINTER", "intro": "Tu ne me verras même pas fermer ton dernier couloir !"},
	{"name": "Viper Émeraude", "title": "Gardien d'Émeraude", "char_id": "vert_lime", "archetype": "VENGEFUL", "secondary": "TORMENTOR", "intro": "Bienvenue à la porte du Diamant : personne ne passe indemne !"},
	{"name": "Prisme Fatal", "title": "Gardien de Diamant", "char_id": "cyan", "archetype": "PREDATOR", "secondary": "SCHEMER", "intro": "J'ai déjà calculé tes 3 prochains tours. Abandonne !"},
	{"name": "Le Bourreau Noir", "title": "Gardien d'Obsidienne", "char_id": "gris_anthracite", "archetype": "TORMENTOR", "secondary": "PREDATOR", "intro": "Je connais toutes tes habitudes. Ton couloir préféré est condamné !"},
	{"name": "Pyro-Maître", "title": "Gardien Maître", "char_id": "orange", "archetype": "PREDATOR", "secondary": "VENGEFUL", "intro": "12 secondes par tour, zéro erreur permise. Montre-moi ton niveau !"},
	{"name": "Impératrice Carmin", "title": "Gardienne Grand Maître", "char_id": "magenta", "archetype": "SCHEMER", "secondary": "TORMENTOR", "intro": "Même ton Marteau ne sauvera pas ta course aujourd'hui !"},
	{"name": "Empereur MAWA", "title": "Gardien Légende", "char_id": "violet", "archetype": "PREDATOR", "secondary": "SCHEMER", "intro": "Toute la table obéit à mon signal. Chasse Royale ouverte !"},
	{"name": "Oracle Mythique", "title": "Gardien Mythique", "char_id": "indigo", "archetype": "TORMENTOR", "secondary": "PREDATOR", "intro": "Les règles mutent, mes pièges doublent. Prouve ta légende !"},
	{"name": "SOLARIS PRIME", "title": "Dieu du Labyrinthe", "char_id": "jaune", "archetype": "PREDATOR", "secondary": "TORMENTOR", "intro": "Dernière porte avant l'Ascension Infinie. Affronte un Dieu !"},
]

const BOSS_PREFIXES: Array[String] = ["Archonte", "Souverain", "Héraut", "Colosse", "Avatar", "Chronos", "Zénith"]
const BOSS_SUFFIXES: Array[String] = ["d'Éclipse", "du Vide", "Solaire", "du Prisme", "Astral", "Oméga", "de l'Infini"]

const NEMESIS_POOL: Array[Dictionary] = [
	{"char_id": "rouge", "name": "Kuro-Roi"},
	{"char_id": "vert", "name": "Kage-Zero"},
	{"char_id": "jaune", "name": "Volt-X"},
	{"char_id": "violet", "name": "Nyx-Ombre"},
	{"char_id": "orange", "name": "Blaze-99"},
	{"char_id": "cyan", "name": "Frost-Byte"},
	{"char_id": "magenta", "name": "Vexa-Nova"},
	{"char_id": "gris_anthracite", "name": "Drako-Roc"},
]

# Dynamic unpredictable match table moods (prevents repetitive bot patterns!)
const TABLE_MOODS: Array[Dictionary] = [
	{
		"id": "balanced", "label": "Table Équilibrée", "icon": "⚖",
		"skill_delta": 0.0, "coalition_delta": 0.0, "infighting_delta": 0.0, "forced_archetypes": [],
	},
	{
		"id": "ambush", "label": "Table Embûche", "icon": "🪤",
		"skill_delta": 0.04, "coalition_delta": 0.16, "infighting_delta": -0.05, "forced_archetypes": ["TORMENTOR", "SCHEMER"],
	},
	{
		"id": "civil_war", "label": "Guerre Civile IA", "icon": "⚔",
		"skill_delta": 0.02, "coalition_delta": -0.10, "infighting_delta": 0.28, "forced_archetypes": ["CHAOS", "VENGEFUL"],
	},
	{
		"id": "manhunt", "label": "Chasse au Leader", "icon": "🎯",
		"skill_delta": 0.05, "coalition_delta": 0.24, "infighting_delta": -0.08, "forced_archetypes": ["SCHEMER", "PREDATOR"],
	},
	{
		"id": "boss_rush", "label": "Défi du Boss", "icon": "👹",
		"skill_delta": 0.07, "coalition_delta": 0.12, "infighting_delta": 0.04, "forced_archetypes": ["PREDATOR", "SPRINTER"],
	},
]

# ------------------------------------------------------------------------------
# PROCEDURAL TIER & INFINITE STEP RESOLVERS
# ------------------------------------------------------------------------------
static func get_tier(tier_index: int) -> Dictionary:
	var idx := maxi(0, tier_index)
	if idx < LEAGUE_TIERS.size():
		return LEAGUE_TIERS[idx].duplicate(true)
	# Procedural Infinite Ascension Tier (tier_index >= 12 -> Ascension ★1 .. ★∞!)
	var star: int = idx - BASE_TIER_COUNT + 1
	var arch: Dictionary = ASCENSION_NAMES[(star - 1) % ASCENSION_NAMES.size()]
	var cycle: int = int((star - 1) / ASCENSION_NAMES.size())
	var hue := fposmod(float(arch["hue"]) + float(cycle) * 0.17, 1.0)
	var col := Color.from_hsv(hue, 0.78, 1.0)
	var acc := Color.from_hsv(fposmod(hue + 0.12, 1.0), 0.55, 1.0)
	# Asymptotic thresholds: gets harder forever, NEVER mathematically impossible!
	var promote_pts := mini(84, 80 + int(star / 3))
	var stay_pts := mini(56, 51 + int(star / 4))
	return {
		"index": idx,
		"id": "ascension_%d" % star,
		"name": "%s ★%d" % [str(arch["name"]), star],
		"icon": str(arch["icon"]),
		"color": col,
		"accent": acc,
		"promote_pts": promote_pts,
		"stay_pts": stay_pts,
		"min_trophies": 8000 + (star - 1) * 1500,
		"next_trophies": 8000 + star * 1500,
		"ai_skill": 1.0,
		"ai_depth": 3,
		"wall_mult": minf(1.65, 1.48 + float(star) * 0.025),
		"trap_mult": minf(1.75, 1.56 + float(star) * 0.028),
		"coalition_chance": 0.98,
		"betrayal_chance": 0.74,
		"turn_time": 10.0,
		"fail_xp_loss": 250 + mini(200, star * 15),
		"fail_trophy_loss": 75 + mini(60, star * 5),
		"relegate_xp_loss": 420 + mini(300, star * 20),
		"relegate_trophy_loss": 145 + mini(80, star * 8),
		"promote_coins": 2400 + mini(2600, star * 250),
		"promote_xp": 1100 + mini(1400, star * 120),
		"promote_trophies": 150 + mini(100, star * 10),
		"ascension_star": star,
		"unlock_feature": "Ascension Infinie ★%d • 2–3 Mutateurs procéduraux + Boss Cosmique" % star,
		"desc": "Ascension Cosmique ★%d — escalade procédurale sans plafond." % star,
	}

static func describe_step(global_step: int) -> Dictionary:
	var step := maxi(0, global_step)
	if step < BASE_MAX_STEP:
		var tier_idx: int = int(step / DIVISIONS_PER_TIER)
		var sub_idx: int = step % DIVISIONS_PER_TIER # 0 = Div 10 .. 9 = Div 1
		var div: int = DIVISIONS_PER_TIER - sub_idx
		var tier := get_tier(tier_idx)
		# Gentle within-tier escalation from Div 10 -> Div 1!
		var frac := float(sub_idx) / float(DIVISIONS_PER_TIER - 1)
		var promote_pts := mini(84, int(tier["promote_pts"]) + int(round(frac * 4.0)))
		var stay_pts := 0 if (tier_idx == 0 and div >= 8) else mini(promote_pts - 12, int(tier["stay_pts"]) + int(round(frac * 3.0)))
		var super_jump_pts := mini(94, promote_pts + 18)
		var blitz_jump_pts := mini(100, promote_pts + 26)
		var skill_adj := clampf(float(tier["ai_skill"]) - 0.04 + frac * 0.06, 0.36, 1.0)
		return {
			"global_step": step,
			"tier_index": tier_idx,
			"division": div,
			"ascension_star": 0,
			"tier": tier,
			"name": str(tier["name"]),
			"display_name": "%s %d" % [str(tier["name"]), div],
			"short_name": "%s %d" % [str(tier["name"]), div],
			"icon": str(tier["icon"]),
			"color": tier["color"],
			"accent": tier["accent"],
			"promote_pts": promote_pts,
			"stay_pts": stay_pts,
			"super_jump_pts": super_jump_pts,
			"blitz_jump_pts": blitz_jump_pts,
			"ai_skill": skill_adj,
			"ai_depth": int(tier["ai_depth"]),
			"is_boss_gate": (div == 1),
			"is_infinite": false,
		}
	# Infinite Procedural Ascension (step >= 120 -> ★1, ★2, ★3, ... ★∞)
	var star := step - BASE_MAX_STEP + 1
	var tier_idx := BASE_TIER_COUNT + star - 1
	var tier := get_tier(tier_idx)
	var promote_pts := int(tier["promote_pts"])
	var stay_pts := int(tier["stay_pts"])
	return {
		"global_step": step,
		"tier_index": tier_idx,
		"division": 0,
		"ascension_star": star,
		"tier": tier,
		"name": str(tier["name"]),
		"display_name": str(tier["name"]),
		"short_name": "Asc. ★%d" % star,
		"icon": str(tier["icon"]),
		"color": tier["color"],
		"accent": tier["accent"],
		"promote_pts": promote_pts,
		"stay_pts": stay_pts,
		"super_jump_pts": mini(96, promote_pts + 14),
		"blitz_jump_pts": mini(104, promote_pts + 20),
		"ai_skill": 1.0,
		"ai_depth": 3,
		"is_boss_gate": true, # Every Infinite Ascension star culminates in a Procedural Cosmic Boss!
		"is_infinite": true,
	}

static func get_boss_guardian_for_tier(tier_index: int) -> Dictionary:
	var idx := maxi(0, tier_index)
	if idx < TIER_BOSS_GUARDIANS.size():
		return TIER_BOSS_GUARDIANS[idx].duplicate(true)
	var star := idx - BASE_TIER_COUNT + 1
	var p := BOSS_PREFIXES[(star * 3) % BOSS_PREFIXES.size()]
	var s := BOSS_SUFFIXES[(star * 5 + 1) % BOSS_SUFFIXES.size()]
	var chars := ["jaune", "rouge", "bleu", "vert", "violet", "cyan", "magenta", "orange"]
	var archs := ["PREDATOR", "TORMENTOR", "SCHEMER", "VENGEFUL"]
	return {
		"name": "%s %s ★%d" % [p, s, star],
		"title": "Gardien Cosmique ★%d" % star,
		"char_id": chars[star % chars.size()],
		"archetype": archs[star % archs.size()],
		"secondary": archs[(star + 1) % archs.size()],
		"intro": "Ascension ★%d : personne n'a survécu à mon labyrinthe ! Prouve ta valeur !" % star,
	}

static func compute_global_rank_score(ranked_profile: Dictionary) -> int:
	ensure_season_fields(ranked_profile)
	var step := int(ranked_profile.get("global_step", 0))
	var pts := int(ranked_profile.get("season_points", 0))
	return step * 100 + clampi(pts, 0, 99)

# ------------------------------------------------------------------------------
# SAVE MIGRATION, NEMESIS, INTER-RACE GRUDGES & PLAYER HABIT PROFILER
# ------------------------------------------------------------------------------
static func ensure_season_fields(ranked_profile: Dictionary) -> Dictionary:
	if not ranked_profile.has("global_step"):
		# Migrate legacy 8-league saves cleanly without losing progress!
		if ranked_profile.has("league_index"):
			var old_lg := clampi(int(ranked_profile.get("league_index", 0)), 0, 11)
			# Legacy 0..7 -> Bronze..Légende; map to Division 10 of matching major tier
			var legacy_map: Array[int] = [0, 1, 2, 3, 5, 7, 8, 9]
			var mapped_tier: int = legacy_map[old_lg] if old_lg < legacy_map.size() else old_lg
			ranked_profile["global_step"] = mapped_tier * DIVISIONS_PER_TIER
		else:
			var t := int(ranked_profile.get("trophies", 120))
			var inferred_tier := 0
			for lg in LEAGUE_TIERS:
				if t >= int(lg["min_trophies"]):
					inferred_tier = int(lg["index"])
			ranked_profile["global_step"] = inferred_tier * DIVISIONS_PER_TIER

	var step := maxi(0, int(ranked_profile.get("global_step", 0)))
	ranked_profile["global_step"] = step
	var info := describe_step(step)
	ranked_profile["league_index"] = int(info["tier_index"])
	ranked_profile["division"] = int(info["division"])
	ranked_profile["ascension_star"] = int(info["ascension_star"])
	ranked_profile["season_races"] = clampi(int(ranked_profile.get("season_races", 0)), 0, RACES_PER_SEASON - 1)
	ranked_profile["season_points"] = maxi(0, int(ranked_profile.get("season_points", 0)))
	ranked_profile["season_number"] = maxi(1, int(ranked_profile.get("season_number", 1)))
	ranked_profile["legend_crowns"] = maxi(0, int(ranked_profile.get("legend_crowns", 0)))
	ranked_profile["loss_streak"] = maxi(0, int(ranked_profile.get("loss_streak", 0)))
	ranked_profile["arrival_shield"] = bool(ranked_profile.get("arrival_shield", false))
	ranked_profile["highest_step"] = maxi(step, int(ranked_profile.get("highest_step", step)))
	if not (ranked_profile.get("season_history") is Array):
		ranked_profile["season_history"] = []
	if not (ranked_profile.get("season_grudges") is Dictionary):
		ranked_profile["season_grudges"] = {}
	if not (ranked_profile.get("player_habits") is Dictionary):
		ranked_profile["player_habits"] = {
			"center_rush": 0.45,
			"gift_greed": 0.45,
			"early_wall": 0.40,
			"weapon_aggr": 0.40,
			"right_flank_bias": 0.50,
			"samples": 0,
		}
	ensure_season_nemesis(ranked_profile)
	return ranked_profile

static func ensure_season_nemesis(ranked_profile: Dictionary) -> Dictionary:
	var tier_idx := int(ranked_profile.get("league_index", 0))
	if tier_idx < 4:
		# Rival Némésis unlocks at Émeraude (tier 4)!
		if not (ranked_profile.get("season_nemesis") is Dictionary):
			ranked_profile["season_nemesis"] = {}
		return ranked_profile["season_nemesis"]
	var nem: Dictionary = ranked_profile.get("season_nemesis", {}) if ranked_profile.get("season_nemesis") is Dictionary else {}
	var snum := int(ranked_profile.get("season_number", 1))
	if nem.is_empty() or int(nem.get("season_number", -1)) != snum:
		var seed_idx := (snum * 7 + int(ranked_profile.get("global_step", 0)) * 3) % NEMESIS_POOL.size()
		var base_n: Dictionary = NEMESIS_POOL[seed_idx]
		nem = {
			"season_number": snum,
			"char_id": str(base_n["char_id"]),
			"name": str(base_n["name"]),
			"points": 0,
			"races_met": 0,
			"defeated_by_human": 0,
		}
		ranked_profile["season_nemesis"] = nem
	return nem

static func record_season_grudge(ranked_profile: Dictionary, bot_char_id: String, delta: float) -> void:
	ensure_season_fields(ranked_profile)
	if bot_char_id.is_empty():
		return
	var sg: Dictionary = ranked_profile["season_grudges"]
	var cur := float(sg.get(bot_char_id, 0.0))
	sg[bot_char_id] = clampf(cur + delta, 0.0, 10.0)

static func update_player_habits(ranked_profile: Dictionary, match_metrics: Dictionary) -> Dictionary:
	ensure_season_fields(ranked_profile)
	var h: Dictionary = ranked_profile["player_habits"]
	var samples := int(h.get("samples", 0))
	var alpha := 0.35 if samples >= 3 else 0.55
	for k: String in ["center_rush", "gift_greed", "early_wall", "weapon_aggr", "right_flank_bias"]:
		if match_metrics.has(k):
			var v := clampf(float(match_metrics[k]), 0.0, 1.0)
			h[k] = lerpf(float(h.get(k, 0.45)), v, alpha)
	h["samples"] = samples + 1
	ranked_profile["player_habits"] = h
	return h

static func get_player_style_summary(ranked_profile: Dictionary) -> Dictionary:
	ensure_season_fields(ranked_profile)
	var h: Dictionary = ranked_profile["player_habits"]
	var samples := int(h.get("samples", 0))
	if samples < 1:
		return {"title": "Profil en cours d'analyse", "icon": "🔍", "counter_hint": "Les bots observent tes premières courses…"}
	var cr := float(h.get("center_rush", 0.45))
	var gg := float(h.get("gift_greed", 0.45))
	var ew := float(h.get("early_wall", 0.40))
	var wa := float(h.get("weapon_aggr", 0.40))
	var rf := float(h.get("right_flank_bias", 0.50))
	if gg >= 0.62:
		return {"title": "Chasseur de Cadeaux", "icon": "🎁", "counter_hint": "Les bots minent les caisses sur ta route !"}
	if cr >= 0.62:
		return {"title": "Bélier Central", "icon": "🐂", "counter_hint": "Les bots verrouillent le milieu dès le début."}
	if wa >= 0.58:
		return {"title": "Artilleur Impitoyable", "icon": "🔫", "counter_hint": "Les bots gardent leur Fumigène contre tes tirs."}
	if ew >= 0.60:
		return {"title": "Bâtisseur Agressif", "icon": "🧱", "counter_hint": "Les bots conservent leurs murs pour t'achever en fin de match."}
	if rf >= 0.65:
		return {"title": "Ailier Droit", "icon": "↗️", "counter_hint": "Les bots ferment d'abord ton contournement à droite."}
	if rf <= 0.35:
		return {"title": "Ailier Gauche", "icon": "↖️", "counter_hint": "Les bots ferment d'abord ton contournement à gauche."}
	return {"title": "Caméléon Tactique", "icon": "🦎", "counter_hint": "Style équilibré — difficile à lire pour l'IA !"}

# ------------------------------------------------------------------------------
# SNAPSHOT & EARLY LOCK-IN
# ------------------------------------------------------------------------------
static func get_season_snapshot(ranked_profile: Dictionary) -> Dictionary:
	ensure_season_fields(ranked_profile)
	var step: int = int(ranked_profile["global_step"])
	var info := describe_step(step)
	var races: int = int(ranked_profile["season_races"])
	var pts: int = int(ranked_profile["season_points"])
	var promote_pts: int = int(info["promote_pts"])
	var stay_pts: int = int(info["stay_pts"])
	var super_pts: int = int(info["super_jump_pts"])
	var blitz_pts: int = int(info["blitz_jump_pts"])
	var races_left := RACES_PER_SEASON - races
	var max_possible := pts + races_left * 12
	var pts_to_promote := maxi(0, promote_pts - pts)
	var pts_to_stay := maxi(0, stay_pts - pts)
	var is_boss_next := bool(info["is_boss_gate"]) and (races == RACES_PER_SEASON - 1)
	var status_tag := "en_cours"
	if pts >= blitz_pts:
		status_tag = "blitz_assure"
	elif pts >= super_pts:
		status_tag = "super_saut_assure"
	elif pts >= promote_pts:
		status_tag = "promotion_assuree"
	elif stay_pts > 0 and pts < stay_pts and races_left <= 3:
		status_tag = "danger_relegation"
	elif pts_to_promote > 0 and races_left <= 3 and max_possible >= promote_pts:
		status_tag = "sprint_final"

	var can_lock_early := (
		races >= 6
		and races < RACES_PER_SEASON
		and pts >= promote_pts
		and not bool(info["is_boss_gate"]) # Boss gates must be conquered on Race 10!
	)

	return {
		"global_step": step,
		"highest_step": int(ranked_profile.get("highest_step", step)),
		"league_index": int(info["tier_index"]),
		"division": int(info["division"]),
		"ascension_star": int(info["ascension_star"]),
		"tier": info["tier"],
		"name": str(info["name"]),
		"display_name": str(info["display_name"]),
		"short_name": str(info["short_name"]),
		"icon": str(info["icon"]),
		"color": info["color"],
		"accent": info["accent"],
		"season_number": int(ranked_profile["season_number"]),
		"races_played": races,
		"races_total": RACES_PER_SEASON,
		"races_left": races_left,
		"points": pts,
		"promote_pts": promote_pts,
		"stay_pts": stay_pts,
		"super_jump_pts": super_pts,
		"blitz_jump_pts": blitz_pts,
		"pts_to_promote": pts_to_promote,
		"pts_to_stay": pts_to_stay,
		"arrival_shield": bool(ranked_profile.get("arrival_shield", false)),
		"is_boss_gate": bool(info["is_boss_gate"]),
		"is_boss_next_race": is_boss_next,
		"boss_guardian": get_boss_guardian_for_tier(int(info["tier_index"])),
		"nemesis": (ranked_profile.get("season_nemesis", {}) as Dictionary).duplicate(true),
		"player_style": get_player_style_summary(ranked_profile),
		"can_lock_early": can_lock_early,
		"legend_crowns": int(ranked_profile.get("legend_crowns", 0)),
		"status_tag": status_tag,
		"global_rank_score": compute_global_rank_score(ranked_profile),
		"history": (ranked_profile["season_history"] as Array).duplicate(true),
		"stage_world": get_current_stage_world(ranked_profile),
		"next_world": get_next_locked_world(ranked_profile),
		"unlocked_worlds_count": get_unlocked_worlds(ranked_profile).size(),
		"total_worlds_count": WORLD_PROGRESSION_ROAD.size(),
	}

static func can_lock_promotion_early(ranked_profile: Dictionary) -> bool:
	return bool(get_season_snapshot(ranked_profile).get("can_lock_early", false))

static func lock_promotion_early(ranked_profile: Dictionary, player_profile: Dictionary) -> Dictionary:
	var snap := get_season_snapshot(ranked_profile)
	if not bool(snap.get("can_lock_early", false)):
		return {"ok": false, "reason": "Seuil non atteint ou Match de Boss requis."}
	var old_step := int(ranked_profile["global_step"])
	var old_highest := maxi(old_step, int(ranked_profile.get("highest_step", old_step)))
	var old_info := describe_step(old_step)
	var old_tier: Dictionary = old_info["tier"]
	var new_step := old_step + 1
	var new_highest := maxi(old_highest, new_step)
	var new_worlds := get_newly_discovered_worlds(old_highest, new_highest)
	var new_info := describe_step(new_step)
	var crossed_tier := int(new_info["tier_index"]) > int(old_info["tier_index"])

	var coins_b := int(old_tier["promote_coins"])
	var xp_b := int(old_tier["promote_xp"])
	var troph_b := int(old_tier["promote_trophies"])

	ranked_profile["global_step"] = new_step
	ranked_profile["highest_step"] = new_highest
	ranked_profile["league_index"] = int(new_info["tier_index"])
	ranked_profile["division"] = int(new_info["division"])
	ranked_profile["ascension_star"] = int(new_info["ascension_star"])
	ranked_profile["arrival_shield"] = crossed_tier
	ranked_profile["season_races"] = 0
	ranked_profile["season_points"] = 0
	ranked_profile["season_number"] = int(ranked_profile.get("season_number", 1)) + 1
	ranked_profile["season_history"] = []
	ranked_profile["season_grudges"] = {}
	ranked_profile["trophies"] = maxi(0, int(ranked_profile.get("trophies", 120)) + troph_b)
	player_profile["xp"] = maxi(0, int(player_profile.get("xp", 250)) + xp_b)
	player_profile["mawa_coins"] = maxi(0, int(player_profile.get("mawa_coins", 350)) + coins_b)
	ensure_season_nemesis(ranked_profile)

	return {
		"ok": true,
		"old_display": str(old_info["display_name"]),
		"new_display": str(new_info["display_name"]),
		"new_step": new_step,
		"coins_bonus": coins_b,
		"xp_bonus": xp_b,
		"trophy_bonus": troph_b,
		"newly_unlocked_worlds": new_worlds,
	}

# ------------------------------------------------------------------------------
# PER-RACE SCORING & MATCH TABLE FLOW DIRECTOR
# ------------------------------------------------------------------------------
static func compute_race_points(
	human_rank: int,
	total_players: int,
	abandoned: bool = false,
	broke_coalition: bool = false,
	defeated_boss: bool = false
) -> Dictionary:
	if abandoned:
		return {"base_pts": 0, "bonus_pts": 0, "total_pts": 0, "bonus_label": "Abandon (0 pt)"}
	var n := clampi(total_players, 2, 4)
	var r := clampi(human_rank, 1, n)
	var base := 0
	if n == 2:
		base = 10 if r == 1 else 2
	elif n == 3:
		base = 10 if r == 1 else (5 if r == 2 else 0)
	else:
		match r:
			1: base = 10
			2: base = 6
			3: base = 3
			_: base = 0
	var bonus := 0
	var labels: Array[String] = []
	if r == 1 and broke_coalition:
		bonus += 2
		labels.append("Briseur de Coalition (+2)")
	if r == 1 and defeated_boss:
		bonus += 3
		labels.append("Tueur de Gardien (+3)")
	return {"base_pts": base, "bonus_pts": bonus, "total_pts": base + bonus, "bonus_label": " • ".join(labels)}

static func roll_match_table_profile(ranked_profile: Dictionary, manual_difficulty_id: String = "auto_league") -> Dictionary:
	ensure_season_fields(ranked_profile)
	var step: int = int(ranked_profile["global_step"])
	var info := describe_step(step)
	var tier: Dictionary = info["tier"]
	var tier_idx: int = int(info["tier_index"])
	var win_streak: int = int(ranked_profile.get("win_streak", 0))
	var loss_streak: int = int(ranked_profile.get("loss_streak", 0))
	var races: int = int(ranked_profile.get("season_races", 0))
	var race_num := races + 1

	var base_skill: float = float(info["ai_skill"])
	var base_depth: int = int(info["ai_depth"])
	var wall_m: float = float(tier["wall_mult"])
	var trap_m: float = float(tier["trap_mult"])
	var coal_ch: float = float(tier["coalition_chance"])
	var betray_ch: float = float(tier["betrayal_chance"])
	var turn_time: float = float(tier.get("turn_time", 15.0))

	if manual_difficulty_id == "detente":
		base_skill = minf(base_skill, 0.44)
		base_depth = 1
		wall_m = 0.70
		trap_m = 0.72
		coal_ch = 0.18
		turn_time = 16.0
	elif manual_difficulty_id == "champion":
		base_skill = maxf(base_skill, 0.96)
		base_depth = 3
		wall_m = maxf(wall_m, 1.34)
		trap_m = maxf(trap_m, 1.42)
		coal_ch = maxf(coal_ch, 0.88)
	elif manual_difficulty_id == "chaos":
		base_skill = clampf(randf_range(0.56, 0.99), 0.56, 0.99)
		base_depth = 3 if base_skill >= 0.80 else 2
		wall_m = randf_range(0.88, 1.40)
		trap_m = randf_range(0.95, 1.48)
		coal_ch = randf_range(0.42, 0.94)

	var is_boss_match := bool(info["is_boss_gate"]) and (race_num == RACES_PER_SEASON)
	var boss_def := get_boss_guardian_for_tier(tier_idx) if is_boss_match else {}

	# Rival Némésis joins ~50% of races from Émeraude+ (guaranteed on Race 1, 5, 9!)
	var nem_info: Dictionary = ranked_profile.get("season_nemesis", {}) if ranked_profile.get("season_nemesis") is Dictionary else {}
	var include_nemesis := (not nem_info.is_empty()) and (not is_boss_match) and (race_num in [1, 5, 9] or randf() < 0.45)

	# Pick lively, unpredictable table mood ("Flow Director")
	var mood: Dictionary = TABLE_MOODS[0]
	var roll := randf()
	if is_boss_match:
		mood = TABLE_MOODS[4] # Défi du Boss!
	elif manual_difficulty_id == "chaos":
		mood = TABLE_MOODS[2] if roll < 0.5 else TABLE_MOODS[1]
	elif win_streak >= 2 or (races >= 7 and tier_idx >= 2 and roll < 0.45):
		mood = TABLE_MOODS[3] if roll < 0.62 else TABLE_MOODS[4]
	elif loss_streak >= 2:
		mood = TABLE_MOODS[2] if roll < 0.68 else TABLE_MOODS[0]
	else:
		if roll < 0.40: mood = TABLE_MOODS[0]
		elif roll < 0.62: mood = TABLE_MOODS[1]
		elif roll < 0.80: mood = TABLE_MOODS[2]
		elif roll < 0.92: mood = TABLE_MOODS[3]
		else: mood = TABLE_MOODS[4]

	var variance := randf_range(-0.04, 0.05)
	var flow_adj := clampf(float(win_streak) * 0.02 - float(loss_streak) * 0.025, -0.07, 0.06)
	var final_skill := clampf(base_skill + float(mood["skill_delta"]) + variance + flow_adj, 0.36, 1.0)
	var infighting := clampf(0.18 + float(mood["infighting_delta"]) + float(loss_streak) * 0.09, 0.05, 0.65)
	var final_coal := clampf(coal_ch + float(mood["coalition_delta"]) + float(win_streak) * 0.07 - float(loss_streak) * 0.06, 0.15, 0.98)

	# Procedural Mutators rolled cleanly for this division & race!
	var mutators := MatchMutatorDirector.roll_mutators_for_match(
		tier_idx,
		step,
		int(ranked_profile.get("season_number", 1)),
		race_num,
		manual_difficulty_id
	)

	return {
		"global_step": step,
		"league_index": tier_idx,
		"division": int(info["division"]),
		"ascension_star": int(info["ascension_star"]),
		"league_name": str(info["display_name"]),
		"league_icon": str(info["icon"]),
		"skill": final_skill,
		"depth": base_depth,
		"depth2": base_depth >= 2,
		"depth3": base_depth >= 3,
		"wall_mult": wall_m,
		"trap_mult": trap_m,
		"coalition_chance": final_coal,
		"betrayal_chance": betray_ch,
		"infighting": infighting,
		"turn_time": turn_time,
		"mood_id": str(mood["id"]),
		"mood_label": str(mood["label"]),
		"mood_icon": str(mood["icon"]),
		"forced_archetypes": (mood["forced_archetypes"] as Array).duplicate(),
		"player_is_hot": win_streak >= 2,
		"race_number": race_num,
		"races_total": RACES_PER_SEASON,
		"is_boss_match": is_boss_match,
		"boss_guardian": boss_def,
		"include_nemesis": include_nemesis,
		"nemesis": nem_info.duplicate(true) if include_nemesis else {},
		"season_grudges": (ranked_profile.get("season_grudges", {}) as Dictionary).duplicate(true),
		"player_habits": (ranked_profile.get("player_habits", {}) as Dictionary).duplicate(true),
		"allow_3v1_royal_hunt": tier_idx >= 9, # Légende+
		"allow_hybrid_archetypes": tier_idx >= 10, # Mythique+
		"allow_habit_counter": tier_idx >= 6, # Obsidienne+
		"allow_power_anticipation": tier_idx >= 8, # Grand Maître+
		"mutators": mutators,
	}

# ------------------------------------------------------------------------------
# APPLY RACE RESULT TO 10-RACE INFINITE ASCENT SEASON
# ------------------------------------------------------------------------------
static func apply_race_to_season(
	ranked_profile: Dictionary,
	player_profile: Dictionary,
	human_rank: int,
	total_players: int,
	abandoned: bool = false,
	broke_coalition: bool = false,
	defeated_boss: bool = false,
	nemesis_rank_in_match: int = -1
) -> Dictionary:
	ensure_season_fields(ranked_profile)
	var old_step: int = int(ranked_profile["global_step"])
	var old_highest: int = maxi(old_step, int(ranked_profile.get("highest_step", old_step)))
	var old_info := describe_step(old_step)
	var old_tier: Dictionary = old_info["tier"]
	var old_trophies: int = int(ranked_profile.get("trophies", 120))
	var old_xp: int = int(player_profile.get("xp", 250))

	var pts_res := compute_race_points(human_rank, total_players, abandoned, broke_coalition, defeated_boss)
	var earned_pts: int = int(pts_res["total_pts"])
	var race_num: int = int(ranked_profile["season_races"]) + 1
	var new_pts: int = int(ranked_profile["season_points"]) + earned_pts

	# Advance Rival Némésis points in parallel (even on races not directly met!)
	var nem: Dictionary = ranked_profile.get("season_nemesis", {}) if ranked_profile.get("season_nemesis") is Dictionary else {}
	if not nem.is_empty():
		var nem_gain := 0
		if nemesis_rank_in_match >= 1:
			nem["races_met"] = int(nem.get("races_met", 0)) + 1
			nem_gain = int(compute_race_points(nemesis_rank_in_match, total_players, false, false, false)["base_pts"])
			if not abandoned and human_rank < nemesis_rank_in_match:
				nem["defeated_by_human"] = int(nem.get("defeated_by_human", 0)) + 1
		else:
			# Simulated off-table race for the Némésis (keeps pressure alive!)
			var sim_r := randf()
			nem_gain = 10 if sim_r < 0.30 else (6 if sim_r < 0.68 else 3)
		nem["points"] = int(nem.get("points", 0)) + nem_gain
		ranked_profile["season_nemesis"] = nem

	# Update win / loss streaks
	var won := (not abandoned) and (human_rank == 1)
	ranked_profile["matches"] = int(ranked_profile.get("matches", 0)) + 1
	if won:
		ranked_profile["wins"] = int(ranked_profile.get("wins", 0)) + 1
		ranked_profile["win_streak"] = int(ranked_profile.get("win_streak", 0)) + 1
		ranked_profile["loss_streak"] = 0
		ranked_profile["best_streak"] = maxi(int(ranked_profile.get("best_streak", 0)), int(ranked_profile["win_streak"]))
	else:
		ranked_profile["win_streak"] = 0
		if abandoned or human_rank >= clampi(total_players, 2, 4):
			ranked_profile["loss_streak"] = int(ranked_profile.get("loss_streak", 0)) + 1
		else:
			ranked_profile["loss_streak"] = maxi(0, int(ranked_profile.get("loss_streak", 0)) - 1)

	# Per-race trophy movement
	var race_trophy_delta := 0
	if abandoned:
		race_trophy_delta = -24
	elif won:
		var streak_bonus := mini(20, (int(ranked_profile["win_streak"]) - 1) * 4)
		race_trophy_delta = 26 + streak_bonus + (6 if broke_coalition else 0) + (12 if defeated_boss else 0)
	elif total_players == 2:
		race_trophy_delta = -14
	elif human_rank == 2:
		race_trophy_delta = 10
	elif human_rank == 3:
		race_trophy_delta = -6
	else:
		race_trophy_delta = -18

	var hist: Array = (ranked_profile["season_history"] as Array).duplicate(true)
	hist.append({"race": race_num, "rank": human_rank if not abandoned else 4, "pts": earned_pts, "abandoned": abandoned})
	if hist.size() > RACES_PER_SEASON:
		hist = hist.slice(hist.size() - RACES_PER_SEASON)

	var season_completed := (race_num >= RACES_PER_SEASON)
	var season_outcome := "in_progress" # "in_progress"|"promoted"|"super_promoted"|"blitz_promoted"|"crown_defended"|"failed_stay"|"shield_saved"|"relegated"
	var new_step := old_step
	var steps_jumped := 0
	var xp_penalty := 40 if abandoned else 0
	var xp_bonus := 0
	var coins_bonus := 0
	var extra_trophy_delta := 0
	var nemesis_bounty_won := false
	var final_season_pts := new_pts

	if season_completed:
		# Check Rival Némésis 10-race bounty!
		if not nem.is_empty() and new_pts > int(nem.get("points", 0)):
			nemesis_bounty_won = true
			new_pts += 3
			final_season_pts = new_pts
			coins_bonus += 200
			xp_bonus += 150

		var promote_target: int = int(old_info["promote_pts"])
		var stay_target: int = int(old_info["stay_pts"])
		var super_target: int = int(old_info["super_jump_pts"])
		var blitz_target: int = int(old_info["blitz_jump_pts"])
		var had_shield: bool = bool(ranked_profile.get("arrival_shield", false))

		if new_pts >= promote_target:
			# Determine Merit Division Jump (+1, +2 Super-Saut, or +3 Blitz!)
			if new_pts >= blitz_target:
				steps_jumped = 3 if old_step < BASE_MAX_STEP else 2
				season_outcome = "blitz_promoted"
			elif new_pts >= super_target:
				steps_jumped = 2
				season_outcome = "super_promoted"
			else:
				steps_jumped = 1
				season_outcome = "crown_defended" if old_step >= BASE_MAX_STEP else "promoted"

			new_step = old_step + steps_jumped
			if new_step >= BASE_MAX_STEP:
				ranked_profile["legend_crowns"] = int(ranked_profile.get("legend_crowns", 0)) + 1
			var jump_mult := 1.0 + float(steps_jumped - 1) * 0.45
			xp_bonus += int(round(float(old_tier["promote_xp"]) * jump_mult))
			coins_bonus += int(round(float(old_tier["promote_coins"]) * jump_mult))
			extra_trophy_delta += int(round(float(old_tier["promote_trophies"]) * jump_mult))

			var new_info_check := describe_step(new_step)
			ranked_profile["arrival_shield"] = (int(new_info_check["tier_index"]) > int(old_info["tier_index"]))
		elif old_step > 0 and stay_target > 0 and new_pts < stay_target:
			if had_shield:
				# Arrival Shield absorbs cross-tier drop once, still resets 0/10 & applies fail XP loss!
				new_step = old_step
				season_outcome = "shield_saved"
				ranked_profile["arrival_shield"] = false
				xp_penalty += int(old_tier["fail_xp_loss"])
				extra_trophy_delta -= int(old_tier["fail_trophy_loss"])
			else:
				new_step = maxi(0, old_step - 1)
				steps_jumped = -1
				season_outcome = "relegated"
				ranked_profile["arrival_shield"] = false
				xp_penalty += int(old_tier["relegate_xp_loss"])
				extra_trophy_delta -= int(old_tier["relegate_trophy_loss"])
		else:
			new_step = old_step
			season_outcome = "failed_stay"
			ranked_profile["arrival_shield"] = false
			xp_penalty += int(old_tier["fail_xp_loss"])
			extra_trophy_delta -= int(old_tier["fail_trophy_loss"])

		# Reset 10-race tour & clear season grudges for fresh next tour!
		var post_info := describe_step(new_step)
		var new_highest := maxi(old_highest, new_step)
		ranked_profile["global_step"] = new_step
		ranked_profile["highest_step"] = new_highest
		ranked_profile["league_index"] = int(post_info["tier_index"])
		ranked_profile["division"] = int(post_info["division"])
		ranked_profile["ascension_star"] = int(post_info["ascension_star"])
		ranked_profile["season_races"] = 0
		ranked_profile["season_points"] = 0
		ranked_profile["season_number"] = int(ranked_profile.get("season_number", 1)) + 1
		ranked_profile["season_history"] = []
		ranked_profile["season_grudges"] = {}
		ensure_season_nemesis(ranked_profile)
	else:
		ranked_profile["season_races"] = race_num
		ranked_profile["season_points"] = new_pts
		ranked_profile["season_history"] = hist

	# Apply trophies, XP & Coins safely (floor at 0)
	var total_trophy_delta := race_trophy_delta + extra_trophy_delta
	var new_trophies := maxi(0, old_trophies + total_trophy_delta)
	ranked_profile["trophies"] = new_trophies

	var net_xp_season := xp_bonus - xp_penalty
	if net_xp_season != 0:
		player_profile["xp"] = maxi(0, old_xp + net_xp_season)
	if coins_bonus > 0:
		player_profile["mawa_coins"] = maxi(0, int(player_profile.get("mawa_coins", 0)) + coins_bonus)

	var new_info := describe_step(new_step)
	var new_tier: Dictionary = new_info["tier"]
	var old_lg_compat := old_tier.duplicate(true)
	old_lg_compat["display_name"] = str(old_info["display_name"])
	old_lg_compat["division"] = int(old_info["division"])
	var new_lg_compat := new_tier.duplicate(true)
	new_lg_compat["display_name"] = str(new_info["display_name"])
	new_lg_compat["division"] = int(new_info["division"])

	return {
		"delta": new_trophies - old_trophies,
		"old_trophies": old_trophies,
		"new_trophies": new_trophies,
		"old_step": old_step,
		"new_step": new_step,
		"steps_jumped": steps_jumped,
		"old_league": old_lg_compat,
		"new_league": new_lg_compat,
		"promoted": season_outcome in ["promoted", "super_promoted", "blitz_promoted", "crown_defended"],
		"relegated": season_outcome == "relegated",
		"failed_stay": season_outcome in ["failed_stay", "shield_saved"],
		"shield_saved": season_outcome == "shield_saved",
		"season_completed": season_completed,
		"season_outcome": season_outcome,
		"race_number": race_num,
		"races_total": RACES_PER_SEASON,
		"race_points": earned_pts,
		"race_bonus_pts": int(pts_res["bonus_pts"]),
		"race_bonus_label": str(pts_res["bonus_label"]),
		"season_points_after_race": final_season_pts,
		"promote_pts": int(old_info["promote_pts"]),
		"stay_pts": int(old_info["stay_pts"]),
		"super_jump_pts": int(old_info["super_jump_pts"]),
		"blitz_jump_pts": int(old_info["blitz_jump_pts"]),
		"season_xp_bonus": xp_bonus,
		"season_xp_penalty": xp_penalty,
		"season_coins_bonus": coins_bonus,
		"nemesis_bounty_won": nemesis_bounty_won,
		"nemesis_snapshot": nem.duplicate(true),
		"defeated_boss": defeated_boss,
		"win_streak": int(ranked_profile["win_streak"]),
		"legend_crowns": int(ranked_profile.get("legend_crowns", 0)),
		"newly_unlocked_worlds": get_newly_discovered_worlds(old_highest, maxi(old_highest, new_step)),
	}
