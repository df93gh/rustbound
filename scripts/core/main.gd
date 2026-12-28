extends Control
## Entry point. Root is a Control (not Node2D) so full-rect anchors resolve
## against the viewport; the world and UI layers both hang off this node.
## M0: boot card proving the toolchain works. M1+: Title -> Hub -> Run.

const INK := Color("14110f")
const BONE := Color("e8dcc0")
const RUST := Color("b4462c")
const SAND := Color("c9a66b")
const CYAN := Color("3fd0d4")

const FONT_DISPLAY := preload("res://assets/fonts/NotoSans-Black.ttf")
const FONT_UI := preload("res://assets/fonts/NotoSans-Bold.ttf")
const FONT_BODY := preload("res://assets/fonts/NotoSans-Regular.ttf")

var _stat_label: Label
var _taps := 0
var _frames_in_window := 0
var _window_time := 0.0
var _fps := 0.0
var _frame_total := 0


# Short-lived ring drawn at the touch point so taps are visible in mirrors and
# screenshots. Without input feedback a static card looks frozen.
class TapRing extends Control:
	func _draw() -> void:
		draw_arc(Vector2.ZERO, 14.0, 0.0, TAU, 28, INK, 7.0, true)
		draw_arc(Vector2.ZERO, 14.0, 0.0, TAU, 28, BONE, 3.0, true)


func _ready() -> void:
	_build_boot_card()


func _process(delta: float) -> void:
	# Liveness telemetry: if these numbers move, the main loop is running.
	_frames_in_window += 1
	_frame_total += 1
	_window_time += delta
	if _window_time >= 0.25:
		_fps = _frames_in_window / _window_time
		_frames_in_window = 0
		_window_time = 0.0
		_refresh_stats()


func _input(event: InputEvent) -> void:
	var pos := Vector2.ZERO
	var pressed := false
	if OS.has_feature("mobile"):
		# Touch only: emulate_mouse_from_touch would double count via the mouse twin.
		if event is InputEventScreenTouch:
			pressed = (event as InputEventScreenTouch).pressed
			pos = (event as InputEventScreenTouch).position
	else:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				pressed = mb.pressed
				pos = mb.position
	if not pressed:
		return
	_taps += 1
	_refresh_stats()
	_spawn_tap_ring(pos)


func _spawn_tap_ring(pos: Vector2) -> void:
	var ring := TapRing.new()
	ring.position = pos
	ring.scale = Vector2(0.6, 0.6)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ring)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector2(2.6, 2.6), 0.35).set_ease(Tween.EASE_OUT)
	tw.tween_property(ring, "modulate:a", 0.0, 0.35)
	tw.chain().tween_callback(ring.queue_free)


func _refresh_stats() -> void:
	if _stat_label == null:
		return
	var vs := get_viewport_rect().size
	_stat_label.text = "%d fps  /  frame %d  /  taps %d  /  %dx%d" % [
		roundi(_fps), _frame_total, _taps, roundi(vs.x), roundi(vs.y)]


func _build_boot_card() -> void:
	var bg := ColorRect.new()
	bg.color = INK
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	# Preset must run after add_child: before entering the tree the parent rect
	# is empty and the control collapses to zero size.
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(box)

	box.add_child(_label("RUSTBOUND", 96, BONE, FONT_DISPLAY))

	var rule := ColorRect.new()
	rule.color = RUST
	rule.custom_minimum_size = Vector2(0, 6)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(rule)

	box.add_child(_label("Kestrel-9 wants its guns back.", 26, SAND, FONT_BODY))
	box.add_child(_spacer(26))

	box.add_child(_label("boot ok  /  v%s  /  godot %s" % [Game.VERSION, Engine.get_version_info().string], 18, CYAN, FONT_UI))
	box.add_child(_label("M0 boot card  -  M1 adds the arena", 16, RUST, FONT_UI))
	box.add_child(_spacer(14))

	_stat_label = _label("", 18, BONE, FONT_UI)
	box.add_child(_stat_label)
	box.add_child(_label("tap / click anywhere to test input", 15, SAND, FONT_BODY))
	_refresh_stats()


func _label(text: String, size: int, color: Color, font: Font) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _spacer(h: int) -> Control:
	var s := Control.new()
	s.custom_minimum_size = Vector2(0, h)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return s
