extends Control
class_name MissionRewardsModal

# ==============================================================================
# MAWA RIVALS — CENTRALIZED MISSIONS, MILESTONES & REWARDS CENTER (SECURED)
# Clean, cold, strict 4-tab progression interface:
#   1. Quotidiennes (UTC 24h reset, fixed non-farmable slots)
#   2. Hebdomadaires (UTC 7j reset, high-value challenges)
#   3. Exploits (permanent career achievements, one-time ledger-sealed claims)
#   4. Récompenses & Roue (7-day strict UTC streak ladder + Daily Spin launcher)
# ==============================================================================

signal rewards_updated(toast_msg: String)
signal daily_spin_requested

var _active_tab: String = "daily"
var _tab_btns: Dictionary = {}
var _reset_lbl: Label
var _security_lbl: Label
var _content_box: VBoxContainer
var _claim_lock: bool = false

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

func open_modal(initial_tab: String = "daily") -> void:
	_active_tab = initial_tab
	visible = true
	_refresh_all()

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
	card.custom_minimum_size = Vector2(860, 570)
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.10, 0.05, 0.30, 0.98), UITheme.COL_BORDER_GOLD, 26, 3, 22, 16, 18
	))
	center.add_child(card)

	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 10)
	card.add_child(mv)

	# Header
	var hdr := HBoxContainer.new()
	mv.add_child(hdr)
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(44, 0)
	hdr.add_child(sp)
	var tc := CenterContainer.new()
	tc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(tc)
	tc.add_child(UITheme.make_banner_header("MISSIONS &", "RÉCOMPENSES", 24))
	var close_btn := Button.new()
	close_btn.text = "✕"
	UITheme.style_circle_button(close_btn, 44)
	close_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		visible = false
	)
	hdr.add_child(close_btn)

	# 4-Tab Bar
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	mv.add_child(tabs)
	for spec in [
		["daily", "QUOTIDIENNES"],
		["weekly", "HEBDOMADAIRES"],
		["career", "EXPLOITS"],
		["rewards", "SÉRIE 7J & ROUE"],
	]:
		var tk: String = str(spec[0])
		var tb := Button.new()
		tb.text = str(spec[1])
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, 42)
		tb.pressed.connect(func():
			AudioManager.play_sfx("click")
			_active_tab = tk
			_refresh_all()
		)
		tabs.add_child(tb)
		_tab_btns[tk] = tb

	# Info / Reset Bar
	var info_row := HBoxContainer.new()
	mv.add_child(info_row)
	_reset_lbl = Label.new()
	_reset_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_label_style(_reset_lbl, 13, Color(0.76, 0.92, 1.0), true, 2)
	info_row.add_child(_reset_lbl)

	_security_lbl = Label.new()
	UITheme.apply_label_style(_security_lbl, 12, Color(0.46, 1.0, 0.68), true, 1)
	info_row.add_child(_security_lbl)

	# Scrollable list area
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	mv.add_child(scroll)

	_content_box = VBoxContainer.new()
	_content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_box.add_theme_constant_override("separation", 10)
	scroll.add_child(_content_box)

func _refresh_all() -> void:
	var daily_c := MissionManager.get_claimable_count(GameState.get_active_missions())
	var weekly_c := MissionManager.get_claimable_count(GameState.get_weekly_missions())
	var career_c := MissionManager.get_claimable_career_count(GameState.player_profile, GameState.ranked_profile)
	var streak_st := ProgressionSecurity.get_daily_streak_status(GameState.player_profile)
	var rew_c := (0 if bool(streak_st["claimed_today"]) else 1) + (1 if GameState.is_daily_spin_available() else 0)

	var badges := {"daily": daily_c, "weekly": weekly_c, "career": career_c, "rewards": rew_c}
	var names := {"daily": "QUOTIDIENNES", "weekly": "HEBDOMADAIRES", "career": "EXPLOITS", "rewards": "SÉRIE 7J & ROUE"}
	for tk in _tab_btns:
		var tb: Button = _tab_btns[tk]
		var cnt: int = int(badges.get(tk, 0))
		tb.text = "%s (%d)" % [names[tk], cnt] if cnt > 0 else names[tk]
		if tk == _active_tab:
			UITheme.style_gold_button(tb, 13, 14)
		else:
			UITheme.style_button(tb, Color(0.18, 0.10, 0.42), Color(0.46, 0.34, 0.84), 13, 14)

	var tampered := ProgressionSecurity.is_clock_rollback_detected(GameState.player_profile)
	if tampered:
		_security_lbl.text = "⚠ Horloge système incohérente — gains bloqués"
		UITheme.apply_label_style(_security_lbl, 12, Color(1.0, 0.42, 0.36), true, 1)
	else:
		var cloud_tag := "Cloud + Registre SHA-256" if (SupabaseClient != null and SupabaseClient.has_valid_session()) else "Registre local SHA-256"
		_security_lbl.text = "✓ Intégrité vérifiée (%s)" % cloud_tag
		UITheme.apply_label_style(_security_lbl, 12, Color(0.46, 1.0, 0.68), true, 1)

	for c in _content_box.get_children():
		c.queue_free()

	match _active_tab:
		"daily":
			_reset_lbl.text = "Réinitialisation UTC dans : %s  •  3 missions fixes par jour" % ProgressionSecurity.format_utc_daily_countdown()
			_render_mission_list(GameState.get_active_missions(), "daily")
		"weekly":
			_reset_lbl.text = "Réinitialisation hebdomadaire UTC dans : %s  •  2 défis majeurs" % ProgressionSecurity.format_utc_weekly_countdown()
			_render_mission_list(GameState.get_weekly_missions(), "weekly")
		"career":
			_reset_lbl.text = "Exploits permanents de carrière  •  Réclamation unique garantie"
			_render_career_list()
		"rewards":
			_reset_lbl.text = "Connexion quotidienne UTC (%s)  •  1 bonus & 1 roue par jour" % ProgressionSecurity.format_utc_daily_countdown()
			_render_rewards_tab(streak_st)

