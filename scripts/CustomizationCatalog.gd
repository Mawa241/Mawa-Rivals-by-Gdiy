extends RefCounted
class_name CustomizationCatalog

# ==============================================================================
# MAWA RIVALS — MASTER CUSTOMIZATION CATALOG & COMPATIBILITY ENGINE (8 PLANCHES)
# Complete modular 3D customization database with permanent unique IDs, color &
# material variants, GLB/glTF asset hooks, compatibility conflict rules,
# per-mascot anchor profiles (BLEU, ROUGE, VERT, JAUNE), legendary collections,
# and cosmetic-only progression/economy metadata.
# ==============================================================================

const CORE_MASCOTS: Array[String] = ["bleu", "rouge", "vert", "jaune"]

const RARITY_META: Dictionary = {
	"common": {"label": "Commun", "color": Color(0.64, 0.74, 0.90), "bg": Color(0.18, 0.22, 0.36)},
	"rare": {"label": "Rare", "color": Color(0.18, 0.78, 1.0), "bg": Color(0.10, 0.24, 0.46)},
	"epic": {"label": "Épique", "color": Color(0.84, 0.34, 1.0), "bg": Color(0.28, 0.12, 0.48)},
	"legendary": {"label": "Légendaire", "color": Color(1.0, 0.82, 0.14), "bg": Color(0.38, 0.24, 0.06)},
}

# All 8 Official Planches (Categories)
const PLANCHES: Array[Dictionary] = [
	{"id": 1, "key": "head_face", "name": "Tête & Visage", "short": "1. Tête", "cam": "head", "slots": ["head", "eyes", "face", "audio", "hair"]},
	{"id": 2, "key": "neck_torso", "name": "Cou & Torse", "short": "2. Torse", "cam": "torso", "slots": ["neck", "chest"]},
	{"id": 3, "key": "arms_hands", "name": "Bras & Mains", "short": "3. Bras", "cam": "arms", "slots": ["left_hand", "right_hand", "left_wrist", "right_wrist"]},
	{"id": 4, "key": "back_silhouette", "name": "Dos & Silhouette", "short": "4. Dos", "cam": "back", "slots": ["cape", "back_gear"]},
	{"id": 5, "key": "legs_feet", "name": "Jambes & Pieds", "short": "5. Pieds", "cam": "feet", "slots": ["feet", "legs", "feet_fx"]},
	{"id": 6, "key": "skins_colors", "name": "Skins & Couleurs", "short": "6. Skins", "cam": "full", "slots": ["body_skin"]},
	{"id": 7, "key": "vfx_signatures", "name": "Effets & Signatures", "short": "7. Effets", "cam": "full", "slots": ["aura", "trail", "spawn_fx", "impact_fx", "victory_fx", "signature"]},
	{"id": 8, "key": "collections", "name": "Collections Légendaires", "short": "8. Sets", "cam": "full", "slots": ["collection"]},
]

# All Modular Equipment Slots
const SLOTS: Array[Dictionary] = [
	{"id": "head", "spec_name": "HEADWEAR", "label": "Chapeaux & Couronnes", "short": "Chapeaux", "planche": 1},
	{"id": "eyes", "spec_name": "EYEWEAR", "label": "Lunettes & Visières", "short": "Lunettes", "planche": 1},
	{"id": "face", "spec_name": "FACEWEAR", "label": "Masques & Visage", "short": "Masques", "planche": 1},
	{"id": "audio", "spec_name": "AUDIO", "label": "Casques Audio", "short": "Audio", "planche": 1},
	{"id": "hair", "spec_name": "HAIR", "label": "Coiffures", "short": "Coiffure", "planche": 1},
	{"id": "neck", "spec_name": "NECK", "label": "Chaînes & Colliers", "short": "Cou", "planche": 2},
	{"id": "chest", "spec_name": "CHEST", "label": "Plastrons & Harnais", "short": "Torse", "planche": 2},
	{"id": "left_hand", "spec_name": "LEFT_HAND", "label": "Main Gauche", "short": "Main G", "planche": 3},
	{"id": "right_hand", "spec_name": "RIGHT_HAND", "label": "Main Droite", "short": "Main D", "planche": 3},
	{"id": "left_wrist", "spec_name": "LEFT_WRIST", "label": "Poignet Gauche", "short": "Poignet G", "planche": 3},
	{"id": "right_wrist", "spec_name": "RIGHT_WRIST", "label": "Poignet Droit", "short": "Poignet D", "planche": 3},
	{"id": "cape", "spec_name": "CAPE", "label": "Capes & Manteaux", "short": "Capes", "planche": 4},
	{"id": "back_gear", "spec_name": "BACK", "label": "Ailes, Sacs & Jetpacks", "short": "Dos", "planche": 4},
	{"id": "legs", "spec_name": "LEGS", "label": "Jambières & Chaussettes", "short": "Jambes", "planche": 5},
	{"id": "feet", "spec_name": "FEET", "label": "Chaussures & Sneakers", "short": "Pieds", "planche": 5},
	{"id": "feet_fx", "spec_name": "FEET_FX", "label": "Effets de Pieds", "short": "FX Pieds", "planche": 5},
	{"id": "body_skin", "spec_name": "BODY_SKIN", "label": "Skins & Textures", "short": "Skins", "planche": 6},
	{"id": "aura", "spec_name": "AURA", "label": "Auras de Combat", "short": "Aura", "planche": 7},
	{"id": "trail", "spec_name": "TRAIL", "label": "Traînées de Mouvement", "short": "Traînée", "planche": 7},
	{"id": "spawn_fx", "spec_name": "SPAWN_FX", "label": "Effet d'Apparition", "short": "Apparition", "planche": 7},
	{"id": "impact_fx", "spec_name": "IMPACT_FX", "label": "Effet d'Impact", "short": "Impact", "planche": 7},
	{"id": "victory_fx", "spec_name": "VICTORY_FX", "label": "Effet de Victoire", "short": "Victoire", "planche": 7},
	{"id": "signature", "spec_name": "SIGNATURE", "label": "Signature Visuelle", "short": "Signature", "planche": 7},
]

# Per-Mascot Dimensional Anchor Profiles (preserves exact morphology of BLEU, ROUGE, VERT, JAUNE!)
const CHAR_ANCHOR_PROFILES: Dictionary = {
	"bleu": {"head_y_off": 0.010, "head_scale": 1.00, "eyes_z_off": 0.000, "back_z_off": 0.000, "chest_scale": 1.00},
	"rouge": {"head_y_off": 0.000, "head_scale": 1.02, "eyes_z_off": 0.002, "back_z_off": -0.006, "chest_scale": 1.02},
	"vert": {"head_y_off": 0.006, "head_scale": 0.99, "eyes_z_off": 0.000, "back_z_off": 0.000, "chest_scale": 0.99},
	"jaune": {"head_y_off": 0.012, "head_scale": 1.01, "eyes_z_off": 0.002, "back_z_off": 0.000, "chest_scale": 1.00},
}

# Custom Base Color Palette Swatches (Planche 06)
const COLOR_PALETTE_SWATCHES: Array[Dictionary] = [
	{"name": "Bleu Électrique", "color": Color(0.03, 0.36, 1.0), "accent": Color(0.28, 0.90, 1.0)},
	{"name": "Rouge Royal", "color": Color(0.96, 0.06, 0.10), "accent": Color(1.0, 0.46, 0.18)},
	{"name": "Vert Ninja", "color": Color(0.06, 0.80, 0.14), "accent": Color(0.46, 1.0, 0.24)},
	{"name": "Jaune Solaire", "color": Color(1.0, 0.76, 0.02), "accent": Color(1.0, 0.94, 0.32)},
	{"name": "Violet Cosmique", "color": Color(0.56, 0.14, 1.0), "accent": Color(0.88, 0.48, 1.0)},
	{"name": "Cyan Plasma", "color": Color(0.04, 0.86, 1.0), "accent": Color(0.58, 0.98, 1.0)},
	{"name": "Magenta Star", "color": Color(0.98, 0.14, 0.68), "accent": Color(1.0, 0.56, 0.88)},
	{"name": "Orange Flamme", "color": Color(1.0, 0.44, 0.04), "accent": Color(1.0, 0.82, 0.18)},
	{"name": "Blanc Platine", "color": Color(0.95, 0.97, 1.0), "accent": Color(1.0, 0.84, 0.22)},
	{"name": "Obsidienne", "color": Color(0.11, 0.11, 0.16), "accent": Color(1.0, 0.82, 0.18)},
	{"name": "Argent Satin", "color": Color(0.76, 0.82, 0.90), "accent": Color(0.32, 0.86, 1.0)},
	{"name": "Or Légendaire", "color": Color(0.98, 0.74, 0.10), "accent": Color(1.0, 0.94, 0.52)},
]

# Legacy ID -> New Permanent Item ID migration map
const LEGACY_ID_MAP: Dictionary = {
	"pics_classique": "HAIR_TUFTS_001",
	"ressort_malice": "HAIR_SPRING_001",
	"boucle_rigolo": "HAIR_CURL_001",
	"pics_flamme": "HAIR_FLAME_001",
	"meches_vagues": "HAIR_WAVES_001",
	"crete_volt": "HAIR_VOLT_001",
	"noeud_star": "HAIR_BOW_001",
	"moustache_baron": "HAIR_STACHE_001",
	"couronne_royale": "HEAD_CROWN_ROYAL_001",
	"casquette_couronne_noire": "HEAD_CAP_CROWN_001",
	"casquette_envers_blanche": "HEAD_CAP_BACK_001",
	"casquette_orange": "HEAD_CAP_SOLAR_001",
	"bonnet_orange": "HEAD_BEANIE_001",
	"bob_noir": "HEAD_BUCKET_001",
	"bob_blanc": "HEAD_BUCKET_002",
	"chapeau_fleuri": "HEAD_FLOWER_001",
	"chapeau_fedora": "HEAD_FEDORA_001",
	"casque_viking": "HEAD_VIKING_001",
	"casque_chevalier": "HEAD_KNIGHT_001",
	"lunettes_pixel": "EYE_PIXEL_001",
	"lunettes_noires": "EYE_SHADES_001",
	"lunettes_cool": "EYE_SHADES_001",
	"lunettes_orange": "EYE_SOLAR_001",
	"lunettes_coeur": "EYE_HEART_001",
	"lunettes_neon": "EYE_NEON_001",
	"visiere_cyber": "EYE_CYBER_VISOR_001",
	"lunettes_volets": "EYE_SHUTTER_001",
	"casque_noir_orange": "AUDIO_STUDIO_001",
	"casque_blanc_or": "AUDIO_WHITE_GOLD_001",
	"casque_orange_blanc": "AUDIO_SOLAR_001",
	"casque_dj_neon": "AUDIO_DJ_NEON_001",
	"ecouteurs_sans_fil": "AUDIO_EARBUDS_001",
	"bandeau_ninja": "FACE_NINJA_HEADBAND_001",
	"bandeau_tete_orange": "FACE_HEADBAND_SPORT_001",
	"bandana_orange": "NECK_SCARF_001",
	"bandana_noir_couronne": "NECK_SCARF_CROWN_001",
	"bandana_blanc_motif": "NECK_SCARF_PATTERN_001",
	"bandana_damier": "NECK_SCARF_CHECKER_001",
	"chaine_or": "NECK_CHAIN_CROWN_001",
	"anneaux_or": "NECK_HOOPS_001",
	"chaine_et_anneaux": "NECK_ROYAL_SET_001",
	"collier_etoile": "NECK_CHAIN_STAR_001",
	"bracelets_or": "WRIST_GOLD_CHAIN_001",
	"bracelets_perles_orange": "WRIST_BEADS_001",
	"bracelets_perles_blanc": "WRIST_BEADS_002",
	"bracelets_led": "WRIST_LED_CYBER_001",
	"bracelets_cloutes": "WRIST_SPIKED_001",
	"cape_royale": "CAPE_ROYAL_001",
	"cape_noir_couronne": "CAPE_IMPERIAL_001",
	"cape_noir_orange": "CAPE_FLAME_DARK_001",
	"cape_blanc_orange": "CAPE_CHAMPION_001",
	"cape_orange_noir": "CAPE_SOLAR_001",
	"cape_blanc_couronne": "CAPE_WHITE_CROWN_001",
	"cape_heroique": "CAPE_HEROIC_001",
	"aureole_neon": "AURA_HALO_NEON_001",
	"aura_flamme": "AURA_COMBAT_FLAME_001",
	"ailes_ange": "BACK_WINGS_ANGEL_001",
	"ailes_demon": "BACK_WINGS_DEMON_001",
}

static var _catalog_cache: Array[Dictionary] = []
static var _by_id_cache: Dictionary = {}
static var _collections_cache: Array[Dictionary] = []

static func _v(id: String, name: String, col: Color, col2: Color) -> Dictionary:
	return {"id": id, "name": name, "color": col, "color2": col2}

static func _mk(
	id: String,
	name: String,
	planche: int,
	slot: String,
	mesh_key: String,
	rarity: String,
	desc: String,
	material_desc: String,
	icon: String,
	variants: Array[Dictionary],
	unlock_type: String = "free",
	unlock_level: int = 1,
	price: int = 0,
	extra: Dictionary = {}
) -> Dictionary:
	var c0: Color = variants[0]["color"] if not variants.is_empty() else Color(0.3, 0.7, 1.0)
	var c1: Color = variants[0]["color2"] if not variants.is_empty() else c0.lightened(0.25)
	var d: Dictionary = {
		"id": id,
		"name": name,
		"planche": planche,
		"slot": slot,
		"mesh_key": mesh_key,
		"rarity": rarity,
		"desc": desc,
		"material": material_desc,
		"icon": icon,
		"color": c0,
		"color2": c1,
		"variants": variants,
		"compatibility": CORE_MASCOTS.duplicate(),
		"model_path": "res://assets/models/accessories/%s.glb" % id.to_lower(),
		"unlock_type": unlock_type, # "free", "level", "coins"
		"unlock_level": unlock_level,
		"price": price,
		"conflicts_with": extra.get("conflicts_with", []),
		"tags": extra.get("tags", []),
	}
	for k in extra:
		if not d.has(k):
			d[k] = extra[k]
	return d

