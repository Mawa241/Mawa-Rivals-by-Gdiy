extends Control
class_name SettingsModal

signal settings_saved
signal account_requested
signal rules_requested

var _sound_btn: Button
var _master_slider: HSlider
var _master_pct: Label
var _music_slider: HSlider
var _music_pct: Label
var _sfx_slider: HSlider
var _sfx_pct: Label
var _amb_slider: HSlider
var _amb_pct: Label
var _voice_slider: HSlider
var _voice_pct: Label
var _vib_btn: Button
var _lang_btn: Button
var _notif_inv_btn: Button
var _notif_turn_btn: Button
var _notif_rew_btn: Button
var _cb_btn: Button
var _large_txt_btn: Button
var _fullscreen_btn: Button
var _fx_qual_btn: Button
var _gpu_diag_lbl: Label
var _audio_hdr: Label
var _notif_hdr: Label
var _acc_hdr: Label
var _lang_lbl: Label
var _close_btn: Button
var _save_btn: Button

# Chatter personality & character voice controls
var _chatter_cards: Dictionary = {} # key -> PanelContainer
var _chatter_title_lbls: Dictionary = {} # key -> Label
var _chatter_desc_lbls: Dictionary = {} # key -> Label
var _voices_btn: Button
var _chatter_preview_lbl: Label

const LANGUAGES: Array[String] = ["Français", "English", "Español"]

const CHATTER_OPTIONS: Array[Dictionary] = [
	{
		"id": "discret",
		"title": "Discret",
		"desc": "Quelques réactions importantes seulement.",
		"preview": "Silence privilégié, réactions majeures uniquement.",
	},
	{
		"id": "equilibre",
		"title": "Équilibré (recommandé)",
		"desc": "Des dialogues spontanés, mais sans envahir la partie.",
		"preview": "Conversations naturelles, réactions contextuelles et pauses.",
	},
	{
		"id": "tres_bavard",
		"title": "Très bavard",
		"desc": "Davantage de provocations et de conversations.",
		"preview": "Ambiance animée, provocations fréquentes et échanges vifs.",
	},
]

func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.build_theme()
	_build()

func open_modal() -> void:
	_sync_from_state()
	visible = true

