## Presentation catalog: names, colors and shapes for everything the player
## sees. Rules never read this file, and the game view never reads rule
## names for display. Swapping data/presentation/*.json (for example to the
## future player-drawn art set) changes the look without touching the rules.
extends RefCounted

const DEFAULT_PATH := "res://data/presentation/default.json"

var data: Dictionary = {}


static func load_default() -> RefCounted:
	var p = load("res://src/ui/presentation.gd").new()
	p.load_from(DEFAULT_PATH)
	return p


func load_from(path: String) -> void:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	data = parsed if typeof(parsed) == TYPE_DICTIONARY else {}


func title() -> String:
	return str(data.get("title", "Untitled"))


func team_color(team: int) -> Color:
	return Color.html(str(data.get("teams", {}).get(str(team), {}).get("color", "#888888")))


func team_name(team: int) -> String:
	return str(data.get("teams", {}).get(str(team), {}).get("name", "Team %d" % (team + 1)))


func unit(unit_id: String) -> Dictionary:
	return data.get("units", {}).get(unit_id, {"name": unit_id, "shape": "circle", "radius_tiles": 0.5})


func building(building_id: String) -> Dictionary:
	return data.get("buildings", {}).get(building_id, {"name": building_id, "shape": "square"})


func structure(structure_id: String) -> Dictionary:
	return data.get("structures", {}).get(structure_id, {"name": structure_id, "shape": "square", "size_tiles": 2})


func ground(key: String) -> Color:
	return Color.html(str(data.get("ground", {}).get(key, "#777777")))
