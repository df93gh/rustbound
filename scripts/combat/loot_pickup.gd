extends Node2D
## Ground loot: rarity-coloured diamond that bobs, magnets toward the player
## and is collected on contact. Drawn with _draw (no sprite needed).

const INK := Color("14110f")

var item: Dictionary = {}
var arena: Node = null
var color := Color("e8e8e8")
var _t := 0.0
var _picked := false


func setup(p_item: Dictionary, p_arena: Node) -> void:
	item = p_item
	arena = p_arena
	color = Game.rarity_color(str(item.get("rarity", "common")))
	_t = randf() * TAU


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()
	if _picked or arena == null or arena.player == null:
		return
	var p: Node2D = arena.player
	if not p.alive:
		return
	var to: Vector2 = p.global_position - global_position
	var d := to.length()
	var radius: float = arena.pickup_radius()
	if d < radius:
		global_position += to.normalized() * maxf(150.0, 480.0 - d) * delta
	if d < 30.0:
		_picked = true
		arena.collect_pickup(self)
		queue_free()


func _draw() -> void:
	var c := Vector2(0, sin(_t * 3.0) * 3.0 - 2.0)
	var s := 13.0
	var pts := PackedVector2Array([c + Vector2(0, -s), c + Vector2(s, 0), c + Vector2(0, s), c + Vector2(-s, 0)])
	draw_circle(Vector2(0, 12), 8.0, Color(0, 0, 0, 0.25))
	draw_colored_polygon(pts, color)
	var outline := PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]])
	draw_polyline(outline, INK, 5.0, true)
	draw_line(c + Vector2(-5, -2), c + Vector2(-1, -7), Color(1, 1, 1, 0.85), 2.5)
	draw_circle(c + Vector2(1, 1), 2.2, Color(0, 0, 0, 0.35))