func _build() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.04, 0.02, 0.14, 0.80)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(920, 0)
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.13, 0.06, 0.34, 0.98), UITheme.COL_BORDER_GOLD, 22, 3, 18, 10, 16
	))
	center.add_child(card)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 7)
	card.add_child(outer)

	outer.add_child(UITheme.make_banner_header("PARAMÈTRES", "GÉNÉRAUX", 20))

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 12)
	outer.add_child(cols)

	# --- LEFT COLUMN: AUDIO & GÉNÉRAL ---
	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		UITheme.COL_PANEL_INNER, UITheme.COL_BORDER_PURPLE, 14, 2, 12, 8, 4
	))
	cols.add_child(left_panel)

	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 4)
	left_panel.add_child(lv)

	_audio_hdr = Label.new()
	_audio_hdr.text = "AUDIO & CONTRÔLES"
	UITheme.apply_label_style(_audio_hdr, 15, Color(1.0, 0.88, 0.30), true, 3)
	lv.add_child(_audio_hdr)

	# Sound global toggle
	_sound_btn = _add_toggle_row(lv, "Son général", func():
		GameState.sound_enabled = not GameState.sound_enabled
		GameState.app_settings["sound_enabled"] = GameState.sound_enabled
		AudioManager.apply_audio_settings()
		_sync_from_state()
	)

	# 5-channel studio audio mixer: Master / Music / SFX / World Ambience / Character Voices
	var master_ui := _add_slider_row(lv, "Volume général", func(v: float):
		GameState.master_volume = v
		GameState.app_settings["master_volume"] = v
		if _master_pct != null:
			_master_pct.text = "%d%%" % roundi(v * 100.0)
		AudioManager.apply_audio_settings()
	)
	_master_slider = master_ui["slider"] as HSlider
	_master_pct = master_ui["pct"] as Label

	var music_ui := _add_slider_row(lv, "Musique", func(v: float):
		GameState.music_volume = v
		GameState.app_settings["music_volume"] = v
		if _music_pct != null:
			_music_pct.text = "%d%%" % roundi(v * 100.0)
		AudioManager.apply_audio_settings()
	)
	_music_slider = music_ui["slider"] as HSlider
	_music_pct = music_ui["pct"] as Label

	var sfx_ui := _add_slider_row(lv, "Effets (SFX)", func(v: float):
		GameState.sfx_volume = v
		GameState.app_settings["sfx_volume"] = v
		if _sfx_pct != null:
			_sfx_pct.text = "%d%%" % roundi(v * 100.0)
		AudioManager.play_sfx("click", 0.0)
	)
	_sfx_slider = sfx_ui["slider"] as HSlider
	_sfx_pct = sfx_ui["pct"] as Label

	var amb_ui := _add_slider_row(lv, "Ambiance", func(v: float):
		GameState.ambience_volume = v
		GameState.app_settings["ambience_volume"] = v
		if _amb_pct != null:
			_amb_pct.text = "%d%%" % roundi(v * 100.0)
		AudioManager.apply_audio_settings()
	)
	_amb_slider = amb_ui["slider"] as HSlider
	_amb_pct = amb_ui["pct"] as Label

	var voice_ui := _add_slider_row(lv, "Voix persos", func(v: float):
		GameState.voice_volume = v
		GameState.app_settings["voice_volume"] = v
		if _voice_pct != null:
			_voice_pct.text = "%d%%" % roundi(v * 100.0)
	)
	_voice_slider = voice_ui["slider"] as HSlider
	_voice_pct = voice_ui["pct"] as Label
	_voice_slider.drag_ended.connect(func(_changed: bool):
		AudioManager.play_gibberish("bleu", "happy")
	)

	# Vibrations toggle
	_vib_btn = _add_toggle_row(lv, "Vibrations", func():
		var cur := bool(GameState.app_settings.get("vibrations", true))
		GameState.app_settings["vibrations"] = not cur
		if not cur:
			Input.vibrate_handheld(40)
		_sync_from_state()
	)

	# Language selector
	var lang_row := HBoxContainer.new()
	lang_row.add_theme_constant_override("separation", 10)
	lv.add_child(lang_row)
	_lang_lbl = Label.new()
	_lang_lbl.text = "Langue"
	_lang_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_label_style(_lang_lbl, 14, Color.WHITE, false, 2)
	lang_row.add_child(_lang_lbl)
	_lang_btn = Button.new()
	_lang_btn.custom_minimum_size = Vector2(118, 28)
	_lang_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		var cur_lang := str(GameState.app_settings.get("language", "Français"))
		var idx := LANGUAGES.find(cur_lang)
		GameState.app_settings["language"] = LANGUAGES[(idx + 1) % LANGUAGES.size()]
		GameState.save_app_settings()
		_sync_from_state()
	)
	lang_row.add_child(_lang_btn)

	# --- RIGHT COLUMN: NOTIFICATIONS & ACCESSIBILITÉ ---
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		UITheme.COL_PANEL_INNER, UITheme.COL_CYAN_TOP, 14, 2, 12, 8, 4
	))
	cols.add_child(right_panel)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 4)
	right_panel.add_child(rv)

	_notif_hdr = Label.new()
	_notif_hdr.text = "NOTIFICATIONS"
	UITheme.apply_label_style(_notif_hdr, 15, Color(0.48, 0.94, 1.0), true, 3)
	rv.add_child(_notif_hdr)

	_notif_inv_btn = _add_toggle_row(rv, "Invitations salon", func():
		GameState.app_settings["notif_invites"] = not bool(GameState.app_settings.get("notif_invites", true))
		_sync_from_state()
	)
	_notif_turn_btn = _add_toggle_row(rv, "Rappels de tour", func():
		GameState.app_settings["notif_turn"] = not bool(GameState.app_settings.get("notif_turn", true))
		_sync_from_state()
	)
	_notif_rew_btn = _add_toggle_row(rv, "Récompenses", func():
		GameState.app_settings["notif_rewards"] = not bool(GameState.app_settings.get("notif_rewards", true))
		_sync_from_state()
	)

	_acc_hdr = Label.new()
	_acc_hdr.text = "ACCESSIBILITÉ & GPU"
	UITheme.apply_label_style(_acc_hdr, 15, Color(1.0, 0.88, 0.30), true, 3)
	rv.add_child(_acc_hdr)

	_cb_btn = _add_toggle_row(rv, "Mode daltonien", func():
		GameState.app_settings["colorblind_mode"] = not bool(GameState.app_settings.get("colorblind_mode", false))
		_sync_from_state()
	)
	_large_txt_btn = _add_toggle_row(rv, "Texte agrandi", func():
		GameState.app_settings["large_text"] = not bool(GameState.app_settings.get("large_text", false))
		_sync_from_state()
	)
	if PlatformService != null and PlatformService.can_toggle_fullscreen():
		_fullscreen_btn = _add_toggle_row(rv, "Plein écran (F11)", func():
			PlatformService.toggle_fullscreen()
			_sync_from_state()
		)
	_fx_qual_btn = _add_toggle_row(rv, "Profil Graphique", func():
		var cur_q := GraphicsQualityManager.normalize_quality(str(GameState.app_settings.get("fx_quality", GraphicsQualityManager.PROFILE_HIGH_QUALITY)))
		var nxt_q := GraphicsQualityManager.toggle_quality(cur_q)
		if RenderingManager != null:
			RenderingManager.apply_profile(nxt_q, true)
		else:
			GameState.app_settings["fx_quality"] = nxt_q
			GameState.save_app_settings()
		_sync_from_state()
	)

	_gpu_diag_lbl = Label.new()
	_gpu_diag_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var diag_ok := (GpuDiagnostics == null or not GpuDiagnostics.is_software_fallback())
	_gpu_diag_lbl.text = GpuDiagnostics.get_short_badge_text() if GpuDiagnostics != null else "✓ Accélération GPU active"
	UITheme.apply_label_style(_gpu_diag_lbl, 11, Color(0.56, 0.96, 0.78) if diag_ok else Color(1.0, 0.72, 0.30), true, 1)
	rv.add_child(_gpu_diag_lbl)

	# --- FULL-WIDTH SECTION: PERSONNALITÉ SONORE & VOIX DES PERSONNAGES ---
	var chatter_panel := PanelContainer.new()
	chatter_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		UITheme.COL_PANEL_INNER, UITheme.COL_BORDER_GOLD, 14, 2, 12, 8, 4
	))
	outer.add_child(chatter_panel)

	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	chatter_panel.add_child(cv)

	var c_top_row := HBoxContainer.new()
	c_top_row.add_theme_constant_override("separation", 10)
	cv.add_child(c_top_row)

	var c_hdr := Label.new()
	c_hdr.text = "PERSONNALITÉ SONORE DE LA PARTIE"
	c_hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_label_style(c_hdr, 15, Color(1.0, 0.88, 0.30), true, 3)
	c_top_row.add_child(c_hdr)

	var v_lbl := Label.new()
	v_lbl.text = "Voix des personnages"
	UITheme.apply_label_style(v_lbl, 14, Color.WHITE, false, 2)
	c_top_row.add_child(v_lbl)

	_voices_btn = Button.new()
	_voices_btn.custom_minimum_size = Vector2(126, 28)
	_voices_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		GameState.character_voices_enabled = not GameState.character_voices_enabled
		GameState.app_settings["character_voices"] = GameState.character_voices_enabled
		GameState.dialogue_settings_changed.emit()
		_sync_from_state()
	)
	c_top_row.add_child(_voices_btn)

	# 3 Preset Option Cards: Discret / Équilibré (recommandé) / Très bavard
	var opt_row := HBoxContainer.new()
	opt_row.add_theme_constant_override("separation", 10)
	cv.add_child(opt_row)

	for opt in CHATTER_OPTIONS:
		var opt_id: String = str(opt["id"])
		var opt_card := PanelContainer.new()
		opt_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		opt_card.mouse_filter = Control.MOUSE_FILTER_STOP
		opt_card.gui_input.connect(func(ev: InputEvent):
			if (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and ev.pressed):
				AudioManager.play_sfx("click")
				GameState.chatter_level = opt_id
				GameState.app_settings["chatter_level"] = opt_id
				GameState.dialogue_settings_changed.emit()
				_sync_from_state()
		)
		opt_row.add_child(opt_card)

		var ov := VBoxContainer.new()
		ov.add_theme_constant_override("separation", 2)
		ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
		opt_card.add_child(ov)

		var t_lbl := Label.new()
		t_lbl.text = str(opt["title"])
		t_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UITheme.apply_label_style(t_lbl, 14, Color.WHITE, true, 2)
		ov.add_child(t_lbl)

		var d_lbl := Label.new()
		d_lbl.text = str(opt["desc"])
		d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UITheme.apply_label_style(d_lbl, 12, Color(0.84, 0.82, 0.96), false, 1)
		ov.add_child(d_lbl)

		_chatter_cards[opt_id] = opt_card
		_chatter_title_lbls[opt_id] = t_lbl
		_chatter_desc_lbls[opt_id] = d_lbl

	# Live Configuration Preview Bar
	var prev_box := PanelContainer.new()
	prev_box.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.09, 0.05, 0.24, 0.94), Color(0.46, 0.88, 1.0, 0.72), 10, 1, 10, 5, 0
	))
	cv.add_child(prev_box)

	var pr_row := HBoxContainer.new()
	pr_row.add_theme_constant_override("separation", 10)
	prev_box.add_child(pr_row)

	var p_hdr := Label.new()
	p_hdr.text = "Aperçu de la configuration :"
	UITheme.apply_label_style(p_hdr, 13, Color(0.48, 0.94, 1.0), true, 2)
	pr_row.add_child(p_hdr)

	_chatter_preview_lbl = Label.new()
	_chatter_preview_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chatter_preview_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_label_style(_chatter_preview_lbl, 13, Color(0.96, 0.96, 1.0), false, 1)
	pr_row.add_child(_chatter_preview_lbl)

	# --- BOTTOM ACTIONS ---
	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 14)
	outer.add_child(btn_row)

	var acc_btn := Button.new()
	acc_btn.text = "👤 MON COMPTE"
	acc_btn.custom_minimum_size = Vector2(174, 40)
	UITheme.style_cyan_button(acc_btn, 14, 20)
	acc_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		visible = false
		account_requested.emit()
	)
	btn_row.add_child(acc_btn)

	var rules_btn := Button.new()
	rules_btn.text = "📖 RÈGLES"
	rules_btn.custom_minimum_size = Vector2(142, 40)
	UITheme.style_purple_button(rules_btn, 14, 20)
	rules_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		visible = false
		rules_requested.emit()
	)
	btn_row.add_child(rules_btn)

	_close_btn = Button.new()
	_close_btn.text = "FERMER"
	_close_btn.custom_minimum_size = Vector2(170, 40)
	UITheme.style_purple_button(_close_btn, 17, 20)
	_close_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		visible = false
	)
	btn_row.add_child(_close_btn)

	_save_btn = Button.new()
	_save_btn.text = "SAUVEGARDER"
	_save_btn.custom_minimum_size = Vector2(220, 42)
	UITheme.style_gold_button(_save_btn, 19, 21)
	_save_btn.pressed.connect(func():
		AudioManager.play_sfx("gift")
		GameState.save_app_settings()
		visible = false
		settings_saved.emit()
	)
	btn_row.add_child(_save_btn)

