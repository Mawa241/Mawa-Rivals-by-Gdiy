extends Control
class_name SpeechBubble3D

# Compact comic-book/manga speech bubble anchored directly above the speaking 3D character's head
const TAIL_HEIGHT: float = 13.0
const TOP_OVERHANG: float = 16.0
const LEFT_OVERHANG: float = 8.0
const RIGHT_OVERHANG: float = 18.0
const AVATAR_DIAM: float = 56.0
const PAWN_SCENE: PackedScene = preload("res://scenes/Pawn3D.tscn")
const STUDIO_IBL := preload("res://characters/core/MawaStudioIBL.gd")

const BODY_TEXT_COLOR: Color = Color(0.05, 0.07, 0.16, 1.0)
const SPARK_YELLOW: Color = Color(1.0, 0.87, 0.12, 1.0)
const SPARK_ORANGE: Color = Color(1.0, 0.62, 0.04, 1.0)
const SPARK_HIGHLIGHT: Color = Color(1.0, 0.97, 0.68, 0.95)

static var _bold_sans_font: FontVariation = null

var _content_box: VBoxContainer
var _text_lbl: Label
var _timer_bar: _GlowingTimerBar

var _name_pill: PanelContainer
var _name_lbl: Label

var _avatar_root: Control
var _avatar_clip: Panel
var _portrait_tex: TextureRect
var _portrait_3d_container: SubViewportContainer
var _portrait_3d_vp: SubViewport
var _portrait_3d_pawn: Pawn3D
var _portrait_3d_char_id: String = ""
var _mood_badge: _MoodIconBadge
var _avatar_ring: _AvatarRingOverlay

var _sparks_overlay: _ComicSparksOverlay

var _card_rect: Rect2 = Rect2(26.0, TOP_OVERHANG, 150.0, 48.0)
var _avatar_center: Vector2 = Vector2(LEFT_OVERHANG + AVATAR_DIAM * 0.5, TOP_OVERHANG + 24.0)
var _tail_offset_x: float = 92.0
var _tail_lean_x: float = 0.0
var _tail_drop_y: float = TAIL_HEIGHT
var _palette: Dictionary = {}
var _has_portrait: bool = true
var _spark_time: float = 0.0
var _tween: Tween

static func _get_bold_sans() -> FontVariation:
	if _bold_sans_font == null:
		_bold_sans_font = FontVariation.new()
		_bold_sans_font.base_font = load("res://assets/fonts/NotoSans-Bold.ttf")
		_bold_sans_font.fallbacks = [
			load("res://assets/fonts/NotoSansSymbols2-Regular.ttf"),
			load("res://assets/fonts/NotoEmoji-Regular.ttf"),
		]
	return _bold_sans_font

func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_palette = _palette_for_player("bleu", Color(0.14, 0.62, 1.0))
	_build_ui()

func _exit_tree() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()

func _process(delta: float) -> void:
	if not visible:
		return
	_spark_time += delta
	if _sparks_overlay != null:
		_sparks_overlay.spark_time = _spark_time
		_sparks_overlay.queue_redraw()