func _render_mission_list(missions: Array[Dictionary], tier: String) -> void:
	for i in range(missions.size()):
		var m: Dictionary = missions[i]
		var def := MissionManager.get_mission_def(str(m.get("id", "")))
		if def.is_empty():
			continue
		var prog := int(m.get("progress", 0))
		var goal := int(def.get("goal", 1))
		var claimed := bool(m.get("claimed", false))
		var can_claim := (prog >= goal) and not claimed
		var mcol: Color = def.get("color", UITheme.COL_CYAN_TOP)

		var row_card := PanelContainer.new()
		row_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
			Color(0.22, 0.14, 0.54, 0.96) if can_claim else (Color(0.11, 0.16, 0.28, 0.85) if claimed else Color(0.15, 0.09, 0.38, 0.92)),
			UITheme.COL_BORDER_GOLD if can_claim else (Color(0.32, 0.72, 0.46) if claimed else mcol),
			16, 3 if can_claim else 2, 14, 10, 6
		))
		_content_box.add_child(row_card)

		var rh := HBoxContainer.new()
		rh.add_theme_constant_override("separation", 12)
		row_card.add_child(rh)

		var ico := TextureRect.new()
		var ipath := str(def.get("icon", "res://assets/ui/icon_trophy.png"))
		if ResourceLoader.exists(ipath):
			ico.texture = load(ipath)
		ico.custom_minimum_size = Vector2(46, 46)
		ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rh.add_child(ico)

		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_theme_constant_override("separation", 4)
		rh.add_child(tv)

		var tl := Label.new()
		tl.text = "%s  •  +%d Coins  •  +%d XP" % [MissionManager.get_localized_title(def), int(def["coins"]), int(def["xp"])]
		UITheme.apply_label_style(tl, 15, Color(1.0, 0.90, 0.30) if can_claim else Color.WHITE, true, 2)
		tv.add_child(tl)

		var dl := Label.new()
		dl.text = MissionManager.get_localized_desc(def, prog)
		UITheme.apply_label_style(dl, 13, Color(0.86, 0.90, 1.0), false, 1)
		tv.add_child(dl)

		var pbar := ProgressBar.new()
		pbar.min_value = 0.0
		pbar.max_value = float(goal)
		pbar.value = float(mini(prog, goal))
		pbar.show_percentage = false
		pbar.custom_minimum_size = Vector2(0, 10)
		tv.add_child(pbar)

		var act_btn := Button.new()
		act_btn.custom_minimum_size = Vector2(142, 44)
		act_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if claimed:
			act_btn.text = "✓ RÉCLAMÉ"
			act_btn.disabled = true
			UITheme.style_green_button(act_btn, 13, 14)
		elif can_claim:
			act_btn.text = "RÉCLAMER"
			UITheme.style_gold_button(act_btn, 14, 14)
			var idx_c := i
			var tier_c := tier
			act_btn.pressed.connect(func():
				if _claim_lock:
					return
				_claim_lock = true
				var res := GameState.claim_mission(idx_c) if tier_c == "daily" else GameState.claim_weekly_mission(idx_c)
				_claim_lock = false
				if bool(res.get("ok", false)):
					AudioManager.play_sfx("victory")
					GameState.trigger_haptic(35)
					rewards_updated.emit("✓ +%d Coins & +%d XP crédités !" % [int(res["coins"]), int(res["xp"])])
				else:
					AudioManager.play_sfx("click")
					rewards_updated.emit("⚠ " + str(res.get("error", "Réclamation impossible.")))
				_refresh_all()
			)
		else:
			act_btn.text = "%d / %d" % [prog, goal]
			act_btn.disabled = true
			UITheme.style_purple_button(act_btn, 14, 14)
		rh.add_child(act_btn)

