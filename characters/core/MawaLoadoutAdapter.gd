extends RefCounted
class_name MawaLoadoutAdapter

# ==============================================================================
# MAWA RIVALS — CANONICAL PIXAR 3D CHARACTER <-> CUSTOMIZATION CATALOG ADAPTER
# Maps any char_id + CustomizationCatalog loadout (all 8 Planches!) onto the
# single canonical Pixar MawaCharacter.tscn (Blender 5.2 GLB base + accessories),
# and reports which slots are natively rendered by Blender GLBs so Pawn3D only
# spawns hybrid procedural attachments for extended non-GLB cosmetics.
# ==============================================================================

const ACC_CROWN_ROYAL: MawaAccessoryData = preload("res://characters/accessories/crown_royal.tres")
const ACC_HEADBAND_NINJA: MawaAccessoryData = preload("res://characters/accessories/headband_ninja.tres")
const ACC_HEADPHONES_DJ: MawaAccessoryData = preload("res://characters/accessories/headphones_dj.tres")
const ACC_GLASSES_PIXEL: MawaAccessoryData = preload("res://characters/accessories/glasses_pixel.tres")
const ACC_GLASSES_ANGULAR: MawaAccessoryData = preload("res://characters/accessories/glasses_angular.tres")
const ACC_CHAIN_GOLD: MawaAccessoryData = preload("res://characters/accessories/chain_gold.tres")
const ACC_PENDANT_CROWN: MawaAccessoryData = preload("res://characters/accessories/pendant_crown.tres")
const ACC_PENDANT_STAR: MawaAccessoryData = preload("res://characters/accessories/pendant_star.tres")
const ACC_CAPE_ROYAL: MawaAccessoryData = preload("res://characters/accessories/cape_royal.tres")
const ACC_WRISTBAND_GOLD: MawaAccessoryData = preload("res://characters/accessories/wristband_gold.tres")
const ACC_SNEAKERS_HIGHTOP: MawaAccessoryData = preload("res://characters/accessories/sneakers_hightop.tres")

# Exact canonical Pixar palette per hero (matching the 4 official reference sheets!)
const CANONICAL_HERO_PALETTES: Dictionary = {
	"bleu": {
		"primary": Color("007BFF"),
		"shadow": Color("003A9B"),
		"brow": Color("141418"),
		"mood": &"cool",
		"pose": &"idle_crossed_arms",
		"sneaker_upper": Color("007BFF"),
		"sneaker_stripe": Color("FFFFFF"),
		"sneaker_laces": Color("FFFFFF"),
		"sneaker_sole": Color("F5F5F5"),
		"sneaker_stripe_metal": 0.0,
	},
	"rouge": {
		"primary": Color("D81E27"),
		"shadow": Color("56080E"),
		"brow": Color("18181A"),
		"mood": &"determined",
		"pose": &"idle_crossed_arms",
		"sneaker_upper": Color("D81E27"),
		"sneaker_stripe": Color("FFC700"),
		"sneaker_laces": Color("F5F5F5"),
		"sneaker_sole": Color("F5F5F5"),
		"sneaker_stripe_metal": 0.78,
	},
	"vert": {
		"primary": Color("19B832"),
		"shadow": Color("0B5D1E"),
		"brow": Color("18181A"),
		"mood": &"determined",
		"pose": &"idle_fighter",
		"sneaker_upper": Color("19B832"),
		"sneaker_stripe": Color("FFFFFF"),
		"sneaker_laces": Color("FFFFFF"),
		"sneaker_sole": Color("F5F5F5"),
		"sneaker_stripe_metal": 0.0,
	},
	"jaune": {
		"primary": Color("FFD200"),
		"shadow": Color("E59800"),
		"brow": Color("18181A"),
		"mood": &"cool",
		"pose": &"idle_crossed_arms",
		"sneaker_upper": Color("FFD200"),
		"sneaker_stripe": Color("FFFFFF"),
		"sneaker_laces": Color("FFFFFF"),
		"sneaker_sole": Color("F5F5F5"),
		"sneaker_stripe_metal": 0.0,
	},
}

