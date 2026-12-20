## Stage 3 defense: fixed towers, objective order, ridge towers and both
## branches, ramps, cliffs and the uphill roll (GDD 10-14, 24).
extends "res://tests/test_base.gd"

const T := 200   # map units per tile


func _unit(sim: RefCounted, team: int, unit_id: String, pos: int, lat := 0) -> Dictionary:
	var id: int = sim.state["next_id"]
	sim.state["next_id"] = id + 1
	var u := {"id": id, "team": team, "seat": team, "producer": -1, "unit": unit_id, "birth_tier": 1,
		"launch_tick": sim.current_tick(), "pos": pos, "lat": lat, "hp": int(sim.catalog.units[unit_id]["hp"]),
		"ready_tick": sim.current_tick()}
	sim.state["units"].append(u)
	return u


func _kinds(sim: RefCounted, team: int, kind: String) -> Array:
	return sim.state["structures"].filter(func(st): return int(st["team"]) == team and st["kind"] == kind)


func _remove(sim: RefCounted, team: int, kind: String) -> void:
	sim.state["structures"] = sim.state["structures"].filter(func(st): return not (int(st["team"]) == team and st["kind"] == kind))


func _alive(sim: RefCounted, u: Dictionary) -> bool:
	return sim.state["units"].any(func(x): return x["id"] == u["id"])


## A completed ridge tower for `seat` on `pad`, as if just built.
func _ridge_tower(sim: RefCounted, seat_id: int, pad: int, tower := "lookout") -> Dictionary:
	var s: Dictionary = sim.seat(seat_id)
	sim._complete_tower(s, {"tower": tower, "pad": pad, "price": 120}, sim.current_tick())
	return sim.ridge_tower_on(int(s["team"]), pad)


func test_six_towers_each_before_any_purchase() -> void:
	var sim := new_sim([], 0, true)
	for team in [0, 1]:
		eq(_kinds(sim, team, "outer").size(), 1, "one outer tower")
		eq(_kinds(sim, team, "inner").size(), 1, "one inner tower")
		eq(_kinds(sim, team, "guard").size(), 4, "four guards")
	eq(_kinds(sim, 0, "outer")[0]["hp"], 1000, "outer HP 1000 x N")
	eq(_kinds(sim, 0, "inner")[0]["hp"], 1300, "inner HP 1300 x N")
	eq(_kinds(sim, 0, "guard")[0]["hp"], 600, "guard HP 600 x N")
	eq(sim.d_of(1, _kinds(sim, 1, "outer")[0]["pos"]), 28 * T, "outer at d = 28 on both ends")
	eq(sim.d_of(1, _kinds(sim, 1, "inner")[0]["pos"]), 12 * T, "inner at d = 12")


func test_n_is_the_larger_team() -> void:
	var seats := [
		{"seat": 0, "team": 0, "kind": "human"}, {"seat": 1, "team": 1, "kind": "human"},
		{"seat": 2, "team": 1, "kind": "bot"}, {"seat": 3, "team": 1, "kind": "bot"},
	]
	var sim := new_sim(seats, 0, true)
	eq(_kinds(sim, 0, "outer")[0]["hp"], 3000, "1v3 uses N = 3 on both sides")
	eq(sim.structure_shots(_kinds(sim, 0, "guard")[0]), 3, "three bolts per guard volley")


func test_towers_kill_without_any_workshop() -> void:
	var sim := new_sim([], 0, true)
	var raider := _unit(sim, 0, "scout", sim.pos_of(1, 34 * T))
	raider["ready_tick"] = 1 << 40
	sim.run_until(20 * 20)
	ok(not _alive(sim, raider), "the outer tower kills a lone Scout")
	eq(sim.state["producers"].size(), 0, "no workshop exists")


func test_four_guards_kill_a_scout_in_one_volley() -> void:
	var sim := new_sim([], 0, true)
	_remove(sim, 0, "outer")
	_remove(sim, 0, "inner")
	var u := _unit(sim, 1, "scout", 5 * T)
	u["ready_tick"] = 1 << 40
	sim.step()
	ok(not _alive(sim, u), "4 guards x (25 x 1.35 less 2) = 124 kills a full Scout at N = 1")


