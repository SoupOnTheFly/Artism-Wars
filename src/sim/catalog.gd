## Rule catalog: loads the JSON rule files, validates them and converts
## every time and distance into simulation ticks and integer map units.
##
## The simulation never reads JSON or seconds directly. It only reads the
## converted values here, so balance changes stay in data/.
extends RefCounted

const RULES_DIR := "res://data/rules"
const MAPS_DIR := "res://data/maps"
## One JSON file per unlockable family (Mike, Dec 21) in this folder of the
## rules directory; see `_merge_families`.
const FAMILIES_SUBDIR := "families"
const Tally := preload("res://src/sim/tally.gd")
const FamilyCopies := preload("res://src/sim/family_copies.gd")

var economy: Dictionary = {}
var damage: Dictionary = {}
var units: Dictionary = {}       # unit_id -> converted stats
var buildings: Dictionary = {}   # building_id -> converted rules
var rank_up: Dictionary = {}     # per-rank gains for troops born above their unit's tier
## The jobs a family's four paintings do (Mike, Dec 23), in the order menus
## list them and bots paint them.
const ROLES := ["tank", "support", "dps", "siege"]
const HERO_SIDES := ["melee", "ranged"]
var families: Array = []         # family ids, sorted
## Family -> its kind; the player-made families have none. Kind -> the kinds it
## beats: hits on those do matchup_bonus percent more.
var matchups: Dictionary = {}
var matchup_kinds: Dictionary = {}
var matchup_bonus := 0
var _matchup_of: Dictionary = {}  # creature -> [its kind as a bit, those it beats as bits]
## Family -> its tag ("undead"), and the same by creature. Tag -> the tags it
## beats, with the same bonus.
var tags: Dictionary = {}
var tag_beats: Dictionary = {}
var _tag_of: Dictionary = {}
## Element -> the tag it is strong against; family -> the element of all its
## attacks and spells, for the few that have one. Spells do element_bonus more.
var elements: Dictionary = {}
var family_elements: Dictionary = {}
var element_bonus := 0
var _element_of: Dictionary = {}
## Element or material tag -> those it beats; family -> its material tags, such
## as rubber (a unit's own ones are its "tags"); unit -> everything it is made of.
var materials: Dictionary = {}
var family_materials: Dictionary = {}
var _made_of: Dictionary = {}
## Family -> each different entry of _matchup_of among its creatures and how many
## have it, and [family, family] -> family_edge, once asked for.
var _looks: Dictionary = {}
var _edges: Dictionary = {}
## Kinds, tags, elements and materials in the order of their bits.
var _marks: Array = []
var signatures: Dictionary = {}  # family -> its signature ability ids, one per printed tier
var achievements: Dictionary = {} # "stats", "achievements" and the "mastery" levels
var progression: Dictionary = {} # starters, loadout size, Paint prices and rewards
var defenses: Dictionary = {}
var lobby: Dictionary = {}       # presets for the match setup screen
var assaults: Dictionary = {}     # workshop HP, heroes
var waves: Dictionary = {}        # boss waves (waves.gd)
var ai: Dictionary = {}           # difficulty -> bot policy
var monsters: Dictionary = {}     # neutral monsters, a match option
var abilities: Dictionary = {}    # troop ability id -> converted rule
## Below this share of its health a troop counts as badly hurt.
var ability_low_pct := 50
var ability_miss_cap_pct := 75
## What an army of too many dodging troops loses ("dodge_crowd" in
## abilities.json): {free, share_pct, least_pct}.
var dodge_crowd := {"free": 0, "share_pct": 100, "least_pct": 0}
var ability_recheck_ticks: int = 1  # idle active abilities look for a use this often
var terrain: Dictionary = {}     # ridge geometry shared by every map (GDD 10)
var maps: Dictionary = {}        # map_id -> converted map
## Stat points of player-made families: {"max", "lines": building id ->
## {"total", "stats": {stat -> {"base", "step_pct"}}}}.
var points: Dictionary = {"max": 0, "lines": {}}
## Spells a player-made painting can pick from: building id -> {"default",
## "choices": {spell -> [ability id of each creature of the line]}}.
var spells: Dictionary = {}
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
	for name in ["economy", "damage", "units", "buildings", "defenses", "terrain", "assaults", "abilities", "ai", "lobby", "waves", "monsters"]:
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
	var family_dir := "%s/%s" % [rules_dir, FAMILIES_SUBDIR]
	var family_files: Array = []
	if DirAccess.dir_exists_absolute(family_dir):
		family_files = Array(DirAccess.get_files_at(family_dir))
	family_files.sort()
	var family_raw := {}
	for f in family_files:
		if not str(f).ends_with(".json"):
			continue
		var text := FileAccess.get_file_as_string("%s/%s" % [family_dir, f])
		raw_concat += str(f) + "\n" + text + "\n"
		var parsed = JSON.parse_string(text)
		if typeof(parsed) != TYPE_DICTIONARY:
			errors.append("Family file is not a JSON object: %s" % f)
			continue
		family_raw[str(f).trim_suffix(".json")] = parsed
	var prog_text := FileAccess.get_file_as_string("%s/progression.json" % rules_dir)
	if prog_text != "":
		raw_concat += "progression\n" + prog_text + "\n"
		var prog = JSON.parse_string(prog_text)
		if typeof(prog) == TYPE_DICTIONARY:
			raw["progression"] = prog
		else:
			errors.append("Rule file is not a JSON object: progression.json")
	# Not part of the version: achievements never change a match.
	var ach_text := FileAccess.get_file_as_string("%s/achievements.json" % rules_dir)
	var ach = JSON.parse_string(ach_text) if ach_text != "" else {}
	if typeof(ach) == TYPE_DICTIONARY:
		_convert_achievements(ach)
	else:
		errors.append("Rule file is not a JSON object: achievements.json")
	version = raw_concat.sha256_text().substr(0, 16)
	if not errors.is_empty():
		return
	FamilyCopies.expand(family_raw)
	_merge_families(raw, family_raw)
	_convert_economy(raw["economy"])
	_convert_damage(raw["damage"])
	_convert_units(raw["units"])
	_convert_buildings(raw["buildings"])
	_convert_progression(raw.get("progression", {}), family_raw)
	_convert_assaults(raw["assaults"])
	_index_matchups()
	_convert_abilities(raw["abilities"])
	_convert_points(family_raw)
	_convert_spells(family_raw)
	_convert_hero_spells(family_raw)
	defenses = raw["defenses"]
	_validate_defenses()
	_validate_tower_reach()
	_validate_melee_toughness()
	_validate_families()
	_validate_points()
	_convert_terrain(raw["terrain"])
	ai = raw["ai"]
	ai.erase("_comment")
	ai.erase("_drafts_answers")
	for level in ai.keys():
		_ms_to_ticks(ai[level].get("review_ms", 0), "AI %s review_ms" % level)
		if int(ai[level].get("max_workshops", 0)) < 1:
			errors.append("AI %s needs max_workshops of at least 1" % level)
	for key in raw.keys():
		if str(key).begins_with("map:"):
			_convert_map(raw[key])
	_convert_waves(raw["waves"])
	_convert_lobby(raw["lobby"])
	_convert_monsters(raw["monsters"])


## Neutral monsters (Mike, Dec 27): stats in the form hit_damage() reads.
func _convert_monsters(m: Dictionary) -> void:
	monsters = {
		"first_ticks": _ms_to_ticks(m.get("first_ms", 0), "monsters first_ms"),
		"again_ticks": _ms_to_ticks(m.get("again_ms", 0), "monsters again_ms"),
		"warn_ticks": _ms_to_ticks(m.get("warn_ms", 0), "monsters warn_ms"),
		"wait_pct": int(m.get("wait_pct", 0)),
		"growth_hp_pct": int(m.get("growth_hp_pct", 0)),
		"growth_hit_pct": int(m.get("growth_hit_pct", 0)),
		"growth_max": int(m.get("growth_max", 0)),
		"notice_units": _tiles_to_units(m.get("notice_tiles", 0), "monsters notice_tiles"),
		"armor": str(m.get("armor", "")),
		"xp": int(m.get("xp", 0)),
		"kinds": [],
	}
	if int(monsters["wait_pct"]) < 1 or int(monsters["wait_pct"]) > 100:
		errors.append("monsters wait_pct must be from 1 to 100")
	if not damage["armor_classes"].has(monsters["armor"]):
		errors.append("Monsters wear unknown armor %s" % monsters["armor"])
	for k in m.get("kinds", []):
		var id := str(k.get("id", ""))
		var kind := {"id": id, "attack": str(k.get("attack", ""))}
		for key in ["hp_per_n", "hit", "padding", "extra_targets"]:
			kind[key] = int(k.get(key, 0))
		kind["gap_ticks"] = _ms_to_ticks(k.get("gap_ms", 0), "monster %s gap_ms" % id)
		kind["reach_units"] = _tiles_to_units(k.get("reach_tiles", 0), "monster %s reach_tiles" % id)
		kind["splash_units"] = _tiles_to_units(k.get("splash_tiles", 0), "monster %s splash_tiles" % id)
		var r: Dictionary = k.get("reward", {})
		var reward := {}
		for key in ["coins_per_n", "might_pct", "swift_pct", "mend_pm"]:
			if int(r.get(key, 0)) > 0:
				reward[key] = int(r[key])
		if reward.is_empty():
			errors.append("Monster %s needs a reward" % id)
		if not reward.has("coins_per_n"):
			reward["ticks"] = _ms_to_ticks(r.get("ms", 0), "monster %s reward ms" % id)
		kind["reward"] = reward
		if int(kind["hp_per_n"]) <= 0 or int(kind["hit"]) <= 0 or int(kind["reach_units"]) <= 0:
			errors.append("Monster %s needs positive hp_per_n, hit and reach_tiles" % id)
		if not damage["attack_types"].has(kind["attack"]):
			errors.append("Monster %s has unknown attack %s" % [id, kind["attack"]])
		monsters["kinds"].append(kind)
	if monsters["kinds"].is_empty():
		errors.append("monsters.json needs at least one kind")


## True when family a has an answer to families like b and b has none to a: over
## all their creatures it is ahead by at least half of the pairs.
func family_beats(a: String, b: String) -> bool:
	return family_lead(a, b) >= 50


## How far family a is ahead of b, in percent of all pairs of their creatures:
## 100 when each of a's hits each of b's harder and none the other way round,
## less when single creatures differ (a machine of rubber), below 0 when b leads.
func family_lead(a: String, b: String) -> int:
	return family_edge(a, b) - family_edge(b, a)


## In how many percent of the pairs a creature of a hits one of b harder. From
## the same numbers as the fights, so that a hint is never wrong. A Support that
## helps every friend against b's tag counts for all of them.
func family_edge(a: String, b: String) -> int:
	var key := [a, b]
	if not _edges.has(key):
		var mine: Dictionary = _looks.get(a, {})
		var theirs: Dictionary = _looks.get(b, {})
		var pairs := 0
		var better := 0
		for x in mine:
			for y in theirs:
				var n: int = mine[x] * theirs[y]
				pairs += n
				better += n if _hits_harder(x, y) or (tags.has(b) and smites(a) == tags[b]) else 0
		_edges[key] = better * 100 / pairs if pairs > 0 else 0
	return _edges[key]


## Creatures of `mine` against those of `foes` (lists of families), counted by
## what they are: [{mark, units, targets}], the most telling first. `units` of
## mine hit a kind, tag or material harder; `targets` of theirs are that and do
## take more from it, so a rubber machine is no target for lightning.
func counter_counts(mine: Array, foes: Array) -> Array:
	var ours := _count_looks(mine)
	var theirs := _count_looks(foes)
	var out: Array = []
	for k in _marks.size():
		var able: Array = ours.keys().filter(func(x): return x[1] & (1 << k) != 0)
		if able.is_empty():
			continue
		var row := {"mark": _marks[k], "units": 0, "targets": 0}
		for x in able:
			row["units"] += ours[x]
		for y in theirs:
			if y[0] & (1 << k) != 0 and able.any(func(x): return _hits_harder(x, y)):
				row["targets"] += theirs[y]
		out.append(row)
	out.sort_custom(func(a, b):
		var x: int = a["units"] * maxi(a["targets"], 1)
		var y: int = b["units"] * maxi(b["targets"], 1)
		return x > y if x != y else _marks.find(a["mark"]) < _marks.find(b["mark"]))
	return out


## How many creatures of `foes` at least half of the family's hit harder, and how
## many of them hit at least half of the family's harder.
func countered_and_countering(family: String, foes: Array) -> Array:
	var ours := _count_looks([family])
	var theirs := _count_looks(foes)
	var half := crew_size([family])
	var out := [0, 0]
	for y in theirs:
		var hits := 0
		var falls := 0
		for x in ours:
			hits += ours[x] if _hits_harder(x, y) else 0
			falls += ours[x] if _hits_harder(y, x) else 0
		out[0] += theirs[y] if hits * 2 >= half else 0
		out[1] += theirs[y] if falls * 2 >= half else 0
	return out


## All creatures of these families, heroes included.
func crew_size(fams: Array) -> int:
	return _count_looks(fams).values().reduce(func(a, n): return a + n, 0)


func _count_looks(fams: Array) -> Dictionary:
	var out := {}
	for f in fams:
		for look in _looks.get(f, {}):
			out[look] = int(out.get(look, 0)) + int(_looks[f][look])
	return out


## Its element and its material tags.
func family_made_of(family: String) -> Array:
	return ([family_elements[family]] if family_elements.has(family) else []) + family_materials.get(family, [])


## The elements and materials a family is strong against.
func prey_materials(family: String) -> Array:
	var out: Array = []
	for m in family_made_of(family):
		for x in materials.get(m, []):
			if not out.has(x):
				out.append(x)
	return out


func _beats_material(mine: Array, theirs: Array) -> bool:
	return mine.any(func(m): return materials.get(m, []).any(func(x): return theirs.has(x)))


## The elements that do nothing extra to something made of `stuff`.
func spared_from(stuff: Array) -> Array:
	return elements.keys().filter(func(e): return _beats_material(stuff, [e]))


## What a troop or hero is made of: its family's element and materials, and its own.
func made_of(unit_id: String) -> Array:
	return _made_of.get(unit_id, [])


## Its material tags alone, such as rubber.
func material_tags(unit_id: String) -> Array:
	return made_of(unit_id).filter(func(m): return not elements.has(m))


## The tags a family is strong against.
func prey_tags(family: String) -> Array:
	var out: Array = tag_beats.get(tags.get(family, ""), []).duplicate()
	for more in [elements.get(family_elements.get(family, ""), ""), smites(family)]:
		if more != "" and not out.has(more):
			out.append(more)
	return out


## The tag a family's Support helps against, or "".
func smites(family: String) -> String:
	if not signatures.has(family):
		return ""
	var stat := str(abilities[signatures[family][0]].get("stat", ""))
	return stat.trim_prefix("smite_") if stat.begins_with("smite_") else ""


