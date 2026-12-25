extends Control
class_name ShopModal

# ==============================================================================
# MAWA RIVALS — BOUTIQUE OFFICIELLE (COSMÉTIQUES 3D + ACHAT MAWA COINS)
# Real shop connected to CustomizationCatalog & GameState.purchase_cosmetic()
# with instant live 3D equip right from the store!
# ==============================================================================

signal shop_updated
signal spin_requested
signal studio_requested

var _coins_lbl: Label
var _status_lbl: Label
var _grid: GridContainer
var _filter: String = "featured" # "featured" | "legendary" | "epic" | "rare" | "all"
var _filter_btns: Dictionary = {}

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
	dim.color = Color(0.03, 0.01, 0.12, 0.84)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(920, 600)
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.10, 0.05, 0.30, 0.98), UITheme.COL_BORDER_GOLD, 26, 3, 22, 18, 18
	))
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)

	# Header bar
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	v.add_child(hdr)

	# Balance pill on left
	var bal_p := PanelContainer.new()
	bal_p.add_theme_stylebox_override("panel", UITheme.make_aaa_9slice("pill_currency.png", 26.0, 18.0, 12.0, 6.0, 14.0, 6.0))
	hdr.add_child(bal_p)
	var bal_r := HBoxContainer.new()
	bal_r.add_theme_constant_override("separation", 8)
	bal_p.add_child(bal_r)
	var coin_ico := TextureRect.new()
	coin_ico.texture = UITheme.load_aaa_icon("ico_aaa_gold_coin.png")
	coin_ico.custom_minimum_size = Vector2(28, 28)
	coin_ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin_ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bal_r.add_child(coin_ico)
	_coins_lbl = Label.new()
	UITheme.apply_label_style(_coins_lbl, 18, Color(1.0, 0.90, 0.34), true, 3)
	bal_r.add_child(_coins_lbl)

	var title_c := CenterContainer.new()
	title_c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title_c)
	title_c.add_child(UITheme.make_banner_header("BOUTIQUE", "MAWA RIVALS", 24))

	var spin_btn := Button.new()
	spin_btn.text = "🎁 Roue Gratuite"
	spin_btn.custom_minimum_size = Vector2(154, 42)
	UITheme.style_gold_button(spin_btn, 14, 16)
	spin_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		visible = false
		spin_requested.emit()
	)
	hdr.add_child(spin_btn)

	var close_btn := Button.new()
	close_btn.text = "✕"
	UITheme.style_circle_button(close_btn, 44)
	close_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		visible = false
	)
	hdr.add_child(close_btn)

	# Filter tabs
	var f_row := HBoxContainer.new()
	f_row.add_theme_constant_override("separation", 8)
	v.add_child(f_row)

	var filters := [
		["featured", "✨ Vedettes"],
		["legendary", "👑 Légendaire"],
		["epic", "💎 Épique"],
		["rare", "⚡ Rare"],
		["all", "🛍 Tout le catalogue"],
	]
	for spec in filters:
		var fk: String = str(spec[0])
		var fb := Button.new()
		fb.text = str(spec[1])
		fb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fb.custom_minimum_size = Vector2(0, 40)
		fb.pressed.connect(func():
			AudioManager.play_sfx("click")
			_filter = fk
			_refresh_shop()
		)
		f_row.add_child(fb)
		_filter_btns[fk] = fb

	# Status feedback
	_status_lbl = Label.new()
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UITheme.apply_label_style(_status_lbl, 14, Color(0.54, 1.0, 0.72), true, 2)
	v.add_child(_status_lbl)

	# Scrollable catalog grid
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)

	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(_grid)

	# Bottom bar: Studio 3D shortcut
	var bot := HBoxContainer.new()
	bot.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(bot)

	var studio_btn := Button.new()
	studio_btn.text = "🎨  ESSAYER EN 3D DANS LE STUDIO PERSONNALISATION"
	studio_btn.custom_minimum_size = Vector2(460, 46)
	UITheme.style_cyan_button(studio_btn, 15, 18)
	studio_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		visible = false
		studio_requested.emit()
	)
	bot.add_child(studio_btn)

func open_modal() -> void:
	visible = true
	_status_lbl.text = "Achète des skins, couronnes, ailes et effets exclusifs avec tes Mawa Coins !"
	_refresh_shop()

