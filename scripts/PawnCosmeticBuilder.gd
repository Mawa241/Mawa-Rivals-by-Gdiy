extends RefCounted
class_name PawnCosmeticBuilder

# ==============================================================================
# MAWA RIVALS — 3D MODULAR COSMETIC & VFX BUILDER (ALL 8 PLANCHES!)
# - Supports external GLB/glTF 3D models automatically via ResourceLoader
#   whenever res://assets/models/accessories/<id>.glb exists!
# - Full sculpted PBR 3D procedural builders for ALL new slots across Planches 1-8:
#   Planche 01: Imperial/Ice Crowns, Straw/Top/Wizard Hats, Cyber Full Helmet,
#               Retro/Ski Eyewear, Ninja/Skull/Respirator/LED Masks, Cat-Ear Audio,
#               Dreadlocks & Twin Puffs Hair
#   Planche 02: Dollar/Bolt/Skull Chains, Spherical Chestplates, Cross-Harnesses,
#               Combat Pauldrons, Streetwear Jacket
#   Planche 03: Boxing Gloves, Armored Gauntlets, Spiked Gloves, Gem Rings,
#               Elemental Fist Auras, Holo Smartwatches, Sport Sweatbands
#               (100% independent Left & Right hand/wrist articulation!)
#   Planche 04: Jetpacks with animated thrusters, Tactical Backpacks, Giant
#               Shuriken, Battle Banners, Imperial Fan/Laurels, Colored Wings
#   Planche 05: Independent Modular Footwear (Street Sneakers, Combat Boots,
#               4-Wheel Arcade Rollers, Legendary Winged & Crowned Sneakers),
#               Knee Pads, Armored Greaves, Striped Socks, Hermes Winged Anklets,
#               Elemental Feet FX
#   Planche 06: Organic Velvet Satin Body Skin PBR Shader + Custom Colors
#   Planche 07: Animated Auras (Combat Flame, Divine Lightning, Mystic Smoke,
#               Orbiting Stars, Neon Halo) with Mobile/PC quality budgeting!
# ==============================================================================

