extends RefCounted
class_name LeagueSeasonSystem

# ==============================================================================
# MAWA RIVALS — 10-RACE COMPETITIVE LEAGUE SEASON SYSTEM
# - 8 Progressive Leagues: Bronze -> Argent -> Or -> Platine -> Diamant -> Maître
#   -> Grand Maître -> Légende MAWA
# - Strict 10-race tour per season:
#     * Reach >= promote_pts  -> PROMOTION + big Coins/XP/Trophies reward
#     * stay_pts <= pts < promote_pts -> FAILED PROMOTION (reset 0/10, lose XP & trophies)
#     * pts < stay_pts (tier > 0)     -> RELEGATION to lower league (reset 0/10, heavy XP & trophies loss)
# - Dynamic Flow & Anti-Predictability Table Moods ("ni trop facile, ni dégoûtant")
# ==============================================================================

const RACES_PER_SEASON: int = 10

const LEAGUE_TIERS: Array[Dictionary] = [
	{
		"index": 0,
		"id": "bronze",
		"name": "Bronze",
		"icon": "🥉",
		"color": Color(0.84, 0.54, 0.28),
		"promote_pts": 42,
		"stay_pts": 0,
		"min_trophies": 0,
		"next_trophies": 250,
		"ai_skill": 0.46,
		"ai_depth": 1,
		"wall_mult": 0.72,
		"trap_mult": 0.76,
		"coalition_chance": 0.22,
		"betrayal_chance": 0.25,
		"fail_xp_loss": 45,
		"fail_trophy_loss": 15,
		"relegate_xp_loss": 0,
		"relegate_trophy_loss": 0,
		"promote_coins": 280,
		"promote_xp": 180,
		"promote_trophies": 45,
		"desc": "Départ tactique — apprends à lire les murs et pièges.",
	},
	{
		"index": 1,
		"id": "argent",
		"name": "Argent",
		"icon": "🥈",
		"color": Color(0.78, 0.85, 0.94),
		"promote_pts": 50,
		"stay_pts": 24,
		"min_trophies": 250,
		"next_trophies": 520,
		"ai_skill": 0.62,
		"ai_depth": 2,
		"wall_mult": 0.92,
		"trap_mult": 0.96,
		"coalition_chance": 0.40,
		"betrayal_chance": 0.34,
		"fail_xp_loss": 65,
		"fail_trophy_loss": 22,
		"relegate_xp_loss": 115,
		"relegate_trophy_loss": 45,
		"promote_coins": 380,
		"promote_xp": 240,
		"promote_trophies": 55,
		"desc": "Rivaux malins — cadeaux piégés et premiers pactes contre toi.",
	},
	{
		"index": 2,
		"id": "or",
		"name": "Or",
		"icon": "🥇",
		"color": Color(1.0, 0.84, 0.20),
		"promote_pts": 56,
		"stay_pts": 28,
		"min_trophies": 520,
		"next_trophies": 860,
		"ai_skill": 0.74,
		"ai_depth": 2,
		"wall_mult": 1.06,
		"trap_mult": 1.12,
		"coalition_chance": 0.56,
		"betrayal_chance": 0.42,
		"fail_xp_loss": 85,
		"fail_trophy_loss": 28,
		"relegate_xp_loss": 145,
		"relegate_trophy_loss": 55,
		"promote_coins": 500,
		"promote_xp": 310,
		"promote_trophies": 65,
		"desc": "Stratèges sournois — calcul 2 coups d'avance et embuscades.",
	},
	{
		"index": 3,
		"id": "platine",
		"name": "Platine",
		"icon": "💠",
		"color": Color(0.40, 0.94, 0.86),
		"promote_pts": 62,
		"stay_pts": 32,
		"min_trophies": 860,
		"next_trophies": 1280,
		"ai_skill": 0.83,
		"ai_depth": 2,
		"wall_mult": 1.16,
		"trap_mult": 1.24,
		"coalition_chance": 0.68,
		"betrayal_chance": 0.48,
		"fail_xp_loss": 105,
		"fail_trophy_loss": 34,
		"relegate_xp_loss": 175,
		"relegate_trophy_loss": 65,
		"promote_coins": 650,
		"promote_xp": 380,
		"promote_trophies": 75,
		"desc": "Coalitions coordonnées — les bots te tendent des tenailles.",
	},
	{
		"index": 4,
		"id": "diamant",
		"name": "Diamant",
		"icon": "💎",
		"color": Color(0.36, 0.86, 1.0),
		"promote_pts": 66,
		"stay_pts": 36,
		"min_trophies": 1280,
		"next_trophies": 1780,
		"ai_skill": 0.90,
		"ai_depth": 3,
		"wall_mult": 1.24,
		"trap_mult": 1.32,
		"coalition_chance": 0.78,
		"betrayal_chance": 0.54,
		"fail_xp_loss": 125,
		"fail_trophy_loss": 40,
		"relegate_xp_loss": 210,
		"relegate_trophy_loss": 75,
		"promote_coins": 820,
		"promote_xp": 460,
		"promote_trophies": 85,
		"desc": "Arène impitoyable — double-murs, feintes et rancunes tenaces.",
	},
	{
		"index": 5,
		"id": "maitre",
		"name": "Maître",
		"icon": "🔥",
		"color": Color(0.95, 0.36, 1.0),
		"promote_pts": 70,
		"stay_pts": 40,
		"min_trophies": 1780,
		"next_trophies": 2400,
		"ai_skill": 0.95,
		"ai_depth": 3,
		"wall_mult": 1.30,
		"trap_mult": 1.38,
		"coalition_chance": 0.86,
		"betrayal_chance": 0.58,
		"fail_xp_loss": 145,
		"fail_trophy_loss": 46,
		"relegate_xp_loss": 245,
		"relegate_trophy_loss": 88,
		"promote_coins": 1050,
		"promote_xp": 540,
		"promote_trophies": 95,
		"desc": "Élite calculatrice — chaque coup mal pensé se paie cash.",
	},
	{
		"index": 6,
		"id": "grand_maitre",
		"name": "Grand Maître",
		"icon": "👑",
		"color": Color(1.0, 0.42, 0.24),
		"promote_pts": 74,
		"stay_pts": 44,
		"min_trophies": 2400,
		"next_trophies": 3200,
		"ai_skill": 0.98,
		"ai_depth": 3,
		"wall_mult": 1.36,
		"trap_mult": 1.44,
		"coalition_chance": 0.92,
		"betrayal_chance": 0.62,
		"fail_xp_loss": 165,
		"fail_trophy_loss": 54,
		"relegate_xp_loss": 280,
		"relegate_trophy_loss": 100,
		"promote_coins": 1350,
		"promote_xp": 640,
		"promote_trophies": 110,
		"desc": "Guerre psychologique — pièges en ciseaux et trahisons chirurgicales.",
	},
	{
		"index": 7,
		"id": "legende",
		"name": "Légende MAWA",
		"icon": "⚡",
		"color": Color(1.0, 0.88, 0.30),
		"promote_pts": 78,
		"stay_pts": 48,
		"min_trophies": 3200,
		"next_trophies": 99999,
		"ai_skill": 1.00,
		"ai_depth": 3,
		"wall_mult": 1.42,
		"trap_mult": 1.50,
		"coalition_chance": 0.96,
		"betrayal_chance": 0.66,
		"fail_xp_loss": 190,
		"fail_trophy_loss": 62,
		"relegate_xp_loss": 320,
		"relegate_trophy_loss": 120,
		"promote_coins": 1800,
		"promote_xp": 800,
		"promote_trophies": 135,
		"desc": "Sommet absolu — défends ta couronne face aux cerveaux ultimes.",
	},
]