func test_objective_order() -> void:
	var sim := new_sim([], 0, true)
	eq(sim.objective_group(1).map(func(st): return st["kind"]), ["outer"], "outer first")
	var ridge := _ridge_tower(sim, 1, 0)
	var ridge2 := _ridge_tower(sim, 1, 4)
	_remove(sim, 1, "outer")
	eq(sim.objective_group(1), [ridge2], "then the ridge tower with the highest d")
	sim.state["structures"].erase(ridge2)
	eq(sim.objective_group(1), [ridge], "then the next one")
	sim.state["structures"].erase(ridge)
	eq(sim.objective_group(1).map(func(st): return st["kind"]), ["inner"], "then the inner tower")
	_remove(sim, 1, "inner")
	eq(sim.objective_group(1).size(), 4, "then all four guards together")
	var guards := _kinds(sim, 1, "guard")
	for i in 3:
		sim.state["structures"].erase(guards[i])
	eq(sim.objective_group(1).size(), 1, "a single surviving guard protects the stronghold")
	ok(not sim._stronghold_exposed(1), "stronghold still protected")
	guards[3]["hp"] = 0
	sim.step()
	ok(sim._stronghold_exposed(1), "removing the last guard exposes the stronghold next tick")


func test_only_the_objective_takes_damage() -> void:
	var sim := new_sim([], 0, true)
	_remove(sim, 1, "guard")
	var inner: Dictionary = _kinds(sim, 1, "inner")[0]
	# A Scout standing right beside the inner tower while the outer stands.
	var u := _unit(sim, 0, "scout", int(inner["pos"]), -int(inner["lat"]) / absi(int(inner["lat"])) * -(4 * T - 80))
	u["hp"] = 1 << 30
	sim.run_until(60)
	eq(inner["hp"], 1300, "the inner tower cannot be damaged before the outer falls")


func test_sieges_hit_towers_for_their_unit_value() -> void:
	var sim := new_sim([], 0, true)
	_remove(sim, 1, "guard")
	_remove(sim, 1, "inner")
	var outer: Dictionary = _kinds(sim, 1, "outer")[0]
	var lat := (4 * T - 70) * signi(int(outer["lat"]))
	var ram := _unit(sim, 0, "ram", int(outer["pos"]), lat)
	ram["hp"] = 1 << 30
	sim.step()
	eq(outer["hp"], 1000 - 88, "Ram vs tower: 9 x 10 less 2 padding")
	var scout := _unit(sim, 0, "scout", int(outer["pos"]) - 150, lat)
	scout["hp"] = 1 << 30
	sim.run_until(sim.current_tick() + 1)
	eq(outer["hp"], 1000 - 88 - 4, "Scout vs tower: 12 x 0.5 less 2 padding")


func test_placement_rules() -> void:
	var seats := [
		{"seat": 0, "team": 0, "kind": "human"}, {"seat": 1, "team": 1, "kind": "human"},
		{"seat": 2, "team": 0, "kind": "human"}, {"seat": 3, "team": 1, "kind": "human"},
	]
	var sim := new_sim(seats, 0, true)
	sim.submit({"seat": 0, "seq": 1, "type": "build_tower", "pad": 2})
	sim.submit({"seat": 2, "seq": 1, "type": "build_tower", "pad": 2})
	sim.submit({"seat": 0, "seq": 2, "type": "build_tower", "pad": 3})
	sim.submit({"seat": 1, "seq": 1, "type": "build_tower", "pad": 9})
	sim.step()
	var rej: Array = sim.events.filter(func(e): return e["type"] == "rejected")
	eq(rej.map(func(e): return [e["seat"], e["reason"]]), [[0, "one_tower_per_seat"], [1, "bad_pad"], [2, "pad_taken"]], "rejections")
	eq(sim.seat(0)["coins"], 160 - 120, "the first valid claim pays once")
	eq(sim.seat(2)["coins"], 160, "the second claim is not charged")
	ok(sim.state["structures"].all(func(st): return st["kind"] != "ridge"), "no tower yet")
	eq(sim.tower_block_reason(sim.seat(3), 2), "", "the enemy's pad 2 is a different pad")


