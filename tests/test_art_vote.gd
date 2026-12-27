## The Gallery of Shame: which drawings hang there and who may vote for what
## (Mike, Dec 27).
extends "res://tests/test_base.gd"

const ArtVote := preload("res://src/net/art_vote.gd")
const NetSession := preload("res://src/net/net_session.gd")
const Tally := preload("res://src/sim/tally.gd")


func _art(units: Array, look: String) -> Dictionary:
	return {"units": units, "names": units, "data": look.to_utf8_buffer()}


func _pieces(seats: Array) -> Array:
	return seats.map(func(s): return {"seat": s, "unit": "u"})


func test_what_fought_hangs_first_and_everyone_gets_a_place() -> void:
	var t := Tally.new([{"seat": 0, "team": 0}, {"seat": 4, "team": 1}], {"kills": 100})
	t.add(0, "b", "kills", 3)
	t.add(0, "c", "kills", 9)
	var art := {0: [_art(["lead"], "me"), _art(["a"], "1"), _art(["b", "c"], "2"), _art(["d"], "2")], 4: [_art(["a"], "3")]}
	var all: Array = ArtVote.hang(art, t, 8, "lead")
	eq(all, [{"seat": 0, "unit": "c"}, {"seat": 0, "unit": "lead"}, {"seat": 0, "unit": "a"}, {"seat": 4, "unit": "a"}],
		"the fighter, the Artist, the one that stayed home; one place per picture")
	eq(ArtVote.hang(art, t, 2, "lead"), [{"seat": 0, "unit": "c"}, {"seat": 4, "unit": "a"}], "one each when it is full")
	eq(ArtVote.hang({}, t, 8, "lead"), [], "no drawings, no gallery")


func test_votes() -> void:
	var v := ArtVote.new(_pieces([0, 0, 4]), [0, 4])
	ok(not v.cast(0, "best", 0), "not my own")
	ok(v.cast(0, "worst", 0), "but I may be ashamed of it")
	ok(not v.cast(0, "best", 3) and not v.cast(0, "best", -1) and not v.cast(0, "ugly", 2) and not v.cast(1, "best", 2), "nonsense")
	ok(v.cast(0, "best", 2) and v.is_through(0), "both cast")
	v.cast(0, "worst", 2)
	eq([v.picked(0, "best"), v.picked(0, "worst")], [-1, 2], "the later vote counts")
	v.cast(4, "best", 0)
	v.cast(4, "best", 1)
	eq([v.count("best"), v.count("worst")], [[0, 1, 0], [0, 0, 1]], "a change of mind moves the vote")
	eq(v.through(), 0, "nobody has cast both")
	v.finish(4)
	v.leave(0)
	eq([v.through(), v.voters.size(), v.count("worst")], [1, 1, [0, 0, 1]], "who left still counts, but isn't waited for")
	ok(ArtVote.new(_pieces([0, 0]), [0]).cast(0, "best", 1), "my own when there are no others")
	eq([ArtVote.winners([0, 2, 2, 1]), ArtVote.winners([0, 0])], [[1, 2], []], "ties share, no votes no winner")


func test_the_host_closes_when_everyone_is_through_or_time_is_up() -> void:
	for early in [true, false]:
		var net := NetSession.new()
		net.catalog = catalog()
		net.mode = NetSession.Mode.OFFLINE
		net.my_seat = 0
		net.gallery = ArtVote.new(_pieces([0, 4]), [0])
		net.gallery_left = 5.0
		var got: Array = []
		net.gallery_closed.connect(func(best, worst): got.append([best, worst]))
		ok(net.vote_art("best", 1), "a vote")
		net._tick_gallery(3.0)
		eq(got, [], "still open")
		if early:
			net.finish_voting()
		else:
			net._tick_gallery(3.0)
		eq(got, [[[0, 1], [0, 0]]], "counted once")
		ok(not net.vote_art("worst", 0), "too late")
		net._tick_gallery(3.0)
		eq(got.size(), 1, "stays closed")
		net.free()
