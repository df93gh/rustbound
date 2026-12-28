extends CharacterBody2D
## Top-down twin-stick player: move, aim, fire, reload, dash, hp, hit flash.
## Desktop: WASD + mouse aim + LMB fire. Touch: sticks/buttons via TouchControls.
## Weapon stats come from Game.current_weapon(); skills from Game state.

const SPEED := 235.0
const ACCEL := 2400.0
const FRICTION := 2600.0
const DASH_SPEED := 780.0
const DASH_TIME := 0.15
const DASH_CD := 0.75
const BASE_HP := 100.0
const HP_PER_LEVEL := 12.0
const IFRAME := 0.28
const MUZZLE_OFFSET := 27.0
const CRIT_MULT := 2.0

const LAYER_PLAYER := 2
const MASK_PLAYER := 1 | 4          # walls + enemies
const MASK_BULLET := 1 | 4          # walls + enemies

const SPRITE_TEX := preload("res://assets/art/sprites/player.png")
const SPRITE_WHITE_TEX := preload("res://assets/art/sprites/player_white.png")
const MUZZLE_TEX := preload("res://assets/art/fx/muzzle.png")
const SHADOW_TEX := preload("res://assets/art/fx/shadow.png")

# --- derived from weapon + skills (see refresh_loadout) ---
var weapon: Dictionary = {}
var max_hp := BASE_HP
var mag := 12
var ammo := 12
var reload_time := 1.05
var fire_interval := 0.125
var damage := 11.0
var pellets := 1
var spread := 0.045
var bullet_speed := 980.0
var bullet_life := 0.9
var crit_chance := 0.05
var splash := 0.0
var element := "kinetic"

var arena: Node = null              # set by Arena before add_child
var hp := BASE_HP
var alive := true
var touch_mode := false

var _stick_move := Vector2.ZERO
var _stick_aim := Vector2.ZERO
var _want_dash := false
var _want_reload := false
var _want_swap := false
var _want_potion := false
var _want_interact := false
var interact_prompt := ""       # set by Arena when an NPC / board is in reach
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
var _bob_t := 0.0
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

	# Hit flash: baked white silhouette shown on top while _flash > 0.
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

	refresh_loadout()
	hp = max_hp
	ammo = mag


## Re-reads the equipped weapon + skill nodes into live stats. Call after
## equipping, swapping, buying a skill or leveling up.
func refresh_loadout(keep_ammo := false) -> void:
	weapon = Game.current_weapon()
	var s: Dictionary = weapon.get("stats", {})
	var dmg_mult := 1.15 if Game.has_skill("gunner") else 1.0
	var rate_mult := 1.15 if Game.has_skill("trigger") else 1.0
	var mag_mult := 1.30 if Game.has_skill("magwell") else 1.0
	var reload_mult := 0.75 if Game.has_skill("quickhands") else 1.0

	damage = float(s.get("damage", 11.0)) * dmg_mult
	fire_interval = 1.0 / maxf(0.5, float(s.get("rps", 8.0)) * rate_mult)
	mag = maxi(1, int(round(float(s.get("mag", 12)) * mag_mult)))
	reload_time = float(s.get("reload", 1.05)) * reload_mult
	spread = float(s.get("spread", 0.045))
	pellets = maxi(1, int(s.get("pellets", 1)))
	bullet_speed = float(s.get("speed", 980.0))
	bullet_life = float(s.get("life", 0.9))
	crit_chance = float(s.get("crit", 0.05)) + (0.12 if Game.has_skill("weak") else 0.0)
	splash = float(s.get("splash", 0.0))
	element = str(weapon.get("element", "kinetic"))

	max_hp = BASE_HP + HP_PER_LEVEL * float(int(Game.state.get("level", 1)) - 1) + (25.0 if Game.has_skill("hide") else 0.0)
	if not keep_ammo:
		ammo = mag
	else:
		ammo = mini(ammo, mag)
	hp = minf(hp, max_hp)


func _move_speed() -> float:
	return SPEED * (1.12 if Game.has_skill("fleet") else 1.0)


func _dash_cd_time() -> float:
	return DASH_CD * (0.75 if Game.has_skill("slide") else 1.0)


func _iframe_time() -> float:
	return IFRAME * (1.6 if Game.has_skill("wind") else 1.0)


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


func request_swap() -> void:
	_want_swap = true


func request_potion() -> void:
	_want_potion = true


func request_interact() -> void:
	_want_interact = true


func consume_interact() -> bool:
	var v := _want_interact
	_want_interact = false
	return v


# --- HUD getters -----------------------------------------------------------

func is_reloading() -> bool:
	return _reloading


