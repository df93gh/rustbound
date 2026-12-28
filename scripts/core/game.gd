extends Node
## Game autoload: persistent player state, data tables, save/load, input map.
## Scene-local logic does not live here; this is profile + rules data only.

const VERSION := "0.0.1-m0"
const SAVE_PATH := "user://save.json"
const DATA_DIR := "res://data/"

const MAX_LEVEL := 30
const START_HP := 100.0
const START_SCRAP := 25

var state: Dictionary = {}
var tables: Dictionary = {}   # name -> parsed JSON (rarities, weapons, ...)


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
		"weapons": [],        # [{...item}] equipped, max 2
		"backpack": [],       # [{...item}], max 12
		"equipped_slot": 0,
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
	Events.scrap_changed.emit(state.scrap)
