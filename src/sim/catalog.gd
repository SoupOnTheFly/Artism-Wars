## Rule catalog: loads the JSON rule files, validates them and converts
## every time and distance into simulation ticks and integer map units.
##
## The simulation never reads JSON or seconds directly. It only reads the
## converted values here, so balance changes stay in data/.
extends RefCounted

const RULES_DIR := "res://data/rules"
const MAPS_DIR := "res://data/maps"

var economy: Dictionary = {}
var damage: Dictionary = {}
var units: Dictionary = {}       # unit_id -> converted stats
var buildings: Dictionary = {}   # building_id -> converted rules
var defenses: Dictionary = {}
var ai: Dictionary = {}           # difficulty -> bot policy
var maps: Dictionary = {}        # map_id -> converted map
var errors: PackedStringArray = []
var version: String = ""         # sha256 of the raw rule files

var tps: int = 20
var units_per_tile: int = 200


static func load_default() -> RefCounted:
	var c = load("res://src/sim/catalog.gd").new()
	c.load_from(RULES_DIR, MAPS_DIR)
	return c


func is_valid() -> bool:
	return errors.is_empty()


func load_from(rules_dir: String, maps_dir: String) -> void:
	errors = []
	var raw_concat := ""
	var raw := {}
	for name in ["economy", "damage", "units", "buildings", "defenses", "ai"]:
		var path := "%s/%s.json" % [rules_dir, name]
		var text := FileAccess.get_file_as_string(path)
		if text.is_empty():
			errors.append("Missing or empty rule file: %s" % path)
			continue
		raw_concat += name + "\n" + text + "\n"
		var parsed = JSON.parse_string(text)
		if typeof(parsed) != TYPE_DICTIONARY:
			errors.append("Rule file is not a JSON object: %s" % path)
			continue
		raw[name] = parsed
	var map_files := DirAccess.get_files_at(maps_dir)
	map_files.sort()
	for f in map_files:
		if not f.ends_with(".json"):
			continue
		var text := FileAccess.get_file_as_string("%s/%s" % [maps_dir, f])
		raw_concat += f + "\n" + text + "\n"
		var parsed = JSON.parse_string(text)
		if typeof(parsed) != TYPE_DICTIONARY:
			errors.append("Map file is not a JSON object: %s" % f)
			continue
		raw["map:" + f] = parsed
	version = raw_concat.sha256_text().substr(0, 16)
	if not errors.is_empty():
		return
	_convert_economy(raw["economy"])
	_convert_damage(raw["damage"])
	_convert_units(raw["units"])
	_convert_buildings(raw["buildings"])
	defenses = raw["defenses"]
	_validate_defenses()
	ai = raw["ai"]
	for level in ai.keys():
		_ms_to_ticks(ai[level].get("review_ms", 0), "AI %s review_ms" % level)
		if not buildings.has(str(ai[level].get("opening", ""))):
			errors.append("AI %s opens with unknown building" % level)
	for key in raw.keys():
		if str(key).begins_with("map:"):
			_convert_map(raw[key])


# --- conversion helpers -------------------------------------------------

func _ms_to_ticks(ms, what: String) -> int:
	var ms_i := int(ms)
	if ms_i <= 0:
		errors.append("%s must be a positive interval (got %s ms)" % [what, ms])
		return 1
	if (ms_i * tps) % 1000 != 0:
		errors.append("%s (%d ms) is not a whole number of ticks" % [what, ms_i])
	return int(ms_i * tps / 1000)


func _convert_economy(e: Dictionary) -> void:
	economy = e.duplicate(true)
	tps = int(e.get("ticks_per_second", 20))
	units_per_tile = int(e.get("units_per_tile", 200))
	if tps <= 0 or units_per_tile <= 0:
		errors.append("ticks_per_second and units_per_tile must be positive")
		tps = max(tps, 1)
		units_per_tile = max(units_per_tile, 1)
	economy["start_coins"] = int(e.get("start_coins", 0))
	economy["income_coins"] = int(e.get("income_coins", 0))
	economy["income_every_ticks"] = _ms_to_ticks(e.get("income_every_ms", 0), "income_every_ms")
	economy["combat_slots_per_seat"] = int(e.get("combat_slots_per_seat", 48))
	var steps := int(e.get("builder_steps_per_second", 0))
	if steps <= 0 or tps % steps != 0:
		errors.append("builder_steps_per_second must divide ticks_per_second")
		steps = max(steps, 1)
	economy["ticks_per_builder_step"] = int(tps / steps)
	var yard: Dictionary = e.get("yard", {})
	economy["yard_columns"] = int(yard.get("columns", 3))
	economy["yard_rows"] = int(yard.get("rows", 2))
	economy["lead_builder_start_plot"] = int(yard.get("lead_builder_start_plot", 1))


func _ratio(v, what: String) -> Array:
	if typeof(v) == TYPE_STRING and v == "unit":
		return ["unit"]
	if typeof(v) != TYPE_ARRAY or v.size() != 2 or int(v[1]) <= 0 or int(v[0]) < 0:
		errors.append("Bad multiplier for %s: %s" % [what, v])
		return [1, 1]
	return [int(v[0]), int(v[1])]


