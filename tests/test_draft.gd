## Family draft: a random pool, turns that alternate between the teams,
## every family once, bots and a clock (Mike, Dec 27).
extends "res://tests/test_base.gd"

const Draft := preload("res://src/sim/draft.gd")
const Lobby := preload("res://src/sim/lobby.gd")


func _seats(red: Array, blue: Array) -> Array:
	var out: Array = []
	for i in red.size():
		out.append({"seat": i, "team": 0, "kind": red[i], "name": "R%d" % i})
	for i in blue.size():
		out.append({"seat": 4 + i, "team": 1, "kind": blue[i], "name": "B%d" % i})
	return out


func _draft(red: Array, blue: Array, seed := 7) -> RefCounted:
	var d := Draft.new(catalog())
	d.start(_seats(red, blue), seed)
	return d


func test_the_pool_is_random_and_ready_made() -> void:
	var d := _draft(["human"], ["bot"])
	eq(d.pool.size(), 2 * (4 + 2), "what gets picked and two more per player")
	ok(not d.pool.any(func(f): return catalog().progression["player_made"].has(f)), "no player-made family")
	eq(d.pool, _draft(["human"], ["bot"]).pool, "the same seed gives the same pool")
	ok(range(5).any(func(s): return _draft(["human"], ["bot"], s + 20).pool != d.pool), "another seed gives another")


func test_teams_alternate_and_every_round_turns_round() -> void:
	var d := _draft(["human", "human"], ["human", "human"])
	var teams: Array = d.order.map(func(s): return 0 if s < 4 else 1)
	eq(d.order.size(), 16, "four picks each")
	ok(teams[0] != teams[1] and teams[2] != teams[3], "the teams take turns")
	var back: Array = d.order.slice(4, 8)
	back.reverse()
	eq(back, d.order.slice(0, 4), "the second round runs the other way")
	var firsts := {}
	for seed in 20:
		firsts[_draft(["human"], ["human"], seed).order[0]] = true
	eq(firsts.size(), 2, "either team may begin")


func test_only_the_seat_whose_turn_it_is_picks_a_free_family() -> void:
	var d := _draft(["human"], ["human"])
	var a: int = d.current()
	var b := 4 - a
	ok(not d.pick(b, d.pool[0]), "not out of turn")
	ok(not d.pick(-1, d.pool[0]), "not without a seat")
	var outside: Array = Draft.draftable(catalog()).filter(func(f): return not d.pool.has(f))
	ok(not d.pick(a, outside[0]), "nothing from outside the pool")
	ok(d.pick(a, d.pool[0]), "a free family on my turn")
	eq(d.current(), b, "then the other one")
	ok(not d.pick(b, d.pool[0]), "a taken family is gone")
	eq(d.turns_until(b), 0, "their turn now")
	ok(d.pick(b, d.pool[1]) and d.pick(b, d.pool[2]), "last in one round is first in the next")


func test_a_full_draft_gives_everyone_four_families() -> void:
	var d := _draft(["bot", "bot", "bot", "bot"], ["bot", "bot", "bot", "bot"])
	var steps := 0
	while not d.finished() and steps < 5000:
		d.advance(100)
		steps += 1
	ok(d.finished(), "bots finish it by themselves")
	var seen := {}
	for seat in d.picks:
		eq(d.picks[seat].size(), 4, "four for seat %d" % seat)
		eq(catalog().clean_loadout(d.picks[seat]), d.picks[seat], "a legal loadout")
		for f in d.picks[seat]:
			seen[f] = true
	eq(seen.size(), 32, "nobody shares a family")


func test_the_clock_picks_for_a_slow_human() -> void:
	var d := _draft(["human"], ["human"])
	eq(d.turn_ms, 20000, "two humans have the full time")
	ok(not d.advance(d.turn_ms - 1), "still time")
	ok(d.advance(1), "time is up")
	eq(d.turn(), 1, "a family was picked")
	var alone := _draft(["human"], ["bot"])
	while alone.info(alone.current())["kind"] == "bot":
		alone.advance(1000)
	ok(not alone.advance(3600 * 1000), "alone there is no clock")
	eq(alone.time_left(), -1.0, "and none is shown")
	var eight := _draft(["human", "human", "human", "human"], ["human", "human", "human", "human"])
	eq(eight.turn_ms, 10000, "eight humans pick faster")


func test_guests_see_the_same_draft() -> void:
	var d := _draft(["human"], ["bot"])
	for k in 5:
		d.pick(d.current(), d.untaken()[0])
	var copy := Draft.new(catalog())
	copy.from_dict(bytes_to_var(var_to_bytes(d.to_dict())))
	eq([copy.pool, copy.picks, copy.current(), copy.turn_ms], [d.pool, d.picks, d.current(), d.turn_ms], "the copy")


func test_the_lobby_carries_the_choice() -> void:
	var lb := Lobby.new(catalog())
	lb.apply_preset("mixed", 1, "Me")
	lb.seat_human(7, "Friend")
	lb.set_ready(7, true)
	lb.set_draft(true)
	eq(lb.start_problem(), "not_ready", "a changed rule asks for Ready again")
	var guest := Lobby.new(catalog())
	guest.from_dict(lb.to_dict())
	ok(guest.draft, "guests see it")


func test_every_family_in_the_pool_has_its_answer_there() -> void:
	var c := catalog()
	for seed in 150:
		var d := _draft(["human"], ["bot"], seed)
		eq(d.pool.size(), 12, "still twelve")
		for f in d.pool:
			ok(d.pool.any(func(o): return c.family_beats(o, f)), "seed %d: somebody beats %s" % [seed, f])
			eq(d.pool.count(f), 1, "once")


func test_matchups_name_a_real_answer() -> void:
	var c := catalog()
	ok(c.family_beats("detectives", "ghosts"), "detectives never miss")
	ok(not c.family_beats("ghosts", "detectives"), "one way only")
	ok(not c.matchups.has("custom"), "nobody knows what a player draws")
	for kind in c.matchup_kinds:
		ok(c.matchups.values().any(func(m): return m["beats"] == kind), "somebody beats %s" % kind)
