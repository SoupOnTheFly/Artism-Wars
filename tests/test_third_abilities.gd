## The Support abilities of the 20 families of Dec 29 (Mike): one test per kind.
extends "res://tests/test_base.gd"

const T := 200
const FAMILIES := ["zombies", "vampires", "appliances", "games", "disco", "pajamas", "turtles", "cavemen", "fireworks", "scientists",
	"doctors", "safari", "ants", "space", "sports", "movies", "office", "fastfood", "egypt", "fruits"]


func _unit(sim: RefCounted, team: int, unit_id: String, pos: int, lat := 0, idle := false) -> Dictionary:
	var u: Dictionary = sim._spawn_unit(team, unit_id, -1, 1, sim.current_tick())
	u["pos"] = pos
	u["lat"] = lat
	u.erase("joining")
	if idle:
		u["ready_tick"] = 1 << 40
	return u


## The first ability of a family's Support, given to seat 0's "spark".
func _spark_with(sim: RefCounted, seat: int, family: String) -> Dictionary:
	var aid: String = sim.catalog.signatures[family][0]
	var r: Dictionary = sim.catalog.units["spark"].duplicate()
	r["abilities"] = [aid]
	sim._own_rules[seat] = {"spark": r}
	return sim.catalog.abilities[aid]


func test_every_new_family_plays_its_own_ability() -> void:
	var c := catalog()
	var seen := {}
	for f in c.distinct_families():
		var ab: Dictionary = c.abilities[c.signatures[f][0]] if c.signatures.has(f) else {}
		if ab.is_empty() or c.progression["player_made"].has(f):
			continue
		var what := str(ab.get("stat", ab["kind"]))
		if FAMILIES.has(f):
			ok(not seen.has(what), "%s: nobody else has %s" % [f, what])
		seen[what] = true


## What one attack of seat 0's scout does to a guard, with a Support of
## `family` beside it ("" for none).
func _one_hit(family: String, prepare := Callable()) -> Dictionary:
	var sim := new_sim()
	if family != "":
		_spark_with(sim, 0, family)
		_unit(sim, 0, "spark", 10 * T - 300, 0, true)["skill_ready"] = 1 << 40
	var mine := _unit(sim, 0, "scout", 10 * T)
	var foe := _unit(sim, 1, "guard", 10 * T + 150, 0, true)
	sim.injected_rolls = [0, 0, 0]
	if prepare.is_valid():
		prepare.call(sim, mine, foe)
	sim.step()
	return {"sim": sim, "mine": mine, "foe": foe, "dealt": foe["max_hp"] - foe["hp"]}


func test_luck_doubles_a_hit() -> void:
	var lucky := _one_hit("games")
	var c: RefCounted = lucky["sim"].catalog
	var foe: Dictionary = c.units["guard"]
	eq(lucky["dealt"], c.hit_damage(c.units["scout"], foe["armor"], foe["padding"], 1, false, 100), "a lucky roll")
	var unlucky := func(sim, _m, _f): sim.injected_rolls = [99, 99]
	eq(_one_hit("games", unlucky)["dealt"], _one_hit("")["dealt"], "and one that is not")


func test_frenzy_and_cull_ask_for_low_health() -> void:
	var plain: int = _one_hit("")["dealt"]
	eq(_one_hit("cavemen")["dealt"], plain, "calm while healthy")
	ok(_one_hit("cavemen", func(_s, m, _f): m["hp"] = m["max_hp"] / 3)["dealt"] > plain, "furious when hurt")
	eq(_one_hit("egypt")["dealt"], plain, "no mercy needed")
	var low := func(_s, _m, f): f["max_hp"] *= 3
	eq(_one_hit("", low)["dealt"] - _one_hit("egypt", low)["dealt"] < 0, true, "harder on the badly hurt")


func test_mirrors_hurt_the_shooter_only() -> void:
	for ranged in [true, false]:
		var sim := new_sim()
		_spark_with(sim, 0, "disco")
		_unit(sim, 0, "spark", 10 * T, 300, true)
		_unit(sim, 0, "guard", 10 * T, 0, true)
		var foe := _unit(sim, 1, "spark" if ranged else "scout", 10 * T + (800 if ranged else 150))
		sim.step()
		eq(foe["hp"] < foe["max_hp"], ranged, "ranged: %s" % ranged)


