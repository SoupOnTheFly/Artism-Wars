## Presentation catalog: names, colors and shapes for everything the player
## sees. Rules never read this file, and the game view never reads rule
## names for display. Swapping data/presentation/*.json (for example to the
## future player-drawn art set) changes the look without touching the rules.
extends RefCounted

const DEFAULT_PATH := "res://data/presentation/default.json"
## What player-made creatures can shoot.
const PROJECTILES_PATH := "res://data/presentation/projectiles.json"
## One look file per unlockable family, folded into `data` on load.
const FAMILIES_DIR := "res://data/presentation/families"
## One look file per map skin; its pictures are in art/skins/<id>/.
const SKINS_DIR := "res://data/presentation/skins"
const SKIN_ART := "res://art/skins/%s/%s.%s"

var data: Dictionary = {}
## Map skin id -> its look, and the skin of the current battlefield.
var skins: Dictionary = {}
var skin_id := ""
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
	return p


func load_from(path: String) -> void:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	data = parsed if typeof(parsed) == TYPE_DICTIONARY else {}


## Family files hold "family" (name, color, specialist, blurb), "units",
## "buildings", "abilities" and "hero_spells", keyed by the same ids as the
## rules.
func load_families(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for f in DirAccess.get_files_at(dir):
		if not f.ends_with(".json"):
			continue
		var d = JSON.parse_string(FileAccess.get_file_as_string("%s/%s" % [dir, f]))
		if typeof(d) != TYPE_DICTIONARY:
			push_error("Family look is not a JSON object: %s" % f)
			continue
		data["families"][f.trim_suffix(".json")] = d.get("family", {})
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
	for ext in ["png", "webp", "svg"]:
		var path := SKIN_ART % [id, slot, ext]
		if ResourceLoader.exists(path):
			return load(path) as Texture2D
	return null


func title() -> String:
	return str(data.get("title", "Untitled"))


func team_color(team: int) -> Color:
	return Color.html(str(data.get("teams", {}).get(str(team), {}).get("color", "#888888")))


func team_name(team: int) -> String:
	return str(data.get("teams", {}).get(str(team), {}).get("name", "Team %d" % (team + 1)))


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
	return str(data.get("presets", {}).get(id, id.capitalize()))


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


## Display name of a worker: the lead builder or a family's specialist.
func worker_name(builder_id: String) -> String:
	if builder_id == "lead":
		return str(data.get("lead_builder", {}).get("name", "Lead builder"))
	return str(data.get("families", {}).get(builder_id, {}).get("specialist", builder_id))


## Name, blurb and picture of an Artist skin, {} for an unknown one. A skin
## without a "sprite" looks like the plain Artist.
func artist_skin(id: String) -> Dictionary:
	return data.get("artist_skins", {}).get(id, {})


## What a player calls the Artist they painted, or just "Artist".
func artist_name(seat: int) -> String:
	var drawn := str(drawn_names.get("%d:lead" % seat, ""))
	return drawn if drawn != "" else worker_name("lead")


## Look of a worker: "sprite" for the Artist comes from lead_builder, for a
## specialist from its family's "specialist_sprite".
func worker(builder_id: String) -> Dictionary:
	if builder_id == "lead":
		return data.get("lead_builder", {})
	var fam: Dictionary = data.get("families", {}).get(builder_id, {})
	var look := {"name": fam.get("specialist", builder_id), "sprite": fam.get("specialist_sprite", "")}
	if fam.has("specialist_sheet"):
		look["sheet"] = fam["specialist_sheet"]
	return look


## Look of a painting under construction: an easel sheet whose frames go
## from blank canvas to finished (art/README.md).
func construction() -> Dictionary:
	return data.get("construction", {})


func map_name(map_id: String) -> String:
	return str(data.get("maps", {}).get(map_id, {}).get("name", map_id.capitalize()))


func sprite_height(kind: String, fallback: float) -> float:
	return float(data.get("sprite_height_tiles", {}).get(kind, fallback))


func structure(structure_id: String) -> Dictionary:
	return data.get("structures", {}).get(structure_id, {"name": structure_id, "shape": "square", "size_tiles": 2})


func ground(key: String) -> Color:
	return Color.html(str(skin(skin_id).get("ground", {}).get(key, data.get("ground", {}).get(key, "#777777"))))


func sounds() -> Dictionary:
	return data.get("sounds", {})
