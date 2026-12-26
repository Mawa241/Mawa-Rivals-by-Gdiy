extends VBoxContainer
class_name CustomizationStudio

signal profile_changed
signal toast_requested(msg: String)
signal history_requested

var _preview_3d: PawnPreview3D
var _char_name_lbl: Label
var _coins_lbl: Label
var _level_lbl: Label
var _xp_bar: ProgressBar
var _pseudo_edit: LineEdit
var _preview_banner: PanelContainer
var _preview_banner_lbl: Label

var _mascot_btns: Dictionary = {}
var _planche_btns: Dictionary = {}
var _subslot_row: HBoxContainer
var _subslot_btns: Dictionary = {}
var _variant_bar: PanelContainer
var _variant_row: HBoxContainer
var _color_editor_panel: PanelContainer
var _hue_slider: HSlider
var _sat_slider: HSlider
var _val_slider: HSlider
var _custom_color_toggle: Button
var _items_grid: GridContainer
var _detail_panel: PanelContainer
var _detail_title: Label
var _detail_meta: Label
var _detail_action_btn: Button
var _looks_row: HBoxContainer
var _look_name_edit: LineEdit

# Interactive state
var _active_planche: int = 1
var _active_slot: String = "head"
var _mirror_arms: bool = true
var _selected_look_idx: int = 0
var _preview_override: Dictionary = {} # Non-empty when previewing a locked item or full collection before equipping!
var _preview_label: String = ""
var _inspected_item: Dictionary = {}
var _suppress_slider_cb: bool = false

func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 6)
	_build_studio_ui()
	refresh_studio()

