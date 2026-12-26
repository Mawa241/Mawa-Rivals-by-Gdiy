extends Control
class_name LocalPartySetupModal

# ==============================================================================
# MAWA RIVALS — LOCAL PASS-AND-PLAY SETUP (1 TO 4 HUMANS ON ONE DEVICE!)
# Lets 2, 3, or 4 friends play together on the exact same PC, tablet, or phone
# in Solo FFA, 2v2 Croisé, or 2v2 Même Camp — with custom names, hero choice,
# and per-slot Human / Bot AI toggles!
# ==============================================================================

signal local_party_launch_requested(title_banner: String)

var _pc_btns: Dictionary = {}
var _mode_btns: Dictionary = {}
var _slots_box: VBoxContainer
var _launch_btn: Button
var _summary_lbl: Label
var _slot_name_edits: Array[LineEdit] = []

func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()

func _unhandled_input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).keycode == KEY_ESCAPE:
			AudioManager.play_sfx("click")
			visible = false
			get_viewport().set_input_as_handled()

func open_modal(default_all_humans: bool = true) -> void:
	var pc := clampi(GameState.player_count, 2, 4)
	GameState.player_count = pc
	if default_all_humans:
		var cur_h := 0
		for i in range(pc):
			if not bool(GameState.slot_configs[i].get("is_bot", true)):
				cur_h += 1
		if cur_h < 2:
			for i in range(pc):
				GameState.slot_configs[i]["is_bot"] = false
	GameState.sync_profile_to_slot0()
	GameState.ensure_unique_slot_characters()
	visible = true
	_refresh_ui()

func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.01, 0.12, 0.84)
	dim.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			AudioManager.play_sfx("click")
			visible = false
	)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(820, 585)
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.10, 0.05, 0.30, 0.98), UITheme.COL_BORDER_GOLD, 26, 3, 22, 16, 18
	))
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)

	# Header
	var hdr := HBoxContainer.new()
	v.add_child(hdr)
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(44, 0)
	hdr.add_child(sp)
	var tc := CenterContainer.new()
	tc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(tc)
	tc.add_child(UITheme.make_banner_header("MÊME APPAREIL", "(JUSQU'À 4 JOUEURS)", 23))
	var close_btn := Button.new()
	close_btn.text = "✕"
	UITheme.style_circle_button(close_btn, 44)
	close_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		visible = false
	)
	hdr.add_child(close_btn)

	# Row 1: Player Count + Team Mode + Quick Presets
	var cfg_row := HBoxContainer.new()
	cfg_row.add_theme_constant_override("separation", 8)
	v.add_child(cfg_row)

	for pc in [2, 3, 4]:
		var b := Button.new()
		b.text = "%dJ" % pc
		b.custom_minimum_size = Vector2(56, 40)
		var pc_c: int = pc
		b.pressed.connect(func():
			AudioManager.play_sfx("click")
			GameState.player_count = pc_c
			if pc_c < 4:
				GameState.set_team_mode("ffa")
			for i in range(pc_c):
				GameState.slot_configs[i]["is_bot"] = false
			GameState.ensure_unique_slot_characters()
			_refresh_ui()
		)
		cfg_row.add_child(b)
		_pc_btns[pc] = b

	var sep1 := Control.new()
	sep1.custom_minimum_size = Vector2(6, 0)
	cfg_row.add_child(sep1)

	for mspec in [["ffa", "⚔ Solo"], ["2v2_cross", "🤝 2v2 Croisé"], ["2v2_camp", "🚩 2v2 Même Camp"]]:
		var mk: String = str(mspec[0])
		var mb := Button.new()
		mb.text = str(mspec[1])
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mb.custom_minimum_size = Vector2(0, 40)
		mb.pressed.connect(func():
			AudioManager.play_sfx("click")
			GameState.set_team_mode(mk)
			if mk != "ffa":
				GameState.player_count = 4
			_refresh_ui()
		)
		cfg_row.add_child(mb)
		_mode_btns[mk] = mb

	# Quick Preset bar
	var pre_row := HBoxContainer.new()
	pre_row.add_theme_constant_override("separation", 8)
	v.add_child(pre_row)
	var pre_lbl := Label.new()
	pre_lbl.text = "PRÉRÉGLAGES RAPIDES :"
	UITheme.apply_label_style(pre_lbl, 12, Color(0.76, 0.90, 1.0), true, 1)
	pre_row.add_child(pre_lbl)

	for pspec in [
		["2 Humains", 2, 2],
		["3 Humains", 3, 3],
		["4 Humains", 4, 4],
		["2 Humains + 2 Bots", 4, 2],
	]:
		var pb := Button.new()
		pb.text = str(pspec[0])
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.custom_minimum_size = Vector2(0, 32)
		UITheme.style_button(pb, Color(0.18, 0.12, 0.44), Color(0.50, 0.38, 0.90), 12, 12)
		var tot_p: int = int(pspec[1])
		var hum_p: int = int(pspec[2])
		pb.pressed.connect(func():
			AudioManager.play_sfx("click")
			GameState.player_count = tot_p
			if tot_p < 4:
				GameState.set_team_mode("ffa")
			for i in range(4):
				GameState.slot_configs[i]["is_bot"] = (i >= hum_p)
			GameState.ensure_unique_slot_characters()
			_refresh_ui()
		)
		pre_row.add_child(pb)

	# Slots Box (J1..J4)
	_slots_box = VBoxContainer.new()
	_slots_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_slots_box.add_theme_constant_override("separation", 8)
	v.add_child(_slots_box)

	_summary_lbl = Label.new()
	_summary_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_label_style(_summary_lbl, 13, Color(0.78, 0.94, 1.0), false, 1)
	v.add_child(_summary_lbl)

	# Launch CTA
	_launch_btn = Button.new()
	_launch_btn.text = "🏁  LANCER LA PARTIE SUR CET APPAREIL"
	_launch_btn.custom_minimum_size = Vector2(460, 56)
	_launch_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UITheme.style_gold_button(_launch_btn, 18, 22)
	_launch_btn.pressed.connect(_on_launch_pressed)
	v.add_child(_launch_btn)

