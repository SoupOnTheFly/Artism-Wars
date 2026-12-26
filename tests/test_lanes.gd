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


## Dec 21 balance lab: siege measured to a tower's edge used to stand just
## outside the tower's reach and was never shot. Towers now reach siege.
func test_siege_outranges_troops_but_not_towers() -> void:
	var cat := catalog()
	var longest := 0
	var siege_min := 1 << 40
	for id in cat.units:
		var u: Dictionary = cat.units[id]
		if u["attack"] == "siege":
			siege_min = mini(siege_min, int(u["reach_units"]))
		elif u["kind"] != "hero":
			longest = maxi(longest, int(u["reach_units"]))
	ok(siege_min > longest, "siege outranges every ordinary troop")
	var siege_max := 0
	for id in cat.units:
		if cat.units[id]["attack"] == "siege":
			siege_max = maxi(siege_max, int(cat.units[id]["reach_units"]))
	ok(siege_max + int(cat.defenses["tower_half_units"]) < int(cat.defenses["fixed_conv"]["outer"]["reach_units"]),
		"a tower reaches a siege troop that reaches the tower's edge")


## Mike, Dec 26: ranged heroes outrange the ordinary ranged troops, but not
## towers. They reach as far as siege, so they can shoot back at it.
func test_ranged_heroes_outrange_troops_but_not_towers() -> void:
	var cat := catalog()
	var longest := 0
	for id in cat.units:
		var u: Dictionary = cat.units[id]
		if u["kind"] != "hero" and u["attack"] != "siege":
			longest = maxi(longest, int(u["reach_units"]))
	for id in cat.assaults["heroes"]["roster"]:
		var h: Dictionary = cat.assaults["heroes"]["roster"][id]
		if h["side"] != "ranged":
			continue
		var reach := int(cat.units[id]["reach_units"])
		ok(reach > longest, "%s outranges every ordinary troop" % id)
		eq(reach, int(cat.units["heavy_tank"]["reach_units"]), "%s reaches as far as siege" % id)
		ok(reach + int(cat.defenses["tower_half_units"]) < int(cat.defenses["fixed_conv"]["outer"]["reach_units"]), "%s: but no tower" % id)
		if h["ability"].has("reach_units"):
			eq(int(h["ability"]["reach_units"]), reach, "%s casts as far as it shoots" % id)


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


## Mike's "butt sniffers": troops stuck behind allies. A shorter-reach troop
## slips through a longer-reach firing line, and troops may step onto the
## grass verge to get around a wall.
func test_no_butt_sniffers() -> void:
	var sim := new_sim()
	var lane := int(sim.map["lane_half_width_units"]) - 80
	# A wall of friendly siege across the whole lane, bombarding a foe.
	var lat := -lane
	while lat <= lane:
		var w := _unit(sim, 0, "page_rider", 2000, lat)
		w["ready_tick"] = 1 << 40
		lat += 160
	var foe := _unit(sim, 1, "guard", 2000 + 10 * T)
	foe["hp"] = 1 << 30
	foe["ready_tick"] = 1 << 40
	var archers: Array = []
	for i in 4:
		archers.append(_unit(sim, 0, "flurry", 1500, -210 + i * 140))
	sim.run_until(300)
	var reach := int(sim.catalog.units["flurry"]["reach_units"])
	ok(archers.all(func(a): return int(foe["pos"]) - int(a["pos"]) <= reach + 2 * 70),
		"every archer got past the siege line into reach (%s)" % str(archers.map(func(a): return a["pos"])))
	var walls: Array = sim.state["units"].filter(func(u): return u["unit"] == "page_rider")
	# An archer that stops in the line gets room; the siege goes on shooting.
	ok(walls.all(func(u): return absi(int(u["pos"]) - 2000) <= T), "the siege line keeps its place")


func test_troops_use_the_verge_but_not_the_ridge_bank() -> void:
	var sim := new_sim()
	var half := int(sim.map["lane_half_width_units"]) - 80
	var verge := int(sim.catalog.economy["lane_verge_units"])
	var side := int(sim.map["ridge_side"])
	var mid := int(sim.map["length_units"]) / 2
	eq(sim._lat_limit(mid, true, half, verge, 70), half + verge, "the grass beside the lane is open mid-field")
	eq(sim._lat_limit(mid, false, half, verge, 70), half + verge, "on both sides")
	var under_ridge: int = sim.pos_of(0, int(sim.catalog.terrain["pad_d_units"][2]))
	eq(sim._lat_limit(under_ridge, true, half, verge, 70), half, "but not up the ridge bank")
	eq(sim._lat_limit(under_ridge, false, half, verge, 70), half + verge, "the far side stays open there")
	ok(side != 0, "maps pick a ridge side")


