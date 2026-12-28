extends SceneTree
## Headless smoke test for the M2-M4 loop: title -> zone brief -> arena waves ->
## arena cleared -> intermission -> pack/skills/vendor -> next arena -> boss ->
## zone cleared -> next zone -> title. Drives the real main scene.

var _kills := 0
var _hits_taken := 0
var _waves_cleared := 0
var _level_ups := 0
var _loot := 0
var _failures: Array[String] = []


func _initialize() -> void:
	_run()


func _check(cond: bool, what: String) -> void:
	if cond:
		print("[smoke] ok   ", what)
	else:
		_failures.append(what)
		print("[smoke] FAIL ", what)


func _run() -> void:
	Engine.max_fps = 0
	await process_frame  # let autoloads finish _ready (tables) before touching Game
	# -s scripts run as the SceneTree: autoloads are nodes on root, not in scope
	var game: Node = root.get_node("Game")
	game.reset_state()  # fresh profile: earlier runs persisted user://save.json
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	_check(main._title != null, "title up")

	var events: Node = root.get_node("Events")
	events.enemy_killed.connect(func(_e: Node, _b: bool) -> void: _kills += 1)
	events.wave_cleared.connect(func(_w: int) -> void: _waves_cleared += 1)
	events.player_damaged.connect(func(_a: float, _h: float) -> void: _hits_taken += 1)
	events.level_up.connect(func(_l: int) -> void: _level_ups += 1)
	events.loot_collected.connect(func(_i: Dictionary, _r: String) -> void: _loot += 1)

	# --- title -> zone brief -> arena
	main._start_run()
	await process_frame
	_check(main._overlay_kind == "brief" and main._world == null, "zone brief shown before arena")
	print("[smoke] zone: ", main._zone.get("name", "?"))
	main._begin_arena()
	await process_frame
	var arena: Node = main._world
	var player: Node2D = arena.player
	_check(arena != null and player != null and arena.wave == 1, "arena 1 started at wave 1")
	print("[smoke] arena=%s enemies=%d layout_blocks=%d" % [str(arena._arena_def.get("name", "?")), arena._enemies_alive, arena._layout.size()])
	_check(player.weapon.size() > 0 and player.ammo == player.mag, "player armed with starter weapon")

	# --- fight waves with the aim stick until the arena clears
	player.set_touch_mode(true)
	player.set_move_stick(Vector2.ZERO)
	var frames := 0
	while frames < 30 * 60 and main._screen == main.Screen.RUN:
		var tgt := _nearest_enemy(arena, player)
		if tgt != null:
			player.set_aim_stick((tgt.global_position - player.global_position).normalized())
		await physics_frame
		frames += 1
	print("[smoke] after %.1fs: kills=%d waves_cleared=%d hits_taken=%d loot=%d level=%d xp=%d scrap=%d" % [
		frames / 60.0, _kills, _waves_cleared, _hits_taken, _loot,
		int(game.state["level"]), int(game.state["xp"]), int(game.state["scrap"])])
	_check(main._screen == main.Screen.INTERMISSION and main._overlay_kind == "intermission", "arena cleared -> intermission overlay")
	_check(_kills >= 4 and _waves_cleared >= 2, "killed raiders and cleared waves")
	_check(game.shop_stock.size() == 4, "vendor restocked on intermission")

	# --- loot / inventory model
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var before_pack: int = (game.state["backpack"] as Array).size()
	var item := WeaponGen.generate(rng, 3, 2.0, "rare", "shotgun", "bulwark")
	var res: String = game.add_item(item)
	_check(res == "pack" and (game.state["backpack"] as Array).size() == before_pack + 1, "add_item puts loot in pack")
	var idx: int = (game.state["backpack"] as Array).size() - 1
	var old_uid: int = int((game.state["weapons"] as Array)[int(game.state["equipped_slot"])].get("uid", -1))
	_check(game.equip_from_backpack(idx), "equip_from_backpack works")
	_check(int((game.state["weapons"] as Array)[int(game.state["equipped_slot"])].get("uid", -1)) == int(item["uid"]), "equipped item is now in hand")
	_check(int((game.state["backpack"] as Array).back().get("uid", -1)) == old_uid, "previous weapon moved to pack")
	main._refresh_player()
	_check(player.pellets >= 6 and player.mag >= 1, "player stats follow equipped shotgun (pellets=%d mag=%d)" % [player.pellets, player.mag])
	var scrap0 := int(game.state["scrap"])
	var sold: int = game.sell_backpack((game.state["backpack"] as Array).size() - 1)
	_check(sold > 0 and int(game.state["scrap"]) == scrap0 + sold, "sell_backpack pays scrap")

	# --- shop model
	var scrap1 := int(game.state["scrap"])
	var offer: Dictionary = game.shop_stock[0]
	var price: int = game.buy_price(offer)
	game.add_scrap(price)  # make sure we can afford the test purchase
	var scrap2 := int(game.state["scrap"])
	var bought: bool = game.buy_from_shop(0)
	_check(bought and int(game.state["scrap"]) == scrap2 - price, "buy_from_shop charges scrap (%d)" % price)
	_check(game.shop_stock.size() == 3, "bought offer removed from stock")
	game.add_scrap(scrap1 - int(game.state["scrap"]))  # restore roughly

	# --- levels + skills
	game.add_xp(400)
	_check(_level_ups >= 1 and int(game.state["skill_points"]) >= 1, "xp grants level ups and skill points (lv %d sp %d)" % [int(game.state["level"]), int(game.state["skill_points"])])
	var dmg_before: float = player.damage
	_check(game.buy_skill("gunner"), "buy_skill(gunner)")
	main._refresh_player()
	_check(player.damage > dmg_before, "skill changed player damage %.1f -> %.1f" % [dmg_before, player.damage])
	_check(not game.can_buy_skill("slide"), "locked skill (missing prereq) rejected")
	game.add_xp(400)
	_check(game.buy_skill("hide"), "buy_skill(hide)")
	main._refresh_player()
	_check(is_equal_approx(player.max_hp, 100.0 + 12.0 * float(int(game.state["level"]) - 1) + 25.0), "Thick Hide raises max hp to %.0f" % player.max_hp)

	# --- menus open / tabs / close
	main._open_pack()
	await process_frame
	_check(main._menu != null, "pack menu opens")
	main._menu._set_tab("skills")
	await process_frame
	main._menu._set_tab("vendor")
	await process_frame
	main._menu._on_close()
	await process_frame
	await process_frame
	_check(main._menu == null and main._overlay_kind == "intermission", "menu closes back to intermission overlay")

	# --- next arena -> boss -> zone done (kill everything quickly)
	main._next_area()
	await process_frame
	arena = main._world
	player = arena.player
	player.set_touch_mode(true)
	_check(arena.arena_index == 1 and arena.wave == 1, "arena 2 started")
	var guard := 0
	while main._screen != main.Screen.ZONE_DONE and guard < 40 * 60:
		if main._screen == main.Screen.INTERMISSION:
			if main._overlay_kind == "intermission":
				main._next_area()
				await process_frame
				arena = main._world
				player = arena.player
				player.set_touch_mode(true)
				continue
		for e in get_nodes_in_group("enemies"):
			if is_instance_valid(e) and e.alive:
				e.take_damage(99999.0, player.global_position, false)
		await physics_frame
		guard += 1
	print("[smoke] zone run finished in %.1fs: screen=%d kind=%s kills=%d level=%d scrap=%d" % [
		guard / 60.0, main._screen, main._overlay_kind, _kills, int(game.state["level"]), int(game.state["scrap"])])
	_check(main._screen == main.Screen.ZONE_DONE and main._overlay_kind == "zone_done", "zone cleared after boss arena")
	_check(_kills >= 12, "many kills along the way")

	# --- next zone
	main._next_zone()
	await process_frame
	_check(main._overlay_kind == "brief" and main._zone_idx == 1, "next zone brief shown (%s)" % str(main._zone.get("name", "?")))
	main._begin_arena()
	await process_frame
	arena = main._world
	_check(arena != null and arena.player != null, "zone 2 arena 1 started")
	_check(arena._floor_tint != Color(1, 1, 1), "zone 2 arena uses a different floor tint %s" % str(arena._floor_tint))
	_check(main._hud.player == arena.player and int(game.state["level"]) >= 2, "hud rebound to new arena player")

	# --- pause / resume / quit
	main._toggle_pause()
	await process_frame
	_check(paused and main._overlay_kind == "pause", "pause overlay")
	main._toggle_pause()
	await process_frame
	_check(not paused and main._overlay == null, "resume clears overlay")
	main._quit_to_title()
	await process_frame
	await process_frame
	_check(main._title != null and main._world == null, "quit to title tears run down")

	# --- second run + desktop input path
	main._start_run()
	await process_frame
	main._begin_arena()
	await process_frame
	arena = main._world
	player = arena.player
	player.set_touch_mode(false)
	var x0: float = player.global_position.x
	var ammo0: int = player.ammo
	Input.action_press("move_right")
	Input.action_press("fire")
	for i in 45:
		await physics_frame
	Input.action_release("move_right")
	Input.action_release("fire")
	print("[smoke] desktop input: moved_x=%.1f ammo %d -> %d" % [player.global_position.x - x0, ammo0, player.ammo])
	_check(player.global_position.x - x0 > 120.0 and player.ammo < ammo0, "desktop keyboard move + mouse fire")

	print("[smoke] RESULT: %s (%d failures)" % ["PASS" if _failures.is_empty() else "FAIL", _failures.size()])
	for f in _failures:
		print("[smoke]   failed: ", f)
	quit(0 if _failures.is_empty() else 1)


func _nearest_enemy(arena: Node, player: Node2D) -> Node2D:
	var best: Node2D = null
	var best_d := INF
	var space: PhysicsDirectSpaceState2D = player.get_world_2d().direct_space_state
	for e in arena.get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or not e.alive:
			continue
		var d: float = e.global_position.distance_to(player.global_position)
		# prefer targets we can actually see (walls are collision layer 1)
		var q := PhysicsRayQueryParameters2D.create(player.global_position, e.global_position, 1)
		var blocked := not space.intersect_ray(q).is_empty()
		if blocked:
			d += 5000.0
		if d < best_d:
			best_d = d
			best = e
	return best
