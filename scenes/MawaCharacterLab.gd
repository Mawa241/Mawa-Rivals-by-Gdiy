extends Node3D
class_name MawaCharacterLab

# ==============================================================================
# MAWA RIVALS — STUDIO LINEUP & INFINITE CHARACTER CUSTOMIZER LAB
# 3-Point Studio Lighting + Glow WorldEnvironment + Orbital Camera
# Mode 1: Lineup Verification (Vert, Bleu, Rouge, Jaune side by side)
# Mode 2: Infinite Customizer (Presets, Randomize, ColorPickers, Modular Sockets,
#         4 Expressions, 8 Animations, Live .tres Export & Reload Verification)
# ==============================================================================

const MAWA_CHAR_SCENE: PackedScene = preload("res://characters/core/MawaCharacter.tscn")

const PRESET_VERT: MawaCharacterConfig = preload("res://characters/presets/vert_ninja.tres")
const PRESET_BLEU: MawaCharacterConfig = preload("res://characters/presets/bleu_leader.tres")
const PRESET_ROUGE: MawaCharacterConfig = preload("res://characters/presets/rouge_king.tres")
const PRESET_JAUNE: MawaCharacterConfig = preload("res://characters/presets/jaune_beatmaster.tres")

const ACC_CROWN: MawaAccessoryData = preload("res://characters/accessories/crown_royal.tres")
const ACC_HEADBAND: MawaAccessoryData = preload("res://characters/accessories/headband_ninja.tres")
const ACC_HEADPHONES: MawaAccessoryData = preload("res://characters/accessories/headphones_dj.tres")
const ACC_GLASSES_PIXEL: MawaAccessoryData = preload("res://characters/accessories/glasses_pixel.tres")
const ACC_GLASSES_ANGULAR: MawaAccessoryData = preload("res://characters/accessories/glasses_angular.tres")
const ACC_CHAIN: MawaAccessoryData = preload("res://characters/accessories/chain_gold.tres")
const ACC_PEND_CROWN: MawaAccessoryData = preload("res://characters/accessories/pendant_crown.tres")
const ACC_PEND_STAR: MawaAccessoryData = preload("res://characters/accessories/pendant_star.tres")
const ACC_CAPE: MawaAccessoryData = preload("res://characters/accessories/cape_royal.tres")
const ACC_WRISTS: MawaAccessoryData = preload("res://characters/accessories/wristband_gold.tres")
const ACC_SNEAKERS: MawaAccessoryData = preload("res://characters/accessories/sneakers_hightop.tres")

enum LabMode {
	LINEUP = 0,
	CUSTOMIZER = 1,
}

const ANIM_LIST: Array[Dictionary] = [
	{"id": &"idle_a_pose", "label": "A-Pose"},
	{"id": &"idle_crossed_arms", "label": "Crossed Arms"},
	{"id": &"idle_fighter", "label": "Fighter"},
	{"id": &"run", "label": "Run"},
	{"id": &"jump", "label": "Jump"},
	{"id": &"attack", "label": "Attack"},
	{"id": &"hurt", "label": "Hurt"},
	{"id": &"victory", "label": "Victory"},
]

const EXPR_LIST: Array[Dictionary] = [
	{"id": MawaAccessoryData.ExpressionType.IDLE, "label": "IDLE"},
	{"id": MawaAccessoryData.ExpressionType.LAUGH_VICTORY, "label": "LAUGH"},
	{"id": MawaAccessoryData.ExpressionType.HURT_DAMAGE, "label": "HURT"},
	{"id": MawaAccessoryData.ExpressionType.ATTACK_HYPE, "label": "ATTACK"},
]

var _mode: LabMode = LabMode.LINEUP
var _lineup_root: Node3D
var _customizer_root: Node3D
var _lineup_chars: Array[MawaCharacter] = []
var _custom_char: MawaCharacter
var _lineup_pedestal: MeshInstance3D
var _single_pedestal: MeshInstance3D

# Orbital Camera State
var _cam: Camera3D
var _cam_yaw: float = 0.0
var _cam_pitch: float = -0.11
var _cam_dist: float = 5.45
var _cam_target: Vector3 = Vector3(0.0, 0.82, 0.0)
var _target_yaw: float = 0.0
var _target_pitch: float = -0.11
var _target_dist: float = 5.45
var _target_focus: Vector3 = Vector3(0.0, 0.82, 0.0)
var _is_orbiting: bool = false
var _is_panning: bool = false

# UI References
var _ui_layer: CanvasLayer
var _side_panel: PanelContainer
var _btn_mode_lineup: Button
var _btn_mode_custom: Button
var _lineup_anim_opt: OptionButton
var _status_label: Label
var _name_edit: LineEdit

# Customizer Controls
var _col_skin_primary: ColorPickerButton
var _col_skin_shadow: ColorPickerButton
var _col_skin_secondary: ColorPickerButton
var _opt_skin_mode: OptionButton
var _sld_roughness: HSlider
var _chk_spikes: CheckButton
var _sld_spike_scale: HSlider
var _col_snk_upper: ColorPickerButton
var _col_snk_stripe: ColorPickerButton
var _col_snk_laces: ColorPickerButton
var _col_snk_sole: ColorPickerButton
var _sld_snk_metal: HSlider
var _opt_mood: OptionButton
var _slot_options: Dictionary = {} # int(SocketSlot) -> OptionButton
var _slot_catalog: Dictionary = {} # int(SocketSlot) -> Array[MawaAccessoryData]
var _syncing_ui: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	_build_catalog()
	_build_studio_environment()
	_build_pedestals_and_characters()
	_build_ui()
	set_lab_mode(LabMode.LINEUP)
	_update_camera_transform(true)