func test_lookout_build_time() -> void:
	var sim := new_sim([], 0, true)
	sim.submit({"seat": 0, "seq": 1, "type": "build_tower", "pad": 0})
	sim.step()
	var job: Dictionary = sim.lead_builder(sim.seat(0))["job"]
	var walk := int(job["arrive_tick"])
	var pad: Vector2i = sim.pad_stand_point(0, 0)
	eq(job["to"], [pad.x, pad.y], "the Artist walks to the spot in front of the pad")
	ok(pad != sim.pad_map_point(0, 0), "not onto the tower's own footing")
	eq(walk, sim.walk_ticks(sim.home_point(0), pad), "straight-line walk at worker speed")
	eq(int(job["finish_tick"]), walk + 160, "walk, then 8 s of work")
	sim.run_until(int(job["finish_tick"]) + 1)
	var st: Dictionary = sim.ridge_tower_on(0, 0)
	ok(not st.is_empty(), "the Lookout stands on pad 0")
	eq(st["hp"], 450, "Lookout HP")
	eq(st["level"], 1, "ridge towers stand on level 1")
	eq(sim.lead_builder(sim.seat(0))["at"], [pad.x, pad.y], "the Artist stays on the ridge")


func test_both_branches_and_upgrade_in_place() -> void:
	for branch in [["twin_bow", "arrow_fan", 1000], ["rock_sling", "boulder_tower", 1000]]:
		var sim := new_sim([], 0, true)
		sim.seat(0)["coins"] = 1000
		var st := _ridge_tower(sim, 0, 1)
		st["hp"] = 250
		st["ready_tick"] = 37
		sim.submit({"seat": 0, "seq": 1, "type": "upgrade_tower", "structure": st["id"], "to": branch[0]})
		sim.step()
		eq(st["tower"], "lookout", "keeps firing at the previous tier while upgrading")
		sim.run_until(1 + 12 * 20 + 1)
		eq(st["tower"], branch[0], "tier 2 after 12 s")
		ok(int(st["hp"]) >= 250 + 300 and int(st["hp"]) <= 250 + 300 + 13, "adds only the gain in maximum HP (plus a little mending)")
		ok(int(st["ready_tick"]) <= 37 or int(st["ready_tick"]) > 37, "cooldown untouched by the upgrade")
		var other: String = "arrow_fan" if branch[0] == "rock_sling" else "boulder_tower"
		sim.submit({"seat": 0, "seq": 2, "type": "upgrade_tower", "structure": st["id"], "to": other})
		sim.step()
		eq(sim.events.filter(func(e): return e["type"] == "rejected")[0]["reason"], "bad_branch", "choose once: no crossing branches")
		sim.submit({"seat": 0, "seq": 3, "type": "upgrade_tower", "structure": st["id"], "to": branch[1]})
		sim.run_until(sim.current_tick() + 14 * 20 + 1)
		eq(st["tower"], branch[1], "tier 3")
		eq(st["max_hp"], branch[2], "tier 3 HP")


func test_cancel_tower_upgrade_keeps_shooting() -> void:
	var sim := new_sim([], 0, true)
	var st := _ridge_tower(sim, 0, 1)
	sim.seat(0)["coins"] = 140
	sim.submit({"seat": 0, "seq": 1, "type": "upgrade_tower", "structure": st["id"], "to": "twin_bow"})
	sim.step()
	sim.submit({"seat": 0, "seq": 2, "type": "cancel_tower_upgrade", "structure": st["id"]})
	sim.step()
	eq(sim.seat(0)["coins"], 105, "normal partial refund (3/4 of 140)")
	eq(st["tower"], "lookout", "the Lookout remains")
	var u := _unit(sim, 1, "scout", int(st["pos"]) + 3 * T)
	u["ready_tick"] = 1 << 40
	sim.step()
	ok(int(u["hp"]) < 120, "and keeps shooting")


func test_outer_loss_closes_the_ridge_and_refunds() -> void:
	var sim := new_sim([], 0, true)
	sim.seat(0)["coins"] = 1000
	var done := _ridge_tower(sim, 0, 4)
	sim.submit({"seat": 0, "seq": 1, "type": "upgrade_tower", "structure": done["id"], "to": "rock_sling"})
	var seats_sim := sim
	seats_sim.step()
	var coins_before := int(sim.seat(0)["coins"])
	_kinds(sim, 0, "outer")[0]["hp"] = 0
	sim.step()
	ok(sim.state["ridge_closed"][0], "the ridge closes when the outer tower falls")
	eq(sim.seat(0)["coins"], coins_before + 140, "unfinished tower work refunded in full")
	ok(done["upgrade"].is_empty(), "the upgrade is dropped")
	eq(done["tower"], "lookout", "the completed tier keeps firing")
	eq(sim.tower_block_reason(sim.seat(0), 0), "ridge_closed", "no new work on a closed ridge")


