## Loadout lab: compares whole loadouts (four families) and heroes. It writes
## one JSON row per fight or match; tools/loadout_report.py turns them into the
## tables of docs/balance/loadouts.md.
##
##   godot --headless --path . -s tools/loadout_lab.gd -- --only=fights --out=/tmp/rows.jsonl
##       [--shard=I/N]     play every Nth row starting at I, to share the work
##                         between processes (each needs its own --out)
##       [--seed=N]        another draw of opponents, loadouts and maps
##       [--count=N]       stop after N rows of all shards together
##       [--tiers=A,B]     fights: troop tiers, in turn (default 1,3,6)
##       [--scale=N]       fights: armies N times as big (default 1, about 20 troops a side)
##       [--loadouts=FILE] fights, matches: only these loadouts (a JSON list of
##                         lists of families), each against random ones
##       [--map=A,B]       matches: battlefields, in turn (default straight twice, s once)
##       [--level=ID]      matches: bot level (default insane)
##       [--limit=N]       matches: after so many minutes the healthier Masterpiece,
##                         then the healthier towers win, as when a match runs
##                         out of time (default 10)
##       [--heroes=N]      hero_matches: how many heroes (default as many as may live)
##       [--kinds=A,B]     heroes: only these abilities
##       [--counter=ID]    counters: the family whose effect is asked
##       [--against=A,B]   counters: the families it is meant to beat
##       [--whole]         drafts: whole bot matches instead of army fights
##       [--stack=N]       counters: so many of them at once (default 1)
##       [--rules=DIR]     another copy of data/rules
##       [--spend=PCT]     hero_matches: the side with heroes spends only this
##                         share of its coins (default 100), to see what they are worth
##
## Experiments:
##   fights        every combination of four families, as an army of all their
##                 tanks, supports and DPS troops in the numbers their
##                 paintings make in the same time. Each fights two random
##                 others. No economy, towers or siege.
##   matches       whole bot matches between random loadouts without a shared
##                 family. The bots differ in what they paint: every other
##                 match both pick against the enemy as usual ("pick"), in the
##                 rest both paint every family and role in turn ("even").
##   counters      is --counter the answer to --against? Two mixed loadouts
##                 fight four times with the same three other families each:
##                 with the counter or a plain family on one side, one of
##                 --against or a plain family on the other. What the counter
##                 gains more against them than against a plain family is its
##                 "edge". --only=counter_matches does the same with whole bot
##                 matches that paint every family in turn.
##   kinds         every kind of family against every other: loadouts of one
##                 kind each, armies as in fights. Rows beat columns if above 0.
##   drafts        family drafts between two teams, armies as in fights: one
##                 that picks what beats the other's picks (as better bots do)
##                 against one that picks blindly, taking turns to begin.
##   heroes        every hero ability leading an army, against the same army
##                 led by a hero of the same side who never casts, and
##                 against the army alone.
##   hero_matches  whole bot matches with one loadout on both sides, three
##                 heroes (--heroes) against none.
extends SceneTree

const Catalog := preload("res://src/sim/catalog.gd")
const Simulation := preload("res://src/sim/simulation.gd")
const Draft := preload("res://src/sim/draft.gd")
const MatchHost := preload("res://src/sim/match_host.gd")
const Bot := preload("res://src/sim/bot.gd")

const T := 200   # map units per tile
const FIGHT_TICKS := 20 * 150
const LOADOUT := 4
## Troops of each role an army brings per family, from paintings that make one
## every 4 seconds.
const PER_FAMILY := {"tank": 2.0, "support": 1.0, "dps": 2.0}
const ROW := 8          # troops side by side in an army's block
const SPACING := 190    # map units between them
const HERO_LEVELS := {1: 1, 3: 3, 6: 6, 10: 6, 30: 10, 100: 10}   # hero level -> tier of the troops with it
const HERO_ARMIES := 12

var cat: RefCounted
var rng := RandomNumberGenerator.new()
var out: FileAccess
var shard := [0, 1]
var seed_ := 1
var count := 0
var tiers: Array = [1, 3, 6]
var scale := 1
var picked: Array = []
var maps: Array = ["straight", "straight", "s"]
var level := "insane"
var limit := 10
var hero_count := 0
var hero_spend := 100
var counter := ""
var against: Array = []
var stack := 1
var whole_drafts := false
var some_kinds: Array = []