func _build_catalog() -> void:
	_slot_catalog = {
		MawaAccessoryData.SocketSlot.HEAD_TOP: [ACC_CROWN],
		MawaAccessoryData.SocketSlot.FOREHEAD: [ACC_HEADBAND],
		MawaAccessoryData.SocketSlot.EARS: [ACC_HEADPHONES],
		MawaAccessoryData.SocketSlot.EYES: [ACC_GLASSES_PIXEL, ACC_GLASSES_ANGULAR],
		MawaAccessoryData.SocketSlot.NECK: [ACC_CHAIN],
		MawaAccessoryData.SocketSlot.NECK_PENDANT: [ACC_PEND_CROWN, ACC_PEND_STAR],
		MawaAccessoryData.SocketSlot.BACK: [ACC_CAPE],
		MawaAccessoryData.SocketSlot.WRISTS: [ACC_WRISTS],
	}

# ==============================================================================
# 3-POINT STUDIO LIGHTING + GLOW WORLD ENVIRONMENT
# ==============================================================================
func _build_studio_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	# Seamless deep moody studio cyclorama (ZERO harsh grey horizon cut across character waists!)
	sky_mat.sky_top_color = Color(0.06, 0.08, 0.13, 1.0)
	sky_mat.sky_horizon_color = Color(0.11, 0.14, 0.21, 1.0)
	sky_mat.ground_bottom_color = Color(0.05, 0.06, 0.10, 1.0)
	sky_mat.ground_horizon_color = Color(0.10, 0.13, 0.19, 1.0)
	sky_mat.sky_curve = 0.32
	sky_mat.ground_curve = 0.28
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.84, 0.88, 0.96, 1.0)
	env.ambient_light_energy = 0.24
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.06
	# Subtle Glow strictly for Jaune's Electric Cyan LED rings & Planche 06 emissive skins
	env.glow_enabled = true
	env.glow_intensity = 0.42
	env.glow_strength = 0.78
	env.glow_bloom = 0.14
	env.glow_hdr_threshold = 1.18
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.ssao_enabled = true
	env.ssao_radius = 0.50
	env.ssao_intensity = 1.25

	var we := WorldEnvironment.new()
	we.name = "StudioWorldEnvironment"
	we.environment = env
	add_child(we)

	# 1. Key Light (Sculptural 3/4 Studio Softbox — lush side-to-side depth modeling!)
	var key := DirectionalLight3D.new()
	key.name = "StudioKeyLight"
	key.light_color = Color(1.0, 0.985, 0.955, 1.0)
	key.light_energy = 1.48
	key.light_angular_distance = 14.0
	key.shadow_enabled = true
	key.shadow_bias = 0.015
	key.shadow_normal_bias = 1.1
	key.shadow_blur = 2.4
	key.rotation_degrees = Vector3(-42.0, 38.0, 0.0)
	add_child(key)

	# 2. Fill Light (Restrained cool bounce so velvet shadow_tint_color stays deep & sculptural!)
	var fill := DirectionalLight3D.new()
	fill.name = "StudioFillLight"
	fill.light_color = Color(0.72, 0.84, 1.0, 1.0)
	fill.light_energy = 0.22
	fill.shadow_enabled = false
	fill.rotation_degrees = Vector3(-16.0, -56.0, 0.0)
	add_child(fill)

	# 3. Rim Light (Back-top studio velvet contour rim)
	var rim := DirectionalLight3D.new()
	rim.name = "StudioRimLight"
	rim.light_color = Color(0.92, 0.96, 1.0, 1.0)
	rim.light_energy = 0.68
	rim.shadow_enabled = false
	rim.rotation_degrees = Vector3(-28.0, 162.0, 0.0)
	add_child(rim)

	# Orbital Studio Camera
	_cam = Camera3D.new()
	_cam.name = "StudioOrbitCamera"
	_cam.fov = 34.0
	_cam.near = 0.1
	_cam.far = 80.0
	_cam.current = true
	add_child(_cam)