static func _build_catalog() -> void:
	if not _catalog_cache.is_empty():
		return
	var items: Array[Dictionary] = []

	# ==========================================================================
	# PLANCHE 01 — TÊTE & VISAGE (HEADWEAR, EYEWEAR, FACEWEAR, AUDIO, HAIR)
	# ==========================================================================
	items.append_array([
		# --- HEADWEAR ---
		_mk("HEAD_CROWN_ROYAL_001", "Couronne Royale", 1, "head", "couronne_royale", "legendary",
			"Couronne d'or massif sertie de gemmes précieuses.", "Or brossé & gemmes", "res://assets/ui/icon_crown.png",
			[_v("gold", "Or Rubis", Color(1.0, 0.80, 0.14), Color(0.95, 0.08, 0.16)),
			 _v("ice", "Glace Diamant", Color(0.32, 0.92, 1.0), Color(0.92, 0.98, 1.0)),
			 _v("obsidian", "Obsidienne", Color(0.16, 0.14, 0.24), Color(0.86, 0.28, 1.0))], "free", 1, 0),
		_mk("HEAD_CROWN_IMPERIAL_001", "Couronne Impériale", 1, "head", "couronne_imperiale", "legendary",
			"Couronne impériale à dôme de velours cramoisi et or.", "Or & velours royal", "res://assets/ui/icon_crown.png",
			[_v("crimson", "Velours Rouge", Color(1.0, 0.80, 0.14), Color(0.86, 0.06, 0.14)),
			 _v("royal_blue", "Velours Saphir", Color(1.0, 0.82, 0.16), Color(0.08, 0.28, 0.92)),
			 _v("amethyst", "Améthyste", Color(0.96, 0.80, 0.24), Color(0.56, 0.14, 0.92))], "coins", 1, 350),
		_mk("HEAD_CROWN_ICE_001", "Diadème Cristal", 1, "head", "couronne_glace", "epic",
			"Diadème cristallin irradiant une aura polaire.", "Cristal émissif", "res://assets/ui/icon_crown.png",
			[_v("cyan", "Givre Cyan", Color(0.24, 0.92, 1.0), Color(0.86, 0.98, 1.0)),
			 _v("solar", "Cristal Or", Color(1.0, 0.84, 0.16), Color(1.0, 0.96, 0.68)),
			 _v("plasma", "Plasma Violet", Color(0.84, 0.28, 1.0), Color(0.98, 0.72, 1.0))], "coins", 1, 240),
		_mk("HEAD_CAP_CROWN_001", "Casquette Couronne", 1, "head", "casquette_couronne_noire", "rare",
			"Casquette streetwear brodée d'une couronne dorée.", "Twill coton & broderie or", "res://assets/ui/icon_crown.png",
			[_v("black_gold", "Noir & Or", Color(0.10, 0.10, 0.15), Color(1.0, 0.82, 0.16)),
			 _v("red_white", "Rouge Street", Color(0.94, 0.12, 0.16), Color(0.98, 0.98, 1.0)),
			 _v("blue_cyan", "Bleu Électrique", Color(0.08, 0.36, 0.98), Color(0.22, 0.92, 1.0))], "free", 1, 0),
		_mk("HEAD_CAP_BACK_001", "Casquette à l'Envers", 1, "head", "casquette_envers_blanche", "common",
			"Casquette urbaine portée à l'envers, esprit freestyle.", "Coton mat", "res://assets/ui/icon_helmet.png",
			[_v("white_orange", "Blanc & Orange", Color(0.96, 0.97, 1.0), Color(1.0, 0.50, 0.08)),
			 _v("neon_green", "Noir & Lime", Color(0.12, 0.13, 0.18), Color(0.32, 0.96, 0.22)),
			 _v("pink_pop", "Rose Pop", Color(0.98, 0.22, 0.66), Color(1.0, 0.86, 0.20))], "free", 1, 0),
		_mk("HEAD_CAP_SOLAR_001", "Casquette Solaire", 1, "head", "casquette_orange", "common",
			"Casquette bicolore à visière énergique.", "Textile sport", "res://assets/ui/icon_helmet.png",
			[_v("solar", "Blanc & Solaire", Color(0.98, 0.98, 1.0), Color(1.0, 0.48, 0.06)),
			 _v("azure", "Blanc & Azur", Color(0.98, 0.98, 1.0), Color(0.08, 0.62, 1.0))], "free", 1, 0),
		_mk("HEAD_BUCKET_001", "Bob Street", 1, "head", "bob_noir", "common",
			"Chapeau bob tendance parfait pour l'arène.", "Toile tissée", "res://assets/ui/icon_helmet.png",
			[_v("blue", "Bleu Océan", Color(0.10, 0.44, 0.98), Color(0.34, 0.88, 1.0)),
			 _v("black", "Noir Carbone", Color(0.12, 0.13, 0.18), Color(0.38, 0.42, 0.54)),
			 _v("pink", "Rose Néon", Color(0.98, 0.24, 0.68), Color(1.0, 0.78, 0.90))], "free", 1, 0),
		_mk("HEAD_BUCKET_002", "Chapeau de Paille", 1, "head", "chapeau_paille", "rare",
			"Chapeau de paille tressé à ruban rouge vif.", "Paille tressée", "res://assets/ui/icon_crown.png",
			[_v("classic", "Paille & Rouge", Color(0.96, 0.78, 0.36), Color(0.94, 0.12, 0.16)),
			 _v("royal", "Paille & Bleu", Color(0.96, 0.80, 0.40), Color(0.10, 0.44, 0.98))], "free", 1, 0),
		_mk("HEAD_TOPHAT_001", "Haut-de-Forme", 1, "head", "haut_de_forme", "epic",
			"Haut-de-forme de prestige à ruban satiné.", "Feutre & satin", "res://assets/ui/icon_crown.png",
			[_v("noir_red", "Noir & Rubis", Color(0.10, 0.10, 0.14), Color(0.94, 0.12, 0.18)),
			 _v("white_gold", "Blanc & Or", Color(0.96, 0.96, 0.98), Color(1.0, 0.82, 0.16)),
			 _v("purple", "Violet Magie", Color(0.32, 0.10, 0.62), Color(0.24, 0.94, 1.0))], "coins", 1, 200),
		_mk("HEAD_WIZARD_001", "Chapeau Magicien", 1, "head", "chapeau_magicien", "epic",
			"Chapeau pointu étoilé de grand stratège mystique.", "Velours & or", "res://assets/ui/icon_crown.png",
			[_v("violet", "Violet Étoilé", Color(0.36, 0.14, 0.82), Color(1.0, 0.84, 0.16)),
			 _v("midnight", "Nuit Azur", Color(0.10, 0.22, 0.72), Color(0.26, 0.94, 1.0))], "coins", 1, 220),
		_mk("HEAD_BEANIE_001", "Bonnet Côtelé", 1, "head", "bonnet_orange", "common",
			"Bonnet en maille épaisse avec pompon.", "Laine côtelée", "res://assets/ui/icon_helmet.png",
			[_v("cyan", "Bleu Glacier", Color(0.14, 0.68, 0.98), Color(0.08, 0.46, 0.82)),
			 _v("orange", "Orange Solaire", Color(1.0, 0.46, 0.06), Color(0.84, 0.30, 0.04)),
			 _v("red", "Rouge Feu", Color(0.94, 0.14, 0.18), Color(0.68, 0.06, 0.10))], "free", 1, 0),
		_mk("HEAD_FEDORA_001", "Chapeau Fedora", 1, "head", "chapeau_fedora", "rare",
			"Fedora élégant de fin stratège.", "Feutre brossé", "res://assets/ui/icon_helmet.png",
			[_v("brown", "Chocolat", Color(0.56, 0.30, 0.12), Color(0.16, 0.09, 0.05)),
			 _v("noir", "Noir Argent", Color(0.14, 0.14, 0.18), Color(0.86, 0.90, 0.96))], "free", 1, 0),
		_mk("HEAD_FLOWER_001", "Chapeau Fleuri", 1, "head", "chapeau_fleuri", "rare",
			"Chapeau estival orné d'une fleur lumineuse.", "Tissu satin", "res://assets/ui/icon_crown.png",
			[_v("rose", "Rose Corail", Color(1.0, 0.34, 0.56), Color(1.0, 0.92, 0.58)),
			 _v("sun", "Jaune Soleil", Color(1.0, 0.80, 0.18), Color(1.0, 0.38, 0.64))], "free", 1, 0),
		_mk("HEAD_VIKING_001", "Casque Viking", 1, "head", "casque_viking", "epic",
			"Calotte d'acier rivetée et cornes d'ivoire courbées.", "Acier & ivoire", "res://assets/ui/icon_helmet.png",
			[_v("steel", "Acier & Or", Color(0.76, 0.84, 0.94), Color(1.0, 0.80, 0.16)),
			 _v("dark", "Fer Sombre", Color(0.24, 0.26, 0.34), Color(0.96, 0.24, 0.20)),
			 _v("gold", "Or Valhala", Color(1.0, 0.78, 0.14), Color(0.98, 0.95, 0.86))], "free", 1, 0),
		_mk("HEAD_KNIGHT_001", "Casque Chevalier", 1, "head", "casque_chevalier", "epic",
			"Heaume d'acier poli avec cimier à plumes royales.", "Acier poli & plumes", "res://assets/ui/icon_helmet.png",
			[_v("silver_red", "Acier & Cramoisi", Color(0.84, 0.88, 0.96), Color(0.96, 0.08, 0.16)),
			 _v("gold_blue", "Or & Saphir", Color(1.0, 0.80, 0.16), Color(0.10, 0.46, 1.0))], "free", 1, 0),
		_mk("HEAD_CYBER_HELM_001", "Casque Cyber Intégral", 1, "head", "casque_cyber_integral", "legendary",
			"Casque futuriste intégral à visière holo-néon (remplace lunettes & masque).", "Composite titane & verre LED", "res://assets/ui/icon_helmet.png",
			[_v("cyan", "Titane Cyan", Color(0.18, 0.24, 0.40), Color(0.12, 0.94, 1.0)),
			 _v("crimson", "Carbone Rubis", Color(0.14, 0.14, 0.20), Color(1.0, 0.16, 0.36)),
			 _v("white_gold", "Spatial Or", Color(0.94, 0.96, 1.0), Color(1.0, 0.80, 0.14))],
			"coins", 1, 320, {"conflicts_with": ["eyes", "face"], "tags": ["full_helmet"]}),

		# --- EYEWEAR ---
		_mk("EYE_PIXEL_001", "Lunettes Pixel", 1, "eyes", "lunettes_pixel", "rare",
			"Lunettes 8-bit cultes avec reflets pixel blancs.", "Polymère mat & verre teinté", "res://assets/ui/icon_shades.png",
			[_v("black", "Noir Classique", Color(0.05, 0.05, 0.08), Color(0.98, 0.98, 1.0)),
			 _v("gold", "Or VIP", Color(1.0, 0.80, 0.14), Color(1.0, 0.98, 0.86)),
			 _v("cyan", "Cyan Néon", Color(0.08, 0.86, 1.0), Color(0.96, 1.0, 1.0))], "free", 1, 0),
		_mk("EYE_SHADES_001", "Solaires Stylées", 1, "eyes", "lunettes_noires", "common",
			"Lunettes de soleil galbées ultra classe.", "Acétate noir & verre fumé", "res://assets/ui/icon_shades.png",
			[_v("black", "Noir Fumé", Color(0.10, 0.10, 0.14), Color(0.78, 0.84, 0.94)),
			 _v("ruby", "Miroir Rubis", Color(0.12, 0.10, 0.16), Color(1.0, 0.20, 0.36)),
			 _v("emerald", "Miroir Émeraude", Color(0.10, 0.14, 0.14), Color(0.16, 0.94, 0.42))], "free", 1, 0),
		_mk("EYE_CYBER_VISOR_001", "Visière Sport Cyber", 1, "eyes", "visiere_cyber", "epic",
			"Visière panoramique iridescente futuriste.", "Verre holographique", "res://assets/ui/icon_shades.png",
			[_v("prism", "Cyan & Magenta", Color(0.14, 0.92, 1.0), Color(0.84, 0.22, 1.0)),
			 _v("fire", "Feu Solaire", Color(1.0, 0.48, 0.06), Color(1.0, 0.88, 0.18)),
			 _v("lime", "Bio Volt", Color(0.32, 1.0, 0.24), Color(0.12, 0.86, 1.0))], "free", 1, 0),
		_mk("EYE_SHUTTER_001", "Lunettes Volets", 1, "eyes", "lunettes_volets", "rare",
			"Lunettes funky à lamelles horizontales lumineuses.", "Polymère néon", "res://assets/ui/icon_shades.png",
			[_v("gold", "Or Électrique", Color(1.0, 0.84, 0.12), Color(1.0, 0.56, 0.08)),
			 _v("pink", "Rose Pop", Color(1.0, 0.24, 0.76), Color(0.24, 0.94, 1.0)),
			 _v("white", "Blanc Studio", Color(0.96, 0.97, 1.0), Color(0.30, 0.82, 1.0))], "free", 1, 0),
		_mk("EYE_RETRO_001", "Lunettes Rétro Rondes", 1, "eyes", "lunettes_retro", "rare",
			"Monture ronde dorée rétro chic.", "Métal fin & verre teinté", "res://assets/ui/icon_shades.png",
			[_v("gold", "Or & Fumé", Color(1.0, 0.80, 0.18), Color(0.12, 0.12, 0.18)),
			 _v("violet", "Violet Funky", Color(0.72, 0.28, 1.0), Color(0.92, 0.56, 1.0))], "free", 1, 0),
		_mk("EYE_HEART_001", "Lunettes Cœur", 1, "eyes", "lunettes_coeur", "rare",
			"Monture en forme de cœur, style superstar.", "Acétate brillant", "res://assets/ui/icon_shades.png",
			[_v("pink", "Rose Néon", Color(1.0, 0.28, 0.72), Color(1.0, 0.78, 0.92)),
			 _v("white", "Blanc Perle", Color(0.98, 0.98, 1.0), Color(1.0, 0.34, 0.62))], "free", 1, 0),
		_mk("EYE_SOLAR_001", "Teintées Solaire", 1, "eyes", "lunettes_orange", "common",
			"Verres miroirs orange incandescent.", "Métal & verre miroir", "res://assets/ui/icon_shades.png",
			[_v("orange", "Orange Feu", Color(1.0, 0.50, 0.06), Color(0.12, 0.12, 0.16)),
			 _v("gold", "Or Miroir", Color(1.0, 0.84, 0.14), Color(0.14, 0.12, 0.18))], "free", 1, 0),
		_mk("EYE_NEON_001", "Monture Néon", 1, "eyes", "lunettes_neon", "rare",
			"Monture lumineuse néon à verres sombres.", "Polymère émissif", "res://assets/ui/icon_shades.png",
			[_v("orange", "Néon Orange", Color(1.0, 0.56, 0.08), Color(0.12, 0.10, 0.20)),
			 _v("cyan", "Néon Cyan", Color(0.10, 0.94, 1.0), Color(0.10, 0.12, 0.22))], "free", 1, 0),
		_mk("EYE_SKI_001", "Masque Ski Polaire", 1, "eyes", "masque_ski", "rare",
			"Masque de glisse chromé à reflet glacier.", "Polycarbonate & sangle", "res://assets/ui/icon_shades.png",
			[_v("ice", "Glacier Cyan", Color(0.14, 0.88, 1.0), Color(0.12, 0.24, 0.54)),
			 _v("lava", "Magma Or", Color(1.0, 0.44, 0.08), Color(0.24, 0.10, 0.14))], "coins", 1, 140),

		# --- FACEWEAR ---
		_mk("FACE_NINJA_MASK_001", "Masque Ninja", 1, "face", "masque_ninja", "rare",
			"Demi-masque ninja en tissu tactique ajusté au bas du visage.", "Textile ninja tissé", "res://assets/ui/icon_bandana.png",
			[_v("black", "Ombre Noire", Color(0.08, 0.09, 0.13), Color(0.22, 0.86, 0.34)),
			 _v("crimson", "Ninja Cramoisi", Color(0.72, 0.06, 0.12), Color(1.0, 0.80, 0.18)),
			 _v("cobalt", "Ninja Cobalt", Color(0.08, 0.24, 0.72), Color(0.24, 0.90, 1.0))], "free", 1, 0),
		_mk("FACE_NINJA_HEADBAND_001", "Bandeau Ninja Front", 1, "face", "bandeau_ninja", "rare",
			"Bandeau frontal avec plaque métallique gravée et rubans flottants.", "Tissu & plaque acier", "res://assets/ui/icon_bandana.png",
			[_v("classic", "Noir & Acier", Color(0.10, 0.11, 0.15), Color(0.88, 0.92, 0.98)),
			 _v("red", "Rouge Feu", Color(0.92, 0.10, 0.14), Color(0.98, 0.98, 1.0)),
			 _v("green", "Vert Konoha", Color(0.10, 0.72, 0.22), Color(0.90, 0.94, 0.98))], "free", 1, 0),
		_mk("FACE_SKULL_MASK_001", "Masque Crâne", 1, "face", "masque_crane", "epic",
			"Masque squelette blanc sculpté à sourire menaçant.", "Résine mate sculptée", "res://assets/ui/icon_bandana.png",
			[_v("bone", "Ivoire", Color(0.96, 0.95, 0.92), Color(0.10, 0.10, 0.14)),
			 _v("gold", "Crâne d'Or", Color(1.0, 0.80, 0.16), Color(0.14, 0.10, 0.12)),
			 _v("neon", "Spectre Vert", Color(0.22, 1.0, 0.42), Color(0.06, 0.14, 0.10))], "coins", 1, 180),
		_mk("FACE_RESPIRATOR_001", "Respirateur Cyber", 1, "face", "respirateur_cyber", "epic",
			"Masque respirateur futuriste à filtres LED lumineux.", "Acier brossé & LED", "res://assets/ui/icon_bandana.png",
			[_v("cyan", "Acier Cyan", Color(0.22, 0.26, 0.34), Color(0.12, 0.94, 1.0)),
			 _v("red", "Carbone Rouge", Color(0.14, 0.14, 0.18), Color(1.0, 0.18, 0.24)),
			 _v("tox", "Bio Toxique", Color(0.16, 0.20, 0.18), Color(0.32, 1.0, 0.20))], "coins", 1, 210),
		_mk("FACE_LED_MASK_001", "Masque LED Matrice", 1, "face", "masque_led", "legendary",
			"Masque facial lumineux affichant un sourire néon cybernétique.", "Verre OLED émissif", "res://assets/ui/icon_bandana.png",
			[_v("green", "Matrice Verte", Color(0.06, 0.14, 0.10), Color(0.18, 1.0, 0.46)),
			 _v("cyan", "Matrice Cyan", Color(0.06, 0.12, 0.22), Color(0.14, 0.94, 1.0)),
			 _v("magenta", "Matrice Rose", Color(0.18, 0.06, 0.20), Color(1.0, 0.22, 0.84))], "coins", 1, 280),
		_mk("FACE_HEADBAND_SPORT_001", "Bandeau de Tête", 1, "face", "bandeau_tete_orange", "common",
			"Bandeau de sport coloré noué sur le front.", "Coton stretch", "res://assets/ui/icon_bandana.png",
			[_v("orange", "Orange & Noir", Color(1.0, 0.48, 0.06), Color(0.10, 0.10, 0.16)),
			 _v("gold", "Or & Blanc", Color(1.0, 0.82, 0.16), Color(0.98, 0.98, 1.0))], "free", 1, 0),
		_mk("FACE_DECAL_STAR_001", "Marque Étoile / Éclair", 1, "face", "decal_visage", "common",
			"Ornement facial lumineux sur la joue.", "Décalque métallisé", "res://assets/ui/icon_xp.png",
			[_v("star", "Étoile d'Or", Color(1.0, 0.86, 0.14), Color(1.0, 0.98, 0.72)),
			 _v("bolt", "Éclair Cyan", Color(0.14, 0.94, 1.0), Color(0.92, 1.0, 1.0)),
			 _v("bandaid", "Pansement Bagarreur", Color(0.96, 0.76, 0.56), Color(0.98, 0.94, 0.88))], "free", 1, 0),

		# --- AUDIO ---
		_mk("AUDIO_DJ_NEON_001", "Casque DJ Néon", 1, "audio", "casque_dj_neon", "rare",
			"Casque studio avec anneaux LED lumineux.", "Polymère satiné & LED", "res://assets/ui/icon_headphones.png",
			[_v("cyan", "Noir & Cyan", Color(0.12, 0.14, 0.20), Color(0.12, 0.94, 1.0)),
			 _v("blue", "Bleu Studio", Color(0.08, 0.42, 0.98), Color(0.32, 0.92, 1.0)),
			 _v("red", "Rouge Bass", Color(0.92, 0.12, 0.18), Color(1.0, 0.58, 0.20))], "free", 1, 0),
		_mk("AUDIO_CAT_NEON_001", "Casque Oreilles Chat", 1, "audio", "casque_chat_neon", "epic",
			"Casque gaming surmonté d'oreilles de chat lumineuses !", "Satin & LED néon", "res://assets/ui/icon_headphones.png",
			[_v("cyan", "Noir & Cyan Néon", Color(0.12, 0.14, 0.20), Color(0.14, 0.96, 0.92)),
			 _v("pink", "Blanc & Rose Néon", Color(0.96, 0.96, 1.0), Color(1.0, 0.24, 0.78)),
			 _v("purple", "Violet Gaming", Color(0.24, 0.12, 0.54), Color(0.86, 0.36, 1.0))], "coins", 1, 190),
		_mk("AUDIO_WHITE_GOLD_001", "Casque Or VIP", 1, "audio", "casque_blanc_or", "rare",
			"Casque audio luxe blanc nacré & or brossé.", "Métal doré & cuir", "res://assets/ui/icon_headphones.png",
			[_v("white_gold", "Blanc & Or", Color(0.96, 0.97, 1.0), Color(1.0, 0.80, 0.16)),
			 _v("full_gold", "Full Or", Color(1.0, 0.78, 0.14), Color(0.14, 0.14, 0.18))], "free", 1, 0),
		_mk("AUDIO_STUDIO_001", "Casque Noir & Orange", 1, "audio", "casque_noir_orange", "common",
			"Casque audio noir mat aux anneaux orange vif.", "Polymère mat", "res://assets/ui/icon_headphones.png",
			[_v("orange", "Noir & Orange", Color(0.12, 0.12, 0.16), Color(1.0, 0.50, 0.08)),
			 _v("lime", "Noir & Vert", Color(0.12, 0.14, 0.16), Color(0.24, 0.96, 0.30))], "free", 1, 0),
		_mk("AUDIO_SOLAR_001", "Casque Solaire", 1, "audio", "casque_orange_blanc", "common",
			"Arceau orange lumineux et coussinets blancs.", "Polymère & cuir", "res://assets/ui/icon_headphones.png",
			[_v("solar", "Orange & Blanc", Color(1.0, 0.48, 0.06), Color(0.98, 0.98, 1.0))], "free", 1, 0),
		_mk("AUDIO_EARBUDS_001", "Écouteurs Sans Fil", 1, "audio", "ecouteurs_sans_fil", "common",
			"Écouteurs discrets futuristes.", "Céramique blanche", "res://assets/ui/icon_headphones.png",
			[_v("white", "Blanc Pur", Color(0.96, 0.98, 1.0), Color(0.32, 0.90, 1.0)),
			 _v("black", "Noir Pro", Color(0.12, 0.12, 0.16), Color(1.0, 0.82, 0.16))], "free", 1, 0),

		# --- HAIR ---
		_mk("HAIR_TUFTS_001", "Mèches Rebelles", 1, "hair", "pics_classique", "common",
			"Les trois mèches organiques iconiques de BlueMaster.", "Velours organique", "res://assets/ui/icon_profile.png",
			[_v("match", "Couleur Mascotte", Color(0.06, 0.48, 1.0), Color(0.32, 0.88, 1.0))], "free", 1, 0),
		_mk("HAIR_NINJA_EARS_001", "Cornes Ninja", 1, "hair", "cornes_ninja", "common",
			"Deux petites cornes ninja sculptées, silhouette officielle de Vert.", "Velours organique", "res://assets/ui/icon_profile.png",
			[_v("match", "Couleur Mascotte", Color(0.08, 0.78, 0.14), Color(0.42, 1.0, 0.24))], "free", 1, 0),
		_mk("HAIR_SPRING_001", "Ressort Malice", 1, "hair", "ressort_malice", "rare",
			"Antenne spirale lumineuse rebondissante, clin d'œil rétro !", "Chromé lumineux", "res://assets/ui/icon_profile.png",
			[_v("emerald", "Émeraude", Color(0.88, 1.0, 0.90), Color(0.20, 0.96, 0.34)),
			 _v("gold", "Or", Color(1.0, 0.90, 0.44), Color(1.0, 0.78, 0.12))], "free", 1, 0),
		_mk("HAIR_CURL_001", "Mèches Rigolo", 1, "hair", "boucle_rigolo", "common",
			"Trois boucles rebondissantes signature de Jaune.", "Velours organique", "res://assets/ui/icon_profile.png",
			[_v("match", "Couleur Mascotte", Color(1.0, 0.80, 0.10), Color(1.0, 0.94, 0.46))], "free", 1, 0),
		_mk("HAIR_FLAME_001", "Pics Super Flamme", 1, "hair", "pics_flamme", "rare",
			"Crinière en pics dynamiques façon super-héros.", "Stylisé émissif", "res://assets/ui/icon_profile.png",
			[_v("gold", "Super Or", Color(1.0, 0.78, 0.08), Color(1.0, 0.96, 0.48)),
			 _v("blue", "Super Bleu", Color(0.08, 0.56, 1.0), Color(0.34, 0.94, 1.0)),
			 _v("flame", "Flamme Rouge", Color(1.0, 0.24, 0.06), Color(1.0, 0.80, 0.12))], "free", 1, 0),
		_mk("HAIR_DREADS_001", "Dreadlocks Street", 1, "hair", "dreadlocks", "rare",
			"Locks épaisses et dynamiques au sommet du crâne.", "Textile stylisé", "res://assets/ui/icon_profile.png",
			[_v("crimson", "Rouge Feu", Color(0.92, 0.12, 0.16), Color(0.18, 0.06, 0.08)),
			 _v("noir_gold", "Noir & Or", Color(0.12, 0.12, 0.16), Color(1.0, 0.82, 0.16)),
			 _v("cyan", "Cyan Néon", Color(0.10, 0.84, 1.0), Color(0.08, 0.24, 0.56))], "free", 1, 0),
		_mk("HAIR_VOLT_001", "Crête Volt", 1, "hair", "crete_volt", "rare",
			"Cinq pointes électriques ultra dynamiques.", "Électrique satiné", "res://assets/ui/icon_profile.png",
			[_v("lime", "Vert Volt", Color(0.24, 0.96, 0.22), Color(0.76, 1.0, 0.36)),
			 _v("pink", "Rose Punk", Color(1.0, 0.18, 0.68), Color(1.0, 0.66, 0.88))], "free", 1, 0),
		_mk("HAIR_TWINS_001", "Couettes Star", 1, "hair", "couettes_star", "rare",
			"Doubles couettes volumineuses avec attaches dorées.", "Velours doux", "res://assets/ui/icon_profile.png",
			[_v("purple", "Violet Pop", Color(0.68, 0.20, 1.0), Color(1.0, 0.82, 0.20)),
			 _v("pink", "Rose Bonbon", Color(1.0, 0.36, 0.76), Color(0.26, 0.94, 1.0))], "free", 1, 0),
		_mk("HAIR_WAVES_001", "Mèches Ondulées", 1, "hair", "meches_vagues", "common",
			"Boucles soyeuses et cils glamour.", "Velours soyeux", "res://assets/ui/icon_profile.png",
			[_v("rose", "Rose Corail", Color(1.0, 0.44, 0.62), Color(1.0, 0.78, 0.86))], "free", 1, 0),
		_mk("HAIR_BOW_001", "Nœud Star", 1, "hair", "noeud_star", "common",
			"Grand nœud brillant sur le sommet.", "Satin", "res://assets/ui/icon_profile.png",
			[_v("magenta", "Magenta", Color(0.98, 0.20, 0.72), Color(1.0, 0.82, 0.18))], "free", 1, 0),
		_mk("HAIR_STACHE_001", "Moustache Baron", 1, "hair", "moustache_baron", "common",
			"Belle moustache sculptée de stratège.", "Velours", "res://assets/ui/icon_profile.png",
			[_v("brown", "Brun", Color(0.30, 0.16, 0.08), Color(0.64, 0.40, 0.18))], "free", 1, 0),
	])

	# ==========================================================================
	# PLANCHE 02 — COU, TORSE & ORNEMENTS (NECK, CHEST)
	# ==========================================================================
	items.append_array([
		# --- NECK ---
		_mk("NECK_CHAIN_CROWN_001", "Chaîne Or & Couronne", 2, "neck", "chaine_or", "epic",
			"Grosse chaîne cubaine en or avec pendentif Couronne.", "Or massif brossé", "res://assets/ui/icon_necklace.png",
			[_v("gold", "Or 24K", Color(1.0, 0.80, 0.14), Color(1.0, 0.94, 0.46)),
			 _v("silver", "Argent Platine", Color(0.86, 0.90, 0.98), Color(0.24, 0.90, 1.0)),
			 _v("neon", "Néon Cyan", Color(0.14, 0.94, 1.0), Color(0.92, 1.0, 1.0))], "free", 1, 0),
		_mk("NECK_CHAIN_DOLLAR_001", "Chaîne Bling Dollar $", 2, "neck", "chaine_dollar", "epic",
			"Chaîne cubaine surmontée d'un pendentif $ étincelant.", "Or poli", "res://assets/ui/icon_necklace.png",
			[_v("gold", "Or Bling", Color(1.0, 0.80, 0.12), Color(1.0, 0.96, 0.56)),
			 _v("diamond", "Diamant Glace", Color(0.84, 0.96, 1.0), Color(0.22, 0.88, 1.0))], "free", 1, 0),
		_mk("NECK_CHAIN_STAR_001", "Collier Étoile", 2, "neck", "collier_etoile", "rare",
			"Chaîne brillante avec médaillon Étoile 3D.", "Or & saphir", "res://assets/ui/icon_necklace.png",
			[_v("gold", "Or Étoile", Color(1.0, 0.84, 0.18), Color(0.18, 0.78, 1.0)),
			 _v("emerald", "Émeraude", Color(0.86, 0.92, 0.98), Color(0.16, 0.94, 0.36))], "free", 1, 0),
		_mk("NECK_CHAIN_BOLT_001", "Chaîne Néon Éclair", 2, "neck", "chaine_eclair", "epic",
			"Maillons énergétiques lumineux avec pendentif Foudre.", "Plasma & métal", "res://assets/ui/icon_necklace.png",
			[_v("cyan", "Foudre Cyan", Color(0.14, 0.92, 1.0), Color(1.0, 0.92, 0.24)),
			 _v("gold", "Éclair Or", Color(1.0, 0.82, 0.12), Color(1.0, 0.98, 0.64)),
			 _v("violet", "Plasma Violet", Color(0.80, 0.24, 1.0), Color(0.24, 0.94, 1.0))], "coins", 1, 180),
		_mk("NECK_BEADS_SKULL_001", "Collier Perles & Crâne", 2, "neck", "collier_perles", "rare",
			"Collier de grosses perles sculptées avec médaillon Crâne.", "Obsidienne & argent", "res://assets/ui/icon_necklace.png",
			[_v("obsidian", "Perles Noires", Color(0.12, 0.12, 0.16), Color(0.94, 0.94, 0.98)),
			 _v("gold", "Perles Or", Color(1.0, 0.78, 0.14), Color(1.0, 0.94, 0.56))], "coins", 1, 150),
		_mk("NECK_HOOPS_001", "Anneaux Dorés", 2, "neck", "anneaux_or", "common",
			"Grandes créoles dorées brillantes.", "Or brossé", "res://assets/ui/icon_necklace.png",
			[_v("gold", "Or", Color(1.0, 0.82, 0.18), Color(1.0, 0.60, 0.10)),
			 _v("silver", "Argent", Color(0.88, 0.92, 0.98), Color(0.62, 0.74, 0.92))], "free", 1, 0),
		_mk("NECK_ROYAL_SET_001", "Parure Royale Or", 2, "neck", "chaine_et_anneaux", "epic",
			"Chaîne couronne en or assortie aux créoles dorées.", "Or & rubis", "res://assets/ui/icon_necklace.png",
			[_v("gold", "Or Royal", Color(1.0, 0.84, 0.16), Color(1.0, 0.28, 0.24))], "free", 1, 0),
		_mk("NECK_SCARF_001", "Écharpe & Bandana", 2, "neck", "bandana_orange", "common",
			"Bandana noué épousant le bas du torse sphérique.", "Textile tissé", "res://assets/ui/icon_bandana.png",
			[_v("red", "Rouge Vif", Color(0.94, 0.12, 0.18), Color(1.0, 0.82, 0.18)),
			 _v("blue", "Bleu Royal", Color(0.08, 0.44, 0.98), Color(1.0, 0.86, 0.22)),
			 _v("purple", "Violet Mystère", Color(0.58, 0.16, 0.96), Color(0.92, 0.62, 1.0)),
			 _v("orange", "Orange Solaire", Color(1.0, 0.48, 0.06), Color(1.0, 0.82, 0.20))], "free", 1, 0),
		_mk("NECK_SCARF_CROWN_001", "Foulard Couronne", 2, "neck", "bandana_noir_couronne", "rare",
			"Foulard noir orné d'une couronne d'or brodée.", "Coton & fil d'or", "res://assets/ui/icon_bandana.png",
			[_v("noir", "Noir & Or", Color(0.10, 0.10, 0.16), Color(1.0, 0.82, 0.16))], "free", 1, 0),
		_mk("NECK_SCARF_PATTERN_001", "Foulard Motif Royal", 2, "neck", "bandana_blanc_motif", "rare",
			"Foulard lumineux brodé de motifs tribaux.", "Satin brodé", "res://assets/ui/icon_bandana.png",
			[_v("white_red", "Blanc & Rubis", Color(0.96, 0.97, 1.0), Color(0.94, 0.16, 0.24)),
			 _v("white_gold", "Blanc & Or", Color(0.96, 0.97, 1.0), Color(1.0, 0.78, 0.16))], "free", 1, 0),
		_mk("NECK_SCARF_CHECKER_001", "Bandana Damier", 2, "neck", "bandana_damier", "rare",
			"Bandana à damier dynamique style arcade.", "Twill imprimé", "res://assets/ui/icon_bandana.png",
			[_v("green", "Vert & Noir", Color(0.10, 0.84, 0.24), Color(0.08, 0.08, 0.12)),
			 _v("orange", "Orange & Noir", Color(1.0, 0.48, 0.06), Color(0.08, 0.08, 0.12)),
			 _v("gold", "Léopard Or", Color(1.0, 0.78, 0.12), Color(0.16, 0.10, 0.06))], "free", 1, 0),

		# --- CHEST ---
		_mk("CHEST_ARMOR_CYBER_001", "Plastron Armure Cyber", 2, "chest", "plastron_cyber", "epic",
			"Plastron sculpté épousant le volume sphérique avec cœur lumineux.", "Alliage brossé & LED", "res://assets/ui/icon_helmet.png",
			[_v("blue", "Cyber Bleu", Color(0.08, 0.44, 0.98), Color(0.18, 0.96, 1.0)),
			 _v("royal", "Royal Rouge/Or", Color(0.92, 0.10, 0.16), Color(1.0, 0.82, 0.16)),
			 _v("ninja", "Ninja Vert", Color(0.10, 0.68, 0.20), Color(0.46, 1.0, 0.30)),
			 _v("titan", "Titan Or", Color(1.0, 0.76, 0.10), Color(0.14, 0.14, 0.20)),
			 _v("cosmic", "Cosmique Violet", Color(0.54, 0.14, 0.96), Color(0.92, 0.44, 1.0)),
			 _v("mecha", "Méca Blanc", Color(0.94, 0.96, 1.0), Color(0.14, 0.84, 1.0))], "free", 1, 0),
		_mk("CHEST_HARNESS_001", "Harnais Croisé", 2, "chest", "harnais_croise", "rare",
			"Sangles croisées sur la poitrine avec boucle métallique centrale.", "Cuir satiné & acier", "res://assets/ui/icon_bracelet.png",
			[_v("leather", "Cuir Brun & Or", Color(0.46, 0.22, 0.10), Color(1.0, 0.80, 0.18)),
			 _v("tactical", "Tactique Noir", Color(0.12, 0.13, 0.18), Color(0.76, 0.82, 0.90)),
			 _v("cyber", "Cyber Néon Bleu", Color(0.10, 0.32, 0.78), Color(0.16, 0.94, 1.0)),
			 _v("royal", "Or Royal", Color(1.0, 0.78, 0.14), Color(0.92, 0.14, 0.18))], "free", 1, 0),
		_mk("CHEST_PAULDRONS_001", "Épaulières de Combat", 2, "chest", "epaulieres_combat", "epic",
			"Protections d'épaules sculptées pour une allure imposante.", "Métal forgé", "res://assets/ui/icon_helmet.png",
			[_v("gold", "Or Royal", Color(1.0, 0.80, 0.14), Color(0.94, 0.14, 0.20)),
			 _v("dark", "Pointes Obsidienne", Color(0.20, 0.18, 0.28), Color(0.76, 0.38, 1.0)),
			 _v("ice", "Cristaux Glace", Color(0.24, 0.90, 1.0), Color(0.86, 0.98, 1.0)),
			 _v("steel", "Acier Viking", Color(0.74, 0.82, 0.92), Color(1.0, 0.84, 0.20))], "coins", 1, 200),
		_mk("CHEST_JACKET_001", "Veste Streetwear", 2, "chest", "veste_street", "epic",
			"Veste ouverte stylisée à col relevé et bordures contrastées.", "Cuir souple & satin", "res://assets/ui/icon_cape.png",
			[_v("noir_gold", "Noir & Or", Color(0.10, 0.10, 0.15), Color(1.0, 0.82, 0.16)),
			 _v("blue_white", "Bleu & Blanc", Color(0.08, 0.42, 0.98), Color(0.96, 0.97, 1.0)),
			 _v("red_gold", "Rouge & Or", Color(0.92, 0.10, 0.16), Color(1.0, 0.84, 0.18))], "free", 1, 0),
	])

	# ==========================================================================
	# PLANCHE 03 — BRAS, MAINS & ACCESSOIRES (LEFT/RIGHT HAND & WRIST)
	# ==========================================================================
	for side_pair in [["left_hand", "G", "Gauche"], ["right_hand", "D", "Droite"]]:
		var hslot: String = side_pair[0]
		var stag: String = side_pair[1]
		var sname: String = side_pair[2]
		items.append_array([
			_mk("HAND_BOXING_%s_001" % stag, "Gant de Boxe (%s)" % sname, 3, hslot, "gant_boxe", "rare",
				"Gros gant de boxe rembourré prêt à frapper fort !", "Cuir satiné", "res://assets/ui/icon_hammer.png",
				[_v("blue", "Bleu Champion", Color(0.06, 0.46, 1.0), Color(0.96, 0.97, 1.0)),
				 _v("red", "Rouge KO", Color(0.96, 0.10, 0.14), Color(1.0, 0.84, 0.16)),
				 _v("gold", "Or & Noir", Color(1.0, 0.78, 0.12), Color(0.12, 0.12, 0.16)),
				 _v("green", "Vert Énergie", Color(0.10, 0.82, 0.22), Color(0.68, 1.0, 0.34))], "free", 1, 0),
			_mk("HAND_GAUNTLET_%s_001" % stag, "Gantelet Armure (%s)" % sname, 3, hslot, "gantelet_armure", "epic",
				"Gantelet blindé articulé à noyau énergétique.", "Titane & LED", "res://assets/ui/icon_hammer.png",
				[_v("cyber", "Cyber Bleu", Color(0.08, 0.44, 0.98), Color(0.16, 0.96, 1.0)),
				 _v("royal", "Royal Rouge/Or", Color(0.92, 0.10, 0.16), Color(1.0, 0.82, 0.14)),
				 _v("ninja", "Ninja Vert", Color(0.10, 0.72, 0.20), Color(0.46, 1.0, 0.34)),
				 _v("titan", "Titan Or", Color(1.0, 0.78, 0.12), Color(0.14, 0.14, 0.18)),
				 _v("cosmic", "Cosmique Violet", Color(0.58, 0.16, 0.98), Color(0.92, 0.56, 1.0)),
				 _v("mecha", "Méca Blanc", Color(0.95, 0.97, 1.0), Color(0.16, 0.88, 1.0))], "free", 1, 0),
			_mk("HAND_SPIKED_%s_001" % stag, "Gant à Pointes (%s)" % sname, 3, hslot, "gant_pointes", "epic",
				"Mitaine cloutée renforcée de pointes métalliques.", "Cuir & acier", "res://assets/ui/icon_hammer.png",
				[_v("violet", "Violet Pointes", Color(0.56, 0.14, 0.92), Color(0.88, 0.92, 0.98)),
				 _v("noir", "Noir Métal", Color(0.12, 0.12, 0.16), Color(1.0, 0.80, 0.16))], "coins", 1, 160),
			_mk("HAND_RING_%s_001" % stag, "Bague Royale (%s)" % sname, 3, hslot, "bague_royale", "rare",
				"Bague sertie d'une gemme étincelante au doigt.", "Or & gemme", "res://assets/ui/icon_necklace.png",
				[_v("crown", "Couronne Or", Color(1.0, 0.82, 0.14), Color(1.0, 0.96, 0.62)),
				 _v("sapphire", "Saphir", Color(0.88, 0.92, 0.98), Color(0.10, 0.64, 1.0)),
				 _v("ruby", "Rubis", Color(0.14, 0.14, 0.18), Color(1.0, 0.14, 0.22)),
				 _v("emerald", "Émeraude", Color(1.0, 0.80, 0.16), Color(0.14, 0.94, 0.36))], "free", 1, 0),
			_mk("HAND_AURA_%s_001" % stag, "Énergie de Poing (%s)" % sname, 3, hslot, "aura_poing", "legendary",
				"Enveloppe le poing d'une énergie élémentaire animée !", "VFX émissif", "res://assets/ui/icon_dynamite.png",
				[_v("bolt", "Foudre Bleue", Color(0.14, 0.88, 1.0), Color(0.92, 1.0, 1.0)),
				 _v("fire", "Flamme Ardent", Color(1.0, 0.42, 0.04), Color(1.0, 0.90, 0.18)),
				 _v("bio", "Énergie Verte", Color(0.16, 1.0, 0.34), Color(0.76, 1.0, 0.48)),
				 _v("plasma", "Plasma Violet", Color(0.84, 0.22, 1.0), Color(1.0, 0.64, 1.0)),
				 _v("frost", "Givre Polaire", Color(0.32, 0.96, 1.0), Color(0.92, 0.99, 1.0))], "coins", 1, 240),
		])

	for wside in [["left_wrist", "G", "Gauche"], ["right_wrist", "D", "Droit"]]:
		var wslot: String = wside[0]
		var wtag: String = wside[1]
		var wname: String = wside[2]
		items.append_array([
			_mk("WRIST_GOLD_CHAIN_%s_001" % wtag, "Bracelet Or (%s)" % wname, 3, wslot, "bracelets_or", "rare",
				"Manchette dorée ciselée de prestige.", "Or brossé", "res://assets/ui/icon_bracelet.png",
				[_v("gold", "Or", Color(1.0, 0.80, 0.14), Color(0.96, 0.97, 1.0)),
				 _v("silver", "Platine", Color(0.88, 0.92, 0.98), Color(0.24, 0.90, 1.0))], "free", 1, 0),
			_mk("WRIST_LED_CYBER_%s_001" % wtag, "Bracelet LED (%s)" % wname, 3, wslot, "bracelets_led", "rare",
				"Anneau néon futuriste ajusté au poignet.", "Acier & LED", "res://assets/ui/icon_bracelet.png",
				[_v("cyan", "Cyan", Color(0.12, 0.94, 1.0), Color(0.18, 0.22, 0.34)),
				 _v("magenta", "Magenta", Color(1.0, 0.22, 0.84), Color(0.20, 0.12, 0.32)),
				 _v("lime", "Vert Néon", Color(0.24, 1.0, 0.32), Color(0.12, 0.22, 0.18))], "free", 1, 0),
			_mk("WRIST_SPIKED_%s_001" % wtag, "Bracelet Clouté (%s)" % wname, 3, wslot, "bracelets_cloutes", "rare",
				"Manchette sombre ornée de pointes métalliques.", "Cuir & acier", "res://assets/ui/icon_bracelet.png",
				[_v("noir", "Noir Acier", Color(0.12, 0.12, 0.16), Color(0.88, 0.92, 0.98)),
				 _v("red", "Rouge Étoile", Color(0.92, 0.12, 0.18), Color(1.0, 0.84, 0.16))], "free", 1, 0),
			_mk("WRIST_WATCH_%s_001" % wtag, "Montre Holo-Tech (%s)" % wname, 3, wslot, "montre_holo", "epic",
				"Gadget technologique de poignet à écran holographique.", "Composite & écran OLED", "res://assets/ui/icon_bracelet.png",
				[_v("cyan", "Holo Cyan", Color(0.14, 0.22, 0.38), Color(0.14, 0.96, 1.0)),
				 _v("red", "Holo Rouge", Color(0.24, 0.10, 0.14), Color(1.0, 0.24, 0.22)),
				 _v("green", "Holo Vert", Color(0.10, 0.26, 0.16), Color(0.24, 1.0, 0.36)),
				 _v("gold", "Holo Or", Color(0.22, 0.18, 0.10), Color(1.0, 0.84, 0.16))], "coins", 1, 150),
			_mk("WRIST_BAND_%s_001" % wtag, "Brassard Sport (%s)" % wname, 3, wslot, "brassard_sport", "common",
				"Brassard tissu brodé d'un emblème coloré.", "Textile sport", "res://assets/ui/icon_bracelet.png",
				[_v("blue", "Couronne Bleu", Color(0.08, 0.48, 1.0), Color(1.0, 0.84, 0.16)),
				 _v("red", "Flamme Rouge", Color(0.94, 0.14, 0.18), Color(1.0, 0.78, 0.14)),
				 _v("green", "Feuille Vert", Color(0.12, 0.78, 0.22), Color(0.76, 1.0, 0.36)),
				 _v("yellow", "Étoile Or", Color(1.0, 0.80, 0.10), Color(1.0, 0.98, 0.86)),
				 _v("checker", "Damier Racing", Color(0.10, 0.10, 0.14), Color(0.96, 0.97, 1.0))], "free", 1, 0),
			_mk("WRIST_BEADS_%s_001" % wtag, "Bracelet Perles (%s)" % wname, 3, wslot, "bracelets_perles_orange", "common",
				"Perles colorées enfilées autour du poignet.", "Perles satinées", "res://assets/ui/icon_bracelet.png",
				[_v("orange", "Noir & Orange", Color(1.0, 0.50, 0.08), Color(0.12, 0.12, 0.16)),
				 _v("pearl", "Blanc & Or", Color(0.96, 0.97, 1.0), Color(1.0, 0.80, 0.16))], "free", 1, 0),
		])

	# ==========================================================================
	# PLANCHE 04 — DOS & SILHOUETTE (CAPE, BACK_GEAR)
	# ==========================================================================
	items.append_array([
		# --- CAPES ---
		_mk("CAPE_ROYAL_001", "Cape Royale Hermine", 4, "cape", "cape_royale", "legendary",
			"Velours royal drapé avec col en hermine et fermoir en or.", "Velours, hermine & or", "res://assets/ui/icon_cape.png",
			[_v("crimson", "Cramoisi Royal", Color(0.86, 0.06, 0.12), Color(0.97, 0.96, 0.95)),
			 _v("sapphire", "Saphir Royal", Color(0.06, 0.34, 0.96), Color(0.97, 0.96, 0.95)),
			 _v("emerald", "Émeraude Royale", Color(0.06, 0.68, 0.22), Color(0.97, 0.96, 0.95))], "free", 1, 0),
		_mk("CAPE_IMPERIAL_001", "Cape Impériale Or", 4, "cape", "cape_noir_couronne", "epic",
			"Cape noire impériale frappée d'une couronne dorée dans le dos.", "Velours noir & or", "res://assets/ui/icon_cape.png",
			[_v("black_gold", "Noir & Or", Color(0.09, 0.09, 0.14), Color(1.0, 0.82, 0.16)),
			 _v("white_gold", "Blanc & Or", Color(0.97, 0.97, 1.0), Color(1.0, 0.80, 0.14)),
			 _v("purple_star", "Violet Étoile", Color(0.46, 0.12, 0.88), Color(1.0, 0.86, 0.18))], "free", 1, 0),
		_mk("CAPE_HEROIC_001", "Cape Héroïque", 4, "cape", "cape_heroique", "rare",
			"Cape flottante dynamique aux couleurs vives.", "Tissu satiné", "res://assets/ui/icon_cape.png",
			[_v("blue", "Bleu Héros", Color(0.08, 0.50, 1.0), Color(1.0, 0.84, 0.18)),
			 _v("emerald", "Vert Ninja", Color(0.08, 0.76, 0.24), Color(0.68, 1.0, 0.34)),
			 _v("flame", "Flamme Solaire", Color(1.0, 0.44, 0.06), Color(0.12, 0.10, 0.18))], "free", 1, 0),
		_mk("CAPE_FLAME_DARK_001", "Cape Ombre & Feu", 4, "cape", "cape_noir_orange", "rare",
			"Cape sombre à doublure et bordure incandescentes.", "Tissu & broderie", "res://assets/ui/icon_cape.png",
			[_v("orange", "Noir & Orange", Color(0.10, 0.10, 0.15), Color(1.0, 0.48, 0.06)),
			 _v("cyan", "Noir & Cyan", Color(0.10, 0.12, 0.18), Color(0.12, 0.94, 1.0))], "free", 1, 0),
		_mk("CAPE_CHAMPION_001", "Manteau Champion", 4, "cape", "cape_blanc_orange", "epic",
			"Manteau blanc de champion bordé d'or et d'orange.", "Velours blanc", "res://assets/ui/icon_cape.png",
			[_v("white_orange", "Blanc & Solaire", Color(0.97, 0.97, 1.0), Color(1.0, 0.50, 0.08)),
			 _v("white_gold", "Blanc & Or", Color(0.97, 0.97, 1.0), Color(1.0, 0.82, 0.16))], "free", 1, 0),

		# --- BACK GEAR (AILES, SACS, JETPACKS, ORNEMENTS, BANNIÈRES) ---
		_mk("BACK_WINGS_ANGEL_001", "Ailes Célestes", 4, "back_gear", "ailes_ange", "legendary",
			"Grandes ailes lumineuses animées battant dans le dos !", "Plumes cristallines", "res://assets/ui/icon_wings.png",
			[_v("ice", "Glace Cyan", Color(0.24, 0.92, 1.0), Color(0.88, 0.99, 1.0)),
			 _v("angel", "Ange Blanc", Color(0.98, 0.98, 1.0), Color(1.0, 0.88, 0.46)),
			 _v("phoenix", "Phénix Or", Color(1.0, 0.68, 0.08), Color(1.0, 0.94, 0.36)),
			 _v("butterfly", "Papillon Néon", Color(0.86, 0.24, 1.0), Color(0.24, 0.96, 1.0))], "free", 1, 0),
		_mk("BACK_WINGS_DEMON_001", "Ailes de Démon", 4, "back_gear", "ailes_demon", "epic",
			"Ailes membraneuses acérées aux reflets pourpres.", "Membrane & obsidienne", "res://assets/ui/icon_wings.png",
			[_v("crimson", "Cramoisi", Color(0.96, 0.14, 0.24), Color(0.22, 0.04, 0.08)),
			 _v("shadow", "Ombre Violette", Color(0.64, 0.14, 0.98), Color(0.12, 0.06, 0.20)),
			 _v("mecha", "Méca Acier", Color(0.76, 0.84, 0.94), Color(0.14, 0.92, 1.0))], "free", 1, 0),
		_mk("BACK_JETPACK_001", "Jetpack Réacteur", 4, "back_gear", "jetpack_reacteur", "legendary",
			"Double réacteur dorsal avec flammes de propulsion animées !", "Alliage spatial & plasma", "res://assets/ui/icon_dynamite.png",
			[_v("blue", "Turbo Bleu", Color(0.08, 0.46, 0.98), Color(0.16, 0.94, 1.0)),
			 _v("red", "Fusée Rouge", Color(0.94, 0.12, 0.16), Color(1.0, 0.62, 0.10)),
			 _v("green", "Nitro Vert", Color(0.10, 0.74, 0.22), Color(0.42, 1.0, 0.24)),
			 _v("gold", "Réacteur Or", Color(1.0, 0.78, 0.12), Color(1.0, 0.48, 0.08)),
			 _v("violet", "Plasma Violet", Color(0.56, 0.14, 0.96), Color(0.94, 0.36, 1.0)),
			 _v("white", "Cryo Spatial", Color(0.94, 0.97, 1.0), Color(0.20, 0.92, 1.0))], "coins", 1, 260),
		_mk("BACK_BACKPACK_001", "Sac à Dos Tactique", 4, "back_gear", "sac_a_dos", "rare",
			"Sac à dos compact stylisé à voyant lumineux.", "Nylon & composite", "res://assets/ui/icon_profile.png",
			[_v("cyber", "Cyber Bleu", Color(0.08, 0.44, 0.96), Color(0.18, 0.94, 1.0)),
			 _v("royal", "Royal Rouge", Color(0.90, 0.12, 0.18), Color(1.0, 0.82, 0.16)),
			 _v("bio", "Bio Vert", Color(0.10, 0.76, 0.22), Color(0.46, 1.0, 0.30)),
			 _v("gold", "Or Tactique", Color(0.98, 0.74, 0.12), Color(0.16, 0.16, 0.22)),
			 _v("white", "Spatial Blanc", Color(0.95, 0.97, 1.0), Color(0.18, 0.88, 1.0))], "free", 1, 0),
		_mk("BACK_SHURIKEN_001", "Shuriken Géant", 4, "back_gear", "shuriken_geant", "epic",
			"Immense étoile ninja chromée fixée dans le dos.", "Acier chromé", "res://assets/ui/icon_ninja.png",
			[_v("steel", "Acier Chrome", Color(0.84, 0.90, 0.98), Color(0.14, 0.86, 1.0)),
			 _v("gold", "Shuriken Or", Color(1.0, 0.80, 0.14), Color(0.96, 0.16, 0.22)),
			 _v("emerald", "Lame Émeraude", Color(0.16, 0.92, 0.34), Color(0.10, 0.16, 0.14))], "coins", 1, 210),
		_mk("BACK_BANNER_001", "Bannière de Combat", 4, "back_gear", "banniere_dos", "epic",
			"Étendard dorsal flottant affichant ton emblème dans l'arène !", "Satin & hampe dorée", "res://assets/ui/icon_trophy.png",
			[_v("crown", "Bannière Couronne", Color(0.08, 0.42, 0.98), Color(1.0, 0.82, 0.14)),
			 _v("flame", "Bannière Flamme", Color(0.94, 0.12, 0.18), Color(1.0, 0.76, 0.12)),
			 _v("leaf", "Bannière Ninja", Color(0.10, 0.74, 0.22), Color(0.68, 1.0, 0.34)),
			 _v("bolt", "Bannière Foudre", Color(0.56, 0.14, 0.96), Color(0.24, 0.94, 1.0)),
			 _v("checker", "Bannière Damier", Color(0.12, 0.12, 0.16), Color(0.98, 0.98, 1.0))], "coins", 1, 180),
		_mk("BACK_ORNAMENT_FAN_001", "Éventail / Lauriers", 4, "back_gear", "ornement_dos", "rare",
			"Ornement dorsal stylisé : éventail impérial ou couronne de lauriers.", "Bois laqué & or", "res://assets/ui/icon_crown.png",
			[_v("fan", "Éventail Impérial", Color(0.92, 0.10, 0.14), Color(1.0, 0.82, 0.18)),
			 _v("laurel", "Lauriers d'Or", Color(1.0, 0.82, 0.16), Color(1.0, 0.96, 0.60))], "coins", 1, 160),
	])

	# ==========================================================================
	# PLANCHE 05 — JAMBES & PIEDS (FEET, LEGS, FEET_FX)
	# ==========================================================================
	items.append_array([
		# --- FEET ---
		_mk("FEET_SNEAKER_CLASSIC_001", "Sneakers Street", 5, "feet", "sneaker_street", "common",
			"Baskets montantes emblématiques MAWA RIVALS.", "Toile & caoutchouc mat", "res://assets/ui/icon_play_sword.png",
			[_v("match", "Assorties Héros", Color(0.08, 0.46, 1.0), Color(0.96, 0.97, 1.0)),
			 _v("red", "Rouge & Blanc", Color(0.94, 0.10, 0.16), Color(0.98, 0.98, 1.0)),
			 _v("green", "Vert & Blanc", Color(0.10, 0.78, 0.22), Color(0.98, 0.98, 1.0)),
			 _v("gold", "Or & Blanc", Color(1.0, 0.78, 0.10), Color(0.98, 0.98, 1.0)),
			 _v("purple", "Violet & Noir", Color(0.56, 0.16, 0.96), Color(0.12, 0.12, 0.16)),
			 _v("panda", "Noir & Blanc", Color(0.10, 0.10, 0.14), Color(0.98, 0.98, 1.0))], "free", 1, 0),
		_mk("FEET_BOOTS_COMBAT_001", "Bottes de Combat", 5, "feet", "bottes_combat", "rare",
			"Bottes renforcées à boucles métalliques et semelle crantée.", "Cuir blindé & acier", "res://assets/ui/icon_play_sword.png",
			[_v("noir", "Noir Tactique", Color(0.12, 0.14, 0.20), Color(0.24, 0.84, 1.0)),
			 _v("royal", "Royal Rouge", Color(0.88, 0.10, 0.16), Color(1.0, 0.80, 0.14)),
			 _v("ninja", "Ninja Vert", Color(0.10, 0.68, 0.20), Color(0.12, 0.14, 0.16)),
			 _v("titan", "Titan Or", Color(1.0, 0.76, 0.10), Color(0.14, 0.14, 0.18)),
			 _v("space", "Spatial Blanc", Color(0.94, 0.96, 1.0), Color(0.18, 0.86, 1.0))], "free", 1, 0),
		_mk("FEET_ROLLERS_001", "Rollers Arcade", 5, "feet", "rollers_arcade", "epic",
			"Patins à roulettes rétro-arcade avec 4 roues colorées !", "Vinyle & roues gomme", "res://assets/ui/icon_play_sword.png",
			[_v("blue_gold", "Bleu & Or", Color(0.08, 0.56, 1.0), Color(1.0, 0.82, 0.14)),
			 _v("pink_cyan", "Rose & Cyan", Color(1.0, 0.22, 0.72), Color(0.14, 0.96, 1.0)),
			 _v("red_white", "Rouge & Blanc", Color(0.94, 0.14, 0.20), Color(0.98, 0.98, 1.0))], "coins", 1, 200),
		_mk("FEET_LEGEND_WINGS_001", "Sneakers Légendaires Ailées", 5, "feet", "sneaker_ailee", "legendary",
			"Sneakers d'exception flanquées d'ailes dorées sculptées !", "Satin premium & or", "res://assets/ui/icon_wings.png",
			[_v("gold", "Or & Blanc", Color(1.0, 0.78, 0.10), Color(1.0, 0.96, 0.72)),
			 _v("noir_gold", "Noir & Ailes Or", Color(0.10, 0.10, 0.15), Color(1.0, 0.82, 0.16)),
			 _v("purple", "Violet & Néon", Color(0.56, 0.14, 0.96), Color(0.92, 0.64, 1.0)),
			 _v("cyan", "Néon Cyan", Color(0.08, 0.74, 1.0), Color(0.86, 0.99, 1.0))], "coins", 1, 300),
		_mk("FEET_LEGEND_CROWN_001", "Sneakers Couronnées", 5, "feet", "sneaker_couronne", "legendary",
			"Baskets royales coiffées d'une mini-couronne d'or sur la languette !", "Velours & or", "res://assets/ui/icon_crown.png",
			[_v("royal", "Rouge & Or", Color(0.94, 0.10, 0.16), Color(1.0, 0.82, 0.14)),
			 _v("blue", "Bleu & Or", Color(0.08, 0.44, 0.98), Color(1.0, 0.84, 0.18))], "coins", 1, 280),

		# --- LEGS ---
		_mk("LEGS_KNEEPADS_001", "Genouillères Pro", 5, "legs", "genouilleres", "common",
			"Coques de protection compactes sur les jambes.", "Polymère renforcé", "res://assets/ui/icon_helmet.png",
			[_v("blue", "Bleu", Color(0.08, 0.48, 1.0), Color(0.24, 0.92, 1.0)),
			 _v("red", "Rouge", Color(0.94, 0.12, 0.18), Color(1.0, 0.82, 0.16)),
			 _v("green", "Vert", Color(0.10, 0.78, 0.22), Color(0.56, 1.0, 0.32)),
			 _v("gold", "Or", Color(1.0, 0.78, 0.12), Color(0.14, 0.14, 0.18))], "free", 1, 0),
		_mk("LEGS_GREAVES_001", "Jambières Armure", 5, "legs", "jambieres_armure", "epic",
			"Armures de jambes profilées assorties aux plastrons.", "Alliage poli", "res://assets/ui/icon_helmet.png",
			[_v("cyber", "Cyber Bleu", Color(0.08, 0.48, 0.98), Color(0.20, 0.96, 1.0)),
			 _v("royal", "Royal Rouge", Color(0.92, 0.10, 0.16), Color(1.0, 0.82, 0.16)),
			 _v("titan", "Titan Or", Color(1.0, 0.78, 0.12), Color(0.14, 0.14, 0.18)),
			 _v("ninja", "Ninja Vert", Color(0.10, 0.74, 0.20), Color(0.46, 1.0, 0.30))], "coins", 1, 170),
		_mk("LEGS_SOCKS_001", "Chaussettes Rayées", 5, "legs", "chaussettes_rayees", "common",
			"Chaussettes montantes sport à rayures contrastées.", "Coton tricoté", "res://assets/ui/icon_bracelet.png",
			[_v("blue", "Bleu & Blanc", Color(0.10, 0.54, 1.0), Color(0.98, 0.98, 1.0)),
			 _v("red", "Rouge & Blanc", Color(0.96, 0.14, 0.20), Color(0.98, 0.98, 1.0)),
			 _v("checker", "Damier Noir/Blanc", Color(0.10, 0.10, 0.14), Color(0.98, 0.98, 1.0)),
			 _v("gold", "Or & Blanc", Color(1.0, 0.80, 0.10), Color(0.98, 0.98, 1.0))], "free", 1, 0),
		_mk("LEGS_ANKLETS_001", "Anneaux & Ailes Chevilles", 5, "legs", "chevilles_ailes", "rare",
			"Bracelets de chevilles dorés ou ailes d'Hermès !", "Or & métal", "res://assets/ui/icon_wings.png",
			[_v("hermes", "Ailes d'Hermès Or", Color(1.0, 0.82, 0.14), Color(1.0, 0.96, 0.72)),
			 _v("ring", "Anneaux Étoile", Color(0.94, 0.14, 0.22), Color(1.0, 0.84, 0.16)),
			 _v("bolt", "Anneaux Néon", Color(0.68, 0.20, 1.0), Color(0.24, 0.94, 1.0))], "free", 1, 0),

		# --- FEET FX ---
		_mk("FEETFX_FLAME_001", "Pas de Flammes", 5, "feet_fx", "feet_flame", "epic",
			"Des flammes élémentaires crépitent sous tes chaussures !", "VFX émissif", "res://assets/ui/icon_dynamite.png",
			[_v("blue", "Flamme Bleue", Color(0.12, 0.76, 1.0), Color(0.76, 0.98, 1.0)),
			 _v("fire", "Flamme Ardent", Color(1.0, 0.36, 0.04), Color(1.0, 0.88, 0.16)),
			 _v("green", "Énergie Verte", Color(0.14, 0.98, 0.34), Color(0.72, 1.0, 0.46)),
			 _v("gold", "Anneaux Or", Color(1.0, 0.80, 0.10), Color(1.0, 0.96, 0.56)),
			 _v("violet", "Plasma Violet", Color(0.84, 0.22, 1.0), Color(1.0, 0.62, 1.0)),
			 _v("frost", "Givre Polaire", Color(0.28, 0.96, 1.0), Color(0.94, 1.0, 1.0))], "coins", 1, 200),
	])

	# ==========================================================================
	# PLANCHE 06 — SKINS, COULEURS & TEXTURES (BODY_SKIN — Organic Velvet Satin!)
	# ==========================================================================
	items.append_array([
		_mk("SKIN_VELVET_CLASSIC_001", "Velours Satin Classique", 6, "body_skin", "skin_0", "common",
			"Finition Organic Velvet Satin signature MAWA RIVALS — pigmentation profonde, zéro effet plastique.", "Organic Velvet Satin PBR", "res://assets/ui/icon_profile.png",
			[_v("default", "Origine Mascotte", Color(0.06, 0.44, 1.0), Color(0.28, 0.88, 1.0))], "free", 1, 0,
			{"skin_mode": 0, "skin_metallic": 0.0, "skin_emission": 0.0, "pattern_scale": 6.5}),
		_mk("SKIN_GRADIENT_001", "Dégradé Velours Bicolore", 6, "body_skin", "skin_1", "rare",
			"Fondu chromatique soyeux à deux tons sur la matière velours.", "Velours dégradé PBR", "res://assets/ui/icon_profile.png",
			[_v("cyber", "Azur -> Magenta", Color(0.06, 0.48, 1.0), Color(0.98, 0.16, 0.74)),
			 _v("sunset", "Rubis -> Or Solaire", Color(0.96, 0.08, 0.22), Color(1.0, 0.82, 0.12)),
			 _v("ocean", "Émeraude -> Cyan", Color(0.06, 0.82, 0.28), Color(0.10, 0.90, 1.0)),
			 _v("aurora", "Violet -> Cyan", Color(0.56, 0.14, 1.0), Color(0.16, 0.96, 0.92))], "free", 1, 0,
			{"skin_mode": 1, "skin_metallic": 0.0, "skin_emission": 0.0, "pattern_scale": 6.5}),
		_mk("SKIN_METAL_SATIN_001", "Métal Brossé Satin", 6, "body_skin", "skin_2", "epic",
			"Finition métallisée satinée premium (or, platine, obsidienne) sans reflet plastique.", "Métal brossé satin PBR", "res://assets/ui/icon_crown.png",
			[_v("gold", "Or Royal", Color(1.0, 0.78, 0.12), Color(1.0, 0.94, 0.56)),
			 _v("platinum", "Argent Platine", Color(0.84, 0.90, 0.98), Color(0.56, 0.78, 1.0)),
			 _v("obsidian", "Chrome Obsidienne", Color(0.14, 0.14, 0.20), Color(0.68, 0.42, 1.0)),
			 _v("rose_gold", "Or Rose", Color(1.0, 0.54, 0.58), Color(1.0, 0.84, 0.68))], "coins", 1, 250,
			{"skin_mode": 2, "skin_metallic": 0.78, "skin_emission": 0.04, "pattern_scale": 8.0}),
		_mk("SKIN_CAMO_001", "Camouflage Tactique", 6, "body_skin", "skin_3", "rare",
			"Motif camouflage velouté pour opérations furtives.", "Velours camouflage PBR", "res://assets/ui/icon_ninja.png",
			[_v("jungle", "Camo Jungle", Color(0.10, 0.58, 0.16), Color(0.42, 0.76, 0.24)),
			 _v("arctic", "Camo Polaire", Color(0.76, 0.90, 1.0), Color(0.24, 0.56, 0.86)),
			 _v("urban", "Camo Urbain", Color(0.22, 0.24, 0.34), Color(0.58, 0.64, 0.78))], "free", 1, 0,
			{"skin_mode": 3, "skin_metallic": 0.0, "skin_emission": 0.0, "pattern_scale": 7.5}),
		_mk("SKIN_CHECKER_001", "Damier Racing", 6, "body_skin", "skin_4", "rare",
			"Motif damier de compétition haute vitesse.", "Velours racing PBR", "res://assets/ui/icon_trophy.png",
			[_v("bw", "Noir & Blanc", Color(0.10, 0.10, 0.15), Color(0.96, 0.97, 1.0)),
			 _v("gold", "Or & Noir", Color(1.0, 0.78, 0.12), Color(0.10, 0.10, 0.15)),
			 _v("neon", "Cyan & Violet", Color(0.12, 0.90, 1.0), Color(0.54, 0.14, 0.96))], "free", 1, 0,
			{"skin_mode": 4, "skin_metallic": 0.05, "skin_emission": 0.0, "pattern_scale": 9.0}),
		_mk("SKIN_CYBER_CIRCUIT_001", "Circuits Néon Cyber", 6, "body_skin", "skin_5", "epic",
			"Lignes d'énergie néon pulsantes gravées sur velours sombre.", "Velours & circuits LED", "res://assets/ui/icon_turret.png",
			[_v("cyan", "Bleu & Cyan", Color(0.08, 0.22, 0.62), Color(0.12, 0.96, 1.0)),
			 _v("magenta", "Violet & Rose", Color(0.22, 0.08, 0.48), Color(1.0, 0.20, 0.84)),
			 _v("lime", "Noir & Volt", Color(0.10, 0.14, 0.16), Color(0.24, 1.0, 0.32))], "coins", 1, 240,
			{"skin_mode": 5, "skin_metallic": 0.22, "skin_emission": 1.10, "pattern_scale": 8.0}),
		_mk("SKIN_COSMIC_NEBULA_001", "Nébuleuse Cosmique", 6, "body_skin", "skin_6", "legendary",
			"Galaxie vivante animée d'étoiles scintillantes dans le corps !", "Shader cosmique animé", "res://assets/ui/icon_blackhole.png",
			[_v("nebula", "Nébuleuse Violette", Color(0.32, 0.12, 0.92), Color(0.18, 0.94, 1.0)),
			 _v("supernova", "Supernova Or", Color(0.88, 0.16, 0.36), Color(1.0, 0.84, 0.16)),
			 _v("emerald", "Cosmos Émeraude", Color(0.06, 0.48, 0.56), Color(0.28, 1.0, 0.46))], "coins", 1, 360,
			{"skin_mode": 6, "skin_metallic": 0.15, "skin_emission": 0.55, "pattern_scale": 6.5}),
		_mk("SKIN_ELEMENTAL_CORE_001", "Cœur Élémentaire", 6, "body_skin", "skin_7", "legendary",
			"Fissures incandescentes de magma, cristal de glace ou foudre !", "Shader élémentaire animé", "res://assets/ui/icon_dynamite.png",
			[_v("magma", "Magma Volcanique", Color(0.22, 0.08, 0.08), Color(1.0, 0.44, 0.04)),
			 _v("cryo", "Cristal Polaire", Color(0.12, 0.46, 0.86), Color(0.52, 0.98, 1.0)),
			 _v("volt", "Foudre Divine", Color(0.14, 0.16, 0.42), Color(1.0, 0.90, 0.16)),
			 _v("bio", "Émeraude Bio", Color(0.08, 0.28, 0.14), Color(0.30, 1.0, 0.28))], "coins", 1, 340,
			{"skin_mode": 7, "skin_metallic": 0.18, "skin_emission": 1.35, "pattern_scale": 7.5}),
		_mk("SKIN_PRISM_HOLO_001", "Prisme Holographique", 6, "body_skin", "skin_8", "legendary",
			"Velours iridescent aux reflets arc-en-ciel changeant selon l'angle !", "Satin holographique PBR", "res://assets/ui/icon_xp.png",
			[_v("prism", "Prisme Royal", Color(0.24, 0.52, 1.0), Color(1.0, 0.36, 0.88)),
			 _v("pearl", "Perle Arc-en-Ciel", Color(0.86, 0.92, 1.0), Color(0.32, 0.96, 1.0))], "coins", 1, 350,
			{"skin_mode": 8, "skin_metallic": 0.28, "skin_emission": 0.45, "pattern_scale": 6.5}),
	])

	# ==========================================================================
	# PLANCHE 07 — EFFETS SPÉCIAUX & SIGNATURES VISUELLES
	# ==========================================================================
	items.append_array([
		# --- AURA ---
		_mk("AURA_COMBAT_FLAME_001", "Aura Flamme de Combat", 7, "aura", "aura_flamme", "epic",
			"Flammes d'énergie vivantes tourbillonnant autour de ton héros !", "VFX particules & shader", "res://assets/ui/icon_dynamite.png",
			[_v("fire", "Flamme Ardent", Color(1.0, 0.42, 0.06), Color(1.0, 0.88, 0.16)),
			 _v("blue", "Flamme Bleue", Color(0.08, 0.68, 1.0), Color(0.68, 0.98, 1.0)),
			 _v("green", "Flamme Émeraude", Color(0.12, 0.96, 0.30), Color(0.76, 1.0, 0.48)),
			 _v("gold", "Flamme Divine Or", Color(1.0, 0.80, 0.10), Color(1.0, 0.98, 0.64))], "free", 1, 0),
		_mk("AURA_LIGHTNING_001", "Aura Éclairs Divins", 7, "aura", "aura_eclairs", "legendary",
			"Arcs électriques crépitants entourant le personnage !", "VFX arcs électriques", "res://assets/ui/icon_xp.png",
			[_v("cyan", "Foudre Bleue", Color(0.14, 0.90, 1.0), Color(0.92, 1.0, 1.0)),
			 _v("gold", "Foudre Or", Color(1.0, 0.84, 0.12), Color(1.0, 0.98, 0.72)),
			 _v("crimson", "Foudre Rouge", Color(1.0, 0.18, 0.24), Color(1.0, 0.74, 0.44)),
			 _v("violet", "Plasma Violet", Color(0.80, 0.24, 1.0), Color(0.96, 0.74, 1.0))], "coins", 1, 260),
		_mk("AURA_HALO_NEON_001", "Auréole Néon", 7, "aura", "aureole_neon", "rare",
			"Anneau lumineux flottant au-dessus de la tête.", "Anneau émissif", "res://assets/ui/icon_xp.png",
			[_v("green", "Néon Lime", Color(0.30, 1.0, 0.42), Color(0.84, 1.0, 0.72)),
			 _v("gold", "Or Divin", Color(1.0, 0.86, 0.16), Color(1.0, 0.98, 0.72)),
			 _v("cyan", "Cyan Cyber", Color(0.14, 0.94, 1.0), Color(0.84, 1.0, 1.0)),
			 _v("magenta", "Rose Star", Color(1.0, 0.24, 0.82), Color(1.0, 0.76, 0.94))], "free", 1, 0),
		_mk("AURA_SMOKE_MYSTIC_001", "Fumée & Particules", 7, "aura", "aura_fumee", "epic",
			"Nuages mystiques et étincelles flottantes à tes pieds.", "Particules GPU", "res://assets/ui/icon_ninja.png",
			[_v("violet", "Brume Mystique", Color(0.68, 0.24, 1.0), Color(0.24, 0.92, 1.0)),
			 _v("emerald", "Brume Ninja", Color(0.14, 0.92, 0.34), Color(0.76, 1.0, 0.48)),
			 _v("gold", "Poussière d'Or", Color(1.0, 0.82, 0.14), Color(1.0, 0.98, 0.68))], "coins", 1, 190),
		_mk("AURA_STARS_001", "Orbite Stellaire", 7, "aura", "aura_etoiles", "epic",
			"Étoiles lumineuses en orbite rapide autour de ton héros.", "Orbite 3D animée", "res://assets/ui/icon_trophy.png",
			[_v("gold", "Étoiles Or", Color(1.0, 0.86, 0.14), Color(1.0, 0.98, 0.72)),
			 _v("prism", "Prisme Néon", Color(0.20, 0.94, 1.0), Color(1.0, 0.28, 0.84))], "free", 1, 0),

		# --- TRAIL ---
		_mk("TRAIL_COMET_001", "Traînée Comète", 7, "trail", "trail_flame", "rare",
			"Laisse une traînée d'énergie flamboyante à chaque bond dans l'arène !", "VFX traînée dynamique", "res://assets/ui/icon_dynamite.png",
			[_v("blue", "Éclair Bleu", Color(0.12, 0.76, 1.0), Color(0.66, 0.98, 1.0)),
			 _v("fire", "Comète Feu", Color(1.0, 0.36, 0.04), Color(1.0, 0.88, 0.14)),
			 _v("green", "Vent Émeraude", Color(0.14, 0.96, 0.34), Color(0.76, 1.0, 0.48)),
			 _v("violet", "Comète Plasma", Color(0.84, 0.22, 1.0), Color(0.24, 0.94, 1.0))], "free", 1, 0),
		_mk("TRAIL_RINGS_001", "Anneaux de Vitesse", 7, "trail", "trail_rings", "epic",
			"Projette des anneaux d'énergie lumineux dans ton sillage.", "VFX anneaux HDR", "res://assets/ui/icon_swap.png",
			[_v("gold", "Anneaux Or", Color(1.0, 0.82, 0.14), Color(1.0, 0.96, 0.56)),
			 _v("cyan", "Anneaux Cyan", Color(0.14, 0.94, 1.0), Color(0.76, 0.98, 1.0)),
			 _v("magenta", "Anneaux Néon", Color(1.0, 0.22, 0.84), Color(0.68, 0.28, 1.0))], "coins", 1, 180),
		_mk("TRAIL_LIGHTNING_001", "Traînée Foudre", 7, "trail", "trail_lightning", "legendary",
			"Un véritable éclair relie ta case de départ à ta case d'arrivée !", "Shader foudre HDR", "res://assets/ui/icon_xp.png",
			[_v("cyan", "Foudre Cyan", Color(0.14, 0.92, 1.0), Color(1.0, 1.0, 1.0)),
			 _v("gold", "Foudre Divine", Color(1.0, 0.86, 0.14), Color(1.0, 1.0, 0.85)),
			 _v("violet", "Foudre Cosmique", Color(0.82, 0.24, 1.0), Color(1.0, 0.86, 1.0))], "coins", 1, 260),

		# --- SPAWN FX ---
		_mk("SPAWN_BEAM_001", "Pilier d'Apparition", 7, "spawn_fx", "spawn_beam", "rare",
			"Entrée spectaculaire dans un pilier de lumière céleste.", "VFX pilier HDR", "res://assets/ui/icon_xp.png",
			[_v("cyan", "Pilier Céleste", Color(0.14, 0.90, 1.0), Color(0.84, 0.98, 1.0)),
			 _v("red", "Anneaux de Feu", Color(1.0, 0.24, 0.12), Color(1.0, 0.80, 0.18)),
			 _v("green", "Rayon Émeraude", Color(0.16, 0.96, 0.34), Color(0.76, 1.0, 0.56)),
			 _v("gold", "Portail Solaire", Color(1.0, 0.82, 0.12), Color(1.0, 0.98, 0.68)),
			 _v("violet", "Vortex Cosmique", Color(0.76, 0.22, 1.0), Color(0.24, 0.94, 1.0))], "free", 1, 0),

		# --- IMPACT FX ---
		_mk("IMPACT_SHOCK_001", "Impact Explosif", 7, "impact_fx", "impact_fire", "rare",
			"Onde de choc spectaculaire lors des sauts et coups puissants.", "VFX impact HDR", "res://assets/ui/icon_hammer.png",
			[_v("fire", "Cratère Feu", Color(1.0, 0.40, 0.06), Color(1.0, 0.86, 0.16)),
			 _v("ice", "Onde Glace", Color(0.22, 0.94, 1.0), Color(0.90, 0.99, 1.0)),
			 _v("green", "Choc Émeraude", Color(0.16, 0.96, 0.34), Color(0.76, 1.0, 0.48)),
			 _v("lightning", "Impact Foudre", Color(0.84, 0.26, 1.0), Color(0.22, 0.94, 1.0))], "free", 1, 0),

		# --- VICTORY FX ---
		_mk("VICTORY_ROYAL_001", "Célébration Légendaire", 7, "victory_fx", "victory_royal", "epic",
			"Explosion de lumière et faisceaux de gloire à ton arrivée !", "VFX victoire HDR", "res://assets/ui/icon_trophy.png",
			[_v("gold", "Gloire Dorée", Color(1.0, 0.84, 0.14), Color(1.0, 0.98, 0.68)),
			 _v("lightning", "Tempête Foudre", Color(0.18, 0.92, 1.0), Color(0.84, 0.28, 1.0)),
			 _v("fire", "Feu Royal", Color(1.0, 0.32, 0.08), Color(1.0, 0.84, 0.16))], "free", 1, 0),

		# --- SIGNATURE ---
		_mk("SIG_CROWN_001", "Signature Couronne", 7, "signature", "sig_crown", "epic",
			"Emblème lumineux flottant sur ton camp et ton podium de victoire.", "Emblème 3D", "res://assets/ui/icon_crown.png",
			[_v("ice", "Couronne Glace", Color(0.20, 0.92, 1.0), Color(0.92, 0.99, 1.0)),
			 _v("fire", "Couronne Feu", Color(1.0, 0.42, 0.06), Color(1.0, 0.88, 0.16)),
			 _v("star", "Étoile Émeraude", Color(0.16, 0.98, 0.36), Color(0.76, 1.0, 0.48)),
			 _v("phoenix", "Phénix Or", Color(1.0, 0.80, 0.12), Color(1.0, 0.96, 0.60))], "free", 1, 0),
	])

	_catalog_cache = items
	_by_id_cache.clear()
	for it in items:
		_by_id_cache[str(it["id"])] = it

