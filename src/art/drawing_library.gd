## The player's drawings on this computer, one file each in
## user://drawings, and the family they make up (Mike, Dec 22): which
## drawing is which creature, saved beside them in my_family.json.
##
## my_family.json also holds the family's stat points. Files keep keys this
## build does not know, so an older build never strips them.
extends RefCounted

const DIR := "user://drawings"
const FAMILY_FILE := "my_family.json"
const RANKS := ["", " II", " III", " IV", " V"]
const Drawing := preload("res://src/art/drawing.gd")

## Where to keep the files; "" keeps drawings in memory (automated runs).
var dir := ""
## [{"id", "drawing", "file": Dictionary}], oldest first.
var items: Array = []
var family_name := ""
## Creature of the family (rule unit id) -> drawing id.
var slots: Dictionary = {}
## Creature -> its name (Mike, Dec 23). One without uses its drawing's name.
var unit_names: Dictionary = {}
## Painting -> stat -> points, for paintings moved off the base spread
## (cleaned by catalog.clean_points).
var points: Dictionary = {}
var _family_file: Dictionary = {}


func _init(p_dir: String = "") -> void:
	dir = p_dir
	if dir == "":
		return
	_load_family()
	if not DirAccess.dir_exists_absolute(dir):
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
		items.append({"id": f.trim_suffix(".json"), "drawing": drawing, "file": d})


func _family_path() -> String:
	return dir.get_base_dir().path_join(FAMILY_FILE)


func _load_family() -> void:
	if not FileAccess.file_exists(_family_path()):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(_family_path()))
	if not d is Dictionary:
		# Never overwrite a file we could not read: keep it for repair.
		DirAccess.rename_absolute(_family_path(), "%s.unreadable-%d" % [_family_path(), int(Time.get_unix_time_from_system())])
		push_warning("The saved family could not be read. It was set aside and a new one started.")
		return
	_family_file = d
	family_name = str(d.get("name", "")).substr(0, Drawing.NAME_MAX)
	var saved = d.get("slots", {})
	if saved is Dictionary:
		for u in saved:
			slots[str(u)] = str(saved[u])
	if d.get("unit_names") is Dictionary:
		for u in d["unit_names"]:
			unit_names[str(u)] = str(d["unit_names"][u]).substr(0, Drawing.NAME_MAX)
	if d.get("points") is Dictionary:
		points = d["points"]


func save_family() -> bool:
	if dir == "":
		return true
	_family_file["version"] = 1
	_family_file["name"] = family_name
	_family_file["slots"] = slots
	_family_file["unit_names"] = unit_names
	_family_file["points"] = points
	DirAccess.make_dir_recursive_absolute(_family_path().get_base_dir())
	return _write(_family_path(), _family_file)


## Add a drawing. It reaches the disk with its first `save`.
func add(drawing: RefCounted) -> Dictionary:
	var id := "%d" % int(Time.get_unix_time_from_system() * 1000.0)
	while not find(id).is_empty():
		id += "a"
	var it := {"id": id, "drawing": drawing, "file": {}}
	items.append(it)
	return it


func find(id: String) -> Dictionary:
	for it in items:
		if it["id"] == id:
			return it
	return {}


func save(it: Dictionary) -> bool:
	if dir == "":
		return true
	DirAccess.make_dir_recursive_absolute(dir)
	var d: Dictionary = it["file"]
	d["version"] = Drawing.VERSION
	d["name"] = it["drawing"].name
	d.erase("troops")   # 0.5.41 put drawings on other families' troops
	d["data"] = Marshalls.raw_to_base64(it["drawing"].to_bytes())
	return _write("%s/%s.json" % [dir, it["id"]], d)


## Written to a temporary file first, so a crash never leaves half a file.
func _write(path: String, d: Dictionary) -> bool:
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Could not save %s (error %d)." % [path, FileAccess.get_open_error()])
		return false
	f.store_string(JSON.stringify(d))
	f.close()
	return DirAccess.rename_absolute(path + ".tmp", path) == OK


