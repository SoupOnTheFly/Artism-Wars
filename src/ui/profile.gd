## The player's own progress on this computer: Paint, unlocked families and
## the loadout (Mike, Dec 21). Saved in user://profile.json, separate from
## the settings. Prices and rewards come from the rule catalog
## (data/rules/progression.json).
##
## The profile is trusted: the host of a match only checks that a loadout
## is legal, not that its families were bought.
extends RefCounted

const Trophies := preload("res://src/ui/trophies.gd")
const FILE := "user://profile.json"

var catalog: RefCounted
## Where to save; "" keeps the profile in memory (automated runs, tests).
var path := ""
var paint := 0
## Families bought or picked, without the starters.
var unlocked: Array = []
var loadout: Array = []
## The player-made families that exist, from the drawing library.
var mine: Array = []
## Skins by kind (catalog.skins): kind -> the ones bought, and kind -> the
## one I chose. A chosen map skin is my vote before a match.
var skins: Dictionary = {}
var chosen: Dictionary = {}
## True until the free family of the first launch has been chosen.
var first_pick_open := true
## Whether the tutorial was ever opened, and whether it was finished.
var tutorial_seen := false
var tutorial_done := false
var matches := 0
var wins := 0
## Achievements and family mastery.
var trophies: RefCounted
## The most boss waves beaten in one match, by difficulty.
var best_waves: Dictionary = {}


func _init(p_catalog: RefCounted, p_path: String = "") -> void:
	catalog = p_catalog
	path = p_path
	trophies = Trophies.new(catalog)
	mine = catalog.progression["player_made"].slice(0, 1)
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
	var won = d.get("trophies")
	# A profile from before achievements: its matches and wins still count.
	trophies.from_dict(won if won is Dictionary else {"counts": {"matches": matches, "wins": wins}})
	var best = d.get("best_waves", {})
	if best is Dictionary:
		for level in best:
			best_waves[level] = int(best[level])
	first_pick_open = bool(d.get("first_pick_open", true))
	tutorial_seen = bool(d.get("tutorial_seen", false))
	tutorial_done = bool(d.get("tutorial_done", false))
	# Unknown ids stay in the list: a build without that family must not
	# cost the player their purchase.
	for f in _list(d, "unlocked"):
		if not unlocked.has(str(f)):
			unlocked.append(str(f))
	# As with families, unknown skins stay in the list.
	var bought = d.get("skins", {})
	var picked = d.get("chosen", {})
	if bought is Dictionary:
		for kind in bought:
			skins[kind] = _list(bought, kind).map(func(id): return str(id))
	if picked is Dictionary:
		for kind in picked:
			chosen[kind] = str(picked[kind])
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
	f.store_string(JSON.stringify({"paint": paint, "unlocked": unlocked, "loadout": loadout, "skins": skins, "chosen": chosen,
		"first_pick_open": first_pick_open, "matches": matches, "wins": wins, "best_waves": best_waves,
		"tutorial_seen": tutorial_seen, "tutorial_done": tutorial_done, "trophies": trophies.to_dict()}, "  "))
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
	return catalog.progression["starters"] + mine + _sellable().filter(func(f): return owns(f))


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


func skin_price(kind: String, id: String) -> int:
	return int(catalog.skins(kind).get(id, 0))


func owns_skin(kind: String, id: String) -> bool:
	return catalog.skins(kind).has(id) and (all_free() or skin_price(kind, id) == 0 or skins.get(kind, []).has(id))


func owned_skins(kind: String) -> Array:
	return catalog.skins(kind).keys().filter(func(id): return owns_skin(kind, id))


func buy_skin(kind: String, id: String) -> bool:
	if not catalog.skins(kind).has(id) or owns_skin(kind, id) or paint < skin_price(kind, id):
		return false
	paint -= skin_price(kind, id)
	(skins.get_or_add(kind, []) as Array).append(id)
	save()
	return true


## The skin I chose and still own, or "" for none.
func chosen_skin(kind: String) -> String:
	var id := str(chosen.get(kind, ""))
	return id if owns_skin(kind, id) else ""


func choose_skin(kind: String, id: String) -> void:
	chosen[kind] = id if owns_skin(kind, id) else ""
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


## The player's own families changed. One that is gone leaves the loadout: the
## first owned family that is not in it yet takes the slot, their own before
## the others. Returns whether the loadout changed.
func set_mine(families: Array) -> bool:
	mine = families.duplicate()
	var made: Array = catalog.progression["player_made"]
	var changed := false
	for i in loadout.size():
		if made.has(loadout[i]) and not mine.has(loadout[i]):
			loadout[i] = (mine + owned()).filter(func(f): return not loadout.has(f))[0]
			changed = true
	if changed:
		save()
	return changed


## Pay for a finished match ("win", "draw" or "loss"), with extra for a
## good "grade" (tally.gd). Returns {"base", "bonus"} in Paint.
func award(ticks: int, outcome: String, grade: String = "", waves: int = -1) -> Dictionary:
	var base: int = catalog.paint_reward(ticks, outcome, waves)
	var bonus: int = catalog.performance_bonus(base, grade)
	paint += base + bonus
	matches += 1
	if outcome == "win":
		wins += 1
	save()
	return {"base": base, "bonus": bonus}


## Count a finished match for achievements and mastery (trophies.gd), next to
## `award`. `did` is my seat's {"stats", "units"} from the tally. A match too
## short for Paint doesn't count. Returns {"mastery": the families' progress,
## "achievements": the new ones}. `waves` as in `award`.
func record_match(ticks: int, outcome: String, grade: String, did: Dictionary, waves: int = -1) -> Dictionary:
	var worth: int = catalog.paint_reward(ticks, outcome, waves)
	if worth <= 0:
		return {"mastery": [], "achievements": []}
	var grown: Array = trophies.finish_match(outcome, grade, did, worth, waves >= 0)
	return {"mastery": grown, "achievements": _reach()}


## Count something outside `record_match` for the achievements, a stat from
## achievements.json. Returns the achievements it reached.
func count(stat: String, amount: int = 1) -> Array:
	trophies.count(stat, amount)
	return _reach()


## New achievements pay their Paint once.
func _reach() -> Array:
	var fresh: Array = trophies.reach()
	for a in fresh:
		paint += int(a["paint"])
	save()
	return fresh


## Boss waves beaten in a match; true when that is a new best.
func note_waves(level: String, waves: int) -> bool:
	if waves <= int(best_waves.get(level, 0)):
		return false
	best_waves[level] = waves
	save()
	return true


## Someone who has never played and hasn't looked at the tutorial yet.
func is_new() -> bool:
	return matches == 0 and not tutorial_seen


func open_tutorial() -> void:
	tutorial_seen = true
	save()


## The tutorial's lessons are done: Paint for the first time, then nothing.
func finish_tutorial() -> int:
	if tutorial_done:
		return 0
	tutorial_done = true
	var got := int(catalog.progression.get("tutorial_paint", 0))
	paint += got
	save()
	return got
