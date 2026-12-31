extends Control
class_name AscentCareerModal

# ==============================================================================
# MAWA RIVALS — AAA "MON ASCENSION & LIGUES" CAREER MODAL
# - Procedural League Crest (Bronze 10 -> GOD 1 -> Infinite Ascension ★1..★∞)
# - Live 10-Race Visual Pill Track + 4-Zone Threshold Bar (Maintien / +1 / +2 / +3)
# - Interactive "Sécuriser (+1) vs Doubler la Mise (+2/+3)" Early Lock-In CTA
# - Active Mutators, Division-1 Boss Guardian Preview, Rival Némésis & AI Player Profile
# - Full Scrollable Infinite Ladder Roadmap
# ==============================================================================

signal career_updated(toast_msg: String)
signal play_requested()

var _card: PanelContainer
var _content_box: VBoxContainer
var _scroll: ScrollContainer

func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_shell()

func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close_modal()
		get_viewport().set_input_as_handled()

func open_modal() -> void:
	_rebuild_content()
	visible = true
	if _scroll != null:
		_scroll.scroll_vertical = 0

func close_modal() -> void:
	AudioManager.play_sfx("click")
	visible = false

func _build_shell() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.02, 0.10, 0.80)
	dim.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			close_modal()
	)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_card = PanelContainer.new()
	_card.custom_minimum_size = Vector2(920, 610)
	_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.08, 0.05, 0.24, 0.98), UITheme.COL_BORDER_GOLD, 22, 3, 20, 16, 18
	))
	center.add_child(_card)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	_card.add_child(root_v)

	# Top Header Bar
	var top_h := HBoxContainer.new()
	top_h.alignment = BoxContainer.ALIGNMENT_CENTER
	root_v.add_child(top_h)

	var title_lbl := Label.new()
	title_lbl.text = "🏆  L'ASCENSION INFINIE MAWA"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_label_style(title_lbl, 22, UITheme.COL_BORDER_GOLD, true, 3)
	top_h.add_child(title_lbl)

	var play_now_btn := Button.new()
	play_now_btn.text = "▶  LANCER UNE COURSE"
	play_now_btn.custom_minimum_size = Vector2(210, 40)
	UITheme.style_green_button(play_now_btn, 14, 14)
	play_now_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		visible = false
		play_requested.emit()
	)
	top_h.add_child(play_now_btn)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(10, 1)
	top_h.add_child(spacer)

	var close_btn := Button.new()
	close_btn.text = "✕"
	UITheme.style_circle_button(close_btn, 40)
	close_btn.pressed.connect(close_modal)
	top_h.add_child(close_btn)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_v.add_child(_scroll)

	_content_box = VBoxContainer.new()
	_content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_box.add_theme_constant_override("separation", 12)
	_scroll.add_child(_content_box)

