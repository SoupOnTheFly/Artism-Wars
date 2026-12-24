## Mike's economy: the Artist paints galleries that pay coins instead of
## spawning troops (Dec 23: there is no Art Dealer to hire any more).
extends "res://tests/test_base.gd"

const START := 13
const NEXT := 14

var _seq := {}


func _cmd(sim: RefCounted, seat_id: int, cmd: Dictionary) -> void:
	_seq[seat_id] = int(_seq.get(seat_id, 0)) + 1
	var c := cmd.duplicate()
	c["seat"] = seat_id
	c["seq"] = _seq[seat_id]
	sim.submit(c)


func _rejections(sim: RefCounted) -> Array:
	return sim.events.filter(func(e): return e["type"] == "rejected").map(func(e): return e["reason"])


func _rich_sim() -> RefCounted:
	_seq = {}
	var sim := new_sim()
	for sh in sim.state["strongholds"]:
		sh["hp"] = 1 << 40
		sh["max_hp"] = 1 << 40
	sim.seat(0)["coins"] = 5000
	return sim


func test_the_artist_paints_galleries() -> void:
	var sim := _rich_sim()
	eq(sim.build_block_reason(sim.seat(0), "lead", "gallery"), "", "from the start, with nobody to hire")
	eq(sim.seat(0)["builders"].size(), 1, "the Artist is the only worker")
	_cmd(sim, 0, {"type": "recruit", "family": "merchant"})
	sim.step()
	eq(_rejections(sim), ["unknown_command"], "hiring is gone")


func test_gallery_pays_coins_and_spawns_nothing() -> void:
	var sim := _rich_sim()
	var b: Dictionary = sim.catalog.buildings["gallery"]
	_cmd(sim, 0, {"type": "build", "building": "gallery", "at": yard_at(sim, 0, START)})
	sim.step()
	eq(_rejections(sim), [], "build accepted")
	var start: int = sim.current_tick()
	while sim.state["producers"].is_empty() and sim.current_tick() < start + 2000:
		sim.step()
	eq(sim.state["producers"].size(), 1, "gallery up")
	var p: Dictionary = sim.state["producers"][0]
	var paid: Array = []
	var launches := 0
	var until: int = sim.current_tick() + 2 * int(b["launch_ticks"]) + 1
	while sim.current_tick() < until:
		sim.step()
		for e in sim.events:
			if e["type"] == "income":
				paid.append(int(e["coins"]))
			if e["type"] == "launch":
				launches += 1
	eq(paid, [int(b["income"][0]), int(b["income"][0])], "pays tier 1 income each cycle")
	eq(launches, 0, "no troops")
	_cmd(sim, 0, {"type": "upgrade", "producer": p["id"], "to": ""})
	sim.step()
	eq(_rejections(sim), [], "one line of tiers: upgrade with no branch")
	sim.run_until(sim.current_tick() + int(sim.catalog.upgrade_rule("gallery", 2)["ticks"]) + int(b["launch_ticks"]) + 1)
	eq(int(p["tier"]), 2, "tier 2")
	var coins := int(sim.seat(0)["coins"])
	var got := 0
	until = sim.current_tick() + int(b["launch_ticks"])
	while sim.current_tick() < until:
		sim.step()
		for e in sim.events:
			if e["type"] == "income":
				got += int(e["coins"])
	eq(got, int(b["income"][1]), "tier 2 pays more")
	ok(int(sim.seat(0)["coins"]) > coins, "coins went up")


func test_a_full_troop_cap_never_stops_income() -> void:
	var sim := _rich_sim()
	_cmd(sim, 0, {"type": "build", "building": "gallery", "at": yard_at(sim, 0, START)})
	var start: int = sim.current_tick()
	while sim.state["producers"].is_empty() and sim.current_tick() < start + 2000:
		sim.step()
	var p: Dictionary = sim.state["producers"][0]
	# Fill the cap with reserved slots.
	for i in sim.troop_cap(0):
		sim.state["units"].append({"id": 100000 + i, "team": 0, "seat": 0, "producer": -1, "unit": "scout", "birth_tier": 1,
			"launch_tick": 0, "pos": -100000, "lat": 0, "hp": 1 << 30, "max_hp": 1 << 30, "ready_tick": 1 << 40})
	var paid := false
	var until := int(p["due_tick"]) + 1
	while sim.current_tick() <= until:
		sim.step()
		for e in sim.events:
			if e["type"] == "income":
				paid = true
	ok(paid, "income ignores the troop cap")
	ok(not bool(p["waiting"]), "never waiting")


func test_a_gallery_costs_its_price() -> void:
	_seq = {}
	var sim := new_sim()
	var cost := int(sim.catalog.buildings["gallery"]["build_cost"])
	sim.seat(0)["coins"] = cost - 1
	_cmd(sim, 0, {"type": "build", "building": "gallery", "at": yard_at(sim, 0, START)})
	sim.step()
	eq(_rejections(sim), ["not_enough_coins"], "one coin short is refused")
	eq(int(sim.seat(0)["coins"]), cost - 1, "nothing is charged")
	sim.seat(0)["coins"] = cost
	_cmd(sim, 0, {"type": "build", "building": "gallery", "at": yard_at(sim, 0, START)})
	sim.step()
	eq(_rejections(sim), [], "exactly enough is accepted")
	ok(int(sim.seat(0)["coins"]) < cost, "the price is paid up front")


