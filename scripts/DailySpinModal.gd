extends Control
class_name DailySpinModal

signal spin_completed(reward: Dictionary)

class WheelCanvas extends Control:
	var wheel_angle: float = 0.0
	var pointer_kick: float = 0.0
	var highlight_slice: int = -1

	func _draw() -> void:
		var sz := size
		var center := sz * 0.5
		var radius := minf(sz.x, sz.y) * 0.43
		if radius < 24.0:
			return

		# Outer golden glowing rim
		draw_circle(center, radius + 14.0, Color(0.10, 0.06, 0.28, 0.96))
		draw_arc(center, radius + 12.0, 0.0, TAU, 72, Color(1.0, 0.84, 0.22), 6.0, true)

		var n := MasteryManager.SPIN_SLICES.size()
		var slice_ang := TAU / float(n)
		var font := ThemeDB.fallback_font

		for i in range(n):
			var sl: Dictionary = MasteryManager.SPIN_SLICES[i]
			var a0 := wheel_angle + float(i) * slice_ang - PI * 0.5
			var a1 := a0 + slice_ang
			var pts := PackedVector2Array([center])
			var segs := 14
			for k in range(segs + 1):
				var a := lerpf(a0, a1, float(k) / float(segs))
				pts.append(center + Vector2(cos(a), sin(a)) * radius)
			var col: Color = sl["color"]
			if highlight_slice == i:
				col = col.lightened(0.28)
			draw_colored_polygon(pts, col)
			draw_line(center, center + Vector2(cos(a0), sin(a0)) * radius, Color(1.0, 0.94, 0.62, 0.85), 2.5, true)

			# Slice label along mid-angle
			var mid_a := (a0 + a1) * 0.5
			var dir := Vector2(cos(mid_a), sin(mid_a))
			var txt_pos := center + dir * (radius * 0.62)
			var main_txt := str(sl["label"])
			var sub_txt := str(sl["sub"])
			var mw := font.get_string_size(main_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 17).x
			var sw := font.get_string_size(sub_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 11).x
			draw_string(font, txt_pos + Vector2(-mw * 0.5 + 1.0, 1.0), main_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.05, 0.04, 0.14, 0.95))
			draw_string(font, txt_pos + Vector2(-mw * 0.5, 0.0), main_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color.WHITE)
			draw_string(font, txt_pos + Vector2(-sw * 0.5, 14.0), sub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1.0, 0.96, 0.76))

		# Rim pegs (golden LED bulbs)
		for i in range(n * 2):
			var pa := wheel_angle + float(i) * (TAU / float(n * 2)) - PI * 0.5
			var ppos := center + Vector2(cos(pa), sin(pa)) * (radius + 6.0)
			var lit := ((i % 2) == 0)
			draw_circle(ppos, 4.2 if lit else 3.2, Color(1.0, 0.94, 0.42) if lit else Color(0.42, 0.94, 1.0))

		# Center metallic hub
		draw_circle(center, 28.0, Color(0.14, 0.08, 0.36))
		draw_arc(center, 28.0, 0.0, TAU, 36, Color(1.0, 0.84, 0.22), 4.0, true)
		var hub_txt := "MAWA"
		var hw := font.get_string_size(hub_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 12).x
		draw_string(font, center + Vector2(-hw * 0.5, 4.0), hub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.92, 0.36))

		# Top golden pointer arrow with dynamic bounce kick
		var tip := center + Vector2(0.0, -radius + 6.0)
		var tilt := pointer_kick * 0.25
		var p_pts := PackedVector2Array([
			tip + Vector2(sin(tilt) * 14.0, 12.0),
			tip + Vector2(-15.0, -24.0),
			tip + Vector2(15.0, -24.0),
		])
		draw_colored_polygon(p_pts, Color(1.0, 0.86, 0.16))
		draw_polyline(PackedVector2Array([p_pts[0], p_pts[1], p_pts[2], p_pts[0]]), Color(0.16, 0.08, 0.02), 2.5, true)

var _wheel: WheelCanvas
var _spin_btn: Button
var _close_btn: Button
var _status_lbl: Label
var _reward_lbl: Label
var _spinning: bool = false
var _last_peg_idx: int = -1

func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()

