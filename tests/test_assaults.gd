## Stage 4 assaults: paid reinforcements, workshop damage and the special
## shell, heroes with XP, ranks, mana, abilities, death and rehire
## (GDD 15-17, 24).
extends "res://tests/test_base.gd"

const T := 200


func _unit(sim: RefCounted, team: int, unit_id: String, pos: int, lat := 0) -> Dictionary:
	var u: Dictionary = sim._spawn_unit(team, unit_id, -1, 1, sim.current_tick())
	u["pos"] = pos
	u["lat"] = lat
	return u


func _specialist(sim: RefCounted, seat_id: int, family: String) -> void:
	sim.seat(seat_id)["builders"].append(sim._new_builder(family, family, sim.home_point(seat_id)))


func _alive(sim: RefCounted, u: Dictionary) -> bool:
	return sim.state["units"].any(func(x): return x["id"] == u["id"])


func _reasons(sim: RefCounted) -> Array:
	return sim.events.filter(func(e): return e["type"] == "rejected").map(func(e): return e["reason"])


func test_paid_gate_crasher() -> void:
	var sim := new_sim()
	sim.seat(0)["coins"] = 1000
	_specialist(sim, 0, "windup")
	sim.submit({"seat": 0, "seq": 1, "type": "build", "building": "army_tent", "at": yard_at(sim, 0, 13)})
	sim.submit({"seat": 0, "seq": 2, "type": "order_direct", "builder": "windup"})
	sim.submit({"seat": 0, "seq": 3, "type": "order_direct", "builder": "windup"})
	sim.step()
	eq(_reasons(sim), ["builder_busy"], "a second order cannot charge twice")
	eq(sim.seat(0)["coins"], 1000 - 80 - 180, "Gate Crasher charged 180 once")
	eq(sim.reserved_slots(0), 1, "one combat slot reserved at acceptance")
	var crashers := func(): return sim.state["units"].filter(func(u): return u["unit"] == "gate_crasher")
	sim.run_until(9 * 20)
	eq(crashers.call().size(), 0, "not before 9 s")
	sim.step()
	eq(crashers.call().size(), 1, "exactly one Gate Crasher after 9 s")
	eq(sim.reserved_slots(0), 0, "the reservation became a live unit")
	var gc: Dictionary = crashers.call()[0]
	gc["hp"] = 0
	sim.run_until(sim.current_tick() + 400)
	eq(crashers.call().size(), 0, "no automatic replacement")


func test_direct_limit_and_cancel() -> void:
	var sim := new_sim()
	sim.seat(0)["coins"] = 2000
	_specialist(sim, 0, "army")
	_specialist(sim, 0, "anime")
	_specialist(sim, 0, "windup")
	sim.submit({"seat": 0, "seq": 1, "type": "order_direct", "builder": "army"})
	sim.submit({"seat": 0, "seq": 2, "type": "order_direct", "builder": "anime"})
	sim.submit({"seat": 0, "seq": 3, "type": "order_direct", "builder": "windup"})
	sim.step()
	eq(_reasons(sim), ["direct_limit"], "two direct units alive or reserved per seat")
	var coins := int(sim.seat(0)["coins"])
	sim.submit({"seat": 0, "seq": 4, "type": "cancel_job", "builder": "anime"})
	sim.step()
	eq(int(sim.seat(0)["coins"]), coins + 120, "cancel follows the normal 3/4 refund (160)")
	eq(sim.direct_units_of_seat(0), 1, "and releases the reservation")


