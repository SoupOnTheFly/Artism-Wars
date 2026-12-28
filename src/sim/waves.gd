## Boss waves (Mike, Dec 27): a co-op match against waves of creatures with
## giant bosses, instead of an enemy team. Everything comes from
## data/rules/waves.json. The match settings carry "waves": {"level", "count"}
## and one seat of kind "waves" on team 1, which owns the creatures and never
## gives an order. All that changes is in state["waves"], so hashes, replays
## and rejoining work as in any other match.
##
## state["waves"]: number (the latest wave), cleared (waves beaten), total
## (0 for endless), next_tick (when the next one comes, -1 for no more),
## queue (waves with creatures still to walk in, as [wave, how many are in,
## the tick from which its flanks come, its heat]), heat (how many percent
## bigger the waves got because the defenders' army was full, see "heat" in
## the data).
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
var _seed := 1
## Wave and heat -> its roster, once it was needed.
var _rosters: Dictionary = {}
## Road position where the defenders wait, and the last one they go after.
var hold_pos := 0
var leash_pos := 0
## The line of waiting defenders ends here at the latest.
var back_pos := 0
## Where the flanks step out of the grass (see `entry_at`), and whether this
## map has any: with several lanes the lanes are the angles.
var side_pos := 0
var flanks := true


func _init(catalog: RefCounted, settings: Dictionary, length: int, lanes: int) -> void:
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
	back_pos = length * int(rules["back_pct"]) / 100
	side_pos = leash_pos + int(rules["sides"]["past_leash_units"])
	flanks = lanes <= 1
	families = catalog.distinct_families().filter(func(f): return not catalog.progression["player_made"].has(f))
	families.sort()
	_seed = int(settings.get("seed", 1))
	families = _shuffled(families, 0)


## In an order of its own for each match and `salt`, the same on every computer.
func _shuffled(list: Array, salt: int) -> Array:
	var out := list.duplicate()
	var x := ((_seed + salt * 7919) * 48271 + 11) & 0x7fffffff
	for i in range(out.size() - 1, 0, -1):
		x = (x * 1103515245 + 12345) & 0x7fffffff
		var k := (x >> 8) % (i + 1)
		var f = out[i]
		out[i] = out[k]
		out[k] = f
	return out


func start_state(first_tick: int) -> Dictionary:
	return {"number": 0, "cleared": 0, "total": total, "next_tick": first_tick + int(rules["first_ticks"]), "queue": [], "heat": 0}


# --- what comes ------------------------------------------------------------------

func family_of(wave: int) -> String:
	return families[(wave - 1) % families.size()]


## What the wave is made of, an id of "kinds".
func kind_of(wave: int) -> String:
	var every := int(rules["boss"]["every"])
	var k := (wave - 1) % every
	if k == 0 or has_boss(wave):
		return "mixed"
	var others: Array = rules["kinds"].keys().filter(func(id): return id != "mixed")
	others.sort()
	return _shuffled(others, 1 + (wave - 1) / every)[(k - 1) % others.size()]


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
	return 1 + (wave - 1) / int(rules["troops"]["tier_every"]) + int(rules["kinds"][kind_of(wave)]["tiers"])


func troop_count(wave: int, heat := 0) -> int:
	var tr: Dictionary = rules["troops"]
	return maxi(for_team((int(tr["first"]) + int(tr["more"]) * (wave - 1)) * int(level["troops_pct"]) * int(rules["kinds"][kind_of(wave)]["troops_pct"]) / 10000, "troops_pct") * (100 + heat) / 100, 1)


## `one` is what a single defender faces; what the whole team does. Every
## player adds as much again, and a share on top for each one past the first:
## armies that fight side by side are worth more than their sum.
func for_team(one: int, key: String) -> int:
	return one * players * (100 + int(rules["teams"][key]) * (players - 1)) / 100


