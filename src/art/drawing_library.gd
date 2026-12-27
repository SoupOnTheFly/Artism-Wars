## The player's drawings on this computer, one PNG file each
## (drawing_file.gd) in a folder they can find: "Artism Wars Drawings" in
## their documents (Mike, Dec 23). The families the drawings make up (which
## drawing is which creature, and its stat points) are my_family.json in the
## game's own data folder. Drawings know their own id, so files may be
## renamed, copied and moved in from elsewhere.
##
## Files keep keys this build does not know, so an older build never strips
## them.
extends RefCounted

const Words := preload("res://src/text/words.gd")
const DATA_DIR := "user://"
## Where drawings were kept up to 0.5.49, as JSON. Also the place for them
## when the documents folder can't be used.
const OLD_DIR := "drawings"
const FOLDER := "Artism Wars Drawings"
const FAMILY_FILE := "my_family.json"
## The one everybody starts with, and the only one before 0.5.102.
const FIRST_FAMILY := "custom"
const RANKS := ["", " II", " III", " IV", " V"]
## Names Windows keeps for devices.
const RESERVED := ["CON", "PRN", "AUX", "NUL", "COM1", "COM2", "COM3", "COM4", "COM5", "COM6", "COM7", "COM8",
	"COM9", "LPT1", "LPT2", "LPT3", "LPT4", "LPT5", "LPT6", "LPT7", "LPT8", "LPT9"]
const Drawing := preload("res://src/art/drawing.gd")
const DrawingFile := preload("res://src/art/drawing_file.gd")

## The drawings folder; "" keeps drawings in memory (automated runs).
var dir := ""
var data_dir := ""
## [{"id", "drawing", "file": Dictionary, "path", "titled"}], oldest first.
## "path" is "" until the first save; "titled" is the name the file is
## called after.
var items: Array = []
## The player's families in the order they were made (Mike, Dec 26), by rule
## id. Creature and painting ids are different in each, so `slots`,
## `unit_names` and `points` hold them all side by side.
var families: Array = [FIRST_FAMILY]
## Family -> its name, for those that were given one.
var family_names: Dictionary = {}
## Creature of a family (rule unit id) -> drawing id.
var slots: Dictionary = {}
## Creature -> its name (Mike, Dec 23). One without uses its drawing's name.
var unit_names: Dictionary = {}
## Painting -> stat -> points, for paintings moved off the base spread
## (cleaned by catalog.clean_points).
var points: Dictionary = {}
var _family_file: Dictionary = {}
## Files in the folder that are no drawings: path -> time last changed.
var _skipped: Dictionary = {}


func _init(p_dir: String = "", p_data_dir: String = DATA_DIR) -> void:
	dir = p_dir
	data_dir = p_data_dir
	if dir == "":
		return
	_load_family()
	DirAccess.make_dir_recursive_absolute(dir)
	scan()
	_move_in_old()
	link_shots()


## The folder in the player's documents, made if needed. Phones have no such
## place a game may write to, and some computers guard theirs: then the
## game's own data folder.
static func player_folder() -> String:
	var own := ProjectSettings.globalize_path(DATA_DIR.path_join(OLD_DIR))
	var documents := "" if OS.has_feature("mobile") or OS.has_feature("web") else OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	if documents == "":
		return own
	var path := documents.path_join(FOLDER)
	DirAccess.make_dir_recursive_absolute(path)
	var probe := path.path_join(".write_test")
	var f := FileAccess.open(probe, FileAccess.WRITE)
	if f == null:
		push_warning("Can't write to %s, so drawings are kept in %s." % [path, own])
		return own
	f.close()
	DirAccess.remove_absolute(probe)
	return path


## Pick up the drawings in the folder that are not known yet. Pictures that
## are not drawings stay untouched; `open_file` can turn them into one.
func scan() -> void:
	if dir == "" or not DirAccess.dir_exists_absolute(dir):
		return
	var found: Array = []
	for f in DirAccess.get_files_at(dir):
		var path := dir.path_join(f)
		if f.get_extension().to_lower() != "png" or not at_path(path).is_empty():
			continue
		var changed := FileAccess.get_modified_time(path)
		if _skipped.get(path, -1) == changed:
			continue
		var info := DrawingFile.info_of(DrawingFile.read(path))
		var drawing := DrawingFile.drawing_of(info)
		if drawing == null:
			_skipped[path] = changed
			continue
		found.append({"id": str(info.get("id", "")).substr(0, 64), "drawing": drawing, "file": info, "path": path, "titled": drawing.name})
	# Of two files with one id, the one still called what the game called it
	# is the original. The copy gets an id that is the same every time.
	var original := func(it): return it["file"].get("saved_as", "") == it["path"].get_file()
	for it in found.filter(original) + found.filter(func(it): return not original.call(it)):
		var known := find(it["id"])
		if not known.is_empty() and known["path"] != "" and not FileAccess.file_exists(known["path"]):
			known["path"] = it["path"]   # renamed while the game runs
			continue
		if it["id"] == "" or not known.is_empty():
			it["id"] = "%s-%s" % [it["id"], it["path"].get_file().md5_text().left(8)]
		while not find(it["id"]).is_empty():
			it["id"] += "a"
		items.append(it)
	if not found.is_empty():
		_sort()
		link_shots()


