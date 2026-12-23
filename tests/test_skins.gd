## Map skins (Mike, Dec 23): looks only, sold for Paint, and voted for before
## a match with a roll in which every vote counts the same.
extends "res://tests/test_base.gd"

const Lobby := preload("res://src/sim/lobby.gd")
const Profile := preload("res://src/ui/profile.gd")
const Presentation := preload("res://src/ui/presentation.gd")
const Ground := preload("res://src/ui/ground.gd")
const SkinRoll := preload("res://src/ui/skin_roll.gd")


## `humans` seated players with peers 1, 2, ... and a bot in the last seat.
func _lobby(humans: int) -> RefCounted:
	var lb := Lobby.new(catalog())
	for i in humans:
		lb.slots[i] = Lobby._human(i + 1, "P%d" % (i + 1))
		lb.set_skins(i + 1, [], "")
	lb.slots[7] = Lobby._slot("bot")
	return lb


func test_every_skin_is_complete() -> void:
	var p := Presentation.load_default()
	var ids: Array = catalog().skins("map").keys()
	var looks: Array = p.skins.keys()
	ids.sort()
	looks.sort()
	eq(looks, ids, "every map skin in the rules has a look and the other way round")
	for id in ids:
		for slot in Ground.TILES + ["preview"]:
			ok(p.skin_art(id, slot) != null, "%s has a picture for %s" % [id, slot])
		for list in ["props", "small"]:
			for prop in p.skin(id)[list]:
				ok(p.skin_art(id, prop["id"]) != null, "%s has a picture for %s" % [id, prop["id"]])
		p.skin_id = id
		for line in ["line_0", "line_1"]:
			eq(p.ground(line).to_html(false), str(p.data["ground"][line]).trim_prefix("#"), "%s keeps the halfway line's colors" % id)
			for under in ["grass", "road"]:
				var a: Color = p.ground(line)
				var b: Color = p.ground(under)
				ok(Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length() > 0.2, "%s stands out on the %s of %s" % [line, under, id])


func test_votes_and_offers() -> void:
	var lb := _lobby(3)
	eq(lb.skins_on_offer(), ["meadow"], "only the free skin when nobody owns more")
	lb.set_skins(2, ["snow", "nonsense"], "snow")
	eq(lb.skins_on_offer(), ["meadow", "snow"], "one owner puts a skin on offer for everyone")
	lb.set_skins(1, [], "snow")
	lb.set_skins(3, [], "desert")
	eq(lb.skin_tally(), {"snow": 2}, "a vote for a skin nobody owns does not count")
	lb.remove_peer(2)
	eq(lb.skin_tally(), {}, "a skin leaves with its last owner")
	eq(lb.roll_skin(1)["skin"], "meadow", "no votes: the free skin")
	lb.set_skins(3, ["desert"], "desert")
	eq(lb.roll_skin(1)["skin"], "desert", "votes that agree need no luck")
	var copy := Lobby.new(catalog())
	copy.from_dict(lb.to_dict())
	eq(copy.skin_tally(), lb.skin_tally(), "guests see the same votes")


func test_three_of_five_votes_win_three_times_in_five() -> void:
	var lb := _lobby(5)
	for peer in [1, 2, 3]:
		lb.set_skins(peer, ["snow"], "snow")
	for peer in [4, 5]:
		lb.set_skins(peer, [], "meadow")
	var won := 0
	for seed in range(1, 4001):
		var roll: Dictionary = lb.roll_skin(seed)
		won += 1 if roll["skin"] == "snow" else 0
		if seed == 1:
			eq(roll, lb.roll_skin(1), "the same seed rolls the same")
	ok(absf(won / 4000.0 - 0.6) < 0.03, "snow won %d of 4000 rolls" % won)


func test_skins_never_touch_the_rules() -> void:
	var hashes: Array = ["meadow", "snow"].map(func(id):
		var s := MatchHost.make_settings(5, _lobby(1).to_seats(5))
		s.merge({"skin": id, "skin_votes": {id: 1}, "skin_ticket": 0})
		var sim := Simulation.new(catalog(), s)
		sim.run_until(100)
		return sim.state_hash())
	eq(hashes[0], hashes[1], "a match plays the same in every skin")


func test_buying_and_choosing() -> void:
	var c := Catalog.load_default()
	c.progression["all_free"] = false
	var path := "user://test_skins.json"
	DirAccess.remove_absolute(path)
	var p := Profile.new(c, path)
	eq(p.owned_skins("map"), ["meadow"], "a new player has the free skin")
	ok(not p.buy_skin("map", "snow"), "not without Paint")
	p.paint = 250
	p.choose_skin("map", "snow")
	eq(p.chosen_skin("map"), "", "only a skin you own can be your pick")
	ok(p.buy_skin("map", "snow"), "bought")
	eq(p.paint, 50, "for its price")
	ok(not p.buy_skin("map", "snow") and not p.buy_skin("map", "nonsense") and not p.buy_skin("hats", "snow"), "nothing twice, nothing unknown")
	p.choose_skin("map", "snow")
	var again := Profile.new(c, path)
	eq([again.owned_skins("map"), again.chosen_skin("map"), again.paint], [["meadow", "snow"], "snow", 50], "saved")
	c.progression["all_free"] = true
	eq(again.owned_skins("map").size(), c.skins("map").size(), "test builds open every skin")
	DirAccess.remove_absolute(path)


func test_the_roll_stops_on_the_winner() -> void:
	var p := Presentation.load_default()
	var roll = SkinRoll.new()
	for t in 5:
		p.skin_id = "snow" if t < 3 else "meadow"
		roll.start(p, {"skin_votes": {"snow": 3, "meadow": 2}, "skin_ticket": t})
		var at: float = roll.brush_at(SkinRoll.SPIN_S)
		ok(roll.visible and (at < 0.6) == (t < 3), "ticket %d stops at %.2f" % [t, at])
	roll.start(p, {"skin_votes": {"snow": 5}, "skin_ticket": 0})
	ok(not roll.visible, "nothing to roll when everyone agrees")
	for bad in [{}, {"skin_votes": 3}, {"skin_votes": {"x": "y", 4: 2}}, {"skin_votes": {"snow": -1, "meadow": 2}, "skin_ticket": "z"}]:
		roll.start(p, bad)
		ok(not roll.visible, "a broken message shows nothing")
	roll.free()
