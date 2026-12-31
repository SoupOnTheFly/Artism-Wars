## Presentation catalog: names, colors and shapes for everything the player
## sees. Rules never read this file, and the game view never reads rule
## names for display. Swapping data/presentation/*.json (for example to the
## future player-drawn art set) changes the look without touching the rules.
extends RefCounted

const Words := preload("res://src/text/words.gd")
const FamilyCopies := preload("res://src/sim/family_copies.gd")
const DEFAULT_PATH := "res://data/presentation/default.json"
## What player-made creatures can shoot.
const PROJECTILES_PATH := "res://data/presentation/projectiles.json"
## One look file per unlockable family, folded into `data` on load.
const FAMILIES_DIR := "res://data/presentation/families"
## One look file per map skin; its pictures are in art/skins/<id>/.
const SKINS_DIR := "res://data/presentation/skins"
## Names of achievements, mastery levels and rewards; their pictures.
const TROPHIES_PATH := "res://data/presentation/trophies.json"
const TROPHY_ART := "res://art/trophies/%s.%s"
const SKIN_ART := "res://art/skins/%s/%s.%s"

## What a player reads in the look files, by key. Every other text there is an
## id, a color or a path.
const READ_KEYS := ["name", "job", "blurb", "style", "hint", "text", "ability", "blessing", "about", "source", "giant"]
## Lists of plain texts.
const READ_LISTS := ["counts", "lengths"]

var data: Dictionary = {}
## Map skin id -> its look, and the skin of the current battlefield.
var skins: Dictionary = {}
var skin_id := ""
## The team colors this player picked, an id of `team_palettes`.
var palette_id := "red_blue"
## Names players gave their drawings, "seat:unit" -> name. Seat -1 is mine,
## for menus and my own troops.
var drawn_names: Dictionary = {}
## Player-made family -> what I call mine ("" for its plain name).
var my_family_names: Dictionary = {}


static func load_default() -> RefCounted:
	var p = load("res://src/ui/presentation.gd").new()
	p.load_from(DEFAULT_PATH)
	p.load_families(FAMILIES_DIR)
	p.load_skins(SKINS_DIR)
	p.data["projectiles"] = JSON.parse_string(FileAccess.get_file_as_string(PROJECTILES_PATH))
	p.data["trophies"] = JSON.parse_string(FileAccess.get_file_as_string(TROPHIES_PATH))
	if Words.language != "en":
		each_text(p.data, name_in_words)
		each_text(p.skins, name_in_words)
	return p


## Put every text the player reads through `change`, wherever it sits.
static func each_text(node, change: Callable, all := false) -> void:
	if node is Dictionary:
		for k in node:
			if node[k] is String:
				if (all or READ_KEYS.has(k)) and node[k] != "" and not (k == "style" and node.has("marks")):   # a tower's is an id
					node[k] = change.call(node[k])
			else:
				each_text(node[k], change, READ_LISTS.has(k))
	elif node is Array:
		for x in node:
			each_text(x, change)


## Numbered names ("Haste III", "My Family 2") need no translation of their own.
static func name_in_words(text: String) -> String:
	var bare := plain_name(text)
	return Words.t(bare) + text.substr(bare.length())


static func plain_name(text: String) -> String:
	var end := text.get_slice(" ", text.get_slice_count(" ") - 1)
	return text.trim_suffix(" " + end) if end in ["II", "III", "IV"] or end.is_valid_int() else text


func load_from(path: String) -> void:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	data = parsed if typeof(parsed) == TYPE_DICTIONARY else {}


## Family files hold "family" (name, color, blurb), "units", "buildings",
## "abilities" and "hero_spells", keyed by the same ids as the rules, and
## "artist", the look of the Artist skin that goes with the family, and
## "tower": the name, shot and three pictures of its tower series.
func load_families(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	var files := {}
	for f in DirAccess.get_files_at(dir):
		if not f.ends_with(".json"):
			continue
		var d = JSON.parse_string(FileAccess.get_file_as_string("%s/%s" % [dir, f]))
		if typeof(d) != TYPE_DICTIONARY:
			push_error("Family look is not a JSON object: %s" % f)
			continue
		files[f.trim_suffix(".json")] = d
	FamilyCopies.expand(files)
	for fam in files:
		var d: Dictionary = files[fam]
		data["families"][fam] = d.get("family", {})
		if d.has("artist"):
			(data.get_or_add("artist_skins", {}) as Dictionary)[fam] = (d["artist"] as Dictionary).merged({"family": fam})
		if d.has("tower"):
			data["structures"]["tower_" + fam] = d["tower"]
		for part in ["units", "buildings", "abilities", "hero_spells"]:
			(data.get_or_add(part, {}) as Dictionary).merge(d.get(part, {}))


## Skin files hold "name", "blurb", "ground" colors, "light", and what
## stands on the open field: "props" and "small" ones.
func load_skins(dir: String) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".json"):
			var d = JSON.parse_string(FileAccess.get_file_as_string("%s/%s" % [dir, f]))
			if typeof(d) == TYPE_DICTIONARY:
				skins[f.trim_suffix(".json")] = d
			else:
				push_error("Map skin is not a JSON object: %s" % f)


