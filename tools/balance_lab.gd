## Balance lab: headless creature battles on the real simulation, for
## balancing reference. Writes one JSON file of raw results; the report in
## docs/balance/ is built from it.
##
##   godot --headless --path . -s tools/balance_lab.gd -- --out=/tmp/lab.json [--only=duels,cost,towers,abilities,heroes,economy,families,mixes,league]
##       [--family=A,B]   limit families, mixes and league to these
##       [--foes=A,B]    league opponents (default: the starters; "all": every
##                       other family once, both ways round); A+B is one
##                       opponent with two families (use with --wide=2)
##       [--map=ID]      battlefield for league (default straight)
##       [--seed=N]      match seed for league (default 11)
##       [--points=JSON] stat points of the player-made family in league,
##                       {"custom_1_tank": {"health": 5, ...}, ...}
##       [--roles=A,B]   troop roles the league bots paint, in this order
##                       (default tank, dps, support)
##       [--wide=N]      league bots paint N troop paintings before siege,
##                       taking the families of a pair in turn
##       [--shard=I/N]   play only every Nth league pairing, starting at I, to
##                       share a league between processes
##       [--one-way]     play each league pairing once, sides alternating,
##                       instead of both ways round
##       [--role=ID]     limit points and spells to one painting or drawn hero
##       [--spell=A,B]   limit spells to these ("none" for no spell)
##       [--quick]       spells: fewer armies, and no spell power
##       [--no-power]    spells: all armies, but no spell power
##       [--every=N]     try only every Nth spread
##
## Experiments (all on Straight, no warmup, deterministic):
##   duels      every pair of non-siege troops at one tier (1, 2, 3, 6, 10),
##              equal head count (10 and 25), both sides swapped.
##   cost       the same pairs with army sizes scaled by troops made per
##              coin (painting cost to reach the tier x launch time).
##   towers     10 of each troop against one enemy outer tower.
##   abilities  each ability holder with and without its abilities against
##              a fixed reference army.
##   heroes     a level 1 hero against growing groups of tier 3 troops.
##   economy    galleries vs the same coins spent elsewhere,
##              run through real build/upgrade commands.
##   mixes      whole families without an economy (against --foes)
##   families   every basic troop of every family against the starter
##              families' basic troops of its tier, army sizes scaled by
##              how fast its painting launches.
##   league     whole bot matches: each family alone against each starter.
##   galleries  whole bot matches of a family against itself, one side with
##              --galleries=N Art Galleries after --after=N troop paintings; try other
##              numbers with --income=A,B,C (coins per minute by tier) and --gallery-cost=N.
##   spells     every spell of the player's family in the same armies, compared with the
##              default one, and what a point of spell power is worth.
##   points     every legal spread of a role's stat points in a mixed army
##              against fixed armies, compared with the base spread.
extends SceneTree

const Catalog := preload("res://src/sim/catalog.gd")
const Simulation := preload("res://src/sim/simulation.gd")
const MatchHost := preload("res://src/sim/match_host.gd")

const T := 200   # map units per tile
const MAX_TICKS := 20 * 150
const LEAGUE_TICKS := 20 * 60 * 30   # a league match without a winner by then is a draw

var cat: RefCounted
var results := {}
var one_family := ""
var league_seed := 11
var league_map := "straight"
var league_foes: Array = []
var league_points: Dictionary = {}
var one_role := ""
var league_roles: Array = []
var league_wide := 0
var every := 1
var shard := [0, 1]
var one_way := false
var some_spells: Array = []
var gallery_after := 2
var gallery_count := 1
var gallery_income: Array = []
var gallery_cost := 0
var quick := false
var no_power := false

## Tanks, supports and DPS in the spells experiment's armies.
const SPELL_MIXES := [[5, 3, 6], [4, 4, 6], [6, 2, 6], [5, 4, 5], [6, 3, 5]]


