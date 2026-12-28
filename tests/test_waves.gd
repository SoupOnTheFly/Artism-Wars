## Boss waves (Mike, Dec 27): the lobby mode, what comes, the giants, how
## the defenders wait, winning, losing and the Paint.
extends "res://tests/test_base.gd"

const Lobby := preload("res://src/sim/lobby.gd")
const Waves := preload("res://src/sim/waves.gd")
const Draft := preload("res://src/sim/draft.gd")
const Profile := preload("res://src/ui/profile.gd")


func _lobby(level := "easy", count := 10) -> RefCounted:
	var lb := Lobby.new(catalog())
	lb.apply_preset("learn", 0, "Me")
	lb.set_mode("waves")
	lb.set_waves(level, count)
	return lb


func _host(level := "easy", count := 10, seed := 5) -> RefCounted:
	return MatchHost.new(catalog(), _lobby(level, count).to_settings(seed))


func _giant(sim: RefCounted) -> Dictionary:
	var found: Array = sim.state["units"].filter(func(u): return u.has("giant"))
	return {} if found.is_empty() else found[0]


## Everything on the field and still to come falls.
func _beat_wave(sim: RefCounted) -> void:
	sim.state["waves"]["queue"].clear()
	for u in sim.state["units"]:
		if int(u["team"]) == Waves.ATTACKERS:
			u["hp"] = 0


func test_lobby_mode() -> void:
	var lb := _lobby("high", 20)
	eq(lb.start_problem(), "", "one player can start boss waves alone")
	ok(not lb.set_kind(4, "bot", "easy"), "nobody joins the creatures' side")
	var s: Dictionary = lb.to_settings(3)
	eq(s["waves"], {"level": "high", "count": 20}, "the match knows its waves")
	lb.set_monsters(true)
	ok(not lb.to_settings(3).has("monsters"), "no neutral monster to fight over")
	eq(s["seats"].map(func(x): return x["kind"]), ["human", "waves"], "one player against the waves")
	lb.set_waves("nonsense", 20)
	lb.set_waves("easy", 7)
	eq([lb.wave_level, lb.wave_count], ["high", 20], "only listed difficulties and counts")
	lb.set_mode("battle")
	eq(lb.slots[4]["kind"], "bot", "back to a battle against a bot")
	ok(not lb.to_settings(3).has("waves"), "a battle carries no waves")


func test_everyone_moves_to_the_same_side() -> void:
	var lb := Lobby.new(catalog())
	lb.apply_preset("mixed", 1, "Me")
	lb.set_kind(4, "open")
	lb.move_human(1, 4)
	ok(lb.set_mode("waves"), "the switch works")
	ok(lb.slot_of_peer(1) < 4, "the player defends now")
	ok(lb.slots.slice(0, 4).any(func(x): return x["kind"] == "open"), "a free seat for the friend stays")
	ok(lb.seat_human(9, "Friend") in range(4), "the friend defends too")
	var many := Lobby.new(catalog())
	many.apply_preset("learn", 1, "Me")
	for i in range(1, 6):
		many.set_kind(i, "open")
		many.seat_human(10 + i, "F")
	ok(not many.set_mode("waves"), "more than four people don't fit")


func test_what_comes() -> void:
	var sim: RefCounted = _host("moderate", 10).sim
	var w: RefCounted = sim.waves
	eq(range(1, 11).filter(func(n): return w.has_boss(n)), [5, 10], "a boss every fifth wave")
	eq(w.bosses(catalog(), 5).size(), 1, "one boss")
	eq(w.bosses(catalog(), 10).size(), 2, "both heroes in the last wave")
	ok(w.boss_hp(10) > w.boss_hp(5), "later bosses are tougher")
	eq([1, 5, 6, 10].map(w.kind_of), ["mixed", "mixed", "mixed", "mixed"], "a plain wave to begin with and around a boss")
	for from in [2, 7]:
		var kinds: Array = range(from, from + 3).map(w.kind_of)
		kinds.sort()
		eq(kinds, ["elite", "horde", "siege"], "every other kind comes between two bosses")
	ok(w.troop_count(6) > w.troop_count(1) and w.tier_of(6) > w.tier_of(1), "waves of a kind grow")
	for n in range(2, 11):
		ok(w.family_of(n) != w.family_of(n - 1), "wave %d is another family" % n)
	ok(not w.families.any(func(f): return catalog().progression["player_made"].has(f)), "no player-made families")
	var endless: RefCounted = _host("moderate", 0).sim.waves
	ok(not range(1, 200).any(func(n): return endless.is_last(n)), "endless never ends")
	ok(endless.roster(catalog(), 100).size() > 0, "wave 100 has creatures")


