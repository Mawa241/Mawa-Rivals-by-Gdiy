extends Control
class_name CloudConfigModal

# ==============================================================================
# MAWA RIVALS — SUPABASE CLOUD SERVER CONFIGURATION MODAL
# Zero hardcoded secrets: players/hosts configure their Supabase Project URL +
# Publishable Key (sb_publishable_...), test Auth+DB live, and copy the SQL!
# ==============================================================================

signal config_updated(connected: bool)

var _status_panel: PanelContainer
var _status_lbl: Label
var _url_edit: LineEdit
var _key_edit: LineEdit
var _test_btn: Button
var _clear_btn: Button
var _busy: bool = false

const MIGRATION_SQL_PATH := "res://supabase/migrations/20261225000000_mawa_rivals_multiplayer.sql"

func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.build_theme()
	_build()

func open_modal() -> void:
	_sync_fields()
	visible = true

func _build() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.04, 0.02, 0.14, 0.84)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(720, 0)
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.12, 0.06, 0.34, 0.98), UITheme.COL_CYAN_TOP, 24, 3, 24, 18, 16
	))
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 11)
	card.add_child(v)

	v.add_child(UITheme.make_banner_header("SERVEUR CLOUD", "SUPABASE", 24))

	var intro := Label.new()
	intro.text = "Connecte un projet Supabase (gratuit) pour héberger de vraies parties mondiales en ligne, le matchmaking classé et la synchro profil. Active « Anonymous Sign-Ins » et exécute le SQL ci-dessous."
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_label_style(intro, 13, Color(0.88, 0.92, 1.0), false, 1)
	v.add_child(intro)

	# Live status pill
	_status_panel = PanelContainer.new()
	_status_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.14, 0.10, 0.34, 0.95), Color(0.54, 0.44, 0.90), 14, 2, 14, 8, 2
	))
	v.add_child(_status_panel)

	_status_lbl = Label.new()
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_label_style(_status_lbl, 14, Color(0.90, 0.94, 1.0), true, 2)
	_status_panel.add_child(_status_lbl)

	# Project URL
	var url_lbl := Label.new()
	url_lbl.text = "1. Supabase Project URL"
	UITheme.apply_label_style(url_lbl, 14, Color(1.0, 0.90, 0.32), true, 2)
	v.add_child(url_lbl)

	_url_edit = LineEdit.new()
	_url_edit.placeholder_text = "https://ton-projet.supabase.co"
	_url_edit.custom_minimum_size = Vector2(0, 44)
	_url_edit.add_theme_font_size_override("font_size", 15)
	v.add_child(_url_edit)

	# Publishable Key
	var key_lbl := Label.new()
	key_lbl.text = "2. Publishable Key (sb_publishable_... — JAMAIS service_role !)"
	UITheme.apply_label_style(key_lbl, 14, Color(1.0, 0.90, 0.32), true, 2)
	v.add_child(key_lbl)

	_key_edit = LineEdit.new()
	_key_edit.placeholder_text = "sb_publishable_..."
	_key_edit.custom_minimum_size = Vector2(0, 44)
	_key_edit.add_theme_font_size_override("font_size", 15)
	v.add_child(_key_edit)

	# Helper row: Copy SQL Migration + Clear
	var util_row := HBoxContainer.new()
	util_row.add_theme_constant_override("separation", 10)
	v.add_child(util_row)

	var sql_btn := Button.new()
	sql_btn.text = "📋 COPIER LE SQL DE MIGRATION"
	sql_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sql_btn.custom_minimum_size = Vector2(0, 42)
	UITheme.style_purple_button(sql_btn, 14, 16)
	sql_btn.pressed.connect(_on_copy_sql)
	util_row.add_child(sql_btn)

	_clear_btn = Button.new()
	_clear_btn.text = "🗑 EFFACER"
	_clear_btn.custom_minimum_size = Vector2(138, 42)
	UITheme.style_red_button(_clear_btn, 14, 16)
	_clear_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		SupabaseClient.clear_config()
		_sync_fields()
		_set_status("Configuration effacée. Mode En Ligne Cloud désactivé.", Color(0.86, 0.86, 0.96), Color(0.54, 0.44, 0.90))
		config_updated.emit(false)
	)
	util_row.add_child(_clear_btn)

	# Bottom action row: Close + Test & Connect
	var bot := HBoxContainer.new()
	bot.alignment = BoxContainer.ALIGNMENT_CENTER
	bot.add_theme_constant_override("separation", 14)
	v.add_child(bot)

	var close_btn := Button.new()
	close_btn.text = "FERMER"
	close_btn.custom_minimum_size = Vector2(170, 48)
	UITheme.style_purple_button(close_btn, 17, 22)
	close_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		visible = false
	)
	bot.add_child(close_btn)

	_test_btn = Button.new()
	_test_btn.text = "🔌 TESTER & CONNECTER"
	_test_btn.custom_minimum_size = Vector2(280, 50)
	UITheme.style_gold_button(_test_btn, 18, 24)
	_test_btn.pressed.connect(_on_test_and_connect)
	bot.add_child(_test_btn)

