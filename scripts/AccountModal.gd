extends Control
class_name AccountModal

# ==============================================================================
# MAWA RIVALS — PLAYER ACCOUNT MODAL (SIGN UP / SIGN IN / CLOUD SYNC)
# Players simply create their MAWA account (Pseudo, Email, Password) or sign in
# to sync cosmetics, coins, trophies, mastery & host online salons — ZERO server
# URL or API key configuration is ever exposed to end users!
# ==============================================================================

signal account_changed

var _tab_mode: String = "signup" # "signup" | "signin"
var _tab_signup_btn: Button
var _tab_signin_btn: Button

var _auth_box: VBoxContainer
var _connected_box: VBoxContainer

var _pseudo_row: VBoxContainer
var _pseudo_edit: LineEdit
var _email_edit: LineEdit
var _pass_edit: LineEdit
var _pass_eye_btn: Button
var _submit_btn: Button

var _conn_title_lbl: Label
var _conn_email_lbl: Label
var _conn_stats_lbl: Label
var _sync_btn: Button
var _logout_btn: Button

var _status_panel: PanelContainer
var _status_lbl: Label
var _close_btn: Button
var _busy: bool = false

func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()

func _unhandled_input(event: InputEvent) -> void:
	if visible and not _busy and event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).keycode == KEY_ESCAPE:
			AudioManager.play_sfx("click")
			visible = false
			get_viewport().set_input_as_handled()