## Mike, Dec 28: enemies from multiple angles, bosses down the middle.
func test_enemies_come_from_three_sides() -> void:
	for map in ["straight", "s", "lanes3"]:
		var settings: Dictionary = _lobby("moderate", 10).to_settings(5)
		settings["map"] = map
		var sim: RefCounted = MatchHost.new(catalog(), settings).sim
		var w: RefCounted = sim.waves
		var list: Array = w.roster(catalog(), 5)
		eq(list.size(), w.troop_count(5) + 1, "%s: everyone is in the wave" % map)
		eq(list.filter(func(x): return int(x[1]) == 0).map(func(x): return x[2]), [0], "%s: the boss takes the road" % map)
		var sides: Array = [-1, 0, 1].map(func(s): return list.filter(func(x): return x[2] == s).size())
		for who in list:
			w._bring(sim, 5, who, 0)
		var units: Array = sim.state["units"]
		if map == "lanes3":
			eq([sides[0], sides[2]], [0, 0], "lanes are the angles where there are several")
			eq(units.filter(func(u): return u.has("giant")).map(func(u): return int(u["lane"])), [1], "the boss takes the middle lane")
			continue
		ok(sides.min() * 5 >= list.size(), "%s: at least a fifth from each side (%s)" % [map, sides])
		var beside: Array = units.filter(func(u): return int(u["pos"]) < int(sim.map["length_units"]))
		eq(beside.size(), sides[0] + sides[2], "%s: the flanks appear beside the road" % map)
		ok(beside.all(func(u): return int(u["pos"]) > w.leash_pos and not sim._on_ridge_bank(int(u["pos"]), int(u["lat"]))), "%s: past the line, off the ridges" % map)
		ok(beside.any(func(u): return int(u["lat"]) > 0) and beside.any(func(u): return int(u["lat"]) < 0), "%s: on both sides" % map)
		ok(not beside.any(func(u): return u.has("inside")), "%s: nobody on top of another" % map)


func test_creatures_stay_off_the_ridge() -> void:
	var sim: RefCounted = _host().sim
	sim.state["structures"].append({"id": 9000, "team": 0, "kind": "ridge", "hp": 100, "pos": 4000, "lat": 1000})
	for kind in ["outer", "inner", "guard", ""]:
		var group: Array = sim.objective_group(0)
		eq(group.map(func(st): return st["kind"]).all(func(k): return k == kind), true, "after the others comes %s" % kind)
		eq(group.is_empty(), kind == "", "in this order: %s" % kind)
		for st in group:
			st["hp"] = 0


func test_bots_leave_siege_alone() -> void:
	for level in ["moderate", "high"]:
		var lb := Lobby.new(catalog())
		lb.set_mode("waves")
		for i in lb.per_team:
			lb.set_kind(i, "bot" if i == 0 else "closed", level)
		lb.set_waves("easy", 10)
		var h := MatchHost.new(catalog(), lb.to_settings(4))
		for i in 7000:
			h.step()
		var mine: Array = h.sim.state["producers"].map(func(p): return catalog().buildings[p["building"]]["role"])
		ok(mine.size() >= 3 and not mine.has("siege"), "%s bot paints troops, no siege (%s)" % [level, mine])


func test_waves_come_and_same_seed_same_match() -> void:
	var a := _host()
	var b := _host()
	var other := _host("easy", 10, 6)
	var first := -1
	for i in 1800:
		for h in [a, b, other]:
			h.step()
		if first < 0 and not a.sim.state["units"].is_empty():
			first = a.sim.current_tick()
	var due: int = a.sim.warmup_end() + int(catalog().waves["first_ticks"])
	ok(first >= due and first <= due + 20, "the first wave comes on time (%d, due %d)" % [first, due])
	eq(a.sim.state_hash(), b.sim.state_hash(), "same seed, same match")
	ok(a.sim.state_hash() != other.sim.state_hash(), "another seed brings other waves")
	eq(a.sim.state["structures"].filter(func(st): return int(st["team"]) == 1), [], "no enemy towers")