func test_paid_unit_at_full_capacity() -> void:
	var sim := new_sim()
	sim.state["troop_cap"] = 48   # a small cap keeps the scene short
	sim.seat(0)["coins"] = 1000
	_specialist(sim, 0, "army")
	for i in 47:
		_unit(sim, 0, "scout", -10 * T - i * 200, 0)["ready_tick"] = 1 << 40
	sim.submit({"seat": 0, "seq": 1, "type": "order_direct", "builder": "army"})
	sim.submit({"seat": 0, "seq": 2, "type": "build", "building": "army_tent", "at": yard_at(sim, 0, 13)})
	sim.step()
	eq(sim.used_slots(0), 48, "47 live plus one reservation fill the cap")
	sim.run_until(161)
	var p: Dictionary = sim.state["producers"][0]
	ok(p["waiting"], "the workshop holds its ready Scout")
	sim.run_until(10 * 20 + 1)
	eq(sim.state["units"].filter(func(u): return u["unit"] == "mortar_wagon").size(), 1, "the paid unit uses its reserved slot")
	eq(sim.live_units_of_seat(0), 48, "nothing duplicated")
	ok(p["waiting"], "the waiting output is neither launched nor discarded")


func test_gate_crasher_hits_a_tower_for_240() -> void:
	var sim := new_sim([], 0, true)
	var outer: Array = sim.state["structures"].filter(func(st): return st["team"] == 1 and st["kind"] == "outer")
	var lat := (4 * T - 70) * signi(int(outer[0]["lat"]))
	var gc := _unit(sim, 0, "gate_crasher", int(outer[0]["pos"]), lat)
	gc["hp"] = 1 << 30
	sim.step()
	eq(outer[0]["hp"], 1500 - 237, "30 x 8 less 3 tower padding")


func test_workshop_hp_by_tier() -> void:
	var sim := new_sim()
	sim.seat(0)["coins"] = 1000
	sim.submit({"seat": 0, "seq": 1, "type": "build", "building": "army_tent", "at": yard_at(sim, 0, 13)})
	sim.run_until(81)
	var p: Dictionary = sim.state["producers"][0]
	eq(p["hp"], 500, "tier 1 workshop has 500 HP")
	p["hp"] = 450
	sim.submit({"seat": 0, "seq": 2, "type": "upgrade", "producer": p["id"], "to": "guard"})
	sim.run_until(81 + 101)
	eq(p["max_hp"], 700, "tier 2 has 700")
	eq(p["hp"], 650, "upgrading adds the difference")


func _shell_setup(inner_alive: bool) -> RefCounted:
	var sim := new_sim([], 0, true)
	sim.state["structures"] = sim.state["structures"].filter(func(st): return st["team"] == 0 or (inner_alive and st["kind"] == "inner"))
	sim.seat(1)["coins"] = 1000
	sim.submit({"seat": 1, "seq": 1, "type": "build", "building": "army_tent", "at": yard_at(sim, 1, 1)})
	sim.run_until(140)
	sim.submit({"seat": 1, "seq": 2, "type": "build", "building": "army_tent", "at": yard_at(sim, 1, 2)})
	sim.run_until(300)
	sim.state["producers"][1]["tier"] = 2
	sim.state["producers"][1]["hp"] = 700
	sim.state["producers"][1]["max_hp"] = 700
	sim.seat(0)["shell"] = true
	return sim


func test_shell_needs_the_inner_tower_down() -> void:
	var sim := _shell_setup(true)
	var w := _unit(sim, 0, "mortar_wagon", int(sim.map["length_units"]) - 9 * T)
	w["hp"] = 1 << 30
	sim.run_until(sim.current_tick() + 100)
	ok(sim.state["producers"].all(func(p): return int(p["hp"]) == int(p["max_hp"])), "no shell while the inner tower stands")
	ok(w.get("shell", false), "the shell is kept")


func test_shell_fires_once_at_the_best_workshop() -> void:
	var sim := _shell_setup(false)
	var w := _unit(sim, 0, "mortar_wagon", int(sim.map["length_units"]) - 9 * T)
	w["hp"] = 1 << 30
	sim.step()
	var shells: Array = sim.events.filter(func(e): return e["type"] == "shell")
	eq(shells.size(), 1, "one shell")
	var hit: Dictionary = sim.state["producers"][1]
	eq(hit["hp"], 700 - 300, "highest tier takes 300")
	sim.run_until(sim.current_tick() + 200)
	eq(hit["hp"], 400, "only one special shell per wagon")
	ok(not w.has("shell"), "spent")