# Dynamic unpredictable match table moods (prevents repetitive bot patterns!)
const TABLE_MOODS: Array[Dictionary] = [
	{
		"id": "balanced",
		"label": "Table Équilibrée",
		"icon": "⚖",
		"skill_delta": 0.0,
		"coalition_delta": 0.0,
		"infighting_delta": 0.0,
		"forced_archetypes": [],
	},
	{
		"id": "ambush",
		"label": "Table Embûche",
		"icon": "🪤",
		"skill_delta": 0.05,
		"coalition_delta": 0.16,
		"infighting_delta": -0.05,
		"forced_archetypes": ["TORMENTOR", "SCHEMER"],
	},
	{
		"id": "civil_war",
		"label": "Guerre Civile IA",
		"icon": "⚔",
		"skill_delta": 0.02,
		"coalition_delta": -0.10,
		"infighting_delta": 0.28,
		"forced_archetypes": ["CHAOS", "VENGEFUL"],
	},
	{
		"id": "manhunt",
		"label": "Chasse au Leader",
		"icon": "🎯",
		"skill_delta": 0.06,
		"coalition_delta": 0.24,
		"infighting_delta": -0.08,
		"forced_archetypes": ["SCHEMER", "PREDATOR"],
	},
	{
		"id": "boss_rush",
		"label": "Défi du Boss",
		"icon": "👹",
		"skill_delta": 0.08,
		"coalition_delta": 0.10,
		"infighting_delta": 0.06,
		"forced_archetypes": ["PREDATOR", "SPRINTER"],
	},
]