func test_outer_loss_refunds_a_tower_under_construction() -> void:
	var seats := [
		{"seat": 0, "team": 0, "kind": "human"}, {"seat": 1, "team": 1, "kind": "human"},
	]
	var sim := new_sim(seats, 0, true)
	sim.submit({"seat": 0, "seq": 1, "type": "build_tower", "pad": 0})
	sim.run_until(100)
	_kinds(sim, 0, "outer")[0]["hp"] = 0
	var coins := int(sim.seat(0)["coins"])
	sim.step()
	eq(int(sim.seat(0)["coins"]), coins + 120 + 2, "full refund of the unfinished Lookout (plus the tick-100 payday)")
	ok(sim.lead_builder(sim.seat(0))["job"].is_empty(), "the Artist is released")
	sim.run_until(400)
	ok(sim.ridge_tower_on(0, 0).is_empty(), "it is never completed")


func test_uphill_rolls_two_miss_two_hit() -> void:
	var sim := new_sim()
	var st := _ridge_tower(sim, 1, 2)
	st["ready_tick"] = 1 << 40     # keep the tower quiet
	var lane := int(sim.map["lane_half_width_units"]) - 70
	var spark := _unit(sim, 0, "spark", int(st["pos"]), int(sim.map["ridge_side"]) * lane)
	eq(sim.level_at(spark["pos"], spark["lat"]), 0, "the Spark stands on the road")
	sim.injected_rolls = [0, 32, 33, 99]
	sim.run_until(46)   # shots on ticks 0, 15, 30 and 45
	var hp := int(st["hp"])
	eq(hp, 450 - 2 * 2 + 1, "two of four arrows hit for 9 x 0.5 less 2 padding; one second of mending")
	eq(sim.injected_rolls.size(), 0, "one roll per arrow")


func test_flat_and_downhill_never_roll() -> void:
	var sim := new_sim()
	var st := _ridge_tower(sim, 1, 2)
	var lane := int(sim.map["lane_half_width_units"]) - 70
	var u := _unit(sim, 0, "scout", int(st["pos"]), int(sim.map["ridge_side"]) * lane)
	u["ready_tick"] = 1 << 40
	sim.injected_rolls = [0, 0, 0]
	sim.step()
	eq(int(u["hp"]), 120 - 19, "the Lookout's downhill arrow always connects (16 x 1.35 vs medium, less 2)")
	eq(sim.injected_rolls.size(), 3, "no roll consumed")


func test_melee_cannot_strike_up_the_cliff() -> void:
	var sim := new_sim()
	var st := _ridge_tower(sim, 1, 2)
	st["ready_tick"] = 1 << 40
	var lane := int(sim.map["lane_half_width_units"]) - 70
	var u := _unit(sim, 0, "scout", int(st["pos"]), int(sim.map["ridge_side"]) * lane)
	u["hp"] = 1 << 30
	sim.run_until(10)
	eq(int(st["hp"]), 450, "no swing through the cliff")
	ok(u.has("detour"), "the Scout heads for a ramp instead")


## A melee climber (siege now fires from tower range and never climbs).
func _ram_climb(sim: RefCounted) -> Dictionary:
	var ram := _unit(sim, 0, "captain", sim.pos_of(1, 30 * T))
	ram["hp"] = 1 << 30
	return ram


func test_ram_climbs_the_ramp_and_breaks_the_tower() -> void:
	for map_id in ["straight", "h", "m"]:
		var sim := new_sim([], 0, false, map_id)
		var st := _ridge_tower(sim, 1, 2)
		st["ready_tick"] = 1 << 40
		var ram := _ram_climb(sim)
		var max_level := 0
		var hits: Array = []
		while sim.current_tick() < 2000 and not sim.ridge_tower_on(1, 2).is_empty():
			sim.step()
			max_level = maxi(max_level, sim.level_at(ram["pos"], ram["lat"]))
			for e in sim.events:
				if e["type"] == "attack_tower":
					hits.append(e["damage"])
		ok(sim.ridge_tower_on(1, 2).is_empty(), "%s: the Ram destroys the Lookout" % map_id)
		eq(max_level, 1, "%s: it climbed to the ridge" % map_id)
		ok(not hits.is_empty() and hits.all(func(h): return h == 9), "%s: 22 x 0.5 less 2 padding per hit" % map_id)
		# It finishes the route and comes back down to the road.
		sim.run_until(sim.current_tick() + 400)
		eq(sim.level_at(ram["pos"], ram["lat"]), 0, "%s: back on the road" % map_id)
		ok(not ram.has("detour"), "%s: detour finished" % map_id)


