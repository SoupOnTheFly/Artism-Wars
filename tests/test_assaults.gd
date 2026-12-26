## Stage 4 assaults: workshop damage, heroes with XP, ranks, mana,
## abilities, death and rehire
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


func _alive(sim: RefCounted, u: Dictionary) -> bool:
	return sim.state["units"].any(func(x): return x["id"] == u["id"])


func _reasons(sim: RefCounted) -> Array:
	return sim.events.filter(func(e): return e["type"] == "rejected").map(func(e): return e["reason"])


## Mike (Dec 26): the Artist never paints a single siege troop. Every troop
## comes out of a painting, and only heroes are summoned.
func test_no_paid_troops() -> void:
	var sim := new_sim()
	var c: RefCounted = sim.catalog
	sim.seat(0)["coins"] = 5000
	_painted(sim, 0, c.painting_of("windup", "siege"), 1)["due_tick"] = 1 << 40
	sim.submit({"seat": 0, "seq": 1, "type": "order_direct", "family": "windup"})
	sim.submit({"seat": 0, "seq": 2, "type": "order_direct", "family": "windup", "queue": true})
	sim.step()
	eq(_reasons(sim), ["unknown_command", "unknown_command"], "the order is gone, on the list too")
	eq(int(sim.seat(0)["coins"]), 5000, "and nothing is charged")
	var painted := {}
	for bid in c.buildings:
		for uid in c.buildings[bid]["tier_of"]:
			painted[uid] = true
	eq(c.units.keys().filter(func(u): return not painted.has(u) and str(c.units[u]["kind"]) != "hero"), [], "every troop has a painting")


func test_siege_hits_a_tower_for_its_multiple() -> void:
	var sim := new_sim([], 0, true)
	var outer: Array = sim.state["structures"].filter(func(st): return st["team"] == 1 and st["kind"] == "outer")
	var lat := (4 * T - 70) * signi(int(outer[0]["lat"]))
	var gc := _unit(sim, 0, "ram", int(outer[0]["pos"]), lat)
	gc["hp"] = 1 << 30
	sim.step()
	eq(outer[0]["hp"], 2100 - 84, "11 x 8 less 4 tower padding")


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
	eq(sim.live_units_of_seat(0), 0, "a hero takes no troop space (Mike)")
	eq(_hire(sim, 6, "static_kid"), ["hero_busy"], "one at a time")
	sim.run_until(t0 + 16 * 20 + 1)
	var heroes: Array = sim.state["units"].filter(func(u): return u.has("hero"))
	eq(heroes.size(), 1, "out after 16 s")
	eq([heroes[0]["level"], heroes[0]["mana"]], [1, 100], "level 1 with 100 mana")
	eq(sim.live_units_of_seat(0), 0, "no troop space once it fights")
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


func test_xp_comes_from_the_whole_map() -> void:
	var sim := new_sim()
	var a := _unit(sim, 0, "chalk_witch", 5 * T)
	var b := _unit(sim, 0, "hall_monitor", 6 * T)
	var far := _unit(sim, 0, "static_kid", -30 * T)
	var dead := _unit(sim, 1, "scout", 7 * T)
	sim._award_xp([dead], 0)
	eq([a["xp"], b["xp"], far["xp"]], [2, 2, 2], "6 XP split between all three, near or far (Mike)")
	var dead_hero := _unit(sim, 1, "gear_queen", 7 * T)
	var c := _unit(sim, 0, "gear_queen", 8 * T)
	sim._award_xp([dead_hero], 0)
	eq([a["xp"], b["xp"], far["xp"], c["xp"]], [17, 17, 17, 15], "60 XP split four ways")
	eq(dead_hero["xp"], 0, "nothing for the fallen one's own team")
	for k in 4:
		_unit(sim, 0, "gear_queen", 9 * T)
	var before := int(c["xp"])
	for k in 4:
		sim._award_xp([dead], 0)
	eq(int(c["xp"]) - before, 3, "with eight heroes even small shares add up")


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
	eq(foes.map(func(f): return f["hp"]), [82, 82, 82], "40 blunt less 2 padding to each of three Scouts")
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
	ok(int(f["stun_immune"]) == 1 + 40 + 60, "3 s immunity after the 2 s stun")


func test_short_circuit_drains_and_burns() -> void:
	var sim := new_sim()
	var k := _unit(sim, 0, "static_kid", 10 * T)
	var e := _unit(sim, 1, "chalk_witch", 15 * T)
	e["ready_tick"] = 1 << 40
	e["cast_ready"] = 1 << 40
	sim.step()
	eq(e["mana"], 65, "drains 35 mana")
	eq(e["hp"], int(e["max_hp"]) - 35 * 8, "deals eight times the drain as raw damage")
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
	eq(target["hp"], 120 - 10, "Rally: 12 x 1.05 rounds down to 12, less 2 padding")
	# Drum Roll needs three other allies in the aura and an enemy within 8.
	for k in 2:
		_unit(sim, 0, "scout", 4 * T, 300 * (k + 1))["ready_tick"] = 1 << 40
	sim.run_until(20)
	ok(sim._fx_pct(s, "haste", sim.current_tick()) == 15, "Drum Roll hastes allies by 15%")
	eq(sim._attack_gap(s, sim.catalog.units["scout"], sim.current_tick()), 18, "a 20-tick gap becomes 18")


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
