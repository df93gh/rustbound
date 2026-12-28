extends Control
## Tabbed menu: PACK (inventory) / SKILLS (tree) / VENDOR (buy + sell).
## Built from real Buttons + containers and fully re-built after every action,
## so it always reflects live Game state. Owned by Main, opened over pause or
## the intermission screen.

signal closed
signal changed

const INK := Color("14110f")
const BONE := Color("e8dcc0")
const SAND := Color("c9a66b")
const RUST := Color("b4462c")
const RUST_DARK := Color("6e2a1c")
const GOLD := Color("ffd35a")
const GREEN := Color("7fd14a")

const FONT_DISPLAY := preload("res://assets/fonts/NotoSans-Black.ttf")
const FONT_UI := preload("res://assets/fonts/NotoSans-Bold.ttf")
const FONT_BODY := preload("res://assets/fonts/NotoSans-Regular.ttf")

var tab := "pack"

var _sel_where := "backpack"
var _sel_index := 0
var _stats: Label
var _content: HBoxContainer
var _tab_buttons: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP

	var bg := ColorRect.new()
	bg.color = Color(INK, 0.96)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	margin.add_child(root)

	# --- header
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	root.add_child(head)
	head.add_child(_label("RUSTBOUND", 26, BONE, FONT_DISPLAY))
	_stats = _label("", 17, SAND, FONT_UI)
	_stats.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stats.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(_stats)
	var close := _button("CLOSE", 17, RUST_DARK, BONE)
	close.custom_minimum_size = Vector2(120, 40)
	close.pressed.connect(_on_close)
	head.add_child(close)

	# --- tabs
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	root.add_child(tabs)
	for entry in [["pack", "PACK"], ["skills", "SKILLS"], ["vendor", "VENDOR"], ["medic", "MEDIC"]]:
		var b := _button(entry[1], 17, RUST, BONE)
		b.custom_minimum_size = Vector2(150, 38)
		b.pressed.connect(_set_tab.bind(entry[0]))
		tabs.add_child(b)
		_tab_buttons[entry[0]] = b

	# --- content host
	_content = HBoxContainer.new()
	_content.add_theme_constant_override("separation", 14)
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_content)

	_rebuild()


# --- helpers ---------------------------------------------------------------

func _label(text: String, fsize: int, col: Color, font: Font, wrap_width: float = 0.0) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", fsize)
	l.add_theme_color_override("font_color", col)
	if wrap_width > 0.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(wrap_width, 0)
	return l