func skin(id: String) -> Dictionary:
	return skins.get(id, {})


func skin_name(id: String) -> String:
	return str(skin(id).get("name", id.capitalize()))


## A picture of a skin by slot (a ground tile, a prop or "preview"), or null.
func skin_art(id: String, slot: String) -> Texture2D:
	return _picture(SKIN_ART, [id, slot])


static func _picture(pattern: String, words: Array) -> Texture2D:
	for ext in ["png", "webp", "svg"]:
		var path := pattern % (words + [ext])
		if ResourceLoader.exists(path):
			return load(path) as Texture2D
	return null


## "name" and "text" of an achievement.
func achievement(id: String) -> Dictionary:
	return data["trophies"]["achievements"].get(id, {"name": id.capitalize(), "text": ""})


## "name" and "color" of a mastery level, 1 and up.
func mastery(level: int) -> Dictionary:
	var all: Array = data["trophies"]["mastery"]
	return all[level - 1] if level >= 1 and level <= all.size() else {"name": Words.t("Not started") if level < 1 else Words.t("Level %d", level), "color": "#6b6158"}


## "name" and "text" of a mastery reward.
func reward(id: String) -> Dictionary:
	return data["trophies"]["rewards"].get(id, {"name": id.capitalize(), "text": ""})


## Where the canvas is in a painting's picture, in percent: [left, top,
## width, height].
func frame_area(building_id: String) -> Array:
	return building(building_id).get("frame_area", data["trophies"]["frame_area"])


## The picture of an achievement, a mastery level ("mastery_3") or a reward,
## or null while there is none.
func trophy_art(id: String) -> Texture2D:
	return _picture(TROPHY_ART, [id])


func title() -> String:
	return str(data.get("title", Words.t("Untitled")))


func _palette() -> Dictionary:
	return data.get("team_palettes", {}).get(palette_id, {})


func _team(team: int) -> Dictionary:
	return _palette().get("teams", data.get("teams", {})).get(str(team), {})


func team_color(team: int) -> Color:
	return Color.html(str(_team(team).get("color", "#888888")))


## What fits or is mine, and what doesn't or is the enemy's.
func good_color() -> Color:
	return Color.html(str(_palette().get("good", "#4dff66")))


func bad_color() -> Color:
	return Color.html(str(_palette().get("bad", "#ff4d4d")))


func team_name(team: int) -> String:
	return str(_team(team).get("name", Words.t("Team %d", (team + 1))))


func unit(unit_id: String) -> Dictionary:
	var u: Dictionary = data.get("units", {}).get(unit_id, {"name": unit_id, "role": "front"})
	var out := u.duplicate()
	out["shape"] = str(data.get("roles", {}).get(str(u.get("role", "front")), {}).get("shape", "circle"))
	return out


func unit_name(unit_id: String, seat: int = -1) -> String:
	var drawn := str(drawn_names.get("%d:%s" % [seat, unit_id], ""))
	if drawn != "":
		return drawn
	return str(unit(unit_id).get("name", unit_id))


func name_drawings(seat: int, unit_ids: Array, names: Array) -> void:
	for i in unit_ids.size():
		drawn_names["%d:%s" % [seat, unit_ids[i]]] = names[i]


## Forget the names of one seat, or of every seat in the last match.
func forget_names(mine: bool) -> void:
	for key in drawn_names.keys():
		if str(key).begins_with("-1:") == mine:
			drawn_names.erase(key)


## Display name and look of a troop ability (abilities.json id).
func ability(ability_id: String) -> Dictionary:
	return data.get("abilities", {}).get(ability_id, {"name": ability_id.capitalize()})


## Name, flight and layers of a projectile (drawing.gd SHOTS).
func projectile(id: String) -> Dictionary:
	return data.get("projectiles", {}).get(id, {})


func ability_name(ability_id: String) -> String:
	return str(ability(ability_id).get("name", ability_id.capitalize()))


func preset_name(id: String) -> String:
	return str(data.get("presets", {}).get(id, {}).get("name", id.capitalize()))


func preset_blurb(id: String) -> String:
	return str(data.get("presets", {}).get(id, {}).get("blurb", ""))


## A creature that comes as a giant boss (boss waves).
func giant_name(unit_id: String) -> String:
	return Words.fill(str(data["waves"]["giant"]), unit_name(unit_id))


## A nickname for a match length in minutes, "0" for no limit.
func length_name(minutes: int) -> String:
	return str(data.get("lengths", {}).get(str(minutes), ""))


## What a painting does in its family (rule role: tank, support, dps or
## siege): "name" and a short "hint".
func job(role: String) -> Dictionary:
	return data.get("jobs", {}).get(role, {"name": role.capitalize(), "hint": ""})


## Group name and hint of an ability, by its aura stat or kind.
func ability_kind(kind: String) -> Dictionary:
	return data.get("ability_kinds", {}).get(kind, {"name": kind.capitalize(), "hint": ""})


