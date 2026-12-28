extends Control
## In-run HUD, drawn with _draw: hp + xp, weapon/ammo/dash, wave/kills/scrap,
## boss bar, banner and loot toast. Polls the player + Game state each frame.

const INK := Color("14110f")
const BONE := Color("e8dcc0")
const SAND := Color("c9a66b")
const RUST := Color("b4462c")
const BLOOD := Color("c8323c")
const CYAN := Color("3fd0d4")
const GOLD := Color("ffd35a")

const FONT_DISPLAY := preload("res://assets/fonts/NotoSans-Black.ttf")
const FONT_UI := preload("res://assets/fonts/NotoSans-Bold.ttf")

var player: Node = null
var arena: Node = null

var _hp := 100.0
var _max_hp := 100.0
var _ammo := 12
var _mag := 12
var _reloading := false
var _reload_ratio := 0.0
var _dash_ratio := 1.0
var _wave := 1
var _kills := 0
var _level := 1
var _xp := 0
var _xp_next := 60
var _scrap := 0
var _wname := ""
var _wrar := Color("e8e8e8")
var _welem := ""
var _welem_col := BONE
var _banner := ""
var _banner_t := 0.0
var _banner_col := BONE
var _toast := ""
var _toast_col := BONE
var _toast_t := 0.0
var _potions := 0
var _prompt := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Events.wave_started.connect(_on_wave_started)
	Events.wave_cleared.connect(_on_wave_cleared)
	Events.enemy_killed.connect(_on_enemy_killed)
	Events.level_up.connect(_on_level_up)
	Events.scrap_changed.connect(_on_scrap_changed)
	Events.loot_collected.connect(_on_loot_collected)
	Events.notice.connect(_on_notice)
	Events.potion_used.connect(_on_potion_used)


func _on_wave_started(n: int) -> void:
	_wave = n
	_show_banner("WAVE %d" % n, BONE, 1.6)


func _on_wave_cleared(_n: int) -> void:
	_show_banner("AREA CLEAR", GOLD, 1.8)


func _on_enemy_killed(_e: Node, _by_player: bool) -> void:
	_kills += 1
	queue_redraw()


func _on_level_up(level: int) -> void:
	if level <= 0:
		return
	_show_banner("LEVEL %d  +1 SP" % level, GOLD, 2.0)
	Audio.play("wave_clear", -10.0, 1.3)


func _on_scrap_changed(total: int) -> void:
	_scrap = total
	queue_redraw()


func _on_loot_collected(item: Dictionary, result: String) -> void:
	var nm := str(item.get("name", "?"))
	match result:
		"equipped":
			_toast = "EQUIPPED  %s" % nm
		"pack":
			_toast = "PACKED  %s" % nm
		_:
			_toast = "PACK FULL  -  SOLD  %s  +%d" % [nm, Game.sell_price(item)]
	_toast_col = Game.rarity_color(str(item.get("rarity", "common")))
	_toast_t = 2.4
	queue_redraw()


## Overlay opened over the game: drop banner + toast so text does not bleed through.
func clear_banner() -> void:
	_banner = ""
	_banner_t = 0.0
	_toast = ""
	_toast_t = 0.0
	queue_redraw()


func show_banner(text: String, col: Color, t: float) -> void:
	_show_banner(text, col, t)


func _on_notice(text: String) -> void:
	_show_banner(text, SAND, 2.4)


