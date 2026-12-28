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
	for n in range(2, 11):
		ok(w.troop_count(n) > w.troop_count(n - 1), "wave %d is bigger" % n)
		ok(w.tier_of(n) >= w.tier_of(n - 1), "wave %d is no weaker" % n)
		ok(w.family_of(n) != w.family_of(n - 1), "wave %d is another family" % n)
	ok(not w.families.any(func(f): return catalog().progression["player_made"].has(f)), "no player-made families")
	var endless: RefCounted = _host("moderate", 0).sim.waves
	ok(not range(1, 200).any(func(n): return endless.is_last(n)), "endless never ends")
	ok(endless.roster(catalog(), 100).size() > 0, "wave 100 has creatures")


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
	sim.waves._bring(sim, 5, [id, 0], sim.current_tick())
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