## The tag of a troop or hero, or "".
func tag_of(unit_id: String) -> String:
	return _tag_of.get(unit_id, "")


## How much more an ability of `caster` does to `target` because of its element:
## its own one if it names any, else that of the caster's family.
func element_pct(ability: Dictionary, caster: String, target: String) -> int:
	var element: String = ability.get("element", _element_of.get(caster, ""))
	if element == "" or _beats_material(made_of(target), [element]):
		return 0   # rubber and ground take nothing extra from lightning
	var hurts: bool = elements[element] != "" and tag_of(target) == elements[element]
	return element_bonus if hurts or _beats_material([element], made_of(target)) else 0


## How much harder a creature hits another because of their families, in percent.
func matchup_pct(attacker: String, target: String) -> int:
	if not _matchup_of.has(attacker) or not _matchup_of.has(target):
		return 0
	return matchup_bonus if _hits_harder(_matchup_of[attacker], _matchup_of[target]) else 0


## By its kind, its tag, its element or its material. Rubber and ground take
## nothing extra from lightning, whatever its reason.
func _hits_harder(mine: Array, theirs: Array) -> bool:
	return mine[1] & theirs[0] != 0 and mine[2] & theirs[1] == 0


func _index_matchups() -> void:
	_matchup_of = {}
	_tag_of = {}
	_element_of = {}
	_made_of = {}
	_looks = {}
	_edges = {}
	var kinds := matchup_kinds.keys()
	var marks := tag_beats.keys()
	var stuff := elements.keys() + materials.keys().filter(func(m): return not elements.has(m))
	_marks = kinds + marks + stuff
	var ids: Array = assaults["heroes"]["roster"].keys()
	for bid in buildings:
		ids.append_array(buildings[bid]["tier_of"].keys())
	for id in ids:
		var f := family_of(id)
		if tags.has(f):
			_tag_of[id] = tags[f]
		if family_elements.has(f):
			_element_of[id] = family_elements[f]
		var made := family_made_of(f)
		for m in units[id].get("tags", []):
			if not made.has(m):
				made.append(m)
		if not made.is_empty():
			_made_of[id] = made
		if matchup_kinds.has(matchups.get(f, "")):
			var beats := 0
			for k in matchup_kinds[matchups[f]]:
				beats |= 1 << kinds.find(k)
			# Tags use the bits after the kinds, elements and materials those after.
			var first := kinds.size() + marks.size()
			var own := 1 << kinds.find(matchups[f])
			if tags.has(f):
				own |= 1 << (kinds.size() + marks.find(tags[f]))
			for m in made:
				own |= 1 << (first + stuff.find(m))
				for x in materials.get(m, []):
					beats |= 1 << (first + stuff.find(x))
			for tag in tag_beats.get(tags.get(f, ""), []):
				beats |= 1 << (kinds.size() + marks.find(tag))
			var element: String = family_elements.get(f, "")
			var tag_bit := 1 << (kinds.size() + marks.find(elements[element])) if elements.get(element, "") != "" else 0
			var element_bit := 1 << (first + stuff.find(element)) if element != "" else 0
			# What it is, what it beats, and its element.
			_matchup_of[id] = [own, beats | tag_bit, element_bit]
			if not _looks.has(f):
				_looks[f] = {}
			_looks[f][_matchup_of[id]] = int(_looks[f].get(_matchup_of[id], 0)) + 1


## Fold every family file into the shared rule tables, so the rest of the
## catalog treats all families alike. A file holds "units",
## "workshops", "abilities" (definitions plus a unit -> ability list) and "heroes" (one melee, one ranged).
func _merge_families(raw: Dictionary, family_raw: Dictionary) -> void:
	for fam in family_raw:
		var f: Dictionary = family_raw[fam]
		if raw["buildings"].get("families", []).has(fam):
			errors.append("Family %s already exists" % fam)
		else:
			raw["buildings"]["families"].append(fam)
		if f.has("tower"):
			_merge_new(raw["defenses"]["ridge_towers"]["series"], {fam: f["tower"]}, "tower", fam)
		if f.has("signature"):
			_merge_new(raw["buildings"]["signatures"], {fam: f["signature"]}, "signature", fam)
		if f.has("matchup"):
			_merge_new(raw["buildings"]["matchups"], {fam: f["matchup"]}, "matchup", fam)
		if f.has("tag"):
			_merge_new(raw["buildings"]["tags"], {fam: f["tag"]}, "tag", fam)
		if f.has("element"):
			_merge_new(raw["buildings"]["family_elements"], {fam: f["element"]}, "element", fam)
		if f.has("materials"):
			_merge_new(raw["buildings"]["family_materials"], {fam: f["materials"]}, "materials", fam)
		_merge_new(raw["buildings"]["workshops"], f.get("workshops", {}), "workshop", fam)
		_merge_new(raw["units"], f.get("units", {}), "unit", fam)
		_merge_new(raw["abilities"]["abilities"], f.get("abilities", {}).get("abilities", {}), "ability", fam)
		_merge_new(raw["abilities"]["units"], f.get("abilities", {}).get("units", {}), "ability holder", fam)
		_merge_new(raw["assaults"]["heroes"]["roster"], {fam: f.get("heroes", {})}, "hero pair", fam)


func _merge_new(into: Dictionary, from: Dictionary, what: String, fam: String) -> void:
	for k in from:
		if into.has(k):
			errors.append("Family %s: %s %s already exists" % [fam, what, k])
		else:
			into[k] = from[k]


## Family unlocks (Mike, Dec 21): every player owns the starters, brings
## `loadout_size` families to a battle and buys more with Paint.
func _convert_progression(p: Dictionary, family_raw: Dictionary) -> void:
	var starters: Array = []
	for f in p.get("starters", families):
		starters.append(str(f))
	var paint: Dictionary = p.get("paint", {})
	progression = {
		"starters": starters,
		"loadout_size": int(p.get("loadout_size", maxi(starters.size(), 1))),
		"all_free": bool(p.get("all_free", false)),
		"prices": {},
		"player_made": [],
		"skins": {},   # kind of skin -> {skin: price in Paint, 0 for the free ones}
		"paint": {},
		"performance": {"score": {}},
		"tutorial_paint": maxi(int(p.get("tutorial_paint", 0)), 0),
	}
	for key in ["finish", "per_minute", "max_minutes", "win_bonus", "draw_bonus", "min_seconds", "full_after_seconds", "per_wave", "waves_bonus"]:
		progression["paint"][key] = int(paint.get(key, 0))
		if int(progression["paint"][key]) < 0:
			errors.append("Paint %s must not be negative" % key)
	var perf: Dictionary = p.get("performance", {})
	for key in ["mvp_pct", "good_pct"]:
		progression["performance"][key] = int(perf.get(key, 0))
	for key in Tally.KEYS:
		progression["performance"]["score"][key] = int(perf.get("score", {}).get(key, 0))
	if (progression["performance"]["score"].values() + [progression["performance"]["mvp_pct"], progression["performance"]["good_pct"]]).any(func(v): return v < 0):
		errors.append("Performance numbers must not be negative")
	var gallery: Dictionary = p.get("gallery", {})
	progression["gallery"] = {"vote_seconds": int(gallery.get("vote_seconds", 30)), "most_drawings": int(gallery.get("most_drawings", 8))}
	if progression["gallery"].values().any(func(v): return v <= 0):
		errors.append("Gallery numbers must be positive")
	# Mike, Dec 23: every family costs the same.
	var price := int(p.get("family_price", 0))
	if price <= 0 and not family_raw.is_empty():
		errors.append("family_price must be positive")
	for kind in p.get("skins", {}):
		var skins: Dictionary = p["skins"][kind]
		var prices := {}
		for id in skins.get("free", []):
			prices[str(id)] = 0
		for id in skins.get("for_sale", []):
			prices[str(id)] = int(skins.get("price", 0))
			if int(skins.get("price", 0)) <= 0:
				errors.append("The price of %s skins must be positive" % kind)
		if bool(skins.get("one_per_family", false)):
			for f in family_raw:
				if bool(family_raw[f].get("player_made", false)):
					continue
				if prices.has(f):
					errors.append("The %s skin %s has the id of a family" % [kind, f])
				prices[f] = int(skins.get("price", 0))
		progression["skins"][kind] = prices
		if default_skin(kind) == "":
			errors.append("One of the %s skins must be free" % kind)
	for f in starters:
		if not families.has(f):
			errors.append("Unknown starter family %s" % f)
	for f in families:
		if starters.has(f):
			continue
		if bool(family_raw.get(f, {}).get("player_made", false)):
			progression["player_made"].append(f)
		else:
			progression["prices"][f] = price
	# In the order the player gets them, "custom2" before "custom10".
	progression["player_made"].sort_custom(func(a, b): return str(a).naturalnocasecmp_to(b) < 0)
	if starters.size() + mini(progression["player_made"].size(), 1) < int(progression["loadout_size"]):
		errors.append("The starter families and the player's own must fill one loadout")


## Achievements and mastery levels (Mike, Dec 27).
func _convert_achievements(d: Dictionary) -> void:
	achievements = {"stats": d.get("stats", {}), "achievements": [], "mastery": []}
	for stat in achievements["stats"]:
		if not achievements["stats"][stat] in ["sum", "best"]:
			errors.append("Statistic %s must be sum or best" % stat)
	var ids := {}
	for a in d.get("achievements", []):
		var one := {"id": str(a.get("id", "")), "stat": str(a.get("stat", "")), "goal": int(a.get("goal", 0)), "paint": int(a.get("paint", 0))}
		if one["id"] == "" or ids.has(one["id"]):
			errors.append("Achievement ids must be given and differ: '%s'" % one["id"])
		ids[one["id"]] = true
		if not achievements["stats"].has(one["stat"]) or one["goal"] <= 0 or one["paint"] < 0:
			errors.append("Achievement %s needs a known stat, a positive goal and no negative Paint" % one["id"])
		achievements["achievements"].append(one)
	var last := 0
	for l in d.get("mastery", {}).get("levels", []):
		achievements["mastery"].append({"points": int(l.get("points", 0)), "reward": str(l.get("reward", ""))})
		if int(l.get("points", 0)) <= last:
			errors.append("Every mastery level needs more points than the one before")
		last = int(l.get("points", 0))


## The mastery level that so many points reach, 0 before the first.
func mastery_level(points: int) -> int:
	return achievements["mastery"].filter(func(l): return points >= l["points"]).size()


## Which mastery a family counts for: its own, and one for all of a player's
## own families, which come and go.
func mastery_family(family: String) -> String:
	return str(progression["player_made"][0]) if progression["player_made"].has(family) else family


## The mastery levels a player says they have, cut down to what exists.
func clean_mastery(said: Dictionary) -> Dictionary:
	var out := {}
	for f in families:
		var n = said.get(f)
		if (n is int or n is float) and int(n) > 0:
			out[f] = mini(int(n), achievements["mastery"].size())
	return out


## The family of a troop or hero, "" for a creature of none.
func family_of(unit_id: String) -> String:
	if assaults["heroes"]["roster"].has(unit_id):
		return str(assaults["heroes"]["roster"][unit_id]["family"])
	for bid in buildings:
		if buildings[bid]["tier_of"].has(unit_id):
			return str(buildings[bid]["families"][0])
	return ""


## The skins of a kind ("map"): id -> price, 0 for the free ones.
func skins(kind: String) -> Dictionary:
	return progression["skins"].get(kind, {})


## What everyone has without choosing: the first free one.
func default_skin(kind: String) -> String:
	for id in skins(kind):
		if skins(kind)[id] == 0:
			return id
	return ""


## The painting of a family that does this job.
func painting_of(family: String, role: String) -> String:
	for bid in buildings:
		if buildings[bid]["role"] == role and buildings[bid]["families"] == [family]:
			return bid
	return ""


## What is left of a troop's own dodging, `own` percent, when `dodging` of its
## seat's `troops` troop paintings make dodging troops. It falls evenly from
## all of it at share_pct to least_pct when every painting makes them.
func crowd_dodge(own: int, dodging: int, troops: int) -> int:
	var from: int = dodge_crowd["share_pct"]
	var least: int = dodge_crowd["least_pct"]
	if own <= least or troops <= 0 or dodging <= int(dodge_crowd["free"]) or dodging * 100 <= from * troops:
		return own
	return own - (own - least) * (dodging * 100 - from * troops) / ((100 - from) * troops)


## A seat's troop paintings that make dodging troops, and all it has.
func count_dodgers(seat_id: int, producers: Array) -> Array:
	var dodging := 0
	var troops := 0
	for p in producers:
		if int(p["seat"]) == seat_id and int(buildings[p["building"]]["launch_ticks"]) > 0:
			troops += 1
			if int(units[p["unit"]]["dodge_pct"]) > 0:
				dodging += 1
	return [dodging, troops]


## A painting's creatures from tier 1 up.
func line_of(building_id: String) -> Array:
	var tier_of: Dictionary = buildings[building_id]["tier_of"]
	var line := tier_of.keys()
	line.sort_custom(func(x, y): return int(tier_of[x]) < int(tier_of[y]))
	return line


## The hero ids of these families: melee then ranged, family by family.
func heroes_of(fams: Array) -> Array:
	var out: Array = []
	for f in fams:
		for side in HERO_SIDES:
			for id in assaults["heroes"]["roster"]:
				var h: Dictionary = assaults["heroes"]["roster"][id]
				if h["family"] == f and h["side"] == side:
					out.append(id)
	return out


func hero_building() -> String:
	for bid in buildings:
		if buildings[bid]["heroes"]:
			return bid
	return ""


## Mike (Dec 23): every family is a tank, a support, a DPS and a siege
## painting, each with one creature line, plus a melee and a ranged hero.
func _validate_families() -> void:
	for f in families:
		var roles: Array = []
		for bid in buildings:
			var b: Dictionary = buildings[bid]
			if not b["families"].has(f):
				continue
			roles.append(b["role"])
			if b["families"].size() != 1:
				errors.append("Painting %s must belong to one family" % bid)
			if b["tree"].values().any(func(next): return next.size() != 1):
				errors.append("Painting %s must keep to one creature line" % bid)
			for uid in b["tier_of"]:
				if (b["role"] == "siege") != (units[uid]["attack"] == "siege"):
					errors.append("Unit %s does not fit the %s role" % [uid, b["role"]])
		for role in ROLES:
			if roles.count(role) != 1:
				errors.append("Family %s needs exactly one %s painting" % [f, role])
		if roles.size() != ROLES.size():
			errors.append("Family %s needs exactly %d paintings" % [f, ROLES.size()])
		# The signature ability is the Support's, stronger with every
		# creature. A player-made family has none of its own.
		if not progression["player_made"].has(f):
			var line := line_of(painting_of(f, "support")) if roles.has("support") else []
			if not matchups.has(f):
				errors.append("Family %s needs a matchup" % f)
			var sig: Array = signatures.get(f, [])
			if sig.is_empty() or sig.size() != line.size():
				errors.append("Family %s needs a signature ability for each creature of its Support" % f)
			for i in mini(sig.size(), line.size()):
				if not units[line[i]].get("abilities", []).has(sig[i]):
					errors.append("%s must carry its family's signature ability %s" % [line[i], sig[i]])
		if heroes_of([f]).size() != HERO_SIDES.size():
			errors.append("Family %s needs a melee and a ranged hero" % f)
	if hero_building() == "":
		errors.append("There must be a painting for heroes")


