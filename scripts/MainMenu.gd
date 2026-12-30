extends Control

enum ScreenView {
	HOME,
	CREATE_SALON,
	JOIN_SALON,
	WAITING_LOBBY,
	LOADING_MATCH,
	PROFIL,
	COLLECTION,
	RULES,
}

var _current_view: ScreenView = ScreenView.HOME
var _views: Dictionary = {} # ScreenView -> Control
var _anim_time: float = 0.0
var _is_searching: bool = false
var _lobby_return_view: ScreenView = ScreenView.CREATE_SALON

# Home dynamic refs (AAA Stadium Home Redesign)
var _bg_tint: ColorRect
var _bg_shader_mat: ShaderMaterial
var _home_avatar_preview: PawnPreview3D
var _home_account_dot: PanelContainer
var _home_level_lbl: Label
var _home_pseudo_lbl: Label
var _home_xp_bar: ProgressBar
var _home_xp_lbl: Label
var _home_league_lbl: Label
var _home_coins_lbl: Label
var _home_notif_pill: PanelContainer
var _home_notif_badge: Label
var _home_missions_badge_pill: PanelContainer
var _home_missions_badge: Label
var _home_reward_dot: PanelContainer
var _home_tournoi_timer_lbl: Label
var _daily_spin_modal: DailySpinModal
var _leaderboard_modal: LeaderboardModal
var _events_modal: EventsModal
var _shop_modal: ShopModal
var _home_hero_preview: PawnPreview3D
var _home_play_btn: Button
var _home_join_btn: Button
var _home_tab_btns: Dictionary = {}

# Create Salon refs
var _salon_net_mode: String = "supabase" # "supabase" | "lan" | "local"
var _salon_net_btns: Dictionary = {}
var _salon_mode_btns: Dictionary = {}
var _salon_net_status_lbl: Label
var _salon_account_btn: Button
var _salon_create_btn: Button
var _salon_code_lbl: Label
var _salon_player_btns: Dictionary = {}
var _salon_wall_btns: Dictionary = {}
var _salon_time_btns: Dictionary = {}
var _salon_arena_btns: Dictionary = {}
var _salon_powers_btn: Button
var _salon_role_btn: Button
var _salon_pion_cards: Array[Button] = []
var _salon_pion_checks: Array[Label] = []
var _salon_pion_texs: Array[TextureRect] = []

# Join Salon refs
var _join_code_edit: LineEdit
var _join_btn: Button
var _join_err_panel: PanelContainer
var _join_err_lbl: Label
var _qr_file_dialog: FileDialog

# Waiting Lobby refs
var _lobby_title_lbl: Label
var _lobby_conn_lbl: Label
var _lobby_status_lbl: Label
var _lobby_rules_lbl: Label
var _lobby_player_btns: Dictionary = {}
var _lobby_mode_btns: Dictionary = {}
var _lobby_slots_box: VBoxContainer
var _lobby_code_lbl: Label
var _lobby_link_lbl: Label
var _lobby_qr_holder: CenterContainer
var _lobby_chat_box: VBoxContainer
var _lobby_chat_scroll: ScrollContainer
var _lobby_chat_edit: LineEdit
var _lobby_start_btn: Button
var _lobby_host_ready: bool = true
var _lobby_rivals_ready: Array[bool] = [true, true, true]
var _lobby_busy: bool = false
const LOBBY_BOT_NAMES: Array[String] = ["NinjaAlex", "GameMaster", "BananaQueen"]
const LOBBY_BOT_REPLIES: Array[String] = [
	"Prêt à vous bloquer avec mes murs !",
	"Attention à mes peaux de banane héhé !",
	"On démarre quand vous voulez !",
	"Bonne chance, vous allez en avoir besoin !",
]

# Loading Match refs
var _load_mode_lbl: Label
var _load_arena_panel: PanelContainer
var _load_arena_thumb: TextureRect
var _load_arena_lbl: Label
var _load_status_lbl: Label
var _load_tip_lbl: Label
var _load_bar: ProgressBar
var _load_rivals_row: HBoxContainer
const LOADING_TIPS: Array[String] = [
	"Astuce : Tu as 12 secondes par tour — anticipe ton prochain coup !",
	"Astuce : À 0 mur, utilise « Retirer mur » pour récupérer un de tes murs.",
	"Astuce : Le Marteau fracasse n'importe quel mur adjacent à ton pion.",
	"Astuce : Les cases cadeaux (?) cachent Dynamite, Trou Noir, Banane et plus !",
]

# Profil / Master Customization Studio ref
var _custom_studio: CustomizationStudio

# Collection refs
var _col_tab: String = "trophees"
var _col_tab_btns: Dictionary = {}
var _col_grid: GridContainer
var _col_progress_lbl: Label
var _col_progress_bar: ProgressBar

# Rules refs
var _rules_tab: String = "steps" # "steps" or "mystery"
var _rules_tab_btns: Dictionary = {}
var _rules_steps_panel: Control
var _rules_mystery_panel: Control

# Modals & Overlays
var _play_mode_modal: Control
var _play_mode_league_lbl: Label
var _play_mode_pc_lbl: Label
var _play_mode_diff_lbl: Label
var _play_mode_living_lbl: Label
var _play_mode_player_btns: Dictionary = {}
var _play_mode_team_btn: Button
var _play_mode_camp_btn: Button
var _play_mode_diff_btns: Dictionary = {}
var _play_mode_arena_btns: Dictionary = {}
var _play_mode_living_btn: Button
var _play_mode_tut_btn: Button
var _play_mode_salon_btn: Button
var _play_mode_cancel_btn: Button
var _play_mode_arena_thumb: TextureRect
var _play_mode_arena_desc: Label
var _play_mode_local_btn: Button
var _play_mode_ranked_btn: Button
var _play_mode_bots_btn: Button
var _settings_modal: SettingsModal
var _account_modal: AccountModal
var _mm_modal: Control
var _mm_status_lbl: Label
var _notifications_modal: Control
var _notif_list_box: VBoxContainer
var _missions_rewards_modal: MissionRewardsModal
var _ascent_career_modal: AscentCareerModal
var _local_party_modal: LocalPartySetupModal
var _history_modal: Control
var _history_list_box: VBoxContainer
var _toast_panel: PanelContainer
var _toast_lbl: Label
var _toast_tween: Tween
var _home_prof_wrap: Control
var _home_top_right: HBoxContainer
var _home_last_safe_vp: Vector2 = Vector2.ZERO
var _home_last_safe_sim: Vector4i = Vector4i(-1, -1, -1, -1)

func _ready() -> void:
	PillowfortGamepad.clear_controls()
	TimeOfDaySystem.randomize_for_scene(-1)
	AudioManager.play_menu_bgm()
	theme = UITheme.build_theme()
	_build_ui()
	TelemetryClient.set_screen_context("MainMenu")
	if not GameState.profile_loaded.is_connected(_refresh_all_views):
		GameState.profile_loaded.connect(_refresh_all_views)
	if not GameState.settings_changed.is_connected(_refresh_all_views):
		GameState.settings_changed.connect(_refresh_all_views)
	if not GameState.missions_changed.is_connected(_refresh_home):
		GameState.missions_changed.connect(_refresh_home)
	if OnlineMultiplayer != null:
		if not OnlineMultiplayer.room_updated.is_connected(_on_online_room_updated):
			OnlineMultiplayer.room_updated.connect(_on_online_room_updated)
		if not OnlineMultiplayer.chat_received.is_connected(_on_online_chat_received):
			OnlineMultiplayer.chat_received.connect(_on_online_chat_received)
		if not OnlineMultiplayer.match_started.is_connected(_on_online_match_started):
			OnlineMultiplayer.match_started.connect(_on_online_match_started)
		if not OnlineMultiplayer.room_left.is_connected(_on_online_room_left):
			OnlineMultiplayer.room_left.connect(_on_online_room_left)
		if not OnlineMultiplayer.connection_state_changed.is_connected(_on_online_conn_changed):
			OnlineMultiplayer.connection_state_changed.connect(_on_online_conn_changed)
		if not OnlineMultiplayer.matchmaking_status_changed.is_connected(_on_online_mm_status):
			OnlineMultiplayer.matchmaking_status_changed.connect(_on_online_mm_status)
		if not OnlineMultiplayer.error_occurred.is_connected(_on_online_error):
			OnlineMultiplayer.error_occurred.connect(_on_online_error)
	if SupabaseClient != null:
		if not SupabaseClient.config_changed.is_connected(_refresh_all_views):
			SupabaseClient.config_changed.connect(_refresh_all_views)
		if not SupabaseClient.auth_state_changed.is_connected(_refresh_all_views):
			SupabaseClient.auth_state_changed.connect(_refresh_all_views)
	_salon_net_mode = "supabase" if (SupabaseClient != null and SupabaseClient.is_configured()) else "lan"
	_switch_view(ScreenView.HOME)
	await get_tree().process_frame
	if is_inside_tree():
		_refresh_all_views()
		_check_startup_invite_link()
		PortraitCache3D.render_all_base_portraits(self, _apply_unified_3d_salon_portraits)

func _exit_tree() -> void:
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	if GameState != null:
		if GameState.profile_loaded.is_connected(_refresh_all_views):
			GameState.profile_loaded.disconnect(_refresh_all_views)
		if GameState.settings_changed.is_connected(_refresh_all_views):
			GameState.settings_changed.disconnect(_refresh_all_views)
		if GameState.missions_changed.is_connected(_refresh_home):
			GameState.missions_changed.disconnect(_refresh_home)
	if OnlineMultiplayer != null:
		if OnlineMultiplayer.room_updated.is_connected(_on_online_room_updated):
			OnlineMultiplayer.room_updated.disconnect(_on_online_room_updated)
		if OnlineMultiplayer.chat_received.is_connected(_on_online_chat_received):
			OnlineMultiplayer.chat_received.disconnect(_on_online_chat_received)
		if OnlineMultiplayer.match_started.is_connected(_on_online_match_started):
			OnlineMultiplayer.match_started.disconnect(_on_online_match_started)
		if OnlineMultiplayer.room_left.is_connected(_on_online_room_left):
			OnlineMultiplayer.room_left.disconnect(_on_online_room_left)
		if OnlineMultiplayer.connection_state_changed.is_connected(_on_online_conn_changed):
			OnlineMultiplayer.connection_state_changed.disconnect(_on_online_conn_changed)
		if OnlineMultiplayer.matchmaking_status_changed.is_connected(_on_online_mm_status):
			OnlineMultiplayer.matchmaking_status_changed.disconnect(_on_online_mm_status)
		if OnlineMultiplayer.error_occurred.is_connected(_on_online_error):
			OnlineMultiplayer.error_occurred.disconnect(_on_online_error)
	if SupabaseClient != null:
		if SupabaseClient.config_changed.is_connected(_refresh_all_views):
			SupabaseClient.config_changed.disconnect(_refresh_all_views)
		if SupabaseClient.auth_state_changed.is_connected(_refresh_all_views):
			SupabaseClient.auth_state_changed.disconnect(_refresh_all_views)

func _process(delta: float) -> void:
	_anim_time += delta
	ArenaAssetLoader.poll_pending_into_cache()
	_update_home_safe_areas()
	TimeOfDaySystem.advance(delta)
	UITheme.apply_stadium_time_of_day(_bg_shader_mat)
	if _current_view == ScreenView.HOME and _home_tournoi_timer_lbl != null:
		if int(_anim_time) != int(_anim_time - delta):
			_home_tournoi_timer_lbl.text = EventsModal.format_weekly_tournament_countdown()

func _build_ui() -> void:
	var bg_refs := UITheme.build_stadium_backdrop(self, 0.0)
	_bg_tint = bg_refs.get("tint", null)
	_bg_shader_mat = bg_refs.get("shader_mat", null)

	_views[ScreenView.HOME] = _build_home_view()
	_views[ScreenView.CREATE_SALON] = _build_create_salon_view()
	_views[ScreenView.JOIN_SALON] = _build_join_salon_view()
	_views[ScreenView.WAITING_LOBBY] = _build_waiting_lobby_view()
	_views[ScreenView.LOADING_MATCH] = _build_loading_match_view()
	_views[ScreenView.PROFIL] = _build_profil_view()
	_views[ScreenView.COLLECTION] = _build_collection_view()
	_views[ScreenView.RULES] = _build_rules_view()

	for v in _views.values():
		add_child(v)

	_build_play_mode_modal()
	_build_notifications_modal()
	_build_history_modal()

	_missions_rewards_modal = MissionRewardsModal.new()
	_missions_rewards_modal.rewards_updated.connect(func(msg: String):
		_refresh_all_views()
		if not msg.is_empty():
			_show_toast(msg)
	)
	_missions_rewards_modal.daily_spin_requested.connect(func():
		if _daily_spin_modal != null:
			_daily_spin_modal.open_modal()
	)
	add_child(_missions_rewards_modal)

	_ascent_career_modal = AscentCareerModal.new()
	_ascent_career_modal.career_updated.connect(func(msg: String):
		_refresh_all_views()
		if not msg.is_empty():
			_show_toast(msg)
	)
	_ascent_career_modal.play_requested.connect(func():
		_open_play_mode_modal()
	)
	add_child(_ascent_career_modal)

	_local_party_modal = LocalPartySetupModal.new()
	_local_party_modal.local_party_launch_requested.connect(func(title_banner: String):
		_start_loading_to_arena(title_banner)
	)
	add_child(_local_party_modal)

	_daily_spin_modal = DailySpinModal.new()
	_daily_spin_modal.spin_completed.connect(func(reward: Dictionary):
		_refresh_all_views()
		_show_toast("🎁 " + str(reward.get("message", "Récompense gagnée !")))
	)
	add_child(_daily_spin_modal)

	_leaderboard_modal = LeaderboardModal.new()
	_leaderboard_modal.ranked_play_requested.connect(func():
		_launch_ranked_mode_direct()
	)
	add_child(_leaderboard_modal)

	_events_modal = EventsModal.new()
	_events_modal.tournament_online_requested.connect(func():
		_launch_ranked_mode_direct()
	)
	_events_modal.special_event_launch_requested.connect(func(ev_cfg: Dictionary):
		_launch_special_event_match(ev_cfg)
	)
	add_child(_events_modal)

	_shop_modal = ShopModal.new()
	_shop_modal.shop_updated.connect(func():
		_refresh_all_views()
	)
	_shop_modal.spin_requested.connect(func():
		if _daily_spin_modal != null:
			_daily_spin_modal.open_modal()
	)
	_shop_modal.studio_requested.connect(func():
		_switch_view(ScreenView.PROFIL)
	)
	add_child(_shop_modal)

	_settings_modal = SettingsModal.new()
	_settings_modal.settings_saved.connect(func():
		_show_toast("Paramètres sauvegardés !")
	)
	_settings_modal.account_requested.connect(func():
		_account_modal.open_modal("signup")
	)
	_settings_modal.rules_requested.connect(func():
		_switch_view(ScreenView.RULES)
	)
	add_child(_settings_modal)

	_account_modal = AccountModal.new()
	_account_modal.account_changed.connect(func():
		_refresh_all_views()
	)
	add_child(_account_modal)

	_build_matchmaking_modal()
	_build_qr_file_dialog()
	_build_toast()

func _launch_ranked_mode_direct() -> void:
	if SupabaseClient != null and SupabaseClient.is_configured():
		var mm_res := await OnlineMultiplayer.start_ranked_matchmaking(4)
		if not bool(mm_res.get("ok", false)):
			_show_toast("⚠ " + str(mm_res.get("error", "Erreur matchmaking.")))
	else:
		GameState.prepare_ranked_match(4)
		_start_loading_to_arena("TOURNOI CLASSÉ • 4 JOUEURS")

func _launch_special_event_match(ev_cfg: Dictionary) -> void:
	if OnlineMultiplayer != null and OnlineMultiplayer.is_in_room:
		OnlineMultiplayer.leave_room("", false)
	GameState.game_mode = "local"
	GameState.tutorial_match_active = false
	GameState.player_count = int(ev_cfg.get("player_count", 4))
	var tm: String = str(ev_cfg.get("team_mode", "ffa"))
	GameState.set_team_mode(tm)
	GameState.selected_arena_id = str(ev_cfg.get("arena_id", "random"))
	GameState.salon_turn_duration = float(ev_cfg.get("turn_time", 12))
	GameState.salon_walls_override = int(ev_cfg.get("walls", 5))
	GameState.bot_difficulty = str(ev_cfg.get("difficulty", "stratege"))
	GameState.powers_enabled = true
	GameState.arena_modifiers_enabled = true
	GameState.sync_profile_to_slot0()
	for i in range(mini(4, GameState.slot_configs.size())):
		GameState.slot_configs[i]["is_bot"] = (i > 0)
	GameState.ensure_unique_slot_characters()
	_start_loading_to_arena(str(ev_cfg.get("title", "DÉFI SPÉCIAL")).to_upper())

func _switch_view(view: ScreenView) -> void:
	_current_view = view
	for k in _views:
		_views[k].visible = (k == view)
	if _bg_tint != null:
		_bg_tint.color.a = 0.0 if view == ScreenView.HOME else 0.42
	_refresh_active_view()

func _refresh_active_view() -> void:
	match _current_view:
		ScreenView.HOME:
			_refresh_home()
		ScreenView.CREATE_SALON:
			_refresh_create_salon()
		ScreenView.WAITING_LOBBY:
			_refresh_waiting_lobby()
		ScreenView.PROFIL:
			_refresh_profil()
		ScreenView.COLLECTION:
			_refresh_collection()
		ScreenView.RULES:
			_refresh_rules()

func _refresh_all_views() -> void:
	_refresh_active_view()

# ==============================================================================
# SHARED TOP BAR BUILDER (BACK ← + LOGO + SETTINGS ⚙)
# ==============================================================================

func _make_subscreen_topbar(on_back: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER

	var left_box := HBoxContainer.new()
	left_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	row.add_child(left_box)

	var back_btn := Button.new()
	back_btn.text = "←"
	UITheme.style_circle_button(back_btn, 50)
	back_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		on_back.call()
	)
	left_box.add_child(back_btn)

	var logo := TextureRect.new()
	if ResourceLoader.exists("res://assets/ui/logo_mawa_rivals.png"):
		logo.texture = load("res://assets/ui/logo_mawa_rivals.png")
	logo.custom_minimum_size = Vector2(180, 62)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(logo)

	var right_box := HBoxContainer.new()
	right_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_box.alignment = BoxContainer.ALIGNMENT_END
	row.add_child(right_box)

	right_box.add_child(_make_gear_button())
	return row

func _make_gear_button() -> Button:
	var btn := _make_aaa_circle_icon_btn("ico_gear.png", 50, func():
		AudioManager.play_sfx("click")
		_settings_modal.open_modal()
	)
	return btn

# ==============================================================================
# 1. HOME SCREEN (AAA STADIUM REDESIGN — BRAWL STARS / MAWA RIVALS LEVEL)
# ==============================================================================