func _on_potion_used(count_left: int) -> void:
	_potions = count_left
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
	if _toast_t > 0.0:
		_toast_t -= delta
		if _toast_t <= 0.0:
			_toast = ""
		queue_redraw()

	# Game state (cheap, always refresh)
	var st := Game.state
	_level = int(st.get("level", 1))
	_xp = int(st.get("xp", 0))
	_scrap = int(st.get("scrap", 0))
	var xn := Game.xp_to_next(_level)
	if xn != _xp_next:
		_xp_next = xn
		queue_redraw()

	if player == null or not is_instance_valid(player):
		return
	var p_hp: float = player.hp
	var p_ammo: int = player.ammo
	var p_mag: int = player.mag
	var p_rel: bool = player.is_reloading()
	var p_rr: float = player.reload_ratio()
	var p_dr: float = player.dash_ratio()
	var p_potions: int = Game.potions()
	var p_prompt: String = str(player.interact_prompt)
	if p_potions != _potions or p_prompt != _prompt:
		_potions = p_potions
		_prompt = p_prompt
		queue_redraw()
	var w: Dictionary = player.weapon
	var wn := str(w.get("name", ""))
	var wc := Game.rarity_color(str(w.get("rarity", "common")))
	var we := str(w.get("element", "kinetic"))
	if p_hp != _hp or p_ammo != _ammo or p_mag != _mag or p_rel != _reloading \
			or absf(p_rr - _reload_ratio) > 0.01 or absf(p_dr - _dash_ratio) > 0.02 \
			or wn != _wname or wc != _wrar or we != _welem:
		_hp = p_hp
		_ammo = p_ammo
		_mag = p_mag
		_reloading = p_rel
		_reload_ratio = p_rr
		_dash_ratio = p_dr
		_wname = wn
		_wrar = wc
		_welem = we
		_welem_col = Game.element_color(we)
		queue_redraw()


