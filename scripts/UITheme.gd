extends RefCounted
class_name UITheme

# --- MAWA RIVALS ELECTRIC STADIUM PALETTE (VIBRANT ARCADE-CINEMATIC!) ---
const COL_BG_DARK := Color(0.06, 0.05, 0.28, 1.0)
const COL_PANEL_BG := Color(0.11, 0.08, 0.44, 0.94)
const COL_PANEL_INNER := Color(0.16, 0.13, 0.56, 0.94)
const COL_BORDER_PURPLE := Color(0.46, 0.52, 1.0, 0.98)
const COL_BORDER_LAVENDER := Color(0.62, 0.72, 1.0, 0.98)
const COL_BORDER_GOLD := Color(1.0, 0.86, 0.14, 1.0)
const COL_NAVY_TEXT := Color(0.08, 0.04, 0.24, 1.0)

const COL_GOLD_BTN := Color(1.0, 0.76, 0.04, 1.0)
const COL_GOLD_TOP := Color(1.0, 0.96, 0.52, 1.0)
const COL_GOLD_BOT := Color(0.88, 0.44, 0.02, 1.0)

const COL_PURPLE_BTN := Color(0.34, 0.20, 0.88, 1.0)
const COL_PURPLE_TOP := Color(0.64, 0.54, 1.0, 1.0)
const COL_PURPLE_BOT := Color(0.18, 0.08, 0.54, 1.0)

const COL_RED_BTN := Color(0.96, 0.16, 0.22, 1.0)
const COL_RED_TOP := Color(1.0, 0.56, 0.48, 1.0)
const COL_RED_BOT := Color(0.62, 0.05, 0.10, 1.0)

const COL_GREEN_BTN := Color(0.10, 0.84, 0.32, 1.0)
const COL_GREEN_TOP := Color(0.56, 1.0, 0.66, 1.0)
const COL_GREEN_BOT := Color(0.04, 0.52, 0.18, 1.0)

const COL_CYAN_BTN := Color(0.06, 0.72, 1.0, 1.0)
const COL_CYAN_TOP := Color(0.62, 0.96, 1.0, 1.0)
const COL_CYAN_BOT := Color(0.04, 0.40, 0.76, 1.0)

const COL_PINK_BTN := Color(0.98, 0.20, 0.68, 1.0)
const COL_PINK_TOP := Color(1.0, 0.68, 0.90, 1.0)
const COL_PINK_BOT := Color(0.62, 0.06, 0.38, 1.0)

static var _display_font: FontVariation = null
static var _body_font: FontVariation = null
static var _cached_theme: Theme = null

static func get_display_font() -> FontVariation:
	if _display_font == null:
		_display_font = FontVariation.new()
		_display_font.base_font = load("res://assets/fonts/LilitaOne-Regular.ttf")
		_display_font.fallbacks = [
			load("res://assets/fonts/NotoSans-Bold.ttf"),
			load("res://assets/fonts/NotoSansSymbols2-Regular.ttf"),
			load("res://assets/fonts/NotoEmoji-Regular.ttf"),
		]
	return _display_font

static func get_body_font() -> FontVariation:
	if _body_font == null:
		_body_font = FontVariation.new()
		_body_font.base_font = load("res://assets/fonts/VarelaRound-Regular.ttf")
		_body_font.fallbacks = [
			load("res://assets/fonts/NotoSans-Bold.ttf"),
			load("res://assets/fonts/NotoSansSymbols2-Regular.ttf"),
			load("res://assets/fonts/NotoEmoji-Regular.ttf"),
		]
	return _body_font

