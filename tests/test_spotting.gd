## Mike (Dec 26): troops never let an enemy walk past. They spot enemies far
## along the road and across the whole lane and its grass, and go for them.
extends "res://tests/test_base.gd"

const T := 200


func _unit(sim: RefCounted, team: int, kind: String, pos: int, lat := 0) -> Dictionary:
	var u: Dictionary = sim._spawn_unit(team * 4, kind, -1, 1, sim.current_tick())
	u["pos"] = pos
	u["lat"] = lat
	u.erase("joining")
	return u


func _squads(map_id := "straight", defenses := false) -> RefCounted:
	var seats: Array = []
	for i in 4:
		seats.append({"seat": i, "team": 0, "kind": "human"})
		seats.append({"seat": 4 + i, "team": 1, "kind": "human"})
	return new_sim(seats, 0, defenses, map_id)


## The outermost place on the grass, away from the ridges.
func _edge(sim: RefCounted) -> int:
	return int(sim.map["lane_half_width_units"]) + int(sim.map["verge_units"]) - 100


func _hurt(u: Dictionary) -> bool:
	return int(u["hp"]) < int(u["max_hp"])


func test_enemies_on_opposite_edges_meet() -> void:
	for map_id in ["straight", "m", "s"]:
		var sim := _squads(map_id)
		var mid := int(sim.map["length_units"]) / 2
		var a := _unit(sim, 0, "scout", mid - 20 * T, _edge(sim))
		var b := _unit(sim, 1, "scout", mid + 20 * T, -_edge(sim))
		for k in 30 * 20:
			sim.step()
			if _hurt(a) and _hurt(b):
				break
		ok(_hurt(a) and _hurt(b), "%s: scouts from opposite edges of a 4v4 lane fight" % map_id)


func test_siege_on_the_grass_is_attacked() -> void:
	var sim := _squads()
	var mid := int(sim.map["length_units"]) / 2
	var siege := _unit(sim, 1, "page_rider", mid, _edge(sim))
	siege["fx"] = {"stun": [100, 0, 1 << 40]}
	var melee := _unit(sim, 0, "scout", mid - 10 * T, -_edge(sim))
	for k in 30 * 20:
		sim.step()
		if _hurt(siege):
			break
	ok(_hurt(siege), "a melee troop crosses the road to siege on the far grass")
	ok(absi(int(melee["pos"]) - mid) <= 3 * T, "instead of walking past it")


func test_a_troop_turns_back_for_an_enemy_behind_it() -> void:
	var sim := _squads()
	var mid := int(sim.map["length_units"]) / 2
	var a := _unit(sim, 0, "scout", mid + 10 * T)
	var b := _unit(sim, 1, "scout", mid - 10 * T)
	sim.run_until(20)
	ok(int(a["pos"]) < mid + 10 * T and int(b["pos"]) > mid - 10 * T, "both turn round")


func test_siege_goes_for_troops_too() -> void:
	var sim := _squads()
	var mid := int(sim.map["length_units"]) / 2
	var siege := _unit(sim, 0, "page_rider", mid, _edge(sim))
	var foe := _unit(sim, 1, "guard", mid, -_edge(sim))
	foe["fx"] = {"stun": [100, 0, 1 << 40]}
	for k in 30 * 20:
		sim.step()
		if _hurt(foe):
			break
	ok(_hurt(foe), "siege out of reach of an enemy walks over and shoots")
	ok(absi(int(siege["pos"]) - mid) <= 3 * T, "and does not march on past it")


func test_nobody_runs_past_a_tower() -> void:
	var sim := _squads("straight", true)
	var outer: Dictionary = sim.objective_group(1)[0]
	var x := int(outer["pos"])
	var a := _unit(sim, 0, "scout", x - 15 * T)
	sim.step()
	var alone := [int(a["pos"]), int(a["lat"])]
	a["pos"] = x - 15 * T
	a["lat"] = 0
	var b := _unit(sim, 1, "guard", x + 5 * T, -6 * T)
	b["fx"] = {"stun": [100, 0, 1 << 40]}
	sim.step()
	eq([int(a["pos"]), int(a["lat"])], alone, "it marches on the tower, not on the enemy behind it")


## Mike (Dec 26): "units seem to be ignoring towers to go fight other units".
func test_the_nearer_of_tower_and_troop_comes_first() -> void:
	for far in [10, 3]:   # tiles from the scout to the enemy behind it
		var sim := _squads("straight", true)
		var outer: Dictionary = sim.objective_group(1)[0]
		outer["max_hp"] = 1 << 40
		outer["hp"] = 1 << 40
		var a := _unit(sim, 0, "scout", int(outer["pos"]) - 5 * T, int(outer["lat"]))
		a["hp"] = 1 << 30
		a["max_hp"] = 1 << 30
		var b := _unit(sim, 1, "guard", int(a["pos"]) - far * T, int(outer["lat"]))
		b["fx"] = {"stun": [100, 0, 1 << 40]}
		var first := ""
		for k in 10 * 20:
			sim.step()
			for e in sim.events:
				if first == "" and int(e.get("from", -1)) == int(a["id"]):
					first = str(e["type"])
		eq(first, "attack_tower" if far > 5 else "attack", "an enemy %d tiles away, a tower 5 tiles away" % far)


