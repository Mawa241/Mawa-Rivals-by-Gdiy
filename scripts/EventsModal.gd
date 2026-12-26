extends Control
class_name EventsModal

# ==============================================================================
# MAWA RIVALS — TOURNOI RIVALS & ÉVÉNEMENTS SPÉCIAUX MODAL
# Real playable weekly championship & themed special events with live countdown
# timer and direct arena launchers.
# ==============================================================================

signal tournament_online_requested
signal special_event_launch_requested(event_cfg: Dictionary)

var _tab_mode: String = "tournoi" # "tournoi" | "events"
var _tab_tournoi_btn: Button
var _tab_events_btn: Button
var _tournoi_box: VBoxContainer
var _events_box: VBoxContainer
var _countdown_lbl: Label

const SPECIAL_EVENTS: Array[Dictionary] = [
	{
		"id": "evt_paris_lumiere",
		"title": "🗼 GRAND PRIX PARIS LUMIÈRE",
		"subtitle": "Tour Eiffel & Quais de Seine • 4 Rivaux • Réverbères & murs fonte Eiffel",
		"reward": "+280 Coins & +200 XP",
		"player_count": 4,
		"team_mode": "ffa",
		"arena_id": "paris_eiffel",
		"turn_time": 12,
		"walls": 5,
		"difficulty": "stratege",
		"accent": Color(0.96, 0.78, 0.34),
	},
	{
		"id": "evt_steampunk_clash",
		"title": "⚙ DÉFI CITÉ STEAMPUNK",
		"subtitle": "Usine des Nuages • 2v2 Même Camp • Vapeur, turbines & dirigeables",
		"reward": "+260 Coins & ×2 Maîtrise",
		"player_count": 4,
		"team_mode": "2v2_camp",
		"arena_id": "cite_steampunk",
		"turn_time": 12,
		"walls": 6,
		"difficulty": "stratege",
		"accent": Color(0.98, 0.72, 0.24),
	},
	{
		"id": "evt_observatoire_astral",
		"title": "🔭 COUPE DE L'OBSERVATOIRE",
		"subtitle": "Observatoire Céleste • Portails astraux & murs de cristal saphir",
		"reward": "+260 Coins & +180 XP",
		"player_count": 4,
		"team_mode": "ffa",
		"arena_id": "observatoire_celeste",
		"turn_time": 12,
		"walls": 5,
		"difficulty": "legende",
		"accent": Color(0.38, 0.78, 1.0),
	},
	{
		"id": "evt_concorde_summit",
		"title": "🏛 COUPE DE LA CONCORDE",
		"subtitle": "Esplanade La Concorde • 4 Rivaux • Prestige sur marbre présidentiel",
		"reward": "+250 Coins & +180 XP",
		"player_count": 4,
		"team_mode": "ffa",
		"arena_id": "la_concorde",
		"turn_time": 12,
		"walls": 5,
		"difficulty": "stratege",
		"accent": Color(0.24, 0.86, 0.56),
	},
	{
		"id": "evt_sakura_zen",
		"title": "🌸 DUEL DU SANCTUAIRE SAKURA",
		"subtitle": "Sanctuaire Sakura • 2v2 Même Camp • Pétales & lanternes au crépuscule",
		"reward": "+250 Coins & ×2 Maîtrise",
		"player_count": 4,
		"team_mode": "2v2_camp",
		"arena_id": "sanctuaire_sakura",
		"turn_time": 12,
		"walls": 5,
		"difficulty": "stratege",
		"accent": Color(1.0, 0.62, 0.78),
	},
	{
		"id": "evt_volcano_blitz",
		"title": "🔥 SPRINT VOLCANIQUE TURBO",
		"subtitle": "4 Rivaux FFA • Chrono Éclair 8s • Mont Volcanique en éruption !",
		"reward": "+200 Coins & +150 XP",
		"player_count": 4,
		"team_mode": "ffa",
		"arena_id": "mont_volcanique",
		"turn_time": 8,
		"walls": 5,
		"difficulty": "legende",
		"accent": Color(1.0, 0.46, 0.16),
	},
]