## The troops of player-made families that take drawings: one list per
## painting, {"building", "units"}, each from its first creature to its
## last. Each hero is a line of its own, with its id as "building" and its side as "hero".
## `fams` limits them to those families.
func drawn_lines(fams: Array = progression["player_made"]) -> Array:
	var out: Array = []
	for f in progression["player_made"]:
		if not fams.has(f):
			continue
		for bid in buildings:
			if buildings[bid]["families"] == [f]:
				out.append({"family": f, "building": bid, "units": line_of(bid)})
		for id in heroes_of([f]):
			out.append({"family": f, "building": id, "units": [id], "hero": assaults["heroes"]["roster"][id]["side"]})
	return out


## Every family that plays by numbers of its own: a player's second, third
## and later families follow the same rules as the first.
func distinct_families() -> Array:
	return families.filter(func(f): return progression["player_made"].find(f) <= 0)


## What a stat point can change, and the rule it changes.
const POINT_STATS := {"health": "hp", "damage": "hit", "attack_speed": "gap_ticks",
	"armor": "padding", "range": "reach_units", "spell_power": "spell_pct"}

## Saved families from before the support spells call it "healing".
const OLD_POINT_STATS := {"spell_power": "healing"}

## The number of an ability that spell power scales, by kind.
const SPELL_KEYS := {"aura": "amount", "berserk": "haste_pct", "chill": "slow_pct", "chain": "damage", "burst": "damage",
	"poison": "damage", "mark": "mark_pct", "sunder": "amount", "ward": "amount", "rescue": "amount", "snare": "duration_ticks",
	"fear": "duration_ticks", "daze": "duration_ticks", "volley": "damage", "farewell": "amount", "guardian": "hp_pct",
	"raise": "life_ticks", "bounty": "coins", "infect": "life_ticks", "fuse": "damage", "blind": "miss_pct", "sap": "weak_pct",
	"fork": "damage", "breath": "damage", "juice": "juice_pct", "transfuse": "damage", "charge": "power_pct", "brace": "guard_pct", "shrink": "shrink_pct", "cure": "amount",
	"stomp": "damage", "call": "life_ticks", "snipe": "damage", "grudge": "haste_pct", "feast": "amount", "hex": "miss_pct"}

## The numbers of a hero ability that spell power scales, by kind.
const HERO_SPELL_KEYS := {"burst": ["damage"], "storm": ["damage"], "stun": ["stun_ticks"],
	"drain": ["drain"], "rally": ["aura_pct", "haste_pct"], "heal": ["heal"],
	"taunt": ["guard_pct"], "barrier": ["amount"], "guard": ["guard_pct"], "execute": ["damage"], "summon": ["life_ticks"],
	"smash": ["damage"], "plague": ["poison"], "fear": ["fear_ticks"], "line": ["damage"], "siphon": ["damage"],
	"snare": ["snare_ticks"], "mark": ["mark_pct"], "weaken": ["weak_pct"], "volley": ["damage"],
	"chain": ["damage"], "fork": ["damage"], "tempest": ["damage"]}

## What each kind of hero ability needs besides its mana and cooldown.
const HERO_SPELL_NEEDS := {"taunt": ["reach_units", "min_targets", "taunt_ticks"], "barrier": ["radius_units", "enemy_units", "min_allies", "max_targets", "ward_ticks"],
	"guard": ["radius_units", "enemy_units", "min_allies", "guard_ticks"], "execute": ["reach_units", "below_pct", "refund"],
	"summon": ["enemy_units", "count"], "smash": ["reach_units", "structure_multiplier"],
	"plague": ["reach_units", "radius_units", "min_targets", "max_targets", "poison_ticks"], "fear": ["reach_units", "min_targets", "max_targets", "immune_ticks"],
	"line": ["reach_units", "width_units", "min_targets", "max_targets"], "siphon": ["reach_units", "min_targets", "max_targets", "heal_pct"],
	"snare": ["reach_units", "radius_units", "min_targets", "max_targets", "damage"], "mark": ["reach_units", "radius_units", "min_targets", "max_targets", "mark_ticks"],
	"weaken": ["reach_units", "min_targets", "max_targets", "weak_ticks"], "volley": ["reach_units", "min_targets", "max_targets"],
	"chain": ["reach_units", "min_targets", "jumps", "jump_units"], "fork": ["reach_units", "min_targets", "max_targets", "radius_units"],
	"tempest": ["reach_units", "radius_units", "min_targets", "max_targets", "blast_units", "every_ticks", "tempest_ticks"]}


## Stat points (Mike, Dec 22): a player spreads points over the stats of
## each painting of their own family, at most `max` on one stat. The "base"
## spread is the family's printed stats and sets how many points there are;
## every point above or below it is worth `step_pct` percent.
func _convert_points(family_raw: Dictionary) -> void:
	points = {"max": 0, "lines": {}}
	for f in progression["player_made"]:
		var p: Dictionary = family_raw[f].get("points", {})
		points["max"] = int(p.get("max", 0))
		for bid in p.get("lines", {}):
			var line := {}
			var spent := 0
			for stat in p["lines"][bid]:
				var pair: Array = p["lines"][bid][stat]
				line[str(stat)] = {"base": int(pair[0]), "step_pct": int(pair[1])}
				spent += int(pair[0])
				if not POINT_STATS.has(str(stat)):
					errors.append("Points of %s: unknown stat %s" % [bid, stat])
				if int(pair[0]) < 0 or int(pair[0]) > int(points["max"]) or int(pair[1]) <= 0 or int(pair[0]) * int(pair[1]) >= 100:
					errors.append("Points of %s: bad base or step for %s" % [bid, stat])
			if not buildings.has(bid) and not assaults["heroes"]["roster"].has(bid):
				errors.append("Points for unknown painting or hero %s" % bid)
			points["lines"][bid] = {"total": spent, "stats": line}


## Spells of the player's own paintings (Mike, Dec 23): one per painting,
## the same for all its creatures, each with its own strength. A painting
## offers its own "choices" and every family's signature ability, by family
## id. The default is what the creatures have when nothing was picked: ""
## for none. A spell may cost stat points and work at part of its strength.
func _convert_spells(family_raw: Dictionary) -> void:
	spells = {}
	for f in progression["player_made"]:
		for bid in family_raw[f].get("spells", {}):
			var src: Dictionary = family_raw[f]["spells"][bid]
			if not points["lines"].has(bid):
				errors.append("Spells for %s, which has no stat points" % bid)
				continue
			var offered: Dictionary = src.get("choices", {}).duplicate()
			for fam in signatures:
				if offered.has(fam):
					errors.append("Spell %s of %s has the name of a family" % [fam, bid])
				offered[fam] = signatures[fam]
			var line := line_of(bid)
			var choices := {}
			for spell in offered:
				var ids: Array = offered[spell]
				if ids.size() != line.size() or not ids.all(func(a): return abilities.has(str(a)) and SPELL_KEYS.has(abilities[a]["kind"])):
					errors.append("Spell %s of %s needs a known ability for every creature" % [spell, bid])
					continue
				choices[str(spell)] = ids
			var first := str(src.get("default", ""))
			var cost := int(src.get("cost", 0))
			var strength := int(src.get("strength_pct", 100))
			if first != "" and (not choices.has(first) or cost > 0):
				errors.append("Spells of %s: the default must be a choice that costs nothing" % bid)
				continue
			if cost < 0 or cost >= int(points["lines"][bid]["total"]) or strength <= 0 or strength > 100:
				errors.append("Spells of %s: bad cost or strength_pct" % bid)
			spells[bid] = {"default": first, "choices": choices, "cost": cost, "strength_pct": strength}
			for k in line.size() if first != "" else 0:
				units[line[k]]["abilities"] = [choices[first][k]]


## Spells of the player's own heroes: whole hero abilities, all of them free
## (see HERO_SPELL_KEYS). They share `spells` with the paintings' ones.
func _convert_hero_spells(family_raw: Dictionary) -> void:
	for f in progression["player_made"]:
		for id in family_raw[f].get("hero_spells", {}):
			var src: Dictionary = family_raw[f]["hero_spells"][id]
			if not points["lines"].has(id) or not assaults["heroes"]["roster"].has(id):
				errors.append("Spells for %s, which is no hero with stat points" % id)
				continue
			var choices := {}
			for spell in src.get("choices", {}):
				choices[str(spell)] = _hero_ability(src["choices"][spell], "%s, spell %s" % [id, spell])
				choices[str(spell)]["spell"] = str(spell)
			var first := str(src.get("default", ""))
			if not choices.has(first):
				errors.append("Spells of %s: unknown default" % id)
				continue
			spells[id] = {"default": first, "choices": choices, "cost": 0, "strength_pct": 100}
			assaults["heroes"]["roster"][id]["ability"] = choices[first]
	for id in assaults["heroes"]["roster"]:
		if assaults["heroes"]["roster"][id]["ability"].is_empty():
			errors.append("Hero %s has no ability" % id)


## Stat points the spell of a spread takes.
func spell_cost(building_id: String, spread: Dictionary) -> int:
	return int(spells[building_id]["cost"]) if spells.has(building_id) and str(spread.get("spell", "")) != "" else 0


## The spread with points taken from its highest stats until it is paid for.
func afford(building_id: String, spread: Dictionary) -> Dictionary:
	var out := spread.duplicate()
	while spent_points(building_id, out) > int(points["lines"][building_id]["total"]):
		var most := ""
		for stat in points["lines"][building_id]["stats"]:
			if most == "" or int(out.get(stat, 0)) >= int(out.get(most, 0)):
				most = stat
		out[most] = int(out[most]) - 1
	return out


## An ability's main number for a creature with these rules.
func spell_amount(ability_id: String, rules: Dictionary) -> int:
	var ab: Dictionary = abilities[ability_id]
	return (int(ab[SPELL_KEYS[ab["kind"]]]) * int(rules.get("spell_pct", 100)) + 50) / 100


## A painting's base spread, with its default spell as "spell" if it has any.
func base_points(building_id: String) -> Dictionary:
	var out := {}
	for stat in points["lines"].get(building_id, {}).get("stats", {}):
		out[stat] = int(points["lines"][building_id]["stats"][stat]["base"])
	if spells.has(building_id) and spells[building_id]["default"] != "":
		out["spell"] = spells[building_id]["default"]
	return out


## A hero's ability under a spread of its points: the picked spell, scaled
## by its spell power.
func pointed_ability(hero_id: String, spread: Dictionary) -> Dictionary:
	var ab: Dictionary = spells[hero_id]["choices"][spread.get("spell", spells[hero_id]["default"])].duplicate()
	var pct := int(pointed(hero_id, hero_id, spread).get("spell_pct", 100))
	for key in HERO_SPELL_KEYS[ab["kind"]]:
		ab[key] = ab[key].map(func(n): return (int(n) * pct + 50) / 100)
	return ab


## The heroes these points change: hero id -> rules (see _convert_assaults).
func pointed_heroes(wanted) -> Dictionary:
	var out := {}
	var clean := clean_points(wanted)
	for id in clean:
		if assaults["heroes"]["roster"].has(id) and spells.has(id):
			out[id] = assaults["heroes"]["roster"][id].duplicate()
			out[id]["ability"] = pointed_ability(id, clean[id])
	return out


## Points spent in a spread, on stats and on the spell.
func spent_points(building_id: String, spread: Dictionary) -> int:
	var spent := spell_cost(building_id, spread)
	for stat in points["lines"][building_id]["stats"]:
		spent += int(spread.get(stat, 0))
	return spent


## Legal stat points from whatever a player saved or sent. Only paintings
## and heroes whose points differ from the base spread are kept.
func clean_points(wanted) -> Dictionary:
	var out := {}
	if not wanted is Dictionary:
		return out
	for bid in points["lines"]:
		if not wanted.get(bid) is Dictionary:
			continue
		var spread := {}
		for stat in points["lines"][bid]["stats"]:
			var n = wanted[bid].get(stat, wanted[bid].get(OLD_POINT_STATS.get(stat, ""), 0))
			spread[stat] = clampi(int(n), 0, int(points["max"])) if n is int or n is float else 0
		if spells.has(bid):
			var spell = wanted[bid].get("spell", "")
			if not (spell is String and spells[bid]["choices"].has(spell)):
				spell = spells[bid]["default"]
			if spell != "":
				spread["spell"] = spell
		if spent_points(bid, spread) <= int(points["lines"][bid]["total"]) and spread != base_points(bid):
			out[bid] = spread
	return out


## Rules of the creatures these points change: unit id -> stats.
func pointed_units(wanted) -> Dictionary:
	var out := {}
	var clean := clean_points(wanted)
	for l in drawn_lines():
		if clean.has(l["building"]):
			for uid in l["units"]:
				out[uid] = pointed(l["building"], uid, clean[l["building"]])
	return out


## One creature's rules under a spread of its painting's points.
func pointed(building_id: String, unit_id: String, spread: Dictionary) -> Dictionary:
	var u: Dictionary = units[unit_id].duplicate()
	u["own"] = true
	for stat in points["lines"][building_id]["stats"]:
		var rule: Dictionary = points["lines"][building_id]["stats"][stat]
		var pct := 100 + (int(spread.get(stat, 0)) - int(rule["base"])) * int(rule["step_pct"])
		var key: String = POINT_STATS[stat]
		if stat == "attack_speed":
			u[key] = maxi((int(u[key]) * 100 + pct / 2) / pct, 1)
		else:
			u[key] = maxi((int(u.get(key, 100)) * pct + 50) / 100, 1)
	if spells.has(building_id) and str(spread.get("spell", "")) != "" and u["kind"] != "hero":
		var tiers: Array = spells[building_id]["choices"][spread["spell"]]
		u["abilities"] = [tiers[line_of(building_id).find(unit_id)]]
		u["spell_pct"] = int(u.get("spell_pct", 100)) * int(spells[building_id]["strength_pct"]) / 100
	return u


