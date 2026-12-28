extends Control
## App entry. Flow: Title -> CINDERCLIFF hub (trader, medic, three zone doors)
## -> zone arenas walked through via exit gates -> boss -> back to town.
## Rooms are loaded by walking into doors/gates (Events.world_exit), not menus.
## Main is PROCESS_MODE_ALWAYS; world/HUD/touch are explicitly PAUSABLE.
## All screen-space UI lives under _ui (CanvasLayer 5): canvas layer 0 is
## moved by the arena camera.

enum Screen { TITLE, TOWN, RUN }

const INK := Color("14110f")
const BONE := Color("e8dcc0")
const SAND := Color("c9a66b")
const RUST := Color("b4462c")
const RUST_DARK := Color("6e2a1c")
const GOLD := Color("ffd35a")

const FONT_DISPLAY := preload("res://assets/fonts/NotoSans-Black.ttf")
const FONT_UI := preload("res://assets/fonts/NotoSans-Bold.ttf")
const FONT_BODY := preload("res://assets/fonts/NotoSans-Regular.ttf")
const ARENA_SCRIPT := preload("res://scripts/world/arena.gd")
const HUD_SCRIPT := preload("res://scripts/ui/hud.gd")
const TOUCH_SCRIPT := preload("res://scripts/ui/touch_controls.gd")
const MENU_SCRIPT := preload("res://scripts/ui/menu_ui.gd")

var _screen := Screen.TITLE
var _ui: CanvasLayer = null
var _ui_root: Control = null
var _world: Node2D = null
var _hud: Control = null
var _touch: Control = null
var _title: Control = null
var _overlay: Control = null
var _menu: Control = null
var _paused := false
var _touch_mode := false
var _overlay_kind := ""
var _zones: Array = []
var _zone_idx := 0
var _arena_idx := 0
var _zone: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_touch_mode = OS.has_feature("mobile") or "--touch" in OS.get_cmdline_user_args()
	_ui = CanvasLayer.new()
	_ui.layer = 5
	add_child(_ui)
	_ui_root = Control.new()
	_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_ui_root)
	_ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var ztab: Variant = Game.table("zones")
	if ztab is Dictionary:
		_zones = ztab.get("zones", [])
	_show_title()


# --- title -----------------------------------------------------------------

func _show_title() -> void:
	_screen = Screen.TITLE
	_title = _add_full(Control.new())

	var bg := ColorRect.new()
	bg.color = INK
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	center.add_child(box)

	box.add_child(_label("RUSTBOUND", 92, BONE, FONT_DISPLAY))
	var rule := ColorRect.new()
	rule.color = RUST
	rule.custom_minimum_size = Vector2(0, 6)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(rule)
	box.add_child(_label("Kestrel-9 wants its guns back.", 22, SAND, FONT_BODY))
	box.add_child(_spacer(20))

	var btn := Button.new()
	btn.text = "DEPLOY"
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_override("font", FONT_DISPLAY)
	btn.add_theme_font_size_override("font_size", 32)
	for cname in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(cname, INK)
	for state in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = RUST
		if state == "hover":
			sb.bg_color = Color("c85a3c")
		elif state == "pressed":
			sb.bg_color = RUST_DARK
		sb.border_color = INK
		sb.set_border_width_all(6)
		sb.set_content_margin_all(12)
		btn.add_theme_stylebox_override(state, sb)
	btn.custom_minimum_size = Vector2(280, 76)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.pressed.connect(_start_run)
	box.add_child(btn)

	box.add_child(_spacer(14))
	var st := Game.state
	box.add_child(_label("RUSTER  LV %d   SCRAP %d   KILLS %d   ZONES %d/%d" % [
		int(st.get("level", 1)), int(st.get("scrap", 0)),
		int(st.get("stats", {}).get("kills", 0)), int(st.get("zones_cleared", 0)), Game.zones_total()], 16, GOLD, FONT_UI))
	var hint := ("Sticks to move and shoot  /  DASH, RLD, SWAP, MED  /  walk into gates\nPAUSE (top right) for PACK, SKILLS, VENDOR, MEDIC" if _touch_mode
		else "WASD + mouse  /  R reload  /  SPACE dash  /  Q swap  /  H medkit  /  E use  /  ESC pause")
	box.add_child(_label(hint, 14, SAND, FONT_UI))
	box.add_child(_label("v%s  -  town hub, 3 zones, loot, skills" % Game.VERSION, 12, Color("6a5f52"), FONT_UI))


func _clear_title() -> void:
	if _title != null and is_instance_valid(_title):
		_title.queue_free()
	_title = null


# --- run lifecycle ---------------------------------------------------------