func _render_career_list() -> void:
	for def in MissionManager.CAREER_MILESTONES:
		var cid := str(def["id"])
		var prog := MissionManager.get_career_progress(def, GameState.player_profile, GameState.ranked_profile)
		var goal := int(def.get("goal", 1))
		var claimed := ProgressionSecurity.has_claimed(GameState.player_profile, "career:" + cid)
		var can_claim := (prog >= goal) and not claimed
		var mcol: Color = def.get("color", UITheme.COL_BORDER_GOLD)

		var row_card := PanelContainer.new()
		row_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
			Color(0.22, 0.14, 0.54, 0.96) if can_claim else (Color(0.11, 0.16, 0.28, 0.85) if claimed else Color(0.14, 0.08, 0.36, 0.90)),
			UITheme.COL_BORDER_GOLD if can_claim else (Color(0.32, 0.72, 0.46) if claimed else mcol),
			16, 3 if can_claim else 2, 14, 9, 5
		))
		_content_box.add_child(row_card)

		var rh := HBoxContainer.new()
		rh.add_theme_constant_override("separation", 12)
		row_card.add_child(rh)

		var ico := TextureRect.new()
		var ipath := str(def.get("icon", "res://assets/ui/icon_trophy.png"))
		if ResourceLoader.exists(ipath):
			ico.texture = load(ipath)
		ico.custom_minimum_size = Vector2(42, 42)
		ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		rh.add_child(ico)

		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_theme_constant_override("separation", 3)
		rh.add_child(tv)

		var tl := Label.new()
		tl.text = "%s  •  +%d Coins  •  +%d XP" % [MissionManager.get_localized_title(def), int(def["coins"]), int(def["xp"])]
		UITheme.apply_label_style(tl, 15, Color(1.0, 0.90, 0.30) if can_claim else Color.WHITE, true, 2)
		tv.add_child(tl)

		var dl := Label.new()
		dl.text = MissionManager.get_localized_desc(def, prog)
		UITheme.apply_label_style(dl, 13, Color(0.86, 0.90, 1.0), false, 1)
		tv.add_child(dl)

		var pbar := ProgressBar.new()
		pbar.min_value = 0.0
		pbar.max_value = float(goal)
		pbar.value = float(mini(prog, goal))
		pbar.show_percentage = false
		pbar.custom_minimum_size = Vector2(0, 9)
		tv.add_child(pbar)

		var act_btn := Button.new()
		act_btn.custom_minimum_size = Vector2(142, 42)
		act_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if claimed:
			act_btn.text = "✓ ACCOMPLI"
			act_btn.disabled = true
			UITheme.style_green_button(act_btn, 13, 14)
		elif can_claim:
			act_btn.text = "RÉCLAMER"
			UITheme.style_gold_button(act_btn, 14, 14)
			var cid_c := cid
			act_btn.pressed.connect(func():
				if _claim_lock:
					return
				_claim_lock = true
				var res := GameState.claim_career_milestone(cid_c)
				_claim_lock = false
				if bool(res.get("ok", false)):
					AudioManager.play_sfx("victory")
					rewards_updated.emit("✓ Exploit validé : +%d Coins & +%d XP !" % [int(res["coins"]), int(res["xp"])])
				else:
					AudioManager.play_sfx("click")
					rewards_updated.emit("⚠ " + str(res.get("error", "Impossible.")))
				_refresh_all()
			)
		else:
			act_btn.text = "%d / %d" % [mini(prog, goal), goal]
			act_btn.disabled = true
			UITheme.style_purple_button(act_btn, 13, 14)
		rh.add_child(act_btn)

