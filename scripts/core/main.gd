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


func _ready() -> void:
	_build_boot_card()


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


func _label(text: String, size: int, color: Color, font: Font) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _spacer(h: int) -> Control:
	var s := Control.new()
	s.custom_minimum_size = Vector2(0, h)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return s