func test_two_shells_destroy_a_basic_workshop() -> void:
	var sim := _shell_setup(false)
	sim.state["producers"][1]["tier"] = 1
	sim.state["producers"][1]["hp"] = 500
	sim.state["producers"][1]["max_hp"] = 500
	sim.run_until(sim.current_tick() + 5)
	var coins := int(sim.seat(1)["coins"])
	var a := _unit(sim, 0, "mortar_wagon", int(sim.map["length_units"]) - 9 * T)
	var b := _unit(sim, 0, "mortar_wagon", int(sim.map["length_units"]) - 9 * T + 150, 200)
	a["hp"] = 1 << 30
	b["hp"] = 1 << 30
	sim.step()
	eq(sim.state["producers"].size(), 1, "two 300 shells destroy a 500 HP workshop")
	eq(int(sim.seat(1)["coins"]), coins, "no refund")


func test_shell_unlocked_by_heavy_tank() -> void:
	var sim := new_sim()
	var p := {"id": 99, "seat": 0, "at": yard_at(sim, 0, 1), "pos": 0, "lat": 0, "building": "motor_pool", "unit": "half_track", "tier": 2, "spent": 0,
		"cycle_start": 0, "due_tick": 1 << 40, "waiting": false, "hp": 700, "max_hp": 700,
		"upgrade": {"to": "heavy_tank", "price": 180, "start_tick": 0, "finish_tick": 0}}
	sim.state["producers"].append(p)
	sim._complete_upgrade(p, 0)
	ok(sim.seat(0)["shell"], "a Heavy Tank unlocks the shell")
	_specialist(sim, 0, "army")
	var w: Dictionary = sim._spawn_unit(0, "mortar_wagon", -1, 0, 0)
	ok(w.get("shell", false), "future Mortar Wagons carry it")


func test_hero_path_prices_and_rules() -> void:
	var sim := new_sim()
	sim.seat(0)["coins"] = 5000
	sim.submit({"seat": 0, "seq": 1, "type": "hire_hero", "hero": "chalk_witch"})
	sim.step()
	eq(_reasons(sim), ["needs_club"], "membership first")
	sim.submit({"seat": 0, "seq": 2, "type": "hero_club"})
	sim.step()
	eq(int(sim.seat(0)["coins"]), 5000 - 240, "Hero Club 240")
	sim.run_until(1 + 12 * 20 + 1)
	ok(sim.seat(0)["hero_club"], "membership after 12 s")
	sim.submit({"seat": 0, "seq": 3, "type": "hire_hero", "hero": "parade_marshal"})
	sim.step()
	eq(_reasons(sim), ["needs_pin"], "elites need the Pin")
	sim.submit({"seat": 0, "seq": 4, "type": "hire_hero", "hero": "hall_monitor"})
	var t0: int = sim.current_tick()
	sim.step()
	eq(sim.reserved_slots(0), 0, "a hero takes no troop space (Mike)")
	sim.run_until(t0 + 16 * 20 + 1)
	var heroes: Array = sim.state["units"].filter(func(u): return u.has("hero"))
	eq(heroes.size(), 1, "hero launched after 16 s")
	eq(heroes[0]["level"], 1, "level 1")
	eq(heroes[0]["mana"], 100, "100 starting mana")
	eq(sim.used_slots(0), 0, "and none once it fights")
	sim.submit({"seat": 0, "seq": 5, "type": "hire_hero", "hero": "hall_monitor"})
	sim.step()
	eq(_reasons(sim), ["hero_owned"], "each hero only once")
	sim.submit({"seat": 0, "seq": 6, "type": "hire_hero", "hero": "static_kid"})
	sim.step()
	eq(_reasons(sim), [], "but a second hero is fine (Mike)")
	sim.run_until(sim.current_tick() + 16 * 20 + 1)
	sim.submit({"seat": 0, "seq": 7, "type": "hire_hero", "hero": "chalk_witch"})
	sim.step()
	eq(_reasons(sim), [], "and a third")
	sim.run_until(sim.current_tick() + 16 * 20 + 1)
	sim.seat(0)["hero_pin"] = true
	sim.submit({"seat": 0, "seq": 8, "type": "hire_hero", "hero": "gear_queen"})
	sim.step()
	eq(_reasons(sim), ["hero_limit"], "up to three at once")