static func _compute_rich_shadow_tint(primary: Color) -> Color:
	# Rich saturated shadow tint (warm amber shift on yellow/orange, deep royal tone on saturated hues, never muddy grey!)
	var h: float = primary.h
	var s: float = clampf(primary.s * 1.18, 0.0, 1.0)
	var v: float = clampf(primary.v * 0.42, 0.05, 0.78)
	if h > 0.10 and h < 0.18 and s > 0.55:
		# Warm golden-amber shadow for yellows
		return Color.from_hsv(maxf(0.08, h - 0.03), minf(1.0, s * 1.05), clampf(primary.v * 0.78, 0.25, 0.90))
	return Color.from_hsv(h, s, v)

static func get_default_pose_for_char(char_id: String) -> StringName:
	if CANONICAL_HERO_PALETTES.has(char_id):
		return CANONICAL_HERO_PALETTES[char_id]["pose"] as StringName
	if char_id in ["vert_lime", "noir", "gris_anthracite"]:
		return &"idle_fighter"
	return &"idle_crossed_arms"

static func _resolve_slot(eq: Dictionary, vars: Dictionary, slot_key: String) -> Dictionary:
	var cid: String = str(eq.get(slot_key, "none"))
	if cid == "none" or cid.is_empty():
		return {"id": "none", "mesh_key": "none", "item": {}, "c1": Color.WHITE, "c2": Color.WHITE, "var_id": ""}
	var it: Dictionary = CustomizationCatalog.get_item(cid)
	if it.is_empty():
		return {"id": "none", "mesh_key": "none", "item": {}, "c1": Color.WHITE, "c2": Color.WHITE, "var_id": ""}
	var vid: String = str(vars.get(slot_key, ""))
	var v: Dictionary = CustomizationCatalog.get_variant(it, vid)
	return {
		"id": str(it["id"]),
		"mesh_key": str(it.get("mesh_key", "none")),
		"item": it,
		"c1": v.get("color", it.get("color", Color.WHITE)),
		"c2": v.get("color2", it.get("color2", Color.WHITE)),
		"var_id": str(v.get("id", "default")),
	}