func _palette_for_player(char_id: String, accent_col: Color) -> Dictionary:
	match char_id:
		"bleu":
			return {
				"border_main": Color(0.08, 0.48, 1.0, 1.0),
				"glow_outer": Color(0.18, 0.86, 1.0, 1.0),
				"badge_bg": Color(0.06, 0.27, 0.70, 1.0),
				"badge_hi": Color(0.24, 0.66, 1.0, 1.0),
				"card_bot": Color(0.90, 0.95, 1.0, 0.99),
				"bar_left": Color(0.18, 0.88, 1.0, 1.0),
				"bar_right": Color(0.10, 0.36, 0.88, 1.0),
				"avatar_bg": Color(0.16, 0.68, 1.0, 1.0),
			}
		"rouge":
			return {
				"border_main": Color(0.96, 0.16, 0.24, 1.0),
				"glow_outer": Color(1.0, 0.46, 0.34, 1.0),
				"badge_bg": Color(0.68, 0.07, 0.16, 1.0),
				"badge_hi": Color(1.0, 0.42, 0.48, 1.0),
				"card_bot": Color(1.0, 0.92, 0.93, 0.99),
				"bar_left": Color(1.0, 0.54, 0.32, 1.0),
				"bar_right": Color(0.86, 0.08, 0.18, 1.0),
				"avatar_bg": Color(0.98, 0.26, 0.28, 1.0),
			}
		"vert":
			return {
				"border_main": Color(0.10, 0.78, 0.30, 1.0),
				"glow_outer": Color(0.32, 1.0, 0.52, 1.0),
				"badge_bg": Color(0.06, 0.46, 0.18, 1.0),
				"badge_hi": Color(0.34, 0.92, 0.48, 1.0),
				"card_bot": Color(0.90, 0.99, 0.93, 0.99),
				"bar_left": Color(0.38, 1.0, 0.52, 1.0),
				"bar_right": Color(0.06, 0.60, 0.22, 1.0),
				"avatar_bg": Color(0.18, 0.84, 0.34, 1.0),
			}
		"jaune":
			return {
				"border_main": Color(0.95, 0.65, 0.04, 1.0),
				"glow_outer": Color(1.0, 0.90, 0.26, 1.0),
				"badge_bg": Color(0.74, 0.42, 0.02, 1.0),
				"badge_hi": Color(1.0, 0.84, 0.24, 1.0),
				"card_bot": Color(1.0, 0.97, 0.88, 0.99),
				"bar_left": Color(1.0, 0.90, 0.22, 1.0),
				"bar_right": Color(0.88, 0.50, 0.02, 1.0),
				"avatar_bg": Color(1.0, 0.80, 0.14, 1.0),
			}
		"noir":
			return {
				"border_main": Color(0.14, 0.14, 0.20, 1.0),
				"glow_outer": Color(1.0, 0.82, 0.20, 1.0),
				"badge_bg": Color(0.10, 0.10, 0.16, 1.0),
				"badge_hi": Color(1.0, 0.82, 0.22, 1.0),
				"card_bot": Color(0.92, 0.92, 0.96, 0.99),
				"bar_left": Color(1.0, 0.84, 0.22, 1.0),
				"bar_right": Color(0.24, 0.24, 0.34, 1.0),
				"avatar_bg": Color(0.16, 0.16, 0.22, 1.0),
			}
		"blanc":
			return {
				"border_main": Color(0.46, 0.56, 0.78, 1.0),
				"glow_outer": Color(1.0, 0.88, 0.38, 1.0),
				"badge_bg": Color(0.22, 0.28, 0.44, 1.0),
				"badge_hi": Color(1.0, 0.86, 0.32, 1.0),
				"card_bot": Color(0.95, 0.96, 1.0, 0.99),
				"bar_left": Color(1.0, 0.86, 0.30, 1.0),
				"bar_right": Color(0.42, 0.52, 0.74, 1.0),
				"avatar_bg": Color(0.84, 0.88, 0.96, 1.0),
			}
		"gris_anthracite":
			return {
				"border_main": Color(0.32, 0.34, 0.42, 1.0),
				"glow_outer": Color(0.72, 0.76, 0.86, 1.0),
				"badge_bg": Color(0.18, 0.20, 0.26, 1.0),
				"badge_hi": Color(0.72, 0.76, 0.86, 1.0),
				"card_bot": Color(0.92, 0.93, 0.96, 0.99),
				"bar_left": Color(0.74, 0.78, 0.88, 1.0),
				"bar_right": Color(0.28, 0.30, 0.38, 1.0),
				"avatar_bg": Color(0.32, 0.34, 0.40, 1.0),
			}
		_:
			var safe_border := accent_col
			if safe_border.get_luminance() > 0.82:
				safe_border = safe_border.darkened(0.22)
			return {
				"border_main": safe_border,
				"glow_outer": accent_col.lightened(0.32),
				"badge_bg": accent_col.darkened(0.42),
				"badge_hi": accent_col.lightened(0.25),
				"card_bot": Color(0.95, 0.96, 1.0, 0.99),
				"bar_left": accent_col.lightened(0.28),
				"bar_right": accent_col.darkened(0.22),
				"avatar_bg": accent_col,
			}

