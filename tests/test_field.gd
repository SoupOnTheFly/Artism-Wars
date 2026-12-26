## The open field: workers walk anywhere, towers shoot them and they come
## back home after the respawn time; paintings go anywhere off the lane and
## troops hit the ones in reach.
extends "res://tests/test_base.gd"

const Route := preload("res://src/ui/route.gd")
const Bot := preload("res://src/sim/bot.gd")
const Terrain := preload("res://src/ui/terrain.gd")


func _unit(sim: RefCounted, team: int, kind: String, pos: int, lat := 0) -> Dictionary:
	var id: int = sim.state["next_id"]
	sim.state["next_id"] = id + 1
	var u := {"id": id, "team": team, "seat": team, "producer": -1, "unit": kind, "birth_tier": 1,
		"launch_tick": sim.current_tick(), "pos": pos, "lat": lat, "hp": int(sim.catalog.units[kind]["hp"]),
		"max_hp": int(sim.catalog.units[kind]["hp"]), "ready_tick": sim.current_tick()}
	sim.state["units"].append(u)
	return u


func _point(v: Vector2i) -> Array:
	return [v.x, v.y]


func test_placement_rules() -> void:
	var sim := new_sim([], 0, true)
	var upt: int = sim.catalog.units_per_tile
	var mid: int = sim.map["length_units"] / 2
	var half: int = sim.map["lane_half_width_units"]
	var lane: Vector2i = sim.road_to_map(mid, 0)
	eq(sim.placement_block_reason(lane.x, lane.y), "in_lane", "not on the road")
	# Just clear of the lane edge on the side away from the ridges.
	var side: int = -int(sim.map["ridge_side"])
	var edge: Vector2i = sim.road_to_map(mid, side * (half + upt / 2 + upt))
	eq(sim.placement_block_reason(edge.x, edge.y), "", "right beside the lane is allowed")
	var hug: Vector2i = sim.road_to_map(mid, side * (half + upt))
	eq(sim.placement_block_reason(hug.x, hug.y), "in_lane", "a painting may not overhang the lane")
	var pad: Vector2i = sim.pad_map_point(0, 2)
	eq(sim.placement_block_reason(pad.x, pad.y), "on_ridge", "not on the ridge")
	var outer: Dictionary = sim.state["structures"].filter(func(st): return st["kind"] == "outer" and int(st["team"]) == 0)[0]
	var by_tower: Vector2i = sim.road_to_map(int(outer["pos"]), int(outer["lat"]) + signi(int(outer["lat"])) * upt)
	eq(sim.placement_block_reason(by_tower.x, by_tower.y), "near_tower", "towers keep their footing")
	var far: Vector2i = sim.road_to_map(mid, side * 20 * upt)
	eq(sim.placement_block_reason(far.x, far.y), "", "far out in the field is fine")
	var off: Rect2i = sim.field_rect()
	eq(sim.placement_block_reason(off.end.x + upt, mid), "out_of_bounds", "not off the map")
	for plot in range(1, 31):
		var at: Array = yard_at(sim, 0, plot)
		if plot != 13 and plot != 1 and plot != 7:
			continue
		eq(sim.placement_block_reason(int(at[0]), int(at[1])), "", "yard cell %d is open" % plot)


func test_allies_paint_anywhere_without_plots() -> void:
	var seats := [
		{"seat": 0, "team": 0, "kind": "human"},
		{"seat": 1, "team": 0, "kind": "human"},
		{"seat": 4, "team": 1, "kind": "human"},
	]
	var sim := new_sim(seats)
	var spot: Array = yard_at(sim, 1, 13)
	sim.submit({"seat": 0, "seq": 1, "type": "build", "building": "army_tent", "at": spot})
	sim.submit({"seat": 1, "seq": 1, "type": "build", "building": "army_tent", "at": spot})
	sim.step()
	eq(sim.events.filter(func(e): return e["type"] == "rejected").map(func(e): return e["reason"]), ["too_close"], "the first painter takes the spot, in any yard")
	ok(sim.lead_builder(sim.seat(0))["job"]["kind"] == "construct", "seat 0 walks into its teammate's yard")


