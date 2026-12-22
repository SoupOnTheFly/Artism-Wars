extends "res://tests/test_base.gd"


## Humans in `reds`, a human in seat 4 and a bot beside each team.
func _host(reds: Array) -> RefCounted:
	var seats: Array = reds.map(func(i): return {"seat": i, "team": 0, "kind": "human"})
	seats.append({"seat": 3, "team": 0, "kind": "bot", "difficulty": "easy"})
	seats.append({"seat": 4, "team": 1, "kind": "human"})
	return MatchHost.new(catalog(), MatchHost.make_settings(5, seats, 0, "straight"))


func _to(host: RefCounted, tick: int) -> Array:
	var news: Array = []
	while host.sim.current_tick() < tick and not host.sim.is_over():
		news.append_array(host.step()["events"].filter(func(e): return e["type"] == "surrender_vote"))
	return news


func _say(host: RefCounted, seat_id: int, yes) -> void:
	host.submit(seat_id, {"type": "surrender_vote", "yes": yes, "seq": 1})


func _rules() -> Dictionary:
	return catalog().economy["surrender"]


func test_more_than_half_of_the_humans_ends_the_match() -> void:
	var host := _host([0, 1, 2])
	var t := int(_rules()["after"])
	_to(host, t)
	_say(host, 0, true)
	var news := _to(host, t + 5)
	eq(news.size(), 1, "told once")
	eq([news[0]["needed"], news[0]["voters"], news[0]["yes"]], [2, 3, [0]], "two of three, no bot")
	_say(host, 0, true)
	_to(host, t + 10)
	ok(not host.sim.is_over(), "nobody votes twice")
	_say(host, 2, true)
	news = _to(host, t + 20)
	eq(news.back()["over"], "passed", "passed")
	eq(host.sim.state["result"], {"outcome": "win", "winner_team": 1, "reason": "surrender", "tick": t + 10}, "result")
	# A client rebuilds the match from the settings and the command log.
	var replay := Simulation.new(catalog(), host.sim.settings)
	for e in host.sim.command_log:
		replay.queue_at(int(e["tick"]), e["cmd"])
	replay.run_until(t + 11)
	eq(replay.state_hash(), host.sim.state_hash(), "the replay agrees")


func test_votes_fail_and_wait() -> void:
	var host := _host([0, 1])
	var t := int(_rules()["after"])
	_to(host, t - 1)
	_say(host, 0, true)
	eq(_to(host, t).size(), 0, "too early")
	_say(host, 0, false)
	eq(_to(host, t + 1).size(), 0, "a no starts nothing")
	_say(host, 0, true)
	_to(host, t + 2)
	_say(host, 1, false)
	var news := _to(host, t + 3)
	eq(news.back()["over"], "failed", "one of two is not enough")
	_say(host, 0, true)
	eq(_to(host, t + 4).size(), 0, "not again right away")
	var again := int(news.back()["again"])
	_to(host, again)
	_say(host, 1, true)
	news = _to(host, again + int(_rules()["vote"]) + 1)
	eq(news.map(func(e): return e["over"]), ["", "failed"], "it runs out")
	ok(not host.sim.is_over(), "the match goes on")


func test_dropped_players_do_not_count() -> void:
	var host := _host([0, 1])
	var t := int(_rules()["after"])
	_to(host, t)
	_say(host, 0, true)
	_to(host, t + 2)
	host.seat_dropped(1)
	_to(host, t + 4)
	ok(host.sim.is_over(), "the one who is left decides")


func test_messages_cannot_cheat() -> void:
	var host := _host([0, 1])
	var t := int(_rules()["after"])
	_to(host, t)
	host.submit(0, {"type": "surrender", "team": 1, "seq": 1})
	for junk in [null, 1, "yes", [true], {}]:
		_say(host, 0, junk)
	_say(host, 3, true)
	eq(_to(host, t + 3).size(), 0, "no vote started")
	ok(not host.sim.is_over(), "nobody ends the match alone")
