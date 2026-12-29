extends Control
class_name LeaderboardModal

# ==============================================================================
# MAWA RIVALS — LIVE LEADERBOARD & LEAGUES MODAL (SUPABASE + LOCAL RANKED)
# Displays live Top 20 global rivals from Supabase public.mawa_profiles plus
# local player's league progression bar & direct Ranked Match launcher.
# ==============================================================================

signal ranked_play_requested

var _league_title_lbl: Label
var _league_prog_lbl: Label
var _league_bar: ProgressBar
var _source_lbl: Label
var _list_box: VBoxContainer
var _refresh_btn: Button
var _busy: bool = false

const SEASON_RIVALS: Array[Dictionary] = [
	{"pseudo": "KaelVortex", "trophies": 2450, "xp": 4200, "avatar_index": 0},
	{"pseudo": "CrimsonKing", "trophies": 1920, "xp": 3500, "avatar_index": 1},
	{"pseudo": "ShadowVert", "trophies": 1560, "xp": 2950, "avatar_index": 2},
	{"pseudo": "SolarBeat", "trophies": 1240, "xp": 2400, "avatar_index": 3},
	{"pseudo": "NovaPulse", "trophies": 890, "xp": 1900, "avatar_index": 0},
	{"pseudo": "AegisFox", "trophies": 640, "xp": 1450, "avatar_index": 1},
	{"pseudo": "TurboMawa", "trophies": 420, "xp": 980, "avatar_index": 2},
	{"pseudo": "CyberSpark", "trophies": 260, "xp": 640, "avatar_index": 3},
]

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

func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.01, 0.12, 0.82)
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
	card.custom_minimum_size = Vector2(760, 560)
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.11, 0.06, 0.32, 0.98), UITheme.COL_BORDER_GOLD, 26, 3, 22, 18, 18
	))
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)

	var hdr := HBoxContainer.new()
	v.add_child(hdr)

	var sp := Control.new()
	sp.custom_minimum_size = Vector2(44, 0)
	hdr.add_child(sp)

	var title_c := CenterContainer.new()
	title_c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title_c)
	title_c.add_child(UITheme.make_banner_header("CLASSEMENT", "MONDIAL", 24))

	var close_btn := Button.new()
	close_btn.text = "✕"
	UITheme.style_circle_button(close_btn, 44)
	close_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		visible = false
	)
	hdr.add_child(close_btn)

	# Player league summary banner
	var lg_card := PanelContainer.new()
	lg_card.add_theme_stylebox_override("panel", UITheme.make_aaa_9slice("card_side_gold.png", 28.0, 22.0, 16.0, 10.0, 16.0, 10.0))
	v.add_child(lg_card)

	var lg_row := HBoxContainer.new()
	lg_row.add_theme_constant_override("separation", 14)
	lg_card.add_child(lg_row)

	var tr_ico := TextureRect.new()
	tr_ico.texture = UITheme.load_aaa_icon("ico_aaa_laurel_trophy.png")
	tr_ico.custom_minimum_size = Vector2(56, 56)
	tr_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	lg_row.add_child(tr_ico)

	var lg_v := VBoxContainer.new()
	lg_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lg_v.alignment = BoxContainer.ALIGNMENT_CENTER
	lg_v.add_theme_constant_override("separation", 4)
	lg_row.add_child(lg_v)

	_league_title_lbl = Label.new()
	UITheme.apply_label_style(_league_title_lbl, 20, Color(1.0, 0.90, 0.36), true, 3)
	lg_v.add_child(_league_title_lbl)

	_league_prog_lbl = Label.new()
	UITheme.apply_label_style(_league_prog_lbl, 13, Color(0.86, 0.92, 1.0), false, 2)
	lg_v.add_child(_league_prog_lbl)

	_league_bar = ProgressBar.new()
	_league_bar.custom_minimum_size = Vector2(0, 14)
	_league_bar.show_percentage = false
	var bf := StyleBoxFlat.new()
	bf.bg_color = Color(1.0, 0.78, 0.10)
	bf.set_corner_radius_all(7)
	_league_bar.add_theme_stylebox_override("fill", bf)
	lg_v.add_child(_league_bar)

	var play_ranked_btn := Button.new()
	play_ranked_btn.text = "⚔  CLASSÉ"
	play_ranked_btn.custom_minimum_size = Vector2(150, 48)
	play_ranked_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UITheme.style_gold_button(play_ranked_btn, 16, 18)
	play_ranked_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		visible = false
		ranked_play_requested.emit()
	)
	lg_row.add_child(play_ranked_btn)

	# Sub-header + refresh
	var sub_row := HBoxContainer.new()
	v.add_child(sub_row)

	_source_lbl = Label.new()
	_source_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_label_style(_source_lbl, 13, Color(0.74, 0.88, 1.0), false, 2)
	sub_row.add_child(_source_lbl)

	_refresh_btn = Button.new()
	_refresh_btn.text = "↻ Actualiser"
	_refresh_btn.custom_minimum_size = Vector2(126, 34)
	UITheme.style_purple_button(_refresh_btn, 13, 14)
	_refresh_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_fetch_and_render()
	)
	sub_row.add_child(_refresh_btn)

	# Scrollable leaderboard rows
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_list_box)