func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.02, 0.12, 0.80)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(540, 0)
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.11, 0.06, 0.30, 0.98), UITheme.COL_BORDER_GOLD, 26, 3, 24, 20, 16
	))
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	card.add_child(v)

	var hdr := HBoxContainer.new()
	v.add_child(hdr)

	var spacer_l := Control.new()
	spacer_l.custom_minimum_size = Vector2(44, 0)
	hdr.add_child(spacer_l)

	var title_wrap := CenterContainer.new()
	title_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title_wrap)
	title_wrap.add_child(UITheme.make_banner_header("COMPTE", "MAWA RIVALS", 23))

	_close_btn = Button.new()
	_close_btn.text = "✕"
	UITheme.style_circle_button(_close_btn, 44)
	_close_btn.pressed.connect(func():
		if _busy:
			return
		AudioManager.play_sfx("click")
		visible = false
	)
	hdr.add_child(_close_btn)

	# --- GUEST / AUTH FORM VIEW ---
	_auth_box = VBoxContainer.new()
	_auth_box.add_theme_constant_override("separation", 10)
	v.add_child(_auth_box)

	var sub_lbl := Label.new()
	sub_lbl.text = "Crée ton compte pour sauvegarder tes skins, trophées, maîtrise et jouer en ligne sur tous tes appareils !"
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_label_style(sub_lbl, 13, Color(0.84, 0.90, 1.0), false, 2)
	_auth_box.add_child(sub_lbl)

	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	_auth_box.add_child(tab_row)

	_tab_signup_btn = Button.new()
	_tab_signup_btn.text = "✨ Créer un compte"
	_tab_signup_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_signup_btn.custom_minimum_size = Vector2(0, 44)
	_tab_signup_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_tab_mode = "signup"
		_refresh_view()
	)
	tab_row.add_child(_tab_signup_btn)

	_tab_signin_btn = Button.new()
	_tab_signin_btn.text = "🔑 Se connecter"
	_tab_signin_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_signin_btn.custom_minimum_size = Vector2(0, 44)
	_tab_signin_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_tab_mode = "signin"
		_refresh_view()
	)
	tab_row.add_child(_tab_signin_btn)

	_pseudo_row = VBoxContainer.new()
	_pseudo_row.add_theme_constant_override("separation", 4)
	_auth_box.add_child(_pseudo_row)
	var p_lbl := Label.new()
	p_lbl.text = "Pseudo en jeu"
	UITheme.apply_label_style(p_lbl, 13, Color(1.0, 0.90, 0.36), true, 2)
	_pseudo_row.add_child(p_lbl)
	_pseudo_edit = LineEdit.new()
	_pseudo_edit.placeholder_text = "Ex: BlueMaster"
	_pseudo_edit.max_length = 20
	_pseudo_edit.custom_minimum_size = Vector2(0, 44)
	_pseudo_edit.add_theme_font_size_override("font_size", 16)
	_pseudo_row.add_child(_pseudo_edit)

	var e_lbl := Label.new()
	e_lbl.text = "Adresse e-mail"
	UITheme.apply_label_style(e_lbl, 13, Color(1.0, 0.90, 0.36), true, 2)
	_auth_box.add_child(e_lbl)
	_email_edit = LineEdit.new()
	_email_edit.placeholder_text = "ton.email@exemple.com"
	_email_edit.custom_minimum_size = Vector2(0, 44)
	_email_edit.add_theme_font_size_override("font_size", 16)
	_auth_box.add_child(_email_edit)

	var pw_lbl := Label.new()
	pw_lbl.text = "Mot de passe (min. 6 caractères)"
	UITheme.apply_label_style(pw_lbl, 13, Color(1.0, 0.90, 0.36), true, 2)
	_auth_box.add_child(pw_lbl)

	var pw_row := HBoxContainer.new()
	pw_row.add_theme_constant_override("separation", 8)
	_auth_box.add_child(pw_row)
	_pass_edit = LineEdit.new()
	_pass_edit.placeholder_text = "••••••••"
	_pass_edit.secret = true
	_pass_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pass_edit.custom_minimum_size = Vector2(0, 44)
	_pass_edit.add_theme_font_size_override("font_size", 16)
	_pass_edit.text_submitted.connect(func(_t: String): _on_submit_pressed())
	pw_row.add_child(_pass_edit)

	_pass_eye_btn = Button.new()
	_pass_eye_btn.text = "👁"
	_pass_eye_btn.tooltip_text = "Afficher / masquer le mot de passe"
	_pass_eye_btn.custom_minimum_size = Vector2(48, 44)
	UITheme.style_purple_button(_pass_eye_btn, 16, 12)
	_pass_eye_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_pass_edit.secret = not _pass_edit.secret
		_pass_eye_btn.text = "👁" if _pass_edit.secret else "🙈"
	)
	pw_row.add_child(_pass_eye_btn)

	_submit_btn = Button.new()
	_submit_btn.text = "✨ CRÉER MON COMPTE"
	_submit_btn.custom_minimum_size = Vector2(0, 52)
	UITheme.style_gold_button(_submit_btn, 18, 22)
	_submit_btn.pressed.connect(_on_submit_pressed)
	_auth_box.add_child(_submit_btn)

	var guest_btn := Button.new()
	guest_btn.text = "Continuer en Invité"
	guest_btn.custom_minimum_size = Vector2(220, 40)
	guest_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UITheme.style_purple_button(guest_btn, 14, 16)
	guest_btn.pressed.connect(func():
		if _busy:
			return
		AudioManager.play_sfx("click")
		visible = false
	)
	_auth_box.add_child(guest_btn)

	# --- CONNECTED ACCOUNT VIEW ---
	_connected_box = VBoxContainer.new()
	_connected_box.visible = false
	_connected_box.add_theme_constant_override("separation", 12)
	v.add_child(_connected_box)

	var info_card := PanelContainer.new()
	info_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.14, 0.24, 0.26, 0.92), Color(0.28, 0.96, 0.62), 18, 2, 16, 12, 8
	))
	_connected_box.add_child(info_card)

	var iv := VBoxContainer.new()
	iv.alignment = BoxContainer.ALIGNMENT_CENTER
	iv.add_theme_constant_override("separation", 4)
	info_card.add_child(iv)

	_conn_title_lbl = Label.new()
	_conn_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_label_style(_conn_title_lbl, 22, Color(0.45, 1.0, 0.68), true, 3)
	iv.add_child(_conn_title_lbl)

	_conn_email_lbl = Label.new()
	_conn_email_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_label_style(_conn_email_lbl, 14, Color(0.86, 0.94, 1.0), false, 2)
	iv.add_child(_conn_email_lbl)

	_conn_stats_lbl = Label.new()
	_conn_stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_label_style(_conn_stats_lbl, 14, Color(1.0, 0.90, 0.40), true, 2)
	iv.add_child(_conn_stats_lbl)

	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 10)
	_connected_box.add_child(act_row)

	_sync_btn = Button.new()
	_sync_btn.text = "☁ SYNCHRONISER"
	_sync_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sync_btn.custom_minimum_size = Vector2(0, 48)
	UITheme.style_cyan_button(_sync_btn, 16, 18)
	_sync_btn.pressed.connect(_on_sync_pressed)
	act_row.add_child(_sync_btn)

	_logout_btn = Button.new()
	_logout_btn.text = "SE DÉCONNECTER"
	_logout_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_logout_btn.custom_minimum_size = Vector2(0, 48)
	UITheme.style_red_button(_logout_btn, 15, 18)
	_logout_btn.pressed.connect(_on_logout_pressed)
	act_row.add_child(_logout_btn)

	# --- STATUS FEEDBACK BAR ---
	_status_panel = PanelContainer.new()
	_status_panel.visible = false
	_status_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.16, 0.08, 0.38, 0.94), UITheme.COL_CYAN_TOP, 14, 2, 12, 8, 4
	))
	v.add_child(_status_panel)

	_status_lbl = Label.new()
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_label_style(_status_lbl, 13, Color.WHITE, true, 2)
	_status_panel.add_child(_status_lbl)