func _build_studio_ui() -> void:
	var cols := HBoxContainer.new()
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 12)
	add_child(cols)

	# ==========================================================================
	# LEFT COLUMN: LIVE 3D HERO STAGE + 4 MASCOTS + CAMERA + EMOTES + LOOKS
	# ==========================================================================
	var left_card := PanelContainer.new()
	left_card.custom_minimum_size = Vector2(404, 0)
	left_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.10, 0.08, 0.42, 0.96), UITheme.COL_BORDER_GOLD, 20, 3, 12, 8, 10
	))
	cols.add_child(left_card)

	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 5)
	left_card.add_child(lv)

	# 1. Core 4 Mascots selector strip (BLEU, ROUGE, VERT, JAUNE) + cycle extras
	var masc_row := HBoxContainer.new()
	masc_row.alignment = BoxContainer.ALIGNMENT_CENTER
	masc_row.add_theme_constant_override("separation", 6)
	lv.add_child(masc_row)

	_mascot_btns.clear()
	for i in range(4):
		var cinfo := GameState.CHARACTERS[i]
		var mb := Button.new()
		mb.text = str(cinfo["char_id"]).to_upper()
		mb.custom_minimum_size = Vector2(76, 32)
		var idx_copy := i
		mb.pressed.connect(func():
			AudioManager.play_sfx("click")
			_clear_preview_override()
			GameState.set_slot0_character(idx_copy)
			GameState.save_player_profile()
			refresh_studio()
			profile_changed.emit()
			if _preview_3d != null:
				_preview_3d.play_equip_reaction("happy")
		)
		masc_row.add_child(mb)
		_mascot_btns[i] = mb

	var more_btn := Button.new()
	more_btn.text = "+"
	more_btn.tooltip_text = "Autres couleurs de base"
	more_btn.custom_minimum_size = Vector2(36, 32)
	UITheme.style_purple_button(more_btn, 14, 12)
	more_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_clear_preview_override()
		var idx := posmod(int(GameState.player_profile.get("avatar_index", 0)) + 1, GameState.CHARACTERS.size())
		GameState.set_slot0_character(idx)
		GameState.save_player_profile()
		refresh_studio()
		profile_changed.emit()
	)
	masc_row.add_child(more_btn)

	# Title + Coins + Level compact header
	var id_row := HBoxContainer.new()
	id_row.alignment = BoxContainer.ALIGNMENT_CENTER
	id_row.add_theme_constant_override("separation", 8)
	lv.add_child(id_row)

	_char_name_lbl = Label.new()
	_char_name_lbl.text = "BlueMaster • BLEU"
	_char_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_label_style(_char_name_lbl, 14, Color(1.0, 0.92, 0.40), true, 2)
	id_row.add_child(_char_name_lbl)

	var coin_pill := PanelContainer.new()
	coin_pill.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.32, 0.22, 0.04, 0.95), UITheme.COL_BORDER_GOLD, 12, 2, 8, 2, 2
	))
	id_row.add_child(coin_pill)
	_coins_lbl = Label.new()
	_coins_lbl.text = "💰 1200"
	UITheme.apply_label_style(_coins_lbl, 13, Color(1.0, 0.92, 0.34), true, 2)
	coin_pill.add_child(_coins_lbl)

	# 2. Live 3D Studio Viewport with free 360° drag + wheel/pinch zoom + camera preset buttons!
	var stage_holder := Control.new()
	stage_holder.custom_minimum_size = Vector2(376, 224)
	stage_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_holder.clip_contents = true
	lv.add_child(stage_holder)

	var stage_bg := Panel.new()
	stage_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_bg.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.06, 0.12, 0.36, 0.88), Color(0.24, 0.72, 1.0, 0.72), 16, 2, 0, 0, 0
	))
	stage_holder.add_child(stage_bg)

	var podium := TextureRect.new()
	if ResourceLoader.exists("res://assets/ui/podium_stage.png"):
		podium.texture = load("res://assets/ui/podium_stage.png")
	podium.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	podium.offset_top = -92
	podium.offset_bottom = 14
	podium.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	podium.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	podium.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_holder.add_child(podium)

	_preview_3d = PawnPreview3D.new()
	_preview_3d.configure_preview(420, true, true)
	_preview_3d.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_preview_3d.offset_top = 12
	_preview_3d.offset_bottom = 12
	stage_holder.add_child(_preview_3d)

	# Floating Preview-Mode Banner (when previewing a locked item or full set!)
	_preview_banner = PanelContainer.new()
	_preview_banner.visible = false
	_preview_banner.position = Vector2(8, 6)
	_preview_banner.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.42, 0.12, 0.72, 0.94), UITheme.COL_BORDER_GOLD, 12, 2, 8, 3, 4
	))
	stage_holder.add_child(_preview_banner)
	var pb_row := HBoxContainer.new()
	pb_row.add_theme_constant_override("separation", 6)
	_preview_banner.add_child(pb_row)
	_preview_banner_lbl = Label.new()
	_preview_banner_lbl.text = "👁 APERÇU"
	UITheme.apply_label_style(_preview_banner_lbl, 11, Color(1.0, 0.94, 0.44), true, 2)
	pb_row.add_child(_preview_banner_lbl)
	var pb_x := Button.new()
	pb_x.text = "✕"
	pb_x.custom_minimum_size = Vector2(24, 22)
	UITheme.style_red_button(pb_x, 11, 8)
	pb_x.pressed.connect(func():
		AudioManager.play_sfx("click")
		_clear_preview_override()
		_update_preview_mesh()
	)
	pb_row.add_child(pb_x)

	# Floating Zoom +/- and Reset controls on right edge of 3D stage
	var cam_col := VBoxContainer.new()
	cam_col.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	cam_col.offset_left = -42
	cam_col.offset_right = -6
	cam_col.offset_top = 8
	cam_col.add_theme_constant_override("separation", 4)
	stage_holder.add_child(cam_col)

	for cbtn_spec in [
		["+", "Zoom avant", func(): _preview_3d.adjust_zoom(-0.32)],
		["−", "Zoom arrière", func(): _preview_3d.adjust_zoom(0.32)],
		["↺", "Réinitialiser vue", func(): _preview_3d.reset_rotation()],
		["⟲", "Tourner 90°", func(): _preview_3d.rotate_by_degrees(90.0)],
	]:
		var cb := Button.new()
		cb.text = cbtn_spec[0]
		cb.tooltip_text = cbtn_spec[1]
		cb.custom_minimum_size = Vector2(34, 30)
		UITheme.style_button(cb, Color(0.14, 0.12, 0.48, 0.90), UITheme.COL_CYAN_TOP, 10, 14)
		cb.pressed.connect(func():
			AudioManager.play_sfx("click")
			cbtn_spec[2].call()
		)
		cam_col.add_child(cb)

	# Camera Zone Quick Presets + Emote Test Strip
	var cam_em_row := HBoxContainer.new()
	cam_em_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cam_em_row.add_theme_constant_override("separation", 4)
	lv.add_child(cam_em_row)
	for pspec in [["Corps", "full"], ["Tête", "head"], ["Dos", "back"], ["Pieds", "feet"]]:
		var b := Button.new()
		b.text = pspec[0]
		b.custom_minimum_size = Vector2(54, 26)
		UITheme.style_button(b, Color(0.15, 0.14, 0.48), Color(0.42, 0.62, 1.0), 9, 11)
		var pk: String = pspec[1]
		b.pressed.connect(func():
			AudioManager.play_sfx("click")
			_preview_3d.set_camera_preset(pk)
		)
		cam_em_row.add_child(b)
	for espec in [["Joie", "happy"], ["Cool", "smug"], ["Grr!", "angry"], ["Wow!", "surprised"]]:
		var eb := Button.new()
		eb.text = espec[0]
		eb.tooltip_text = "Tester expression : %s" % espec[0]
		eb.custom_minimum_size = Vector2(44, 26)
		UITheme.style_button(eb, Color(0.24, 0.14, 0.56), UITheme.COL_BORDER_GOLD, 9, 10)
		var ex: String = espec[1]
		eb.pressed.connect(func():
			var ch := GameState.get_character(int(GameState.player_profile.get("avatar_index", 0)))
			AudioManager.play_gibberish(str(ch["char_id"]), ex)
			_preview_3d.play_equip_reaction(ex)
		)
		cam_em_row.add_child(eb)

	# 3. Saved Outfits ("MES TENUES": LOOK_01 .. LOOK_05)
	var looks_box := PanelContainer.new()
	looks_box.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.14, 0.10, 0.48, 0.92), Color(0.44, 0.56, 1.0, 0.85), 14, 2, 8, 6, 3
	))
	lv.add_child(looks_box)
	var lkv := VBoxContainer.new()
	lkv.add_theme_constant_override("separation", 4)
	looks_box.add_child(lkv)

	var lk_hdr := HBoxContainer.new()
	lk_hdr.add_theme_constant_override("separation", 6)
	lkv.add_child(lk_hdr)
	var lk_lbl := Label.new()
	lk_lbl.text = "TENUES FAVORITES"
	lk_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_label_style(lk_lbl, 11, Color(1.0, 0.90, 0.36), true, 2)
	lk_hdr.add_child(lk_lbl)

	_look_name_edit = LineEdit.new()
	_look_name_edit.placeholder_text = "Nom tenue..."
	_look_name_edit.max_length = 16
	_look_name_edit.custom_minimum_size = Vector2(110, 26)
	_look_name_edit.add_theme_font_size_override("font_size", 12)
	lk_hdr.add_child(_look_name_edit)

	var save_lk_btn := Button.new()
	save_lk_btn.text = "💾 Sauver"
	save_lk_btn.custom_minimum_size = Vector2(82, 26)
	UITheme.style_green_button(save_lk_btn, 11, 9)
	save_lk_btn.pressed.connect(func():
		AudioManager.play_sfx("gift")
		GameState.save_current_to_look(_selected_look_idx, _look_name_edit.text)
		refresh_studio()
		toast_requested.emit("Tenue enregistrée dans %s !" % str(GameState.get_saved_looks()[_selected_look_idx]["name"]))
	)
	lk_hdr.add_child(save_lk_btn)

	_looks_row = HBoxContainer.new()
	_looks_row.add_theme_constant_override("separation", 4)
	lkv.add_child(_looks_row)

	# 4. Quick actions + Pseudo + XP + Save Profile row
	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 6)
	lv.add_child(act_row)

	var rand_btn := Button.new()
	rand_btn.text = "🎲 ALÉATOIRE"
	rand_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rand_btn.custom_minimum_size = Vector2(0, 32)
	UITheme.style_cyan_button(rand_btn, 12, 12)
	rand_btn.pressed.connect(func():
		AudioManager.play_sfx("gift")
		_clear_preview_override()
		GameState.randomize_player_cosmetics()
		refresh_studio()
		profile_changed.emit()
		_preview_3d.play_equip_reaction("happy")
		toast_requested.emit("Style aléatoire généré !")
	)
	act_row.add_child(rand_btn)

	var def_btn := Button.new()
	def_btn.text = "↺ DÉFAUT"
	def_btn.custom_minimum_size = Vector2(96, 32)
	UITheme.style_purple_button(def_btn, 12, 12)
	def_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_clear_preview_override()
		GameState.reset_player_cosmetics()
		refresh_studio()
		profile_changed.emit()
		_preview_3d.reset_rotation()
		toast_requested.emit("Tenue d'origine rétablie !")
	)
	act_row.add_child(def_btn)

	var hist_btn := Button.new()
	hist_btn.text = "📊"
	hist_btn.tooltip_text = "Historique des parties"
	hist_btn.custom_minimum_size = Vector2(40, 32)
	UITheme.style_button(hist_btn, Color(0.18, 0.16, 0.56), UITheme.COL_CYAN_TOP, 12, 14)
	hist_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		history_requested.emit()
	)
	act_row.add_child(hist_btn)

	var prof_row := HBoxContainer.new()
	prof_row.add_theme_constant_override("separation", 6)
	lv.add_child(prof_row)

	_pseudo_edit = LineEdit.new()
	_pseudo_edit.placeholder_text = "Pseudo..."
	_pseudo_edit.max_length = 16
	_pseudo_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pseudo_edit.custom_minimum_size = Vector2(0, 34)
	_pseudo_edit.add_theme_font_size_override("font_size", 15)
	prof_row.add_child(_pseudo_edit)

	var save_prof_btn := Button.new()
	save_prof_btn.text = "SAUVEGARDER"
	save_prof_btn.custom_minimum_size = Vector2(138, 34)
	UITheme.style_gold_button(save_prof_btn, 14, 14)
	save_prof_btn.pressed.connect(func():
		AudioManager.play_sfx("gift")
		var ps := _pseudo_edit.text.strip_edges()
		if not ps.is_empty():
			GameState.player_profile["pseudo"] = ps.substr(0, 16)
		GameState.save_player_profile()
		refresh_studio()
		profile_changed.emit()
		toast_requested.emit("Style & profil enregistrés !")
	)
	prof_row.add_child(save_prof_btn)

	var xp_row := HBoxContainer.new()
	xp_row.add_theme_constant_override("separation", 8)
	lv.add_child(xp_row)
	_level_lbl = Label.new()
	_level_lbl.text = "Niv. 2"
	UITheme.apply_label_style(_level_lbl, 11, Color(0.76, 0.94, 1.0), true, 1)
	xp_row.add_child(_level_lbl)
	_xp_bar = ProgressBar.new()
	_xp_bar.min_value = 0
	_xp_bar.max_value = 250
	_xp_bar.value = 120
	_xp_bar.show_percentage = false
	_xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_xp_bar.custom_minimum_size = Vector2(0, 10)
	xp_row.add_child(_xp_bar)

	# ==========================================================================
	# RIGHT COLUMN: 8 PLANCHES BROWSER + SUB-SLOTS + VARIANTS + ITEMS + DETAIL
	# ==========================================================================
	var right_card := PanelContainer.new()
	right_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.10, 0.08, 0.42, 0.96), Color(0.42, 0.60, 1.0, 0.95), 20, 3, 12, 8, 10
	))
	cols.add_child(right_card)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 6)
	right_card.add_child(rv)

	# 1. The 8 Planches Top Tabs (2 rows x 4 clean wide tabs so every label reads cleanly!)
	var planches_grid := GridContainer.new()
	planches_grid.columns = 4
	planches_grid.add_theme_constant_override("h_separation", 6)
	planches_grid.add_theme_constant_override("v_separation", 5)
	rv.add_child(planches_grid)

	_planche_btns.clear()
	for p in CustomizationCatalog.PLANCHES:
		var pb := Button.new()
		pb.text = str(p["short"])
		pb.tooltip_text = str(p["name"])
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.custom_minimum_size = Vector2(0, 32)
		var pid: int = int(p["id"])
		pb.pressed.connect(func():
			AudioManager.play_sfx("click")
			select_planche(pid)
		)
		planches_grid.add_child(pb)
		_planche_btns[pid] = pb

	# 2. Sub-Slot Navigation Row (+ Arm Symmetry toggle on Planche 3 / FX Quality on Planche 7)
	_subslot_row = HBoxContainer.new()
	_subslot_row.add_theme_constant_override("separation", 6)
	rv.add_child(_subslot_row)

	# 3. Variant Color Bar (for selected/equipped item's color & material variants!)
	_variant_bar = PanelContainer.new()
	_variant_bar.visible = false
	_variant_bar.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.14, 0.12, 0.50, 0.92), Color(0.56, 0.72, 1.0, 0.80), 12, 2, 10, 5, 2
	))
	rv.add_child(_variant_bar)
	_variant_row = HBoxContainer.new()
	_variant_row.add_theme_constant_override("separation", 6)
	_variant_bar.add_child(_variant_row)

	# 4. Planche 06 Custom Color & HSV Sliders Panel (Teinte / Saturation / Luminosité!)
	_color_editor_panel = PanelContainer.new()
	_color_editor_panel.visible = false
	_color_editor_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.14, 0.10, 0.48, 0.94), UITheme.COL_CYAN_TOP, 14, 2, 10, 6, 3
	))
	rv.add_child(_color_editor_panel)
	_build_color_editor_controls()

	# 5. Scrollable Modular Item Grid
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	rv.add_child(scroll)

	_items_grid = GridContainer.new()
	_items_grid.columns = 4
	_items_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_items_grid.add_theme_constant_override("h_separation", 8)
	_items_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(_items_grid)

	# 6. Selected Item Details & Cosmetic-Only Guarantee Footer Bar
	_detail_panel = PanelContainer.new()
	_detail_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.13, 0.09, 0.44, 0.96), UITheme.COL_BORDER_GOLD, 14, 2, 12, 6, 4
	))
	rv.add_child(_detail_panel)
	var drow := HBoxContainer.new()
	drow.add_theme_constant_override("separation", 10)
	_detail_panel.add_child(drow)
	var dv := VBoxContainer.new()
	dv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dv.add_theme_constant_override("separation", 2)
	drow.add_child(dv)
	_detail_title = Label.new()
	_detail_title.text = "Personnalisation 3D Modulaire — 100% Cosmétique"
	UITheme.apply_label_style(_detail_title, 13, Color(1.0, 0.92, 0.42), true, 2)
	dv.add_child(_detail_title)
	_detail_meta = Label.new()
	_detail_meta.text = "Sélectionne un accessoire pour l'essayer en temps réel sur ton héros !"
	_detail_meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_label_style(_detail_meta, 11, Color(0.86, 0.92, 1.0), false, 1)
	dv.add_child(_detail_meta)

	_detail_action_btn = Button.new()
	_detail_action_btn.text = "ÉQUIPER"
	_detail_action_btn.custom_minimum_size = Vector2(156, 40)
	_detail_action_btn.visible = false
	UITheme.style_gold_button(_detail_action_btn, 14, 14)
	_detail_action_btn.pressed.connect(_on_detail_action_pressed)
	drow.add_child(_detail_action_btn)