# ==============================================================================
# STUDIO PEDESTALS & HERO INSTANCES (100% SINGLE SHARED BASE MESH!)
# ==============================================================================
func _build_pedestals_and_characters() -> void:
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.08, 0.10, 0.14, 1.0)
	floor_mat.roughness = 0.82
	floor_mat.metallic = 0.05

	var stage_floor := MeshInstance3D.new()
	stage_floor.name = "StudioFloor"
	var fm := CylinderMesh.new()
	fm.top_radius = 22.0
	fm.bottom_radius = 22.0
	fm.height = 0.10
	fm.radial_segments = 64
	stage_floor.mesh = fm
	stage_floor.material_override = floor_mat
	stage_floor.position = Vector3(0.0, -0.17, 0.0)
	add_child(stage_floor)

	# Sleek AAA Matte Satin Graphite-Slate Showcase Plinth (NO blown-out white rectangle!)
	var ped_mat := StandardMaterial3D.new()
	ped_mat.albedo_color = Color(0.18, 0.20, 0.26, 1.0)
	ped_mat.roughness = 0.72
	ped_mat.metallic = 0.10

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color(0.68, 0.56, 0.28, 1.0)
	trim_mat.roughness = 0.34
	trim_mat.metallic = 0.82

	# --- LINEUP ROOT (Vert, Bleu, Rouge, Jaune side by side on neutral pedestal) ---
	_lineup_root = Node3D.new()
	_lineup_root.name = "LineupModeRoot"
	add_child(_lineup_root)

	_lineup_pedestal = MeshInstance3D.new()
	_lineup_pedestal.name = "LineupPedestal"
	var lbm := BoxMesh.new()
	lbm.size = Vector3(7.6, 0.12, 1.95)
	_lineup_pedestal.mesh = lbm
	_lineup_pedestal.material_override = ped_mat
	_lineup_pedestal.position = Vector3(0.0, -0.06, 0.0) # Top strictly at Y = 0.000!
	_lineup_root.add_child(_lineup_pedestal)

	var l_trim := MeshInstance3D.new()
	var ltm := BoxMesh.new()
	ltm.size = Vector3(7.72, 0.04, 2.06)
	l_trim.mesh = ltm
	l_trim.material_override = trim_mat
	l_trim.position = Vector3(0.0, -0.105, 0.0)
	_lineup_root.add_child(l_trim)

	# Canonical Lineup Order requested in spec: Vert, Bleu, Rouge, Jaune (wide 1.80m spacing -> zero overlap even in A-pose!)
	var lineup_presets: Array[MawaCharacterConfig] = [PRESET_VERT, PRESET_BLEU, PRESET_ROUGE, PRESET_JAUNE]
	var x_slots: Array[float] = [-2.70, -0.90, 0.90, 2.70]
	_lineup_chars.clear()
	for i in range(lineup_presets.size()):
		var hero := MAWA_CHAR_SCENE.instantiate() as MawaCharacter
		hero.name = "LineupHero_%d_%s" % [i, str(lineup_presets[i].character_id)]
		hero.position = Vector3(x_slots[i], 0.0, 0.0)
		_lineup_root.add_child(hero)
		hero.apply_config(lineup_presets[i])
		_lineup_chars.append(hero)

	# --- CUSTOMIZER ROOT (Single centered hero on circular turntable) ---
	_customizer_root = Node3D.new()
	_customizer_root.name = "CustomizerModeRoot"
	add_child(_customizer_root)

	_single_pedestal = MeshInstance3D.new()
	_single_pedestal.name = "CustomizerPedestal"
	var cym := CylinderMesh.new()
	cym.top_radius = 1.05
	cym.bottom_radius = 1.15
	cym.height = 0.12
	cym.radial_segments = 64
	_single_pedestal.mesh = cym
	_single_pedestal.material_override = ped_mat
	_single_pedestal.position = Vector3(0.0, -0.06, 0.0) # Top strictly at Y = 0.000!
	_customizer_root.add_child(_single_pedestal)

	var c_trim := MeshInstance3D.new()
	var ctm := CylinderMesh.new()
	ctm.top_radius = 1.14
	ctm.bottom_radius = 1.20
	ctm.height = 0.045
	ctm.radial_segments = 64
	c_trim.mesh = ctm
	c_trim.material_override = trim_mat
	c_trim.position = Vector3(0.0, -0.10, 0.0)
	_customizer_root.add_child(c_trim)

	_custom_char = MAWA_CHAR_SCENE.instantiate() as MawaCharacter
	_custom_char.name = "CustomizerHero"
	_custom_char.position = Vector3.ZERO
	_customizer_root.add_child(_custom_char)
	_custom_char.apply_config(PRESET_ROUGE)
	if _custom_char.socket_system != null:
		_custom_char.socket_system.accessory_changed.connect(_on_custom_accessory_changed)