func test_beating_all_waves_wins() -> void:
	var h := _host("easy", 10)
	var seen := {}
	for i in 60000:
		h.step()
		for e in h.sim.events:
			if e["type"] == "wave":
				seen[e["wave"]] = e["bosses"].size()
		_beat_wave(h.sim)
		if h.sim.is_over():
			break
	eq(seen.size(), 10, "all ten came")
	eq([seen.get(5), seen.get(9), seen.get(10)], [1, 0, 2], "with their bosses")
	var r: Dictionary = h.sim.state["result"]
	eq([r.get("winner_team"), r.get("reason"), r.get("waves")], [0, "waves", 10], "the defenders win")


func test_losing_the_masterpiece_ends_it() -> void:
	var h := _host()
	for i in 1500:
		h.step()
	h.sim.state["strongholds"][0]["hp"] = 0
	h.step()
	var r: Dictionary = h.sim.state["result"]
	eq([r.get("winner_team"), r.get("reason"), r.get("waves")], [1, "stronghold", 0], "the creatures win")


func test_undefended_masterpiece_falls() -> void:
	var h := _host("moderate", 0)
	for i in 20 * 60 * catalog().tps:
		h.step()
		if h.sim.is_over():
			break
	ok(h.sim.is_over(), "nobody defends: the Masterpiece falls")
	eq(h.sim.state["result"].get("winner_team"), 1, "to the creatures")


func test_giants() -> void:
	var sim: RefCounted = _host("moderate", 10).sim
	for i in 5:
		sim.step()
	var id: String = sim.waves.bosses(catalog(), 5)[0]
	sim.waves._bring(sim, 5, [id, 0, 0], sim.current_tick())
	var g := _giant(sim)
	ok(not g.is_empty(), "the boss is here")
	eq(int(g["hp"]), sim.waves.boss_hp(5), "with a boss's health")
	var st: Dictionary = sim.unit_stats(g)
	var hero: Dictionary = catalog().units[id]
	ok(int(st["hit"]) > int(hero["hit"]), "it hits harder than the hero it is")
	ok(int(st["speed_units_per_tick"]) < int(hero["speed_units_per_tick"]), "and walks slower")
	eq(st["armor"], "giant", "giant armor")
	ok(catalog().hit_damage({"hit": 100, "attack": "siege"}, "giant", 0) > catalog().hit_damage({"hit": 100, "attack": "slashing"}, "giant", 0), "siege hurts giants most")
	sim._hinder(g, g, "stun", 60, 60, sim.current_tick())
	ok(not sim._has_fx(g, "stun", sim.current_tick() + 1), "nothing holds a giant")
	var x := int(g["pos"])
	for i in 100:
		sim.step()
	ok(absi(int(g["pos"]) - x) > 0, "it walks")


func test_defenders_hold_the_road() -> void:
	var sim: RefCounted = _host().sim
	sim.state["waves"]["next_tick"] = -1
	for i in 6:
		sim._spawn_unit(0, "scout", -1, 1, 0)
	for i in 1500:
		sim.step()
	var length := int(sim.map["length_units"])
	for u in sim.state["units"]:
		ok(int(u["pos"]) > length / 5 and int(u["pos"]) <= length / 2, "a waiting troop stands on its own half (%d of %d)" % [u["pos"], length])
	eq(sim.state["strongholds"][1]["hp"], sim.state["strongholds"][1]["max_hp"], "the far side is left alone")


func test_paint_and_record() -> void:
	var c := catalog()
	var t: int = 12 * 60 * c.tps
	ok(c.paint_reward(t, "loss", 8) > c.paint_reward(t, "loss", 3), "each beaten wave pays")
	ok(c.paint_reward(t, "win", 10) > c.paint_reward(t, "loss", 10), "beating them all pays more")
	var p := Profile.new(c)
	ok(p.note_waves("easy", 4), "a first record")
	ok(not p.note_waves("easy", 4), "the same again is none")
	ok(p.note_waves("high", 1), "each difficulty has its own")