func _build_home_view() -> Control:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# --------------------------------------------------------------------------
	# LAYER 0: OFFICIAL AAA MAWA RIVALS COVER ART (FULL-BLEED HERO SQUAD + LOGO)
	# Sits directly behind the Home HUD — zero duplicate logo or center hero!
	# --------------------------------------------------------------------------
	_home_hero_preview = null
	var cover_rect := TextureRect.new()
	cover_rect.name = "HomeCoverArt"
	if ResourceLoader.exists("res://assets/ui/bg_home_cover.jpg"):
		cover_rect.texture = load("res://assets/ui/bg_home_cover.jpg")
	cover_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cover_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	cover_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(cover_rect)

	# Subtle dark bottom legibility scrim strictly behind bottom CTAs & nav bar
	var bottom_scrim := TextureRect.new()
	bottom_scrim.name = "HomeBottomScrim"
	bottom_scrim.anchor_left = 0.0
	bottom_scrim.anchor_right = 1.0
	bottom_scrim.anchor_top = 1.0
	bottom_scrim.anchor_bottom = 1.0
	bottom_scrim.offset_left = 0.0
	bottom_scrim.offset_right = 0.0
	bottom_scrim.offset_top = -235.0
	bottom_scrim.offset_bottom = 0.0
	var grad := Gradient.new()
	grad.set_offset(0, 0.0)
	grad.set_color(0, Color(0.04, 0.02, 0.14, 0.0))
	grad.set_offset(1, 1.0)
	grad.set_color(1, Color(0.04, 0.02, 0.14, 0.72))
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill_from = Vector2(0.5, 0.0)
	gtex.fill_to = Vector2(0.5, 1.0)
	gtex.width = 16
	gtex.height = 128
	bottom_scrim.texture = gtex
	bottom_scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bottom_scrim.stretch_mode = TextureRect.STRETCH_SCALE
	bottom_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bottom_scrim)

	# --------------------------------------------------------------------------
	# LAYER 2: TOP-LEFT PLAYER PROFILE CARD (CIRCULAR 3D AVATAR + CROWN + XP BAR)
	# --------------------------------------------------------------------------
	var prof_wrap := Control.new()
	prof_wrap.anchor_left = 0.0
	prof_wrap.anchor_top = 0.0
	prof_wrap.offset_left = 18.0
	prof_wrap.offset_top = 12.0
	prof_wrap.offset_right = 352.0
	prof_wrap.offset_bottom = 104.0
	root.add_child(prof_wrap)
	_home_prof_wrap = prof_wrap

	var prof_btn := Button.new()
	prof_btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	prof_btn.add_theme_stylebox_override("normal", UITheme.make_aaa_9slice("card_profile.png", 32.0, 26.0, 10.0, 8.0, 12.0, 10.0))
	prof_btn.add_theme_stylebox_override("hover", UITheme.make_aaa_9slice("card_side_hover.png", 32.0, 26.0, 10.0, 8.0, 12.0, 10.0))
	prof_btn.add_theme_stylebox_override("pressed", UITheme.make_aaa_9slice("card_profile.png", 32.0, 26.0, 10.0, 9.0, 12.0, 9.0))
	prof_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	prof_btn.focus_mode = Control.FOCUS_NONE
	prof_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		if _account_modal != null:
			_account_modal.open_modal("signup")
	)
	prof_wrap.add_child(prof_btn)

	# Circular 3D Avatar Medallion with thick metallic gold ring
	var av_holder := Control.new()
	av_holder.position = Vector2(10, 6)
	av_holder.size = Vector2(72, 72)
	av_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prof_wrap.add_child(av_holder)

	var av_ring := PanelContainer.new()
	av_ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	av_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ring_sb := StyleBoxFlat.new()
	ring_sb.bg_color = Color(0.08, 0.52, 0.98, 1.0)
	ring_sb.border_color = Color(1.0, 0.84, 0.16, 1.0)
	ring_sb.set_border_width_all(4)
	ring_sb.set_corner_radius_all(36)
	ring_sb.shadow_color = Color(0.04, 0.01, 0.16, 0.65)
	ring_sb.shadow_size = 5
	ring_sb.shadow_offset = Vector2(0, 2)
	av_ring.add_theme_stylebox_override("panel", ring_sb)
	av_holder.add_child(av_ring)

	_home_avatar_preview = PawnPreview3D.new()
	_home_avatar_preview.configure_preview(192, false, false)
	_home_avatar_preview.position = Vector2(4, 4)
	_home_avatar_preview.size = Vector2(64, 64)
	_home_avatar_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists("res://shaders/circle_avatar.gdshader"):
		var sh_mat := ShaderMaterial.new()
		sh_mat.shader = load("res://shaders/circle_avatar.gdshader")
		_home_avatar_preview.material = sh_mat
	av_holder.add_child(_home_avatar_preview)

	# Gleaming golden crown perched on upper-right edge of circular avatar
	var av_crown := _make_sized_tex(UITheme.load_aaa_icon("ico_crown_gold.png"), Vector2(26, 26))
	av_crown.position = Vector2(49, -6)
	av_crown.rotation_degrees = 18.0
	av_holder.add_child(av_crown)

	# Subtle emerald cloud-connected dot (visible only when signed into a registered account)
	_home_account_dot = PanelContainer.new()
	_home_account_dot.position = Vector2(54, 54)
	_home_account_dot.size = Vector2(16, 16)
	_home_account_dot.visible = false
	_home_account_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dot_sb := StyleBoxFlat.new()
	dot_sb.bg_color = Color(0.18, 0.94, 0.46)
	dot_sb.border_color = Color(0.10, 0.05, 0.30)
	dot_sb.set_border_width_all(2)
	dot_sb.set_corner_radius_all(8)
	_home_account_dot.add_theme_stylebox_override("panel", dot_sb)
	av_holder.add_child(_home_account_dot)

	# Profile text stack (Pseudo + Level/Rank + Gold XP Bar + XP text)
	var prof_txt := VBoxContainer.new()
	prof_txt.position = Vector2(90, 8)
	prof_txt.size = Vector2(194, 68)
	prof_txt.alignment = BoxContainer.ALIGNMENT_CENTER
	prof_txt.add_theme_constant_override("separation", -1)
	prof_txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prof_wrap.add_child(prof_txt)

	_home_pseudo_lbl = Label.new()
	_home_pseudo_lbl.text = "BlueMaster"
	_home_pseudo_lbl.clip_text = true
	_home_pseudo_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	UITheme.apply_label_style(_home_pseudo_lbl, 18, Color.WHITE, true, 3)
	prof_txt.add_child(_home_pseudo_lbl)

	_home_level_lbl = Label.new()
	_home_level_lbl.text = "Niv. 2 • Recrue"
	UITheme.apply_label_style(_home_level_lbl, 12, Color(0.92, 0.90, 1.0), false, 2)
	prof_txt.add_child(_home_level_lbl)

	var xp_row := HBoxContainer.new()
	xp_row.add_theme_constant_override("separation", 6)
	xp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prof_txt.add_child(xp_row)

	_home_xp_bar = ProgressBar.new()
	_home_xp_bar.custom_minimum_size = Vector2(88, 12)
	_home_xp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_home_xp_bar.show_percentage = false
	_home_xp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var xp_bg := StyleBoxFlat.new()
	xp_bg.bg_color = Color(0.08, 0.04, 0.24, 0.95)
	xp_bg.border_color = Color(0.42, 0.30, 0.78, 0.80)
	xp_bg.set_border_width_all(1)
	xp_bg.set_corner_radius_all(6)
	var xp_fill := StyleBoxFlat.new()
	xp_fill.bg_color = Color(1.0, 0.78, 0.08, 1.0)
	xp_fill.set_corner_radius_all(5)
	_home_xp_bar.add_theme_stylebox_override("background", xp_bg)
	_home_xp_bar.add_theme_stylebox_override("fill", xp_fill)
	xp_row.add_child(_home_xp_bar)

	_home_xp_lbl = Label.new()
	_home_xp_lbl.text = "120 / 250 XP"
	UITheme.apply_label_style(_home_xp_lbl, 11, Color(0.95, 0.96, 1.0), true, 2)
	xp_row.add_child(_home_xp_lbl)

	# Small circular Edit/Account Pencil icon on right of Profile Card
	var edit_circle := PanelContainer.new()
	edit_circle.position = Vector2(288, 25)
	edit_circle.size = Vector2(30, 30)
	edit_circle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ec_sb := StyleBoxFlat.new()
	ec_sb.bg_color = Color(0.38, 0.26, 0.76, 0.85)
	ec_sb.border_color = Color(0.72, 0.62, 1.0, 0.75)
	ec_sb.set_border_width_all(1)
	ec_sb.set_corner_radius_all(15)
	edit_circle.add_theme_stylebox_override("panel", ec_sb)
	prof_wrap.add_child(edit_circle)

	var edit_ico := TextureRect.new()
	edit_ico.texture = UITheme.load_aaa_icon("ico_pencil.png")
	edit_ico.custom_minimum_size = Vector2(14, 14)
	edit_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	edit_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	edit_ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ec_c := CenterContainer.new()
	ec_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ec_c.add_child(edit_ico)
	edit_circle.add_child(ec_c)

	# --------------------------------------------------------------------------
	# LAYER 3: TOP-RIGHT HUD (TROPHIES PILL | COINS PILL | MISSIONS | BELL | GEAR)
	# --------------------------------------------------------------------------
	var top_right := HBoxContainer.new()
	top_right.anchor_left = 1.0
	top_right.anchor_right = 1.0
	top_right.anchor_top = 0.0
	top_right.anchor_bottom = 0.0
	top_right.offset_left = -568.0
	top_right.offset_right = -18.0
	top_right.offset_top = 12.0
	top_right.offset_bottom = 80.0
	top_right.alignment = BoxContainer.ALIGNMENT_END
	top_right.add_theme_constant_override("separation", 8)
	root.add_child(top_right)
	_home_top_right = top_right

	# 3A. Trophies / League Currency Pill
	var tr_pill := _make_home_currency_pill(
		load("res://assets/ui/icon_trophy.png") if ResourceLoader.exists("res://assets/ui/icon_trophy.png") else UITheme.load_aaa_icon("ico_aaa_laurel_trophy.png"),
		"Bronze • 120",
		168,
		func():
			AudioManager.play_sfx("click")
			if _ascent_career_modal != null:
				_ascent_career_modal.open_modal()
			elif _leaderboard_modal != null:
				_leaderboard_modal.open_modal()
	)
	_home_league_lbl = tr_pill["label"]
	top_right.add_child(tr_pill["root"])

	# 3B. Mawa Coins Currency Pill
	var coins_pill := _make_home_currency_pill(
		UITheme.load_aaa_icon("ico_aaa_gold_coin.png"),
		"1 200",
		150,
		func():
			AudioManager.play_sfx("click")
			if _shop_modal != null:
				_shop_modal.open_modal()
	)
	_home_coins_lbl = coins_pill["label"]
	top_right.add_child(coins_pill["root"])

	# 3C. Circular Missions Medallion (Gold Medal + "Missions" curved bottom pill)
	var miss_wrap := Control.new()
	miss_wrap.custom_minimum_size = Vector2(68, 66)
	miss_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_right.add_child(miss_wrap)

	var miss_btn := Button.new()
	miss_btn.position = Vector2(7, 0)
	miss_btn.size = Vector2(54, 54)
	var mb_norm := StyleBoxFlat.new()
	mb_norm.bg_color = Color(0.28, 0.14, 0.72, 0.96)
	mb_norm.border_color = Color(0.68, 0.56, 1.0, 0.96)
	mb_norm.set_border_width_all(3)
	mb_norm.set_corner_radius_all(27)
	mb_norm.shadow_color = Color(0.04, 0.01, 0.16, 0.65)
	mb_norm.shadow_size = 5
	mb_norm.shadow_offset = Vector2(0, 3)
	var mb_hov := mb_norm.duplicate()
	mb_hov.bg_color = Color(0.38, 0.20, 0.86, 1.0)
	mb_hov.border_color = UITheme.COL_BORDER_GOLD
	miss_btn.add_theme_stylebox_override("normal", mb_norm)
	miss_btn.add_theme_stylebox_override("hover", mb_hov)
	miss_btn.add_theme_stylebox_override("pressed", mb_norm)
	miss_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	miss_btn.focus_mode = Control.FOCUS_NONE
	miss_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_open_missions_modal()
	)
	miss_wrap.add_child(miss_btn)

	var medal_ico := _make_sized_tex(UITheme.load_aaa_icon("ico_medal.png"), Vector2(32, 32))
	medal_ico.position = Vector2(11, 7)
	miss_btn.add_child(medal_ico)

	var miss_pill := PanelContainer.new()
	miss_pill.position = Vector2(3, 44)
	miss_pill.size = Vector2(62, 20)
	miss_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mp_sb := StyleBoxFlat.new()
	mp_sb.bg_color = Color(0.14, 0.07, 0.42, 0.96)
	mp_sb.border_color = Color(0.58, 0.46, 0.96, 0.90)
	mp_sb.set_border_width_all(1)
	mp_sb.set_corner_radius_all(10)
	miss_pill.add_theme_stylebox_override("panel", mp_sb)
	miss_wrap.add_child(miss_pill)

	var miss_lbl := Label.new()
	miss_lbl.text = "Missions"
	miss_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	miss_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.apply_label_style(miss_lbl, 11, Color.WHITE, true, 2)
	miss_pill.add_child(miss_lbl)

	_home_missions_badge_pill = _make_red_count_badge()
	_home_missions_badge_pill.position = Vector2(46, -2)
	_home_missions_badge_pill.visible = false
	_home_missions_badge = _home_missions_badge_pill.get_child(0) as Label
	miss_wrap.add_child(_home_missions_badge_pill)

	# 3D. Circular Notifications Bell with crisp red badge
	var notif_wrap := Control.new()
	notif_wrap.custom_minimum_size = Vector2(52, 54)
	notif_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_right.add_child(notif_wrap)

	var bell_btn := _make_aaa_circle_icon_btn("ico_bell.png", 48, func():
		AudioManager.play_sfx("click")
		_open_notifications_modal()
	)
	bell_btn.position = Vector2(0, 3)
	notif_wrap.add_child(bell_btn)

	_home_notif_pill = _make_red_count_badge()
	_home_notif_pill.position = Vector2(32, -1)
	_home_notif_badge = _home_notif_pill.get_child(0) as Label
	notif_wrap.add_child(_home_notif_pill)

	# 3E. Circular Settings Gear
	var gear_wrap := Control.new()
	gear_wrap.custom_minimum_size = Vector2(48, 54)
	gear_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_right.add_child(gear_wrap)

	var gear_btn := _make_aaa_circle_icon_btn("ico_gear.png", 48, func():
		AudioManager.play_sfx("click")
		_settings_modal.open_modal()
	)
	gear_btn.position = Vector2(0, 3)
	gear_wrap.add_child(gear_btn)

	# --------------------------------------------------------------------------
	# LAYER 4: LEFT SIDEBAR — 3 STACKED AAA POP-OUT QUICK CARDS
	# --------------------------------------------------------------------------
	var left_rail := VBoxContainer.new()
	left_rail.anchor_left = 0.0
	left_rail.anchor_top = 0.24
	left_rail.anchor_bottom = 0.24
	left_rail.offset_left = 18.0
	left_rail.offset_right = 304.0
	left_rail.offset_top = 0.0
	left_rail.offset_bottom = 290.0
	left_rail.add_theme_constant_override("separation", 12)
	root.add_child(left_rail)

	var card_rank := _make_home_side_card(
		"Classement", "Deviens le meilleur !", "ico_aaa_laurel_trophy.png", true,
		func():
			AudioManager.play_sfx("click")
			if _leaderboard_modal != null:
				_leaderboard_modal.open_modal()
	)
	left_rail.add_child(card_rank)

	var card_rew := _make_home_side_card(
		"Récompenses", "Connecte-toi et gagne !", "ico_aaa_gift_box.png", false,
		func():
			AudioManager.play_sfx("click")
			if _missions_rewards_modal != null:
				_missions_rewards_modal.open_modal("rewards")
			elif _daily_spin_modal != null:
				_daily_spin_modal.open_modal()
	)
	_home_reward_dot = _make_red_count_badge()
	_home_reward_dot.position = Vector2(262, 2)
	(_home_reward_dot.get_child(0) as Label).text = "!"
	card_rew.add_child(_home_reward_dot)
	left_rail.add_child(card_rew)

	var card_evt := _make_home_side_card(
		"Événements", "Défis spéciaux", "ico_aaa_calendar.png", false,
		func():
			AudioManager.play_sfx("click")
			if _events_modal != null:
				_events_modal.open_modal("events")
	)
	left_rail.add_child(card_evt)

	# --------------------------------------------------------------------------
	# LAYER 5: RIGHT SIDEBAR — FEATURED "TOURNOI RIVALS" PROMO CARD
	# --------------------------------------------------------------------------
	var tournoi_wrap := Control.new()
	tournoi_wrap.anchor_left = 1.0
	tournoi_wrap.anchor_right = 1.0
	tournoi_wrap.anchor_top = 0.255
	tournoi_wrap.anchor_bottom = 0.255
	tournoi_wrap.offset_left = -290.0
	tournoi_wrap.offset_right = -16.0
	tournoi_wrap.offset_top = 0.0
	tournoi_wrap.offset_bottom = 250.0
	root.add_child(tournoi_wrap)

	var t_panel := Button.new()
	t_panel.position = Vector2(20, 22)
	t_panel.size = Vector2(252, 214)
	t_panel.focus_mode = Control.FOCUS_NONE
	t_panel.add_theme_stylebox_override("normal", UITheme.make_aaa_9slice("card_tournoi.png", 34.0, 34.0, 12.0, 12.0, 12.0, 12.0))
	t_panel.add_theme_stylebox_override("hover", UITheme.make_aaa_9slice("card_tournoi.png", 34.0, 34.0, 12.0, 12.0, 12.0, 12.0))
	t_panel.add_theme_stylebox_override("pressed", UITheme.make_aaa_9slice("card_tournoi.png", 34.0, 34.0, 12.0, 12.0, 12.0, 12.0))
	t_panel.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	t_panel.pressed.connect(func():
		AudioManager.play_sfx("click")
		if _events_modal != null:
			_events_modal.open_modal("tournoi")
	)
	tournoi_wrap.add_child(t_panel)

	# Floating golden crown perched right onto the top rim of the Tournament card
	var t_crown := _make_sized_tex(UITheme.load_aaa_icon("ico_crown_gold.png"), Vector2(52, 42))
	t_crown.position = Vector2(154, 1)
	tournoi_wrap.add_child(t_crown)

	# Dramatic tilted Golden Championship Cup popping out the left edge
	var t_cup := _make_sized_tex(UITheme.load_aaa_icon("ico_aaa_tournoi_cup.png"), Vector2(126, 126))
	t_cup.position = Vector2(-10, 42)
	tournoi_wrap.add_child(t_cup)

	# Stacked title TOURNOI / RIVALS + live countdown
	var t_txt := VBoxContainer.new()
	t_txt.position = Vector2(104, 34)
	t_txt.size = Vector2(156, 122)
	t_txt.alignment = BoxContainer.ALIGNMENT_CENTER
	t_txt.add_theme_constant_override("separation", -6)
	t_txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tournoi_wrap.add_child(t_txt)

	var t_l1 := Label.new()
	t_l1.text = "TOURNOI"
	t_l1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_label_style(t_l1, 24, Color.WHITE, true, 4)
	t_txt.add_child(t_l1)

	var t_l2 := Label.new()
	t_l2.text = "RIVALS"
	t_l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_label_style(t_l2, 30, Color(1.0, 0.85, 0.14), true, 4)
	t_txt.add_child(t_l2)

	var t_spacer := Control.new()
	t_spacer.custom_minimum_size = Vector2(0, 8)
	t_txt.add_child(t_spacer)

	var t_timer_row := HBoxContainer.new()
	t_timer_row.alignment = BoxContainer.ALIGNMENT_CENTER
	t_timer_row.add_theme_constant_override("separation", 5)
	t_timer_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t_txt.add_child(t_timer_row)

	var clk_ico := _make_sized_tex(UITheme.load_aaa_icon("ico_clock.png"), Vector2(17, 17))
	t_timer_row.add_child(clk_ico)

	_home_tournoi_timer_lbl = Label.new()
	_home_tournoi_timer_lbl.text = EventsModal.format_weekly_tournament_countdown()
	UITheme.apply_label_style(_home_tournoi_timer_lbl, 13, Color(0.96, 0.96, 1.0), true, 2)
	t_timer_row.add_child(_home_tournoi_timer_lbl)

	# Bottom spanning golden PARTICIPER > button (using clean 22px vertical margin for full rounded pill silhouette!)
	var part_btn := Button.new()
	part_btn.position = Vector2(82, 168)
	part_btn.size = Vector2(178, 52)
	part_btn.add_theme_stylebox_override("normal", UITheme.make_aaa_9slice("btn_gold_norm.png", 32.0, 22.0, 10.0, 4.0, 10.0, 8.0))
	part_btn.add_theme_stylebox_override("hover", UITheme.make_aaa_9slice("btn_gold_hover.png", 32.0, 22.0, 10.0, 4.0, 10.0, 8.0))
	part_btn.add_theme_stylebox_override("pressed", UITheme.make_aaa_9slice("btn_gold_press.png", 32.0, 22.0, 10.0, 6.0, 10.0, 6.0))
	part_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	part_btn.focus_mode = Control.FOCUS_NONE
	part_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		if _events_modal != null:
			_events_modal.open_modal("tournoi")
	)
	tournoi_wrap.add_child(part_btn)

	var part_row := HBoxContainer.new()
	part_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	part_row.offset_top = 0.0
	part_row.offset_bottom = -8.0
	part_row.alignment = BoxContainer.ALIGNMENT_CENTER
	part_row.add_theme_constant_override("separation", 6)
	part_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	part_btn.add_child(part_row)

	var part_lbl := Label.new()
	part_lbl.text = "PARTICIPER"
	UITheme.apply_label_style(part_lbl, 17, UITheme.COL_NAVY_TEXT, true, 0)
	part_row.add_child(part_lbl)

	var part_chev := _make_sized_tex(UITheme.load_aaa_icon("ico_chevron_right.png"), Vector2(14, 14))
	part_chev.modulate = UITheme.COL_NAVY_TEXT
	part_row.add_child(part_chev)

	# --------------------------------------------------------------------------
	# LAYER 6: BOTTOM-CENTER PRIMARY DUAL CTAs (JOUER + REJOINDRE SALON)
	# --------------------------------------------------------------------------
	var cta_row := HBoxContainer.new()
	cta_row.anchor_left = 0.5
	cta_row.anchor_right = 0.5
	cta_row.anchor_top = 1.0
	cta_row.anchor_bottom = 1.0
	cta_row.offset_left = -345.0
	cta_row.offset_right = 345.0
	cta_row.offset_top = -178.0
	cta_row.offset_bottom = -82.0
	cta_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cta_row.add_theme_constant_override("separation", 18)
	root.add_child(cta_row)

	# Primary Gold CTA: JOUER ("Lance une partie épique !")
	_home_play_btn = Button.new()
	_home_play_btn.custom_minimum_size = Vector2(368, 94)
	UITheme.style_aaa_gold_cta(_home_play_btn, 18.0, 6.0, 18.0, 14.0)
	_home_play_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_open_play_mode_modal()
	)
	cta_row.add_child(_home_play_btn)

	var play_h := HBoxContainer.new()
	play_h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	play_h.offset_left = 18.0
	play_h.offset_right = -18.0
	play_h.offset_top = 2.0
	play_h.offset_bottom = -16.0
	play_h.alignment = BoxContainer.ALIGNMENT_CENTER
	play_h.add_theme_constant_override("separation", 14)
	play_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_home_play_btn.add_child(play_h)

	var play_ico := _make_sized_tex(UITheme.load_aaa_icon("ico_aaa_crossed_swords.png"), Vector2(64, 64))
	play_ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	play_h.add_child(play_ico)

	var play_v := VBoxContainer.new()
	play_v.alignment = BoxContainer.ALIGNMENT_CENTER
	play_v.add_theme_constant_override("separation", -8)
	play_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	play_h.add_child(play_v)

	var play_t := Label.new()
	play_t.text = "JOUER"
	play_t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_label_style(play_t, 34, Color(0.08, 0.03, 0.18), true, 0)
	play_v.add_child(play_t)

	var play_s := Label.new()
	play_s.text = "Lance une partie épique !"
	play_s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_label_style(play_s, 13, Color(0.18, 0.08, 0.24), false, 0)
	play_v.add_child(play_s)

	# Secondary Violet CTA: REJOINDRE SALON ("Joue avec tes amis" + chevron)
	_home_join_btn = Button.new()
	_home_join_btn.custom_minimum_size = Vector2(292, 86)
	_home_join_btn.size_flags_vertical = Control.SIZE_SHRINK_END
	UITheme.style_aaa_purple_cta(_home_join_btn, 16.0, 6.0, 14.0, 12.0)
	_home_join_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_join_code_edit.text = ""
		_join_err_panel.visible = false
		_switch_view(ScreenView.JOIN_SALON)
	)
	cta_row.add_child(_home_join_btn)

	var join_h := HBoxContainer.new()
	join_h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	join_h.offset_left = 18.0
	join_h.offset_right = -16.0
	join_h.offset_top = 2.0
	join_h.offset_bottom = -16.0
	join_h.alignment = BoxContainer.ALIGNMENT_CENTER
	join_h.add_theme_constant_override("separation", 10)
	join_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_home_join_btn.add_child(join_h)

	var join_ico := _make_sized_tex(UITheme.load_aaa_icon("ico_group_players.png"), Vector2(46, 46))
	join_ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	join_h.add_child(join_ico)

	var join_v := VBoxContainer.new()
	join_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	join_v.alignment = BoxContainer.ALIGNMENT_CENTER
	join_v.add_theme_constant_override("separation", -4)
	join_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	join_h.add_child(join_v)

	var join_t := Label.new()
	join_t.text = "REJOINDRE\nSALON"
	join_t.add_theme_constant_override("line_spacing", -6)
	UITheme.apply_label_style(join_t, 17, Color.WHITE, true, 3)
	join_v.add_child(join_t)

	var join_s := Label.new()
	join_s.text = "Joue avec tes amis"
	UITheme.apply_label_style(join_s, 11, Color(0.88, 0.82, 1.0), false, 1)
	join_v.add_child(join_s)

	var join_chev := _make_sized_tex(UITheme.load_aaa_icon("ico_chevron_right.png"), Vector2(18, 18))
	join_chev.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	join_h.add_child(join_chev)

	# --------------------------------------------------------------------------
	# LAYER 7: BOTTOM 5-TAB AAA NAVIGATION DOCK
	# --------------------------------------------------------------------------
	var dock_bg := ColorRect.new()
	dock_bg.anchor_left = 0.0
	dock_bg.anchor_right = 1.0
	dock_bg.anchor_top = 1.0
	dock_bg.anchor_bottom = 1.0
	dock_bg.offset_top = -72.0
	dock_bg.offset_bottom = 0.0
	dock_bg.color = Color(0.05, 0.02, 0.16, 0.86)
	dock_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dock_bg)

	var tab_bar := HBoxContainer.new()
	tab_bar.anchor_left = 0.0
	tab_bar.anchor_right = 1.0
	tab_bar.anchor_top = 1.0
	tab_bar.anchor_bottom = 1.0
	tab_bar.offset_left = 8.0
	tab_bar.offset_right = -8.0
	tab_bar.offset_top = -70.0
	tab_bar.offset_bottom = -2.0
	tab_bar.add_theme_constant_override("separation", 5)
	root.add_child(tab_bar)

	var dock_specs := [
		["accueil", "ACCUEIL", "nav_home.png", true, false],
		["solo", "JEU SOLO", "nav_solo.png", false, false],
		["collection", "COLLECTION", "nav_collection.png", false, false],
		["custom", "PERSONNALISATION", "nav_custom.png", false, false],
		["shop", "BOUTIQUE", "nav_shop.png", false, true],
	]
	_home_tab_btns.clear()
	for spec in dock_specs:
		var t_id: String = str(spec[0])
		var t_lbl: String = str(spec[1])
		var t_ico_name: String = str(spec[2])
		var is_act: bool = bool(spec[3])
		var show_new: bool = bool(spec[4])

		var tab_holder := Control.new()
		tab_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tab_bar.add_child(tab_holder)

		var tb := Button.new()
		tb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		UITheme.style_aaa_dock_tab(tb, is_act)
		var captured_id := t_id
		tb.pressed.connect(func(): _on_home_dock_tab(captured_id))
		tab_holder.add_child(tb)

		var tv := VBoxContainer.new()
		tv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		tv.add_theme_constant_override("separation", 2)
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tb.add_child(tv)

		var ti := TextureRect.new()
		ti.texture = UITheme.load_aaa_icon(t_ico_name)
		ti.custom_minimum_size = Vector2(30, 30)
		ti.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ti.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ti.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ti.modulate = Color(1.0, 0.85, 0.16) if is_act else Color.WHITE
		ti.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(ti)

		var tl := Label.new()
		tl.text = t_lbl
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UITheme.apply_label_style(tl, 13, Color(1.0, 0.88, 0.22) if is_act else Color(0.95, 0.96, 1.0), true, 2)
		tv.add_child(tl)

		if show_new:
			var new_p := PanelContainer.new()
			new_p.anchor_left = 1.0
			new_p.anchor_right = 1.0
			new_p.anchor_top = 0.0
			new_p.anchor_bottom = 0.0
			new_p.offset_left = -82.0
			new_p.offset_right = -10.0
			new_p.offset_top = -10.0
			new_p.offset_bottom = 14.0
			new_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var np_sb := StyleBoxFlat.new()
			np_sb.bg_color = Color(0.95, 0.14, 0.24, 1.0)
			np_sb.border_color = Color(1.0, 0.72, 0.76, 0.90)
			np_sb.set_border_width_all(1)
			np_sb.set_corner_radius_all(11)
			np_sb.shadow_color = Color(0.05, 0.0, 0.10, 0.65)
			np_sb.shadow_size = 4
			new_p.add_theme_stylebox_override("panel", np_sb)
			tab_holder.add_child(new_p)

			var new_l := Label.new()
			new_l.text = "Nouveau"
			new_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			new_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			UITheme.apply_label_style(new_l, 11, Color.WHITE, true, 1)
			new_p.add_child(new_l)

		_home_tab_btns[t_id] = tb

	return root