# ==============================================================================
# STUDIO UI (TOP BAR + INFINITE CUSTOMIZER SIDE PANEL)
# ==============================================================================
func _build_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "StudioUILayer"
	add_child(_ui_layer)

	var root_ctl := Control.new()
	root_ctl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(root_ctl)

	# --- TOP STUDIO BAR ---
	var top_bar := PanelContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 16.0
	top_bar.offset_top = 14.0
	top_bar.offset_right = -16.0
	top_bar.offset_bottom = 66.0
	top_bar.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.09, 0.14, 0.88), Color(0.28, 0.36, 0.52, 0.6), 12))
	root_ctl.add_child(top_bar)

	var top_h := HBoxContainer.new()
	top_h.add_theme_constant_override("separation", 10)
	top_bar.add_child(top_h)

	var brand := Label.new()
	brand.text = "  MAWA CHARACTER LAB"
	brand.add_theme_font_size_override("font_size", 16)
	brand.add_theme_color_override("font_color", Color(1.0, 0.86, 0.25, 1.0))
	top_h.add_child(brand)

	var sep1 := VSeparator.new()
	top_h.add_child(sep1)

	_btn_mode_lineup = _make_btn("LINEUP (4 HÉROS)", Color(0.14, 0.42, 0.90))
	_btn_mode_lineup.pressed.connect(func(): set_lab_mode(LabMode.LINEUP))
	top_h.add_child(_btn_mode_lineup)

	_btn_mode_custom = _make_btn("CUSTOMIZER INFINI", Color(0.20, 0.25, 0.34))
	_btn_mode_custom.pressed.connect(func(): set_lab_mode(LabMode.CUSTOMIZER))
	top_h.add_child(_btn_mode_custom)

	var sep2 := VSeparator.new()
	top_h.add_child(sep2)

	# Global Expression Quick Test (works in both Lineup & Customizer!)
	var expr_lbl := Label.new()
	expr_lbl.text = "Expr:"
	expr_lbl.add_theme_font_size_override("font_size", 13)
	expr_lbl.add_theme_color_override("font_color", Color(0.75, 0.82, 0.94))
	top_h.add_child(expr_lbl)

	for e in EXPR_LIST:
		var b := _make_btn(str(e["label"]), Color(0.18, 0.23, 0.33))
		var e_id: int = int(e["id"])
		b.pressed.connect(func(): _apply_expression_active(e_id))
		top_h.add_child(b)

	var sep3 := VSeparator.new()
	top_h.add_child(sep3)

	# Lineup Anim Quick Dropdown
	_lineup_anim_opt = OptionButton.new()
	_lineup_anim_opt.custom_minimum_size = Vector2(130, 32)
	_lineup_anim_opt.add_item("Pose Canonique", 0)
	for i in range(ANIM_LIST.size()):
		_lineup_anim_opt.add_item(str(ANIM_LIST[i]["label"]), i + 1)
	_lineup_anim_opt.item_selected.connect(_on_lineup_anim_selected)
	top_h.add_child(_lineup_anim_opt)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_h.add_child(spacer)

	# Quick Camera Angle Buttons
	for cam_preset in [
		{"lbl": "Face", "yaw": 0.0, "pitch": -0.10},
		{"lbl": "3/4", "yaw": 0.56, "pitch": -0.12},
		{"lbl": "Profil", "yaw": 1.57, "pitch": -0.08},
		{"lbl": "Dos", "yaw": PI, "pitch": -0.10},
	]:
		var cb := _make_btn(str(cam_preset["lbl"]), Color(0.16, 0.20, 0.28))
		var yv: float = float(cam_preset["yaw"])
		var pv: float = float(cam_preset["pitch"])
		cb.pressed.connect(func(): set_camera_angle(yv, pv))
		top_h.add_child(cb)

	# --- BOTTOM HINT BAR ---
	var hint := Label.new()
	hint.text = "Clic gauche : Orbite  •  Molette : Zoom  •  Clic droit : Hauteur  •  Base Mesh & Skeleton3D 100% Partagés"
	hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint.offset_left = 20.0
	hint.offset_top = -34.0
	hint.offset_right = 760.0
	hint.offset_bottom = -10.0
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(0.74, 0.80, 0.90, 0.88))
	root_ctl.add_child(hint)

	# --- RIGHT-DOCKED INFINITE CUSTOMIZER PANEL ---
	_side_panel = PanelContainer.new()
	_side_panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_side_panel.offset_left = -384.0
	_side_panel.offset_top = 78.0
	_side_panel.offset_right = -16.0
	_side_panel.offset_bottom = -16.0
	_side_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.09, 0.14, 0.92), Color(0.28, 0.36, 0.52, 0.65), 14))
	root_ctl.add_child(_side_panel)

	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_side_panel.add_child(scroll)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 10)
	scroll.add_child(vbox)

	# 1. PRESETS & RANDOMIZE
	vbox.add_child(_make_section_header("PRESETS CANONIQUES & GÉNÉRATEUR"))
	var preset_grid := GridContainer.new()
	preset_grid.columns = 4
	preset_grid.add_theme_constant_override("h_separation", 6)
	vbox.add_child(preset_grid)

	for p_info in [
		{"lbl": "ROUGE", "col": Color("#D81E27"), "cfg": PRESET_ROUGE},
		{"lbl": "BLEU", "col": Color("#007BFF"), "cfg": PRESET_BLEU},
		{"lbl": "VERT", "col": Color("#19B832"), "cfg": PRESET_VERT},
		{"lbl": "JAUNE", "col": Color("#D6A800"), "cfg": PRESET_JAUNE},
	]:
		var pb := _make_btn(str(p_info["lbl"]), p_info["col"])
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cfg_ref: MawaCharacterConfig = p_info["cfg"]
		pb.pressed.connect(func(): _load_custom_preset(cfg_ref))
		preset_grid.add_child(pb)

	var btn_rand := _make_btn("RANDOMIZE (COMBINAISON INFINIE)", Color(0.55, 0.24, 0.88))
	btn_rand.custom_minimum_size = Vector2(0, 36)
	btn_rand.pressed.connect(randomize_custom_character)
	vbox.add_child(btn_rand)

	# 2. SKIN PALETTE, ORGANIC VELVET SATIN & PLANCHE 06 FINISHES
	vbox.add_child(_make_section_header("MATIÈRE VELOURS SATINÉ & SKINS (PLANCHE 06)"))
	var skin_grid := GridContainer.new()
	skin_grid.columns = 2
	skin_grid.add_theme_constant_override("h_separation", 8)
	skin_grid.add_theme_constant_override("v_separation", 6)
	vbox.add_child(skin_grid)

	_col_skin_primary = _add_color_picker(skin_grid, "Peau Primaire", Color("#D81E27"), _on_skin_changed)
	_col_skin_shadow = _add_color_picker(skin_grid, "Teinte d'Ombre", Color("#56080E"), _on_skin_changed)
	_col_skin_secondary = _add_color_picker(skin_grid, "Couleur Skin 2", Color("#FFC700"), _on_skin_finish_changed)

	var finish_row := HBoxContainer.new()
	finish_row.add_theme_constant_override("separation", 8)
	vbox.add_child(finish_row)
	var f_lbl := Label.new()
	f_lbl.text = "Matière / Skin :"
	f_lbl.custom_minimum_size = Vector2(118, 0)
	f_lbl.add_theme_font_size_override("font_size", 12)
	finish_row.add_child(f_lbl)
	_opt_skin_mode = OptionButton.new()
	_opt_skin_mode.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for s_lbl in [
		"Velours Satiné (Canonique)",
		"Dégradé Bi-Ton",
		"Métal Satiné Brossé",
		"Camouflage Tactique",
		"Damier Racing",
		"Circuit Cyber Néon",
		"Nébuleuse Cosmique",
		"Veines Élémentaires",
		"Prisme Holographique",
	]:
		_opt_skin_mode.add_item(s_lbl)
	_opt_skin_mode.item_selected.connect(func(_i: int): _on_skin_finish_changed())
	finish_row.add_child(_opt_skin_mode)

	_sld_roughness = _add_slider(vbox, "Velours / Satiné", 0.36, 0.85, 0.01, 0.50, _on_skin_changed)

	var spike_row := HBoxContainer.new()
	vbox.add_child(spike_row)
	_chk_spikes = CheckButton.new()
	_chk_spikes.text = "Pointes Crâniennes"
	_chk_spikes.button_pressed = true
	_chk_spikes.toggled.connect(func(_v: bool): _on_spikes_changed())
	spike_row.add_child(_chk_spikes)

	_sld_spike_scale = _add_slider(vbox, "Échelle Pointes", 0.0, 1.35, 0.05, 1.0, func(_v: float): _on_spikes_changed())

	# 3. HIGH-TOP SNEAKERS MULTI-ZONES
	vbox.add_child(_make_section_header("BASKETS MONTANTES (MULTI-ZONES)"))
	var snk_grid := GridContainer.new()
	snk_grid.columns = 2
	snk_grid.add_theme_constant_override("h_separation", 8)
	snk_grid.add_theme_constant_override("v_separation", 6)
	vbox.add_child(snk_grid)

	_col_snk_upper = _add_color_picker(snk_grid, "Tige (Upper)", Color("#D81E27"), _on_sneaker_changed)
	_col_snk_stripe = _add_color_picker(snk_grid, "Bande en V", Color("#FFC700"), _on_sneaker_changed)
	_col_snk_laces = _add_color_picker(snk_grid, "Lacets", Color("#F5F5F5"), _on_sneaker_changed)
	_col_snk_sole = _add_color_picker(snk_grid, "Semelle", Color("#F5F5F5"), _on_sneaker_changed)
	_sld_snk_metal = _add_slider(vbox, "Métallique Bande V", 0.0, 0.95, 0.05, 0.85, func(_v: float): _on_sneaker_changed())

	# 4. MODULAR SOCKETS
	vbox.add_child(_make_section_header("ACCESSOIRES MODULAIRES (SOCKETS)"))
	var slot_order: Array[int] = [
		MawaAccessoryData.SocketSlot.HEAD_TOP,
		MawaAccessoryData.SocketSlot.FOREHEAD,
		MawaAccessoryData.SocketSlot.EARS,
		MawaAccessoryData.SocketSlot.EYES,
		MawaAccessoryData.SocketSlot.NECK,
		MawaAccessoryData.SocketSlot.NECK_PENDANT,
		MawaAccessoryData.SocketSlot.BACK,
		MawaAccessoryData.SocketSlot.WRISTS,
	]
	for slot_id in slot_order:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		vbox.add_child(row)

		var lbl := Label.new()
		lbl.text = MawaAccessoryData.get_slot_label(slot_id as MawaAccessoryData.SocketSlot)
		lbl.custom_minimum_size = Vector2(118, 0)
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", Color(0.82, 0.88, 0.96))
		row.add_child(lbl)

		var opt := OptionButton.new()
		opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		opt.custom_minimum_size = Vector2(0, 30)
		opt.add_item("— Aucun —", 0)
		var items: Array = _slot_catalog.get(slot_id, [])
		for idx in range(items.size()):
			var acc: MawaAccessoryData = items[idx]
			opt.add_item(acc.display_name, idx + 1)
		var captured_slot: int = slot_id
		opt.item_selected.connect(func(sel_idx: int): _on_slot_option_selected(captured_slot, sel_idx))
		row.add_child(opt)
		_slot_options[slot_id] = opt

	# 5. EXPRESSIONS & ANIMATIONS
	vbox.add_child(_make_section_header("EXPRESSIONS & ANIMATIONS"))
	var mood_row := HBoxContainer.new()
	vbox.add_child(mood_row)
	var m_lbl := Label.new()
	m_lbl.text = "Humeur IDLE :"
	m_lbl.custom_minimum_size = Vector2(118, 0)
	m_lbl.add_theme_font_size_override("font_size", 12)
	mood_row.add_child(m_lbl)
	_opt_mood = OptionButton.new()
	_opt_mood.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_opt_mood.add_item("Déterminé (Rouge/Vert)", 0)
	_opt_mood.add_item("Cool / Sourire (Bleu/Jaune)", 1)
	_opt_mood.item_selected.connect(_on_mood_selected)
	mood_row.add_child(_opt_mood)

	var anim_grid := GridContainer.new()
	anim_grid.columns = 2
	anim_grid.add_theme_constant_override("h_separation", 6)
	anim_grid.add_theme_constant_override("v_separation", 6)
	vbox.add_child(anim_grid)
	for a in ANIM_LIST:
		var ab := _make_btn(str(a["label"]), Color(0.18, 0.24, 0.34))
		ab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var aname: StringName = a["id"]
		ab.pressed.connect(func(): _custom_char.play_anim(aname))
		anim_grid.add_child(ab)

	# 6. EXPORT .TRES RESOURCE
	vbox.add_child(_make_section_header("SAUVEGARDE CONFIGURATION (.TRES)"))
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "Nom du personnage (ex: Cyber Mawa)"
	_name_edit.text = "Custom Mawa"
	_name_edit.custom_minimum_size = Vector2(0, 34)
	vbox.add_child(_name_edit)

	var btn_save := _make_btn("SAUVEGARDER EN .TRES", Color(0.10, 0.62, 0.34))
	btn_save.custom_minimum_size = Vector2(0, 38)
	btn_save.pressed.connect(save_current_preset_tres)
	vbox.add_child(btn_save)

	_status_label = Label.new()
	_status_label.text = "Prêt — Base Mesh unique & Skeleton3D partagé."
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.add_theme_font_size_override("font_size", 11)
	_status_label.add_theme_color_override("font_color", Color(0.65, 0.92, 0.74))
	vbox.add_child(_status_label)

	_sync_customizer_ui_from_character()

