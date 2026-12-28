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
	"sentry": preload("res://assets/art/sprites/sentry.png"),
	"stinger": preload("res://assets/art/sprites/stinger.png"),
	"brute": preload("res://assets/art/sprites/brute.png"),
	"foreman": preload("res://assets/art/sprites/foreman.png"),
	"matriarch": preload("res://assets/art/sprites/matriarch.png"),
}
const SPRITES_WHITE := {
	"raider": preload("res://assets/art/sprites/raider_white.png"),
	"skitter": preload("res://assets/art/sprites/skitter_white.png"),
	"warden": preload("res://assets/art/sprites/warden_white.png"),
	"sentry": preload("res://assets/art/sprites/sentry_white.png"),
	"stinger": preload("res://assets/art/sprites/stinger_white.png"),
	"brute": preload("res://assets/art/sprites/brute_white.png"),
	"foreman": preload("res://assets/art/sprites/foreman_white.png"),
	"matriarch": preload("res://assets/art/sprites/matriarch_white.png"),
}
# body radius + on-screen hp bar (width, height above centre) per kind
const RADII := {"raider": 15.0, "skitter": 12.0, "stinger": 12.0, "sentry": 18.0, "brute": 24.0,
	"warden": 26.0, "foreman": 40.0, "matriarch": 40.0}
const BARS := {"raider": [46.0, 36.0], "skitter": [40.0, 30.0], "stinger": [40.0, 30.0],
	"sentry": [50.0, 40.0], "brute": [66.0, 52.0], "warden": [84.0, 70.0],
	"foreman": [100.0, 84.0], "matriarch": [100.0, 84.0]}
const BIG := ["foreman", "matriarch"]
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
var stationary := false        # sentry turrets never move
var pattern := ""              # "" | "ring" (radial volley)
var ring_count := 10
var melee_interval := 0.75
var melee_reach := 50.0
var summon_kind := ""          # matriarch spawns adds
var summon_count := 2
var summon_interval := 7.5
var _base_scale := 1.0
var _radius := 15.0
var _summon_cd := 3.0
var _ring_phase := 0.0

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
	is_boss = p_kind == "warden" or bool(stats.get("boss", false))
	is_melee = bool(stats.get("melee", false))
	stationary = bool(stats.get("stationary", false))
	pattern = str(stats.get("pattern", ""))
	ring_count = maxi(3, int(stats.get("ring", 10)))
	melee_interval = float(stats.get("melee_interval", 0.75))
	melee_reach = float(stats.get("melee_reach", 50.0))
	summon_kind = str(stats.get("summon", ""))
	summon_count = int(stats.get("summon_count", 2))
	summon_interval = float(stats.get("summon_interval", 7.5))
	_summon_cd = summon_interval * 0.5
	_radius = float(RADII.get(p_kind, 15.0))
	_ring_phase = _rng.randf() * TAU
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
	circle.radius = _radius
	shape.shape = circle
	add_child(shape)

	_shadow = Sprite2D.new()
	_shadow.texture = SHADOW_TEX
	_shadow.position = Vector2(2, 5)
	_shadow.scale = Vector2(1.9, 1.9) if kind in BIG else (Vector2(1.3, 1.3) if kind == "brute" else Vector2.ONE)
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
	if stationary:
		desired = Vector2.ZERO
	elif _detour_t > 0.0:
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

	# --- melee rushers bite on contact; ring bosses do both, so only pure
	# melee kinds stop here
	if is_melee:
		_melee_cd -= delta
		if dist < melee_reach and _melee_cd <= 0.0 and target.has_method("take_damage"):
			_melee_cd = melee_interval
			target.take_damage(damage, global_position, false)
			Audio.play("hit", -9.0, 0.8)
		if pattern == "" and summon_kind == "":
			return

	# --- summoning adds (MATRIARCH)
	if summon_kind != "" and arena != null:
		_summon_cd -= delta
		if _summon_cd <= 0.0:
			_summon_cd = summon_interval
			for i in summon_count:
				var off := Vector2(_rng.randf_range(-80.0, 80.0), _rng.randf_range(-80.0, 80.0))
				arena.spawn_add(summon_kind, global_position + off, arena.wave)
			Audio.play("wave", -16.0, 1.5)
			_flash = 0.5

	# --- radial volley pattern (bosses)
	_fire_cd -= delta
	if pattern == "ring":
		if _fire_cd <= 0.0:
			_fire_cd = fire_interval + _rng.randf_range(-0.1, 0.3)
			_shoot_ring()
		return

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


func _shoot_ring() -> void:
	if arena == null:
		return
	var n := maxi(3, ring_count)
	for i in n:
		var a := TAU * float(i) / float(n) + _ring_phase
		var d := Vector2.RIGHT.rotated(a)
		arena.spawn_bullet(global_position + d * (_radius + 6.0), d, bullet_speed, damage,
			MASK_BULLET, BULLET_COLOR, false, 2.4)
	_ring_phase += 0.31
	_flash = 0.45
	Audio.play("shoot", -6.0, 0.5)


func _shoot(dir: Vector2) -> void:
	if arena == null:
		return
	var from := global_position + dir * maxf(26.0 * _base_scale, _radius + 8.0)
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
	if not stationary:            # turrets are bolted down: no knockback
		_knock += (global_position - from_pos).normalized() * 95.0
	Events.damage_number_requested.emit(global_position + Vector2(_rng.randf_range(-8, 8), -_radius - 18.0), amount, crit, &"kinetic")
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
	var bar_def: Array = BARS.get(kind, [46.0, 36.0])
	var w: float = bar_def[0]
	var r := Rect2(-w * 0.5, -float(bar_def[1]), w, 7.0)
	draw_rect(r.grow(2.0), INK)
	draw_rect(r, Color("2a221c"))
	var frac := clampf(hp / max_hp, 0.0, 1.0)
	draw_rect(Rect2(r.position, Vector2(w * frac, r.size.y)), BLOOD if frac < 0.4 else BONE)