## Paints every family and role of the loadout in turn, so that each one shows.
class EvenBot extends Bot:
	const ROLES := ["tank", "dps", "support"]

	func _best_troops(sim: RefCounted, _s: Dictionary, fams: Array, mine: Array) -> String:
		var cat: RefCounted = sim.catalog
		var n := mine.filter(func(p): return ROLES.has(cat.buildings[p["building"]]["role"])).size()
		return cat.painting_of(fams[n % fams.size()], ROLES[n % ROLES.size()])


## Summons only the heroes it is allowed to, once four troop paintings stand:
## the usual bots get to them so late that a match is mostly decided.
class HeroBot extends Bot:
	const AFTER_PAINTINGS := 4
	var allowed: Array = []

	func _goals(sim: RefCounted, s: Dictionary) -> Array:
		var out := super._goals(sim, s)
		var cat: RefCounted = sim.catalog
		if sim.state["producers"].filter(func(p): return int(p["seat"]) == seat_id and cat.buildings[p["building"]]["role"] != "").size() >= AFTER_PAINTINGS:
			out.push_front(_hero_goal(sim, s))
		return out

	func _hero_goal(sim: RefCounted, s: Dictionary) -> Dictionary:
		if allowed.is_empty():
			return _goal("hero", 0, {})
		if sim.owned_count(s, sim.catalog.hero_building()) == 0:
			return super._hero_goal(sim, s)
		for id in allowed:
			if sim.hero_block_reason(s, id) == "":
				return _goal("hero", int(sim.hero_rules(int(s["seat"]), id)["cost"]), {"type": "hire_hero", "hero": id})
		return _goal("hero", 0, {})


func _init() -> void:
	var only := "fights"
	var path := "/tmp/loadout_lab.jsonl"
	var rules_dir := ""
	for a in OS.get_cmdline_user_args():
		var v: String = a.get_slice("=", 1)
		match a.get_slice("=", 0):
			"--only": only = v
			"--out": path = v
			"--shard": shard = [int(v.get_slice("/", 0)), int(v.get_slice("/", 1))]
			"--seed": seed_ = int(v)
			"--count": count = int(v)
			"--tiers": tiers = Array(v.split(",")).map(func(n): return int(n))
			"--scale": scale = int(v)
			"--loadouts": picked = JSON.parse_string(FileAccess.get_file_as_string(v))
			"--map": maps = Array(v.split(","))
			"--level": level = v
			"--heroes": hero_count = int(v)
			"--kinds": some_kinds = Array(v.split(","))
			"--spend": hero_spend = int(v)
			"--limit": limit = int(v)
			"--counter": counter = v
			"--against": against = Array(v.split(","))
			"--rules": rules_dir = v
			"--stack": stack = int(v)
			"--whole": whole_drafts = true
	cat = Catalog.new()
	cat.load_from(rules_dir if rules_dir != "" else Catalog.RULES_DIR, Catalog.MAPS_DIR)
	if not cat.is_valid():
		print("\n".join(cat.errors))
		quit(1)
		return
	out = FileAccess.open(path, FileAccess.WRITE)
	var t0 := Time.get_ticks_msec()
	call("_run_" + only)
	out.close()
	print("%s %s: %.0f s" % [only, shard, (Time.get_ticks_msec() - t0) / 1000.0])
	quit(0)


## True when row `n` belongs to this process.
func _mine(n: int) -> bool:
	return n % int(shard[1]) == int(shard[0]) and (count == 0 or n < count)


func _write(row: Dictionary) -> void:
	out.store_line(JSON.stringify(row))
	out.flush()


## The ready-made families; the player-made one is whatever its player makes it.
func _families() -> Array:
	var fams: Array = cat.distinct_families().filter(func(f): return not cat.progression["player_made"].has(f))
	fams.sort()
	return fams


func _combinations() -> Array:
	var f := _families()
	var all: Array = []
	for a in f.size():
		for b in range(a + 1, f.size()):
			for c in range(b + 1, f.size()):
				for d in range(c + 1, f.size()):
					all.append([f[a], f[b], f[c], f[d]])
	return all