func _build_color_editor_controls() -> void:
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 5)
	_color_editor_panel.add_child(cv)

	var top_r := HBoxContainer.new()
	top_r.add_theme_constant_override("separation", 8)
	cv.add_child(top_r)
	var title := Label.new()
	title.text = "COULEUR PERSONNALISÉE (Teinte • Saturation • Luminosité)"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_label_style(title, 11, Color(1.0, 0.92, 0.40), true, 1)
	top_r.add_child(title)

	_custom_color_toggle = Button.new()
	_custom_color_toggle.text = "Couleur Origine"
	_custom_color_toggle.custom_minimum_size = Vector2(138, 26)
	UITheme.style_purple_button(_custom_color_toggle, 11, 10)
	_custom_color_toggle.pressed.connect(func():
		AudioManager.play_sfx("click")
		var cur := GameState.get_equipped_cosmetics()
		var next_en := not bool(cur.get("custom_color_enabled", false))
		var c := Color.from_hsv(_hue_slider.value, _sat_slider.value, _val_slider.value)
		GameState.set_custom_body_color(next_en, c, c.lightened(0.28))
		refresh_studio()
		profile_changed.emit()
	)
	top_r.add_child(_custom_color_toggle)

	# 12 quick color swatches!
	var sw_row := HBoxContainer.new()
	sw_row.add_theme_constant_override("separation", 5)
	cv.add_child(sw_row)
	for sw in CustomizationCatalog.COLOR_PALETTE_SWATCHES:
		var sb := Button.new()
		sb.custom_minimum_size = Vector2(28, 24)
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sb.tooltip_text = str(sw["name"])
		var col: Color = sw["color"]
		var acc: Color = sw["accent"]
		UITheme.style_button(sb, col, acc, 10, 10)
		sb.pressed.connect(func():
			AudioManager.play_sfx("click")
			GameState.set_custom_body_color(true, col, acc)
			refresh_studio()
			profile_changed.emit()
		)
		sw_row.add_child(sb)

	# 3 compact HSV sliders in 1 row!
	var sl_row := HBoxContainer.new()
	sl_row.add_theme_constant_override("separation", 10)
	cv.add_child(sl_row)
	for sdef in [["Teinte", "h"], ["Sat.", "s"], ["Lum.", "v"]]:
		var hb := HBoxContainer.new()
		hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_theme_constant_override("separation", 4)
		sl_row.add_child(hb)
		var lb := Label.new()
		lb.text = sdef[0]
		UITheme.apply_label_style(lb, 11, Color(0.86, 0.94, 1.0), false, 1)
		hb.add_child(lb)
		var sl := HSlider.new()
		sl.min_value = 0.0 if sdef[1] == "h" else 0.15
		sl.max_value = 1.0
		sl.step = 0.02
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.value_changed.connect(func(_v: float): _on_hsv_changed())
		hb.add_child(sl)
		if sdef[1] == "h":
			_hue_slider = sl
		elif sdef[1] == "s":
			_sat_slider = sl
		else:
			_val_slider = sl