func test_flyers_cut_across_bends() -> void:
	# Mike (Dec 21): on bent maps flyers leave the road and fly straight.
	var sim := new_sim([], 0, false, "m")
	var jeep := _unit(sim, 0, "bees_dps_1", 30 * T)
	var walker := _unit(sim, 0, "scout", 30 * T, 300)
	var start: Vector2i = sim.road_to_map(30 * T, 0)
	var goal: Vector2i = sim.road_to_map(sim.pos_of(1, 0), 0)
	sim.run_until(20 * 20)
	ok(jeep.has("at"), "the flyer keeps its own map point")
	var at := Vector2i(int(jeep["at"][0]), int(jeep["at"][1]))
	var flown := Vector2(at - start).length()
	var closer := Vector2(start - goal).length() - Vector2(at - goal).length()
	ok(closer > flown * 0.95, "it flew straight at the enemy end (%.0f of %.0f units)" % [closer, flown])
	ok(int(jeep["pos"]) > int(walker["pos"]) + 10 * T, "and got far ahead of a walker along the road (%d vs %d)" % [int(jeep["pos"]), int(walker["pos"])])
	eq(sim.map_to_road(at.x, at.y), Vector2i(int(jeep["pos"]), int(jeep["lat"])), "its road coordinates follow its map point")


func test_every_flyer_leaves_the_road_beside_an_army() -> void:
	# Mike (Dec 21 and 26): aerial units skip the path, siege included, also
	# while their side has ground troops.
	for map in ["m", "s", "u"]:
		for id in ["bees_dps_1", "bees_support_1", "soup_dps_1", "jeep", "balloons_siege_1"]:
			var sim := new_sim([], 0, false, map)
			var flyer := _unit(sim, 0, id, 30 * T)
			_unit(sim, 0, "scout", 30 * T, 300)
			sim.run_until(20 * 5)
			ok(flyer.has("at"), "%s flies straight on %s" % [id, map])


func test_the_quick_road_search_finds_the_same_spot() -> void:
	for map in ["straight", "u", "h", "m", "s"]:
		var sim := new_sim([], 0, false, map)
		var box := Rect2i(sim.road_to_map(0, 0), Vector2i.ZERO)
		for pos in range(0, int(sim.map["length_units"]), 400):
			box = box.expand(sim.road_to_map(pos, 0))
		box = box.grow(40 * T)
		var wrong := 0
		for x in range(box.position.x, box.end.x, 397):
			for y in range(box.position.y, box.end.y, 397):
				if sim._nearest_road(x, y) != _slow_nearest(sim, x, y):
					wrong += 1
		eq(wrong, 0, "every spot of %s" % map)


## The plain search over every segment, which the quick one must agree with.
func _slow_nearest(sim: RefCounted, x: int, y: int) -> Vector2i:
	var segs: Array = sim._route_segments()
	var best := Vector2i.ZERO
	var best_d2 := 1 << 62
	for i in segs.size():
		var g: Array = segs[i]
		var l := int(g[4])
		var rx := x - int(g[0])
		var ry := y - int(g[1])
		var along := (rx * int(g[2]) + ry * int(g[3])) / l
		var a := along
		if i > 0:
			a = maxi(a, 0)
		if i < segs.size() - 1:
			a = mini(a, l)
		var fx := int(g[0]) + int(g[2]) * a / l
		var fy := int(g[1]) + int(g[3]) * a / l
		var d2 := (x - fx) * (x - fx) + (y - fy) * (y - fy)
		if d2 < best_d2:
			best_d2 = d2
			best = Vector2i(int(g[5]) + a, (ry * int(g[2]) - rx * int(g[3])) / l)
	return best


func test_h_yards_sit_at_the_leg_tips() -> void:
	# Mike (Dec 21): on the H each side's players live at the top and bottom
	# leg tips; the Masterpiece stands at the junction.
	var sim := new_sim(_squads(2), 0, true, "h")
	var leg := int(sim.map["leg_units"])
	for s in [0, 1, 4, 5]:
		var home: Vector2i = sim.home_point(s)
		var road: Vector2i = sim.map_to_road(home.x, home.y)
		ok(absi(sim.d_of(int(sim.seat(s)["team"]), road.x)) <= 6 * T, "seat %d lives beside its Masterpiece" % s)
		eq(signi(road.y), -1 if s % 4 == 0 else 1, "seat %d at the %s tip" % [s, "top" if s % 4 == 0 else "bottom"])
		ok(absi(road.y) >= leg - 3 * T, "seat %d out at the end of its leg" % s)
		var back := -3 * T if int(sim.seat(s)["team"]) == 0 else 3 * T
		eq(sim.placement_block_reason(home.x + back, home.y), "", "seat %d can paint in its yard" % s)


func test_jammed_troops_wander_out_and_back() -> void:
	# Mike (Dec 21): a troop that neither moves nor attacks for about two
	# seconds steps out of the lane onto the grass, then comes back in.
	var sim := new_sim()
	var half := int(sim.map["lane_half_width_units"])
	var lat := -half + 70
	while lat <= half - 70:
		var g := _unit(sim, 0, "guard", 30 * T, lat)
		g["fx"] = {"stun": [100, 0, 1 << 40]}
		lat += 140
	var archer := _unit(sim, 0, "flurry", 28 * T)
	var wandered := false
	var widest := 0
	for i in 12 * 20:
		sim.step()
		wandered = wandered or archer.has("wander")
		widest = maxi(widest, absi(int(archer["lat"])))
	ok(wandered, "the jammed archer starts to wander")
	ok(widest > half, "it leaves the lane onto the verge (%d > %d)" % [widest, half])
	ok(int(archer["pos"]) > 31 * T, "and gets past the jam (pos %d)" % int(archer["pos"]))
	ok(absi(int(archer["lat"])) < widest, "then heads back toward the lane")