func _on_home_dock_tab(tab_id: String) -> void:
	AudioManager.play_sfx("click")
	match tab_id:
		"accueil":
			if _play_mode_modal != null:
				_play_mode_modal.visible = false
			if _home_hero_preview != null:
				_home_hero_preview.play_equip_reaction("happy")
			_show_toast("Accueil MAWA RIVALS — Prêt pour l'arène !")
		"solo":
			_open_play_mode_modal()
		"collection":
			_switch_view(ScreenView.COLLECTION)
		"custom":
			_switch_view(ScreenView.PROFIL)
		"shop":
			if _shop_modal != null:
				_shop_modal.open_modal()

func _make_home_currency_pill(icon_tex: Texture2D, initial_txt: String, width_px: int, on_press: Callable) -> Dictionary:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(width_px, 46)
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var btn := Button.new()
	btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	btn.add_theme_stylebox_override("normal", UITheme.make_aaa_9slice("pill_currency.png", 24.0, 18.0, 10.0, 4.0, 8.0, 4.0))
	btn.add_theme_stylebox_override("hover", UITheme.make_aaa_9slice("card_side_hover.png", 24.0, 18.0, 10.0, 4.0, 8.0, 4.0))
	btn.add_theme_stylebox_override("pressed", UITheme.make_aaa_9slice("pill_currency.png", 24.0, 18.0, 10.0, 5.0, 8.0, 3.0))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.focus_mode = Control.FOCUS_NONE
	btn.pressed.connect(on_press)
	holder.add_child(btn)

	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 10.0
	h.offset_right = -7.0
	h.offset_top = 4.0
	h.offset_bottom = -6.0
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 6)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(h)

	var ic := TextureRect.new()
	ic.texture = icon_tex
	ic.custom_minimum_size = Vector2(26, 26)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(ic)

	var lbl := Label.new()
	lbl.text = initial_txt
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_label_style(lbl, 14, Color.WHITE, true, 2)
	h.add_child(lbl)

	var plus_p := PanelContainer.new()
	plus_p.custom_minimum_size = Vector2(26, 26)
	plus_p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plus_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.56, 0.24, 0.96, 1.0)
	psb.border_color = Color(0.84, 0.66, 1.0, 0.95)
	psb.set_border_width_all(2)
	psb.set_corner_radius_all(13)
	plus_p.add_theme_stylebox_override("panel", psb)
	h.add_child(plus_p)

	var plus_l := Label.new()
	plus_l.text = "+"
	plus_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plus_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.apply_label_style(plus_l, 16, Color.WHITE, true, 1)
	plus_p.add_child(plus_l)

	return {"root": holder, "label": lbl}

func _make_aaa_circle_icon_btn(icon_file: String, diameter: int, on_press: Callable) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(diameter, diameter)
	btn.size = Vector2(diameter, diameter)
	var sb_n := StyleBoxFlat.new()
	sb_n.bg_color = Color(0.14, 0.08, 0.42, 0.94)
	sb_n.border_color = Color(0.62, 0.50, 0.96, 0.92)
	sb_n.set_border_width_all(2)
	sb_n.set_corner_radius_all(diameter / 2)
	sb_n.shadow_color = Color(0.03, 0.01, 0.14, 0.65)
	sb_n.shadow_size = 5
	sb_n.shadow_offset = Vector2(0, 3)
	var sb_h := sb_n.duplicate()
	sb_h.bg_color = Color(0.26, 0.15, 0.64, 0.98)
	sb_h.border_color = UITheme.COL_BORDER_GOLD
	btn.add_theme_stylebox_override("normal", sb_n)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_n)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.focus_mode = Control.FOCUS_NONE
	btn.pressed.connect(on_press)

	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(c)

	var ic := TextureRect.new()
	ic.texture = UITheme.load_aaa_icon(icon_file)
	var isz := int(roundf(float(diameter) * 0.54))
	ic.custom_minimum_size = Vector2(isz, isz)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(ic)
	return btn

func _make_red_count_badge() -> PanelContainer:
	var p := PanelContainer.new()
	p.size = Vector2(22, 22)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.96, 0.14, 0.24, 1.0)
	sb.border_color = Color(1.0, 0.88, 0.90, 0.95)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(11)
	sb.shadow_color = Color(0.05, 0.0, 0.10, 0.60)
	sb.shadow_size = 3
	p.add_theme_stylebox_override("panel", sb)

	var l := Label.new()
	l.text = "3"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UITheme.apply_label_style(l, 11, Color.WHITE, true, 0)
	p.add_child(l)
	return p

func _make_sized_tex(tex: Texture2D, sz: Vector2) -> TextureRect:
	var tr := TextureRect.new()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.custom_minimum_size = sz
	tr.size = sz
	tr.texture = tex
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr

func _make_home_side_card(title: String, subtitle: String, icon_file: String, gold_accent: bool, on_press: Callable) -> Control:
	var wrap := Control.new()
	wrap.custom_minimum_size = Vector2(286, 86)

	var btn := Button.new()
	btn.position = Vector2(16, 5)
	btn.size = Vector2(268, 76)
	UITheme.style_aaa_side_card(btn, gold_accent)
	btn.pressed.connect(on_press)
	wrap.add_child(btn)

	# Large glossy 3D pop-out icon extending crisply past the left edge of the card!
	var ico := _make_sized_tex(UITheme.load_aaa_icon(icon_file), Vector2(78, 78))
	ico.position = Vector2(0, 2)
	wrap.add_child(ico)

	var txt_v := VBoxContainer.new()
	txt_v.position = Vector2(86, 8)
	txt_v.size = Vector2(162, 62)
	txt_v.alignment = BoxContainer.ALIGNMENT_CENTER
	txt_v.add_theme_constant_override("separation", -4)
	txt_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(txt_v)

	var tl := Label.new()
	tl.text = title
	UITheme.apply_label_style(tl, 19, Color.WHITE, true, 3)
	txt_v.add_child(tl)

	var sl := Label.new()
	sl.text = subtitle
	UITheme.apply_label_style(sl, 12, Color(0.90, 0.86, 1.0), false, 2)
	txt_v.add_child(sl)

	var chev := _make_sized_tex(UITheme.load_aaa_icon("ico_chevron_right.png"), Vector2(18, 18))
	chev.position = Vector2(254, 33)
	chev.modulate = Color(0.86, 0.80, 1.0, 0.92)
	wrap.add_child(chev)

	return wrap

func _refresh_home() -> void:
	var ch := GameState.get_character(int(GameState.player_profile.get("avatar_index", 0)))
	var eq_cos := GameState.get_equipped_cosmetics()
	if _home_avatar_preview != null:
		_home_avatar_preview.set_preview_character(str(ch["char_id"]), eq_cos, false, false)
		_home_avatar_preview.set_portrait_mode()
	if _home_hero_preview != null:
		_home_hero_preview.set_preview_character(str(ch["char_id"]), eq_cos, false, true)
		_home_hero_preview.set_home_hero_mode()

	_home_pseudo_lbl.text = GameState.get_player_pseudo()
	var m_info := GameState.get_hero_mastery_info(str(ch["char_id"]))
	var xp_d := GameState.get_level_xp_progress()
	_home_level_lbl.text = "Niv. %d • %s" % [int(xp_d["level"]), str(m_info["name"])]
	if _home_xp_bar != null:
		_home_xp_bar.max_value = float(maxi(1, int(xp_d["needed"])))
		_home_xp_bar.value = float(int(xp_d["current"]))
	if _home_xp_lbl != null:
		_home_xp_lbl.text = "%d / %d XP" % [int(xp_d["current"]), int(xp_d["needed"])]

	if _home_account_dot != null:
		var is_reg := (SupabaseClient != null and SupabaseClient.is_registered_account and SupabaseClient.has_valid_session())
		_home_account_dot.visible = is_reg

	var snap := GameState.get_league_season_snapshot()
	if _home_league_lbl != null:
		_home_league_lbl.text = "%s %s • C%d/10 (%d/%d)" % [
			str(snap["icon"]), str(snap["display_name"]),
			int(snap["races_played"]), int(snap["points"]), int(snap["promote_pts"])
		]
	if _home_coins_lbl != null:
		_home_coins_lbl.text = UITheme.format_number_spaced(GameState.get_mawa_coins())

	var unread := GameState.get_unread_notification_count()
	if _home_notif_pill != null:
		_home_notif_pill.visible = unread > 0
	if _home_notif_badge != null:
		_home_notif_badge.text = str(unread)

	var claimable := GameState.get_claimable_missions_count()
	if _home_missions_badge_pill != null:
		_home_missions_badge_pill.visible = claimable > 0
	if _home_missions_badge != null:
		_home_missions_badge.text = str(claimable)

	if _home_reward_dot != null:
		var st_rew := ProgressionSecurity.get_daily_streak_status(GameState.player_profile)
		_home_reward_dot.visible = GameState.is_daily_spin_available() or not bool(st_rew["claimed_today"])

	if _home_tournoi_timer_lbl != null:
		_home_tournoi_timer_lbl.text = EventsModal.format_weekly_tournament_countdown()

# ==============================================================================
# 2. CREATE SALON SCREEN (CRÉER UN SALON)
# ==============================================================================

func _build_create_salon_view() -> Control:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.visible = false

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 10)
	root.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	margin.add_child(vbox)

	vbox.add_child(_make_subscreen_topbar(func(): _switch_view(ScreenView.HOME)))
	vbox.add_child(UITheme.make_banner_header("CRÉER UN", "SALON", 26))

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 16)
	vbox.add_child(cols)

	# --- LEFT COLUMN: CODE DE SALON + TON PION ---
	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 12)
	cols.add_child(left_col)

	var code_card := PanelContainer.new()
	code_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		UITheme.COL_PANEL_BG, UITheme.COL_CYAN_TOP, 22, 3, 16, 12, 10
	))
	left_col.add_child(code_card)

	var cv := VBoxContainer.new()
	cv.alignment = BoxContainer.ALIGNMENT_CENTER
	cv.add_theme_constant_override("separation", 8)
	code_card.add_child(cv)

	var net_hdr := Label.new()
	net_hdr.text = "MODE D'HÉBERGEMENT DU SALON"
	net_hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_label_style(net_hdr, 16, Color(1.0, 0.90, 0.30), true, 3)
	cv.add_child(net_hdr)

	var net_row := HBoxContainer.new()
	net_row.alignment = BoxContainer.ALIGNMENT_CENTER
	net_row.add_theme_constant_override("separation", 8)
	cv.add_child(net_row)

	_salon_net_btns.clear()
	for nspec in [
		["supabase", "🌐 En Ligne"],
		["lan", "📡 Wi-Fi / LAN"],
		["local", "🤖 Local"],
	]:
		var nb := Button.new()
		nb.text = str(nspec[1])
		nb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nb.custom_minimum_size = Vector2(0, 44)
		var nk: String = str(nspec[0])
		nb.pressed.connect(func():
			AudioManager.play_sfx("click")
			_salon_net_mode = nk
			_refresh_create_salon()
		)
		net_row.add_child(nb)
		_salon_net_btns[nk] = nb

	_salon_net_status_lbl = Label.new()
	_salon_net_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_salon_net_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_label_style(_salon_net_status_lbl, 13, Color(0.76, 0.96, 1.0), false, 2)
	cv.add_child(_salon_net_status_lbl)

	var code_row := HBoxContainer.new()
	code_row.alignment = BoxContainer.ALIGNMENT_CENTER
	code_row.add_theme_constant_override("separation", 10)
	cv.add_child(code_row)

	_salon_code_lbl = Label.new()
	_salon_code_lbl.text = "Code : AUTO"
	UITheme.apply_label_style(_salon_code_lbl, 18, Color(1.0, 0.92, 0.42), true, 3)
	code_row.add_child(_salon_code_lbl)

	_salon_account_btn = Button.new()
	_salon_account_btn.text = "👤 MON COMPTE"
	_salon_account_btn.custom_minimum_size = Vector2(168, 40)
	UITheme.style_cyan_button(_salon_account_btn, 14, 16)
	_salon_account_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		if _account_modal != null:
			_account_modal.open_modal("signup")
	)
	code_row.add_child(_salon_account_btn)

	# Ton Pion card
	var pion_card := PanelContainer.new()
	pion_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pion_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		UITheme.COL_PANEL_BG, UITheme.COL_BORDER_PURPLE, 22, 3, 18, 12, 10
	))
	left_col.add_child(pion_card)

	var pv := VBoxContainer.new()
	pv.alignment = BoxContainer.ALIGNMENT_CENTER
	pv.add_theme_constant_override("separation", 10)
	pion_card.add_child(pv)

	var pion_hdr := Label.new()
	pion_hdr.text = "TON PION (16 PERSONNAGES)"
	UITheme.apply_label_style(pion_hdr, 20, Color(1.0, 0.88, 0.24), true, 4)
	pv.add_child(pion_hdr)

	var pion_scroll := ScrollContainer.new()
	pion_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pion_scroll.custom_minimum_size = Vector2(0, 170)
	pion_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pv.add_child(pion_scroll)

	var pion_grid := GridContainer.new()
	pion_grid.columns = 4
	pion_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pion_grid.add_theme_constant_override("h_separation", 8)
	pion_grid.add_theme_constant_override("v_separation", 8)
	pion_scroll.add_child(pion_grid)

	_salon_pion_cards.clear()
	_salon_pion_checks.clear()
	_salon_pion_texs.clear()
	for i in range(GameState.CHARACTERS.size()):
		var ch := GameState.CHARACTERS[i]
		var pb := Button.new()
		pb.custom_minimum_size = Vector2(92, 92)
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.focus_mode = Control.FOCUS_NONE
		pb.tooltip_text = "%s — %s" % [str(ch["name"]), str(ch["style_label"])]

		var iv := VBoxContainer.new()
		iv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		iv.alignment = BoxContainer.ALIGNMENT_CENTER
		iv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		iv.add_theme_constant_override("separation", 2)
		pb.add_child(iv)

		var av := TextureRect.new()
		var cached_3d := PortraitCache3D.get_cached_portrait(str(ch["char_id"]))
		if cached_3d != null:
			av.texture = cached_3d
		elif ResourceLoader.exists(ch["avatar"]):
			av.texture = load(ch["avatar"])
		av.custom_minimum_size = Vector2(58, 58)
		av.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		av.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		av.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		av.mouse_filter = Control.MOUSE_FILTER_IGNORE
		iv.add_child(av)
		_salon_pion_texs.append(av)

		var nl := Label.new()
		nl.text = str(ch["name"])
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.clip_text = true
		nl.custom_minimum_size = Vector2(82, 0)
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UITheme.apply_label_style(nl, 11, Color.WHITE, true, 2)
		iv.add_child(nl)

		var chk := Label.new()
		chk.text = "✓"
		chk.position = Vector2(6, 2)
		UITheme.apply_label_style(chk, 18, Color(1.0, 0.90, 0.22), true, 4)
		chk.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pb.add_child(chk)
		_salon_pion_checks.append(chk)

		var idx_copy := i
		pb.pressed.connect(func():
			AudioManager.play_sfx("click")
			GameState.set_slot0_character(idx_copy)
			GameState.save_player_profile()
			_refresh_all_views()
		)
		pion_grid.add_child(pb)
		_salon_pion_cards.append(pb)

	# --- RIGHT COLUMN: PARAMÈTRES DE PARTIE ---
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 12)
	cols.add_child(right_col)

	var params_card := PanelContainer.new()
	params_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	params_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		UITheme.COL_PANEL_BG, UITheme.COL_BORDER_PURPLE, 22, 3, 16, 10, 10
	))
	right_col.add_child(params_card)

	var params_scroll := ScrollContainer.new()
	params_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	params_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	params_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	params_card.add_child(params_scroll)

	var pmv := VBoxContainer.new()
	pmv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pmv.add_theme_constant_override("separation", 6)
	params_scroll.add_child(pmv)

	var pm_hdr := Label.new()
	pm_hdr.text = "PARAMÈTRES DE PARTIE"
	UITheme.apply_label_style(pm_hdr, 19, Color(1.0, 0.88, 0.24), true, 4)
	pmv.add_child(pm_hdr)

	var fm_row := HBoxContainer.new()
	fm_row.add_theme_constant_override("separation", 6)
	pmv.add_child(fm_row)
	_salon_mode_btns.clear()
	for fspec in [["ffa", "⚔ Solo (FFA)"], ["2v2_cross", "🤝 2v2 Croisé"], ["2v2_camp", "🚩 2v2 Même Camp"]]:
		var fk: String = str(fspec[0])
		var fb := Button.new()
		fb.text = str(fspec[1])
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fb.custom_minimum_size = Vector2(0, 42)
		fb.pressed.connect(func():
			AudioManager.play_sfx("click")
			GameState.set_team_mode(fk)
			_refresh_create_salon()
			_refresh_waiting_lobby()
		)
		fm_row.add_child(fb)
		_salon_mode_btns[fk] = fb

	var j_lbl := Label.new()
	j_lbl.text = "Nombre de joueurs (2 à 4)"
	UITheme.apply_label_style(j_lbl, 13, Color(0.90, 0.92, 1.0), false, 2)
	pmv.add_child(j_lbl)

	var j_row := HBoxContainer.new()
	j_row.add_theme_constant_override("separation", 8)
	pmv.add_child(j_row)
	for n in [2, 3, 4]:
		var n_val: int = int(n)
		var b := Button.new()
		b.text = "%d joueurs" % n_val
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 44)
		b.pressed.connect(func():
			AudioManager.play_sfx("click")
			GameState.player_count = n_val
			if n_val < 4:
				GameState.set_team_mode("ffa")
			_refresh_create_salon()
			_refresh_waiting_lobby()
		)
		j_row.add_child(b)
		_salon_player_btns[n_val] = b

	var w_lbl := Label.new()
	w_lbl.text = "Murs de départ"
	UITheme.apply_label_style(w_lbl, 13, Color(0.90, 0.92, 1.0), false, 2)
	pmv.add_child(w_lbl)

	var w_row := HBoxContainer.new()
	w_row.add_theme_constant_override("separation", 8)
	pmv.add_child(w_row)
	for w in [5, 7, 10]:
		var w_val: int = int(w)
		var b := Button.new()
		b.text = "%d murs" % w_val
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 44)
		b.pressed.connect(func():
			AudioManager.play_sfx("click")
			GameState.salon_walls_override = w_val
			_refresh_create_salon()
		)
		w_row.add_child(b)
		_salon_wall_btns[w_val] = b

	var t_lbl := Label.new()
	t_lbl.text = "Temps par tour"
	UITheme.apply_label_style(t_lbl, 13, Color(0.90, 0.92, 1.0), false, 2)
	pmv.add_child(t_lbl)

	var t_row := HBoxContainer.new()
	t_row.add_theme_constant_override("separation", 8)
	pmv.add_child(t_row)
	for sec in [8, 12, 15, 20]:
		var sec_val: int = int(sec)
		var b := Button.new()
		b.text = "%ds" % sec_val
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 44)
		b.pressed.connect(func():
			AudioManager.play_sfx("click")
			GameState.salon_turn_duration = float(sec_val)
			_refresh_create_salon()
		)
		t_row.add_child(b)
		_salon_time_btns[sec_val] = b

	var pow_row := HBoxContainer.new()
	pow_row.add_theme_constant_override("separation", 10)
	pmv.add_child(pow_row)

	var pow_lbl := Label.new()
	pow_lbl.text = "Pouvoirs & pièges"
	pow_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_label_style(pow_lbl, 14, Color.WHITE, true, 3)
	pow_row.add_child(pow_lbl)

	_salon_powers_btn = Button.new()
	_salon_powers_btn.text = "Activés"
	_salon_powers_btn.custom_minimum_size = Vector2(142, 44)
	_salon_powers_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		GameState.powers_enabled = not GameState.powers_enabled
		_refresh_create_salon()
	)
	pow_row.add_child(_salon_powers_btn)

	var role_row := HBoxContainer.new()
	role_row.add_theme_constant_override("separation", 10)
	pmv.add_child(role_row)

	var role_lbl := Label.new()
	role_lbl.text = "Ton rôle (J1)"
	role_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_label_style(role_lbl, 14, Color.WHITE, true, 3)
	role_row.add_child(role_lbl)

	_salon_role_btn = Button.new()
	_salon_role_btn.text = "Humain"
	_salon_role_btn.custom_minimum_size = Vector2(142, 44)
	_salon_role_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		var currently_bot := bool(GameState.slot_configs[0].get("is_bot", false))
		GameState.set_all_bots_mode(not currently_bot)
		_refresh_create_salon()
		_refresh_waiting_lobby()
	)
	role_row.add_child(_salon_role_btn)

	# --- ARENA SELECTOR (Aléatoire + 6 named arenas in a clean 3x2 grid) ---
	var arena_hdr_row := HBoxContainer.new()
	arena_hdr_row.add_theme_constant_override("separation", 8)
	pmv.add_child(arena_hdr_row)

	var arena_lbl := Label.new()
	arena_lbl.text = "Arène de combat (%d mondes)" % ArenaCatalog.get_all_arenas().size()
	arena_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_label_style(arena_lbl, 14, Color(1.0, 0.90, 0.36), true, 3)
	arena_hdr_row.add_child(arena_lbl)

	_salon_arena_btns.clear()
	var rand_arena_btn := Button.new()
	rand_arena_btn.text = "🎲 Auto (40)"
	rand_arena_btn.custom_minimum_size = Vector2(150, 44)
	rand_arena_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		GameState.set_selected_arena(ArenaCatalog.RANDOM_ID)
		_refresh_create_salon()
		_refresh_waiting_lobby()
	)
	arena_hdr_row.add_child(rand_arena_btn)
	_salon_arena_btns[ArenaCatalog.RANDOM_ID] = rand_arena_btn

	var arena_scroll := ScrollContainer.new()
	arena_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	arena_scroll.custom_minimum_size = Vector2(0, 158)
	arena_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pmv.add_child(arena_scroll)

	var arena_grid := GridContainer.new()
	arena_grid.columns = 5
	arena_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	arena_grid.add_theme_constant_override("h_separation", 6)
	arena_grid.add_theme_constant_override("v_separation", 6)
	arena_scroll.add_child(arena_grid)

	for arena in ArenaCatalog.get_all_arenas():
		var aid: String = str(arena["id"])
		var ab := Button.new()
		ab.text = "%s %s" % [str(arena["badge"]), str(arena["short_name"])]
		ab.tooltip_text = "%s — %s" % [str(arena["name"]), str(arena["tagline"])]
		ab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ab.custom_minimum_size = Vector2(0, 42)
		ab.clip_text = true
		ab.pressed.connect(func():
			AudioManager.play_sfx("click")
			GameState.set_selected_arena(aid)
			_refresh_create_salon()
			_refresh_waiting_lobby()
		)
		arena_grid.add_child(ab)
		_salon_arena_btns[aid] = ab

	# Bottom actions row -> Enters WAITING_LOBBY!
	var bot_row := HBoxContainer.new()
	bot_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bot_row.add_theme_constant_override("separation", 18)
	vbox.add_child(bot_row)

	var back_btn := Button.new()
	back_btn.text = "← RETOUR"
	back_btn.custom_minimum_size = Vector2(200, 50)
	UITheme.style_purple_button(back_btn, 20, 24)
	back_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_switch_view(ScreenView.HOME)
	)
	bot_row.add_child(back_btn)

	_salon_create_btn = Button.new()
	_salon_create_btn.text = "+ OUVRIR LE SALON"
	_salon_create_btn.custom_minimum_size = Vector2(360, 52)
	UITheme.style_gold_button(_salon_create_btn, 22, 26)
	_salon_create_btn.pressed.connect(_on_create_salon_pressed)
	bot_row.add_child(_salon_create_btn)

	return root

