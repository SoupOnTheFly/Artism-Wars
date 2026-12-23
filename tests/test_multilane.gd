## Maps with two, three and four lanes (Mike, Dec 23): the lanes' shape,
## each lane's own towers, and the toggle that sends a painting's troops
## down any of them.
extends "res://tests/test_base.gd"

const Route := preload("res://src/ui/route.gd")
const Terrain := preload("res://src/ui/terrain.gd")
const T := 200
const MAPS := {"lanes2": 2, "lanes3": 3, "lanes4": 4}


func _squads(n: int, kind := "human") -> Array:
	var seats: Array = []
	for team in 2:
		for k in n:
			seats.append({"seat": team * 4 + k, "team": team, "kind": kind, "difficulty": "high"})
	return seats


## A finished painting at a road position, as if a worker had built it.
func _painting(sim: RefCounted, seat_id: int, pos: int, lat: int) -> Dictionary:
	var at: Vector2i = sim.road_to_map(pos, lat)
	sim._complete_construction(sim.seat(seat_id), {"building": "army_tent", "to": [at.x, at.y], "price": 80}, sim.current_tick())
	var p: Dictionary = sim.state["producers"][-1]
	p["due_tick"] = 1 << 40   # the tests launch by hand
	return p


func _order(sim: RefCounted, cmd: Dictionary) -> String:
	cmd["seat"] = cmd.get("seat", 0)
	cmd["seq"] = int(sim.seat(cmd["seat"])["last_seq"]) + 1
	sim.submit(cmd)
	sim.step()
	for e in sim.events:
		if e["type"] == "rejected":
			return e["reason"]
	return ""


func test_lanes_fan_out_and_run_apart() -> void:
	for id in MAPS:
		for n in [1, 4]:
			var sim := new_sim(_squads(n), 0, true, id)
			var what := "%s %dv%d" % [id, n, n]
			var length := int(sim.map["length_units"])
			eq(sim.lane_count(), MAPS[id], what + ": lanes")
			for k in sim.lane_count():
				eq([sim.lane_center(k, 0), sim.lane_center(k, length)], [0, 0], what + ": every lane starts and ends at a Masterpiece")
				for pos in range(0, length, 700):
					eq(sim.lane_center(k, pos), sim.lane_center(k, length - pos), what + ": both ends alike")
				if k > 0:
					var gap: int = sim.lane_center(k, length / 2) - sim.lane_half(k, length / 2) - sim.lane_center(k - 1, length / 2) - sim.lane_half(k - 1, length / 2)
					ok(gap >= 12 * T, what + ": room to paint between lanes (%d)" % gap)
			for s in sim.state["seats"]:
				var home: Vector2i = sim.home_point(int(s["seat"]))
				eq(sim.placement_block_reason(home.x, home.y, int(s["team"])), "", what + ": seat %d can paint at home" % s["seat"])


func test_seats_spread_over_the_lanes() -> void:
	var sim := new_sim(_squads(4), 0, true, "lanes4")
	for team in 2:
		var homes: Array = range(4).map(func(k): return sim.home_lane(team * 4 + k))
		homes.sort()
		eq(homes, [0, 1, 2, 3], "four seats, four lanes")
	eq(new_sim([], 0, true, "lanes3").home_lane(0), 1, "one alone takes the middle")


func test_toggle_sends_new_troops_down_any_lane() -> void:
	for id in MAPS:
		var sim := new_sim([], 0, false, id)
		for sh in sim.state["strongholds"]:
			sh["hp"] = 1 << 40
		var at: Vector2i = sim.home_point(0)
		var road: Vector2i = sim.map_to_road(at.x, at.y)
		var p := _painting(sim, 0, road.x, road.y)
		var troops: Array = []
		for k in sim.lane_count():
			eq(_order(sim, {"type": "set_lane", "producer": p["id"], "lane": k}), "", "%s: toggled" % id)
			eq(int(p["lane"]), k, "%s: painting on lane %d" % [id, k + 1])
			troops.append(sim._spawn_unit(0, "scout", int(p["id"]), 1, sim.current_tick()))
			for i in 30:
				sim.step()
		var strayed := 0
		var arrived := {}
		var length := int(sim.map["length_units"])
		while sim.current_tick() < 100 * 20 and arrived.size() < troops.size():
			sim.step()
			for u in troops:
				if not u.has("joining") and not sim._in_strip(int(u["lane"]), int(u["pos"]), int(u["lat"])):
					strayed += 1
				if int(u["pos"]) > length - 4 * T:
					arrived[u["id"]] = true
		eq(troops.map(func(u): return int(u["lane"])), range(sim.lane_count()), "%s: each troop keeps the lane it left for" % id)
		eq(strayed, 0, "%s: nobody leaves their lane" % id)
		eq(arrived.size(), sim.lane_count(), "%s: every lane leads to the enemy Masterpiece" % id)


