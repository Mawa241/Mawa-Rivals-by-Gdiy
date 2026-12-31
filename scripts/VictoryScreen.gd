extends Control

var _hero_preview: PawnPreview3D
var _partner_preview: PawnPreview3D
var _bg_shader_mat: ShaderMaterial
var _hero_trophy: TextureRect
var _anim_time: float = 0.0
var _hero_base_y: float = 12.0
var _settings_modal: SettingsModal

# Killcam / Replay modal state
var _killcam_modal: Control
var _kc_open_btn: Button
var _kc_playing: bool = true
var _kc_speed: float = 1.0
var _kc_time: float = 0.0
var _kc_duration: float = 8.0
var _kc_slider: HSlider
var _kc_time_lbl: Label
var _kc_play_btn: Button
var _kc_speed_btns: Dictionary = {}
var _kc_stage: Control
var _kc_video_player: VideoStreamPlayer
var _kc_video_tex: TextureRect
var _kc_fallback_grid: GridContainer
var _kc_pawns: Array[TextureRect] = []
var _kc_flash: ColorRect
var _kc_event_badge: Label
var _kc_download_btn: Button
var _kc_open_video_btn: Button
var _kc_open_folder_btn: Button
var _kc_status_lbl: Label
var _kc_web_video_mounted: bool = false
var _kc_native_video_mounted: bool = false
var _toast_lbl: Label
var _toast_panel: PanelContainer
var _toast_tween: Tween

func _ready() -> void:
	PillowfortGamepad.clear_controls()
	TimeOfDaySystem.randomize_for_scene(-1)
	theme = UITheme.build_theme()
	AudioManager.play_sfx("victory", 0.0)
	_build_ui()
	TelemetryClient.set_screen_context("VictoryScreen")

func _exit_tree() -> void:
	ReplayRecorder.discard_recording(false)

func _process(delta: float) -> void:
	_anim_time += delta
	TimeOfDaySystem.advance(delta)
	UITheme.apply_stadium_time_of_day(_bg_shader_mat)
	if _hero_trophy != null and is_instance_valid(_hero_trophy):
		var bob := sin(_anim_time * 3.8) * 5.0
		_hero_trophy.position.y = _hero_base_y + 20.0 + bob

	if _killcam_modal != null and _killcam_modal.visible:
		if _kc_web_video_mounted:
			ReplayRecorder.update_web_video_overlay_rect(_kc_stage.get_global_rect(), get_viewport().get_visible_rect().size)
		elif _kc_native_video_mounted and _kc_video_player != null:
			if not _kc_video_player.is_playing() and _kc_playing:
				_kc_video_player.play()
			_kc_time = clampf(_kc_video_player.stream_position, 0.0, maxf(0.1, _kc_duration))
			_kc_slider.set_value_no_signal(_kc_time)
			_kc_time_lbl.text = "%d:%02d / %d:%02d" % [
				int(_kc_time) / 60, int(_kc_time) % 60,
				int(_kc_duration) / 60, int(_kc_duration) % 60,
			]
			_kc_event_badge.text = "MATCH INTÉGRAL • 25 FPS • %d:%02d / %d:%02d" % [
				int(_kc_time) / 60, int(_kc_time) % 60,
				int(_kc_duration) / 60, int(_kc_duration) % 60,
			]
		else:
			if _kc_playing:
				_kc_time += delta * _kc_speed
				if _kc_time >= _kc_duration:
					_kc_time = 0.0
				_kc_slider.set_value_no_signal(_kc_time)
			_update_killcam_visuals()