func _on_hsv_changed() -> void:
	if _suppress_slider_cb:
		return
	var c := Color.from_hsv(_hue_slider.value, _sat_slider.value, _val_slider.value)
	var acc := Color.from_hsv(fmod(_hue_slider.value + 0.08, 1.0), clampf(_sat_slider.value * 0.95, 0.4, 1.0), 1.0)
	GameState.set_custom_body_color(true, c, acc)
	_update_preview_mesh()
	profile_changed.emit()

func _clear_preview_override() -> void:
	_preview_override.clear()
	_preview_label = ""
	if _preview_banner != null:
		_preview_banner.visible = false

func _update_preview_mesh() -> void:
	if _preview_3d == null:
		return
	var ch := GameState.get_character(int(GameState.player_profile.get("avatar_index", 0)))
	var cos_to_show := _preview_override if not _preview_override.is_empty() else GameState.get_equipped_cosmetics()
	_preview_3d.set_preview_character(str(ch["char_id"]), cos_to_show, false, true)
	if _preview_banner != null:
		_preview_banner.visible = not _preview_override.is_empty()
		if _preview_banner.visible:
			_preview_banner_lbl.text = "👁 APERÇU : %s" % _preview_label

func select_planche(pid: int) -> void:
	var idx := clampi(pid - 1, 0, CustomizationCatalog.PLANCHES.size() - 1)
	var p: Dictionary = CustomizationCatalog.PLANCHES[idx]
	var pslots: Array = p["slots"]
	var pcam: String = str(p["cam"])
	_clear_preview_override()
	_active_planche = int(p["id"])
	_active_slot = str(pslots[0])
	_inspected_item = {}
	if _preview_3d != null:
		_preview_3d.set_camera_preset(pcam)
	refresh_studio()

