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


## A finished painting, as if just built.
func _painted(sim: RefCounted, seat_id: int, bid: String, plot: int) -> Dictionary:
	sim._complete_construction(sim.seat(seat_id), {"building": bid, "price": int(sim.catalog.buildings[bid]["build_cost"]), "to": yard_at(sim, seat_id, plot)}, sim.current_tick())
	return sim.state["producers"].back()


## The family's siege painting opens its paid troop. It launches nothing
## here, so scenes stay as the test sets them.
func _siege(sim: RefCounted, seat_id: int, family: String, plot := 1) -> void:
	_painted(sim, seat_id, sim.catalog.painting_of(family, "siege"), plot)["due_tick"] = 1 << 40


func _alive(sim: RefCounted, u: Dictionary) -> bool:
	return sim.state["units"].any(func(x): return x["id"] == u["id"])


func _reasons(sim: RefCounted) -> Array:
	return sim.events.filter(func(e): return e["type"] == "rejected").map(func(e): return e["reason"])


func test_paid_gate_crasher() -> void:
	var sim := new_sim()
	sim.seat(0)["coins"] = 1000
	_siege(sim, 0, "windup")
	sim.submit({"seat": 0, "seq": 1, "type": "order_direct", "family": "army"})
	sim.submit({"seat": 0, "seq": 2, "type": "order_direct", "family": "windup"})
	sim.submit({"seat": 0, "seq": 3, "type": "order_direct", "family": "windup"})
	sim.step()
	eq(_reasons(sim), ["needs_siege", "builder_busy"], "needs the siege painting, and a second order cannot charge twice")
	eq(sim.seat(0)["coins"], 1000 - 180, "Gate Crasher charged 180 once")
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
	for k in 3:
		_siege(sim, 0, ["army", "anime", "windup"][k], 1 + k)
	_unit(sim, 0, "mortar_wagon", 0)["direct"] = true
	sim.submit({"seat": 0, "seq": 1, "type": "order_direct", "family": "anime"})
	sim.submit({"seat": 0, "seq": 2, "type": "order_direct", "family": "windup"})
	sim.step()
	eq(_reasons(sim), ["direct_limit"], "two direct units alive or reserved per seat")
	var coins := int(sim.seat(0)["coins"])
	sim.submit({"seat": 0, "seq": 4, "type": "cancel_job"})
	sim.step()
	eq(int(sim.seat(0)["coins"]), coins + 120, "cancel follows the normal 3/4 refund (160)")
	eq(sim.direct_units_of_seat(0), 1, "and releases the reservation")


func test_paid_unit_at_full_capacity() -> void:
	var sim := new_sim()
	sim.state["troop_cap"] = 48   # a small cap keeps the scene short
	sim.seat(0)["coins"] = 1000
	_siege(sim, 0, "army")
	for i in 47:
		_unit(sim, 0, "scout", -10 * T - i * 200, 0)["ready_tick"] = 1 << 40
	sim._complete_construction(sim.seat(0), {"building": "army_tent", "price": 80, "to": yard_at(sim, 0, 13)}, 0)
	sim.submit({"seat": 0, "seq": 1, "type": "order_direct", "family": "army"})
	sim.step()
	eq(sim.used_slots(0), 48, "47 live plus one reservation fill the cap")
	sim.run_until(161)
	var p: Dictionary = sim.state["producers"][1]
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
	eq(outer[0]["hp"], 2100 - 236, "30 x 8 less 4 tower padding")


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
	var w: Dictionary = sim._spawn_unit(0, "mortar_wagon", -1, 0, 0)
	ok(w.get("shell", false), "future Mortar Wagons carry it")


func _hire(sim: RefCounted, seq: int, hero: String) -> Array:
	sim.submit({"seat": 0, "seq": seq, "type": "hire_hero", "hero": hero})
	sim.step()
	return _reasons(sim)


