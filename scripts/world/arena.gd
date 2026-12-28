extends Node2D
## One arena room: tiled floor, solid blocks, camera, wave spawner, fx roots.
## Owns the player + enemies. Main calls begin() once the HUD exists so
## wave_started is not missed.

const ARENA_SIZE := Vector2(1600, 1000)
const WALL_T := 40.0
const PLAYER_START := Vector2(800, 560)
const RESPAWN_DELAY := 2.2
const WAVE_GAP := 2.6

const INK := Color("14110f")
const BONE := Color("e8dcc0")
const SAND := Color("c9a66b")
const BLOOD := Color("c8323c")
const GOLD := Color("ffd35a")

const FLOOR_TEX := preload("res://assets/art/sprites/floor_sand.png")
const DUST_TEX := preload("res://assets/art/fx/dust.png")
const FONT_UI := preload("res://assets/fonts/NotoSans-Bold.ttf")
const WALL_SCRIPT := preload("res://scripts/world/wall_block.gd")
const PLAYER_SCRIPT := preload("res://scripts/actors/player.gd")
const ENEMY_SCRIPT := preload("res://scripts/actors/enemy.gd")
const BULLET_SCRIPT := preload("res://scripts/combat/bullet.gd")
const CAMERA_SCRIPT := preload("res://scripts/world/camera_rig.gd")

# obstacle + spawn layout (world px). Obstacles are solid rust blocks.
const OBSTACLES := [
	Rect2(360, 300, 128, 128),
	Rect2(1112, 300, 128, 128),
	Rect2(700, 130, 200, 80),
	Rect2(700, 790, 200, 80),
	Rect2(220, 690, 110, 110),
	Rect2(1270, 690, 110, 110),
]
const ENEMY_SPAWNS := [
	Vector2(190, 170), Vector2(1410, 170), Vector2(190, 800),
	Vector2(1410, 800), Vector2(800, 130), Vector2(800, 870),
]

var player: CharacterBody2D = null
var wave := 0

var _walls_root: Node2D
var _actors_root: Node2D
var _bullets_root: Node2D
var _fx_root: Node2D
var _numbers_root: Node2D
var _camera: Camera2D
var _started := false
var _wave_active := false
var _enemies_alive := 0
var _next_wave_t := -1.0
var _respawn_t := -1.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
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
	floor_spr.z_index = -20
	add_child(floor_spr)


func _build_walls() -> void:
	var w := ARENA_SIZE.x
	var h := ARENA_SIZE.y
	_add_wall(Rect2(0, 0, w, WALL_T))
	_add_wall(Rect2(0, h - WALL_T, w, WALL_T))
	_add_wall(Rect2(0, WALL_T, WALL_T, h - WALL_T * 2.0))
	_add_wall(Rect2(w - WALL_T, WALL_T, WALL_T, h - WALL_T * 2.0))
	for r: Rect2 in OBSTACLES:
		_add_wall(r)


func _add_wall(r: Rect2) -> void:
	var wall: StaticBody2D = WALL_SCRIPT.new()
	wall.setup(r)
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

	var count := 2 + n
	var pts := ENEMY_SPAWNS.duplicate()
	pts.shuffle()
	var tables: Variant = Game.table("enemies")
	var stats: Dictionary = {}
	if tables is Dictionary:
		stats = tables.get("raider", {})
	_enemies_alive = count
	for i in count:
		var base: Vector2 = pts[i % pts.size()]
		var pos := base + Vector2(_rng.randf_range(-40.0, 40.0), _rng.randf_range(-30.0, 30.0))
		_spawn_enemy(pos, stats, n)


func _spawn_enemy(pos: Vector2, stats: Dictionary, n: int) -> void:
	var e: CharacterBody2D = ENEMY_SCRIPT.new()
	e.position = pos
	e.arena = self
	e.target = player
	e.configure(stats, n)
	_actors_root.add_child(e)


func on_enemy_died(_enemy: Node) -> void:
	_enemies_alive = maxi(0, _enemies_alive - 1)
	if _enemies_alive == 0 and _wave_active:
		_wave_active = false
		Events.wave_cleared.emit(wave)
		Audio.play("wave_clear", -6.0)
		_next_wave_t = WAVE_GAP


func _on_player_died() -> void:
	_respawn_t = RESPAWN_DELAY


func _clear_enemy_bullets() -> void:
	for b in _bullets_root.get_children():
		if b.get("friendly") == false:
			b.queue_free()


# --- spawning helpers ------------------------------------------------------

func spawn_bullet(from: Vector2, dir: Vector2, speed: float, dmg: float, mask: int,
		color: Color, friendly: bool, life: float = 1.0) -> void:
	var b: Node2D = BULLET_SCRIPT.new()
	b.setup(from, dir, speed, dmg, mask, color, friendly, life)
	_bullets_root.add_child(b)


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
	l.add_theme_font_size_override("font_size", 26 if crit else 21)
	var col := BONE
	if crit:
		col = GOLD
	elif element == &"hurt":
		col = BLOOD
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