func test_tower_kills_worker_who_comes_back_home() -> void:
	var sim := new_sim([], 0, true)
	var upt: int = sim.catalog.units_per_tile
	var outer: Dictionary = sim.state["structures"].filter(func(st): return st["kind"] == "outer" and int(st["team"]) == 1)[0]
	var target: Vector2i = sim.road_to_map(int(outer["pos"]), int(outer["lat"]) - 3 * upt)
	sim.submit({"seat": 0, "seq": 1, "type": "move", "to": _point(target)})
	var down := {}
	while down.is_empty() and sim.current_tick() < 1500:
		sim.step()
		for e in sim.events:
			if e["type"] == "builder_down":
				down = e
	ok(not down.is_empty(), "the enemy outer tower shoots the Artist down")
	var t: int = sim.current_tick() - 1
	var lead: Dictionary = sim.lead_builder(sim.seat(0))
	eq(int(lead["dead_until"]), t + 200, "back in 10 s")
	eq(lead["at"], _point(sim.home_point(0)), "waits at home")
	sim.submit({"seat": 0, "seq": 2, "type": "build", "building": "army_tent", "at": yard_at(sim, 0, 14)})
	sim.step()
	eq(sim.events.filter(func(e): return e["type"] == "rejected").map(func(e): return e["reason"]), ["builder_down"], "a fallen worker takes no orders")
	sim.run_until(t + 201)
	eq(int(lead["dead_until"]), 0, "up again")
	eq(int(lead["hp"]), int(lead["max_hp"]), "at full health")


func test_fallen_worker_refunds_its_job() -> void:
	var sim := new_sim([], 0, true)
	var lead: Dictionary = sim.lead_builder(sim.seat(0))
	sim.submit({"seat": 0, "seq": 1, "type": "build", "building": "army_tent", "at": yard_at(sim, 0, 13)})
	sim.run_until(40)   # working, 40 coins spent... 80 paid
	lead["hp"] = 0
	sim.step()
	eq(int(sim.seat(0)["coins"]), 160 - 80 + 4 + 60, "75% back, as if canceled")
	ok(lead["job"].is_empty(), "the job is gone")
	ok(sim.state["producers"].is_empty(), "no painting")


func test_troops_hit_paintings_in_reach_only() -> void:
	var sim := new_sim()
	var upt: int = sim.catalog.units_per_tile
	var mid: int = sim.map["length_units"] / 2
	var half: int = sim.map["lane_half_width_units"]
	var side: int = -int(sim.map["ridge_side"])
	var near: Vector2i = sim.road_to_map(mid, side * (half + 2 * upt))
	var far: Vector2i = sim.road_to_map(mid + 4 * upt, side * (half + 14 * upt))
	for at in [near, far]:
		sim.state["producers"].append({"id": 900 + sim.state["producers"].size(), "seat": 1, "at": _point(at), "pos": sim.map_to_road(at.x, at.y).x,
			"lat": sim.map_to_road(at.x, at.y).y, "building": "army_tent", "unit": "scout", "tier": 1, "spent": 80,
			"cycle_start": 0, "due_tick": 1 << 30, "waiting": false, "upgrade": {}, "hp": 500, "max_hp": 500})
	var archer := _unit(sim, 0, "spark", mid, side * (half - 100))
	sim.run_until(60)
	var hp: Array = sim.state["producers"].map(func(p): return int(p["hp"]))
	ok(hp[0] < 500, "a painting beside the lane is shot")
	eq(hp[1], 500, "one far from the lane is out of reach")
	ok(archer["pos"] == mid, "the archer holds position while it shoots")


