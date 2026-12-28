extends Node
## Game autoload: persistent player state, data tables, save/load, input map.
## Scene-local logic does not live here; this is profile + rules data only.

const VERSION := "0.4.0-m4"
const SAVE_PATH := "user://save.json"
const DATA_DIR := "res://data/"

const MAX_LEVEL := 30
const START_HP := 100.0
const START_SCRAP := 25
const BACKPACK_MAX := 12
const MAX_POTIONS := 5
const START_POTIONS := 2
const POTION_COST := 30
const POTION_HEAL := 0.5      # fraction of max hp
const DEATH_TAX := 0.15       # fraction of scrap lost on death

var state: Dictionary = {}
var tables: Dictionary = {}   # name -> parsed JSON (rarities, weapons, ...)
var shop_stock: Array = []    # vendor offers for the current intermission


func _ready() -> void:
	_register_input()
	_load_tables()
	load_game()


# --- input -----------------------------------------------------------------

func _register_input() -> void:
	# move
	_action("move_left", [_key(KEY_A), _key(KEY_LEFT), _axis(JOY_AXIS_LEFT_X, -1.0)])
	_action("move_right", [_key(KEY_D), _key(KEY_RIGHT), _axis(JOY_AXIS_LEFT_X, 1.0)])
	_action("move_up", [_key(KEY_W), _key(KEY_UP), _axis(JOY_AXIS_LEFT_Y, -1.0)])
	_action("move_down", [_key(KEY_S), _key(KEY_DOWN), _axis(JOY_AXIS_LEFT_Y, 1.0)])
	# aim (right stick on pad; mouse aim is read as a position by the player)
	_action("aim_left", [_axis(JOY_AXIS_RIGHT_X, -1.0)])
	_action("aim_right", [_axis(JOY_AXIS_RIGHT_X, 1.0)])
	_action("aim_up", [_axis(JOY_AXIS_RIGHT_Y, -1.0)])
	_action("aim_down", [_axis(JOY_AXIS_RIGHT_Y, 1.0)])
	# verbs
	_action("fire", [_mouse(MOUSE_BUTTON_LEFT), _joy(JOY_BUTTON_RIGHT_SHOULDER)])
	_action("reload", [_key(KEY_R), _joy(JOY_BUTTON_X)])
	_action("dash", [_key(KEY_SPACE), _joy(JOY_BUTTON_B)])
	_action("swap_weapon", [_key(KEY_Q), _joy(JOY_BUTTON_Y)])
	_action("interact", [_key(KEY_E), _joy(JOY_BUTTON_A)])
	_action("potion", [_key(KEY_H), _joy(JOY_BUTTON_DPAD_UP)])
	_action("pause", [_key(KEY_ESCAPE), _joy(JOY_BUTTON_START)])
	_action("debug_toggle", [_key(KEY_F3)])


func _action(name: StringName, events: Array) -> void:
	if InputMap.has_action(name):
		InputMap.erase_action(name)
	InputMap.add_action(name, 0.25)
	for e: InputEvent in events:
		InputMap.action_add_event(name, e)