func _build_ui() -> void:
	var stats := GameState.last_match_stats
	var win_char: String = str(stats.get("winner_char_id", "bleu"))
	var win_name: String = str(stats.get("winner_name", GameState.get_player_pseudo()))
	var human_won: bool = bool(stats.get("human_won", true))
	var all_bots: bool = bool(stats.get("all_bots", false))
	var xp_gained: int = int(stats.get("xp_gained", 350 if human_won else 150))
	var newly_unlocked: Array = stats.get("newly_unlocked_cosmetics", [])
	var ranked_res: Dictionary = stats.get("ranked_result", {})
	var is_ranked: bool = (str(stats.get("game_mode", "local")) == "ranked" and not ranked_res.is_empty())

	var bg_refs := UITheme.build_stadium_backdrop(self)
	_bg_shader_mat = bg_refs.get("shader_mat", null)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)

	# --- TOP BAR: BACK (←) + LOGO + SETTINGS (⚙) ---
	var top_bar := HBoxContainer.new()
	top_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(top_bar)

	var l_box := HBoxContainer.new()
	l_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(l_box)
	var back_btn := Button.new()
	back_btn.text = "←"
	UITheme.style_circle_button(back_btn, 48)
	back_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		ReplayRecorder.discard_recording(false)
		if OnlineMultiplayer != null and OnlineMultiplayer.is_in_room:
			OnlineMultiplayer.leave_room("", false)
		SceneTransition.transition_to("res://scenes/MainMenu.tscn")
	)
	l_box.add_child(back_btn)

	var logo := TextureRect.new()
	if ResourceLoader.exists("res://assets/ui/logo_mawa_rivals.png"):
		logo.texture = load("res://assets/ui/logo_mawa_rivals.png")
	logo.custom_minimum_size = Vector2(170, 58)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	top_bar.add_child(logo)

	var r_box := HBoxContainer.new()
	r_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_box.alignment = BoxContainer.ALIGNMENT_END
	top_bar.add_child(r_box)

	var gear_btn := Button.new()
	UITheme.style_circle_button(gear_btn, 48)
	if ResourceLoader.exists("res://assets/ui/icon_gear.png"):
		gear_btn.icon = load("res://assets/ui/icon_gear.png")
		gear_btn.expand_icon = true
		gear_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		gear_btn.text = "⚙"
	gear_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_settings_modal.open_modal()
	)
	r_box.add_child(gear_btn)

	# --- TITLE BANNER + WINNER BADGE ---
	var is_2v2: bool = bool(stats.get("team_mode_2v2", false))
	var win_team_name: String = str(stats.get("winning_team_name", ""))
	var partner_cid: String = str(stats.get("partner_char_id", ""))
	var partner_name: String = str(stats.get("partner_name", ""))
	var human_rank: int = int(stats.get("human_rank", 1 if human_won else 2))
	var total_players: int = int(stats.get("total_players", maxi(2, (stats.get("players", []) as Array).size())))
	var rank_text := "1re PLACE" if human_rank == 1 else ("%de PLACE" % human_rank)
	if is_2v2 and not win_team_name.is_empty():
		var is_same_camp: bool = (str(stats.get("team_mode", "")) == "2v2_camp")
		vbox.add_child(UITheme.make_banner_header("VICTOIRE 2v2 MÊME CAMP !" if is_same_camp else "VICTOIRE 2v2 !", win_team_name.to_upper(), 28 if is_same_camp else 30))
	elif all_bots:
		vbox.add_child(UITheme.make_banner_header("CLASSEMENT FINAL", "COMBAT DE BOTS", 30))
	elif human_won:
		vbox.add_child(UITheme.make_banner_header("1re PLACE", "VICTOIRE !", 32))
	elif human_rank == 2 and total_players >= 3:
		vbox.add_child(UITheme.make_banner_header("PODIUM", "2e PLACE !", 32))
	else:
		vbox.add_child(UITheme.make_banner_header("FIN DE PARTIE", "%s / %d" % [rank_text, total_players], 30))

	var star_pill := PanelContainer.new()
	star_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	star_pill.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.14, 0.08, 0.36, 0.96), UITheme.COL_BORDER_GOLD, 16, 3, 20, 5, 8
	))
	vbox.add_child(star_pill)
	var star_lbl := Label.new()
	if is_2v2 and not partner_name.is_empty():
		star_lbl.text = "🤝  DUO CHAMPION : %s & %s  (%s)" % [win_name.to_upper(), partner_name.to_upper(), win_team_name.to_upper()]
	elif all_bots:
		star_lbl.text = "🥇  1er : %s  •  CLASSEMENT COMPLET (%dJ)" % [win_name.to_upper(), total_players]
	elif human_won:
		star_lbl.text = "🥇  COUP DE MAÎTRE ! — %s REMPORTE LA 1re PLACE !" % win_name.to_upper()
	else:
		star_lbl.text = "🥇  1er : %s   •   TON RANG : %s (+%d XP)" % [win_name.to_upper(), rank_text, xp_gained]
	UITheme.apply_label_style(star_lbl, 17, Color(1.0, 0.88, 0.24), true, 4)
	star_pill.add_child(star_lbl)

	# --- MIDDLE 2-COLUMN SHOWCASE: PODIUM (LEFT) + SCORES & REWARDS (RIGHT) ---
	var mid_row := HBoxContainer.new()
	mid_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_row.alignment = BoxContainer.ALIGNMENT_CENTER
	mid_row.add_theme_constant_override("separation", 22)
	vbox.add_child(mid_row)

	# Left: True 3D Golden Podium + Celebrating Winner Mascot + Floating Trophy (ZERO floating / ZERO 2D mismatch!)
	var stage_center := CenterContainer.new()
	stage_center.custom_minimum_size = Vector2(390, 260)
	mid_row.add_child(stage_center)

	var stage_box := Control.new()
	stage_box.custom_minimum_size = Vector2(390, 260)
	stage_center.add_child(stage_box)

	var has_duo := (is_2v2 and not partner_cid.is_empty())
	_hero_trophy = TextureRect.new()
	if ResourceLoader.exists("res://assets/ui/icon_trophy.png"):
		_hero_trophy.texture = load("res://assets/ui/icon_trophy.png")
	_hero_trophy.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hero_trophy.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if has_duo:
		_hero_base_y = -18.0
		_hero_trophy.custom_minimum_size = Vector2(56, 56)
		_hero_trophy.position = Vector2(167, _hero_base_y + 18.0)
		_hero_trophy.size = Vector2(56, 56)
	else:
		_hero_base_y = 24.0
		_hero_trophy.custom_minimum_size = Vector2(72, 72)
		_hero_trophy.position = Vector2(18, _hero_base_y + 20.0)
		_hero_trophy.size = Vector2(72, 72)
	stage_box.add_child(_hero_trophy)

	_hero_preview = PawnPreview3D.new()
	_hero_preview.configure_preview(380, true)
	_hero_preview.position = Vector2(2 if has_duo else 35, 6 if has_duo else -10)
	_hero_preview.size = Vector2(192 if has_duo else 320, 248 if has_duo else 274)
	stage_box.add_child(_hero_preview)
	_hero_preview.set_3d_podium_enabled(true)
	var win_cos: Dictionary = stats.get("winner_cosmetics", GameState.get_equipped_cosmetics() if human_won else GameState.get_default_outfit_for_char(win_char))
	_hero_preview.set_preview_character(win_char, win_cos, false, true)
	_hero_preview.set_victory_celebrating(true)

	if has_duo:
		_partner_preview = PawnPreview3D.new()
		_partner_preview.configure_preview(300, true)
		_partner_preview.position = Vector2(196, 6)
		_partner_preview.size = Vector2(192, 248)
		stage_box.add_child(_partner_preview)
		_partner_preview.set_3d_podium_enabled(true)
		var p_cos_2v2: Dictionary = stats.get("partner_cosmetics", GameState.get_default_outfit_for_char(partner_cid))
		_partner_preview.set_preview_character(partner_cid, CustomizationCatalog.normalize_loadout(p_cos_2v2), false, true)
		_partner_preview.set_victory_celebrating(true)

	# Right: Golden Rewards + Level-Up Unlocks + Player Ranking & Titles (AAA Glossy Card)
	var rewards_outer := PanelContainer.new()
	rewards_outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rewards_outer.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rewards_outer.custom_minimum_size = Vector2(580, 0)
	rewards_outer.add_theme_stylebox_override("panel", UITheme.make_aaa_9slice("card_tournoi.png", 34.0, 34.0, 18.0, 14.0, 18.0, 16.0))
	mid_row.add_child(rewards_outer)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 10)
	rewards_outer.add_child(rv)

	var cards_row := HBoxContainer.new()
	cards_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cards_row.add_theme_constant_override("separation", 12)
	rv.add_child(cards_row)

	cards_row.add_child(_make_reward_card("res://assets/ui/icon_xp.png", "+%d XP" % xp_gained, "Niv. %d" % GameState.get_player_level()))
	var coins_gained: int = int(stats.get("coins_gained", 140 if human_won else 70))
	cards_row.add_child(_make_reward_card("res://assets/ui/aaa/ico_aaa_gold_coin.png", "+%d Coins" % coins_gained, "Total : %s" % UITheme.format_number_spaced(GameState.get_mawa_coins())))

	var tr_title := "Trophée Spécial"
	var tr_sub := "Victoire de l'Arène !" if human_won else "Revanche prête !"
	var m_res: Dictionary = stats.get("mastery_result", {}) if stats.get("mastery_result") is Dictionary else {}
	var has_league_season := not ranked_res.is_empty() and ranked_res.has("race_number")
	if has_league_season:
		var r_pts: int = int(ranked_res.get("race_points", 0))
		var r_num_s: int = int(ranked_res.get("race_number", 1))
		var r_tot_s: int = int(ranked_res.get("races_total", 10))
		var s_pts: int = int(ranked_res.get("season_points_after_race", r_pts))
		var p_tgt: int = int(ranked_res.get("promote_pts", 40))
		var old_lg: Dictionary = ranked_res.get("old_league", GameState.get_league_info())
		tr_title = "+%d pts Ligue" % r_pts
		tr_sub = "%s %s • C%d/%d (%d/%d pts)" % [str(old_lg.get("icon", "🏆")), str(old_lg.get("display_name", old_lg.get("name", "Bronze 10"))), r_num_s, r_tot_s, s_pts, p_tgt]
	elif not m_res.is_empty():
		tr_title = "+%d Maîtrise" % int(m_res.get("gained", 60))
		tr_sub = "%s • %s" % [str(m_res.get("tier_name", "Recrue")), str(m_res.get("title", ""))]
	cards_row.add_child(_make_reward_card("res://assets/ui/aaa/ico_aaa_laurel_trophy.png", tr_title, tr_sub))

	# 10-Race Infinite Ascent Banner (Blitz +3 / Super-Saut +2 / Promotion +1 / Shield / Relegation / Live Progress!)
	if has_league_season:
		var outcome: String = str(ranked_res.get("season_outcome", "in_progress"))
		var new_lg2: Dictionary = ranked_res.get("new_league", GameState.get_league_info())
		var ndisp2: String = str(new_lg2.get("display_name", new_lg2.get("name", "Bronze 10")))
		var s_pts2: int = int(ranked_res.get("season_points_after_race", 0))
		var p_tgt2: int = int(ranked_res.get("promote_pts", 40))
		var stay_tgt2: int = int(ranked_res.get("stay_pts", 0))
		var super_tgt2: int = int(ranked_res.get("super_jump_pts", p_tgt2 + 18))
		var r_num2: int = int(ranked_res.get("race_number", 1))
		var bonus_lbl2: String = str(ranked_res.get("race_bonus_label", ""))
		var nem_won: bool = bool(ranked_res.get("nemesis_bounty_won", false))
		var nem_tag := " • ☠️ PRIME NÉMÉSIS !" if nem_won else ""

		var l_bg := Color(0.11, 0.08, 0.30, 0.94)
		var l_border := Color(0.45, 0.68, 1.0, 0.85)
		var l_col := Color(0.92, 0.96, 1.0)
		var l_msg := ""
		match outcome:
			"blitz_promoted":
				l_bg = Color(0.24, 0.12, 0.42, 0.98)
				l_border = UITheme.COL_BORDER_GOLD
				l_col = Color(1.0, 0.94, 0.40)
				l_msg = "⚡ BLITZ +%d DIVISIONS ! %s %s (%d pts) • +%d Coins • +%d XP !%s" % [
					int(ranked_res.get("steps_jumped", 3)), str(new_lg2.get("icon", "⚡")), ndisp2,
					s_pts2, int(ranked_res.get("season_coins_bonus", 0)), int(ranked_res.get("season_xp_bonus", 0)), nem_tag
				]
			"super_promoted":
				l_bg = Color(0.10, 0.38, 0.28, 0.98)
				l_border = UITheme.COL_BORDER_GOLD
				l_col = Color(1.0, 0.94, 0.42)
				l_msg = "⭐ SUPER-SAUT +%d DIVISIONS ! %s %s (%d pts) • +%d Coins • +%d XP !%s" % [
					int(ranked_res.get("steps_jumped", 2)), str(new_lg2.get("icon", "⭐")), ndisp2,
					s_pts2, int(ranked_res.get("season_coins_bonus", 0)), int(ranked_res.get("season_xp_bonus", 0)), nem_tag
				]
			"promoted":
				l_bg = Color(0.10, 0.38, 0.22, 0.97)
				l_border = UITheme.COL_BORDER_GOLD
				l_col = Color(1.0, 0.94, 0.42)
				l_msg = "🏆 PROMOTION ! %s %s débloqué (%d/%d pts) • +%d Coins • +%d XP !%s" % [
					str(new_lg2.get("icon", "🏆")), ndisp2,
					s_pts2, p_tgt2, int(ranked_res.get("season_coins_bonus", 0)), int(ranked_res.get("season_xp_bonus", 0)), nem_tag
				]
			"crown_defended":
				l_bg = Color(0.28, 0.16, 0.06, 0.97)
				l_border = UITheme.COL_BORDER_GOLD
				l_col = Color(1.0, 0.92, 0.36)
				l_msg = "✨ ASCENSION %s (Couronne #%d) ! (%d/%d pts) • +%d Coins • +%d XP !%s" % [
					ndisp2, int(ranked_res.get("legend_crowns", 1)), s_pts2, p_tgt2,
					int(ranked_res.get("season_coins_bonus", 0)), int(ranked_res.get("season_xp_bonus", 0)), nem_tag
				]
			"shield_saved":
				l_bg = Color(0.12, 0.24, 0.42, 0.97)
				l_border = Color(0.42, 0.86, 1.0)
				l_col = Color(0.84, 0.96, 1.0)
				l_msg = "🛡 BOUCLIER D'ARRIVÉE ! Relégation évitée en %s (%d/%d pts) • -%d XP • Compteur 0/10" % [
					ndisp2, s_pts2, stay_tgt2, int(ranked_res.get("season_xp_penalty", 0))
				]
			"relegated":
				l_bg = Color(0.38, 0.08, 0.12, 0.97)
				l_border = Color(1.0, 0.34, 0.34)
				l_col = Color(1.0, 0.82, 0.82)
				l_msg = "🔻 RELÉGATION → %s %s (%d/%d pts maintien) • -%d XP • Compteur 0/10" % [
					str(new_lg2.get("icon", "🔻")), ndisp2, s_pts2, stay_tgt2, int(ranked_res.get("season_xp_penalty", 0))
				]
			"failed_stay":
				l_bg = Color(0.34, 0.18, 0.08, 0.97)
				l_border = Color(1.0, 0.64, 0.22)
				l_col = Color(1.0, 0.90, 0.72)
				l_msg = "⚠ MONTÉE MANQUÉE (%d/%d pts) • -%d XP • Nouvelle tournée 0/10 !" % [
					s_pts2, p_tgt2, int(ranked_res.get("season_xp_penalty", 0))
				]
			_:
				var left_r := 10 - r_num2
				var need_p := maxi(0, p_tgt2 - s_pts2)
				var need_super := maxi(0, super_tgt2 - s_pts2)
				var stay_str := (" • Maintien %d" % stay_tgt2) if stay_tgt2 > 0 else ""
				var extra_b := (" • 🌟 %s" % bonus_lbl2) if not bonus_lbl2.is_empty() else ""
				if need_p == 0:
					l_bg = Color(0.10, 0.32, 0.22, 0.94)
					l_border = Color(0.38, 0.96, 0.62)
					l_msg = "✓ MONTÉE ASSURÉE (%d/%d pts) • Encore %d pts pour Super-Saut (+2) en %d course(s)%s" % [s_pts2, p_tgt2, need_super, left_r, extra_b]
				else:
					l_msg = "Tournée %d/10 : %d/%d pts (encore %d pts en %d courses)%s%s" % [r_num2, s_pts2, p_tgt2, need_p, left_r, stay_str, extra_b]

		var lp := PanelContainer.new()
		lp.add_theme_stylebox_override("panel", UITheme.make_panel_style(l_bg, l_border, 12, 2, 12, 6, 4))
		rv.add_child(lp)
		var ll := Label.new()
		ll.text = l_msg
		ll.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ll.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UITheme.apply_label_style(ll, 13, l_col, true, 2)
		lp.add_child(ll)

		# Celebration Banner when a Promotion unlocks one or more new Worlds on the 40-World Road!
		var new_worlds_unlocked: Array = ranked_res.get("newly_unlocked_worlds", [])
		if not new_worlds_unlocked.is_empty():
			var w_names: Array[String] = []
			for nw_v in new_worlds_unlocked:
				var nwd: Dictionary = nw_v
				w_names.append("%s %s (#%d/40)" % [str(nwd.get("badge", "🌍")), str(nwd.get("name", "")), int(nwd.get("world_num", 1))])
			var wp_new := PanelContainer.new()
			wp_new.add_theme_stylebox_override("panel", UITheme.make_panel_style(
				Color(0.16, 0.28, 0.46, 0.98), UITheme.COL_BORDER_GOLD, 12, 2, 12, 6, 4
			))
			rv.add_child(wp_new)
			var wl_new := Label.new()
			wl_new.text = "🌍 NOUVEAU MONDE DÉCOUVERT : %s !" % " • ".join(w_names)
			wl_new.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			wl_new.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			UITheme.apply_label_style(wl_new, 13, Color(1.0, 0.94, 0.44), true, 2)
			wp_new.add_child(wl_new)

		# Compact 10-race visual progress dots (live feedback after every race!)
		var cur_snap := GameState.get_league_season_snapshot()
		var cur_hist: Array = cur_snap.get("history", [])
		if not cur_hist.is_empty():
			var dot_row := HBoxContainer.new()
			dot_row.alignment = BoxContainer.ALIGNMENT_CENTER
			dot_row.add_theme_constant_override("separation", 5)
			rv.add_child(dot_row)
			for di in range(LeagueSeasonSystem.RACES_PER_SEASON):
				var dp := PanelContainer.new()
				dp.custom_minimum_size = Vector2(44, 22)
				var dbg := Color(0.10, 0.08, 0.24, 0.85)
				var dbd := Color(0.30, 0.34, 0.56, 0.65)
				var dtxt := "C%d" % (di + 1)
				if di < cur_hist.size():
					var rec: Dictionary = cur_hist[di]
					var rk := int(rec.get("rank", 4))
					dtxt = "+%d" % int(rec.get("pts", 0))
					dbg = Color(0.10, 0.42, 0.22, 0.96) if rk == 1 else (Color(0.12, 0.28, 0.54, 0.96) if rk == 2 else (Color(0.40, 0.24, 0.08, 0.96) if rk == 3 else Color(0.40, 0.10, 0.14, 0.96)))
					dbd = Color(0.38, 0.96, 0.58) if rk == 1 else (Color(0.42, 0.82, 1.0) if rk == 2 else (Color(1.0, 0.68, 0.22) if rk == 3 else Color(1.0, 0.34, 0.34)))
				dp.add_theme_stylebox_override("panel", UITheme.make_panel_style(dbg, dbd, 6, 1, 2, 1, 1))
				var dl := Label.new()
				dl.text = dtxt
				dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				UITheme.apply_label_style(dl, 10, Color.WHITE, true, 1)
				dp.add_child(dl)
				dot_row.add_child(dp)

	# Compact Active Missions Progress Strip (retention loop!)
	var missions := GameState.get_active_missions()
	if not missions.is_empty():
		var m_row := HBoxContainer.new()
		m_row.alignment = BoxContainer.ALIGNMENT_CENTER
		m_row.add_theme_constant_override("separation", 8)
		rv.add_child(m_row)
		for m in missions:
			var def := MissionManager.get_mission_def(str(m.get("id", "")))
			if def.is_empty():
				continue
			var prog := int(m.get("progress", 0))
			var goal := int(def.get("goal", 1))
			var done := prog >= goal
			var mpill := PanelContainer.new()
			mpill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			mpill.add_theme_stylebox_override("panel", UITheme.make_panel_style(
				Color(0.14, 0.36, 0.24, 0.94) if done else Color(0.12, 0.08, 0.32, 0.90),
				UITheme.COL_BORDER_GOLD if done else Color(0.42, 0.56, 0.96, 0.72),
				10, 2, 8, 4, 2
			))
			var ml := Label.new()
			ml.text = ("🎁 %s (Prête !)" % MissionManager.get_localized_title(def)) if done else ("🎯 %s (%d/%d)" % [MissionManager.get_localized_title(def), prog, goal])
			ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			ml.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			UITheme.apply_label_style(ml, 11, Color(1.0, 0.92, 0.34) if done else Color(0.86, 0.92, 1.0), true, 1)
			mpill.add_child(ml)
			m_row.add_child(mpill)

	# Celebratory XP Cosmetic Unlock Banner when player levels up!
	if not newly_unlocked.is_empty():
		var unlock_names: Array[String] = []
		for u in newly_unlocked:
			if u is Dictionary:
				unlock_names.append(str(u.get("name", "")))
		var u_pill := PanelContainer.new()
		u_pill.add_theme_stylebox_override("panel", UITheme.make_panel_style(
			Color(0.12, 0.42, 0.24, 0.96), Color(0.45, 1.0, 0.64), 14, 2, 14, 6, 4
		))
		rv.add_child(u_pill)
		var u_lbl := Label.new()
		u_lbl.text = "★ NOUVEAU COSMÉTIQUE DÉBLOQUÉ (Niv. %d) : %s" % [GameState.get_player_level(), ", ".join(unlock_names)]
		u_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		u_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UITheme.apply_label_style(u_lbl, 14, Color(0.88, 1.0, 0.90), true, 2)
		u_pill.add_child(u_lbl)

	# Full Ranked Leaderboard (1er -> Dernier) with rank medals & earned XP!
	var players_arr: Array = stats.get("rankings", stats.get("players", []))
	if players_arr.is_empty():
		players_arr = GameState.get_active_slots()
	var rank_row := HBoxContainer.new()
	rank_row.alignment = BoxContainer.ALIGNMENT_CENTER
	rank_row.add_theme_constant_override("separation", 8)
	rv.add_child(rank_row)

	var win_id: int = int(stats.get("winner_id", 0))
	for idx in range(mini(4, players_arr.size())):
		var p: Dictionary = players_arr[idx]
		var pid: int = int(p.get("id", idx))
		var r_num: int = int(p.get("finish_rank", idx + 1))
		var r_lbl: String = str(p.get("rank_label", "1er" if r_num == 1 else ("%de" % r_num)))
		var p_xp: int = int(p.get("xp_earned", GameState.compute_rank_xp(r_num, players_arr.size())))
		var is_w := (r_num == 1 or pid == win_id)
		var medal := "🥇" if r_num == 1 else ("🥈" if r_num == 2 else ("🥉" if r_num == 3 else "4e"))
		var border_c := UITheme.COL_BORDER_GOLD if r_num == 1 else (Color(0.76, 0.86, 0.96) if r_num == 2 else (Color(0.88, 0.56, 0.28) if r_num == 3 else Color(0.50, 0.38, 0.88, 0.78)))

		var pcard := PanelContainer.new()
		pcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pcard.add_theme_stylebox_override("panel", UITheme.make_panel_style(
			Color(0.26, 0.14, 0.56, 0.96) if is_w else Color(0.18, 0.10, 0.42, 0.92),
			border_c,
			14, 3 if is_w else 2, 8, 6, 3
		))
		rank_row.add_child(pcard)

		var pv := VBoxContainer.new()
		pv.alignment = BoxContainer.ALIGNMENT_CENTER
		pv.add_theme_constant_override("separation", 2)
		pcard.add_child(pv)

		var rank_hdr := Label.new()
		rank_hdr.text = "%s %s" % [medal, r_lbl] if r_num <= 3 else r_lbl
		rank_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UITheme.apply_label_style(rank_hdr, 14, border_c.lightened(0.16), true, 3)
		pv.add_child(rank_hdr)

		var p_av := PawnPreview3D.new()
		p_av.configure_preview(128, false, false)
		p_av.custom_minimum_size = Vector2(46, 46)
		p_av.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		pv.add_child(p_av)
		var p_cid := str(p.get("char_id", "bleu"))
		var p_cos: Dictionary = p.get("cosmetics", GameState.get_cosmetics_for_slot_index(pid))
		p_av.set_preview_character(p_cid, CustomizationCatalog.normalize_loadout(p_cos), false, false)
		p_av.set_portrait_mode()
		p_av.set_expression("happy" if r_num == 1 else "idle", 10.0)

		var pnl := Label.new()
		pnl.text = str(p.get("name", "Rival"))
		pnl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pnl.clip_text = true
		UITheme.apply_label_style(pnl, 13, Color(1.0, 0.92, 0.38) if is_w else Color.WHITE, true, 2)
		pv.add_child(pnl)

		var ptl := Label.new()
		ptl.text = "+%d XP" % p_xp
		ptl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UITheme.apply_label_style(ptl, 12, Color(0.55, 1.0, 0.72), true, 2)
		pv.add_child(ptl)

	# Compact match stats footer
	var st_lbl := Label.new()
	st_lbl.text = "Tours : %d   •   Murs posés : %d   •   Pièges : %d   •   Pouvoirs : %d" % [
		int(stats.get("turns_played", 0)),
		int(stats.get("walls_placed", 0)),
		int(stats.get("traps_triggered", 0)),
		int(stats.get("powers_used", 0)),
	]
	st_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_label_style(st_lbl, 14, Color(0.84, 0.88, 1.0), false, 2)
	rv.add_child(st_lbl)

	# --- BOTTOM ACTION BUTTONS: REPLAY VIDÉO (CYAN) + MENU (PURPLE) + REVANCHE (GOLD) ---
	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 18)
	vbox.add_child(btn_row)

	_kc_open_btn = Button.new()
	_kc_open_btn.text = "▶  REPLAY INTÉGRAL"
	_kc_open_btn.custom_minimum_size = Vector2(236, 58)
	UITheme.style_cyan_button(_kc_open_btn, 18, 26)
	_kc_open_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_open_killcam()
	)
	btn_row.add_child(_kc_open_btn)

	var share_btn := Button.new()
	share_btn.text = "📸  PARTAGER"
	share_btn.custom_minimum_size = Vector2(185, 58)
	UITheme.style_green_button(share_btn, 18, 26)
	share_btn.pressed.connect(_on_export_highlight_card)
	btn_row.add_child(share_btn)

	var menu_btn := Button.new()
	menu_btn.text = "MENU"
	menu_btn.custom_minimum_size = Vector2(190, 58)
	UITheme.style_purple_button(menu_btn, 22, 28)
	menu_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		ReplayRecorder.discard_recording(false)
		if OnlineMultiplayer != null and OnlineMultiplayer.is_in_room:
			OnlineMultiplayer.leave_room("", false)
		SceneTransition.transition_to("res://scenes/MainMenu.tscn")
	)
	btn_row.add_child(menu_btn)

	var rematch_btn := Button.new()
	rematch_btn.text = "COURSE SUIVANTE ▶" if has_league_season else "REVANCHE"
	rematch_btn.custom_minimum_size = Vector2(268, 60)
	UITheme.style_gold_button(rematch_btn, 22 if has_league_season else 25, 30)
	rematch_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		ReplayRecorder.discard_recording(false)
		if OnlineMultiplayer != null and OnlineMultiplayer.is_in_room:
			OnlineMultiplayer.leave_room("", false)
		if GameState.game_mode == "ranked":
			GameState.prepare_ranked_match(GameState.player_count)
		GameState.resolve_active_arena()
		SceneTransition.transition_to("res://scenes/GameArena.tscn")
	)
	btn_row.add_child(rematch_btn)

	_build_killcam_modal()
	_build_toast()

	_settings_modal = SettingsModal.new()
	add_child(_settings_modal)

