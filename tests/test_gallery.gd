## Mike's economy: the Artist paints galleries that raise the income
## instead of spawning troops (Dec 23: there is no Art Dealer to hire any more).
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


## Paints seat 0's gallery and returns it.
func _gallery(sim: RefCounted) -> Dictionary:
	_cmd(sim, 0, {"type": "build", "building": "gallery", "at": yard_at(sim, 0, START)})
	var start: int = sim.current_tick()
	while sim.state["producers"].is_empty() and sim.current_tick() < start + 2000:
		sim.step()
	return sim.state["producers"][0]


## Coins seat 0 gains in each of the next seconds, the trickle left out.
func _gains(sim: RefCounted, seconds: int) -> Array:
	var out: Array = []
	for i in seconds:
		var before := int(sim.seat(0)["coins"])
		var trickle := 0
		for k in int(sim.catalog.tps):
			var t: int = sim.current_tick()
			if t > 0 and t % int(sim.catalog.economy["income_every_ticks"]) == 0:
				trickle += sim.trickle_at(t)
			sim.step()
		out.append(int(sim.seat(0)["coins"]) - before - trickle)
	return out


func _sum(list: Array) -> int:
	return list.reduce(func(a, b): return a + b, 0)


## Mike (Dec 26): a gallery raises the coins per second, it has no cycle.
func test_a_gallery_raises_coins_per_second() -> void:
	var sim := _rich_sim()
	var b: Dictionary = sim.catalog.buildings["gallery"]
	var p := _gallery(sim)
	eq(int(b["launch_ticks"]), 0, "no spawn timer")
	var gains := _gains(sim, 60)
	eq(_sum(gains), int(b["income"][0]), "a minute pays the tier 1 rate exactly")
	var low := int(b["income"][0]) / 60
	ok(gains.all(func(g): return g == low or g == low + 1), "spread evenly over the seconds: %s" % [gains])
	ok(sim.state["units"].is_empty(), "no troops")
	_cmd(sim, 0, {"type": "upgrade", "producer": p["id"], "to": ""})
	sim.step()
	eq(_rejections(sim), [], "one line of tiers: upgrade with no branch")
	sim.run_until(sim.current_tick() + int(sim.catalog.upgrade_rule("gallery", 2)["ticks"]) + 1)
	eq(int(p["tier"]), 2, "tier 2")
	eq(_sum(_gains(sim, 60)), int(b["income"][1]), "tier 2 pays its own rate")
	_cmd(sim, 0, {"type": "sell", "producer": p["id"]})
	sim.step()
	eq(_sum(_gains(sim, 10)), 0, "a sold gallery pays nothing")


## Mike (Dec 26): gold made counts as an economy score.
func test_gallery_gold_is_an_economy_score() -> void:
	var sim := _rich_sim()
	_gains(sim, 30)
	eq(sim.tally.seats[0]["gold"], 0, "the trickle everyone gets is not counted")
	var p := _gallery(sim)
	var made: int = sim.tally.seats[0]["gold"] + _sum(_gains(sim, 60))
	eq(sim.tally.seats[0]["gold"], made, "every coin the gallery paid")
	ok(made > 0 and sim.tally.economy(0) == made * int(sim.tally.weights["gold"]) / 100, "worth points")
	eq(sim.tally.score(0), sim.tally.economy(0), "part of the whole score")
	eq([sim.tally.mvp(), sim.tally.star(0)], [0, ""], "enough for the MVP, without a best creature")
	_cmd(sim, 0, {"type": "sell", "producer": p["id"]})
	sim.step()
	eq(sim.tally.seats[0]["gold"], made, "a sale is not gold made")
	eq(sim.tally.economy(1), 0, "the enemy made none")


## Short matches pay more; the fractions still add up.
func test_gallery_income_follows_the_match_pace() -> void:
	var sim := _rich_sim()
	var p := _gallery(sim)
	for pct in [250, 110, 75]:
		sim._pace["money_pct"] = pct
		sim.seat(0)["coin_part"] = 0
		eq(_sum(_gains(sim, 60)), int(sim.catalog.buildings["gallery"]["income"][int(p["tier"]) - 1]) * pct / 100, "a minute at %d%%" % pct)


func test_a_full_troop_cap_never_stops_income() -> void:
	var sim := _rich_sim()
	var p := _gallery(sim)
	# Fill the cap with reserved slots.
	for i in sim.troop_cap(0):
		sim.state["units"].append({"id": 100000 + i, "team": 0, "seat": 0, "producer": -1, "unit": "scout", "birth_tier": 1,
			"launch_tick": 0, "pos": -100000, "lat": 0, "hp": 1 << 30, "max_hp": 1 << 30, "ready_tick": 1 << 40})
	ok(_sum(_gains(sim, 2)) > 0, "income ignores the troop cap")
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
	eq(_sum(_gains(sim, 60)), int(b["income"][9]), "pays the tier 10 income")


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