func _button(text: String, fsize: int, bg: Color, fg: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", FONT_UI)
	b.add_theme_font_size_override("font_size", fsize)
	for cname in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(cname, fg)
	b.add_theme_color_override("font_disabled_color", Color(fg, 0.4))
	_style(b, bg, INK, 4)
	return b


func _style(b: Button, bg: Color, border: Color, width: int) -> void:
	for state in ["normal", "hover", "pressed", "disabled"]:
		var sb := StyleBoxFlat.new()
		match state:
			"hover":
				sb.bg_color = bg.lightened(0.12)
			"pressed":
				sb.bg_color = bg.darkened(0.2)
			"disabled":
				sb.bg_color = bg.darkened(0.45)
			_:
				sb.bg_color = bg
		sb.border_color = border if state != "disabled" else Color(border, 0.35)
		sb.set_border_width_all(width)
		sb.set_content_margin_all(8)
		b.add_theme_stylebox_override(state, sb)


func _item_button(item: Dictionary, subtitle: String) -> Button:
	var col := Game.rarity_color(str(item.get("rarity", "common")))
	var b := _button("%s\n%s" % [str(item.get("name", "?")), subtitle], 15, Color("1d1815"), BONE)
	_style(b, Color("1d1815"), col, 4)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = true
	return b


func _clear_content() -> void:
	for c in _content.get_children():
		_content.remove_child(c)
		c.queue_free()


func _rebuild() -> void:
	var st := Game.state
	_stats.text = "LV %d    XP %d/%d    SCRAP %d    SP %d" % [
		int(st.get("level", 1)), int(st.get("xp", 0)), Game.xp_to_next(int(st.get("level", 1))),
		int(st.get("scrap", 0)), int(st.get("skill_points", 0))]
	for key in _tab_buttons.keys():
		_style(_tab_buttons[key], RUST if key == tab else Color("2a2420"), INK, 4)
	_clear_content()
	match tab:
		"pack":
			_build_pack()
		"skills":
			_build_skills()
		"vendor":
			_build_vendor()
		"medic":
			_build_medic()


func _set_tab(t: String) -> void:
	tab = t
	_sel_where = "equipped"
	_sel_index = 0
	Audio.play("ui_click", -12.0)
	_rebuild()


func _on_close() -> void:
	Audio.play("ui_click", -12.0)
	closed.emit()
	queue_free()


# --- PACK ------------------------------------------------------------------

func _selected_item() -> Dictionary:
	if _sel_where == "backpack":
		var pack: Array = Game.state["backpack"]
		if _sel_index >= 0 and _sel_index < pack.size():
			return pack[_sel_index]
	else:
		var weapons: Array = Game.state["weapons"]
		if _sel_index >= 0 and _sel_index < weapons.size():
			return weapons[_sel_index]
	return {}


func _build_pack() -> void:
	var weapons: Array = Game.state["weapons"]
	var pack: Array = Game.state["backpack"]
	var on_slot := int(Game.state.get("equipped_slot", 0))

	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 6)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(left)
	left.add_child(_label("EQUIPPED", 15, SAND, FONT_UI))
	var eq := HBoxContainer.new()
	eq.add_theme_constant_override("separation", 8)
	left.add_child(eq)
	for i in 2:
		if i < weapons.size():
			var it: Dictionary = weapons[i]
			var tag := "%s   slot %d%s" % [str(it.get("type_name", "")), i + 1, "   [IN HAND]" if i == on_slot else ""]
			var b := _item_button(it, tag)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.custom_minimum_size = Vector2(0, 62)
			b.pressed.connect(_select.bind("equipped", i))
			eq.add_child(b)
		else:
			var e := _button("slot %d\nempty" % (i + 1), 15, Color("15110f"), Color(SAND, 0.5))
			e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			e.custom_minimum_size = Vector2(0, 62)
			e.disabled = true
			eq.add_child(e)

	left.add_child(_label("BACKPACK   %d / %d" % [pack.size(), Game.BACKPACK_MAX], 15, SAND, FONT_UI))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	left.add_child(grid)
	for i in Game.BACKPACK_MAX:
		if i < pack.size():
			var it: Dictionary = pack[i]
			var b := _item_button(it, str(it.get("type_name", "")))
			b.custom_minimum_size = Vector2(0, 56)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.pressed.connect(_select.bind("backpack", i))
			grid.add_child(b)
		else:
			var e := _button("empty", 14, Color("15110f"), Color(SAND, 0.35))
			e.custom_minimum_size = Vector2(0, 56)
			e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			e.disabled = true
			grid.add_child(e)

	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(330, 0)
	right.add_theme_constant_override("separation", 5)
	_content.add_child(right)
	_build_detail(right)