func open_modal() -> void:
	visible = true
	_update_league_header()
	_fetch_and_render()

func _update_league_header() -> void:
	var snap := GameState.get_league_season_snapshot()
	var trophies := int(GameState.ranked_profile.get("trophies", 120))
	var wins := int(GameState.ranked_profile.get("wins", 0))
	_league_title_lbl.text = "%s %s  •  %s Trophées  •  %d Victoires" % [
		str(snap["icon"]), str(snap["display_name"]), UITheme.format_number_spaced(trophies), wins
	]
	var pts := int(snap["points"])
	var promo := maxi(1, int(snap["promote_pts"]))
	_league_bar.value = clampf(float(pts) / float(promo) * 100.0, 0.0, 100.0)
	if pts >= promo:
		_league_prog_lbl.text = "✓ Montée assurée (%d/%d pts • Course %d/10) — Super-Saut à %d pts !" % [
			pts, promo, int(snap["races_played"]), int(snap["super_jump_pts"])
		]
	else:
		_league_prog_lbl.text = "Tournée %d/10 : %d/%d pts (encore %d pts pour monter)" % [
			int(snap["races_played"]), pts, promo, promo - pts
		]

func _fetch_and_render() -> void:
	if _busy:
		return
	_busy = true
	_refresh_btn.disabled = true
	_source_lbl.text = "Chargement du classement en ligne..."

	var rows: Array[Dictionary] = []
	var live_online := false
	if SupabaseClient != null and SupabaseClient.is_configured():
		var auth := await SupabaseClient.ensure_authenticated()
		if bool(auth.get("ok", false)):
			var res := await SupabaseClient.rest_select("mawa_profiles", "select=id,username,pseudo,elo,trophies,xp,avatar_index&order=trophies.desc,elo.desc&limit=20")
			if not bool(res.get("ok", false)):
				res = await SupabaseClient.rest_select("mawa_profiles", "select=id,pseudo,trophies,xp,avatar_index&order=trophies.desc&limit=20")
			if bool(res.get("ok", false)) and res.get("data") is Array:
				live_online = true
				for item in (res["data"] as Array):
					if item is Dictionary:
						var d: Dictionary = item
						var disp_name := str(d.get("username", d.get("pseudo", "Rival")))
						rows.append({
							"id": str(d.get("id", "")),
							"pseudo": disp_name,
							"trophies": int(d.get("trophies", 120)),
							"elo": int(d.get("elo", 1000)),
							"xp": int(d.get("xp", 250)),
							"avatar_index": int(d.get("avatar_index", 0)),
							"is_me": str(d.get("id", "")) == SupabaseClient.user_id,
						})

	# Ensure local player is always visible in list
	var has_me := false
	for r in rows:
		if bool(r.get("is_me", false)):
			has_me = true
			break
	if not has_me:
		rows.append({
			"id": "local_me",
			"pseudo": GameState.get_player_pseudo(),
			"trophies": int(GameState.ranked_profile.get("trophies", 120)),
			"xp": int(GameState.player_profile.get("xp", 250)),
			"avatar_index": int(GameState.player_profile.get("avatar_index", 0)),
			"is_me": true,
		})

	# Fill up with seasonal rivals if fewer than 8 entries so ladder feels exciting
	if rows.size() < 8:
		for sr in SEASON_RIVALS:
			var dup := false
			for ex in rows:
				if str(ex["pseudo"]) == str(sr["pseudo"]):
					dup = true
					break
			if not dup:
				var copy := sr.duplicate()
				copy["is_me"] = false
				rows.append(copy)

	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["trophies"]) > int(b["trophies"])
	)

	_source_lbl.text = "✓ Classement mondial en direct — Saison MAWA RIVALS" if live_online else "Classement de la Saison (Hors-ligne)"
	_render_rows(rows)
	_busy = false
	_refresh_btn.disabled = false