static func ensure_season_fields(ranked_profile: Dictionary) -> Dictionary:
	if not ranked_profile.has("league_index"):
		# Migrate existing players cleanly based on their trophies
		var t: int = int(ranked_profile.get("trophies", 120))
		var inferred_idx := 0
		for lg in LEAGUE_TIERS:
			if t >= int(lg["min_trophies"]):
				inferred_idx = int(lg["index"])
		ranked_profile["league_index"] = inferred_idx
	ranked_profile["league_index"] = clampi(int(ranked_profile.get("league_index", 0)), 0, LEAGUE_TIERS.size() - 1)
	if not ranked_profile.has("season_races"):
		ranked_profile["season_races"] = 0
	ranked_profile["season_races"] = clampi(int(ranked_profile.get("season_races", 0)), 0, RACES_PER_SEASON - 1)
	if not ranked_profile.has("season_points"):
		ranked_profile["season_points"] = 0
	ranked_profile["season_points"] = maxi(0, int(ranked_profile.get("season_points", 0)))
	if not ranked_profile.has("season_number"):
		ranked_profile["season_number"] = 1
	ranked_profile["season_number"] = maxi(1, int(ranked_profile.get("season_number", 1)))
	if not ranked_profile.has("legend_crowns"):
		ranked_profile["legend_crowns"] = 0
	if not ranked_profile.has("loss_streak"):
		ranked_profile["loss_streak"] = 0
	if not ranked_profile.has("season_history") or not (ranked_profile["season_history"] is Array):
		ranked_profile["season_history"] = []
	return ranked_profile

static func get_tier(league_index: int) -> Dictionary:
	var idx := clampi(league_index, 0, LEAGUE_TIERS.size() - 1)
	return LEAGUE_TIERS[idx]

static func get_season_snapshot(ranked_profile: Dictionary) -> Dictionary:
	ensure_season_fields(ranked_profile)
	var idx: int = int(ranked_profile["league_index"])
	var tier := get_tier(idx)
	var races: int = int(ranked_profile["season_races"])
	var pts: int = int(ranked_profile["season_points"])
	var promote_pts: int = int(tier["promote_pts"])
	var stay_pts: int = int(tier["stay_pts"])
	var races_left := RACES_PER_SEASON - races
	var max_possible := pts + races_left * 12
	var pts_to_promote := maxi(0, promote_pts - pts)
	var pts_to_stay := maxi(0, stay_pts - pts)
	var status_tag := "en_cours"
	if pts >= promote_pts:
		status_tag = "promotion_assuree"
	elif stay_pts > 0 and pts < stay_pts and races_left <= 3:
		status_tag = "danger_relegation"
	elif pts_to_promote > 0 and races_left <= 3 and max_possible >= promote_pts:
		status_tag = "sprint_final"
	return {
		"league_index": idx,
		"tier": tier,
		"name": str(tier["name"]),
		"icon": str(tier["icon"]),
		"color": tier["color"],
		"season_number": int(ranked_profile["season_number"]),
		"races_played": races,
		"races_total": RACES_PER_SEASON,
		"races_left": races_left,
		"points": pts,
		"promote_pts": promote_pts,
		"stay_pts": stay_pts,
		"pts_to_promote": pts_to_promote,
		"pts_to_stay": pts_to_stay,
		"legend_crowns": int(ranked_profile.get("legend_crowns", 0)),
		"status_tag": status_tag,
		"history": (ranked_profile["season_history"] as Array).duplicate(),
	}

static func compute_race_points(human_rank: int, total_players: int, abandoned: bool = false, broke_coalition: bool = false) -> Dictionary:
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
			1:
				base = 10
			2:
				base = 6
			3:
				base = 3
			_:
				base = 0
	var bonus := 0
	var bonus_lbl := ""
	if r == 1 and broke_coalition:
		bonus = 2
		bonus_lbl = "Briseur de Coalition (+2 pts)"
	return {"base_pts": base, "bonus_pts": bonus, "total_pts": base + bonus, "bonus_label": bonus_lbl}

