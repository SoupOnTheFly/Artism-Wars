## A player can have several families of their own (Mike, Dec 26). All of them
## follow one family file: "copies" in it says how many there are, and the
## others are made here when the file is loaded. "custom_tank_1" of the family
## "custom" becomes "custom2_tank_1" of "custom2". The rule files and the
## looks are both read through this, so their ids always agree.
extends RefCounted


## The id of the n-th family; the first keeps the file's own.
static func id_of(family: String, n: int) -> String:
	return family if n <= 1 else "%s%d" % [family, n]


## Add the copies to `files` (family id -> parsed file). Abilities are shared
## by all copies, so they stay with the first.
static func expand(files: Dictionary) -> void:
	for fam in files.keys():
		for n in range(2, int(files[fam].get("copies", 1)) + 1):
			files[id_of(fam, n)] = _copy(fam, files[fam], n)


static func _copy(fam: String, file: Dictionary, n: int) -> Dictionary:
	var ids: Array = [fam]
	for part in ["units", "workshops", "buildings"]:
		ids.append_array(file.get(part, {}).keys())
	for side in file.get("heroes", {}):
		ids.append(file["heroes"][side]["id"])
	var swap := {}
	for id in ids:
		swap[id] = id_of(fam, n) + str(id).trim_prefix(fam)
	# Looks: a name and a color of its own.
	var look: Dictionary = file.get("family", {})
	var colors: Array = file.get("copy_colors", [])
	if look.has("name"):
		swap[look["name"]] = "%s %d" % [look["name"], n]
	if look.has("color") and not colors.is_empty():
		swap[look["color"]] = colors[(n - 2) % colors.size()]
	var out: Dictionary = _swapped(file, swap)
	out.erase("copies")
	out.erase("abilities")
	return out


static func _swapped(v: Variant, swap: Dictionary) -> Variant:
	if v is Dictionary:
		var out := {}
		for k in v:
			out[swap.get(k, k)] = _swapped(v[k], swap)
		return out
	if v is Array:
		return v.map(func(x): return _swapped(x, swap))
	return swap.get(v, v) if v is String else v
