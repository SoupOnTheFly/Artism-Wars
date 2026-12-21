## Troop abilities from abilities.json: chain lightning, war cry, auras.
extends "res://tests/test_base.gd"

const T := 200


func _unit(sim: RefCounted, team: int, unit_id: String, pos: int, lat := 0, idle := false) -> Dictionary:
	var u: Dictionary = sim._spawn_unit(team, unit_id, -1, 1, sim.current_tick())
	u["pos"] = pos
	u["lat"] = lat
	u.erase("joining")
	if idle:
		u["ready_tick"] = 1 << 40
	return u


func test_catalog_converts_abilities() -> void:
	var c := catalog()
	ok(c.is_valid(), "catalog valid: %s" % [c.errors])
	var ch: Dictionary = c.abilities["chain_lightning"]
	eq(ch["cooldown_ticks"], 140, "7 s cooldown is 140 ticks")
	eq(ch["jump_units"], 3 * T, "3-tile jumps")
	eq(c.units["ink_mage"]["abilities"], ["chain_lightning"], "Wizard has Chain Lightning")
	eq(c.units["scout"]["abilities"], [], "every unit carries a list")
	for uid in c.units:
		for aid in c.units[uid]["abilities"]:
			ok(c.abilities.has(aid), "%s ability %s exists" % [uid, aid])


func test_chain_lightning_jumps_and_falls_off() -> void:
	var sim := new_sim()
	var w := _unit(sim, 0, "ink_mage", 10 * T)
	var foes: Array = []
	for k in 5:
		foes.append(_unit(sim, 1, "scout", 15 * T + k * 500, 0, true))
	sim.step()
	# Heroic damage ignores armor class; scouts have 2 padding.
	eq(foes[0]["hp"], 120 - 43, "first bolt: 45 - 2")
	eq(foes[1]["hp"], 120 - 36, "second: 38 - 2")
	eq(foes[2]["hp"], 120 - 30, "third: 32 - 2")
	eq(foes[3]["hp"], 120 - 25, "fourth: 27 - 2")
	eq(foes[4]["hp"], 120, "three jumps, so the fifth is spared")
	eq(w["skill_ready"], 140, "cooldown starts")
	var casts: Array = sim.events.filter(func(e): return e["type"] == "cast")
	eq(casts.size(), 1, "one cast event")
	eq(casts[0]["path"].size(), 4, "the path lists every target")


func test_chain_lightning_skips_far_targets() -> void:
	var sim := new_sim()
	_unit(sim, 0, "ink_mage", 10 * T)
	var a := _unit(sim, 1, "scout", 15 * T, 0, true)
	var b := _unit(sim, 1, "scout", 15 * T + 700, 0, true)
	sim.step()
	eq(a["hp"], 77, "the first target is hit")
	eq(b["hp"], 120, "3.5 tiles away is beyond the jump")


func test_war_cry_hastes_nearby_allies() -> void:
	var sim := new_sim()
	var cap := _unit(sim, 0, "captain", 10 * T)
	var near := _unit(sim, 0, "scout", 10 * T, 300, true)
	var far := _unit(sim, 0, "scout", 10 * T - 1200, 0, true)
	_unit(sim, 1, "scout", 15 * T, 0, true)
	sim.step()
	var t: int = sim.current_tick()
	eq(sim._fx_pct(near, "haste", t), 60, "ally within 5 tiles gets 60%")
	eq(sim._fx_pct(cap, "haste", t), 60, "the caster too")
	eq(sim._fx_pct(far, "haste", t), 0, "6 tiles away is out of reach")
	eq(sim._attack_gap(near, sim.catalog.units["scout"], t), 13, "20 ticks / 1.6 rounds up to 13")
	eq(cap["skill_ready"], 240, "12 s cooldown")


func test_war_cry_waits_for_an_enemy() -> void:
	var sim := new_sim()
	var cap := _unit(sim, 0, "captain", 10 * T)
	_unit(sim, 1, "scout", 20 * T, 0, true)
	sim.step()
	eq(sim._fx_pct(cap, "haste", sim.current_tick()), 0, "no enemy within 7 tiles, no cast")


func test_shield_wall_adds_padding() -> void:
	var sim := new_sim()
	_unit(sim, 0, "guard", 10 * T - 250, 0, true)
	var ally := _unit(sim, 0, "scout", 10 * T, 0, true)
	_unit(sim, 1, "scout", 10 * T + 150)
	sim.step()
	eq(ally["hp"], 120 - 8, "12 slashing less 2 padding less 2 from the aura")


func test_strongest_aura_only() -> void:
	var sim := new_sim()
	_unit(sim, 0, "guard", 10 * T - 250, 0, true)
	_unit(sim, 0, "anvil", 10 * T - 250, 300, true)
	var ally := _unit(sim, 0, "scout", 10 * T, 0, true)
	_unit(sim, 1, "scout", 10 * T + 150)
	sim.step()
	eq(ally["hp"], 120 - 5, "Iron Plating 5 wins over Shield Wall 2; they don't add")


func test_pixie_dust_speeds_attacks() -> void:
	var sim := new_sim()
	_unit(sim, 0, "echo", 10 * T - 400, 0, true)
	var ally := _unit(sim, 0, "scout", 10 * T)
	ally["hp"] = 1 << 20
	_unit(sim, 1, "scout", 10 * T + 150, 0, true)
	sim.step()
	eq(ally["ready_tick"], 16, "20 ticks / 1.25 = 16")


func test_pack_hunger_heals_attackers() -> void:
	var sim := new_sim()
	_unit(sim, 0, "whirlwind", 10 * T - 400, 0, true)
	var ally := _unit(sim, 0, "demolisher", 10 * T)
	ally["hp"] = 100
	var foe := _unit(sim, 1, "scout", 10 * T + 150, 0, true)
	sim.step()
	eq(foe["hp"], 120 - 40, "42 blunt less 2 padding")
	eq(ally["hp"], 106, "heals 15% of 40")
	ally["hp"] = int(ally["max_hp"])
	sim.run_until(30)
	eq(ally["hp"], ally["max_hp"], "never heals past max HP")


func test_abilities_are_deterministic() -> void:
	var hashes: Array = []
	for run in 2:
		var sim := new_sim()
		for k in 4:
			_unit(sim, 0, ["ink_mage", "captain", "guard", "whirlwind"][k], 10 * T, (k - 2) * 300)
			_unit(sim, 1, ["echo", "ink_dragon", "anvil", "mirage"][k], 16 * T, (k - 2) * 300)
		sim.run_until(400)
		hashes.append(sim.state_hash())
	eq(hashes[0], hashes[1], "same setup, same hash")


func test_idle_ability_rechecks_later() -> void:
	var sim := new_sim()
	var cap := _unit(sim, 0, "captain", 10 * T)
	_unit(sim, 1, "scout", 20 * T, 0, true)
	sim.step()
	eq(cap["skill_ready"], 10, "no enemy near: looks again after 0.5 s")


func test_primes_keep_their_ability() -> void:
	var cat := catalog()
	for id in cat.units:
		if str(id).ends_with("_prime"):
			var base := str(id).trim_suffix("_prime")
			eq(cat.units[id]["abilities"], cat.units[base]["abilities"], "%s keeps %s's abilities" % [id, base])