func test_levels_and_ranks() -> void:
	var sim := new_sim()
	var m := _unit(sim, 0, "parade_marshal", 5 * T)
	m["xp"] = 75
	sim._level_up(m, 0)
	eq(m["level"], 3, "75 XP is level 3")
	eq(sim.hero_rank(m), 2, "rank 2 at level 3")
	m["xp"] = 300
	sim._level_up(m, 0)
	eq(m["level"], 6, "300 XP is level 6")
	eq(sim.hero_rank(m), 3, "rank 3 at level 6")
	eq(m["max_hp"], 3850, "Marshal at level 6 has 3,850 HP")
	eq(sim.unit_stats(m)["hit"], 99, "and 99 base damage")
	eq(m["hp"], 3850, "current HP rises with the maximum")
	m["xp"] = 820
	sim._level_up(m, 0)
	eq(m["level"], 10, "820 XP is level 10 (Mike: heroes go to 10)")


func test_xp_split_among_nearby_heroes() -> void:
	var sim := new_sim()
	var a := _unit(sim, 0, "chalk_witch", 5 * T)
	var b := _unit(sim, 0, "hall_monitor", 6 * T)
	var far := _unit(sim, 0, "static_kid", -30 * T)
	var dead := _unit(sim, 1, "scout", 7 * T)
	sim._award_xp([dead], 0)
	eq([a["xp"], b["xp"], far["xp"]], [3, 3, 0], "6 XP split between the two heroes within 12 tiles")
	var dead_hero := _unit(sim, 1, "gear_queen", 7 * T)
	var c := _unit(sim, 0, "gear_queen", 8 * T)
	sim._award_xp([dead_hero], 0)
	eq([a["xp"], b["xp"], c["xp"]], [23, 23, 20], "60 XP split three ways")


func test_hero_death_and_rehire() -> void:
	var sim := new_sim()
	sim.seat(0)["coins"] = 5000
	sim.seat(0)["hero_club"] = true
	var h := _unit(sim, 0, "chalk_witch", -5 * T)
	h["xp"] = 200
	h["hp"] = 0
	sim.step()
	ok(not _alive(sim, h), "the hero died")
	var coins := int(sim.seat(0)["coins"])
	sim.submit({"seat": 0, "seq": 1, "type": "hire_hero", "hero": "chalk_witch"})
	sim.step()
	eq(_reasons(sim), [], "hired again at once, no wait (Mike)")
	eq(int(sim.seat(0)["coins"]), coins - 420, "at full price")
	sim.run_until(sim.current_tick() + 16 * 20 + 1)
	var again: Array = sim.state["units"].filter(func(u): return u.has("hero"))
	eq(again[0]["level"], 1, "starts at level 1")
	eq(again[0]["xp"], 0, "with no XP")


func test_mana_regenerates_each_second() -> void:
	var sim := new_sim()
	var h := _unit(sim, 0, "static_kid", -5 * T)
	h["mana"] = 50
	sim.run_until(20)
	eq(h["mana"], 50, "no mana before a whole second")
	sim.step()
	eq(h["mana"], 55, "+5 each whole second")
	sim.run_until(20 * 20)
	eq(h["mana"], 100, "capped at 100")


