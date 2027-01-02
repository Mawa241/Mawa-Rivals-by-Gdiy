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
const UI_DAY_NIGHT_SHADER: Shader = preload("res://shaders/ui_day_night_backdrop.gdshader")

static var _display_font: FontVariation = null
static var _body_font: FontVariation = null
static var _cached_theme: Theme = null
static var _aaa_tex_cache: Dictionary = {}
static var _aaa_box_cache: Dictionary = {}

static func load_aaa_icon(filename: String) -> Texture2D:
	var full := "res://assets/ui/aaa/" + filename
	if _aaa_tex_cache.has(full):
		return _aaa_tex_cache[full]
	if ResourceLoader.exists(full):
		var tex: Texture2D = load(full)
		_aaa_tex_cache[full] = tex
		return tex
	return null

static func format_number_spaced(val: int) -> String:
	var neg := val < 0
	var s := str(absi(val))
	var out := ""
	var n := s.length()
	for i in range(n):
		if i > 0 and ((n - i) % 3) == 0:
			out += " "
		out += s[i]
	return ("-" + out) if neg else out

static func make_aaa_9slice(
	filename: String,
	margin_h: float = 38.0,
	margin_v: float = 34.0,
	pad_l: float = 16.0,
	pad_t: float = 10.0,
	pad_r: float = 16.0,
	pad_b: float = 12.0
) -> StyleBox:
	var cache_key := "%s_%d_%d_%d_%d_%d_%d" % [filename, int(margin_h), int(margin_v), int(pad_l), int(pad_t), int(pad_r), int(pad_b)]
	if _aaa_box_cache.has(cache_key):
		return _aaa_box_cache[cache_key]
	var tex := load_aaa_icon(filename)
	if tex == null:
		return make_panel_style(COL_PANEL_BG, COL_BORDER_PURPLE, 18, 2, int(pad_l), int(pad_t), 6)
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = margin_h
	sb.texture_margin_right = margin_h
	sb.texture_margin_top = margin_v
	sb.texture_margin_bottom = margin_v
	sb.content_margin_left = pad_l
	sb.content_margin_right = pad_r
	sb.content_margin_top = pad_t
	sb.content_margin_bottom = pad_b
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	_aaa_box_cache[cache_key] = sb
	return sb

static func bind_button_juice(btn: BaseButton, hover_scale: float = 1.03, press_scale: float = 0.96) -> void:
	if btn == null or btn.has_meta("mawa_juice_bound"):
		return
	btn.set_meta("mawa_juice_bound", true)
	var sync_pivot := func() -> void:
		if is_instance_valid(btn):
			btn.pivot_offset = btn.size * 0.5
	var animate_to := func(target_s: float, dur: float, trans: int) -> void:
		if not is_instance_valid(btn) or not btn.is_inside_tree():
			return
		btn.pivot_offset = btn.size * 0.5
		if btn.has_meta("mawa_juice_tween"):
			var prev_tw: Variant = btn.get_meta("mawa_juice_tween")
			if prev_tw is Tween and (prev_tw as Tween).is_valid():
				(prev_tw as Tween).kill()
		var tw := btn.create_tween()
		btn.set_meta("mawa_juice_tween", tw)
		tw.tween_property(btn, "scale", Vector2(target_s, target_s), dur).set_trans(trans).set_ease(Tween.EASE_OUT)
	btn.resized.connect(sync_pivot)
	btn.mouse_entered.connect(func() -> void:
		if not btn.disabled:
			animate_to.call(hover_scale, 0.14, Tween.TRANS_CUBIC)
	)
	btn.mouse_exited.connect(func() -> void:
		animate_to.call(1.0, 0.14, Tween.TRANS_CUBIC)
	)
	btn.button_down.connect(func() -> void:
		if not btn.disabled:
			animate_to.call(press_scale, 0.09, Tween.TRANS_CUBIC)
	)
	btn.button_up.connect(func() -> void:
		var rest := hover_scale if (not btn.disabled and btn.is_hovered()) else 1.0
		animate_to.call(rest, 0.15, Tween.TRANS_BACK)
	)

static func style_aaa_gold_cta(btn: Button, pad_l: float = 20.0, pad_t: float = 10.0, pad_r: float = 20.0, pad_b: float = 16.0) -> void:
	btn.add_theme_stylebox_override("normal", make_aaa_9slice("btn_gold_norm.png", 40.0, 38.0, pad_l, pad_t, pad_r, pad_b))
	btn.add_theme_stylebox_override("hover", make_aaa_9slice("btn_gold_hover.png", 40.0, 38.0, pad_l, pad_t, pad_r, pad_b))
	btn.add_theme_stylebox_override("pressed", make_aaa_9slice("btn_gold_press.png", 40.0, 38.0, pad_l, pad_t + 2.0, pad_r, maxf(8.0, pad_b - 2.0)))
	btn.add_theme_stylebox_override("disabled", make_aaa_9slice("btn_gold_press.png", 40.0, 38.0, pad_l, pad_t, pad_r, pad_b))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.focus_mode = Control.FOCUS_NONE
	bind_button_juice(btn, 1.035, 0.96)

