extends SceneTree
## Headless gameplay smoke test. Boots the real main scene, starts a run,
## drives the player with simulated touch sticks, takes lethal damage, pauses,
## quits to title, and prints what happened. Run via `./tools/build.sh smoke`.

var _kills := 0
var _hits_taken := 0
var _waves_cleared := 0
var _damage_numbers := 0
var _fired_bullets := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	Engine.max_fps = 0
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	print("[smoke] title up: ", main._title != null)

	var events: Node = root.get_node("Events")
	events.enemy_killed.connect(func(_e: Node, _b: bool) -> void: _kills += 1)
	events.wave_cleared.connect(func(_w: int) -> void: _waves_cleared += 1)
	events.player_damaged.connect(func(_a: float, _h: float) -> void: _hits_taken += 1)
	events.damage_number_requested.connect(func(_p: Vector2, _a: float, _c: bool, _e: StringName) -> void: _damage_numbers += 1)

	main._start_run()
	await process_frame
	var arena: Node = main._world
	var player: Node2D = arena.player
	player.set_touch_mode(true)
	player.set_move_stick(Vector2(0.6, -0.2))
	player.set_aim_stick(Vector2(1, 0))
	print("[smoke] run started: wave=", arena.wave, " enemies_alive=", arena._enemies_alive, " player=", player.global_position)
	print("[smoke] hud=", main._hud != null, " touch_controls=", main._touch != null)

	# ~9 s of game time: stand near the middle and track the nearest enemy
	# with the aim stick (fires automatically), so combat is actually exercised
	player.set_move_stick(Vector2.ZERO)
	for i in 9 * 60:
		var tgt := _nearest_enemy(arena, player)
		if tgt != null:
			player.set_aim_stick((tgt.global_position - player.global_position).normalized())
		await physics_frame
		if i % 30 == 0:
			_fired_bullets = arena._bullets_root.get_child_count()
	print("[smoke] t=9s: wave=%d kills=%d waves_cleared=%d hits_taken=%d dmg_numbers=%d bullets_in_flight=%d hp=%.0f pos=%s" % [
		arena.wave, _kills, _waves_cleared, _hits_taken, _damage_numbers, _fired_bullets, player.hp, str(player.global_position)])

	# lethal hit -> death overlay -> respawn after 2.2 s
	player.set_move_stick(Vector2.ZERO)
	player.set_aim_stick(Vector2.ZERO)
	player.take_damage(500.0, player.global_position + Vector2(40, 0))
	await process_frame
	print("[smoke] after lethal hit: alive=", player.alive, " overlay=", main._overlay != null)
	for i in 3 * 60:
		await physics_frame
	print("[smoke] t+3s: alive=", player.alive, " hp=", player.hp, " overlay=", main._overlay != null)

	# pause / resume
	main._toggle_pause()
	await process_frame
	var paused_ok: bool = paused
	main._toggle_pause()
	await process_frame
	print("[smoke] pause toggle: paused=", paused_ok, " -> resumed=", not paused)

	# quit back to title
	main._quit_to_title()
	await process_frame
	await process_frame
	print("[smoke] back to title: title=", main._title != null, " world_cleared=", main._world == null)

	# restart once more to verify a second run works after teardown
	main._start_run()
	await process_frame
	for i in 30:
		await physics_frame
	var p2: Node2D = main._world.player
	print("[smoke] second run: wave=", main._world.wave, " player_alive=", p2.alive)

	# desktop input path: touch mode off -> keyboard move + fire action
	p2.set_touch_mode(false)
	var x0: float = p2.global_position.x
	Input.action_press("move_right")
	Input.action_press("fire")
	for i in 60:
		await physics_frame
	Input.action_release("move_right")
	Input.action_release("fire")
	print("[smoke] desktop input: moved_x=%.1f ammo_left=%d" % [p2.global_position.x - x0, p2.ammo])
	quit(0)


func _nearest_enemy(arena: Node, player: Node2D) -> Node2D:
	var best: Node2D = null
	var best_d := INF
	for e in arena.get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e) or not e.alive:
			continue
		var d: float = e.global_position.distance_to(player.global_position)
		if d < best_d:
			best_d = d
			best = e
	return best