func _sort() -> void:
	items.sort_custom(func(a, b): return a["id"] < b["id"])


## Bring drawings from the old place into the folder. The JSON files of older
## builds are set aside, not deleted.
func _move_in_old() -> void:
	var old := data_dir.path_join(OLD_DIR)
	if not DirAccess.dir_exists_absolute(old):
		return
	var same := _same(ProjectSettings.globalize_path(old), ProjectSettings.globalize_path(dir))
	for f in DirAccess.get_files_at(old):
		var path := old.path_join(f)
		var is_json := f.ends_with(".json")
		if not is_json and (same or not f.ends_with(".png")):
			continue
		var bytes := DrawingFile.read(path)
		var info := DrawingFile.parse(bytes.get_string_from_utf8()) if is_json else DrawingFile.info_of(bytes)
		var drawing := DrawingFile.drawing_of(info)
		if drawing == null:
			push_warning("Skipped a drawing that could not be read: %s" % path)
			continue
		var id: String = f.trim_suffix(".json") if is_json else str(info.get("id", ""))
		if find(id).is_empty():
			var it := {"id": id, "drawing": drawing, "file": info, "path": "", "titled": drawing.name}
			items.append(it)
			if not save(it):
				continue   # still usable now, and tried again next time
		if is_json:
			DirAccess.make_dir_recursive_absolute(old.path_join("moved"))
			DirAccess.rename_absolute(path, old.path_join("moved").path_join(f))
		else:
			DirAccess.remove_absolute(path)
	_sort()


func _family_path() -> String:
	return data_dir.path_join(FAMILY_FILE)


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
	# Up to 0.5.101 there was one family, with its name under "name".
	if d.get("family_names") is Dictionary:
		for f in d["family_names"]:
			family_names[str(f)] = str(d["family_names"][f]).substr(0, Drawing.NAME_MAX)
	elif str(d.get("name", "")) != "":
		family_names[FIRST_FAMILY] = str(d["name"]).substr(0, Drawing.NAME_MAX)
	if d.get("families") is Array and not d["families"].is_empty():
		families = []
		for f in d["families"]:
			if not families.has(str(f)):
				families.append(str(f))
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
	_family_file["name"] = family_names.get(FIRST_FAMILY, "")   # for older builds
	_family_file["families"] = families
	_family_file["family_names"] = family_names
	_family_file["slots"] = slots
	_family_file["unit_names"] = unit_names
	_family_file["points"] = points
	DirAccess.make_dir_recursive_absolute(_family_path().get_base_dir())
	return _write(_family_path(), JSON.stringify(_family_file).to_utf8_buffer())


## Add a drawing. It reaches the disk with its first `save`.
func add(drawing: RefCounted) -> Dictionary:
	var id := "%d" % int(Time.get_unix_time_from_system() * 1000.0)
	while not find(id).is_empty():
		id += "a"
	var it := {"id": id, "drawing": drawing, "file": {}, "path": "", "titled": drawing.name}
	items.append(it)
	return it


func find(id: String) -> Dictionary:
	for it in items:
		if it["id"] == id:
			return it
	return {}


func at_path(path: String) -> Dictionary:
	for it in items:
		if it["path"] != "" and _same(it["path"], path):
			return it
	return {}


## The file is called after the drawing, and follows when that gets a new name.
func save(it: Dictionary) -> bool:
	if dir == "":
		return true
	DirAccess.make_dir_recursive_absolute(dir)
	var path: String = it["path"]
	var stem := _stem(it["drawing"].name)
	if path == "" or stem.nocasecmp_to(_stem(it["titled"])) != 0 \
			and stem.nocasecmp_to(path.get_file().get_basename()) != 0:
		path = _free_path(it["drawing"].name)
	return _save_to(it, path)


func _encode(it: Dictionary, path: String) -> PackedByteArray:
	var d: Dictionary = it["file"]
	d["id"] = it["id"]
	d["saved_as"] = path.get_file()
	d.erase("troops")   # 0.5.41 put drawings on other families' troops
	return DrawingFile.encode(it["drawing"], d)


## Whether a path is in the drawings folder.
func holds(path: String) -> bool:
	return dir != "" and _same(path.get_base_dir(), dir)


