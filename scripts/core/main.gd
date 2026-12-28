extends Node2D
## Entry point. M0: boot card proving the toolchain works. Later it routes
## Title -> Hub -> Run and owns the UI layer above the world.

const INK := Color("14110f")
const BONE := Color("e8dcc0")
const RUST := Color("b4462c")
const SAND := Color("c9a66b")
const CYAN := Color("3fd0d4")


func _ready() -> void:
	_build_boot_card()


func _build_boot_card() -> void:
	var bg := ColorRect.new()
	bg.color = INK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	center.add_child(box)

	box.add_child(_label("RUSTBOUND", 72, BONE))
	box.add_child(_label("Kestrel-9 wants its guns back.", 20, SAND))
	box.add_child(_spacer(18))

	var info := _label("boot ok  /  v%s  /  godot %s" % [Game.VERSION, Engine.get_version_info().string], 16, CYAN)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(info)

	var hint := _label("M0 boot card - M1 adds the arena.", 14, RUST)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(hint)


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _spacer(h: int) -> Control:
	var s := Control.new()
	s.custom_minimum_size = Vector2(0, h)
	return s