func test_opening_pause_blocks_building_but_not_walking() -> void:
	var sim := new_sim()
	sim.settings["warmup"] = true
	var end: int = sim.warmup_end()
	eq(end, 10 * sim.catalog.tps, "ten second opening pause")
	var spot := yard_at(sim, 0, 13)
	sim.submit({"seat": 0, "seq": 1, "type": "build", "building": "army_tent", "at": spot})
	sim.submit({"seat": 1, "seq": 1, "type": "move", "to": yard_at(sim, 1, 1)})
	sim.step()
	var why: Array = sim.events.filter(func(e): return e["type"] == "rejected").map(func(e): return e["reason"])
	eq(why, ["warmup"], "only the build is refused")
	while sim.current_tick() < end:
		sim.step()
	sim.submit({"seat": 0, "seq": 2, "type": "build", "building": "army_tent", "at": spot})
	sim.step()
	eq(sim.events.filter(func(e): return e["type"] == "rejected").size(), 0, "building opens after the pause")


## Mike (Dec 23): plan during the countdown, start when it ends.
func test_opening_pause_takes_orders_on_the_list() -> void:
	var sim := new_sim()
	sim.settings["warmup"] = true
	var end: int = sim.warmup_end()
	var s: Dictionary = sim.seat(0)
	var w: Dictionary = sim.lead_builder(s)
	var coins := int(s["coins"])
	var spot := yard_at(sim, 0, 13)
	sim.submit({"seat": 0, "seq": 1, "type": "build", "building": "army_tent", "at": spot, "queue": true})
	sim.submit({"seat": 0, "seq": 2, "type": "build", "building": "army_tent", "at": yard_at(sim, 0, 14), "queue": true})
	sim.submit({"seat": 0, "seq": 3, "type": "hire_hero", "queue": true})
	sim.step()
	eq(sim.events.filter(func(e): return e["type"] == "rejected").map(func(e): return e["reason"]), ["warmup"], "only listed orders are taken")
	eq([w["queue"].size(), w["job"]], [2, {}], "planned, not started")
	sim.submit({"seat": 0, "seq": 4, "type": "unqueue", "order": w["queue"][1]["id"]})
	sim.run_until(end - 2)
	# Still on a walk when the pause ends.
	sim.submit({"seat": 0, "seq": 5, "type": "move", "to": yard_at(sim, 0, 1)})
	sim.run_until(end)
	eq([w["queue"].size(), w["job"]["kind"]], [1, "move"], "nothing starts before the end; walking is free")
	ok(int(s["coins"]) >= coins, "and nothing is paid")
	var before := int(s["coins"])
	sim.step()
	eq([w["queue"].size(), w["job"].get("kind", ""), w["job"].get("to", [])], [0, "construct", spot], "the plan starts on the first open tick")
	ok(int(s["coins"]) < before, "and is paid then")
	var replay := Simulation.new(rules(), sim.settings)
	for entry in sim.command_log:
		replay.queue_at(int(entry["tick"]), entry["cmd"])
	replay.run_until(sim.current_tick())
	eq(replay.state_hash(), sim.state_hash(), "a replay agrees")


func test_enemy_grounds_are_walled_off() -> void:
	var sim := new_sim([], 0, true)
	var upt: int = sim.catalog.units_per_tile
	var theirs: Array = yard_at(sim, 1, 13)
	eq(sim.grounds_of(int(theirs[0]), int(theirs[1])), 1, "the blue yard is blue's grounds")
	eq(sim.placement_block_reason(int(theirs[0]), int(theirs[1]), 0), "enemy_grounds", "red may not paint in blue's grounds")
	eq(sim.placement_block_reason(int(theirs[0]), int(theirs[1]), 1), "", "blue paints there")
	sim.submit({"seat": 0, "seq": 1, "type": "build", "building": "army_tent", "at": theirs})
	sim.step()
	eq(sim.state["seats"][0]["builders"][0]["job"], {}, "the build is refused")
	# Right against the wall, outside its opening.
	var w: int = sim.catalog.terrain["wall_d_units"]
	var by_wall: Vector2i = sim.road_to_map(w, -int(sim.map["ridge_side"]) * (sim.wall_gap_units() + 4 * upt))
	eq(sim.placement_block_reason(by_wall.x, by_wall.y, 0), "near_wall", "no painting against the wall")
	var mid: Vector2i = sim.road_to_map(sim.map["length_units"] / 2, -int(sim.map["ridge_side"]) * 20 * upt)
	eq(sim.grounds_of(mid.x, mid.y), -1, "the middle is open field")