func open_modal(default_tab: String = "signup") -> void:
	_tab_mode = default_tab
	_pseudo_edit.text = GameState.get_player_pseudo()
	_pass_edit.text = ""
	_status_panel.visible = false
	visible = true
	_refresh_view()

func _set_status(msg: String, col: Color = Color(0.86, 0.96, 1.0), border: Color = UITheme.COL_CYAN_TOP) -> void:
	_status_panel.visible = not msg.is_empty()
	_status_lbl.text = msg
	UITheme.apply_label_style(_status_lbl, 13, col, true, 2)
	_status_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.14, 0.08, 0.34, 0.95), border, 14, 2, 12, 8, 4
	))

func _refresh_view() -> void:
	var signed_in := (SupabaseClient != null and SupabaseClient.is_registered_account and SupabaseClient.has_valid_session())
	_auth_box.visible = not signed_in
	_connected_box.visible = signed_in

	if signed_in:
		_conn_title_lbl.text = "✓  %s" % GameState.get_player_pseudo()
		_conn_email_lbl.text = SupabaseClient.account_email
		var trophies := int(GameState.ranked_profile.get("trophies", 120))
		_conn_stats_lbl.text = "Niv. %d  •  %d Coins  •  %d Trophées" % [GameState.get_player_level(), GameState.get_mawa_coins(), trophies]
		_sync_btn.disabled = _busy
		_logout_btn.disabled = _busy
	else:
		var is_up := (_tab_mode == "signup")
		_pseudo_row.visible = is_up
		if is_up:
			UITheme.style_gold_button(_tab_signup_btn, 15, 16)
			UITheme.style_button(_tab_signin_btn, Color(0.18, 0.11, 0.42), Color(0.45, 0.32, 0.82), 15, 16)
			_submit_btn.text = "⏳ CRÉATION..." if _busy else "✨  CRÉER MON COMPTE"
		else:
			UITheme.style_cyan_button(_tab_signin_btn, 15, 16)
			UITheme.style_button(_tab_signup_btn, Color(0.18, 0.11, 0.42), Color(0.45, 0.32, 0.82), 15, 16)
			_submit_btn.text = "⏳ CONNEXION..." if _busy else "🔑  SE CONNECTER"
		_submit_btn.disabled = _busy