static func try_mount_external_glb(pawn: Pawn3D, parent: Node3D, item: Dictionary, offset: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> bool:
	var mp: String = str(item.get("model_path", ""))
	if mp.is_empty() or not ResourceLoader.exists(mp):
		return false
	var res := load(mp)
	if res is PackedScene:
		var inst := (res as PackedScene).instantiate()
		if inst is Node3D:
			var n3 := inst as Node3D
			n3.position = offset
			n3.scale = scl
			parent.add_child(n3)
			return true
	return false

# ==============================================================================
# PLANCHE 06 — BODY SKIN PBR SHADER & CUSTOM COLOR APPLICATOR
# ==============================================================================
static func apply_body_skin(pawn: Pawn3D, loadout: Dictionary) -> void:
	var eff_primary: Color = pawn.base_color
	var eff_secondary: Color = pawn.accent_color
	if bool(loadout.get("custom_color_enabled", false)):
		eff_primary = CustomizationCatalog._parse_color(loadout.get("custom_color", pawn.base_color), pawn.base_color)
		eff_secondary = CustomizationCatalog._parse_color(loadout.get("custom_accent", pawn.accent_color), pawn.accent_color)

	var skin_id: String = str(loadout.get("body_skin", "SKIN_VELVET_CLASSIC_001"))
	var skin_item := CustomizationCatalog.get_item(skin_id)
	var vars: Dictionary = loadout.get("variants", {}) if loadout.get("variants") is Dictionary else {}
	var var_id: String = str(vars.get("body_skin", ""))

	var mode: int = 0
	var metal: float = 0.0
	var emit: float = 0.0
	var pscale: float = 6.5

	if not skin_item.is_empty():
		mode = int(skin_item.get("skin_mode", 0))
		metal = float(skin_item.get("skin_metallic", 0.0))
		emit = float(skin_item.get("skin_emission", 0.0))
		pscale = float(skin_item.get("pattern_scale", 6.5))
		if mode != 0:
			var v := CustomizationCatalog.get_variant(skin_item, var_id)
			if not bool(loadout.get("custom_color_enabled", false)):
				eff_primary = v.get("color", eff_primary)
			eff_secondary = v.get("color2", eff_secondary)

	for m_idx in range(3):
		var mat: Material = pawn._body_mat if m_idx == 0 else (pawn._limb_mat if m_idx == 1 else pawn._leg_mat)
		if mat is ShaderMaterial:
			var sm := mat as ShaderMaterial
			var col_adj := eff_primary if m_idx == 0 else eff_primary.darkened(0.02 if m_idx == 1 else 0.03)
			sm.set_shader_parameter("albedo_color", col_adj)
			sm.set_shader_parameter("secondary_color", eff_secondary)
			sm.set_shader_parameter("skin_mode", mode)
			sm.set_shader_parameter("skin_metallic", metal)
			sm.set_shader_parameter("skin_emission", emit)
			sm.set_shader_parameter("pattern_scale_skin", pscale)

	if pawn._stealth_mat != null:
		pawn._stealth_mat.albedo_color = Color(eff_primary.r, eff_primary.g, eff_primary.b, 0.42)
	if pawn._ring_mat != null:
		pawn._ring_mat.albedo_color = eff_secondary
		pawn._ring_mat.emission = eff_secondary

# ==============================================================================
# PLANCHE 01 — EXTENDED HEAD, FACE, EYES, AUDIO, HAIR BUILDERS
# ==============================================================================
static func build_extended_head(pawn: Pawn3D, item: Dictionary, c1: Color, c2: Color) -> bool:
	var mkey: String = str(item.get("mesh_key", ""))
	var anchor := CustomizationCatalog.get_anchor_profile(pawn.char_id)
	var hy_off: float = float(anchor.get("head_y_off", 0.0))
	var hscl: float = float(anchor.get("head_scale", 1.0))
	if try_mount_external_glb(pawn, pawn._cosmetic_root, item, Vector3(0, Pawn3D.BODY_CENTER_Y + pawn._orb_ry() + hy_off, 0), Vector3.ONE * hscl):
		return true

	var top_y: float = Pawn3D.BODY_CENTER_Y + pawn._orb_ry() + hy_off
	match mkey:
		"couronne_imperiale":
			var cr := Node3D.new()
			cr.position = Vector3(0, top_y - 0.062, 0.0)
			cr.scale = Vector3.ONE * hscl
			pawn._cosmetic_root.add_child(cr)
			pawn._crown_root = cr
			var gold_m := pawn._make_accessory_mat(c1, 4, 145.0, 0.08, 0.24, 0.90, 0.08)
			var vel_m := pawn._make_accessory_mat(c2, 0, 125.0, 0.09, 0.86, 0.0)
			var crown_band := pawn._build_royal_crown_band(0.215, 0.265, 0.10, 6, 0.115, 0.025)
			pawn._add_mesh(cr, crown_band, gold_m, Vector3.ZERO)
			var dome := SphereMesh.new()
			dome.radius = 0.215
			dome.height = 0.28
			pawn._add_mesh(cr, dome, vel_m, Vector3(0, 0.135, 0))
			for ang_deg in [0.0, 90.0]:
				var arch := TorusMesh.new()
				arch.inner_radius = 0.205
				arch.outer_radius = 0.236
				pawn._add_mesh(cr, arch, gold_m, Vector3(0, 0.12, 0), Vector3(90, ang_deg, 0), Vector3(1.0, 1.0, 0.55))
			var orb := SphereMesh.new()
			orb.radius = 0.044
			orb.height = 0.088
			pawn._add_mesh(cr, orb, gold_m, Vector3(0, 0.305, 0))
			return true

		"couronne_glace":
			var cr := Node3D.new()
			cr.position = Vector3(0, top_y - 0.056, 0.0)
			cr.scale = Vector3.ONE * hscl
			pawn._cosmetic_root.add_child(cr)
			pawn._crown_root = cr
			var ice_m := pawn._make_mat(c1, 0.12, 0.22, 0.85, c1)
			var tip_m := pawn._make_mat(c2, 0.10, 0.18, 1.15, c2)
			var band := TorusMesh.new()
			band.inner_radius = 0.185
			band.outer_radius = 0.225
			pawn._add_mesh(cr, band, ice_m, Vector3(0, 0.015, 0), Vector3.ZERO, Vector3(1.0, 0.9, 1.0))
			for idx in range(5):
				var ang := float(idx) * TAU / 5.0
				var spire_h := 0.24 if idx == 0 else 0.17
				var pm := PrismMesh.new()
				pm.size = Vector3(0.075, spire_h, 0.052)
				pawn._add_mesh(cr, pm, tip_m if idx == 0 else ice_m, Vector3(sin(ang) * 0.205, spire_h * 0.5 + 0.02, cos(ang) * 0.205), Vector3(10, rad_to_deg(ang), 0))
			return true

		"chapeau_paille":
			var hr := Node3D.new()
			hr.position = Vector3(0, top_y - 0.078, -0.01)
			hr.rotation_degrees = Vector3(-8, 0, 0)
			hr.scale = Vector3.ONE * hscl
			pawn._cosmetic_root.add_child(hr)
			var straw_m := pawn._make_accessory_mat(c1, 0, 150.0, 0.11, 0.84, 0.0)
			var rib_m := pawn._make_accessory_mat(c2, 0, 120.0, 0.07, 0.78, 0.0)
			var brim := CylinderMesh.new()
			brim.top_radius = 0.48
			brim.bottom_radius = 0.52
			brim.height = 0.042
			brim.radial_segments = 28
			pawn._add_mesh(hr, brim, straw_m, Vector3(0, 0.0, 0))
			var dome := SphereMesh.new()
			dome.radius = 0.31
			dome.height = 0.34
			pawn._add_mesh(hr, dome, straw_m, Vector3(0, 0.075, 0))
			var band := TorusMesh.new()
			band.inner_radius = 0.275
			band.outer_radius = 0.325
			pawn._add_mesh(hr, band, rib_m, Vector3(0, 0.036, 0), Vector3.ZERO, Vector3(1.0, 0.95, 1.0))
			return true

		"haut_de_forme":
			var hr := Node3D.new()
			hr.position = Vector3(0, top_y - 0.072, -0.01)
			hr.rotation_degrees = Vector3(-6, 0, 5)
			hr.scale = Vector3.ONE * hscl
			pawn._cosmetic_root.add_child(hr)
			var felt_m := pawn._make_accessory_mat(c1, 0, 130.0, 0.08, 0.86, 0.0)
			var rib_m := pawn._make_accessory_mat(c2, 2, 110.0, 0.05, 0.46, 0.25)
			var brim := CylinderMesh.new()
			brim.top_radius = 0.41
			brim.bottom_radius = 0.43
			brim.height = 0.038
			pawn._add_mesh(hr, brim, felt_m, Vector3(0, 0, 0))
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.285
			cyl.bottom_radius = 0.255
			cyl.height = 0.34
			pawn._add_mesh(hr, cyl, felt_m, Vector3(0, 0.175, 0))
			var band := CylinderMesh.new()
			band.top_radius = 0.268
			band.bottom_radius = 0.264
			band.height = 0.07
			pawn._add_mesh(hr, band, rib_m, Vector3(0, 0.05, 0))
			return true

		"chapeau_magicien":
			var hr := Node3D.new()
			hr.position = Vector3(0, top_y - 0.075, -0.01)
			hr.rotation_degrees = Vector3(-10, 0, -6)
			hr.scale = Vector3.ONE * hscl
			pawn._cosmetic_root.add_child(hr)
			var cloth_m := pawn._make_accessory_mat(c1, 0, 125.0, 0.09, 0.84, 0.0)
			var star_m := pawn._make_mat(c2, 0.16, 0.35, 0.85, c2)
			var brim := CylinderMesh.new()
			brim.top_radius = 0.47
			brim.bottom_radius = 0.50
			brim.height = 0.038
			pawn._add_mesh(hr, brim, cloth_m, Vector3(0, 0, 0))
			var cone_pts := PackedVector3Array([
				Vector3(0, 0.0, 0),
				Vector3(0, 0.18, -0.02),
				Vector3(0.05, 0.36, -0.07),
				Vector3(0.14, 0.48, -0.14),
			])
			var cone_rads := PackedFloat32Array([0.285, 0.19, 0.095, 0.016])
			pawn._add_mesh(hr, pawn._build_tube_mesh(cone_pts, cone_rads, 18, true), cloth_m, Vector3.ZERO)
			var band := TorusMesh.new()
			band.inner_radius = 0.255
			band.outer_radius = 0.302
			pawn._add_mesh(hr, band, star_m, Vector3(0, 0.04, 0), Vector3.ZERO, Vector3(1.0, 0.8, 1.0))
			var st_m := pawn._build_star_mesh(0.055, 0.025, 0.014)
			pawn._add_mesh(hr, st_m, star_m, Vector3(0, 0.16, 0.205), Vector3(-18, 0, 0))
			return true

		"casque_cyber_integral":
			var hr := Node3D.new()
			hr.position = Vector3(0, Pawn3D.BODY_CENTER_Y + 0.04, 0.0)
			hr.scale = Vector3.ONE * hscl
			pawn._cosmetic_root.add_child(hr)
			var shell_m := pawn._make_accessory_mat(c1, 4, 130.0, 0.05, 0.28, 0.82)
			var led_m := pawn._make_mat(c2, 0.10, 0.20, 1.55, c2)
			var dome := SphereMesh.new()
			dome.radius = 0.402
			dome.height = 0.72
			pawn._add_mesh(hr, dome, shell_m, Vector3(0, 0.04, -0.01), Vector3.ZERO, Vector3(1.04, 1.0, 1.02))
			var visor := CapsuleMesh.new()
			visor.radius = 0.125
			visor.height = 0.42
			pawn._add_mesh(hr, visor, led_m, Vector3(0, 0.06, 0.345), Vector3(0, 0, 90), Vector3(1.0, 1.0, 0.56))
			var crest := BoxMesh.new()
			crest.size = Vector3(0.065, 0.14, 0.44)
			pawn._add_mesh(hr, crest, led_m, Vector3(0, 0.37, -0.02))
			return true
	return false

static func build_extended_eyes(pawn: Pawn3D, item: Dictionary, c1: Color, c2: Color) -> bool:
	var mkey: String = str(item.get("mesh_key", ""))
	if try_mount_external_glb(pawn, pawn._cosmetic_root, item, Vector3(0, Pawn3D.BODY_CENTER_Y + 0.070, pawn._orb_rz() + 0.018)):
		return true
	match mkey:
		"lunettes_retro":
			pawn._glasses_root = Node3D.new()
			pawn._glasses_root.position = Vector3(0, Pawn3D.BODY_CENTER_Y + 0.070, pawn._orb_rz() + 0.018)
			pawn._cosmetic_root.add_child(pawn._glasses_root)
			var frame_m := pawn._make_accessory_mat(c1, 4, 140.0, 0.05, 0.24, 0.88)
			var lens_m := pawn._make_mat(c2, 0.10, 0.22)
			var bridge := CapsuleMesh.new()
			bridge.radius = 0.012
			bridge.height = 0.11
			pawn._add_mesh(pawn._glasses_root, bridge, frame_m, Vector3(0, 0.018, 0.012), Vector3(0, 0, 90))
			var ring := TorusMesh.new()
			ring.inner_radius = 0.072
			ring.outer_radius = 0.092
			var disc := CylinderMesh.new()
			disc.top_radius = 0.076
			disc.bottom_radius = 0.076
			disc.height = 0.020
			for side in [-1.0, 1.0]:
				var sf: float = float(side)
				pawn._add_mesh(pawn._glasses_root, ring, frame_m, Vector3(sf * 0.128, 0.0, -0.004), Vector3(90, sf * 14, 0))
				pawn._add_mesh(pawn._glasses_root, disc, lens_m, Vector3(sf * 0.128, 0.0, -0.004), Vector3(90, sf * 14, 0))
			return true

		"masque_ski":
			pawn._glasses_root = Node3D.new()
			pawn._glasses_root.position = Vector3(0, Pawn3D.BODY_CENTER_Y + 0.072, pawn._orb_rz() + 0.012)
			pawn._cosmetic_root.add_child(pawn._glasses_root)
			var frame_m := pawn._make_accessory_mat(c2, 2, 110.0, 0.06, 0.46, 0.10)
			var lens_m := pawn._make_mat(c1, 0.08, 0.55, 0.65, c1)
			var strap := TorusMesh.new()
			strap.inner_radius = 0.365
			strap.outer_radius = 0.405
			pawn._add_mesh(pawn._glasses_root, strap, frame_m, Vector3(0, 0, -pawn._orb_rz() - 0.012), Vector3.ZERO, Vector3(1.0, 1.5, 1.0))
			var box_f := CapsuleMesh.new()
			box_f.radius = 0.108
			box_f.height = 0.39
			pawn._add_mesh(pawn._glasses_root, box_f, frame_m, Vector3(0, 0, -0.008), Vector3(0, 0, 90), Vector3(1.0, 1.0, 0.62))
			var box_l := CapsuleMesh.new()
			box_l.radius = 0.088
			box_l.height = 0.35
			pawn._add_mesh(pawn._glasses_root, box_l, lens_m, Vector3(0, 0, 0.016), Vector3(0, 0, 90), Vector3(1.0, 1.0, 0.52))
			return true
	return false

static func build_face_slot(pawn: Pawn3D, item: Dictionary, c1: Color, c2: Color) -> void:
	if item.is_empty():
		return
	var mkey: String = str(item.get("mesh_key", ""))
	if try_mount_external_glb(pawn, pawn._cosmetic_root, item, Vector3(0, Pawn3D.BODY_CENTER_Y, 0)):
		return
	match mkey:
		"masque_ninja":
			# Lower-face fitted ninja cowl hugging the spherical cheeks without blocking eyes!
			var cloth_m := pawn._make_accessory_mat(c1, 0, 140.0, 0.09, 0.86, 0.0)
			var trim_m := pawn._make_accessory_mat(c2, 0, 125.0, 0.07, 0.72, 0.0)
			var cowl := CylinderMesh.new()
			cowl.top_radius = pawn._orb_rx() + 0.006
			cowl.bottom_radius = pawn._orb_rx() - 0.022
			cowl.height = 0.21
			cowl.radial_segments = 28
			pawn._add_mesh(pawn._cosmetic_root, cowl, cloth_m, Vector3(0, Pawn3D.BODY_CENTER_Y - 0.088, 0.015), Vector3(6, 0, 0), Vector3(1.0, 1.0, 1.02))
			var band := TorusMesh.new()
			band.inner_radius = pawn._orb_rx() - 0.018
			band.outer_radius = pawn._orb_rx() + 0.016
			pawn._add_mesh(pawn._cosmetic_root, band, trim_m, Vector3(0, Pawn3D.BODY_CENTER_Y + 0.010, 0.018), Vector3(6, 0, 0), Vector3(1.0, 0.65, 1.02))

		"masque_crane":
			var bone_m := pawn._make_accessory_mat(c1, 2, 110.0, 0.06, 0.55, 0.05)
			var dark_m := pawn._make_mat(c2, 0.45, 0.05)
			var jaw := SphereMesh.new()
			jaw.radius = 0.205
			jaw.height = 0.23
			pawn._add_mesh(pawn._cosmetic_root, jaw, bone_m, Vector3(0, Pawn3D.BODY_CENTER_Y - 0.092, pawn._orb_rz() - 0.04), Vector3.ZERO, Vector3(1.18, 0.88, 0.52))
			var tooth := BoxMesh.new()
			tooth.size = Vector3(0.026, 0.062, 0.024)
			for tx in [-0.088, -0.044, 0.0, 0.044, 0.088]:
				pawn._add_mesh(pawn._cosmetic_root, tooth, dark_m, Vector3(tx, Pawn3D.BODY_CENTER_Y - 0.105, pawn._orb_rz() + 0.055), Vector3.ZERO, Vector3.ONE, false)

		"respirateur_cyber":
			var steel_m := pawn._make_accessory_mat(c1, 4, 130.0, 0.07, 0.34, 0.82)
			var led_m := pawn._make_mat(c2, 0.12, 0.15, 1.45, c2)
			var resp := Node3D.new()
			resp.position = Vector3(0, Pawn3D.BODY_CENTER_Y - 0.095, pawn._orb_rz() + 0.012)
			pawn._cosmetic_root.add_child(resp)
			var center_b := CylinderMesh.new()
			center_b.top_radius = 0.092
			center_b.bottom_radius = 0.105
			center_b.height = 0.085
			pawn._add_mesh(resp, center_b, steel_m, Vector3.ZERO, Vector3(90, 0, 0))
			var filter_c := CylinderMesh.new()
			filter_c.top_radius = 0.058
			filter_c.bottom_radius = 0.064
			filter_c.height = 0.078
			var led_ring := TorusMesh.new()
			led_ring.inner_radius = 0.040
			led_ring.outer_radius = 0.056
			for side in [-1.0, 1.0]:
				var sf: float = float(side)
				pawn._add_mesh(resp, filter_c, steel_m, Vector3(sf * 0.118, -0.01, -0.018), Vector3(90, -sf * 28, 0))
				pawn._add_mesh(resp, led_ring, led_m, Vector3(sf * 0.132, -0.01, 0.018), Vector3(90, -sf * 28, 0), Vector3.ONE, false)

		"masque_led":
			var bg_m := pawn._make_mat(c1, 0.20, 0.25)
			var led_m := pawn._make_mat(c2, 0.10, 0.12, 1.85, c2)
			var shield := SphereMesh.new()
			shield.radius = 0.23
			shield.height = 0.24
			pawn._add_mesh(pawn._cosmetic_root, shield, bg_m, Vector3(0, Pawn3D.BODY_CENTER_Y - 0.085, pawn._orb_rz() - 0.048), Vector3.ZERO, Vector3(1.16, 0.86, 0.45))
			var smile_led := pawn._build_curved_arc_tube(0.145, -0.085, 0.045, 0.012, 14, 0.036)
			pawn._add_mesh(pawn._cosmetic_root, smile_led, led_m, Vector3(0, Pawn3D.BODY_CENTER_Y, 0), Vector3.ZERO, Vector3.ONE, false)

		"decal_visage":
			var dec_m := pawn._make_mat(c1, 0.18, 0.25, 0.65, c1)
			var st := pawn._build_star_mesh(0.044, 0.020, 0.010)
			pawn._add_mesh(pawn._cosmetic_root, st, dec_m, Vector3(0.205, Pawn3D.BODY_CENTER_Y - 0.028, pawn._orb_z_at(0.205, -0.028) + 0.014), Vector3(0, 32, -12), Vector3.ONE, false)

static func build_extended_audio(pawn: Pawn3D, item: Dictionary, c1: Color, c2: Color, has_full_hat: bool) -> bool:
	var mkey: String = str(item.get("mesh_key", ""))
	if mkey != "casque_chat_neon":
		return false
	var band_m := pawn._make_accessory_mat(c1, 2, 120.0, 0.06, 0.48, 0.12)
	var led_m := pawn._make_mat(c2, 0.12, 0.14, 1.55, c2)
	var hp := Node3D.new()
	hp.position = Vector3(0, Pawn3D.BODY_CENTER_Y + 0.014, -0.018)
	pawn._cosmetic_root.add_child(hp)
	var arch_r: float = (pawn._orb_rx() + 0.040) if has_full_hat else (pawn._orb_rx() + 0.020)
	var arch_pts := PackedVector3Array()
	var arch_rads := PackedFloat32Array()
	for i in range(25):
		var t := float(i) / 24.0
		var ang := lerpf(-1.46, 1.46, t)
		arch_pts.append(Vector3(sin(ang) * arch_r, cos(ang) * (arch_r * 0.95), 0.0))
		arch_rads.append(lerpf(0.025, 0.035, sin(t * PI)))
	pawn._add_mesh(hp, pawn._build_tube_mesh(arch_pts, arch_rads, 12, false), band_m, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 1.0, 1.32))
	var cup := SphereMesh.new()
	cup.radius = 0.128
	cup.height = 0.256
	var ring := TorusMesh.new()
	ring.inner_radius = 0.074
	ring.outer_radius = 0.098
	var ear_outer := PrismMesh.new()
	ear_outer.size = Vector3(0.13, 0.15, 0.055)
	var ear_inner := PrismMesh.new()
	ear_inner.size = Vector3(0.082, 0.095, 0.062)
	for side in [-1.0, 1.0]:
		var sf: float = float(side)
		pawn._add_mesh(hp, cup, band_m, Vector3(sf * (pawn._orb_rx() + 0.026), 0.01, 0), Vector3.ZERO, Vector3(0.46, 1.0, 1.0))
		pawn._add_mesh(hp, ring, led_m, Vector3(sf * (pawn._orb_rx() + 0.068), 0.01, 0), Vector3(0, 0, 90), Vector3.ONE, false)
		# Glowing Cat Ears mounted on top of the headband!
		pawn._add_mesh(hp, ear_outer, band_m, Vector3(sf * 0.195, arch_r * 0.92 + 0.04, 0.0), Vector3(0, 0, -sf * 24))
		pawn._add_mesh(hp, ear_inner, led_m, Vector3(sf * 0.195, arch_r * 0.92 + 0.035, 0.008), Vector3(0, 0, -sf * 24), Vector3.ONE, false)
	return true