func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.02, 0.10, 0.78)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(560, 560)
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.12, 0.07, 0.34, 0.98), UITheme.COL_BORDER_GOLD, 28, 4, 22, 18, 16
	))
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	var hdr := HBoxContainer.new()
	vb.add_child(hdr)
	var title := Label.new()
	title.text = "🎡  ROUE QUOTIDIENNE MAWA"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_label_style(title, 24, Color(1.0, 0.90, 0.24), true, 4)
	hdr.add_child(title)

	_close_btn = Button.new()
	_close_btn.text = "✕"
	UITheme.style_circle_button(_close_btn, 44)
	_close_btn.pressed.connect(func():
		if _spinning:
			return
		AudioManager.play_sfx("click")
		visible = false
	)
	hdr.add_child(_close_btn)

	_status_lbl = Label.new()
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_label_style(_status_lbl, 14, Color(0.76, 0.94, 1.0), false, 2)
	vb.add_child(_status_lbl)

	_wheel = WheelCanvas.new()
	_wheel.custom_minimum_size = Vector2(360, 360)
	_wheel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(_wheel)

	_reward_lbl = Label.new()
	_reward_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reward_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reward_lbl.custom_minimum_size = Vector2(460, 32)
	UITheme.apply_label_style(_reward_lbl, 17, Color(0.42, 1.0, 0.62), true, 3)
	vb.add_child(_reward_lbl)

	_spin_btn = Button.new()
	_spin_btn.text = "🎡  LANCER LA ROUE (GRATUIT !)"
	_spin_btn.custom_minimum_size = Vector2(340, 56)
	_spin_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UITheme.style_gold_button(_spin_btn, 18, 22)
	_spin_btn.pressed.connect(_on_spin_pressed)
	vb.add_child(_spin_btn)

func open_modal() -> void:
	visible = true
	_wheel.highlight_slice = -1
	_reward_lbl.text = ""
	_refresh_state()

func _refresh_state() -> void:
	var ready := GameState.is_daily_spin_available()
	if _spinning:
		_spin_btn.disabled = true
		_spin_btn.text = "✨  LA ROUE TOURNE..."
		_status_lbl.text = "Croise les doigts !"
	elif ready:
		_spin_btn.disabled = false
		_spin_btn.text = "🎡  LANCER LA ROUE (GRATUIT !)"
		_status_lbl.text = "1 tour gratuit chaque jour : Coins, Maîtrise Héros ou Style 3D mystère !"
	else:
		_spin_btn.disabled = true
		_spin_btn.text = "✓  TOUR DU JOUR RÉCUPÉRÉ"
		_status_lbl.text = "Reviens demain pour un nouveau lancer gratuit !"
	_wheel.queue_redraw()

func _on_spin_pressed() -> void:
	if _spinning or not GameState.is_daily_spin_available():
		return
	_spinning = true
	_close_btn.disabled = true
	_reward_lbl.text = ""
	_wheel.highlight_slice = -1
	_refresh_state()
	AudioManager.play_sfx("click")

	var target_idx := MasteryManager.pick_weighted_slice_index()
	var n := MasteryManager.SPIN_SLICES.size()
	var slice_ang := TAU / float(n)
	# Pointer sits at -PI/2; align slice mid-angle directly under pointer!
	var desired_mod := fposmod(-(float(target_idx) + 0.5) * slice_ang + randf_range(-slice_ang * 0.28, slice_ang * 0.28), TAU)
	var cur_mod := fposmod(_wheel.wheel_angle, TAU)
	var delta_mod := fposmod(desired_mod - cur_mod, TAU)
	var start_ang := _wheel.wheel_angle
	var end_ang := start_ang + TAU * 6.0 + delta_mod
	_last_peg_idx = int(floor(start_ang / slice_ang))

	var tw := create_tween()
	tw.tween_method(func(u: float) -> void:
		var eased := 1.0 - pow(1.0 - u, 3.6)
		_wheel.wheel_angle = lerpf(start_ang, end_ang, eased)
		var peg_i := int(floor(_wheel.wheel_angle / slice_ang))
		if peg_i != _last_peg_idx:
			_last_peg_idx = peg_i
			_wheel.pointer_kick = 1.0
			AudioManager.play_sfx_pitched("tick", 0.92 + eased * 0.42, 0.65)
		else:
			_wheel.pointer_kick = maxf(0.0, _wheel.pointer_kick - 0.14)
		_wheel.queue_redraw()
	, 0.0, 1.0, 3.4)
	await tw.finished
	if not is_inside_tree():
		return

	_wheel.pointer_kick = 0.0
	_wheel.highlight_slice = target_idx
	_wheel.queue_redraw()

	var reward := GameState.claim_daily_spin_slice(target_idx)
	_spinning = false
	_close_btn.disabled = false
	AudioManager.play_sfx("victory", 0.04, 0.88)
	GameState.trigger_haptic(55)
	_reward_lbl.text = "🎉  " + str(reward.get("message", "Récompense remportée !"))
	_refresh_state()
	spin_completed.emit(reward)
