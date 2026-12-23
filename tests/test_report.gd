## Match statistics, the MVP, the Paint bonus and the chat (Mike, Dec 23).
extends "res://tests/test_base.gd"

const Tally := preload("res://src/sim/tally.gd")
const Profile := preload("res://src/ui/profile.gd")
const WordFilter := preload("res://src/net/word_filter.gd")
const ChatBox := preload("res://src/ui/chat_box.gd")
const NetSession := preload("res://src/net/net_session.gd")
const Presentation := preload("res://src/ui/presentation.gd")


func _unit(sim: RefCounted, seat: int, id: String, pos: int, lat := 0) -> Dictionary:
	var u: Dictionary = sim._spawn_unit(seat, id, -1, 0, sim.current_tick())
	u["pos"] = pos
	u["lat"] = lat
	u.erase("joining")
	return u


## The first troop whose passive aura gives `stat`.
func _carrier(stat: String) -> String:
	for id in catalog().units:
		for a in catalog().units[id].get("abilities", []):
			if catalog().abilities[a]["kind"] == "aura" and catalog().abilities[a]["stat"] == stat:
				return id
	return ""


func test_every_hit_has_a_giver_and_a_taker() -> void:
	var sim := new_sim()
	var mid := int(sim.map["length_units"]) / 2
	for k in 3:
		_unit(sim, 0, "scout", mid - 100, k * 150)
		_unit(sim, 1, "scout", mid + 100, k * 150)
	var hp := 0
	for u in sim.state["units"]:
		hp += int(u["hp"])
	sim.run_until(1200)
	var left := 0
	for u in sim.state["units"]:
		left += int(u["hp"])
	var t: Dictionary = sim.tally.seats
	eq(t[0]["troop_damage"] + t[1]["troop_damage"], hp - left, "all lost health, no overkill")
	eq([t[0]["troop_damage"], t[1]["troop_damage"]], [t[1]["absorbed"], t[0]["absorbed"]], "dealt is taken")
	eq(t[0]["kills"] + t[1]["kills"], 6 - sim.state["units"].size(), "one kill per fallen troop")
	eq(t[0]["troops"], 3, "troops sent")


func test_supporters_get_credit() -> void:
	for stat in ["armor", "mend", "lifesteal", "haste"]:
		var id := _carrier(stat)
		if id == "":
			continue
		var seats := two_seats() + [{"seat": 2, "team": 0, "kind": "human"}]
		var sim := new_sim(seats)
		var mid := int(sim.map["length_units"]) / 2
		for k in 3:
			_unit(sim, 0, "scout", mid - 100, k * 150)
			_unit(sim, 1, "scout", mid + 100, k * 150)
		# Behind the fight, inside its aura but too far to be hit first.
		_unit(sim, 2, id, mid - 500)
		sim.run_until(100)
		ok(int(sim.tally.seats[2]["support"]) > 0, "%s (%s) counts as support" % [stat, id])
		eq(int(sim.tally.seats[1]["support"]), 0, "the enemy gave none")


func test_siege_counts_what_was_there() -> void:
	var sim := new_sim()
	var hp := int(sim.state["strongholds"][1]["hp"])
	for k in 6:
		_unit(sim, 0, "captain", int(sim.map["length_units"]) - 150, (k - 3) * 150)
	sim.run_until(20000)
	ok(sim.is_over(), "the Masterpiece fell")
	eq(int(sim.tally.seats[0]["siege_damage"]), hp, "exactly its health")


func test_counting_changes_nothing() -> void:
	var sim := new_sim()
	ok(not sim.state.has("tally"), "not match state")
	var h: String = sim.state_hash()
	sim.tally.add(0, "scout", "kills", 5)
	eq(sim.state_hash(), h, "same hash")


func _tally(scores: Array) -> RefCounted:
	var seats: Array = []
	for i in scores.size():
		seats.append({"seat": i, "team": i % 2})
	var t := Tally.new(seats, {"troop_damage": 100})
	for i in scores.size():
		t.add(i, "scout", "troop_damage", scores[i])
	return t


func test_mvp_and_grades() -> void:
	var t := _tally([100, 300, 220, 20])
	eq(t.mvp(0), 1, "the best score, also on the losing team")
	eq(range(4).map(func(i): return t.grade(i, 0)), ["", "mvp", "good", ""], "average is 160")
	eq(_tally([50, 50]).mvp(1), 1, "a tie goes to the winners")
	eq(_tally([50, 50]).mvp(-1), 0, "then to the lower seat")
	eq([_tally([0, 0]).mvp(), _tally([0, 0]).grade(0)], [-1, ""], "nobody did anything")
	t.add(-1, "", "kills", 1)
	eq(t.star(1), "scout", "best creature")
	eq(_tally([0]).star(0), "", "none")


