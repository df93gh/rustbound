extends Node
## Global signal bus. Gameplay emits, UI/audio/vfx listen. Systems never hold
## references to each other; if something needs to talk, it goes through here.

signal run_started(zone_id: StringName)
signal run_ended(extracted: bool)
signal room_started(room_index: int)
signal room_cleared(room_index: int)

signal player_spawned(player: Node2D)
signal player_damaged(amount: float, hp_left: float)
signal player_died
signal player_respawned

signal enemy_damaged(enemy: Node2D, amount: float, crit: bool, element: StringName)
signal enemy_killed(enemy: Node2D, by_player: bool)

signal weapon_fired(weapon: Dictionary, from: Vector2, to: Vector2)
signal weapon_reloaded
signal weapon_swapped(slot: int)

signal loot_dropped(item: Dictionary, at: Vector2)
signal loot_picked_up(item: Dictionary)
signal item_equipped(item: Dictionary, slot: int)

signal xp_gained(amount: int, total: int)
signal level_up(level: int)
signal scrap_changed(total: int)

signal wave_started(wave: int)
signal wave_cleared(wave: int)
signal arena_cleared(arena_index: int)
signal loot_collected(item: Dictionary, result: String)
signal boss_spawned(boss: Node)
signal skill_bought(skill_id: String)
signal world_exit(kind: String, value: int)
signal npc_interact(kind: String)
signal potion_used(count_left: int)
signal notice(text: String)

signal screen_shake_requested(strength: float, duration: float)
signal damage_number_requested(at: Vector2, amount: float, crit: bool, element: StringName)
