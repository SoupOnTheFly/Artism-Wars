## The counter families (Mike, Dec 30): each Support gives everyone nearby the
## answer to one kind of enemy.
extends "res://tests/test_base.gd"

const T := 200


func _unit(sim: RefCounted, team: int, unit_id: String, pos: int, lat := 0, idle := false) -> Dictionary:
	var u: Dictionary = sim._spawn_unit(team, unit_id, -1, 1, sim.current_tick())
	u["pos"] = pos
	u["lat"] = lat
	u.erase("joining")
	if idle:
		u["ready_tick"] = 1 << 40
	return u


## What one attack of `mine` does to `foe`, with an idle Support of `family`
## ("" for none) on the side of seat `side`.
func _one_hit(family: String, mine_id: String, foe_id: String, side := 0, prepare := Callable()) -> int:
	var sim := new_sim()
	if family != "":
		var r: Dictionary = sim.catalog.units["spark"].duplicate()
		r["abilities"] = [sim.catalog.signatures[family][0]]
		sim._own_rules[side] = {"spark": r}
		_unit(sim, side, "spark", (10 if side == 0 else 11) * T, 300, true)
	var mine := _unit(sim, 0, mine_id, 10 * T)
	var foe := _unit(sim, 1, foe_id, 10 * T + 150, 0, true)
	sim.injected_rolls = [0, 0, 0]   # every chance to miss comes true
	if prepare.is_valid():
		prepare.call(sim, mine, foe)
	sim.step()
	return int(foe["max_hp"]) - int(foe["hp"])


func _amount(family: String) -> int:
	var c := rules()
	return int(c.abilities[c.signatures[family][0]]["amount"])


func test_detectives_never_miss() -> void:
	eq(_one_hit("", "scout", "ghosts_tank_1"), 0, "the ghost dodges")
	ok(_one_hit("detectives", "scout", "ghosts_tank_1") > 0, "but not a detective's friends")
	var hexed := func(sim, mine, _foe): sim._add_fx(mine, "curse", 60, 0, 400)
	eq(_one_hit("", "scout", "guard", 0, hexed), 0, "hexed, so it misses")
	ok(_one_hit("detectives", "scout", "guard", 0, hexed) > 0, "no hex helps either")
	var c := rules()
	var g: Dictionary = c.units["guard"]
	eq(_one_hit("detectives", "scout", "guard"), c.hit_damage(c.units["scout"], g["armor"], g["padding"], 1, false, _amount("detectives")), "and a little more damage")


func test_detectives_see_through_dodging_auras() -> void:
	var beside := func(sim, _mine, _foe):
		var r: Dictionary = sim.catalog.units["spark"].duplicate()
		r["abilities"] = [sim.catalog.signatures["ninjas"][0]]
		sim._own_rules[1] = {"spark": r}
		_unit(sim, 1, "spark", 12 * T, 300, true)
	eq(_one_hit("", "spark", "guard", 0, beside), 0, "a ninja's friend dodges the shot")
	var sim := new_sim()
	var r: Dictionary = sim.catalog.units["scout"].duplicate()
	r["abilities"] = [sim.catalog.signatures["detectives"][0]]
	sim._own_rules[0] = {"scout": r}
	var both := func(s, m, f):
		beside.call(s, m, f)
		s._own_rules[0] = {"scout": r}
		_unit(s, 0, "scout", 10 * T, 300, true)
	ok(_one_hit("", "spark", "guard", 0, both) > 0, "not from a detective's friend")


func test_miners_hit_through_armor() -> void:
	var c := rules()
	var g: Dictionary = c.units["captain"]
	var pad := int(g["padding"])
	var thin := pad - pad * _amount("miners") / 100
	ok(thin < pad, "less armor")
	eq(_one_hit("miners", "scout", "captain"), c.hit_damage(c.units["scout"], g["armor"], thin), "part of it is ignored")


func test_knights_take_less_from_shots_only() -> void:
	var shot := _one_hit("", "spark", "guard")
	eq(_one_hit("knights", "spark", "guard", 1), maxi(shot * (100 - _amount("knights")) / 100, 1), "a shot")
	eq(_one_hit("knights", "scout", "guard", 1), _one_hit("", "scout", "guard"), "a blow as ever")


func test_firefighters_take_less_from_blows_only() -> void:
	var blow := _one_hit("", "scout", "guard")
	eq(_one_hit("firefighters", "scout", "guard", 1), maxi(blow * (100 - _amount("firefighters")) / 100, 1), "a blow")
	eq(_one_hit("firefighters", "spark", "guard", 1), _one_hit("", "spark", "guard"), "a shot as ever")