func _render_rows(rows: Array[Dictionary]) -> void:
	for c in _list_box.get_children():
		c.queue_free()

	for i in range(rows.size()):
		var r: Dictionary = rows[i]
		var rank := i + 1
		var is_me := bool(r.get("is_me", false))
		var trophies := int(r.get("trophies", 120))
		var lg := GameState.get_league_info(trophies)
		var lvl := 1 + int(int(r.get("xp", 250)) / 250)

		var row_p := PanelContainer.new()
		var bg := Color(0.24, 0.16, 0.56, 0.96) if is_me else Color(0.14, 0.08, 0.38, 0.88)
		var bdr := UITheme.COL_BORDER_GOLD if (is_me or rank <= 3) else Color(0.42, 0.32, 0.78, 0.65)
		row_p.add_theme_stylebox_override("panel", UITheme.make_panel_style(bg, bdr, 14, 2, 14, 8, 3))
		_list_box.add_child(row_p)

		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		row_p.add_child(h)

		var rank_lbl := Label.new()
		rank_lbl.custom_minimum_size = Vector2(44, 0)
		rank_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if rank == 1:
			rank_lbl.text = "#1"
			UITheme.apply_label_style(rank_lbl, 20, Color(1.0, 0.86, 0.18), true, 3)
		elif rank == 2:
			rank_lbl.text = "#2"
			UITheme.apply_label_style(rank_lbl, 19, Color(0.86, 0.92, 1.0), true, 3)
		elif rank == 3:
			rank_lbl.text = "#3"
			UITheme.apply_label_style(rank_lbl, 19, Color(0.96, 0.62, 0.32), true, 3)
		else:
			rank_lbl.text = "#%d" % rank
			UITheme.apply_label_style(rank_lbl, 16, Color(0.76, 0.72, 0.96), true, 2)
		h.add_child(rank_lbl)

		var name_lbl := Label.new()
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.text = str(r["pseudo"]) + ("  (TOI)" if is_me else "")
		UITheme.apply_label_style(name_lbl, 17, Color(1.0, 0.94, 0.56) if is_me else Color.WHITE, true, 2)
		h.add_child(name_lbl)

		var meta_lbl := Label.new()
		meta_lbl.text = "Niv. %d • %s" % [lvl, str(lg["name"])]
		UITheme.apply_label_style(meta_lbl, 13, Color(0.78, 0.86, 1.0), false, 2)
		h.add_child(meta_lbl)

		var tr_lbl := Label.new()
		tr_lbl.custom_minimum_size = Vector2(96, 0)
		tr_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		tr_lbl.text = UITheme.format_number_spaced(trophies) + " ★"
		UITheme.apply_label_style(tr_lbl, 17, Color(1.0, 0.88, 0.24), true, 3)
		h.add_child(tr_lbl)