static func roll_match_table_profile(ranked_profile: Dictionary, manual_difficulty_id: String = "auto_league") -> Dictionary:
	ensure_season_fields(ranked_profile)
	var idx: int = int(ranked_profile["league_index"])
	var tier := get_tier(idx)
	var win_streak: int = int(ranked_profile.get("win_streak", 0))
	var loss_streak: int = int(ranked_profile.get("loss_streak", 0))
	var races: int = int(ranked_profile.get("season_races", 0))

	# Base skill driven by current League (or explicit manual override if chosen outside auto_league)
	var base_skill: float = float(tier["ai_skill"])
	var base_depth: int = int(tier["ai_depth"])
	var wall_m: float = float(tier["wall_mult"])
	var trap_m: float = float(tier["trap_mult"])
	var coal_ch: float = float(tier["coalition_chance"])
	var betray_ch: float = float(tier["betrayal_chance"])

	if manual_difficulty_id == "detente":
		base_skill = minf(base_skill, 0.44)
		base_depth = 1
		wall_m = 0.70
		trap_m = 0.72
		coal_ch = 0.18
	elif manual_difficulty_id == "champion":
		base_skill = maxf(base_skill, 0.96)
		base_depth = 3
		wall_m = maxf(wall_m, 1.32)
		trap_m = maxf(trap_m, 1.40)
		coal_ch = maxf(coal_ch, 0.85)
	elif manual_difficulty_id == "chaos":
		base_skill = clampf(randf_range(0.55, 0.98), 0.55, 0.98)
		base_depth = 3 if base_skill >= 0.80 else 2
		wall_m = randf_range(0.88, 1.36)
		trap_m = randf_range(0.95, 1.46)
		coal_ch = randf_range(0.42, 0.92)

	# Pick a lively, unpredictable table mood ("Flow Director")
	var mood: Dictionary = TABLE_MOODS[0]
	var roll := randf()
	if manual_difficulty_id == "chaos":
		mood = TABLE_MOODS[2] if roll < 0.5 else TABLE_MOODS[1]
	elif win_streak >= 2 or (races >= 7 and idx >= 2 and roll < 0.45):
		# Player is hot or on final promotion push -> table notices and hunts!
		mood = TABLE_MOODS[3] if roll < 0.62 else TABLE_MOODS[4]
	elif loss_streak >= 2:
		# Player had a rough streak -> do NOT dumb down bots; trigger Civil War infighting so smart play shines!
		mood = TABLE_MOODS[2] if roll < 0.68 else TABLE_MOODS[0]
	else:
		if roll < 0.40:
			mood = TABLE_MOODS[0]
		elif roll < 0.62:
			mood = TABLE_MOODS[1]
		elif roll < 0.80:
			mood = TABLE_MOODS[2]
		elif roll < 0.92:
			mood = TABLE_MOODS[3]
		else:
			mood = TABLE_MOODS[4]

	# Small per-race skill variance so NO two games ever feel identical
	var variance := randf_range(-0.045, 0.055)
	var flow_adj := clampf(float(win_streak) * 0.02 - float(loss_streak) * 0.03, -0.08, 0.06)
	var final_skill := clampf(base_skill + float(mood["skill_delta"]) + variance + flow_adj, 0.36, 1.0)
	var infighting := clampf(0.18 + float(mood["infighting_delta"]) + float(loss_streak) * 0.09, 0.05, 0.65)
	var final_coal := clampf(coal_ch + float(mood["coalition_delta"]) + float(win_streak) * 0.07 - float(loss_streak) * 0.06, 0.15, 0.98)

	return {
		"league_index": idx,
		"league_name": str(tier["name"]),
		"league_icon": str(tier["icon"]),
		"skill": final_skill,
		"depth": base_depth,
		"depth2": base_depth >= 2,
		"depth3": base_depth >= 3,
		"wall_mult": wall_m,
		"trap_mult": trap_m,
		"coalition_chance": final_coal,
		"betrayal_chance": betray_ch,
		"infighting": infighting,
		"mood_id": str(mood["id"]),
		"mood_label": str(mood["label"]),
		"mood_icon": str(mood["icon"]),
		"forced_archetypes": (mood["forced_archetypes"] as Array).duplicate(),
		"player_is_hot": win_streak >= 2,
		"race_number": races + 1,
		"races_total": RACES_PER_SEASON,
	}

