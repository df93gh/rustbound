class_name WeaponGen
extends RefCounted
## Procedural weapon generator: type x maker x rarity x modifiers.
## Items are plain Dictionaries so they round-trip through JSON saves.
## Stats are final numbers (already including maker + mods + level scaling).

static var _next_uid := 1


## Tables are fetched through the root "Game" node instead of the `Game`
## autoload identifier: Game.new_state() calls WeaponGen, so referencing the
## autoload by name here is a compile-time cycle ("Identifier not found: Game").
static func _t(name: String) -> Variant:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	var node := tree.root.get_node_or_null("Game")
	if node == null:
		return null
	return node.table(name)


static func dps(s: Dictionary) -> float:
	return float(s.get("damage", 0.0)) * float(s.get("pellets", 1)) * float(s.get("rps", 1.0))


static func roll_rarity(rng: RandomNumberGenerator, luck: float = 1.0) -> String:
	var tab: Variant = _t("rarities")
	if tab == null:
		return "common"
	var order: Array = tab.get("order", ["common"])
	var weights: Array[float] = []
	var total := 0.0
	for i in order.size():
		var w := float(tab["tiers"][order[i]].get("weight", 1.0))
		if i > 0:
			w *= luck
		weights.append(w)
		total += w
	var r := rng.randf() * total
	for i in order.size():
		r -= weights[i]
		if r <= 0.0:
			return str(order[i])
	return str(order[0])


static func generate(rng: RandomNumberGenerator, level: int, luck: float = 1.0,
		rarity_override: String = "", type_override: String = "", maker_override: String = "") -> Dictionary:
	var tab: Dictionary = _t("weapons")
	var rar: Dictionary = _t("rarities")
	var types: Dictionary = tab["types"]
	var makers: Dictionary = tab["makers"]

	# --- type (launcher is the rare one)
	var type_id := type_override
	if type_id == "":
		if rng.randf() < 0.12:
			type_id = "launcher"
		else:
			var light: Array = ["pistol", "smg", "shotgun", "rifle"]
			type_id = light[rng.randi_range(0, light.size() - 1)]
	var type_def: Dictionary = types[type_id]

	var maker_id := maker_override
	if maker_id == "":
		var mk: Array = makers.keys()
		maker_id = str(mk[rng.randi_range(0, mk.size() - 1)])
	var maker: Dictionary = makers[maker_id]

	var rarity := rarity_override
	if rarity == "":
		rarity = roll_rarity(rng, luck)
	var tier: Dictionary = rar["tiers"][rarity]
	var rar_index: int = rar["order"].find(rarity)

	# --- base stats
	var lvl_mult := 1.0 + 0.06 * float(level - 1)
	var s := {
		"damage": float(type_def["damage"]) * float(maker.get("damage", 1.0)) * lvl_mult,
		"rps": float(type_def["rps"]) * float(maker.get("rps", 1.0)),
		"mag": maxi(1, int(round(float(type_def["mag"]) * float(maker.get("mag", 1.0))))),
		"reload": float(type_def["reload"]) * float(maker.get("reload", 1.0)),
		"spread": float(type_def["spread"]) * float(maker.get("spread", 1.0)),
		"pellets": int(type_def.get("pellets", 1)),
		"speed": float(type_def.get("speed", 950.0)),
		"life": float(type_def.get("life", 0.9)),
		"crit": 0.05,
		"splash": float(type_def.get("splash", 0.0)) + float(maker.get("splash", 0.0)),
	}

	# --- element (makers with element=true always roll one; others by rarity)
	var element := "kinetic"
	var element_defs: Dictionary = tab.get("elements", {})
	var el_chance := 1.0 if maker.get("element", false) else clampf(0.05 * float(tier.get("value_mult", 1.0)), 0.0, 0.8)
	if rng.randf() < el_chance and element_defs.size() > 1:
		var els: Array = element_defs.keys()
		els.erase("kinetic")
		element = str(els[rng.randi_range(0, els.size() - 1)])

	# --- modifiers
	var pool: Array = tab.get("mods", [])
	var mod_range: Array = tier.get("mods", [0, 0])
	var count := rng.randi_range(int(mod_range[0]), int(mod_range[1]))
	var labels: Array = []
	var used := {}
	for _i in count:
		for _attempt in 10:
			var m: Dictionary = pool[rng.randi_range(0, pool.size() - 1)]
			if used.has(m["id"]) or int(m.get("min_rarity", 0)) > rar_index:
				continue
			used[m["id"]] = true
			if m.has("mult"):
				s[m["stat"]] = float(s.get(m["stat"], 1.0)) * float(m["mult"])
			else:
				s[m["stat"]] = float(s.get(m["stat"], 0.0)) + float(m["add"])
			labels.append(str(m["label"]))
			break

	# --- clamp / ints
	s["mag"] = maxi(1, int(round(float(s["mag"]))))
	s["rps"] = clampf(float(s["rps"]), 0.6, 20.0)
	s["spread"] = maxf(0.0, float(s["spread"]))
	s["pellets"] = maxi(1, int(round(float(s["pellets"]))))

	# --- identity
	var names: Array = tab.get("names", ["Gun"])
	var flavors: Array = tab.get("flavors", [""])
	var display_name := str(maker.get("prefix", "")) + str(names[rng.randi_range(0, names.size() - 1)])
	var value := int(round(float(type_def.get("value", 30))
		* float(tier.get("value_mult", 1.0))
		* (0.8 + 0.08 * float(level))
		* float(maker.get("value", 1.0))))

	var item := {
		"uid": _next_uid,
		"name": display_name,
		"flavor": str(flavors[rng.randi_range(0, flavors.size() - 1)]),
		"type": type_id,
		"type_name": str(type_def.get("name", type_id)),
		"maker": maker_id,
		"maker_name": str(maker.get("name", maker_id)),
		"rarity": rarity,
		"element": element,
		"level": level,
		"stats": s,
		"mods": labels,
		"value": value,
		"dps": dps(s),
	}
	_next_uid += 1
	return item


## Fixed starter sidearm so a new profile always opens with the same gun.
static func starter() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var item := generate(rng, 1, 0.0, "common", "pistol", "kestrel")
	item["name"] = "Dogleg"
	item["mods"] = []
	return item


## One-line stat summary for cards and HUD.
static func summary(item: Dictionary) -> String:
	var s: Dictionary = item.get("stats", {})
	return "%s  %.0f DPS  mag %d  %.1f/s" % [
		str(item.get("type_name", "?")), float(item.get("dps", 0.0)), int(s.get("mag", 0)), float(s.get("rps", 0.0))]
