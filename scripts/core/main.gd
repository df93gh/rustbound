extends Control
## App entry. Screen flow: Title -> Run. Owns pause and death overlays.
## Root is a Control (not Node2D) so full-rect anchors resolve against the
## viewport; Main is PROCESS_MODE_ALWAYS so overlay buttons work while paused,
## and the world/HUD/touch nodes are explicitly set PAUSABLE.

enum Screen { TITLE, RUN }

const INK := Color("14110f")
const BONE := Color("e8dcc0")
const SAND := Color("c9a66b")
const RUST := Color("b4462c")
const RUST_DARK := Color("6e2a1c")

const FONT_DISPLAY := preload("res://assets/fonts/NotoSans-Black.ttf")
const FONT_UI := preload("res://assets/fonts/NotoSans-Bold.ttf")
const FONT_BODY := preload("res://assets/fonts/NotoSans-Regular.ttf")
const ARENA_SCRIPT := preload("res://scripts/world/arena.gd")
const HUD_SCRIPT := preload("res://scripts/ui/hud.gd")
const TOUCH_SCRIPT := preload("res://scripts/ui/touch_controls.gd")

var _screen := Screen.TITLE
var _world: Node2D = null
var _hud: Control = null
var _touch: Control = null
var _title: Control = null
var _overlay: Control = null
var _ui: CanvasLayer = null
var _ui_root: Control = null
var _paused := false
var _touch_mode := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_touch_mode = OS.has_feature("mobile") or "--touch" in OS.get_cmdline_user_args()
	# Screen-space UI layer: anything in canvas layer 0 (where the arena camera
	# lives) gets dragged around by the camera, so HUD/touch/menus need this.
	_ui = CanvasLayer.new()
	_ui.layer = 5
	add_child(_ui)
	_ui_root = Control.new()
	_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_ui_root)
	_ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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
	box.add_theme_constant_override("separation", 12)
	center.add_child(box)

	box.add_child(_label("RUSTBOUND", 96, BONE, FONT_DISPLAY))
	var rule := ColorRect.new()
	rule.color = RUST
	rule.custom_minimum_size = Vector2(0, 6)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(rule)
	box.add_child(_label("Kestrel-9 wants its guns back.", 24, SAND, FONT_BODY))
	box.add_child(_spacer(28))

	var btn := Button.new()
	btn.text = "DEPLOY"
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_override("font", FONT_DISPLAY)
	btn.add_theme_font_size_override("font_size", 34)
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
		sb.set_content_margin_all(14)
		btn.add_theme_stylebox_override(state, sb)
	btn.custom_minimum_size = Vector2(300, 84)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.pressed.connect(_start_run)
	box.add_child(btn)

	box.add_child(_spacer(20))
	var hint := ("Left stick move  /  right stick aim + fire  /  DASH, RLD" if _touch_mode
		else "WASD move  /  mouse aim  /  LMB fire  /  R reload  /  SPACE dash  /  ESC pause")
	box.add_child(_label(hint, 15, SAND, FONT_UI))
	box.add_child(_label("v%s  -  vertical slice M1" % Game.VERSION, 13, Color("6a5f52"), FONT_UI))


func _clear_title() -> void:
	if _title != null and is_instance_valid(_title):
		_title.queue_free()
	_title = null


# --- run -------------------------------------------------------------------

func _start_run() -> void:
	if _screen != Screen.TITLE:
		return
	_screen = Screen.RUN
	_clear_title()
	Audio.play("ui_click", -6.0)

	_world = ARENA_SCRIPT.new()
	_world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_world)

	_hud = HUD_SCRIPT.new()
	_hud.process_mode = Node.PROCESS_MODE_PAUSABLE
	_hud.player = _world.player
	_ui_root.add_child(_hud)
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	if _touch_mode:
		_touch = TOUCH_SCRIPT.new()
		_touch.process_mode = Node.PROCESS_MODE_PAUSABLE
		_touch.player = _world.player
		_ui_root.add_child(_touch)
		_touch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_touch.pause_pressed.connect(_toggle_pause)
		_world.player.set_touch_mode(true)

	Events.player_died.connect(_on_player_died)
	Events.player_respawned.connect(_on_player_respawned)
	_world.begin()


func _on_player_died() -> void:
	_show_overlay("DOWN", "respawning...", [])


func _on_player_respawned() -> void:
	_clear_overlay()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and _screen == Screen.RUN:
		_toggle_pause()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept") and _screen == Screen.TITLE:
		_start_run()
		get_viewport().set_input_as_handled()


# --- pause / overlays ------------------------------------------------------

func _toggle_pause() -> void:
	if _screen != Screen.RUN:
		return
	_paused = not _paused
	get_tree().paused = _paused
	if _paused:
		_show_overlay("PAUSED", "the Scar waits", [
			["RESUME", _toggle_pause],
			["QUIT TO TITLE", _quit_to_title],
		])
	else:
		_clear_overlay()


## Dim overlay with a title, subtitle and optional buttons.
## buttons: Array of [label, Callable]; empty = passive overlay (no input).
func _show_overlay(title_text: String, sub_text: String, buttons: Array) -> void:
	_clear_overlay()
	_overlay = _add_full(Control.new())

	var bg := ColorRect.new()
	bg.color = Color(INK, 0.66)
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

	box.add_child(_label(title_text, 88, BONE, FONT_DISPLAY))
	box.add_child(_label(sub_text, 20, SAND, FONT_BODY))
	if not buttons.is_empty():
		box.add_child(_spacer(18))
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 18)
		box.add_child(row)
		for entry in buttons:
			var b := Button.new()
			b.text = entry[0]
			b.focus_mode = Control.FOCUS_NONE
			b.add_theme_font_override("font", FONT_UI)
			b.add_theme_font_size_override("font_size", 24)
			for cname in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
				b.add_theme_color_override(cname, INK)
			for state in ["normal", "hover", "pressed"]:
				var sb := StyleBoxFlat.new()
				sb.bg_color = RUST if state != "pressed" else RUST_DARK
				if state == "hover":
					sb.bg_color = Color("c85a3c")
				sb.border_color = INK
				sb.set_border_width_all(5)
				sb.set_content_margin_all(12)
				b.add_theme_stylebox_override(state, sb)
			b.custom_minimum_size = Vector2(240, 64)
			b.pressed.connect(entry[1])
			row.add_child(b)


func _clear_overlay() -> void:
	if _overlay != null and is_instance_valid(_overlay):
		_overlay.queue_free()
	_overlay = null


func _quit_to_title() -> void:
	get_tree().paused = false
	_paused = false
	_clear_overlay()
	if Events.player_died.is_connected(_on_player_died):
		Events.player_died.disconnect(_on_player_died)
	if Events.player_respawned.is_connected(_on_player_respawned):
		Events.player_respawned.disconnect(_on_player_respawned)
	for n in [_world, _hud, _touch]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	_world = null
	_hud = null
	_touch = null
	_show_title()


# --- helpers ---------------------------------------------------------------

## Full-rect child. Preset is applied AFTER add_child: before entering the tree
## the parent rect is empty and the control collapses to zero size.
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