func _init() -> void:
	var out := "/tmp/balance_lab.json"
	var only: Array = ["duels", "cost", "towers", "abilities", "heroes", "economy"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--only="):
			only = Array(a.substr(7).split(","))
		elif a.begins_with("--roles="):
			league_roles = Array(a.substr(8).split(","))
		elif a.begins_with("--wide="):
			league_wide = int(a.substr(7))
		elif a.begins_with("--family="):
			one_family = a.substr(9)
		elif a.begins_with("--foes="):
			league_foes = Array(a.substr(7).split(","))
		elif a.begins_with("--map="):
			league_map = a.substr(6)
		elif a.begins_with("--points="):
			league_points = JSON.parse_string(a.substr(9))
		elif a.begins_with("--every="):
			every = maxi(int(a.substr(8)), 1)
		elif a == "--one-way":
			one_way = true
		elif a.begins_with("--shard="):
			shard = Array(a.substr(8).split("/")).map(func(n): return int(n))
		elif a == "--quick":
			quick = true
		elif a == "--no-power":
			no_power = true
		elif a.begins_with("--spell="):
			some_spells = Array(a.substr(8).split(","))
		elif a.begins_with("--after="):
			gallery_after = int(a.substr(8))
		elif a.begins_with("--galleries="):
			gallery_count = int(a.substr(12))
		elif a.begins_with("--income="):
			gallery_income = Array(a.substr(9).split(",")).map(func(n): return int(n))
		elif a.begins_with("--gallery-cost="):
			gallery_cost = int(a.substr(15))
		elif a.begins_with("--role="):
			one_role = a.substr(7)
		elif a.begins_with("--seed="):
			league_seed = int(a.substr(7))
	cat = Catalog.load_default()
	if not cat.is_valid():
		print("\n".join(cat.errors))
		quit(1)
		return
	results["units"] = _unit_table()
	var t0 := Time.get_ticks_msec()
	for what in only:
		print("== %s" % what)
		call("_run_" + what)
		print("   %.1f s so far" % ((Time.get_ticks_msec() - t0) / 1000.0))
		var f := FileAccess.open(out, FileAccess.WRITE)
		f.store_string(JSON.stringify(results, " ", false))
		f.close()
	print("wrote ", out)
	quit(0)


# --- setup -------------------------------------------------------------------

func _sim(defenses := false) -> RefCounted:
	var seats := [
		{"seat": 0, "team": 0, "kind": "human"},
		{"seat": 1, "team": 1, "kind": "human"},
	]
	var settings := MatchHost.make_settings(7, seats, 0, "straight")
	settings["defenses"] = defenses
	settings["warmup"] = false
	return Simulation.new(cat, settings)


## Which painting makes this unit, and the tier class it sits in.
func _source(unit_id: String) -> Dictionary:
	for b_id in cat.buildings:
		var b: Dictionary = cat.buildings[b_id]
		if b.get("tier_of", {}).has(unit_id):
			return {"building": b_id, "class": str(b["class"])}
	return {}


## Coins and launch seconds for one painting at `tier`.
func _painting_cost(building_id: String, tier: int) -> Dictionary:
	var b: Dictionary = cat.buildings[building_id]
	var coins := int(b["build_cost"])
	var ups: Array = b["upgrades"]
	for i in range(tier - 1):
		coins += int(ups[i]["cost"])
	return {"coins": coins, "launch_s": float(b["launch_ticks"]) / float(cat.tps)}


func _unit_table() -> Dictionary:
	var out := {}
	for id in cat.units:
		var u: Dictionary = cat.units[id]
		var src := _source(id)
		out[id] = {"tier": int(u.get("tier", 0)), "kind": str(u["kind"]), "hp": int(u["hp"]), "hit": int(u["hit"]),
			"gap_ticks": int(u.get("gap_ticks", 0)), "reach_tiles": int(u.get("reach_units", 0)) / T, "attack": str(u["attack"]), "armor": str(u["armor"]),
			"padding": int(u.get("padding", 0)), "splash": bool(u.get("splash", false)), "ranged": bool(u.get("ranged", false)),
			"speed": int(u.get("speed_units_per_tick", 0)), "abilities": u.get("abilities", []), "building": src.get("building", ""), "class": src.get("class", "")}
	return out


func _spawn(sim: RefCounted, team: int, unit_id: String, birth_tier: int, front_pos: int, idx: int, dir: int) -> Dictionary:
	# Blocks of 6 across the lane, 1 tile deep; front rank nearest the foe.
	var row := idx % 6
	var col := idx / 6
	var lat := (row - 2) * 190 - 95
	var pos := front_pos - dir * col * 190
	var id: int = sim.state["next_id"]
	sim.state["next_id"] = id + 1
	var base: Dictionary = cat.units[unit_id]
	var u := {"id": id, "team": team, "seat": team, "producer": -1, "unit": unit_id, "birth_tier": birth_tier,
		"launch_tick": sim.current_tick(), "pos": pos, "lat": lat, "hp": int(base["hp"]),
		"max_hp": int(base["hp"]), "ready_tick": sim.current_tick()}
	if str(base["kind"]) == "hero":
		u["hero"] = true
		u["level"] = maxi(birth_tier, 1)   # a hero's birth tier is its level here
		u["xp"] = int(cat.assaults["heroes"]["level_xp"][int(u["level"]) - 1])
		u["mana"] = int(cat.assaults["heroes"]["mana_start"])
		u["cast_ready"] = sim.current_tick()
	for aid in sim.rules_of(u).get("abilities", []):
		if cat.is_active_ability(aid):
			u["skill_ready"] = sim.current_tick()
	var st: Dictionary = sim.unit_stats(u)
	u["hp"] = int(st["hp"])
	u["max_hp"] = int(st["hp"])
	sim.state["units"].append(u)
	return u


## Army spec: Array of [unit_id, birth_tier, count]. Melee ranks go first.
func _army(sim: RefCounted, team: int, spec: Array) -> void:
	var mid := int(sim.map["length_units"]) / 2
	var dir := 1 if team == 0 else -1
	var front := mid - dir * 4 * T
	var flat: Array = []
	for s in spec:
		for k in int(s[2]):
			flat.append([s[0], int(s[1])])
	flat.sort_custom(func(a, b): return int(not cat.units[a[0]].get("ranged", false)) > int(not cat.units[b[0]].get("ranged", false)))
	for i in flat.size():
		_spawn(sim, team, flat[i][0], flat[i][1], front, i, dir)


func _side_stats(sim: RefCounted, team: int) -> Dictionary:
	var n := 0
	var hp := 0
	for u in sim.state["units"]:
		if int(u["team"]) == team:
			n += 1
			hp += int(u["hp"])
	return {"n": n, "hp": hp}


## One battle. Returns survivors and HP left per side (as share of start HP).
func _battle(spec_a: Array, spec_b: Array, swap := false) -> Dictionary:
	var sim := _sim(false)
	var ta := 1 if swap else 0
	_army(sim, ta, spec_a)
	_army(sim, 1 - ta, spec_b)
	var a0 := _side_stats(sim, ta)
	var b0 := _side_stats(sim, 1 - ta)
	var ticks := 0
	while ticks < MAX_TICKS:
		sim.step()
		ticks += 1
		var a := _side_stats(sim, ta)
		var b := _side_stats(sim, 1 - ta)
		if a["n"] == 0 or b["n"] == 0:
			break
	var a1 := _side_stats(sim, ta)
	var b1 := _side_stats(sim, 1 - ta)
	var share_a := float(a1["hp"]) / float(maxi(a0["hp"], 1))
	var share_b := float(b1["hp"]) / float(maxi(b0["hp"], 1))
	return {"a_left": a1["n"], "b_left": b1["n"], "a_hp": share_a, "b_hp": share_b, "score": share_a - share_b, "secs": ticks / 20.0}


## Both sides swapped, averaged.
func _match(spec_a: Array, spec_b: Array) -> Dictionary:
	var r1 := _battle(spec_a, spec_b, false)
	var r2 := _battle(spec_a, spec_b, true)
	return {"score": (r1["score"] + r2["score"]) / 2.0, "a_hp": (r1["a_hp"] + r2["a_hp"]) / 2.0, "b_hp": (r1["b_hp"] + r2["b_hp"]) / 2.0,
		"secs": (r1["secs"] + r2["secs"]) / 2.0, "a_left": (r1["a_left"] + r2["a_left"]) / 2.0, "b_left": (r1["b_left"] + r2["b_left"]) / 2.0}


## Non-siege regular troops of a tier slot. Tier 10 = tier 6 creatures at rank 4.
func _roster(tier_slot: int) -> Array:
	var printed := 6 if tier_slot >= 6 else tier_slot
	if tier_slot in [4, 5]:
		printed = 3
	var out: Array = []
	for id in cat.units:
		var u: Dictionary = cat.units[id]
		if str(u["kind"]) == "regular" and int(u["tier"]) == printed and str(u["attack"]) != "siege":
			out.append(id)
	out.sort()
	return out


# --- experiments -------------------------------------------------------------

func _run_duels() -> void:
	var rows: Array = []
	for tier in [1, 2, 3, 6, 10]:
		var roster := _roster(tier)
		for size in [10, 25]:
			for i in roster.size():
				for j in range(i + 1, roster.size()):
					var r := _match([[roster[i], tier, size]], [[roster[j], tier, size]])
					r.merge({"tier": tier, "size": size, "a": roster[i], "b": roster[j]})
					rows.append(r)
		print("   tier %d done" % tier)
	results["duels"] = rows


func _run_cost() -> void:
	var rows: Array = []
	for tier in [1, 2, 3, 6]:
		var roster := _roster(tier)
		var rate := {}
		for id in roster:
			var src := _source(id)
			var pc := _painting_cost(src["building"], tier)
			# Troops per minute per 1000 coins sunk into paintings at this tier.
			rate[id] = 60.0 / pc["launch_s"] / (pc["coins"] / 1000.0)
		for i in roster.size():
			for j in range(i + 1, roster.size()):
				var ra: float = rate[roster[i]]
				var rb: float = rate[roster[j]]
				if is_equal_approx(ra, rb):
					continue
				var k := 20.0 / maxf(ra, rb)
				var na := maxi(1, roundi(ra * k))
				var nb := maxi(1, roundi(rb * k))
				var r := _match([[roster[i], tier, na]], [[roster[j], tier, nb]])
				r.merge({"tier": tier, "a": roster[i], "b": roster[j], "na": na, "nb": nb})
				rows.append(r)
	results["cost"] = rows


func _run_towers() -> void:
	var rows: Array = []
	var ids: Array = []
	for id in cat.units:
		if str(cat.units[id]["kind"]) == "regular":
			ids.append(id)
	ids.sort()
	for id in ids:
		var tier := int(cat.units[id].get("tier", 3))
		if tier == 0:
			tier = 3
		var sim := _sim(true)
		var outer: Dictionary = sim.state["structures"].filter(func(st): return int(st["team"]) == 1 and st["kind"] == "outer")[0]
		sim.state["structures"] = sim.state["structures"].filter(func(st): return int(st["id"]) == int(outer["id"]))
		var start := int(outer["pos"]) - 16 * T
		var dir := 1
		for k in 10:
			_spawn(sim, 0, id, tier, start, k, dir)
		var hp0 := int(outer["hp"])
		var ticks := 0
		var killed := -1.0
		while ticks < MAX_TICKS * 2:
			sim.step()
			ticks += 1
			if int(outer["hp"]) <= 0 or sim.state["structures"].is_empty():
				killed = ticks / 20.0
				break
			if _side_stats(sim, 0)["n"] == 0:
				break
		var left: int = _side_stats(sim, 0)["n"]
		var row := {"unit": id, "tier": tier, "tower_hp": hp0, "tower_dmg": hp0 - maxi(int(outer["hp"]), 0),
			"killed_secs": killed, "lost": 10 - left, "secs": ticks / 20.0}
		row.merge(_trickle(id, tier))
		rows.append(row)
		print("   ", id)
	results["towers"] = rows


## One troop every 5 s walks at a lone outer tower, as a painting would send
## them: how many does it take to bring the tower down?
func _trickle(id: String, tier: int) -> Dictionary:
	var sim := _sim(true)
	var outer: Dictionary = sim.state["structures"].filter(func(st): return int(st["team"]) == 1 and st["kind"] == "outer")[0]
	sim.state["structures"] = sim.state["structures"].filter(func(st): return int(st["id"]) == int(outer["id"]))
	var start := int(outer["pos"]) - 16 * T
	var sent := 0
	var ticks := 0
	while ticks < 20 * 600 and sent <= 80:
		if ticks % 100 == 0:
			_spawn(sim, 0, id, tier, start, 2, 1)
			sent += 1
		sim.step()
		ticks += 1
		if int(outer["hp"]) <= 0 or sim.state["structures"].is_empty():
			return {"trickle_sent": sent, "trickle_secs": ticks / 20.0, "trickle_lost": sent - int(_side_stats(sim, 0)["n"])}
	return {"trickle_sent": -1, "trickle_secs": ticks / 20.0, "trickle_lost": sent - int(_side_stats(sim, 0)["n"])}


func _run_abilities() -> void:
	var rows: Array = []
	for id in cat.units:
		var abil: Array = cat.units[id].get("abilities", [])
		if abil.is_empty():
			continue
		var tier := int(cat.units[id]["tier"])
		var opponents := _roster(tier).filter(func(x): return x != id)
		for size in [10, 25]:
			var with_sum := 0.0
			var without_sum := 0.0
			for opp in opponents:
				with_sum += _match([[id, tier, size]], [[opp, tier, size]])["score"]
				cat.units[id]["abilities"] = []
				without_sum += _match([[id, tier, size]], [[opp, tier, size]])["score"]
				cat.units[id]["abilities"] = abil
			# Aura holders mixed into a squad of a plain partner: 4 holders + 16 partners.
			rows.append({"unit": id, "abilities": abil, "size": size, "with": with_sum / opponents.size(), "without": without_sum / opponents.size()})
	results["abilities"] = rows


func _run_heroes() -> void:
	var rows: Array = []
	for hero in cat.assaults["heroes"]["roster"]:
		for foe in _roster(3):
			# Smallest group of tier 3 troops that beats a level 1 hero.
			var need := -1
			for n in range(1, 21):
				var r := _battle([[hero, 1, 1]], [[foe, 3, n]])
				if r["b_left"] > 0:
					need = n
					break
			rows.append({"hero": hero, "foe": foe, "troops_to_beat": need})
	results["heroes"] = rows


## Real commands: one seat plays gallery, the other nothing; count coins.
func _run_economy() -> void:
	var rows: Array = []
	for plan in ["none", "1x_t1", "1x_t3", "2x_t3", "4x_t3", "max"]:
		var sim := _sim(false)
		var s: Dictionary = sim.seat(0)
		var spent := 0
		var earned := 0
		var marks := {}
		var seq := 0
		var galleries: Array = []
		var want: int = {"none": 0, "1x_t1": 1, "1x_t3": 1, "2x_t3": 2, "4x_t3": 4, "max": 99}[plan]
		var top := 1 if plan == "1x_t1" else 3
		var spots: Array = []
		for c in 6:
			for r in 5:
				spots.append(sim.yard_point(0, c, r))
		for t in 20 * 60 * 20:
			# Bank every coin and spend it greedily on the plan.
			var coins := int(s["coins"])
			if want > 0:
				var busy := false
				for w in s["builders"]:
					if not w["job"].is_empty():
						busy = true
				var mine: Array = sim.state["producers"].filter(func(p): return int(p["seat"]) == 0)
				var low: Array = mine.filter(func(p): return int(p["tier"]) < top and p.get("upgrade", {}).is_empty())
				if not busy and not low.is_empty() and coins >= sim.upgrade_price(low[0]):
					seq += 1
					sim.submit({"seat": 0, "seq": seq, "type": "upgrade", "producer": low[0]["id"], "to": ""})
				elif not busy and low.is_empty() and mine.size() < want and coins >= int(cat.buildings["gallery"]["build_cost"]):
					seq += 1
					var at: Vector2i = spots[mine.size() * 2 % spots.size()]
					sim.submit({"seat": 0, "seq": seq, "type": "build", "building": "gallery", "at": [at.x, at.y]})
			sim.step()
			for e in sim.events:
				if e["type"] == "income" and int(e["seat"]) == 0:
					earned += int(e["coins"])
				if e["type"] == "rejected" and int(e.get("seat", 0)) == 0 and t % 200 == 0:
					pass
			if (t + 1) % 1200 == 0:
				# Lifetime coins: what a player could have spent by now.
				marks[str((t + 1) / 1200)] = {"base": (t + 1) / 20 * int(cat.economy["income_coins"]), "galleries": earned,
					"producers": sim.state["producers"].filter(func(p): return int(p["seat"]) == 0).map(func(p): return int(p["tier"]))}
		rows.append({"plan": plan, "by_minute": marks})
	results["economy"] = rows


## Two Moderate bots with the same family; one paints `gallery_count` galleries
## after `gallery_after` troop paintings, the other as bots always do. Sides
## alternate.
func _run_galleries() -> void:
	var rule: Dictionary = cat.buildings["gallery"]
	if not gallery_income.is_empty():
		rule["income"] = gallery_income
	if gallery_cost > 0:
		rule["build_cost"] = gallery_cost
	var rows: Array = []
	var fams := _lab_families()
	for k in fams.size():
		if k % shard[1] != shard[0]:
			continue
		var early := (k + league_seed) % 2
		var seats: Array = []
		for i in 2:
			seats.append({"seat": i, "team": i, "kind": "bot", "difficulty": "moderate", "families": [fams[k]], "points": league_points})
		var host := MatchHost.new(cat, MatchHost.make_settings(league_seed, seats, 0, league_map))
		for i in 2:
			host.sim.seat(i)["families"] = [fams[k]]
		for bot in host.bots:
			bot.policy = bot.policy.duplicate()
			bot.policy["spend_pct"] = 100
		host.bots[early].policy["gallery_after"] = gallery_after
		host.bots[early].policy["early_galleries"] = gallery_count
		while not host.sim.is_over() and host.sim.current_tick() < LEAGUE_TICKS:
			host.step()
		var res: Dictionary = host.sim.state["result"]
		var out := "draw"
		if res.get("outcome") == "win":
			out = "win" if int(res["winner_team"]) == early else "loss"
		rows.append({"family": fams[k], "after": gallery_after, "result": out, "minutes": float(host.sim.current_tick()) / 1200.0})
		print("   %-10s gallery after %d  %s %.1f min" % [fams[k], gallery_after, out, float(host.sim.current_tick()) / 1200.0])
	results["galleries"] = rows


func _lab_families() -> Array:
	return Array(one_family.split(",")) if one_family != "" else cat.distinct_families()


## Basic-painting troops of one family at a printed tier.
func _basic_troops(family: String, tier: int) -> Array:
	var out: Array = []
	for bid in cat.buildings:
		var b: Dictionary = cat.buildings[bid]
		if b["class"] == "basic" and b["families"] == [family]:
			for uid in b["tier_of"]:
				if int(b["tier_of"][uid]) == tier:
					out.append(uid)
	out.sort()
	return out


## Troops the painting makes while a 4 s painting makes `n`.
func _paced(unit_id: String, n: int) -> int:
	var launch := int(cat.buildings[_source(unit_id)["building"]]["launch_ticks"])
	return maxi(1, roundi(float(n) * 80.0 / launch))


func _run_families() -> void:
	var rows: Array = []
	for fam in _lab_families():
		for tier in [1, 2, 3, 6]:
			for id in _basic_troops(fam, tier):
				var by := {}
				var total := 0.0
				for ref in cat.progression["starters"]:
					for foe in _basic_troops(ref, tier):
						if foe == id:
							continue
						var r := _match([[id, tier, _paced(id, 16)]], [[foe, tier, _paced(foe, 16)]])
						by[foe] = r["score"]
						total += float(r["score"])
				rows.append({"family": fam, "unit": id, "tier": tier, "count": _paced(id, 16), "score": total / maxi(by.size(), 1), "by": by})
				print("   %-20s t%d x%-2d %+.2f" % [id, tier, _paced(id, 16), total / maxi(by.size(), 1)])
	results["families"] = rows


## Whole families against each other without an economy: the tank, support and
## DPS troops their paintings make in the same time, against every league foe
## at tiers 1, 2, 3 and 6. Fast, so tune with it and confirm with the league.
func _run_mixes() -> void:
	var rows: Array = []
	var fams := _lab_families()
	for k in range(shard[0], fams.size(), shard[1]):
		var fam: String = fams[k]
		var by_tier := {}
		var by_foe := {}
		for tier in [1, 2, 3, 6]:
			var mine := _mixed_army(fam, tier)
			for foe in _league_foes():
				if foe != fam:
					var r: float = _match(mine, _mixed_army(foe, tier))["score"]
					by_tier[tier] = by_tier.get(tier, []) + [r]
					by_foe[foe] = by_foe.get(foe, []) + [r]
		var mean := func(a: Array) -> float: return snappedf(a.reduce(func(x, y): return x + y, 0.0) / a.size(), 0.01)
		var tiers: Array = by_tier.values().map(mean)
		rows.append({"family": fam, "tiers": tiers, "foes": by_foe.keys().map(func(f): return [f, mean.call(by_foe[f])]), "score": mean.call(tiers)})
		print("   mix %-10s %+.2f  by tier %s" % [fam, rows[-1]["score"], tiers])
	results["mixes"] = rows


func _mixed_army(family: String, tier: int) -> Array:
	var out: Array = []
	for part in [["tank", 6], ["support", 3], ["dps", 6]]:
		var b: Dictionary = cat.buildings[cat.painting_of(family, part[0])]
		for uid in b["tier_of"]:
			if int(b["tier_of"][uid]) == tier:
				out.append([uid, tier, _paced(uid, part[1])])
	return out


func _league_foes() -> Array:
	if league_foes.is_empty():
		return cat.progression["starters"]
	return cat.distinct_families() if league_foes == ["all"] else league_foes


## Two Moderate bots with one family each on Straight, both ways round.
func _run_league() -> void:
	var rows: Array = []
	var pairing := 0
	for fam in _lab_families():
		for ref in _league_foes():
			if ref == fam or (league_foes == ["all"] and one_family == "" and str(ref) < str(fam)):
				continue
			pairing += 1
			if (pairing - 1) % shard[1] != shard[0]:
				continue
			for swap in ([(pairing + league_seed) % 2 == 0] if one_way else [false, true]):
				var a: String = ref if swap else fam
				var b: String = fam if swap else ref
				var seats := [
					{"seat": 0, "team": 0, "kind": "bot", "difficulty": "moderate", "families": Array(a.split("+")), "points": league_points},
					{"seat": 1, "team": 1, "kind": "bot", "difficulty": "moderate", "families": Array(b.split("+")), "points": league_points},
				]
				var host := MatchHost.new(cat, MatchHost.make_settings(league_seed, seats, 0, league_map))
				for bot in host.bots:
					bot.policy = bot.policy.duplicate()
					bot.policy["spend_pct"] = 100
					if not league_roles.is_empty():
						bot.policy["roles"] = league_roles
					if league_wide > 0:
						bot.policy["early_workshops"] = league_wide
						bot.policy["early_families"] = maxi(a.count("+"), b.count("+")) + 1
				# One family each, not a loadout topped up with starters.
				host.sim.seat(0)["families"] = Array(a.split("+"))
				host.sim.seat(1)["families"] = Array(b.split("+"))
				while not host.sim.is_over() and host.sim.current_tick() < LEAGUE_TICKS:
					host.step()
				var res: Dictionary = host.sim.state["result"]
				var mine := 1 if swap else 0
				var out := "draw"
				if res.get("outcome") == "win":
					out = "win" if int(res["winner_team"]) == mine else "loss"
				rows.append({"family": fam, "foe": ref, "swap": swap, "result": out, "minutes": float(host.sim.current_tick()) / 1200.0})
				print("   %-10s vs %-7s %s  %s %.1f min" % [fam, ref, "R" if swap else "L", out, float(host.sim.current_tick()) / 1200.0])
	results["league"] = rows


## Every way to spend a role's points.
func _spreads(bid: String) -> Array:
	var stats: Array = cat.points["lines"][bid]["stats"].keys()
	var most := int(cat.points["max"])
	var out: Array = [{}]
	for stat in stats:
		var next: Array = []
		for sp in out:
			for n in most + 1:
				var more: Dictionary = sp.duplicate()
				more[stat] = n
				next.append(more)
		out = next
	return out.filter(func(sp):
		var spent := 0
		for n in sp.values():
			spent += int(n)
		return spent == int(cat.points["lines"][bid]["total"]))


## The role in an army with the family's other roles, against three fixed
## armies; the siege role with an escort against a guarded tower.
func _points_score(bid: String, spread: Dictionary, tier: int, mix: Array = [5, 3, 6]) -> float:
	if cat.assaults["heroes"]["roster"].has(bid):
		return _hero_score(bid, spread, tier, mix)
	var suffix := "prime" if tier == 6 else str(tier)
	var own := {}
	for l in cat.drawn_lines(cat.progression["player_made"].slice(0, 1)):
		if l["building"] == bid:
			for uid in l["units"]:
				if spread.get("spell", "") == "none":
					own[uid] = cat.pointed(bid, uid, cat.base_points(bid))
					own[uid]["abilities"] = []
				else:
					own[uid] = cat.pointed(bid, uid, spread)
	var tank := ["custom_tank_" + suffix, tier, mix[0]]
	var support := ["custom_support_" + suffix, tier, mix[1]]
	var dps := ["custom_dps_" + suffix, tier, mix[2]]
	if bid.ends_with("siege"):
		return _siege_score("custom_siege_" + suffix, tank[0], tier, own)
	var foes := {
		1: [[["scout", 1, 7], ["spark", 1, 7]], [["mouse", 1, 14]]],
		3: [[["captain", 3, 7], ["starstorm", 3, 7]], [["whirlwind", 3, 6], ["sunburst", 3, 6]]],
		6: [[["captain_prime", 6, 7], ["starstorm_prime", 6, 7]], [["whirlwind_prime", 6, 6], ["sunburst_prime", 6, 6]]],
	}
	var total := 0.0
	var armies: Array = foes[tier] + [[tank, support, dps]]
	for foe in armies:
		for swap in [0, 1]:
			var sim := _sim(false)
			sim._own_rules = {swap: own} if not own.is_empty() else {}
			_army(sim, swap, [tank, support, dps])
			_army(sim, 1 - swap, foe)
			var a0 := _side_stats(sim, swap)
			var b0 := _side_stats(sim, 1 - swap)
			for t in MAX_TICKS:
				sim.step()
				if _side_stats(sim, 0)["n"] == 0 or _side_stats(sim, 1)["n"] == 0:
					break
			total += float(_side_stats(sim, swap)["hp"]) / a0["hp"] - float(_side_stats(sim, 1 - swap)["hp"]) / b0["hp"]
	return total / (armies.size() * 2)


## A drawn hero of level 1, 3 or 6 leading troops of that tier, against the
## same troops led by other families' heroes of its side, and by none.
func _hero_score(id: String, spread: Dictionary, level: int, mix: Array) -> float:
	var suffix := "prime" if level == 6 else str(level)
	var troops := [["custom_tank_" + suffix, level, mix[0]], ["custom_support_" + suffix, level, mix[1]], ["custom_dps_" + suffix, level, mix[2]]]
	var picked := spread.duplicate()
	if picked.get("spell", "") == "none":
		picked.erase("spell")
	var rules := {id: cat.pointed(id, id, picked)}
	var lead: Dictionary = cat.assaults["heroes"]["roster"][id].duplicate()
	lead["ability"] = cat.pointed_ability(id, picked)
	if spread.get("spell", "") == "none":
		lead["ability"] = {"kind": "stun", "mana": 1 << 30}
	var side: String = lead["side"]
	var total := 0.0
	var fights := 0
	for fam in cat.progression["starters"] + [""]:
		var foe: Array = troops.duplicate()
		if fam != "":
			foe.append([cat.heroes_of([fam])[cat.HERO_SIDES.find(side)], level, 1])
		for swap in [0, 1]:
			var sim := _sim(false)
			sim._own_rules = {swap: rules}
			sim._own_heroes = {swap: {id: lead}}
			_army(sim, swap, troops + [[id, level, 1]])
			_army(sim, 1 - swap, foe)
			var a0 := _side_stats(sim, swap)
			var b0 := _side_stats(sim, 1 - swap)
			for t in MAX_TICKS:
				sim.step()
				if _side_stats(sim, 0)["n"] == 0 or _side_stats(sim, 1)["n"] == 0:
					break
			total += float(_side_stats(sim, swap)["hp"]) / a0["hp"] - float(_side_stats(sim, 1 - swap)["hp"]) / b0["hp"]
			fights += 1
	return total / fights


func _siege_score(id: String, tank: String, tier: int, own: Dictionary) -> float:
	var total := 0.0
	for guards in [4, 7]:
		var sim := _sim(true)
		sim._own_rules = {0: own} if not own.is_empty() else {}
		var outer: Dictionary = sim.state["structures"].filter(func(st): return int(st["team"]) == 1 and st["kind"] == "outer")[0]
		sim.state["structures"] = [outer]
		var hp0 := int(outer["hp"])
		for k in 5:
			_spawn(sim, 0, tank, tier, int(outer["pos"]) - 14 * T, k, 1)
		for k in 6:
			_spawn(sim, 0, id, tier, int(outer["pos"]) - 17 * T, k, 1)
		for k in guards:
			_spawn(sim, 1, "spark" if tier == 1 else ("starstorm" if tier == 3 else "starstorm_prime"), tier, int(outer["pos"]) + 3 * T, k, -1)
		var limit := 20 * 90
		var t := 0
		while t < limit and int(outer["hp"]) > 0 and _side_stats(sim, 0)["n"] > 0:
			sim.step()
			t += 1
		total += float(hp0 - maxi(int(outer["hp"]), 0)) / hp0 + (0.5 * float(limit - t) / limit if int(outer["hp"]) <= 0 else 0.0)
	return total / 2.0


func _run_points() -> void:
	var rows: Array = []
	for bid in cat.points["lines"]:
		if one_role != "" and bid != one_role:
			continue
		var base := {}
		for tier in [1, 3, 6]:
			base[tier] = _points_score(bid, cat.base_points(bid), tier)
		var here: Array = []
		var all := _spreads(bid)
		for k in range(0, all.size(), every):
			var sp: Dictionary = all[k]
			var gain := 0.0
			for tier in [1, 3, 6]:
				gain += _points_score(bid, sp, tier) - base[tier]
			here.append({"role": bid, "spread": sp, "gain": gain / 3.0})
		here.sort_custom(func(a, b): return a["gain"] > b["gain"])
		print("   %s  base %s  %d spreads" % [bid, base.values().map(func(x): return snappedf(x, 0.01)), here.size()])
		# What a stat is worth on its own: 5 points in it against 1, the
		# others at the base spread. They should come out about equal.
		for stat in cat.points["lines"][bid]["stats"]:
			var gain := 0.0
			for tier in [1, 3, 6]:
				for n in [1, 5]:
					var sp2: Dictionary = cat.base_points(bid)
					sp2[stat] = n
					gain += _points_score(bid, sp2, tier) * (1 if n == 5 else -1)
			print("      %-13s %+.3f a point" % [stat, gain / 12.0])
		for h in here.slice(0, 4) + here.slice(-4):
			print("      %+.2f %s" % [h["gain"], h["spread"].values()])
		rows.append_array(here)
	results["points"] = rows


## Averaged over several army mixes: one lucky fight says little.
func _spell_score(bid: String, spread: Dictionary, tier: int) -> float:
	var total := 0.0
	var mixes: Array = SPELL_MIXES.slice(0, 3) if quick else SPELL_MIXES
	for mix in mixes:
		total += _points_score(bid, spread, tier, mix)
	return total / mixes.size()


## Each different spell of a role against its base spread without one (the
## Support: with its default one). A spell that costs points is paid for.
func _run_spells() -> void:
	var rows: Array = []
	for bid in cat.spells:
		if one_role != "" and bid != one_role:
			continue
		var plain: Dictionary = cat.base_points(bid)
		var base := {}
		for tier in [1, 3, 6]:
			base[tier] = _spell_score(bid, plain, tier)
		var seen: Array = []
		for spell in ["none"] + cat.spells[bid]["choices"].keys():
			if not some_spells.is_empty() and not some_spells.has(spell):
				continue
			var gains: Array = []
			var a_point := 0.0
			var sp := plain.duplicate()
			sp["spell"] = spell
			if spell == "none":
				if not plain.has("spell"):
					continue   # the base has none either
			else:
				# Many families share an ability under another name.
				var choice = cat.spells[bid]["choices"][spell]
				var ab: Dictionary = choice.duplicate() if choice is Dictionary else cat.abilities[choice[-1]].duplicate()
				ab.erase("id")
				ab.erase("max_allies")
				if seen.has(ab):
					continue
				seen.append(ab)
				sp = cat.afford(bid, sp)
			for tier in [1, 3, 6]:
				gains.append(_spell_score(bid, sp, tier) - base[tier])
				if spell != "none" and sp.has("spell_power"):
					for n in [1, 5] if not (quick or no_power) else []:
						var more := sp.duplicate()
						more["spell_power"] = n
						a_point += _spell_score(bid, more, tier) * (1 if n == 5 else -1) / 12.0
			print("   %-16s %-10s tier 1 %+.2f  tier 3 %+.2f  tier 6 %+.2f   a point of spell power %+.3f" % ([bid, spell] + gains + [a_point]))
			rows.append({"role": bid, "spell": spell, "gain": gains, "spell_power": a_point})
	results["spells"] = rows