## Mike (Dec 23): a Hero Painting opens a melee and a ranged hero of every
## family in the loadout.
func test_hero_painting_summons() -> void:
	var sim := new_sim()
	sim.seat(0)["coins"] = 5000
	eq(_hire(sim, 1, "chalk_witch"), ["needs_hero_painting"], "the painting comes first")
	sim.submit({"seat": 0, "seq": 2, "type": "build", "building": "hero_painting", "at": yard_at(sim, 0, 13)})
	sim.step()
	eq(int(sim.seat(0)["coins"]), 5000, "the painting is free (Mike)")
	sim.run_until(1 + 12 * 20 + 2)
	var p: Dictionary = sim.owned_painting(sim.seat(0), "hero_painting")
	ok(not p.is_empty(), "painted in 12 s")
	eq(_hire(sim, 3, "soup_hero_melee"), ["not_in_loadout"], "only heroes of my own families")
	eq(_hire(sim, 4, "nobody"), ["unknown_hero"], "and only real ones")
	var coins := int(sim.seat(0)["coins"])
	var t0: int = sim.current_tick()
	eq(_hire(sim, 5, "hall_monitor"), [], "a melee hero")
	eq(coins - int(sim.seat(0)["coins"]), int(sim.catalog.assaults["heroes"]["roster"]["hall_monitor"]["cost"]), "paid at once")
	ok(sim.lead_builder(sim.seat(0))["job"].is_empty(), "the Artist stays free")
	eq(sim.reserved_slots(0), 0, "a hero takes no troop space (Mike)")
	eq(_hire(sim, 6, "static_kid"), ["hero_busy"], "one at a time")
	sim.run_until(t0 + 16 * 20 + 1)
	var heroes: Array = sim.state["units"].filter(func(u): return u.has("hero"))
	eq(heroes.size(), 1, "out after 16 s")
	eq([heroes[0]["level"], heroes[0]["mana"]], [1, 100], "level 1 with 100 mana")
	eq(sim.used_slots(0), 0, "no troop space once it fights")
	eq(_hire(sim, 7, "hall_monitor"), ["hero_owned"], "each hero only once")
	for k in 2:
		eq(_hire(sim, 8 + k, ["static_kid", "elder_dragon"][k]), [], "but others may join it (Mike)")
		sim.run_until(sim.current_tick() + 16 * 20 + 1)
	eq(_hire(sim, 10, "gear_queen"), ["hero_limit"], "up to three at once")
	sim.submit({"seat": 0, "seq": 11, "type": "build", "building": "hero_painting", "at": yard_at(sim, 0, 1)})
	sim.step()
	eq(_reasons(sim), ["building_limit"], "one Hero Painting is enough")


func test_every_loadout_family_brings_two_heroes() -> void:
	var c := catalog()
	for f in c.families:
		var ids: Array = c.heroes_of([f])
		eq(ids.map(func(id): return c.assaults["heroes"]["roster"][id]["side"]), ["melee", "ranged"], "%s: one of each" % f)
		ok(int(c.units[ids[0]]["reach_units"]) == T and int(c.units[ids[1]]["reach_units"]) > T, "%s: and they fight that way" % f)
	eq(c.heroes_of(["soup", "army"]), ["soup_hero_melee", "soup_hero_ranged", "hall_monitor", "static_kid"], "in loadout order")


func test_cancelled_summoning_and_lost_painting() -> void:
	var sim := new_sim()
	sim.seat(0)["coins"] = 5000
	var p := _painted(sim, 0, "hero_painting", 13)
	eq(sim.sale_refund(p), 0, "a free painting sells for nothing")
	_hire(sim, 1, "hall_monitor")
	sim.submit({"seat": 0, "seq": 2, "type": "sell", "producer": p["id"]})
	sim.step()
	eq(_reasons(sim), ["upgrade_pending"], "not for sale while it works")
	var coins := int(sim.seat(0)["coins"])
	sim.submit({"seat": 0, "seq": 3, "type": "cancel_upgrade", "producer": p["id"]})
	sim.step()
	eq(int(sim.seat(0)["coins"]) - coins, 150 * 3 / 4, "the usual 3/4 back")
	eq(sim.hero_count(sim.seat(0)), 0, "nobody comes")
	_hire(sim, 4, "hall_monitor")
	sim.run_until(sim.current_tick() + 16 * 20 + 1)
	sim.submit({"seat": 0, "seq": 5, "type": "sell", "producer": p["id"]})
	sim.step()
	eq(_reasons(sim), [], "sold")
	eq(sim.hero_count(sim.seat(0)), 1, "the hero in the field stays")
	eq(_hire(sim, 6, "static_kid"), ["needs_hero_painting"], "but no new one")


## Mike (Dec 26): each tier of the Hero Painting raises the level heroes
## arrive at and the rate at which they learn.
func test_hero_painting_upgrades() -> void:
	var sim := new_sim()
	sim.seat(0)["coins"] = 9000
	sim.state["strongholds"][1]["hp"] = 1 << 40   # the hero won't end the match
	var p := _painted(sim, 0, "hero_painting", 13)
	var rules: Dictionary = sim.catalog.buildings["hero_painting"]
	var veteran := _unit(sim, 0, "chalk_witch", -30 * T)
	eq(sim.hero_xp_pct(sim.seat(0)), 100, "tier 1 learns at the plain rate")
	var up := func(seq: int) -> Array:
		sim.submit({"seat": 0, "seq": seq, "type": "upgrade", "producer": p["id"], "to": ""})
		sim.step()
		return _reasons(sim)
	var coins := int(sim.seat(0)["coins"])
	eq(up.call(1), [], "it upgrades")
	eq(coins - int(sim.seat(0)["coins"]), int(rules["upgrades"][0]["cost"]), "for its price")
	eq(_hire(sim, 2, "hall_monitor"), ["upgrade_pending"], "no summoning meanwhile")
	eq(up.call(3), ["upgrade_pending"], "one upgrade at a time")
	sim.run_until(sim.current_tick() + int(rules["upgrades"][0]["ticks"]) + 1)
	eq(int(p["tier"]), 2, "tier 2")
	eq(veteran["level"], 1, "heroes in the field keep their level")
	eq(_hire(sim, 4, "hall_monitor"), [], "summoning goes on")
	eq(up.call(5), ["hero_busy"], "no upgrade while a hero is on the way")
	sim.run_until(sim.current_tick() + 16 * 20 + 1)
	var h: Dictionary = sim.state["units"].filter(func(u): return u["unit"] == "hall_monitor")[0]
	var start: int = rules["start_level"][1]
	eq([h["level"], h["xp"]], [start, sim.catalog.assaults["heroes"]["level_xp"][start - 1]], "arrives at the painting's level")
	eq([h["hp"], h["max_hp"]], [sim.unit_stats(h)["hp"], sim.unit_stats(h)["hp"]], "at the full health of that level")
	ok(int(h["max_hp"]) > int(sim.catalog.units["hall_monitor"]["hp"]), "which is more than at level 1")
	for k in range(1, rules["upgrades"].size()):
		eq(up.call(10 + k), [], "up to tier %d" % (k + 2))
		sim.run_until(sim.current_tick() + int(rules["upgrades"][k]["ticks"]) + 1)
	eq(up.call(30), ["top_tier"], "and no further")
	eq(sim.hero_start_level(p), rules["start_level"].back(), "the last tier's level")