func test_painting_in_the_field_reaches_the_far_lane_round_the_ridges() -> void:
	var tr: Dictionary = new_sim([], 0, true, "lanes4").terrain
	var behind := int(tr["back_offset_units"]) + int(tr["bank_extra_units"]) + 2 * T
	# Beside the ridge and past it, below each lane and above its ridge, sent
	# to every lane.
	for d in [int(tr["exit_d_units"]), int(tr["pad_d_units"][2]), int(tr["entry_d_units"]) + 12 * T]:
		for off in [5 * T, -behind]:
			for from in 4:
				for to in 4:
					var sim := new_sim([], 0, true, "lanes4")
					var at: int = sim.lane_center(from, d) + signi(off) * sim.lane_half(from, d) + off
					var p := _painting(sim, 0, d, at)
					p["lane"] = to
					var u: Dictionary = sim._spawn_unit(0, "scout", int(p["id"]), 1, 0)
					var climbed := false
					while u.has("joining") and sim.current_tick() < 60 * 20:
						sim.step()
						climbed = climbed or sim.level_at(int(u["pos"]), int(u["lat"])) > 0
					var what := "from %d tiles off lane %d at d %d to lane %d" % [off / T, from + 1, d / T, to + 1]
					ok(not u.has("joining"), what + ": arrives")
					ok(not climbed, what + ": never over a ridge")


func test_new_painting_takes_the_nearest_lane() -> void:
	var sim := new_sim([], 0, true, "lanes4")
	var d := 60 * T
	for k in 4:
		eq(int(_painting(sim, 0, d, sim.lane_center(k, d) + sim.lane_half(k, d) + 3 * T)["lane"]), k, "beside lane %d" % (k + 1))
	eq(int(_painting(sim, 0, -3000, 400)["lane"]), sim.home_lane(0), "in its own grounds: the seat's lane")


func test_toggle_is_checked() -> void:
	var sim := new_sim([], 0, true, "lanes3")
	var mine := _painting(sim, 0, -2000, 0)
	var theirs := _painting(sim, 1, int(sim.map["length_units"]) + 2000, 0)
	eq(_order(sim, {"type": "set_lane", "producer": theirs["id"], "lane": 0}), "not_owner", "not the enemy's painting")
	eq(_order(sim, {"type": "set_lane", "producer": mine["id"], "lane": 3}), "bad_lane", "no fourth lane")
	eq(_order(sim, {"type": "set_lane", "producer": mine["id"], "lane": -1}), "bad_lane", "nor one before the first")
	eq(_order(sim, {"type": "rally_lane", "lane": 7}), "bad_lane", "hired troops neither")
	sim.settings["warmup"] = true
	eq(_order(sim, {"type": "set_lane", "producer": mine["id"], "lane": 2}), "", "free to choose before the match opens")
	var straight := new_sim()
	var p := _painting(straight, 0, -2000, 0)
	eq(_order(straight, {"type": "set_lane", "producer": p["id"], "lane": 0}), "bad_lane", "one road, nothing to choose")
	ok(not p.has("lane"), "and no lane on the painting")