func remove(it: Dictionary) -> void:
	items.erase(it)
	if in_family(it):
		for u in slots.keys():
			if slots[u] == it["id"]:
				slots.erase(u)
				unit_names.erase(u)
		save_family()
	var path := "%s/%s.json" % [dir, it["id"]]
	if dir != "" and FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


func in_family(it: Dictionary) -> bool:
	return slots.values().has(it["id"])


## Make a drawing one of the family's creatures, or empty its place ({}).
func put(unit_id: String, it: Dictionary) -> void:
	if it.is_empty():
		slots.erase(unit_id)
	else:
		slots[unit_id] = it["id"]
	save_family()


## Empty every place of a line. The drawings are kept.
func empty_line(line: Array) -> void:
	for u in line:
		slots.erase(u)
		unit_names.erase(u)
	save_family()


## Name one creature; "" takes its name away. A drawing used for nothing else
## is named along, for the Recent drawings menu.
func name_unit(unit_id: String, text: String) -> bool:
	var label := text.strip_edges()
	if label == "":
		unit_names.erase(unit_id)
	else:
		unit_names[unit_id] = label
	var it := find(str(slots.get(unit_id, "")))
	var ok := true
	if not it.is_empty() and slots.values().count(it["id"]) == 1:
		it["drawing"].name = label
		ok = save(it)
	return save_family() and ok


func has_own_name(unit_id: String) -> bool:
	return unit_names.has(unit_id) or _filled(unit_id)


## Creature -> name for a line, for those with a picture. Names a player
## gave are used as they are; the others take their drawing's name and count
## up: Bob, Bob II, Bob III.
func names(line: Array) -> Dictionary:
	var out := {}
	for u in line:
		var slot := shown_slot(line, u)
		if slot == "":
			continue
		if unit_names.has(u):
			out[u] = unit_names[u]
		else:
			out[u] = _next_name(str(unit_names.get(slot, find(slots[slot])["drawing"].name)).strip_edges(), out.values())
	return out


## The name itself, or with the next free number: after Bob II comes Bob III.
func _next_name(label: String, taken: Array) -> String:
	var n := 0
	for i in range(1, RANKS.size()):
		if label.ends_with(RANKS[i]):
			n = i
	var base := label.trim_suffix(RANKS[n])
	while label != "" and taken.has(base + RANKS[n]) and n < RANKS.size() - 1:
		n += 1
	return base + RANKS[n]


## The nearest drawing before a place of a line ({} when there is none).
func earlier(line: Array, at: int) -> Dictionary:
	for i in range(at - 1, -1, -1):
		if _filled(line[i]):
			return find(slots[line[i]])
	return {}


## The place whose drawing a creature shows: its own, else the nearest
## earlier stage of its line, else the first later one. "" when the whole
## line is empty. `line` is the "units" of catalog.drawn_lines().
func shown_slot(line: Array, unit_id: String) -> String:
	var at := line.find(unit_id)
	for i in range(at, -1, -1):
		if _filled(line[i]):
			return line[i]
	for i in range(at + 1, line.size()):
		if _filled(line[i]):
			return line[i]
	return ""


func _filled(unit_id: String) -> bool:
	var it := find(str(slots.get(unit_id, "")))
	return not it.is_empty() and not it["drawing"].is_empty()


## The family as shown in menus and matches, one entry per drawing:
## [{"units", "names", "data"}].
func looks(lines: Array) -> Array:
	var by_id := {}
	for l in lines:
		var line: Array = l["units"]
		var called := names(line)
		for u in called:
			var id: String = slots[shown_slot(line, u)]
			if not by_id.has(id):
				by_id[id] = {"units": [], "names": [], "data": find(id)["drawing"].to_bytes()}
			by_id[id]["units"].append(u)
			by_id[id]["names"].append(called[u])
	return by_id.values()