## Health of each boss in this wave.
func boss_hp(wave: int, heat := 0) -> int:
	var b: Dictionary = rules["boss"]
	var hp := for_team((int(b["hp"]) + int(b["hp_more"]) * _bosses_before(wave)) * int(level["boss_pct"]) / 100, "boss_pct") * (100 + heat) / 100
	return hp * int(b["pair_pct"]) / 100 if is_last(wave) else hp


func _bosses_before(wave: int) -> int:
	return maxi((wave - 1) / int(rules["boss"]["every"]), 0)


## Everything in a wave, in the order it walks in: [unit id, tier, side], and
## [hero id, 0, 0] for a boss. Side 0 comes down the road, with the bosses
## behind the first half of it; then the flanks step out of the grass, -1 and
## 1 (Mike, Dec 28: enemies from multiple angles, bosses down the middle).
func roster(catalog: RefCounted, wave: int, heat := 0) -> Array:
	var key := wave * 1000 + heat
	if _rosters.has(key):
		return _rosters[key]
	var out: Array = []
	var family := family_of(wave)
	var tier := tier_of(wave)
	var mix: Array = rules["kinds"][kind_of(wave)]["mix"]
	var count := troop_count(wave, heat)
	var beside := count * int(rules["sides"]["pct"]) / 100 if flanks else 0
	for i in count:
		var id := ""
		for uid in catalog.line_of(catalog.painting_of(family, mix[i % mix.size()])):
			if id == "" or int(catalog.units[uid]["tier"]) <= tier:
				id = uid
		var k := i - (count - beside)
		# Both flanks get every role, also when a mix repeats evenly.
		out.append([id, tier, 0 if k < 0 else (1 if (k + k / mix.size()) % 2 == 0 else -1)])
	for id in bosses(catalog, wave):
		out.insert((count - beside) / 2, [id, 0, 0])
	_rosters[key] = out
	return out


## Creatures that still have to walk in.
func waiting(catalog: RefCounted, w: Dictionary) -> int:
	var n := 0
	for q in w["queue"]:
		n += roster(catalog, int(q[0]), int(q[3])).size() - int(q[1])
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
		if has_boss(int(w["number"]) + 1):
			w["next_tick"] = t + int(rules["boss_rest_ticks"])
		else:
			w["next_tick"] = mini(int(w["next_tick"]), t + int(rules["rest_ticks"]))
	if int(w["next_tick"]) >= 0 and t >= int(w["next_tick"]):
		var number := int(w["number"]) + 1
		w["number"] = number
		w["heat"] = _next_heat(int(w["heat"]), (sim.state["units"].filter(func(u): return int(u["team"]) == DEFENDERS and not u.has("hero")).size()) * 100 / maxi(int(sim.state["troop_cap"]), 1))
		w["queue"].append([number, 0, t + int(rules["sides"]["after_ticks"]), w["heat"]])
		w["next_tick"] = -1 if is_last(number) else t + int(rules["every_ticks"])
		sim.events.append({"type": "wave", "wave": number, "family": family_of(number), "bosses": bosses(sim.catalog, number), "tick": t})
	if t % int(rules["spawn_ticks"]) == 0 and not w["queue"].is_empty() and alive < int(rules["troops"]["max_alive"]):
		var q: Array = w["queue"][0]
		var list := roster(sim.catalog, int(q[0]), int(q[3]))
		var who: Array = list[int(q[1])]
		if int(who[2]) == 0 or t >= int(q[2]):
			_bring(sim, int(q[0]), who, t, int(q[3]))
			q[1] = int(q[1]) + 1
			if int(q[1]) >= list.size():
				w["queue"].pop_front()
	return false


## An army that stands there full when a wave begins makes this wave and the
## following ones bigger, one that is nearly gone gets some relief.
func _next_heat(heat: int, army_pct: int) -> int:
	var h: Dictionary = rules["heat"]
	var step := int(h["step_pct"]) * players
	if army_pct >= int(h["full_pct"]):
		return mini(heat + step, int(h["max_pct"]) * players)
	if army_pct <= int(h["low_pct"]):
		return maxi(heat - step, 0)
	return heat


