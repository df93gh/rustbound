extends Node2D
## A level room. Two modes:
##   configure(zone, arena_index) -> combat arena: waves, loot, boss, exit gate
##   configure_town()             -> CINDERCLIFF hub: trader + medic NPCs and
##                                   three zone doors on the right wall
## Walking into an open gate/door emits Events.world_exit; Main loads the next
## room. Interact prompts are proximity based (E key / USE button).

const ARENA_SIZE := Vector2(1600, 1000)
const WALL_T := 40.0
const PLAYER_START := Vector2(800, 560)
const TOWN_START := Vector2(340, 540)
const RESPAWN_DELAY := 2.2
const WAVE_GAP := 2.6
const DROP_CHANCE := 0.28

const GATE_Y0 := 430.0
const GATE_Y1 := 590.0
const DOOR_YS := [150.0, 325.0, 500.0, 675.0, 850.0]
const DOOR_HALF := 50.0
const INTERACT_RANGE := 115.0

const INK := Color("14110f")
const BONE := Color("e8dcc0")
const SAND := Color("c9a66b")
const GOLD := Color("ffd35a")
const CYAN := Color("3fd0d4")
const BLOOD := Color("c8323c")

const FLOOR_TEX := preload("res://assets/art/sprites/floor_sand.png")
const DUST_TEX := preload("res://assets/art/fx/dust.png")
const FONT_UI := preload("res://assets/fonts/NotoSans-Bold.ttf")
const FONT_DISPLAY := preload("res://assets/fonts/NotoSans-Black.ttf")
const WALL_SCRIPT := preload("res://scripts/world/wall_block.gd")
const PLAYER_SCRIPT := preload("res://scripts/actors/player.gd")
const ENEMY_SCRIPT := preload("res://scripts/actors/enemy.gd")
const BULLET_SCRIPT := preload("res://scripts/combat/bullet.gd")
const CAMERA_SCRIPT := preload("res://scripts/world/camera_rig.gd")
const PICKUP_SCRIPT := preload("res://scripts/combat/loot_pickup.gd")
const VENDOR_TEX := preload("res://assets/art/sprites/prop_vendor.png")
const MEDIC_TEX := preload("res://assets/art/sprites/prop_medic.png")
const PROP_TEX := {
	"barrel": preload("res://assets/art/sprites/prop_barrel.png"),
	"crate": preload("res://assets/art/sprites/prop_crate.png"),
	"rock": preload("res://assets/art/sprites/prop_rock.png"),
	"bones": preload("res://assets/art/sprites/prop_bones.png"),
	"sign": preload("res://assets/art/sprites/prop_sign.png"),
}

const OBSTACLES := [
	Rect2(360, 300, 128, 128), Rect2(1112, 300, 128, 128), Rect2(700, 130, 200, 80),
	Rect2(700, 790, 200, 80), Rect2(220, 690, 110, 110), Rect2(1270, 690, 110, 110),
]
# All clear of every layout's obstacle rects.
const ENEMY_SPAWNS := [
	Vector2(150, 150), Vector2(1450, 150), Vector2(150, 850),
	Vector2(1450, 850), Vector2(150, 500), Vector2(1450, 500),
]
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
	&"explosive": Color("ffb060"), &"heal": Color("7fd14a"),
}

var player: CharacterBody2D = null
var wave := 0
var boss: Node = null
var arena_index := 0
var finished := false
var is_town := false
var last_death_loss := 0
var room_title := ""

var _zone: Dictionary = {}
var _arena_def: Dictionary = {}
var _wave_cap := 2
var _has_boss := false
var _boss_kind := "warden"
var _floor_tint := Color.WHITE
var _wall_tint := Color.WHITE
var _layout: Array = []
var _exited := false
var _prompt_kind := ""
var _npcs: Array = []          # [{kind, pos}]
var _door_unlocked: Array = []
var _gate_blocker: Node = null
var _notice_cd := 0.0

var _walls_root: Node2D
var _decor_root: Node2D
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


# --- configuration ---------------------------------------------------------