static func build_extended_hair(pawn: Pawn3D, item: Dictionary, c1: Color, c2: Color, has_full_hat: bool) -> bool:
	var mkey: String = str(item.get("mesh_key", ""))
	var top_y: float = Pawn3D.BODY_CENTER_Y + pawn._orb_ry()
	match mkey:
		"cornes_ninja":
			# Signature twin sculpted organic ninja ears/horns matching Planches 1-8 (uses body velvet shader!)
			var tr := Node3D.new()
			tr.position = Vector3(0, top_y - 0.055, -0.01)
			if has_full_hat:
				tr.scale = Vector3(0.70, 0.55, 0.70)
			pawn._cosmetic_root.add_child(tr)
			pawn._tuft_root = tr
			for side in [-1.0, 1.0]:
				var sf: float = float(side)
				var pts := PackedVector3Array([
					Vector3(sf * 0.145, -0.020, 0.015),
					Vector3(sf * 0.215, 0.068, 0.005),
					Vector3(sf * 0.275, 0.155, -0.012),
				])
				var rads := PackedFloat32Array([0.058, 0.044, 0.022])
				pawn._add_mesh(tr, pawn._build_tube_mesh(pts, rads, 14, true), pawn._body_mat, Vector3.ZERO)
			return true

		"dreadlocks":
			var tr := Node3D.new()
			tr.position = Vector3(0, top_y - 0.05, 0.0)
			if has_full_hat:
				tr.scale = Vector3(0.75, 0.55, 0.75)
			pawn._cosmetic_root.add_child(tr)
			pawn._tuft_root = tr
			var dm := pawn._make_accessory_mat(c1, 0, 130.0, 0.10, 0.84, 0.0)
			var bead_m := pawn._make_accessory_mat(c2, 4, 130.0, 0.06, 0.28, 0.85)
			for i in range(7):
				var ang := lerpf(-2.1, 2.1, float(i) / 6.0)
				var sx := sin(ang) * 0.14
				var sz := cos(ang) * 0.08 - 0.02
				var pts := PackedVector3Array([
					Vector3(sx * 0.4, -0.02, sz * 0.4),
					Vector3(sx * 1.15, 0.08, sz * 1.15),
					Vector3(sx * 1.65, 0.02, sz * 1.55 - 0.06),
				])
				pawn._add_mesh(tr, pawn._build_tube_mesh(pts, PackedFloat32Array([0.044, 0.038, 0.028]), 10, true), dm, Vector3.ZERO)
				var bd := TorusMesh.new()
				bd.inner_radius = 0.026
				bd.outer_radius = 0.042
				pawn._add_mesh(tr, bd, bead_m, pts[1], Vector3(30, rad_to_deg(ang), 0), Vector3.ONE, false)
			return true

		"couettes_star":
			var tr := Node3D.new()
			tr.position = Vector3(0, top_y - 0.04, -0.02)
			pawn._cosmetic_root.add_child(tr)
			pawn._tuft_root = tr
			var hm := pawn._make_velvet_mat(c1, 0.56, 0.24, 0.22, 0.02, 1)
			var tie_m := pawn._make_accessory_mat(c2, 4, 140.0, 0.06, 0.26, 0.88)
			var puff := SphereMesh.new()
			puff.radius = 0.145
			puff.height = 0.28
			var tie := TorusMesh.new()
			tie.inner_radius = 0.055
			tie.outer_radius = 0.085
			for side in [-1.0, 1.0]:
				var sf: float = float(side)
				pawn._add_mesh(tr, tie, tie_m, Vector3(sf * 0.25, 0.02, 0.0), Vector3(0, 0, sf * 48))
				pawn._add_mesh(tr, puff, hm, Vector3(sf * 0.34, 0.09, -0.02), Vector3.ZERO, Vector3(1.0, 1.05, 0.96))
			return true
	return false