func test_draft_before_boss_waves() -> void:
	var lb := _lobby()
	lb.set_kind(1, "bot", "easy")
	lb.set_draft(true)
	var s: Dictionary = lb.to_settings(3)
	ok(s["draft"], "the match starts with a draft")
	var d := Draft.new(catalog())
	d.start(s["seats"], 3)
	eq(d.seats.map(func(x): return x["seat"]), [0, 1], "only the defenders pick")
	eq(d.order.size(), 2 * int(catalog().progression["loadout_size"]), "a full loadout each")


## Battle and Boss waves share their places on the Play page (Mike, Dec 28).
func test_a_shared_place_keeps_its_size() -> void:
	var place: Container = preload("res://src/ui/slot_box.gd").new()
	var sizes := [Vector2(300, 40), Vector2(120, 90)]
	for s in sizes:
		var c := Control.new()
		c.custom_minimum_size = s
		place.add_child(c)
	for shown in 2:
		for i in 2:
			place.get_child(i).visible = i == shown
		place.update_minimum_size()
		eq(place.get_combined_minimum_size(), Vector2(300, 90), "as big as the biggest, whichever shows")
	place.free()


func _troops(sim: RefCounted, role: String, count: int, seat := 0) -> void:
	for i in count:
		sim._spawn_unit(seat, catalog().line_of(catalog().painting_of("army", role))[0], -1, 1, 0)
		sim.step()


## Mike, Dec 28: troops piled up at the line between waves.
func test_waiting_troops_stand_in_rows() -> void:
	var sim: RefCounted = _host().sim
	sim.state["waves"]["next_tick"] = -1
	_troops(sim, "siege", 8)
	_troops(sim, "tank", 24)
	for i in 1200:
		sim.step()
	var before := {}
	for u in sim.state["units"]:
		before[u["id"]] = [u["pos"], u["lat"]]
	for i in 40:
		sim.step()
	var us: Array = sim.state["units"]
	var body := 2 * int(catalog().economy["unit_body_radius_units"])
	var last_tank := 1 << 40
	var first_siege := 0
	for i in us.size():
		eq([us[i]["pos"], us[i]["lat"]], before[us[i]["id"]], "everyone has found a place")
		if sim.rules_of(us[i])["attack"] == "siege":
			first_siege = maxi(first_siege, int(us[i]["pos"]))
		else:
			last_tank = mini(last_tank, int(us[i]["pos"]))
		for j in i:
			var dx := int(us[i]["pos"]) - int(us[j]["pos"])
			var dy := int(us[i]["lat"]) - int(us[j]["lat"])
			ok(dx * dx + dy * dy >= body * body, "nobody stands on somebody")
	ok(first_siege < last_tank, "siege waits behind the tanks")


## Mike, Dec 28: a leftover behind the line shot at troops that walked away.
## Mike, Dec 28: units shouldn't retreat until the wave has been cleared.
func test_nobody_walks_back_before_the_wave_is_beaten() -> void:
	var sim: RefCounted = _host("easy", 10).sim
	var w: RefCounted = sim.waves
	_troops(sim, "tank", 12)
	_troops(sim, "dps", 12)
	var first := int(sim.state["units"][0]["pos"])
	for u in sim.state["units"]:
		# Eight tiles past the line, as they stood.
		u["pos"] = w.hold_pos + 8 * catalog().units_per_tile + int(u["pos"]) - first
		u.erase("joining")
	sim.state["waves"]["number"] = 1
	sim.state["waves"]["next_tick"] = -1
	_troops(sim, "tank", 8, w.seat_id)   # too many to be hunted down
	var far: Array = sim.state["units"].filter(func(u): return int(u["team"]) == 1)
	var before := {}
	for u in sim.state["units"]:
		before[u["id"]] = int(u["pos"])
	for i in 60:
		for u in far:
			u["pos"] = int(sim.map["length_units"])
		sim.step()
	eq(int(sim.state["waves"]["cleared"]), 0, "the wave is not beaten")
	var mine := func() -> Array: return sim.state["units"].filter(func(u): return int(u["team"]) == 0)
	ok(mine.call().all(func(u): return int(u["pos"]) >= int(before[u["id"]]) - 60), "everyone holds the ground")
	for u in far:
		u["hp"] = 0
	for i in 200:
		sim.step()
	eq(int(sim.state["waves"]["cleared"]), 1, "now it is")
	ok(mine.call().all(func(u): return int(u["pos"]) <= w.hold_pos + int(w.rules["post_slack_units"])), "everyone is back in line")