## The same order in every process.
func _shuffle(list: Array) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var x = list[i]
		list[i] = list[j]
		list[j] = x


func _draw(without: Array = []) -> Array:
	var f := _families().filter(func(x): return not without.has(x))
	_shuffle(f)
	var four: Array = f.slice(0, LOADOUT)
	four.sort()
	return four


# --- armies ------------------------------------------------------------------

func _sim() -> RefCounted:
	var seats := [{"seat": 0, "team": 0, "kind": "human"}, {"seat": 1, "team": 1, "kind": "human"}]
	var settings := MatchHost.make_settings(seed_, seats, 0, "straight")
	settings["defenses"] = false
	settings["warmup"] = false
	return Simulation.new(cat, settings)


## The troops of a loadout as [unit id, birth tier]. Where a painting's pace
## gives part of a troop, `luck` (0 to 1) says whether it is there.
func _army_of(loadout: Array, tier: int, luck: Array) -> Array:
	var army: Array = []
	var k := 0
	for f in loadout:
		for role in PER_FAMILY:
			var b: Dictionary = cat.buildings[cat.painting_of(f, role)]
			var n := int(float(PER_FAMILY[role]) * scale * 4 * cat.tps / int(b["launch_ticks"]) + float(luck[k]))
			k += 1
			for uid in b["tier_of"]:
				if int(b["tier_of"][uid]) == mini(tier, 6):
					for i in n:
						army.append([uid, tier])
	return army


func _luck() -> Array:
	return range(LOADOUT * PER_FAMILY.size()).map(func(_k): return rng.randf())


## Melee troops in front, the families mixed.
func _place(sim: RefCounted, team: int, army: Array) -> void:
	var dir := 1 if team == 0 else -1
	var front := int(sim.map["length_units"]) / 2 - dir * 4 * T
	var melee := army.filter(func(a): return not cat.units[a[0]].get("ranged", false))
	var ranged := army.filter(func(a): return cat.units[a[0]].get("ranged", false))
	var i := 0
	for a in melee + ranged:
		var lat := (i % ROW) * SPACING - (ROW - 1) * SPACING / 2
		_spawn(sim, team, a[0], a[1], front - dir * (i / ROW) * SPACING, lat)
		i += 1


func _spawn(sim: RefCounted, team: int, unit_id: String, birth_tier: int, pos: int, lat: int) -> void:
	var id: int = sim.state["next_id"]
	sim.state["next_id"] = id + 1
	var now: int = sim.current_tick()
	var u := {"id": id, "team": team, "seat": team, "producer": -1, "unit": unit_id, "birth_tier": birth_tier,
		"launch_tick": now, "pos": pos, "lat": lat, "hp": 1, "max_hp": 1, "ready_tick": now}
	if str(cat.units[unit_id]["kind"]) == "hero":
		var h: Dictionary = cat.assaults["heroes"]
		u.merge({"hero": true, "level": birth_tier, "xp": int(h["level_xp"][birth_tier - 1]), "mana": int(h["mana_start"]), "cast_ready": now})
	for aid in sim.rules_of(u).get("abilities", []):
		if cat.is_active_ability(aid):
			u["skill_ready"] = now
	var hp := int(sim.unit_stats(u)["hp"])
	u["hp"] = hp
	u["max_hp"] = hp
	sim.state["units"].append(u)


## Troops (heroes aside) and their health per team, as [n, hp, n, hp], and
## whether both still have anyone.
func _count(sim: RefCounted) -> Array:
	var c := [0, 0, 0, 0]
	var all := [0, 0]
	for u in sim.state["units"]:
		var team := int(u["team"])
		all[team] += 1
		if not u.has("hero"):
			c[team * 2] += 1
			c[team * 2 + 1] += int(u["hp"])
	return [c, all[0] > 0 and all[1] > 0, all]