func _render_rewards_tab(st: Dictionary) -> void:
	# 7-Day Strict Login Streak Grid
	var streak_hdr := Label.new()
	streak_hdr.text = "SÉRIE DE CONNEXION QUOTIDIENNE (7 JOURS)"
	UITheme.apply_label_style(streak_hdr, 16, Color(1.0, 0.90, 0.34), true, 2)
	_content_box.add_child(streak_hdr)

	var grid := GridContainer.new()
	grid.columns = 7
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	_content_box.add_child(grid)

	var claimed_today := bool(st["claimed_today"])
	var next_day := int(st["next_day"])
	var cur_day := int(st["current_day"])

	for rew in ProgressionSecurity.DAILY_STREAK_REWARDS:
		var dnum := int(rew["day"])
		var is_done := (dnum <= cur_day and claimed_today) or (not claimed_today and dnum < next_day)
		var is_today := (not claimed_today and dnum == next_day)
		var cell := PanelContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.custom_minimum_size = Vector2(0, 128)
		cell.add_theme_stylebox_override("panel", UITheme.make_panel_style(
			Color(0.24, 0.16, 0.58, 0.98) if is_today else (Color(0.11, 0.22, 0.26, 0.92) if is_done else Color(0.13, 0.08, 0.32, 0.88)),
			UITheme.COL_BORDER_GOLD if is_today else (Color(0.32, 0.92, 0.54) if is_done else Color(0.42, 0.32, 0.72)),
			14, 3 if is_today else 2, 8, 8, 4
		))
		grid.add_child(cell)

		var cv := VBoxContainer.new()
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		cv.add_theme_constant_override("separation", 4)
		cell.add_child(cv)

		var dl := Label.new()
		dl.text = "JOUR %d" % dnum
		dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UITheme.apply_label_style(dl, 12, Color(1.0, 0.88, 0.34) if is_today else Color(0.84, 0.88, 1.0), true, 1)
		cv.add_child(dl)

		var cl := Label.new()
		cl.text = "+%d\nCoins" % int(rew["coins"])
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UITheme.apply_label_style(cl, 14, Color.WHITE, true, 2)
		cv.add_child(cl)

		var xl := Label.new()
		xl.text = "+%d XP" % int(rew["xp"])
		xl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UITheme.apply_label_style(xl, 11, Color(0.56, 0.94, 1.0), true, 1)
		cv.add_child(xl)

		var sl := Label.new()
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if is_done:
			sl.text = "✓ REÇU"
			UITheme.apply_label_style(sl, 11, Color(0.42, 1.0, 0.62), true, 1)
		elif is_today:
			sl.text = "PRÊT !"
			UITheme.apply_label_style(sl, 11, Color(1.0, 0.90, 0.24), true, 1)
		else:
			sl.text = "Verrouillé"
			UITheme.apply_label_style(sl, 10, Color(0.64, 0.62, 0.82), false, 1)
		cv.add_child(sl)

	# Action Row: Claim Today's Streak + Open Daily Wheel
	var act_row := HBoxContainer.new()
	act_row.alignment = BoxContainer.ALIGNMENT_CENTER
	act_row.add_theme_constant_override("separation", 16)
	_content_box.add_child(act_row)

	var claim_streak_btn := Button.new()
	claim_streak_btn.custom_minimum_size = Vector2(310, 56)
	if claimed_today:
		claim_streak_btn.text = "✓ BONUS DU JOUR RÉCLAMÉ"
		claim_streak_btn.disabled = true
		UITheme.style_green_button(claim_streak_btn, 15, 18)
	else:
		var r_today: Dictionary = st["reward"]
		claim_streak_btn.text = "RÉCLAMER JOUR %d (+%d COINS)" % [next_day, int(r_today["coins"])]
		UITheme.style_gold_button(claim_streak_btn, 15, 18)
		claim_streak_btn.pressed.connect(func():
			if _claim_lock:
				return
			_claim_lock = true
			var res := GameState.claim_daily_login_bonus()
			_claim_lock = false
			if bool(res.get("ok", false)):
				AudioManager.play_sfx("victory")
				rewards_updated.emit("✓ Jour %d validé : +%d Coins & +%d XP !" % [int(res["day"]), int(res["coins"]), int(res["xp"])])
			else:
				AudioManager.play_sfx("click")
				rewards_updated.emit("⚠ " + str(res.get("error", "Déjà réclamé.")))
			_refresh_all()
		)
	act_row.add_child(claim_streak_btn)

	var wheel_btn := Button.new()
	wheel_btn.custom_minimum_size = Vector2(310, 56)
	var spin_ok := GameState.is_daily_spin_available()
	wheel_btn.text = "ROUE QUOTIDIENNE (DISPONIBLE !)" if spin_ok else "ROUE QUOTIDIENNE (VOIR)"
	if spin_ok:
		UITheme.style_cyan_button(wheel_btn, 15, 18)
	else:
		UITheme.style_purple_button(wheel_btn, 15, 18)
	wheel_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		visible = false
		daily_spin_requested.emit()
	)
	act_row.add_child(wheel_btn)
