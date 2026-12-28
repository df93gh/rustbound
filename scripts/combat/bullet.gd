extends Node2D
## Raycast-stepped projectile. Not a physics body: each step it sweeps a ray
## from the old to the new position, so it cannot tunnel through thin targets.
## Drawn as an inked tracer (no texture) and rotated to its direction.

const INK := Color("14110f")

var dir := Vector2.RIGHT
var speed := 900.0
var damage := 10.0
var life := 1.0
var mask := 1              # collision bits: 1 walls, 2 player, 4 enemies
var color := Color("ffe9b8")
var friendly := true
var crit := false
var splash := 0.0


func setup(p_from: Vector2, p_dir: Vector2, p_speed: float, p_damage: float,
		p_mask: int, p_color: Color, p_friendly: bool, p_life: float = 1.0, p_crit: bool = false,
		p_splash: float = 0.0) -> void:
	position = p_from
	dir = p_dir.normalized()
	speed = p_speed
	damage = p_damage
	mask = p_mask
	color = p_color
	friendly = p_friendly
	life = p_life
	crit = p_crit
	splash = p_splash
	rotation = dir.angle()


func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	var from := global_position
	var to := from + dir * speed * delta
	var q := PhysicsRayQueryParameters2D.create(from, to, mask)
	q.collide_with_areas = false
	var hit := get_world_2d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		var col: Object = hit.get("collider")
		var at: Vector2 = hit.get("position", to)
		if col != null and col.has_method("take_damage"):
			col.take_damage(damage, global_position, crit)
		if splash > 0.0 and friendly:
			var arena: Node = get_tree().get_first_node_in_group("arena")
			if arena != null:
				arena.explode(at, splash, damage * 0.6)
		global_position = at
		queue_free()
		return
	global_position = to


func _draw() -> void:
	# local -X is behind the bullet because the node is rotated to dir
	draw_line(Vector2(-16, 0), Vector2.ZERO, INK, 7.0)
	draw_line(Vector2(-16, 0), Vector2.ZERO, color, 3.0)
	draw_circle(Vector2.ZERO, 4.2, INK)
	draw_circle(Vector2.ZERO, 2.4, color)
