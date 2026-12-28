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

const SPRITES := {
	"raider": preload("res://assets/art/sprites/raider.png"),
	"skitter": preload("res://assets/art/sprites/skitter.png"),
	"warden": preload("res://assets/art/sprites/warden.png"),
}
const SPRITES_WHITE := {
	"raider": preload("res://assets/art/sprites/raider_white.png"),
	"skitter": preload("res://assets/art/sprites/skitter_white.png"),
	"warden": preload("res://assets/art/sprites/warden_white.png"),
}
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
var kind := "raider"
var pellets := 1
var xp_gain := 12
var scrap_gain := 3
var is_boss := false
var is_melee := false
var _base_scale := 1.0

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
var _detour_t := 0.0
var _detour_dir := Vector2.ZERO
var _stuck_t := 0.0
var _melee_cd := 0.6
var _show_hp_t := 0.0
var _rng := RandomNumberGenerator.new()


func configure(p_stats: Dictionary, wave: int, p_kind: String = "raider") -> void:
	stats = p_stats
	kind = p_kind
	is_boss = p_kind == "warden"
	is_melee = bool(stats.get("melee", false))
	_base_scale = 1.0
	var scale_hp := (1.0 + 0.12 * float(wave - 1)) if not is_boss else 1.0
	var scale_dmg := (1.0 + 0.06 * float(wave - 1)) if not is_boss else 1.0
	max_hp = float(stats.get("hp", 40.0)) * scale_hp
	hp = max_hp
	speed = float(stats.get("speed", 105.0)) * ((1.0 + 0.03 * float(wave - 1)) if not is_boss else 1.0)
	preferred_range = float(stats.get("preferred_range", 230.0))
	fire_interval = maxf(0.55, float(stats.get("fire_interval", 1.15)) - (0.04 * float(wave - 1) if not is_boss else 0.0))
	burst = int(stats.get("burst", 2))
	burst_gap = float(stats.get("burst_gap", 0.15))
	damage = float(stats.get("damage", 7.0)) * scale_dmg
	bullet_speed = float(stats.get("bullet_speed", 520.0))
	accuracy = float(stats.get("accuracy", 0.10))
	pellets = maxi(1, int(stats.get("pellets", 1)))
	xp_gain = int(stats.get("xp", 10))
	scrap_gain = int(stats.get("scrap", 2))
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
	circle.radius = 26.0 if is_boss else (12.0 if kind == "skitter" else 15.0)
	shape.shape = circle
	add_child(shape)

	_shadow = Sprite2D.new()
	_shadow.texture = SHADOW_TEX
	_shadow.position = Vector2(2, 5)
	add_child(_shadow)

	_sprite = Sprite2D.new()
	_sprite.texture = SPRITES.get(kind, SPRITES["raider"])
	add_child(_sprite)

	# Hit flash = baked white silhouette overlay (no shader; see player.gd).
	_flash_sprite = Sprite2D.new()
	_flash_sprite.texture = SPRITES_WHITE.get(kind, SPRITES_WHITE["raider"])
	_flash_sprite.visible = false
	add_child(_flash_sprite)

	# spawn pop
	scale = Vector2(0.6, 0.6) * _base_scale
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2.ONE * _base_scale, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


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
	if _detour_t > 0.0:
		_detour_t -= delta
		desired = (_detour_dir + dir * 0.35).normalized() * speed
	elif is_melee:
		desired = dir * speed
	elif dist > preferred_range + 30.0:
		desired = dir * speed
	elif dist < preferred_range - 60.0:
		desired = (-dir * 0.8 + side * 0.5).normalized() * speed
	else:
		desired = side * speed * 0.72
	velocity = velocity.move_toward(desired + _knock, 1200.0 * delta)
	_knock = _knock.move_toward(Vector2.ZERO, 900.0 * delta)
	move_and_slide()

	# Stuck against geometry? Slide along a perpendicular for a moment.
	if desired.length() > 30.0:
		if get_real_velocity().length() < desired.length() * 0.35:
			_stuck_t += delta
			if _stuck_t > 0.3 and _detour_t <= 0.0:
				_stuck_t = 0.0
				_detour_t = 0.9
				_detour_dir = side * (-1.0 if _rng.randf() < 0.5 else 1.0)
		else:
			_stuck_t = 0.0

	# --- melee rushers bite on contact instead of shooting
	if is_melee:
		_melee_cd -= delta
		if dist < 50.0 and _melee_cd <= 0.0 and target.has_method("take_damage"):
			_melee_cd = 0.75
			target.take_damage(damage, global_position, false)
			Audio.play("hit", -9.0, 0.8)
		return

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
	var from := global_position + dir * (26.0 * _base_scale)
	for i in pellets:
		var a := 0.0
		if pellets > 1:
			a = lerpf(-accuracy * 4.0, accuracy * 4.0, float(i) / float(pellets - 1))
		a += _rng.randf_range(-accuracy, accuracy)
		arena.spawn_bullet(from, dir.rotated(a), bullet_speed, damage, MASK_BULLET,
			BULLET_COLOR, false, 1.6)
	Audio.play("shoot", (-12.0 if not is_boss else -6.0), _rng.randf_range(0.68, 0.78) if not is_boss else 0.55)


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
	var w := 84.0 if is_boss else 46.0
	var r := Rect2(-w * 0.5, -70.0 if is_boss else -36.0, w, 7.0)
	draw_rect(r.grow(2.0), INK)
	draw_rect(r, Color("2a221c"))
	var frac := clampf(hp / max_hp, 0.0, 1.0)
	draw_rect(Rect2(r.position, Vector2(w * frac, r.size.y)), BLOOD if frac < 0.4 else BONE)
