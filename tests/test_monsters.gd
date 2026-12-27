## Neutral monsters, a match option (Mike, Dec 27).
extends "res://tests/test_base.gd"

const Lobby := preload("res://src/sim/lobby.gd")
const Presentation := preload("res://src/ui/presentation.gd")


func _sim(limit := 0, map_id := "straight", seats: Array = [], seed := 42) -> RefCounted:
	var settings := MatchHost.make_settings(seed, two_seats() if seats.is_empty() else seats, limit, map_id)
	settings.merge({"defenses": false, "warmup": false, "monsters": true})
	return Simulation.new(rules(), settings)


## Go to the tick a monster comes, as the kind asked for.
func _with_monster(sim: RefCounted, kind: String) -> Dictionary:
	var k := 0
	while sim.monster_plan(k)["kind"] != kind:
		k += 1
	sim.state["monsters"]["count"] = k
	sim.state["tick"] = int(sim.state["monsters"]["next"])
	sim.step()
	var m: Dictionary = sim.state["monsters"]["live"][0]
	eq(m["kind"], kind, "the kind asked for")
	return m


func _put(sim: RefCounted, seat_id: int, x: int, y: int = 0, unit := "scout") -> Dictionary:
	var u: Dictionary = sim._spawn_unit(seat_id, unit, -1, 1, sim.current_tick())
	u["pos"] = x
	u["lat"] = y
	u.erase("joining")
	u.erase("inside")
	return u


func _seen(sim: RefCounted, type: String) -> Array:
	return sim.events.filter(func(e): return e["type"] == type)


func test_off_leaves_the_match_alone() -> void:
	var sim := new_sim()
	ok(not sim.state.has("monsters"), "no trace in the state")
	eq(sim.boon_of(0, 0), {}, "no blessing")
	var lb: RefCounted = Lobby.new(catalog())
	eq(lb.options(), {}, "off by default, and not in the settings")
	lb.apply_preset("learn", 0, "Me")
	lb.set_monsters(true)
	eq(lb.options(), {"monsters": true}, "on")
	var guest: RefCounted = Lobby.new(catalog())
	guest.from_dict(lb.to_dict())
	ok(guest.monsters, "guests see the host's choice")
	eq(lb.matching_preset(), "learn", "a preset is still itself with monsters")


func test_comes_announced_and_in_turns() -> void:
	var sim := _sim()
	var next := int(sim.state["monsters"]["next"])
	eq(next, int(catalog().monsters["first_ticks"]), "the first one's time")
	sim.state["tick"] = next - int(catalog().monsters["warn_ticks"])
	sim.step()
	eq(_seen(sim, "monster_soon").size(), 1, "announced")
	sim.state["tick"] = next
	sim.step()
	eq(_seen(sim, "monster_came").size(), 1, "there")
	var m: Dictionary = sim.state["monsters"]["live"][0]
	eq(m["pos"], int(sim.map["length_units"]) / 2, "in the middle of the road")
	sim.run_until(next + 200)
	eq(sim.state["monsters"]["live"].size(), 1, "one at a time")
	var kinds := {}
	for k in catalog().monsters["kinds"].size():
		kinds[sim.monster_plan(k)["kind"]] = true
	eq(kinds.size(), catalog().monsters["kinds"].size(), "every kind has its turn")
	ok(int(_sim(5).state["monsters"]["next"]) < next, "sooner in a short match")


func test_both_teams_fight_it_and_it_hits_back() -> void:
	var sim := _sim()
	var m := _with_monster(sim, "golem")
	var tile := 200
	var a := _put(sim, 0, int(m["pos"]) - 8 * tile)
	var b := _put(sim, 1, int(m["pos"]) + 8 * tile, 0)
	for u in [a, b]:
		u["hp"] = 100000
		u["max_hp"] = 100000
	# Each is nearer to the monster than to the other one.
	for _i in 20 * 12:
		sim.step()
	ok(int(m["hurt_by"][0]) > 0 and int(m["hurt_by"][1]) > 0, "both came and hit it: %s" % [m["hurt_by"]])
	eq(int(m["max_hp"]) - int(m["hp"]), int(m["hurt_by"][0]) + int(m["hurt_by"][1]), "all blows count")
	ok(int(a["hp"]) < 100000 and int(b["hp"]) < 100000, "it hits both teams")
	ok(int(a["pos"]) < int(m["pos"]) and int(b["pos"]) > int(m["pos"]), "nobody walks through it")
	var d2: int = sim._structure_d2(m, int(a["pos"]), int(a["lat"]))
	var r := int(catalog().economy["unit_body_radius_units"])
	ok(d2 >= r * r, "nor stands inside it")