func _sync_fields() -> void:
	_url_edit.text = SupabaseClient.project_url
	_key_edit.text = SupabaseClient.publishable_key
	_clear_btn.visible = SupabaseClient.is_configured()
	if SupabaseClient.is_configured():
		var sess := " (Session active)" if SupabaseClient.has_valid_session() else " (Prêt à tester)"
		_set_status("🟢 Configuré : %s%s" % [SupabaseClient.project_url, sess], Color(0.55, 1.0, 0.72), UITheme.COL_GREEN_TOP)
	else:
		_set_status("⚪ Serveur Supabase non configuré. Utilise le mode 📡 Wi-Fi / LAN en attendant, ou colle tes clés ci-dessous.", Color(0.92, 0.92, 1.0), Color(0.54, 0.44, 0.90))

func _set_status(msg: String, text_col: Color, border_col: Color) -> void:
	_status_lbl.text = msg
	UITheme.apply_label_style(_status_lbl, 13, text_col, true, 2)
	_status_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.12, 0.08, 0.30, 0.96), border_col, 14, 2, 14, 8, 2
	))

func _on_copy_sql() -> void:
	AudioManager.play_sfx("click")
	if not FileAccess.file_exists(MIGRATION_SQL_PATH):
		_set_status("⚠ Fichier SQL introuvable (%s)." % MIGRATION_SQL_PATH, Color(1.0, 0.62, 0.42), UITheme.COL_RED_TOP)
		return
	var f := FileAccess.open(MIGRATION_SQL_PATH, FileAccess.READ)
	if f == null:
		return
	var sql := f.get_as_text()
	f.close()
	DisplayServer.clipboard_set(sql)
	_set_status("📋 SQL copié ! Colle-le dans Supabase → SQL Editor → Run, puis clique sur « Tester & Connecter ».", Color(0.55, 0.96, 1.0), UITheme.COL_CYAN_TOP)

func _on_test_and_connect() -> void:
	if _busy:
		return
	AudioManager.play_sfx("click")
	var save_res := SupabaseClient.save_config(_url_edit.text, _key_edit.text)
	if not bool(save_res.get("ok", false)):
		_set_status("⚠ " + str(save_res.get("error", "Configuration invalide.")), Color(1.0, 0.56, 0.56), UITheme.COL_RED_TOP)
		return

	_busy = true
	_test_btn.disabled = true
	_test_btn.text = "⏳ TEST EN COURS..."
	_set_status("🟡 Connexion à Supabase (Auth Anonyme + Vérification des tables)...", Color(1.0, 0.90, 0.40), UITheme.COL_BORDER_GOLD)

	var test_res := await SupabaseClient.test_connection()
	_busy = false
	_test_btn.disabled = false
	_test_btn.text = "🔌 TESTER & CONNECTER"
	_clear_btn.visible = SupabaseClient.is_configured()

	if bool(test_res.get("ok", false)):
		AudioManager.play_sfx("victory", 0.05, 0.7)
		OnlineMultiplayer.sync_profile_to_cloud()
		_set_status("🟢 " + str(test_res.get("message", "Connecté !")), Color(0.55, 1.0, 0.72), UITheme.COL_GREEN_TOP)
		config_updated.emit(true)
	else:
		_set_status("🔴 " + str(test_res.get("error", "Échec du test.")), Color(1.0, 0.58, 0.58), UITheme.COL_RED_TOP)
		config_updated.emit(false)