# ==============================================================================
# MODE SWITCHING & STUDIO CAMERA ORBIT
# ==============================================================================
func set_lab_mode(new_mode: LabMode) -> void:
	_mode = new_mode
	var is_lineup := (_mode == LabMode.LINEUP)
	_lineup_root.visible = is_lineup
	_customizer_root.visible = not is_lineup
	_side_panel.visible = not is_lineup
	_lineup_anim_opt.visible = is_lineup

	_btn_mode_lineup.add_theme_stylebox_override("normal", _make_btn_style(Color(0.14, 0.48, 0.96) if is_lineup else Color(0.18, 0.22, 0.30)))
	_btn_mode_custom.add_theme_stylebox_override("normal", _make_btn_style(Color(0.14, 0.48, 0.96) if not is_lineup else Color(0.18, 0.22, 0.30)))

	if is_lineup:
		_target_yaw = 0.0
		_target_pitch = -0.10
		_target_dist = 6.35
		_target_focus = Vector3(0.0, 0.82, 0.0)
	else:
		_target_yaw = 0.32
		_target_pitch = -0.10
		_target_dist = 3.25
		_target_focus = Vector3(0.38, 0.80, 0.0) # Offset right so hero sits neatly beside right panel!
		_sync_customizer_ui_from_character()