static func _build_collections() -> void:
	if not _collections_cache.is_empty():
		return
	# PLANCHE 08 — COLLECTIONS LÉGENDAIRES (10 ensembles thématiques — chaque pièce reste 100% indépendante!)
	_collections_cache = [
		{
			"id": "SET_STREETWEAR_001",
			"name": "Streetwear Légendaire",
			"theme": "Streetwear",
			"rarity": "epic",
			"recommended_char": "bleu",
			"color": Color(0.08, 0.50, 1.0),
			"accent": Color(1.0, 0.82, 0.16),
			"desc": "Style urbain iconique : Casquette Couronne, Lunettes Pixel, Veste Streetwear, Chaîne Or & Sneakers.",
			"pieces": {
				"hair": "HAIR_TUFTS_001",
				"head": "HEAD_CAP_CROWN_001",
				"eyes": "EYE_PIXEL_001",
				"audio": "AUDIO_DJ_NEON_001",
				"neck": "NECK_CHAIN_CROWN_001",
				"chest": "CHEST_JACKET_001",
				"left_wrist": "WRIST_GOLD_CHAIN_G_001",
				"right_wrist": "WRIST_GOLD_CHAIN_D_001",
				"feet": "FEET_SNEAKER_CLASSIC_001",
				"trail": "TRAIL_COMET_001",
			},
			"variants": {
				"head": "black_gold", "eyes": "black", "audio": "blue", "chest": "noir_gold", "feet": "match", "trail": "blue"
			},
		},
		{
			"id": "SET_ROYAL_001",
			"name": "Empereur Royal",
			"theme": "Royal",
			"rarity": "legendary",
			"recommended_char": "rouge",
			"color": Color(0.94, 0.08, 0.16),
			"accent": Color(1.0, 0.84, 0.14),
			"desc": "Couronne Royale, Cape Hermine, Plastron Royal Or, Gantelets Royaux & Chaussures Couronnées.",
			"pieces": {
				"head": "HEAD_CROWN_ROYAL_001",
				"neck": "NECK_ROYAL_SET_001",
				"chest": "CHEST_ARMOR_CYBER_001",
				"left_hand": "HAND_GAUNTLET_G_001",
				"right_hand": "HAND_GAUNTLET_D_001",
				"cape": "CAPE_ROYAL_001",
				"feet": "FEET_LEGEND_CROWN_001",
				"aura": "AURA_COMBAT_FLAME_001",
				"signature": "SIG_CROWN_001",
			},
			"variants": {
				"head": "gold", "chest": "royal", "left_hand": "royal", "right_hand": "royal", "cape": "crimson", "feet": "royal", "aura": "fire", "signature": "fire"
			},
		},
		{
			"id": "SET_NINJA_001",
			"name": "Ombre Ninja Pro",
			"theme": "Ninja",
			"rarity": "epic",
			"recommended_char": "vert",
			"color": Color(0.08, 0.78, 0.18),
			"accent": Color(0.46, 1.0, 0.30),
			"desc": "Masque Ninja, Plastron Tactique Vert, Shuriken Géant dorsal, Gantelets Ninja & Brume Furtive.",
			"pieces": {
				"face": "FACE_NINJA_MASK_001",
				"neck": "NECK_SCARF_CHECKER_001",
				"chest": "CHEST_ARMOR_CYBER_001",
				"left_hand": "HAND_GAUNTLET_G_001",
				"right_hand": "HAND_GAUNTLET_D_001",
				"back_gear": "BACK_SHURIKEN_001",
				"legs": "LEGS_GREAVES_001",
				"feet": "FEET_BOOTS_COMBAT_001",
				"aura": "AURA_SMOKE_MYSTIC_001",
				"trail": "TRAIL_COMET_001",
			},
			"variants": {
				"face": "black", "neck": "green", "chest": "ninja", "left_hand": "ninja", "right_hand": "ninja", "back_gear": "emerald", "legs": "ninja", "feet": "ninja", "aura": "emerald", "trail": "green"
			},
		},
		{
			"id": "SET_CYBER_001",
			"name": "Cyber DJ Tech",
			"theme": "Futuriste",
			"rarity": "legendary",
			"recommended_char": "jaune",
			"color": Color(0.10, 0.84, 1.0),
			"accent": Color(1.0, 0.80, 0.14),
			"desc": "Visière Cyber, Casque DJ Néon, Jetpack Réacteur, Montre Holo, Circuits Néon & Aura Foudre !",
			"pieces": {
				"eyes": "EYE_CYBER_VISOR_001",
				"audio": "AUDIO_DJ_NEON_001",
				"neck": "NECK_CHAIN_BOLT_001",
				"chest": "CHEST_ARMOR_CYBER_001",
				"left_wrist": "WRIST_WATCH_G_001",
				"right_wrist": "WRIST_LED_CYBER_D_001",
				"back_gear": "BACK_JETPACK_001",
				"feet": "FEET_BOOTS_COMBAT_001",
				"body_skin": "SKIN_CYBER_CIRCUIT_001",
				"aura": "AURA_LIGHTNING_001",
				"trail": "TRAIL_LIGHTNING_001",
			},
			"variants": {
				"eyes": "prism", "audio": "cyan", "neck": "cyan", "chest": "blue", "left_wrist": "cyan", "right_wrist": "cyan", "back_gear": "blue", "feet": "noir", "body_skin": "cyan", "aura": "cyan", "trail": "cyan"
			},
		},
		{
			"id": "SET_VIKING_001",
			"name": "Guerrier Viking",
			"theme": "Guerrier",
			"rarity": "epic",
			"recommended_char": "rouge",
			"color": Color(0.76, 0.84, 0.94),
			"accent": Color(1.0, 0.78, 0.16),
			"desc": "Casque Viking à cornes, Harnais Cuir, Épaulières Acier, Gants à Pointes & Bottes de Combat.",
			"pieces": {
				"head": "HEAD_VIKING_001",
				"chest": "CHEST_PAULDRONS_001",
				"left_hand": "HAND_SPIKED_G_001",
				"right_hand": "HAND_SPIKED_D_001",
				"cape": "CAPE_FLAME_DARK_001",
				"feet": "FEET_BOOTS_COMBAT_001",
				"aura": "AURA_COMBAT_FLAME_001",
			},
			"variants": {
				"head": "steel", "chest": "steel", "left_hand": "noir", "right_hand": "noir", "cape": "orange", "feet": "noir", "aura": "fire"
			},
		},
		{
			"id": "SET_COSMIC_001",
			"name": "Seigneur Cosmique",
			"theme": "Cosmique",
			"rarity": "legendary",
			"recommended_char": "bleu",
			"color": Color(0.54, 0.16, 1.0),
			"accent": Color(0.18, 0.96, 1.0),
			"desc": "Peau Nébuleuse Galactique, Diadème Cristal, Ailes Papillon Néon, Plastron Cosmique & Traînée Plasma !",
			"pieces": {
				"head": "HEAD_CROWN_ICE_001",
				"chest": "CHEST_ARMOR_CYBER_001",
				"back_gear": "BACK_WINGS_ANGEL_001",
				"cape": "CAPE_IMPERIAL_001",
				"feet": "FEET_LEGEND_WINGS_001",
				"body_skin": "SKIN_COSMIC_NEBULA_001",
				"aura": "AURA_STARS_001",
				"trail": "TRAIL_RINGS_001",
				"spawn_fx": "SPAWN_BEAM_001",
			},
			"variants": {
				"head": "plasma", "chest": "cosmic", "back_gear": "butterfly", "cape": "purple_star", "feet": "purple", "body_skin": "nebula", "aura": "prism", "trail": "magenta", "spawn_fx": "violet"
			},
		},
		{
			"id": "SET_PHOENIX_001",
			"name": "Phénix Élémentaire",
			"theme": "Élémentaire",
			"rarity": "legendary",
			"recommended_char": "jaune",
			"color": Color(1.0, 0.44, 0.04),
			"accent": Color(1.0, 0.88, 0.16),
			"desc": "Pics Super Flamme, Ailes Phénix Or, Cœur Magma, Énergie de Poing Feu & Sneakers Ailées Or !",
			"pieces": {
				"hair": "HAIR_FLAME_001",
				"chest": "CHEST_ARMOR_CYBER_001",
				"left_hand": "HAND_AURA_G_001",
				"right_hand": "HAND_AURA_D_001",
				"back_gear": "BACK_WINGS_ANGEL_001",
				"feet": "FEET_LEGEND_WINGS_001",
				"feet_fx": "FEETFX_FLAME_001",
				"body_skin": "SKIN_ELEMENTAL_CORE_001",
				"aura": "AURA_COMBAT_FLAME_001",
				"trail": "TRAIL_COMET_001",
				"impact_fx": "IMPACT_SHOCK_001",
				"signature": "SIG_CROWN_001",
			},
			"variants": {
				"hair": "gold", "chest": "titan", "left_hand": "fire", "right_hand": "fire", "back_gear": "phoenix", "feet": "gold", "feet_fx": "fire", "body_skin": "magma", "aura": "gold", "trail": "fire", "impact_fx": "fire", "signature": "phoenix"
			},
		},
		{
			"id": "SET_GLACIER_001",
			"name": "Champion Polaire",
			"theme": "Saisonnier",
			"rarity": "epic",
			"recommended_char": "bleu",
			"color": Color(0.18, 0.88, 1.0),
			"accent": Color(0.90, 0.99, 1.0),
			"desc": "Diadème Glace, Masque Ski Polaire, Ailes de Glace, Peau Cristal & Pas de Givre !",
			"pieces": {
				"head": "HEAD_CROWN_ICE_001",
				"eyes": "EYE_SKI_001",
				"chest": "CHEST_PAULDRONS_001",
				"back_gear": "BACK_WINGS_ANGEL_001",
				"feet": "FEET_LEGEND_WINGS_001",
				"feet_fx": "FEETFX_FLAME_001",
				"body_skin": "SKIN_ELEMENTAL_CORE_001",
				"impact_fx": "IMPACT_SHOCK_001",
			},
			"variants": {
				"head": "cyan", "eyes": "ice", "chest": "ice", "back_gear": "ice", "feet": "cyan", "feet_fx": "frost", "body_skin": "cryo", "impact_fx": "ice"
			},
		},
		{
			"id": "SET_SPORT_001",
			"name": "Superstar Arcade",
			"theme": "Sportif",
			"rarity": "rare",
			"recommended_char": "jaune",
			"color": Color(1.0, 0.78, 0.08),
			"accent": Color(0.14, 0.94, 1.0),
			"desc": "Casquette Envers, Lunettes Volets, Chaîne $, Brassards Sport, Chaussettes Rayées & Rollers Arcade !",
			"pieces": {
				"head": "HEAD_CAP_BACK_001",
				"eyes": "EYE_SHUTTER_001",
				"neck": "NECK_CHAIN_DOLLAR_001",
				"left_wrist": "WRIST_BAND_G_001",
				"right_wrist": "WRIST_BAND_D_001",
				"legs": "LEGS_SOCKS_001",
				"feet": "FEET_ROLLERS_001",
				"body_skin": "SKIN_CHECKER_001",
				"trail": "TRAIL_RINGS_001",
			},
			"variants": {
				"head": "white_orange", "eyes": "gold", "neck": "gold", "left_wrist": "yellow", "right_wrist": "yellow", "legs": "gold", "feet": "blue_gold", "body_skin": "gold", "trail": "gold"
			},
		},
		{
			"id": "SET_GOLDEN_KNIGHT_001",
			"name": "Chevalier Doré",
			"theme": "Légendaire",
			"rarity": "legendary",
			"recommended_char": "rouge",
			"color": Color(1.0, 0.80, 0.14),
			"accent": Color(1.0, 0.96, 0.62),
			"desc": "Casque Chevalier Or, Armure Titan, Cape Impériale Noire & Or, Satin Or Royal & Bannière !",
			"pieces": {
				"head": "HEAD_KNIGHT_001",
				"chest": "CHEST_ARMOR_CYBER_001",
				"left_hand": "HAND_GAUNTLET_G_001",
				"right_hand": "HAND_GAUNTLET_D_001",
				"cape": "CAPE_IMPERIAL_001",
				"back_gear": "BACK_BANNER_001",
				"legs": "LEGS_GREAVES_001",
				"feet": "FEET_BOOTS_COMBAT_001",
				"body_skin": "SKIN_METAL_SATIN_001",
				"victory_fx": "VICTORY_ROYAL_001",
			},
			"variants": {
				"head": "gold_blue", "chest": "titan", "left_hand": "titan", "right_hand": "titan", "cape": "black_gold", "back_gear": "crown", "legs": "titan", "feet": "titan", "body_skin": "gold", "victory_fx": "gold"
			},
		},
	]