func test_playing_well_pays_a_percentage() -> void:
	var c := catalog()
	var perf: Dictionary = c.progression["performance"]
	ok(perf["mvp_pct"] > perf["good_pct"] and perf["good_pct"] > 0, "MVP earns the most")
	var ticks: int = 10 * 60 * c.tps
	var base: int = c.paint_reward(ticks, "loss")
	var p := Profile.new(c)
	eq(p.award(ticks, "loss", "mvp"), {"base": base, "bonus": base * int(perf["mvp_pct"]) / 100}, "MVP")
	eq(p.paint, base + base * int(perf["mvp_pct"]) / 100, "all of it is paid")
	eq(p.award(ticks, "loss", "")["bonus"], 0, "no bonus")
	eq(p.award(20, "win", "mvp"), {"base": 0, "bonus": 0}, "nothing for a match that was too short")


func test_only_slurs_are_hidden() -> void:
	for fine in ["you suck, git gud", "fucking shit lol", "Scunthorpe assassin", "snigger", "niggardly", "Niger and Nigeria",
			"5 4 1 0", "spicy chinchilla", "retaliate", "a b c d", "raccoon"]:
		eq(WordFilter.clean(fine, 160), fine, "allowed")
	# The list itself, so no slur is spelled out here.
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(WordFilter.FILE))
	var plus := RegEx.create_from_string("\\+|\\{2,\\}")
	for pattern in d["words"]:
		if str(pattern).contains("(") or str(pattern).contains("{"):
			continue
		var w: String = plus.sub(pattern, "", true)
		eq(WordFilter.clean("you %s!" % w, 160), "you ***", "hidden")
		eq(WordFilter.clean(w.to_upper() + "S", 160), "***", "plural, capitals")
		eq(WordFilter.clean(" ".join(w.split("")), 160), "***", "spaced out")
		eq(WordFilter.clean(w.replace("i", "1").replace("a", "@").replace("e", "3"), 160), "***", "lookalikes")
		eq(WordFilter.clean(w.insert(2, w[1] + w[1]), 160), "***", "drawn out")
		eq(WordFilter.clean(w.insert(2, char(0x200B)), 160), "***", "invisible letters")


func test_a_line_stays_one_short_line() -> void:
	eq(WordFilter.clean("  a\nb\tc" + char(0x202E) + "  ", 160), "a b c", "one line")
	eq(WordFilter.clean("x".repeat(500), 160).length(), 160, "cut")
	eq(WordFilter.clean(" \n ", 160), "", "nothing")


func test_team_lines_stay_in_the_team_and_flooding_stops() -> void:
	var net := NetSession.new()
	net.mode = NetSession.Mode.HOST
	net.my_seat = 0
	net._settings = {"seats": two_seats()}
	net._players = {1: {"name": "Host", "seat": 0}}
	var got: Array = []
	net.chat.connect(func(seat, text, team): got.append([seat, text, team]))
	net._pass_on(1, "over here", true)
	eq(got, [], "the other team's line")
	net._pass_on(1, "over here", false)
	eq(got, [[1, "over here", false]], "to everyone")
	got.clear()
	for k in 20:
		net.say("spam", false)
	eq(got.size(), NetSession.CHAT_BURST, "only a few at a time")
	net.mode = NetSession.Mode.OFFLINE
	eq(net.say("hello?", false), false, "nobody there")
	net.free()


func test_mutes_follow_the_player() -> void:
	var net := NetSession.new()
	net.mode = NetSession.Mode.HOST
	var box := ChatBox.new()
	box.setup(net, Presentation.load_default())
	var at := func(names: Dictionary): return names.keys().map(func(i): return {"seat": i, "team": 0 if i < 4 else 1, "kind": "human", "name": names[i]})
	box.start_match(at.call({0: "Me", 4: "Loud", 5: "Nice"}), 0)
	box.toggle_mute(4)
	box.toggle_mute(0)
	ok(box.is_muted(4) and not box.is_muted(0) and not box.is_muted(5), "one player, never myself")
	box.start_match(at.call({0: "Me", 4: "Nice", 5: "Loud"}), 0)
	ok(box.is_muted(5) and not box.is_muted(4), "they changed seats")
	box.toggle_mute(5)
	ok(not box.is_muted(5), "unmuted")
	box.free()
	net.free()
