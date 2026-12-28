extends Control
## On-screen twin sticks + DASH / RLD / pause for touch play.
## Uses _input (not _gui_input) so it does not depend on GUI picking and sits
## under no other controls. On desktop it only runs when forced with --touch,
## where the mouse drives a single stick at a time (dev testing).

signal pause_pressed

const INK := Color("14110f")
const BONE := Color("e8dcc0")
const SAND := Color("c9a66b")
const RUST := Color("b4462c")
const RUST_DARK := Color("6e2a1c")
const CYAN := Color("3fd0d4")
const GOLD := Color("ffd35a")
const FONT_UI := preload("res://assets/fonts/NotoSans-Bold.ttf")

const STICK_R := 96.0
const KNOB_R := 40.0
const BTN_R := 40.0
const PAUSE_R := 32.0
const IDLE := -99            # sentinel (touch ids are >= 0, mouse id is -1)

var player: Node = null
var enabled := true

var _mouse_mode := false
var _move_id := IDLE
var _move_origin := Vector2.ZERO
var _move_vec := Vector2.ZERO
var _aim_id := IDLE
var _aim_origin := Vector2.ZERO
var _aim_vec := Vector2.ZERO
var _btn_id := IDLE
var _btn_name := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mouse_mode = not OS.has_feature("mobile")


func _input(event: InputEvent) -> void:
	if not enabled:
		return
	if _mouse_mode:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_press(-1, mb.position)
				else:
					_release(-1)
				get_viewport().set_input_as_handled()
		elif event is InputEventMouseMotion:
			var mm := event as InputEventMouseMotion
			if mm.button_mask & MOUSE_BUTTON_MASK_LEFT:
				_drag(-1, mm.position)
				get_viewport().set_input_as_handled()
	else:
		if event is InputEventScreenTouch:
			var st := event as InputEventScreenTouch
			if st.pressed:
				_press(st.index, st.position)
			else:
				_release(st.index)
			get_viewport().set_input_as_handled()
		elif event is InputEventScreenDrag:
			var sd := event as InputEventScreenDrag
			_drag(sd.index, sd.position)
			get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if not enabled:
		# overlay/menu is up: drop any held stick and stop feeding the player
		if _move_id != IDLE or _aim_id != IDLE or _btn_id != IDLE:
			reset_sticks()
		if player != null and is_instance_valid(player):
			player.set_move_stick(Vector2.ZERO)
			player.set_aim_stick(Vector2.ZERO)
		queue_redraw()
		return
	if player != null and is_instance_valid(player):
		player.set_move_stick(_move_vec)
		player.set_aim_stick(_aim_vec)
	queue_redraw()


func reset_sticks() -> void:
	_move_id = IDLE
	_move_vec = Vector2.ZERO
	_aim_id = IDLE
	_aim_vec = Vector2.ZERO
	_btn_id = IDLE
	_btn_name = ""


# --- geometry --------------------------------------------------------------

func _button_centers() -> Dictionary:
	return {
		"pause": Vector2(size.x - 58.0, 50.0),
		"swap": Vector2(size.x * 0.5 - 186.0, size.y - 84.0),
		"dash": Vector2(size.x * 0.5 - 62.0, size.y - 84.0),
		"reload": Vector2(size.x * 0.5 + 62.0, size.y - 84.0),
		"med": Vector2(size.x * 0.5 + 186.0, size.y - 84.0),
		"use": Vector2(size.x - 96.0, size.y - 250.0),
	}


func _button_at(pos: Vector2) -> String:
	var c := _button_centers()
	if pos.distance_to(c["pause"]) <= PAUSE_R + 8.0:
		return "pause"
	if pos.distance_to(c["dash"]) <= BTN_R:
		return "dash"
	if pos.distance_to(c["reload"]) <= BTN_R:
		return "reload"
	if pos.distance_to(c["swap"]) <= BTN_R:
		return "swap"
	if pos.distance_to(c["med"]) <= BTN_R:
		return "med"
	if _prompt_active() and pos.distance_to(c["use"]) <= 50.0:
		return "use"
	return ""


# --- stick/button state ----------------------------------------------------

func _press(id: int, pos: Vector2) -> void:
	var b := _button_at(pos)
	if b != "":
		_btn_id = id
		_btn_name = b
		_activate(b)
		return
	if pos.x < size.x * 0.5:
		if _move_id == IDLE:
			_move_id = id
			_move_origin = pos
			_move_vec = Vector2.ZERO
	else:
		if _aim_id == IDLE:
			_aim_id = id
			_aim_origin = pos
			_aim_vec = Vector2.ZERO


func _drag(id: int, pos: Vector2) -> void:
	if id == _move_id and _move_id != IDLE:
		_move_vec = ((pos - _move_origin) / STICK_R).limit_length(1.0)
	elif id == _aim_id and _aim_id != IDLE:
		_aim_vec = ((pos - _aim_origin) / STICK_R).limit_length(1.0)


