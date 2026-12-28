extends CharacterBody2D
## Top-down twin-stick player: move, aim, fire, reload, dash, hp, hit flash.
## Desktop: WASD + mouse aim + LMB fire. Touch: sticks/buttons via TouchControls.
## Builds its own nodes in _ready (no .tscn) - prototype stage.

const SPEED := 235.0
const ACCEL := 2400.0
const FRICTION := 2600.0
const DASH_SPEED := 780.0
const DASH_TIME := 0.15
const DASH_CD := 0.75
const MAX_HP := 100.0
const MAG := 12
const FIRE_INTERVAL := 0.125
const RELOAD_TIME := 1.05
const BULLET_SPEED := 980.0
const BULLET_DAMAGE := 11.0
const BULLET_LIFE := 0.9
const IFRAME := 0.28
const MUZZLE_OFFSET := 27.0

const LAYER_PLAYER := 2
const MASK_PLAYER := 1 | 4          # walls + enemies
const MASK_BULLET := 1 | 4          # walls + enemies
const BULLET_COLOR := Color("ffe9b8")

const SPRITE_TEX := preload("res://assets/art/sprites/player.png")
const SPRITE_WHITE_TEX := preload("res://assets/art/sprites/player_white.png")
const MUZZLE_TEX := preload("res://assets/art/fx/muzzle.png")
const SHADOW_TEX := preload("res://assets/art/fx/shadow.png")

var arena: Node = null              # set by Arena before add_child
var hp := MAX_HP
var ammo := MAG
var alive := true
var touch_mode := false

var _stick_move := Vector2.ZERO
var _stick_aim := Vector2.ZERO
var _want_dash := false
var _want_reload := false
var _move_in := Vector2.ZERO
var _aim := Vector2.RIGHT
var _firing := false
var _fire_cd := 0.0
var _reloading := false
var _reload_t := 0.0
var _dash_t := 0.0
var _dash_cd := 0.0
var _dash_dir := Vector2.RIGHT
var _iframe := 0.0
var _flash := 0.0
var _muzzle_t := 0.0
var _rng := RandomNumberGenerator.new()

var _sprite: Sprite2D
var _shadow: Sprite2D
var _muzzle: Sprite2D
var _flash_sprite: Sprite2D


func _ready() -> void:
	collision_layer = LAYER_PLAYER
	collision_mask = MASK_PLAYER
	z_index = 10
	add_to_group("player")
	_rng.randomize()

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 14.0
	shape.shape = circle
	add_child(shape)

	_shadow = Sprite2D.new()
	_shadow.texture = SHADOW_TEX
	_shadow.position = Vector2(2, 5)
	add_child(_shadow)

	_sprite = Sprite2D.new()
	_sprite.texture = SPRITE_TEX
	add_child(_sprite)

	# Hit flash: a baked white silhouette shown on top while _flash > 0.
	# (A custom canvas ShaderMaterial did not render on the GLES3/SwiftShader
	# emulator; silhouette + modulate works everywhere with no shader.)
	_flash_sprite = Sprite2D.new()
	_flash_sprite.texture = SPRITE_WHITE_TEX
	_flash_sprite.visible = false
	add_child(_flash_sprite)

	_muzzle = Sprite2D.new()
	_muzzle.texture = MUZZLE_TEX
	_muzzle.visible = false
	add_child(_muzzle)


# --- input from TouchControls ----------------------------------------------

func set_touch_mode(on: bool) -> void:
	touch_mode = on
	if not on:
		_stick_move = Vector2.ZERO
		_stick_aim = Vector2.ZERO


func set_move_stick(v: Vector2) -> void:
	_stick_move = v


func set_aim_stick(v: Vector2) -> void:
	_stick_aim = v


func request_dash() -> void:
	_want_dash = true


func request_reload() -> void:
	_want_reload = true


# --- HUD getters -----------------------------------------------------------

func is_reloading() -> bool:
	return _reloading


func reload_ratio() -> float:
	if not _reloading:
		return 0.0
	return clampf(1.0 - _reload_t / RELOAD_TIME, 0.0, 1.0)


func dash_ratio() -> float:
	return clampf(1.0 - _dash_cd / DASH_CD, 0.0, 1.0)


# --- main loop -------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not alive:
		velocity = velocity.move_toward(Vector2.ZERO, FRICTION * delta)
		move_and_slide()
		return

	_tick_timers(delta)
	_read_input()
	_update_aim()
	_update_movement(delta)
	_update_fire(delta)
	_update_visuals(delta)


func _tick_timers(delta: float) -> void:
	_fire_cd = maxf(0.0, _fire_cd - delta)
	_dash_cd = maxf(0.0, _dash_cd - delta)
	_iframe = maxf(0.0, _iframe - delta)
	_flash = maxf(0.0, _flash - delta * 6.0)


func _read_input() -> void:
	var kb := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	_move_in = kb if kb.length() > 0.1 else _stick_move.limit_length(1.0)
	if Input.is_action_just_pressed("dash"):
		_want_dash = true
	if Input.is_action_just_pressed("reload"):
		_want_reload = true