func _rebuild_content() -> void:
	if _content_box == null:
		return
	for ch in _content_box.get_children():
		ch.queue_free()

	var snap := GameState.get_league_season_snapshot()
	var tier: Dictionary = snap["tier"]
	var tier_idx: int = int(snap["league_index"])
	var col: Color = snap["color"]
	var acc: Color = snap.get("accent", col.lightened(0.28))

	# --- 1. HERO CREST + 10-RACE TOUR TRACK ---
	var hero_panel := PanelContainer.new()
	hero_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.12, 0.08, 0.34, 0.96), col, 16, 2, 16, 12, 10
	))
	_content_box.add_child(hero_panel)

	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 8)
	hero_panel.add_child(hv)

	var crest_row := HBoxContainer.new()
	crest_row.add_theme_constant_override("separation", 14)
	hv.add_child(crest_row)

	# Procedural Crest Shield
	var shield := PanelContainer.new()
	shield.custom_minimum_size = Vector2(96, 86)
	shield.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		col.darkened(0.68), col, 18, 3, 8, 6, 8
	))
	crest_row.add_child(shield)
	var sv := VBoxContainer.new()
	sv.alignment = BoxContainer.ALIGNMENT_CENTER
	shield.add_child(sv)
	var s_ico := Label.new()
	s_ico.text = str(snap["icon"])
	s_ico.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_label_style(s_ico, 30, Color.WHITE, false, 2)
	sv.add_child(s_ico)
	var s_div := Label.new()
	s_div.text = ("★%d" % int(snap["ascension_star"])) if int(snap["ascension_star"]) > 0 else ("DIV %d" % int(snap["division"]))
	s_div.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_label_style(s_div, 13, acc, true, 2)
	sv.add_child(s_div)

	var info_v := VBoxContainer.new()
	info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_v.add_theme_constant_override("separation", 3)
	crest_row.add_child(info_v)

	var rank_h := HBoxContainer.new()
	rank_h.add_theme_constant_override("separation", 10)
	info_v.add_child(rank_h)

	var r_title := Label.new()
	r_title.text = "%s %s" % [str(snap["icon"]), str(snap["display_name"]).to_upper()]
	UITheme.apply_label_style(r_title, 22, col, true, 3)
	rank_h.add_child(r_title)

	if bool(snap.get("arrival_shield", false)):
		var sh_pill := _make_tag_pill("🛡 BOUCLIER D'ARRIVÉE", Color(0.12, 0.34, 0.54), Color(0.42, 0.88, 1.0))
		rank_h.add_child(sh_pill)
	if bool(snap.get("is_boss_next_race", false)):
		var bs_pill := _make_tag_pill("⚔️ PROCHAINE COURSE : GARDIEN BOSS !", Color(0.46, 0.14, 0.14), UITheme.COL_BORDER_GOLD)
		rank_h.add_child(bs_pill)
	elif bool(snap.get("is_boss_gate", false)):
		var bg_pill := _make_tag_pill("👑 PORTE DE LIGUE (DIV 1)", Color(0.36, 0.24, 0.08), UITheme.COL_BORDER_GOLD)
		rank_h.add_child(bg_pill)

	var desc_lbl := Label.new()
	desc_lbl.text = "%s  •  Saison #%d  •  Record : %s  •  Trophées : %d" % [
		str(tier.get("desc", "")),
		int(snap["season_number"]),
		str(LeagueSeasonSystem.describe_step(int(snap["highest_step"]))["display_name"]),
		int(GameState.ranked_profile.get("trophies", 120))
	]
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_label_style(desc_lbl, 12, Color(0.86, 0.90, 1.0), false, 1)
	info_v.add_child(desc_lbl)

	var thresh_lbl := Label.new()
	var stay_txt := ("🔻 Maintien : %d pts   |   " % int(snap["stay_pts"])) if int(snap["stay_pts"]) > 0 else "🛡 Sans relégation   |   "
	thresh_lbl.text = "%s🟢 Montée (+1) : %d pts   |   ⭐ Super-Saut (+2) : %d pts   |   ⚡ Blitz (+3) : %d pts" % [
		stay_txt, int(snap["promote_pts"]), int(snap["super_jump_pts"]), int(snap["blitz_jump_pts"])
	]
	thresh_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_label_style(thresh_lbl, 12, Color(1.0, 0.92, 0.62), true, 1)
	info_v.add_child(thresh_lbl)

	# Visual 10-Race Pill Track
	var pills_row := HBoxContainer.new()
	pills_row.add_theme_constant_override("separation", 6)
	hv.add_child(pills_row)
	var hist: Array = snap.get("history", [])
	var played := int(snap["races_played"])
	for r_idx in range(LeagueSeasonSystem.RACES_PER_SEASON):
		var pill := PanelContainer.new()
		pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pill.custom_minimum_size = Vector2(0, 44)
		var p_bg := Color(0.08, 0.06, 0.22, 0.90)
		var p_bd := Color(0.32, 0.34, 0.56, 0.72)
		var p_txt := "C%d" % (r_idx + 1)
		var p_col := Color(0.62, 0.68, 0.84)
		if r_idx < hist.size():
			var rec: Dictionary = hist[r_idx]
			var pts_r := int(rec.get("pts", 0))
			var rk_r := int(rec.get("rank", 4))
			p_txt = "+%d" % pts_r
			if rk_r == 1 and not bool(rec.get("abandoned", false)):
				p_bg = Color(0.10, 0.40, 0.22, 0.96)
				p_bd = Color(0.38, 0.96, 0.56)
				p_col = Color(1.0, 0.96, 0.52)
			elif rk_r == 2:
				p_bg = Color(0.12, 0.28, 0.52, 0.96)
				p_bd = Color(0.42, 0.82, 1.0)
				p_col = Color.WHITE
			elif rk_r == 3:
				p_bg = Color(0.38, 0.24, 0.08, 0.96)
				p_bd = Color(1.0, 0.68, 0.24)
				p_col = Color(1.0, 0.90, 0.68)
			else:
				p_bg = Color(0.38, 0.10, 0.14, 0.96)
				p_bd = Color(1.0, 0.34, 0.34)
				p_col = Color(1.0, 0.78, 0.78)
		elif r_idx == played:
			p_bg = Color(0.24, 0.16, 0.52, 0.96)
			p_bd = UITheme.COL_BORDER_GOLD
			p_txt = "⚔️ C10" if (r_idx == 9 and bool(snap["is_boss_gate"])) else ("▶ C%d" % (r_idx + 1))
			p_col = UITheme.COL_BORDER_GOLD
		elif r_idx == 9 and bool(snap["is_boss_gate"]):
			p_bd = Color(1.0, 0.66, 0.22, 0.85)
			p_txt = "👑 BOSS"
			p_col = Color(1.0, 0.84, 0.34)
		pill.add_theme_stylebox_override("panel", UITheme.make_panel_style(p_bg, p_bd, 10, 2, 4, 4, 2))
		var plbl := Label.new()
		plbl.text = p_txt
		plbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		plbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		UITheme.apply_label_style(plbl, 12, p_col, true, 1)
		pill.add_child(plbl)
		pills_row.add_child(pill)

	# Progress Summary + Optional Early Lock-In Dilemma ("Sécuriser +1 vs Doubler la Mise")
	var prog_row := HBoxContainer.new()
	prog_row.add_theme_constant_override("separation", 12)
	hv.add_child(prog_row)

	var p_summary := Label.new()
	p_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_summary.text = "Score actuel : %d pts sur %d/10 courses  •  Encore %d course(s) restante(s)" % [
		int(snap["points"]), played, int(snap["races_left"])
	]
	UITheme.apply_label_style(p_summary, 13, Color.WHITE, true, 2)
	prog_row.add_child(p_summary)

	if bool(snap.get("can_lock_early", false)):
		var lock_btn := Button.new()
		lock_btn.text = "✓ VALIDER LA MONTÉE (+1) MAINTENANT"
		lock_btn.custom_minimum_size = Vector2(290, 38)
		UITheme.style_green_button(lock_btn, 13, 12)
		lock_btn.pressed.connect(func():
			var lres := GameState.lock_promotion_early()
			if bool(lres.get("ok", false)):
				AudioManager.play_sfx("victory", 0.0, 0.9)
				var msg := "🏆 Montée validée vers %s ! (+%d Coins, +%d XP)" % [str(lres["new_display"]), int(lres["coins_bonus"]), int(lres["xp_bonus"])]
				_rebuild_content()
				career_updated.emit(msg)
		)
		prog_row.add_child(lock_btn)

	# --- 2. TACTICAL BRIEFING CARDS (MUTATORS/BOSS/PROFILE + RIVAL NEMESIS) ---
	var cards_h := HBoxContainer.new()
	cards_h.add_theme_constant_override("separation", 12)
	_content_box.add_child(cards_h)

	# Left Card: Mutators, Boss & AI Style Profile
	var left_card := PanelContainer.new()
	left_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.11, 0.07, 0.28, 0.94), Color(0.46, 0.56, 0.98, 0.80), 14, 2, 14, 10, 6
	))
	cards_h.add_child(left_card)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 6)
	left_card.add_child(lv)

	var mut_cnt := MatchMutatorDirector.get_mutator_count_for_tier(tier_idx)
	var next_muts := MatchMutatorDirector.roll_mutators_for_match(tier_idx, int(snap["global_step"]), int(snap["season_number"]), played + 1, GameState.bot_difficulty)
	var mut_line := "Classique (déblocage Mutateurs en Ligue Or)" if mut_cnt <= 0 else ("%d Mutateur(s) : %s" % [next_muts.size(), MatchMutatorDirector.format_mutator_strip(next_muts)])
	var l1 := Label.new()
	l1.text = "⚡ CONTRAT PROCHAINE COURSE\n%s" % mut_line
	l1.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_label_style(l1, 12, Color(0.94, 0.96, 1.0), true, 1)
	lv.add_child(l1)

	var boss_g: Dictionary = snap.get("boss_guardian", {})
	var l2 := Label.new()
	l2.text = "👑 GARDIEN DE DIVISION 1 : %s (%s)" % [str(boss_g.get("name", "Gardien")), str(boss_g.get("title", ""))]
	l2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_label_style(l2, 12, Color(1.0, 0.86, 0.34), true, 1)
	lv.add_child(l2)

	var pstyle: Dictionary = snap.get("player_style", {})
	var l3 := Label.new()
	l3.text = "%s TON PROFIL VU PAR L'IA : %s\n%s" % [str(pstyle.get("icon", "🔍")), str(pstyle.get("title", "")), str(pstyle.get("counter_hint", ""))]
	l3.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_label_style(l3, 12, Color(0.76, 0.94, 1.0), false, 1)
	lv.add_child(l3)

	# Right Card: Rival Némésis de la Tournée
	var right_card := PanelContainer.new()
	right_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.18, 0.06, 0.24, 0.94), Color(1.0, 0.34, 0.54, 0.82), 14, 2, 14, 10, 6
	))
	cards_h.add_child(right_card)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 6)
	right_card.add_child(rv)

	var nem: Dictionary = snap.get("nemesis", {})
	var r1 := Label.new()
	if nem.is_empty():
		r1.text = "☠️ RIVAL NÉMÉSIS DE TOURNÉE\nSe débloque en Ligue 💚 Émeraude 10 !\nUn rival dédié cumule des points sur tes 10 courses. Finis devant lui pour rafler +200 Coins, +150 XP & +3 pts !"
	else:
		var my_p := int(snap["points"])
		var nem_p := int(nem.get("points", 0))
		var lead_txt := "✅ Tu es DEVANT (+%d pts) !" % (my_p - nem_p) if my_p > nem_p else ("⚠ Il mène de %d pts !" % (nem_p - my_p) if nem_p > my_p else "⚖ Égalité parfaite !")
		r1.text = "☠️ RIVAL NÉMÉSIS : %s\nToi : %d pts   vs   %s : %d pts\n%s\nPrime 10/10 : +200 Coins • +150 XP • +3 pts bonus" % [
			str(nem.get("name", "Némésis")), my_p, str(nem.get("name", "")), nem_p, lead_txt
		]
	r1.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_label_style(r1, 12, Color(1.0, 0.86, 0.90), true, 1)
	rv.add_child(r1)

	# --- 2B. CHARTED 40-WORLD DISCOVERY ROADMAP (PARCOURS DES MONDES DÉCOUVERTS) ---
	var unl_cnt := int(snap.get("unlocked_worlds_count", 1))
	var tot_cnt := int(snap.get("total_worlds_count", 40))
	var stage_w: Dictionary = snap.get("stage_world", {})
	var cur_stage_aid := str(stage_w.get("arena_id", "ciel_eternel"))
	var peak_s := int(snap.get("highest_step", 0))

	var world_hdr := Label.new()
	world_hdr.text = "🌍  PARCOURS DES MONDES DÉCOUVERTS (%d / %d DÉBLOQUÉS — GAGNE EN LIGUE POUR EXPLORER LA SUITE)" % [unl_cnt, tot_cnt]
	UITheme.apply_label_style(world_hdr, 14, Color(0.46, 0.94, 1.0), true, 2)
	_content_box.add_child(world_hdr)

	var world_grid := GridContainer.new()
	world_grid.columns = 4
	world_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	world_grid.add_theme_constant_override("h_separation", 8)
	world_grid.add_theme_constant_override("v_separation", 8)
	_content_box.add_child(world_grid)

	for w_entry: Dictionary in LeagueSeasonSystem.WORLD_PROGRESSION_ROAD:
		var w_num := int(w_entry["world_num"])
		var u_step := int(w_entry["unlock_step"])
		var aid := str(w_entry["arena_id"])
		var a_info := ArenaCatalog.get_arena(aid)
		var unlocked := (u_step <= peak_s)
		var is_active_stage := (aid == cur_stage_aid)
		var step_desc := LeagueSeasonSystem.describe_step(u_step)

		var wp := PanelContainer.new()
		wp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var wbg := Color(0.20, 0.14, 0.48, 0.98) if is_active_stage else (Color(0.10, 0.22, 0.20, 0.88) if unlocked else Color(0.07, 0.05, 0.18, 0.78))
		var wbd := UITheme.COL_BORDER_GOLD if is_active_stage else (Color(0.32, 0.86, 0.62, 0.72) if unlocked else Color(0.28, 0.26, 0.46, 0.55))
		wp.add_theme_stylebox_override("panel", UITheme.make_panel_style(wbg, wbd, 10, 2 if is_active_stage else 1, 8, 6, 2))
		world_grid.add_child(wp)

		var wv := VBoxContainer.new()
		wv.add_theme_constant_override("separation", 2)
		wp.add_child(wv)

		var wt := Label.new()
		wt.clip_text = true
		if unlocked:
			wt.text = "#%d %s %s" % [w_num, str(a_info["badge"]), str(a_info["short_name"])]
			UITheme.apply_label_style(wt, 12, UITheme.COL_BORDER_GOLD if is_active_stage else Color.WHITE, true, 1)
		else:
			wt.text = "🔒 Monde #%d — ???" % w_num
			UITheme.apply_label_style(wt, 12, Color(0.62, 0.64, 0.80), true, 1)
		wv.add_child(wt)

		var ws := Label.new()
		ws.clip_text = true
		if is_active_stage:
			ws.text = "📍 ÉTAPE ACTUELLE"
			UITheme.apply_label_style(ws, 10, Color(1.0, 0.90, 0.36), true, 1)
		elif unlocked:
			ws.text = "✓ Découvert (%s)" % str(step_desc["display_name"])
			UITheme.apply_label_style(ws, 10, Color(0.52, 0.96, 0.70), false, 1)
		else:
			ws.text = "Atteindre %s %s" % [str(step_desc["icon"]), str(step_desc["display_name"])]
			UITheme.apply_label_style(ws, 10, Color(0.72, 0.76, 0.92), false, 1)
		wv.add_child(ws)

	# --- 3. FULL INFINITE LADDER ROADMAP ---
	var road_hdr := Label.new()
	road_hdr.text = "📈  ÉCHELLE DES LIGUES (12 PALIERS × 10 DIVISIONS + ASCENSION PROCÉDURALE ★∞)"
	UITheme.apply_label_style(road_hdr, 14, UITheme.COL_BORDER_GOLD, true, 2)
	_content_box.add_child(road_hdr)

	var max_show_tier := maxi(LeagueSeasonSystem.BASE_TIER_COUNT + 2, tier_idx + 2)
	for ti in range(max_show_tier + 1):
		var tinfo := LeagueSeasonSystem.get_tier(ti)
		var is_cur := (ti == tier_idx)
		var is_done := (ti < tier_idx)
		var tcol: Color = tinfo["color"]

		var row := PanelContainer.new()
		var bg := Color(0.18, 0.12, 0.44, 0.98) if is_cur else (Color(0.08, 0.18, 0.16, 0.82) if is_done else Color(0.09, 0.06, 0.24, 0.80))
		var bd := tcol if is_cur else (Color(0.30, 0.78, 0.52, 0.60) if is_done else Color(0.30, 0.30, 0.52, 0.55))
		row.add_theme_stylebox_override("panel", UITheme.make_panel_style(bg, bd, 10, 2 if is_cur else 1, 12, 7, 2))
		_content_box.add_child(row)

		var rh := HBoxContainer.new()
		rh.add_theme_constant_override("separation", 10)
		row.add_child(rh)

		var t_name := Label.new()
		var div_range := "10 → 1" if ti < LeagueSeasonSystem.BASE_TIER_COUNT else "Procédural Infini"
		t_name.text = "%s %s (%s)" % [str(tinfo["icon"]), str(tinfo["name"]), div_range]
		t_name.custom_minimum_size = Vector2(225, 0)
		UITheme.apply_label_style(t_name, 13, tcol if (is_cur or not is_done) else Color(0.62, 0.94, 0.72), true, 1)
		rh.add_child(t_name)

		var t_feat := Label.new()
		t_feat.text = str(tinfo.get("unlock_feature", tinfo.get("desc", "")))
		t_feat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t_feat.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UITheme.apply_label_style(t_feat, 12, Color(0.88, 0.92, 1.0), false, 1)
		rh.add_child(t_feat)

		var t_st := Label.new()
		if is_cur:
			t_st.text = "◀ %s" % str(snap["display_name"]).to_upper()
			UITheme.apply_label_style(t_st, 12, UITheme.COL_BORDER_GOLD, true, 1)
		elif is_done:
			t_st.text = "✓ CONQUIS"
			UITheme.apply_label_style(t_st, 11, Color(0.46, 0.96, 0.64), true, 1)
		else:
			t_st.text = "🔒 %d+ pts" % int(tinfo["promote_pts"])
			UITheme.apply_label_style(t_st, 11, Color(0.66, 0.70, 0.86), false, 1)
		rh.add_child(t_st)

func _make_tag_pill(txt: String, bg: Color, bd: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UITheme.make_panel_style(bg, bd, 8, 2, 8, 3, 2))
	var l := Label.new()
	l.text = txt
	UITheme.apply_label_style(l, 11, Color.WHITE, true, 1)
	p.add_child(l)
	return p