func test_enemies_in_reach_come_first() -> void:
	var sim := _sim()
	var m := _with_monster(sim, "golem")
	var x := int(m["pos"]) - 260
	var a := _put(sim, 0, x)
	var b := _put(sim, 1, x, 180)
	a["ready_tick"] = 0
	b["hp"] = 5000
	sim.step()
	eq(_seen(sim, "attack").filter(func(e): return e["from"] == a["id"]).size(), 1, "the enemy is hit")
	eq(m["hurt_by"][0], 0, "not the monster")


func test_last_blow_takes_the_gold() -> void:
	var seats := [
		{"seat": 0, "team": 0, "kind": "human"}, {"seat": 1, "team": 0, "kind": "human"},
		{"seat": 4, "team": 1, "kind": "human"}]
	for team in 2:
		var sim := _sim(0, "straight", seats)
		var m := _with_monster(sim, "golem")
		var other := 1 - team
		m["hurt_by"][other] = int(m["max_hp"]) - 1
		m["hp"] = 1
		var u := _put(sim, 0 if team == 0 else 4, int(m["pos"]) + (-260 if team == 0 else 260))
		u["ready_tick"] = 0
		var before: Array = sim.state["seats"].map(func(s): return int(s["coins"]))
		sim.state["tick"] = sim.current_tick() + 1   # not on a payday
		sim.step()
		var fell := _seen(sim, "monster_slain")
		eq(fell.size(), 1, "it falls")
		eq(int(fell[0]["team"]), team, "to the last blow, not to the most damage")
		var pot := 0
		for i in 3:
			var got := int(sim.state["seats"][i]["coins"]) - int(before[i])
			if int(seats[i]["team"]) == team:
				pot += got
				eq(got, int(fell[0]["coins"]), "each of the team gets a share")
			else:
				eq(got, 0, "the other team gets nothing")
		eq(pot, int(sim.monster_kind(m)["reward"]["coins_per_n"]) * 2, "a small team shares the same pot")
		eq(sim.state["monsters"]["live"].size(), 0, "gone")
		eq(int(sim.state["monsters"]["next"]), int(fell[0]["tick"]) + int(catalog().monsters["again_ticks"]), "the next one is on its way")


func test_same_tick_goes_to_the_harder_blow() -> void:
	for team in 2:
		var sim := _sim()
		var m := _with_monster(sim, "golem")
		m["hp"] = 5
		var hits := [10, 10]
		hits[team] = 11
		sim._hit_monster(m, hits, sim.current_tick())
		eq(int(_seen(sim, "monster_slain")[0]["team"]), team, "the harder blow")


func test_hero_spells_hurt_it_and_can_steal_it() -> void:
	var sim := _sim()
	var m := _with_monster(sim, "golem")
	var hero := _put(sim, 0, int(m["pos"]) - 1200, 0, "gear_queen")   # a storm for two or more
	hero["mana"] = 100
	hero["ready_tick"] = 0
	sim.step()
	eq(_seen(sim, "cast").size(), 1, "nobody else around: the spell goes to the monster")
	var dealt := int(m["hurt_by"][0])
	eq(int(m["max_hp"]) - int(m["hp"]), dealt, "it hurts")
	eq(int(hero["mana"]), 40, "and is paid for")
	# With enemies to strike, the monster only comes first for the last blow.
	for steal in [false, true]:
		for k in 3:
			var foe := _put(sim, 1, int(m["pos"]) - 600, 200 * k)
			foe["hp"] = 100000
		m["hp"] = dealt if steal else dealt + 5
		var hurt := int(m["hurt_by"][0])
		hero["mana"] = 100
		hero["cast_ready"] = 0
		hero["ready_tick"] = 0
		m["ready_tick"] = 1 << 30
		for u in sim.state["units"]:
			if int(u["team"]) == 1:
				u["ready_tick"] = 1 << 30
		sim.step()
		eq(int(m["hurt_by"][0]) - hurt, dealt if steal else 0, "last blow" if steal else "the enemies")
	eq(int(_seen(sim, "monster_slain")[0]["team"]), 0, "stolen")