func _build_ui() -> void:
	# 1. Compact content column inside the comic pill
	_content_box = VBoxContainer.new()
	_content_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content_box.add_theme_constant_override("separation", 3)
	add_child(_content_box)

	# Bold punchy 1-4 word dialogue text
	_text_lbl = Label.new()
	_text_lbl.text = ""
	_text_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	_text_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text_lbl.add_theme_font_override("font", _get_bold_sans())
	_text_lbl.add_theme_font_size_override("font_size", 17)
	_text_lbl.add_theme_color_override("font_color", BODY_TEXT_COLOR)
	_content_box.add_child(_text_lbl)

	# Thin glowing timer bar at bottom of bubble
	_timer_bar = _GlowingTimerBar.new()
	_timer_bar.custom_minimum_size = Vector2(72, 5)
	_timer_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_timer_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content_box.add_child(_timer_bar)

	# 2. Compact overlapping colored speaker name pill at top-left
	_name_pill = PanelContainer.new()
	_name_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_name_pill)

	_name_lbl = Label.new()
	_name_lbl.text = "Bleu"
	_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_lbl.add_theme_font_override("font", _get_bold_sans())
	_name_lbl.add_theme_font_size_override("font_size", 11)
	_name_lbl.add_theme_color_override("font_color", Color.WHITE)
	_name_lbl.add_theme_constant_override("outline_size", 2)
	_name_lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.06, 0.18, 0.55))
	_name_pill.add_child(_name_lbl)

	# 3. Expressive Live 3D Talking Face-Cam Portrait overlapping the left edge (with crisp 2D fallback!)
	_avatar_root = Control.new()
	_avatar_root.custom_minimum_size = Vector2(AVATAR_DIAM, AVATAR_DIAM)
	_avatar_root.size = Vector2(AVATAR_DIAM, AVATAR_DIAM)
	_avatar_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_avatar_root)

	_avatar_clip = Panel.new()
	_avatar_clip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_avatar_clip.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	_avatar_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_avatar_root.add_child(_avatar_clip)

	_portrait_tex = TextureRect.new()
	_portrait_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_portrait_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var inset := -AVATAR_DIAM * 0.10
	_portrait_tex.position = Vector2(inset, inset)
	_portrait_tex.size = Vector2(AVATAR_DIAM - inset * 2.0, AVATAR_DIAM - inset * 2.0)
	_avatar_clip.add_child(_portrait_tex)

	# Embedded reusable Live 3D Face-Cam SubViewport (renders ONLY while dialogue bubble is visible!)
	_portrait_3d_container = SubViewportContainer.new()
	_portrait_3d_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_portrait_3d_container.stretch = true
	_portrait_3d_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_avatar_clip.add_child(_portrait_3d_container)

	_portrait_3d_vp = SubViewport.new()
	_portrait_3d_vp.transparent_bg = true
	_portrait_3d_vp.own_world_3d = true
	_portrait_3d_vp.use_taa = false
	var fq := str(GameState.app_settings.get("fx_quality", "medium")) if GameState != null else "medium"
	GraphicsQualityManager.apply_to_subviewport(_portrait_3d_vp, 128, fq)
	_portrait_3d_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_portrait_3d_container.add_child(_portrait_3d_vp)

	var p_root := Node3D.new()
	_portrait_3d_vp.add_child(p_root)

	var p_we := WorldEnvironment.new()
	var p_env := Environment.new()
	p_env.background_mode = Environment.BG_CLEAR_COLOR
	p_env.sky = STUDIO_IBL.get_studio_hdr_sky()
	p_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	p_env.ambient_light_energy = 0.28
	p_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	p_env.ssao_enabled = false
	p_env.ssil_enabled = false
	p_env.glow_enabled = false
	p_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	p_env.tonemap_exposure = 0.94
	p_we.environment = p_env
	p_root.add_child(p_we)

	var p_key := DirectionalLight3D.new()
	p_key.light_color = Color(1.0, 0.975, 0.93)
	p_key.light_energy = 1.28
	p_key.rotation_degrees = Vector3(-28, 32, 0)
	p_root.add_child(p_key)

	var p_rim := DirectionalLight3D.new()
	p_rim.light_color = Color(0.84, 0.93, 1.0)
	p_rim.light_energy = 0.42
	p_rim.rotation_degrees = Vector3(-16, -145, 0)
	p_root.add_child(p_rim)

	var p_cam := Camera3D.new()
	p_cam.fov = 24.0
	p_cam.look_at_from_position(Vector3(0.0, 0.62, 2.22), Vector3(0.0, 0.57, 0.0), Vector3.UP)
	p_cam.current = true
	p_root.add_child(p_cam)

	_portrait_3d_pawn = PAWN_SCENE.instantiate()
	_portrait_3d_pawn.rotation.y = -0.18
	p_root.add_child(_portrait_3d_pawn)

	_avatar_ring = _AvatarRingOverlay.new()
	_avatar_ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_avatar_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_avatar_root.add_child(_avatar_ring)

	# Crisp colorful custom-drawn vector comic mood badge at bottom-right of 3D portrait (ZERO monochrome emoji fonts!)
	_mood_badge = _MoodIconBadge.new()
	_mood_badge.custom_minimum_size = Vector2(22, 22)
	_mood_badge.size = Vector2(22, 22)
	_mood_badge.position = Vector2(AVATAR_DIAM - 18.0, AVATAR_DIAM - 18.0)
	_mood_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mood_badge.visible = false
	_avatar_root.add_child(_mood_badge)

	# 4. 3 compact yellow comic/manga accent sparks at the top-right
	_sparks_overlay = _ComicSparksOverlay.new()
	_sparks_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sparks_overlay)

func _make_name_pill_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = _palette["badge_bg"]
	sb.border_color = _palette["badge_hi"]
	sb.border_width_top = 2
	sb.border_width_left = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.set_corner_radius_all(11)
	sb.content_margin_left = 11
	sb.content_margin_right = 11
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	sb.shadow_color = Color(0.02, 0.04, 0.14, 0.45)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 2)
	return sb