# ==============================================================================
# PLANCHE 02 — EXTENDED NECK & CHEST (ARMOR, HARNESS, PAULDRONS, JACKET)
# ==============================================================================
static func build_extended_neck(pawn: Pawn3D, item: Dictionary, c1: Color, c2: Color) -> bool:
	var mkey: String = str(item.get("mesh_key", ""))
	if mkey not in ["chaine_dollar", "chaine_eclair", "collier_perles"]:
		return false
	var chain_m: Material = pawn._make_accessory_mat(c1, 4, 140.0, 0.07, 0.26, 0.88, 0.08)
	if mkey == "chaine_eclair":
		chain_m = pawn._make_mat(c1, 0.14, 0.22, 1.35, c1)
	var pend_m: Material = pawn._make_accessory_mat(c2, 4, 140.0, 0.06, 0.24, 0.90, 0.12)
	if mkey == "chaine_eclair":
		pend_m = pawn._make_mat(c2, 0.12, 0.18, 1.65, c2)

	var link_count := 44 if mkey != "collier_perles" else 28
	var link_mesh: Mesh
	if mkey == "collier_perles":
		var sp := SphereMesh.new()
		sp.radius = 0.028
		sp.height = 0.056
		link_mesh = sp
	else:
		var tm := TorusMesh.new()
		tm.inner_radius = 0.011
		tm.outer_radius = 0.026
		tm.rings = 14
		link_mesh = tm

	for li in range(link_count):
		var ang := float(li) * TAU / float(link_count)
		var front_f := maxf(0.0, cos(ang))
		var back_f := maxf(0.0, -cos(ang))
		var front_dip := pow(maxf(0.0, (front_f - 0.18) / 0.82), 1.60)
		# Rest strictly ABOVE the arms around the upper neck/shoulders, dipping onto upper front chest!
		var y := Pawn3D.BODY_CENTER_Y + 0.118 + 0.014 * back_f - 0.296 * front_dip
		var dy := clampf((y - Pawn3D.BODY_CENTER_Y) / pawn._orb_ry(), -0.96, 0.96)
		var horiz_r := sqrt(maxf(0.08, 1.0 - dy * dy)) * pawn._orb_rx() + 0.016
		var lp := Vector3(sin(ang) * horiz_r, y, cos(ang) * horiz_r)
		var yaw_d := rad_to_deg(ang)
		var twist := 18.0 if (li % 2 == 0) else 76.0
		pawn._add_mesh(pawn._cosmetic_root, link_mesh, chain_m, lp, Vector3(twist, yaw_d, 16.0), Vector3.ONE, false)

	var pend_y := Pawn3D.BODY_CENTER_Y - 0.186
	var pr := Node3D.new()
	pr.position = Vector3(0, pend_y, pawn._orb_z_at(0.0, pend_y - Pawn3D.BODY_CENTER_Y) + 0.026)
	pr.rotation_degrees = Vector3(34, 0, 0)
	pawn._cosmetic_root.add_child(pr)

	if mkey == "chaine_dollar":
		# Sculpted 3D '$' bling medallion!
		var bar := CapsuleMesh.new()
		bar.radius = 0.012
		bar.height = 0.135
		pawn._add_mesh(pr, bar, pend_m, Vector3.ZERO)
		var s_pts := PackedVector3Array([
			Vector3(0.036, 0.038, 0.008), Vector3(-0.028, 0.044, 0.008), Vector3(-0.036, 0.016, 0.008),
			Vector3(0.036, -0.014, 0.008), Vector3(0.028, -0.044, 0.008), Vector3(-0.038, -0.038, 0.008),
		])
		pawn._add_mesh(pr, pawn._build_tube_mesh(s_pts, PackedFloat32Array([0.015, 0.016, 0.016, 0.016, 0.016, 0.015]), 8, true), pend_m, Vector3.ZERO)
	elif mkey == "chaine_eclair":
		var b_pts := PackedVector3Array([
			Vector3(0.025, 0.065, 0), Vector3(-0.022, 0.008, 0), Vector3(0.018, 0.002, 0), Vector3(-0.028, -0.068, 0)
		])
		pawn._add_mesh(pr, pawn._build_tube_mesh(b_pts, PackedFloat32Array([0.016, 0.020, 0.018, 0.008]), 8, true), pend_m, Vector3.ZERO)
	else:
		# Skull medallion!
		var sk := SphereMesh.new()
		sk.radius = 0.048
		sk.height = 0.095
		pawn._add_mesh(pr, sk, pend_m, Vector3(0, 0.01, 0), Vector3.ZERO, Vector3(1.0, 1.0, 0.65))
		var jaw := BoxMesh.new()
		jaw.size = Vector3(0.056, 0.036, 0.042)
		pawn._add_mesh(pr, jaw, pend_m, Vector3(0, -0.036, 0.004))
	return true

static func build_chest_slot(pawn: Pawn3D, item: Dictionary, c1: Color, c2: Color) -> void:
	if item.is_empty():
		return
	var mkey: String = str(item.get("mesh_key", ""))
	if try_mount_external_glb(pawn, pawn._cosmetic_root, item, Vector3(0, Pawn3D.BODY_CENTER_Y - 0.14, 0)):
		return
	var anchor := CustomizationCatalog.get_anchor_profile(pawn.char_id)
	var cscl: float = float(anchor.get("chest_scale", 1.0))

	match mkey:
		"plastron_cyber":
			# Spherical-hugging compact torso armor (preserves spherical mascot silhouette!)
			var arm_m := pawn._make_accessory_mat(c1, 4, 130.0, 0.06, 0.30, 0.78)
			var core_m := pawn._make_mat(c2, 0.12, 0.25, 1.35, c2)
			var belt_m := pawn._make_accessory_mat(c1.darkened(0.45), 2, 115.0, 0.07, 0.50, 0.25)
			var cr := Node3D.new()
			cr.position = Vector3(0, Pawn3D.BODY_CENTER_Y - 0.165, 0)
			cr.scale = Vector3.ONE * cscl
			pawn._cosmetic_root.add_child(cr)

			# Lower spherical armor cuirass wrap
			var wrap := CylinderMesh.new()
			wrap.top_radius = pawn._orb_rx() * 0.96
			wrap.bottom_radius = pawn._orb_rx() * 0.80
			wrap.height = 0.205
			wrap.radial_segments = 28
			pawn._add_mesh(cr, wrap, arm_m, Vector3.ZERO)
			var belt := TorusMesh.new()
			belt.inner_radius = pawn._orb_rx() * 0.76
			belt.outer_radius = pawn._orb_rx() * 0.86
			pawn._add_mesh(cr, belt, belt_m, Vector3(0, -0.088, 0), Vector3.ZERO, Vector3(1.0, 0.95, 1.0))
			# Glowing chest core emblem
			var core := CylinderMesh.new()
			core.top_radius = 0.062
			core.bottom_radius = 0.062
			core.height = 0.032
			pawn._add_mesh(cr, core, core_m, Vector3(0, 0.015, pawn._orb_rz() * 0.93), Vector3(90, 0, 0))
			# Compact armored shoulder caps
			var cap := SphereMesh.new()
			cap.radius = 0.105
			cap.height = 0.14
			for side in [-1.0, 1.0]:
				var sf: float = float(side)
				pawn._add_mesh(cr, cap, arm_m, Vector3(sf * 0.365, 0.14, 0.01), Vector3(0, 0, -sf * 28), Vector3(1.12, 0.78, 1.04))
				pawn._add_mesh(cr, core, core_m, Vector3(sf * 0.395, 0.15, 0.03), Vector3(0, 0, -sf * 62), Vector3(0.45, 0.45, 0.45), false)

		"harnais_croise":
			var strap_m := pawn._make_accessory_mat(c1, 2, 120.0, 0.08, 0.62, 0.08)
			var buck_m := pawn._make_accessory_mat(c2, 4, 140.0, 0.06, 0.24, 0.88)
			for side in [-1.0, 1.0]:
				var sf: float = float(side)
				var pts := PackedVector3Array()
				var rads := PackedFloat32Array()
				for i in range(17):
					var t := lerpf(-0.92, 0.92, float(i) / 16.0)
					var ang := t * PI * 0.95
					var y := Pawn3D.BODY_CENTER_Y - 0.15 + sin(t * PI * 0.5) * 0.13 * sf
					var dy := clampf((y - Pawn3D.BODY_CENTER_Y) / pawn._orb_ry(), -0.94, 0.94)
					var rr := sqrt(maxf(0.08, 1.0 - dy * dy)) * pawn._orb_rx() + 0.014
					pts.append(Vector3(sin(ang) * rr, y, cos(ang) * rr))
					rads.append(0.024)
				pawn._add_mesh(pawn._cosmetic_root, pawn._build_tube_mesh(pts, rads, 8, false), strap_m, Vector3.ZERO)
			var buckle := TorusMesh.new()
			buckle.inner_radius = 0.032
			buckle.outer_radius = 0.056
			var by := Pawn3D.BODY_CENTER_Y - 0.165
			pawn._add_mesh(pawn._cosmetic_root, buckle, buck_m, Vector3(0, by, pawn._orb_z_at(0, by - Pawn3D.BODY_CENTER_Y) + 0.022), Vector3(90, 0, 0))

		"epaulieres_combat":
			var met_m := pawn._make_accessory_mat(c1, 4, 135.0, 0.07, 0.28, 0.86)
			var acc_m := pawn._make_mat(c2, 0.16, 0.30, 0.65, c2)
			var shell := SphereMesh.new()
			shell.radius = 0.125
			shell.height = 0.17
			var spike := PrismMesh.new()
			spike.size = Vector3(0.048, 0.11, 0.048)
			for side in [-1.0, 1.0]:
				var sf: float = float(side)
				var pr := Node3D.new()
				pr.position = Vector3(sf * 0.375, Pawn3D.BODY_CENTER_Y + 0.015, 0.01)
				pr.rotation_degrees = Vector3(0, 0, -sf * 28)
				pawn._cosmetic_root.add_child(pr)
				pawn._add_mesh(pr, shell, met_m, Vector3.ZERO, Vector3.ZERO, Vector3(1.18, 0.78, 1.12))
				pawn._add_mesh(pr, spike, acc_m, Vector3(sf * 0.05, 0.095, 0.0), Vector3(0, 0, -sf * 18))
				pawn._add_mesh(pr, spike, acc_m, Vector3(sf * 0.10, 0.045, 0.0), Vector3(0, 0, -sf * 45), Vector3.ONE * 0.85)

		"veste_street":
			var jack_m := pawn._make_accessory_mat(c1, 2, 125.0, 0.08, 0.56, 0.08)
			var trim_m := pawn._make_accessory_mat(c2, 4, 130.0, 0.06, 0.28, 0.82)
			# Left & right open jacket lapels wrapping sides & back around the spherical mascot!
			var back_j := CylinderMesh.new()
			back_j.top_radius = pawn._orb_rx() * 0.98
			back_j.bottom_radius = pawn._orb_rx() * 0.84
			back_j.height = 0.24
			back_j.radial_segments = 24
			pawn._add_mesh(pawn._cosmetic_root, back_j, jack_m, Vector3(0, Pawn3D.BODY_CENTER_Y - 0.165, -0.025))
			var collar := TorusMesh.new()
			collar.inner_radius = 0.330
			collar.outer_radius = 0.388
			pawn._add_mesh(pawn._cosmetic_root, collar, trim_m, Vector3(0, Pawn3D.BODY_CENTER_Y - 0.052, -0.015), Vector3(14, 0, 0), Vector3(1.02, 0.92, 1.02))
			var hem := TorusMesh.new()
			hem.inner_radius = pawn._orb_rx() * 0.78
			hem.outer_radius = pawn._orb_rx() * 0.87
			pawn._add_mesh(pawn._cosmetic_root, hem, trim_m, Vector3(0, Pawn3D.BODY_CENTER_Y - 0.275, -0.015), Vector3.ZERO, Vector3(1.0, 0.75, 1.0))

