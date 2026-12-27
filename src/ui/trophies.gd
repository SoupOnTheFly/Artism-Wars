## Achievements and family mastery (Mike, Dec 27): what the player did over
## all matches, which achievements that reached, and how far they are with
## every family. Part of the saved profile (profile.gd). What there is to
## reach is data/rules/achievements.json; this file only counts.
extends RefCounted

var catalog: RefCounted
## Stat -> number (achievements.json "stats"). "streak" is the current one.
var counts: Dictionary = {}
## Ids of the achievements reached.
var done: Array = []
## Family -> mastery points; see catalog.mastery_family.
var points: Dictionary = {}


func _init(p_catalog: RefCounted) -> void:
	catalog = p_catalog


func to_dict() -> Dictionary:
	return {"counts": counts, "done": done, "mastery": points}


## Ids this build doesn't know stay, as with families: nothing earned is lost.
func from_dict(d: Dictionary) -> void:
	counts = _numbers(d.get("counts"))
	points = _numbers(d.get("mastery"))
	done = []
	var saved = d.get("done")
	for id in saved if saved is Array else []:
		if not done.has(str(id)):
			done.append(str(id))


static func _numbers(v) -> Dictionary:
	var out := {}
	if v is Dictionary:
		for k in v:
			if v[k] is float or v[k] is int:
				out[str(k)] = maxi(int(v[k]), 0)
	return out


## Note something for the achievements: "sum" stats add up, "best" ones keep
## the highest.
func count(stat: String, amount: int) -> void:
	var kind := str(catalog.achievements["stats"].get(stat, ""))
	if kind == "":
		push_error("Unknown statistic %s: add it to achievements.json" % stat)
	elif amount > 0:
		var had := int(counts.get(stat, 0))
		counts[stat] = had + amount if kind == "sum" else maxi(had, amount)


## Count a finished match. `did` is this seat's part of the tally: {"stats",
## "units"} (tally.gd seats and units). `worth` is the mastery points for
## every family whose troops did something. Returns the families' progress:
## [{family, gained, before, level}], `before` being the old level.
func finish_match(outcome: String, grade: String, did: Dictionary, worth: int, against_waves: bool = false) -> Array:
	count("matches", 1)
	if outcome == "win":
		count("wins", 1)
		counts["streak"] = int(counts.get("streak", 0)) + 1
		count("best_streak", counts["streak"])
	elif not against_waves:   # endless waves can only be lost
		counts["streak"] = 0
	if grade == "mvp":
		count("mvps", 1)
	var stats: Dictionary = did.get("stats", {})
	for key in stats:
		if catalog.achievements["stats"].has(key):
			count(key, int(stats[key]))
	count("best_kills", int(stats.get("kills", 0)))
	var out: Array = []
	var units: Dictionary = did.get("units", {})
	var fought := {}
	for id in units:
		if catalog.assaults["heroes"]["roster"].has(id):
			count("hero_kills", int(units[id].get("kills", 0)))
		# A troop that was sent out but never met anybody doesn't count.
		if units[id].keys().any(func(k): return k != "troops"):
			fought[catalog.mastery_family(catalog.family_of(id))] = true
	fought.erase("")
	for f in fought:
		var before := level(f)
		points[f] = int(points.get(f, 0)) + worth
		out.append({"family": f, "gained": worth, "before": before, "level": level(f)})
	if outcome == "win" and fought.keys().any(func(f): return catalog.progression["player_made"].has(f)):
		count("own_wins", 1)
	var levels: Array = points.keys().map(func(f): return level(f))
	count("mastery_level", levels.max() if not levels.is_empty() else 0)
	count("families_level_3", levels.filter(func(n): return n >= 3).size())
	return out


## Mark every achievement whose goal is met and return the new ones.
func reach() -> Array:
	var fresh: Array = catalog.achievements["achievements"].filter(func(a): return not done.has(a["id"]) and value(a) >= a["goal"])
	for a in fresh:
		done.append(a["id"])
	return fresh


## How far an achievement is, at most its goal.
func value(a: Dictionary) -> int:
	return mini(int(counts.get(a["stat"], 0)), int(a["goal"]))


func family_points(family: String) -> int:
	return int(points.get(catalog.mastery_family(family), 0))


## Mastery level of a family, 0 before the first.
func level(family: String) -> int:
	return catalog.mastery_level(family_points(family))


## The levels of these families, for the match settings.
func levels_of(families: Array) -> Dictionary:
	var out := {}
	for f in families:
		if level(f) > 0:
			out[f] = level(f)
	return out


## Points from the start of the current level to the next: [have, need],
## or [] at the last level.
func to_next(family: String) -> Array:
	var levels: Array = catalog.achievements["mastery"]
	var n := level(family)
	if n >= levels.size():
		return []
	var from: int = levels[n - 1]["points"] if n > 0 else 0
	return [family_points(family) - from, int(levels[n]["points"]) - from]