func _on_export_highlight_card() -> void:
	AudioManager.play_sfx("gift")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://highlights"))
	var stamp := Time.get_datetime_string_from_system(false, true).replace(":", "-").replace("T", "_")
	var rel_path := "user://highlights/mawa_highlight_%s.png" % stamp
	var abs_path := ProjectSettings.globalize_path(rel_path)
	var img := get_viewport().get_texture().get_image()
	if img != null and img.save_png(abs_path) == OK:
		_show_toast("📸 Carte Highlight sauvegardée : %s" % abs_path.get_file())
		if DisplayServer.get_name() != "headless" and not OS.has_feature("web"):
			OS.shell_open(ProjectSettings.globalize_path("user://highlights"))
	else:
		_show_toast("Impossible de sauvegarder l'image Highlight.")

func _make_reward_card(icon_path: String, title_txt: String, sub_txt: String) -> PanelContainer:
	var c := PanelContainer.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.custom_minimum_size = Vector2(240, 88)
	c.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.24, 0.14, 0.54, 0.96), UITheme.COL_BORDER_LAVENDER, 16, 2, 12, 8, 4
	))
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 12)
	c.add_child(h)

	var ico := TextureRect.new()
	if ResourceLoader.exists(icon_path):
		ico.texture = load(icon_path)
	ico.custom_minimum_size = Vector2(54, 54)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(ico)

	var tv := VBoxContainer.new()
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	tv.add_theme_constant_override("separation", 2)
	h.add_child(tv)

	var tl := Label.new()
	tl.text = title_txt
	UITheme.apply_label_style(tl, 21, Color.WHITE, true, 4)
	tv.add_child(tl)

	var sl := Label.new()
	sl.text = sub_txt
	UITheme.apply_label_style(sl, 13, Color(1.0, 0.90, 0.45), false, 2)
	tv.add_child(sl)
	return c