func set_camera_angle(yaw: float, pitch: float) -> void:
	_target_yaw = yaw
	_target_pitch = clampf(pitch, -1.15, 0.45)

func set_camera_immediate(yaw: float, pitch: float, dist: float, focus: Vector3) -> void:
	_cam_yaw = yaw
	_target_yaw = yaw
	_cam_pitch = pitch
	_target_pitch = pitch
	_cam_dist = dist
	_target_dist = dist
	_cam_target = focus
	_target_focus = focus
	_update_camera_transform(true)

func get_lineup_characters() -> Array[MawaCharacter]:
	return _lineup_chars

func get_custom_character() -> MawaCharacter:
	return _custom_char

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_is_orbiting = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_is_panning = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_target_dist = clampf(_target_dist - 0.35, 1.85, 9.5)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_target_dist = clampf(_target_dist + 0.35, 1.85, 9.5)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _is_orbiting:
			_target_yaw -= mm.relative.x * 0.0075
			_target_pitch = clampf(_target_pitch - mm.relative.y * 0.006, -1.15, 0.45)
		elif _is_panning:
			_target_focus.y = clampf(_target_focus.y + mm.relative.y * 0.0035, 0.35, 1.35)

func _process(delta: float) -> void:
	var t := clampf(delta * 10.0, 0.0, 1.0)
	_cam_yaw = lerp(_cam_yaw, _target_yaw, t)
	_cam_pitch = lerp(_cam_pitch, _target_pitch, t)
	_cam_dist = lerp(_cam_dist, _target_dist, t)
	_cam_target = _cam_target.lerp(_target_focus, t)
	_update_camera_transform(false)

func _update_camera_transform(_snap: bool) -> void:
	if _cam == null:
		return
	var cp := cos(_cam_pitch)
	var offset := Vector3(
		sin(_cam_yaw) * cp,
		-sin(_cam_pitch),
		cos(_cam_yaw) * cp
	) * _cam_dist
	_cam.global_position = _cam_target + offset
	_cam.look_at(_cam_target, Vector3.UP)