static func make_panel_style(
	bg_color: Color,
	border_color: Color,
	radius: int = 18,
	border_w: int = 2,
	pad_h: int = 14,
	pad_v: int = 10,
	shadow_size: int = 8
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	if shadow_size > 0:
		sb.shadow_color = Color(0.03, 0.01, 0.10, 0.62)
		sb.shadow_size = shadow_size
		sb.shadow_offset = Vector2(0, 4)
	return sb

static func make_pill_style(
	bg_color: Color,
	border_color: Color,
	radius: int = 26,
	pad_h: int = 18,
	pad_v: int = 10,
	bevel_bottom: int = 4,
	shadow_size: int = 6
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.border_width_left = 2
	sb.border_width_right = 2
	sb.border_width_top = 3
	sb.border_width_bottom = maxi(2, bevel_bottom)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	if shadow_size > 0:
		sb.shadow_color = Color(0.03, 0.01, 0.12, 0.65)
		sb.shadow_size = shadow_size
		sb.shadow_offset = Vector2(0, 4)
	return sb

static func style_button(
	btn: Button,
	base_color: Color,
	border_color: Color = Color(1, 1, 1, 0.42),
	radius: int = 20,
	font_size: int = 18,
	use_display_font: bool = true,
	dark_text: bool = false
) -> void:
	var normal := make_pill_style(base_color, border_color, radius, 16, 9, 4, 5)
	var hover := make_pill_style(base_color.lightened(0.14), border_color.lightened(0.24), radius, 16, 9, 5, 8)
	var pressed := make_pill_style(base_color.darkened(0.14), border_color, radius, 16, 10, 2, 2)
	var disabled := make_pill_style(Color(0.20, 0.17, 0.34, 0.72), Color(0.40, 0.35, 0.58, 0.45), radius, 16, 9, 2, 0)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_font_override("font", get_display_font() if use_display_font else get_body_font())
	btn.add_theme_font_size_override("font_size", font_size)
	if dark_text:
		btn.add_theme_color_override("font_color", COL_NAVY_TEXT)
		btn.add_theme_color_override("font_hover_color", Color(0.08, 0.03, 0.22))
		btn.add_theme_color_override("font_pressed_color", Color(0.16, 0.08, 0.36))
		btn.add_theme_color_override("font_disabled_color", Color(0.65, 0.62, 0.78, 0.75))
		btn.add_theme_constant_override("outline_size", 0)
	else:
		btn.add_theme_color_override("font_color", Color.WHITE)
		btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 0.94))
		btn.add_theme_color_override("font_pressed_color", Color(0.92, 0.92, 0.98))
		btn.add_theme_color_override("font_disabled_color", Color(0.65, 0.62, 0.78, 0.75))
		btn.add_theme_constant_override("outline_size", 3)
		btn.add_theme_color_override("font_outline_color", Color(0.06, 0.02, 0.14, 0.88))
	btn.focus_mode = Control.FOCUS_NONE

static func style_gold_button(btn: Button, font_size: int = 24, radius: int = 24) -> void:
	style_button(btn, COL_GOLD_BTN, COL_GOLD_TOP, radius, font_size, true, true)

static func style_purple_button(btn: Button, font_size: int = 20, radius: int = 24) -> void:
	style_button(btn, COL_PURPLE_BTN, COL_PURPLE_TOP, radius, font_size, true, false)

static func style_red_button(btn: Button, font_size: int = 20, radius: int = 24) -> void:
	style_button(btn, COL_RED_BTN, COL_RED_TOP, radius, font_size, true, false)

static func style_green_button(btn: Button, font_size: int = 18, radius: int = 22) -> void:
	style_button(btn, COL_GREEN_BTN, COL_GREEN_TOP, radius, font_size, true, false)

static func style_cyan_button(btn: Button, font_size: int = 18, radius: int = 20) -> void:
	style_button(btn, COL_CYAN_BTN, COL_CYAN_TOP, radius, font_size, true, false)

static func get_scaled_font_size(base_size: int) -> int:
	var scale_mult := 1.0
	if Engine.has_singleton("GameState"):
		pass
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		var gs := tree.root.get_node_or_null("GameState")
		if gs != null and bool(gs.app_settings.get("large_text", false)):
			scale_mult = 1.15
	return int(roundf(float(base_size) * scale_mult))

static func style_circle_button(btn: Button, diameter: int = 52) -> void:
	btn.custom_minimum_size = Vector2(diameter, diameter)
	style_button(btn, Color(0.28, 0.14, 0.66, 0.96), COL_BORDER_LAVENDER, diameter / 2, 22, true, false)

static func style_toggle_button(btn: Button, is_on: bool, on_txt: String = "ACTIVÉ", off_txt: String = "DÉSACTIVÉ", font_size: int = 16) -> void:
	if is_on:
		btn.text = on_txt
		style_green_button(btn, font_size, 20)
	else:
		btn.text = off_txt
		style_button(btn, Color(0.22, 0.14, 0.44), Color(0.54, 0.42, 0.84), 20, font_size, true, false)