## Even the most lopsided creature keeps Mike's rules: melee outlasts
## ranged, siege and ranged heroes reach farthest and towers reach farther
## still.
func _validate_points() -> void:
	var made := {}
	for l in drawn_lines(progression["player_made"].slice(0, 1)):   # the others have the same numbers
		for uid in l["units"] if points["lines"].has(l["building"]) else []:
			for spell in spells.get(l["building"], {}).get("choices", {}) if not l.has("hero") else []:
				var full: Dictionary = pointed(l["building"], uid, {"spell_power": points["max"], "spell": spell})
				var aid: String = full["abilities"][0]
				var cap := int(SPELL_CAPS.get(abilities[aid].get("stat", abilities[aid]["kind"]), 0))
				if cap > 0 and spell_amount(aid, full) > cap:
					errors.append("Spell %s goes past %d%% at full spell power" % [spell, cap])
			for n in [0, points["max"]]:
				var spread := {}
				for stat in points["lines"][l["building"]]["stats"]:
					spread[stat] = n
				made["%s at %d points" % [uid, n]] = pointed(l["building"], uid, spread)
	var plain := units
	units = plain.duplicate()
	units.merge(made)
	_validate_melee_toughness()
	_validate_tower_reach()
	units = plain


## A playable loadout from whatever was asked for: known families, each
## once, in the order given, topped up with starters and then the player's
## own family.
func clean_loadout(wanted: Array) -> Array:
	var out: Array = []
	for f in wanted + progression["starters"] + progression["player_made"]:
		if families.has(str(f)) and not out.has(str(f)) and out.size() < int(progression["loadout_size"]):
			out.append(str(f))
	return out


## Paint earned by a finished match, win or lose: a base for finishing,
## some by the minute up to a cap, and a bonus for the result ("win",
## "draw" or "loss"). Boss waves pay for each wave beaten, and a smaller
## bonus for beating them all. A short match pays its share of that.
func paint_reward(ticks: int, outcome: String, waves: int = -1) -> int:
	var p: Dictionary = progression["paint"]
	var seconds := ticks / tps
	if seconds < int(p["min_seconds"]):
		return 0
	var played := mini(seconds, int(p["max_minutes"]) * 60)
	var full := int(p["finish"]) + int(p["per_minute"]) * played / 60 + int(p.get(outcome + "_bonus", 0))
	if waves >= 0:
		full += int(p["per_wave"]) * waves + (int(p["waves_bonus"]) - int(p["win_bonus"]) if outcome == "win" else 0)
	var full_after := int(p["full_after_seconds"])
	return full if seconds >= full_after else full * seconds / full_after


## Extra Paint for playing well, on top of a match's `base` Paint: a percent
## of it by grade ("mvp", "good" or "", see tally.gd).
func performance_bonus(base: int, grade: String) -> int:
	return base * int(progression["performance"].get(grade + "_pct", 0)) / 100


## Boss waves (waves.json): times become ticks and tiles units.
func _convert_waves(w: Dictionary) -> void:
	waves = w.duplicate(true)
	for key in ["first", "every", "rest", "boss_rest"]:
		waves[key + "_ticks"] = _ms_to_ticks(w.get(key + "_ms", 0), "Waves %s_ms" % key)
	for key in ["leash", "near", "post_side", "post_row", "post_slack", "post_grass"]:
		waves[key + "_units"] = _tiles_to_units(w.get(key + "_tiles", 0), "Waves %s_tiles" % key)
	var sides: Dictionary = waves.get_or_add("sides", {})
	sides["after_ticks"] = _ms_to_ticks(sides.get("after_ms", 0), "Waves sides after_ms")
	sides["past_leash_units"] = _tiles_to_units(sides.get("past_leash_tiles", 0), "Waves sides past_leash_tiles")
	if int(sides.get("pct", -1)) < 0 or int(sides["pct"]) > 90 or int(sides["past_leash_units"]) < 0 or int(sides.get("columns", 0)) < 1 or int(sides.get("rows", 0)) < 1:
		errors.append("Waves sides need a pct of 0 to 90, columns, rows and a place past the leash")
	var heat: Dictionary = w.get("heat", {})
	if int(heat.get("step_pct", -1)) < 0 or int(heat.get("max_pct", -1)) < 0 or int(heat.get("hp_pct", -1)) < 0 or int(heat.get("max_pct", 0)) > 200 or int(heat.get("low_pct", 0)) >= int(heat.get("full_pct", 0)):
		errors.append("Waves heat needs step_pct, hp_pct, a max_pct of 200 at most and a low_pct below full_pct")
	waves["counts"] = w.get("counts", []).map(func(c): return int(c))
	waves["default_count"] = int(w.get("default_count", 0))
	var troops: Dictionary = w.get("troops", {})
	waves["spawn_ticks"] = maxi(tps / maxi(int(troops.get("per_second", 1)), 1), 1)
	if int(troops.get("first", 0)) < 1 or int(troops.get("tier_every", 0)) < 1 or int(troops.get("max_alive", 0)) < 1 or int(w.get("troops_per_player", 0)) < 1:
		errors.append("Waves need troops, a tier_every and a max_alive of at least 1")
	if not w.get("kinds", {}).has("mixed") or w["kinds"].size() < 2:
		errors.append("Waves need the kind mixed and at least one more")
	for id in w.get("kinds", {}):
		var k: Dictionary = w["kinds"][id]
		if k.get("mix", []).is_empty() or not k["mix"].all(func(r): return ROLES.has(r)):
			errors.append("The mix of the wave kind %s lists painting roles" % id)
		if int(k.get("troops_pct", 0)) < 1 or int(k.get("hp_pct", 0)) < 1 or int(k.get("tiers", -1)) < 0:
			errors.append("The wave kind %s needs troops_pct, hp_pct and tiers" % id)
	if int(w.get("boss", {}).get("every", 0)) < 1 or int(w.get("boss", {}).get("hp", 0)) < 1 or int(w.get("boss", {}).get("pair_pct", 0)) < 1:
		errors.append("Bosses need health and a number of waves between them")
	if int(waves["near_units"]) <= units.values().reduce(func(most, u): return maxi(most, int(u["reach_units"])), 0):
		errors.append("Waves near_tiles must be more than any creature reaches")
	for key in ["troops_pct", "hp_pct", "boss_pct"]:
		if int(w.get("teams", {}).get(key, -1)) < 0:
			errors.append("Waves teams needs a %s of 0 or more" % key)
	if 2 * int(waves["post_slack_units"]) >= mini(int(waves["post_side_units"]), int(waves["post_row_units"])):
		errors.append("Waves post_slack_tiles must be under half the gaps, or waiting troops swap places")
	if int(w.get("back_pct", 0)) < 1 or int(w.get("back_pct", 0)) > int(w.get("hold_pct", 0)):
		errors.append("Waves back_pct must be behind hold_pct")
	if int(w.get("hold_pct", 0)) < 1 or int(w.get("hold_pct", 0)) > 50:
		errors.append("Waves hold_pct must keep the defenders on their half")
	if not waves["counts"].has(waves["default_count"]) or not w.get("levels", {}).has(w.get("default_level", "")):
		errors.append("Unknown default wave count or level")
	for id in w.get("levels", {}):
		for key in ["troops_pct", "hp_pct", "hit_pct", "boss_pct"]:
			if int(w["levels"][id].get(key, 0)) < 1:
				errors.append("Wave level %s needs a positive %s" % [id, key])


## Lobby presets (GDD 2): each team lists "you", "human" or a difficulty.
func _convert_lobby(l: Dictionary) -> void:
	lobby = {"default_preset": str(l.get("default_preset", "")), "presets": []}
	var per_team := int(economy["seats_per_team"])
	var ids: Array = []
	for p in l.get("presets", []):
		var id := str(p.get("id", ""))
		var teams: Array = p.get("teams", [])
		if teams.size() != 2:
			errors.append("Preset %s needs two teams" % id)
			continue
		for team in teams:
			if team.size() < 1 or team.size() > per_team:
				errors.append("Preset %s: each team needs 1 to %d seats" % [id, per_team])
			for who in team:
				if not ["you", "human"].has(str(who)) and not ai.has(str(who)):
					errors.append("Preset %s: unknown seat %s" % [id, who])
		if not maps.has(str(p.get("map", ""))):
			errors.append("Preset %s: unknown map" % id)
		ids.append(id)
		lobby["presets"].append({"id": id, "map": str(p.get("map", "straight")),
			"time_limit_minutes": int(p.get("time_limit_minutes", 0)), "teams": teams.duplicate(true)})
	if not ids.has(lobby["default_preset"]):
		errors.append("Unknown default preset")
	var t: Dictionary = l.get("tutorial", {})
	lobby["tutorial"] = {"map": str(t.get("map", "")), "bot": str(t.get("bot", "")), "families": t.get("families", []), "pace": {}}
	if not maps.has(lobby["tutorial"]["map"]) or not ai.has(lobby["tutorial"]["bot"]) or not lobby["tutorial"]["families"].all(func(f): return families.has(f)):
		errors.append("The tutorial needs a map, a bot level and families that exist")
	for key in match_pace(0):
		lobby["tutorial"]["pace"][key] = int(t.get("pace", {}).get(key, 0))
		if lobby["tutorial"]["pace"][key] < 1:
			errors.append("The tutorial's pace needs a positive %s" % key)
	lobby["draft"] = {}
	for key in ["turn_ms", "min_turn_ms", "all_turns_ms", "bot_ms", "end_ms"]:
		lobby["draft"][key] = int(l.get("draft", {}).get(key, 0))
		if lobby["draft"][key] <= 0:
			errors.append("Draft needs %s" % key)
	var ready_made: int = families.filter(func(f): return not progression["player_made"].has(f)).size()
	if ready_made < per_team * 2 * int(progression["loadout_size"]):
		errors.append("Too few families for a full draft")


## Towers outrange every troop, siege included (Mike's playtest; siege
## included after the Dec 21 balance lab): a tower reaches a unit's center
## farther than any of them reaches a tower's edge. Ranged
## heroes reach exactly as far as siege (Mike, Dec 26).
func _validate_tower_reach() -> void:
	var longest := 0
	var siege_min := 1 << 40
	for id in units:
		if units[id]["attack"] == "siege":
			siege_min = mini(siege_min, int(units[id]["reach_units"]))
		elif units[id]["kind"] != "hero":
			longest = maxi(longest, int(units[id]["reach_units"]))
	for id in units:
		if units[id]["kind"] == "hero" and units[id]["ranged"] and int(units[id]["reach_units"]) != siege_min:
			errors.append("Ranged hero %s must reach as far as siege" % id)
	# Mike: siege outranges every other troop (up to tower range).
	if siege_min != 1 << 40 and siege_min <= longest:
		errors.append("Siege troops must reach farther than every other troop")
	var half := int(defenses.get("tower_half_units", 0))
	var need := longest + half
	# Balance lab (Dec 21): siege measured to a tower's edge stood outside
	# the tower's reach and was never shot. Towers must reach siege too.
	if siege_min != 1 << 40:
		var siege_max := 0
		for id in units:
			if units[id]["attack"] == "siege":
				siege_max = maxi(siege_max, int(units[id]["reach_units"]))
		need = maxi(need, siege_max + half)
	var stats: Array = []
	for kind in defenses.get("fixed_conv", {}):
		stats.append([kind, defenses["fixed_conv"][kind]])
	for tier in defenses.get("ridge", {}).get("tiers", {}):
		stats.append([tier, defenses["ridge"]["tiers"][tier]])
	for pair in stats:
		if int(pair[1].get("reach_units", 0)) <= need:
			errors.append("Tower %s must reach farther than every troop (%d units)" % [pair[0], need])


## Melee troops are tougher than ranged ones at every tier (Mike's
## playtest): HP at least melee_hp_pct of the toughest ranged troop of that
## tier, and more padding than any of them. Siege troops are left out.
func _validate_melee_toughness() -> void:
	var ranged_hp := {}
	var ranged_pad := {}
	for id in units:
		var u: Dictionary = units[id]
		if u["kind"] != "regular":
			continue
		if u["ranged"] and u["attack"] != "siege":
			var tier := int(u["tier"])
			ranged_hp[tier] = maxi(int(ranged_hp.get(tier, 0)), int(u["hp"]))
			ranged_pad[tier] = maxi(int(ranged_pad.get(tier, 0)), int(u["padding"]))
	for id in units:
		var u: Dictionary = units[id]
		var tier := int(u["tier"])
		if u["kind"] != "regular" or u["ranged"] or u["attack"] == "siege" or not ranged_hp.has(tier):
			continue
		if int(u["hp"]) * 100 < int(ranged_hp[tier]) * int(damage["melee_hp_pct"]):
			errors.append("Melee unit %s needs at least %d%% of the toughest tier %d ranged HP" % [id, damage["melee_hp_pct"], tier])
		if int(u["padding"]) <= int(ranged_pad[tier]):
			errors.append("Melee unit %s needs more padding than every tier %d ranged unit" % [id, tier])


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
	economy["troops_per_team"] = int(e.get("troops_per_team", 0))
	if int(economy["troops_per_team"]) < int(e.get("seats_per_team", 4)):
		errors.append("troops_per_team needs at least one troop per seat")
	economy["seats_per_team"] = int(e.get("seats_per_team", 4))
	if int(economy["seats_per_team"]) < 1:
		errors.append("seats_per_team must be at least 1")
	economy["takeover_ticks"] = _ms_to_ticks(e.get("takeover_ms", 15000), "takeover_ms")
	var sur: Dictionary = e.get("surrender", {})
	economy["surrender"] = {
		"after": _ms_to_ticks(sur.get("after_ms", 60000), "surrender.after_ms"),
		"vote": _ms_to_ticks(sur.get("vote_ms", 30000), "surrender.vote_ms"),
		"cooldown": _ms_to_ticks(sur.get("cooldown_ms", 60000), "surrender.cooldown_ms"),
	}
	_convert_match_length(e.get("match_length", {}))
	economy["takeover_difficulty"] = str(e.get("takeover_difficulty", "moderate"))
	economy["unit_body_radius_units"] = int(e.get("unit_body_radius_units", 70))
	economy["unit_sight_units"] = int(e.get("unit_sight_tiles", 8)) * units_per_tile
	economy["unit_spot_units"] = _tiles_to_units(e.get("unit_spot_tiles", 24), "unit_spot_tiles")
	if int(economy["unit_spot_units"]) < int(economy["unit_sight_units"]):
		errors.append("unit_spot_tiles must be at least unit_sight_tiles")
	economy["steer_look_units"] = _tiles_to_units(e.get("steer_look_tiles", 0), "steer_look_tiles")
	var iw: Dictionary = e.get("idle_wander", {})
	economy["idle_wander"] = {
		"after_ticks": _ms_to_ticks(iw.get("after_ms", 2000), "idle_wander after_ms"),
		"for_ticks": _ms_to_ticks(iw.get("for_ms", 3000), "idle_wander for_ms"),
		"step_units": _tiles_to_units(iw.get("step_tiles", 6), "idle_wander step_tiles"),
	}
	economy["lane_verge_units"] = _tiles_to_units(e.get("lane_verge_tiles", 0), "lane_verge_tiles")
	if int(economy["unit_body_radius_units"]) <= 0:
		errors.append("unit_body_radius_units must be positive")
	economy["cancel_refund"] = _ratio(e.get("cancel_refund_after_arrival", [3, 4]), "cancel_refund_after_arrival")
	economy["sale_refund"] = _ratio(e.get("sale_refund", [1, 2]), "sale_refund")
	var yard: Dictionary = e.get("yard", {})
	economy["yard_columns"] = int(yard.get("columns", 3))
	economy["yard_rows"] = int(yard.get("rows", 2))
	economy["yard_front_units"] = _tiles_to_units(yard.get("front_tiles", 9), "yard front_tiles")
	economy["yard_cell_units"] = _tiles_to_units(yard.get("cell_tiles", 2.5), "yard cell_tiles")
	var bl: Dictionary = e.get("builders", {})
	var speed := _tiles_to_units(bl.get("speed_tiles_per_second", 4), "builders speed_tiles_per_second")
	if speed <= 0 or speed % tps != 0:
		errors.append("Builder speed must be a positive whole number of units per tick")
	economy["builder_units_per_tick"] = maxi(int(speed / tps), 1)
	economy["builder_hp"] = int(bl.get("hp", 300))
	economy["builder_armor"] = str(bl.get("armor", "medium"))
	economy["builder_respawn_ticks"] = _ms_to_ticks(bl.get("respawn_ms", 10000), "builders respawn_ms")
	economy["warmup_ticks"] = 0 if int(e.get("warmup_ms", 0)) == 0 else _ms_to_ticks(e.get("warmup_ms", 0), "warmup_ms")
	economy["builder_queue_max"] = int(bl.get("queue_max", 0))
	if int(economy["builder_hp"]) <= 0:
		errors.append("Builders need positive hp")
	var f: Dictionary = e.get("field", {})
	for key in ["painting_radius", "lane_clearance", "painting_gap", "structure_clearance", "build_margin"]:
		economy[key + "_units"] = _tiles_to_units(f.get(key + "_tiles", 1), "field " + key + "_tiles")
	if int(economy["painting_radius_units"]) <= 0:
		errors.append("field painting_radius_tiles must be positive")
	if 2 * int(economy["painting_radius_units"]) + int(economy["painting_gap_units"]) > int(economy["yard_cell_units"]):
		errors.append("Yard cells must fit a painting (2 x radius + gap)")