func _build_toast() -> void:
	_toast_panel = PanelContainer.new()
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast_panel.offset_top = 82
	_toast_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.14, 0.06, 0.36, 0.96), UITheme.COL_BORDER_GOLD, 18, 2, 20, 8, 8
	))
	add_child(_toast_panel)

	_toast_lbl = Label.new()
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_label_style(_toast_lbl, 16, Color(1.0, 0.94, 0.65), true, 3)
	_toast_panel.add_child(_toast_lbl)

func _show_toast(msg: String) -> void:
	if _toast_lbl == null or _toast_panel == null:
		return
	_toast_lbl.text = msg
	_toast_panel.visible = true
	_toast_panel.modulate.a = 1.0
	if _toast_tween and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(2.4)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.35)
	_toast_tween.tween_callback(func(): _toast_panel.visible = false)

# ==============================================================================
# REPLAY VIDÉO MODAL (Enregistrement réel, Téléchargement, Auto-suppression)
# ==============================================================================

func _build_killcam_modal() -> void:
	var stats := GameState.last_match_stats
	_killcam_modal = Control.new()
	_killcam_modal.visible = false
	_killcam_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_killcam_modal)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.04, 0.02, 0.14, 0.86)
	_killcam_modal.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_killcam_modal.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(960, 624)
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.12, 0.06, 0.32, 0.98), UITheme.COL_CYAN_TOP, 26, 3, 22, 16, 18
	))
	center.add_child(card)

	var kv := VBoxContainer.new()
	kv.add_theme_constant_override("separation", 10)
	card.add_child(kv)

	# Header Row
	var hdr_row := HBoxContainer.new()
	hdr_row.alignment = BoxContainer.ALIGNMENT_CENTER
	kv.add_child(hdr_row)

	var back_kc := Button.new()
	back_kc.text = "←"
	UITheme.style_circle_button(back_kc, 44)
	back_kc.pressed.connect(func():
		AudioManager.play_sfx("click")
		_close_killcam()
	)
	hdr_row.add_child(back_kc)

	var sp1 := Control.new()
	sp1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_row.add_child(sp1)

	hdr_row.add_child(UITheme.make_banner_header("REPLAY INTÉGRAL", "PARTIE COMPLÈTE", 24))

	var sp2 := Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_row.add_child(sp2)

	var rec_pill := PanelContainer.new()
	rec_pill.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.60, 0.08, 0.16, 0.95), Color(1.0, 0.45, 0.45), 14, 2, 12, 4, 2
	))
	hdr_row.add_child(rec_pill)
	var rec_lbl := Label.new()
	rec_lbl.text = "● FHD %d FPS • WEBM" % ReplayRecorder.TARGET_FPS
	UITheme.apply_label_style(rec_lbl, 14, Color.WHITE, true, 2)
	rec_pill.add_child(rec_lbl)

	# Middle split: Recorded Video Viewport (left) + Key Moment & Reactions (right)
	var body_row := HBoxContainer.new()
	body_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_row.add_theme_constant_override("separation", 16)
	kv.add_child(body_row)

	# Left: Replay Viewport + Timeline + Speed + Status
	var vp_col := VBoxContainer.new()
	vp_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vp_col.add_theme_constant_override("separation", 8)
	body_row.add_child(vp_col)

	var vp_frame := PanelContainer.new()
	vp_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vp_frame.custom_minimum_size = Vector2(500, 290)
	vp_frame.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.08, 0.04, 0.22, 1.0), UITheme.COL_BORDER_PURPLE, 18, 3, 6, 6, 8
	))
	vp_col.add_child(vp_frame)

	_kc_stage = Control.new()
	_kc_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_kc_stage.clip_contents = true
	vp_frame.add_child(_kc_stage)

	# Fallback stylized 9x9 neon arena grid (shown only if no frames/video captured)
	_kc_fallback_grid = GridContainer.new()
	_kc_fallback_grid.columns = 9
	_kc_fallback_grid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_kc_fallback_grid.add_theme_constant_override("h_separation", 2)
	_kc_fallback_grid.add_theme_constant_override("v_separation", 2)
	_kc_stage.add_child(_kc_fallback_grid)
	for i in range(81):
		var tile := ColorRect.new()
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var r := int(i / 9)
		var c := i % 9
		tile.color = Color(0.20, 0.14, 0.42, 0.95) if ((r + c) % 2 == 0) else Color(0.15, 0.10, 0.34, 0.95)
		_kc_fallback_grid.add_child(tile)

	_kc_pawns.clear()
	var match_players: Array = stats.get("players", [])
	if match_players.is_empty():
		match_players = GameState.get_active_slots()
	for idx in range(mini(4, match_players.size())):
		var mp: Dictionary = match_players[idx]
		var pt := TextureRect.new()
		var av_p := str(mp.get("avatar", "res://assets/ui/avatar_bleu.png"))
		if ResourceLoader.exists(av_p):
			pt.texture = load(av_p)
		pt.size = Vector2(46, 46)
		pt.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pt.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_kc_stage.add_child(pt)
		_kc_pawns.append(pt)

	# Native real-time 25 FPS VideoStreamPlayer (full-match Player POV playback)
	_kc_video_player = VideoStreamPlayer.new()
	_kc_video_player.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_kc_video_player.expand = true
	_kc_video_player.loop = true
	_kc_video_player.visible = false
	_kc_stage.add_child(_kc_video_player)

	# Native captured video frame fallback display
	_kc_video_tex = TextureRect.new()
	_kc_video_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_kc_video_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_kc_video_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_kc_video_tex.visible = false
	_kc_stage.add_child(_kc_video_tex)

	_kc_flash = ColorRect.new()
	_kc_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_kc_flash.color = Color(1.0, 0.90, 0.35, 0.0)
	_kc_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kc_stage.add_child(_kc_flash)

	_kc_event_badge = Label.new()
	_kc_event_badge.text = "MATCH INTÉGRAL • %d FPS" % ReplayRecorder.TARGET_FPS
	_kc_event_badge.position = Vector2(14, 12)
	UITheme.apply_label_style(_kc_event_badge, 14, Color(1.0, 0.92, 0.30), true, 3)
	_kc_stage.add_child(_kc_event_badge)

	# Controls bar: Play/Pause + Slider + Time + 1x/2x/4x
	var ctrl_row := HBoxContainer.new()
	ctrl_row.add_theme_constant_override("separation", 8)
	vp_col.add_child(ctrl_row)

	_kc_play_btn = Button.new()
	_kc_play_btn.text = "⏸"
	UITheme.style_circle_button(_kc_play_btn, 42)
	_kc_play_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_kc_playing = not _kc_playing
		_kc_play_btn.text = "⏸" if _kc_playing else "▶"
		if _kc_web_video_mounted:
			ReplayRecorder.set_web_video_playing(_kc_playing)
		elif _kc_native_video_mounted and _kc_video_player != null:
			_kc_video_player.paused = not _kc_playing
	)
	ctrl_row.add_child(_kc_play_btn)

	_kc_slider = HSlider.new()
	_kc_slider.min_value = 0.0
	_kc_slider.max_value = _kc_duration
	_kc_slider.step = 0.05
	_kc_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_kc_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_kc_slider.value_changed.connect(func(v: float):
		_kc_time = v
		if _kc_native_video_mounted and _kc_video_player != null:
			_kc_video_player.stream_position = clampf(v, 0.0, maxf(0.1, _kc_duration))
		else:
			_update_killcam_visuals()
	)
	ctrl_row.add_child(_kc_slider)

	_kc_time_lbl = Label.new()
	_kc_time_lbl.text = "0:00 / 0:08"
	UITheme.apply_label_style(_kc_time_lbl, 14, Color.WHITE, true, 2)
	ctrl_row.add_child(_kc_time_lbl)

	_kc_speed_btns.clear()
	for sp in [1.0, 2.0, 4.0]:
		var sb := Button.new()
		sb.text = "%dx" % int(sp)
		sb.custom_minimum_size = Vector2(54, 38)
		var speed_val: float = sp
		sb.pressed.connect(func():
			AudioManager.play_sfx("click")
			_kc_speed = speed_val
			if _kc_web_video_mounted:
				ReplayRecorder.set_web_video_speed(_kc_speed)
			_refresh_kc_speed_buttons()
		)
		ctrl_row.add_child(sb)
		_kc_speed_btns[sp] = sb
	_refresh_kc_speed_buttons()

	_kc_status_lbl = Label.new()
	_kc_status_lbl.text = "Sauvegarde la vidéo avant de fermer : elle sera supprimée automatiquement à la fermeture."
	_kc_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_label_style(_kc_status_lbl, 13, Color(0.76, 0.94, 1.0), false, 2)
	vp_col.add_child(_kc_status_lbl)

	# Right: Moment Clé + Les Réactions
	var info_col := VBoxContainer.new()
	info_col.custom_minimum_size = Vector2(370, 0)
	info_col.add_theme_constant_override("separation", 12)
	body_row.add_child(info_col)

	# Full-Match POV Summary card (NO highlight cuts — full match from start to Victory!)
	var km_card := PanelContainer.new()
	km_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.20, 0.10, 0.44, 0.96), UITheme.COL_BORDER_GOLD, 18, 3, 14, 12, 8
	))
	info_col.add_child(km_card)

	var kmv := VBoxContainer.new()
	kmv.add_theme_constant_override("separation", 8)
	km_card.add_child(kmv)

	var km_hdr := Label.new()
	km_hdr.text = "★  PARTIE INTÉGRALE (POINT DE VUE JOUEUR)"
	UITheme.apply_label_style(km_hdr, 15, Color(1.0, 0.88, 0.24), true, 3)
	kmv.add_child(km_hdr)

	var km_row := HBoxContainer.new()
	km_row.add_theme_constant_override("separation", 12)
	kmv.add_child(km_row)

	var actor_cid := str(stats.get("winner_char_id", "bleu"))
	var km_av := PawnPreview3D.new()
	km_av.configure_preview(128, false, false)
	km_av.custom_minimum_size = Vector2(68, 68)
	km_row.add_child(km_av)
	km_av.set_preview_character(actor_cid, stats.get("winner_cosmetics", GameState.get_default_outfit_for_char(actor_cid)), false, false)
	km_av.set_portrait_mode()
	km_av.set_expression("happy", 10.0)

	var arena_info: Dictionary = GameState.get_active_arena()
	var dur_sec := int(roundf(ReplayRecorder.get_effective_duration()))
	var km_txt := Label.new()
	km_txt.text = "Match complet sur %s (%d:%02d)\n%d tours • %d murs • %d pièges\nExport FHD 1920×1080 • %d FPS • .WEBM" % [
		str(arena_info.get("name", "Arène")),
		dur_sec / 60, dur_sec % 60,
		int(stats.get("turns_played", 0)),
		int(stats.get("walls_placed", 0)),
		int(stats.get("traps_triggered", 0)),
		ReplayRecorder.TARGET_FPS,
	]
	km_txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	km_txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_label_style(km_txt, 14, Color.WHITE, false, 2)
	km_row.add_child(km_txt)

	# Rival Reactions Grid (2x2)
	var react_card := PanelContainer.new()
	react_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	react_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		UITheme.COL_PANEL_INNER, UITheme.COL_BORDER_PURPLE, 18, 2, 12, 10, 6
	))
	info_col.add_child(react_card)

	var rcv := VBoxContainer.new()
	rcv.add_theme_constant_override("separation", 8)
	react_card.add_child(rcv)

	var r_hdr := Label.new()
	r_hdr.text = "LES RÉACTIONS DES RIVAUX"
	r_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_label_style(r_hdr, 16, Color(0.70, 0.92, 1.0), true, 2)
	rcv.add_child(r_hdr)

	var r_grid := GridContainer.new()
	r_grid.columns = 2
	r_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r_grid.add_theme_constant_override("h_separation", 8)
	r_grid.add_theme_constant_override("v_separation", 8)
	rcv.add_child(r_grid)

	var win_cid := str(stats.get("winner_char_id", "bleu"))
	var lose_quotes := ["Bien joué !", "Revanche !", "Non !!!", "Oups..."]
	for idx in range(mini(4, match_players.size())):
		var mp: Dictionary = match_players[idx]
		var cid: String = str(mp.get("char_id", "bleu"))
		var is_w := (cid == win_cid)
		var expr: String = "happy" if is_w else ("angry" if idx % 2 == 1 else "surprised")
		var quote: String = "Victoire !" if is_w else lose_quotes[idx % lose_quotes.size()]
		var ch := GameState.get_character_by_id(cid)
		var rb := Button.new()
		rb.text = "%s : %s" % [str(mp.get("name", ch["name"])), quote]
		rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var cached_p := PortraitCache3D.get_cached_portrait(cid)
		if cached_p != null:
			rb.icon = cached_p
			rb.expand_icon = true
		UITheme.style_button(rb, Color(0.18, 0.10, 0.44), ch["color"], 14, 14, true, false)
		rb.pressed.connect(func():
			AudioManager.play_gibberish(cid, expr)
		)
		r_grid.add_child(rb)

	# Bottom Replay Actions: TÉLÉCHARGER WEBM (GREEN) + LIRE FHD (CYAN) + DOSSIER (CYAN) + FERMER (PURPLE) + REVANCHE (GOLD)
	var bot := HBoxContainer.new()
	bot.alignment = BoxContainer.ALIGNMENT_CENTER
	bot.add_theme_constant_override("separation", 10)
	kv.add_child(bot)

	_kc_download_btn = Button.new()
	_kc_download_btn.text = "⬇  TÉLÉCHARGER .WEBM (FHD)"
	_kc_download_btn.custom_minimum_size = Vector2(276, 52)
	UITheme.style_green_button(_kc_download_btn, 16, 26)
	_kc_download_btn.pressed.connect(func():
		AudioManager.play_sfx("gift")
		_kc_download_btn.disabled = true
		_kc_status_lbl.text = "Sauvegarde de la partie complète (.webm 1920×1080 • %d FPS)..." % ReplayRecorder.TARGET_FPS
		await get_tree().process_frame
		var res := ReplayRecorder.download_video()
		_kc_download_btn.disabled = false
		_kc_status_lbl.text = str(res.get("message", ""))
		_show_toast(str(res.get("message", "")))
		var saved_path := str(res.get("path", ""))
		if bool(res.get("ok", false)) and not saved_path.is_empty() and _kc_open_folder_btn != null:
			_kc_open_folder_btn.visible = true
	)
	bot.add_child(_kc_download_btn)

	_kc_open_video_btn = Button.new()
	_kc_open_video_btn.text = "▶ LIRE FHD"
	_kc_open_video_btn.custom_minimum_size = Vector2(138, 52)
	_kc_open_video_btn.visible = (not OS.has_feature("web") and ReplayRecorder.is_webm_ready())
	UITheme.style_cyan_button(_kc_open_video_btn, 16, 26)
	_kc_open_video_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		var path_to_open := ReplayRecorder.last_saved_video_path
		if path_to_open.is_empty():
			path_to_open = ReplayRecorder.current_webm_path
		if not path_to_open.is_empty() and FileAccess.file_exists(path_to_open):
			OS.shell_open(path_to_open)
	)
	bot.add_child(_kc_open_video_btn)

	_kc_open_folder_btn = Button.new()
	_kc_open_folder_btn.text = "📂 DOSSIER"
	_kc_open_folder_btn.custom_minimum_size = Vector2(136, 52)
	_kc_open_folder_btn.visible = (not OS.has_feature("web") and not ReplayRecorder.last_saved_video_path.is_empty())
	UITheme.style_cyan_button(_kc_open_folder_btn, 16, 26)
	_kc_open_folder_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		if not ReplayRecorder.last_saved_video_path.is_empty():
			OS.shell_show_in_file_manager(ReplayRecorder.last_saved_video_path)
	)
	bot.add_child(_kc_open_folder_btn)

	var close_kc := Button.new()
	close_kc.text = "FERMER"
	close_kc.custom_minimum_size = Vector2(134, 52)
	UITheme.style_purple_button(close_kc, 17, 26)
	close_kc.pressed.connect(func():
		AudioManager.play_sfx("click")
		_close_killcam()
	)
	bot.add_child(close_kc)

	var replay_match := Button.new()
	replay_match.text = "REVANCHE"
	replay_match.custom_minimum_size = Vector2(158, 52)
	UITheme.style_gold_button(replay_match, 18, 26)
	replay_match.pressed.connect(func():
		AudioManager.play_sfx("click")
		ReplayRecorder.discard_recording(true)
		if GameState.game_mode == "ranked":
			GameState.prepare_ranked_match(GameState.player_count)
		GameState.resolve_active_arena()
		SceneTransition.transition_to("res://scenes/GameArena.tscn")
	)
	bot.add_child(replay_match)

