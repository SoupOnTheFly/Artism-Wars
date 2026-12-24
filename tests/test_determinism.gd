## Same settings plus the same commands must always give the same match.
extends "res://tests/test_base.gd"


func _run_host(seats: Array, limit: int, scripted: Array, warmup := false) -> RefCounted:
	var settings := MatchHost.make_settings(7, seats, limit)
	# These matches check determinism and bot play from tick 0; the opening
	# pause has its own test in test_field.gd.
	settings["warmup"] = warmup
	var host := MatchHost.new(catalog(), settings)
	while not host.sim.is_over() and host.sim.current_tick() < 20 * 60 * 30:
		var t: int = host.sim.current_tick()
		for c in scripted:
			if c["at"] == t:
				var cmd: Dictionary = c["cmd"].duplicate()
				if cmd.has("plot"):
					cmd["at"] = yard_at(host.sim, int(c["seat"]), int(cmd["plot"]))
					cmd.erase("plot")
				host.submit(c["seat"], cmd)
		host.step()
	return host


## Build orders by yard cell; "at" is filled in from the host's sim.
func _script() -> Array:
	return [
		{"at": 0, "seat": 0, "cmd": {"seq": 1, "type": "build", "building": "army_tent", "plot": 13}},
		{"at": 0, "seat": 1, "cmd": {"seq": 1, "type": "build", "building": "army_tent", "plot": 13}},
		{"at": 100, "seat": 0, "cmd": {"seq": 2, "type": "build", "building": "army_tent", "plot": 14}},
		{"at": 400, "seat": 1, "cmd": {"seq": 2, "type": "build", "building": "army_tent", "plot": 7}},
		{"at": 900, "seat": 0, "cmd": {"seq": 3, "type": "build", "building": "army_tent", "plot": 19}},
	]


func test_two_runs_match() -> void:
	var a := _run_host(two_seats(), 5, _script())
	var b := _run_host(two_seats(), 5, _script())
	eq(a.sim.state_hash(), b.sim.state_hash(), "identical runs give identical hashes")
	eq(a.sim.state["result"], b.sim.state["result"], "identical results")


func test_replay_of_command_log_matches_host() -> void:
	var host := _run_host(two_seats(), 5, _script())
	var replay := Simulation.new(catalog(), host.sim.settings)
	for entry in host.sim.command_log:
		replay.queue_at(entry["tick"], entry["cmd"])
	replay.run_until(1 << 40)
	eq(replay.state_hash(), host.sim.state_hash(), "client replay reproduces host state")
	eq(replay.state["result"], host.sim.state["result"], "client replay reproduces result")


func test_bot_match_reaches_a_result() -> void:
	# Six towers per side hold off plain Scouts (GDD 11), but upgrading bots
	# break through. Who wins is not checked: every difficulty opens alike,
	# so the starting families decide it (docs/balance/creature_balance.md).
	var seats := [
		{"seat": 0, "team": 0, "kind": "bot", "difficulty": "high"},
		{"seat": 1, "team": 1, "kind": "bot", "difficulty": "easy"},
	]
	var host := _run_host(seats, 0, [], true)
	var r: Dictionary = host.sim.state["result"]
	eq(r.get("outcome"), "win", "a stronghold falls")
	var bot_built := 0
	for p in host.sim.state["producers"]:
		if p["seat"] == 1:
			bot_built += 1
	eq(bot_built, 3, "Easy bot builds a tank, a DPS and a siege painting")


func test_upgrading_bots_play_a_full_match() -> void:
	var seats := [
		{"seat": 0, "team": 0, "kind": "bot", "difficulty": "moderate"},
		{"seat": 1, "team": 1, "kind": "bot", "difficulty": "easy"},
	]
	var host := _run_host(seats, 6, [])
	var upgraded: Array = host.sim.state["producers"].filter(func(p): return p["seat"] == 0 and p["tier"] > 1)
	ok(not upgraded.is_empty(), "the Moderate bot upgrades its paintings")
	ok(host.sim.is_over(), "the match ends")


## Snapshots pack the troops in columns; a guest must get back every value
## its picture uses, and refuse one that makes no sense.
func test_snapshot_columns_give_the_troops_back() -> void:
	const NetSession := preload("res://src/net/net_session.gd")
	var sim := new_sim()
	for i in 6:
		sim._spawn_unit(i % 2, "scout", -1, 1 + i % 3, 0)
	sim.state["units"][2]["fx"] = {"haste": [20, 1, 99]}
	sim.state["units"][4]["stuck"] = true
	var back: Dictionary = NetSession.from_columns(bytes_to_var(var_to_bytes(NetSession.to_columns(sim.state))))
	eq(back["units"].size(), 6, "all six")
	for i in 6:
		var u: Dictionary = sim.state["units"][i].duplicate(true)
		for key in NetSession.UNIT_NOTES:
			u.erase(key)
		eq(back["units"][i], u, "troop %d" % i)
	eq(back["seats"], sim.state["seats"], "the rest is untouched")
	var broken: Dictionary = NetSession.to_columns(sim.state)
	broken["units"]["pos"] = PackedInt32Array([1])
	eq(NetSession.from_columns(broken), {}, "columns of different lengths are refused")