func _convert_match_length(m: Dictionary) -> void:
	var rows: Array = []
	for r in m.get("rows", []):
		var row := {}
		for key in ["minutes", "money_pct", "defense_pct", "tower_hit_pct"]:
			row[key] = int(r.get(key, 0))
			if row[key] <= 0:
				errors.append("match_length rows need a positive %s" % key)
		if not rows.is_empty() and row["minutes"] <= rows[-1]["minutes"]:
			errors.append("match_length rows must go from short to long")
		rows.append(row)
	economy["match_length"] = {
		"rows": rows,
		"push_pct": int(m.get("push_pct", 0)),
		"push_min_ticks": _ms_to_ticks(m.get("push_min_ms", 30000), "match_length push_min_ms"),
		"push_max_ticks": _ms_to_ticks(m.get("push_max_ms", 180000), "match_length push_max_ms"),
		"push_damage_pct": int(m.get("push_damage_pct", 100)),
	}


## What a match of this many minutes changes: percent of the usual money and
## of the fixed defenses' health and hits. 0 minutes (no limit) changes nothing.
func match_pace(minutes: int) -> Dictionary:
	var rows: Array = economy["match_length"]["rows"]
	if minutes <= 0 or rows.is_empty():
		return {"money_pct": 100, "defense_pct": 100, "tower_hit_pct": 100}
	var a: Dictionary = rows[0]
	var b: Dictionary = rows[-1]
	for r in rows:
		if int(r["minutes"]) <= minutes:
			a = r
	for k in range(rows.size() - 1, -1, -1):
		if int(rows[k]["minutes"]) >= minutes:
			b = rows[k]
	var out := {}
	var span := int(b["minutes"]) - int(a["minutes"])
	for key in ["money_pct", "defense_pct", "tower_hit_pct"]:
		out[key] = int(a[key]) if span <= 0 else int(a[key]) + (int(b[key]) - int(a[key])) * (minutes - int(a["minutes"])) / span
	return out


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
	damage["roll_range"] = int(d.get("roll_range", 100))
	damage["uphill_miss_below"] = int(d.get("uphill_miss_below", 0))
	if damage["roll_range"] <= 0 or damage["uphill_miss_below"] < 0 or damage["uphill_miss_below"] > damage["roll_range"]:
		errors.append("Uphill miss chance must lie within the roll range")
	damage["pursuit"] = _ratio(d.get("pursuit_multiplier", [1, 1]), "pursuit_multiplier")
	damage["siege_press"] = bool(d.get("siege_press", false))
	damage["melee_hp_pct"] = int(d.get("melee_over_ranged", {}).get("hp_pct", 100))
	var splash: Dictionary = d.get("splash", {})
	damage["splash_extra_targets"] = int(splash.get("extra_targets", 0))
	damage["splash_radius_units"] = int(splash.get("radius_tiles", 0)) * units_per_tile
	damage["splash_damage_pct"] = int(splash.get("damage_pct", 100))
	if damage["splash_damage_pct"] <= 0 or damage["splash_damage_pct"] > 100:
		errors.append("Splash damage_pct must be 1-100")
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
		units[id] = _convert_unit(id, u[id])


func _convert_unit(id: String, s: Dictionary) -> Dictionary:
	var default_speed := int(economy.get("unit_speed_tiles_per_second", 3))
	var speed_tps := int(s.get("speed_tiles_per_second", default_speed))
	if (speed_tps * units_per_tile) % tps != 0:
		errors.append("Unit %s speed does not divide into whole units per tick" % id)
	var conv := {
		"id": id,
		"tier": int(s.get("tier", 0)),
		"hp": int(s.get("hp", 0)),
		"hit": int(s.get("hit", 0)),
		"gap_ticks": _ms_to_ticks(s.get("gap_ms", 0), "Unit %s gap_ms" % id),
		"reach_units": int(s.get("reach_tiles", 1)) * units_per_tile,
		"ranged": int(s.get("reach_tiles", 1)) > 1,
		"attack": str(s.get("attack", "")),
		"armor": str(s.get("armor", "")),
		"padding": int(s.get("padding", 0)),
		"speed_units_per_tick": int(speed_tps * units_per_tile / tps),
		"targeting": str(s.get("targeting", "troops_first")),
		"splash": bool(s.get("splash", false)),
		"bypass": bool(s.get("bypass", false)),
		"pursuit": bool(s.get("pursuit", false)),
		"dodge_pct": int(s.get("dodge_pct", 0)),
		"flying": bool(s.get("flying", false)),
		"structure_multiplier": int(s.get("structure_multiplier", 1)),
		"kind": "regular",
	}
	if s.has("tags"):
		conv["tags"] = s["tags"].map(func(m): return str(m))
	if conv["hp"] <= 0 or conv["hit"] <= 0 or conv["speed_units_per_tick"] <= 0:
		errors.append("Unit %s needs positive hp, hit and speed" % id)
	if conv["dodge_pct"] < 0 or conv["dodge_pct"] > 40:
		errors.append("Unit %s dodge_pct must be 0-40" % id)
	if not damage["attack_types"].has(conv["attack"]):
		errors.append("Unit %s has unknown attack type %s" % [id, conv["attack"]])
	if not damage["armor_classes"].has(conv["armor"]):
		errors.append("Unit %s has unknown armor class %s" % [id, conv["armor"]])
	if not ["troops_first", "objective_first"].has(conv["targeting"]):
		errors.append("Unit %s has unknown targeting %s" % [id, conv["targeting"]])
	if conv["attack"] == "siege" and conv["structure_multiplier"] <= 0:
		errors.append("Siege unit %s needs a positive structure_multiplier" % id)
	if (conv["attack"] == "siege") != (conv["armor"] == "siege"):
		errors.append("Unit %s: siege troops, and only they, wear siege armor" % id)
	return conv


## Kinds a troop casts on its attack turn; the others are passive.
const ACTIVE_ABILITIES := ["chain", "berserk", "ward", "rescue", "snare", "fear", "daze", "volley", "transfuse", "charge", "brace", "shrink", "cure",
	"stomp", "call", "snipe", "hex", "fork", "breath"]
## The order is the index of each stat in simulation.gd _troop_auras.
const AURA_STATS := ["armor", "haste", "lifesteal", "mend", "thorns", "swift", "might", "dodge", "wreck", "dread", "luck", "mirror", "drowsy",
	"frenzy", "cull", "phase", "aim", "breach", "cover", "flak", "parry", "smite_undead"]
## Percentages that must stay well below 100 at any spell power: ability kind
## or aura stat -> the most it may reach.
const SPELL_CAPS := {"chill": 75, "dodge": 60, "phase": 50, "hex": 75, "dread": 60, "mark": 75, "guardian": 75, "luck": 60, "mirror": 90, "drowsy": 60,
	"blind": 90, "sap": 90, "brace": 60, "shrink": 75, "breach": 90, "cover": 60, "parry": 60}

## What each of the simpler troop abilities needs, besides a positive number
## at its SPELL_KEYS key.
const ABILITY_NEEDS := {"poison": ["duration_ticks"], "mark": ["duration_ticks"], "sunder": ["duration_ticks"],
	"ward": ["cooldown_ticks", "trigger_units", "radius_units", "max_allies", "duration_ticks"],
	"rescue": ["cooldown_ticks", "radius_units", "max_allies"], "snare": ["cooldown_ticks", "reach_units", "max_targets"],
	"fear": ["cooldown_ticks", "reach_units", "max_targets", "immune_ticks"], "daze": ["cooldown_ticks", "reach_units", "max_targets", "immune_ticks"],
	"volley": ["cooldown_ticks", "reach_units", "max_targets"], "farewell": ["radius_units", "max_targets"],
	"guardian": ["cooldown_ticks", "radius_units"], "raise": ["cooldown_ticks", "radius_units", "hp_pct"], "bounty": ["radius_units"],
	"infect": ["duration_ticks", "hp_pct", "radius_units"], "fuse": ["duration_ticks", "radius_units", "max_targets"], "blind": ["duration_ticks"],
	"sap": ["duration_ticks"], "juice": ["duration_ticks"],
	"transfuse": ["cooldown_ticks", "reach_units", "max_targets", "radius_units", "max_allies"],
	"charge": ["cooldown_ticks", "trigger_units", "radius_units", "max_allies", "duration_ticks"],
	"brace": ["cooldown_ticks", "trigger_units", "radius_units", "max_allies", "duration_ticks"],
	"shrink": ["cooldown_ticks", "reach_units", "max_targets", "duration_ticks"], "cure": ["cooldown_ticks", "radius_units", "max_allies"],
	"stomp": ["cooldown_ticks", "reach_units", "max_targets", "slow_pct", "duration_ticks"], "call": ["cooldown_ticks", "trigger_units"],
	"snipe": ["cooldown_ticks", "reach_units", "max_targets"], "grudge": ["radius_units", "max_allies", "duration_ticks"],
	"fork": ["cooldown_ticks", "reach_units", "max_targets", "radius_units"], "breath": ["cooldown_ticks", "reach_units", "width_units", "max_targets"],
	"feast": ["radius_units", "max_allies"], "hex": ["cooldown_ticks", "reach_units", "max_targets", "duration_ticks"]}
## The kinds that deal damage of a type named by `attack`, and those that
## call a creature of the family by `role` and `step`.
const STRIKES := ["volley", "fuse", "transfuse", "stomp", "snipe", "fork", "breath"]
const CALLERS := ["raise", "infect", "call"]


## Troop abilities (abilities.json). Times become ticks and tiles become
## units; every unit gets an "abilities" list of ids (usually empty).
func _convert_abilities(a: Dictionary) -> void:
	abilities = {}
	ability_low_pct = int(a.get("low_health_pct", 50))
	ability_miss_cap_pct = int(a.get("miss_cap_pct", 75))
	for k in dodge_crowd:
		dodge_crowd[k] = int(a.get("dodge_crowd", {}).get(k, dodge_crowd[k]))
	if dodge_crowd["share_pct"] < 0 or dodge_crowd["share_pct"] > 100 or dodge_crowd["least_pct"] < 0:
		errors.append("dodge_crowd needs a share_pct of 0-100 and a least_pct of 0 or more")
	ability_recheck_ticks = maxi(_ms_to_ticks(a.get("recheck_ms", 500), "Abilities recheck_ms"), 1)
	var defs: Dictionary = a.get("abilities", {})
	var ids := defs.keys()
	ids.sort()
	var sight := int(economy.get("unit_sight_units", 0))
	for id in ids:
		var src: Dictionary = defs[id]
		var ab := {"id": str(id), "kind": str(src.get("kind", ""))}
		for k in src.keys():
			var key := str(k)
			if key.ends_with("_ms"):
				ab[key.trim_suffix("_ms") + "_ticks"] = _ms_to_ticks(src[k], "Ability %s %s" % [id, key])
			elif key.ends_with("_tiles"):
				ab[key.trim_suffix("_tiles") + "_units"] = _tiles_to_units(src[k], "Ability %s %s" % [id, key])
			elif key != "kind":
				ab[key] = src[k] if typeof(src[k]) == TYPE_STRING else int(src[k])
		var what := "Ability %s" % id
		match ab["kind"]:
			"chain":
				for need in ["cooldown_ticks", "reach_units", "jumps", "jump_units", "damage"]:
					if int(ab.get(need, 0)) <= 0:
						errors.append("%s needs a positive %s" % [what, need])
				if not damage.get("attack_types", []).has(str(ab.get("attack", ""))):
					errors.append("%s has unknown attack type %s" % [what, ab.get("attack", "")])
				if int(ab.get("falloff_pct", 0)) < 0 or int(ab.get("falloff_pct", 0)) >= 100:
					errors.append("%s falloff_pct must be 0-99" % what)
			"berserk":
				for need in ["cooldown_ticks", "trigger_units", "radius_units", "max_allies", "haste_pct", "duration_ticks"]:
					if int(ab.get(need, 0)) <= 0:
						errors.append("%s needs a positive %s" % [what, need])
			"aura":
				if not AURA_STATS.has(str(ab.get("stat", ""))):
					errors.append("%s has unknown aura stat %s" % [what, ab.get("stat", "")])
				if int(ab.get("amount", 0)) <= 0 or int(ab.get("radius_units", 0)) <= 0:
					errors.append("%s needs a positive amount and radius_tiles" % what)
				# An aura never reaches past what a troop can see.
				if int(ab.get("radius_units", 0)) > sight:
					errors.append("%s radius_tiles is larger than unit_sight_tiles" % what)
				if int(ab.get("mend", 0)) < 0:
					errors.append("%s mend must not be negative" % what)
				if str(ab.get("stat", "")) == "lifesteal" and int(ab.get("amount", 0)) > 100:
					errors.append("%s lifesteal above 100%%" % what)
			"chill":
				if int(ab.get("duration_ticks", 0)) <= 0:
					errors.append("%s needs a positive duration_ms" % what)
				if int(ab.get("slow_pct", 0)) <= 0 or int(ab.get("slow_pct", 0)) > 75:
					errors.append("%s slow_pct must be 1-75" % what)
			"burst":
				for need in ["radius_units", "max_targets", "damage"]:
					if int(ab.get(need, 0)) <= 0:
						errors.append("%s needs a positive %s" % [what, need])
				if not damage.get("attack_types", []).has(str(ab.get("attack", ""))):
					errors.append("%s has unknown attack type %s" % [what, ab.get("attack", "")])
			_:
				if not ABILITY_NEEDS.has(ab["kind"]):
					errors.append("%s has unknown kind %s" % [what, ab["kind"]])
				for need in ABILITY_NEEDS.get(ab["kind"], []) + [SPELL_KEYS.get(ab["kind"], "kind")]:
					if int(ab.get(need, 0)) <= 0:
						errors.append("%s needs a positive %s" % [what, need])
				if CALLERS.has(ab["kind"]) and not ["tank", "dps"].has(str(ab.get("role", ""))):
					errors.append("%s must call a tank or dps" % what)
				if STRIKES.has(ab["kind"]) and not damage.get("attack_types", []).has(str(ab.get("attack", ""))):
					errors.append("%s has unknown attack type %s" % [what, ab.get("attack", "")])
				if int(ab.get("radius_units", 0)) > sight:
					errors.append("%s radius_tiles is larger than unit_sight_tiles" % what)
		if ab.has("element") and not elements.has(ab["element"]):
			errors.append("%s has unknown element %s" % [what, ab["element"]])
		var cap := int(SPELL_CAPS.get(ab.get("stat", ab["kind"]), 0))
		if cap > 0 and int(ab.get(SPELL_KEYS[ab["kind"]], 0)) > cap:
			errors.append("%s may not go past %d%%" % [what, cap])
		abilities[str(id)] = ab
	for uid in units:
		units[uid]["abilities"] = []
	var per_unit: Dictionary = a.get("units", {})
	for uid in per_unit:
		if not units.has(uid):
			errors.append("Abilities given to unknown unit %s" % uid)
			continue
		var list: Array = []
		for aid in per_unit[uid]:
			if not abilities.has(str(aid)):
				errors.append("Unit %s has unknown ability %s" % [uid, aid])
			else:
				list.append(str(aid))
		units[uid]["abilities"] = list