static func apply_to_character(
	character: MawaCharacter,
	char_id: String,
	base_color: Color,
	accent_color: Color,
	loadout: Dictionary
) -> Dictionary:
	# Returns { "handled": Dictionary(slot -> bool), "primary_color": Color, "secondary_color": Color, "default_pose": StringName }
	var handled: Dictionary = {}
	if character == null:
		return {"handled": handled, "primary_color": base_color, "secondary_color": accent_color, "default_pose": &"idle_crossed_arms"}

	var eq: Dictionary = CustomizationCatalog.normalize_loadout(loadout)
	var vars: Dictionary = eq.get("variants", {}) if eq.get("variants") is Dictionary else {}
	var has_canon: bool = CANONICAL_HERO_PALETTES.has(char_id)
	var canon: Dictionary = CANONICAL_HERO_PALETTES.get(char_id, {})

	# 1. Resolve Base Skin Primary, Shadow, Secondary & Planche 06 Skin Mode
	var eff_primary: Color = canon["primary"] as Color if has_canon else base_color
	var eff_shadow: Color = canon["shadow"] as Color if has_canon else _compute_rich_shadow_tint(base_color)
	var eff_secondary: Color = accent_color
	var custom_enabled: bool = bool(eq.get("custom_color_enabled", false))
	if custom_enabled:
		eff_primary = CustomizationCatalog._parse_color(eq.get("custom_color", eff_primary), eff_primary)
		eff_secondary = CustomizationCatalog._parse_color(eq.get("custom_accent", eff_secondary), eff_secondary)
		eff_shadow = _compute_rich_shadow_tint(eff_primary)

	var skin_id: String = str(eq.get("body_skin", "SKIN_VELVET_CLASSIC_001"))
	var skin_item: Dictionary = CustomizationCatalog.get_item(skin_id)
	var skin_mode: int = 0
	var skin_rough: float = 0.48
	if not skin_item.is_empty():
		skin_mode = clampi(int(skin_item.get("skin_mode", 0)), 0, 8)
		if skin_mode != 0:
			var sv: Dictionary = CustomizationCatalog.get_variant(skin_item, str(vars.get("body_skin", "")))
			if not custom_enabled:
				eff_primary = sv.get("color", eff_primary)
				eff_shadow = _compute_rich_shadow_tint(eff_primary)
			eff_secondary = sv.get("color2", eff_secondary)
		if float(skin_item.get("skin_metallic", 0.0)) > 0.35:
			skin_rough = 0.38

	character.set_skin_palette(eff_primary, eff_shadow, skin_rough)
	character.set_skin_finish(skin_mode, eff_secondary)

	var brow_col: Color = canon["brow"] as Color if has_canon else Color("18181A")
	var mood: StringName = canon["mood"] as StringName if has_canon else (&"determined" if char_id in ["violet", "gris_anthracite", "vert_lime", "noir"] else &"cool")
	character.set_brow_color(brow_col)
	character.set_idle_mood(mood)

	# 2. Clear previous GLB accessories cleanly (keeping FEET sneakers intact)
	character.socket_system.clear_all(true)
	if character.socket_system.get_equipped_item(int(MawaAccessoryData.SocketSlot.FEET)) == null:
		character.equip_accessory(ACC_SNEAKERS_HIGHTOP)

	var d_hair: Dictionary = _resolve_slot(eq, vars, "hair")
	var d_head: Dictionary = _resolve_slot(eq, vars, "head")
	var d_eyes: Dictionary = _resolve_slot(eq, vars, "eyes")
	var d_face: Dictionary = _resolve_slot(eq, vars, "face")
	var d_audio: Dictionary = _resolve_slot(eq, vars, "audio")
	var d_neck: Dictionary = _resolve_slot(eq, vars, "neck")
	var d_lwrist: Dictionary = _resolve_slot(eq, vars, "left_wrist")
	var d_rwrist: Dictionary = _resolve_slot(eq, vars, "right_wrist")
	var d_cape: Dictionary = _resolve_slot(eq, vars, "cape")
	var d_feet: Dictionary = _resolve_slot(eq, vars, "feet")

	var head_mk: String = str(d_head["mesh_key"])
	var eyes_mk: String = str(d_eyes["mesh_key"])
	var face_mk: String = str(d_face["mesh_key"])
	var audio_mk: String = str(d_audio["mesh_key"])
	var neck_mk: String = str(d_neck["mesh_key"])
	var cape_mk: String = str(d_cape["mesh_key"])
	var hair_mk: String = str(d_hair["mesh_key"])
	var lw_mk: String = str(d_lwrist["mesh_key"])
	var rw_mk: String = str(d_rwrist["mesh_key"])
	var feet_mk: String = str(d_feet["mesh_key"])

	# --- HEADWEAR (HEAD_TOP) ---
	var uses_full_hat: bool = false
	if head_mk == "couronne_royale":
		character.equip_accessory(ACC_CROWN_ROYAL)
		if str(d_head["var_id"]) != "gold" and not str(d_head["var_id"]).is_empty():
			character.socket_system.tint_slot_materials(int(MawaAccessoryData.SocketSlot.HEAD_TOP), d_head["c1"] as Color, d_head["c2"] as Color)
		handled["head"] = true
	elif head_mk != "none":
		# Non-GLB hat/helmet (Wizard, Viking, TopHat, Cap, Bucket, Cyber Helmet, etc.)
		uses_full_hat = head_mk not in ["couronne_imperiale", "couronne_glace"]
		handled["head"] = false

	# --- FOREHEAD (Ninja Headband) ---
	if face_mk == "bandeau_ninja":
		character.equip_accessory(ACC_HEADBAND_NINJA)
		var f_vid: String = str(d_face["var_id"])
		# Preserve canonical crimson red #E62E2D + brushed silver for Vert's default look; apply user tint for explicit variants!
		if f_vid == "green" or (f_vid == "classic" and char_id != "vert"):
			character.socket_system.tint_slot_materials(int(MawaAccessoryData.SocketSlot.FOREHEAD), d_face["c1"] as Color, d_face["c2"] as Color)
		handled["face"] = true

	# --- EARS (DJ Headphones) ---
	if audio_mk in ["casque_dj_neon", "casque_noir_orange", "casque_blanc_or", "casque_orange_blanc"]:
		character.equip_accessory(ACC_HEADPHONES_DJ)
		var a_vid: String = str(d_audio["var_id"])
		if not (audio_mk == "casque_dj_neon" and (a_vid == "cyan" or a_vid.is_empty())):
			character.socket_system.tint_slot_materials(int(MawaAccessoryData.SocketSlot.EARS), d_audio["c1"] as Color, d_audio["c2"] as Color)
		handled["audio"] = true

	# --- EYES (Pixel 8-bit & Angular Sunglasses) ---
	if eyes_mk == "lunettes_pixel":
		character.equip_accessory(ACC_GLASSES_PIXEL)
		var e_vid: String = str(d_eyes["var_id"])
		if e_vid != "black" and not e_vid.is_empty():
			character.socket_system.tint_slot_materials(int(MawaAccessoryData.SocketSlot.EYES), d_eyes["c1"] as Color, d_eyes["c2"] as Color)
		handled["eyes"] = true
	elif eyes_mk == "lunettes_noires":
		character.equip_accessory(ACC_GLASSES_ANGULAR)
		var e_vid2: String = str(d_eyes["var_id"])
		if e_vid2 != "black" and not e_vid2.is_empty():
			character.socket_system.tint_slot_materials(int(MawaAccessoryData.SocketSlot.EYES), d_eyes["c1"] as Color, d_eyes["c2"] as Color)
		handled["eyes"] = true

	# --- BACK (Royal Ermine Cape) ---
	if cape_mk == "cape_royale":
		character.equip_accessory(ACC_CAPE_ROYAL)
		var cp_vid: String = str(d_cape["var_id"])
		if cp_vid != "crimson" and cp_vid != "default" and not cp_vid.is_empty():
			character.socket_system.tint_slot_materials(int(MawaAccessoryData.SocketSlot.BACK), d_cape["c1"] as Color, d_cape["c2"] as Color)
		handled["cape"] = true

	# --- NECK & PENDANT (Cuban Gold Chain + Crown / Star Pendant) ---
	if neck_mk in ["chaine_or", "chaine_et_anneaux"]:
		character.equip_accessory(ACC_CHAIN_GOLD)
		character.equip_accessory(ACC_PENDANT_CROWN)
		var n_vid: String = str(d_neck["var_id"])
		if n_vid != "gold" and n_vid != "default" and not n_vid.is_empty():
			character.socket_system.tint_slot_materials(int(MawaAccessoryData.SocketSlot.NECK), d_neck["c1"] as Color, d_neck["c2"] as Color)
			character.socket_system.tint_slot_materials(int(MawaAccessoryData.SocketSlot.NECK_PENDANT), d_neck["c1"] as Color, d_neck["c2"] as Color)
		handled["neck"] = true
	elif neck_mk == "collier_etoile":
		character.equip_accessory(ACC_CHAIN_GOLD)
		character.equip_accessory(ACC_PENDANT_STAR)
		var n_vid2: String = str(d_neck["var_id"])
		if n_vid2 != "gold" and n_vid2 != "emerald" and n_vid2 != "default" and not n_vid2.is_empty():
			character.socket_system.tint_slot_materials(int(MawaAccessoryData.SocketSlot.NECK), d_neck["c1"] as Color, d_neck["c2"] as Color)
			character.socket_system.tint_slot_materials(int(MawaAccessoryData.SocketSlot.NECK_PENDANT), d_neck["c1"] as Color, d_neck["c2"] as Color)
		handled["neck"] = true

	# --- WRISTS (Symmetric Gold Cuffs) ---
	if lw_mk == "bracelets_or" and rw_mk == "bracelets_or":
		character.equip_accessory(ACC_WRISTBAND_GOLD)
		var w_vid: String = str(d_lwrist["var_id"])
		if w_vid != "gold" and w_vid != "default" and not w_vid.is_empty():
			character.socket_system.tint_slot_materials(int(MawaAccessoryData.SocketSlot.WRISTS), d_lwrist["c1"] as Color, d_lwrist["c2"] as Color)
		handled["left_wrist"] = true
		handled["right_wrist"] = true

	# --- HAIR & SPIKES COORDINATION ---
	# Canonical mascot spikes are natively sculpted into MawaBaseBody!
	if hair_mk in ["none", "pics_classique", "cornes_ninja", "boucle_rigolo"] or (hair_mk == "pics_flamme" and char_id == "jaune"):
		handled["hair"] = true
		character.set_spikes(not uses_full_hat, 1.0)
	else:
		# Extended custom hairstyle (Dreadlocks, Spring, Twin Puffs, Mohawk, Bow, Mustache):
		handled["hair"] = false
		var keep_spikes: bool = (hair_mk in ["moustache_baron", "noeud_star"]) and not uses_full_hat
		character.set_spikes(keep_spikes, 1.0)

	# --- FEET (Collector High-Top Sneakers with Zone Recoloring!) ---
	var sn_upper: Color = canon["sneaker_upper"] as Color if has_canon else eff_primary
	var sn_stripe: Color = canon["sneaker_stripe"] as Color if has_canon else Color("FFFFFF")
	var sn_laces: Color = canon["sneaker_laces"] as Color if has_canon else Color("FFFFFF")
	var sn_sole: Color = canon["sneaker_sole"] as Color if has_canon else Color("F5F5F5")
	var sn_metal: float = float(canon["sneaker_stripe_metal"]) if has_canon else 0.0

	if custom_enabled and (feet_mk == "none" or (feet_mk == "sneaker_street" and str(d_feet["var_id"]) == "match")):
		sn_upper = eff_primary
	elif feet_mk != "none" and not (feet_mk == "sneaker_street" and str(d_feet["var_id"]) == "match"):
		sn_upper = d_feet["c1"] as Color
		sn_stripe = d_feet["c2"] as Color
		sn_laces = Color("F5F5F5") if sn_upper.get_luminance() < 0.72 else sn_stripe
		sn_metal = 0.75 if (sn_stripe.r > 0.85 and sn_stripe.g > 0.65 and sn_stripe.b < 0.35) else 0.0
	character.set_sneaker_palette(sn_upper, sn_stripe, sn_laces, sn_sole, sn_metal)
	# Native Pixar Collector Sneakers always handle classic sneakers cleanly (special roller/winged/boot overlays stay optional!)
	handled["feet"] = (feet_mk == "none" or feet_mk == "sneaker_street")

	# External non-GLB eyewear occlusion (e.g. Cyber Visor, Heart, Shutter, Ski, Retro)
	var has_external_eyewear: bool = (eyes_mk != "none" and not bool(handled.get("eyes", false))) or (head_mk == "casque_cyber_integral")
	character.set_external_eyewear_occluding(has_external_eyewear)

	return {
		"handled": handled,
		"primary_color": eff_primary,
		"secondary_color": eff_secondary,
		"default_pose": get_default_pose_for_char(char_id),
	}