func refresh_studio() -> void:
	var sel_idx := int(GameState.player_profile.get("avatar_index", 0))
	var ch := GameState.get_character(sel_idx)
	var equipped := GameState.get_equipped_cosmetics()

	# Mascot pills
	for i_raw in _mascot_btns:
		var i: int = int(i_raw)
		var mb: Button = _mascot_btns[i_raw]
		var ci := GameState.CHARACTERS[i]
		var col: Color = ci["color"]
		var is_sel: bool = (i == sel_idx)
		UITheme.style_button(mb, col if is_sel else col.darkened(0.45), UITheme.COL_BORDER_GOLD if is_sel else col.lightened(0.25), 12, 12)

	if _char_name_lbl != null:
		_char_name_lbl.text = "%s • %s" % [str(ch["name"]), str(ch["title"])]
	if _coins_lbl != null:
		_coins_lbl.text = "💰 %d" % GameState.get_mawa_coins()
	if _pseudo_edit != null and _pseudo_edit.text.is_empty():
		_pseudo_edit.text = GameState.get_player_pseudo()
	if _level_lbl != null:
		var xp := int(GameState.player_profile.get("xp", 250))
		_level_lbl.text = "Niv. %d • %d XP" % [GameState.get_player_level(), xp]
		_xp_bar.value = xp % 250

	_update_preview_mesh()
	_refresh_saved_looks_bar()
	_refresh_planche_tabs()
	_refresh_subslot_tabs()
	_refresh_color_editor(equipped)
	_refresh_items_grid(equipped)
	_refresh_variant_and_detail(equipped)

func _refresh_saved_looks_bar() -> void:
	if _looks_row == null:
		return
	for c in _looks_row.get_children():
		c.queue_free()
	var looks := GameState.get_saved_looks()
	_selected_look_idx = clampi(_selected_look_idx, 0, maxi(0, looks.size() - 1))
	for i in range(looks.size()):
		var lk: Dictionary = looks[i]
		var lb := Button.new()
		lb.text = str(lk.get("name", "LOOK %d" % (i + 1)))
		lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lb.custom_minimum_size = Vector2(0, 28)
		var is_sel := (i == _selected_look_idx)
		if is_sel:
			UITheme.style_gold_button(lb, 11, 10)
		else:
			UITheme.style_button(lb, Color(0.18, 0.12, 0.50), Color(0.48, 0.56, 0.96), 10, 11)
		var idx_c := i
		lb.pressed.connect(func():
			AudioManager.play_sfx("gift")
			_clear_preview_override()
			_selected_look_idx = idx_c
			_look_name_edit.text = str(lk.get("name", ""))
			var res := GameState.apply_saved_look(idx_c)
			refresh_studio()
			profile_changed.emit()
			if _preview_3d != null:
				_preview_3d.play_equip_reaction("happy")
			if bool(res.get("ok", false)):
				toast_requested.emit("Tenue « %s » équipée !" % str(res.get("name", "")))
		)
		_looks_row.add_child(lb)
	if _look_name_edit != null and _selected_look_idx < looks.size() and _look_name_edit.text.is_empty():
		_look_name_edit.text = str(looks[_selected_look_idx].get("name", ""))

func _refresh_planche_tabs() -> void:
	for pid_raw in _planche_btns:
		var pb: Button = _planche_btns[pid_raw]
		if int(pid_raw) == _active_planche:
			UITheme.style_gold_button(pb, 13, 12)
		else:
			UITheme.style_button(pb, Color(0.16, 0.14, 0.54), Color(0.42, 0.58, 1.0), 12, 13)