static func style_aaa_purple_cta(btn: Button, pad_l: float = 18.0, pad_t: float = 10.0, pad_r: float = 18.0, pad_b: float = 14.0) -> void:
	btn.add_theme_stylebox_override("normal", make_aaa_9slice("btn_purple_norm.png", 38.0, 36.0, pad_l, pad_t, pad_r, pad_b))
	btn.add_theme_stylebox_override("hover", make_aaa_9slice("btn_purple_hover.png", 38.0, 36.0, pad_l, pad_t, pad_r, pad_b))
	btn.add_theme_stylebox_override("pressed", make_aaa_9slice("btn_purple_press.png", 38.0, 36.0, pad_l, pad_t + 2.0, pad_r, maxf(6.0, pad_b - 2.0)))
	btn.add_theme_stylebox_override("disabled", make_aaa_9slice("btn_purple_press.png", 38.0, 36.0, pad_l, pad_t, pad_r, pad_b))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.focus_mode = Control.FOCUS_NONE
	bind_button_juice(btn, 1.03, 0.96)

static func style_aaa_side_card(btn: Button, gold_accent: bool = false) -> void:
	var norm_tex := "card_side_gold.png" if gold_accent else "card_side_norm.png"
	btn.add_theme_stylebox_override("normal", make_aaa_9slice(norm_tex, 30.0, 26.0, 12.0, 8.0, 14.0, 10.0))
	btn.add_theme_stylebox_override("hover", make_aaa_9slice("card_side_hover.png", 30.0, 26.0, 12.0, 8.0, 14.0, 10.0))
	btn.add_theme_stylebox_override("pressed", make_aaa_9slice("card_side_norm.png", 30.0, 26.0, 12.0, 10.0, 14.0, 8.0))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.focus_mode = Control.FOCUS_NONE
	bind_button_juice(btn, 1.025, 0.965)

static func style_aaa_dock_tab(btn: Button, is_active: bool) -> void:
	if is_active:
		var act := make_aaa_9slice("tab_active_gold.png", 26.0, 22.0, 8.0, 6.0, 8.0, 6.0)
		btn.add_theme_stylebox_override("normal", act)
		btn.add_theme_stylebox_override("hover", act)
		btn.add_theme_stylebox_override("pressed", act)
	else:
		btn.add_theme_stylebox_override("normal", make_aaa_9slice("tab_inactive.png", 26.0, 22.0, 8.0, 6.0, 8.0, 6.0))
		btn.add_theme_stylebox_override("hover", make_aaa_9slice("tab_hover.png", 26.0, 22.0, 8.0, 6.0, 8.0, 6.0))
		btn.add_theme_stylebox_override("pressed", make_aaa_9slice("tab_inactive.png", 26.0, 22.0, 8.0, 8.0, 8.0, 4.0))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.focus_mode = Control.FOCUS_NONE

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
	bind_button_juice(btn, 1.03, 0.96)

static func style_gold_button(btn: Button, font_size: int = 24, radius: int = 24) -> void:
	var pad_h := clampf(float(font_size) * 0.72, 12.0, 22.0)
	var pad_v := clampf(float(font_size) * 0.30, 5.0, 10.0)
	btn.add_theme_stylebox_override("normal", make_aaa_9slice("btn_gold_sm_norm.png", 26.0, 18.0, pad_h, pad_v, pad_h, pad_v + 3.0))
	btn.add_theme_stylebox_override("hover", make_aaa_9slice("btn_gold_sm_hover.png", 26.0, 18.0, pad_h, pad_v, pad_h, pad_v + 3.0))
	btn.add_theme_stylebox_override("pressed", make_aaa_9slice("btn_gold_sm_press.png", 26.0, 18.0, pad_h, pad_v + 2.0, pad_h, pad_v + 1.0))
	btn.add_theme_stylebox_override("disabled", make_pill_style(Color(0.24, 0.20, 0.36, 0.72), Color(0.45, 0.40, 0.60, 0.45), radius, int(pad_h), int(pad_v), 2, 0))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_font_override("font", get_display_font())
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", COL_NAVY_TEXT)
	btn.add_theme_color_override("font_hover_color", Color(0.06, 0.02, 0.18))
	btn.add_theme_color_override("font_pressed_color", Color(0.14, 0.06, 0.30))
	btn.add_theme_color_override("font_disabled_color", Color(0.66, 0.62, 0.78, 0.75))
	btn.add_theme_constant_override("outline_size", 0)
	btn.focus_mode = Control.FOCUS_NONE
	bind_button_juice(btn, 1.035, 0.96)

