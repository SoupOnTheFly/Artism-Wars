## Combat, movement and result checks for Stage 1 (GDD 9, 12, 13, 18).
extends "res://tests/test_base.gd"


func _unit(sim: RefCounted, team: int, pos: int, hp := 120) -> Dictionary:
	var id: int = sim.state["next_id"]
	sim.state["next_id"] = id + 1
	var u := {"id": id, "team": team, "seat": team, "producer": -1, "unit": "scout", "birth_tier": 1,
		"launch_tick": sim.current_tick(), "pos": pos, "lat": 0, "hp": hp, "ready_tick": sim.current_tick()}
	sim.state["units"].append(u)
	return u


func test_scout_reaches_center_in_22_seconds() -> void:
	var sim := new_sim()
	var u := _unit(sim, 0, -6 * 200)
	var t0: int = sim.current_tick()
	while u["pos"] < 60 * 200:
		sim.step()
	eq(sim.current_tick() - t0, 22 * 20, "rally to center on Straight")


func test_team_b_mirrors_team_a() -> void:
	var sim := new_sim()
	var a := _unit(sim, 0, -6 * 200)
	var b := _unit(sim, 1, 126 * 200)
	sim.run_until(100)
	eq(a["pos"] + 6 * 200, 126 * 200 - b["pos"], "mirrored travel")


func test_scouts_trade_blows_and_hold() -> void:
	var sim := new_sim()
	var a := _unit(sim, 0, 1000)
	var b := _unit(sim, 1, 1150)  # within one tile: both fire on the first tick
	sim.step()
	eq(a["hp"], 110, "Scout hit on medium armor for 12 less 2 padding")
	eq(b["hp"], 110, "simultaneous hits")
	eq(a["pos"], 1000, "hold position for a valid target")
	sim.run_until(20)
	eq(a["hp"], 110, "gap of one second between attacks")
	sim.step()
	eq(a["hp"], 100, "second attack after 20 ticks")


func test_simultaneous_kill_removes_both() -> void:
	var sim := new_sim()
	_unit(sim, 0, 1000, 10)
	_unit(sim, 1, 1100, 10)
	sim.step()
	eq(sim.state["units"].size(), 0, "both die on the same tick")


func test_fire_the_tick_after_moving_into_reach() -> void:
	var sim := new_sim()
	var a := _unit(sim, 0, 1000)
	var b := _unit(sim, 1, 1230)   # 230 apart: out of reach
	sim.step()                     # both move 30 -> 170 apart
	eq(b["hp"], 120, "no attack on the moving tick")
	eq(b["pos"] - a["pos"], 170, "closed the gap")
	sim.step()
	eq(b["hp"], 110, "attack lands the next tick")


func test_stronghold_falls_and_ends_match() -> void:
	var sim := new_sim()
	var sh: Dictionary = sim.state["strongholds"][1]
	eq(sh["hp"], 2000, "stronghold HP is 2000 x N with N = 1")
	sh["hp"] = 24
	_unit(sim, 0, sh["pos"] - 200)
	_unit(sim, 0, sh["pos"] - 150)
	sim.step()
	eq(sim.state["result"].get("outcome"), "win", "match won")
	eq(sim.state["result"].get("winner_team"), 0, "team A wins")
	var h: String = sim.state_hash()
	sim.step()
	eq(sim.state_hash(), h, "simulation freezes on a result")


func test_double_loss_is_a_draw() -> void:
	var sim := new_sim()
	for team in [0, 1]:
		var sh: Dictionary = sim.state["strongholds"][team]
		sh["hp"] = 5
		_unit(sim, 1 - team, sh["pos"] + (150 if team == 0 else -150))
	sim.step()
	eq(sim.state["result"].get("outcome"), "draw", "simultaneous destruction is a draw")


func test_timed_match_draws_at_zero() -> void:
	var sim := new_sim([], 1)
	sim.run_until(100000)
	eq(sim.state["result"].get("outcome"), "draw", "1 minute draw")
	eq(sim.state["result"].get("tick"), 1200, "ends on the limit tick")


func test_lethal_hit_on_last_tick_wins() -> void:
	var sim := new_sim([], 1)
	sim.run_until(1200)
	var sh: Dictionary = sim.state["strongholds"][1]
	sh["hp"] = 12
	_unit(sim, 0, sh["pos"] - 100)
	sim.step()
	eq(sim.state["result"].get("outcome"), "win", "hits resolve before time expiry")


func test_scouts_defend_against_raid() -> void:
	# CPU Scouts launched from the yard intercept an enemy near the gate.
	var sim := new_sim()
	sim.submit({"seat": 0, "seq": 1, "type": "build", "building": "army_tent", "at": yard_at(sim, 0, 13)})
	var raider := _unit(sim, 1, 400, 120)
	raider["ready_tick"] = 1 << 40   # passive target dummy
	sim.run_until(160 + 47 + 10 * 20 + 1)  # launch, walk 7 tiles, ten swings
	var raider_alive: bool = sim.state["units"].any(func(u): return u["id"] == raider["id"])
	ok(not raider_alive, "defending Scout kills the raider")
	ok(sim.state["strongholds"][0]["hp"] == 2000, "stronghold untouched by the dummy")