## Dec 21 balance lab: unlimited galleries snowballed, so each seat may own
## at most max_per_seat.
func test_galleries_per_seat_are_capped() -> void:
	var sim := _rich_sim()
	var cap := int(sim.catalog.buildings["gallery"]["max_per_seat"])
	ok(cap > 0, "galleries have a limit")
	for k in cap:
		eq(sim.build_block_reason(sim.seat(0), "lead", "gallery"), "", "gallery %d allowed" % (k + 1))
		_cmd(sim, 0, {"type": "build", "building": "gallery", "at": yard_at(sim, 0, START + k * 2)})
		sim.step()
		eq(_rejections(sim), [], "gallery %d accepted" % (k + 1))
		while not sim.lead_builder(sim.seat(0))["job"].is_empty():
			sim.step()
	eq(sim.owned_count(sim.seat(0), "gallery"), cap, "all built")
	eq(sim.build_block_reason(sim.seat(0), "lead", "gallery"), "building_limit", "one more is refused")
	_cmd(sim, 0, {"type": "build", "building": "gallery", "at": yard_at(sim, 0, START + 1)})
	sim.step()
	eq(_rejections(sim), ["building_limit"], "and the command is rejected")


## Mike (Dec 24): galleries upgrade to tier 10, like the troop paintings.
func test_galleries_upgrade_to_tier_ten() -> void:
	var sim := _rich_sim()
	sim.seat(0)["coins"] = 100000
	var b: Dictionary = sim.catalog.buildings["gallery"]
	eq(b["income"].size(), 10, "ten tiers")
	for i in range(1, b["income"].size()):
		ok(int(b["income"][i]) > int(b["income"][i - 1]), "tier %d pays more than the one below" % (i + 1))
	_cmd(sim, 0, {"type": "build", "building": "gallery", "at": yard_at(sim, 0, START)})
	var start: int = sim.current_tick()
	while sim.state["producers"].is_empty() and sim.current_tick() < start + 2000:
		sim.step()
	var p: Dictionary = sim.state["producers"][0]
	for tier in range(2, 11):
		_cmd(sim, 0, {"type": "upgrade", "producer": p["id"], "to": ""})
		sim.step()
		eq(_rejections(sim), [], "upgrade to tier %d accepted" % tier)
		sim.run_until(sim.current_tick() + int(sim.catalog.upgrade_rule("gallery", tier)["ticks"]) + 1)
		eq(int(p["tier"]), tier, "tier %d" % tier)
	ok(sim.upgrade_block_reason(sim.seat(0), p, "") != "", "tier 10 is the top")
	var got := 0
	var until: int = sim.current_tick() + int(b["launch_ticks"])
	while sim.current_tick() < until:
		sim.step()
		for e in sim.events:
			if e["type"] == "income":
				got += int(e["coins"])
	eq(got, int(b["income"][9]), "pays the tier 10 income")


## Mike (Dec 24): a team with fewer players may own more galleries each, so
## that both teams can own as many in total.
func test_the_smaller_team_may_own_more_galleries() -> void:
	var base := int(catalog().buildings["gallery"]["max_per_seat"])
	for sizes in [[1, 1, 3], [2, 2, 3], [3, 4, 4], [2, 3, 5], [2, 4, 6], [1, 2, 6], [1, 4, 12]]:
		var seats: Array = []
		for team in 2:
			for i in sizes[team]:
				seats.append({"seat": team * 4 + i, "team": team, "kind": "human"})
		var sim := new_sim(seats)
		var what := "%d against %d" % [sizes[0], sizes[1]]
		eq(sim.building_limit(sim.seat(0), "gallery"), sizes[2], what)
		eq(sim.building_limit(sim.seat(4), "gallery"), base, what + ": the larger team keeps its limit")
		eq(sim.building_limit(sim.seat(0), "hero_painting"), 1, what + ": still one Hero Painting")
	# The extra ones really can be painted, and no more than that.
	var sim := new_sim([{"seat": 0, "team": 0, "kind": "human"}, {"seat": 4, "team": 1, "kind": "human"}, {"seat": 5, "team": 1, "kind": "human"}])
	_seq = {}
	sim.seat(0)["coins"] = 5000
	for k in 7:
		_cmd(sim, 0, {"type": "build", "building": "gallery", "at": yard_at(sim, 0, START + k * 2)})
		sim.step()
		eq(_rejections(sim), [] if k < 6 else ["building_limit"], "gallery %d" % (k + 1))
		while not sim.lead_builder(sim.seat(0))["job"].is_empty():
			sim.step()