func _refresh_subslot_tabs() -> void:
	for c in _subslot_row.get_children():
		c.queue_free()
	_subslot_btns.clear()

	var pdata: Dictionary = CustomizationCatalog.PLANCHES[clampi(_active_planche - 1, 0, CustomizationCatalog.PLANCHES.size() - 1)]
	var slots: Array = pdata["slots"]
	if not (_active_slot in slots):
		_active_slot = str(slots[0])

	for s_raw in slots:
		var sk: String = str(s_raw)
		var label_txt := "Ensembles (10)" if sk == "collection" else CustomizationCatalog.get_slot_short_label(sk)
		var sb := Button.new()
		sb.text = label_txt
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sb.custom_minimum_size = Vector2(0, 30)
		if sk == _active_slot:
			UITheme.style_cyan_button(sb, 12, 10)
		else:
			UITheme.style_button(sb, Color(0.14, 0.10, 0.44), Color(0.40, 0.46, 0.88), 10, 12)
		sb.pressed.connect(func():
			AudioManager.play_sfx("click")
			_clear_preview_override()
			_active_slot = sk
			_inspected_item = {}
			refresh_studio()
		)
		_subslot_row.add_child(sb)
		_subslot_btns[sk] = sb

	# Planche 3: Symmetry Toggle for Left/Right Hands & Wrists!
	if _active_planche == 3:
		var sym := Button.new()
		sym.text = "🔗 Symétrique" if _mirror_arms else "⚡ Asymétrique"
		sym.tooltip_text = "Équiper sur les deux mains/poignets ensemble ou indépendamment"
		sym.custom_minimum_size = Vector2(128, 30)
		if _mirror_arms:
			UITheme.style_green_button(sym, 11, 10)
		else:
			UITheme.style_purple_button(sym, 11, 10)
		sym.pressed.connect(func():
			AudioManager.play_sfx("click")
			_mirror_arms = not _mirror_arms
			refresh_studio()
		)
		_subslot_row.add_child(sym)

	# Planche 7: Mobile/PC FX Quality Switcher (Section 10 optimization!)
	if _active_planche == 7:
		var qcur: String = str(GameState.app_settings.get("fx_quality", "high"))
		var qbtn := Button.new()
		var qmap := {"low": "FX: Mobile", "medium": "FX: Moyen", "high": "FX: Ultra"}
		qbtn.text = str(qmap.get(qcur, "FX: Ultra"))
		qbtn.tooltip_text = "Ajuste la densité des particules VFX pour mobile / PC"
		qbtn.custom_minimum_size = Vector2(104, 30)
		UITheme.style_purple_button(qbtn, 11, 10)
		qbtn.pressed.connect(func():
			AudioManager.play_sfx("click")
			var order := ["low", "medium", "high"]
			var ni := (order.find(qcur) + 1) % order.size()
			GameState.app_settings["fx_quality"] = order[ni]
			GameState.save_app_settings()
			refresh_studio()
			toast_requested.emit("Qualité VFX réglée sur : %s" % str(qmap[order[ni]]))
		)
		_subslot_row.add_child(qbtn)

func _refresh_color_editor(equipped: Dictionary) -> void:
	_color_editor_panel.visible = (_active_planche == 6)
	if not _color_editor_panel.visible:
		return
	var en := bool(equipped.get("custom_color_enabled", false))
	_custom_color_toggle.text = "✓ Teinte Perso ON" if en else "Couleur Origine"
	if en:
		UITheme.style_green_button(_custom_color_toggle, 11, 10)
	else:
		UITheme.style_purple_button(_custom_color_toggle, 11, 10)
	var col: Color = CustomizationCatalog._parse_color(equipped.get("custom_color", Color(0.03, 0.36, 1.0)), Color(0.03, 0.36, 1.0))
	_suppress_slider_cb = true
	_hue_slider.value = col.h
	_sat_slider.value = maxf(0.15, col.s)
	_val_slider.value = maxf(0.15, col.v)
	_suppress_slider_cb = false

func _refresh_items_grid(equipped: Dictionary) -> void:
	for c in _items_grid.get_children():
		c.queue_free()

	# PLANCHE 08: LEGENDARY COLLECTIONS SHOWCASE!
	if _active_slot == "collection":
		_items_grid.columns = 2
		for col_set in CustomizationCatalog.get_all_collections():
			_add_collection_card(col_set)
		return

	_items_grid.columns = 4
	var cur_equipped: String = str(equipped.get(_active_slot, "none"))

	# "Aucun" card (except for body_skin and feet where a base always applies)
	if _active_slot not in ["body_skin", "feet"]:
		var none_btn := Button.new()
		none_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		none_btn.custom_minimum_size = Vector2(0, 92)
		var is_none := (cur_equipped == "none")
		UITheme.style_button(none_btn, Color(0.24, 0.14, 0.62) if is_none else Color(0.14, 0.10, 0.40), UITheme.COL_BORDER_GOLD if is_none else Color(0.42, 0.44, 0.84), 13, 12)
		var nv := VBoxContainer.new()
		nv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		nv.alignment = BoxContainer.ALIGNMENT_CENTER
		nv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		none_btn.add_child(nv)
		var xl := Label.new()
		xl.text = "✕"
		xl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		xl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UITheme.apply_label_style(xl, 22, Color(0.86, 0.90, 1.0), true, 2)
		nv.add_child(xl)
		var nl := Label.new()
		nl.text = "Aucun"
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UITheme.apply_label_style(nl, 12, Color(1.0, 0.92, 0.36) if is_none else Color.WHITE, true, 2)
		nv.add_child(nl)
		none_btn.pressed.connect(func():
			AudioManager.play_sfx("click")
			_clear_preview_override()
			GameState.equip_cosmetic(_active_slot, "none", "", _mirror_arms and _active_planche == 3)
			_inspected_item = {}
			refresh_studio()
			profile_changed.emit()
		)
		_items_grid.add_child(none_btn)

	for item in CustomizationCatalog.get_items_for_slot(_active_slot):
		_add_item_card(item, cur_equipped)

