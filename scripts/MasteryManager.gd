extends RefCounted
class_name MasteryManager

# ==============================================================================
# MAWA RIVALS — HERO MASTERY & DAILY MAWA SPIN RETENTION ENGINE
# Per-mascot prestige progression (Recrue -> Légende MAWA) + exclusive unlocked
# titles + coin rewards + daily 8-slice lucky wheel with zero Pay-to-Win!
# ==============================================================================

const MASTERY_TIERS: Array[Dictionary] = [
	{"rank": 0, "name": "Recrue", "min_xp": 0, "color": Color(0.68, 0.78, 0.94), "coin_reward": 0},
	{"rank": 1, "name": "Bronze", "min_xp": 100, "color": Color(0.90, 0.56, 0.28), "coin_reward": 120},
	{"rank": 2, "name": "Argent", "min_xp": 260, "color": Color(0.84, 0.90, 0.98), "coin_reward": 200},
	{"rank": 3, "name": "Or", "min_xp": 500, "color": Color(1.0, 0.84, 0.16), "coin_reward": 320},
	{"rank": 4, "name": "Diamant", "min_xp": 900, "color": Color(0.24, 0.94, 1.0), "coin_reward": 480},
	{"rank": 5, "name": "LÉGENDE MAWA", "min_xp": 1500, "color": Color(1.0, 0.34, 0.88), "coin_reward": 800},
]

const HERO_PRESTIGE_TITLES: Dictionary = {
	"bleu": "Roi du Flow",
	"rouge": "Empereur du Labyrinthe",
	"vert": "Ombre Légendaire",
	"jaune": "Éclair d'Or",
	"noir": "Fantôme Royal",
	"blanc": "As de Platine",
	"orange": "Flamme Indomptable",
	"violet": "Tacticien Néon",
	"cyan": "Vitesse Cryo",
	"magenta": "Superstar de l'Arène",
	"vert_lime": "Volt Imparable",
	"rose_saumon": "Ruse Florale",
	"marron_chocolat": "Grand Baron",
	"gris_anthracite": "Mur d'Obsidienne",
	"indigo": "Icône Solaire",
	"turquoise": "Maître du Groove",
}

const SPIN_SLICES: Array[Dictionary] = [
	{"id": "coins_150", "label": "+150", "sub": "Coins", "type": "coins", "amount": 150, "color": Color(0.14, 0.58, 0.98), "weight": 20},
	{"id": "mastery_120", "label": "+120", "sub": "Maîtrise", "type": "mastery", "amount": 120, "color": Color(0.56, 0.22, 0.96), "weight": 18},
	{"id": "coins_250", "label": "+250", "sub": "Coins", "type": "coins", "amount": 250, "color": Color(0.12, 0.78, 0.38), "weight": 16},
	{"id": "mystery_cos", "label": "CADEAU", "sub": "Style 3D", "type": "cosmetic", "amount": 350, "color": Color(0.96, 0.20, 0.62), "weight": 12},
	{"id": "coins_400", "label": "+400", "sub": "Coins", "type": "coins", "amount": 400, "color": Color(1.0, 0.52, 0.08), "weight": 11},
	{"id": "mastery_220", "label": "+220", "sub": "Maîtrise", "type": "mastery", "amount": 220, "color": Color(0.08, 0.80, 0.88), "weight": 11},
	{"id": "coins_180", "label": "+180", "sub": "Coins", "type": "coins", "amount": 180, "color": Color(0.32, 0.34, 0.88), "weight": 8},
	{"id": "jackpot_750", "label": "750 !", "sub": "JACKPOT", "type": "coins", "amount": 750, "color": Color(1.0, 0.78, 0.08), "weight": 4},
]

static func get_today_key() -> String:
	var dt := Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [int(dt.get("year", 2026)), int(dt.get("month", 1)), int(dt.get("day", 1))]

static func get_tier_info(xp: int) -> Dictionary:
	var chosen := MASTERY_TIERS[0]
	var next_tier: Dictionary = MASTERY_TIERS[1] if MASTERY_TIERS.size() > 1 else chosen
	for i in range(MASTERY_TIERS.size()):
		var t: Dictionary = MASTERY_TIERS[i]
		if xp >= int(t["min_xp"]):
			chosen = t
			next_tier = MASTERY_TIERS[i + 1] if (i + 1) < MASTERY_TIERS.size() else {}
	var base_xp: int = int(chosen["min_xp"])
	var next_xp: int = int(next_tier.get("min_xp", base_xp)) if not next_tier.is_empty() else base_xp
	var span := maxi(1, next_xp - base_xp)
	var ratio := 1.0 if next_tier.is_empty() else clampf(float(xp - base_xp) / float(span), 0.0, 1.0)
	return {
		"rank": int(chosen["rank"]),
		"name": str(chosen["name"]),
		"color": chosen["color"],
		"xp": xp,
		"next_xp": next_xp,
		"next_name": str(next_tier.get("name", "MAX")) if not next_tier.is_empty() else "MAX",
		"progress": ratio,
		"is_max": next_tier.is_empty(),
	}

static func get_prestige_title(char_id: String) -> String:
	return str(HERO_PRESTIGE_TITLES.get(char_id, "Champion MAWA"))

static func pick_weighted_slice_index() -> int:
	var total := 0
	for s in SPIN_SLICES:
		total += int(s.get("weight", 10))
	var roll := randi_range(1, maxi(1, total))
	var acc := 0
	for i in range(SPIN_SLICES.size()):
		acc += int(SPIN_SLICES[i].get("weight", 10))
		if roll <= acc:
			return i
	return 0