# ==============================================================================
# CUSTOMIZER CALLBACKS, RANDOMIZER & .TRES SAVE
# ==============================================================================
func _apply_expression_active(expr_id: int) -> void:
	var e := expr_id as MawaAccessoryData.ExpressionType
	if _mode == LabMode.LINEUP:
		for ch in _lineup_chars:
			ch.set_expression(e)
	else:
		_custom_char.set_expression(e)

func _on_lineup_anim_selected(idx: int) -> void:
	if idx == 0:
		var presets: Array[MawaCharacterConfig] = [PRESET_VERT, PRESET_BLEU, PRESET_ROUGE, PRESET_JAUNE]
		for i in range(min(_lineup_chars.size(), presets.size())):
			_lineup_chars[i].play_anim(presets[i].default_pose)
	elif idx - 1 < ANIM_LIST.size():
		var aname: StringName = ANIM_LIST[idx - 1]["id"]
		for ch in _lineup_chars:
			ch.play_anim(aname)

func _load_custom_preset(cfg: MawaCharacterConfig) -> void:
	_custom_char.apply_config(cfg)
	_sync_customizer_ui_from_character()
	_status_label.text = "Preset chargé : %s" % cfg.display_name

func randomize_custom_character() -> void:
	# Generate harmonious vibrant vinyl toy colors + non-conflicting modular gear!
	var hue := _rng.randf()
	var sat := _rng.randf_range(0.76, 0.96)
	var val := _rng.randf_range(0.78, 0.98)
	var primary := Color.from_hsv(hue, sat, val)
	var shadow := Color.from_hsv(fmod(hue + 0.03, 1.0), clampf(sat + 0.08, 0.0, 1.0), val * 0.42)

	var snk_hue := hue if _rng.randf() < 0.7 else fmod(hue + _rng.randf_range(0.25, 0.55), 1.0)
	var snk_upper := Color.from_hsv(snk_hue, _rng.randf_range(0.72, 0.95), _rng.randf_range(0.75, 0.96))
	var use_gold_stripe := _rng.randf() < 0.35
	var snk_stripe := Color("#FFC700") if use_gold_stripe else Color(1.0, 1.0, 1.0, 1.0)
	var snk_metal := 0.85 if use_gold_stripe else 0.0

	_custom_char.set_skin_palette(primary, shadow, _rng.randf_range(0.46, 0.58))
	var rand_mode := 0 if _rng.randf() < 0.55 else _rng.randi_range(1, 8)
	var rand_sec := Color.from_hsv(fmod(hue + _rng.randf_range(0.25, 0.60), 1.0), 0.90, 0.96)
	_custom_char.set_skin_finish(rand_mode, rand_sec)
	_custom_char.set_sneaker_palette(snk_upper, snk_stripe, Color.WHITE, Color(0.96, 0.96, 0.96), snk_metal)
	_custom_char.set_spikes(_rng.randf() < 0.90, _rng.randf_range(0.75, 1.15))

	_custom_char.socket_system.clear_all(true) # Keep sneakers equipped on ground
	# Randomly pick valid modular gear across slots (anti-conflict handled automatically by socket_system!)
	for slot_id in _slot_catalog.keys():
		if _rng.randf() < 0.52:
			var arr: Array = _slot_catalog[slot_id]
			var pick: MawaAccessoryData = arr[_rng.randi_range(0, arr.size() - 1)]
			_custom_char.equip_accessory(pick)

	var moods: Array[StringName] = [&"cool", &"determined"]
	_custom_char.facial_controller.set_idle_mood(moods[_rng.randi_range(0, 1)])
	_custom_char.current_idle_mood = moods[_rng.randi_range(0, 1)]
	var poses: Array[StringName] = [&"idle_crossed_arms", &"idle_fighter", &"idle_a_pose", &"victory"]
	_custom_char.play_anim(poses[_rng.randi_range(0, poses.size() - 1)])
	_custom_char.set_expression(MawaAccessoryData.ExpressionType.IDLE)

	_name_edit.text = "Mawa Custom %d" % _rng.randi_range(100, 999)
	_sync_customizer_ui_from_character()
	_status_label.text = "Nouvelle combinaison infinie générée !"

func save_current_preset_tres(custom_path_override: String = "") -> String:
	var raw_name := _name_edit.text.strip_edges()
	if raw_name.is_empty():
		raw_name = "Custom Mawa"
	var slug := raw_name.to_lower()
	var safe_slug := ""
	for i in range(slug.length()):
		var ch := slug.substr(i, 1)
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			safe_slug += ch
		elif ch == " " or ch == "-" or ch == "_":
			safe_slug += "_"
	if safe_slug.is_empty():
		safe_slug = "custom_mawa"

	var target_path := custom_path_override if not custom_path_override.is_empty() else ("res://characters/presets/custom_%s.tres" % safe_slug)
	var cfg := _custom_char.export_current_config(raw_name)
	var err := ResourceSaver.save(cfg, target_path)
	if err == OK:
		_status_label.add_theme_color_override("font_color", Color(0.55, 0.96, 0.68))
		_status_label.text = "Sauvegardé avec succès :\n%s" % target_path
	else:
		_status_label.add_theme_color_override("font_color", Color(1.0, 0.50, 0.48))
		_status_label.text = "Erreur d'export (%d) : %s" % [err, target_path]
	return target_path

func _on_skin_changed(_unused: Variant = null) -> void:
	if _syncing_ui:
		return
	_custom_char.set_skin_palette(_col_skin_primary.color, _col_skin_shadow.color, _sld_roughness.value)

