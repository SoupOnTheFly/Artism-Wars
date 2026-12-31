## Unit bodies (Mike's no-doomstack rule) and the Stage 2 combat traits.
extends "res://tests/test_base.gd"


func _unit(sim: RefCounted, team: int, kind: String, pos: int, lat := 0) -> Dictionary:
	var id: int = sim.state["next_id"]
	sim.state["next_id"] = id + 1
	var u := {"id": id, "team": team, "seat": team, "producer": -1, "unit": kind, "birth_tier": 1,
		"launch_tick": sim.current_tick(), "pos": pos, "lat": lat, "hp": int(sim.catalog.units[kind]["hp"]), "ready_tick": sim.current_tick()}
	sim.state["units"].append(u)
	return u


func _min_gap2(sim: RefCounted) -> int:
	var units: Array = sim.state["units"]
	var best := 1 << 62
	for i in units.size():
		for j in range(i + 1, units.size()):
			var dx: int = units[i]["pos"] - units[j]["pos"]
			var dy: int = units[i]["lat"] - units[j]["lat"]
			best = mini(best, dx * dx + dy * dy)
	return best


func test_launches_never_overlap() -> void:
	var sim := new_sim()
	sim.seat(0)["coins"] = 100000
	var seq := 0
	for plot in [13, 14, 15, 16, 17, 18, 7, 8]:
		seq += 1
		sim.submit({"seat": 0, "seq": seq, "type": "build", "building": "spring_bench", "at": yard_at(sim, 0, plot)})
		sim.run_until(sim.current_tick() + 90)
	var r: int = sim.catalog.economy["unit_body_radius_units"]
	var worst := 1 << 62
	for i in 600:
		sim.step()
		if sim.state["units"].size() > 1:
			worst = mini(worst, _min_gap2(sim))
	ok(sim.state["units"].size() >= 20, "plenty of units on the field (%d)" % sim.state["units"].size())
	ok(worst >= 4 * r * r, "no two bodies overlap (closest %d, needed %d)" % [worst, 4 * r * r])


func test_blocked_unit_steps_around() -> void:
	var sim := new_sim()
	var front := _unit(sim, 0, "scout", 2000)
	front["ready_tick"] = 1 << 40
	var dummy := _unit(sim, 1, "guard", 2200)   # holds the front scout in place
	dummy["ready_tick"] = 1 << 40
	var back := _unit(sim, 0, "mouse", 1800)
	sim.run_until(20)
	ok(back["lat"] != 0, "the blocked unit sidestepped instead of stacking")
	var dx: int = back["pos"] - front["pos"]
	var dy: int = back["lat"] - front["lat"]
	ok(dx * dx + dy * dy >= 160 * 160, "bodies stay apart")


func test_lane_width_is_respected() -> void:
	var sim := new_sim()
	var u := _unit(sim, 0, "scout", 1000, 10000)
	sim.step()
	var half: int = sim.map["lane_half_width_units"] - sim.catalog.economy["unit_body_radius_units"]
	ok(absi(u["lat"]) <= half + int(sim.catalog.economy["lane_verge_units"]), "units stay within the lane and its grass verge")
	eq(sim.map["lane_half_width_units"], 800, "1v1 lane is 8 tiles wide")


func test_splash_hits_up_to_three_more() -> void:
	var sim := new_sim()
	_unit(sim, 0, "soup_dps_1", 1000)
	var hit: Array = []
	for i in 5:
		var e := _unit(sim, 1, "guard", 1900 + (i % 3) * 150, (i - 2) * 150)
		e["ready_tick"] = 1 << 40
		hit.append(e)
	sim.step()
	var full := int(catalog().units["guard"]["hp"])
	var damaged := hit.filter(func(e): return e["hp"] < full)
	eq(damaged.size(), 4, "primary plus three splash targets")
	var losses: Array = damaged.map(func(e): return full - int(e["hp"]))
	losses.sort()
	var thrower: Dictionary = catalog().units["soup_dps_1"]
	var g: Dictionary = catalog().units["guard"]
	var direct: int = catalog().hit_damage(thrower, "heavy", int(g["padding"]))
	ok(losses[0] < direct, "splash hurts less than the direct hit")
	eq(losses, [losses[0], losses[0], losses[0], direct], "each target resolves its own armor and padding; splash takes a share (damage_pct)")