func _bring(sim: RefCounted, wave: int, who: Array, t: int, heat := 0) -> void:
	var u: Dictionary = sim._spawn_unit(seat_id, who[0], -1, int(who[1]), t)
	if u.has("lane"):
		# Every lane gets its share, a boss takes the middle one.
		u["lane"] = int(u["id"]) % sim.lane_count() if int(who[1]) > 0 else sim.lane_count() / 2
	if int(who[2]) != 0:
		_step_out(sim, u, int(who[2]))
	if int(who[1]) > 0:
		if int(level["hit_pct"]) != 100:
			u["wild"] = int(level["hit_pct"])
		u["max_hp"] = maxi(int(u["max_hp"]) * int(level["hp_pct"]) * int(rules["kinds"][kind_of(wave)]["hp_pct"]) / 10000 * (100 + int(rules["teams"]["hp_pct"]) * (players - 1)) / 100 * (100 + heat * int(rules["heat"]["hp_pct"]) / (100 * players)) / 100, 1)
	else:
		var b: Dictionary = rules["boss"]
		var before := _bosses_before(wave)
		u["giant"] = [int(b["size_pct"]), int(b["hit_pct"]) + int(b["hit_more_pct"]) * before]
		u["level"] = 1 + 5 * before   # how strong its ability is
		u["max_hp"] = boss_hp(wave, heat)
	u["hp"] = u["max_hp"]


## Where a flank comes from, in the middle of its edge: [road, lateral].
func entry_at(sim: RefCounted, side: int) -> Array:
	return [side_pos, side * _edge(sim, side_pos, side)]


## How far from the middle of the road the grass goes at `x`, on one side.
func _edge(sim: RefCounted, x: int, side: int) -> int:
	var half: int = maxi(sim.lane_half(0, x) - int(sim.catalog.economy["unit_body_radius_units"]), 0)
	return sim.grass_beside(x, half, int(sim.map["verge_units"]), side)


## Puts a new creature at the edge of the grass, on the first free spot:
## along the edge first, further away from the defenders, then further in.
func _step_out(sim: RefCounted, u: Dictionary, side: int) -> void:
	var gap := 2 * int(sim.catalog.economy["unit_body_radius_units"]) + 10
	var columns := int(rules["sides"]["columns"])
	var near: PackedInt64Array = sim._bodies_along(side_pos - gap, side_pos + (columns + 1) * gap)
	u["joining"] = true
	u["pos"] = side_pos
	u["lat"] = side * _edge(sim, side_pos, side)
	for row in int(rules["sides"]["rows"]):
		for k in columns:
			var x := side_pos + k * gap
			var y: int = side * (_edge(sim, x, side) - row * gap)
			if sim._point_free(x, y, near):
				u["pos"] = x
				u["lat"] = y
				u.erase("inside")
				return
	u["inside"] = true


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


## How far down each lane the defenders got: lane -> road position.
var _front: Dictionary = {}
## Creatures on the field.
var foes := 0


func find_front(units: Array, px: PackedInt64Array) -> void:
	_front = {}
	foes = 0
	for i in units.size():
		foes += int(int(units[i]["team"]) == ATTACKERS)
		if int(units[i]["team"]) == DEFENDERS and not units[i].has("at"):   # not flyers off the road
			var lane := int(units[i].get("lane", 0))
			_front[lane] = maxi(int(_front.get(lane, 0)), px[i])


## Whether a defender in this lane goes for the enemy at `ex`, however far
## off. Beyond the leash a wave is left to come, except for whoever is close
## enough to the furthest defenders to fight them: then everyone joins in
## (Mike, Dec 28: a cluster stood still while the others fought a boss, and a
## leftover behind the line shot at troops that walked away). The last few of
## a wave are hunted down.
func goes_after(sim: RefCounted, lane: int, x: int, ex: int) -> bool:
	if ex <= leash_pos or ex - maxi(x, int(_front.get(lane, 0))) <= int(rules["near_units"]):
		return true
	return foes <= int(rules["leftovers"]) and sim.state["waves"]["queue"].is_empty()


