## The player's own progress on this computer: Paint, unlocked families and
## the loadout (Mike, Dec 21). Saved in user://profile.json, separate from
## the settings. Prices and rewards come from the rule catalog
## (data/rules/progression.json).
##
## The profile is trusted: the host of a match only checks that a loadout
## is legal, not that its families were bought.
extends RefCounted

const FILE := "user://profile.json"

var catalog: RefCounted
## Where to save; "" keeps the profile in memory (automated runs, tests).
var path := ""
var paint := 0
## Families bought or picked, without the starters.
var unlocked: Array = []
var loadout: Array = []
## Map skins bought, and the one I vote for before a match ("" for none).
var skins: Array = []
var skin_vote := ""
## True until the free family of the first launch has been chosen.
var first_pick_open := true
var matches := 0
var wins := 0


func _init(p_catalog: RefCounted, p_path: String = "") -> void:
	catalog = p_catalog
	path = p_path
	loadout = catalog.clean_loadout([])
	if path != "":
		_load()


func _load() -> void:
	if not FileAccess.file_exists(path):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(d) != TYPE_DICTIONARY:
		# Never overwrite a file we could not read: keep it for repair.
		DirAccess.rename_absolute(path, "%s.unreadable-%d" % [path, int(Time.get_unix_time_from_system())])
		push_warning("The saved profile could not be read. It was set aside and a new one started.")
		return
	paint = maxi(int(d.get("paint", 0)), 0)
	matches = int(d.get("matches", 0))
	wins = int(d.get("wins", 0))
	first_pick_open = bool(d.get("first_pick_open", true))
	# Unknown ids stay in the list: a build without that family must not
	# cost the player their purchase.
	for f in _list(d, "unlocked"):
		if not unlocked.has(str(f)):
			unlocked.append(str(f))
	for id in _list(d, "skins"):
		if not skins.has(str(id)):
			skins.append(str(id))
	skin_vote = str(d.get("skin_vote", ""))
	if not owns_skin(skin_vote):
		skin_vote = ""
	loadout = catalog.clean_loadout(_list(d, "loadout").filter(func(f): return owns(str(f))))


static func _list(d: Dictionary, key: String) -> Array:
	var v = d.get(key, [])
	return v if v is Array else []


## Written to a temporary file first, so a crash never leaves half a file.
func save() -> bool:
	if path == "":
		return true
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Could not save the profile (error %d)." % FileAccess.get_open_error())
		return false
	f.store_string(JSON.stringify({"paint": paint, "unlocked": unlocked, "loadout": loadout, "skins": skins, "skin_vote": skin_vote,
		"first_pick_open": first_pick_open, "matches": matches, "wins": wins}, "  "))
	f.close()
	return DirAccess.rename_absolute(path + ".tmp", path) == OK


## True in test builds: every family is open to everyone.
func all_free() -> bool:
	return bool(catalog.progression["all_free"])


func owns(family: String) -> bool:
	return (all_free() and catalog.families.has(family)) or catalog.progression["player_made"].has(family) or catalog.progression["starters"].has(family) or unlocked.has(family)


func price(family: String) -> int:
	return int(catalog.progression["prices"].get(family, 0))


## Families this player owns: starters, my own drawings, then the rest.
func owned() -> Array:
	return catalog.progression["starters"] + catalog.progression["player_made"] + _sellable().filter(func(f): return owns(f))


## Families still for sale, by id.
func for_sale() -> Array:
	return _sellable().filter(func(f): return not owns(f))


func _sellable() -> Array:
	var out: Array = catalog.progression["prices"].keys()
	out.sort()
	return out


## Every family costs the same, so any of them can be the free one.
func first_pick_options() -> Array:
	return for_sale()


## The free family of the first launch.
func pick_first(family: String) -> bool:
	if not first_pick_open or not first_pick_options().has(family):
		return false
	first_pick_open = false
	unlocked.append(family)
	save()
	return true


func buy(family: String) -> bool:
	if owns(family) or price(family) <= 0 or paint < price(family):
		return false
	paint -= price(family)
	unlocked.append(family)
	save()
	return true


func owns_skin(id: String) -> bool:
	return catalog.progression["skins"].has(id) and (all_free() or skin_price(id) == 0 or skins.has(id))


func skin_price(id: String) -> int:
	return int(catalog.progression["skins"].get(id, 0))


func owned_skins() -> Array:
	return catalog.progression["skins"].keys().filter(func(id): return owns_skin(id))


func buy_skin(id: String) -> bool:
	if not catalog.progression["skins"].has(id) or owns_skin(id) or paint < skin_price(id):
		return false
	paint -= skin_price(id)
	skins.append(id)
	save()
	return true


## Remember the skin I want. In a lobby this may be a friend's skin, which
## is then only good for that lobby.
func vote_skin(id: String) -> void:
	skin_vote = id if owns_skin(id) else ""
	save()


## Put a family in a loadout slot. One already in another slot trades
## places, so the loadout always holds different families.
func set_slot(slot: int, family: String) -> bool:
	if slot < 0 or slot >= loadout.size() or not owns(family) or not catalog.families.has(family):
		return false
	var was := loadout.find(family)
	if was >= 0:
		loadout[was] = loadout[slot]
	loadout[slot] = family
	save()
	return true


## Pay for a finished match ("win", "draw" or "loss"), with extra for a
## good "grade" (tally.gd). Returns {"base", "bonus"} in Paint.
func award(ticks: int, outcome: String, grade: String = "") -> Dictionary:
	var base: int = catalog.paint_reward(ticks, outcome)
	var bonus: int = catalog.performance_bonus(base, grade)
	paint += base + bonus
	matches += 1
	if outcome == "win":
		wins += 1
	save()
	return {"base": base, "bonus": bonus}