func _key(k: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = k
	return e


func _mouse(button: MouseButton) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = button
	return e


func _joy(button: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	return e


func _axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	return e


# --- data ------------------------------------------------------------------

func _load_tables() -> void:
	for f in DirAccess.get_files_at(DATA_DIR):
		if not f.ends_with(".json"):
			continue
		var key := f.get_basename()
		var parsed: Variant = load_json(DATA_DIR + f)
		if parsed != null:
			tables[key] = parsed


## Returns parsed JSON or null (with a warning) so a bad data file degrades
## instead of crashing the game.
func load_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		push_warning("missing data file: %s" % path)
		return null
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if parsed == null:
		push_warning("bad JSON in %s" % path)
	return parsed


func table(name: String) -> Variant:
	return tables.get(name, null)


# --- profile state ---------------------------------------------------------

func new_state() -> Dictionary:
	return {
		"version": 1,
		"level": 1,
		"xp": 0,
		"scrap": START_SCRAP,
		"hp": START_HP,
		"class": "",
		"skill_points": 0,
		"skills": {},
		"weapons": [WeaponGen.starter()],   # equipped slots, max 2
		"backpack": [],       # [{...item}], max BACKPACK_MAX
		"equipped_slot": 0,
		"potions": START_POTIONS,
		"zones_cleared": 0,
		"stats": {"kills": 0, "runs": 0, "extractions": 0},
	}


func reset_state() -> void:
	state = new_state()
	Events.scrap_changed.emit(state.scrap)


func xp_to_next(level: int) -> int:
	return int(60.0 * pow(level, 1.35))


func add_xp(amount: int) -> void:
	var lvl_before: int = state.level
	var xp: int = state.xp + amount
	while lvl_before < MAX_LEVEL and xp >= xp_to_next(lvl_before):
		xp -= xp_to_next(lvl_before)
		lvl_before += 1
		state.level = lvl_before
		state.skill_points += 1
		state.hp = START_HP + 12.0 * (lvl_before - 1)   # level bump
		Events.level_up.emit(lvl_before)
	state.xp = xp
	Events.xp_gained.emit(amount, state.xp)


func add_scrap(amount: int) -> void:
	state.scrap = max(0, int(state.scrap) + amount)
	Events.scrap_changed.emit(state.scrap)


func save_game() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("save failed: %s" % error_string(FileAccess.get_open_error()))
		return
	f.store_string(JSON.stringify(state, "\t"))
	f.close()


func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		reset_state()
		return
	var parsed: Variant = load_json(SAVE_PATH)
	if typeof(parsed) != TYPE_DICTIONARY:
		reset_state()
		return
	state = new_state()
	state.merge(parsed, true)
	if (state.get("weapons", []) as Array).is_empty():
		state["weapons"] = [WeaponGen.starter()]
	Events.scrap_changed.emit(state.scrap)


# --- items -----------------------------------------------------------------

func rarity_color(rarity: String) -> Color:
	var tab: Variant = table("rarities")
	if tab == null:
		return Color("e8e8e8")
	var tier: Dictionary = tab.get("tiers", {}).get(rarity, {})
	return Color(str(tier.get("color", "#e8e8e8")))


func element_color(element: String) -> Color:
	var tab: Variant = table("weapons")
	if tab == null:
		return Color("ffe9b8")
	var el: Dictionary = tab.get("elements", {}).get(element, {})
	return Color(str(el.get("color", "#ffe9b8")))


func element_name(element: String) -> String:
	var tab: Variant = table("weapons")
	if tab == null:
		return element
	var el: Dictionary = tab.get("elements", {}).get(element, {})
	return str(el.get("name", element))


func current_weapon() -> Dictionary:
	var arr: Array = state.get("weapons", [])
	if arr.is_empty():
		return {}
	var slot := clampi(int(state.get("equipped_slot", 0)), 0, arr.size() - 1)
	return arr[slot]


## Returns "equipped" | "pack" | "sold" (pack full -> auto sold for scrap).
func add_item(item: Dictionary) -> String:
	var weapons: Array = state["weapons"]
	if weapons.size() < 2:
		weapons.append(item)
		state["equipped_slot"] = weapons.size() - 1
		return "equipped"
	var pack: Array = state["backpack"]
	if pack.size() < BACKPACK_MAX:
		pack.append(item)
		return "pack"
	add_scrap(sell_price(item))
	return "sold"


func equip_from_backpack(index: int) -> bool:
	var pack: Array = state["backpack"]
	var weapons: Array = state["weapons"]
	if index < 0 or index >= pack.size():
		return false
	var item: Dictionary = pack[index]
	pack.remove_at(index)
	if weapons.is_empty():
		weapons.append(item)
		state["equipped_slot"] = 0
	else:
		var slot := clampi(int(state["equipped_slot"]), 0, weapons.size() - 1)
		var old: Dictionary = weapons[slot]
		weapons[slot] = item
		pack.append(old)
	Events.item_equipped.emit(item, int(state["equipped_slot"]))
	return true


func equip_slot(slot: int) -> void:
	var arr: Array = state["weapons"]
	if slot >= 0 and slot < arr.size():
		state["equipped_slot"] = slot
		Events.weapon_swapped.emit(slot)


func swap_weapon() -> int:
	var arr: Array = state["weapons"]
	if arr.size() < 2:
		return int(state.get("equipped_slot", 0))
	equip_slot((int(state.get("equipped_slot", 0)) + 1) % arr.size())
	return int(state["equipped_slot"])


func sell_price(item: Dictionary) -> int:
	return maxi(1, int(round(float(item.get("value", 10)) * 0.5)))


func buy_price(item: Dictionary) -> int:
	return maxi(1, int(round(float(item.get("value", 10)))))


func sell_backpack(index: int) -> int:
	var pack: Array = state["backpack"]
	if index < 0 or index >= pack.size():
		return 0
	var item: Dictionary = pack[index]
	var gain := sell_price(item)
	pack.remove_at(index)
	add_scrap(gain)
	return gain


# --- vendor ----------------------------------------------------------------

func restock_shop(level: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	shop_stock = []
	for _i in 4:
		shop_stock.append(WeaponGen.generate(rng, level + 1, 1.25))


func buy_from_shop(index: int) -> bool:
	if index < 0 or index >= shop_stock.size():
		return false
	var item: Dictionary = shop_stock[index]
	var price := buy_price(item)
	if int(state["scrap"]) < price:
		return false
	add_scrap(-price)
	shop_stock.remove_at(index)
	add_item(item)
	return true


# --- skills ----------------------------------------------------------------

func has_skill(id: String) -> bool:
	return bool(state.get("skills", {}).get(id, false))


func skill_tracks() -> Array:
	var tab: Variant = table("skills")
	if tab == null:
		return []
	return tab.get("tracks", [])


func skill_node(id: String) -> Dictionary:
	for track in skill_tracks():
		for node in track.get("nodes", []):
			if str(node.get("id", "")) == id:
				return node
	return {}


func can_buy_skill(id: String) -> bool:
	if has_skill(id) or int(state.get("skill_points", 0)) <= 0:
		return false
	var node := skill_node(id)
	if node.is_empty():
		return false
	var req := str(node.get("req", ""))
	return req == "" or has_skill(req)


func buy_skill(id: String) -> bool:
	if not can_buy_skill(id):
		return false
	state["skills"][id] = true
	state["skill_points"] = int(state["skill_points"]) - 1
	Events.skill_bought.emit(id)
	return true


# --- medkits (potions) -----------------------------------------------------

func zones_total() -> int:
	var t: Variant = table("zones")
	if t is Dictionary:
		return (t.get("zones", []) as Array).size()
	return 0


func potions() -> int:
	return int(state.get("potions", 0))


func buy_potion() -> bool:
	if potions() >= MAX_POTIONS or int(state.get("scrap", 0)) < POTION_COST:
		return false
	add_scrap(-POTION_COST)
	state["potions"] = potions() + 1
	Events.potion_used.emit(potions())
	return true


func use_potion() -> bool:
	if potions() <= 0:
		return false
	state["potions"] = potions() - 1
	Events.potion_used.emit(potions())
	return true


## Death tax: lose a slice of scrap. Returns the amount lost.
func death_penalty() -> int:
	var scrap := int(state.get("scrap", 0))
	var loss := int(floor(float(scrap) * DEATH_TAX))
	if loss > 0:
		add_scrap(-loss)
	return loss