func test_chalk_burst_hits_the_cluster_and_slows() -> void:
	var sim := new_sim()
	var w := _unit(sim, 0, "chalk_witch", 10 * T)
	w["hp"] = 1 << 30
	var foes: Array = []
	for k in 3:
		var f := _unit(sim, 1, "scout", 16 * T, (k - 1) * 150)
		f["ready_tick"] = 1 << 40
		foes.append(f)
	sim.step()
	eq(w["mana"], 60, "Chalk Burst spends 40 mana")
	eq(foes.map(func(f): return f["hp"]), [77, 77, 77], "45 blunt less 2 padding to each of three Scouts")
	ok(sim._fx_pct(foes[0], "slow", sim.current_tick()) == 25, "slowed by 25% from the next tick")


func test_time_out_stuns_then_grants_immunity() -> void:
	var sim := new_sim()
	var m := _unit(sim, 0, "hall_monitor", 10 * T)
	m["hp"] = 1 << 30
	var f := _unit(sim, 1, "ram", 10 * T + 150)
	f["hp"] = 1 << 30
	sim.step()
	eq(m["mana"], 65, "Time Out spends 35 mana")
	ok(sim._has_fx(f, "stun", 1), "stunned from the next tick")
	var ready := int(f["ready_tick"])
	sim.run_until(21)
	eq(int(f["ready_tick"]), ready, "a stunned Ram cannot attack")
	ok(int(f["stun_immune"]) == 1 + 20 + 60, "3 s immunity after the 1 s stun")


func test_short_circuit_drains_and_burns() -> void:
	var sim := new_sim()
	var k := _unit(sim, 0, "static_kid", 10 * T)
	var e := _unit(sim, 1, "chalk_witch", 15 * T)
	e["ready_tick"] = 1 << 40
	e["cast_ready"] = 1 << 40
	sim.step()
	eq(e["mana"], 75, "drains 25 mana")
	eq(e["hp"], 750 - 50, "deals twice the drain as raw damage")
	eq(k["mana"], 70, "Short Circuit costs 30")


func test_rally_and_drum_roll() -> void:
	var sim := new_sim()
	var m := _unit(sim, 0, "parade_marshal", 5 * T)
	m["hp"] = 1 << 30
	var s := _unit(sim, 0, "scout", 10 * T)
	s["hp"] = 1 << 30
	var target := _unit(sim, 1, "scout", 10 * T + 150)
	target["ready_tick"] = 1 << 40
	sim.step()
	eq(target["hp"], 120 - 11, "Rally: 12 x 1.15 rounds down to 13, less 2 padding")
	# Drum Roll needs three other allies in the aura and an enemy within 8.
	for k in 2:
		_unit(sim, 0, "scout", 4 * T, 300 * (k + 1))["ready_tick"] = 1 << 40
	sim.run_until(20)
	ok(sim._fx_pct(s, "haste", sim.current_tick()) == 20, "Drum Roll hastes allies by 20%")
	eq(sim._attack_gap(s, sim.catalog.units["scout"], sim.current_tick()), 17, "a 20-tick gap becomes 17")


func test_blade_storm_and_overdrive() -> void:
	var sim := new_sim()
	var q := _unit(sim, 0, "gear_queen", 10 * T)
	q["hp"] = 400
	for k in 2:
		_unit(sim, 1, "spark", 16 * T, k * 150)["ready_tick"] = 1 << 40
	sim.step()
	eq(q["mana"], 40, "Blade Storm costs 60")
	var hit: Array = sim.state["units"].filter(func(u): return u["unit"] == "spark")
	ok(hit.all(func(u): return int(u["hp"]) <= 0 or not _alive(sim, u)) or hit.is_empty(), "70 x 1.5 slashing kills light Sparks")
	eq(sim._attack_gap(q, sim.catalog.units["gear_queen"], 1), 15, "Overdrive below half health: 16 / 1.1 rounds up to 15")