static func get_all_items() -> Array[Dictionary]:
	_build_catalog()
	return _catalog_cache

static func get_all_collections() -> Array[Dictionary]:
	_build_collections()
	return _collections_cache

static func get_collection_by_id(set_id: String) -> Dictionary:
	_build_collections()
	for c in _collections_cache:
		if str(c["id"]) == set_id:
			return c
	return {}

static func resolve_id(raw_id: String) -> String:
	if raw_id.is_empty() or raw_id == "none":
		return "none"
	_build_catalog()
	if _by_id_cache.has(raw_id):
		return raw_id
	if LEGACY_ID_MAP.has(raw_id):
		return str(LEGACY_ID_MAP[raw_id])
	return raw_id

static func get_item(item_id: String) -> Dictionary:
	_build_catalog()
	var rid := resolve_id(item_id)
	if _by_id_cache.has(rid):
		return _by_id_cache[rid]
	return {}

static func get_items_for_slot(slot_id: String) -> Array[Dictionary]:
	_build_catalog()
	var out: Array[Dictionary] = []
	for it in _catalog_cache:
		if str(it["slot"]) == slot_id:
			out.append(it)
	return out

static func get_items_for_planche(planche_num: int) -> Array[Dictionary]:
	_build_catalog()
	var out: Array[Dictionary] = []
	for it in _catalog_cache:
		if int(it["planche"]) == planche_num:
			out.append(it)
	return out