func _open_killcam() -> void:
	if ReplayRecorder.was_auto_deleted and not ReplayRecorder.has_recording:
		_show_toast("Ce replay a déjà été supprimé automatiquement à la fermeture.")
		return
	_kc_time = 0.0
	_kc_playing = true
	_kc_play_btn.text = "⏸"
	_kc_duration = ReplayRecorder.get_effective_duration()
	_kc_slider.max_value = _kc_duration
	_kc_slider.set_value_no_signal(0.0)
	_killcam_modal.visible = true

	var has_web_vid := ReplayRecorder.is_web_video_ready()
	var has_native_vid := ReplayRecorder.is_native_video_ready()
	var has_webm := ReplayRecorder.is_webm_ready()
	var has_native_frames := ReplayRecorder.get_native_frame_count() > 0

	_kc_web_video_mounted = false
	_kc_native_video_mounted = false
	for sp in _kc_speed_btns:
		var sb: Button = _kc_speed_btns[sp]
		sb.visible = true
	if _kc_video_player != null:
		_kc_video_player.stop()
		_kc_video_player.visible = false
	if _kc_open_video_btn != null:
		_kc_open_video_btn.visible = (not OS.has_feature("web") and has_webm)

	if has_web_vid:
		_kc_video_tex.visible = false
		_kc_fallback_grid.visible = false
		for pt in _kc_pawns:
			pt.visible = false
		_kc_event_badge.visible = false
		_kc_download_btn.disabled = false
		_kc_status_lbl.text = "Match intégral enregistré en WebM 25 FPS (point de vue joueur) ! Télécharge-le avant de fermer."
		await get_tree().process_frame
		if is_inside_tree() and _killcam_modal.visible:
			_kc_web_video_mounted = ReplayRecorder.mount_web_video_overlay(
				_kc_stage.get_global_rect(),
				get_viewport().get_visible_rect().size
			)
			if _kc_web_video_mounted:
				ReplayRecorder.set_web_video_speed(_kc_speed)
	elif has_native_vid and _kc_video_player != null:
		var stream := VideoStreamTheora.new()
		stream.file = ReplayRecorder.current_preview_ogv_path
		_kc_video_player.stream = stream
		_kc_video_player.paused = false
		_kc_video_player.visible = true
		_kc_video_player.play()
		_kc_native_video_mounted = true
		_kc_speed = 1.0
		_refresh_kc_speed_buttons()
		for sp in _kc_speed_btns:
			var sb: Button = _kc_speed_btns[sp]
			sb.visible = is_equal_approx(float(sp), 1.0)
		_kc_video_tex.visible = false
		_kc_fallback_grid.visible = false
		for pt in _kc_pawns:
			pt.visible = false
		_kc_event_badge.visible = true
		_kc_download_btn.disabled = not has_webm
		_kc_status_lbl.text = "Partie intégrale enregistrée (%d images à 25 FPS). Télécharge la vidéo Full HD 1920×1080 (.webm) !" % ReplayRecorder.recorded_frame_count
	elif has_native_frames:
		_kc_video_tex.visible = true
		_kc_fallback_grid.visible = false
		for pt in _kc_pawns:
			pt.visible = false
		_kc_event_badge.visible = true
		_kc_download_btn.disabled = not has_webm
		_kc_status_lbl.text = "Partie intégrale enregistrée (%d images). Télécharge la vidéo WebM FHD 25 FPS !" % ReplayRecorder.get_native_frame_count()
		_update_killcam_visuals()
	else:
		_kc_video_tex.visible = false
		_kc_fallback_grid.visible = true
		for pt in _kc_pawns:
			pt.visible = true
		_kc_event_badge.visible = true
		_kc_download_btn.disabled = not has_webm
		_kc_status_lbl.text = "Enregistrement vidéo indisponible dans cet environnement (aperçu simulé)."
		_update_killcam_visuals()

