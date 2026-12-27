## Boss waves (Mike, Dec 27): a co-op match against waves of creatures with
## giant bosses, instead of an enemy team. Everything comes from
## data/rules/waves.json. The match settings carry "waves": {"level", "count"}
## and one seat of kind "waves" on team 1, which owns the creatures and never
## gives an order. All that changes is in state["waves"], so hashes, replays
## and rejoining work as in any other match.
##
## state["waves"]: number (the latest wave), cleared (waves beaten), total
## (0 for endless), next_tick (when the next one comes, -1 for no more),
## queue (waves with creatures still to walk in, as [wave, how many are in]).
extends RefCounted

const DEFENDERS := 0
const ATTACKERS := 1

var rules: Dictionary
var level: Dictionary
var total := 0
var seat_id := -1
var players := 1
## The families that come, in this match's order.
var families: Array = []
## Wave -> its roster, once it was needed.
var _rosters: Dictionary = {}
## Road position where the defenders wait, and the last one they go after.
var hold_pos := 0
var leash_pos := 0


func _init(catalog: RefCounted, settings: Dictionary, length: int) -> void:
	rules = catalog.waves
	var want: Dictionary = settings["waves"]
	level = rules["levels"].get(str(want.get("level", "")), rules["levels"][rules["default_level"]])
	total = maxi(int(want.get("count", rules["default_count"])), 0)
	players = settings["seats"].filter(func(s): return int(s["team"]) == DEFENDERS).size()
	for s in settings["seats"]:
		if str(s.get("kind", "")) == "waves":
			seat_id = int(s["seat"])
	hold_pos = length * int(rules["hold_pct"]) / 100
	leash_pos = mini(hold_pos + int(rules["leash_units"]), length * 3 / 4)
	families = catalog.distinct_families().filter(func(f): return not catalog.progression["player_made"].has(f))
	families.sort()
	# Shuffled with a stream of its own, the same on every computer.
	var x := (int(settings.get("seed", 1)) * 48271 + 11) & 0x7fffffff
	for i in range(families.size() - 1, 0, -1):
		x = (x * 1103515245 + 12345) & 0x7fffffff
		var k := (x >> 8) % (i + 1)
		var f = families[i]
		families[i] = families[k]
		families[k] = f


func start_state(first_tick: int) -> Dictionary:
	return {"number": 0, "cleared": 0, "total": total, "next_tick": first_tick + int(rules["first_ticks"]), "queue": []}


# --- what comes ------------------------------------------------------------------

func family_of(wave: int) -> String:
	return families[(wave - 1) % families.size()]


func is_last(wave: int) -> bool:
	return total > 0 and wave >= total


func has_boss(wave: int) -> bool:
	return wave % int(rules["boss"]["every"]) == 0 or is_last(wave)


## The heroes that come as giants in this wave.
func bosses(catalog: RefCounted, wave: int) -> Array:
	if not has_boss(wave):
		return []
	var pair: Array = catalog.heroes_of([family_of(wave)])
	if is_last(wave):
		return pair
	return [pair[(wave / int(rules["boss"]["every"]) + 1) % pair.size()]]


func tier_of(wave: int) -> int:
	return 1 + (wave - 1) / int(rules["troops"]["tier_every"])


func troop_count(wave: int) -> int:
	var tr: Dictionary = rules["troops"]
	return maxi((int(tr["first"]) + int(tr["more"]) * (wave - 1)) * players * int(level["troops_pct"]) / 100, 1)


## Health of each boss in this wave.
func boss_hp(wave: int) -> int:
	var b: Dictionary = rules["boss"]
	var hp := (int(b["hp"]) + int(b["hp_more"]) * _bosses_before(wave)) * players * int(level["boss_pct"]) / 100
	return hp * int(b["pair_pct"]) / 100 if is_last(wave) else hp


func _bosses_before(wave: int) -> int:
	return maxi((wave - 1) / int(rules["boss"]["every"]), 0)


## Everything in a wave, in the order it walks in: [unit id, tier], and
## [hero id, 0] for a boss. The bosses come behind the first half.
func roster(catalog: RefCounted, wave: int) -> Array:
	if _rosters.has(wave):
		return _rosters[wave]
	var out: Array = []
	var family := family_of(wave)
	var tier := tier_of(wave)
	var mix: Array = rules["troops"]["mix"]
	for i in troop_count(wave):
		var id := ""
		for uid in catalog.line_of(catalog.painting_of(family, mix[i % mix.size()])):
			if id == "" or int(catalog.units[uid]["tier"]) <= tier:
				id = uid
		out.append([id, tier])
	for id in bosses(catalog, wave):
		out.insert(out.size() / 2, [id, 0])
	_rosters[wave] = out
	return out