func _refresh_shop() -> void:
	_coins_lbl.text = UITheme.format_number_spaced(GameState.get_mawa_coins())
	for fk in _filter_btns:
		var fb: Button = _filter_btns[fk]
		if fk == _filter:
			UITheme.style_gold_button(fb, 14, 14)
		else:
			UITheme.style_button(fb, Color(0.18, 0.11, 0.42), Color(0.46, 0.34, 0.84), 14, 14)

	for c in _grid.get_children():
		c.queue_free()

	var items: Array[Dictionary] = []
	for it in CustomizationCatalog.get_all_items():
		var price := int(it.get("price", 0))
		if price <= 0:
			continue
		var rar := str(it.get("rarity", "common")).to_lower()
		var include := false
		match _filter:
			"featured":
				include = (rar == "legendary" or rar == "epic")
			"legendary":
				include = (rar == "legendary")
			"epic":
				include = (rar == "epic")
			"rare":
				include = (rar == "rare")
			_:
				include = true
		if include:
			items.append(it)

	# Show unowned items first so shop feels fresh & actionable
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var oa := GameState.is_cosmetic_unlocked(str(a["id"]))
		var ob := GameState.is_cosmetic_unlocked(str(b["id"]))
		if oa != ob:
			return not oa
		return int(a.get("price", 0)) > int(b.get("price", 0))
	)

	var max_show := mini(items.size(), 24)
	for i in range(max_show):
		_grid.add_child(_make_item_card(items[i]))

func _make_item_card(item: Dictionary) -> Control:
	var item_id := str(item["id"])
	var owned := GameState.is_cosmetic_unlocked(item_id)
	var price := int(item.get("price", 0))
	var rar := str(item.get("rarity", "rare")).to_lower()
	var rar_col := Color(1.0, 0.82, 0.18) if rar == "legendary" else (Color(0.78, 0.38, 1.0) if rar == "epic" else Color(0.24, 0.82, 1.0))
	var rar_lbl_txt := "LÉGENDAIRE" if rar == "legendary" else ("ÉPIQUE" if rar == "epic" else "RARE")

	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.14, 0.08, 0.40, 0.94), rar_col, 16, 2, 12, 10, 5
	))

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)

	var top := HBoxContainer.new()
	v.add_child(top)
	var tag := Label.new()
	tag.text = rar_lbl_txt
	tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UITheme.apply_label_style(tag, 11, rar_col, true, 2)
	top.add_child(tag)

	var slot_lbl := Label.new()
	slot_lbl.text = CustomizationCatalog.get_slot_short_label(str(item.get("slot", ""))).to_upper()
	UITheme.apply_label_style(slot_lbl, 10, Color(0.72, 0.78, 0.96), false, 1)
	top.add_child(slot_lbl)

	var nm := Label.new()
	nm.text = str(item.get("name", item_id))
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	UITheme.apply_label_style(nm, 16, Color.WHITE, true, 2)
	v.add_child(nm)

	var desc := Label.new()
	desc.text = str(item.get("desc", item.get("description", "Cosmétique officiel MAWA RIVALS.")))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(0, 34)
	UITheme.apply_label_style(desc, 12, Color(0.82, 0.86, 0.98), false, 1)
	v.add_child(desc)

	var act := Button.new()
	act.custom_minimum_size = Vector2(0, 40)
	if owned:
		var eq := GameState.get_equipped_cosmetics()
		var slot_key := str(item.get("slot", ""))
		var slots_d: Dictionary = eq.get("slots", {}) if eq.get("slots") is Dictionary else {}
		var cur_entry: Variant = slots_d.get(slot_key, {})
		var is_eq := (cur_entry is Dictionary and str((cur_entry as Dictionary).get("item_id", "")) == item_id)
		act.text = "✓ ÉQUIPÉ" if is_eq else "ÉQUIPER"
		if is_eq:
			UITheme.style_green_button(act, 14, 14)
		else:
			UITheme.style_cyan_button(act, 14, 14)
		act.pressed.connect(func():
			AudioManager.play_sfx("gift")
			var cur := GameState.get_equipped_cosmetics()
			var apply_res := CustomizationCatalog.apply_item_with_rules(cur, slot_key, item_id)
			GameState.player_profile["equipped_cosmetics"] = apply_res.get("loadout", cur)
			GameState.save_player_profile()
			_status_lbl.text = "✓ %s équipé sur ton héros 3D !" % str(item.get("name", ""))
			_refresh_shop()
			shop_updated.emit()
		)
	else:
		act.text = "%s COINS" % UITheme.format_number_spaced(price)
		if GameState.get_mawa_coins() >= price:
			UITheme.style_gold_button(act, 14, 14)
		else:
			UITheme.style_button(act, Color(0.24, 0.16, 0.48), Color(0.55, 0.42, 0.86), 14, 14)
		act.pressed.connect(func():
			var res := GameState.purchase_cosmetic(item_id)
			if bool(res.get("ok", false)):
				AudioManager.play_sfx("victory", 0.05, 0.85)
				var slot_key := str(item.get("slot", ""))
				var cur := GameState.get_equipped_cosmetics()
				var apply_res := CustomizationCatalog.apply_item_with_rules(cur, slot_key, item_id)
				GameState.player_profile["equipped_cosmetics"] = apply_res.get("loadout", cur)
				GameState.save_player_profile()
				GameState.sync_profile_to_cloud_now()
				_status_lbl.text = "✓ %s acheté et équipé sur ton héros !" % str(item.get("name", ""))
				_refresh_shop()
				shop_updated.emit()
			else:
				AudioManager.play_sfx("click")
				_status_lbl.text = "⚠ " + str(res.get("reason", "Mawa Coins insuffisants."))
		)
	v.add_child(act)
	return p
