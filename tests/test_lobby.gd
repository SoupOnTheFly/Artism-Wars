## Stage 5 match setup: four slots per team, presets, start checks, one
## yard and one budget per seat, 1v4 and eight occupied seats (GDD 2, 23).
extends "res://tests/test_base.gd"

const Lobby := preload("res://src/sim/lobby.gd")


func _lobby(preset := "learn") -> RefCounted:
	var lb := Lobby.new(catalog())
	lb.apply_preset(preset, 0, "Me")
	return lb


func _kinds(lb: RefCounted) -> Array:
	return lb.slots.map(func(s): return s["kind"] if s["kind"] != "bot" else s["difficulty"])


func test_presets_fill_the_slots() -> void:
	eq(_kinds(_lobby("learn")), ["human", "closed", "closed", "closed", "easy", "closed", "closed", "closed"], "Learn: you vs one Easy bot")
	eq(_kinds(_lobby("outnumbered")), ["human", "closed", "closed", "closed", "moderate", "moderate", "moderate", "moderate"], "Outnumbered: empty slots stay closed")
	var full := _lobby("full_squads")
	eq(full.map_id, "m", "Full squads plays on M")
	eq(full.to_seats().size(), 8, "eight occupied seats")
	var mixed := _lobby("mixed")
	eq(mixed.time_limit_minutes, 15, "Mixed has a 15 minute clock")
	eq(mixed.slots[1]["kind"], "open", "Mixed keeps a seat for a friend")


func test_seats_and_teams_from_slots() -> void:
	var seats: Array = _lobby("outnumbered").to_seats()
	eq(seats.map(func(s): return [s["seat"], s["team"], s["kind"]]),
		[[0, 0, "human"], [4, 1, "bot"], [5, 1, "bot"], [6, 1, "bot"], [7, 1, "bot"]], "seat id is the slot, team from the slot")


func test_start_checks() -> void:
	var lb := _lobby("learn")
	eq(lb.start_problem(), "", "Learn can start")
	lb.set_kind(4, "closed")
	eq(lb.start_problem(), "empty_team", "an empty side is rejected")
	lb.set_kind(4, "open")
	eq(lb.start_problem(), "fill_or_close", "an unfilled human slot must be filled or closed")
	lb.set_kind(4, "bot", "insane")
	lb.slots[0] = Lobby._slot("bot", "easy")
	eq(lb.start_problem(), "no_human", "at least one human overall")


func test_no_fifth_occupant() -> void:
	var lb := _lobby("outnumbered")
	ok(not lb.set_kind(8, "bot"), "there is no fifth slot")
	eq(lb.seat_human(5, "Late"), -1, "no open seat means a joining human is refused")
	ok(not lb.move_human(0, 4), "a human cannot take an occupied seat")
	ok(not lb.set_kind(0, "bot"), "the host cannot turn a seated human into a bot")


func test_ready_states_clear_on_changes() -> void:
	var lb := _lobby("mixed")
	eq(lb.seat_human(7, "Friend"), 1, "the friend takes the open seat")
	eq(lb.start_problem(), "not_ready", "a remote human must be ready")
	lb.set_ready(7, true)
	eq(lb.start_problem(), "", "ready to start")
	lb.set_map("straight")
	eq(lb.start_problem(), "not_ready", "changing the map clears ready")
	lb.set_ready(7, true)
	lb.set_time_limit(20)
	eq(lb.start_problem(), "not_ready", "changing the clock clears ready")
	lb.set_ready(7, true)
	lb.set_kind(5, "bot", "easy")
	eq(lb.start_problem(), "not_ready", "changing a seat clears ready")
	lb.remove_peer(7)
	eq(lb.slots[1]["kind"], "open", "a leaving human reopens the seat")


func test_custom_clock_range() -> void:
	var lb := _lobby()
	lb.set_time_limit(500)
	eq(lb.time_limit_minutes, 120, "custom clock is capped at 120 minutes")
	lb.set_time_limit(0)
	eq(lb.time_limit_minutes, 0, "no limit")