func test_workers_walk_through_the_wall_opening() -> void:
	for map_id in ["straight", "u", "h", "m", "s", "lanes2", "lanes3", "lanes4"]:
		var sim := new_sim([], 0, true, map_id)
		var upt: int = sim.catalog.units_per_tile
		# The outer side of red's first leg is red's grounds on every map (on
		# the bent maps the inner side meets the next leg's field).
		var side := int(sim.map["ridge_side"])
		# From deep in red's grounds, far off the lane, to the open field beside it.
		var from: Vector2i = sim.road_to_map(-4 * upt, side * 16 * upt)
		var to: Vector2i = sim.road_to_map(int(sim.catalog.terrain["wall_d_units"]) + 6 * upt, side * 16 * upt)
		var w: Dictionary = sim.state["seats"][0]["builders"][0]
		w["at"] = [from.x, from.y]
		sim.submit({"seat": 0, "seq": 1, "type": "move", "builder": "lead", "to": [to.x, to.y]})
		sim.step()
		var job: Dictionary = w["job"]
		ok(job.has("via"), "%s: the walk goes through the opening" % map_id)
		var crossed := false
		var last := 0
		for t in range(int(job["depart_tick"]), int(job["arrive_tick"]) + 1):
			var p: Vector2i = sim.builder_at(w, t)
			var g: int = sim.grounds_of(p.x, p.y)
			if g != last:
				crossed = true
				ok(absi(sim.map_to_road(p.x, p.y).y) <= sim.wall_gap_units(), "%s: leaves red's grounds through the opening" % map_id)
				last = g
		ok(crossed, "%s: reaches the open field" % map_id)
		eq(sim.builder_at(w, int(job["arrive_tick"])), to, "%s: arrives" % map_id)


func test_each_team_builds_on_its_own_half() -> void:
	for map_id in ["straight", "u", "h", "m", "s", "lanes2", "lanes3", "lanes4"]:
		for size in [1, 4]:
			var seats: Array = []
			for team in 2:
				for k in size:
					seats.append({"seat": team * 4 + k, "team": team, "kind": "human"})
			var sim := new_sim(seats, 0, true, map_id)
			var what := "%s %dv%d" % [map_id, size, size]
			var upt: int = sim.catalog.units_per_tile
			var center: Vector2i = sim.road_to_map(int(sim.map["length_units"]) / 2, 0)
			var route := Route.new()
			route.setup(sim.map, upt)
			var r: int = sim.catalog.economy["painting_radius_units"]
			# Nowhere on the whole field may a team paint past the halfway
			# line, however far off the road or behind the enemy's yards.
			var fr: Rect2i = sim.field_rect()
			var open := [0, 0]
			var wrong := 0
			var crooked := 0
			var unmarked := 0
			for x in range(fr.position.x, fr.end.x, 5 * upt):
				for y in range(fr.position.y, fr.end.y, 5 * upt):
					var half: int = sim.half_of(x, y)
					# Every map but the S is a mirror image about its middle.
					if map_id != "s" and absi(x - center.x) > upt / 4 and half != (0 if x < center.x else 1):
						crooked += 1
					var p := Vector2(x, y) / float(upt)
					if absi(x - center.x) > upt / 4 and route.half_of(p, route.nearest(p)) != half:
						unmarked += 1
					for team in 2:
						if sim.placement_block_reason(x, y, team) == "":
							open[team] += 1
							if team != half:
								wrong += 1
			eq(crooked, 0, "%s: the halfway line is straight" % what)
			eq(unmarked, 0, "%s: the drawn line matches the rule" % what)
			eq(wrong, 0, "%s: no spot past the halfway line" % what)
			ok(mini(open[0], open[1]) * 10 >= maxi(open[0], open[1]) * 9, "%s: the halves are about as roomy (%s)" % [what, open])
			for s in sim.state["seats"]:
				for plot in range(1, 31):
					var at: Array = yard_at(sim, int(s["seat"]), plot)
					ok(sim.on_own_half(int(s["team"]), int(at[0]), int(at[1]), r), "%s: seat %d's yard is on its half" % [what, s["seat"]])