## A spell a drawn hero may pick: its "name" and a short "hint".
func hero_spell(spell_id: String) -> Dictionary:
	return data.get("hero_spells", {}).get(spell_id, {"name": spell_id.capitalize(), "hint": ""})


## Name of a hero's ability: the spell picked for a drawn hero ("" if it
## has none), or the one the hero was made with.
func hero_ability(unit_id: String, picked: String, kind: String) -> String:
	return str(hero_spell(picked)["name"]) if picked != "" else str(unit(unit_id).get("ability", kind))


func building(building_id: String) -> Dictionary:
	return data.get("buildings", {}).get(building_id, {"name": building_id})


func building_name(building_id: String) -> String:
	return str(building(building_id).get("name", building_id))


func family_name(family: String) -> String:
	if str(my_family_names.get(family, "")) != "":
		return my_family_names[family]
	return str(data.get("families", {}).get(family, {}).get("name", family))


## A line about how the family plays, for the shop.
func family_blurb(family: String) -> String:
	return str(data.get("families", {}).get(family, {}).get("blurb", ""))


## What a family is in a matchup: its "name" and a short "hint".
func matchup(kind: String) -> Dictionary:
	return data.get("matchups", {}).get(kind, {"name": kind.capitalize(), "hint": ""})


## What a family is besides, such as undead: the same two texts.
func tag(id: String) -> Dictionary:
	return data.get("tags", {}).get(id, {"name": id.capitalize(), "hint": ""})


## What a family attacks with, such as lightning: "name" and "color".
func element(id: String) -> Dictionary:
	return data.get("elements", {}).get(id, {"name": id.capitalize(), "color": "#ffffff"})


## The name of an element or a material tag, such as rubber.
func material(id: String) -> String:
	return str(element(id)["name"] if data.get("elements", {}).has(id) else tag(id)["name"])


## The name of whatever a creature can be in a matchup: a kind, a tag or a material.
func mark(id: String) -> String:
	return str(matchup(id)["name"]) if data.get("matchups", {}).has(id) else material(id)


func family_style(family: String) -> String:
	return str(data.get("families", {}).get(family, {}).get("style", ""))


## Pictures of the title screen and menus by slot id ("menu_art").
func menu_art(slot: String) -> String:
	return str(data.get("menu_art", {}).get(slot, ""))


## Dimensions in the order menus list them ("family_order"), then any
## the list leaves out, in rule order.
func family_order(families: Array) -> Array:
	var out: Array = []
	for f in data.get("family_order", []):
		if families.has(f):
			out.append(f)
	for f in families:
		if not out.has(f):
			out.append(f)
	return out


func family_color(family: String) -> Color:
	return Color.html(str(data.get("families", {}).get(family, {}).get("color", "#cccccc")))


## Display name of a worker (the Artist is the only one).
func worker_name(_builder_id: String = "lead") -> String:
	return str(data.get("lead_builder", {}).get("name", Words.t("Lead builder")))


## Name, blurb and picture of an Artist skin, {} for an unknown one. A skin
## without a "sprite" looks like the plain Artist.
func artist_skin(id: String) -> Dictionary:
	return data.get("artist_skins", {}).get(id, {})


## What a player calls the Artist they painted, or just "Artist".
func artist_name(seat: int) -> String:
	var drawn := str(drawn_names.get("%d:lead" % seat, ""))
	return drawn if drawn != "" else worker_name("lead")


## Look of a worker: "sprite" and "sheet".
func worker(_builder_id: String = "lead") -> Dictionary:
	return data.get("lead_builder", {})


## Look of a painting under construction: an easel sheet whose frames go
## from blank canvas to finished (art/README.md).
func construction() -> Dictionary:
	return data.get("construction", {})


func map_name(map_id: String) -> String:
	return str(data.get("maps", {}).get(map_id, {}).get("name", map_id.capitalize()))


## The border of a hero's name plate and of its star on the minimap.
func hero_border() -> Color:
	return Color(str(data.get("hero_border", "#ffd24a")))


## A neutral monster's name, color and picture.
func monster(id: String) -> Dictionary:
	return data.get("monsters", {}).get(id, {"name": id.capitalize(), "color": "#cccccc"})


func sprite_height(kind: String, fallback: float) -> float:
	return float(data.get("sprite_height_tiles", {}).get(kind, fallback))


## A family's tower ("tower_witches_4", any tier) has one entry for all tiers.
func structure(structure_id: String) -> Dictionary:
	if not data.get("structures", {}).has(structure_id) and structure_id.get_slice("_", structure_id.get_slice_count("_") - 1).is_valid_int():
		structure_id = structure_id.substr(0, structure_id.rfind("_"))
	return data.get("structures", {}).get(structure_id, {"name": structure_id, "shape": "square", "size_tiles": 2})


func ground(key: String) -> Color:
	# Each side of the halfway line is in its team's color.
	if key.begins_with("line_") and _palette().has("teams"):
		return team_color(int(key.trim_prefix("line_")))
	return Color.html(str(skin(skin_id).get("ground", {}).get(key, data.get("ground", {}).get(key, "#777777"))))


func sounds() -> Dictionary:
	return data.get("sounds", {})
