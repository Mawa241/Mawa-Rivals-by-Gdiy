extends PanelContainer
class_name TutorialOverlay

# ==============================================================================
# MAWA RIVALS — INTERACTIVE 3-STEP PLAYABLE TUTORIAL COACH (45 SECONDS)
# Floats cleanly near top-center of GameArena without blocking the 9x9 board.
# Step 1: Move forward (and collect gift)
# Step 2: Place a Wall (with live +N cases tactical preview)
# Step 3: Trigger a Mystery Power (Mur Laser / Fumigène Ninja) -> +100 Coins!
# ==============================================================================

signal skip_requested
signal tutorial_finished

var current_step: int = 1 # 1, 2, 3, or 4 (complete)
var _badge_lbl: Label
var _title_lbl: Label
var _body_lbl: Label
var _skip_btn: Button
var _dots: Array[PanelContainer] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	custom_minimum_size = Vector2(282, 0)
	add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.11, 0.06, 0.34, 0.96), UITheme.COL_BORDER_GOLD, 18, 3, 14, 10, 10
	))
	_build_ui()
	set_step(1)

func _build_ui() -> void:
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 6)
	add_child(outer)

	var top_r := HBoxContainer.new()
	top_r.add_theme_constant_override("separation", 6)
	outer.add_child(top_r)

	_badge_lbl = Label.new()
	_badge_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_label_style(_badge_lbl, 11, Color(0.24, 0.94, 1.0), true, 2)
	top_r.add_child(_badge_lbl)

	var dot_row := HBoxContainer.new()
	dot_row.add_theme_constant_override("separation", 4)
	dot_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_r.add_child(dot_row)
	_dots.clear()
	for _i in range(3):
		var d := PanelContainer.new()
		d.custom_minimum_size = Vector2(14, 6)
		dot_row.add_child(d)
		_dots.append(d)

	_title_lbl = Label.new()
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_label_style(_title_lbl, 15, Color(1.0, 0.90, 0.28), true, 3)
	outer.add_child(_title_lbl)

	_body_lbl = Label.new()
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_label_style(_body_lbl, 12, Color(0.94, 0.96, 1.0), false, 1)
	outer.add_child(_body_lbl)

	_skip_btn = Button.new()
	_skip_btn.text = Localization.t("tut_skip", "Passer")
	_skip_btn.custom_minimum_size = Vector2(96, 32)
	_skip_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	UITheme.style_purple_button(_skip_btn, 12, 12)
	_skip_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		skip_requested.emit()
	)
	outer.add_child(_skip_btn)

func set_step(step_num: int) -> void:
	current_step = clampi(step_num, 1, 4)
	_skip_btn.text = Localization.t("btn_close", "Fermer") if current_step >= 4 else Localization.t("tut_skip", "Passer")
	for i in range(_dots.size()):
		var done_or_now := (i + 1) <= current_step
		var col := Color(0.18, 0.96, 0.42) if (i + 1) < current_step or current_step >= 4 else (Color(1.0, 0.86, 0.16) if (i + 1) == current_step else Color(0.26, 0.20, 0.52))
		_dots[i].add_theme_stylebox_override("panel", UITheme.make_panel_style(col, Color.WHITE if done_or_now else Color(0.45, 0.42, 0.72), 4, 1, 0, 0, 0))

	if current_step == 1:
		_badge_lbl.text = Localization.tf("tut_badge", [1], "🎓 TUTORIEL • ÉTAPE 1 / 3")
		_title_lbl.text = Localization.t("tut_s1_title")
		_body_lbl.text = Localization.t("tut_s1_body")
	elif current_step == 2:
		_badge_lbl.text = Localization.tf("tut_badge", [2], "🎓 TUTORIEL • ÉTAPE 2 / 3")
		_title_lbl.text = Localization.t("tut_s2_title")
		_body_lbl.text = Localization.t("tut_s2_body")
	elif current_step == 3:
		_badge_lbl.text = Localization.tf("tut_badge", [3], "🎓 TUTORIEL • ÉTAPE 3 / 3")
		_title_lbl.text = Localization.t("tut_s3_title")
		_body_lbl.text = Localization.t("tut_s3_body")
	else:
		_badge_lbl.text = "✓ 3 / 3"
		_title_lbl.text = Localization.t("tut_done_title")
		_body_lbl.text = Localization.t("tut_done_body")
		tutorial_finished.emit()