func test_hired_troops_take_the_rally_lane() -> void:
	var sim := new_sim([], 0, true, "lanes3")
	var hero: String = sim.catalog.assaults["heroes"]["roster"].keys()[0]
	eq(int(sim._spawn_unit(0, hero, -1, 0, 0)["lane"]), 1, "the seat's own lane at first")
	eq(_order(sim, {"type": "rally_lane", "lane": 2}), "", "toggled")
	eq(int(sim._spawn_unit(0, hero, -1, 0, 0)["lane"]), 2, "then the chosen one")
	var p := _painting(sim, 0, -2000, 0)
	p["lane"] = 0
	eq(int(sim._spawn_unit(0, hero, int(p["id"]), 0, 0)["lane"]), 0, "a hero takes its painting's lane")


func test_each_lane_has_its_own_towers() -> void:
	for id in MAPS:
		var sim := new_sim(_squads(2), 0, true, id)
		var one := new_sim(_squads(2), 0, true)
		var lanes: int = sim.lane_count()
		var hp := func(s): return s.state["structures"].filter(func(st): return int(st["team"]) == 1 and st["kind"] != "guard").reduce(func(a, st): return a + int(st["hp"]), 0)
		ok(hp.call(sim) > hp.call(one) and hp.call(sim) < 2 * hp.call(one), "%s: lane towers together hold more than one lane's, less than twice" % id)
		for k in lanes:
			eq(sim.objective_group(1, k).map(func(st): return [st["kind"], int(st["lane"])]), [["outer", k]], "%s: lane %d faces its own outer tower" % [id, k + 1])
		# Lane 1 falls: its troops go on to the guards, the others do not.
		for st in sim.state["structures"]:
			if int(st["team"]) == 1 and int(st.get("lane", -1)) == 0:
				st["hp"] = 0
		eq(sim.objective_group(1, 0).size(), 4, "%s: the open lane leads to the guards" % id)
		eq(sim.objective_group(1, 1)[0]["kind"], "outer", "%s: the next lane is still held" % id)
		for st in sim.state["structures"]:
			if st["kind"] == "outer":
				var at: Vector2i = sim.road_to_map(int(st["pos"]), int(st["lat"]))
				ok(not sim.in_any_lane(int(st["pos"]), int(st["lat"])), "%s: towers stand beside the lanes, not on them" % id)
				eq(sim.level_at(int(st["pos"]), int(st["lat"])), 0, "%s: and not on a ridge (%s)" % [id, at])


func test_lookout_on_any_lanes_ridge() -> void:
	var sim := new_sim([], 0, true, "lanes3")
	eq(sim.pad_count(), 15, "five pads per lane")
	sim.seat(0)["coins"] = 1000
	eq(_order(sim, {"type": "build_tower", "pad": 12}), "", "a pad beside lane 3")
	while sim.current_tick() < 90 * 20 and sim.ridge_tower_on(0, 12).is_empty():
		sim.step()
	var st: Dictionary = sim.ridge_tower_on(0, 12)
	eq(int(st.get("lane", -1)), 2, "it guards lane 3")
	eq(sim.level_at(int(st["pos"]), int(st["lat"])), 1, "up on the ridge")


func test_melee_climbs_the_ridge_of_its_lane() -> void:
	var sim := new_sim([], 0, true, "lanes3")
	sim._complete_tower(sim.seat(1), {"tower": "lookout", "pad": 2, "price": 120}, 0)
	var ridge: Dictionary = sim.ridge_tower_on(1, 2)
	for st in sim.state["structures"]:
		st["ready_tick"] = 1 << 40
		if int(st["team"]) == 1 and st["kind"] == "outer":
			st["hp"] = 0
	sim.state["structures"] = sim.state["structures"].filter(func(st): return int(st["hp"]) > 0)
	var pos: int = sim.pos_of(1, int(sim.terrain["entry_d_units"]) + 6 * T)
	var u: Dictionary = sim._spawn_unit(0, "guard", -1, 0, 0)
	u["lane"] = 0
	u["pos"] = pos
	u["lat"] = sim.lane_center(0, pos)
	var before := int(ridge["hp"])
	while sim.current_tick() < 60 * 20 and int(ridge["hp"]) == before:
		sim.step()
	ok(int(ridge["hp"]) < before, "a melee troop walks up the ramp of lane 1's ridge")