func _on_create_salon_pressed() -> void:
	if _lobby_busy:
		return
	AudioManager.play_sfx("gift")
	GameState.game_mode = "salon"
	GameState.clear_ranked_overrides()
	GameState.sync_profile_to_slot0()
	_lobby_return_view = ScreenView.CREATE_SALON

	var settings_dict := {
		"player_count": GameState.player_count,
		"arena_id": GameState.selected_arena_id,
		"walls_override": GameState.salon_walls_override,
		"turn_duration": GameState.salon_turn_duration,
		"team_mode": GameState.team_mode if GameState.player_count >= 4 else "ffa",
		"team_mode_2v2": GameState.team_mode_2v2 and GameState.player_count >= 4,
		"powers_enabled": GameState.powers_enabled,
		"arena_modifiers_enabled": GameState.arena_modifiers_enabled,
		"game_mode": "salon",
	}

	if _salon_net_mode == "supabase":
		if not SupabaseClient.is_configured():
			_show_toast("Les serveurs en ligne sont momentanément indisponibles. Utilise Wi-Fi / LAN ou Local !")
			return
		_lobby_busy = true
		_salon_create_btn.disabled = true
		_salon_create_btn.text = "⏳ CRÉATION EN LIGNE..."
		var res := await OnlineMultiplayer.create_supabase_room(settings_dict)
		_lobby_busy = false
		_salon_create_btn.disabled = false
		_refresh_create_salon()
		if not bool(res.get("ok", false)):
			_show_toast("⚠ " + str(res.get("error", "Erreur création salon.")))
			return
		_reset_lobby_chat()
		_switch_view(ScreenView.WAITING_LOBBY)
		_show_toast("🌐 Salon en ligne %s créé !" % str(res["code"]))
	elif _salon_net_mode == "lan":
		var res := OnlineMultiplayer.create_lan_room(settings_dict)
		if not bool(res.get("ok", false)):
			_show_toast("⚠ " + str(res.get("error", "Erreur LAN.")))
			return
		_reset_lobby_chat()
		_switch_view(ScreenView.WAITING_LOBBY)
		_show_toast("📡 Salon LAN %s ouvert (%s:%d) !" % [str(res["code"]), str(res["ip"]), int(res["port"])])
	else:
		OnlineMultiplayer.leave_room("", false)
		GameState.generate_room_code()
		_lobby_host_ready = true
		_lobby_rivals_ready = [true, true, true]
		_reset_lobby_chat()
		_switch_view(ScreenView.WAITING_LOBBY)

func _compact_btn_padding(btn: Button, pad_h: int = 10, pad_v: int = 4) -> void:
	for state_name in ["normal", "hover", "pressed", "disabled"]:
		var sb := btn.get_theme_stylebox(state_name)
		if sb is StyleBoxFlat:
			var flat: StyleBoxFlat = sb as StyleBoxFlat
			flat.content_margin_left = pad_h
			flat.content_margin_right = pad_h
			flat.content_margin_top = pad_v
			flat.content_margin_bottom = pad_v

func _apply_unified_3d_salon_portraits() -> void:
	for i in range(mini(_salon_pion_texs.size(), GameState.CHARACTERS.size())):
		var cid := str(GameState.CHARACTERS[i]["char_id"])
		var tex := PortraitCache3D.get_cached_portrait(cid)
		if tex != null and is_instance_valid(_salon_pion_texs[i]):
			_salon_pion_texs[i].texture = tex

func _refresh_create_salon() -> void:
	for nk in _salon_net_btns:
		var nb: Button = _salon_net_btns[nk]
		if str(nk) == _salon_net_mode:
			if str(nk) == "supabase":
				UITheme.style_cyan_button(nb, 14, 14)
			elif str(nk) == "lan":
				UITheme.style_green_button(nb, 14, 14)
			else:
				UITheme.style_gold_button(nb, 14, 14)
		else:
			UITheme.style_button(nb, Color(0.18, 0.11, 0.42), Color(0.45, 0.32, 0.82), 14, 14)
		_compact_btn_padding(nb, 8, 4)

	if _salon_net_status_lbl != null:
		if _salon_net_mode == "supabase":
			if SupabaseClient.is_configured():
				_salon_net_status_lbl.text = "✓ Serveurs MAWA en ligne prêts — Code & QR Code valables partout sur Internet !"
				UITheme.apply_label_style(_salon_net_status_lbl, 13, Color(0.55, 1.0, 0.72), false, 2)
			else:
				_salon_net_status_lbl.text = "⚠ Serveurs en ligne momentanément indisponibles — modes Wi-Fi / LAN et Local prêts."
				UITheme.apply_label_style(_salon_net_status_lbl, 13, Color(1.0, 0.84, 0.44), false, 2)
		elif _salon_net_mode == "lan":
			var lan_ip := LanRelayTransport.detect_lan_ipv4()
			_salon_net_status_lbl.text = "📡 Hébergement direct WebSocket sur %s (Wi-Fi local ou 2 fenêtres PC) + QR Code scannable !" % lan_ip
			UITheme.apply_label_style(_salon_net_status_lbl, 13, Color(0.62, 0.96, 1.0), false, 2)
		else:
			_salon_net_status_lbl.text = "🤖 Salon local hors-ligne sur cet appareil (joueurs locaux + Bots IA)."
			UITheme.apply_label_style(_salon_net_status_lbl, 13, Color(0.88, 0.86, 1.0), false, 2)

	if _salon_code_lbl != null:
		if _salon_net_mode == "supabase":
			var is_reg := (SupabaseClient != null and SupabaseClient.is_registered_account and SupabaseClient.has_valid_session())
			_salon_code_lbl.text = ("✓ " + GameState.get_player_pseudo()) if is_reg else "🌐 Mode En Ligne"
		elif _salon_net_mode == "lan":
			_salon_code_lbl.text = "📡 IP : %s" % LanRelayTransport.detect_lan_ipv4()
		else:
			_salon_code_lbl.text = "🤖 Mode Local"
	if _salon_account_btn != null:
		_salon_account_btn.visible = (_salon_net_mode == "supabase")
		var is_reg2 := (SupabaseClient != null and SupabaseClient.is_registered_account and SupabaseClient.has_valid_session())
		_salon_account_btn.text = "✓ MON COMPTE" if is_reg2 else "👤 CRÉER COMPTE"
	if _salon_create_btn != null and not _lobby_busy:
		if _salon_net_mode == "supabase":
			_salon_create_btn.text = "🌐 HÉBERGER UN SALON EN LIGNE"
		elif _salon_net_mode == "lan":
			_salon_create_btn.text = "📡 HÉBERGER UN SALON WI-FI / LAN"
		else:
			_salon_create_btn.text = "🤖 OUVRIR LE SALON LOCAL"
	for fk in _salon_mode_btns:
		var fb: Button = _salon_mode_btns[fk]
		var sel_f := (str(fk) == GameState.team_mode)
		if sel_f:
			if str(fk) == "2v2_camp":
				UITheme.style_gold_button(fb, 13, 14)
			elif str(fk) == "2v2_cross":
				UITheme.style_green_button(fb, 13, 14)
			else:
				UITheme.style_cyan_button(fb, 13, 14)
		else:
			UITheme.style_button(fb, Color(0.18, 0.11, 0.42), Color(0.45, 0.32, 0.82), 14, 13)
		_compact_btn_padding(fb, 6, 4)

	for n in _salon_player_btns:
		var b: Button = _salon_player_btns[n]
		if n == GameState.player_count:
			UITheme.style_cyan_button(b, 14, 14)
		else:
			UITheme.style_button(b, Color(0.18, 0.11, 0.42), Color(0.45, 0.32, 0.82), 14, 14)
		_compact_btn_padding(b, 10, 4)

	var eff_walls := GameState.salon_walls_override if GameState.salon_walls_override > 0 else GameState.get_starting_walls_per_player()
	for w in _salon_wall_btns:
		var b: Button = _salon_wall_btns[w]
		if w == eff_walls:
			UITheme.style_cyan_button(b, 14, 14)
		else:
			UITheme.style_button(b, Color(0.18, 0.11, 0.42), Color(0.45, 0.32, 0.82), 14, 14)
		_compact_btn_padding(b, 10, 4)

	var eff_sec := int(roundf(GameState.salon_turn_duration))
	for sec in _salon_time_btns:
		var b: Button = _salon_time_btns[sec]
		if sec == eff_sec:
			UITheme.style_cyan_button(b, 14, 14)
		else:
			UITheme.style_button(b, Color(0.18, 0.11, 0.42), Color(0.45, 0.32, 0.82), 14, 14)
		_compact_btn_padding(b, 10, 4)

	if GameState.powers_enabled:
		_salon_powers_btn.text = "Activés"
		UITheme.style_green_button(_salon_powers_btn, 15, 16)
	else:
		_salon_powers_btn.text = "Désactivés"
		UITheme.style_red_button(_salon_powers_btn, 15, 16)
	_compact_btn_padding(_salon_powers_btn, 12, 4)

	if _salon_role_btn != null and not GameState.slot_configs.is_empty():
		var slot0_bot := bool(GameState.slot_configs[0].get("is_bot", false))
		if slot0_bot:
			_salon_role_btn.text = "Bots seuls"
			UITheme.style_cyan_button(_salon_role_btn, 15, 16)
		else:
			_salon_role_btn.text = "Humain"
			UITheme.style_green_button(_salon_role_btn, 15, 16)
		_compact_btn_padding(_salon_role_btn, 12, 4)

	for aid in _salon_arena_btns:
		var ab: Button = _salon_arena_btns[aid]
		var is_sel: bool = (str(aid) == GameState.selected_arena_id)
		if str(aid) == ArenaCatalog.RANDOM_ID:
			if is_sel:
				UITheme.style_gold_button(ab, 14, 14)
			else:
				UITheme.style_button(ab, Color(0.18, 0.11, 0.42), Color(0.55, 0.44, 0.88), 14, 14)
			_compact_btn_padding(ab, 10, 4)
		else:
			var a := ArenaCatalog.get_arena(str(aid))
			var col: Color = a["ui_color"]
			var acc: Color = a["ui_accent"]
			if is_sel:
				UITheme.style_button(ab, col, acc, 12, 13, true, false)
			else:
				UITheme.style_button(ab, Color(0.16, 0.10, 0.38), Color(col.r, col.g, col.b, 0.65), 12, 13, false, false)
			_compact_btn_padding(ab, 8, 4)

	var sel_char := int(GameState.player_profile.get("avatar_index", 0))
	for i in range(_salon_pion_cards.size()):
		var is_sel := (i == sel_char)
		_salon_pion_checks[i].visible = is_sel
		var ch := GameState.CHARACTERS[i]
		UITheme.style_button(
			_salon_pion_cards[i],
			Color(0.24, 0.14, 0.56) if is_sel else Color(0.16, 0.09, 0.36),
			UITheme.COL_BORDER_GOLD if is_sel else Color(ch["color"].r, ch["color"].g, ch["color"].b, 0.55),
			18, 16
		)

# ==============================================================================
# 2B. JOIN SALON SCREEN (REJOINDRE UN SALON - CODE + QR)
# ==============================================================================

func _build_join_salon_view() -> Control:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.visible = false

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 14)
	root.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	vbox.add_child(_make_subscreen_topbar(func(): _switch_view(ScreenView.HOME)))
	vbox.add_child(UITheme.make_banner_header("REJOINDRE UN", "SALON", 30))

	var sub_lbl := Label.new()
	sub_lbl.text = "Entre le code du salon, colle un lien https://.../?room=CODE (ou CODE@IP:PORT) ou importe un QR Code !"
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_label_style(sub_lbl, 15, Color(0.90, 0.92, 1.0), false, 2)
	vbox.add_child(sub_lbl)

	# Side-by-side cards: AVEC UN CODE / LIEN | OU | IMPORTER UN QR CODE
	var cards_row := HBoxContainer.new()
	cards_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cards_row.add_theme_constant_override("separation", 18)
	vbox.add_child(cards_row)

	# Left card: Code / Lien d'invitation
	var code_card := PanelContainer.new()
	code_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	code_card.custom_minimum_size = Vector2(390, 0)
	code_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		UITheme.COL_PANEL_BG, UITheme.COL_BORDER_PURPLE, 24, 3, 22, 18, 12
	))
	cards_row.add_child(code_card)

	var cv := VBoxContainer.new()
	cv.alignment = BoxContainer.ALIGNMENT_CENTER
	cv.add_theme_constant_override("separation", 12)
	code_card.add_child(cv)

	var chdr := Label.new()
	chdr.text = "Avec un Code ou Lien"
	chdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_label_style(chdr, 23, Color(1.0, 0.90, 0.30), true, 3)
	cv.add_child(chdr)

	_join_code_edit = LineEdit.new()
	_join_code_edit.placeholder_text = "K7MA  ou  K7MA@192.168.1.10:19420"
	_join_code_edit.max_length = 140
	_join_code_edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_join_code_edit.custom_minimum_size = Vector2(330, 56)
	_join_code_edit.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_join_code_edit.add_theme_font_size_override("font_size", 17)
	_join_code_edit.text_submitted.connect(func(_t: String): _submit_join_salon(_join_code_edit.text))
	cv.add_child(_join_code_edit)

	var jbtns := HBoxContainer.new()
	jbtns.alignment = BoxContainer.ALIGNMENT_CENTER
	jbtns.add_theme_constant_override("separation", 10)
	cv.add_child(jbtns)

	var paste_btn := Button.new()
	paste_btn.text = "COLLER & REJOINDRE"
	paste_btn.custom_minimum_size = Vector2(218, 52)
	UITheme.style_cyan_button(paste_btn, 15, 22)
	paste_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		var clip := DisplayServer.clipboard_get().strip_edges()
		if clip.is_empty():
			_show_join_error("Presse-papiers vide. Copie le code ou le lien d'invitation reçu.")
			return
		var p_res := QRCodeGenerator.parse_invite_payload(clip)
		if bool(p_res.get("ok", false)):
			_join_code_edit.text = str(p_res.get("code", clip)) if str(p_res.get("mode", "")) == "supabase" else clip
			_join_err_panel.visible = false
			_submit_join_salon(clip)
		else:
			_join_code_edit.text = clip
			_show_join_error(str(p_res.get("error", "Lien ou code non reconnu.")))
	)
	jbtns.add_child(paste_btn)

	_join_btn = Button.new()
	_join_btn.text = "REJOINDRE"
	_join_btn.custom_minimum_size = Vector2(150, 52)
	UITheme.style_gold_button(_join_btn, 18, 22)
	_join_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_submit_join_salon(_join_code_edit.text)
	)
	jbtns.add_child(_join_btn)

	# Middle OU badge
	var ou_pill := PanelContainer.new()
	ou_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ou_pill.custom_minimum_size = Vector2(58, 58)
	ou_pill.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.22, 0.11, 0.52, 0.98), UITheme.COL_BORDER_LAVENDER, 29, 3, 8, 8, 6
	))
	cards_row.add_child(ou_pill)
	var ou_lbl := Label.new()
	ou_lbl.text = "OU"
	ou_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_label_style(ou_lbl, 20, Color.WHITE, true, 3)
	ou_pill.add_child(ou_lbl)

	# Right card: Real QR Code Image Scanner / Importer
	var qr_card := PanelContainer.new()
	qr_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	qr_card.custom_minimum_size = Vector2(390, 0)
	qr_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		UITheme.COL_PANEL_BG, UITheme.COL_BORDER_GOLD, 24, 3, 22, 18, 12
	))
	cards_row.add_child(qr_card)

	var qv := VBoxContainer.new()
	qv.alignment = BoxContainer.ALIGNMENT_CENTER
	qv.add_theme_constant_override("separation", 10)
	qr_card.add_child(qv)

	var qhdr := Label.new()
	qhdr.text = "Avec un QR Code"
	qhdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_label_style(qhdr, 23, Color(1.0, 0.90, 0.30), true, 3)
	qv.add_child(qhdr)

	qv.add_child(UITheme.make_qr_code_widget(QRCodeGenerator.build_invite_uri("MAWA"), 106))

	var q_note := Label.new()
	q_note.text = "Importe la capture PNG/JPG du QR Code envoyée par ton ami pour décoder et rejoindre automatiquement son salon !"
	q_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	q_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_label_style(q_note, 12, Color(0.86, 0.90, 1.0), false, 1)
	qv.add_child(q_note)

	var scan_btn := Button.new()
	scan_btn.text = "📷 IMPORTER UN QR (PNG/JPG)"
	scan_btn.custom_minimum_size = Vector2(280, 50)
	scan_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UITheme.style_gold_button(scan_btn, 16, 24)
	scan_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		if _qr_file_dialog != null:
			_qr_file_dialog.popup_centered_ratio(0.65)
	)
	qv.add_child(scan_btn)

	# Inline live error banner
	_join_err_panel = PanelContainer.new()
	_join_err_panel.visible = false
	_join_err_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_join_err_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.32, 0.08, 0.22, 0.96), Color(1.0, 0.34, 0.38), 18, 2, 22, 10, 6
	))
	vbox.add_child(_join_err_panel)

	_join_err_lbl = Label.new()
	_join_err_lbl.text = ""
	UITheme.apply_label_style(_join_err_lbl, 14, Color(1.0, 0.86, 0.86), false, 2)
	_join_err_panel.add_child(_join_err_lbl)

	var bot_row := HBoxContainer.new()
	bot_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bot_row.add_theme_constant_override("separation", 14)
	vbox.add_child(bot_row)

	var back_home := Button.new()
	back_home.text = "← RETOUR À L'ACCUEIL"
	back_home.custom_minimum_size = Vector2(246, 50)
	UITheme.style_purple_button(back_home, 17, 22)
	back_home.pressed.connect(func():
		AudioManager.play_sfx("click")
		_join_err_panel.visible = false
		_switch_view(ScreenView.HOME)
	)
	bot_row.add_child(back_home)

	var quick_host_btn := Button.new()
	quick_host_btn.text = "⚡ CRÉER MON SALON (1 CLIC)"
	quick_host_btn.custom_minimum_size = Vector2(286, 50)
	UITheme.style_gold_button(quick_host_btn, 16, 22)
	quick_host_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_quick_create_assisted_salon(ScreenView.HOME)
	)
	bot_row.add_child(quick_host_btn)

	return root

func _quick_create_assisted_salon(return_view: ScreenView = ScreenView.HOME) -> void:
	if _lobby_busy:
		return
	_lobby_busy = true
	if _play_mode_modal != null:
		_play_mode_modal.visible = false
	_show_toast("⏳ Création rapide de ton salon en ligne...")
	var res := await OnlineMultiplayer.quick_create_online_salon({
		"player_count": clampi(GameState.player_count, 2, 4),
		"team_mode": GameState.team_mode,
		"arena_id": GameState.selected_arena_id,
		"walls_override": GameState.salon_walls_override,
		"turn_duration": GameState.salon_turn_duration,
		"powers_enabled": GameState.powers_enabled,
		"arena_modifiers_enabled": GameState.arena_modifiers_enabled,
	})
	_lobby_busy = false
	if not bool(res.get("ok", false)):
		_show_toast("⚠ " + str(res.get("error", "Impossible de créer le salon.")))
		return
	_lobby_return_view = return_view
	_reset_lobby_chat()
	_switch_view(ScreenView.WAITING_LOBBY)
	var share_msg := OnlineMultiplayer.get_share_message()
	DisplayServer.clipboard_set(share_msg)
	_append_lobby_chat("Système", "✓ Code & lien d'invitation copiés dans ton presse-papiers ! Colle-les à tes amis (WhatsApp, Discord...).", Color(0.55, 1.0, 0.72))
	_show_toast("✓ Salon %s créé ! Code & lien copiés — envoie-les à tes amis !" % OnlineMultiplayer.room_code)

func _show_join_error(msg: String) -> void:
	if _join_err_lbl != null:
		_join_err_lbl.text = "⚠  " + msg
	if _join_err_panel != null:
		_join_err_panel.visible = true

func _submit_join_salon(raw_text: String) -> void:
	if _lobby_busy:
		return
	var cleaned := raw_text.strip_edges()
	var parsed := QRCodeGenerator.parse_invite_payload(cleaned)
	if not bool(parsed.get("ok", false)):
		_show_join_error(str(parsed.get("error", "Code ou lien invalide.")))
		return

	_join_err_panel.visible = false
	_lobby_busy = true
	if _join_btn != null:
		_join_btn.disabled = true
		_join_btn.text = "⏳ CONNEXION..."

	var res := await OnlineMultiplayer.join_room_from_invite(cleaned)

	_lobby_busy = false
	if _join_btn != null:
		_join_btn.disabled = false
		_join_btn.text = "REJOINDRE"

	if not bool(res.get("ok", false)):
		_show_join_error(str(res.get("error", "Impossible de rejoindre le salon.")))
		return

	_lobby_return_view = ScreenView.HOME
	_reset_lobby_chat()
	if bool(res.get("reconnected", false)):
		OnlineMultiplayer.apply_roster_to_gamestate(OnlineMultiplayer.roster, OnlineMultiplayer.room_settings)
		_start_loading_to_arena("RECONNEXION SALON %s" % OnlineMultiplayer.room_code)
	else:
		_switch_view(ScreenView.WAITING_LOBBY)
		_show_toast("Salon %s rejoint !" % OnlineMultiplayer.room_code)