func _update_aim() -> void:
	if touch_mode:
		if _stick_aim.length() > 0.3:
			_aim = _stick_aim.normalized()
			_firing = true
		elif _stick_aim.length() > 0.05:
			_aim = _stick_aim.normalized()
			_firing = false
		else:
			_firing = false
	else:
		var to_mouse := get_global_mouse_position() - global_position
		if to_mouse.length() > 6.0:
			_aim = to_mouse.normalized()
		_firing = Input.is_action_pressed("fire")


func _update_movement(delta: float) -> void:
	if _want_dash:
		_want_dash = false
		if _dash_cd <= 0.0:
			_dash_dir = _move_in.normalized() if _move_in.length() > 0.1 else _aim
			_dash_t = DASH_TIME
			_dash_cd = DASH_CD
			_iframe = maxf(_iframe, DASH_TIME + 0.05)
			Audio.play("dash", -5.0, _rng.randf_range(0.95, 1.06))
			Events.screen_shake_requested.emit(1.5, 0.07)

	if _dash_t > 0.0:
		_dash_t -= delta
		velocity = _dash_dir * DASH_SPEED
	elif _move_in.length() > 0.05:
		velocity = velocity.move_toward(_move_in * SPEED, ACCEL * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, FRICTION * delta)
	move_and_slide()


func _update_fire(delta: float) -> void:
	if _reloading:
		_reload_t -= delta
		if _reload_t <= 0.0:
			_reloading = false
			ammo = MAG
			Audio.play("reload_done", -4.0)
		return
	if _want_reload:
		_want_reload = false
		_start_reload()
	if _firing and _fire_cd <= 0.0 and _dash_t <= 0.0:
		if ammo > 0:
			_shoot()
		else:
			_start_reload()


func _start_reload() -> void:
	if _reloading or ammo >= MAG:
		return
	_reloading = true
	_reload_t = RELOAD_TIME
	Audio.play("reload", -4.0)


func _shoot() -> void:
	ammo -= 1
	_fire_cd = FIRE_INTERVAL
	var dir := _aim.rotated(_rng.randf_range(-0.045, 0.045))
	var muzzle_pos := global_position + _aim * MUZZLE_OFFSET
	if arena != null:
		arena.spawn_bullet(muzzle_pos, dir, BULLET_SPEED, BULLET_DAMAGE, MASK_BULLET,
			BULLET_COLOR, true, BULLET_LIFE)
	_muzzle_t = 0.045
	_muzzle.visible = true
	_muzzle.position = _aim * (MUZZLE_OFFSET + 4.0)
	_muzzle.rotation = _aim.angle() + _rng.randf_range(-0.18, 0.18)
	Audio.play("shoot", -4.0, _rng.randf_range(0.94, 1.06))
	Events.screen_shake_requested.emit(1.1, 0.06)
	velocity -= dir * 26.0


func _update_visuals(delta: float) -> void:
	_sprite.rotation = _aim.angle()
	_flash_sprite.rotation = _sprite.rotation
	_flash_sprite.visible = _flash > 0.02
	if _flash_sprite.visible:
		_flash_sprite.modulate.a = clampf(_flash, 0.0, 1.0)
	if _muzzle_t > 0.0:
		_muzzle_t -= delta
		if _muzzle_t <= 0.0:
			_muzzle.visible = false
	# blink while briefly invulnerable after a hit (not during the dash itself)
	var blinking := _iframe > 0.0 and _dash_t <= 0.0 and int(_iframe * 30.0) % 2 == 0
	_sprite.modulate.a = 0.5 if blinking else 1.0


# --- damage / death --------------------------------------------------------

func take_damage(amount: float, from_pos: Vector2, _crit: bool = false) -> void:
	if not alive or _iframe > 0.0:
		return
	hp = maxf(0.0, hp - amount)
	_iframe = IFRAME
	_flash = 1.0
	Events.damage_number_requested.emit(global_position + Vector2(0, -30), amount, false, &"hurt")
	Events.player_damaged.emit(amount, hp)
	Events.screen_shake_requested.emit(4.0, 0.16)
	Audio.play("hurt", -3.0)
	velocity += (global_position - from_pos).normalized() * 130.0
	if hp <= 0.0:
		_die()


func _die() -> void:
	alive = false
	_muzzle.visible = false
	_sprite.modulate = Color(0.5, 0.45, 0.42, 1.0)
	Audio.play("enemy_die", -4.0, 0.7)
	Events.screen_shake_requested.emit(8.0, 0.32)
	Events.player_died.emit()


func respawn(at: Vector2) -> void:
	global_position = at
	velocity = Vector2.ZERO
	hp = MAX_HP
	ammo = MAG
	alive = true
	_reloading = false
	_reload_t = 0.0
	_dash_t = 0.0
	_dash_cd = 0.0
	_iframe = 1.0
	_flash = 0.0
	_flash_sprite.visible = false
	_sprite.modulate = Color.WHITE
	_muzzle.visible = false
	Events.player_respawned.emit()
