## Family draft: every ready-made family, turns that alternate between the teams,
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


func test_every_ready_made_family_is_there() -> void:
	var c := catalog()
	var ready_made: Array = c.families.filter(func(f): return not c.progression["player_made"].has(f))
	eq(_draft(["human"], ["bot"]).pool, ready_made, "all of them in a duel, in the menus' order")
	eq(_draft(["bot", "bot", "bot", "bot"], ["bot", "bot", "bot", "bot"]).pool, ready_made, "and with eight players")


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
	ok(not d.pick(a, catalog().progression["player_made"][0]), "no player-made family")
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


func test_no_family_beats_most_of_the_others() -> void:
	var c := catalog()
	ok(c.family_beats("detectives", "ghosts"), "detectives never miss")
	ok(not c.matchups.has("custom"), "nobody knows what a player draws")
	var all: Array = c.matchups.keys()
	for f in all:
		var beats: int = all.filter(func(o): return c.family_beats(f, o)).size()
		var falls: int = all.filter(func(o): return c.family_beats(o, f)).size()
		ok(beats >= 8 and beats * 3 <= all.size(), "%s beats %d" % [f, beats])
		ok(falls >= 8 and falls * 3 <= all.size(), "%d beat %s" % [falls, f])
		ok(not all.any(func(o): return c.family_beats(f, o) and c.family_beats(o, f)), "one way only")


func test_better_bots_pick_answers() -> void:
	var c := catalog()
	var seats := [{"seat": 0, "team": 0, "kind": "human"}, {"seat": 4, "team": 1, "kind": "bot", "difficulty": "high"}]
	for seed in 20:
		var d := Draft.new(c)
		d.start(seats, seed)
		while not d.done():
			if d.current() == 0:
				d.pick(0, "ninjas" if d.taken_by("ninjas") < 0 else d.untaken()[0])
			else:
				var had: Array = d.enemy_picks(4).duplicate()
				d.advance(100000)
				if had == ["ninjas"]:
					ok(c.family_beats(d.picks[4][-1], "ninjas"), "an answer to Ninjas")