static func style_purple_button(btn: Button, font_size: int = 20, radius: int = 24) -> void:
	var pad_h := clampf(float(font_size) * 0.72, 12.0, 20.0)
	var pad_v := clampf(float(font_size) * 0.30, 5.0, 10.0)
	btn.add_theme_stylebox_override("normal", make_aaa_9slice("btn_purple_sm_norm.png", 26.0, 18.0, pad_h, pad_v, pad_h, pad_v + 3.0))
	btn.add_theme_stylebox_override("hover", make_aaa_9slice("btn_purple_sm_hover.png", 26.0, 18.0, pad_h, pad_v, pad_h, pad_v + 3.0))
	btn.add_theme_stylebox_override("pressed", make_aaa_9slice("btn_purple_sm_press.png", 26.0, 18.0, pad_h, pad_v + 2.0, pad_h, pad_v + 1.0))
	btn.add_theme_stylebox_override("disabled", make_pill_style(Color(0.20, 0.17, 0.34, 0.72), Color(0.40, 0.35, 0.58, 0.45), radius, int(pad_h), int(pad_v), 2, 0))
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_font_override("font", get_display_font())
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 0.96))
	btn.add_theme_color_override("font_pressed_color", Color(0.92, 0.92, 0.98))
	btn.add_theme_color_override("font_disabled_color", Color(0.65, 0.62, 0.78, 0.75))
	btn.add_theme_constant_override("outline_size", 3)
	btn.add_theme_color_override("font_outline_color", Color(0.06, 0.02, 0.14, 0.88))
	btn.focus_mode = Control.FOCUS_NONE
	bind_button_juice(btn, 1.03, 0.96)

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
	var sb_n := StyleBoxFlat.new()
	sb_n.bg_color = Color(0.14, 0.08, 0.42, 0.95)
	sb_n.border_color = Color(0.64, 0.52, 0.98, 0.94)
	sb_n.set_border_width_all(2)
	sb_n.set_corner_radius_all(diameter / 2)
	sb_n.shadow_color = Color(0.03, 0.01, 0.14, 0.65)
	sb_n.shadow_size = 5
	sb_n.shadow_offset = Vector2(0, 3)
	var sb_h := sb_n.duplicate()
	sb_h.bg_color = Color(0.28, 0.15, 0.68, 0.98)
	sb_h.border_color = COL_BORDER_GOLD
	btn.add_theme_stylebox_override("normal", sb_n)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_n)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_font_override("font", get_display_font())
	btn.add_theme_font_size_override("font_size", 21)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_constant_override("outline_size", 3)
	btn.add_theme_color_override("font_outline_color", Color(0.05, 0.02, 0.16, 0.90))
	btn.focus_mode = Control.FOCUS_NONE
	bind_button_juice(btn, 1.05, 0.94)

static func style_toggle_button(btn: Button, is_on: bool, on_txt: String = "ACTIVÉ", off_txt: String = "DÉSACTIVÉ", font_size: int = 16) -> void:
	if is_on:
		btn.text = on_txt
		style_green_button(btn, font_size, 20)
	else:
		btn.text = off_txt
		style_button(btn, Color(0.22, 0.14, 0.44), Color(0.54, 0.42, 0.84), 20, font_size, true, false)

static func make_qr_code_widget(payload: String, px_size: int = 128) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.custom_minimum_size = Vector2(px_size + 14, px_size + 14)
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.add_theme_stylebox_override("panel", make_panel_style(
		Color(1.0, 1.0, 1.0, 1.0), COL_BORDER_GOLD, 14, 3, 7, 7, 6
	))

	var tex_rect := TextureRect.new()
	tex_rect.texture = QRCodeGenerator.make_qr_texture(payload, maxi(200, px_size * 2), 4)
	tex_rect.custom_minimum_size = Vector2(px_size, px_size)
	tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(tex_rect)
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
	panel.add_theme_stylebox_override("panel", make_aaa_9slice("card_side_gold.png", 28.0, 22.0, 28.0, 8.0, 28.0, 10.0))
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

static func build_stadium_backdrop(parent: Control, dim_alpha: float = 0.0) -> Dictionary:
	var bg_tex := TextureRect.new()
	bg_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists("res://assets/ui/aaa/bg_stadium_aaa.png"):
		bg_tex.texture = load("res://assets/ui/aaa/bg_stadium_aaa.png")
	elif ResourceLoader.exists("res://assets/ui/bg_stadium.png"):
		bg_tex.texture = load("res://assets/ui/bg_stadium.png")
	var bg_mat := ShaderMaterial.new()
	bg_mat.shader = UI_DAY_NIGHT_SHADER
	bg_tex.material = bg_mat
	apply_stadium_time_of_day(bg_mat)
	parent.add_child(bg_tex)

	# Controllable tint overlay: 0.0 on AAA Home screen (100% electric vivid stadium!), ~0.34 on sub-views
	var tint := ColorRect.new()
	tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tint.color = Color(0.06, 0.03, 0.18, clampf(dim_alpha, 0.0, 0.85))
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(tint)
	return {"bg": bg_tex, "tint": tint, "shader_mat": bg_mat}

static func apply_stadium_time_of_day(bg_mat: ShaderMaterial) -> void:
	if bg_mat == null:
		return
	var g := TimeOfDaySystem.sample_stadium_grade()
	bg_mat.set_shader_parameter("day_boost", float(g["day_boost"]))
	bg_mat.set_shader_parameter("sunset_amount", float(g["sunset_amount"]))
	bg_mat.set_shader_parameter("night_amount", float(g["night_amount"]))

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