static func make_qr_code_widget(code: String, px_size: int = 112) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(px_size + 16, px_size + 16)
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.add_theme_stylebox_override("panel", make_panel_style(
		Color(0.98, 0.98, 1.0, 1.0), COL_BORDER_GOLD, 14, 3, 8, 8, 6
	))

	var grid := GridContainer.new()
	grid.columns = 9
	grid.add_theme_constant_override("h_separation", 1)
	grid.add_theme_constant_override("v_separation", 1)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(grid)

	var cell_px := maxi(6, int(px_size / 9))
	var seed_hash := code.hash()
	for r in range(9):
		for c in range(9):
			var filled := false
			var in_tl := (r < 3 and c < 3)
			var in_tr := (r < 3 and c >= 6)
			var in_bl := (r >= 6 and c < 3)
			if in_tl or in_tr or in_bl:
				var lr := r if r < 3 else r - 6
				var lc := c if c < 3 else c - 6
				filled = (lr == 0 or lr == 2 or lc == 0 or lc == 2 or (lr == 1 and lc == 1))
			else:
				var bit_idx := (r * 9 + c) % 30
				filled = (((seed_hash >> bit_idx) + r * 3 + c * 5) % 2) == 0
			var cell := ColorRect.new()
			cell.custom_minimum_size = Vector2(cell_px, cell_px)
			cell.color = Color(0.08, 0.04, 0.22, 1.0) if filled else Color(0.98, 0.98, 1.0, 1.0)
			cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
			grid.add_child(cell)
	return frame

static func apply_label_style(
	lbl: Label,
	font_size: int = 18,
	color: Color = Color.WHITE,
	use_display_font: bool = false,
	outline_size: int = 3
) -> void:
	lbl.add_theme_font_override("font", get_display_font() if use_display_font else get_body_font())
	lbl.add_theme_font_size_override("font_size", get_scaled_font_size(font_size))
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_constant_override("outline_size", outline_size)
	lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.02, 0.14, 0.90))

static func make_banner_header(white_part: String, gold_part: String = "", font_size: int = 30) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.add_theme_stylebox_override("panel", make_panel_style(
		Color(0.11, 0.05, 0.28, 0.96),
		COL_BORDER_GOLD,
		16, 3, 28, 8, 10
	))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)

	if not white_part.is_empty():
		var l1 := Label.new()
		l1.text = white_part
		apply_label_style(l1, font_size, Color.WHITE, true, 5)
		row.add_child(l1)
	if not gold_part.is_empty():
		var l2 := Label.new()
		l2.text = gold_part
		apply_label_style(l2, font_size, Color(1.0, 0.86, 0.20), true, 5)
		row.add_child(l2)
	return panel

static func build_stadium_backdrop(parent: Control) -> TextureRect:
	var bg_tex := TextureRect.new()
	bg_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists("res://assets/ui/bg_stadium.png"):
		bg_tex.texture = load("res://assets/ui/bg_stadium.png")
	parent.add_child(bg_tex)

	# Subtle dark vignette tint so crisp neon panels pop cleanly
	var tint := ColorRect.new()
	tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tint.color = Color(0.08, 0.03, 0.20, 0.26)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(tint)
	return bg_tex

static func build_theme() -> Theme:
	if _cached_theme != null:
		return _cached_theme
	var t := Theme.new()
	t.default_font = get_body_font()
	t.default_font_size = 16

	t.set_stylebox("panel", "PanelContainer", make_panel_style(
		COL_PANEL_BG,
		COL_BORDER_PURPLE,
		20, 2, 14, 10, 8
	))

	var pb_bg := StyleBoxFlat.new()
	pb_bg.bg_color = Color(0.08, 0.05, 0.20, 0.96)
	pb_bg.set_corner_radius_all(10)
	pb_bg.border_color = Color(0.50, 0.34, 0.90, 0.72)
	pb_bg.set_border_width_all(2)
	t.set_stylebox("background", "ProgressBar", pb_bg)

	var pb_fill := StyleBoxFlat.new()
	pb_fill.bg_color = Color(0.22, 0.88, 1.0)
	pb_fill.set_corner_radius_all(8)
	t.set_stylebox("fill", "ProgressBar", pb_fill)

	var le_norm := make_panel_style(Color(0.11, 0.06, 0.28, 0.96), COL_BORDER_PURPLE, 14, 2, 14, 8, 2)
	var le_focus := make_panel_style(Color(0.15, 0.08, 0.36, 0.98), COL_BORDER_GOLD, 14, 2, 14, 8, 4)
	t.set_stylebox("normal", "LineEdit", le_norm)
	t.set_stylebox("focus", "LineEdit", le_focus)
	t.set_font("font", "LineEdit", get_display_font())
	t.set_font_size("font_size", "LineEdit", 20)
	t.set_color("font_color", "LineEdit", Color.WHITE)
	t.set_color("font_placeholder_color", "LineEdit", Color(0.68, 0.62, 0.86, 0.80))

	_cached_theme = t
	return t
