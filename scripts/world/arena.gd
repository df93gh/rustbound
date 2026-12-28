extends Node2D
## One arena room: tiled floor, solid blocks, camera, wave spawner, loot drops,
## fx roots. Configured from a zone + arena definition by Main before add_child.

const ARENA_SIZE := Vector2(1600, 1000)
const WALL_T := 40.0
const PLAYER_START := Vector2(800, 560)
const RESPAWN_DELAY := 2.2
const WAVE_GAP := 2.6
const DROP_CHANCE := 0.28

const INK := Color("14110f")
const BONE := Color("e8dcc0")
const GOLD := Color("ffd35a")

const FLOOR_TEX := preload("res://assets/art/sprites/floor_sand.png")
const DUST_TEX := preload("res://assets/art/fx/dust.png")
const FONT_UI := preload("res://assets/fonts/NotoSans-Bold.ttf")
const WALL_SCRIPT := preload("res://scripts/world/wall_block.gd")
const PLAYER_SCRIPT := preload("res://scripts/actors/player.gd")
const ENEMY_SCRIPT := preload("res://scripts/actors/enemy.gd")
const BULLET_SCRIPT := preload("res://scripts/combat/bullet.gd")
const CAMERA_SCRIPT := preload("res://scripts/world/camera_rig.gd")
const PICKUP_SCRIPT := preload("res://scripts/combat/loot_pickup.gd")

const OBSTACLES := [
	Rect2(360, 300, 128, 128), Rect2(1112, 300, 128, 128), Rect2(700, 130, 200, 80),
	Rect2(700, 790, 200, 80), Rect2(220, 690, 110, 110), Rect2(1270, 690, 110, 110),
]
# All clear of every layout's obstacle rects (they used to overlap blocks).
const ENEMY_SPAWNS := [
	Vector2(150, 150), Vector2(1450, 150), Vector2(150, 850),
	Vector2(1450, 850), Vector2(150, 500), Vector2(1450, 500),
]

# Arena layouts selected by the zone/arena definition ("layout"): 0..3
const LAYOUTS := [
	OBSTACLES,
	[Rect2(300, 200, 80, 300), Rect2(1220, 200, 80, 300), Rect2(300, 520, 80, 280),
		Rect2(1220, 520, 80, 280), Rect2(660, 430, 280, 140)],
	[Rect2(700, 180, 200, 260), Rect2(700, 560, 200, 260), Rect2(400, 440, 260, 120),
		Rect2(940, 440, 260, 120)],
	[Rect2(260, 260, 110, 110), Rect2(420, 380, 110, 110), Rect2(1180, 260, 110, 110),
		Rect2(1030, 380, 110, 110), Rect2(260, 660, 110, 110), Rect2(460, 560, 110, 110),
		Rect2(1180, 660, 110, 110), Rect2(990, 560, 110, 110), Rect2(740, 420, 120, 160)],
]
const ELEMENT_COLORS := {
	&"kinetic": Color("e8dcc0"), &"hurt": Color("c8323c"), &"incendiary": Color("ff7a2a"),
	&"shock": Color("7fd8ff"), &"corrosive": Color("b6f04a"), &"cryo": Color("cfeaff"),
	&"explosive": Color("ffb060"),
}

var player: CharacterBody2D = null
var wave := 0
var boss: Node = null
var arena_index := 0
var finished := false

var _zone: Dictionary = {}
var _arena_def: Dictionary = {}
var _wave_cap := 2
var _has_boss := false
var _floor_tint := Color.WHITE
var _wall_tint := Color.WHITE
var _layout: Array = []

var _walls_root: Node2D
var _actors_root: Node2D
var _bullets_root: Node2D
var _fx_root: Node2D
var _numbers_root: Node2D
var _pickups_root: Node2D
var _camera: Camera2D
var _started := false
var _wave_active := false
var _enemies_alive := 0
var _next_wave_t := -1.0
var _respawn_t := -1.0
var _rng := RandomNumberGenerator.new()


## Call before add_child: zone dict from data/zones.json, arena index in it.
func configure(zone: Dictionary, p_arena_index: int) -> void:
	_zone = zone
	arena_index = p_arena_index
	var arenas: Array = zone.get("arenas", [])
	_arena_def = arenas[clampi(p_arena_index, 0, arenas.size() - 1)] if not arenas.is_empty() else {}
	_wave_cap = int(_arena_def.get("waves", 2))
	_has_boss = bool(_arena_def.get("boss", false))
	var layout_idx := clampi(int(_arena_def.get("layout", 0)), 0, LAYOUTS.size() - 1)
	_layout = LAYOUTS[layout_idx]
	var tint: Dictionary = zone.get("tint", {})
	_floor_tint = _vec_color(tint.get("floor", [1, 1, 1]))
	_wall_tint = _vec_color(tint.get("wall", [1, 1, 1]))


func _vec_color(v: Variant) -> Color:
	if v is Array and (v as Array).size() >= 3:
		return Color(float(v[0]), float(v[1]), float(v[2]))
	return Color.WHITE