## Defenders with nobody to fight line up across the road in loose rows (Mike,
## Dec 28: they piled up at the line between waves): melee troops in front,
## shooters behind them, siege last. `resting` are their places in `units`,
## and what each should walk goes into `intents`. Whoever is furthest ahead
## gets the front row and rows fill side by side, so nobody has to cross the
## others, and a row that lost troops is filled from behind. Until a wave is
## beaten nobody walks back (Mike, Dec 28): whoever is past the line or ahead
## of its place holds the ground it took.
func line_up(sim: RefCounted, units: Array, resting: Array, px: PackedInt64Array, py: PackedInt64Array, intents: Dictionary) -> void:
	var groups := {}   # lane -> melee, shooters and siege, as sort keys
	var on := int(sim.state["waves"]["number"]) > int(sim.state["waves"]["cleared"])
	for i in resting:
		if on and px[i] >= hold_pos:
			intents[i] = [0, 0]
			continue
		var stats: Dictionary = sim.rules_of(units[i])
		var kind := 0 if not stats["ranged"] else (2 if stats["targeting"] == "objective_first" else 1)
		groups.get_or_add(int(units[i].get("lane", 0)), [[], [], []])[kind].append(_key(-px[i], i))
	for lane in groups:
		# The rows, front to back, as lists of places in `units`. How many fit
		# depends on the road there, so a row knows where it is first.
		var x := hold_pos
		var left: int = groups[lane].reduce(func(n, g): return n + g.size(), 0)
		var least := mini(back_pos, hold_pos)
		for list in groups[lane]:
			list.sort()
			var from := 0
			while from < list.size():
				var span := _row_span(sim, lane, x)
				var room := maxi((span.y - span.x) / int(rules["post_side_units"]) + 1, 1)
				var row: Array = []
				for k in range(from, mini(from + room, list.size())):
					var i := int(list[k]) & KEY_INDEX
					row.append(_key(py[i] - sim.lane_center(lane, px[i]), i))
				row.sort()
				from += row.size()
				left -= row.size()
				# Centered on the span, the same gap between all.
				var first := (span.x + span.y - (row.size() - 1) * int(rules["post_side_units"])) / 2
				for k in row.size():
					var i := int(row[k]) & KEY_INDEX
					var to := Vector2i(x, first + k * int(rules["post_side_units"]))
					var off := to - Vector2i(px[i], py[i])
					if maxi(absi(off.x), absi(off.y)) <= int(rules["post_slack_units"]):
						off = Vector2i.ZERO   # close enough: stand still
					elif on and off.x < 0:
						off = Vector2i.ZERO
					intents[i] = [off.x, off.y]
				# A long line closes up rather than reach back into the grounds.
				var rows_left := maxi((left + room - 1) / room, 1)
				x -= mini(int(rules["post_row_units"]), maxi((x - least) / rows_left, 0))


const KEY_INDEX := 0xfffff


## Sorts by `by`, then by place in the list of troops, in one whole number.
static func _key(by: int, index: int) -> int:
	return ((by + (1 << 30)) << 20) | index


## From where to where across the map a row at `x` may stand: the lane and,
## where there is only one, a strip of the grass beside it.
func _row_span(sim: RefCounted, lane: int, x: int) -> Vector2i:
	var r := int(sim.catalog.economy["unit_body_radius_units"])
	var half: int = maxi(sim.lane_half(lane, x) - r, 0)
	var mid: int = sim.lane_center(lane, x)
	if sim.lane_count() > 1:
		return Vector2i(mid - half, mid + half)
	return Vector2i(mid - sim.grass_beside(x, half, int(rules["post_grass_units"]), -1), mid + sim.grass_beside(x, half, int(rules["post_grass_units"]), 1))