# ==============================================================================
# PLANCHE 03 — INDEPENDENT LEFT/RIGHT HANDS & WRISTS BUILDERS
# ==============================================================================
static func build_hand_slot(pawn: Pawn3D, hand_root: Node3D, side_sign: float, item: Dictionary, c1: Color, c2: Color) -> void:
	if item.is_empty() or hand_root == null:
		return
	var mkey: String = str(item.get("mesh_key", ""))
	if try_mount_external_glb(pawn, hand_root, item):
		return
	match mkey:
		"gant_boxe":
			var glove_m := pawn._make_accessory_mat(c1, 2, 115.0, 0.07, 0.44, 0.08)
			var cuff_m := pawn._make_accessory_mat(c2, 0, 125.0, 0.08, 0.82, 0.0)
			var main_sp := SphereMesh.new()
			main_sp.radius = 0.118
			main_sp.height = 0.236
			pawn._add_mesh(hand_root, main_sp, glove_m, Vector3(0, -0.008, 0.014), Vector3.ZERO, Vector3(1.12, 1.05, 1.18))
			var thumb_sp := SphereMesh.new()
			thumb_sp.radius = 0.056
			thumb_sp.height = 0.112
			pawn._add_mesh(hand_root, thumb_sp, glove_m, Vector3(-side_sign * 0.078, 0.036, 0.045))
			var cuff := CylinderMesh.new()
			cuff.top_radius = 0.078
			cuff.bottom_radius = 0.088
			cuff.height = 0.085
			pawn._add_mesh(hand_root, cuff, cuff_m, Vector3(side_sign * 0.022, 0.068, -0.032), Vector3(26, 0, -side_sign * 28))

		"gantelet_armure":
			var met_m := pawn._make_accessory_mat(c1, 4, 135.0, 0.06, 0.28, 0.84)
			var glow_m := pawn._make_mat(c2, 0.14, 0.22, 1.25, c2)
			var plate := BoxMesh.new()
			plate.size = Vector3(0.185, 0.175, 0.205)
			pawn._add_mesh(hand_root, plate, met_m, Vector3(0, -0.005, 0.012))
			var knuck := BoxMesh.new()
			knuck.size = Vector3(0.16, 0.042, 0.045)
			pawn._add_mesh(hand_root, knuck, glow_m, Vector3(0, -0.012, 0.112))
			var vam := CylinderMesh.new()
			vam.top_radius = 0.084
			vam.bottom_radius = 0.094
			vam.height = 0.11
			pawn._add_mesh(hand_root, vam, met_m, Vector3(side_sign * 0.025, 0.078, -0.035), Vector3(28, 0, -side_sign * 30))

		"gant_pointes":
			var lea_m := pawn._make_accessory_mat(c1, 2, 125.0, 0.08, 0.56, 0.10)
			var spk_m := pawn._make_accessory_mat(c2, 4, 140.0, 0.06, 0.24, 0.90)
			var wrap := SphereMesh.new()
			wrap.radius = 0.105
			wrap.height = 0.205
			pawn._add_mesh(hand_root, wrap, lea_m, Vector3(0, -0.005, 0.012), Vector3.ZERO, Vector3(1.12, 1.02, 1.08))
			var spike := PrismMesh.new()
			spike.size = Vector3(0.034, 0.068, 0.034)
			for sx in [-0.054, 0.0, 0.054]:
				pawn._add_mesh(hand_root, spike, spk_m, Vector3(sx, -0.010, 0.118), Vector3(90, 0, 0), Vector3.ONE, false)

		"bague_royale":
			var gold_m := pawn._make_accessory_mat(c1, 4, 145.0, 0.06, 0.24, 0.90)
			var gem_m := pawn._make_mat(c2, 0.08, 0.20, 0.75, c2)
			var ring := TorusMesh.new()
			ring.inner_radius = 0.024
			ring.outer_radius = 0.038
			pawn._add_mesh(hand_root, ring, gold_m, Vector3(0.0, -0.028, 0.082), Vector3(90, 0, 0), Vector3.ONE, false)
			var gem := pawn._build_diamond_gem(0.024, 0.032, 0.022)
			pawn._add_mesh(hand_root, gem, gem_m, Vector3(0.0, -0.028, 0.108), Vector3.ZERO, Vector3.ONE, false)

		"aura_poing":
			var em := pawn._make_mat(c1, 0.10, 0.10, 2.2, c1, false)
			em.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			em.albedo_color.a = 0.58
			em.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			var shell := SphereMesh.new()
			shell.radius = 0.145
			shell.height = 0.290
			pawn._add_mesh(hand_root, shell, em, Vector3(0, 0, 0.01), Vector3.ZERO, Vector3.ONE, false)
			var r_m := pawn._make_mat(c2, 0.10, 0.10, 2.6, c2, false)
			var ring := TorusMesh.new()
			ring.inner_radius = 0.12
			ring.outer_radius = 0.145
			pawn._add_mesh(hand_root, ring, r_m, Vector3.ZERO, Vector3(32, 0, side_sign * 25), Vector3.ONE, false)