## Creatures that still have to walk in.
func waiting(catalog: RefCounted, w: Dictionary) -> int:
	var n := 0
	for q in w["queue"]:
		n += roster(catalog, int(q[0])).size() - int(q[1])
	return n


# --- each tick --------------------------------------------------------------------

## Bring creatures in, start waves and notice beaten ones. Runs at the end
## of a tick, after the fallen are gone. True once the last one is beaten.
func step(sim: RefCounted, t: int) -> bool:
	var w: Dictionary = sim.state["waves"]
	var alive := 0
	for u in sim.state["units"]:
		if int(u["team"]) == ATTACKERS:
			alive += 1
	if int(w["number"]) > int(w["cleared"]) and alive == 0 and w["queue"].is_empty():
		w["cleared"] = w["number"]
		sim.events.append({"type": "wave_cleared", "wave": w["number"], "tick": t})
		if is_last(int(w["number"])):
			return true
		w["next_tick"] = mini(int(w["next_tick"]), t + int(rules["rest_ticks"]))
	if int(w["next_tick"]) >= 0 and t >= int(w["next_tick"]):
		var number := int(w["number"]) + 1
		w["number"] = number
		w["queue"].append([number, 0])
		w["next_tick"] = -1 if is_last(number) else t + int(rules["every_ticks"])
		sim.events.append({"type": "wave", "wave": number, "family": family_of(number), "bosses": bosses(sim.catalog, number), "tick": t})
	if t % int(rules["spawn_ticks"]) == 0 and not w["queue"].is_empty() and alive < int(rules["troops"]["max_alive"]):
		var q: Array = w["queue"][0]
		var list := roster(sim.catalog, int(q[0]))
		_bring(sim, int(q[0]), list[int(q[1])], t)
		q[1] = int(q[1]) + 1
		if int(q[1]) >= list.size():
			w["queue"].pop_front()
	return false


func _bring(sim: RefCounted, wave: int, who: Array, t: int) -> void:
	var u: Dictionary = sim._spawn_unit(seat_id, who[0], -1, int(who[1]), t)
	if u.has("lane"):
		u["lane"] = int(u["id"]) % sim.lane_count()   # every lane gets its share
	if int(who[1]) > 0:
		u["max_hp"] = maxi(int(u["max_hp"]) * int(level["hp_pct"]) / 100, 1)
	else:
		var b: Dictionary = rules["boss"]
		var before := _bosses_before(wave)
		u["giant"] = [int(b["size_pct"]), int(b["hit_pct"]) + int(b["hit_more_pct"]) * before]
		u["level"] = 1 + 5 * before   # how strong its ability is
		u["max_hp"] = boss_hp(wave)
	u["hp"] = u["max_hp"]


## A giant's fighting stats, from those of the hero it is.
func giant_stats(base: Dictionary, giant: Array) -> Dictionary:
	var b: Dictionary = rules["boss"]
	var out := base.duplicate()
	out["hit"] = int(base["hit"]) * int(giant[1]) / 100
	out["padding"] = int(b["padding"])
	out["armor"] = "giant"
	out["splash"] = true
	out["splash_targets"] = int(b["splash_targets"])
	out["splash_pct"] = int(b["splash_pct"])
	out["speed_units_per_tick"] = maxi(int(base["speed_units_per_tick"]) * int(b["speed_pct"]) / 100, 1)
	return out


## Where a defender with nobody to fight waits: melee troops in front, the
## others behind them, each on its own track.
func post(sim: RefCounted, stats: Dictionary, lane: int, x: int, y: int) -> Vector2i:
	var back := 0
	if stats["ranged"]:
		back = int(rules["back_units"]) * (2 if stats["targeting"] == "objective_first" else 1)
	var r := int(sim.catalog.economy["unit_body_radius_units"])
	var px := hold_pos - back
	if absi(x - px) <= 2 * r:
		return Vector2i(x, y)
	var half := maxi(sim.lane_half(lane, px) - r, 0)
	return Vector2i(px, sim.lane_center(lane, px) + clampi(y - sim.lane_center(lane, x), -half, half))