func _add_slider_row(parent: VBoxContainer, label_txt: String, on_change: Callable) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)

	var lbl := Label.new()
	lbl.text = label_txt
	lbl.custom_minimum_size = Vector2(118, 0)
	UITheme.apply_label_style(lbl, 13, Color.WHITE, false, 2)
	row.add_child(lbl)

	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 1.0
	sl.step = 0.02
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sl.value_changed.connect(on_change)
	row.add_child(sl)

	var pct := Label.new()
	pct.text = "100%"
	pct.custom_minimum_size = Vector2(40, 0)
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UITheme.apply_label_style(pct, 12, Color(0.80, 0.94, 1.0), true, 1)
	row.add_child(pct)
	return {"slider": sl, "pct": pct}

func _add_toggle_row(parent: VBoxContainer, label_txt: String, on_press: Callable) -> Button:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)

	var lbl := Label.new()
	lbl.text = label_txt
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_label_style(lbl, 14, Color.WHITE, false, 2)
	row.add_child(lbl)

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(104, 28)
	btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		on_press.call()
	)
	row.add_child(btn)
	return btn

func _sync_from_state() -> void:
	UITheme.style_toggle_button(_sound_btn, GameState.sound_enabled, "ON", "OFF", 13)
	_master_slider.set_value_no_signal(GameState.master_volume)
	_master_pct.text = "%d%%" % roundi(GameState.master_volume * 100.0)
	_music_slider.set_value_no_signal(GameState.music_volume)
	_music_pct.text = "%d%%" % roundi(GameState.music_volume * 100.0)
	_sfx_slider.set_value_no_signal(GameState.sfx_volume)
	_sfx_pct.text = "%d%%" % roundi(GameState.sfx_volume * 100.0)
	_amb_slider.set_value_no_signal(GameState.ambience_volume)
	_amb_pct.text = "%d%%" % roundi(GameState.ambience_volume * 100.0)
	_voice_slider.set_value_no_signal(GameState.voice_volume)
	_voice_pct.text = "%d%%" % roundi(GameState.voice_volume * 100.0)
	UITheme.style_toggle_button(_vib_btn, bool(GameState.app_settings.get("vibrations", true)), "ON", "OFF", 13)
	_lang_btn.text = str(GameState.app_settings.get("language", "Français"))
	UITheme.style_cyan_button(_lang_btn, 13, 14)
	UITheme.style_toggle_button(_notif_inv_btn, bool(GameState.app_settings.get("notif_invites", true)), "ON", "OFF", 13)
	UITheme.style_toggle_button(_notif_turn_btn, bool(GameState.app_settings.get("notif_turn", true)), "ON", "OFF", 13)
	UITheme.style_toggle_button(_notif_rew_btn, bool(GameState.app_settings.get("notif_rewards", true)), "ON", "OFF", 13)
	UITheme.style_toggle_button(_cb_btn, bool(GameState.app_settings.get("colorblind_mode", false)), "ON", "OFF", 13)
	UITheme.style_toggle_button(_large_txt_btn, bool(GameState.app_settings.get("large_text", false)), "ON", "OFF", 13)
	if _fullscreen_btn != null and PlatformService != null:
		UITheme.style_toggle_button(_fullscreen_btn, PlatformService.is_fullscreen(), "ON", "OFF", 13)
	if _fx_qual_btn != null:
		var fq := GraphicsQualityManager.normalize_quality(str(GameState.app_settings.get("fx_quality", GraphicsQualityManager.PROFILE_HIGH_QUALITY)))
		_fx_qual_btn.custom_minimum_size = Vector2(126, 28)
		_fx_qual_btn.text = GraphicsQualityManager.get_label(fq)
		_fx_qual_btn.tooltip_text = str(GraphicsQualityManager.get_profile(fq).get("desc", ""))
		if GraphicsQualityManager.is_high_quality(fq):
			UITheme.style_gold_button(_fx_qual_btn, 12, 14)
		else:
			UITheme.style_cyan_button(_fx_qual_btn, 12, 14)
	if _gpu_diag_lbl != null and GpuDiagnostics != null:
		var diag_ok := not GpuDiagnostics.is_software_fallback()
		_gpu_diag_lbl.text = GpuDiagnostics.get_short_badge_text()
		UITheme.apply_label_style(_gpu_diag_lbl, 11, Color(0.56, 0.96, 0.78) if diag_ok else Color(1.0, 0.72, 0.30), true, 1)
	if _audio_hdr != null:
		_audio_hdr.text = Localization.t("set_audio", "AUDIO & CONTRÔLES")
	if _notif_hdr != null:
		_notif_hdr.text = Localization.t("set_notifs", "NOTIFICATIONS")
	if _acc_hdr != null:
		_acc_hdr.text = Localization.t("set_acc", "ACCESSIBILITÉ & GPU")
	if _lang_lbl != null:
		_lang_lbl.text = Localization.t("set_lang", "Langue")
	if _close_btn != null:
		_close_btn.text = Localization.t("btn_close", "FERMER")
	if _save_btn != null:
		_save_btn.text = Localization.t("btn_save", "SAUVEGARDER")

	# Sync chatter level cards & voices toggle
	var active_level := str(GameState.app_settings.get("chatter_level", "equilibre"))
	var voices_on := bool(GameState.app_settings.get("character_voices", true))
	UITheme.style_toggle_button(_voices_btn, voices_on, "Activées", "Désactivées", 13)

	var preview_summary := "Conversations naturelles, réactions contextuelles et pauses."
	for opt in CHATTER_OPTIONS:
		var opt_id: String = str(opt["id"])
		var is_sel := (opt_id == active_level)
		if is_sel:
			preview_summary = str(opt["preview"])
		var card: PanelContainer = _chatter_cards.get(opt_id, null)
		var t_lbl: Label = _chatter_title_lbls.get(opt_id, null)
		var d_lbl: Label = _chatter_desc_lbls.get(opt_id, null)
		if card != null:
			if is_sel:
				card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
					Color(0.28, 0.16, 0.62, 0.98), UITheme.COL_BORDER_GOLD, 12, 3, 10, 6, 4
				))
			else:
				card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
					Color(0.14, 0.08, 0.34, 0.88), Color(0.46, 0.34, 0.78, 0.65), 12, 1, 10, 6, 0
				))
		if t_lbl != null:
			UITheme.apply_label_style(t_lbl, 14, Color(1.0, 0.90, 0.34) if is_sel else Color(0.90, 0.88, 0.98), true, 2)
		if d_lbl != null:
			UITheme.apply_label_style(d_lbl, 12, Color.WHITE if is_sel else Color(0.76, 0.74, 0.88), false, 1)

	if _chatter_preview_lbl != null:
		var voice_str := "Voix : activées." if voices_on else "Voix : désactivées."
		_chatter_preview_lbl.text = "%s  •  %s" % [preview_summary, voice_str]