## True for an ability the troop has to cast (it then carries skill_ready).
func is_active_ability(ability_id: String) -> bool:
	return ACTIVE_ABILITIES.has(str(abilities[ability_id]["kind"]))


## Workshop HP and heroes (GDD 15-17). Paid troops are gone (Mike, Dec 26).
func _convert_assaults(a: Dictionary) -> void:
	assaults = {}
	var whp: Array = a.get("workshop_hp_by_tier", []).map(func(x): return int(x))
	if whp.size() < 3 or whp.any(func(x): return x <= 0):
		errors.append("workshop_hp_by_tier needs three positive values")
	assaults["workshop_hp"] = whp
	assaults["workshop_armor"] = str(a.get("workshop_armor", "tower"))
	if not damage.is_empty() and not damage["armor_classes"].has(assaults["workshop_armor"]):
		errors.append("Unknown workshop_armor %s" % assaults["workshop_armor"])
	if not damage.is_empty() and not damage["armor_classes"].has(str(economy.get("builder_armor", ""))):
		errors.append("Unknown builder armor %s" % economy.get("builder_armor", ""))
	var h: Dictionary = a.get("heroes", {})
	var heroes := {
		"max_alive": int(h.get("max_alive_per_seat", 1)),
		"xp_award": h.get("xp_award", {}),
		"level_xp": h.get("level_xp", []).map(func(x): return int(x)),
		"hp_gain_pct": int(h.get("hp_gain_per_level_pct", 0)),
		"hit_gain_pct": int(h.get("hit_gain_per_level_pct", 0)),
		"late_hp_gain_pct": int(h.get("late_levels", {}).get("hp_gain_pct", 0)),
		"late_hit_gain_pct": int(h.get("late_levels", {}).get("hit_gain_pct", 0)),
		"early_levels": h.get("level_xp", []).size(),
		"rank_at_level": h.get("rank_at_level", [1]).map(func(x): return int(x)),
		"mana_start": int(h.get("mana", {}).get("start", 0)),
		"mana_max": int(h.get("mana", {}).get("max", 0)),
		"mana_per_second": int(h.get("mana", {}).get("per_second", 0)),
		"roster": {},
	}
	var pairs: Array = []
	for f in h.get("roster", {}):
		for side in h["roster"][f]:
			pairs.append([f, side, h["roster"][f][side]])
	for pair in pairs:
		var r: Dictionary = pair[2]
		var id := str(r.get("id", ""))
		if not families.has(pair[0]) or not HERO_SIDES.has(pair[1]):
			errors.append("Hero %s needs a known family and a side" % id)
		if units.has(id):
			errors.append("Hero %s clashes with a unit id" % id)
		var c2 := _convert_unit(id, r)
		c2["kind"] = "hero"
		if c2["ranged"] != (pair[1] == "ranged"):
			errors.append("Hero %s has the wrong reach for a %s hero" % [id, pair[1]])
		units[id] = c2
		var ab := _hero_ability(r["ability"], id) if r.has("ability") else {}
		heroes["roster"][id] = {"family": pair[0], "side": pair[1], "cost": int(r.get("cost", 0)),
			"ticks": _ms_to_ticks(r.get("work_ms", 0), "Hero %s work_ms" % id), "ability": ab}
		if int(r.get("cost", 0)) <= 0:
			errors.append("Hero %s needs a positive price" % id)
	if heroes["level_xp"].is_empty() or heroes["level_xp"][0] != 0:
		errors.append("Hero level 1 must start at 0 XP")
	else:
		# Past the listed levels each one takes a little more than the last.
		var late: Dictionary = h.get("late_levels", {})
		var more := int(late.get("xp_first", 0))
		while heroes["level_xp"].size() < int(h.get("max_level", 0)):
			heroes["level_xp"].append(int(heroes["level_xp"][-1]) + more)
			more += int(late.get("xp_step", 0))
		for i in range(1, heroes["level_xp"].size()):
			if heroes["level_xp"][i] <= heroes["level_xp"][i - 1]:
				errors.append("Hero level %d needs more XP than the one before" % (i + 1))
	for bid in buildings:
		for lv in buildings[bid].get("start_level", []):
			if lv < 1 or lv > heroes["level_xp"].size():
				errors.append("Building %s has no hero level %d to start at" % [bid, lv])
	assaults["heroes"] = heroes


## A hero ability with its times in ticks and its lengths in map units.
func _hero_ability(src: Dictionary, what: String) -> Dictionary:
	var ab := src.duplicate(true)
	for k in ab.keys():
		var label := "Hero %s %s" % [what, k]
		if str(k).ends_with("_ms"):
			ab[str(k).trim_suffix("_ms") + "_ticks"] = ab[k].map(func(v): return _ms_to_ticks(v, label)) \
				if ab[k] is Array else _ms_to_ticks(ab[k], label)
		elif str(k).ends_with("_tiles"):
			ab[str(k).trim_suffix("_tiles") + "_units"] = int(ab[k]) * units_per_tile
	if ab.has("element") and not elements.has(ab["element"]):
		errors.append("Hero %s has unknown element %s" % [what, ab["element"]])
	if not HERO_SPELL_KEYS.has(str(ab.get("kind", ""))):
		errors.append("Hero %s has an unknown ability" % what)
		return ab
	for key in HERO_SPELL_KEYS[ab["kind"]]:
		if not ab.get(key) is Array:
			errors.append("Hero %s needs a list of %s, one for each rank" % [what, key])
			ab[key] = []
		ab[key] = ab[key].map(func(n): return int(n))
	for key in HERO_SPELL_NEEDS.get(ab["kind"], []):
		var v = ab.get(key, 0)
		if not (v is Array and not v.is_empty()) and (v is Array or int(v) <= 0):
			errors.append("Hero %s needs a positive %s" % [what, key])
	return ab


## The creature a "raise" or "summon" calls: the caster's own family's troop
## of a role, `step` creatures up its line. Not for flyers or siege.
func called_unit(unit_id: String, role: String, step: int) -> String:
	if not _called.has(unit_id):
		var fam := family_of(unit_id)
		_called[unit_id] = {}
		for r in ROLES:
			_called[unit_id][r] = line_of(painting_of(fam, r))
	var line: Array = _called[unit_id][role]
	return line[clampi(step, 0, line.size() - 1)]


var _called: Dictionary = {}


## Which kinds, or tags, beat which: each must beat something and be beaten.
func _beats_table(raw: Dictionary, what: String) -> Dictionary:
	var out := {}
	for k in raw:
		out[str(k)] = raw[k].get("beats", []).map(func(x): return str(x))
	for k in out:
		for x in out[k]:
			if not out.has(x) or x == k or out[x].has(k):
				errors.append("%s %s cannot beat %s" % [what, k, x])
		if out[k].is_empty() or not out.values().any(func(beats): return beats.has(k)):
			errors.append("%s %s needs one it beats and one that beats it" % [what, k])
	return out


## Workshops (GDD 5-6): each has a class (price and timing), a role in its
## family and a tree of unit outputs. A unit's tier is
## its depth in the tree and must match the tier printed on the unit.
func _convert_buildings(b: Dictionary) -> void:
	var ru: Dictionary = b.get("rank_up", {})
	rank_up = {"hp_pct": int(ru.get("hp_pct", 0)), "hit_pct": int(ru.get("hit_pct", 0)), "padding": int(ru.get("padding_per_rank", 0))}
	buildings = {}
	families = b.get("families", []).map(func(f): return str(f))
	families.sort()
	signatures = {}
	for f in b.get("signatures", {}):
		signatures[str(f)] = b["signatures"][f].map(func(a): return str(a))
	matchup_bonus = int(b.get("matchup_bonus_pct", 0))
	matchup_kinds = _beats_table(b.get("matchup_kinds", {}), "Kind")
	matchups = {}
	for f in b.get("matchups", {}):
		matchups[str(f)] = str(b["matchups"][f])
		if not matchup_kinds.has(matchups[f]):
			errors.append("Family %s has an unknown matchup" % f)
	tag_beats = _beats_table(b.get("tag_kinds", {}), "Tag")
	elements = {}
	element_bonus = int(b.get("element_bonus_pct", 0))
	for e in b.get("elements", {}):
		elements[str(e)] = str(b["elements"][e])
		if elements[e] != "" and not tag_beats.has(elements[e]):
			errors.append("Element %s is strong against an unknown tag" % e)
	materials = {}
	for m in b.get("materials", {}):
		materials[str(m)] = b["materials"][m].map(func(x): return str(x))
	for m in materials:
		for x in materials[m]:
			if not (elements.has(x) or materials.has(x)) or materials.get(x, []).has(m):
				errors.append("Material %s cannot beat %s" % [m, x])
	for e in elements:
		if elements[e] == "" and materials.get(e, []).is_empty():
			errors.append("Element %s is strong against nothing" % e)
	family_materials = {}
	for id in units:
		for m in units[id].get("tags", []):
			if not materials.has(m) or elements.has(m):
				errors.append("Unit %s has an unknown material %s" % [id, m])
	for f in b.get("family_materials", {}):
		family_materials[str(f)] = b["family_materials"][f].map(func(m): return str(m))
		for m in family_materials[f]:
			if not materials.has(m) or elements.has(m):
				errors.append("Family %s has an unknown material %s" % [f, m])
	tags = {}
	for f in b.get("tags", {}):
		tags[str(f)] = str(b["tags"][f])
		if not tag_beats.has(tags[f]):
			errors.append("Family %s has an unknown tag" % f)
	family_elements = {}
	for f in b.get("family_elements", {}):
		family_elements[str(f)] = str(b["family_elements"][f])
		if not elements.has(family_elements[f]):
			errors.append("Family %s has an unknown element" % f)
	var classes: Dictionary = b.get("classes", {})
	var shops: Dictionary = b.get("workshops", {})
	var ids := shops.keys()
	ids.sort()
	var seen_units := {}
	for id in ids:
		var s: Dictionary = shops[id]
		var cls_id := str(s.get("class", ""))
		if not classes.has(cls_id):
			errors.append("Building %s has unknown class %s" % [id, cls_id])
			continue
		var cls: Dictionary = classes[cls_id]
		var fams: Array = []
		for f in s.get("families", []):
			fams.append(str(f))
			if not families.has(str(f)):
				errors.append("Building %s has unknown family %s" % [id, f])
		var income: Array = cls.get("income_per_minute", []).map(func(x): return int(x))
		var makes_heroes := bool(cls.get("heroes", false))
		if fams.is_empty() and income.is_empty() and not makes_heroes:
			errors.append("Building %s has no family" % id)
		var upgrades: Array = []
		for i in cls.get("upgrades", []).size():
			var up: Dictionary = cls["upgrades"][i]
			if int(up.get("cost", 0)) <= 0:
				errors.append("Class %s upgrade to tier %d needs a positive price" % [cls_id, i + 2])
			upgrades.append({"cost": int(up.get("cost", 0)), "ticks": _ms_to_ticks(up.get("ms", 0), "Class %s upgrade %d ms" % [cls_id, i + 2])})
		var conv := {
			"id": id,
			"class": cls_id,
			"families": fams,
			"role": str(s.get("role", "")),
			"heroes": makes_heroes,
			"build_cost": int(cls.get("build_cost", 0)),
			"build_ticks": _ms_to_ticks(cls.get("build_ms", 0), "Building %s build_ms" % id),
			"launch_ticks": 0 if makes_heroes or not income.is_empty() else _ms_to_ticks(s.get("launch_ms", cls.get("launch_ms", 0)), "Building %s launch_ms" % id),
			"upgrades": upgrades,
			"root": str(s.get("root", "")),
			"tree": {},
			"tier_of": {},
			"income": income,   # coins per minute, by tier
			"max_per_seat": int(cls.get("max_per_seat", 0)),   # 0: no limit
			"share_with_larger_team": bool(cls.get("share_with_larger_team", false)),
		}
		# Only the Hero Painting may be free, and only when its price says 0.
		if conv["build_cost"] < 0 or (conv["build_cost"] == 0 and not (makes_heroes and cls.has("build_cost"))):
			errors.append("Building %s needs a positive price" % id)
		if not income.is_empty():
			# Economic building: tiers raise the income instead of making troops.
			if income.size() != upgrades.size() + 1 or income.any(func(x): return x <= 0):
				errors.append("Building %s needs one positive income per tier" % id)
			buildings[id] = conv
			continue
		if makes_heroes:
			# The Hero Painting's tiers: what level its heroes arrive at and
			# how fast they learn (Mike, Dec 26).
			for key in ["start_level", "xp_pct"]:
				conv[key] = cls.get(key, []).map(func(x): return int(x))
				if conv[key].size() != upgrades.size() + 1:
					errors.append("Building %s needs one %s per tier" % [id, key])
				for i in range(1, conv[key].size()):
					if conv[key][i] < conv[key][i - 1]:
						errors.append("Building %s gets a lower %s at tier %d" % [id, key, i + 1])
			buildings[id] = conv
			continue
		var tree: Dictionary = s.get("tree", {})
		for k in tree.keys():
			conv["tree"][str(k)] = tree[k].map(func(x): return str(x))
		# Walk the tree from the root. A child sits at its printed tier, above
		# its parent; the tiers between are rank-ups of the parent (Mike).
		var frontier: Array = [[conv["root"], 1]]
		while not frontier.is_empty():
			var item: Array = frontier.pop_front()
			var uid: String = item[0]
			var tier: int = item[1]
			if not units.has(uid):
				errors.append("Building %s tier %d makes unknown unit %s" % [id, tier, uid])
				continue
			if conv["tier_of"].has(uid) or seen_units.has(uid):
				errors.append("Unit %s appears twice in the workshop trees" % uid)
				continue
			seen_units[uid] = id
			conv["tier_of"][uid] = tier
			if int(units[uid]["tier"]) != tier:
				errors.append("Unit %s is tier %d but sits at tier %d of %s" % [uid, units[uid]["tier"], tier, id])
			if tier > upgrades.size() + 1:
				errors.append("Building %s has no upgrade price for tier %d" % [id, tier])
			for child in conv["tree"].get(uid, []):
				var ct := int(units[child]["tier"]) if units.has(child) else tier + 1
				frontier.append([child, ct if ct > tier else tier + 1])
		for k in conv["tree"].keys():
			if not conv["tier_of"].has(k):
				errors.append("Building %s tree entry %s is unreachable from its root" % [id, k])
		buildings[id] = conv