func _ready() -> void:
	_rng.randomize()
	add_to_group("arena")
	_build_floor()
	_walls_root = Node2D.new()
	add_child(_walls_root)
	_build_walls()
	_actors_root = Node2D.new()
	add_child(_actors_root)
	_bullets_root = Node2D.new()
	add_child(_bullets_root)
	_fx_root = Node2D.new()
	add_child(_fx_root)
	_numbers_root = Node2D.new()
	add_child(_numbers_root)
	_pickups_root = Node2D.new()
	add_child(_pickups_root)
	_spawn_player()
	_setup_camera()
	Events.damage_number_requested.connect(_on_damage_number)
	Events.player_died.connect(_on_player_died)


## Called by Main after HUD + touch controls are attached.
func begin() -> void:
	if _started:
		return
	_started = true
	_start_wave(1)


func _process(delta: float) -> void:
	if _next_wave_t > 0.0:
		_next_wave_t -= delta
		if _next_wave_t <= 0.0:
			_start_wave(wave + 1)
	if _respawn_t > 0.0:
		_respawn_t -= delta
		if _respawn_t <= 0.0 and player != null:
			_clear_enemy_bullets()
			player.respawn(PLAYER_START)


# --- construction ----------------------------------------------------------

func _build_floor() -> void:
	var floor_spr := Sprite2D.new()
	floor_spr.texture = FLOOR_TEX
	floor_spr.centered = false
	floor_spr.region_enabled = true
	floor_spr.region_rect = Rect2(Vector2.ZERO, ARENA_SIZE)
	floor_spr.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	floor_spr.modulate = _floor_tint
	floor_spr.z_index = -20
	add_child(floor_spr)


func _build_walls() -> void:
	var w := ARENA_SIZE.x
	var h := ARENA_SIZE.y
	_add_wall(Rect2(0, 0, w, WALL_T))
	_add_wall(Rect2(0, h - WALL_T, w, WALL_T))
	_add_wall(Rect2(0, WALL_T, WALL_T, h - WALL_T * 2.0))
	_add_wall(Rect2(w - WALL_T, WALL_T, WALL_T, h - WALL_T * 2.0))
	for r: Rect2 in _layout:
		_add_wall(r)


func _add_wall(r: Rect2) -> void:
	var wall: StaticBody2D = WALL_SCRIPT.new()
	wall.setup(r)
	wall.modulate = _wall_tint
	_walls_root.add_child(wall)


func _spawn_player() -> void:
	player = PLAYER_SCRIPT.new()
	player.position = PLAYER_START
	player.arena = self
	_actors_root.add_child(player)


func _setup_camera() -> void:
	_camera = CAMERA_SCRIPT.new()
	_camera.limit_left = 0
	_camera.limit_top = 0
	_camera.limit_right = int(ARENA_SIZE.x)
	_camera.limit_bottom = int(ARENA_SIZE.y)
	_camera.position = player.position
	add_child(_camera)
	_camera.target = player
	_camera.reset_smoothing()
	_camera.make_current()


# --- waves -----------------------------------------------------------------

func _start_wave(n: int) -> void:
	wave = n
	_wave_active = true
	_next_wave_t = -1.0
	Audio.play("wave", -8.0)
	Events.wave_started.emit(n)

	var tables: Variant = Game.table("enemies")
	var raider_stats: Dictionary = {}
	var warden_stats: Dictionary = {}
	if tables is Dictionary:
		raider_stats = tables.get("raider", {})
		warden_stats = tables.get("warden", {})

	var boss_wave := _has_boss and n >= _wave_cap
	var bonus := int(floor(float(int(_zone.get("level", 1)) - 1) / 3.0))
	var pts := ENEMY_SPAWNS.duplicate()
	pts.shuffle()

	var spawns: Array = []
	if boss_wave:
		spawns.append(["warden", Vector2(ARENA_SIZE.x * 0.5, 170.0)])
		spawns.append(["raider", pts[0]])
		spawns.append(["raider", pts[1]])
	else:
		for i in (2 + n + bonus):
			var base: Vector2 = pts[i % pts.size()]
			spawns.append(["raider", base + Vector2(_rng.randf_range(-40.0, 40.0), _rng.randf_range(-30.0, 30.0))])

	_enemies_alive = spawns.size()
	for entry in spawns:
		var kind: String = entry[0]
		var stats := warden_stats if kind == "warden" else raider_stats
		var e := _spawn_enemy(entry[1], stats, n, kind)
		if kind == "warden":
			boss = e
			Events.boss_spawned.emit(e)


func _spawn_enemy(pos: Vector2, stats: Dictionary, n: int, kind: String) -> CharacterBody2D:
	var e: CharacterBody2D = ENEMY_SCRIPT.new()
	e.position = pos
	e.arena = self
	e.target = player
	e.configure(stats, n, kind)
	_actors_root.add_child(e)
	return e