func _close_killcam() -> void:
	_kc_web_video_mounted = false
	_kc_native_video_mounted = false
	for sp in _kc_speed_btns:
		var sb: Button = _kc_speed_btns[sp]
		sb.visible = true
	if _kc_video_player != null:
		_kc_video_player.stop()
		_kc_video_player.visible = false
	_killcam_modal.visible = false
	ReplayRecorder.unmount_web_video_overlay()

func _refresh_kc_speed_buttons() -> void:
	for sp in _kc_speed_btns:
		var b: Button = _kc_speed_btns[sp]
		if is_equal_approx(float(sp), _kc_speed):
			UITheme.style_gold_button(b, 14, 14)
		else:
			UITheme.style_button(b, Color(0.18, 0.11, 0.44), Color(0.50, 0.36, 0.88), 14, 14)

func _update_killcam_visuals() -> void:
	var t := clampf(_kc_time / maxf(0.1, _kc_duration), 0.0, 1.0)
	_kc_time_lbl.text = "%d:%02d / %d:%02d" % [
		int(_kc_time) / 60, int(_kc_time) % 60,
		int(_kc_duration) / 60, int(_kc_duration) % 60,
	]

	var n_frames := ReplayRecorder.get_native_frame_count()
	if n_frames > 0 and _kc_video_tex.visible:
		var idx := clampi(int(floorf(t * float(n_frames))), 0, n_frames - 1)
		_kc_video_tex.texture = ReplayRecorder.get_native_frame_texture(idx)
		_kc_flash.color.a = 0.0
		_kc_event_badge.text = "VIDÉO ENREGISTRÉE • %d / %d" % [idx + 1, n_frames]
		return

	var w := maxf(360.0, _kc_stage.size.x)
	var h := maxf(240.0, _kc_stage.size.y)
	var paths := [
		[Vector2(0.18, 0.20), Vector2(0.46, 0.45), Vector2(0.52, 0.82)],
		[Vector2(0.76, 0.78), Vector2(0.62, 0.50), Vector2(0.50, 0.18)],
		[Vector2(0.16, 0.68), Vector2(0.40, 0.56), Vector2(0.72, 0.46)],
		[Vector2(0.80, 0.24), Vector2(0.66, 0.42), Vector2(0.32, 0.52)],
	]
	for i in range(mini(_kc_pawns.size(), paths.size())):
		var pt: TextureRect = _kc_pawns[i]
		var p0: Vector2 = paths[i][0]
		var p1: Vector2 = paths[i][1]
		var p2: Vector2 = paths[i][2]
		var pos_norm: Vector2
		if t < 0.5:
			pos_norm = p0.lerp(p1, t * 2.0)
		else:
			pos_norm = p1.lerp(p2, (t - 0.5) * 2.0)
		var hop := absf(sin(t * PI * 6.0 + float(i))) * 6.0
		pt.position = Vector2(pos_norm.x * (w - 48.0), pos_norm.y * (h - 48.0) - hop)

	var climax_dist := absf(t - 0.72)
	if climax_dist < 0.12:
		_kc_flash.color.a = (1.0 - climax_dist / 0.12) * 0.38
		_kc_event_badge.text = "★ COUP DÉCISIF ! ★"
	elif t > 0.78:
		_kc_flash.color.a = 0.0
		_kc_event_badge.text = "VICTOIRE !"
	else:
		_kc_flash.color.a = 0.0
		_kc_event_badge.text = "REPLAY EN COURS..."
