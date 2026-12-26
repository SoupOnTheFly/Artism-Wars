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
	var b := _unit(sim, 1, "guard", x + 5 * T, 6 * T)
	b["fx"] = {"stun": [100, 0, 1 << 40]}
	sim.step()
	ok(int(a["pos"]) > x - 15 * T, "it marches on")
	eq(int(a["lat"]), 0, "at the tower, not at the enemy behind it")


func test_troops_come_back_to_the_lane() -> void:
	var sim := _squads()
	var a := _unit(sim, 0, "scout", 45 * T, _edge(sim))
	sim.run_until(10 * 20)
	ok(absi(int(a["lat"])) <= int(sim.map["lane_half_width_units"]), "a troop alone on the grass returns to the lane (lat %d)" % int(a["lat"]))
	ok(int(a["pos"]) > 55 * T, "while it marches on (pos %d)" % int(a["pos"]))