func _on_skin_finish_changed(_unused: Variant = null) -> void:
	if _syncing_ui:
		return
	_custom_char.set_skin_finish(_opt_skin_mode.selected, _col_skin_secondary.color)

func _on_spikes_changed() -> void:
	if _syncing_ui:
		return
	_custom_char.set_spikes(_chk_spikes.button_pressed, _sld_spike_scale.value)

func _on_sneaker_changed(_unused: Variant = null) -> void:
	if _syncing_ui:
		return
	_custom_char.set_sneaker_palette(
		_col_snk_upper.color,
		_col_snk_stripe.color,
		_col_snk_laces.color,
		_col_snk_sole.color,
		_sld_snk_metal.value
	)

func _on_mood_selected(idx: int) -> void:
	if _syncing_ui:
		return
	var m: StringName = &"determined" if idx == 0 else &"cool"
	_custom_char.current_idle_mood = m
	_custom_char.facial_controller.set_idle_mood(m)

func _on_slot_option_selected(slot_id: int, sel_idx: int) -> void:
	if _syncing_ui:
		return
	if sel_idx <= 0:
		_custom_char.unequip_slot(slot_id as MawaAccessoryData.SocketSlot)
	else:
		var items: Array = _slot_catalog.get(slot_id, [])
		if sel_idx - 1 < items.size():
			_custom_char.equip_accessory(items[sel_idx - 1])

func _on_custom_accessory_changed(_slot: int, _item: MawaAccessoryData) -> void:
	_sync_slot_dropdowns()

func _sync_customizer_ui_from_character() -> void:
	if _custom_char == null or _col_skin_primary == null:
		return
	_syncing_ui = true
	_col_skin_primary.color = _custom_char.current_skin_primary
	_col_skin_shadow.color = _custom_char.current_skin_shadow
	_col_skin_secondary.color = _custom_char.current_skin_secondary
	_opt_skin_mode.select(clampi(_custom_char.current_skin_mode, 0, 8))
	_sld_roughness.value = _custom_char.current_skin_roughness
	_chk_spikes.button_pressed = _custom_char.current_spikes_enabled
	_sld_spike_scale.value = _custom_char.current_spike_scale
	_col_snk_upper.color = _custom_char.current_sneaker_upper
	_col_snk_stripe.color = _custom_char.current_sneaker_stripe
	_col_snk_laces.color = _custom_char.current_sneaker_laces
	_col_snk_sole.color = _custom_char.current_sneaker_sole
	_sld_snk_metal.value = _custom_char.current_sneaker_stripe_metallic
	_opt_mood.select(0 if _custom_char.current_idle_mood == &"determined" else 1)
	_syncing_ui = false
	_sync_slot_dropdowns()

func _sync_slot_dropdowns() -> void:
	if _custom_char == null or _custom_char.socket_system == null:
		return
	_syncing_ui = true
	for slot_id in _slot_options.keys():
		var opt: OptionButton = _slot_options[slot_id]
		var equipped: MawaAccessoryData = _custom_char.socket_system.get_equipped_item(slot_id)
		if equipped == null:
			opt.select(0)
		else:
			var items: Array = _slot_catalog.get(slot_id, [])
			var found := 0
			for i in range(items.size()):
				if (items[i] as MawaAccessoryData).id == equipped.id:
					found = i + 1
					break
			opt.select(found)
	_syncing_ui = false

# ==============================================================================
# UI HELPERS (DESIGN TOKENS, ACCESSIBLE CONTRAST & CLEAN LAYOUT)
# ==============================================================================
func _make_panel_style(bg: Color, border: Color, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb

func _make_btn_style(col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	return sb

func _make_btn(label_text: String, bg: Color) -> Button:
	var b := Button.new()
	b.text = label_text
	b.custom_minimum_size = Vector2(0, 32)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_stylebox_override("normal", _make_btn_style(bg))
	b.add_theme_stylebox_override("hover", _make_btn_style(bg.lightened(0.14)))
	b.add_theme_stylebox_override("pressed", _make_btn_style(bg.darkened(0.14)))
	return b

func _make_section_header(title: String) -> Label:
	var l := Label.new()
	l.text = title
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", Color(0.56, 0.78, 1.0))
	return l

func _add_color_picker(parent: Control, title: String, initial: Color, cb: Callable) -> ColorPickerButton:
	var box := HBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(box)
	var lbl := Label.new()
	lbl.text = title
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", Color(0.86, 0.90, 0.96))
	box.add_child(lbl)
	var cp := ColorPickerButton.new()
	cp.color = initial
	cp.custom_minimum_size = Vector2(46, 28)
	cp.color_changed.connect(cb)
	box.add_child(cp)
	return cp

func _add_slider(parent: Control, title: String, min_v: float, max_v: float, step_v: float, init_v: float, cb: Callable) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var lbl := Label.new()
	lbl.text = title
	lbl.custom_minimum_size = Vector2(126, 0)
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", Color(0.84, 0.89, 0.96))
	row.add_child(lbl)
	var sld := HSlider.new()
	sld.min_value = min_v
	sld.max_value = max_v
	sld.step = step_v
	sld.value = init_v
	sld.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sld.value_changed.connect(cb)
	row.add_child(sld)
	return sld
