extends Control
## In-run HUD, drawn with _draw (ink-outlined text, bars, wave banner).
## Polls the player for hp/ammo/dash; listens to wave + kill events for text.

const INK := Color("14110f")
const BONE := Color("e8dcc0")
const SAND := Color("c9a66b")
const RUST := Color("b4462c")
const BLOOD := Color("c8323c")
const CYAN := Color("3fd0d4")
const GOLD := Color("ffd35a")

const FONT_DISPLAY := preload("res://assets/fonts/NotoSans-Black.ttf")
const FONT_UI := preload("res://assets/fonts/NotoSans-Bold.ttf")

const WEAPON_NAME := "KESTREL SIDEARM"

var player: Node = null

var _hp := 100.0
var _max_hp := 100.0
var _ammo := 12
var _mag := 12
var _reloading := false
var _reload_ratio := 0.0
var _dash_ratio := 1.0
var _wave := 1
var _kills := 0
var _banner := ""
var _banner_t := 0.0
var _banner_col := BONE


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Events.wave_started.connect(_on_wave_started)
	Events.wave_cleared.connect(_on_wave_cleared)
	Events.enemy_killed.connect(_on_enemy_killed)


func _on_wave_started(n: int) -> void:
	_wave = n
	_show_banner("WAVE %d" % n, BONE, 1.6)


func _on_wave_cleared(_n: int) -> void:
	_show_banner("AREA CLEAR", GOLD, 1.8)


func _on_enemy_killed(_e: Node, _by_player: bool) -> void:
	_kills += 1
	queue_redraw()


func _show_banner(text: String, col: Color, t: float) -> void:
	_banner = text
	_banner_col = col
	_banner_t = t
	queue_redraw()


func _process(delta: float) -> void:
	if _banner_t > 0.0:
		_banner_t -= delta
		if _banner_t <= 0.0:
			_banner = ""
		queue_redraw()
	if player == null or not is_instance_valid(player):
		return
	var p_hp: float = player.hp
	var p_ammo: int = player.ammo
	var p_rel: bool = player.is_reloading()
	var p_rr: float = player.reload_ratio()
	var p_dr: float = player.dash_ratio()
	if (not is_equal_approx(p_hp, _hp) or p_ammo != _ammo or p_rel != _reloading
			or absf(p_rr - _reload_ratio) > 0.01 or absf(p_dr - _dash_ratio) > 0.02):
		_hp = p_hp
		_ammo = p_ammo
		_reloading = p_rel
		_reload_ratio = p_rr
		_dash_ratio = p_dr
		queue_redraw()


func _draw() -> void:
	# ---- scrim panels: keep HUD text readable over bright floor and walls
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, 0), Vector2(474, 0), Vector2(448, 176), Vector2(0, 176)]), Color(INK, 0.58))
	draw_line(Vector2(448, 176), Vector2(474, 0), Color(BONE, 0.22), 3.0)
	draw_colored_polygon(PackedVector2Array([
		Vector2(size.x - 330, 0), Vector2(size.x, 0), Vector2(size.x, 118), Vector2(size.x - 302, 118)]), Color(INK, 0.58))
	draw_line(Vector2(size.x - 302, 118), Vector2(size.x - 330, 0), Color(BONE, 0.22), 3.0)

	# ---- left block: hp, weapon, ammo, dash
	var bar := Rect2(28, 28, 264, 28)
	draw_rect(bar.grow(4), INK)
	draw_rect(bar, Color("2a221c"))
	var frac := clampf(_hp / maxf(_max_hp, 1.0), 0.0, 1.0)
	if frac > 0.0:
		var col := BONE if frac > 0.35 else BLOOD
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)), col)
		draw_rect(Rect2(bar.position + Vector2(0, bar.size.y * 0.6), Vector2(bar.size.x * frac, bar.size.y * 0.4)), col.darkened(0.16))
	_text(FONT_DISPLAY, Vector2(bar.end.x + 14, bar.position.y + 24), str(roundi(_hp)), 24, BONE, 5)

	_text(FONT_UI, Vector2(28, 88), WEAPON_NAME, 15, SAND, 4)
	if _reloading:
		_text(FONT_UI, Vector2(28, 116), "RELOADING", 22, CYAN, 5)
		draw_rect(Rect2(28, 124, 132, 9).grow(2), INK)
		draw_rect(Rect2(28, 124, 132 * _reload_ratio, 9), CYAN)
	else:
		_text(FONT_DISPLAY, Vector2(28, 118), "%d / %d" % [_ammo, _mag], 26, BONE, 5)

	_text(FONT_UI, Vector2(28, 152), "DASH", 13, SAND, 4)
	draw_rect(Rect2(78, 141, 96, 9).grow(2), INK)
	draw_rect(Rect2(78, 141, 96 * clampf(_dash_ratio, 0.0, 1.0), 9), CYAN if _dash_ratio >= 0.999 else RUST)

	# ---- right block: wave + kills (right edge clear of the pause button)
	_text_right(FONT_DISPLAY, size.x - 112, 52, "WAVE %d" % _wave, 30, BONE, 6)
	_text_right(FONT_UI, size.x - 112, 82, "KILLS %d" % _kills, 18, SAND, 4)

	# ---- banner
	if _banner != "":
		_text_center(FONT_DISPLAY, size.x * 0.5, size.y * 0.30, _banner, 64, _banner_col, 12)


func _text(font: Font, pos: Vector2, text: String, fsize: int, col: Color, outline: int = 5) -> void:
	if outline > 0:
		draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, outline, INK)
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col)


func _text_right(font: Font, right_x: float, base_y: float, text: String, fsize: int, col: Color, outline: int = 5) -> void:
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	_text(font, Vector2(right_x - tw, base_y), text, fsize, col, outline)


func _text_center(font: Font, cx: float, base_y: float, text: String, fsize: int, col: Color, outline: int = 8) -> void:
	draw_string_outline(font, Vector2(0, base_y), text, HORIZONTAL_ALIGNMENT_CENTER, cx * 2.0, fsize, outline, INK)
	draw_string(font, Vector2(0, base_y), text, HORIZONTAL_ALIGNMENT_CENTER, cx * 2.0, fsize, col)