## Combat arena. Call before add_child: zone dict from data/zones.json.
func configure(zone: Dictionary, p_arena_index: int) -> void:
	is_town = false
	_zone = zone
	arena_index = p_arena_index
	var arenas: Array = zone.get("arenas", [])
	_arena_def = arenas[clampi(p_arena_index, 0, arenas.size() - 1)] if not arenas.is_empty() else {}
	room_title = str(_arena_def.get("name", "ARENA"))
	_wave_cap = int(_arena_def.get("waves", 2))
	_has_boss = bool(_arena_def.get("boss", false))
	_boss_kind = str(_arena_def.get("boss_kind", "warden"))
	var layout_idx := clampi(int(_arena_def.get("layout", 0)), 0, LAYOUTS.size() - 1)
	_layout = LAYOUTS[layout_idx]
	var tint: Dictionary = zone.get("tint", {})
	_floor_tint = _vec_color(tint.get("floor", [1, 1, 1]))
	_wall_tint = _vec_color(tint.get("wall", [1, 1, 1]))


## Cindercliff hub: no enemies, two NPCs, three zone doors.
func configure_town() -> void:
	is_town = true
	_zone = {}
	arena_index = 0
	_arena_def = {}
	room_title = "CINDERCLIFF"
	_layout = []
	_has_boss = false
	_wave_cap = 0
	_floor_tint = Color(0.96, 0.94, 0.88)
	_wall_tint = Color(1.0, 0.98, 0.94)
	_npcs = [{"kind": "vendor", "pos": Vector2(300, 380)}, {"kind": "medic", "pos": Vector2(300, 700)}]
	var cleared := int(Game.state.get("zones_cleared", 0))
	_door_unlocked = []
	for i in DOOR_YS.size():
		_door_unlocked.append(i <= cleared)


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
	_decor_root = Node2D.new()
	add_child(_decor_root)
	_build_decor()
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
	if is_town:
		Events.notice.emit("CINDERCLIFF")
		return
	var radio: Array = _zone.get("radio", [])
	if arena_index < radio.size():
		Events.notice.emit(str(radio[arena_index]))
	_start_wave(1)


func _physics_process(delta: float) -> void:
	if _notice_cd > 0.0:
		_notice_cd -= delta
	if player == null or not is_instance_valid(player):
		return
	_update_prompt()
	if player.alive:
		if Input.is_action_just_pressed("interact") or player.consume_interact():
			if _prompt_kind != "":
				Events.npc_interact.emit(_prompt_kind)
		if not _exited:
			if is_town:
				_check_doors()
			elif finished:
				_check_gate()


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
			# dying resets the current wave: you fight it again from the top
			if not finished and wave > 0:
				_restart_wave()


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


func _right_openings() -> Array:
	var out: Array = []
	if is_town:
		for y in DOOR_YS:
			out.append([y - DOOR_HALF, y + DOOR_HALF])
	else:
		out.append([GATE_Y0, GATE_Y1])
	return out


func _build_walls() -> void:
	var w := ARENA_SIZE.x
	var h := ARENA_SIZE.y
	_add_wall(Rect2(0, 0, w, WALL_T))
	_add_wall(Rect2(0, h - WALL_T, w, WALL_T))
	_add_wall(Rect2(0, WALL_T, WALL_T, h - WALL_T * 2.0))
	# right wall: solid segments between the gate/door openings
	var cursor := WALL_T
	for o in _right_openings():
		if o[0] > cursor:
			_add_wall(Rect2(w - WALL_T, cursor, WALL_T, o[0] - cursor))
		cursor = o[1]
	if cursor < h - WALL_T:
		_add_wall(Rect2(w - WALL_T, cursor, WALL_T, (h - WALL_T) - cursor))
	for r: Rect2 in _layout:
		_add_wall(r)

	# blockers: closed gate in arenas, locked doors in town
	if is_town:
		for i in DOOR_YS.size():
			if not bool(_door_unlocked[i]):
				_add_blocker(Rect2(w - WALL_T, DOOR_YS[i] - DOOR_HALF, WALL_T, DOOR_HALF * 2.0))
	else:
		_gate_blocker = _add_blocker(Rect2(w - WALL_T, GATE_Y0, WALL_T, GATE_Y1 - GATE_Y0))


func _add_wall(r: Rect2) -> void:
	var wall: StaticBody2D = WALL_SCRIPT.new()
	wall.setup(r)
	wall.modulate = _wall_tint
	_walls_root.add_child(wall)


func _add_blocker(rect: Rect2) -> StaticBody2D:
	var b := StaticBody2D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	var cs := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = rect.size
	cs.shape = sh
	cs.position = rect.position + rect.size * 0.5
	b.add_child(cs)
	_walls_root.add_child(b)
	return b