## A fight to the end. Returns the first army's share of health left minus the
## second's (troops only), and who still stands. `heroes` are hero rules per
## seat, for a hero whose ability differs from the printed one.
func _fight(a: Array, b: Array, swap: bool, heroes: Dictionary = {}) -> Dictionary:
	var sim := _sim()
	var ta := 1 if swap else 0
	sim._own_heroes = heroes
	_place(sim, ta, a)
	_place(sim, 1 - ta, b)
	var start: Array = _count(sim)[0]
	var t := 0
	var now: Array = []
	while t < FIGHT_TICKS:
		sim.step()
		t += 1
		if t % 5 == 0:
			now = _count(sim)
			if not now[1]:
				break
	var left := func(team: int) -> float: return float(now[0][team * 2 + 1]) / maxi(start[team * 2 + 1], 1)
	var stand := int(now[2][ta] > 0) - int(now[2][1 - ta] > 0)
	return {"score": snappedf(left.call(ta) - left.call(1 - ta), 0.001), "won": stand, "secs": t / 20.0}


# --- experiments -------------------------------------------------------------

func _run_fights() -> void:
	rng.seed = hash([seed_, "fights"])
	var list: Array = picked.duplicate() if not picked.is_empty() else _combinations()
	_shuffle(list)
	for n in list.size() if count == 0 else count:
		# Everyone fights the next in line, so each combination fights twice.
		var a: Array = list[n % list.size()]
		var b: Array = list[(n + 1) % list.size()] if picked.is_empty() else _draw(a)
		var tier: int = tiers[(n / list.size() + n) % tiers.size()]
		var luck_a := _luck()
		var luck_b := _luck()
		var swap := rng.randf() < 0.5
		if _mine(n):
			var row := _fight(_army_of(a, tier, luck_a), _army_of(b, tier, luck_b), swap)
			row.merge({"a": a, "b": b, "tier": tier, "swap": swap})
			_write(row)


func _run_counters() -> void:
	_counters(false)


func _run_counter_matches() -> void:
	_counters(true)


func _counters(whole: bool) -> void:
	rng.seed = hash([seed_, "counters", counter])
	var sum := {"cs": [0.0, 0.0], "cp": [0.0, 0.0], "ps": [0.0, 0.0], "pp": [0.0, 0.0]}   # score, share won
	var done := 0
	for n in maxi(count, 1):
		var styled: Array = []
		for k in stack:
			styled.append(against[(n * stack + k) % against.size()])
		var rest := _draw([counter] + against)
		var others := _draw([counter] + against + rest)
		var plain_a: String = rest.pop_at(rng.randi_range(0, 3))
		_shuffle(others)
		var plain_b := others.slice(0, stack)
		others = others.slice(stack)
		var tier: int = tiers[n % tiers.size()]
		var luck_a := _luck()
		var luck_b := _luck()
		var swap := n / maxi(against.size() / stack, 1) % 2 == 1
		var map_id: String = maps[n % maps.size()]
		var match_seed := rng.randi_range(1, 1 << 30)
		if not _mine(n):
			continue
		done += 1
		var row := {"counter": counter, "against": styled, "rest": rest, "others": others, "tier": tier}
		for cell in sum:
			var a: Array = rest + [counter if cell[0] == "c" else plain_a]
			var b: Array = others + (styled if cell[1] == "s" else plain_b)
			var got := _match([a, b], swap, map_id, match_seed, [EvenBot, EvenBot], [[], []]) if whole else _fight(_army_of(a, tier, luck_a), _army_of(b, tier, luck_b), swap)
			row[cell] = [got.get("score", 0), got["won"]]
			sum[cell][0] += float(got.get("score", 0))
			sum[cell][1] += (1 + int(got["won"])) / 2.0
		_write(row)
	for k in 2:
		var v: Dictionary = {}
		for cell in sum:
			v[cell] = snappedf(sum[cell][k] / maxi(done, 1), 0.001)
		print("%s %s %s: %s  edge %.3f  own %.3f" % [counter, against, ["score", "won"][k], v, v["cs"] - v["cp"] - v["ps"] + v["pp"], (v["cp"] + v["cs"] - v["pp"] - v["ps"]) / 2.0])


func _run_matches() -> void:
	rng.seed = hash([seed_, "matches"])
	var n := 0
	while n < maxi(count, 1):
		var a: Array = picked[(n / 2) % picked.size()] if not picked.is_empty() else _draw()
		var b := _draw(a)
		var style: String = ["pick", "even"][n % 2]
		var map_id: String = maps[(n / 2) % maps.size()]
		var swap := rng.randf() < 0.5
		var match_seed := rng.randi_range(1, 1 << 30)
		if _mine(n):
			var made: Array = []
			for i in 2:
				made.append(EvenBot if style == "even" else Bot)
			var row := _match([a, b], swap, map_id, match_seed, made, [[], []])
			row.merge({"a": a, "b": b, "style": style})
			_write(row)
		n += 1