func _make_avatar_clip_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = _palette["avatar_bg"]
	sb.set_corner_radius_all(int(AVATAR_DIAM * 0.5))
	return sb

func _compact_dialogue_text(raw: String) -> String:
	# STRICT 1-LINE MAX GUARANTEE: crisp, punchy single-line comic phrasing (<= 34 chars!)
	var s := raw.replace("\n", " ").strip_edges()
	while s.find("  ") >= 0:
		s = s.replace("  ", " ")
	if s.length() <= 34:
		return s
	var cut := s.rfind(" ", 32)
	if cut < 18:
		cut = 32
	return s.substr(0, cut).strip_edges().trim_suffix(",").trim_suffix(";") + "…"

func _mood_glyph_for_expr(expr: String) -> String:
	match expr:
		"angry":
			return "💢"
		"smug":
			return "😏"
		"surprised":
			return "❗"
		"cry":
			return "💧"
		"dizzy":
			return "💫"
		"pout":
			return "😤"
		_:
			return "😄"

func show_message(
	speaker_name: String,
	accent_col: Color,
	_tag_text: String,
	_tag_col: Color,
	body_text: String,
	_border_col: Color,
	_queue_count: int,
	char_id: String = "",
	expr: String = "happy",
	_preferred_side: String = "",
	cosmetics: Dictionary = {}
) -> void:
	_palette = _palette_for_player(char_id, accent_col)
	_spark_time = 0.0

	# Compact speaker pill
	_name_lbl.text = speaker_name
	_name_pill.add_theme_stylebox_override("panel", _make_name_pill_style())
	_name_pill.reset_size()

	# Live 3D Talking Close-Up Face-Cam Portrait (uses ultra-light cached 3D portrait on Eco/Low mode!)
	_has_portrait = false
	var low_mode := (GameState != null and GraphicsQualityManager.is_performance(str(GameState.app_settings.get("fx_quality", GraphicsQualityManager.PROFILE_HIGH_QUALITY))))
	var cached_p := PortraitCache3D.get_cached_portrait(char_id) if (low_mode and not char_id.is_empty()) else null
	if low_mode and cached_p != null:
		_portrait_tex.texture = cached_p
		_portrait_tex.visible = true
		if _portrait_3d_container != null:
			_portrait_3d_container.visible = false
		if _portrait_3d_vp != null:
			_portrait_3d_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_has_portrait = true
	elif not char_id.is_empty() and _portrait_3d_pawn != null:
		var ch := GameState.get_character_by_id(char_id)
		var eff_cos := cosmetics if not cosmetics.is_empty() else GameState.get_default_outfit_for_char(char_id)
		if _portrait_3d_char_id != str(ch["char_id"]):
			_portrait_3d_char_id = str(ch["char_id"])
			_portrait_3d_pawn.setup(0, ch["char_id"], ch["color"], ch["accent"], 1.15, eff_cos)
		else:
			_portrait_3d_pawn.apply_cosmetics(eff_cos)
		_portrait_3d_pawn.set_active_turn(false)
		_portrait_3d_pawn.set_ring_visible(false)
		_portrait_3d_pawn.rotation.y = -0.18
		_portrait_3d_pawn.start_talking(expr, 3.0)
		_portrait_3d_container.visible = true
		if _portrait_3d_vp != null:
			_portrait_3d_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
		_portrait_tex.visible = false
		_has_portrait = true
	elif not char_id.is_empty():
		var expr_path := GameState.get_expression_path(char_id, expr)
		var tex := GameState.get_cached_texture(expr_path)
		if tex == null:
			tex = GameState.get_cached_texture("res://assets/ui/avatar_%s.png" % char_id)
		if tex != null:
			_portrait_tex.texture = tex
			_portrait_tex.visible = true
			if _portrait_3d_container != null:
				_portrait_3d_container.visible = false
			_has_portrait = true

	_avatar_root.visible = _has_portrait
	if _has_portrait:
		_avatar_clip.add_theme_stylebox_override("panel", _make_avatar_clip_style())
		_avatar_ring.border_color = _palette["border_main"]
		_avatar_ring.glow_color = _palette["glow_outer"]
		_avatar_ring.queue_redraw()
		if _mood_badge != null:
			_mood_badge.expr = expr
			_mood_badge.position = Vector2(AVATAR_DIAM - 18.0, AVATAR_DIAM - 18.0)
			_mood_badge.queue_redraw()

	# Strictly 1-line punchy comic text (NEVER wraps onto 2 lines!)
	var display_text := _compact_dialogue_text(body_text)
	_text_lbl.text = display_text
	var char_len := display_text.length()
	var font_sz := 16 if char_len <= 18 else (14 if char_len <= 27 else 13)
	_text_lbl.add_theme_font_size_override("font_size", font_sz)
	_text_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	_text_lbl.max_lines_visible = 1
	_text_lbl.custom_minimum_size = Vector2(0.0, 0.0)
	_text_lbl.reset_size()

	# Timer bar colors
	_timer_bar.left_color = _palette["bar_left"]
	_timer_bar.right_color = _palette["bar_right"]
	_timer_bar.progress = 1.0
	_timer_bar.queue_redraw()

	visible = true
	_recompute_layout()
	call_deferred("_recompute_layout")

	# Snappy comic-book pop-in springing from the tail tip above the character's head
	if _tween and _tween.is_valid():
		_tween.kill()
	modulate.a = 0.0
	scale = Vector2(0.58, 0.58)
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(self, "modulate:a", 1.0, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "scale", Vector2.ONE, 0.19).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	queue_redraw()