func test_hero_painting_speeds_up_learning() -> void:
	var sim := new_sim()
	var p := _painted(sim, 0, "hero_painting", 13)
	var a := _unit(sim, 0, "chalk_witch", 5 * T)
	var foe := _unit(sim, 1, "gear_queen", 100 * T)
	var dead := _unit(sim, 1, "scout", 7 * T)
	p["tier"] = 2
	eq(sim.hero_xp_pct(sim.seat(0)), 120, "tier 2: a fifth faster")
	sim._award_xp([dead], 0)
	eq(a["xp"], 7, "6 XP counts as 7.2")
	for k in 4:
		sim._award_xp([dead], 0)
	eq(a["xp"], 36, "and the fractions add up")
	ok(not a.has("xp_part"), "with nothing left over")
	eq(sim.hero_xp_pct(sim.seat(int(foe["seat"]))), 100, "the enemy's heroes gain nothing by it")
	sim.state["producers"].erase(p)
	sim._award_xp([dead], 0)
	eq(a["xp"], 42, "back to the plain rate once the painting is lost")


func test_levels_and_ranks() -> void:
	var sim := new_sim()
	var m := _unit(sim, 0, "parade_marshal", 5 * T)
	m["xp"] = 27
	sim._level_up(m, 0)
	eq(m["level"], 3, "27 XP is level 3")
	eq(sim.hero_rank(m), 2, "rank 2 at level 3")
	m["xp"] = 90
	sim._level_up(m, 0)
	eq(m["level"], 6, "90 XP is level 6")
	eq(sim.hero_rank(m), 3, "rank 3 at level 6")
	var base: Dictionary = sim.catalog.units["parade_marshal"]
	eq(m["max_hp"], int(base["hp"]) * 450 / 100, "+70% HP per level: +350% at level 6")
	eq(sim.unit_stats(m)["hit"], int(base["hit"]) * 300 / 100, "and +200% damage")
	eq(m["hp"], m["max_hp"], "current HP rises with the maximum")
	m["xp"] = 270
	sim._level_up(m, 0)
	eq(m["level"], 10, "270 XP, 45 troops, is level 10 (Mike: the first ten come quickly)")
	m["xp"] = 330
	sim._level_up(m, 0)
	eq(m["level"], 11, "then each takes longer")
	eq(m["max_hp"], int(base["hp"]) * 750 / 100, "and adds less: +20% HP")
	eq(sim.unit_stats(m)["hit"], int(base["hit"]) * 470 / 100, "and +10% damage")
	m["xp"] = 1 << 30
	sim._level_up(m, 0)
	eq(m["level"], 100, "up to level 100 (Mike)")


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
	_painted(sim, 0, "hero_painting", 13)
	var h := _unit(sim, 0, "chalk_witch", -5 * T)
	h["xp"] = 200
	h["hp"] = 0
	sim.step()
	ok(not _alive(sim, h), "the hero died")
	var coins := int(sim.seat(0)["coins"])
	sim.submit({"seat": 0, "seq": 1, "type": "hire_hero", "hero": "chalk_witch"})
	sim.step()
	eq(_reasons(sim), [], "hired again at once, no wait (Mike)")
	eq(int(sim.seat(0)["coins"]), coins - 150, "at full price")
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
	eq(e["hp"], int(e["max_hp"]) - 50, "deals twice the drain as raw damage")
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
	eq(target["hp"], 120 - 11, "Rally: 12 x 1.1 rounds down to 13, less 2 padding")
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
	ok(hit.all(func(u): return int(u["hp"]) <= 0 or not _alive(sim, u)) or hit.is_empty(), "55 x 1.35 slashing kills light Sparks")
	q["hp"] = 1
	q["level"] = 1   # the kills raised it
	eq(sim._attack_gap(q, sim.catalog.units["gear_queen"], 1), 17, "Overdrive below half health: 18 / 1.1 rounds up to 17")