func _build_qr_file_dialog() -> void:
	_qr_file_dialog = FileDialog.new()
	_qr_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_qr_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_qr_file_dialog.title = "Sélectionner une image QR Code Mawa Rivals"
	_qr_file_dialog.filters = PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp ; Images QR Code"])
	_qr_file_dialog.file_selected.connect(_on_qr_file_selected)
	add_child(_qr_file_dialog)

func _on_qr_file_selected(path: String) -> void:
	var img := Image.new()
	var err := img.load(path)
	if err != OK:
		_show_join_error("Impossible d'ouvrir l'image (%s)." % path.get_file())
		return
	var dec := QRCodeGenerator.decode_qr_image(img)
	if not bool(dec.get("ok", false)):
		_show_join_error(str(dec.get("error", "QR Code illisible.")))
		return
	var payload := str(dec.get("payload", ""))
	_join_code_edit.text = payload
	_show_toast("QR décodé : %s" % payload)
	_submit_join_salon(payload)

func _check_startup_invite_link() -> void:
	if OnlineMultiplayer == null:
		return
	var inv := OnlineMultiplayer.consume_startup_invite()
	if inv.is_empty():
		return
	_switch_view(ScreenView.JOIN_SALON)
	if _join_code_edit != null:
		_join_code_edit.text = inv
	_submit_join_salon(inv)

func _enter_lobby_with_code(code: String) -> void:
	_switch_view(ScreenView.JOIN_SALON)
	if _join_code_edit != null:
		_join_code_edit.text = code
	_submit_join_salon(code)

# ==============================================================================
# 2C. WAITING LOBBY SCREEN (SALON D'ATTENTE K7MA)
# ==============================================================================

func _build_waiting_lobby_view() -> Control:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.visible = false

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 12)
	root.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)

	vbox.add_child(_make_subscreen_topbar(func():
		if OnlineMultiplayer != null and OnlineMultiplayer.is_in_room:
			OnlineMultiplayer.leave_room("", false)
		_switch_view(_lobby_return_view)
	))

	# Title + connection badge + status + rules summary strip
	var hdr_strip := PanelContainer.new()
	hdr_strip.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.12, 0.06, 0.32, 0.96), UITheme.COL_BORDER_GOLD, 18, 2, 18, 8, 8
	))
	vbox.add_child(hdr_strip)

	var hdr_row := HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 14)
	hdr_strip.add_child(hdr_row)

	_lobby_title_lbl = Label.new()
	_lobby_title_lbl.text = "SALON K7MA"
	UITheme.apply_label_style(_lobby_title_lbl, 24, Color(1.0, 0.88, 0.24), true, 4)
	hdr_row.add_child(_lobby_title_lbl)

	_lobby_conn_lbl = Label.new()
	_lobby_conn_lbl.text = "🤖 Local"
	UITheme.apply_label_style(_lobby_conn_lbl, 14, Color(0.55, 0.96, 1.0), true, 2)
	hdr_row.add_child(_lobby_conn_lbl)

	_lobby_status_lbl = Label.new()
	_lobby_status_lbl.text = "● Tous prêts !"
	_lobby_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_label_style(_lobby_status_lbl, 15, Color(0.45, 1.0, 0.62), true, 2)
	hdr_row.add_child(_lobby_status_lbl)

	_lobby_rules_lbl = Label.new()
	_lobby_rules_lbl.text = "4 joueurs  •  5 murs  •  12s/tour  •  Pouvoirs Activés"
	UITheme.apply_label_style(_lobby_rules_lbl, 14, Color(0.84, 0.92, 1.0), false, 2)
	hdr_row.add_child(_lobby_rules_lbl)

	# 2-column body: Left = Player Slots | Right = Invite & QR + Chat
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 16)
	vbox.add_child(cols)

	# Left: Player Slots
	var slots_card := PanelContainer.new()
	slots_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slots_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		UITheme.COL_PANEL_BG, UITheme.COL_BORDER_PURPLE, 22, 3, 16, 12, 10
	))
	cols.add_child(slots_card)

	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 8)
	slots_card.add_child(sv)

	var shdr_row := HBoxContainer.new()
	shdr_row.add_theme_constant_override("separation", 8)
	sv.add_child(shdr_row)

	var shdr := Label.new()
	shdr.text = "JOUEURS DU SALON"
	shdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_label_style(shdr, 18, Color(1.0, 0.88, 0.24), true, 3)
	shdr_row.add_child(shdr)

	_lobby_player_btns.clear()
	for pcount in [2, 3, 4]:
		var pc_val: int = int(pcount)
		var pcb := Button.new()
		pcb.text = "%dJ" % pc_val
		pcb.custom_minimum_size = Vector2(56, 44)
		pcb.pressed.connect(func():
			AudioManager.play_sfx("click")
			if OnlineMultiplayer != null and OnlineMultiplayer.is_in_room:
				if OnlineMultiplayer.is_host:
					OnlineMultiplayer.host_update_room_settings({"player_count": pc_val})
				else:
					_show_toast("Seul l'hôte peut modifier le nombre de joueurs.")
			else:
				GameState.player_count = pc_val
				_refresh_create_salon()
				_refresh_waiting_lobby()
		)
		shdr_row.add_child(pcb)
		_lobby_player_btns[pc_val] = pcb

	var mode_row := HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 6)
	sv.add_child(mode_row)
	_lobby_mode_btns.clear()
	for mspec in [["ffa", "⚔ Solo"], ["2v2_cross", "🤝 2v2 Croisé"], ["2v2_camp", "🚩 2v2 Même Camp"]]:
		var mid: String = str(mspec[0])
		var mlbl: String = str(mspec[1])
		var mb := Button.new()
		mb.text = mlbl
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mb.custom_minimum_size = Vector2(0, 34)
		mb.pressed.connect(func():
			AudioManager.play_sfx("click")
			if OnlineMultiplayer != null and OnlineMultiplayer.is_in_room:
				if OnlineMultiplayer.is_host:
					OnlineMultiplayer.host_update_room_settings({"team_mode": mid, "player_count": 4 if mid != "ffa" else int(OnlineMultiplayer.room_settings.get("player_count", 4))})
				else:
					_show_toast("Seul l'hôte peut changer le mode de jeu.")
			else:
				GameState.set_team_mode(mid)
				_refresh_waiting_lobby()
		)
		mode_row.add_child(mb)
		_lobby_mode_btns[mid] = mb

	_lobby_slots_box = VBoxContainer.new()
	_lobby_slots_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lobby_slots_box.add_theme_constant_override("separation", 8)
	sv.add_child(_lobby_slots_box)

	# Right: Invite card + Chat card
	var right_col := VBoxContainer.new()
	right_col.custom_minimum_size = Vector2(430, 0)
	right_col.add_theme_constant_override("separation", 10)
	cols.add_child(right_col)

	var invite_card := PanelContainer.new()
	invite_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		UITheme.COL_PANEL_BG, UITheme.COL_CYAN_TOP, 20, 2, 14, 10, 8
	))
	right_col.add_child(invite_card)

	var inv_row := HBoxContainer.new()
	inv_row.alignment = BoxContainer.ALIGNMENT_CENTER
	inv_row.add_theme_constant_override("separation", 12)
	invite_card.add_child(inv_row)

	var inv_left := VBoxContainer.new()
	inv_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inv_left.alignment = BoxContainer.ALIGNMENT_CENTER
	inv_left.add_theme_constant_override("separation", 6)
	inv_row.add_child(inv_left)

	var inv_hdr := Label.new()
	inv_hdr.text = "PARTAGER LE SALON"
	UITheme.apply_label_style(inv_hdr, 15, Color(0.55, 0.94, 1.0), true, 2)
	inv_left.add_child(inv_hdr)

	_lobby_code_lbl = Label.new()
	_lobby_code_lbl.text = "K7MA"
	UITheme.apply_label_style(_lobby_code_lbl, 26, Color(1.0, 0.90, 0.28), true, 3)
	inv_left.add_child(_lobby_code_lbl)

	_lobby_link_lbl = Label.new()
	_lobby_link_lbl.text = QRCodeGenerator.build_invite_uri("K7MA")
	_lobby_link_lbl.clip_text = true
	_lobby_link_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	UITheme.apply_label_style(_lobby_link_lbl, 11, Color(0.74, 0.92, 1.0), false, 1)
	inv_left.add_child(_lobby_link_lbl)

	var inv_btns := HBoxContainer.new()
	inv_btns.add_theme_constant_override("separation", 6)
	inv_left.add_child(inv_btns)

	var cp_btn := Button.new()
	cp_btn.text = "CODE"
	cp_btn.tooltip_text = "Copier uniquement le code du salon"
	cp_btn.custom_minimum_size = Vector2(76, 38)
	UITheme.style_purple_button(cp_btn, 12, 14)
	cp_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		var ctxt := OnlineMultiplayer.get_compact_share_code() if (OnlineMultiplayer != null and OnlineMultiplayer.is_in_room) else GameState.salon_room_code
		DisplayServer.clipboard_set(ctxt)
		_show_toast("✓ Code « %s » copié !" % ctxt)
	)
	inv_btns.add_child(cp_btn)

	var sh_btn := Button.new()
	sh_btn.text = "🔗 PARTAGER"
	sh_btn.custom_minimum_size = Vector2(114, 38)
	UITheme.style_gold_button(sh_btn, 12, 14)
	sh_btn.pressed.connect(func():
		AudioManager.play_sfx("gift")
		var msg := OnlineMultiplayer.get_share_message() if (OnlineMultiplayer != null and OnlineMultiplayer.is_in_room) else QRCodeGenerator.build_share_message(GameState.salon_room_code, GameState.get_player_pseudo(), "Salon", QRCodeGenerator.build_invite_uri(GameState.salon_room_code))
		DisplayServer.clipboard_set(msg)
		_show_toast("✓ Invitation + lien direct copiés ! Colle-les à tes amis !")
	)
	inv_btns.add_child(sh_btn)

	var save_qr_btn := Button.new()
	save_qr_btn.text = "💾 QR"
	save_qr_btn.tooltip_text = "Enregistrer le QR Code en PNG pour le partager"
	save_qr_btn.custom_minimum_size = Vector2(68, 38)
	UITheme.style_cyan_button(save_qr_btn, 12, 14)
	save_qr_btn.pressed.connect(func():
		AudioManager.play_sfx("gift")
		var uri := OnlineMultiplayer.get_invite_uri() if (OnlineMultiplayer != null and OnlineMultiplayer.is_in_room) else QRCodeGenerator.build_invite_uri(GameState.salon_room_code)
		var code_tag := OnlineMultiplayer.room_code if (OnlineMultiplayer != null and OnlineMultiplayer.is_in_room) else GameState.salon_room_code
		var qr_img := QRCodeGenerator.make_qr_image(uri, 480, 4)
		var out_path := OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP).path_join("MawaRivals_QR_%s.png" % code_tag)
		if qr_img.save_png(out_path) != OK:
			out_path = ProjectSettings.globalize_path("user://MawaRivals_QR_%s.png" % code_tag)
			qr_img.save_png(out_path)
		DisplayServer.clipboard_set(out_path)
		_show_toast("QR PNG enregistré : %s" % out_path.get_file())
	)
	inv_btns.add_child(save_qr_btn)

	_lobby_qr_holder = CenterContainer.new()
	inv_row.add_child(_lobby_qr_holder)

	# Chat card
	var chat_card := PanelContainer.new()
	chat_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chat_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		UITheme.COL_PANEL_BG, UITheme.COL_BORDER_PURPLE, 20, 2, 14, 10, 8
	))
	right_col.add_child(chat_card)

	var chv := VBoxContainer.new()
	chv.add_theme_constant_override("separation", 6)
	chat_card.add_child(chv)

	var ch_hdr := Label.new()
	ch_hdr.text = "CHAT DU SALON"
	UITheme.apply_label_style(ch_hdr, 15, Color(0.84, 0.88, 1.0), true, 2)
	chv.add_child(ch_hdr)

	_lobby_chat_scroll = ScrollContainer.new()
	_lobby_chat_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lobby_chat_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	chv.add_child(_lobby_chat_scroll)

	_lobby_chat_box = VBoxContainer.new()
	_lobby_chat_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lobby_chat_box.add_theme_constant_override("separation", 4)
	_lobby_chat_scroll.add_child(_lobby_chat_box)

	var chat_in := HBoxContainer.new()
	chat_in.add_theme_constant_override("separation", 8)
	chv.add_child(chat_in)

	_lobby_chat_edit = LineEdit.new()
	_lobby_chat_edit.placeholder_text = "Écrire un message..."
	_lobby_chat_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lobby_chat_edit.custom_minimum_size = Vector2(0, 40)
	_lobby_chat_edit.text_submitted.connect(func(_t: String): _send_lobby_chat())
	chat_in.add_child(_lobby_chat_edit)

	var send_btn := Button.new()
	send_btn.text = "➤"
	UITheme.style_circle_button(send_btn, 42)
	send_btn.pressed.connect(_send_lobby_chat)
	chat_in.add_child(send_btn)

	# Bottom CTA: DÉMARRER LA PARTIE
	var bot_row := HBoxContainer.new()
	bot_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bot_row.add_theme_constant_override("separation", 18)
	vbox.add_child(bot_row)

	_lobby_start_btn = Button.new()
	_lobby_start_btn.text = "🏁  DÉMARRER LA PARTIE"
	_lobby_start_btn.custom_minimum_size = Vector2(420, 60)
	UITheme.style_gold_button(_lobby_start_btn, 24, 28)
	_lobby_start_btn.pressed.connect(_on_lobby_start_pressed)
	bot_row.add_child(_lobby_start_btn)

	return root

func _on_lobby_start_pressed() -> void:
	if OnlineMultiplayer != null and OnlineMultiplayer.is_in_room:
		if not OnlineMultiplayer.is_host:
			_show_toast("En attente que l'hôte lance la partie...")
			return
		AudioManager.play_sfx("victory", 0.05, 0.7)
		_lobby_start_btn.disabled = true
		_lobby_start_btn.text = "⏳ LANCEMENT..."
		var res := await OnlineMultiplayer.host_start_match()
		if not bool(res.get("ok", false)):
			_lobby_start_btn.disabled = false
			_refresh_waiting_lobby()
			_show_toast("⚠ " + str(res.get("error", "Erreur lancement.")))
		return
	AudioManager.play_sfx("victory", 0.05, 0.7)
	GameState.game_mode = "salon"
	GameState.sync_profile_to_slot0()
	_start_loading_to_arena("SALON LOCAL %s" % GameState.salon_room_code)

func _reset_lobby_chat() -> void:
	if _lobby_chat_box == null:
		return
	for c in _lobby_chat_box.get_children():
		c.queue_free()
	if OnlineMultiplayer != null and OnlineMultiplayer.is_in_room:
		var mode_txt := "en ligne (Supabase)" if OnlineMultiplayer.transport_mode == "supabase" else ("LAN (%s:%d)" % [OnlineMultiplayer.lan_host_ip, OnlineMultiplayer.lan_port])
		_append_lobby_chat("Système", "Salon %s ouvert %s ! Partage le code ou le QR Code." % [OnlineMultiplayer.room_code, mode_txt], Color(0.55, 0.94, 1.0))
	else:
		_append_lobby_chat("Système", "Salon local %s prêt (joueurs locaux / Bots)." % GameState.salon_room_code, Color(0.55, 0.94, 1.0))

func _append_lobby_chat(sender: String, msg: String, col: Color) -> void:
	if _lobby_chat_box == null:
		return
	var lbl := Label.new()
	lbl.text = "%s : %s" % [sender, msg]
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_label_style(lbl, 14, col, false, 2)
	_lobby_chat_box.add_child(lbl)

func _send_lobby_chat() -> void:
	var txt := _lobby_chat_edit.text.strip_edges()
	if txt.is_empty():
		return
	AudioManager.play_sfx("click")
	_lobby_chat_edit.text = ""
	if OnlineMultiplayer != null and OnlineMultiplayer.is_in_room:
		OnlineMultiplayer.send_lobby_chat(txt)
	else:
		_append_lobby_chat(GameState.get_player_pseudo(), txt, Color(1.0, 0.96, 0.72))

func _refresh_waiting_lobby() -> void:
	if _lobby_slots_box == null:
		return
	var is_net := (OnlineMultiplayer != null and OnlineMultiplayer.is_in_room)
	if is_net:
		_refresh_online_waiting_lobby()
		return

	_lobby_title_lbl.text = "SALON LOCAL %s" % GameState.salon_room_code
	if _lobby_conn_lbl != null:
		_lobby_conn_lbl.text = "🤖 Local"
		UITheme.apply_label_style(_lobby_conn_lbl, 14, Color(0.84, 0.86, 1.0), true, 2)
	_lobby_code_lbl.text = "Code : %s" % GameState.salon_room_code
	if _lobby_link_lbl != null:
		_lobby_link_lbl.text = QRCodeGenerator.build_invite_uri(GameState.salon_room_code)
	if _lobby_start_btn != null:
		_lobby_start_btn.disabled = false
		_lobby_start_btn.text = "🏁  DÉMARRER LA PARTIE LOCALE"
		UITheme.style_gold_button(_lobby_start_btn, 22, 28)
	var pow_txt := "Pouvoirs Activés" if GameState.powers_enabled else "Sans pouvoirs"
	var fmt_txt := "2v2 Même Camp (2 bords)" if GameState.team_mode == "2v2_camp" else ("2v2 Croisé (4 camps)" if GameState.team_mode == "2v2_cross" else ("%d joueurs" % GameState.player_count))
	_lobby_rules_lbl.text = "%s  •  %d murs  •  %ds/tour  •  %s  •  Arène : %s" % [
		fmt_txt,
		GameState.get_starting_walls_per_player(),
		int(roundf(GameState.get_turn_duration())),
		pow_txt,
		GameState.get_selected_arena_label(),
	]

	for pc in _lobby_player_btns:
		var pcb: Button = _lobby_player_btns[pc]
		pcb.disabled = false
		if int(pc) == GameState.player_count:
			UITheme.style_cyan_button(pcb, 15, 14)
		else:
			UITheme.style_button(pcb, Color(0.18, 0.11, 0.42), Color(0.45, 0.32, 0.82), 15, 14)

	for c in _lobby_qr_holder.get_children():
		c.queue_free()
	_lobby_qr_holder.add_child(UITheme.make_qr_code_widget(QRCodeGenerator.build_invite_uri(GameState.salon_room_code), 96))

	for c in _lobby_slots_box.get_children():
		c.queue_free()

	var all_ready := _lobby_host_ready
	var slots := GameState.get_active_slots()
	for i in range(slots.size()):
		var s: Dictionary = slots[i]
		var is_host := (i == 0)
		var is_ready := _lobby_host_ready if is_host else _lobby_rivals_ready[i - 1]
		if not is_ready:
			all_ready = false

		var row_card := PanelContainer.new()
		row_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
			Color(0.18, 0.10, 0.44, 0.96), s["color"], 18, 2, 12, 8, 4
		))
		_lobby_slots_box.add_child(row_card)

		var rh := HBoxContainer.new()
		rh.add_theme_constant_override("separation", 12)
		row_card.add_child(rh)

		var bar := ColorRect.new()
		bar.custom_minimum_size = Vector2(6, 52)
		bar.color = s["color"]
		rh.add_child(bar)

		var av_3d := PawnPreview3D.new()
		av_3d.configure_preview(128, false)
		av_3d.custom_minimum_size = Vector2(60, 60)
		rh.add_child(av_3d)
		var slot_cos: Dictionary = s.get("cosmetics", GameState.get_cosmetics_for_slot_index(i))
		av_3d.set_preview_character(str(s["char_id"]), slot_cos, false, false)

		var nv := VBoxContainer.new()
		nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nv.alignment = BoxContainer.ALIGNMENT_CENTER
		nv.add_theme_constant_override("separation", 2)
		rh.add_child(nv)

		var n_lbl := Label.new()
		var slot_is_bot := bool(s["is_bot"])
		if is_host:
			n_lbl.text = ("Bot %s" % s["name"]) if slot_is_bot else GameState.get_player_pseudo()
		else:
			n_lbl.text = LOBBY_BOT_NAMES[(i - 1) % LOBBY_BOT_NAMES.size()] if slot_is_bot else ("Joueur %d" % (i + 1))
		UITheme.apply_label_style(n_lbl, 19, Color.WHITE, true, 3)
		nv.add_child(n_lbl)

		var sub := Label.new()
		var team_badge := ""
		if GameState.team_mode_2v2 and GameState.player_count >= 4:
			var t_inf := GameState.get_team_info(i % 2)
			var dir_hint := (" ▼ SUD" if i % 2 == 0 else " ▲ NORD") if GameState.team_mode == "2v2_camp" else ""
			team_badge = "[%s%s]  " % [str(t_inf["short"]), dir_hint]
		if is_host:
			sub.text = team_badge + (("👑 Hôte (Bot)  •  %s" % s["name"]) if slot_is_bot else ("👑 Hôte (Humain)  •  %s" % s["name"]))
		else:
			sub.text = team_badge + (("🤖 Bot  •  %s" % s["name"]) if slot_is_bot else ("👤 Joueur local  •  %s" % s["name"]))
		UITheme.apply_label_style(sub, 13, Color(1.0, 0.88, 0.34) if is_host else Color(0.80, 0.86, 1.0), false, 2)
		nv.add_child(sub)

		if is_host:
			var style_short := Button.new()
			style_short.text = "✨"
			style_short.tooltip_text = "Compose ton style"
			style_short.custom_minimum_size = Vector2(44, 40)
			UITheme.style_cyan_button(style_short, 16, 14)
			style_short.pressed.connect(func():
				AudioManager.play_sfx("click")
				_switch_view(ScreenView.PROFIL)
			)
			rh.add_child(style_short)

		var char_btn := Button.new()
		char_btn.text = "🎭"
		char_btn.tooltip_text = "Changer de personnage"
		char_btn.custom_minimum_size = Vector2(44, 40)
		UITheme.style_purple_button(char_btn, 16, 14)
		var slot_char_idx := i
		char_btn.pressed.connect(func():
			AudioManager.play_sfx("click")
			GameState.cycle_slot_character(slot_char_idx, 1)
			if slot_char_idx == 0:
				GameState.save_player_profile()
			_refresh_all_views()
		)
		rh.add_child(char_btn)

		var mode_btn := Button.new()
		mode_btn.text = "Bot" if slot_is_bot else "Humain"
		mode_btn.tooltip_text = "Basculer entre Humain et Bot"
		mode_btn.custom_minimum_size = Vector2(88, 40)
		if slot_is_bot:
			UITheme.style_purple_button(mode_btn, 14, 16)
		else:
			UITheme.style_green_button(mode_btn, 14, 16)
		var slot_idx := i
		mode_btn.pressed.connect(func():
			AudioManager.play_sfx("click")
			GameState.slot_configs[slot_idx]["is_bot"] = not bool(GameState.slot_configs[slot_idx]["is_bot"])
			_refresh_create_salon()
			_refresh_waiting_lobby()
		)
		rh.add_child(mode_btn)

		var rdy_btn := Button.new()
		rdy_btn.custom_minimum_size = Vector2(124, 42)
		UITheme.style_toggle_button(rdy_btn, is_ready, "✓ Prêt", "En attente", 15)
		var idx_copy := i
		rdy_btn.pressed.connect(func():
			AudioManager.play_sfx("click")
			if idx_copy == 0:
				_lobby_host_ready = not _lobby_host_ready
			else:
				_lobby_rivals_ready[idx_copy - 1] = not _lobby_rivals_ready[idx_copy - 1]
			_refresh_waiting_lobby()
		)
		rh.add_child(rdy_btn)

	if GameState.is_spectator_match():
		_lobby_status_lbl.text = "● Mode Spectateur (Bots seuls) — Prêt !" if all_ready else "● Mode Spectateur — En attente..."
	else:
		_lobby_status_lbl.text = "● Tous prêts !" if all_ready else "● En attente de joueurs..."

