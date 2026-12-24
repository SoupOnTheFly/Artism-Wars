## GDD section 23 "Paid start" plus income, travel and validation checks.
extends "res://tests/test_base.gd"


func _build(sim: RefCounted, seat_id: int, seq: int, plot: int) -> void:
	sim.submit({"seat": seat_id, "seq": seq, "type": "build", "building": "army_tent", "at": yard_at(sim, seat_id, plot)})


func _launches(sim: RefCounted, seat_id: int) -> int:
	var n := 0
	for e in sim.events:
		if e["type"] == "launch" and e["seat"] == seat_id:
			n += 1
	return n


func test_paid_start_without_purchase() -> void:
	var sim := new_sim()
	sim.run_until(10 * 20 + 1)  # process ticks 0..200 inclusive
	eq(sim.seat(0)["coins"], 160 + 20, "earn 20 coins in 10 seconds")
	eq(sim.state["units"].size(), 0, "no units spawn without a purchase")


func test_tent_at_zero_timing() -> void:
	var sim := new_sim()
	_build(sim, 0, 1, 13)
	var built_tick := -1
	var launch_ticks: Array = []
	while sim.current_tick() <= 200:
		var t: int = sim.current_tick()
		sim.step()
		for e in sim.events:
			if e["type"] == "built":
				built_tick = t
			if e["type"] == "launch" and e["seat"] == 0:
				launch_ticks.append(t)
	eq(built_tick, 80, "Tent finishes at 4 s (tick 80)")
	eq(launch_ticks[0], 160, "first Scout launches on tick 160")
	eq(launch_ticks.size(), 1, "exactly one launch by tick 200")


func test_section4_balances() -> void:
	# Tent at zero: 88 coins at 4 s, 96 at 8 s.
	var sim := new_sim()
	_build(sim, 0, 1, 13)
	sim.run_until(80 + 1)
	eq(sim.seat(0)["coins"], 88, "balance at 4 s")
	sim.run_until(160 + 1)
	eq(sim.seat(0)["coins"], 96, "balance at 8 s")


func test_income_and_launches_continue_at_zero_coins() -> void:
	var sim := new_sim()
	_build(sim, 0, 1, 13)
	sim.run_until(81)       # Tent done, 88 coins
	_build(sim, 0, 2, 14)    # 8 coins left
	sim.run_until(161)
	eq(sim.seat(0)["coins"], 8 + 8, "income keeps paying while broke")
	ok(sim.state["units"].size() >= 1, "a due unit launches regardless of wallet")


func test_builder_travel_to_plot_two() -> void:
	var sim := new_sim()
	_build(sim, 0, 1, 13)
	sim.run_until(81)
	_build(sim, 0, 2, 14)
	var built := -1
	while sim.current_tick() < 200 and built < 0:
		var t: int = sim.current_tick()
		sim.step()
		for e in sim.events:
			if e["type"] == "built" and e["at"] == yard_at(sim, 0, 14):
				built = t
	# Accepted on tick 81, one 2.5-tile yard cell at 4 tiles/s = 13 ticks, then 4 s of work.
	eq(built, 81 + 13 + 80, "travel to the next cell plus construction")


func test_rejections() -> void:
	var sim := new_sim()
	_build(sim, 0, 1, 13)
	_build(sim, 0, 2, 14)        # builder busy
	_build(sim, 0, 2, 15)        # duplicate sequence
	sim.submit({"seat": 0, "seq": 3, "type": "build", "building": "army_tent", "at": [-999999, 0]})
	sim.submit({"seat": 7, "seq": 1, "type": "build", "building": "army_tent", "at": [0, 0]})
	sim.step()
	var reasons: Array = []
	for e in sim.events:
		if e["type"] == "rejected":
			reasons.append(e["reason"])
	eq(reasons, ["builder_busy", "duplicate_sequence", "out_of_bounds", "unknown_seat"], "rejection reasons")
	eq(sim.seat(0)["coins"], 80, "charged exactly once")


func test_spot_taken_and_not_enough_coins() -> void:
	var sim := new_sim()
	_build(sim, 0, 1, 13)
	sim.run_until(81)
	_build(sim, 0, 2, 13)
	sim.step()
	eq(sim.events.filter(func(e): return e["type"] == "rejected")[0]["reason"], "too_close", "a painting already stands there")
	var sim2 := new_sim()
	_build(sim2, 0, 1, 13)
	sim2.run_until(81)
	sim2.seat(0)["coins"] = 79
	_build(sim2, 0, 2, 14)
	sim2.step()
	eq(sim2.events.filter(func(e): return e["type"] == "rejected")[0]["reason"], "not_enough_coins", "price check")


func test_a_team_shares_its_troop_cap() -> void:
	# Mike: 1200 live troops per team, whoever plays in it.
	eq(new_sim().troop_cap(0), 1200, "1v1: 1200 each")
	var seats: Array = []
	for i in 4:
		seats.append({"seat": i, "team": 0, "kind": "human"})
		seats.append({"seat": 4 + i, "team": 1, "kind": "human"})
	eq(new_sim(seats).troop_cap(0), 300, "4v4: 300 each")
	var uneven := new_sim([seats[0], seats[1], seats[3], seats[5], seats[7]])
	eq(uneven.troop_cap(0), 1200, "1v4: the lone player has the whole 1200")
	eq(uneven.troop_cap(4), 300, "1v4: 300 for each of the four")


func test_capacity_holds_one_ready_unit() -> void:
	var sim := new_sim()
	sim.state["troop_cap"] = 48   # a small cap keeps the scene short
	_build(sim, 0, 1, 13)
	sim.run_until(150)
	# Fill seat 0 to the cap with parked placeholder units far behind the yard.
	for i in 48:
		sim.state["units"].append({"id": 10000 + i, "team": 0, "seat": 0, "producer": -1, "unit": "scout",
			"birth_tier": 1, "launch_tick": 0, "pos": -100000 - i * 200, "lat": 0, "hp": 120, "ready_tick": 0})
	sim.run_until(170)
	var p: Dictionary = sim.state["producers"][0]
	ok(p["waiting"], "producer waits at capacity")
	eq(sim.live_units_of_seat(0), 48, "no burst over the cap")
	sim.state["units"].pop_back()
	sim.step()
	eq(_launches(sim, 0), 1, "held unit releases once a slot frees")
	eq(p["due_tick"], 170 + 80, "next cycle scheduled from actual release")