static func build_wrist_slot_single(pawn: Pawn3D, w_root: Node3D, item: Dictionary, c1: Color, c2: Color) -> void:
	if item.is_empty() or w_root == null:
		return
	var mkey: String = str(item.get("mesh_key", ""))
	if try_mount_external_glb(pawn, w_root, item):
		return
	var cuff_ring := TorusMesh.new()
	cuff_ring.inner_radius = 0.058
	cuff_ring.outer_radius = 0.082
	match mkey:
		"bracelets_or":
			var m1 := pawn._make_accessory_mat(c1, 4, 145.0, 0.07, 0.26, 0.88, 0.06)
			var m2 := pawn._make_accessory_mat(c2, 4, 145.0, 0.06, 0.26, 0.88)
			pawn._add_mesh(w_root, cuff_ring, m1, Vector3.ZERO, Vector3.ZERO, Vector3(1.04, 1.38, 1.04))
			pawn._add_mesh(w_root, cuff_ring, m2, Vector3(0, 0.018, 0), Vector3.ZERO, Vector3(1.06, 0.42, 1.06), false)
		"bracelets_led":
			var m_body := pawn._make_accessory_mat(c2, 4, 130.0, 0.06, 0.36, 0.78)
			var m_led := pawn._make_mat(c1, 0.12, 0.12, 1.65, c1)
			pawn._add_mesh(w_root, cuff_ring, m_body, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 1.28, 1.0))
			pawn._add_mesh(w_root, cuff_ring, m_led, Vector3.ZERO, Vector3.ZERO, Vector3(1.06, 0.56, 1.06), false)
		"bracelets_cloutes":
			var m_band := pawn._make_accessory_mat(c1, 2, 120.0, 0.08, 0.54, 0.10)
			var m_stud := pawn._make_accessory_mat(c2, 4, 140.0, 0.06, 0.24, 0.90)
			pawn._add_mesh(w_root, cuff_ring, m_band, Vector3.ZERO, Vector3.ZERO, Vector3(1.02, 1.42, 1.02))
			var stud := PrismMesh.new()
			stud.size = Vector3(0.026, 0.042, 0.026)
			for si in range(6):
				var sa := float(si) * TAU / 6.0
				pawn._add_mesh(w_root, stud, m_stud, Vector3(cos(sa) * 0.088, 0, sin(sa) * 0.088), Vector3(0, -rad_to_deg(sa), -90), Vector3.ONE, false)
		"montre_holo":
			var strap_m := pawn._make_accessory_mat(c1, 2, 120.0, 0.07, 0.46, 0.25)
			var scr_m := pawn._make_mat(c2, 0.08, 0.15, 1.75, c2)
			pawn._add_mesh(w_root, cuff_ring, strap_m, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 1.25, 1.0))
			var body := BoxMesh.new()
			body.size = Vector3(0.072, 0.076, 0.036)
			pawn._add_mesh(w_root, body, strap_m, Vector3(0, 0, 0.082))
			var scr := BoxMesh.new()
			scr.size = Vector3(0.056, 0.060, 0.012)
			pawn._add_mesh(w_root, scr, scr_m, Vector3(0, 0, 0.102), Vector3.ZERO, Vector3.ONE, false)
		"brassard_sport":
			var band_m := pawn._make_accessory_mat(c1, 0, 140.0, 0.09, 0.86, 0.0)
			var badge_m := pawn._make_mat(c2, 0.22, 0.20, 0.45, c2)
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.076
			cyl.bottom_radius = 0.078
			cyl.height = 0.082
			pawn._add_mesh(w_root, cyl, band_m, Vector3.ZERO)
			var badge := pawn._build_star_mesh(0.032, 0.015, 0.010)
			pawn._add_mesh(w_root, badge, badge_m, Vector3(0, 0, 0.080), Vector3.ZERO, Vector3.ONE, false)
		_:
			var m1 := pawn._make_accessory_mat(c1, 2, 110.0, 0.05, 0.36, 0.15)
			var m2 := pawn._make_accessory_mat(c2, 4, 130.0, 0.06, 0.26, 0.82)
			var bead := SphereMesh.new()
			bead.radius = 0.024
			bead.height = 0.048
			for bi in range(8):
				var ba := float(bi) * TAU / 8.0
				pawn._add_mesh(w_root, bead, m1 if bi % 2 == 0 else m2, Vector3(cos(ba) * 0.074, 0, sin(ba) * 0.074))

# ==============================================================================
# PLANCHE 04 — BACK GEAR (WINGS, JETPACKS, BACKPACKS, SHURIKEN, BANNERS)
# ==============================================================================
static func build_back_gear_slot(pawn: Pawn3D, item: Dictionary, c1: Color, c2: Color) -> void:
	if item.is_empty():
		return
	var mkey: String = str(item.get("mesh_key", ""))
	if try_mount_external_glb(pawn, pawn._cosmetic_root, item, Vector3(0, Pawn3D.BODY_CENTER_Y, -pawn._orb_rz() - 0.04)):
		return
	match mkey:
		"ailes_ange", "ailes_demon":
			var is_demon := (mkey == "ailes_demon")
			var w_mat := pawn._make_mat(c1, 0.16, 0.15, 0.65 if not is_demon else 0.42, c1)
			var tip_mat := pawn._make_mat(c2, 0.14, 0.18, 0.95 if not is_demon else 0.30, c2)
			var feather := CapsuleMesh.new()
			feather.radius = 0.042 if not is_demon else 0.032
			feather.height = 0.40 if not is_demon else 0.44
			for side_idx in range(2):
				var sf: float = -1.0 if side_idx == 0 else 1.0
				var wing := Node3D.new()
				wing.position = Vector3(sf * 0.16, Pawn3D.BODY_CENTER_Y + 0.04, -pawn._orb_rz() + 0.02)
				pawn._cosmetic_root.add_child(wing)
				if side_idx == 0:
					pawn._wings_left_root = wing
				else:
					pawn._wings_right_root = wing
				for fi in range(4):
					var f_ang := -sf * (26.0 + float(fi) * 18.0)
					var fx := sf * (0.14 + float(fi) * 0.088)
					var fy := 0.16 - float(fi) * 0.082
					var fscl := Vector3(1.0, 1.05 - float(fi) * 0.14, 0.36)
					pawn._add_mesh(wing, feather, w_mat if fi % 2 == 0 else tip_mat, Vector3(fx, fy, -0.05 - float(fi) * 0.015), Vector3(12, sf * 18, f_ang), fscl)

		"jetpack_reacteur":
			var jp := Node3D.new()
			jp.position = Vector3(0, Pawn3D.BODY_CENTER_Y - 0.03, -pawn._orb_rz() - 0.08)
			pawn._cosmetic_root.add_child(jp)
			var body_m := pawn._make_accessory_mat(c1, 4, 130.0, 0.06, 0.28, 0.84)
			var trim_m := pawn._make_accessory_mat(Color(0.20, 0.22, 0.28), 4, 130.0, 0.07, 0.36, 0.82)
			var flame_m := pawn._make_mat(c2, 0.10, 0.05, 1.9, c2, false)
			flame_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			flame_m.albedo_color.a = 0.72
			flame_m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			var tank := CapsuleMesh.new()
			tank.radius = 0.095
			tank.height = 0.42
			var nozzle := CylinderMesh.new()
			nozzle.top_radius = 0.062
			nozzle.bottom_radius = 0.082
			nozzle.height = 0.085
			var bridge := BoxMesh.new()
			bridge.size = Vector3(0.26, 0.20, 0.12)
			pawn._add_mesh(jp, bridge, trim_m, Vector3(0, 0.04, 0.03))
			var flame_root := Node3D.new()
			jp.add_child(flame_root)
			pawn._jetpack_flames_root = flame_root
			var cone := CylinderMesh.new()
			cone.top_radius = 0.056
			cone.bottom_radius = 0.006
			cone.height = 0.19
			for side in [-1.0, 1.0]:
				var sf: float = float(side)
				pawn._add_mesh(jp, tank, body_m, Vector3(sf * 0.135, 0.02, -0.02))
				pawn._add_mesh(jp, nozzle, trim_m, Vector3(sf * 0.135, -0.20, -0.02))
				pawn._add_mesh(flame_root, cone, flame_m, Vector3(sf * 0.135, -0.32, -0.02), Vector3.ZERO, Vector3.ONE, false)

		"sac_a_dos":
			var bp := Node3D.new()
			bp.position = Vector3(0, Pawn3D.BODY_CENTER_Y - 0.05, -pawn._orb_rz() - 0.09)
			pawn._cosmetic_root.add_child(bp)
			var bag_m := pawn._make_accessory_mat(c1, 0, 130.0, 0.09, 0.78, 0.05)
			var glow_m := pawn._make_mat(c2, 0.14, 0.20, 1.25, c2)
			var main_b := CapsuleMesh.new()
			main_b.radius = 0.175
			main_b.height = 0.42
			pawn._add_mesh(bp, main_b, bag_m, Vector3.ZERO, Vector3.ZERO, Vector3(1.18, 1.0, 0.76))
			var pocket := BoxMesh.new()
			pocket.size = Vector3(0.28, 0.16, 0.12)
			pawn._add_mesh(bp, pocket, bag_m, Vector3(0, -0.08, -0.10))
			var lamp := CylinderMesh.new()
			lamp.top_radius = 0.058
			lamp.bottom_radius = 0.058
			lamp.height = 0.032
			pawn._add_mesh(bp, lamp, glow_m, Vector3(0, 0.06, -0.135), Vector3(90, 0, 0))

		"shuriken_geant":
			var sh := Node3D.new()
			sh.position = Vector3(0, Pawn3D.BODY_CENTER_Y + 0.02, -pawn._orb_rz() - 0.07)
			pawn._cosmetic_root.add_child(sh)
			var met_m := pawn._make_accessory_mat(c1, 4, 150.0, 0.06, 0.22, 0.92)
			var acc_m := pawn._make_mat(c2, 0.14, 0.25, 0.95, c2)
			var hub := TorusMesh.new()
			hub.inner_radius = 0.052
			hub.outer_radius = 0.096
			pawn._add_mesh(sh, hub, acc_m, Vector3.ZERO, Vector3(90, 0, 0))
			var blade := PrismMesh.new()
			blade.size = Vector3(0.11, 0.30, 0.028)
			for i in range(4):
				var ang := float(i) * 90.0 + 45.0
				var rad := deg_to_rad(ang)
				pawn._add_mesh(sh, blade, met_m, Vector3(sin(rad) * 0.20, cos(rad) * 0.20, 0), Vector3(0, 0, -ang))

		"banniere_dos":
			var bn := Node3D.new()
			bn.position = Vector3(0, Pawn3D.BODY_CENTER_Y - 0.04, -pawn._orb_rz() - 0.08)
			pawn._cosmetic_root.add_child(bn)
			pawn._back_banner_root = bn
			var pole_m := pawn._make_accessory_mat(Color(1.0, 0.80, 0.16), 4, 140.0, 0.06, 0.24, 0.90)
			var cloth_m := pawn._make_accessory_mat(c1, 0, 125.0, 0.08, 0.80, 0.0)
			var sym_m := pawn._make_mat(c2, 0.18, 0.25, 0.85, c2)
			var pole := CylinderMesh.new()
			pole.top_radius = 0.018
			pole.bottom_radius = 0.022
			pole.height = 0.86
			pawn._add_mesh(bn, pole, pole_m, Vector3(0, 0.32, 0))
			var cross := CylinderMesh.new()
			cross.top_radius = 0.016
			cross.bottom_radius = 0.016
			cross.height = 0.36
			pawn._add_mesh(bn, cross, pole_m, Vector3(0, 0.72, -0.02), Vector3(0, 0, 90))
			var flag := BoxMesh.new()
			flag.size = Vector3(0.30, 0.44, 0.018)
			pawn._add_mesh(bn, flag, cloth_m, Vector3(0, 0.49, -0.035))
			var star := pawn._build_star_mesh(0.082, 0.038, 0.016)
			pawn._add_mesh(bn, star, sym_m, Vector3(0, 0.50, -0.050), Vector3(0, 180, 0), Vector3.ONE, false)

		"ornement_dos":
			var orn := Node3D.new()
			orn.position = Vector3(0, Pawn3D.BODY_CENTER_Y + 0.04, -pawn._orb_rz() - 0.06)
			pawn._cosmetic_root.add_child(orn)
			var m1 := pawn._make_accessory_mat(c1, 0, 130.0, 0.08, 0.72, 0.05)
			var m2 := pawn._make_accessory_mat(c2, 4, 140.0, 0.06, 0.26, 0.88)
			var blade := BoxMesh.new()
			blade.size = Vector3(0.065, 0.36, 0.016)
			for i in range(7):
				var ang := lerpf(-68.0, 68.0, float(i) / 6.0)
				var rad := deg_to_rad(ang)
				pawn._add_mesh(orn, blade, m1 if i % 2 == 0 else m2, Vector3(sin(rad) * 0.16, cos(rad) * 0.16, 0), Vector3(0, 0, -ang))