func _refresh_online_waiting_lobby() -> void:
	var rs: Dictionary = OnlineMultiplayer.room_settings
	var pc := clampi(int(rs.get("player_count", 4)), 2, 4)
	_lobby_title_lbl.text = "SALON %s" % OnlineMultiplayer.room_code
	if _lobby_conn_lbl != null:
		_lobby_conn_lbl.text = OnlineMultiplayer.get_connection_badge_text()
		UITheme.apply_label_style(_lobby_conn_lbl, 13, Color(0.45, 1.0, 0.68), true, 2)
	var share_code := OnlineMultiplayer.get_compact_share_code()
	_lobby_code_lbl.text = share_code
	UITheme.apply_label_style(_lobby_code_lbl, 17 if "@" in share_code else 26, Color(1.0, 0.90, 0.28), true, 3)
	if _lobby_link_lbl != null:
		_lobby_link_lbl.text = OnlineMultiplayer.get_invite_uri()
	var w_cnt := int(rs.get("walls_override", 0))
	if w_cnt <= 0:
		w_cnt = 10 if pc == 2 else (7 if pc == 3 else 5)
	var aid := str(rs.get("arena_id", ArenaCatalog.RANDOM_ID))
	var albl := "🎲 Aléatoire" if aid == ArenaCatalog.RANDOM_ID else str(ArenaCatalog.get_arena(aid)["name"])
	var pow_txt := "Pouvoirs ON" if bool(rs.get("powers_enabled", true)) else "Sans pouvoirs"
	var tm_cur := str(rs.get("team_mode", "ffa"))
	var tm_txt := "2v2 Même Camp" if tm_cur == "2v2_camp" else ("2v2 Croisé" if tm_cur == "2v2_cross" else "Solo")
	_lobby_rules_lbl.text = "%s (%dJ)  •  %d murs  •  %ds/tour  •  %s  •  %s" % [
		tm_txt, pc, w_cnt, int(roundf(float(rs.get("turn_duration", 12.0)))), pow_txt, albl
	]

	for pck in _lobby_player_btns:
		var pcb: Button = _lobby_player_btns[pck]
		pcb.disabled = not OnlineMultiplayer.is_host
		if int(pck) == pc:
			UITheme.style_cyan_button(pcb, 15, 14)
		else:
			UITheme.style_button(pcb, Color(0.18, 0.11, 0.42), Color(0.45, 0.32, 0.82), 15, 14)

	for mk in _lobby_mode_btns:
		var mb: Button = _lobby_mode_btns[mk]
		mb.disabled = not OnlineMultiplayer.is_host
		if str(mk) == tm_cur:
			UITheme.style_gold_button(mb, 13, 12)
		else:
			UITheme.style_button(mb, Color(0.18, 0.11, 0.42), Color(0.45, 0.32, 0.82), 12, 13)

	for c in _lobby_qr_holder.get_children():
		c.queue_free()
	_lobby_qr_holder.add_child(UITheme.make_qr_code_widget(OnlineMultiplayer.get_invite_uri(), 102))

	for c in _lobby_slots_box.get_children():
		c.queue_free()

	for i in range(mini(pc, OnlineMultiplayer.roster.size())):
		var r: Dictionary = OnlineMultiplayer.roster[i]
		var is_host_slot := (i == 0)
		var is_me := (i == OnlineMultiplayer.local_slot_index)
		var uid := str(r.get("user_id", ""))
		var is_occupied_human := (not uid.is_empty() and not bool(r.get("is_bot", false)))
		var is_bot := bool(r.get("is_bot", false))
		var is_ready := bool(r.get("is_ready", false))
		var ch := GameState.get_character(int(r.get("char_index", i)))

		var row_card := PanelContainer.new()
		row_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
			Color(0.20, 0.12, 0.48, 0.96) if is_me else Color(0.15, 0.09, 0.38, 0.94),
			UITheme.COL_BORDER_GOLD if is_me else (ch["color"] if (is_occupied_human or is_bot) else Color(0.46, 0.40, 0.72, 0.65)),
			18, 3 if is_me else 2, 12, 8, 4
		))
		_lobby_slots_box.add_child(row_card)

		var rh := HBoxContainer.new()
		rh.add_theme_constant_override("separation", 10)
		row_card.add_child(rh)

		var bar := ColorRect.new()
		bar.custom_minimum_size = Vector2(6, 52)
		bar.color = ch["color"] if (is_occupied_human or is_bot) else Color(0.44, 0.40, 0.62)
		rh.add_child(bar)

		var use_low_av := GraphicsQualityManager.is_performance(str(GameState.app_settings.get("fx_quality", GraphicsQualityManager.PROFILE_HIGH_QUALITY)))
		var cached_p := PortraitCache3D.get_cached_portrait(str(ch["char_id"]))
		if use_low_av and cached_p != null:
			var av_tr := _make_sized_tex(cached_p, Vector2(58, 58))
			rh.add_child(av_tr)
		else:
			var av_3d := PawnPreview3D.new()
			av_3d.configure_preview(128, false)
			av_3d.custom_minimum_size = Vector2(58, 58)
			rh.add_child(av_3d)
			var r_cos: Dictionary = r.get("cosmetics", {}) if r.get("cosmetics") is Dictionary else {}
			av_3d.set_preview_character(str(ch["char_id"]), CustomizationCatalog.normalize_loadout(r_cos), false, false)

		var nv := VBoxContainer.new()
		nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nv.alignment = BoxContainer.ALIGNMENT_CENTER
		nv.add_theme_constant_override("separation", 2)
		rh.add_child(nv)

		var n_lbl := Label.new()
		var display_p := str(r.get("pseudo", "Place libre..."))
		if is_me:
			display_p += " (Toi)"
		n_lbl.text = display_p
		UITheme.apply_label_style(n_lbl, 18, Color.WHITE if (is_occupied_human or is_bot) else Color(0.70, 0.68, 0.86), true, 3)
		nv.add_child(n_lbl)

		var sub := Label.new()
		if is_host_slot:
			sub.text = "👑 Hôte en ligne  •  %s  •  ✓ Connecté" % str(ch["name"])
		elif is_occupied_human:
			var conn_s := "✓ Connecté" if bool(r.get("connected", true)) else "⟳ Reconnexion..."
			sub.text = "👤 Joueur en ligne  •  %s  •  %s" % [str(ch["name"]), conn_s]
		elif is_bot:
			sub.text = "🤖 Bot IA de complément  •  %s" % str(ch["name"])
		else:
			sub.text = "⏳ En attente d'un ami (code / QR) — ou Bot au lancement"
		UITheme.apply_label_style(sub, 12, Color(1.0, 0.88, 0.34) if is_host_slot else Color(0.80, 0.88, 1.0), false, 2)
		nv.add_child(sub)

		if is_me:
			var char_btn := Button.new()
			char_btn.text = "🎭"
			char_btn.tooltip_text = "Changer ton personnage"
			char_btn.custom_minimum_size = Vector2(44, 40)
			UITheme.style_purple_button(char_btn, 16, 14)
			char_btn.pressed.connect(func():
				AudioManager.play_sfx("click")
				var cur_ci := int(GameState.player_profile.get("avatar_index", 0))
				GameState.set_slot0_character(cur_ci + 1)
				GameState.save_player_profile()
				OnlineMultiplayer.update_local_identity()
			)
			rh.add_child(char_btn)

			var rdy_btn := Button.new()
			rdy_btn.custom_minimum_size = Vector2(118, 40)
			UITheme.style_toggle_button(rdy_btn, is_ready, "✓ Prêt", "Pas prêt", 14)
			rdy_btn.pressed.connect(func():
				AudioManager.play_sfx("click")
				OnlineMultiplayer.toggle_local_ready()
			)
			rh.add_child(rdy_btn)
		elif OnlineMultiplayer.is_host and not is_occupied_human:
			var slot_idx_c := i
			var tog_bot := Button.new()
			tog_bot.text = "🤖 Bot" if is_bot else "👤 Libre"
			tog_bot.custom_minimum_size = Vector2(104, 40)
			if is_bot:
				UITheme.style_purple_button(tog_bot, 14, 14)
			else:
				UITheme.style_cyan_button(tog_bot, 14, 14)
			tog_bot.pressed.connect(func():
				AudioManager.play_sfx("click")
				OnlineMultiplayer.host_toggle_empty_slot_bot(slot_idx_c)
			)
			rh.add_child(tog_bot)
		elif is_occupied_human:
			var r_lbl := Label.new()
			r_lbl.text = "✓ PRÊT" if is_ready else "⏳ ATTENTE"
			UITheme.apply_label_style(r_lbl, 14, Color(0.45, 1.0, 0.65) if is_ready else Color(1.0, 0.84, 0.36), true, 2)
			rh.add_child(r_lbl)

	var humans_cnt := OnlineMultiplayer.get_connected_human_count()
	var all_h_ready := OnlineMultiplayer.are_all_humans_ready()
	_lobby_status_lbl.text = "● %d/%d humain(s) connecté(s) — %s" % [humans_cnt, pc, "Tous prêts !" if all_h_ready else "En attente..."]
	if _lobby_start_btn != null:
		if OnlineMultiplayer.is_host:
			_lobby_start_btn.disabled = not all_h_ready
			_lobby_start_btn.text = "🏁  LANCER LA PARTIE (%d/%d HUMAINS)" % [humans_cnt, pc]
			UITheme.style_gold_button(_lobby_start_btn, 21, 28)
		else:
			_lobby_start_btn.disabled = true
			_lobby_start_btn.text = "⏳  EN ATTENTE QUE L'HÔTE LANCE..."
			UITheme.style_purple_button(_lobby_start_btn, 18, 28)

func _on_online_room_updated() -> void:
	if _current_view == ScreenView.WAITING_LOBBY:
		_refresh_waiting_lobby()

func _on_online_chat_received(sender: String, text: String, slot_index: int, is_system: bool) -> void:
	var col := Color(0.55, 0.94, 1.0) if is_system else (Color(1.0, 0.96, 0.72) if slot_index == OnlineMultiplayer.local_slot_index else Color(0.84, 0.94, 1.0))
	_append_lobby_chat(sender, text, col)

func _on_online_match_started(_settings: Dictionary, _roster: Array) -> void:
	if _mm_modal != null:
		_mm_modal.visible = false
	var tag := "SALON EN LIGNE %s" % OnlineMultiplayer.room_code if OnlineMultiplayer.transport_mode == "supabase" else ("SALON LAN %s" % OnlineMultiplayer.room_code)
	_start_loading_to_arena(tag)

func _on_online_room_left(reason: String) -> void:
	if not reason.is_empty():
		_show_toast(reason)
	if _current_view == ScreenView.WAITING_LOBBY:
		_switch_view(ScreenView.HOME)

func _on_online_conn_changed(_st: int, _lbl: String) -> void:
	if _current_view == ScreenView.WAITING_LOBBY:
		_refresh_waiting_lobby()

func _on_online_error(msg: String) -> void:
	_show_toast("⚠ " + msg)

func _build_matchmaking_modal() -> void:
	_mm_modal = Control.new()
	_mm_modal.visible = false
	_mm_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_mm_modal)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.04, 0.02, 0.14, 0.82)
	_mm_modal.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mm_modal.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(560, 0)
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.12, 0.06, 0.34, 0.98), UITheme.COL_CYAN_TOP, 24, 3, 24, 20, 16
	))
	center.add_child(card)

	var mv := VBoxContainer.new()
	mv.alignment = BoxContainer.ALIGNMENT_CENTER
	mv.add_theme_constant_override("separation", 14)
	card.add_child(mv)

	mv.add_child(UITheme.make_banner_header("MATCHMAKING", "CLASSÉ EN LIGNE", 24))

	_mm_status_lbl = Label.new()
	_mm_status_lbl.text = "Recherche d'adversaires en ligne..."
	_mm_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mm_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_label_style(_mm_status_lbl, 16, Color(0.68, 0.96, 1.0), true, 2)
	mv.add_child(_mm_status_lbl)

	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 12)
	mv.add_child(btns)

	var bots_btn := Button.new()
	bots_btn.text = "🤖 LANCER VS BOTS CLASSÉS"
	bots_btn.custom_minimum_size = Vector2(260, 48)
	UITheme.style_gold_button(bots_btn, 15, 22)
	bots_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		OnlineMultiplayer.cancel_ranked_matchmaking()
		_mm_modal.visible = false
		GameState.prepare_ranked_match(GameState.player_count)
		_start_loading_to_arena("MODE CLASSÉ (BOTS) • %d JOUEURS" % GameState.player_count)
	)
	btns.add_child(bots_btn)

	var cancel_mm := Button.new()
	cancel_mm.text = "ANNULER"
	cancel_mm.custom_minimum_size = Vector2(150, 48)
	UITheme.style_red_button(cancel_mm, 16, 22)
	cancel_mm.pressed.connect(func():
		AudioManager.play_sfx("click")
		OnlineMultiplayer.cancel_ranked_matchmaking()
		_mm_modal.visible = false
	)
	btns.add_child(cancel_mm)

func _on_online_mm_status(active: bool, status_text: String, _found: int, _target: int) -> void:
	if _mm_modal == null:
		return
	if active:
		_mm_modal.visible = true
		_mm_status_lbl.text = status_text
	elif not status_text.is_empty():
		_mm_status_lbl.text = status_text

# ==============================================================================
# 2D. LOADING MATCH SCREEN (ÉCRAN DE CHARGEMENT AVANT L'ARÈNE 3D)
# ==============================================================================

func _build_loading_match_view() -> Control:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.visible = false

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(820, 440)
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.12, 0.06, 0.34, 0.98), UITheme.COL_BORDER_GOLD, 26, 3, 28, 22, 18
	))
	center.add_child(card)

	var lv := VBoxContainer.new()
	lv.alignment = BoxContainer.ALIGNMENT_CENTER
	lv.add_theme_constant_override("separation", 16)
	card.add_child(lv)

	var logo := TextureRect.new()
	if ResourceLoader.exists("res://assets/ui/logo_mawa_rivals.png"):
		logo.texture = load("res://assets/ui/logo_mawa_rivals.png")
	logo.custom_minimum_size = Vector2(210, 74)
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	lv.add_child(logo)

	_load_mode_lbl = Label.new()
	_load_mode_lbl.text = "PRÉPARATION DE L'ARÈNE"
	_load_mode_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_label_style(_load_mode_lbl, 25, Color(1.0, 0.88, 0.24), true, 4)
	lv.add_child(_load_mode_lbl)

	_load_arena_panel = PanelContainer.new()
	_load_arena_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_load_arena_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.18, 0.10, 0.44, 0.96), UITheme.COL_BORDER_GOLD, 16, 2, 14, 6, 6
	))
	lv.add_child(_load_arena_panel)

	var arena_row := HBoxContainer.new()
	arena_row.alignment = BoxContainer.ALIGNMENT_CENTER
	arena_row.add_theme_constant_override("separation", 12)
	_load_arena_panel.add_child(arena_row)

	_load_arena_thumb = TextureRect.new()
	_load_arena_thumb.custom_minimum_size = Vector2(72, 40)
	_load_arena_thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_load_arena_thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	arena_row.add_child(_load_arena_thumb)

	_load_arena_lbl = Label.new()
	_load_arena_lbl.text = "☁  ARÈNE : CIEL ÉTERNEL"
	UITheme.apply_label_style(_load_arena_lbl, 17, Color.WHITE, true, 3)
	arena_row.add_child(_load_arena_lbl)

	_load_rivals_row = HBoxContainer.new()
	_load_rivals_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_load_rivals_row.add_theme_constant_override("separation", 14)
	lv.add_child(_load_rivals_row)

	_load_status_lbl = Label.new()
	_load_status_lbl.text = "Chargement du labyrinthe 3D..."
	_load_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_label_style(_load_status_lbl, 17, Color(0.68, 0.96, 1.0), true, 2)
	lv.add_child(_load_status_lbl)

	_load_bar = ProgressBar.new()
	_load_bar.min_value = 0.0
	_load_bar.max_value = 100.0
	_load_bar.value = 0.0
	_load_bar.show_percentage = false
	_load_bar.custom_minimum_size = Vector2(580, 22)
	_load_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	lv.add_child(_load_bar)

	_load_tip_lbl = Label.new()
	_load_tip_lbl.text = LOADING_TIPS[0]
	_load_tip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_load_tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_label_style(_load_tip_lbl, 15, Color(0.90, 0.88, 1.0), false, 2)
	lv.add_child(_load_tip_lbl)

	return root

func _start_loading_to_arena(mode_title: String) -> void:
	if _is_searching:
		return
	_is_searching = true
	var arena := GameState.resolve_active_arena()
	ArenaAssetLoader.preload_arena_dict(arena)
	_load_mode_lbl.text = mode_title
	if _load_arena_lbl != null:
		_load_arena_lbl.text = "%s  ARÈNE : %s  —  %s" % [
			str(arena["badge"]),
			str(arena["name"]).to_upper(),
			str(arena["tagline"]),
		]
	if _load_arena_thumb != null:
		var bp: String = str(arena["backdrop_path"])
		if ResourceLoader.exists(bp):
			_load_arena_thumb.texture = ArenaAssetLoader.get_or_load_texture(bp)
	if _load_arena_panel != null:
		var acol: Color = arena["ui_color"]
		var aacc: Color = arena["ui_accent"]
		_load_arena_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(
			Color(acol.r * 0.35, acol.g * 0.35, acol.b * 0.35, 0.96), aacc, 16, 2, 14, 6, 6
		))
	_load_tip_lbl.text = LOADING_TIPS[randi() % LOADING_TIPS.size()]
	_load_bar.value = 0.0
	for c in _load_rivals_row.get_children():
		c.queue_free()

	_switch_view(ScreenView.LOADING_MATCH)

	if not (OnlineMultiplayer != null and OnlineMultiplayer.is_online_match):
		GameState.sync_profile_to_slot0()
		GameState.ensure_unique_slot_characters()
	var active := GameState.get_active_slots()
	for idx in range(active.size()):
		var p: Dictionary = active[idx]
		var pcard := PanelContainer.new()
		pcard.custom_minimum_size = Vector2(166, 140)
		pcard.add_theme_stylebox_override("panel", UITheme.make_panel_style(
			Color(0.18, 0.10, 0.44, 0.96), p["color"], 18, 3, 10, 8, 6
		))
		var pv := VBoxContainer.new()
		pv.alignment = BoxContainer.ALIGNMENT_CENTER
		pv.add_theme_constant_override("separation", 4)
		pcard.add_child(pv)

		var av_3d := PawnPreview3D.new()
		av_3d.configure_preview(144, false)
		av_3d.custom_minimum_size = Vector2(72, 72)
		av_3d.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		pv.add_child(av_3d)
		var p_cos: Dictionary = p.get("cosmetics", GameState.get_cosmetics_for_slot_index(idx))
		av_3d.set_preview_character(str(p["char_id"]), p_cos, false, true)

		var nl := Label.new()
		nl.text = str(p["display_name"])
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UITheme.apply_label_style(nl, 15, p["accent"], true, 2)
		pv.add_child(nl)

		var gl := Label.new()
		gl.text = "Objectif : %s" % str(p["goal_label"])
		gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UITheme.apply_label_style(gl, 12, Color(0.86, 0.90, 1.0), false, 1)
		pv.add_child(gl)

		_load_rivals_row.add_child(pcard)

	var steps := [
		[28.0, "Chargement de %s..." % str(arena["name"])],
		[64.0, "Génération des cases cadeaux mystères (?)..."],
		[100.0, "%s est prête ! C'est parti !" % str(arena["name"])],
	]
	for st in steps:
		_load_status_lbl.text = str(st[1])
		var tw := create_tween()
		tw.tween_property(_load_bar, "value", float(st[0]), 0.34).set_ease(Tween.EASE_OUT)
		await tw.finished
		if not is_inside_tree():
			return

	await get_tree().create_timer(0.14).timeout
	if is_inside_tree():
		SceneTransition.transition_to("res://scenes/GameArena.tscn")

# ==============================================================================
# 3. MON PROFIL / COMPOSE TON STYLE (+ HISTORIQUE DES PARTIES)
# ==============================================================================

func _build_profil_view() -> Control:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.visible = false

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	root.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	margin.add_child(vbox)

	vbox.add_child(_make_subscreen_topbar(func(): _switch_view(ScreenView.HOME)))

	_custom_studio = CustomizationStudio.new()
	_custom_studio.profile_changed.connect(func():
		_refresh_home()
	)
	_custom_studio.toast_requested.connect(func(msg: String):
		_show_toast(msg)
	)
	_custom_studio.history_requested.connect(func():
		_open_history_modal()
	)
	vbox.add_child(_custom_studio)
	return root

func _refresh_profil() -> void:
	if _custom_studio != null:
		_custom_studio.refresh_studio()

# ==============================================================================
# 4. COLLECTION & RÉCOMPENSES SCREEN
# ==============================================================================

func _build_collection_view() -> Control:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.visible = false

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 14)
	root.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	vbox.add_child(_make_subscreen_topbar(func(): _switch_view(ScreenView.HOME)))
	vbox.add_child(UITheme.make_banner_header("", "COLLECTION & RÉCOMPENSES", 28))

	var card := PanelContainer.new()
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		UITheme.COL_PANEL_BG, UITheme.COL_CYAN_TOP, 22, 3, 20, 14, 12
	))
	vbox.add_child(card)

	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 12)
	card.add_child(cv)

	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 10)
	cv.add_child(tab_row)
	for tspec in [["trophees", "Trophées"], ["badges", "Badges"], ["cosmetiques", "Cosmétiques XP"]]:
		var tb := Button.new()
		tb.text = tspec[1]
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, 46)
		var tk: String = tspec[0]
		tb.pressed.connect(func():
			AudioManager.play_sfx("click")
			_col_tab = tk
			_refresh_collection()
		)
		tab_row.add_child(tb)
		_col_tab_btns[tk] = tb

	var col_scroll := ScrollContainer.new()
	col_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cv.add_child(col_scroll)

	_col_grid = GridContainer.new()
	_col_grid.columns = 3
	_col_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_col_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_col_grid.add_theme_constant_override("h_separation", 14)
	_col_grid.add_theme_constant_override("v_separation", 12)
	col_scroll.add_child(_col_grid)

	var prog_row := HBoxContainer.new()
	prog_row.alignment = BoxContainer.ALIGNMENT_CENTER
	prog_row.add_theme_constant_override("separation", 18)
	vbox.add_child(prog_row)

	var pv := VBoxContainer.new()
	pv.custom_minimum_size = Vector2(440, 0)
	pv.add_theme_constant_override("separation", 4)
	prog_row.add_child(pv)

	_col_progress_lbl = Label.new()
	_col_progress_lbl.text = "6 / 21 DÉBLOQUÉS"
	_col_progress_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_label_style(_col_progress_lbl, 18, Color.WHITE, true, 3)
	pv.add_child(_col_progress_lbl)

	_col_progress_bar = ProgressBar.new()
	_col_progress_bar.min_value = 0
	_col_progress_bar.max_value = GameState.COLLECTION_ITEMS.size()
	_col_progress_bar.value = 6
	_col_progress_bar.show_percentage = false
	_col_progress_bar.custom_minimum_size = Vector2(440, 16)
	pv.add_child(_col_progress_bar)

	var style_col_btn := Button.new()
	style_col_btn.text = "✨ COMPOSE TON STYLE"
	style_col_btn.custom_minimum_size = Vector2(246, 56)
	UITheme.style_cyan_button(style_col_btn, 18, 28)
	style_col_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_switch_view(ScreenView.PROFIL)
	)
	prog_row.add_child(style_col_btn)

	var ret_btn := Button.new()
	ret_btn.text = "RETOUR"
	ret_btn.custom_minimum_size = Vector2(180, 56)
	UITheme.style_gold_button(ret_btn, 22, 28)
	ret_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_switch_view(ScreenView.HOME)
	)
	prog_row.add_child(ret_btn)

	return root