func _recompute_layout() -> void:
	if _content_box == null:
		return
	var content_left := (LEFT_OVERHANG + AVATAR_DIAM + 8.0) if _has_portrait else (LEFT_OVERHANG + 16.0)
	var right_pad := 18.0
	var top_pad := 13.0
	var bot_pad := 8.0

	var text_min := _text_lbl.get_combined_minimum_size()
	var content_w := clampf(text_min.x + 4.0, 88.0, 290.0)
	_content_box.size = Vector2(content_w, 0.0)
	var content_min := _content_box.get_combined_minimum_size()
	content_w = maxf(content_w, content_min.x)
	var content_h := content_min.y

	var name_min := _name_pill.get_combined_minimum_size()
	var badge_left := (LEFT_OVERHANG + AVATAR_DIAM - 6.0) if _has_portrait else (LEFT_OVERHANG + 14.0)
	var min_right_for_badge := badge_left + name_min.x + 20.0

	var card_left := LEFT_OVERHANG + (10.0 if _has_portrait else 0.0)
	var card_right := maxf(content_left + content_w + right_pad, min_right_for_badge)
	var card_h := maxf(46.0, content_h + top_pad + bot_pad)
	_card_rect = Rect2(card_left, TOP_OVERHANG, card_right - card_left, card_h)

	var content_y := _card_rect.position.y + top_pad + maxf(0.0, (card_h - top_pad - bot_pad - content_h) * 0.5)
	_content_box.position = Vector2(content_left, content_y)
	_content_box.size = Vector2(card_right - right_pad - content_left, content_h)

	# Name badge overlapping top edge of compact card
	_name_pill.size = name_min
	_name_pill.position = Vector2(badge_left, _card_rect.position.y - name_min.y * 0.54)

	# Circular glowing avatar overlapping left edge
	_avatar_center = Vector2(LEFT_OVERHANG + AVATAR_DIAM * 0.5, _card_rect.position.y + _card_rect.size.y * 0.5)
	_avatar_root.position = _avatar_center - Vector2(AVATAR_DIAM * 0.5, AVATAR_DIAM * 0.5)
	_avatar_root.size = Vector2(AVATAR_DIAM, AVATAR_DIAM)

	var total_w := _card_rect.end.x + RIGHT_OVERHANG
	var total_h := _card_rect.end.y + TAIL_HEIGHT + 4.0
	size = Vector2(total_w, total_h)
	_sparks_overlay.position = Vector2.ZERO
	_sparks_overlay.size = size
	_sparks_overlay.anchor_pt = Vector2(_card_rect.end.x - 6.0, _card_rect.position.y + 7.0)
	_sparks_overlay.queue_redraw()
	queue_redraw()

func set_queue_count(_count: int) -> void:
	# Kept compact: no extra queue badge cluttering the over-head comic bubble
	pass

func set_progress(ratio: float) -> void:
	if _timer_bar != null:
		_timer_bar.progress = clampf(ratio, 0.0, 1.0)
		_timer_bar.queue_redraw()