func test_the_drowsy_attack_slower() -> void:
	var gaps: Array = []
	for fam in ["", "pajamas"]:
		var sim := new_sim()
		if fam != "":
			_spark_with(sim, 0, fam)
		_unit(sim, 0, "spark", 10 * T - 300, 0, true)
		_unit(sim, 0, "guard", 10 * T, 0, true)
		var foe := _unit(sim, 1, "scout", 10 * T + 150)
		sim.step()
		gaps.append(foe["ready_tick"])
	ok(gaps[1] > gaps[0], "later: %s" % [gaps])


## A Support of the family hits a guard, once.
func _shot(family: String, target := "guard") -> Dictionary:
	var sim := new_sim()
	var ab := _spark_with(sim, 0, family)
	var from := _unit(sim, 0, "spark", 10 * T)
	var foe := _unit(sim, 1, target, 14 * T, 0, true)
	sim.step()
	from["ready_tick"] = 1 << 40
	from["skill_ready"] = 1 << 40
	return {"sim": sim, "ab": ab, "from": from, "foe": foe}


func test_blind_and_tired() -> void:
	var s := _shot("movies")
	eq(s["foe"]["fx"]["curse"][0], int(s["ab"]["miss_pct"]), "blinded")
	s = _shot("office")
	eq(s["foe"]["fx"]["weak"][0], int(s["ab"]["weak_pct"]), "worn out")


func test_juice_heals_whoever_hits() -> void:
	var s := _shot("fruits")
	var sim: RefCounted = s["sim"]
	var mine := _unit(sim, 0, "scout", 14 * T - 150)
	mine["hp"] = 5
	mine["ready_tick"] = sim.current_tick()
	sim.step()
	ok(mine["hp"] > 5, "a sip")


func test_the_fuse_goes_off_with_the_neighbours() -> void:
	var s := _shot("fireworks")
	var sim: RefCounted = s["sim"]
	var friend := _unit(sim, 1, "guard", 14 * T, 200, true)
	var far := _unit(sim, 1, "guard", 24 * T, 0, true)
	sim.run_until(int(s["ab"]["duration_ticks"]) - 2)
	eq(friend["hp"], friend["max_hp"], "not yet")
	sim.run_until(int(s["ab"]["duration_ticks"]) + 3)
	ok(friend["hp"] < friend["max_hp"], "the one beside it")
	eq(far["hp"], far["max_hp"], "not the one far off")
	ok(not s["foe"].has("fx"), "it burns once")
	var hp: int = friend["hp"]
	sim.run_until(100)
	eq(friend["hp"], hp, "and that was all")


func test_the_fuse_goes_off_when_its_bearer_falls() -> void:
	var s := _shot("fireworks")
	var friend := _unit(s["sim"], 1, "guard", 14 * T, 200, true)
	s["foe"]["hp"] = 0
	s["sim"].step()
	ok(friend["hp"] < friend["max_hp"], "at once")


func test_the_infected_get_up_on_the_other_side() -> void:
	var s := _shot("zombies")
	var sim: RefCounted = s["sim"]
	s["foe"]["hp"] = 0
	sim.step()
	var risen: Array = sim.state["units"].filter(func(u): return u.has("ends"))
	eq(risen.size(), 1, "one helper")
	eq(int(risen[0]["team"]), 0, "on the Support's side")
	risen[0]["hp"] = 0
	sim.run_until(400)
	ok(not sim.state["units"].any(func(u): return u.has("ends")), "for a while only")
	s = _shot("zombies", "hall_monitor")
	ok(not s["foe"].get("fx", {}).has("infect"), "heroes don't catch it")


func test_transfuse_moves_health() -> void:
	var sim := new_sim()
	var ab := _spark_with(sim, 0, "vampires")
	_unit(sim, 0, "spark", 10 * T)
	var hurt := _unit(sim, 0, "guard", 11 * T, 0, true)
	hurt["hp"] = 5
	for k in 5:
		_unit(sim, 1, "guard", 14 * T, k * 150, true)
	sim.step()
	eq(sim.state["units"].filter(func(u): return u["team"] == 1 and u["hp"] < u["max_hp"]).size(), int(ab["max_targets"]), "as many as it says")
	ok(hurt["hp"] > 5, "and the hurt friend drinks")


func test_charge_is_used_up_by_one_attack() -> void:
	var sim := new_sim()
	var ab := _spark_with(sim, 0, "appliances")
	_unit(sim, 0, "spark", 10 * T - 300)
	var mine := _unit(sim, 0, "scout", 10 * T, 0, true)
	var foe := _unit(sim, 1, "guard", 10 * T + 150, 0, true)
	sim.step()
	eq(mine["fx"]["charge"][0], int(ab["power_pct"]), "charged")
	var hits: Array = []
	for k in 2:
		sim.state["units"][0]["ready_tick"] = 1 << 40
		mine["ready_tick"] = sim.current_tick()
		var hp: int = foe["hp"]
		sim.step()
		hits.append(hp - foe["hp"])
	ok(hits[0] > hits[1], "one big hit: %s" % [hits])