func _free_spot_ok(pos: Vector2, blockers: Array) -> bool:
	if pos.x < WALL_T + 50.0 or pos.y < WALL_T + 50.0 or pos.x > ARENA_SIZE.x - WALL_T - 70.0 or pos.y > ARENA_SIZE.y - WALL_T - 50.0:
		return false
	for r: Rect2 in blockers:
		if r.has_point(pos):
			return false
	for sp: Vector2 in ENEMY_SPAWNS:
		if pos.distance_to(sp) < 70.0:
			return false
	return true


func _build_decor() -> void:
	# scattered inked props on top of the floor, below actors
	var blockers: Array = []
	for r: Rect2 in _layout:
		blockers.append(r.grow(40.0))
	blockers.append(Rect2(PLAYER_START.x - 90, PLAYER_START.y - 90, 180, 180))
	blockers.append(Rect2(ARENA_SIZE.x - 200, GATE_Y0 - 40, 200, GATE_Y1 - GATE_Y0 + 80))
	if is_town:
		blockers.append(Rect2(TOWN_START.x - 80, TOWN_START.y - 80, 160, 160))
		for npc in _npcs:
			blockers.append(Rect2((npc["pos"] as Vector2).x - 60, (npc["pos"] as Vector2).y - 80, 120, 170))
		for y in DOOR_YS:
			blockers.append(Rect2(ARENA_SIZE.x - 260, y - 100, 260, 200))
	else:
		blockers.append(Rect2(PLAYER_START.x - 80, PLAYER_START.y - 80, 160, 160))

	var keys: Array = PROP_TEX.keys()
	var want := 20 if is_town else 16
	var placed := 0
	for _i in 160:
		if placed >= want:
			break
		var pos := Vector2(_rng.randf_range(90.0, ARENA_SIZE.x - 120.0), _rng.randf_range(90.0, ARENA_SIZE.y - 90.0))
		if not _free_spot_ok(pos, blockers):
			continue
		var key: String = keys[_rng.randi_range(0, keys.size() - 1)]
		var spr := Sprite2D.new()
		spr.texture = PROP_TEX[key]
		spr.position = pos
		spr.rotation = _rng.randf_range(-0.35, 0.35)
		spr.z_index = -5
		_decor_root.add_child(spr)
		placed += 1

	# NPC stations + labels
	for npc in _npcs:
		var pos: Vector2 = npc["pos"]
		var spr := Sprite2D.new()
		spr.texture = VENDOR_TEX if npc["kind"] == "vendor" else MEDIC_TEX
		spr.position = pos
		spr.scale = Vector2(1.25, 1.25)
		spr.z_index = -4
		_decor_root.add_child(spr)
		var label := Label.new()
		label.text = "TRADER" if npc["kind"] == "vendor" else "MEDIC"
		label.add_theme_font_override("font", FONT_UI)
		label.add_theme_font_size_override("font_size", 16)
		label.add_theme_color_override("font_color", BONE)
		label.add_theme_color_override("font_outline_color", INK)
		label.add_theme_constant_override("outline_size", 6)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.size = Vector2(160, 24)
		label.position = pos + Vector2(-80, -66)
		label.z_index = 5
		add_child(label)


func _spawn_player() -> void:
	player = PLAYER_SCRIPT.new()
	player.position = TOWN_START if is_town else PLAYER_START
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


# --- drawing: gates, doors, prompts ---------------------------------------