func _refresh_collection() -> void:
	for tk in _col_tab_btns:
		var b: Button = _col_tab_btns[tk]
		if tk == _col_tab:
			UITheme.style_gold_button(b, 18, 16)
		else:
			UITheme.style_button(b, Color(0.18, 0.10, 0.42), Color(0.46, 0.34, 0.82), 16, 18)

	for c in _col_grid.get_children():
		c.queue_free()

	var equipped := GameState.get_equipped_cosmetics()
	for item in GameState.COLLECTION_ITEMS:
		if item["tab"] != _col_tab:
			continue
		var unlocked := GameState.is_collection_item_unlocked(item)
		var icard := PanelContainer.new()
		icard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		icard.custom_minimum_size = Vector2(0, 146)
		if unlocked:
			icard.add_theme_stylebox_override("panel", UITheme.make_panel_style(
				Color(0.22, 0.13, 0.52, 0.96), UITheme.COL_BORDER_GOLD, 18, 3, 12, 8, 6
			))
		else:
			icard.add_theme_stylebox_override("panel", UITheme.make_panel_style(
				Color(0.18, 0.16, 0.28, 0.92), Color(0.46, 0.44, 0.56, 0.72), 18, 2, 12, 8, 2
			))
		_col_grid.add_child(icard)

		var iv := VBoxContainer.new()
		iv.alignment = BoxContainer.ALIGNMENT_CENTER
		iv.add_theme_constant_override("separation", 4)
		icard.add_child(iv)

		var ico_box := CenterContainer.new()
		iv.add_child(ico_box)

		var ico := TextureRect.new()
		var path: String = item["icon"] if unlocked else "res://assets/ui/icon_lock.png"
		if ResourceLoader.exists(path):
			ico.texture = load(path)
		ico.custom_minimum_size = Vector2(52, 52)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico_box.add_child(ico)

		var nl := Label.new()
		nl.text = item["name"]
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UITheme.apply_label_style(nl, 16, Color.WHITE if unlocked else Color(0.74, 0.74, 0.82), true, 3)
		iv.add_child(nl)

		var raw_cos_id: String = str(item.get("cosmetic_id", ""))
		var cos_id: String = CustomizationCatalog.resolve_id(raw_cos_id) if not raw_cos_id.is_empty() else ""
		if unlocked and not cos_id.is_empty():
			var cinfo := GameState.get_cosmetic_by_id(cos_id)
			var cslot: String = str(cinfo.get("slot", "headwear"))
			var is_eq: bool = (str(equipped.get(cslot, "none")) == cos_id)
			var eq_btn := Button.new()
			eq_btn.text = "✓ ÉQUIPÉ" if is_eq else "ÉQUIPER"
			eq_btn.custom_minimum_size = Vector2(120, 30)
			eq_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			if is_eq:
				UITheme.style_green_button(eq_btn, 13, 12)
			else:
				UITheme.style_gold_button(eq_btn, 13, 12)
			eq_btn.pressed.connect(func():
				AudioManager.play_sfx("gift")
				GameState.equip_cosmetic(cslot, cos_id)
				_refresh_all_views()
				_show_toast("%s équipé sur ton héros !" % str(item["name"]))
			)
			iv.add_child(eq_btn)
		else:
			var dl := Label.new()
			dl.text = "Débloqué !" if unlocked else item["desc"]
			dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			UITheme.apply_label_style(dl, 13, Color(0.55, 1.0, 0.68) if unlocked else Color(0.72, 0.70, 0.84), false, 2)
			iv.add_child(dl)

	var u_count := GameState.get_collection_unlock_count()
	var total := GameState.COLLECTION_ITEMS.size()
	_col_progress_lbl.text = "%d / %d DÉBLOQUÉS" % [u_count, total]
	_col_progress_bar.max_value = total
	_col_progress_bar.value = u_count

# ==============================================================================
# 5. RÈGLES & CASES MYSTÈRES SCREEN (3-STEP GUIDE + 8 MYSTERY POWERS)
# ==============================================================================

func _build_rules_view() -> Control:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.visible = false

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 14)
	root.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	vbox.add_child(_make_subscreen_topbar(func(): _switch_view(ScreenView.HOME)))
	vbox.add_child(UITheme.make_banner_header("RÈGLES &", "CASES MYSTÈRES", 28))

	var card := PanelContainer.new()
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		UITheme.COL_PANEL_BG, UITheme.COL_PINK_TOP, 22, 3, 20, 14, 10
	))
	vbox.add_child(card)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 12)
	card.add_child(rv)

	# Sub-tabs: Comment Jouer (3 étapes) | Cases Mystères (8 pouvoirs)
	var rtabs := HBoxContainer.new()
	rtabs.add_theme_constant_override("separation", 12)
	rv.add_child(rtabs)
	for tspec in [["steps", "1. Comment Jouer (3 Étapes)"], ["mystery", "2. Cases Mystères (8 Pouvoirs)"]]:
		var tb := Button.new()
		tb.text = tspec[1]
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, 44)
		var tk: String = tspec[0]
		tb.pressed.connect(func():
			AudioManager.play_sfx("click")
			_rules_tab = tk
			_refresh_rules()
		)
		rtabs.add_child(tb)
		_rules_tab_btns[tk] = tb

	# Panel A: 3-step visual guide
	var steps_row := HBoxContainer.new()
	steps_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	steps_row.add_theme_constant_override("separation", 14)
	rv.add_child(steps_row)
	_rules_steps_panel = steps_row

	var step_defs := [
		["ÉTAPE 1", "Atteins le camp opposé", "res://assets/ui/icon_trophy.png", UITheme.COL_BORDER_GOLD, "Sois le premier joueur à atteindre n'importe quelle case du bord opposé pour décrocher la victoire instantanée !"],
		["ÉTAPE 2", "12 secondes par tour", "res://assets/ui/icon_wall.png", UITheme.COL_CYAN_TOP, "Avance d'une case, pose un mur pour bloquer tes rivaux, ou récupère un de tes murs si tu es à 0 (toujours laisser un chemin)."],
		["ÉTAPE 3", "Cases Cadeaux Mystères", "res://assets/ui/icon_hammer.png", UITheme.COL_PINK_TOP, "Ramasse les cadeaux (?) sur le plateau pour obtenir des pouvoirs et pièges explosifs capables de renverser la partie !"],
	]
	for sd in step_defs:
		var sc := PanelContainer.new()
		sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sc.add_theme_stylebox_override("panel", UITheme.make_panel_style(
			UITheme.COL_PANEL_INNER, sd[3], 20, 3, 16, 14, 6
		))
		steps_row.add_child(sc)

		var scv := VBoxContainer.new()
		scv.alignment = BoxContainer.ALIGNMENT_CENTER
		scv.add_theme_constant_override("separation", 10)
		sc.add_child(scv)

		var badge := Label.new()
		badge.text = sd[0]
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UITheme.apply_label_style(badge, 15, sd[3], true, 2)
		scv.add_child(badge)

		var ico := TextureRect.new()
		if ResourceLoader.exists(sd[2]):
			ico.texture = load(sd[2])
		ico.custom_minimum_size = Vector2(72, 72)
		ico.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		scv.add_child(ico)

		var tl := Label.new()
		tl.text = sd[1]
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UITheme.apply_label_style(tl, 20, Color.WHITE, true, 3)
		scv.add_child(tl)

		var dl := Label.new()
		dl.text = sd[4]
		dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UITheme.apply_label_style(dl, 14, Color(0.90, 0.92, 1.0), false, 2)
		scv.add_child(dl)

	# Panel B: 8 Cases Mystères Showcase (4x2 Grid)
	var m_grid := GridContainer.new()
	m_grid.columns = 4
	m_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	m_grid.add_theme_constant_override("h_separation", 10)
	m_grid.add_theme_constant_override("v_separation", 10)
	rv.add_child(m_grid)
	_rules_mystery_panel = m_grid

	var mystery_defs := [
		["Fumigène Ninja", "res://assets/ui/icon_ninja.png", Color(0.68, 0.42, 1.0), "Disparais totalement de l'arène ! Seul toi vois ton pion pendant 3 mouvements avant de réapparaître !"],
		["Peau de Banane", "res://assets/ui/icon_banana.png", Color(1.0, 0.84, 0.15), "Fait glisser le prochain rival de 3 cases en arrière !"],
		["Trou Noir", "res://assets/ui/icon_blackhole.png", Color(0.78, 0.26, 1.0), "Aspire le rival qui marche dessus jusqu'à 5 cases vers son camp de départ."],
		["Mur Laser", "res://assets/ui/icon_wall.png", Color(0.14, 0.94, 1.0), "Barrière néon gratuite, indestructible au Marteau, active pendant 3 tours !"],
		["Dynamite", "res://assets/ui/icon_dynamite.png", Color(1.0, 0.28, 0.16), "Explose une zone : détruit tous les murs (même Laser) et repousse les rivaux !"],
		["Échange", "res://assets/ui/icon_swap.png", Color(0.18, 0.88, 0.98), "Inverse ta position avec un rival (les joueurs à 1 case de la victoire sont protégés)."],
		["Marteau", "res://assets/ui/icon_hammer.png", Color(1.0, 0.50, 0.14), "Fracasse un mur classique adjacent pour ouvrir un raccourci direct."],
		["Mitrailleuse", "res://assets/ui/icon_turret.png", Color(0.14, 0.88, 0.82), "Tourelle auto qui tire sur tout rival visible à 1 case autour !"],
	]
	for md in mystery_defs:
		var mc := PanelContainer.new()
		mc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		mc.add_theme_stylebox_override("panel", UITheme.make_panel_style(
			UITheme.COL_PANEL_INNER, md[2], 16, 2, 10, 8, 4
		))
		m_grid.add_child(mc)

		var mcv := VBoxContainer.new()
		mcv.alignment = BoxContainer.ALIGNMENT_CENTER
		mcv.add_theme_constant_override("separation", 4)
		mc.add_child(mcv)

		var ico := TextureRect.new()
		if ResourceLoader.exists(md[1]):
			ico.texture = load(md[1])
		ico.custom_minimum_size = Vector2(46, 46)
		ico.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		mcv.add_child(ico)

		var nl := Label.new()
		nl.text = md[0]
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UITheme.apply_label_style(nl, 15, Color.WHITE, true, 2)
		mcv.add_child(nl)

		var dl := Label.new()
		dl.text = md[3]
		dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UITheme.apply_label_style(dl, 12, Color(0.86, 0.90, 1.0), false, 1)
		mcv.add_child(dl)

	var rules_bot := HBoxContainer.new()
	rules_bot.alignment = BoxContainer.ALIGNMENT_CENTER
	rules_bot.add_theme_constant_override("separation", 14)
	vbox.add_child(rules_bot)

	var tut_btn := Button.new()
	tut_btn.text = Localization.t("btn_tutorial", "🎓 TUTORIEL INTERACTIF (45s)")
	tut_btn.custom_minimum_size = Vector2(310, 54)
	UITheme.style_cyan_button(tut_btn, 18, 26)
	tut_btn.pressed.connect(func():
		AudioManager.play_sfx("gift")
		GameState.prepare_tutorial_match()
		_start_loading_to_arena("🎓 TUTORIEL INTERACTIF • 3 ÉTAPES")
	)
	rules_bot.add_child(tut_btn)

	var ret_btn := Button.new()
	ret_btn.text = Localization.t("btn_understood", "C'EST COMPRIS !")
	ret_btn.custom_minimum_size = Vector2(240, 54)
	UITheme.style_gold_button(ret_btn, 22, 28)
	ret_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_switch_view(ScreenView.HOME)
	)
	rules_bot.add_child(ret_btn)

	return root

func _refresh_rules() -> void:
	if _rules_steps_panel == null:
		return
	_rules_steps_panel.visible = (_rules_tab == "steps")
	_rules_mystery_panel.visible = (_rules_tab == "mystery")
	for tk in _rules_tab_btns:
		var b: Button = _rules_tab_btns[tk]
		if tk == _rules_tab:
			UITheme.style_gold_button(b, 17, 16)
		else:
			UITheme.style_button(b, Color(0.18, 0.10, 0.42), Color(0.46, 0.34, 0.82), 16, 17)

# ==============================================================================
# MODALS: PLAY MODE SELECTOR, NOTIFICATIONS, MATCH HISTORY, TOAST
# ==============================================================================

func _build_play_mode_modal() -> void:
	_play_mode_modal = Control.new()
	_play_mode_modal.visible = false
	_play_mode_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_play_mode_modal)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.04, 0.02, 0.14, 0.78)
	_play_mode_modal.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_play_mode_modal.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(840, 0)
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.13, 0.06, 0.34, 0.98), UITheme.COL_BORDER_GOLD, 24, 3, 22, 12, 14
	))
	center.add_child(card)

	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 7)
	card.add_child(mv)

	mv.add_child(UITheme.make_banner_header("CHOISIS", "TON ARÈNE & MODE", 23))

	# Player count selector (2, 3, or 4 players)
	var pc_strip := HBoxContainer.new()
	pc_strip.alignment = BoxContainer.ALIGNMENT_CENTER
	pc_strip.add_theme_constant_override("separation", 8)
	mv.add_child(pc_strip)

	_play_mode_pc_lbl = Label.new()
	_play_mode_pc_lbl.text = "JOUEURS :"
	UITheme.apply_label_style(_play_mode_pc_lbl, 14, Color(0.90, 0.92, 1.0), true, 3)
	pc_strip.add_child(_play_mode_pc_lbl)

	_play_mode_player_btns.clear()
	for pc in [2, 3, 4]:
		var pc_val: int = int(pc)
		var pcb := Button.new()
		pcb.text = "%dJ" % pc_val
		pcb.custom_minimum_size = Vector2(96, 36)
		pcb.pressed.connect(func():
			AudioManager.play_sfx("click")
			GameState.player_count = pc_val
			GameState.set_team_mode("ffa")
			_refresh_play_mode_modal()
		)
		pc_strip.add_child(pcb)
		_play_mode_player_btns[pc_val] = pcb

	_play_mode_team_btn = Button.new()
	_play_mode_team_btn.text = "🤝 2v2 Croisé"
	_play_mode_team_btn.custom_minimum_size = Vector2(138, 36)
	_play_mode_team_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		GameState.set_team_mode("ffa" if GameState.team_mode == "2v2_cross" else "2v2_cross")
		_refresh_play_mode_modal()
	)
	pc_strip.add_child(_play_mode_team_btn)

	_play_mode_camp_btn = Button.new()
	_play_mode_camp_btn.text = "🚩 2v2 Même Camp"
	_play_mode_camp_btn.custom_minimum_size = Vector2(168, 36)
	_play_mode_camp_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		GameState.set_team_mode("ffa" if GameState.team_mode == "2v2_camp" else "2v2_camp")
		_refresh_play_mode_modal()
	)
	pc_strip.add_child(_play_mode_camp_btn)

	# AI Difficulty 4-mode selector (Ligue Auto / Détente / Aléatoire / Grand Maître)
	var diff_strip := HBoxContainer.new()
	diff_strip.alignment = BoxContainer.ALIGNMENT_CENTER
	diff_strip.add_theme_constant_override("separation", 8)
	mv.add_child(diff_strip)

	_play_mode_diff_lbl = Label.new()
	_play_mode_diff_lbl.text = "NIVEAU IA :"
	UITheme.apply_label_style(_play_mode_diff_lbl, 14, Color(0.90, 0.92, 1.0), true, 3)
	diff_strip.add_child(_play_mode_diff_lbl)

	_play_mode_diff_btns.clear()
	for did in ["auto_league", "detente", "chaos", "champion"]:
		var dinfo: Dictionary = GameState.BOT_DIFFICULTIES[did]
		var db := Button.new()
		db.text = str(dinfo["label"])
		db.custom_minimum_size = Vector2(124, 34)
		var did_c: String = did
		db.pressed.connect(func():
			AudioManager.play_sfx("click")
			GameState.set_bot_difficulty(did_c)
			_refresh_play_mode_modal()
		)
		diff_strip.add_child(db)
		_play_mode_diff_btns[did_c] = db

	# Living Arena Toggle (6 Unique Arena Mechanics ON / Pure Classic OFF!) + Quick 45s Tutorial launch
	var mod_strip := HBoxContainer.new()
	mod_strip.alignment = BoxContainer.ALIGNMENT_CENTER
	mod_strip.add_theme_constant_override("separation", 8)
	mv.add_child(mod_strip)

	_play_mode_living_lbl = Label.new()
	_play_mode_living_lbl.text = Localization.t("play_living_arena", "ARÈNE VIVANTE :")
	UITheme.apply_label_style(_play_mode_living_lbl, 14, Color(0.90, 0.92, 1.0), true, 3)
	mod_strip.add_child(_play_mode_living_lbl)

	_play_mode_living_btn = Button.new()
	_play_mode_living_btn.custom_minimum_size = Vector2(264, 34)
	_play_mode_living_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		GameState.arena_modifiers_enabled = not GameState.arena_modifiers_enabled
		_refresh_play_mode_modal()
	)
	mod_strip.add_child(_play_mode_living_btn)

	_play_mode_tut_btn = Button.new()
	_play_mode_tut_btn.text = "🎓 Tutoriel (45s)"
	_play_mode_tut_btn.custom_minimum_size = Vector2(168, 34)
	UITheme.style_cyan_button(_play_mode_tut_btn, 13, 14)
	_play_mode_tut_btn.pressed.connect(func():
		AudioManager.play_sfx("gift")
		_play_mode_modal.visible = false
		if OnlineMultiplayer != null:
			OnlineMultiplayer.leave_room("", false)
		GameState.prepare_tutorial_match()
		_start_loading_to_arena("🎓 TUTORIEL INTERACTIF • 3 ÉTAPES")
	)
	mod_strip.add_child(_play_mode_tut_btn)

	# --- VISUAL ARENA SELECTOR (WORLD + MATCHING PBR BOARD THEME!) ---
	var arena_panel := PanelContainer.new()
	arena_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.09, 0.04, 0.24, 0.92), Color(0.48, 0.36, 0.88, 0.85), 18, 2, 12, 10, 10
	))
	mv.add_child(arena_panel)

	var arena_v := VBoxContainer.new()
	arena_v.add_theme_constant_override("separation", 8)
	arena_panel.add_child(arena_v)

	var a_top := HBoxContainer.new()
	a_top.add_theme_constant_override("separation", 12)
	arena_v.add_child(a_top)

	_play_mode_arena_thumb = TextureRect.new()
	_play_mode_arena_thumb.custom_minimum_size = Vector2(96, 52)
	_play_mode_arena_thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_play_mode_arena_thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	a_top.add_child(_play_mode_arena_thumb)

	_play_mode_arena_desc = Label.new()
	_play_mode_arena_desc.text = "Arène : Ciel Éternel — Marbre céleste & cascades"
	_play_mode_arena_desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_play_mode_arena_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_label_style(_play_mode_arena_desc, 14, Color(0.95, 0.94, 1.0), true, 2)
	a_top.add_child(_play_mode_arena_desc)

	_play_mode_arena_btns.clear()
	var rand_ab := Button.new()
	rand_ab.text = "🎲 Auto (%d)" % ArenaCatalog.get_all_arenas().size()
	rand_ab.custom_minimum_size = Vector2(142, 44)
	rand_ab.pressed.connect(func():
		AudioManager.play_sfx("click")
		GameState.set_selected_arena(ArenaCatalog.RANDOM_ID)
		_refresh_play_mode_modal()
	)
	a_top.add_child(rand_ab)
	_play_mode_arena_btns[ArenaCatalog.RANDOM_ID] = rand_ab

	var a_scroll := ScrollContainer.new()
	a_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a_scroll.custom_minimum_size = Vector2(0, 120)
	a_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	arena_v.add_child(a_scroll)

	var a_grid := GridContainer.new()
	a_grid.columns = 5
	a_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	a_grid.add_theme_constant_override("h_separation", 6)
	a_grid.add_theme_constant_override("v_separation", 6)
	a_scroll.add_child(a_grid)

	for arena in ArenaCatalog.get_all_arenas():
		var aid: String = str(arena["id"])
		var ab := Button.new()
		ab.text = "%s %s" % [str(arena["badge"]), str(arena["short_name"])]
		ab.tooltip_text = "%s — %s" % [str(arena["name"]), str(arena["tagline"])]
		ab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ab.custom_minimum_size = Vector2(0, 42)
		ab.clip_text = true
		ab.pressed.connect(func():
			AudioManager.play_sfx("click")
			GameState.set_selected_arena(aid)
			_refresh_play_mode_modal()
		)
		a_grid.add_child(ab)
		_play_mode_arena_btns[aid] = ab

	var modes_row := HBoxContainer.new()
	modes_row.add_theme_constant_override("separation", 14)
	mv.add_child(modes_row)

	# 1. Partie Rapide (Locale)
	_play_mode_local_btn = Button.new()
	_play_mode_local_btn.text = "PARTIE RAPIDE\n(Locale • 4J)"
	_play_mode_local_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_play_mode_local_btn.custom_minimum_size = Vector2(0, 112)
	UITheme.style_gold_button(_play_mode_local_btn, 21, 22)
	_play_mode_local_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_play_mode_modal.visible = false
		if OnlineMultiplayer != null:
			OnlineMultiplayer.leave_room("", false)
		GameState.game_mode = "local"
		GameState.player_count = clampi(GameState.player_count, 2, 4)
		GameState.powers_enabled = true
		GameState.salon_walls_override = 0
		GameState.clear_ranked_overrides()
		GameState.slot_configs[0]["is_bot"] = false
		GameState.sync_profile_to_slot0()
		GameState.ensure_unique_slot_characters()
		var load_title := "2v2 MÊME CAMP • AZUR vs FLAMME" if GameState.team_mode == "2v2_camp" else ("2v2 CROISÉ • AZUR vs FLAMME" if GameState.team_mode == "2v2_cross" else ("PARTIE RAPIDE • %d JOUEURS" % GameState.player_count))
		_start_loading_to_arena(load_title)
	)
	modes_row.add_child(_play_mode_local_btn)

	# 2. Mode Classé (Monde)
	_play_mode_ranked_btn = Button.new()
	_play_mode_ranked_btn.text = "MODE CLASSÉ\n(Arène • 4J)"
	_play_mode_ranked_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_play_mode_ranked_btn.custom_minimum_size = Vector2(0, 112)
	UITheme.style_cyan_button(_play_mode_ranked_btn, 21, 22)
	_play_mode_ranked_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_play_mode_modal.visible = false
		if SupabaseClient != null and SupabaseClient.is_configured():
			var mm_res := await OnlineMultiplayer.start_ranked_matchmaking(GameState.player_count)
			if not bool(mm_res.get("ok", false)):
				_show_toast("⚠ " + str(mm_res.get("error", "Erreur matchmaking.")))
		else:
			GameState.prepare_ranked_match(GameState.player_count)
			_start_loading_to_arena("MODE CLASSÉ (BOTS) • %d JOUEURS" % GameState.player_count)
	)
	modes_row.add_child(_play_mode_ranked_btn)

	# 3. Création de Salon Assistée (1 CLIC -> Code + Lien direct copiés !)
	_play_mode_salon_btn = Button.new()
	_play_mode_salon_btn.text = "⚡ CRÉER UN SALON\n(1 clic • Lien prêt)"
	_play_mode_salon_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_play_mode_salon_btn.custom_minimum_size = Vector2(0, 112)
	UITheme.style_purple_button(_play_mode_salon_btn, 19, 22)
	_play_mode_salon_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_quick_create_assisted_salon(ScreenView.HOME)
	)
	modes_row.add_child(_play_mode_salon_btn)

	# 4. Combat de Bots (Spectateur)
	_play_mode_bots_btn = Button.new()
	_play_mode_bots_btn.text = "COMBAT DE BOTS  •  Regarder 4 Bots s'affronter seuls"
	_play_mode_bots_btn.custom_minimum_size = Vector2(0, 56)
	UITheme.style_green_button(_play_mode_bots_btn, 18, 22)
	_play_mode_bots_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_play_mode_modal.visible = false
		if OnlineMultiplayer != null:
			OnlineMultiplayer.leave_room("", false)
		GameState.game_mode = "local"
		GameState.player_count = clampi(GameState.player_count, 2, 4)
		GameState.powers_enabled = true
		GameState.salon_walls_override = 0
		GameState.clear_ranked_overrides()
		GameState.set_all_bots_mode(true)
		GameState.sync_profile_to_slot0()
		GameState.ensure_unique_slot_characters()
		_start_loading_to_arena("COMBAT DE BOTS • %d BOTS" % GameState.player_count)
	)
	mv.add_child(_play_mode_bots_btn)

	var lg_row := HBoxContainer.new()
	lg_row.alignment = BoxContainer.ALIGNMENT_CENTER
	lg_row.add_theme_constant_override("separation", 10)
	mv.add_child(lg_row)

	_play_mode_league_lbl = Label.new()
	_play_mode_league_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_label_style(_play_mode_league_lbl, 15, Color(1.0, 0.90, 0.45), true, 2)
	lg_row.add_child(_play_mode_league_lbl)

	var ascent_btn := Button.new()
	ascent_btn.text = "🏆 MON ASCENSION"
	ascent_btn.custom_minimum_size = Vector2(164, 34)
	UITheme.style_gold_button(ascent_btn, 12, 12)
	ascent_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_play_mode_modal.visible = false
		if _ascent_career_modal != null:
			_ascent_career_modal.open_modal()
	)
	lg_row.add_child(ascent_btn)

	var modal_foot := HBoxContainer.new()
	modal_foot.alignment = BoxContainer.ALIGNMENT_CENTER
	modal_foot.add_theme_constant_override("separation", 10)
	mv.add_child(modal_foot)

	var local4_btn := Button.new()
	local4_btn.text = "👥 Même appareil (1–4J)"
	local4_btn.custom_minimum_size = Vector2(228, 42)
	UITheme.style_cyan_button(local4_btn, 14, 18)
	local4_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_play_mode_modal.visible = false
		if _local_party_modal != null:
			_local_party_modal.open_modal(true)
	)
	modal_foot.add_child(local4_btn)

	var adv_salon_btn := Button.new()
	adv_salon_btn.text = "⚙ Salon personnalisé"
	adv_salon_btn.custom_minimum_size = Vector2(204, 42)
	UITheme.style_button(adv_salon_btn, Color(0.18, 0.11, 0.42), Color(0.54, 0.42, 0.90), 18, 14)
	adv_salon_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_play_mode_modal.visible = false
		_switch_view(ScreenView.CREATE_SALON)
	)
	modal_foot.add_child(adv_salon_btn)

	_play_mode_cancel_btn = Button.new()
	_play_mode_cancel_btn.text = "ANNULER"
	_play_mode_cancel_btn.custom_minimum_size = Vector2(146, 42)
	UITheme.style_purple_button(_play_mode_cancel_btn, 15, 18)
	_play_mode_cancel_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_play_mode_modal.visible = false
	)
	modal_foot.add_child(_play_mode_cancel_btn)

