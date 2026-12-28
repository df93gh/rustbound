extends SceneTree
## Headless smoke test for the town/zone loop: title -> CINDERCLIFF (NPCs,
## doors) -> walk through arena gates -> boss -> back to town -> zone 2.
## Also: vendor/medic menus, medkit use, death tax + wave restart, skitter mix.

var _kills := 0
var _kinds_seen := {}
var _skitter_melee := false
var _failures: Array[String] = []
var _level_ups := 0
var _loot := 0


func _initialize() -> void:
	_run()


func _check(cond: bool, what: String) -> void:
	if cond:
		print("[smoke] ok   ", what)
	else:
		_failures.append(what)
		print("[smoke] FAIL ", what)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	Engine.max_fps = 0
	await process_frame  # autoloads finish _ready before we touch Game
	var game: Node = root.get_node("Game")
	game.reset_state()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	_check(main._title != null, "title up")

	var events: Node = root.get_node("Events")
	events.enemy_killed.connect(func(_e: Node, _b: bool) -> void: _kills += 1)
	events.level_up.connect(func(_l: int) -> void: _level_ups += 1)
	events.loot_collected.connect(func(_i: Dictionary, _r: String) -> void: _loot += 1)

	# ================= TOWN =================
	main._start_run()
	await process_frame
	var arena: Node = main._world
	var player: Node2D = arena.player
	_check(main._screen == main.Screen.TOWN and arena.is_town, "start_run lands in town hub")
	_check(arena._npcs.size() == 2, "town has 2 NPCs")
	_check(arena._door_unlocked == [true, false, false, false, false], "only zone 1 door unlocked: %s" % str(arena._door_unlocked))
	_check(arena._enemies_alive == 0 and arena.wave == 0, "town has no enemies / waves")

	# --- locked door gives a notice, does not leave
	player.global_position = Vector2(1560, 500)
	await _frames(4)
	_check(main._screen == main.Screen.TOWN, "walking into locked zone 2 door stays in town")

	# --- vendor NPC -> menu opens on vendor tab
	player.global_position = arena._npcs[0]["pos"] + Vector2(45, 0)
	await _frames(4)
	_check(player.interact_prompt == "vendor", "vendor prompt shows in range")
	player.request_interact()
	await _frames(4)
	_check(main._menu != null and main._menu.tab == "vendor", "interact near vendor opens VENDOR menu")
	game.add_scrap(1200)          # enough that random vendor prices can't starve the medic test
	if main._menu != null:
		main._menu._buy_offer(0)
		await process_frame
		_check(game.shop_stock.size() == 3, "vendor buy consumed an offer")
		main._menu._on_close()
	await _frames(3)
	_check(main._menu == null, "menu closes")

	# --- medic NPC -> MEDIC menu, buy a medkit
	player.global_position = arena._npcs[1]["pos"] + Vector2(45, 0)
	await _frames(4)
	_check(player.interact_prompt == "medic", "medic prompt shows in range")
	player.request_interact()
	await _frames(4)
	_check(main._menu != null and main._menu.tab == "medic", "interact near medic opens MEDIC menu")
	var meds_before: int = game.potions()
	if main._menu != null:
		main._menu._buy_medic()
		await process_frame
		_check(game.potions() == meds_before + 1, "bought a medkit (%d)" % game.potions())
		main._menu._on_close()
	await _frames(3)

	# --- medkit use heals 50% of max hp
	player.set_touch_mode(true)
	player.hp = 20.0
	player.request_potion()
	await _frames(3)
	_check(player.hp > 20.0 and game.potions() == meds_before, "medkit heals hp %.0f -> %.0f, meds %d" % [20.0, player.hp, game.potions()])

	# ================= ENTER ZONE 1 =================
	player.global_position = Vector2(1560, arena.DOOR_YS[0])
	await _frames(5)
	arena = main._world
	player = arena.player
	_check(main._screen == main.Screen.RUN, "walking into zone 1 door enters the arena")
	_check(arena != null and not arena.is_town and arena.wave == 1, "arena 1 started at wave 1")
	_check(player.weapon.size() > 0, "player armed")
	player.set_touch_mode(true)

	# --- death tax + wave restart
	var scrap_before: int = int(game.state["scrap"])
	var expected_tax: int = int(floor(float(scrap_before) * game.DEATH_TAX))
	player.take_damage(9999.0, player.global_position + Vector2(30, 0))
	await _frames(3)
	_check(not player.alive and main._overlay_kind == "down", "lethal hit shows DOWN overlay")
	_check(int(game.state["scrap"]) == scrap_before - expected_tax, "death tax took %d scrap (%d -> %d)" % [expected_tax, scrap_before, int(game.state["scrap"])])
	await _frames(int(2.2 * 60) + 20)
	_check(player.alive, "player respawned")
	_check(arena._enemies_alive == 3 and arena.wave == 1, "wave 1 restarted after death (alive=%d)" % arena._enemies_alive)

	# --- clear arena 1 (waves 1..2), walk out through the gate
	var wave_before: int = arena.wave
	var guard := 0
	while not arena.finished and guard < 40 * 60:
		_kill_enemies(player)
		await physics_frame
		guard += 1
	_record_kinds(arena)
	_check(arena.finished and arena._gate_blocker == null, "arena 1 cleared, gate opened")
	player.global_position = Vector2(1560, 510)
	await _frames(5)
	arena = main._world
	player = arena.player
	_check(arena != null and arena.arena_index == 1 and arena.wave == 1, "gate exit loaded arena 2")

	# --- arena 2 (3 waves): kill through, note enemy kinds
	player.set_touch_mode(true)
	guard = 0
	while not arena.finished and guard < 45 * 60:
		_kill_enemies(player)
		_record_kinds(arena)
		await physics_frame
		guard += 1
	_check(arena.finished, "arena 2 cleared")
	await physics_frame
	player.global_position = Vector2(1560, 510)
	await _frames(5)
	arena = main._world
	player = arena.player
	_check(arena != null and arena.arena_index == 2, "gate exit loaded boss arena (3)")

	# --- boss arena: last wave spawns the WARDEN
	player.set_touch_mode(true)
	guard = 0
	var saw_boss := false
	while not arena.finished and guard < 60 * 60:
		if arena.boss != null and is_instance_valid(arena.boss):
			if not saw_boss:
				saw_boss = true
				_check(arena.boss.is_boss and arena.boss.kind == "warden", "boss is WARDEN (hp %.0f)" % arena.boss.max_hp)
			# don't one-shot the boss: just chip it so its wave resolves normally
			_kill_enemies(player, 400.0)
		else:
			_kill_enemies(player)
		await physics_frame
		guard += 1
	_check(saw_boss and arena.finished, "boss spawned and arena cleared")
	await physics_frame
	# exiting the boss arena returns to town and banks the zone
	player.global_position = Vector2(1560, 510)
	await _frames(8)
	arena = main._world
	player = arena.player
	_check(main._screen == main.Screen.TOWN and arena != null and arena.is_town, "boss exit returns to town")
	_check(int(game.state["zones_cleared"]) == 1, "zone 1 banked as cleared (%d)" % int(game.state["zones_cleared"]))
	_check(arena._door_unlocked == [true, true, false, false, false], "zone 2 door unlocked: %s" % str(arena._door_unlocked))

	# ================= ZONE 2 (skitters in the mix) =================
	player.global_position = Vector2(1560, arena.DOOR_YS[1])
	await _frames(5)
	arena = main._world
	player = arena.player
	_check(main._screen == main.Screen.RUN and arena.arena_index == 0 and arena._zone.get("id", "") == "scrapworks", "zone 2 entered via door (%s)" % str(arena._zone.get("name", "?")))
	player.set_touch_mode(true)

	# --- new enemy kinds, spawned directly so the checks are not luck based
	arena.spawn_add("sentry", Vector2(1150, 700), arena.wave)
	arena.spawn_add("stinger", Vector2(180, 840), arena.wave)
	arena.spawn_add("brute", Vector2(260, 180), arena.wave)
	await _frames(6)
	var got := {"sentry": false, "stinger": false, "brute": false}
	var sentry_pos := Vector2.ZERO
	var sentry_obj: Node = null
	for e in get_nodes_in_group("enemies"):
		if is_instance_valid(e) and got.has(e.kind):
			got[e.kind] = true
			if e.kind == "sentry":
				sentry_pos = e.global_position
				sentry_obj = e
	_check(got["sentry"] and got["stinger"] and got["brute"], "sentry / stinger / brute spawn via spawn_add")
	await _frames(50)
	var sentry_moved := 999.0
	if sentry_obj != null and is_instance_valid(sentry_obj):
		sentry_moved = sentry_obj.global_position.distance_to(sentry_pos)
	_check(sentry_moved < 2.0, "sentry turret does not move (drift %.1f px)" % sentry_moved)

	guard = 0
	while not arena.finished and guard < 60 * 60:
		_kill_enemies(player)
		_record_kinds(arena)
		await physics_frame
		guard += 1
	_check(arena.finished, "zone 2 arena 1 cleared")
	_check(_kinds_seen.has("skitter"), "skitters spawn in zone 2 mix (kinds seen: %s)" % str(_kinds_seen.keys()))
	_check(_kinds_seen.has("skitter") and _skitter_melee, "skitters are melee rushers")

	# ================= ZONE 4: THE FOUNDRY (FOREMAN) =================
	_check(int(game.state["zones_cleared"]) >= 1, "progress saved: zones cleared %d" % int(game.state["zones_cleared"]))
	main._enter_zone(3)
	await _frames(3)
	arena = main._world
	player = arena.player
	var arenas4: Array = arena._zone.get("arenas", [])
	_check(arena._zone.get("id", "") == "foundry" and arenas4.size() == 4, "zone 4 is THE FOUNDRY with 4 arenas")
	# jump to the boss arena (Furnace Mouth)
	main._arena_idx = arenas4.size() - 1
	main._load_room(false, 3, main._arena_idx)
	await _frames(3)
	arena = main._world
	player = arena.player
	player.set_touch_mode(true)
	player.hp = 100000.0
	guard = 0
	var foreman_seen := false
	var ring_seen := false
	var foreman_frames := 0
	while not arena.finished and guard < 60 * 60:
		if arena.boss != null and is_instance_valid(arena.boss):
			if not foreman_seen:
				foreman_seen = true
				_check(arena.boss.kind == "foreman" and arena.boss.is_boss, "zone 4 boss is THE FOREMAN")
			foreman_frames += 1
			_kill_non_boss(player)          # only clear the adds
			for b in arena._bullets_root.get_children():
				if is_instance_valid(b) and b.get("friendly") == false:
					ring_seen = true
			# let it live ~3.3 s so at least one volley comes out
			if foreman_frames < 200:
				await physics_frame
				guard += 1
				continue
		_kill_enemies(player)
		await physics_frame
		guard += 1
	_check(foreman_seen and arena.finished, "FOREMAN spawned and arena cleared")
	_check(ring_seen, "FOREMAN fires radial volleys")
	await physics_frame
	player.global_position = Vector2(1560, 510)
	await _frames(8)
	arena = main._world
	player = arena.player
	_check(main._screen == main.Screen.TOWN and int(game.state["zones_cleared"]) == 4, "foundry banked (%d), back in town" % int(game.state["zones_cleared"]))
	# 4 zones cleared -> doors 1..5 all unlocked (door i is open when i <= cleared)
	_check(arena._door_unlocked == [true, true, true, true, true], "zone 5 door unlocked: %s" % str(arena._door_unlocked))

	# ================= ZONE 5: THE DEEP HIVE (MATRIARCH) =================
	main._enter_zone(4)
	await _frames(3)
	arena = main._world
	player = arena.player
	var arenas5: Array = arena._zone.get("arenas", [])
	_check(arena._zone.get("id", "") == "hive" and arenas5.size() == 4, "zone 5 is THE DEEP HIVE with 4 arenas")
	main._arena_idx = arenas5.size() - 1
	main._load_room(false, 4, main._arena_idx)
	await _frames(3)
	arena = main._world
	player = arena.player
	player.set_touch_mode(true)
	player.hp = 100000.0
	guard = 0
	var matriarch_seen := false
	var summon_seen := false
	var boss_frames := 0
	while not arena.finished and guard < 90 * 60:
		if arena.boss != null and is_instance_valid(arena.boss):
			if not matriarch_seen:
				matriarch_seen = true
				_check(arena.boss.kind == "matriarch" and arena.boss.is_boss, "zone 5 boss is THE MATRIARCH")
			boss_frames += 1
			var had_adds: bool = arena._enemies_alive > 1
			_kill_non_boss(player)        # keep the arena clear of adds
			if boss_frames > 200 and had_adds:
				summon_seen = true
			if boss_frames < 420:
				await physics_frame
				guard += 1
				continue
		_kill_enemies(player)
		await physics_frame
		guard += 1
	_check(matriarch_seen and arena.finished, "MATRIARCH spawned and arena cleared")
	_check(summon_seen, "MATRIARCH summons adds mid-fight")
	await physics_frame
	player.global_position = Vector2(1560, 510)
	await _frames(8)
	arena = main._world
	player = arena.player
	_check(main._screen == main.Screen.TOWN and int(game.state["zones_cleared"]) == 5, "hive banked (%d), back in town" % int(game.state["zones_cleared"]))
	_check(arena._door_unlocked == [true, true, true, true, true], "all 5 zone doors unlocked: %s" % str(arena._door_unlocked))

	# ================= misc systems =================
	game.add_xp(300)
	_check(_level_ups >= 2 and int(game.state["skill_points"]) >= 1, "xp grants levels/points (lv %d sp %d)" % [int(game.state["level"]), int(game.state["skill_points"])])
	_check(game.buy_skill("gunner"), "buy_skill(gunner)")
	main._refresh_player()
	_check(player.damage > 0.0 and game.has_skill("gunner"), "skill owned and applied")

	main._toggle_pause()
	await process_frame
	_check(paused and main._overlay_kind == "pause", "pause overlay works in a run")
	main._toggle_pause()
	await process_frame
	_check(not paused and main._overlay == null, "resume clears overlay")

	main._quit_to_title()
	await _frames(3)
	_check(main._title != null and main._world == null, "quit to title tears down the run")

	# second run: town again + desktop input path
	main._start_run()
	await process_frame
	arena = main._world
	player = arena.player
	_check(main._screen == main.Screen.TOWN, "second run starts in town")
	player.set_touch_mode(false)
	var x0: float = player.global_position.x
	Input.action_press("move_right")
	for i in 40:
		await physics_frame
	Input.action_release("move_right")
	_check(player.global_position.x - x0 > 100.0, "desktop keyboard move works (moved %.0f px)" % (player.global_position.x - x0))

	print("[smoke] kills=%d loot=%d kinds=%s" % [_kills, _loot, str(_kinds_seen.keys())])
	print("[smoke] RESULT: %s (%d failures)" % ["PASS" if _failures.is_empty() else "FAIL", _failures.size()])
	for f in _failures:
		print("[smoke]   failed: ", f)
	quit(0 if _failures.is_empty() else 1)


func _kill_enemies(player: Node2D, amount: float = 99999.0) -> void:
	for e in get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e.alive:
			e.take_damage(amount, player.global_position, false)


func _kill_non_boss(player: Node2D) -> void:
	for e in get_nodes_in_group("enemies"):
		if is_instance_valid(e) and e.alive and not e.is_boss:
			e.take_damage(99999.0, player.global_position, false)


func _record_kinds(arena: Node) -> void:
	for e in get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			_kinds_seen[e.kind] = true
			if e.kind == "skitter":
				_skitter_melee = e.is_melee
