## Troop abilities from abilities.json. Every family has one signature
## ability, carried by its Support (Mike, Dec 23).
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


## Gives a unit abilities of its own for this test.
func _with(sim: RefCounted, seat: int, uid: String, abilities: Array, more := {}) -> void:
	var r: Dictionary = sim.catalog.units[uid].duplicate()
	r["abilities"] = abilities
	r.merge(more, true)
	sim._own_rules[seat] = sim._own_rules.get(seat, {})
	sim._own_rules[seat][uid] = r


func _sum(c: RefCounted, uid: String) -> int:
	return int(c.abilities[c.units[uid]["abilities"][0]].get("amount", c.abilities[c.units[uid]["abilities"][0]].get("slow_pct", 0)))


func test_catalog_converts_abilities() -> void:
	var c := catalog()
	ok(c.is_valid(), "catalog valid: %s" % [c.errors])
	var ch: Dictionary = c.abilities["chain_lightning"]
	eq(ch["cooldown_ticks"], 140, "7 s cooldown is 140 ticks")
	eq(ch["jump_units"], 3 * T, "3-tile jumps")
	eq(c.units["scout"]["abilities"], [], "every unit carries a list")
	for uid in c.units:
		for aid in c.units[uid]["abilities"]:
			ok(c.abilities.has(aid), "%s ability %s exists" % [uid, aid])


func test_every_family_has_one_signature_ability() -> void:
	var c := catalog()
	for f in c.families:
		if c.progression["player_made"].has(f):
			ok(not c.signatures.has(f), "a player-made family has none of its own")
			continue
		var line: Array = c.line_of(c.painting_of(f, "support"))
		eq(line.map(func(uid): return c.units[uid]["abilities"]), c.signatures[f].map(func(a): return [a]), "%s: its Support carries it" % f)
		var kinds := {}
		for a in c.signatures[f]:
			kinds[[c.abilities[a]["kind"], c.abilities[a].get("stat", "")]] = true
		eq(kinds.size(), 1, "%s: the same ability at every tier" % f)


func test_chain_lightning_jumps_and_falls_off() -> void:
	var sim := new_sim()
	_with(sim, 0, "spark", ["chain_lightning"])
	var w := _unit(sim, 0, "spark", 10 * T)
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
	_with(sim, 0, "spark", ["chain_lightning"])
	_unit(sim, 0, "spark", 10 * T)
	var a := _unit(sim, 1, "scout", 15 * T, 0, true)
	var b := _unit(sim, 1, "scout", 15 * T + 700, 0, true)
	sim.step()
	eq(a["hp"], 77, "the first target is hit")
	eq(b["hp"], 120, "3.5 tiles away is beyond the jump")


func test_chain_lightning_waits_for_an_enemy() -> void:
	var sim := new_sim()
	_with(sim, 0, "spark", ["chain_lightning"])
	var w := _unit(sim, 0, "spark", 10 * T)
	_unit(sim, 1, "scout", 20 * T, 0, true)
	sim.step()
	eq(w["skill_ready"], 10, "no enemy near: looks again after 0.5 s")


func test_armor_aura_adds_padding() -> void:
	var sim := new_sim()
	_unit(sim, 0, "rivet", 10 * T - 250, 0, true)
	var ally := _unit(sim, 0, "scout", 10 * T, 0, true)
	_unit(sim, 1, "scout", 10 * T + 150)
	sim.step()
	eq(ally["hp"], 120 - (12 - 2 - _sum(sim.catalog, "rivet")), "12 slashing less 2 padding less the aura")


func test_strongest_aura_only() -> void:
	var sim := new_sim()
	_unit(sim, 0, "rivet", 10 * T - 250, 0, true)
	_unit(sim, 0, "anvil", 10 * T - 250, 300, true)
	var ally := _unit(sim, 0, "scout", 10 * T, 0, true)
	_unit(sim, 1, "scout", 10 * T + 150)
	sim.step()
	ok(_sum(sim.catalog, "anvil") > _sum(sim.catalog, "rivet"), "a higher tier plates better")
	eq(ally["hp"], 120 - (12 - 2 - _sum(sim.catalog, "anvil")), "the stronger plating wins; they don't add")


func test_pixie_dust_speeds_attacks() -> void:
	var sim := new_sim()
	_unit(sim, 0, "echo", 10 * T - 400, 0, true)
	var ally := _unit(sim, 0, "scout", 10 * T)
	ally["hp"] = 1 << 20
	_unit(sim, 1, "scout", 10 * T + 150, 0, true)
	sim.step()
	eq(ally["ready_tick"], ceili(20.0 * 100 / (100 + _sum(sim.catalog, "echo"))), "a 20-tick gap, shortened by the aura")


func test_lifesteal_heals_attackers() -> void:
	var sim := new_sim()
	_with(sim, 0, "spark", ["custom_lifesteal_3"])
	_unit(sim, 0, "spark", 10 * T - 400, 0, true)
	var ally := _unit(sim, 0, "scout", 10 * T)
	ally["hp"] = 100
	var foe := _unit(sim, 1, "guard", 10 * T + 150, 0, true)
	_with(sim, 0, "scout", [], {"hit": 46, "attack": "blunt"})
	sim.step()
	var dealt := int(foe["max_hp"]) - int(foe["hp"])
	ok(dealt > 40, "a heavy blow")
	eq(ally["hp"], mini(120, 100 + dealt * int(sim.catalog.abilities["custom_lifesteal_3"]["amount"]) / 100), "heals a share of it")
	ally["hp"] = int(ally["max_hp"])
	sim.run_until(30)
	eq(ally["hp"], ally["max_hp"], "never heals past max HP")


## A Support shoots from behind the melee troops, so its aura has to reach
## further than its shots (Mike, Dec 26, about healing; the others follow).
func test_auras_reach_past_the_shots() -> void:
	var c := catalog()
	var seen := 0
	for id in c.buildings:
		if str(c.buildings[id].get("role", "")) != "support":
			continue
		for uid in c.line_of(id):
			for aid in c.units[uid]["abilities"]:
				var ab: Dictionary = c.abilities[aid]
				if str(ab["kind"]) == "aura":
					seen += 1
					ok(int(ab["radius_units"]) > int(c.units[uid]["reach_units"]), "%s: its aura reaches further than it shoots" % uid)
	ok(seen >= 24, "the Supports with an aura were checked: %d" % seen)
	var sim := new_sim()
	_unit(sim, 0, "army_support_1", 10 * T, 0, true)
	var front := _unit(sim, 0, "scout", 10 * T + int(c.units["army_support_1"]["reach_units"]) + T, 0, true)
	front["hp"] = 50
	sim.run_until(25)
	ok(int(front["hp"]) > 50, "a melee troop past its shooting range is healed")


func test_abilities_are_deterministic() -> void:
	var hashes: Array = []
	for run in 2:
		var sim := new_sim()
		for k in 4:
			_unit(sim, 0, ["snow_support_3", "army_support_3", "dogs_support_3", "whirlwind"][k], 10 * T, (k - 2) * 300)
			_unit(sim, 1, ["echo", "ghosts_support_3", "anvil", "balloons_tank_3"][k], 16 * T, (k - 2) * 300)
		sim.run_until(400)
		hashes.append(sim.state_hash())
	eq(hashes[0], hashes[1], "same setup, same hash")
