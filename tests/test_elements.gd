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


## Mike, Dec 31: iron is weak to electricity, ground and rubber answer it.
func test_what_beats_lightning() -> void:
	var c := catalog()
	var bolt: Dictionary = c.abilities["electric_forked_lightning_1"]
	eq(c.element_pct(bolt, "electric_support_1", "knights_tank_1"), c.element_bonus, "iron conducts")
	ok(c.family_beats("electric", "knights"), "and Knights know it")
	eq(c.matchup_pct("knights_dps_1", "electric_dps_1"), 0, "iron is nothing against lightning")
	eq(c.matchup_pct("knights_dps_1", "slimes_tank_1"), c.matchup_bonus, "but still against other magic")
	for f in ["miners", "garden", "balloons"]:
		for spark in ["electric", "weather", "scientists"]:
			ok(c.family_beats(f, spark), "%s beat %s" % [f, spark])
			eq(c.matchup_pct("%s_dps_1" % spark, "%s_tank_1" % f), 0, "%s do nothing extra to %s" % [spark, f])
	eq(c.element_pct(c.abilities["dragons_fire_breath_1"], "dragons_support_1", "balloons_tank_1"), c.element_bonus, "rubber burns")


## Mike, Dec 31: a machine of rubber takes no extra damage from electricity.
func test_a_unit_may_be_of_rubber() -> void:
	var c := catalog()
	var bolt: Dictionary = c.abilities["electric_forked_lightning_1"]
	var dry := "appliances_tank_1"
	var rubber := "appliances_tank_2"
	eq([c.tag_of(rubber), c.material_tags(rubber), c.material_tags(dry)], ["mechanical", ["rubber"], []], "both tags at once")
	eq([c.element_pct(bolt, "electric_support_1", dry), c.element_pct(bolt, "electric_support_1", rubber)], [c.element_bonus, 0], "spells")
	eq([c.matchup_pct("electric_dps_1", dry), c.matchup_pct("electric_dps_1", rubber)], [c.matchup_bonus, 0], "ordinary hits")
	eq(c.matchup_pct("dragons_dps_1", rubber), c.matchup_bonus, "no help against fire")
	eq(c.matchup_pct(rubber, "electric_dps_1"), c.matchup_bonus, "and it hits back")
	var got := _spell("electric", rubber, [[3 * T, 0]])
	var u: Dictionary = c.units[rubber]
	eq(got[0], c.hit_damage({"hit": bolt["damage"], "attack": bolt["attack"]}, u["armor"], u["padding"]), "in a fight too")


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


## Mike, Dec 31: "make sure the hints are actually right". What a draft hint says
## about two families against what each creature of one does to each of the other.
func test_hints_match_the_damage() -> void:
	var c := catalog()
	var crew := {}
	for f in _made(c):
		crew[f] = c.heroes_of([f])
		for role in c.ROLES:
			crew[f] = crew[f] + c.line_of(c.painting_of(f, role))
		eq(crew[f].size(), 18, "%s: four lines and two heroes" % f)
		for id in c.signatures[f]:
			eq(str(c.abilities[id].get("element", c.family_elements.get(f, ""))), str(c.family_elements.get(f, "")), "%s has its family's element" % id)
	var share := {}
	for a in crew:
		for b in crew:
			var harder := 0
			for x in crew[a]:
				for y in crew[b]:
					harder += int(c.matchup_pct(x, y) > 0)
			var aura: bool = c.smites(a) != "" and c.smites(a) == c.tags[b]
			share[[a, b]] = 100 if aura else harder * 100 / 324
	var wrong: Array = share.keys().filter(func(p): return c.family_lead(p[0], p[1]) != share[p] - share[[p[1], p[0]]])
	eq(wrong, [], "every hint is what the fights do")
	ok(c.family_lead("electric", "appliances") > 0 and c.family_lead("electric", "appliances") < 100, "the rubber ones are left out")
	eq(c.family_lead("electric", "windup"), 100, "all of these are machines")


## The draft counts creatures by tag (Mike, Dec 31), and only those it works on.
func test_the_draft_counts_creatures() -> void:
	var c := catalog()
	var row := func(mine: Array, foes: Array, mark: String) -> Array:
		for r in c.counter_counts(mine, foes):
			if r["mark"] == mark:
				return [r["units"], r["targets"]]
		return []
	eq(row.call(["electric"], ["appliances"], "mechanical"), [18, 14], "four of the machines are rubber")
	eq(row.call(["electric"], [], "lightning"), [1, 0], "the Rubber Boot, nobody picked yet")
	eq(row.call(["miners"], ["electric", "weather"], "lightning"), [18, 36], "ground against both")
	eq(row.call(["appliances"], ["electric"], "lightning"), [4, 18], "the rubber ones hit back")
	for a in _made(c):
		for r in c.counter_counts([a], ["racers", "electric", "miners"]):
			ok(r["units"] <= 18 and r["targets"] <= 54, "%s: no creature twice" % a)
	eq(c.countered_and_countering("electric", ["appliances", "miners"]), [14, 22], "on its card; rubber machines counter it too")


## The same in a real fight: the first blow of a creature of each pair.
func test_a_blow_does_what_the_catalog_says() -> void:
	var c := catalog()
	for pair in [["electric_dps_1", "appliances_tank_1"], ["electric_dps_1", "appliances_tank_2"], ["electric_dps_1", "miners_tank_1"],
			["miners_dps_1", "electric_tank_1"], ["electric_dps_1", "knights_tank_1"], ["dragons_dps_1", "balloons_tank_1"]]:
		var sim := new_sim()
		var a := _unit(sim, 0, pair[0], 10 * T, 0, false)
		var b := _unit(sim, 1, pair[1], 10 * T + int(c.units[pair[0]]["reach_units"]) / 2 + 100)
		for k in 100:
			if _lost(b) > 0:
				break
			sim.step()
		var u: Dictionary = c.units[pair[1]]
		eq(_lost(b), c.hit_damage(sim.unit_stats(a), u["armor"], u["padding"], 1, false, c.matchup_pct(pair[0], pair[1])), "%s on %s" % pair)