func _add_item_card(item: Dictionary, cur_equipped: String) -> void:
	var cid: String = str(item["id"])
	var unlocked := GameState.is_cosmetic_unlocked(cid)
	var is_eq := (cur_equipped == cid)
	var is_inspected := (str(_inspected_item.get("id", "")) == cid)
	var rarity_key: String = str(item.get("rarity", "common"))
	var rmeta: Dictionary = CustomizationCatalog.RARITY_META.get(rarity_key, CustomizationCatalog.RARITY_META["common"])
	var rcol: Color = rmeta["color"]
	var rbg: Color = rmeta["bg"]

	var card := Button.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(0, 96)
	card.tooltip_text = "%s — %s" % [str(item["name"]), str(item["desc"])]
	var bg_c: Color = Color(0.24, 0.16, 0.64) if is_eq else (rbg.lightened(0.08) if is_inspected else (rbg if unlocked else Color(0.12, 0.11, 0.24)))
	var bd_c: Color = UITheme.COL_BORDER_GOLD if is_eq else (Color.WHITE if is_inspected else rcol)
	UITheme.style_button(card, bg_c, bd_c, 13, 11)

	var iv := VBoxContainer.new()
	iv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	iv.alignment = BoxContainer.ALIGNMENT_CENTER
	iv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	iv.add_theme_constant_override("separation", 2)
	card.add_child(iv)

	var top_r := HBoxContainer.new()
	top_r.alignment = BoxContainer.ALIGNMENT_CENTER
	top_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_r.add_theme_constant_override("separation", 5)
	iv.add_child(top_r)

	var ico := TextureRect.new()
	var ipath: String = str(item["icon"]) if unlocked else "res://assets/ui/icon_lock.png"
	if ResourceLoader.exists(ipath):
		ico.texture = load(ipath)
	ico.custom_minimum_size = Vector2(30, 30)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_r.add_child(ico)

	var sw := PanelContainer.new()
	sw.custom_minimum_size = Vector2(18, 18)
	sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sw.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		item.get("color", rcol), item.get("color2", Color.WHITE), 9, 3, 0, 0, 0
	))
	top_r.add_child(sw)

	var nl := Label.new()
	nl.text = str(item["name"])
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UITheme.apply_label_style(nl, 10, Color.WHITE if unlocked else Color(0.80, 0.82, 0.92), true, 2)
	iv.add_child(nl)

	var sub := Label.new()
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if is_eq:
		sub.text = "✓ ÉQUIPÉ"
		UITheme.apply_label_style(sub, 9, Color(1.0, 0.92, 0.28), true, 1)
	elif unlocked:
		sub.text = str(rmeta["label"])
		UITheme.apply_label_style(sub, 9, rcol, true, 1)
	else:
		sub.text = "💰 %d" % int(item.get("price", 0))
		UITheme.apply_label_style(sub, 9, Color(1.0, 0.82, 0.28), true, 1)
	iv.add_child(sub)

	card.pressed.connect(func():
		_inspected_item = item
		if unlocked:
			AudioManager.play_sfx("gift")
			_clear_preview_override()
			var res := GameState.equip_cosmetic(_active_slot, cid, "", _mirror_arms and _active_planche == 3)
			refresh_studio()
			profile_changed.emit()
			_preview_3d.play_equip_reaction("happy")
			var msg: String = str(res.get("message", ""))
			toast_requested.emit(msg if not msg.is_empty() else ("%s équipé !" % str(item["name"])))
		else:
			# Try-Before-Buy Live 3D Preview!
			AudioManager.play_sfx("click")
			var temp_ld := GameState.get_equipped_cosmetics()
			var res := CustomizationCatalog.apply_item_with_rules(temp_ld, _active_slot, cid)
			temp_ld = res["resolved"]
			if _mirror_arms and _active_planche == 3:
				var ms := CustomizationCatalog.get_mirror_slot(_active_slot)
				if not ms.is_empty():
					temp_ld = CustomizationCatalog.apply_item_with_rules(temp_ld, ms, CustomizationCatalog.get_mirror_item_id(cid))["resolved"]
			_preview_override = temp_ld
			_preview_label = str(item["name"])
			_update_preview_mesh()
			_refresh_variant_and_detail(GameState.get_equipped_cosmetics())
			_preview_3d.play_equip_reaction("smug")
	)
	_items_grid.add_child(card)

func _add_collection_card(col_set: Dictionary) -> void:
	var rmeta: Dictionary = CustomizationCatalog.RARITY_META.get(str(col_set.get("rarity", "epic")), CustomizationCatalog.RARITY_META["epic"])
	var rcol: Color = rmeta["color"]
	var pcs: Dictionary = col_set.get("pieces", {})
	var owned_n := 0
	var total_n := pcs.size()
	for sk in pcs:
		if GameState.is_cosmetic_unlocked(str(pcs[sk])):
			owned_n += 1

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.14, 0.10, 0.48, 0.96), rcol, 15, 2, 10, 8, 5
	))
	_items_grid.add_child(panel)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 4)
	panel.add_child(pv)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	pv.add_child(hdr)
	var sw := PanelContainer.new()
	sw.custom_minimum_size = Vector2(22, 22)
	sw.add_theme_stylebox_override("panel", UITheme.make_panel_style(col_set["color"], col_set["accent"], 11, 3, 0, 0, 0))
	hdr.add_child(sw)
	var tl := Label.new()
	tl.text = "%s (%s)" % [str(col_set["name"]), str(col_set["theme"])]
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_label_style(tl, 13, Color(1.0, 0.92, 0.36), true, 2)
	hdr.add_child(tl)

	var dl := Label.new()
	dl.text = str(col_set["desc"])
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_label_style(dl, 10, Color(0.88, 0.92, 1.0), false, 1)
	pv.add_child(dl)

	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 6)
	pv.add_child(brow)

	var st_lbl := Label.new()
	st_lbl.text = "%d/%d pièces possédées" % [owned_n, total_n]
	st_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_label_style(st_lbl, 10, rcol, true, 1)
	brow.add_child(st_lbl)

	var try_btn := Button.new()
	try_btn.text = "👁 Aperçu"
	try_btn.custom_minimum_size = Vector2(86, 28)
	UITheme.style_cyan_button(try_btn, 11, 10)
	try_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		var prev := CustomizationCatalog.get_empty_loadout()
		var pvars: Dictionary = col_set.get("variants", {})
		for sk in pcs:
			prev = CustomizationCatalog.apply_item_with_rules(prev, sk, str(pcs[sk]), str(pvars.get(sk, "")))["resolved"]
		_preview_override = prev
		_preview_label = str(col_set["name"])
		_update_preview_mesh()
		_preview_3d.play_equip_reaction("happy")
	)
	brow.add_child(try_btn)

	var eq_btn := Button.new()
	eq_btn.text = "✨ Équiper"
	eq_btn.custom_minimum_size = Vector2(96, 28)
	UITheme.style_gold_button(eq_btn, 11, 10)
	eq_btn.pressed.connect(func():
		AudioManager.play_sfx("gift")
		_clear_preview_override()
		var res := GameState.equip_collection_set(str(col_set["id"]))
		refresh_studio()
		profile_changed.emit()
		_preview_3d.play_equip_reaction("happy")
		var lk_c: int = int(res.get("locked_count", 0))
		if lk_c > 0:
			toast_requested.emit("Set « %s » équipé (%d pièces possédées, %d à débloquer séparément) !" % [str(col_set["name"]), int(res.get("equipped_count", 0)), lk_c])
		else:
			toast_requested.emit("Collection « %s » équipée en entier ! Chaque pièce reste modifiable." % str(col_set["name"]))
	)
	brow.add_child(eq_btn)

