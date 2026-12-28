extends CharacterBody2D
## Scrapjack Raider: keeps mid range, strafes, fires short bursts.
## Stats come from data/enemies.json via configure(). Node is not rotated;
## the sprite child rotates to face the target so the HP bar stays upright.

const LAYER_ENEMY := 3
const MASK_ENEMY := 1 | 2 | 4       # walls + player + enemies (separation)
const MASK_BULLET := 1 | 2          # walls + player
const BULLET_COLOR := Color("ff6a4a")
const INK := Color("14110f")
const BONE := Color("e8dcc0")
const BLOOD := Color("c8323c")

const SPRITE_TEX := preload("res://assets/art/sprites/raider.png")
const SPRITE_WHITE_TEX := preload("res://assets/art/sprites/raider_white.png")
const SHADOW_TEX := preload("res://assets/art/fx/shadow.png")

var arena: Node = null
var target: Node2D = null
var stats: Dictionary = {}

var max_hp := 40.0
var hp := 40.0
var speed := 105.0
var preferred_range := 230.0
var fire_interval := 1.15
var burst := 2
var burst_gap := 0.15
var damage := 7.0
var bullet_speed := 520.0
var accuracy := 0.10
var alive := true

var _sprite: Sprite2D
var _shadow: Sprite2D
var _flash_sprite: Sprite2D
var _flash := 0.0
var _fire_cd := 0.7
var _burst_left := 0
var _burst_t := 0.0
var _strafe_dir := 1
var _strafe_t := 1.5
var _knock := Vector2.ZERO
var _show_hp_t := 0.0
var _rng := RandomNumberGenerator.new()


func configure(p_stats: Dictionary, wave: int) -> void:
	stats = p_stats
	var scale_hp := 1.0 + 0.12 * float(wave - 1)
	var scale_dmg := 1.0 + 0.06 * float(wave - 1)
	max_hp = float(stats.get("hp", 40.0)) * scale_hp
	hp = max_hp
	speed = float(stats.get("speed", 105.0)) * (1.0 + 0.03 * float(wave - 1))
	preferred_range = float(stats.get("preferred_range", 230.0))
	fire_interval = maxf(0.55, float(stats.get("fire_interval", 1.15)) - 0.04 * float(wave - 1))
	burst = int(stats.get("burst", 2))
	burst_gap = float(stats.get("burst_gap", 0.15))
	damage = float(stats.get("damage", 7.0)) * scale_dmg
	bullet_speed = float(stats.get("bullet_speed", 520.0))
	accuracy = float(stats.get("accuracy", 0.10))
	_fire_cd = _rng.randf_range(0.5, 1.1)