func _start_run() -> void:
	if _screen != Screen.TITLE:
		return
	_clear_title()
	_clear_overlay()
	_clear_menu()
	Audio.play("ui_click", -6.0)
	_paused = false
	_zone_idx = 0
	_arena_idx = 0
	Game.state["stats"]["runs"] = int(Game.state["stats"].get("runs", 0)) + 1

	_hud = HUD_SCRIPT.new()
	_hud.process_mode = Node.PROCESS_MODE_PAUSABLE
	_ui_root.add_child(_hud)
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _touch_mode:
		_touch = TOUCH_SCRIPT.new()
		_touch.process_mode = Node.PROCESS_MODE_PAUSABLE
		_ui_root.add_child(_touch)
		_touch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_touch.pause_pressed.connect(_toggle_pause)

	Events.player_died.connect(_on_player_died)
	Events.player_respawned.connect(_on_player_respawned)
	Events.arena_cleared.connect(_on_arena_cleared)
	Events.level_up.connect(_on_level_up)
	Events.skill_bought.connect(_on_skill_bought)
	Events.item_equipped.connect(_on_item_equipped)
	Events.weapon_swapped.connect(_on_weapon_swapped)
	Events.world_exit.connect(_on_world_exit)
	Events.npc_interact.connect(_on_npc_interact)

	_enter_town(-1)


func _enter_town(cleared_zone: int) -> void:
	_screen = Screen.TOWN
	_zone_idx = 0
	_arena_idx = 0
	_zone = {}
	# the trader restocks every time you walk into Cindercliff
	Game.restock_shop(1 + 3 * int(Game.state.get("zones_cleared", 0)))
	_load_room(true, 0, 0)
	if cleared_zone >= 0 and cleared_zone < _zones.size():
		_hud.show_banner(str(_zones[cleared_zone].get("outro", "ZONE CLEARED")), GOLD, 2.6)


func _enter_zone(zi: int) -> void:
	_zone_idx = clampi(zi, 0, _zones.size() - 1)
	_zone = _zones[_zone_idx]
	_arena_idx = 0
	_screen = Screen.RUN
	_load_room(false, _zone_idx, 0)


func _load_room(town: bool, zone_idx: int, arena_idx: int) -> void:
	_clear_overlay()
	_clear_menu()
	if _world != null and is_instance_valid(_world):
		_world.queue_free()
	_world = ARENA_SCRIPT.new()
	_world.process_mode = Node.PROCESS_MODE_PAUSABLE
	if town:
		_world.configure_town()
	else:
		_world.configure(_zones[zone_idx], arena_idx)
		_zone = _zones[zone_idx]
	add_child(_world)
	if _hud != null:
		_hud.player = _world.player
		_hud.arena = _world
	if _touch != null:
		_touch.player = _world.player
		_world.player.set_touch_mode(true)
	_world.begin()


func _on_world_exit(kind: String, value: int) -> void:
	if kind == "zone":
		_enter_zone(value)
	elif kind == "arena":
		var arenas: Array = _zone.get("arenas", [])
		if _arena_idx < arenas.size() - 1:
			_arena_idx += 1
			_load_room(false, _zone_idx, _arena_idx)
		else:
			# zone finished: bank progress, save, walk back into town
			Game.state["zones_cleared"] = maxi(int(Game.state.get("zones_cleared", 0)), _zone_idx + 1)
			Game.save_game()
			_enter_town(_zone_idx)


func _on_npc_interact(kind: String) -> void:
	if kind == "vendor":
		_open_menu("vendor")
	elif kind == "medic":
		_open_menu("medic")


func _on_arena_cleared(_arena_index: int) -> void:
	# exit gate opens in Arena; nothing else to do here
	pass


# --- events ----------------------------------------------------------------

func _on_player_died() -> void:
	if _screen == Screen.RUN and not _paused:
		var loss := 0
		if _world != null and is_instance_valid(_world):
			loss = _world.last_death_loss
		var sub := "respawning..." if loss <= 0 else "lost %d scrap  -  wave restarts" % loss
		_show_overlay("DOWN", sub, [], false, "down")


func _on_player_respawned() -> void:
	if not _paused:
		_clear_overlay()


func _on_level_up(_level: int) -> void:
	_refresh_player()


func _on_skill_bought(_id: String) -> void:
	_refresh_player()


func _on_item_equipped(_item: Dictionary, _slot: int) -> void:
	_refresh_player()


func _on_weapon_swapped(_slot: int) -> void:
	_refresh_player()


func _refresh_player() -> void:
	if _world != null and is_instance_valid(_world) and _world.player != null:
		_world.player.refresh_loadout(true)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and _screen != Screen.TITLE and _menu == null:
		_toggle_pause()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept") and _screen == Screen.TITLE:
		_start_run()
		get_viewport().set_input_as_handled()


# --- pause / overlays ------------------------------------------------------

func _toggle_pause() -> void:
	if _screen == Screen.TITLE:
		return
	_paused = not _paused
	get_tree().paused = _paused
	if _paused:
		_show_pause_overlay()
	else:
		_clear_overlay()


func _show_pause_overlay() -> void:
	_show_overlay("PAUSED", "the Scar waits", [
		["RESUME", _toggle_pause],
		["PACK", _open_pack],
		["SKILLS", _open_skills],
		["VENDOR", _open_vendor],
		["MEDIC", _open_medic],
		["QUIT TO TITLE", _quit_to_title],
	], false, "pause")