func _release(id: int) -> void:
	if id == _move_id and _move_id != IDLE:
		_move_id = IDLE
		_move_vec = Vector2.ZERO
	elif id == _aim_id and _aim_id != IDLE:
		_aim_id = IDLE
		_aim_vec = Vector2.ZERO
	elif id == _btn_id and _btn_id != IDLE:
		_btn_id = IDLE
		_btn_name = ""


func _activate(name: String) -> void:
	Audio.play("ui_click", -14.0)
	match name:
		"pause":
			pause_pressed.emit()
		"dash":
			if player != null and is_instance_valid(player):
				player.request_dash()
		"reload":
			if player != null and is_instance_valid(player):
				player.request_reload()
		"swap":
			if player != null and is_instance_valid(player):
				player.request_swap()
		"med":
			if player != null and is_instance_valid(player):
				player.request_potion()
		"use":
			if player != null and is_instance_valid(player):
				player.request_interact()


# --- drawing ---------------------------------------------------------------

func _draw() -> void:
	var left_rest := Vector2(170.0, size.y - 150.0)
	var right_rest := Vector2(size.x - 170.0, size.y - 150.0)
	if _move_id != IDLE:
		_draw_stick(_move_origin, _move_vec, 1.0)
	else:
		_draw_stick(left_rest, Vector2.ZERO, 0.4)
	if _aim_id != IDLE:
		_draw_stick(_aim_origin, _aim_vec, 1.0)
	else:
		_draw_stick(right_rest, Vector2.ZERO, 0.4)

	var c := _button_centers()
	var dash_ratio := 1.0
	var reloading := false
	var reload_ratio := 0.0
	if player != null and is_instance_valid(player):
		dash_ratio = player.dash_ratio()
		reloading = player.is_reloading()
		reload_ratio = player.reload_ratio()

	var two_guns := (Game.state.get("weapons", []) as Array).size() > 1
	_draw_button(c["swap"], "SWAP", RUST if two_guns else Color("3a332d"), -1.0)
	_draw_button(c["dash"], "DASH", RUST if dash_ratio >= 0.999 else RUST_DARK,
		dash_ratio if dash_ratio < 0.999 else -1.0)
	_draw_button(c["reload"], "RLD", RUST_DARK if reloading else RUST,
		reload_ratio if reloading else -1.0)
	var meds := Game.potions()
	_draw_button(c["med"], "MED %d" % meds, RUST if meds > 0 else Color("3a332d"), -1.0)
	if _prompt_active():
		var u: Vector2 = c["use"]
		draw_circle(u, 44.0, INK)
		draw_circle(u, 40.0, GOLD)
		var lbl := "USE"
		var tw := FONT_UI.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		draw_string(FONT_UI, u + Vector2(-tw * 0.5, 6.0), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, INK)

	# pause: inked square with two bars
	var p: Vector2 = c["pause"]
	draw_rect(Rect2(p - Vector2(PAUSE_R, PAUSE_R), Vector2(PAUSE_R, PAUSE_R) * 2.0), Color(INK, 0.82))
	draw_rect(Rect2(p - Vector2(PAUSE_R, PAUSE_R), Vector2(PAUSE_R, PAUSE_R) * 2.0), Color(BONE, 0.85), false, 4.0)
	draw_rect(Rect2(p + Vector2(-13, -14), Vector2(8, 28)), BONE)
	draw_rect(Rect2(p + Vector2(5, -14), Vector2(8, 28)), BONE)


func _draw_stick(center: Vector2, vec: Vector2, alpha: float) -> void:
	draw_circle(center, STICK_R, Color(INK, 0.30 * alpha))
	draw_arc(center, STICK_R, 0.0, TAU, 48, Color(INK, 0.85 * alpha), 7.0, true)
	draw_arc(center, STICK_R - 4.0, 0.0, TAU, 48, Color(BONE, 0.30 * alpha), 3.0, true)
	var knob := center + vec * STICK_R
	draw_circle(knob, KNOB_R, Color(INK, 0.90 * alpha))
	draw_circle(knob, KNOB_R - 4.0, Color(BONE, 0.85 * alpha))


func _prompt_active() -> bool:
	return player != null and is_instance_valid(player) and str(player.interact_prompt) != ""


func _draw_button(center: Vector2, label: String, fill: Color, progress: float) -> void:
	draw_circle(center, BTN_R, INK)
	draw_circle(center, BTN_R - 4.0, fill)
	if progress >= 0.0:
		draw_arc(center, BTN_R - 9.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(progress, 0.0, 1.0), 32, CYAN, 5.0, true)
	var tw := FONT_UI.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	draw_string(FONT_UI, center + Vector2(-tw * 0.5, 5.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, BONE)