static func get_variant(item: Dictionary, variant_id: String = "") -> Dictionary:
	var vars: Array = item.get("variants", [])
	if vars.is_empty():
		return {"id": "default", "name": "Défaut", "color": item.get("color", Color.WHITE), "color2": item.get("color2", Color.WHITE)}
	if not variant_id.is_empty():
		for v in vars:
			if str(v.get("id", "")) == variant_id:
				return v
	return vars[0]

static func get_empty_loadout() -> Dictionary:
	var eq: Dictionary = {}
	for s in SLOTS:
		eq[str(s["id"])] = "none"
	eq["variants"] = {}
	eq["custom_color_enabled"] = false
	eq["custom_color"] = Color(0.03, 0.36, 1.0)
	eq["custom_accent"] = Color(0.28, 0.90, 1.0)
	return eq

static func normalize_loadout(raw: Dictionary) -> Dictionary:
	var out := get_empty_loadout()
	if raw.is_empty():
		return out
	# Migrate old slots -> new slots cleanly!
	for k in raw:
		var ks: String = str(k)
		if ks == "variants" and raw[k] is Dictionary:
			out["variants"] = (raw[k] as Dictionary).duplicate(true)
			continue
		if ks == "custom_color_enabled":
			out["custom_color_enabled"] = bool(raw[k])
			continue
		if ks == "custom_color":
			out["custom_color"] = _parse_color(raw[k], out["custom_color"])
			continue
		if ks == "custom_accent":
			out["custom_accent"] = _parse_color(raw[k], out["custom_accent"])
			continue
		if ks == "wrists":
			var wid := resolve_id(str(raw[k]))
			if wid != "none":
				var left_id := wid.replace("_001", "_G_001")
				var right_id := wid.replace("_001", "_D_001")
				if not get_item(left_id).is_empty():
					out["left_wrist"] = left_id
				if not get_item(right_id).is_empty():
					out["right_wrist"] = right_id
			continue
		if ks == "back":
			var bid := resolve_id(str(raw[k]))
			if bid != "none":
				var bitem := get_item(bid)
				if not bitem.is_empty():
					out[str(bitem["slot"])] = bid
			continue
		if ks == "bandana":
			var bnd := resolve_id(str(raw[k]))
			if bnd != "none":
				var bn_item := get_item(bnd)
				if not bn_item.is_empty():
					out[str(bn_item["slot"])] = bnd
			continue
		if ks == "aura":
			var aid := resolve_id(str(raw[k]))
			if aid != "none":
				var aitem := get_item(aid)
				if not aitem.is_empty():
					out[str(aitem["slot"])] = aid
			continue
		if out.has(ks):
			var rid := resolve_id(str(raw[k]))
			if rid == "none" or not get_item(rid).is_empty():
				out[ks] = rid
	return out