## One bot match. `sides` are the loadouts, `made` the bot scripts and `heroes`
## the heroes a HeroBot may summon, all for the first and the second side.
func _match(sides: Array, swap: bool, map_id: String, match_seed: int, made: Array, heroes: Array) -> Dictionary:
	var seats: Array = []
	for team in 2:
		seats.append({"seat": team, "team": team, "kind": "bot", "difficulty": level, "families": sides[int(swap) ^ team]})
	var host := MatchHost.new(cat, MatchHost.make_settings(match_seed, seats, 0, map_id))
	for team in 2:
		var bot: RefCounted = made[int(swap) ^ team].new(team, level, cat, cat.ai)
		bot.policy = bot.policy.duplicate()
		bot.policy["spend_pct"] = 100
		if bot is HeroBot:
			bot.allowed = heroes[int(swap) ^ team]
			bot.policy["max_heroes"] = maxi(bot.allowed.size(), 1)
			bot.policy["early_heroes"] = 0
			if not bot.allowed.is_empty():
				bot.policy["spend_pct"] = hero_spend
			else:
				bot.policy["heroes"] = false
		host.bots[team] = bot
	var painted := [{}, {}]
	var hired := [0, 0]
	var top := [0, 0]
	var t := 0
	while not host.sim.is_over() and t < limit * 60 * cat.tps:
		for e in host.step()["commands"]:
			var cmd: Dictionary = e.get("cmd", {})
			var side := int(swap) ^ int(cmd.get("seat", 0))
			if cmd.get("type", "") == "build":
				painted[side][cmd["building"]] = int(painted[side].get(cmd["building"], 0)) + 1
			elif cmd.get("type", "") == "hire_hero":
				hired[side] += 1
		t += 1
		if t % 100 == 0:
			for u in host.sim.state["units"]:
				if u.has("hero"):
					var side := int(swap) ^ int(u["team"])
					top[side] = maxi(top[side], int(u["level"]))
	var judged: bool = not host.sim.is_over()
	var res: Dictionary = host.sim._time_result(t) if judged else host.sim.state["result"]
	var won := 0
	if res.get("outcome") == "win":
		won = 1 if (int(swap) ^ int(res["winner_team"])) == 0 else -1
	return {"won": won, "minutes": snappedf(t / (60.0 * cat.tps), 0.1), "map": map_id, "swap": swap, "judged": judged,
		"painted": painted, "hired": hired, "top_level": top}


## One hero for every ability there is, as {side: [hero id]}: heroes of a side
## differ in nothing else.
func _hero_kinds() -> Dictionary:
	var kinds := {"melee": [], "ranged": []}
	var seen: Array = []
	for id in cat.heroes_of(_families()):
		var h: Dictionary = cat.assaults["heroes"]["roster"][id]
		var key := [h["side"], h["ability"]]
		if not seen.has(key):
			seen.append(key)
			kinds[h["side"]].append(id)
	return kinds


func _run_heroes() -> void:
	var kinds := _hero_kinds()
	var silent := {"kind": "stun", "mana": 1 << 30}
	var n := 0
	for lv in HERO_LEVELS:
		rng.seed = hash([seed_, lv, "heroes"])
		for k in HERO_ARMIES:
			var troops := _army_of(_draw(), HERO_LEVELS[lv], _luck())
			var foes := _army_of(_draw(), HERO_LEVELS[lv], _luck())
			for side in kinds:
				# "" is the hero who never casts, to compare the others with.
				for id in [""] + kinds[side].filter(func(x): return some_kinds.is_empty() or some_kinds.has(cat.assaults["heroes"]["roster"][x]["ability"]["kind"])):
					for led in [true, false]:
						n += 1
						if not _mine(n - 1):
							continue
						var hero: String = id if id != "" else kinds[side][0]
						var mute: Dictionary = cat.assaults["heroes"]["roster"][hero].duplicate()
						mute["ability"] = silent
						var sum := 0.0
						var wins := 0
						for swap in [false, true]:
							# The other side: another army, with a plain hero of the same side or none.
							var against: Array = foes + ([[hero, lv]] if led else [])
							var quiet := {0: {hero: mute}, 1: {hero: mute}} if id == "" else {int(not swap): {hero: mute}}
							var r := _fight(troops + [[hero, lv]], against, swap, quiet)
							sum += r["score"]
							wins += r["won"]
						_write({"hero": id, "side": side, "kind": cat.assaults["heroes"]["roster"][hero]["ability"]["kind"] if id != "" else "none",
							"level": lv, "army": k, "against_hero": led, "score": sum / 2.0, "won": wins / 2.0})