func _validate_defenses() -> void:
	var sh: Dictionary = defenses.get("stronghold", {})
	if int(sh.get("hp_per_seat_count", 0)) <= 0:
		errors.append("Stronghold needs positive hp_per_seat_count")
	if not damage["armor_classes"].has(str(sh.get("armor", ""))):
		errors.append("Stronghold has unknown armor class")
	if int(sh.get("size_tiles", 0)) <= 0:
		errors.append("Stronghold needs a positive size_tiles")
	defenses["stronghold_half_units"] = int(sh.get("size_tiles", 3)) * units_per_tile / 2
	var armor := str(defenses.get("tower_armor", "tower"))
	if not damage["armor_classes"].has(armor):
		errors.append("Towers have unknown armor class %s" % armor)
	defenses["tower_half_units"] = int(defenses.get("tower_size_tiles", 1)) * units_per_tile / 2
	# Fixed team defenses (GDD 11): converted per kind.
	var fixed: Dictionary = defenses.get("fixed", {})
	var conv_fixed := {}
	for kind in ["outer", "inner", "guard"]:
		if not fixed.has(kind):
			errors.append("Fixed defense %s is missing" % kind)
			continue
		var f: Dictionary = fixed[kind]
		var c := _tower_stats(f, "Fixed %s" % kind)
		c["hp_per_n"] = int(f.get("hp_per_seat_count", 0))
		c["shots_per_n"] = int(f.get("bolts_per_seat_count", 0))
		if c["hp_per_n"] <= 0 or c["shots_per_n"] <= 0:
			errors.append("Fixed %s needs positive HP and bolts per seat count" % kind)
		if kind == "guard":
			var spots: Array = []
			for p in f.get("positions_tiles", []):
				spots.append([int(p[0]) * units_per_tile, int(p[1]) * units_per_tile])
			if spots.size() != 4:
				errors.append("There must be four stronghold guards")
			c["spots_units"] = spots
		else:
			c["d_units"] = int(f.get("d_tiles", 0)) * units_per_tile
			c["offset_units"] = _tiles_to_units(f.get("offset_tiles", 1), "Fixed %s offset" % kind)
			if c["d_units"] <= 0:
				errors.append("Fixed %s needs a positive d_tiles" % kind)
		conv_fixed[kind] = c
	if conv_fixed.has("outer") and conv_fixed.has("inner") and int(conv_fixed["outer"]["d_units"]) <= int(conv_fixed["inner"]["d_units"]):
		errors.append("The outer tower must stand farther out than the inner tower")
	# Fixed towers upgrade in ranks (Mike's playtest): rank 1 is the base,
	# each later rank scales HP and hit from it and sets padding and regen.
	var ups: Array = defenses.get("fixed_upgrades", [])
	for kind in conv_fixed:
		var base: Dictionary = conv_fixed[kind]
		var ranks: Array = [base]
		for i in ups.size():
			var r: Dictionary = ups[i]
			var what := "Fixed upgrade %d" % (i + 2)
			var rc: Dictionary = base.duplicate()
			rc["rank"] = i + 2
			rc["cost"] = int(r.get("cost", 0))
			rc["work_ticks"] = _ms_to_ticks(r.get("work_ms", 0), what + " work_ms")
			rc["hp_per_n"] = int(base["hp_per_n"]) * int(r.get("hp_pct", 100)) / 100
			rc["hit"] = int(base["hit"]) * int(r.get("hit_pct", 100)) / 100
			rc["armor_padding"] = int(r.get("padding", base["armor_padding"]))
			rc["regen_pm"] = int(r.get("regen_permille_per_s", base["regen_pm"]))
			var prev: Dictionary = ranks[ranks.size() - 1]
			if rc["cost"] <= 0 or rc["hp_per_n"] < int(prev["hp_per_n"]) or rc["hit"] < int(prev["hit"]):
				errors.append(what + " needs a positive cost and must not lower HP or hit")
			if rc["regen_pm"] < 0 or rc["regen_pm"] > 1000 or rc["armor_padding"] < 0:
				errors.append(what + " needs padding >= 0 and regen_permille_per_s in 0..1000")
			ranks.append(rc)
		base["rank"] = 1
		base["ranks"] = ranks
		# The tier it has when the match begins (Mike, Dec 24).
		base["start_rank"] = int(fixed[kind].get("start_tier", 1))
		if base["start_rank"] < 1 or base["start_rank"] > ranks.size():
			errors.append("Fixed %s start_tier must be 1 to %d" % [kind, ranks.size()])
	defenses["fixed_conv"] = conv_fixed
	# The tower players build (Mike, Dec 28): one kind, then a series of
	# upgrades for each family.
	var rt: Dictionary = defenses.get("ridge_towers", {})
	var first := str(rt.get("first", ""))
	if not rt.get("tiers", {}).has(first):
		errors.append("The built tower needs its first tier")
		return
	var base2 := _built_tower(rt["tiers"][first], rt, "Tower %s" % first)
	base2.merge({"id": first, "tier": 1, "next": [], "family": ""})
	var conv_tiers := {first: base2}
	for fam in families:
		if not rt.get("series", {}).has(fam):
			errors.append("Family %s has no tower" % fam)
			continue
		var prev: Dictionary = base2
		for i in rt["steps"].size():
			var c3 := _series_tier(rt, fam, i)
			if int(c3["hp"]) < int(prev["hp"]):
				errors.append("Tower %s loses HP when upgraded" % c3["id"])
			prev["next"].append(c3["id"])
			conv_tiers[c3["id"]] = c3
			prev = c3
	defenses["ridge"] = {"first": first, "tiers": conv_tiers}


func _built_tower(f: Dictionary, rt: Dictionary, what: String) -> Dictionary:
	var c := _tower_stats(f, what)
	c["reach_units"] = int(f.get("reach_tiles", rt.get("reach_tiles", 10))) * units_per_tile
	c["cost"] = int(f.get("cost", 0))
	c["work_ticks"] = _ms_to_ticks(f.get("work_ms", 0), what + " work_ms")
	c["hp"] = int(f.get("hp", 0))
	c["shots"] = int(f.get("shots", 0))
	if c["cost"] <= 0 or c["hp"] <= 0 or c["shots"] <= 0:
		errors.append(what + " needs positive cost, HP and shots")
	return c


## What a landed hit of a tower may leave on enemies, and what a volley may do
## for friends. Those in HOLDS keep troops from acting, so they need a pause.
const TOWER_EFFECTS := ["chill", "poison", "mark", "sunder", "weak", "curse", "stun", "snare", "fear"]
const TOWER_HOLDS := ["stun", "snare", "fear"]
const TOWER_AIDS := ["haste", "guard", "ward", "mend", "repair"]
const TOWER_KEYS := ["attack", "gap_ms", "shots", "damage_pct", "reach_tiles", "bypass", "pursuit", "strongest", "execute", "leech_pct", "bounty", "splash", "chain", "effect", "aid"]


## Tier i + 2 of a family's tower: the shared step in the family's style.
func _series_tier(rt: Dictionary, fam: String, i: int) -> Dictionary:
	var style: Dictionary = rt["series"][fam]
	var id := "tower_%s_%d" % [fam, i + 2]
	var f: Dictionary = rt["steps"][i].duplicate()
	f.merge(style, true)
	f["hit"] = int(f["dps"]) * int(style.get("damage_pct", 0)) * int(style.get("gap_ms", 0)) / (100000 * maxi(int(style.get("shots", 1)), 1))
	var c := _built_tower(f, rt, "Tower " + id)
	c.merge({"id": id, "tier": i + 2, "next": [], "family": fam})
	for key in style:
		if not TOWER_KEYS.has(key):
			errors.append("Tower %s has unknown %s" % [fam, key])
	var last := maxi(rt["steps"].size() - 1, 1)
	var at := func(pair: Array) -> int: return int(pair[0]) + (int(pair[1]) - int(pair[0])) * i / last
	c["bypass"] = bool(style.get("bypass", false))
	for key in ["pursuit", "strongest"]:
		if style.get(key, false):
			c[key] = true
	if style.has("leech_pct"):
		c["leech_pct"] = int(style["leech_pct"])
	if style.has("bounty"):
		c["bounty"] = at.call(style["bounty"])
	if style.has("execute"):
		c["execute"] = {"below_pct": int(style["execute"]["below_pct"]), "bonus_pct": int(style["execute"]["bonus_pct"])}
	if style.has("splash"):
		c["splash"] = {"radius_units": _tiles_to_units(style["splash"]["radius_tiles"], id + " splash"), "targets": int(style["splash"]["targets"]), "pct": int(style["splash"]["pct"])}
	if style.has("chain"):
		c["chain"] = {"jump_units": _tiles_to_units(style["chain"]["jump_tiles"], id + " chain"), "jumps": int(style["chain"]["jumps"]), "falloff_pct": int(style["chain"]["falloff_pct"])}
	for key in ["effect", "aid"]:
		if not style.has(key):
			continue
		var e: Dictionary = style[key]
		var kind := str(e.get("kind", ""))
		var out := {"kind": kind, "radius_units": _tiles_to_units(e.get("radius_tiles", 0), id + " radius"), "targets": int(e.get("targets", 1)),
			"every_ticks": _ms_to_ticks(e["every_ms"], id + " every_ms") if e.has("every_ms") else 0, "amount": at.call(e.get("amount", [0, 0])), "ticks": 0}
		if e.has("ms"):
			out["ticks"] = maxi((at.call(e["ms"]) if e["ms"] is Array else int(e["ms"])) * tps / 1000, 1)
		if not (TOWER_EFFECTS if key == "effect" else TOWER_AIDS).has(kind):
			errors.append("Tower %s has unknown %s %s" % [fam, key, kind])
		if TOWER_HOLDS.has(kind) and int(out["every_ticks"]) <= int(out["ticks"]):
			errors.append("Tower %s would hold troops for good" % fam)
		if not TOWER_HOLDS.has(kind) and int(out["amount"]) <= 0:
			errors.append("Tower %s: %s needs an amount" % [fam, kind])
		if ["chill", "weak", "curse", "guard"].has(kind) and int(out["amount"]) > 80:
			errors.append("Tower %s: %s of more than 80%%" % [fam, kind])
		c[key] = out
	return c


func _tower_stats(f: Dictionary, what: String) -> Dictionary:
	var c := {
		"hit": int(f.get("hit", 0)),
		"attack": str(f.get("attack", "")),
		"gap_ticks": _ms_to_ticks(f.get("gap_ms", 0), what + " gap_ms"),
		"reach_units": int(f.get("reach_tiles", 10)) * units_per_tile,
		"padding": 0,
		"bypass": false,
		"armor_padding": int(f.get("padding", 0)),
		"regen_pm": int(f.get("regen_permille_per_s", 0)),
	}
	if c["armor_padding"] < 0 or c["regen_pm"] < 0 or c["regen_pm"] > 1000:
		errors.append(what + " needs padding >= 0 and regen_permille_per_s in 0..1000")
	if c["hit"] <= 0:
		errors.append(what + " needs a positive hit")
	if not damage["attack_types"].has(c["attack"]):
		errors.append("%s has unknown attack type %s" % [what, c["attack"]])
	return c


## Lateral unit vectors along the road are stored scaled by this much.
const NORMAL_ONE := 4096
## Rounded corners are drawn as arcs of chords no wider than this (degrees).
const ARC_STEP_DEG := 5.0