func test_farm_is_for_flyers() -> void:
	var c := rules()
	var bird: Dictionary = c.units["birds_dps_1"]
	ok(bird["flying"], "birds fly")
	eq(_one_hit("farm", "scout", "birds_dps_1"), c.hit_damage(c.units["scout"], bird["armor"], bird["padding"], 1, false, _amount("farm")), "all of it")
	var g: Dictionary = c.units["guard"]
	eq(_one_hit("farm", "scout", "guard"), c.hit_damage(c.units["scout"], g["armor"], g["padding"], 1, false, _amount("farm") / 5), "a fifth")


func test_holy_is_for_the_undead() -> void:
	var c := rules()
	var hit := func(foe: String, more: int) -> int: return c.hit_damage(c.units["mouse"], c.units[foe]["armor"], c.units[foe]["padding"], 1, false, more)
	for foe in ["skeletons_tank_1", "zombies_dps_1"]:
		eq(c.tag_of(foe), "undead", foe)
		eq(_one_hit("holy", "mouse", foe), hit.call(foe, maxi(_amount("holy"), c.matchup_pct("mouse", foe))), "harder on the undead")
	eq(_one_hit("holy", "mouse", "guard"), _one_hit("", "mouse", "guard"), "the living feel nothing")
	eq(c.tag_of("ghosts_hero_melee"), "undead", "heroes too")
	for f in ["ghosts", "skeletons", "zombies", "vampires"]:
		ok(c.family_beats("holy", f), "Holy beats %s" % f)
		ok(not c.family_beats(f, "holy"), "and not the other way round")


func test_a_tag_and_a_kind_do_not_add_up() -> void:
	var c := rules()
	# Dogs are rushers and beat helpers, which Zombies are.
	var foe: Dictionary = c.units["zombies_tank_1"]
	ok(c.matchup_pct("dogs_dps_1", "zombies_tank_1") > 0, "a better kind")
	eq(_one_hit("holy", "dogs_dps_1", "zombies_tank_1"), c.hit_damage(c.units["dogs_dps_1"], foe["armor"], foe["padding"], 1, false, maxi(_amount("holy"), c.matchup_bonus)), "only the bigger one counts")


func test_holy_mends_a_little() -> void:
	var sim := new_sim()
	var hurt := _unit(sim, 0, "guard", 10 * T, 0, true)
	_unit(sim, 0, "holy_support_1", 10 * T + 300, 0, true)
	hurt["hp"] = 50
	for i in int(sim.catalog.tps):
		sim.step()
	eq(int(hurt["hp"]), 50 + int(sim.catalog.abilities["holy_holy_light_1"]["mend"]), "its share a second")


func test_counters_replay_the_same() -> void:
	var hashes: Array = []
	for run in 2:
		var seats := two_seats("bot", "bot")
		seats[0]["families"] = ["detectives", "miners", "holy", "farm"]
		seats[1]["families"] = ["ghosts", "turtles", "zombies", "birds"]
		var host := MatchHost.new(catalog(), MatchHost.make_settings(5, seats, 0, "u"))
		while host.sim.current_tick() < 100 * 20 and not host.sim.is_over():
			host.step()
		hashes.append(host.sim.state_hash())
	eq(hashes[0], hashes[1], "same seed, same hash")


func test_families_hit_harder_what_they_beat() -> void:
	var c := rules()
	var hits := func(a: String, b: String) -> int: return c.hit_damage(c.units[a], c.units[b]["armor"], c.units[b]["padding"], 1, false, c.matchup_pct(a, b))
	ok(c.matchup_pct("detectives_dps_1", "ninjas_tank_1") > 0, "Detectives beat Ninjas")
	eq(c.matchup_pct("ninjas_tank_1", "detectives_dps_1"), 0, "not the other way round")
	ok(c.matchup_pct("detectives_hero_ranged", "ninjas_hero_melee") > 0, "heroes too")
	eq(c.matchup_pct("custom_dps_1", "ninjas_tank_1"), 0, "a drawn family has no kind")
	eq(_one_hit("", "knights_tank_1", "archers_tank_1"), hits.call("knights_tank_1", "archers_tank_1"), "in a fight")
	ok(hits.call("knights_tank_1", "archers_tank_1") > c.hit_damage(c.units["knights_tank_1"], c.units["archers_tank_1"]["armor"], c.units["archers_tank_1"]["padding"]), "and it is more")