func hide_bubble() -> void:
	if not visible:
		return
	if _portrait_3d_pawn != null:
		_portrait_3d_pawn.stop_talking()
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(self, "modulate:a", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_property(self, "scale", Vector2(0.84, 0.84), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.chain().tween_callback(func():
		visible = false
		if _portrait_3d_vp != null:
			_portrait_3d_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	)

func update_head_anchor(head_screen_pos: Vector2, vp_size: Vector2) -> void:
	if size.x < 40.0 or size.y < 36.0:
		_recompute_layout()

	# Center bubble horizontally above the speaking 3D character's head
	var bubble_center_offset := _card_rect.position.x + _card_rect.size.x * 0.5
	var desired_x := head_screen_pos.x - bubble_center_offset
	var desired_y := head_screen_pos.y - (_card_rect.end.y + TAIL_HEIGHT + 4.0)

	# Clamp cleanly within safe viewport margins (below top HUD, above bottom dock)
	var min_x := 10.0
	var max_x := maxf(min_x, vp_size.x - size.x - 10.0)
	var min_y := 74.0
	var max_y := maxf(min_y, vp_size.y - size.y - 108.0)

	var clamped_x := clampf(desired_x, min_x, max_x)
	var clamped_y := clampf(desired_y, min_y, max_y)
	position = Vector2(clamped_x, clamped_y)

	# Aim the comic tail directly at the speaker's head X even if clamped near a screen edge
	var r := _get_card_radius()
	var tail_half_w := 8.5
	var min_tx := _card_rect.position.x + r + tail_half_w + 2.0
	var max_tx := _card_rect.end.x - r - tail_half_w - 2.0
	var local_head_x := head_screen_pos.x - clamped_x
	if min_tx > max_tx:
		_tail_offset_x = _card_rect.position.x + _card_rect.size.x * 0.5
	else:
		_tail_offset_x = clampf(local_head_x, min_tx, max_tx)

	_tail_lean_x = clampf((local_head_x - _tail_offset_x) * 0.32, -12.0, 12.0)
	_tail_drop_y = TAIL_HEIGHT
	pivot_offset = Vector2(_tail_offset_x + _tail_lean_x, _card_rect.end.y + _tail_drop_y)
	queue_redraw()

func update_lateral_anchor(head_screen_pos: Vector2, _arena_bounds: Dictionary, vp_size: Vector2) -> void:
	update_head_anchor(head_screen_pos, vp_size)

func _get_card_radius() -> float:
	return minf(_card_rect.size.y * 0.46, _card_rect.size.x * 0.34)

func _build_stadium_with_tail_polygon() -> PackedVector2Array:
	var pts := PackedVector2Array()
	var x0 := _card_rect.position.x
	var y0 := _card_rect.position.y
	var x1 := _card_rect.end.x
	var y1 := _card_rect.end.y
	var r := _get_card_radius()
	var cy := (y0 + y1) * 0.5
	var segs := 12

	# Top edge
	pts.append(Vector2(x0 + r, y0))
	pts.append(Vector2(x1 - r, y0))

	# Right semicircle
	for i in range(1, segs + 1):
		var a := -PI * 0.5 + PI * (float(i) / float(segs))
		pts.append(Vector2(x1 - r + cos(a) * r, cy + sin(a) * r))

	# Bottom edge + crisp comic tail pointing down to character's head
	var tail_half_w := 8.5
	var tx := clampf(_tail_offset_x, x0 + r + tail_half_w + 1.0, x1 - r - tail_half_w - 1.0)
	var tail_rx := tx + tail_half_w
	var tail_lx := tx - tail_half_w
	var tip := Vector2(tx + _tail_lean_x, y1 + _tail_drop_y)

	var p0 := Vector2(tail_rx, y1)
	var c0 := Vector2(tail_rx + (_tail_lean_x * 0.16), y1 + _tail_drop_y * 0.42)
	pts.append(p0)
	for i in range(1, 5):
		var t := float(i) / 4.0
		var inv := 1.0 - t
		pts.append(inv * inv * p0 + 2.0 * inv * t * c0 + t * t * tip)

	var p2 := Vector2(tail_lx, y1)
	var c1 := Vector2(tail_lx + (_tail_lean_x * 0.30), y1 + _tail_drop_y * 0.46)
	for i in range(1, 5):
		var t := float(i) / 4.0
		var inv := 1.0 - t
		pts.append(inv * inv * tip + 2.0 * inv * t * c1 + t * t * p2)

	# Left semicircle
	for i in range(1, segs):
		var a := PI * 0.5 + PI * (float(i) / float(segs))
		pts.append(Vector2(x0 + r + cos(a) * r, cy + sin(a) * r))

	return pts

func _draw() -> void:
	if not visible or _card_rect.size.x < 16.0:
		return

	var border_col: Color = _palette["border_main"]
	var glow_col: Color = _palette["glow_outer"]
	var card_bot: Color = _palette["card_bot"]
	var pts := _build_stadium_with_tail_polygon()
	if pts.size() < 6:
		return

	var closed := PackedVector2Array(pts)
	closed.append(pts[0])

	# 1. Dual-layer soft floating drop shadow (crisp Pixar UI depth)
	var shadow_far := PackedVector2Array()
	shadow_far.resize(pts.size())
	var shadow_near := PackedVector2Array()
	shadow_near.resize(pts.size())
	for i in range(pts.size()):
		shadow_far[i] = pts[i] + Vector2(0.0, 7.0)
		shadow_near[i] = pts[i] + Vector2(0.0, 3.5)
	draw_colored_polygon(shadow_far, Color(0.02, 0.03, 0.12, 0.18))
	draw_colored_polygon(shadow_near, Color(0.02, 0.04, 0.14, 0.34))

	# 2. Refined luminous rim glow + 3D portrait shadow pedestal
	draw_polyline(closed, Color(glow_col.r, glow_col.g, glow_col.b, 0.16), 11.0, true)
	draw_polyline(closed, Color(glow_col.r, glow_col.g, glow_col.b, 0.30), 7.2, true)
	if _has_portrait:
		var av_r := AVATAR_DIAM * 0.5
		draw_circle(_avatar_center + Vector2(0.0, 5.5), av_r + 3.0, Color(0.02, 0.04, 0.14, 0.24))
		draw_circle(_avatar_center + Vector2(0.0, 2.5), av_r + 2.0, Color(0.02, 0.04, 0.14, 0.34))
		draw_circle(_avatar_center, av_r + 6.0, Color(glow_col.r, glow_col.g, glow_col.b, 0.22))

	# 3. Crisp dark comic ink outer anchor + rich metallic-tinted colored border
	draw_polyline(closed, Color(0.04, 0.05, 0.16, 0.85), 6.2, true)
	draw_polyline(closed, border_col, 4.4, true)
	draw_polyline(closed, Color(glow_col.r, glow_col.g, glow_col.b, 0.68), 1.8, true)

	# 4. Glossy ivory-white to cool-tinted studio pill fill
	var y_min := _card_rect.position.y
	var y_max := _card_rect.end.y + TAIL_HEIGHT
	var span := maxf(1.0, y_max - y_min)
	var fill_cols := PackedColorArray()
	fill_cols.resize(pts.size())
	var top_white := Color(1.0, 1.0, 1.0, 0.995)
	for i in range(pts.size()):
		var t := clampf((pts[i].y - y_min) / span, 0.0, 1.0)
		fill_cols[i] = top_white.lerp(card_bot, t * t * 0.92)
	draw_polygon(pts, fill_cols)

	# 5. Subtle AAA top glass specular highlight band + clean inner white bevel stroke
	var r := _get_card_radius()
	var sheen_start := Vector2(_card_rect.position.x + r * 0.72, _card_rect.position.y + 3.4)
	var sheen_end := Vector2(_card_rect.end.x - r * 0.65, _card_rect.position.y + 3.4)
	if sheen_end.x > sheen_start.x + 12.0:
		draw_line(sheen_start, sheen_end, Color(1.0, 1.0, 1.0, 0.92), 2.4, true)
		draw_line(sheen_start + Vector2(6.0, 3.0), sheen_end + Vector2(-6.0, 3.0), Color(1.0, 1.0, 1.0, 0.32), 4.0, true)


class _GlowingTimerBar extends Control:
	var progress: float = 1.0
	var left_color: Color = Color(0.18, 0.88, 1.0, 1.0)
	var right_color: Color = Color(0.10, 0.36, 0.88, 1.0)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if w < 6.0 or h < 3.0:
			return
		var r := h * 0.5
		_draw_pill(Rect2(0.0, 0.0, w, h), r, Color(0.76, 0.82, 0.92, 0.72))
		var fw := maxf(0.0, w * clampf(progress, 0.0, 1.0))
		if fw >= 2.5:
			var clamped_fw := maxf(h, fw) if fw > h else fw
			_draw_gradient_pill(Rect2(0.0, 0.0, minf(w, clamped_fw), h), minf(r, clamped_fw * 0.5), left_color, right_color)

	func _draw_pill(rect: Rect2, r: float, col: Color) -> void:
		draw_colored_polygon(_pill_points(rect, r), col)

	func _draw_gradient_pill(rect: Rect2, r: float, c_left: Color, c_right: Color) -> void:
		var pts := _pill_points(rect, r)
		var cols := PackedColorArray()
		cols.resize(pts.size())
		var span := maxf(1.0, rect.size.x)
		for i in range(pts.size()):
			var t := clampf((pts[i].x - rect.position.x) / span, 0.0, 1.0)
			cols[i] = c_left.lerp(c_right, t)
		draw_polygon(pts, cols)

	func _pill_points(rect: Rect2, r: float) -> PackedVector2Array:
		var pts := PackedVector2Array()
		var x0 := rect.position.x
		var y0 := rect.position.y
		var x1 := rect.end.x
		var y1 := rect.end.y
		var cy := (y0 + y1) * 0.5
		var rr := minf(r, minf(rect.size.x * 0.5, rect.size.y * 0.5))
		var segs := 6
		for i in range(segs + 1):
			var a := -PI * 0.5 + PI * (float(i) / float(segs))
			pts.append(Vector2(x1 - rr + cos(a) * rr, cy + sin(a) * rr))
		for i in range(segs + 1):
			var a := PI * 0.5 + PI * (float(i) / float(segs))
			pts.append(Vector2(x0 + rr + cos(a) * rr, cy + sin(a) * rr))
		return pts


class _AvatarRingOverlay extends Control:
	var border_color: Color = Color(0.08, 0.48, 1.0, 1.0)
	var glow_color: Color = Color(0.18, 0.86, 1.0, 1.0)

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5
		draw_arc(c, r + 1.0, 0.0, TAU, 36, border_color, 2.8, true)
		draw_arc(c, r - 1.0, 0.0, TAU, 36, Color(1.0, 1.0, 1.0, 0.96), 2.0, true)
		draw_arc(c, r + 2.0, 0.0, TAU, 36, Color(glow_color.r, glow_color.g, glow_color.b, 0.50), 1.6, true)


class _ComicSparksOverlay extends Control:
	var anchor_pt: Vector2 = Vector2.ZERO
	var spark_time: float = 0.0

	func _draw() -> void:
		if anchor_pt == Vector2.ZERO:
			return
		var angles: Array[float] = [-1.18, -0.58, -0.04]
		var lengths: Array[float] = [11.0, 13.0, 10.0]
		var dists: Array[float] = [8.0, 9.0, 8.0]
		var pulse := 1.0 + sin(spark_time * 7.5) * 0.08

		for i in range(3):
			var ang := angles[i]
			var dir := Vector2(cos(ang), sin(ang))
			var perp := Vector2(-dir.y, dir.x)
			var start_p := anchor_pt + dir * (dists[i] * pulse)
			var end_p := start_p + dir * (lengths[i] * pulse)
			var w0 := 1.6
			var w1 := 2.9

			var sh := Vector2(1.0, 1.5)
			var sh_poly := PackedVector2Array([
				start_p - perp * w0 + sh,
				end_p - perp * w1 + sh,
				end_p + perp * w1 + sh,
				start_p + perp * w0 + sh,
			])
			draw_colored_polygon(sh_poly, Color(0.95, 0.54, 0.02, 0.85))

			var poly := PackedVector2Array([
				start_p - perp * w0,
				end_p - perp * w1,
				end_p + perp * w1,
				start_p + perp * w0,
			])
			draw_colored_polygon(poly, SPARK_YELLOW)


class _MoodIconBadge extends Control:
	var expr: String = "happy"

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 1.0
		var bg := Color(0.14, 0.72, 0.34)
		match expr:
			"angry", "pout":
				bg = Color(0.92, 0.16, 0.20)
			"smug":
				bg = Color(0.14, 0.52, 0.96)
			"surprised":
				bg = Color(0.96, 0.58, 0.08)
			"cry":
				bg = Color(0.12, 0.68, 0.96)
			"dizzy":
				bg = Color(0.68, 0.24, 0.94)
			_:
				bg = Color(0.98, 0.74, 0.08)

		draw_circle(c + Vector2(0, 1.0), r + 1.0, Color(0.04, 0.05, 0.14, 0.45))
		draw_circle(c, r + 0.5, Color.WHITE)
		draw_circle(c, r - 1.3, bg)

		match expr:
			"angry", "pout":
				# Crisp comic anger pop-vein cross
				for sx in [-1.0, 1.0]:
					for sy in [-1.0, 1.0]:
						var p0 := c + Vector2(sx * 1.4, sy * 4.4)
						var p1 := c + Vector2(sx * 1.4, sy * 1.4)
						var p2 := c + Vector2(sx * 4.4, sy * 1.4)
						draw_polyline(PackedVector2Array([p0, p1, p2]), Color.WHITE, 1.8, true)
			"surprised":
				# Punchy comic exclamation mark!
				draw_line(c + Vector2(0, -4.6), c + Vector2(0, 1.2), Color.WHITE, 2.4, true)
				draw_circle(c + Vector2(0, 3.8), 1.45, Color.WHITE)
			"cry":
				# Glossy white-cyan teardrop
				var pts := PackedVector2Array([
					c + Vector2(0, -4.8),
					c + Vector2(3.4, 1.0),
					c + Vector2(2.2, 4.0),
					c + Vector2(0, 4.8),
					c + Vector2(-2.2, 4.0),
					c + Vector2(-3.4, 1.0),
				])
				draw_colored_polygon(pts, Color(0.92, 0.99, 1.0))
			"dizzy":
				# Bright 4-point spinning comic star
				var pts := PackedVector2Array()
				for i in range(8):
					var a := float(i) * PI / 4.0 - PI * 0.5
					var sr := 5.2 if i % 2 == 0 else 2.1
					pts.append(c + Vector2(cos(a) * sr, sin(a) * sr))
				draw_colored_polygon(pts, Color(1.0, 0.95, 0.45))
			_:
				# Bright 4-point golden comic sparkle (happy / smug)
				var pts := PackedVector2Array()
				for i in range(8):
					var a := float(i) * PI / 4.0 - PI * 0.5
					var sr := 5.4 if i % 2 == 0 else 2.0
					pts.append(c + Vector2(cos(a) * sr, sin(a) * sr))
				draw_colored_polygon(pts, Color.WHITE)