## What to suggest when the player saves a drawing.
func file_name(it: Dictionary) -> String:
	return it["path"].get_file() if it["path"] != "" else _stem(it["drawing"].name) + ".png"


## Write a drawing's file at this path, and clear away the one it had.
func _save_to(it: Dictionary, path: String) -> bool:
	if not _write(path, _encode(it, path)):
		return false
	if it["path"] != "" and not _same(it["path"], path) and FileAccess.file_exists(it["path"]):
		DirAccess.remove_absolute(it["path"])
	it["path"] = path
	it["titled"] = it["drawing"].name
	return true


## Save under a file name the player picked, like Paint's "Save as". In the
## drawings folder that is a drawing of its own (a nameless one just gets its
## name), and picking another drawing's file replaces that drawing. Anywhere
## else it is a copy to keep or send. Returns the drawing to go on with, or
## {} when it could not be saved. `now` is the drawing with changes the player
## has not saved yet; only the file that is written gets them.
func save_as(it: Dictionary, picked: String, now: RefCounted = it["drawing"]) -> Dictionary:
	var path := picked
	if path.get_extension().to_lower() != "png":
		path += ".png"
		if FileAccess.file_exists(path):   # nobody agreed to replace this one
			path = _free_path(path.get_file().get_basename(), path.get_base_dir())
	if it["path"] != "" and _same(it["path"], path):
		var last: RefCounted = it["drawing"]
		it["drawing"] = now.copy()
		if save(it):
			return it
		it["drawing"] = last
		return {}
	if not holds(path):
		var copy := {"id": it["id"], "drawing": now, "file": it["file"].duplicate()}
		return it if _write(path, _encode(copy, path)) else {}
	var called := path.get_file().get_basename().substr(0, Drawing.NAME_MAX)
	var other := at_path(path)
	if not other.is_empty():
		if other["drawing"].flies != it["drawing"].flies:
			return {}   # a creature must not become a projectile
		var kept: String = other["drawing"].name
		var before: RefCounted = other["drawing"]
		other["drawing"] = now.copy()
		other["drawing"].name = kept
		if not save(other):
			other["drawing"] = before
			return {}
		if other["drawing"].flies:
			save_shooters(other)
		return other
	if it["path"] == "" or now.name.strip_edges() == "":
		var last: RefCounted = it["drawing"]
		it["drawing"] = now.copy()
		it["drawing"].name = called
		if not _save_to(it, path):
			it["drawing"] = last
			return {}
		return it
	var next := add(now.copy())
	next["drawing"].name = called
	if not _save_to(next, path):
		items.erase(next)
		return {}
	return next


## The drawing in a file the player picked: one of theirs, or a new one with
## the file's drawing or picture on it. {} when it holds neither.
func open_file(path: String) -> Dictionary:
	scan()
	var it := at_path(path)
	if not it.is_empty():
		return it
	var bytes := DrawingFile.read(path)
	var info := DrawingFile.info_of(bytes)
	var drawing := DrawingFile.drawing_of(info)
	if drawing == null:
		drawing = DrawingFile.picture(bytes)
		if drawing == null:
			return {}
		drawing.name = path.get_file().get_basename().substr(0, Drawing.NAME_MAX)
	it = add(drawing)
	if not save(it):
		items.erase(it)
		return {}
	link_shots()
	return it


## A file name in the folder that nothing uses yet: Bob.png, Bob 2.png.
func _free_path(title: String, folder: String = dir) -> String:
	var stem := _stem(title)
	var path := folder.path_join(stem + ".png")
	var n := 2
	while FileAccess.file_exists(path) or not at_path(path).is_empty():
		path = folder.path_join("%s %d.png" % [stem, n])
		n += 1
	return path


## A drawing's name as a file name every system accepts.
static func _stem(title: String) -> String:
	var s := ""
	for i in title.length():
		if title.unicode_at(i) >= 32:
			s += title[i]
	s = s.validate_filename().strip_edges().lstrip(".").rstrip(". ")
	if s == "":
		return Words.t("Drawing")
	return s + "_" if s.get_slice(".", 0).strip_edges().to_upper() in RESERVED else s


static func _same(a: String, b: String) -> bool:
	a = a.simplify_path()
	b = b.simplify_path()
	return a.nocasecmp_to(b) == 0 if OS.has_feature("windows") or OS.has_feature("macos") else a == b


## Written to a temporary file first, so a crash never leaves half a file.
func _write(path: String, bytes: PackedByteArray) -> bool:
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Could not save %s (error %d)." % [path, FileAccess.get_open_error()])
		return false
	var stored := f.store_buffer(bytes)
	f.close()
	if stored and DirAccess.rename_absolute(path + ".tmp", path) == OK:
		return true
	DirAccess.remove_absolute(path + ".tmp")
	return false