func test_blessings_strengthen_one_team_for_a_while() -> void:
	var dealt: Array = []
	var walked: Array = []
	for blessed in [false, true]:
		var sim := _sim()
		sim.step()
		if blessed:
			var reward: Dictionary = sim.monster_kind({"kind": "inkbeast"})["reward"].duplicate()
			reward["kind"] = "inkbeast"
			reward["until"] = 1000
			sim.state["monsters"]["boons"][0] = reward
		var a := _put(sim, 0, 3000)
		var b := _put(sim, 1, 3180)
		var far := _put(sim, 0, 9000)
		b["hp"] = 5000
		b["ready_tick"] = 1000
		a["ready_tick"] = 0
		sim.step()
		dealt.append(5000 - int(b["hp"]))
		walked.append(int(far["pos"]) - 9000)
	ok(dealt[1] > dealt[0], "more damage: %s" % [dealt])
	ok(walked[1] > walked[0], "faster: %s" % [walked])
	var sim := _sim()
	var m := _with_monster(sim, "muse")
	var hurt := _put(sim, 1, 3000)
	var foe := _put(sim, 0, 9000)
	hurt["hp"] = 10
	foe["hp"] = 10
	sim._hit_monster(m, [0, int(m["hp"])], sim.current_tick())
	var until := int(sim.state["monsters"]["boons"][1]["until"])
	for _i in 21:
		sim.step()
	ok(int(hurt["hp"]) > 10, "the muse mends her team")
	eq(int(foe["hp"]), 10, "and not the other")
	eq(sim.boon_of(1, until - 1)["kind"], "muse", "to the last tick")
	eq(sim.boon_of(1, until), {}, "then it is over")


func test_it_keeps_to_its_lane() -> void:
	var sim := _sim(0, "lanes3")
	var m := _with_monster(sim, "golem")
	var lane := int(m["lane"])
	eq(m["lat"], sim.lane_center(lane, int(m["pos"])), "in the middle of a lane")
	var other := (lane + 1) % 3
	var u := _put(sim, 0, int(m["pos"]) - 1600, sim.lane_center(other, int(m["pos"]) - 1600))
	u["lane"] = other
	ok(not sim._goes_for_monster(u, m, 0, Vector2i(1 << 29, 0)), "no detour from another lane")
	u["lane"] = lane
	ok(sim._goes_for_monster(u, m, 0, Vector2i(1 << 29, 0)), "its own lane goes for it")
	var lanes := {}
	for k in 3:
		lanes[sim.monster_plan(k)["lane"]] = true
	eq(lanes.size(), 3, "every lane has its turn")


func test_replay_agrees() -> void:
	var hashes: Array = []
	for _k in 2:
		var seats := two_seats("bot", "bot")
		var settings := MatchHost.make_settings(7, seats, 5)
		settings["monsters"] = true
		var host: RefCounted = MatchHost.new(catalog(), settings)
		while not host.sim.is_over() and host.sim.current_tick() < 20 * 150:
			host.step()
		ok(int(host.sim.state["monsters"]["count"]) > 0, "a monster came")
		hashes.append(host.sim.state_hash())
	eq(hashes[0], hashes[1], "same seed, same match")


func test_every_monster_has_a_look() -> void:
	var p := Presentation.load_default()
	for k in catalog().monsters["kinds"]:
		var look: Dictionary = p.data["monsters"].get(k["id"], {})
		ok(look.has("name") and look.has("color"), "%s has a name and color" % k["id"])
		ok(ResourceLoader.exists(str(look.get("sprite", ""))), "%s has a picture" % k["id"])
		ok(k["reward"].has("coins_per_n") or look.has("blessing"), "%s names its blessing" % k["id"])