# ==============================================================================
# PLANCHE 05 — INDEPENDENT MODULAR FOOTWEAR, LEG ARMOR & FEET FX
# ==============================================================================
static func build_feet_slot(pawn: Pawn3D, shoe_root: Node3D, side_sign: float, item: Dictionary, c1: Color, c2: Color, use_hero_default: bool) -> void:
	if shoe_root == null:
		return
	var mkey: String = str(item.get("mesh_key", "sneaker_street"))
	if not item.is_empty() and try_mount_external_glb(pawn, shoe_root, item, Vector3(side_sign * 0.010, 0.0, 0.034)):
		return

	var sn := Node3D.new()
	sn.position = Vector3(side_sign * 0.010, 0.0, 0.034)
	sn.rotation_degrees = Vector3(0.0, side_sign * 13.0, 0.0)
	shoe_root.add_child(sn)

	var upper_col: Color = pawn.base_color.darkened(0.04) if use_hero_default else c1
	var acc_col: Color = Color(0.95, 0.96, 0.99) if use_hero_default else c2
	var upper_mat := pawn._make_accessory_mat(upper_col, 0, 145.0, 0.09, 0.80, 0.04)
	var rubber_mat := pawn._make_accessory_mat(Color(0.92, 0.92, 0.96), 1, 155.0, 0.075, 0.82, 0.0)
	var sole_mat := pawn._make_accessory_mat(upper_col.darkened(0.32), 1, 155.0, 0.085, 0.84, 0.0)
	var accent_mat := pawn._make_accessory_mat(acc_col, 4 if acc_col.r > 0.85 and acc_col.g > 0.65 and acc_col.b < 0.35 else 0, 140.0, 0.07, 0.28, 0.84 if acc_col.b < 0.35 else 0.0)

	# Outsole & midsole (ALWAYS planted solidly at y = 0.000 — preserves mascot height!)
	var outsole_m := pawn._build_flat_bottom_foot(0.090, 0.018, 0.138)
	var midsole_m := pawn._build_flat_bottom_foot(0.086, 0.034, 0.134)
	var upper_m := pawn._build_flat_bottom_foot(0.078, 0.072, 0.120)

	if mkey == "rollers_arcade":
		# 4-Wheel Arcade Rollerskates!
		var wheel_m := CylinderMesh.new()
		wheel_m.top_radius = 0.026
		wheel_m.bottom_radius = 0.026
		wheel_m.height = 0.026
		var wheel_mat := pawn._make_mat(acc_col, 0.25, 0.10, 0.35, acc_col)
		for wz in [-0.068, 0.068]:
			for wx in [-0.066, 0.066]:
				pawn._add_mesh(sn, wheel_m, wheel_mat, Vector3(wx, 0.026, wz), Vector3(0, 0, 90))
		pawn._add_mesh(sn, midsole_m, rubber_mat, Vector3(0, 0.034, 0))
		pawn._add_mesh(sn, upper_m, upper_mat, Vector3(0, 0.056, -0.004))
		var cuff := CylinderMesh.new()
		cuff.top_radius = 0.066
		cuff.bottom_radius = 0.072
		cuff.height = 0.072
		pawn._add_mesh(sn, cuff, upper_mat, Vector3(0, 0.115, -0.024))
		return

	pawn._add_mesh(sn, outsole_m, sole_mat, Vector3(0, 0.0, 0))
	pawn._add_mesh(sn, midsole_m, accent_mat if mkey == "bottes_combat" else rubber_mat, Vector3(0, 0.010, 0))
	pawn._add_mesh(sn, upper_m, upper_mat, Vector3(0, 0.032, -0.004))

	var shaft := CylinderMesh.new()
	shaft.top_radius = 0.066 if mkey != "bottes_combat" else 0.074
	shaft.bottom_radius = 0.072 if mkey != "bottes_combat" else 0.078
	shaft.height = 0.070 if mkey != "bottes_combat" else 0.105
	shaft.radial_segments = 16
	pawn._add_mesh(sn, shaft, upper_mat, Vector3(0, 0.092 if mkey != "bottes_combat" else 0.108, -0.024))

	var cuff_ring := TorusMesh.new()
	cuff_ring.inner_radius = 0.052
	cuff_ring.outer_radius = 0.076
	pawn._add_mesh(sn, cuff_ring, accent_mat, Vector3(0, 0.126 if mkey != "bottes_combat" else 0.152, -0.024), Vector3.ZERO, Vector3(1.04, 0.86, 1.08), false)

	var stripe := BoxMesh.new()
	stripe.size = Vector3(0.014, 0.024, 0.094)
	for fl_s in [-1.0, 1.0]:
		pawn._add_mesh(sn, stripe, accent_mat, Vector3(float(fl_s) * 0.074, 0.056, -0.008), Vector3(-14, 0, 0), Vector3.ONE, false)

	if mkey == "sneaker_ailee":
		# Sculpted Golden/Neon Wings on shoe sides!
		var wing_mat := pawn._make_mat(acc_col, 0.14, 0.45, 0.65, acc_col)
		var w_feat := CapsuleMesh.new()
		w_feat.radius = 0.016
		w_feat.height = 0.105
		for wi in range(3):
			pawn._add_mesh(sn, w_feat, wing_mat, Vector3(side_sign * 0.092, 0.108 - float(wi) * 0.022, -0.056 - float(wi) * 0.014), Vector3(-52 - float(wi) * 10, side_sign * 20, -side_sign * 22), Vector3(0.55, 1.0 - float(wi) * 0.16, 1.0), false)
	elif mkey == "sneaker_couronne":
		var gold_m := pawn._make_accessory_mat(acc_col, 4, 145.0, 0.06, 0.24, 0.90, 0.08)
		pawn._add_mini_crown(sn, gold_m, Vector3(0, 0.132, 0.048), Vector3(22, 0, 0), 0.72)

static func build_legs_slot(pawn: Pawn3D, leg_root: Node3D, side_sign: float, item: Dictionary, c1: Color, c2: Color) -> void:
	if item.is_empty() or leg_root == null:
		return
	var mkey: String = str(item.get("mesh_key", ""))
	if try_mount_external_glb(pawn, leg_root, item):
		return
	match mkey:
		"genouilleres":
			var pad_m := pawn._make_accessory_mat(c1, 2, 120.0, 0.06, 0.42, 0.20)
			var rim_m := pawn._make_mat(c2, 0.16, 0.25, 0.45, c2)
			var pad := SphereMesh.new()
			pad.radius = 0.066
			pad.height = 0.10
			pawn._add_mesh(leg_root, pad, pad_m, Vector3(0, 0.185, 0.046), Vector3.ZERO, Vector3(1.12, 0.92, 0.56))
			var gem := SphereMesh.new()
			gem.radius = 0.024
			gem.height = 0.040
			pawn._add_mesh(leg_root, gem, rim_m, Vector3(0, 0.185, 0.082), Vector3.ZERO, Vector3(1.0, 1.0, 0.45), false)
		"jambieres_armure":
			var met_m := pawn._make_accessory_mat(c1, 4, 135.0, 0.06, 0.28, 0.85)
			var acc_m := pawn._make_mat(c2, 0.16, 0.25, 0.65, c2)
			var sh := CylinderMesh.new()
			sh.top_radius = 0.078
			sh.bottom_radius = 0.070
			sh.height = 0.135
			pawn._add_mesh(leg_root, sh, met_m, Vector3(0, 0.180, 0.006))
			var bar := BoxMesh.new()
			bar.size = Vector3(0.028, 0.115, 0.032)
			pawn._add_mesh(leg_root, bar, acc_m, Vector3(0, 0.180, 0.076))
		"chaussettes_rayees":
			var s1 := pawn._make_accessory_mat(c1, 0, 150.0, 0.08, 0.86, 0.0)
			var s2 := pawn._make_accessory_mat(c2, 0, 150.0, 0.08, 0.86, 0.0)
			var band := CylinderMesh.new()
			band.top_radius = 0.069
			band.bottom_radius = 0.066
			band.height = 0.030
			for bi in range(4):
				pawn._add_mesh(leg_root, band, s1 if bi % 2 == 0 else s2, Vector3(0, 0.138 + float(bi) * 0.028, 0))
		"chevilles_ailes":
			var gold_m := pawn._make_accessory_mat(c1, 4, 145.0, 0.06, 0.24, 0.90)
			var acc_m := pawn._make_mat(c2, 0.14, 0.30, 0.65, c2)
			var ring := TorusMesh.new()
			ring.inner_radius = 0.056
			ring.outer_radius = 0.076
			pawn._add_mesh(leg_root, ring, gold_m, Vector3(0, 0.145, 0), Vector3.ZERO, Vector3(1.0, 0.85, 1.0))
			var wing := CapsuleMesh.new()
			wing.radius = 0.015
			wing.height = 0.082
			pawn._add_mesh(leg_root, wing, acc_m, Vector3(side_sign * 0.084, 0.165, -0.02), Vector3(-35, 0, -side_sign * 42), Vector3(0.55, 1.0, 1.0), false)