static func format_weekly_tournament_countdown() -> String:
	# Always counts down live to next Sunday 23:59 UTC (weekly championship reset)
	var now_u := int(Time.get_unix_time_from_system())
	var week_sec := 7 * 86400
	# Anchor offset so reset lands cleanly on Sunday midnight
	var rem := week_sec - ((now_u + 3 * 86400) % week_sec)
	if rem <= 60:
		rem = week_sec
	var days := int(rem / 86400)
	var hours := int((rem % 86400) / 3600)
	var mins := int((rem % 3600) / 60)
	return "%dj %02dh %02dm" % [days, hours, mins]

func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()

func _process(_delta: float) -> void:
	if visible and _countdown_lbl != null:
		_countdown_lbl.text = "Fin du tournoi dans : " + format_weekly_tournament_countdown()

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
	card.custom_minimum_size = Vector2(760, 540)
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.10, 0.05, 0.30, 0.98), UITheme.COL_BORDER_GOLD, 26, 3, 22, 18, 18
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
	title_c.add_child(UITheme.make_banner_header("TOURNOI &", "ÉVÉNEMENTS", 24))

	var close_btn := Button.new()
	close_btn.text = "✕"
	UITheme.style_circle_button(close_btn, 44)
	close_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		visible = false
	)
	hdr.add_child(close_btn)

	# Tabs
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 10)
	v.add_child(tab_row)

	_tab_tournoi_btn = Button.new()
	_tab_tournoi_btn.text = "🏆  TOURNOI RIVALS"
	_tab_tournoi_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_tournoi_btn.custom_minimum_size = Vector2(0, 46)
	_tab_tournoi_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_tab_mode = "tournoi"
		_refresh_tabs()
	)
	tab_row.add_child(_tab_tournoi_btn)

	_tab_events_btn = Button.new()
	_tab_events_btn.text = "📅  DÉFIS SPÉCIAUX"
	_tab_events_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_events_btn.custom_minimum_size = Vector2(0, 46)
	_tab_events_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_tab_mode = "events"
		_refresh_tabs()
	)
	tab_row.add_child(_tab_events_btn)

	# --- TAB 1: TOURNOI RIVALS ---
	_tournoi_box = VBoxContainer.new()
	_tournoi_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tournoi_box.add_theme_constant_override("separation", 14)
	v.add_child(_tournoi_box)

	var hero_p := PanelContainer.new()
	hero_p.add_theme_stylebox_override("panel", UITheme.make_aaa_9slice("card_tournoi.png", 34.0, 34.0, 20.0, 16.0, 20.0, 16.0))
	_tournoi_box.add_child(hero_p)

	var hr := HBoxContainer.new()
	hr.add_theme_constant_override("separation", 18)
	hero_p.add_child(hr)

	var cup := TextureRect.new()
	cup.texture = UITheme.load_aaa_icon("ico_aaa_tournoi_cup.png")
	cup.custom_minimum_size = Vector2(148, 148)
	cup.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cup.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hr.add_child(cup)

	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.alignment = BoxContainer.ALIGNMENT_CENTER
	hv.add_theme_constant_override("separation", 6)
	hr.add_child(hv)

	var t_name := Label.new()
	t_name.text = "CHAMPIONNAT HEBDOMADAIRE RIVALS"
	UITheme.apply_label_style(t_name, 22, Color(1.0, 0.88, 0.24), true, 3)
	hv.add_child(t_name)

	var t_desc := Label.new()
	t_desc.text = "Affronte les meilleurs joueurs en matchs classés 4 joueurs pour grimper dans le classement mondial et remporter la Couronne d'Or !"
	t_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_label_style(t_desc, 14, Color(0.88, 0.94, 1.0), false, 2)
	hv.add_child(t_desc)

	var stakes := Label.new()
	stakes.text = "★ Récompenses :  +500 Mawa Coins  •  ×2 Trophées  •  +300 XP"
	UITheme.apply_label_style(stakes, 15, Color(0.46, 1.0, 0.70), true, 2)
	hv.add_child(stakes)

	_countdown_lbl = Label.new()
	_countdown_lbl.text = "Fin du tournoi dans : " + format_weekly_tournament_countdown()
	UITheme.apply_label_style(_countdown_lbl, 15, Color(1.0, 0.92, 0.50), true, 2)
	hv.add_child(_countdown_lbl)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 16)
	_tournoi_box.add_child(btn_row)

	var online_btn := Button.new()
	online_btn.text = "⚔  PARTICIPER EN LIGNE"
	online_btn.custom_minimum_size = Vector2(310, 62)
	UITheme.style_gold_button(online_btn, 20, 22)
	online_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		visible = false
		tournament_online_requested.emit()
	)
	btn_row.add_child(online_btn)

	var solo_btn := Button.new()
	solo_btn.text = "🤖  MANCHE SOLO EXPERT"
	solo_btn.custom_minimum_size = Vector2(280, 62)
	UITheme.style_purple_button(solo_btn, 18, 22)
	solo_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		visible = false
		special_event_launch_requested.emit({
			"id": "tournoi_solo",
			"title": "Tournoi Rivals (Solo Expert)",
			"player_count": 4,
			"team_mode": "ffa",
			"arena_id": "arene_galactique",
			"turn_time": 12,
			"walls": 5,
			"difficulty": "legende",
		})
	)
	btn_row.add_child(solo_btn)

	# --- TAB 2: DÉFIS SPÉCIAUX ---
	_events_box = VBoxContainer.new()
	_events_box.visible = false
	_events_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_events_box.add_theme_constant_override("separation", 12)
	v.add_child(_events_box)

	for ev in SPECIAL_EVENTS:
		var ep := PanelContainer.new()
		ep.add_theme_stylebox_override("panel", UITheme.make_panel_style(
			Color(0.14, 0.08, 0.40, 0.94), ev["accent"], 18, 2, 16, 12, 6
		))
		_events_box.add_child(ep)

		var eh := HBoxContainer.new()
		eh.add_theme_constant_override("separation", 14)
		ep.add_child(eh)

		var ev_v := VBoxContainer.new()
		ev_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ev_v.add_theme_constant_override("separation", 3)
		eh.add_child(ev_v)

		var et := Label.new()
		et.text = str(ev["title"])
		UITheme.apply_label_style(et, 18, Color.WHITE, true, 3)
		ev_v.add_child(et)

		var es := Label.new()
		es.text = str(ev["subtitle"])
		es.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UITheme.apply_label_style(es, 13, Color(0.84, 0.90, 1.0), false, 1)
		ev_v.add_child(es)

		var er := Label.new()
		er.text = "🎁 " + str(ev["reward"])
		UITheme.apply_label_style(er, 13, Color(1.0, 0.88, 0.34), true, 2)
		ev_v.add_child(er)

		var go_btn := Button.new()
		go_btn.text = "JOUER  >"
		go_btn.custom_minimum_size = Vector2(138, 48)
		go_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		UITheme.style_gold_button(go_btn, 16, 18)
		var ev_copy := ev.duplicate(true)
		go_btn.pressed.connect(func():
			AudioManager.play_sfx("click")
			visible = false
			special_event_launch_requested.emit(ev_copy)
		)
		eh.add_child(go_btn)

func open_modal(tab: String = "tournoi") -> void:
	_tab_mode = tab
	visible = true
	_refresh_tabs()

func _refresh_tabs() -> void:
	var is_t := (_tab_mode == "tournoi")
	_tournoi_box.visible = is_t
	_events_box.visible = not is_t
	if is_t:
		UITheme.style_gold_button(_tab_tournoi_btn, 16, 16)
		UITheme.style_button(_tab_events_btn, Color(0.18, 0.11, 0.42), Color(0.45, 0.32, 0.82), 16, 16)
	else:
		UITheme.style_cyan_button(_tab_events_btn, 16, 16)
		UITheme.style_button(_tab_tournoi_btn, Color(0.18, 0.11, 0.42), Color(0.45, 0.32, 0.82), 16, 16)
