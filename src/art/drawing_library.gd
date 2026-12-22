## The player's drawings on this computer, one file each in
## user://drawings, and which troops wear them.
##
## A file keeps keys this build does not know (stats for player-made
## families are planned), so an older build never strips them.
extends RefCounted

const DIR := "user://drawings"
const Drawing := preload("res://src/art/drawing.gd")

## Where to keep the files; "" keeps drawings in memory (automated runs).
var dir := ""
## [{"id", "drawing", "troops": [unit ids], "file": Dictionary}], oldest first.
var items: Array = []


func _init(p_dir: String = "") -> void:
	dir = p_dir
	if dir == "" or not DirAccess.dir_exists_absolute(dir):
		return
	var names := Array(DirAccess.get_files_at(dir)).filter(func(f): return f.ends_with(".json"))
	names.sort()
	for f in names:
		var d = JSON.parse_string(FileAccess.get_file_as_string("%s/%s" % [dir, f]))
		var drawing = null
		if d is Dictionary:
			drawing = Drawing.from_bytes(Marshalls.base64_to_raw(str(d.get("data", ""))))
		if drawing == null:
			push_warning("Skipped a drawing that could not be read: %s" % f)
			continue
		drawing.name = str(d.get("name", "")).substr(0, Drawing.NAME_MAX)
		var troops = d.get("troops", [])
		items.append({"id": f.trim_suffix(".json"), "drawing": drawing, "file": d,
			"troops": troops.map(func(u): return str(u)) if troops is Array else []})


## Add a drawing. It reaches the disk with its first `save`.
func add(drawing: RefCounted) -> Dictionary:
	var id := "%d" % int(Time.get_unix_time_from_system() * 1000.0)
	while not find(id).is_empty():
		id += "a"
	var it := {"id": id, "drawing": drawing, "troops": [], "file": {}}
	items.append(it)
	return it


func find(id: String) -> Dictionary:
	for it in items:
		if it["id"] == id:
			return it
	return {}


## Written to a temporary file first, so a crash never leaves half a file.
func save(it: Dictionary) -> bool:
	if dir == "":
		return true
	DirAccess.make_dir_recursive_absolute(dir)
	var d: Dictionary = it["file"]
	d["version"] = Drawing.VERSION
	d["name"] = it["drawing"].name
	d["troops"] = it["troops"]
	d["data"] = Marshalls.raw_to_base64(it["drawing"].to_bytes())
	var path := "%s/%s.json" % [dir, it["id"]]
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Could not save the drawing (error %d)." % FileAccess.get_open_error())
		return false
	f.store_string(JSON.stringify(d))
	f.close()
	return DirAccess.rename_absolute(path + ".tmp", path) == OK


func remove(it: Dictionary) -> void:
	items.erase(it)
	var path := "%s/%s.json" % [dir, it["id"]]
	if dir != "" and FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


## The drawing a troop wears, or {}.
func worn_by(unit_id: String) -> Dictionary:
	for it in items:
		if it["troops"].has(unit_id):
			return it
	return {}


## Dress troops in a drawing (or undress them). A troop wears one at a time.
func wear(it: Dictionary, unit_ids: Array, on: bool) -> void:
	for other in items:
		var had: int = other["troops"].size()
		if other == it and on:
			for u in unit_ids:
				if not other["troops"].has(u):
					other["troops"].append(u)
		elif other == it or on:
			other["troops"] = other["troops"].filter(func(u): return not unit_ids.has(u))
		if other["troops"].size() != had:
			save(other)


## What to show in a match: [{"units", "data"}] for troops that exist in
## `known`, skipping blank drawings.
func for_match(known: Dictionary) -> Array:
	var out: Array = []
	for it in items:
		var units: Array = it["troops"].filter(func(u): return known.has(u))
		if not units.is_empty() and not it["drawing"].is_empty():
			out.append({"units": units, "data": it["drawing"].to_bytes()})
	return out