func test_drawn_lanes_match_the_rules() -> void:
	for id in MAPS:
		var sim := new_sim(_squads(4), 0, true, id)
		var terrain := Terrain.new()
		terrain.setup(sim.catalog, sim.map, [4, 4])
		var route: RefCounted = terrain.route
		var wrong := 0
		for x in range(0, int(sim.map["length_units"]), 330):
			for y in range(-60 * T, 60 * T, 330):
				var p := Vector2(x, y) / float(T)
				var kind: int = terrain.kind_at(p)
				var near_edge := false
				for o in sim._ring(T / 2 + 1):
					near_edge = near_edge or sim.in_any_lane(x + o.x, y + o.y) != sim.in_any_lane(x, y)
				if near_edge or kind == Terrain.WALL or kind == Terrain.LINE_0 or kind == Terrain.LINE_1:
					continue
				if (kind == Terrain.ROAD or kind == Terrain.COURT) != sim.in_any_lane(x, y):
					wrong += 1
		eq(wrong, 0, "%s: the road is drawn where the lanes run" % id)
		for team in 2:
			for pad in sim.pad_count():
				var at: Vector2i = sim.pad_map_point(team, pad)
				eq(terrain.kind_at(Vector2(at) / float(T)), Terrain.PAD, "%s: pad %d is drawn" % [id, pad])
		for k in route.lane_count():
			ok(terrain.rect.has_point(route.point(route.length * 0.5, route.lane_center(k, route.length * 0.5))), "%s: lane %d is on the map" % [id, k + 1])


func test_bots_answer_an_attack_on_an_empty_lane() -> void:
	var host := MatchHost.new(catalog(), MatchHost.make_settings(5, [
		{"seat": 0, "team": 0, "kind": "bot", "difficulty": "high"},
		{"seat": 4, "team": 1, "kind": "human"}], 0, "lanes3"))
	var sim: RefCounted = host.sim
	while sim.current_tick() < 90 * 20:
		host.step()
	var mine: Array = sim.state["producers"]
	ok(not mine.is_empty() and mine.all(func(p): return int(p["lane"]) != 0), "nothing on lane 1 yet")
	for i in 5:
		var u: Dictionary = sim._spawn_unit(4, "scout", -1, 0, sim.current_tick())
		u["lane"] = 0
		u["pos"] = 60 * T
		u["lat"] = sim.lane_center(0, 60 * T) + i * 150
		u["hp"] = 1 << 30
	var answered := false
	for i in 25 * 20:
		host.step()
		answered = answered or mine.any(func(p): return int(p["lane"]) == 0)
	ok(answered, "a painting is switched to the attacked lane")
	eq(int(sim.seat(0)["rally_lane"]), 0, "and so are hired troops")


func test_replay_matches_on_four_lanes() -> void:
	var seats := _squads(2, "bot")
	seats[0]["kind"] = "human"
	var host := MatchHost.new(catalog(), MatchHost.make_settings(3, seats, 0, "lanes4"))
	var sim: RefCounted = host.sim
	while sim.current_tick() < 90 * 20:
		if sim.current_tick() == sim.warmup_end():
			sim.submit({"seat": 0, "seq": 1, "type": "build", "building": "army_tent", "at": yard_at(sim, 0, 13)})
		elif sim.current_tick() > 25 * 20 and sim.current_tick() % 200 == 0:
			for q in sim.state["producers"]:
				if int(q["seat"]) == 0:
					sim.submit({"seat": 0, "seq": sim.current_tick(), "type": "set_lane", "producer": q["id"], "lane": sim.current_tick() / 200 % 4})
		host.step()
	var used := {}
	for u in sim.state["units"]:
		if int(u["seat"]) == 0:
			used[u["lane"]] = true
	ok(used.size() > 1, "the toggle spread the troops (%s)" % [used.keys()])
	var again := Simulation.new(catalog(), sim.settings)
	for e in sim.command_log:
		again.queue_at(int(e["tick"]), e["cmd"])
	again.run_until(sim.current_tick())
	eq(again.state_hash(), sim.state_hash(), "same commands, same match")