func test_pursuit_doubles_vs_ranged() -> void:
	var sim := new_sim()
	_unit(sim, 0, "dogs_dps_2", 1000)
	var spark := _unit(sim, 1, "spark", 1150)
	spark["ready_tick"] = 1 << 40
	sim.step()
	var dog: Dictionary = catalog().units["dogs_dps_2"]
	ok(dog["pursuit"] and catalog().units["spark"]["ranged"], "a hunter and a shooter")
	eq(int(catalog().units["spark"]["hp"]) - int(spark["hp"]), mini(int(catalog().units["spark"]["hp"]), catalog().hit_damage(dog, "light", 1, 1, true, catalog().matchup_pct("dogs_dps_2", "spark"))), "double damage")


func test_siege_prefers_the_objective() -> void:
	var sim := new_sim()
	var sh: Dictionary = sim.state["strongholds"][1]
	var jeep := _unit(sim, 0, "jeep", sh["pos"] - 300 - 900)
	var foe := _unit(sim, 1, "scout", sh["pos"] - 300 - 1000)
	foe["ready_tick"] = 1 << 40
	sim.step()
	var j: Dictionary = catalog().units["jeep"]
	eq(sh["max_hp"] - sh["hp"], int(j["hit"]) * int(j["structure_multiplier"]), "Jeep hits the Masterpiece")
	eq(foe["hp"], 120, "and ignores the troop in reach")
	eq(jeep["pos"], sh["pos"] - 1200, "holding position")


func test_melee_gets_past_a_firing_line() -> void:
	# A wall of friendly ranged troops holds position while shooting; a
	# melee troop behind it must still reach the enemy (Mike's playtest).
	var sim := new_sim()
	var lane := int(sim.map["lane_half_width_units"]) - 80
	var lat := -lane
	while lat <= lane:
		_unit(sim, 0, "spark", 2000, lat)
		lat += 160
	var dummy := _unit(sim, 1, "guard", 3200)
	dummy["hp"] = 1 << 30
	dummy["ready_tick"] = 1 << 40
	var scout := _unit(sim, 0, "scout", 1700)
	sim.run_until(200)
	ok(int(scout["pos"]) > 2150, "the melee troop slipped through the line (pos %d)" % int(scout["pos"]))
	ok(absi(int(dummy["pos"]) - int(scout["pos"])) <= 400, "and fights the enemy in front of it")
	var sparks: Array = sim.state["units"].filter(func(u): return u["unit"] == "spark")
	ok(sparks.all(func(u): return absi(int(u["pos"]) - 2000) <= 50), "the firing line keeps shooting from its place")


func _inside(sim: RefCounted) -> int:
	var units: Array = sim.state["units"]
	var body := 2 * int(sim.catalog.economy["unit_body_radius_units"])
	var out := 0
	for u in units:
		for v in units:
			if u["id"] != v["id"] and (int(u["pos"]) - int(v["pos"])) ** 2 + (int(u["lat"]) - int(v["lat"])) ** 2 < body * body:
				out += 1
				break
	return out


## Mike (Dec 26): "Units are STACKED". Melee slipped through shooters and
## stopped inside them.
func test_a_held_up_crowd_does_not_stack() -> void:
	var sim := new_sim()
	var dummy := _unit(sim, 1, "guard", 4000)
	dummy["hp"] = 1 << 40
	dummy["ready_tick"] = 1 << 40
	for k in 120:
		_unit(sim, 0, "spark" if k % 2 == 0 else "scout", 2600 - (k / 8) * 170, (k % 8 - 4) * 170)
	sim.run_until(500)
	var seen := 0
	for k in 100:
		sim.step()
		seen += _inside(sim)
	ok(seen <= 100 * 121 / 20, "hardly anyone stands inside another (%.1f of 121 on average)" % (seen / 100.0))


func test_troops_on_one_spot_step_apart() -> void:
	var sim := new_sim()
	var dummy := _unit(sim, 1, "guard", 3000)
	dummy["hp"] = 1 << 40
	dummy["ready_tick"] = 1 << 40
	for k in 6:
		_unit(sim, 0, "spark", 2000)["inside"] = true
	sim.run_until(60)
	eq(_inside(sim), 0, "six shooters from one spot stand apart")
	ok(sim.state["units"].all(func(u): return not u.has("inside")), "and nobody is marked any longer")
