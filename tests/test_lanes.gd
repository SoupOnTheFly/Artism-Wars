## Mike's lane notes: a lane sized for the team, troops that leave their own
## painting and walk in from the grass, look-ahead steering, flyers, siege
## range and Heroic damage.
extends "res://tests/test_base.gd"

const T := 200


func _unit(sim: RefCounted, team: int, kind: String, pos: int, lat := 0) -> Dictionary:
	var id: int = sim.state["next_id"]
	sim.state["next_id"] = id + 1
	var u := {"id": id, "team": team, "seat": team, "producer": -1, "unit": kind, "birth_tier": 1,
		"launch_tick": sim.current_tick(), "pos": pos, "lat": lat, "hp": int(sim.catalog.units[kind]["hp"]),
		"max_hp": int(sim.catalog.units[kind]["hp"]), "ready_tick": sim.current_tick()}
	sim.state["units"].append(u)
	return u


func _squads(n: int) -> Array:
	var seats: Array = []
	for i in n:
		seats.append({"seat": i, "team": 0, "kind": "human"})
		seats.append({"seat": 4 + i, "team": 1, "kind": "human"})
	return seats


func test_lane_grows_with_the_team() -> void:
	var cat := catalog()
	var base := int(cat.maps["straight"]["lane_half_width_units"])
	var extra := int(cat.maps["straight"]["lane_extra_per_seat_units"])
	for n in [1, 2, 4]:
		var sim := new_sim(_squads(n))
		eq(int(sim.map["lane_half_width_units"]), base + extra * (n - 1), "%dv%d lane" % [n, n])
		for seat_id in [0, 4]:
			var y: Vector2i = sim.yard_point(seat_id, 0, int(cat.economy["yard_rows"]) / 2)
			ok(sim.placement_block_reason(y.x, y.y) != "in_lane", "%dv%d: the yard stays off the lane" % [n, n])
	ok(base + extra * 3 >= 4 * 500, "4v4 lane is more than four times the old 2.5-tile half width")


func test_troops_step_out_of_their_painting() -> void:
	var sim := new_sim()
	for sh in sim.state["strongholds"]:
		sh["hp"] = 1 << 40
	var half := int(sim.map["lane_half_width_units"])
	# A painting on the grass beside the lane, well up the road.
	var at: Vector2i = sim.road_to_map(30 * T, half + 3 * T)
	eq(sim.placement_block_reason(at.x, at.y), "", "a legal spot beside the lane")
	sim._complete_construction(sim.seat(0), {"building": "army_tent", "to": [at.x, at.y], "price": 80}, 0)
	var p: Dictionary = sim.state["producers"][0]
	var u: Dictionary = sim._spawn_unit(0, "scout", int(p["id"]), 1, 0)
	ok(absi(int(u["pos"]) - int(p["pos"])) <= 3 * T, "spawns beside its painting, not behind the Masterpiece (pos %d)" % int(u["pos"]))
	ok(absi(int(u["lat"])) > half - 70, "out on the grass")
	ok(u.has("joining"), "walking in")
	for i in 60:
		sim.step()
	ok(not u.has("joining"), "reached the lane")
	ok(absi(int(u["lat"])) <= half - 70, "and stays inside it")


func test_steering_starts_before_contact() -> void:
	var sim := new_sim()
	# A friendly Guard holds still in the middle of the lane, fighting.
	var guard := _unit(sim, 0, "guard", 3000)
	guard["hp"] = 1 << 30
	var foe := _unit(sim, 1, "guard", 3180)
	foe["hp"] = 1 << 30
	foe["ready_tick"] = 1 << 40
	var mouse := _unit(sim, 0, "mouse", 2300)
	var veered := false
	while sim.current_tick() < 40:
		sim.step()
		if int(mouse["pos"]) < 3000 - 2 * 140 and absi(int(mouse["lat"])) > 0:
			veered = true
	ok(veered, "the Mouse starts going around before it reaches the Guard")


func test_flyers_pass_over_ground_troops() -> void:
	var sim := new_sim()
	var lane := int(sim.map["lane_half_width_units"]) - 70
	var lat := -lane
	while lat <= lane:
		var g := _unit(sim, 0, "guard", 2000, lat)
		g["ready_tick"] = 1 << 40
		lat += 140
	var foe := _unit(sim, 1, "guard", 6000)
	foe["hp"] = 1 << 30
	foe["ready_tick"] = 1 << 40
	var walls: Array = sim.state["units"].filter(func(x): return x["unit"] == "guard" and x["team"] == 0)
	for g in walls:
		g["hp"] = 1 << 30
	var jeep := _unit(sim, 0, "jeep", 1600)
	ok(bool(sim.catalog.units["jeep"]["flying"]), "Hangar Mural troops fly")
	sim.run_until(60)
	ok(int(jeep["pos"]) > 2100, "the flyer crossed the wall of ground troops (pos %d)" % int(jeep["pos"]))


func test_siege_reaches_as_far_as_towers() -> void:
	var cat := catalog()
	var longest := 0
	var siege_min := 1 << 40
	for id in cat.units:
		var u: Dictionary = cat.units[id]
		if u["attack"] == "siege":
			siege_min = mini(siege_min, int(u["reach_units"]))
		else:
			longest = maxi(longest, int(u["reach_units"]))
	ok(siege_min > longest, "siege outranges every other troop")
	eq(siege_min, int(cat.defenses["fixed_conv"]["outer"]["reach_units"]), "and matches tower reach")


func test_heroes_are_heroic() -> void:
	var cat := catalog()
	for id in cat.assaults["heroes"]["roster"]:
		eq(cat.units[id]["attack"], "heroic", "%s attacks with Heroic" % id)
		eq(cat.units[id]["armor"], "heroic", "%s wears Heroic armor" % id)
	var a := {"hit": 40, "attack": "heroic"}
	for armor in ["light", "medium", "heavy", "heroic", "tower", "stronghold"]:
		eq(cat.hit_damage(a, armor, 0), 40, "Heroic is even against %s" % armor)
	for atk in ["slashing", "piercing", "blunt"]:
		eq(cat.hit_damage({"hit": 20, "attack": atk}, "heroic", 0), 20, "%s has no bonus on Heroic armor" % atk)