func _refresh_ui() -> void:
	var pc := clampi(GameState.player_count, 2, 4)
	var tm := GameState.team_mode
	for k in _pc_btns:
		var b: Button = _pc_btns[k]
		if int(k) == pc:
			UITheme.style_cyan_button(b, 14, 14)
		else:
			UITheme.style_button(b, Color(0.18, 0.10, 0.42), Color(0.46, 0.34, 0.84), 14, 14)
	for mk in _mode_btns:
		var mb: Button = _mode_btns[mk]
		if mk == tm:
			UITheme.style_gold_button(mb, 13, 14)
		else:
			UITheme.style_button(mb, Color(0.18, 0.10, 0.42), Color(0.46, 0.34, 0.84), 13, 14)

	for c in _slots_box.get_children():
		c.queue_free()
	_slot_name_edits.clear()

	var human_count := 0
	for i in range(pc):
		var cfg: Dictionary = GameState.slot_configs[i]
		var is_bot := bool(cfg.get("is_bot", false))
		if not is_bot:
			human_count += 1
		var ch := GameState.get_character(int(cfg.get("char_index", i)))
		var team_tag := ""
		var border_col: Color = ch["color"]
		if tm == "2v2_camp" or tm == "2v2_cross":
			var tid := GameState.get_slot_team_id(i)
			team_tag = " [AZUR]" if tid == 0 else " [FLAMME]"
			border_col = GameState.TEAM_INFO[tid]["color"]

		var row_p := PanelContainer.new()
		row_p.add_theme_stylebox_override("panel", UITheme.make_panel_style(
			Color(0.16, 0.10, 0.42, 0.96) if not is_bot else Color(0.12, 0.08, 0.30, 0.88),
			border_col, 16, 2, 12, 8, 4
		))
		_slots_box.add_child(row_p)

		var rh := HBoxContainer.new()
		rh.add_theme_constant_override("separation", 10)
		row_p.add_child(rh)

		var badge := Label.new()
		badge.text = "J%d%s" % [i + 1, team_tag]
		badge.custom_minimum_size = Vector2(96, 0)
		UITheme.apply_label_style(badge, 15, border_col.lightened(0.25), true, 2)
		rh.add_child(badge)

		# Cached 3D portrait (zero SubViewport overhead!)
		var av := TextureRect.new()
		var ptex := PortraitCache3D.get_cached_portrait(str(ch["char_id"]))
		if ptex != null:
			av.texture = ptex
		elif ResourceLoader.exists(str(ch["avatar"])):
			av.texture = load(str(ch["avatar"]))
		av.custom_minimum_size = Vector2(46, 46)
		av.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		av.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rh.add_child(av)

		# Editable Player Name
		var name_ed := LineEdit.new()
		name_ed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_ed.custom_minimum_size = Vector2(0, 40)
		name_ed.max_length = 18
		var default_n := GameState.get_player_pseudo() if i == 0 else ("Joueur %d" % (i + 1))
		var cur_custom := str(cfg.get("custom_name", ""))
		name_ed.text = cur_custom if not cur_custom.is_empty() else (str(ch["name"]) + " (Bot)" if is_bot else default_n)
		name_ed.editable = not is_bot
		var idx_n := i
		name_ed.text_changed.connect(func(new_t: String):
			GameState.slot_configs[idx_n]["custom_name"] = new_t.strip_edges()
		)
		rh.add_child(name_ed)
		_slot_name_edits.append(name_ed)

		# Hero cycle button
		var hero_btn := Button.new()
		hero_btn.text = "🎭 %s ▸" % str(ch["name"])
		hero_btn.custom_minimum_size = Vector2(158, 40)
		UITheme.style_purple_button(hero_btn, 13, 14)
		var idx_c := i
		hero_btn.pressed.connect(func():
			AudioManager.play_sfx("click")
			GameState.cycle_slot_character(idx_c, 1)
			_refresh_ui()
		)
		rh.add_child(hero_btn)

		# Human / Bot toggle
		var role_btn := Button.new()
		role_btn.custom_minimum_size = Vector2(126, 40)
		if is_bot:
			role_btn.text = "🤖 Bot IA"
			UITheme.style_button(role_btn, Color(0.24, 0.14, 0.48), Color(0.62, 0.48, 0.96), 13, 14)
		else:
			role_btn.text = "👤 Humain"
			UITheme.style_green_button(role_btn, 13, 14)
		var idx_r := i
		role_btn.pressed.connect(func():
			AudioManager.play_sfx("click")
			GameState.slot_configs[idx_r]["is_bot"] = not bool(GameState.slot_configs[idx_r].get("is_bot", false))
			if not bool(GameState.slot_configs[idx_r]["is_bot"]):
				var cn := str(GameState.slot_configs[idx_r].get("custom_name", ""))
				if cn.is_empty() or "(Bot)" in cn:
					GameState.slot_configs[idx_r]["custom_name"] = GameState.get_player_pseudo() if idx_r == 0 else ("Joueur %d" % (idx_r + 1))
			else:
				GameState.slot_configs[idx_r]["custom_name"] = ""
			_refresh_ui()
		)
		rh.add_child(role_btn)

	var bots_n := pc - human_count
	_summary_lbl.text = "%d Humain(s) sur cet appareil + %d Bot(s) IA  •  Écran anti-triche Fumigène activé automatiquement !" % [human_count, bots_n]
	_launch_btn.text = "🏁  LANCER (%d HUMAINS%s)" % [human_count, (" + %d BOTS" % bots_n) if bots_n > 0 else ""]

func _on_launch_pressed() -> void:
	AudioManager.play_sfx("gift")
	var pc := clampi(GameState.player_count, 2, 4)
	for i in range(mini(pc, _slot_name_edits.size())):
		if not bool(GameState.slot_configs[i].get("is_bot", false)):
			var txt := _slot_name_edits[i].text.strip_edges()
			if not txt.is_empty():
				GameState.slot_configs[i]["custom_name"] = txt
	if OnlineMultiplayer != null and OnlineMultiplayer.is_in_room:
		OnlineMultiplayer.leave_room("", false)
	GameState.game_mode = "local"
	GameState.tutorial_match_active = false
	GameState.powers_enabled = true
	GameState.salon_walls_override = 0
	GameState.clear_ranked_overrides()
	GameState.sync_profile_to_slot0()
	GameState.ensure_unique_slot_characters()
	visible = false
	var mode_tag := "2v2 MÊME CAMP" if GameState.team_mode == "2v2_camp" else ("2v2 CROISÉ" if GameState.team_mode == "2v2_cross" else "%d JOUEURS" % pc)
	local_party_launch_requested.emit("MÊME APPAREIL • %s" % mode_tag)