static func _parse_color(val: Variant, fallback: Color) -> Color:
	if val is Color:
		return val
	if val is String:
		return Color.from_string(val, fallback)
	if val is Dictionary and val.has("r") and val.has("g") and val.has("b"):
		return Color(float(val["r"]), float(val["g"]), float(val["b"]), float(val.get("a", 1.0)))
	return fallback

static func serialize_loadout(loadout: Dictionary) -> Dictionary:
	var out := loadout.duplicate(true)
	if out.get("custom_color") is Color:
		out["custom_color"] = (out["custom_color"] as Color).to_html(false)
	if out.get("custom_accent") is Color:
		out["custom_accent"] = (out["custom_accent"] as Color).to_html(false)
	return out

# Compatibility & Conflict Resolution Engine (Section 4)
# Returns {"resolved": Dictionary, "removed_slots": Array[String], "message": String}
static func apply_item_with_rules(loadout: Dictionary, slot_id: String, item_id: String, variant_id: String = "") -> Dictionary:
	var res := normalize_loadout(loadout)
	var removed: Array[String] = []
	var msg := ""

	if item_id == "none" or item_id.is_empty():
		res[slot_id] = "none"
		if res["variants"] is Dictionary:
			res["variants"].erase(slot_id)
		return {"resolved": res, "removed_slots": removed, "message": ""}

	var item := get_item(item_id)
	if item.is_empty():
		return {"resolved": res, "removed_slots": removed, "message": ""}
	var rid := str(item["id"])
	res[slot_id] = rid
	if not variant_id.is_empty():
		res["variants"][slot_id] = variant_id
	elif not (res["variants"] as Dictionary).has(slot_id):
		var v0 := get_variant(item, "")
		res["variants"][slot_id] = str(v0.get("id", "default"))

	# 1. Forward conflicts: if the newly equipped item blocks other slots (e.g. Full Cyber Helmet blocks Eyewear & Facewear)
	var blocks: Array = item.get("conflicts_with", [])
	for bslot in blocks:
		var bs: String = str(bslot)
		if str(res.get(bs, "none")) != "none":
			res[bs] = "none"
			removed.append(bs)

	# 2. Reverse conflicts: if an existing equipped item blocks THIS new slot (e.g. equipping Glasses while wearing Full Cyber Helmet)
	for other_slot_meta in SLOTS:
		var oslot: String = str(other_slot_meta["id"])
		if oslot == slot_id:
			continue
		var oid: String = str(res.get(oslot, "none"))
		if oid == "none":
			continue
		var oitem := get_item(oid)
		if oitem.is_empty():
			continue
		var oblocks: Array = oitem.get("conflicts_with", [])
		if slot_id in oblocks:
			res[oslot] = "none"
			removed.append(oslot)

	if not removed.is_empty():
		var rnames: Array[String] = []
		for rs in removed:
			rnames.append(get_slot_short_label(rs))
		msg = "Conflit résolu automatiquement (%s retiré)" % ", ".join(rnames)

	return {"resolved": res, "removed_slots": removed, "message": msg}