func _on_submit_pressed() -> void:
	if _busy:
		return
	if SupabaseClient == null or not SupabaseClient.is_configured():
		_set_status("Les serveurs en ligne MAWA RIVALS sont temporairement indisponibles.", Color(1.0, 0.62, 0.36), Color(1.0, 0.45, 0.22))
		return

	var email := _email_edit.text.strip_edges().to_lower()
	var pw := _pass_edit.text
	var pseudo := _pseudo_edit.text.strip_edges()

	if email.is_empty() or not ("@" in email) or not ("." in email):
		_set_status("Entre une adresse e-mail valide.", Color(1.0, 0.56, 0.48), Color(1.0, 0.34, 0.34))
		return
	if pw.length() < 6:
		_set_status("Le mot de passe doit contenir au moins 6 caractères.", Color(1.0, 0.56, 0.48), Color(1.0, 0.34, 0.34))
		return

	_busy = true
	_refresh_view()
	AudioManager.play_sfx("click")

	if _tab_mode == "signup":
		if pseudo.length() < 2:
			pseudo = GameState.get_player_pseudo()
		_set_status("Création de ton compte MAWA RIVALS...", Color(0.70, 0.96, 1.0))
		var res := await SupabaseClient.register_account(email, pw, pseudo)
		_busy = false
		if not bool(res.get("ok", false)):
			_set_status("⚠ " + str(res.get("error", "Création impossible.")), Color(1.0, 0.52, 0.48), Color(1.0, 0.32, 0.32))
			_refresh_view()
			return
		GameState.player_profile["pseudo"] = pseudo
		GameState.save_player_profile()
		await GameState.sync_profile_to_cloud_now()
		AudioManager.play_sfx("victory", 0.05, 0.80)
		_set_status("✓ Compte créé et profil sauvegardé dans le Cloud !", Color(0.45, 1.0, 0.68), Color(0.32, 0.95, 0.58))
		_refresh_view()
		account_changed.emit()
	else:
		_set_status("Connexion à ton compte MAWA RIVALS...", Color(0.70, 0.96, 1.0))
		var res := await SupabaseClient.sign_in_account(email, pw)
		_busy = false
		if not bool(res.get("ok", false)):
			_set_status("⚠ " + str(res.get("error", "Identifiants invalides.")), Color(1.0, 0.52, 0.48), Color(1.0, 0.32, 0.32))
			_refresh_view()
			return
		var cloud := await SupabaseClient.fetch_cloud_profile()
		if bool(cloud.get("ok", false)) and cloud.get("profile") is Dictionary and not (cloud["profile"] as Dictionary).is_empty():
			GameState.apply_cloud_profile(cloud["profile"])
		else:
			await GameState.sync_profile_to_cloud_now()
		AudioManager.play_sfx("gift")
		_set_status("✓ Connecté ! Ton profil et tes cosmétiques sont synchronisés.", Color(0.45, 1.0, 0.68), Color(0.32, 0.95, 0.58))
		_refresh_view()
		account_changed.emit()

func _on_sync_pressed() -> void:
	if _busy:
		return
	_busy = true
	_refresh_view()
	_set_status("Synchronisation avec le serveur...", Color(0.70, 0.96, 1.0))
	var res := await GameState.sync_profile_to_cloud_now()
	_busy = false
	if bool(res.get("ok", false)):
		AudioManager.play_sfx("gift")
		_set_status("✓ Profil sauvegardé dans le Cloud !", Color(0.45, 1.0, 0.68), Color(0.32, 0.95, 0.58))
	else:
		_set_status("⚠ " + str(res.get("error", "Échec de synchronisation.")), Color(1.0, 0.52, 0.48), Color(1.0, 0.32, 0.32))
	_refresh_view()

func _on_logout_pressed() -> void:
	if _busy:
		return
	AudioManager.play_sfx("click")
	if OnlineMultiplayer != null and OnlineMultiplayer.is_in_room:
		OnlineMultiplayer.leave_room("", false)
	SupabaseClient.sign_out_account()
	_set_status("Déconnecté. Tu joues maintenant en mode Invité.", Color(1.0, 0.90, 0.42), UITheme.COL_BORDER_GOLD)
	_refresh_view()
	account_changed.emit()