static func apply_race_to_season(
	ranked_profile: Dictionary,
	player_profile: Dictionary,
	human_rank: int,
	total_players: int,
	abandoned: bool = false,
	broke_coalition: bool = false
) -> Dictionary:
	ensure_season_fields(ranked_profile)
	var old_idx: int = int(ranked_profile["league_index"])
	var old_tier := get_tier(old_idx)
	var old_trophies: int = int(ranked_profile.get("trophies", 120))
	var old_xp: int = int(player_profile.get("xp", 250))

	var pts_res := compute_race_points(human_rank, total_players, abandoned, broke_coalition)
	var earned_pts: int = int(pts_res["total_pts"])
	var race_num: int = int(ranked_profile["season_races"]) + 1
	var new_pts: int = int(ranked_profile["season_points"]) + earned_pts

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
		var streak_bonus := mini(18, (int(ranked_profile["win_streak"]) - 1) * 4)
		race_trophy_delta = 26 + streak_bonus + (6 if broke_coalition else 0)
	elif total_players == 2:
		race_trophy_delta = -14
	elif human_rank == 2:
		race_trophy_delta = 10
	elif human_rank == 3:
		race_trophy_delta = -6
	else:
		race_trophy_delta = -18

	var hist: Array = (ranked_profile["season_history"] as Array).duplicate()
	hist.append({"race": race_num, "rank": human_rank if not abandoned else 4, "pts": earned_pts, "abandoned": abandoned})
	if hist.size() > RACES_PER_SEASON:
		hist = hist.slice(hist.size() - RACES_PER_SEASON)

	var season_completed := (race_num >= RACES_PER_SEASON)
	var season_outcome := "in_progress" # "in_progress" | "promoted" | "crown_defended" | "failed_stay" | "relegated"
	var new_idx := old_idx
	var xp_penalty := 0
	var xp_bonus := 0
	var coins_bonus := 0
	var extra_trophy_delta := 0
	var final_season_pts := new_pts

	if abandoned:
		xp_penalty += 40

	if season_completed:
		var promote_target: int = int(old_tier["promote_pts"])
		var stay_target: int = int(old_tier["stay_pts"])
		if new_pts >= promote_target:
			if old_idx < LEAGUE_TIERS.size() - 1:
				new_idx = old_idx + 1
				season_outcome = "promoted"
			else:
				ranked_profile["legend_crowns"] = int(ranked_profile.get("legend_crowns", 0)) + 1
				season_outcome = "crown_defended"
			xp_bonus = int(old_tier["promote_xp"])
			coins_bonus = int(old_tier["promote_coins"])
			extra_trophy_delta = int(old_tier["promote_trophies"])
		elif old_idx > 0 and new_pts < stay_target:
			new_idx = old_idx - 1
			season_outcome = "relegated"
			xp_penalty += int(old_tier["relegate_xp_loss"])
			extra_trophy_delta = -int(old_tier["relegate_trophy_loss"])
		else:
			new_idx = old_idx
			season_outcome = "failed_stay"
			xp_penalty += int(old_tier["fail_xp_loss"])
			extra_trophy_delta = -int(old_tier["fail_trophy_loss"])

		# Reset 10-race counter for the next tour!
		ranked_profile["league_index"] = new_idx
		ranked_profile["season_races"] = 0
		ranked_profile["season_points"] = 0
		ranked_profile["season_number"] = int(ranked_profile.get("season_number", 1)) + 1
		ranked_profile["season_history"] = []
	else:
		ranked_profile["league_index"] = old_idx
		ranked_profile["season_races"] = race_num
		ranked_profile["season_points"] = new_pts
		ranked_profile["season_history"] = hist

	# Apply trophies, XP penalties/bonuses & Coins bonus safely (floor at 0)
	var total_trophy_delta := race_trophy_delta + extra_trophy_delta
	var new_trophies := maxi(0, old_trophies + total_trophy_delta)
	ranked_profile["trophies"] = new_trophies

	var net_xp_season := xp_bonus - xp_penalty
	if net_xp_season != 0:
		player_profile["xp"] = maxi(0, old_xp + net_xp_season)
	if coins_bonus > 0:
		player_profile["mawa_coins"] = maxi(0, int(player_profile.get("mawa_coins", 0)) + coins_bonus)

	var new_tier := get_tier(new_idx)
	return {
		"delta": new_trophies - old_trophies,
		"old_trophies": old_trophies,
		"new_trophies": new_trophies,
		"old_league": old_tier,
		"new_league": new_tier,
		"promoted": season_outcome in ["promoted", "crown_defended"],
		"relegated": season_outcome == "relegated",
		"failed_stay": season_outcome == "failed_stay",
		"season_completed": season_completed,
		"season_outcome": season_outcome,
		"race_number": race_num,
		"races_total": RACES_PER_SEASON,
		"race_points": earned_pts,
		"race_bonus_pts": int(pts_res["bonus_pts"]),
		"race_bonus_label": str(pts_res["bonus_label"]),
		"season_points_after_race": final_season_pts,
		"promote_pts": int(old_tier["promote_pts"]),
		"stay_pts": int(old_tier["stay_pts"]),
		"season_xp_bonus": xp_bonus,
		"season_xp_penalty": xp_penalty,
		"season_coins_bonus": coins_bonus,
		"win_streak": int(ranked_profile["win_streak"]),
		"legend_crowns": int(ranked_profile.get("legend_crowns", 0)),
	}