func test_troops_close_behind_a_tower_do_not_draw_past_it() -> void:
	var sim := _squads("straight", true)
	var outer: Dictionary = sim.objective_group(1)[0]
	outer["hp"] = 1 << 40
	outer["max_hp"] = 1 << 40
	var a := _unit(sim, 0, "scout", int(outer["pos"]) - 2 * T, 0)
	a["hp"] = 1 << 30
	a["max_hp"] = 1 << 30
	var b := _unit(sim, 1, "guard", int(outer["pos"]) + 5 * T, 0)
	b["fx"] = {"stun": [100, 0, 1 << 40]}
	sim.run_until(10 * 20)
	ok(int(a["pos"]) < int(outer["pos"]) + 2 * T, "it stays at the tower")
	ok(int(outer["hp"]) < 1 << 40, "and fights it")


func test_free_flyers_keep_their_straight_line() -> void:
	# Mike (Dec 21): on bent maps flyers skip the path; they only turn for
	# enemies that are close.
	var spots: Array = []
	for with_foe in [false, true]:
		var sim := _squads("m")
		var jeep := _unit(sim, 0, "bees_dps_1", 30 * T)
		sim.step()
		sim.step()
		if with_foe:
			var foe := _unit(sim, 1, "guard", 45 * T, 8 * T)
			foe["fx"] = {"stun": [100, 0, 1 << 40]}
		sim.run_until(20)
		spots.append(jeep["at"].duplicate())
	eq(spots[1], spots[0], "an enemy 15 tiles down the road does not turn it")


func test_troops_come_back_to_the_lane() -> void:
	var sim := _squads()
	var a := _unit(sim, 0, "scout", 45 * T, _edge(sim))
	sim.run_until(10 * 20)
	ok(absi(int(a["lat"])) <= int(sim.map["lane_half_width_units"]), "a troop alone on the grass returns to the lane (lat %d)" % int(a["lat"]))
	ok(int(a["pos"]) > 55 * T, "while it marches on (pos %d)" % int(a["pos"]))


## Mike (Dec 26): "Units are getting stuck on the tower platforms." A crowd
## that is held up beside a ridge stays off its raised bank, as far as the
## bank is drawn, and nobody is moved sideways in one leap.
func test_a_held_up_crowd_stays_off_the_banks() -> void:
	for map_id in ["straight", "s", "lanes2"]:
		for team in 2:
			var sim := _squads(map_id, true)
			var foe := 1 - team
			for st in sim.state["structures"]:
				st["hp"] = 0 if st["kind"] == "outer" and int(st["team"]) == foe else 1 << 40
				st["max_hp"] = 1 << 40
			var side := int(sim.map["ridge_side"])
			var at: int = sim.pos_of(foe, int(sim.terrain["entry_d_units"]) - 2 * T)
			var mid: int = sim.lane_center(0, at)
			var half: int = sim.lane_half(0, at)
			for k in 16:
				var wall := _unit(sim, foe, "guard", at, mid - half + 80 + k * (2 * half - 160) / 15)
				wall["hp"] = 1 << 40
				wall["max_hp"] = 1 << 40
			var crowd: Array = []
			for k in 100:
				var from: int = sim.pos_of(foe, int(sim.terrain["entry_d_units"]) + 18 * T + k / 20 * 150)
				var u := _unit(sim, team, ["guard", "page_rider", "flurry"][k % 3], from, sim.lane_center(0, from) + side * (sim.lane_half(0, from) + mini(7 * T, int(sim.map["verge_units"]) - T) - k % 20 * 145))
				u["hp"] = 1 << 40
				u["max_hp"] = 1 << 40
				crowd.append(u)
			var leaps := 0
			var on_bank := 0
			for k in 25 * 20:
				var before: Array = crowd.map(func(u): return int(u["lat"]))
				sim.step()
				for i in crowd.size():
					var u: Dictionary = crowd[i]
					if absi(int(u["lat"]) - before[i]) > 100:
						leaps += 1
					if not u.has("detour") and sim._on_ridge_bank(int(u["pos"]), int(u["lat"])):
						on_bank += 1
			eq([leaps, on_bank], [0, 0], "%s, team %d: [leaps, times on the bank]" % [map_id, team])


func test_troops_painted_behind_a_ridge_walk_around_it() -> void:
	for map_id in ["straight", "m"]:
		var sim := _squads(map_id)
		var side := int(sim.map["ridge_side"])
		for d in [11, 20, 29]:
			var at: Vector2i = sim.road_to_map(d * T, side * (int(sim.map["lane_half_width_units"]) + 10 * T))
			eq(sim.placement_block_reason(at.x, at.y, 0), "", "%s: a painting fits behind the ridge at %d" % [map_id, d])
			sim._complete_construction(sim.seat(0), {"building": "army_tent", "to": [at.x, at.y], "price": 80}, 0)
			var p: Dictionary = sim.state["producers"].back()
			p["due_tick"] = 1 << 40
			var u: Dictionary = sim._spawn_unit(0, "scout", int(p["id"]), 1, 0)
			var climbed := false
			for k in 25 * 20:
				sim.step()
				climbed = climbed or sim._on_ridge_bank(int(u["pos"]), int(u["lat"]))
			ok(not climbed, "%s: from %d it never walks over the platform" % [map_id, d])
			ok(not u.has("joining"), "%s: from %d it reaches the lane" % [map_id, d])