func _convert_map(m: Dictionary) -> void:
	var id := str(m.get("id", ""))
	if id.is_empty():
		errors.append("Map without id")
		return
	var pts: Array = m.get("path_tiles", [])
	if pts.size() < 2:
		errors.append("Map %s path needs at least two vertices" % id)
		return
	var corners: Array = []
	for p in pts:
		corners.append(Vector2i(int(p[0]) * units_per_tile, int(p[1]) * units_per_tile))
	for i in range(1, corners.size()):
		if corners[i] == corners[i - 1]:
			errors.append("Map %s segment %d has zero length" % [id, i])
			return
	# Mike (Dec 21): troops jumped across sharp bends, so every corner of
	# the drawn path becomes an arc of corner_radius_tiles. The arc points
	# are rounded to whole map units here, once, and the simulation only
	# ever sees the integer road.
	var radius := _tiles_to_units(m.get("corner_radius_tiles", 0), "Map %s corner_radius_tiles" % id)
	var road := _round_corners(corners, radius, id)
	var length_units := 0
	var seg_lengths: Array = []
	for i in range(1, road.size()):
		var dv: Vector2i = road[i] - road[i - 1]
		var len2 := dv.x * dv.x + dv.y * dv.y
		var seg := _isqrt(len2)
		if (seg + 1) * (seg + 1) - len2 < len2 - seg * seg:
			seg += 1
		seg_lengths.append(seg)
		length_units += seg
	# Lateral unit vector (right of the direction A to B) at every road
	# vertex: the bisector at a bend, so the lane folds smoothly around it.
	var normals: Array = []
	for k in road.size():
		var n := Vector2.ZERO
		if k > 0:
			n += _right_of(road[k] - road[k - 1])
		if k < road.size() - 1:
			n += _right_of(road[k + 1] - road[k])
		n = n.normalized() * NORMAL_ONE
		normals.append([roundi(n.x), roundi(n.y)])
	var road_out: Array = []
	for p in road:
		road_out.append([p.x, p.y])
	if length_units <= 0:
		errors.append("Map %s path has zero length" % id)
	var side := int(m.get("ridge_side", -1))
	if side != 1 and side != -1:
		errors.append("Map %s ridge_side must be 1 or -1" % id)
	var half_lane := _tiles_to_units(m.get("lane_half_width_tiles", 3), "Map %s lane_half_width_tiles" % id)
	if not terrain.is_empty() and length_units < 2 * (int(terrain["entry_d_units"]) + int(terrain["ramp_half_width_units"])):
		errors.append("Map %s is too short for both ridges" % id)
	if not terrain.is_empty() and not seg_lengths.is_empty():
		# Each ridge sits on its team's straight home leg (before any arc).
		var need := int(terrain["entry_d_units"]) + int(terrain["ramp_half_width_units"])
		if int(seg_lengths[0]) < need or int(seg_lengths[-1]) < need:
			errors.append("Map %s home legs are shorter than the ridge" % id)
	maps[id] = {
		"id": id,
		"path_tiles": pts,
		"road_units": road_out,
		"normals": normals,
		"corner_radius_units": radius,
		"length_units": length_units,
		"segment_units": seg_lengths,
		"ridge_side": side,
		"rally_behind_units": int(m.get("rally_behind_stronghold_tiles", 6)) * units_per_tile,
		"court": m.get("court", {}),
		"lane_half_width_units": half_lane,
		"lane_extra_per_seat_units": _tiles_to_units(m.get("lane_extra_per_seat_tiles", 0), "Map %s lane_extra_per_seat_tiles" % id),
		"leg_units": _tiles_to_units(m.get("legs", {}).get("length_tiles", 0), "Map %s legs length_tiles" % id),
		"leg_half_width_units": _tiles_to_units(m.get("legs", {}).get("half_width_tiles", 0), "Map %s legs half_width_tiles" % id),
		"lane_rules": {},
	}
	if m.has("lanes"):
		_convert_lanes(id, m["lanes"])


## Maps with several lanes (Mike, Dec 23). The road stays one straight line
## between the Masterpieces, so positions, halves and distances work as on
## Straight; each lane is a centerline beside it. All lanes leave a team's
## grounds together through the wall's opening, fan out between fan_start
## and fan_end, and run in parallel in between.
func _convert_lanes(id: String, l: Dictionary) -> void:
	var m: Dictionary = maps[id]
	var what := "Map %s lanes " % id
	var offsets: Array = l.get("offsets_tiles", []).map(func(v): return _tiles_to_units(v, what + "offsets_tiles"))
	var r := {"offsets": offsets, "defense_pct": int(l.get("defense_pct", 100))}
	for key in ["half_width", "extra_per_seat", "verge", "fan_start", "fan_end", "defense_shift", "edge"]:
		if not l.has(key + "_tiles"):
			errors.append(what + "need %s_tiles" % key)
		r[key] = _tiles_to_units(l.get(key + "_tiles", 0), what + key)
	m["lane_rules"] = r
	if offsets.size() < 2:
		errors.append(what + "need at least two offsets")
		return
	if m["segment_units"].size() != 1 or int(m["leg_units"]) > 0:
		errors.append(what + "need a road of one straight piece")
	if int(r["defense_pct"]) < 1 or int(r["defense_pct"]) > 100:
		errors.append(what + "defense_pct must be 1 to 100")
	if terrain.is_empty():
		return
	var bank := int(terrain["back_offset_units"]) + int(terrain["bank_extra_units"])
	var widest := int(r["half_width"]) + int(r["extra_per_seat"]) * (int(economy.get("seats_per_team", 4)) - 1)
	for i in range(1, offsets.size()):
		if int(offsets[i]) - int(offsets[i - 1]) < 2 * widest + int(r["verge"]) + bank:
			errors.append(what + "%d and %d are too close together" % [i, i + 1])
	if int(r["fan_start"]) <= int(terrain["wall_d_units"]) + int(terrain["wall_half_thickness_units"]):
		errors.append(what + "must fan out beyond the base wall")
	if int(r["fan_end"]) <= int(r["fan_start"]):
		errors.append(what + "fan_end must be past fan_start")
	if int(terrain["exit_d_units"]) - int(terrain["ramp_half_width_units"]) + int(r["defense_shift"]) < int(r["fan_end"]):
		errors.append(what + "need a defense_shift that puts the ridges past the fan")
	if 2 * (int(terrain["entry_d_units"]) + int(r["defense_shift"]) + bank) > int(m["length_units"]):
		errors.append(what + "need a longer road")


## Lane centerlines and half widths are tabled every this many map units
## along the road; the simulation and the view blend between entries.
const LANE_STEP := 100


## The lanes as tables: per lane, `center` (lateral offset from the road)
## and `half` (half width, measured across the road) at each step.
func _lane_tables(m: Dictionary, n: int) -> Array:
	var r: Dictionary = m["lane_rules"]
	var length := int(m["length_units"])
	var stem := int(m["lane_half_width_units"])
	var own := int(r["half_width"]) + int(r["extra_per_seat"]) * maxi(n - 1, 0)
	var fan := float(int(r["fan_end"]) - int(r["fan_start"]))
	var out: Array = []
	for offset in r["offsets"]:
		var center := PackedInt32Array()
		var half := PackedInt32Array()
		for i in length / LANE_STEP + 2:
			var pos := mini(i * LANE_STEP, length)
			var d := mini(pos, length - pos)   # the same from either end
			var k := clampf((d - int(r["fan_start"])) / fan, 0.0, 1.0)
			var ease_k := k * k * (3.0 - 2.0 * k)
			# Where the lane runs at a slant it is measured wider across the
			# road, so it keeps its true width.
			var slope := 6.0 * k * (1.0 - k) * int(offset) / fan
			center.append(roundi(int(offset) * ease_k))
			half.append(roundi((stem + (own - stem) * ease_k) * sqrt(1.0 + slope * slope)))
		out.append({"center": center, "half": half})
	return out


static func _right_of(d: Vector2i) -> Vector2:
	return Vector2(-d.y, d.x).normalized()


## The drawn path with every inner corner replaced by an arc of `radius`
## map units, as integer points. Errors when two arcs would overlap.
func _round_corners(corners: Array, radius: int, id: String) -> Array:
	if radius <= 0 or corners.size() < 3:
		return corners.duplicate()
	var cuts: Array = [0.0]
	for k in range(1, corners.size() - 1):
		var d1 := Vector2(corners[k] - corners[k - 1]).normalized()
		var d2 := Vector2(corners[k + 1] - corners[k]).normalized()
		cuts.append(radius * tan(absf(d1.angle_to(d2)) / 2.0))
	cuts.append(0.0)
	for i in range(1, corners.size()):
		if cuts[i - 1] + cuts[i] > Vector2(corners[i] - corners[i - 1]).length() + 0.5:
			errors.append("Map %s segment %d is too short for its rounded corners" % [id, i])
	var out: Array = [corners[0]]
	for k in range(1, corners.size() - 1):
		var c := Vector2(corners[k])
		var d1 := (c - Vector2(corners[k - 1])).normalized()
		var d2 := (Vector2(corners[k + 1]) - c).normalized()
		var turn := d1.angle_to(d2)
		if absf(turn) < 0.0001:
			_append_point(out, corners[k])
			continue
		var t1 := c - d1 * float(cuts[k])
		var centre := t1 + d1.rotated(signf(turn) * PI / 2.0) * radius
		var steps := maxi(1, ceili(absf(rad_to_deg(turn)) / ARC_STEP_DEG))
		for s in steps + 1:
			var p := centre + (t1 - centre).rotated(turn * s / steps)
			_append_point(out, Vector2i(roundi(p.x), roundi(p.y)))
	_append_point(out, corners[-1])
	return out


static func _append_point(out: Array, p: Vector2i) -> void:
	if out.is_empty() or out[-1] != p:
		out.append(p)


## The map as played by teams of up to `n` seats (Mike): the lane grows by
## lane_extra_per_seat for every seat past the first, and the yards move
## back so they stay clear of the lane's rounded ends.
func match_map(map_id: String, n: int) -> Dictionary:
	var m: Dictionary = maps[map_id].duplicate(true)
	var half := int(m["lane_half_width_units"]) + int(m["lane_extra_per_seat_units"]) * maxi(n - 1, 0)
	m["lane_half_width_units"] = half
	var clear := int(m["rally_behind_units"]) + half + int(economy["lane_clearance_units"]) + int(economy["painting_radius_units"]) + int(economy["yard_cell_units"]) / 2
	var step := units_per_tile / 2
	m["yard_front_units"] = maxi(int(economy["yard_front_units"]), (clear + step - 1) / step * step)
	if int(m["leg_units"]) > 0:
		# H (Mike, Dec 21): yards sit out at the leg tips, beside the
		# Masterpiece rather than behind it, clear of the base wall.
		m["yard_front_units"] = -2 * int(economy["yard_cell_units"])
		var need := half + int(economy["lane_verge_units"]) + (int(economy["yard_rows"]) + 1) * int(economy["yard_cell_units"]) / 2
		if int(m["leg_units"]) < need:
			errors.append("Map %s legs are too short for a %d-seat lane" % [map_id, n])
	# What the ground looks like on this map: with several lanes the ridges
	# and lane towers stand beside each lane, past the fan.
	m["terrain"] = terrain
	m["verge_units"] = int(economy["lane_verge_units"])
	m["defense_shift_units"] = 0
	m["lanes"] = []
	var r: Dictionary = m["lane_rules"]
	if not r.is_empty():
		var shift := int(r["defense_shift"])
		m["terrain"] = terrain.duplicate(true)
		for key in ["entry_d_units", "exit_d_units"]:
			m["terrain"][key] = int(terrain[key]) + shift
		m["terrain"]["pad_d_units"] = terrain["pad_d_units"].map(func(d): return int(d) + shift)
		m["verge_units"] = int(r["verge"])
		m["defense_shift_units"] = shift
		m["lanes"] = _lane_tables(m, n)
	return m


static func _isqrt(n: int) -> int:
	if n <= 0:
		return 0
	var x := n
	var y := (x + 1) / 2
	while y < x:
		x = y
		y = (x + n / x) / 2
	return x


func _tiles_to_units(v, what: String) -> int:
	var f := float(v)
	var u := roundi(f * units_per_tile)
	if absf(f * units_per_tile - u) > 0.001:
		errors.append("%s (%s tiles) is not a whole number of map units" % [what, v])
	return u


## Ridge geometry (GDD 10, 14), shared by every map. Lateral offsets are
## measured outward from the lane edge toward the map's ridge side.
func _convert_terrain(t: Dictionary) -> void:
	var r: Dictionary = t.get("ridge", {})
	terrain = {}
	for key in ["entry_d", "exit_d", "ramp_half_width", "top_offset", "level_one_offset", "walk_offset", "pad_offset", "stand_offset", "back_offset"]:
		if not r.has(key + "_tiles"):
			errors.append("Terrain ridge needs %s_tiles" % key)
		terrain[key + "_units"] = _tiles_to_units(r.get(key + "_tiles", 0), "Terrain ridge " + key)
	var pads: Array = []
	for d in r.get("pad_d_tiles", []):
		pads.append(_tiles_to_units(d, "Ridge pad d"))
	terrain["pad_d_units"] = pads
	terrain["bank_extra_units"] = _tiles_to_units(r.get("bank_extra_tiles", 5), "Terrain ridge bank_extra")
	var bw: Dictionary = t.get("base_wall", {})
	for key in ["d", "half_thickness", "gap_extra", "clearance"]:
		if not bw.has(key + "_tiles"):
			errors.append("Terrain base_wall needs %s_tiles" % key)
		terrain["wall_" + key + "_units"] = _tiles_to_units(bw.get(key + "_tiles", 0), "Terrain base_wall " + key)
	# The wall and the paintings' clearance must stay clear of the ridge bank.
	if int(terrain["wall_d_units"]) + int(terrain["wall_half_thickness_units"]) + int(terrain["wall_clearance_units"]) >= int(terrain["exit_d_units"]) - int(terrain["ramp_half_width_units"]) - int(terrain["bank_extra_units"]):
		errors.append("The base wall must stand closer to the gate than the ridge bank")
	if int(terrain["wall_d_units"]) <= 0:
		errors.append("The base wall must stand in front of the gate")
	if int(terrain["exit_d_units"]) >= int(terrain["entry_d_units"]):
		errors.append("Ridge exit must be closer to the stronghold than the entry")
	for d in pads:
		if d <= int(terrain["exit_d_units"]) or d >= int(terrain["entry_d_units"]):
			errors.append("Ridge pad at d=%d units lies outside the ridge" % d)
	if not (0 < int(terrain["level_one_offset_units"]) and int(terrain["level_one_offset_units"]) <= int(terrain["top_offset_units"])
			and int(terrain["top_offset_units"]) <= int(terrain["walk_offset_units"]) and int(terrain["walk_offset_units"]) <= int(terrain["stand_offset_units"])
			and int(terrain["stand_offset_units"]) < int(terrain["pad_offset_units"])
			and int(terrain["pad_offset_units"]) < int(terrain["back_offset_units"])):
		errors.append("Ridge offsets must increase: level one <= top <= walk <= stand < pad < back")


# --- rule queries used by the simulation --------------------------------

## Damage for one successful hit, per GDD section 13. `pursuit` applies the
## pursuit bonus (the caller decides whether the target is ranged);
## `aura_pct` is the strongest attack aura (Rally) in percent.
func hit_damage(attacker: Dictionary, target_armor: String, target_padding: int, siege_multiplier: int = 1, pursuit: bool = false, aura_pct: int = 0) -> int:
	var ratio: Array = damage["multipliers"][attacker["attack"]][target_armor]
	var num := int(attacker["hit"])
	var den := 1
	if ratio[0] is String:
		num *= siege_multiplier
	else:
		num *= int(ratio[0])
		den *= int(ratio[1])
	if pursuit:
		num *= int(damage["pursuit"][0])
		den *= int(damage["pursuit"][1])
	if aura_pct > 0:
		num *= 100 + aura_pct
		den *= 100
	var raw := int(num / den)
	var padding := 0 if bool(attacker.get("bypass", false)) else target_padding
	return maxi(raw - padding, int(damage["minimum_damage_on_hit"]))


## Tier of a unit inside a workshop (1-based), or 0 if it is not there.
func unit_tier_in(building_id: String, unit_id: String) -> int:
	return int(buildings[building_id]["tier_of"].get(unit_id, 0))


## Price and duration of the upgrade that reaches `to_tier` (2 to 10).
func upgrade_rule(building_id: String, to_tier: int) -> Dictionary:
	var ups: Array = buildings[building_id]["upgrades"]
	if to_tier < 2 or to_tier - 2 >= ups.size():
		return {}
	return ups[to_tier - 2]