func _convert_damage(d: Dictionary) -> void:
	damage = {"attack_types": d.get("attack_types", []), "armor_classes": d.get("armor_classes", []), "multipliers": {}}
	damage["minimum_damage_on_hit"] = int(d.get("minimum_damage_on_hit", 1))
	var mults: Dictionary = d.get("multipliers", {})
	for atk in damage["attack_types"]:
		if not mults.has(atk):
			errors.append("No multipliers for attack type %s" % atk)
			continue
		damage["multipliers"][atk] = {}
		for armor in damage["armor_classes"]:
			if not mults[atk].has(armor):
				errors.append("No multiplier for %s vs %s" % [atk, armor])
				continue
			damage["multipliers"][atk][armor] = _ratio(mults[atk][armor], "%s vs %s" % [atk, armor])


func _convert_units(u: Dictionary) -> void:
	units = {}
	var ids := u.keys()
	ids.sort()
	for id in ids:
		var s: Dictionary = u[id]
		var speed_tps := int(s.get("speed_tiles_per_second", 3))
		if (speed_tps * units_per_tile) % tps != 0:
			errors.append("Unit %s speed does not divide into whole units per tick" % id)
		var conv := {
			"id": id,
			"family": str(s.get("family", "")),
			"tier": int(s.get("tier", 1)),
			"hp": int(s.get("hp", 0)),
			"hit": int(s.get("hit", 0)),
			"gap_ticks": _ms_to_ticks(s.get("gap_ms", 0), "Unit %s gap_ms" % id),
			"reach_units": int(s.get("reach_tiles", 1)) * units_per_tile,
			"attack": str(s.get("attack", "")),
			"armor": str(s.get("armor", "")),
			"padding": int(s.get("padding", 0)),
			"speed_units_per_tick": int(speed_tps * units_per_tile / tps),
			"targeting": str(s.get("targeting", "troops_first")),
		}
		if conv["hp"] <= 0 or conv["hit"] <= 0 or conv["speed_units_per_tick"] <= 0:
			errors.append("Unit %s needs positive hp, hit and speed" % id)
		if not damage["attack_types"].has(conv["attack"]):
			errors.append("Unit %s has unknown attack type %s" % [id, conv["attack"]])
		if not damage["armor_classes"].has(conv["armor"]):
			errors.append("Unit %s has unknown armor class %s" % [id, conv["armor"]])
		units[id] = conv


func _convert_buildings(b: Dictionary) -> void:
	buildings = {}
	var ids := b.keys()
	ids.sort()
	for id in ids:
		var s: Dictionary = b[id]
		var conv := {
			"id": id,
			"family": str(s.get("family", "")),
			"class": str(s.get("class", "")),
			"builder": str(s.get("builder", "lead")),
			"build_cost": int(s.get("build_cost", 0)),
			"build_ticks": _ms_to_ticks(s.get("build_ms", 0), "Building %s build_ms" % id),
			"launch_ticks": _ms_to_ticks(s.get("launch_ms", 0), "Building %s launch_ms" % id),
			"tiers": [],
		}
		if conv["build_cost"] <= 0:
			errors.append("Building %s needs a positive price" % id)
		for t in s.get("tiers", []):
			if not units.has(str(t.get("unit", ""))):
				errors.append("Building %s tier %s makes unknown unit %s" % [id, t.get("tier"), t.get("unit")])
			conv["tiers"].append({"tier": int(t.get("tier", 1)), "unit": str(t.get("unit", ""))})
		if conv["tiers"].is_empty():
			errors.append("Building %s has no tiers" % id)
		buildings[id] = conv


func _validate_defenses() -> void:
	var sh: Dictionary = defenses.get("stronghold", {})
	if int(sh.get("hp_per_seat_count", 0)) <= 0:
		errors.append("Stronghold needs positive hp_per_seat_count")
	if not damage["armor_classes"].has(str(sh.get("armor", ""))):
		errors.append("Stronghold has unknown armor class")


func _convert_map(m: Dictionary) -> void:
	var id := str(m.get("id", ""))
	if id.is_empty():
		errors.append("Map without id")
		return
	var pts: Array = m.get("path_tiles", [])
	if pts.size() < 2:
		errors.append("Map %s path needs at least two vertices" % id)
		return
	var length_units := 0
	for i in range(1, pts.size()):
		var a: Array = pts[i - 1]
		var b: Array = pts[i]
		var dx := absi(int(b[0]) - int(a[0]))
		var dy := absi(int(b[1]) - int(a[1]))
		if dx != 0 and dy != 0:
			# Stage 1 routes are axis-aligned or 45-degree; keep integer lengths.
			if dx != dy:
				errors.append("Map %s segment %d is not axis-aligned" % [id, i])
		length_units += maxi(dx, dy) * units_per_tile
	if length_units <= 0:
		errors.append("Map %s path has zero length" % id)
	maps[id] = {
		"id": id,
		"path_tiles": pts,
		"length_units": length_units,
		"rally_behind_units": int(m.get("rally_behind_stronghold_tiles", 6)) * units_per_tile,
		"court": m.get("court", {}),
	}


# --- rule queries used by the simulation --------------------------------

## Damage for one successful hit, per GDD section 13.
func hit_damage(attacker: Dictionary, target_armor: String, target_padding: int, siege_multiplier: int = 1) -> int:
	var ratio: Array = damage["multipliers"][attacker["attack"]][target_armor]
	var raw: int
	if ratio[0] is String:
		raw = int(attacker["hit"]) * siege_multiplier
	else:
		raw = int(int(attacker["hit"]) * int(ratio[0]) / int(ratio[1]))
	var dealt := raw - target_padding
	return maxi(dealt, int(damage["minimum_damage_on_hit"]))
