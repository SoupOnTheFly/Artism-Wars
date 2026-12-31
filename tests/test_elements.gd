## Tags, elements and lightning (Mike, Dec 31): every tag has a counter and
## something it is strong against, and lightning is bad for machines.
extends "res://tests/test_base.gd"

const T := 200


func _unit(sim: RefCounted, team: int, unit_id: String, pos: int, lat := 0, idle := true) -> Dictionary:
	var u: Dictionary = sim._spawn_unit(team, unit_id, -1, 1, sim.current_tick())
	u["pos"] = pos
	u["lat"] = lat
	u["hp"] = 5000
	u["max_hp"] = 5000
	u.erase("joining")
	if idle:
		u["ready_tick"] = 1 << 40
	return u


func _lost(u: Dictionary) -> int:
	return int(u["max_hp"]) - int(u["hp"])


func _made(c: RefCounted) -> Array:
	return c.families.filter(func(f): return not c.progression["player_made"].has(f))


func test_every_tag_has_a_counter_and_a_prey() -> void:
	var c := catalog()
	for f in _made(c):
		ok(c.tag_beats.has(c.tags.get(f, "")), "%s has a tag" % f)
	for tag in c.tag_beats:
		eq(c.tag_beats[tag].size(), 1, "%s beats one" % tag)
		eq(c.tag_beats.values().filter(func(b): return b.has(tag)).size(), 1, "one beats %s" % tag)
		ok(c.elements.values().has(tag), "an element is strong against %s" % tag)
		ok(c.tags.values().count(tag) >= 4, "%s is no tag of a few" % tag)
	for e in c.elements:
		ok(c.family_elements.values().has(e), "somebody attacks with %s" % e)
	ok(c.family_beats("electric", "appliances"), "lightning beats machines")
	ok(not c.family_beats("appliances", "electric"), "not the other way round")


## Dragons (fire) hit something tasty harder than their tag alone would.
func test_ordinary_hits_carry_the_element() -> void:
	var c := catalog()
	eq(c.matchup_pct("dragons_dps_1", "candy_tank_1"), c.matchup_bonus, "fire on candy")
	eq(c.matchup_pct("dragons_dps_1", "racers_tank_1"), c.matchup_bonus, "magic on machines")
	eq(c.matchup_pct("dragons_dps_1", "cats_tank_1"), 0, "nothing on cats")
	eq(c.matchup_pct("custom_dps_1", "candy_tank_1"), 0, "a drawn family has neither")


## What a Support's spell of `family` does to each of three enemies.
func _spell(family: String, foe_id: String, places: Array) -> Array:
	var sim := new_sim()
	_unit(sim, 0, "%s_support_1" % family, 10 * T, 0, false)
	var foes: Array = places.map(func(p): return _unit(sim, 1, foe_id, 10 * T + p[0], p[1]))
	sim.step()
	return foes.map(_lost)


func test_forked_lightning() -> void:
	var c := catalog()
	var ab: Dictionary = c.abilities["electric_forked_lightning_1"]
	var got := _spell("electric", "cats_tank_1", [[3 * T, 0], [5 * T, 0], [5 * T, T], [12 * T, 0]])
	var cat: Dictionary = c.units["cats_tank_1"]
	var hit := func(n: int, pct: int) -> int: return c.hit_damage({"hit": n, "attack": ab["attack"]}, cat["armor"], cat["padding"], 1, false, pct)
	var less: int = int(ab["damage"]) * (100 - int(ab["falloff_pct"])) / 100
	eq(got, [hit.call(ab["damage"], 0), hit.call(less, 0), hit.call(less, 0), 0], "one bolt, two branches, nobody far away")


func test_lightning_is_bad_for_machines() -> void:
	var c := catalog()
	for id in ["electric_forked_lightning_1", "weather_thunderclap_1"]:
		var ab: Dictionary = c.abilities[id]
		var fridge: Dictionary = c.units["appliances_tank_1"]
		var got := _spell(id.get_slice("_", 0), "appliances_tank_1", [[3 * T, 0]])
		eq(got[0], c.hit_damage({"hit": ab["damage"], "attack": ab["attack"]}, fridge["armor"], fridge["padding"], 1, false, c.element_bonus), id)
	eq(c.element_pct(c.abilities["weather_thunderclap_1"], "custom_support_1", "appliances_tank_1"), c.element_bonus, "borrowed by a drawn creature too")


func test_fire_breath_burns_a_row() -> void:
	var got := _spell("dragons", "cats_tank_1", [[2 * T, 0], [4 * T, 0], [6 * T, 20], [4 * T, 3 * T]])
	ok(got[0] > 0 and got[1] > 0 and got[2] > 0, "everyone in the row")
	eq(got[3], 0, "nobody beside it")


func test_a_storm_strikes_until_the_hero_falls() -> void:
	var sim := new_sim()
	var hero: Dictionary = sim._spawn_unit(0, "weather_hero_ranged", -1, 1, 0)
	hero["pos"] = 10 * T
	hero.erase("joining")
	var foes: Array = [0, 1, 2].map(func(k): return _unit(sim, 1, "cats_tank_1", 15 * T, k * T))
	var bolts := 0
	for k in 40:
		sim.step()
		hero["ready_tick"] = 1 << 40   # it casts once and does nothing else
		bolts += sim.events.filter(func(e): return e["type"] == "bolt").size()
	ok(bolts >= 3, "several bolts")
	ok(foes.any(func(f): return _lost(f) > 0), "that hurt")
	ok(hero.has("tempest"), "and more to come")
	hero["hp"] = 0
	sim.step()
	sim.step()
	eq(sim.events.filter(func(e): return e["type"] == "bolt").size(), 0, "gone with the hero")


func test_a_storm_ends() -> void:
	var sim := new_sim()
	var ab: Dictionary = sim.catalog.assaults["heroes"]["roster"]["weather_hero_ranged"]["ability"]
	var hero: Dictionary = sim._spawn_unit(0, "weather_hero_ranged", -1, 1, 0)
	hero["pos"] = 10 * T
	hero.erase("joining")
	for k in 3:
		_unit(sim, 1, "cats_tank_1", 15 * T, k * T)
	sim.step()
	ok(hero.has("tempest"), "cast")
	hero["ready_tick"] = 1 << 40
	sim.run_until(sim.current_tick() + int(ab["tempest_ticks"]) + 3)
	ok(not hero.has("tempest"), "over")


func test_a_heros_chain_and_fork_reach_several() -> void:
	for kind in ["chain", "fork"]:
		var sim := new_sim()
		var id: String = "electric_hero_melee" if kind == "chain" else "electric_hero_ranged"
		eq(sim.catalog.assaults["heroes"]["roster"][id]["ability"]["kind"], kind, id)
		var hero: Dictionary = sim._spawn_unit(0, id, -1, 1, 0)
		hero["pos"] = 10 * T
		hero.erase("joining")
		var foes: Array = [0, 1, 2, 3].map(func(k): return _unit(sim, 1, "cats_tank_1", (13 + k) * T))
		sim.step()
		eq(foes.filter(func(f): return _lost(f) > 0).size(), 4, "%s hits all four" % kind)