static func get_slot_short_label(slot_id: String) -> String:
	for s in SLOTS:
		if str(s["id"]) == slot_id:
			return str(s["short"])
	return slot_id

static func get_anchor_profile(char_id: String) -> Dictionary:
	return CHAR_ANCHOR_PROFILES.get(char_id, CHAR_ANCHOR_PROFILES["bleu"])

static func get_mirror_slot(slot_id: String) -> String:
	match slot_id:
		"left_hand":
			return "right_hand"
		"right_hand":
			return "left_hand"
		"left_wrist":
			return "right_wrist"
		"right_wrist":
			return "left_wrist"
		_:
			return ""

static func get_mirror_item_id(item_id: String) -> String:
	if item_id == "none" or item_id.is_empty():
		return "none"
	if "_G_" in item_id:
		var cand := item_id.replace("_G_", "_D_")
		if not get_item(cand).is_empty():
			return cand
	elif "_D_" in item_id:
		var cand := item_id.replace("_D_", "_G_")
		if not get_item(cand).is_empty():
			return cand
	return item_id

static func get_default_saved_looks() -> Array[Dictionary]:
	# Section 8: 5 personal outfit slots pre-seeded with inspiring starter looks (editable, renameable, overridable!)
	_build_collections()
	var presets := [
		["LOOK_01", "Streetwear", "SET_STREETWEAR_001"],
		["LOOK_02", "Royal", "SET_ROYAL_001"],
		["LOOK_03", "Ninja", "SET_NINJA_001"],
		["LOOK_04", "Cyberpunk", "SET_CYBER_001"],
		["LOOK_05", "Élémentaire", "SET_PHOENIX_001"],
	]
	var out: Array[Dictionary] = []
	for p in presets:
		var col_set := get_collection_by_id(p[2])
		var ld := get_empty_loadout()
		if not col_set.is_empty():
			var pcs: Dictionary = col_set.get("pieces", {})
			var vars: Dictionary = col_set.get("variants", {})
			for sk in pcs:
				ld[sk] = pcs[sk]
			ld["variants"] = vars.duplicate(true)
		out.append({
			"id": p[0],
			"name": p[1],
			"char_id": str(col_set.get("recommended_char", "bleu")),
			"cosmetics": serialize_loadout(ld),
		})
	return out