func _run_hero_matches() -> void:
	rng.seed = hash([seed_, "hero_matches"])
	for n in maxi(count, 1):
		var four := _draw()
		var ids: Array = cat.heroes_of(four)
		_shuffle(ids)
		var heroes := [ids.slice(0, hero_count if hero_count > 0 else int(cat.assaults["heroes"]["max_alive"])), []]
		var map_id: String = maps[n % maps.size()]
		var swap := rng.randf() < 0.5
		var match_seed := rng.randi_range(1, 1 << 30)
		if _mine(n):
			var row := _match([four, four], swap, map_id, match_seed, [HeroBot, HeroBot], heroes)
			row.merge({"loadout": four, "heroes": heroes[0], "kinds": heroes[0].map(func(id): return cat.assaults["heroes"]["roster"][id]["ability"]["kind"])})
			_write(row)


func _run_kinds() -> void:
	var kinds: Array = cat.matchup_kinds.keys()
	var fams := _families()
	for x in kinds:
		var line := ""
		for y in kinds:
			if x == y:
				continue
			rng.seed = hash([seed_, "kinds", mini(kinds.find(x), kinds.find(y)), maxi(kinds.find(x), kinds.find(y))])
			var n := maxi(count, 1)
			var sum := 0.0
			for k in n:
				var sides: Array = [x, y].map(func(kind):
					var own: Array = fams.filter(func(f): return cat.matchups[f] == kind)
					_shuffle(own)
					return own.slice(0, 4))
				if kinds.find(x) > kinds.find(y) or not _mine(kinds.find(x)):
					continue
				var tier: int = tiers[k % tiers.size()]
				sum += (1 + int(_fight(_army_of(sides[0], tier, _luck()), _army_of(sides[1], tier, _luck()), k % 2 == 1)["won"])) / 2.0
			if kinds.find(x) < kinds.find(y) and _mine(kinds.find(x)):
				print("kinds %-14s %-14s %5.1f%% %s" % [x, y, 100 * sum / n, "beats" if cat.matchup_kinds[x].has(y) else "loses" if cat.matchup_kinds[y].has(x) else ""])


func _run_drafts() -> void:
	var sum := 0.0
	var done := 0
	var ups := 0
	var score := 0.0
	for n in maxi(count, 1):
		if not _mine(n):
			continue
		var d := Draft.new(cat)
		d.start([{"seat": 0, "team": 0, "kind": "bot", "difficulty": "high"}, {"seat": 4, "team": 1, "kind": "bot", "difficulty": "easy"}], seed_ * 10000 + n)
		while not d.done():
			d.advance(1 << 30)
		rng.seed = hash([seed_, "drafts", n])
		for a in d.picks[0]:
			for b in d.picks[4]:
				ups += int(cat.family_beats(a, b)) - int(cat.family_beats(b, a))
		done += 1
		if whole_drafts:
			sum += (1 + int(_match([d.picks[0], d.picks[4]], n % 2 == 1, maps[n % maps.size()], rng.randi_range(1, 1 << 30), [EvenBot, EvenBot], [[], []])["won"])) / 2.0
		else:
			var tier: int = tiers[n % tiers.size()]
			var got := _fight(_army_of(d.picks[0], tier, _luck()), _army_of(d.picks[4], tier, _luck()), n % 2 == 1)
			sum += (1 + int(got["won"])) / 2.0
			score += got["score"]
	print("drafts: answers against blind picks %.1f%% of %d, score %+.3f, %.1f more matchups won than lost" % [100 * sum / done, done, score / done, float(ups) / done])