static func build_feet_fx_slot(pawn: Pawn3D, feet_fx_root: Node3D, item: Dictionary, c1: Color, c2: Color) -> void:
	if item.is_empty() or feet_fx_root == null:
		return
	var q := MawaVFXLab.get_fx_budget_scale()
	var cnt := maxi(5, int(roundf(10.0 * q)))
	var fmat := pawn._make_mat(c1, 0.10, 0.05, 1.65, c1, false)
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmat.albedo_color.a = 0.48
	fmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var fmat2 := pawn._make_mat(c2, 0.10, 0.05, 1.85, c2, false)
	fmat2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmat2.albedo_color.a = 0.52
	fmat2.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	# Sleek glowing ground energy ring around feet (never occludes body!)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.30
	ring.outer_radius = 0.36
	pawn._add_mesh(feet_fx_root, ring, fmat, Vector3(0, 0.024, 0), Vector3.ZERO, Vector3(1.0, 0.28, 1.0), false)
	var tongue := CylinderMesh.new()
	tongue.top_radius = 0.004
	tongue.bottom_radius = 0.028
	tongue.height = 0.115
	for i in range(cnt):
		var ang := float(i) * TAU / float(cnt)
		var r := 0.35
		pawn._add_mesh(feet_fx_root, tongue, fmat if i % 2 == 0 else fmat2, Vector3(cos(ang) * r, 0.068, sin(ang) * r), Vector3(14, -rad_to_deg(ang), 0), Vector3(0.90, 1.0 + float(i % 2) * 0.25, 0.55), false)

# ==============================================================================
# PLANCHE 07 — ANIMATED AURAS (FLAME, LIGHTNING, HALO, MYSTIC SMOKE, STARS)
# ==============================================================================
static func build_aura_slot_v2(pawn: Pawn3D, item: Dictionary, c1: Color, c2: Color) -> void:
	if item.is_empty():
		return
	var mkey: String = str(item.get("mesh_key", ""))
	var q := MawaVFXLab.get_fx_budget_scale()
	match mkey:
		"aureole_neon":
			var hr := Node3D.new()
			hr.position = Vector3(0, Pawn3D.BODY_CENTER_Y + pawn._orb_ry() + 0.25, 0)
			pawn._cosmetic_root.add_child(hr)
			pawn._halo_root = hr
			var hm := pawn._make_mat(c1, 0.10, 0.10, 2.0, c1, false)
			var ring := TorusMesh.new()
			ring.inner_radius = 0.19
			ring.outer_radius = 0.238
			pawn._add_mesh(hr, ring, hm, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 0.55, 1.0), false)

		"aura_flamme":
			# Silhouette-framing ground flame crown (low perimeter wisps + ground ring, NEVER blocks the face!)
			var fr := Node3D.new()
			fr.position = Vector3(0, 0.04, 0)
			pawn._cosmetic_root.add_child(fr)
			pawn._flame_aura_root = fr
			var cnt := maxi(6, int(roundf(12.0 * q)))
			var m1 := pawn._make_mat(c1, 0.10, 0.05, 1.55, c1, false)
			m1.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m1.albedo_color.a = 0.44
			m1.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			var m2 := pawn._make_mat(c2, 0.10, 0.05, 1.75, c2, false)
			m2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m2.albedo_color.a = 0.38
			m2.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			var base_ring := TorusMesh.new()
			base_ring.inner_radius = 0.44
			base_ring.outer_radius = 0.52
			pawn._add_mesh(fr, base_ring, m1, Vector3(0, 0.02, 0), Vector3.ZERO, Vector3(1.0, 0.26, 1.0), false)
			var flame := CylinderMesh.new()
			flame.top_radius = 0.004
			flame.bottom_radius = 0.044
			flame.height = 0.26
			for i in range(cnt):
				var ang := float(i) * TAU / float(cnt)
				var rad := 0.52 if i % 2 == 0 else 0.47
				var h_scl := 0.85 + float(i % 3) * 0.28
				pawn._add_mesh(fr, flame, m1 if i % 2 == 0 else m2, Vector3(cos(ang) * rad, 0.13 * h_scl, sin(ang) * rad), Vector3(12, -rad_to_deg(ang), 0), Vector3(0.85, h_scl, 0.45), false)

		"aura_eclairs":
			# Wide outer energy halo with crisp thin electric arcs (never slices over the face!)
			var fr := Node3D.new()
			fr.position = Vector3(0, 0.38, 0)
			pawn._cosmetic_root.add_child(fr)
			pawn._flame_aura_root = fr
			var cnt := maxi(4, int(roundf(6.0 * q)))
			var bolt_m := pawn._make_mat(c1, 0.08, 0.10, 1.85, c1, false)
			bolt_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			bolt_m.albedo_color.a = 0.62
			bolt_m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			var core_m := pawn._make_mat(c2, 0.08, 0.10, 2.20, c2, false)
			core_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			core_m.albedo_color.a = 0.58
			core_m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			var ring := TorusMesh.new()
			ring.inner_radius = 0.50
			ring.outer_radius = 0.522
			pawn._add_mesh(fr, ring, bolt_m, Vector3(0, -0.32, 0), Vector3.ZERO, Vector3(1.0, 0.40, 1.0), false)
			for i in range(cnt):
				var ang := float(i) * TAU / float(cnt)
				var r := 0.56
				var pts := PackedVector3Array([
					Vector3(cos(ang) * r, -0.30, sin(ang) * r),
					Vector3(cos(ang + 0.18) * (r + 0.05), -0.10, sin(ang + 0.18) * (r + 0.05)),
					Vector3(cos(ang - 0.12) * (r - 0.02), 0.08, sin(ang - 0.12) * (r - 0.02)),
					Vector3(cos(ang + 0.14) * (r + 0.03), 0.24, sin(ang + 0.14) * (r + 0.03)),
				])
				pawn._add_mesh(fr, pawn._build_tube_mesh(pts, PackedFloat32Array([0.008, 0.013, 0.010, 0.005]), 6, true), bolt_m if i % 2 == 0 else core_m, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, false)

		"aura_fumee":
			# Soft low ground mist + delicate outer glowing sparkles (never solid spheres blocking torso!)
			var fr := Node3D.new()
			fr.position = Vector3(0, 0.06, 0)
			pawn._cosmetic_root.add_child(fr)
			pawn._flame_aura_root = fr
			var cnt := maxi(6, int(roundf(10.0 * q)))
			var sm := pawn._make_mat(c1, 0.72, 0.0, 0.75, c1, false)
			sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			sm.albedo_color.a = 0.30
			var spark_m := pawn._make_mat(c2, 0.10, 0.10, 2.0, c2, false)
			spark_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			spark_m.albedo_color.a = 0.78
			spark_m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			var puff := SphereMesh.new()
			puff.radius = 0.082
			puff.height = 0.095
			var spark := SphereMesh.new()
			spark.radius = 0.020
			spark.height = 0.040
			for i in range(cnt):
				var ang := float(i) * TAU / float(cnt)
				var r := 0.48 + float(i % 2) * 0.05
				pawn._add_mesh(fr, puff, sm, Vector3(cos(ang) * r, 0.03 + float(i % 2) * 0.03, sin(ang) * r), Vector3.ZERO, Vector3(1.15, 0.65, 1.15), false)
				if i % 2 == 0:
					pawn._add_mesh(fr, spark, spark_m, Vector3(cos(ang + 0.3) * (r + 0.04), 0.18 + float(i % 3) * 0.09, sin(ang + 0.3) * (r + 0.04)), Vector3.ZERO, Vector3.ONE, false)

		"aura_etoiles":
			var fr := Node3D.new()
			fr.position = Vector3(0, Pawn3D.BODY_CENTER_Y + 0.06, 0)
			pawn._cosmetic_root.add_child(fr)
			pawn._flame_aura_root = fr
			var cnt := maxi(4, int(roundf(6.0 * q)))
			var st_m1 := pawn._make_mat(c1, 0.10, 0.20, 2.1, c1, false)
			var st_m2 := pawn._make_mat(c2, 0.10, 0.20, 2.4, c2, false)
			var st := pawn._build_star_mesh(0.058, 0.026, 0.015)
			for i in range(cnt):
				var ang := float(i) * TAU / float(cnt)
				pawn._add_mesh(fr, st, st_m1 if i % 2 == 0 else st_m2, Vector3(cos(ang) * 0.58, sin(ang * 2.0) * 0.14, sin(ang) * 0.58), Vector3(0, -rad_to_deg(ang), 0), Vector3.ONE, false)