func _draw() -> void:
	# ---- compact scrim panels: small footprint, light enough to see the fight
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, 0), Vector2(290, 0), Vector2(276, 96), Vector2(0, 96)]), Color(INK, 0.44))
	draw_line(Vector2(276, 96), Vector2(290, 0), Color(BONE, 0.18), 2.0)
	draw_colored_polygon(PackedVector2Array([
		Vector2(size.x - 248, 0), Vector2(size.x, 0), Vector2(size.x, 90), Vector2(size.x - 234, 90)]), Color(INK, 0.44))
	draw_line(Vector2(size.x - 234, 90), Vector2(size.x - 248, 0), Color(BONE, 0.18), 2.0)

	# ---- hp bar + number
	var bar := Rect2(14, 14, 164, 15)
	draw_rect(bar.grow(3), INK)
	draw_rect(bar, Color("2a221c"))
	var frac := clampf(_hp / maxf(_max_hp, 1.0), 0.0, 1.0)
	if frac > 0.0:
		var col := BONE if frac > 0.35 else BLOOD
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)), col)
		draw_rect(Rect2(bar.position + Vector2(0, bar.size.y * 0.6), Vector2(bar.size.x * frac, bar.size.y * 0.4)), col.darkened(0.16))
	_text(FONT_DISPLAY, Vector2(bar.end.x + 12, 28), str(roundi(_hp)), 18, BONE, 4)

	# xp bar under hp
	draw_rect(Rect2(14, 34, 164, 5).grow(2), INK)
	draw_rect(Rect2(14, 34, 164, 5), Color("2a221c"))
	var xf := clampf(float(_xp) / float(maxi(_xp_next, 1)), 0.0, 1.0)
	if xf > 0.0:
		draw_rect(Rect2(14, 34, 164.0 * xf, 5), GOLD)
	_text(FONT_UI, Vector2(bar.end.x + 12, 47), "LV %d" % _level, 11, SAND, 3)
	_text(FONT_UI, Vector2(bar.end.x + 12, 63), "MED x%d" % _potions, 11, BONE if _potions > 0 else Color(SAND, 0.5), 3)

	# ---- weapon: name in rarity colour + element tag
	_text(FONT_UI, Vector2(14, 58), _wname, 13, _wrar, 3)
	if _welem != "kinetic":
		var nw := FONT_UI.get_string_size(_wname, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		_text(FONT_UI, Vector2(14 + nw + 8, 58), Game.element_name(_welem).to_upper(), 9, _welem_col, 3)

	if _reloading:
		_text(FONT_UI, Vector2(14, 80), "RELOADING", 13, CYAN, 4)
		draw_rect(Rect2(14, 86, 84, 5).grow(2), INK)
		draw_rect(Rect2(14, 86, 84 * _reload_ratio, 5), CYAN)
	else:
		_text(FONT_DISPLAY, Vector2(14, 82), "%d / %d" % [_ammo, _mag], 17, BONE, 4)

	_text(FONT_UI, Vector2(92, 82), "DASH", 9, SAND, 3)
	draw_rect(Rect2(126, 74, 46, 6).grow(2), INK)
	draw_rect(Rect2(126, 74, 46 * clampf(_dash_ratio, 0.0, 1.0), 6), CYAN if _dash_ratio >= 0.999 else RUST)

	# ---- right block: wave/kills (or town header), scrap
	var rx := size.x - 100.0
	if arena != null and is_instance_valid(arena) and arena.is_town:
		_text_right(FONT_DISPLAY, rx, 33, "CINDERCLIFF", 18, BONE, 5)
		_text_right(FONT_UI, rx, 52, "ZONES %d / %d" % [int(Game.state.get("zones_cleared", 0)), Game.zones_total()], 12, SAND, 3)
	else:
		_text_right(FONT_DISPLAY, rx, 33, "WAVE %d" % _wave, 20, BONE, 5)
		_text_right(FONT_UI, rx, 52, "KILLS %d" % _kills, 12, SAND, 3)
	_text_right(FONT_UI, rx, 70, "SCRAP %d" % _scrap, 12, GOLD, 3)

	# ---- boss bar
	if arena != null and is_instance_valid(arena) and arena.boss != null and is_instance_valid(arena.boss):
		var b: Node = arena.boss
		var bw := 380.0
		var bx := size.x * 0.5 - bw * 0.5
		var br := Rect2(bx, 12, bw, 17)
		draw_rect(br.grow(3), INK)
		draw_rect(br, Color("2a221c"))
		var bf := clampf(float(b.hp) / maxf(float(b.max_hp), 1.0), 0.0, 1.0)
		if bf > 0.0:
			draw_rect(Rect2(br.position, Vector2(bw * bf, br.size.y)), BLOOD)
			draw_rect(Rect2(br.position + Vector2(0, br.size.y * 0.6), Vector2(bw * bf, br.size.y * 0.4)), BLOOD.darkened(0.25))
		_text_center(FONT_DISPLAY, size.x * 0.5, 27, str(b.stats.get("name", "BOSS")), 14, BONE, 5)

	# ---- loot toast (above the bottom buttons)
	if _toast != "":
		var tw := FONT_UI.get_string_size(_toast, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var tr := Rect2(size.x * 0.5 - tw * 0.5 - 12, size.y - 152, tw + 24, 26)
		draw_rect(tr, Color(INK, 0.74))
		draw_rect(tr, _toast_col, false, 2.0)
		_text(FONT_UI, Vector2(tr.position.x + 12, tr.position.y + 18), _toast, 14, _toast_col, 0)

	# ---- interact prompt (near an NPC)
	if _prompt != "":
		var label := "TRADE" if _prompt == "vendor" else "MEDIC"
		_text_center(FONT_UI, size.x * 0.5, size.y - 170, "E  -  %s" % label, 16, GOLD, 5)

	# ---- banner (shrinks + wraps long radio lines)
	if _banner != "":
		var lines := _wrap_banner(_banner, 44)
		var fsize := 54
		if _banner.length() > 20:
			fsize = 34 if _banner.length() <= 64 else 26
		var by := size.y * 0.26
		for i in lines.size():
			_text_center(FONT_DISPLAY, size.x * 0.5, by + float(i) * (float(fsize) + 6.0), lines[i], fsize, _banner_col, 9)


func _wrap_banner(text: String, max_chars: int) -> Array:
	var words := text.split(" ", false)
	var lines: Array = []
	var cur := ""
	for wd in words:
		var candidate := wd if cur == "" else cur + " " + wd
		if candidate.length() > max_chars and cur != "":
			lines.append(cur)
			cur = wd
		else:
			cur = candidate
	if cur != "":
		lines.append(cur)
	if lines.size() > 2:
		lines = [lines[0], " ".join(lines.slice(1))]
	return lines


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
