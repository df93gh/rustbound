extends StaticBody2D
## Solid arena block: rectangular collision + tiled rust-plate sprite + ink border.
## Call setup(rect) before add_child(); position/size come from the rect.

const WALL_TEX := preload("res://assets/art/sprites/wall_rust.png")
const INK := Color("14110f")
const BONE := Color("e8dcc0")

var block_size := Vector2(64, 64)


func setup(rect: Rect2) -> void:
	position = rect.position
	block_size = rect.size


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0

	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = block_size
	cs.shape = shape
	cs.position = block_size * 0.5
	add_child(cs)

	var spr := Sprite2D.new()
	spr.texture = WALL_TEX
	spr.centered = false
	spr.region_enabled = true
	spr.region_rect = Rect2(Vector2.ZERO, block_size)
	spr.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	add_child(spr)
	queue_redraw()


func _draw() -> void:
	# soft drop shadow below/right for a bit of height, then the chunky ink border
	draw_rect(Rect2(Vector2(6, block_size.y), Vector2(block_size.x, 16)), Color(0, 0, 0, 0.22))
	draw_rect(Rect2(Vector2(block_size.x, 6), Vector2(16, block_size.y)), Color(0, 0, 0, 0.18))
	draw_rect(Rect2(Vector2.ZERO, block_size), INK, false, 8.0)
	# top lip highlight
	draw_line(Vector2(6, 6), Vector2(block_size.x - 6, 6), Color(BONE, 0.22), 3.0)