## Dim overlay with title, subtitle and optional buttons.
## buttons: Array of [label, Callable]; empty = passive overlay (no input).
func _show_overlay(title_text: String, sub_text: String, buttons: Array, big_title: bool = false, kind: String = "") -> void:
	_clear_overlay()
	_overlay_kind = kind
	if _touch != null and is_instance_valid(_touch):
		_touch.enabled = false
		_touch.reset_sticks()
	if _hud != null and is_instance_valid(_hud):
		_hud.clear_banner()
	_overlay = _add_full(Control.new())

	var bg := ColorRect.new()
	bg.color = Color(INK, 0.70)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP if not buttons.is_empty() else Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	center.add_child(box)

	box.add_child(_label(title_text, 68 if big_title else 78, BONE, FONT_DISPLAY))
	if sub_text != "":
		box.add_child(_label(sub_text, 19, SAND, FONT_BODY))
	if not buttons.is_empty():
		box.add_child(_spacer(10))
		if buttons.size() > 2:
			var col := VBoxContainer.new()
			col.alignment = BoxContainer.ALIGNMENT_CENTER
			col.add_theme_constant_override("separation", 8)
			box.add_child(col)
			for entry in buttons:
				col.add_child(_overlay_button(entry[0], entry[1], 250, 50))
		else:
			var row := HBoxContainer.new()
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			row.add_theme_constant_override("separation", 16)
			box.add_child(row)
			for entry in buttons:
				row.add_child(_overlay_button(entry[0], entry[1], 260, 64))


func _overlay_button(text: String, cb: Callable, w: int, h: int) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", FONT_UI)
	b.add_theme_font_size_override("font_size", 21)
	for cname in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(cname, INK)
	for state in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = RUST if state != "pressed" else RUST_DARK
		if state == "hover":
			sb.bg_color = Color("c85a3c")
		sb.border_color = INK
		sb.set_border_width_all(5)
		sb.set_content_margin_all(8)
		b.add_theme_stylebox_override(state, sb)
	b.custom_minimum_size = Vector2(w, h)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(cb)
	return b


func _clear_overlay() -> void:
	if _overlay != null and is_instance_valid(_overlay):
		_overlay.queue_free()
	_overlay = null
	if _touch != null and is_instance_valid(_touch):
		_touch.enabled = true


# --- menu (pack / skills / vendor / medic) ---------------------------------

func _open_menu(tab: String) -> void:
	if _menu != null and is_instance_valid(_menu):
		return
	Audio.play("ui_click", -8.0)
	# raw touch handler (_input) runs before GUI input: gate it while a menu is up
	if _touch != null and is_instance_valid(_touch):
		_touch.enabled = false
		_touch.reset_sticks()
	_menu = MENU_SCRIPT.new()
	_menu.tab = tab
	_ui_root.add_child(_menu)
	_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu.closed.connect(_on_menu_closed)
	_menu.changed.connect(_refresh_player)


func _open_pack() -> void:
	_open_menu("pack")


func _open_skills() -> void:
	_open_menu("skills")


func _open_vendor() -> void:
	_open_menu("vendor")


func _open_medic() -> void:
	_open_menu("medic")


func _clear_menu() -> void:
	if _menu != null and is_instance_valid(_menu):
		_menu.queue_free()
	_menu = null


func _on_menu_closed() -> void:
	_clear_menu()
	if _overlay_kind == "pause" and _paused:
		_show_pause_overlay()
		return
	if not _paused and _touch != null and is_instance_valid(_touch):
		_touch.enabled = true


func _quit_to_title() -> void:
	get_tree().paused = false
	_paused = false
	Game.save_game()
	_clear_overlay()
	_clear_menu()
	for sig in [[Events.player_died, _on_player_died], [Events.player_respawned, _on_player_respawned],
			[Events.arena_cleared, _on_arena_cleared], [Events.level_up, _on_level_up],
			[Events.skill_bought, _on_skill_bought], [Events.item_equipped, _on_item_equipped],
			[Events.weapon_swapped, _on_weapon_swapped], [Events.world_exit, _on_world_exit],
			[Events.npc_interact, _on_npc_interact]]:
		if (sig[0] as Signal).is_connected(sig[1] as Callable):
			(sig[0] as Signal).disconnect(sig[1] as Callable)
	for n in [_world, _hud, _touch]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	_world = null
	_hud = null
	_touch = null
	_show_title()


# --- helpers ---------------------------------------------------------------

## Full-rect child in the UI layer. Preset is applied AFTER add_child: before
## entering the tree the parent rect is empty and the control collapses.
func _add_full(c: Control) -> Control:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c


func _label(text: String, fsize: int, color: Color, font: Font) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", fsize)
	l.add_theme_color_override("font_color", color)
	return l


func _spacer(h: int) -> Control:
	var s := Control.new()
	s.custom_minimum_size = Vector2(0, h)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return s