func on_enemy_died(enemy: Node) -> void:
	_enemies_alive = maxi(0, _enemies_alive - 1)

	# --- rewards: XP + scrap scaled by zone level, skills applied
	var zone_level := int(_zone.get("level", 1))
	var lvl_scale := 1.0 + 0.12 * float(zone_level - 1)
	var scrap_mult := 1.3 if Game.has_skill("scav") else 1.0
	Game.add_xp(int(round(float(enemy.xp_gain) * lvl_scale)))
	Game.add_scrap(int(round(float(enemy.scrap_gain) * lvl_scale * scrap_mult)))
	Game.state["stats"]["kills"] = int(Game.state["stats"].get("kills", 0)) + 1

	# --- loot roll
	var luck := 1.25 if Game.has_skill("lucky") else 1.0
	var chance := 1.0 if enemy.is_boss else DROP_CHANCE * luck
	if _rng.randf() < chance:
		var roll_luck := (1.0 + 0.08 * float(zone_level - 1)) * (2.0 if enemy.is_boss else 1.0)
		var item := WeaponGen.generate(_rng, zone_level, roll_luck)
		_spawn_pickup(item, enemy.global_position + Vector2(_rng.randf_range(-16.0, 16.0), _rng.randf_range(-12.0, 12.0)))
		Events.loot_dropped.emit(item, enemy.global_position)
	if enemy.is_boss:
		boss = null

	# --- wave / arena progression
	if _enemies_alive == 0 and _wave_active:
		_wave_active = false
		Events.wave_cleared.emit(wave)
		Audio.play("wave_clear", -6.0)
		if wave >= _wave_cap:
			finished = true
			# sweep up leftover drops before the intermission screen
			for p in _pickups_root.get_children():
				if p.get("_picked") == false:
					p.set("_picked", true)
					collect_pickup(p)
					p.queue_free()
			_next_wave_t = -1.0
			Events.arena_cleared.emit(arena_index)
		else:
			_next_wave_t = WAVE_GAP


func _on_player_died() -> void:
	_respawn_t = RESPAWN_DELAY


func _clear_enemy_bullets() -> void:
	for b in _bullets_root.get_children():
		if b.get("friendly") == false:
			b.queue_free()


# --- loot ------------------------------------------------------------------

func _spawn_pickup(item: Dictionary, pos: Vector2) -> void:
	var p: Node2D = PICKUP_SCRIPT.new()
	p.position = pos
	p.setup(item, self)
	_pickups_root.add_child(p)


func collect_pickup(pickup: Node) -> void:
	var item: Dictionary = pickup.item
	var result := Game.add_item(item)
	Events.loot_collected.emit(item, result)
	Audio.play("ui_click", -10.0, 1.15)


func pickup_radius() -> float:
	return 110.0 * (1.6 if Game.has_skill("magnet") else 1.0)


# --- spawning helpers ------------------------------------------------------

func spawn_bullet(from: Vector2, dir: Vector2, speed: float, dmg: float, mask: int,
		color: Color, friendly: bool, life: float = 1.0, crit: bool = false, splash: float = 0.0) -> void:
	var b: Node2D = BULLET_SCRIPT.new()
	b.setup(from, dir, speed, dmg, mask, color, friendly, life, crit, splash)
	_bullets_root.add_child(b)


func explode(pos: Vector2, radius: float, dmg: float) -> void:
	spawn_dust(pos, 16)
	Events.screen_shake_requested.emit(6.0, 0.2)
	Audio.play("hit", -6.0, 0.55)
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e.alive and e.global_position.distance_to(pos) <= radius:
			e.take_damage(dmg, pos, false)


func spawn_dust(pos: Vector2, count: int) -> void:
	var p := CPUParticles2D.new()
	p.texture = DUST_TEX
	p.position = pos
	p.amount = count
	p.lifetime = 0.45
	p.one_shot = true
	p.explosiveness = 0.9
	p.emitting = true
	p.spread = 180.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 60.0
	p.initial_velocity_max = 230.0
	p.damping_min = 220.0
	p.damping_max = 340.0
	p.scale_amount_min = 0.8
	p.scale_amount_max = 1.6
	p.z_index = 20
	_fx_root.add_child(p)
	var tw := p.create_tween()
	tw.tween_interval(0.9)
	tw.tween_callback(p.queue_free)


func _on_damage_number(at: Vector2, amount: float, crit: bool, element: StringName) -> void:
	var l := Label.new()
	l.text = str(roundi(amount))
	l.add_theme_font_override("font", FONT_UI)
	l.add_theme_font_size_override("font_size", 28 if crit else 21)
	var col: Color = ELEMENT_COLORS.get(element, BONE)
	if crit and element == &"kinetic":
		col = GOLD
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", 8)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(90, 34)
	l.pivot_offset = Vector2(45, 17)
	l.position = at - Vector2(45, 17)
	l.z_index = 30
	_numbers_root.add_child(l)

	var tw := l.create_tween().set_parallel(true)
	var drift := Vector2(_rng.randf_range(-16.0, 16.0), -46.0)
	tw.tween_property(l, "position", l.position + drift, 0.55).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(l, "modulate:a", 0.0, 0.55).set_ease(Tween.EASE_IN).set_delay(0.1)
	if crit:
		l.scale = Vector2(1.4, 1.4)
		tw.tween_property(l, "scale", Vector2(1.0, 1.0), 0.2)
	tw.chain().tween_callback(l.queue_free)