func _build_detail(right: VBoxContainer) -> void:
	var item := _selected_item()
	if item.is_empty():
		right.add_child(_label("Tap a weapon to inspect it.", 16, SAND, FONT_BODY, 320))
		return
	var rar := str(item.get("rarity", "common"))
	right.add_child(_label(str(item.get("name", "?")), 30, Game.rarity_color(rar), FONT_DISPLAY))
	right.add_child(_label("%s %s  -  %s  -  LV %d" % [
		str(item.get("maker_name", "")), str(item.get("type_name", "")), rar.to_upper(), int(item.get("level", 1))],
		13, SAND, FONT_UI))
	var s: Dictionary = item.get("stats", {})
	right.add_child(_label("%.0f DPS   %.0f dmg x%d   %.1f/s   mag %d" % [
		float(item.get("dps", 0.0)), float(s.get("damage", 0.0)), int(s.get("pellets", 1)),
		float(s.get("rps", 0.0)), int(s.get("mag", 0))], 15, BONE, FONT_UI))
	right.add_child(_label("reload %.2fs   crit %d%%   %s" % [
		float(s.get("reload", 0.0)), roundi(float(s.get("crit", 0.05)) * 100.0),
		Game.element_name(str(item.get("element", "kinetic")))], 15, BONE, FONT_UI))
	if float(s.get("splash", 0.0)) > 0.0:
		right.add_child(_label("splash radius %.0f" % float(s.get("splash", 0.0)), 15, BONE, FONT_UI))
	for m in item.get("mods", []):
		right.add_child(_label("+ " + str(m), 15, GREEN, FONT_UI))
	right.add_child(_label("\"%s\"" % str(item.get("flavor", "")), 14, SAND, FONT_BODY, 320))
	right.add_child(_label("value  %d scrap" % int(item.get("value", 0)), 14, GOLD, FONT_UI))

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	right.add_child(actions)
	if _sel_where == "backpack":
		var eq := _button("EQUIP", 18, RUST, BONE)
		eq.custom_minimum_size = Vector2(120, 46)
		eq.pressed.connect(_do_equip)
		actions.add_child(eq)
		var sell := _button("SELL +%d" % Game.sell_price(item), 18, Color("2a2420"), GOLD)
		sell.custom_minimum_size = Vector2(140, 46)
		sell.pressed.connect(_do_sell)
		actions.add_child(sell)
	else:
		var in_hand := int(Game.state.get("equipped_slot", 0)) == _sel_index
		var b := _button("IN HAND" if in_hand else "HOLD THIS", 18, Color("2a2420") if in_hand else RUST, BONE)
		b.custom_minimum_size = Vector2(150, 46)
		b.disabled = in_hand
		b.pressed.connect(_do_hold)
		actions.add_child(b)


func _select(where: String, index: int) -> void:
	_sel_where = where
	_sel_index = index
	Audio.play("ui_click", -14.0)
	_rebuild()


func _do_equip() -> void:
	if Game.equip_from_backpack(_sel_index):
		Audio.play("reload_done", -8.0, 0.9)
		_sel_where = "equipped"
		_sel_index = int(Game.state.get("equipped_slot", 0))
		changed.emit()
	_rebuild()


func _do_sell() -> void:
	var got := Game.sell_backpack(_sel_index)
	if got > 0:
		Audio.play("ui_click", -6.0, 1.3)
		_sel_index = 0
		changed.emit()
	_rebuild()


func _do_hold() -> void:
	Game.equip_slot(_sel_index)
	Audio.play("reload_done", -8.0, 0.9)
	changed.emit()
	_rebuild()


# --- SKILLS ----------------------------------------------------------------

func _build_skills() -> void:
	for track in Game.skill_tracks():
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 8)
		_content.add_child(col)
		col.add_child(_label(str(track.get("name", "")), 22, RUST.lightened(0.25), FONT_DISPLAY))
		for node in track.get("nodes", []):
			var id := str(node.get("id", ""))
			var owned := Game.has_skill(id)
			var req := str(node.get("req", ""))
			var locked := (not owned) and req != "" and not Game.has_skill(req)
			var can := Game.can_buy_skill(id)
			var fill := Color("1f3a22") if owned else (Color("2a2420") if not can else Color("3a2a22"))
			var fg := Color("9fe07a") if owned else (BONE if can else Color(SAND, 0.55))
			var txt := "%s\n%s" % [str(node.get("name", id)), str(node.get("desc", ""))]
			if owned:
				txt = "%s\n%s   [LEARNED]" % [str(node.get("name", id)), str(node.get("desc", ""))]
			elif locked:
				txt = "%s\n%s   [needs %s]" % [str(node.get("name", id)), str(node.get("desc", "")), _skill_name(req)]
			var b := _button(txt, 15, fill, fg)
			b.custom_minimum_size = Vector2(0, 66)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			_style(b, fill, GOLD if owned else INK, 3)
			b.disabled = not can
			if can:
				b.pressed.connect(_buy_skill.bind(id))
			col.add_child(b)