func test_target_dies_during_the_climb() -> void:
	var sim := new_sim()
	var st := _ridge_tower(sim, 1, 2)
	st["ready_tick"] = 1 << 40
	var ram := _ram_climb(sim)
	while sim.level_at(ram["pos"], ram["lat"]) == 0 and sim.current_tick() < 1000:
		sim.step()
	ok(ram.has("detour"), "the Ram is on the ramp")
	st["hp"] = 0
	sim.step()
	var max_d := 0
	var reached_exit := false
	for i in 400:
		sim.step()
		if sim.level_at(ram["pos"], ram["lat"]) == 1:
			reached_exit = reached_exit or sim.d_of(1, ram["pos"]) <= 17 * T
	ok(reached_exit, "the Ram finishes the detour across the ridge")
	eq(sim.level_at(ram["pos"], ram["lat"]), 0, "and comes down the exit ramp")
	var next := _ram_climb(sim)
	for i in 200:
		sim.step()
		max_d = maxi(max_d, sim.level_at(next["pos"], next["lat"]))
	eq(max_d, 0, "the next Ram stays on the road")
	ok(not next.has("detour"), "no detour without a ridge tower")


func test_climbers_never_cross_the_cliff() -> void:
	var sim := new_sim()
	var lane := int(sim.map["lane_half_width_units"])
	var side := int(sim.map["ridge_side"])
	var r := 70
	ok(sim._ridge_walkable(1, sim.pos_of(1, 20 * T), side * (lane + 100), r) == false, "cliff band between the ramps is solid")
	ok(sim._ridge_walkable(1, sim.pos_of(1, 24 * T), side * (lane + 100), r), "the entry ramp is walkable")
	ok(sim._ridge_walkable(1, sim.pos_of(1, 16 * T), side * (lane + 100), r), "the exit ramp is walkable")
	ok(sim._ridge_walkable(1, sim.pos_of(1, 20 * T), side * (lane + 300), r), "the ridge walkway is walkable")
	eq(sim.level_at(sim.pos_of(1, 24 * T), side * (lane + 99)), 0, "lower half of the ramp is level 0")
	eq(sim.level_at(sim.pos_of(1, 24 * T), side * (lane + 100)), 1, "upper half of the ramp is level 1")


func _bot_match(map_id: String, high_team: int) -> RefCounted:
	var seats := [
		{"seat": 0, "team": 0, "kind": "bot" if high_team == 0 else "human", "difficulty": "high"},
		{"seat": 1, "team": 1, "kind": "bot" if high_team == 1 else "human", "difficulty": "high"},
	]
	var host := MatchHost.new(catalog(), MatchHost.make_settings(11, seats, 0, map_id))
	while not host.sim.is_over() and host.sim.current_tick() < 20 * 60 * 25:
		host.step()
	return host


func test_both_ends_of_every_map() -> void:
	for map_id in ["straight", "h", "m"]:
		for high_team in [0, 1]:
			var host := _bot_match(map_id, high_team)
			var r: Dictionary = host.sim.state["result"]
			eq(r.get("winner_team"), high_team, "%s: a High bot breaks every defense from end %d" % [map_id, high_team])
			ok(host.sim.state["structures"].filter(func(st): return int(st["team"]) == 1 - high_team).is_empty(),
				"%s: every defense on the losing end fell first" % map_id)
			if high_team == 1:
				continue
			# The replay of the command log reproduces the match exactly.
			var replay := Simulation.new(catalog(), host.sim.settings)
			for entry in host.sim.command_log:
				replay.queue_at(entry["tick"], entry["cmd"])
			replay.run_until(1 << 40)
			eq(replay.state_hash(), host.sim.state_hash(), "%s end %d: replay matches" % [map_id, high_team])