func _refresh_play_mode_modal() -> void:
	var n := clampi(GameState.player_count, 2, 4)
	GameState.player_count = n
	if _play_mode_pc_lbl != null:
		_play_mode_pc_lbl.text = Localization.t("play_players", "JOUEURS :")
	if _play_mode_diff_lbl != null:
		_play_mode_diff_lbl.text = Localization.t("play_ai_level", "NIVEAU IA :")
	if _play_mode_living_lbl != null:
		_play_mode_living_lbl.text = Localization.t("play_living_arena", "ARÈNE VIVANTE :")
	if _play_mode_salon_btn != null:
		_play_mode_salon_btn.text = "⚡ CRÉER UN SALON\n(1 clic • Lien prêt)"
	if _play_mode_cancel_btn != null:
		_play_mode_cancel_btn.text = Localization.t("btn_cancel", "ANNULER")
	if _play_mode_tut_btn != null:
		_play_mode_tut_btn.text = "🎓 Tutorial (45s)" if Localization.get_lang() != "Français" else "🎓 Tutoriel (45s)"
	if _play_mode_arena_btns.has(ArenaCatalog.RANDOM_ID):
		(_play_mode_arena_btns[ArenaCatalog.RANDOM_ID] as Button).text = Localization.t("play_random_arena", "🎲 Aléatoire")
	for pc in _play_mode_player_btns:
		var pcb: Button = _play_mode_player_btns[pc]
		pcb.text = "%dJ" % int(pc)
		if int(pc) == n and not GameState.team_mode_2v2:
			UITheme.style_gold_button(pcb, 14, 14)
		else:
			UITheme.style_button(pcb, Color(0.18, 0.11, 0.42), Color(0.45, 0.32, 0.82), 14, 14)
	if _play_mode_team_btn != null:
		if GameState.team_mode == "2v2_cross":
			UITheme.style_green_button(_play_mode_team_btn, 13, 14)
		else:
			UITheme.style_button(_play_mode_team_btn, Color(0.18, 0.11, 0.42), Color(0.28, 0.90, 0.56), 14, 13)
	if _play_mode_camp_btn != null:
		if GameState.team_mode == "2v2_camp":
			UITheme.style_cyan_button(_play_mode_camp_btn, 13, 14)
		else:
			UITheme.style_button(_play_mode_camp_btn, Color(0.18, 0.11, 0.42), Color(0.28, 0.84, 1.0), 14, 13)
	var cur_diff: String = GameState.bot_difficulty
	if not _play_mode_diff_btns.has(cur_diff):
		cur_diff = "auto_league"
	for did_raw in _play_mode_diff_btns:
		var did_s: String = str(did_raw)
		var db: Button = _play_mode_diff_btns[did_raw]
		var dinfo: Dictionary = GameState.BOT_DIFFICULTIES.get(did_s, GameState.BOT_DIFFICULTIES["auto_league"])
		var dcol: Color = dinfo["color"]
		var is_sel_d: bool = (did_s == cur_diff)
		db.text = str(dinfo["label"])
		UITheme.style_button(db, dcol if is_sel_d else Color(0.16, 0.10, 0.40), Color.WHITE if is_sel_d else dcol, 13, 14)
	if _play_mode_living_btn != null:
		if GameState.arena_modifiers_enabled:
			_play_mode_living_btn.text = Localization.t("play_living_on", "⚡ ACTIF (Mécanique d'arène)")
			UITheme.style_green_button(_play_mode_living_btn, 13, 14)
		else:
			_play_mode_living_btn.text = Localization.t("play_living_off", "♟ CLASSIQUE PUR")
			UITheme.style_purple_button(_play_mode_living_btn, 13, 14)
	if _play_mode_local_btn != null:
		_play_mode_local_btn.custom_minimum_size = Vector2(0, 80)
		if GameState.team_mode == "2v2_camp":
			_play_mode_local_btn.text = "2v2 MÊME CAMP\n(2 Bords : AZUR vs FLAMME)"
		elif GameState.team_mode == "2v2_cross":
			_play_mode_local_btn.text = "2v2 CROISÉ\n(4 Camps : AZUR vs FLAMME)"
		else:
			_play_mode_local_btn.text = Localization.tf("play_quick", [n], "PARTIE RAPIDE\n(Locale • %dJ)")
	if _play_mode_ranked_btn != null:
		_play_mode_ranked_btn.custom_minimum_size = Vector2(0, 80)
		_play_mode_ranked_btn.text = Localization.tf("play_ranked", [n], "MODE CLASSÉ\n(Arène • %dJ)")
	if _play_mode_bots_btn != null:
		_play_mode_bots_btn.custom_minimum_size = Vector2(0, 46)
		_play_mode_bots_btn.text = Localization.tf("play_bots", [n], "COMBAT DE BOTS  •  Regarder %d Bots s'affronter seuls")

	# Refresh Visual Arena Selector (World + Matching Board Theme description!)
	var board_themes := {
		"ciel_eternel": "Plateau Travertin & ardoise antique • Temples & cascades célestes",
		"mont_volcanique": "Plateau Basalte cendré & fines braises • Citadelles volcaniques",
		"neo_metropolis": "Plateau Titane sablé & gravures cyan • Tours futuristes",
		"royaume_glace": "Plateau Marbre polaire givré • Cascades glacées & pics alpins",
		"jungle_royale": "Plateau Calcaire maya & mousse naturelle • Temples & cascades",
		"arene_galactique": "Plateau Pierre météorite & filets stellaires • Sanctuaire astral",
		"sanctuaire_sakura": "Plateau Bois laqué & lanternes pagodes • Cerisiers en fleurs & bassin zen",
		"machu_picchu": "Plateau Travertin inca & ardoise andine • Sommets brumeux du Machu Picchu",
		"pyramides_gizeh": "Plateau Grès doré & basalte sombre • Grandes Pyramides & Sphinx de Gizeh",
		"grande_muraille": "Plateau Granit impérial • Grande Muraille & montagnes d'automne",
		"taj_mahal": "Plateau Marbre blanc moghol • Palais du Taj Mahal & bassins à l'aube",
		"paris_eiffel": "Plateau Calcaire haussmannien & fonte • Tour Eiffel, Seine & réverbères",
		"colisee_rome": "Plateau Travertin romain & marbre impérial • Colisée & forum antique",
		"canyon_petra": "Plateau Grès rose nabatéen • Falaises sculptées & cascades de Pétra",
		"cite_steampunk": "Plateau Laiton riveté & fonte victorienne • Engrenages & dirigeables",
		"observatoire_celeste": "Plateau Ardoise étoilée & astrolabes d'or • Dômes astronomiques célestes",
	}
	var sel_aid: String = GameState.selected_arena_id
	for aid_key in _play_mode_arena_btns:
		var ab: Button = _play_mode_arena_btns[aid_key]
		var is_sel := (str(aid_key) == sel_aid)
		if str(aid_key) == ArenaCatalog.RANDOM_ID:
			UITheme.style_button(ab, Color(0.95, 0.72, 0.14) if is_sel else Color(0.20, 0.12, 0.44), Color.WHITE if is_sel else Color(0.55, 0.44, 0.90), 14, 14)
		else:
			var ainfo := ArenaCatalog.get_arena(str(aid_key))
			var ucol: Color = ainfo["ui_color"]
			var uacc: Color = ainfo["ui_accent"]
			UITheme.style_button(ab, ucol if is_sel else ucol.darkened(0.55), uacc if is_sel else ucol, 14, 14)
	if _play_mode_arena_desc != null and _play_mode_arena_thumb != null:
		if sel_aid == ArenaCatalog.RANDOM_ID:
			_play_mode_arena_desc.text = "ARÈNE ALÉATOIRE\nUn des %d mondes 3D animés & son plateau thématique PBR !" % ArenaCatalog.get_all_arenas().size()
			var def_a := ArenaCatalog.get_arena("ciel_eternel")
			ArenaAssetLoader.preload_arena_dict(def_a)
			var def_bp: String = str(def_a["backdrop_path"])
			if ResourceLoader.exists(def_bp):
				_play_mode_arena_thumb.texture = ArenaAssetLoader.get_or_load_texture(def_bp)
		else:
			var a := ArenaCatalog.get_arena(sel_aid)
			ArenaAssetLoader.preload_arena_dict(a)
			var bdesc: String = str(board_themes.get(sel_aid, a["tagline"]))
			var mod_txt: String = ("  |  " + Localization.t("mod_" + sel_aid, "")) if GameState.arena_modifiers_enabled else ""
			_play_mode_arena_desc.text = "%s  %s\n%s%s" % [str(a["badge"]), str(a["name"]).to_upper(), bdesc, mod_txt]
			var bp: String = str(a["backdrop_path"])
			if ResourceLoader.exists(bp):
				_play_mode_arena_thumb.texture = ArenaAssetLoader.get_or_load_texture(bp)

func _update_home_safe_areas() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var sz := vp.get_visible_rect().size
	if sz == _home_last_safe_vp and ArenaInputController.simulated_safe_insets == _home_last_safe_sim:
		return
	_home_last_safe_vp = sz
	_home_last_safe_sim = ArenaInputController.simulated_safe_insets
	var m := ArenaInputController.compute_safe_margins(vp, 18, 12, 18, 0)
	var l := float(m["left"])
	var t := float(m["top"])
	var r := float(m["right"])
	if _home_prof_wrap != null:
		_home_prof_wrap.offset_left = l
		_home_prof_wrap.offset_top = t
		_home_prof_wrap.offset_right = l + 334.0
		_home_prof_wrap.offset_bottom = t + 92.0
	if _home_top_right != null:
		_home_top_right.offset_right = -r
		_home_top_right.offset_left = -r - 550.0
		_home_top_right.offset_top = t
		_home_top_right.offset_bottom = t + 68.0

func _open_play_mode_modal() -> void:
	var snap := GameState.get_league_season_snapshot()
	var stay_txt := (" • Maintien %d" % int(snap["stay_pts"])) if int(snap["stay_pts"]) > 0 else " • Sans relég."
	var st_warn := ""
	if bool(snap.get("is_boss_next_race", false)):
		st_warn = "  ⚔️ BOSS C10 !"
	elif str(snap["status_tag"]) == "blitz_assure":
		st_warn = "  ⚡ BLITZ +3 !"
	elif str(snap["status_tag"]) == "super_saut_assure":
		st_warn = "  ⭐ SUPER-SAUT +2 !"
	elif str(snap["status_tag"]) == "promotion_assuree":
		st_warn = "  ✓ MONTÉE ASSURÉE"
	elif str(snap["status_tag"]) == "danger_relegation":
		st_warn = "  ⚠ DANGER RELÉGATION"
	elif str(snap["status_tag"]) == "sprint_final":
		st_warn = "  🔥 SPRINT FINAL"
	var sh_txt := " • 🛡" if bool(snap.get("arrival_shield", false)) else ""
	_play_mode_league_lbl.text = "%s %s • C%d/10 • %d/%d pts%s%s%s" % [
		str(snap["icon"]), str(snap["display_name"]),
		int(snap["races_played"]), int(snap["points"]), int(snap["promote_pts"]),
		stay_txt, sh_txt, st_warn
	]
	_refresh_play_mode_modal()
	_play_mode_modal.visible = true

func _open_missions_modal(tab: String = "daily") -> void:
	if _missions_rewards_modal != null:
		_missions_rewards_modal.open_modal(tab)

func _build_notifications_modal() -> void:
	_notifications_modal = Control.new()
	_notifications_modal.visible = false
	_notifications_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_notifications_modal)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.04, 0.02, 0.14, 0.80)
	_notifications_modal.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_notifications_modal.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(620, 440)
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.13, 0.06, 0.34, 0.98), UITheme.COL_BORDER_GOLD, 26, 3, 24, 18, 18
	))
	center.add_child(card)

	var nv := VBoxContainer.new()
	nv.add_theme_constant_override("separation", 12)
	card.add_child(nv)

	nv.add_child(UITheme.make_banner_header("CENTRE DE", "NOTIFICATIONS", 26))

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	nv.add_child(scroll)

	_notif_list_box = VBoxContainer.new()
	_notif_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_notif_list_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_notif_list_box)

	var bot := HBoxContainer.new()
	bot.alignment = BoxContainer.ALIGNMENT_CENTER
	bot.add_theme_constant_override("separation", 14)
	nv.add_child(bot)

	var read_btn := Button.new()
	read_btn.text = "TOUT MARQUER LU"
	read_btn.custom_minimum_size = Vector2(210, 48)
	UITheme.style_purple_button(read_btn, 16, 22)
	read_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		GameState.mark_all_notifications_read()
		_refresh_notifications_list()
		_refresh_home()
	)
	bot.add_child(read_btn)

	var close_btn := Button.new()
	close_btn.text = "FERMER"
	close_btn.custom_minimum_size = Vector2(180, 48)
	UITheme.style_gold_button(close_btn, 19, 24)
	close_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_notifications_modal.visible = false
	)
	bot.add_child(close_btn)

func _open_notifications_modal() -> void:
	_refresh_notifications_list()
	_notifications_modal.visible = true

func _refresh_notifications_list() -> void:
	for c in _notif_list_box.get_children():
		c.queue_free()
	for n in GameState.notifications:
		var is_read := bool(n.get("read", false))
		var ncard := PanelContainer.new()
		ncard.add_theme_stylebox_override("panel", UITheme.make_panel_style(
			Color(0.20, 0.11, 0.46, 0.96) if not is_read else Color(0.15, 0.09, 0.34, 0.85),
			UITheme.COL_BORDER_GOLD if not is_read else Color(0.45, 0.36, 0.78, 0.65),
			16, 2, 14, 10, 4
		))
		_notif_list_box.add_child(ncard)

		var nh := HBoxContainer.new()
		nh.add_theme_constant_override("separation", 12)
		ncard.add_child(nh)

		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_theme_constant_override("separation", 2)
		nh.add_child(tv)

		var tl := Label.new()
		tl.text = ("%s  •  %s" % [str(n.get("title", "")), str(n.get("time", ""))])
		UITheme.apply_label_style(tl, 16, Color(1.0, 0.90, 0.36) if not is_read else Color(0.84, 0.84, 0.94), true, 2)
		tv.add_child(tl)

		var bl := Label.new()
		bl.text = str(n.get("body", ""))
		bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UITheme.apply_label_style(bl, 14, Color.WHITE, false, 1)
		tv.add_child(bl)

		var act := str(n.get("action", ""))
		if not act.is_empty():
			var ab := Button.new()
			ab.custom_minimum_size = Vector2(116, 40)
			if act == "join_salon":
				ab.text = "REJOINDRE"
				UITheme.style_green_button(ab, 14, 16)
			elif act == "open_rewards":
				ab.text = "OUVRIR"
				UITheme.style_gold_button(ab, 14, 16)
			elif act == "open_studio" or act == "open_collection":
				ab.text = "VOIR"
				UITheme.style_cyan_button(ab, 14, 16)
			elif act == "open_local4":
				ab.text = "CONFIGURER"
				UITheme.style_green_button(ab, 13, 16)
			else:
				ab.text = "JOUER"
				UITheme.style_gold_button(ab, 14, 16)
			var notif_ref: Dictionary = n
			ab.pressed.connect(func():
				AudioManager.play_sfx("click")
				notif_ref["read"] = true
				_notifications_modal.visible = false
				_refresh_home()
				if act == "join_salon":
					var c_str := str(notif_ref.get("code", "")).strip_edges()
					if not c_str.is_empty():
						_enter_lobby_with_code(c_str)
					else:
						_switch_view(ScreenView.JOIN_SALON)
				elif act == "open_rewards":
					_open_missions_modal("rewards")
				elif act == "open_studio":
					_switch_view(ScreenView.PROFIL)
				elif act == "open_local4":
					if _local_party_modal != null:
						_local_party_modal.open_modal(true)
				elif act == "open_collection":
					_switch_view(ScreenView.COLLECTION)
				else:
					_open_play_mode_modal()
			)
			nh.add_child(ab)

func _build_history_modal() -> void:
	_history_modal = Control.new()
	_history_modal.visible = false
	_history_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_history_modal)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.04, 0.02, 0.14, 0.80)
	_history_modal.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_history_modal.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(660, 460)
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.13, 0.06, 0.34, 0.98), UITheme.COL_CYAN_TOP, 26, 3, 24, 18, 18
	))
	center.add_child(card)

	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 12)
	card.add_child(hv)

	hv.add_child(UITheme.make_banner_header("HISTORIQUE", "DES PARTIES", 26))

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	hv.add_child(scroll)

	_history_list_box = VBoxContainer.new()
	_history_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_history_list_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_history_list_box)

	var close_btn := Button.new()
	close_btn.text = "FERMER"
	close_btn.custom_minimum_size = Vector2(200, 50)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UITheme.style_gold_button(close_btn, 20, 25)
	close_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_history_modal.visible = false
	)
	hv.add_child(close_btn)

func _open_history_modal() -> void:
	for c in _history_list_box.get_children():
		c.queue_free()
	if GameState.match_history.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "Aucune partie enregistrée pour le moment.\nLance une partie pour voir ton historique apparaître ici !"
		empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UITheme.apply_label_style(empty_lbl, 16, Color(0.84, 0.88, 1.0), false, 2)
		_history_list_box.add_child(empty_lbl)
	else:
		for entry in GameState.match_history:
			var won := bool(entry.get("human_won", false))
			var hcard := PanelContainer.new()
			hcard.add_theme_stylebox_override("panel", UITheme.make_panel_style(
				Color(0.14, 0.28, 0.24, 0.94) if won else Color(0.28, 0.10, 0.24, 0.94),
				UITheme.COL_GREEN_TOP if won else UITheme.COL_RED_TOP,
				16, 2, 14, 10, 4
			))
			_history_list_box.add_child(hcard)

			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 12)
			hcard.add_child(row)

			var res_lbl := Label.new()
			res_lbl.text = "VICTOIRE" if won else "DÉFAITE"
			res_lbl.custom_minimum_size = Vector2(105, 0)
			UITheme.apply_label_style(res_lbl, 17, Color(0.55, 1.0, 0.68) if won else Color(1.0, 0.56, 0.58), true, 2)
			row.add_child(res_lbl)

			var info_lbl := Label.new()
			info_lbl.text = "%s  •  Vainqueur : %s  •  %d tours" % [
				str(entry.get("mode_label", "Partie")),
				str(entry.get("winner_name", "Rival")),
				int(entry.get("turns_played", 0)),
			]
			info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			UITheme.apply_label_style(info_lbl, 14, Color.WHITE, false, 2)
			row.add_child(info_lbl)

			var xp_lbl := Label.new()
			xp_lbl.text = "+%d XP" % int(entry.get("xp_gained", 150))
			UITheme.apply_label_style(xp_lbl, 15, Color(1.0, 0.90, 0.36), true, 2)
			row.add_child(xp_lbl)
	_history_modal.visible = true

func _build_toast() -> void:
	_toast_panel = PanelContainer.new()
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast_panel.offset_top = 86
	_toast_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.14, 0.06, 0.36, 0.96), UITheme.COL_BORDER_GOLD, 18, 2, 20, 8, 8
	))
	add_child(_toast_panel)

	_toast_lbl = Label.new()
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_label_style(_toast_lbl, 17, Color(1.0, 0.94, 0.65), true, 3)
	_toast_panel.add_child(_toast_lbl)

func _show_toast(msg: String) -> void:
	_toast_lbl.text = msg
	_toast_panel.visible = true
	_toast_panel.modulate.a = 1.0
	if _toast_tween and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.8)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.35)
	_toast_tween.tween_callback(func(): _toast_panel.visible = false)