func test_halfway_line_refuses_builds() -> void:
	var sim := new_sim([], 0, true)
	var upt: int = sim.catalog.units_per_tile
	var mid: int = sim.map["length_units"] / 2
	var lat: int = -int(sim.map["ridge_side"]) * 20 * upt
	var r: int = sim.catalog.economy["painting_radius_units"]
	var past: Vector2i = sim.road_to_map(mid + 3 * upt, lat)
	eq(sim.placement_block_reason(past.x, past.y, 0), "enemy_half", "red stops at the line")
	eq(sim.placement_block_reason(past.x, past.y, 1), "", "blue paints there")
	var over: Vector2i = sim.road_to_map(mid - r / 2, lat)
	eq(sim.placement_block_reason(over.x, over.y, 0), "enemy_half", "a painting may not overhang the line")
	var near: Vector2i = sim.road_to_map(mid - r - upt / 4, lat)
	eq(sim.placement_block_reason(near.x, near.y, 0), "", "right up to the line is allowed")
	sim.submit({"seat": 0, "seq": 1, "type": "build", "building": "army_tent", "at": _point(past)})
	sim.step()
	eq(sim.state["seats"][0]["builders"][0]["job"], {}, "the build is refused")
	# Only building stops at the line: the Artist may still walk past it.
	sim.submit({"seat": 0, "seq": 2, "type": "move", "builder": "lead", "to": _point(past)})
	sim.step()
	eq(sim.state["seats"][0]["builders"][0]["job"].get("kind", ""), "move", "walking past the line is allowed")


## Bots look for a free spot in kept yard cells (the full lookup froze every
## troop for seconds on maps with bends): the answers must be the same.
func test_kept_yard_cells_match_the_placement_rules() -> void:
	for map_id in ["straight", "h", "m", "lanes4"]:
		var sim := new_sim([], 0, true, map_id)
		for round in 3:
			for seat_id in [0, 1]:
				var near: Vector2i = sim.home_point(seat_id)
				var best: Array = []
				var best_d2 := 1 << 62
				for cell in sim.yard_cells(seat_id):
					var p: Vector2i = cell[2]
					eq(p, sim.yard_point(seat_id, cell[0], cell[1]), "%s: the cell's place" % map_id)
					var why: String = sim.placement_block_reason(p.x, p.y, seat_id)
					eq(sim.yard_block_reason(seat_id, cell), why, "%s: seat %d cell %d,%d" % [map_id, seat_id, cell[0], cell[1]])
					var d2 := (p - near).length_squared()
					if why == "" and d2 < best_d2:
						best_d2 = d2
						best = _point(p)
				eq(Bot.free_build_point(sim, seat_id, near), best, "%s: seat %d takes the nearest free cell" % [map_id, seat_id])
				# The next round must notice the new painting.
				sim.state["producers"].append({"at": best})


## Troops ask for the ground's height by road coordinate, which is quick.
func test_height_by_road_coordinate() -> void:
	for map_id in ["straight", "u"]:
		var sim := new_sim([], 0, true, map_id)
		var terrain := Terrain.new()
		terrain.setup(sim.catalog, sim.map)
		var length: float = terrain.route.length
		var raised := 0
		for i in 60:
			for lat in [-14.0, -9.0, -6.0, 0.0, 6.0]:
				var pos := length * (i + 0.5) / 60.0
				var p: Vector2 = terrain.route.point(pos, lat)
				var h: float = terrain.height_on_road(p, Vector2(pos, lat))
				ok(absf(h - terrain.height_at(p)) < 0.05, "%s: height at %.1f, %.1f" % [map_id, pos, lat])
				raised += int(h > 0.0)
		ok(raised > 0, "%s: some of it is raised" % map_id)