func test_each_seat_has_its_own_yard() -> void:
	var seats: Array = _lobby("full_squads").to_seats()
	for s in seats:
		s["kind"] = "human"
	var sim := new_sim(seats)
	for id in [0, 1, 2, 3]:
		sim.seat(id)["coins"] = 1000
		sim.submit({"seat": id, "seq": 1, "type": "build", "building": "army_tent", "at": yard_at(sim, id, 13)})
	sim.step()
	eq(sim.events.filter(func(e): return e["type"] == "rejected").size(), 0, "four teammates each paint in their own yard")
	eq(sim.state["strongholds"][0]["max_hp"], 1600 * 4, "stronghold HP scales with four seats")


func test_one_vs_four_keeps_separate_budgets() -> void:
	var lb := _lobby("outnumbered")
	var host := MatchHost.new(catalog(), MatchHost.make_settings(9, lb.to_seats(), 0, lb.map_id))
	while host.sim.current_tick() < 60 * 20:
		host.step()
	var sim: RefCounted = host.sim
	eq(int(sim.seat(0)["coins"]), 160 + 2 * 59, "the idle human keeps their own wallet")
	for id in [4, 5, 6, 7]:
		var built: Array = sim.state["producers"].filter(func(p): return int(p["seat"]) == id)
		ok(built.size() >= 1, "bot seat %d builds with its own budget" % id)
	ok(not sim.is_over(), "towers hold the first minute")


func test_eight_occupied_seats() -> void:
	var lb := _lobby("full_squads")
	lb.slots[0] = Lobby._slot("bot", "high")
	var host := MatchHost.new(catalog(), MatchHost.make_settings(3, lb.to_seats(), 0, lb.map_id))
	while host.sim.current_tick() < 90 * 20:
		host.step()
	var sim: RefCounted = host.sim
	var owners := {}
	for p in sim.state["producers"]:
		owners[int(p["seat"])] = true
	eq(owners.keys().size(), 8, "all eight seats build")
	ok(sim.state["units"].size() > 40, "and their troops fight")
	var replay: RefCounted = Simulation.new(catalog(), sim.settings)
	for e in sim.command_log:
		replay.queue_at(e["tick"], e["cmd"])
	replay.run_until(sim.current_tick())
	eq(replay.state_hash(), sim.state_hash(), "an eight-seat match replays exactly")


func test_unlimited_match_runs_past_120_minutes() -> void:
	var sim := new_sim()
	sim.run_until(121 * 60 * 20)
	ok(not sim.is_over(), "no hidden end time")
	eq(int(sim.seat(0)["coins"]), 160 + 2 * (121 * 60 - 1), "income keeps flowing")


func test_takeover_bot_and_reclaim() -> void:
	var host := MatchHost.new(catalog(), MatchHost.make_settings(4, two_seats(), 0))
	var sim: RefCounted = host.sim
	host.submit(0, {"seq": 5, "type": "build", "building": "army_tent", "at": yard_at(sim, 0, 13)})
	host.step()
	host.seat_dropped(0)
	var dropped_at: int = sim.current_tick()
	var takeover := int(catalog().economy["takeover_ticks"])
	eq(takeover, 300, "a bot takes over after 15 seconds")
	while sim.current_tick() < dropped_at + takeover:
		host.step()
	eq(host.bots.size(), 0, "no bot before the delay")
	var out: Dictionary = host.step()
	eq(out["events"].filter(func(e): return e["type"] == "takeover").size(), 1, "the takeover is announced once")
	eq(host.bots.size(), 1, "a bot plays the empty seat")
	eq(host.bots[0].difficulty, "moderate", "a Moderate bot")
	while sim.current_tick() < 60 * 20:
		host.step()
	var bot_cmds: Array = sim.command_log.filter(func(e): return int(e["tick"]) > dropped_at and int(e["cmd"]["seat"]) == 0)
	ok(not bot_cmds.is_empty(), "the takeover bot keeps buying for the seat")
	ok(int(sim.seat(0)["last_seq"]) > 5, "its commands continue the seat's numbering")
	host.seat_returned(0)
	eq(host.bots.size(), 0, "the human reclaims the seat and the bot leaves")
	var before := int(sim.seat(0)["last_seq"])
	host.submit(0, {"seq": before + 1, "type": "move", "builder": "lead", "to": yard_at(sim, 0, 1)})
	host.step()
	eq(int(sim.seat(0)["last_seq"]), before + 1, "the human's next command is accepted")