func _refresh_variant_and_detail(equipped: Dictionary) -> void:
	for c in _variant_row.get_children():
		c.queue_free()

	var target_item: Dictionary = _inspected_item
	if target_item.is_empty() and _active_slot != "collection":
		var eq_id: String = str(equipped.get(_active_slot, "none"))
		if eq_id != "none":
			target_item = CustomizationCatalog.get_item(eq_id)

	if target_item.is_empty():
		_variant_bar.visible = false
		_detail_title.text = "Atelier MAWA RIVALS — 8 Planches Modulaires"
		_detail_meta.text = "Combine librement chapeaux, lunettes, masques, plastrons, gants, ailes, jetpacks, chaussures, skins et VFX • 100% Cosmétique !"
		_detail_action_btn.visible = false
		return

	var vars: Array = target_item.get("variants", [])
	var cur_vars: Dictionary = (_preview_override.get("variants", {}) if not _preview_override.is_empty() else equipped.get("variants", {}))
	var active_vid: String = str(cur_vars.get(_active_slot, ""))
	if active_vid.is_empty() and not vars.is_empty():
		active_vid = str(vars[0].get("id", ""))

	if vars.size() > 1:
		_variant_bar.visible = true
		var v_lbl := Label.new()
		v_lbl.text = "VARIANTES :"
		UITheme.apply_label_style(v_lbl, 11, Color(1.0, 0.92, 0.42), true, 1)
		_variant_row.add_child(v_lbl)
		for v in vars:
			var vid: String = str(v["id"])
			var is_v := (vid == active_vid)
			var vb := Button.new()
			vb.text = str(v["name"])
			vb.custom_minimum_size = Vector2(0, 26)
			var vcol: Color = v["color"]
			var btn_col: Color = vcol.darkened(0.18) if vcol.get_luminance() > 0.58 else vcol
			UITheme.style_button(vb, btn_col if is_v else btn_col.darkened(0.38), UITheme.COL_BORDER_GOLD if is_v else v["color2"], 9, 10)
			vb.pressed.connect(func():
				AudioManager.play_sfx("click")
				if not _preview_override.is_empty():
					if not (_preview_override.get("variants") is Dictionary):
						_preview_override["variants"] = {}
					_preview_override["variants"][_active_slot] = vid
					_update_preview_mesh()
					_refresh_variant_and_detail(GameState.get_equipped_cosmetics())
				else:
					GameState.set_cosmetic_variant(_active_slot, vid, _mirror_arms and _active_planche == 3)
					refresh_studio()
					profile_changed.emit()
			)
			_variant_row.add_child(vb)
	else:
		_variant_bar.visible = false

	# Detail bar metadata (Section 6 data card!)
	var cid: String = str(target_item["id"])
	var rmeta: Dictionary = CustomizationCatalog.RARITY_META.get(str(target_item.get("rarity", "common")), CustomizationCatalog.RARITY_META["common"])
	var unlocked := GameState.is_cosmetic_unlocked(cid)
	var is_eq := (str(equipped.get(_active_slot, "none")) == cid)
	_detail_title.text = "%s  •  %s  [%s]" % [str(target_item["name"]), str(rmeta["label"]), cid]
	_detail_meta.text = "%s  |  Matière : %s  |  Compatible : Bleu, Rouge, Vert, Jaune (100%% Cosmétique)" % [
		str(target_item.get("desc", "")), str(target_item.get("material", "PBR"))
	]
	_detail_action_btn.visible = true
	if not unlocked:
		var price: int = int(target_item.get("price", 0))
		_detail_action_btn.text = "💰 DÉBLOQUER (%d)" % price
		UITheme.style_gold_button(_detail_action_btn, 13, 12)
	elif is_eq:
		_detail_action_btn.text = "✕ RETIRER"
		UITheme.style_red_button(_detail_action_btn, 13, 12)
	else:
		_detail_action_btn.text = "✓ ÉQUIPER"
		UITheme.style_green_button(_detail_action_btn, 13, 12)

func _on_detail_action_pressed() -> void:
	if _inspected_item.is_empty():
		return
	var cid: String = str(_inspected_item["id"])
	var equipped := GameState.get_equipped_cosmetics()
	if not GameState.is_cosmetic_unlocked(cid):
		var pres := GameState.purchase_cosmetic(cid)
		if bool(pres.get("ok", false)):
			AudioManager.play_sfx("victory")
			_clear_preview_override()
			GameState.equip_cosmetic(_active_slot, cid, "", _mirror_arms and _active_planche == 3)
			refresh_studio()
			profile_changed.emit()
			_preview_3d.play_equip_reaction("happy")
			toast_requested.emit("🎉 %s débloqué et équipé !" % str(_inspected_item["name"]))
		else:
			AudioManager.play_sfx("click")
			toast_requested.emit(str(pres.get("reason", "Coins insuffisants !")))
	elif str(equipped.get(_active_slot, "none")) == cid:
		if _active_slot in ["body_skin", "feet"]:
			toast_requested.emit("Choisis un autre style pour remplacer cet élément de base.")
			return
		AudioManager.play_sfx("click")
		GameState.equip_cosmetic(_active_slot, "none", "", _mirror_arms and _active_planche == 3)
		refresh_studio()
		profile_changed.emit()
	else:
		AudioManager.play_sfx("gift")
		_clear_preview_override()
		GameState.equip_cosmetic(_active_slot, cid, "", _mirror_arms and _active_planche == 3)
		refresh_studio()
		profile_changed.emit()
		_preview_3d.play_equip_reaction("happy")