func _ready() -> void:
	collision_layer = LAYER_ENEMY
	collision_mask = MASK_ENEMY
	z_index = 10
	add_to_group("enemies")
	_rng.randomize()
	_strafe_dir = 1 if _rng.randf() < 0.5 else -1
	_strafe_t = _rng.randf_range(1.0, 2.4)

	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 15.0
	shape.shape = circle
	add_child(shape)

	_shadow = Sprite2D.new()
	_shadow.texture = SHADOW_TEX
	_shadow.position = Vector2(2, 5)
	add_child(_shadow)

	_sprite = Sprite2D.new()
	_sprite.texture = SPRITE_TEX
	add_child(_sprite)

	# Hit flash = baked white silhouette overlay (no shader; see player.gd).
	_flash_sprite = Sprite2D.new()
	_flash_sprite.texture = SPRITE_WHITE_TEX
	_flash_sprite.visible = false
	add_child(_flash_sprite)

	# spawn pop
	scale = Vector2(0.6, 0.6)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _physics_process(delta: float) -> void:
	if not alive:
		return
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta * 6.0)
		_flash_sprite.visible = _flash > 0.02
		if _flash_sprite.visible:
			_flash_sprite.modulate.a = clampf(_flash, 0.0, 1.0)
		queue_redraw()
	if _show_hp_t > 0.0:
		_show_hp_t -= delta
		queue_redraw()

	if target == null or not is_instance_valid(target) or not target.alive:
		velocity = velocity.move_toward(Vector2.ZERO, 1200.0 * delta)
		move_and_slide()
		return

	var to: Vector2 = target.global_position - global_position
	var dist := maxf(to.length(), 0.001)
	var dir := to / dist
	_sprite.rotation = dir.angle()
	_flash_sprite.rotation = _sprite.rotation

	_strafe_t -= delta
	if _strafe_t <= 0.0:
		_strafe_t = _rng.randf_range(1.0, 2.4)
		_strafe_dir = -_strafe_dir

	var side := dir.orthogonal() * float(_strafe_dir)
	var desired := Vector2.ZERO
	if dist > preferred_range + 30.0:
		desired = dir * speed
	elif dist < preferred_range - 60.0:
		desired = (-dir * 0.8 + side * 0.5).normalized() * speed
	else:
		desired = side * speed * 0.72
	velocity = velocity.move_toward(desired + _knock, 1200.0 * delta)
	_knock = _knock.move_toward(Vector2.ZERO, 900.0 * delta)
	move_and_slide()

	# --- shooting
	_fire_cd -= delta
	_burst_t -= delta
	if _burst_left > 0:
		if _burst_t <= 0.0:
			_shoot(dir)
			_burst_left -= 1
			_burst_t = burst_gap
	elif _fire_cd <= 0.0 and dist < preferred_range + 150.0 and _has_los(dir, dist):
		_burst_left = burst
		_burst_t = 0.0
		_fire_cd = fire_interval + _rng.randf_range(-0.15, 0.25)


func _has_los(dir: Vector2, dist: float) -> bool:
	var q := PhysicsRayQueryParameters2D.create(global_position, global_position + dir * dist, 1)
	q.collide_with_areas = false
	var hit := get_world_2d().direct_space_state.intersect_ray(q)
	return hit.is_empty()


func _shoot(dir: Vector2) -> void:
	if arena == null:
		return
	var aim := dir.rotated(_rng.randf_range(-accuracy, accuracy))
	arena.spawn_bullet(global_position + dir * 26.0, aim, bullet_speed, damage, MASK_BULLET,
		BULLET_COLOR, false, 1.6)
	Audio.play("shoot", -12.0, _rng.randf_range(0.68, 0.78))


func take_damage(amount: float, from_pos: Vector2, crit: bool = false) -> void:
	if not alive:
		return
	hp -= amount
	_flash = 1.0
	_show_hp_t = 2.2
	_knock += (global_position - from_pos).normalized() * 95.0
	Events.damage_number_requested.emit(global_position + Vector2(_rng.randf_range(-8, 8), -32), amount, crit, &"kinetic")
	Events.enemy_damaged.emit(self, amount, crit, &"kinetic")
	Audio.play("hit", -8.0, _rng.randf_range(0.9, 1.1))
	queue_redraw()
	if hp <= 0.0:
		_die()


func _die() -> void:
	alive = false
	Audio.play("enemy_die", -4.0, _rng.randf_range(0.9, 1.05))
	Events.enemy_killed.emit(self, true)
	if arena != null:
		arena.spawn_dust(global_position, 10)
		arena.on_enemy_died(self)
	queue_free()


func _draw() -> void:
	if _show_hp_t <= 0.0 or hp <= 0.0:
		return
	var w := 46.0
	var r := Rect2(-w * 0.5, -36.0, w, 7.0)
	draw_rect(r.grow(2.0), INK)
	draw_rect(r, Color("2a221c"))
	var frac := clampf(hp / max_hp, 0.0, 1.0)
	draw_rect(Rect2(r.position, Vector2(w * frac, r.size.y)), BLOOD if frac < 0.4 else BONE)
