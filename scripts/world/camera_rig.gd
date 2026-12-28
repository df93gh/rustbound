extends Camera2D
## Follows a target with smoothing and applies Event-driven screen shake.

var target: Node2D = null

var _shake := 0.0
var _shake_time := 0.0
var _shake_total := 0.001
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	position_smoothing_enabled = true
	position_smoothing_speed = 7.0
	ignore_rotation = true
	_rng.randomize()
	Events.screen_shake_requested.connect(_on_shake)


func _on_shake(strength: float, duration: float) -> void:
	var remaining := _shake * (_shake_time / _shake_total)
	if strength >= remaining:
		_shake = strength
		_shake_time = duration
		_shake_total = maxf(duration, 0.001)


func _process(delta: float) -> void:
	if target != null and is_instance_valid(target):
		global_position = target.global_position
	if _shake_time > 0.0:
		_shake_time -= delta
		var k := clampf(_shake_time / _shake_total, 0.0, 1.0)
		offset = Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0)) * _shake * k
	else:
		offset = Vector2.ZERO