func test_brace_blocks_and_grudge_hastens() -> void:
	var sim := new_sim()
	var ab := _spark_with(sim, 0, "turtles")
	_unit(sim, 0, "spark", 10 * T)
	var mine := _unit(sim, 0, "guard", 11 * T, 0, true)
	_unit(sim, 1, "guard", 15 * T, 0, true)
	sim.step()
	eq(mine["fx"]["guard"][0], int(ab["guard_pct"]), "braced")
	sim = new_sim()
	ab = _spark_with(sim, 0, "sports")
	var s := _unit(sim, 0, "spark", 10 * T, 0, true)
	mine = _unit(sim, 0, "guard", 11 * T, 0, true)
	s["hp"] = 0
	sim.step()
	eq(mine["fx"]["haste"][0], int(ab["haste_pct"]), "for the team")


func test_shrink_and_snipe_pick_the_healthiest() -> void:
	for fam in ["scientists", "space"]:
		var sim := new_sim()
		var ab := _spark_with(sim, 0, fam)
		_unit(sim, 0, "spark", 10 * T)
		var near := _unit(sim, 1, "scout", 13 * T, 0, true)
		var big := _unit(sim, 1, "hall_monitor", 15 * T, 0, true)
		sim.step()
		eq(near["hp"], near["max_hp"], "%s: not the nearest" % fam)
		if fam == "space":
			ok(big["hp"] < big["max_hp"], "the meteor lands")
		else:
			eq([big["fx"]["weak"][0], big["fx"]["mark"][0]], [int(ab["shrink_pct"]), int(ab["shrink_pct"])], "small, weak and soft")


func test_cure_heals_and_washes() -> void:
	var sim := new_sim()
	_spark_with(sim, 0, "doctors")
	_unit(sim, 0, "spark", 10 * T)
	var mine := _unit(sim, 0, "guard", 11 * T, 0, true)
	mine["hp"] = 50
	sim._add_fx(mine, "poison", 1, 0, 400)
	sim._add_fx(mine, "haste", 20, 0, 400)
	sim.step()
	ok(mine["hp"] > 50, "better")
	ok(not mine["fx"].has("poison") and mine["fx"].has("haste"), "the bad goes, the good stays")


func test_stomp_and_call() -> void:
	var sim := new_sim()
	var ab := _spark_with(sim, 0, "safari")
	_unit(sim, 0, "spark", 10 * T)
	var foe := _unit(sim, 1, "guard", 12 * T, 0, true)
	sim.step()
	ok(foe["hp"] < foe["max_hp"], "hurt")
	eq(foe["fx"]["chill"][0], int(ab["slow_pct"]), "and slow")
	sim = new_sim()
	ab = _spark_with(sim, 0, "ants")
	_unit(sim, 0, "spark", 10 * T)
	_unit(sim, 1, "guard", 15 * T, 0, true)
	sim.step()
	eq(sim.state["units"].filter(func(u): return u.has("ends") and u["team"] == 0).size(), 1, "one more")


func test_feast_feeds_the_most_hurt() -> void:
	var sim := new_sim()
	var ab := _spark_with(sim, 0, "fastfood")
	_unit(sim, 0, "spark", 10 * T, 0, true)
	var mine := _unit(sim, 0, "guard", 11 * T, 0, true)
	mine["hp"] = 5
	_unit(sim, 1, "scout", 14 * T, 0, true)["hp"] = 0
	sim.step()
	eq(mine["hp"], mini(5 + int(ab["amount"]), mine["max_hp"]), "a snack")


func test_new_abilities_replay_the_same() -> void:
	var hashes: Array = []
	for run in 2:
		var seats := two_seats("bot", "bot")
		seats[0]["families"] = ["zombies", "vampires", "games", "fireworks"]
		seats[1]["families"] = ["ants", "movies", "fruits", "disco"]
		var host := MatchHost.new(catalog(), MatchHost.make_settings(5, seats, 0, "u"))
		while host.sim.current_tick() < 120 * 20 and not host.sim.is_over():
			host.step()
		hashes.append(host.sim.state_hash())
	eq(hashes[0], hashes[1], "same seed, same hash")