func _skill_name(id: String) -> String:
	var node := Game.skill_node(id)
	return str(node.get("name", id))


func _buy_skill(id: String) -> void:
	if Game.buy_skill(id):
		Audio.play("reload_done", -6.0, 1.1)
		changed.emit()
	_rebuild()


# --- MEDIC -----------------------------------------------------------------

func _build_medic() -> void:
	var scrap := int(Game.state.get("scrap", 0))
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 10)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(left)
	left.add_child(_label("FIELD MEDIC", 20, RUST.lightened(0.25), FONT_DISPLAY))
	left.add_child(_label("MEDKITS   %d / %d" % [Game.potions(), Game.MAX_POTIONS], 18, GOLD, FONT_UI))
	left.add_child(_label("A medkit patches 50%% of max HP. Use it mid-fight with the MED button (or H).", 15, SAND, FONT_BODY, 420))
	var full := Game.potions() >= Game.MAX_POTIONS
	var poor := scrap < Game.POTION_COST
	var b := _button("BUY MEDKIT   %d scrap" % Game.POTION_COST, 20, RUST, BONE)
	b.custom_minimum_size = Vector2(320, 56)
	b.disabled = full or poor
	if full:
		b.text = "MEDKITS FULL"
	elif poor:
		b.text = "NEED %d SCRAP" % Game.POTION_COST
	else:
		b.pressed.connect(_buy_medic)
	left.add_child(b)
	left.add_child(_label("Deaths cost %d%% of your scrap and restart the wave." % roundi(Game.DEATH_TAX * 100.0), 14, SAND, FONT_BODY, 420))


func _buy_medic() -> void:
	if Game.buy_potion():
		Audio.play("reload_done", -6.0, 1.0)
		changed.emit()
	_rebuild()


# --- VENDOR ----------------------------------------------------------------

func _build_vendor() -> void:
	var scrap := int(Game.state.get("scrap", 0))

	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 8)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(left)
	left.add_child(_label("VENDOR  -  TODAY'S STOCK", 16, SAND, FONT_UI))
	if Game.shop_stock.is_empty():
		left.add_child(_label("Nothing on the shelf.\nClear an area to restock the vendor.", 16, SAND, FONT_BODY, 320))
	else:
		for i in Game.shop_stock.size():
			var it: Dictionary = Game.shop_stock[i]
			var price := Game.buy_price(it)
			var b := _item_button(it, "%s  %s  -  %d scrap" % [str(it.get("type_name", "")), Game.element_name(str(it.get("element", "kinetic"))), price])
			b.custom_minimum_size = Vector2(0, 64)
			b.disabled = scrap < price
			b.pressed.connect(_buy_offer.bind(i))
			left.add_child(b)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	_content.add_child(right)
	right.add_child(_label("SELL FROM PACK", 16, SAND, FONT_UI))
	var pack: Array = Game.state["backpack"]
	if pack.is_empty():
		right.add_child(_label("Pack is empty. Go loot something.", 16, SAND, FONT_BODY, 320))
	else:
		var scroll := ScrollContainer.new()
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.custom_minimum_size = Vector2(0, 240)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		right.add_child(scroll)
		var list := VBoxContainer.new()
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_theme_constant_override("separation", 6)
		scroll.add_child(list)
		for i in pack.size():
			var it: Dictionary = pack[i]
			var b := _item_button(it, "%s  -  sell +%d" % [str(it.get("type_name", "")), Game.sell_price(it)])
			b.custom_minimum_size = Vector2(0, 56)
			b.pressed.connect(_sell_pack.bind(i))
			list.add_child(b)


func _buy_offer(index: int) -> void:
	if Game.buy_from_shop(index):
		Audio.play("reload_done", -6.0, 1.0)
		changed.emit()
	_rebuild()


func _sell_pack(index: int) -> void:
	if Game.sell_backpack(index) > 0:
		Audio.play("ui_click", -6.0, 1.3)
		changed.emit()
	_rebuild()