func reload_ratio() -> float:
	if not _reloading:
		return 0.0
	return clampf(1.0 - _reload_t / reload_time, 0.0, 1.0)


func dash_ratio() -> float:
	return clampf(1.0 - _dash_cd / _dash_cd_time(), 0.0, 1.0)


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
	_update_items()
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
	if Input.is_action_just_pressed("swap_weapon"):
		_want_swap = true
	if Input.is_action_just_pressed("potion"):
		_want_potion = true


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
			_dash_cd = _dash_cd_time()
			_iframe = maxf(_iframe, DASH_TIME + 0.05)
			Audio.play("dash", -5.0, _rng.randf_range(0.95, 1.06))
			Events.screen_shake_requested.emit(1.5, 0.07)

	if _dash_t > 0.0:
		_dash_t -= delta
		velocity = _dash_dir * DASH_SPEED
	elif _move_in.length() > 0.05:
		velocity = velocity.move_toward(_move_in * _move_speed(), ACCEL * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, FRICTION * delta)
	move_and_slide()


func _update_fire(delta: float) -> void:
	if _want_swap:
		_want_swap = false
		if (Game.state.get("weapons", []) as Array).size() > 1:
			Game.swap_weapon()
			_reloading = false
			_reload_t = 0.0
			refresh_loadout()
			Audio.play("reload_done", -8.0, 0.8)
	if _reloading:
		_reload_t -= delta
		if _reload_t <= 0.0:
			_reloading = false
			ammo = mag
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


func _update_items() -> void:
	if not _want_potion:
		return
	_want_potion = false
	if hp >= max_hp - 0.5:
		return
	if Game.use_potion():
		var healed := minf(max_hp - hp, max_hp * Game.POTION_HEAL)
		hp += healed
		_flash = 1.0
		Events.damage_number_requested.emit(global_position + Vector2(0, -34), healed, false, &"heal")
		Audio.play("reload_done", -4.0, 0.85)


func _start_reload() -> void:
	if _reloading or ammo >= mag:
		return
	_reloading = true
	_reload_t = reload_time
	Audio.play("reload", -4.0)


func _shoot() -> void:
	ammo -= 1
	_fire_cd = fire_interval
	var muzzle_pos := global_position + _aim * MUZZLE_OFFSET
	var col: Color = Game.element_color(element)
	for i in pellets:
		var a := 0.0
		if pellets > 1:
			# even fan across the spread cone
			a = lerpf(-spread, spread, float(i) / float(pellets - 1))
		a += _rng.randf_range(-spread * 0.35, spread * 0.35)
		var dir := _aim.rotated(a)
		var is_crit := _rng.randf() < crit_chance
		if arena != null:
			arena.spawn_bullet(muzzle_pos, dir, bullet_speed, damage * (CRIT_MULT if is_crit else 1.0),
				MASK_BULLET, col, true, bullet_life, is_crit, splash)
	_muzzle_t = 0.05
	_muzzle.visible = true
	_muzzle.position = _aim * (MUZZLE_OFFSET + 4.0)
	_muzzle.rotation = _aim.angle() + _rng.randf_range(-0.18, 0.18)
	_muzzle.modulate = col.lerp(Color.WHITE, 0.4)
	Audio.play("shoot", -4.0, _rng.randf_range(0.94, 1.06))
	Events.screen_shake_requested.emit(1.1 + 0.35 * float(pellets - 1), 0.06)
	velocity -= _aim * (26.0 + 10.0 * float(pellets - 1))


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
	# subtle walk bob: the body sways a pixel or two across the facing axis and
	# breathes slightly in scale, so the sprite does not look pasted on
	var moving := alive and velocity.length() > 25.0
	if moving:
		_bob_t += delta * 12.0
	var sway := sin(_bob_t) * 1.5 if moving else 0.0
	_sprite.offset = Vector2(0.0, sway)
	_flash_sprite.offset = _sprite.offset
	var breath := 1.0 + (0.035 * sin(_bob_t * 2.0) if moving else 0.0)
	_sprite.scale = Vector2(1.0, breath)
	_flash_sprite.scale = _sprite.scale
	# blink while briefly invulnerable after a hit (not during the dash itself)
	var blinking := _iframe > 0.0 and _dash_t <= 0.0 and int(_iframe * 30.0) % 2 == 0
	_sprite.modulate.a = 0.5 if blinking else 1.0


# --- damage / death --------------------------------------------------------

func take_damage(amount: float, from_pos: Vector2, _crit: bool = false) -> void:
	if not alive or _iframe > 0.0:
		return
	hp = maxf(0.0, hp - amount)
	_iframe = _iframe_time()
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
	refresh_loadout()
	hp = max_hp
	ammo = mag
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