func _draw() -> void:
	var w := ARENA_SIZE.x
	if is_town:
		for i in DOOR_YS.size():
			var y: float = DOOR_YS[i]
			var rect := Rect2(w - WALL_T, y - DOOR_HALF, WALL_T, DOOR_HALF * 2.0)
			var unlocked := bool(_door_unlocked[i])
			draw_rect(rect, Color("0c0a09"))
			if unlocked:
				# open door: cyan glow edge + arrow
				draw_rect(Rect2(rect.position.x - 6, rect.position.y, 6, rect.size.y), CYAN)
				draw_colored_polygon(PackedVector2Array([
					Vector2(rect.position.x - 22, y), Vector2(rect.position.x - 8, y - 12), Vector2(rect.position.x - 8, y + 12)]), CYAN)
			else:
				# barred door: ink bars + red cross
				for k in 3:
					draw_rect(Rect2(rect.position.x, rect.position.y + 14 + k * 36, rect.size.x, 8), Color("3a332d"))
				draw_line(Vector2(rect.position.x + 6, y - 14), Vector2(rect.position.x + rect.size.x - 6, y + 14), BLOOD, 6.0)
				draw_line(Vector2(rect.position.x + rect.size.x - 6, y - 14), Vector2(rect.position.x + 6, y + 14), BLOOD, 6.0)
			draw_rect(rect, INK, false, 6.0)
		# door labels
		var zones: Variant = Game.table("zones")
		if zones is Dictionary:
			var zarr: Array = zones.get("zones", [])
			for i in mini(zarr.size(), DOOR_YS.size()):
				var label := str(zarr[i].get("name", "ZONE"))
				var y: float = DOOR_YS[i]
				var col: Color = BONE if bool(_door_unlocked[i]) else Color(SAND, 0.45)
				_text(FONT_UI, Vector2(w - WALL_T - 18, y - DOOR_HALF - 12), label, 17, col, 6, HORIZONTAL_ALIGNMENT_RIGHT)
				if not bool(_door_unlocked[i]):
					_text(FONT_UI, Vector2(w - WALL_T - 18, y + DOOR_HALF + 26), "LOCKED", 14, BLOOD, 5, HORIZONTAL_ALIGNMENT_RIGHT)
				else:
					_text(FONT_UI, Vector2(w - WALL_T - 18, y + DOOR_HALF + 26), "ENTER", 14, CYAN, 5, HORIZONTAL_ALIGNMENT_RIGHT)
		return

	# arena exit gate (east wall)
	var g := Rect2(w - WALL_T, GATE_Y0, WALL_T, GATE_Y1 - GATE_Y0)
	draw_rect(g, Color("0c0a09"))
	if finished:
		draw_rect(Rect2(g.position.x - 6, g.position.y, 6, g.size.y), CYAN)
		var gy := (GATE_Y0 + GATE_Y1) * 0.5
		draw_colored_polygon(PackedVector2Array([
			Vector2(g.position.x - 24, gy), Vector2(g.position.x - 8, gy - 14), Vector2(g.position.x - 8, gy + 14)]), CYAN)
		_text(FONT_UI, Vector2(w - WALL_T - 18, GATE_Y0 - 14), "EXIT", 18, CYAN, 6, HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		for k in 4:
			draw_rect(Rect2(g.position.x, g.position.y + 12 + k * 40, g.size.x, 9), Color("3a332d"))
	draw_rect(g, INK, false, 6.0)


func _text(font: Font, pos: Vector2, text: String, fsize: int, col: Color, outline: int, align: int) -> void:
	var width := 400.0 if align == HORIZONTAL_ALIGNMENT_RIGHT else -1.0
	var p := pos - Vector2(width, 0.0) if align == HORIZONTAL_ALIGNMENT_RIGHT else pos
	draw_string_outline(font, p, text, align, width, fsize, outline, INK)
	draw_string(font, p, text, align, width, fsize, col)


# --- interaction / exits ---------------------------------------------------

func _update_prompt() -> void:
	var best := INTERACT_RANGE
	_prompt_kind = ""
	for npc in _npcs:
		var d: float = player.global_position.distance_to(npc["pos"])
		if d < best:
			best = d
			_prompt_kind = str(npc["kind"])
	player.interact_prompt = _prompt_kind


func _check_doors() -> void:
	var w := ARENA_SIZE.x
	for i in DOOR_YS.size():
		var zone_id := i
		var rect := Rect2(w - 90.0, DOOR_YS[i] - 45.0, 90.0, 90.0)
		if rect.has_point(player.global_position):
			if bool(_door_unlocked[i]):
				_exited = true
				Events.world_exit.emit("zone", zone_id)
			elif _notice_cd <= 0.0:
				_notice_cd = 2.2
				Audio.play("hit", -10.0, 0.55)
				Events.notice.emit("LOCKED  -  clear the zone before it")
			return


func _check_gate() -> void:
	if player.global_position.x > ARENA_SIZE.x - 72.0 and player.global_position.y > GATE_Y0 - 10.0 and player.global_position.y < GATE_Y1 + 10.0:
		_exited = true
		Audio.play("ui_click", -6.0, 0.9)
		Events.world_exit.emit("arena", arena_index)


# --- waves -----------------------------------------------------------------

func _pick_kind() -> String:
	var mix: Dictionary = _zone.get("mix", {})
	if mix.is_empty():
		return "raider"
	var total := 0.0
	for k in mix.keys():
		total += float(mix[k])
	var r := _rng.randf() * total
	for k in mix.keys():
		r -= float(mix[k])
		if r <= 0.0:
			return str(k)
	return "raider"


func _start_wave(n: int) -> void:
	wave = n
	_wave_active = true
	_next_wave_t = -1.0
	Audio.play("wave", -8.0)
	Events.wave_started.emit(n)

	var tables: Variant = Game.table("enemies")
	var enemy_defs: Dictionary = tables if tables is Dictionary else {}
	var boss_wave := _has_boss and n >= _wave_cap
	var bonus := int(floor(float(int(_zone.get("level", 1)) - 1) / 3.0))
	var pts := ENEMY_SPAWNS.duplicate()
	pts.shuffle()

	var spawns: Array = []
	if boss_wave:
		spawns.append([_boss_kind, Vector2(ARENA_SIZE.x * 0.5, 190.0)])
		spawns.append([_pick_kind(), pts[0]])
		spawns.append([_pick_kind(), pts[1]])
	else:
		for i in (2 + n + bonus):
			var base: Vector2 = pts[i % pts.size()]
			spawns.append([_pick_kind(), base + Vector2(_rng.randf_range(-40.0, 40.0), _rng.randf_range(-30.0, 30.0))])

	_enemies_alive = spawns.size()
	for entry in spawns:
		var kind: String = entry[0]
		var e := _spawn_enemy(entry[1], enemy_defs.get(kind, {}), n, kind)
		if boss_wave and kind == _boss_kind:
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


## Bosses (MATRIARCH) call this to pull in extra adds mid-wave.
func spawn_add(kind: String, pos: Vector2, wave_n: int) -> void:
	var tables: Variant = Game.table("enemies")
	var defs: Dictionary = tables if tables is Dictionary else {}
	if not defs.has(kind):
		return
	var p := pos.clamp(Vector2(WALL_T + 30.0, WALL_T + 30.0), ARENA_SIZE - Vector2(WALL_T + 30.0, WALL_T + 30.0))
	_enemies_alive += 1
	_spawn_enemy(p, defs[kind], wave_n, kind)


func on_enemy_died(enemy: Node) -> void:
	_enemies_alive = maxi(0, _enemies_alive - 1)

	var zone_level := int(_zone.get("level", 1))
	var lvl_scale := 1.0 + 0.12 * float(zone_level - 1)
	var scrap_mult := 1.3 if Game.has_skill("scav") else 1.0
	Game.add_xp(int(round(float(enemy.xp_gain) * lvl_scale)))
	Game.add_scrap(int(round(float(enemy.scrap_gain) * lvl_scale * scrap_mult)))
	Game.state["stats"]["kills"] = int(Game.state["stats"].get("kills", 0)) + 1

	var luck := 1.25 if Game.has_skill("lucky") else 1.0
	var chance := 1.0 if enemy.is_boss else DROP_CHANCE * luck
	if _rng.randf() < chance:
		var roll_luck := (1.0 + 0.08 * float(zone_level - 1)) * (2.0 if enemy.is_boss else 1.0)
		var item := WeaponGen.generate(_rng, zone_level, roll_luck)
		_spawn_pickup(item, enemy.global_position + Vector2(_rng.randf_range(-16.0, 16.0), _rng.randf_range(-12.0, 12.0)))
		Events.loot_dropped.emit(item, enemy.global_position)
	if enemy.is_boss:
		boss = null

	if _enemies_alive == 0 and _wave_active:
		_wave_active = false
		Events.wave_cleared.emit(wave)
		Audio.play("wave_clear", -6.0)
		if wave >= _wave_cap:
			finished = true
			if _gate_blocker != null and is_instance_valid(_gate_blocker):
				_gate_blocker.queue_free()
			_gate_blocker = null
			queue_redraw()
			for p in _pickups_root.get_children():
				if p.get("_picked") == false:
					p.set("_picked", true)
					collect_pickup(p)
					p.queue_free()
			_next_wave_t = -1.0
			Events.notice.emit("AREA CLEAR  -  EXIT OPEN")
			Events.arena_cleared.emit(arena_index)
		else:
			_next_wave_t = WAVE_GAP


func _restart_wave() -> void:
	if is_town or finished:
		return
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			e.queue_free()
	boss = null
	_wave_active = false
	_next_wave_t = -1.0
	_start_wave(wave)


func _on_player_died() -> void:
	_respawn_t = RESPAWN_DELAY
	last_death_loss = Game.death_penalty()
	Events.notice.emit("DEATH TAX  -%d SCRAP" % last_death_loss if last_death_loss > 0 else "DOWN")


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
	l.text = ("+%d" % roundi(amount)) if element == &"heal" else str(roundi(amount))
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