func remove(it: Dictionary) -> void:
	if it["drawing"].flies:
		for s in shooters(it):
			use_shot(s, "bolt")
			_save_painted(s)
	items.erase(it)
	if in_family(it):
		for u in slots.keys():
			if slots[u] == it["id"]:
				slots.erase(u)
				unit_names.erase(u)
		save_family()
	if it["path"] != "" and FileAccess.file_exists(it["path"]):
		DirAccess.remove_absolute(it["path"])


# --- projectiles ------------------------------------------------------------------
# The player's own projectiles are drawings too, with `flies` set. A creature
# carries a copy of the one it shoots, so it can travel alone; `shot_id`
# says which one, and the projectile's own file has the last word.

func creatures() -> Array:
	return items.filter(func(it): return not it["drawing"].flies)


func projectiles() -> Array:
	return items.filter(func(it): return it["drawing"].flies)


## The creatures that shoot a projectile.
func shooters(p: Dictionary) -> Array:
	return creatures().filter(func(it): return it["drawing"].shot_id == p["id"])


## A new, empty projectile.
func add_projectile() -> Dictionary:
	var d := Drawing.new()
	d.flies = true
	var taken := projectiles().map(func(it): return it["drawing"].name)
	var n := 1
	while taken.has(Words.t("Projectile %d", n)):
		n += 1
	d.name = Words.t("Projectile %d", n)
	return add(d)


## Give a creature a ready-made projectile, or with "drawn" the player's `p`.
func use_shot(it: Dictionary, shot: String, p: Dictionary = {}) -> void:
	var d: RefCounted = it["drawing"]
	d.shot = shot
	d.shot_id = p.get("id", "")
	d.shot_art = null
	d.shot_spin = false
	if not p.is_empty():
		d.shot_spin = p["drawing"].shot_spin
		if not p["drawing"].is_empty():
			d.shot_art = p["drawing"].art.duplicate()


## Hand a changed projectile to its creatures. Their files follow with
## save_shooters, or the next time the game starts.
func sync_shot(p: Dictionary) -> void:
	for it in shooters(p):
		use_shot(it, "drawn", p)


func save_shooters(p: Dictionary) -> bool:
	sync_shot(p)
	var ok := true
	for it in shooters(p):
		ok = _save_painted(it) and ok
	return ok


## A sheet nobody has painted on yet gets no file.
func _save_painted(it: Dictionary) -> bool:
	return it["path"] == "" and it["drawing"].is_empty() or save(it)


## Match creatures with their projectiles. One that carries a projectile
## without a file of its own (drawn before 0.5.74, or by a friend) puts it
## among the player's projectiles.
func link_shots() -> void:
	for it in creatures():
		var d: RefCounted = it["drawing"]
		var p := find(d.shot_id)
		if not p.is_empty() and p["drawing"].flies:
			use_shot(it, "drawn", p)
			continue
		if d.shot_art == null or not d.shot_art.get_used_rect().has_area():
			if d.shot == "drawn":
				use_shot(it, "bolt")
			continue
		var same := projectiles().filter(func(o): return o["drawing"].shot_spin == d.shot_spin and o["drawing"].art.get_data() == d.shot_art.get_data())
		if not same.is_empty():
			p = same[0]
		else:
			var free: bool = d.shot_id != "" and p.is_empty()
			p = add_projectile()
			if free:
				p["id"] = d.shot_id
			p["drawing"].art = d.shot_art.duplicate()
			p["drawing"].shot_spin = d.shot_spin
			save(p)
		if d.shot == "drawn":
			use_shot(it, "drawn", p)
		else:
			use_shot(it, d.shot)
		save(it)
	_sort()


## The families this build knows, of `ids` (the catalog's "player_made").
## There is always one.
func mine(ids: Array) -> Array:
	var known := families.filter(func(f): return ids.has(f))
	return known if not known.is_empty() else ids.slice(0, 1)


## Start another family under the first free id of `ids` (the catalog's
## "player_made"). Returns its id, or "" when all are taken.
func add_family(ids: Array) -> String:
	for f in ids:
		if not families.has(f):
			families.append(f)
			save_family()
			return f
	return ""


## Take a family away, with the places, names and points of its lines
## (catalog.drawn_lines). The drawings are kept, and so is the last family.
func remove_family(family: String, lines: Array) -> bool:
	if families.size() < 2 or not families.has(family):
		return false
	families.erase(family)
	family_names.erase(family)
	for l in lines:
		points.erase(l["building"])
		for u in l["units"]:
			slots.erase(u)
			unit_names.erase(u)
	return save_family()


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


## The name a place would get for a copy of the drawing before it.
func name_after(line: Array, at: int) -> String:
	var before := line.slice(0, at)
	var called := names(before)
	return _next_name(str(called[shown_slot(before, before[-1])]), called.values())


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


## The families as shown in menus and matches, one entry per drawing:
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