func test_nobody_turns_away_from_a_shooter_behind_the_line() -> void:
	var sim: RefCounted = _host().sim
	sim.state["waves"]["next_tick"] = -1
	_troops(sim, "tank", 3)
	_troops(sim, "siege", 1, sim.waves.seat_id)
	var foe: Dictionary = sim.state["units"][-1]
	foe["pos"] = sim.waves.leash_pos + 5 * catalog().units_per_tile
	foe["lat"] = 0
	foe["hp"] = 100000
	foe["max_hp"] = 100000
	for u in sim.state["units"]:
		if int(u["team"]) == 0:
			u["pos"] = sim.waves.leash_pos - 3 * catalog().units_per_tile
			u["lat"] = 0
			u.erase("joining")
	for i in 100:
		sim.step()
	ok(int(foe["hp"]) < 100000, "the troops go and hit it")
	var w: RefCounted = sim.waves
	var far: int = int(sim.map["length_units"])
	w.foes = 2
	ok(w.goes_after(sim, 0, 0, far), "the last few of a wave are hunted down")
	w.foes = 100
	ok(not w.goes_after(sim, 0, 0, far), "a whole wave is left to come")


## Mike, Dec 28: harder per player.
func test_every_player_makes_the_waves_harder() -> void:
	var one: RefCounted = _host("moderate").sim.waves
	var lb := _lobby("moderate")
	for i in range(1, 4):
		lb.set_kind(i, "bot", "easy")
	var four: RefCounted = MatchHost.new(catalog(), lb.to_settings(5)).sim.waves
	eq(four.players, 4, "four defenders")
	for n in [2, 5, 10]:
		ok(four.troop_count(n) > 4 * one.troop_count(n), "wave %d has more than four times the troops" % n)
		ok(four.boss_hp(n) > 4 * one.boss_hp(n), "and wave %d's boss more than four times the health" % n)


## Mike, Dec 28: a cluster stood locked up while the rest fought a boss.
## Mike, Dec 28: "I've just been at troop cap the whole time."
func test_a_full_army_draws_bigger_waves() -> void:
	var sim: RefCounted = _host("moderate", 10).sim
	var w: RefCounted = sim.waves
	var h: Dictionary = w.rules["heat"]
	eq([w._next_heat(0, 100), w._next_heat(0, 60), w._next_heat(0, 0)], [int(h["step_pct"]), 0, 0], "only a full army heats it up")
	eq(w._next_heat(int(h["step_pct"]), 0), 0, "a beaten one gets relief")
	eq(w._next_heat(int(h["max_pct"]), 100), int(h["max_pct"]), "there is a limit")
	ok(w.troop_count(6, 100) >= 2 * w.troop_count(6) and w.boss_hp(5, 100) == 2 * w.boss_hp(5), "more troops, tougher bosses")
	_troops(sim, "tank", int(sim.state["troop_cap"]) * int(h["full_pct"]) / 100 + 1)
	while int(sim.state["waves"]["number"]) == 0:
		sim.step()
	eq(int(sim.state["waves"]["heat"]), int(h["step_pct"]), "the army was full when the wave began")
	eq(w.waiting(catalog(), sim.state["waves"]) , w.troop_count(1, int(h["step_pct"])) - int(sim.state["waves"]["queue"][0][1]), "and so it is bigger")


func test_everyone_joins_a_fight_beyond_the_line() -> void:
	var sim: RefCounted = _host().sim
	sim.state["waves"]["next_tick"] = -1
	_troops(sim, "tank", 12)
	for i in 1000:
		sim.step()
	var tile: int = catalog().units_per_tile
	_troops(sim, "tank", 10, sim.waves.seat_id)
	for u in sim.state["units"]:
		if int(u["team"]) == 1:
			u["pos"] = sim.waves.leash_pos + 6 * tile
			u["lat"] = (int(u["id"]) % 5 - 2) * tile
			u["hp"] = 1000000
			u["max_hp"] = 1000000
			u.erase("joining")
	sim.state["units"][0]["pos"] = sim.waves.leash_pos + 3 * tile   # one of us is at it
	for i in 60:
		sim.step()
	eq(sim.state["units"].filter(func(u): return int(u["team"]) == 0 and int(u["pos"]) <= sim.waves.hold_pos).size(), 0, "nobody is left standing at the line")
