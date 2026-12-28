## Mike's playtest rules: melee troops outlast ranged ones at every tier,
## damage types win 35% against their armor, siege barely scratches troops,
## and towers are padded, mend slowly and upgrade in ranks.
extends "res://tests/test_base.gd"

const T := 200   # map units per tile


func _unit(sim: RefCounted, team: int, unit_id: String, pos: int, lat := 0) -> Dictionary:
	var id: int = sim.state["next_id"]
	sim.state["next_id"] = id + 1
	var u := {"id": id, "team": team, "seat": team, "producer": -1, "unit": unit_id, "birth_tier": 1,
		"launch_tick": sim.current_tick(), "pos": pos, "lat": lat, "hp": int(sim.catalog.units[unit_id]["hp"]),
		"max_hp": int(sim.catalog.units[unit_id]["hp"]), "ready_tick": sim.current_tick()}
	sim.state["units"].append(u)
	return u


func _outer(sim: RefCounted, team: int) -> Dictionary:
	return sim.state["structures"].filter(func(st): return int(st["team"]) == team and st["kind"] == "outer")[0]


func _rejections(sim: RefCounted) -> Array:
	return sim.events.filter(func(e): return e["type"] == "rejected").map(func(e): return e["reason"])


func test_melee_tougher_than_ranged_at_every_tier() -> void:
	var cat := catalog()
	for tier in [1, 2, 3]:
		var ranged_hp := 0
		var ranged_pad := 0
		var melee: Array = []
		for id in cat.units:
			var u: Dictionary = cat.units[id]
			if int(u["tier"]) != tier or u["attack"] == "siege" or u["kind"] != "regular":
				continue
			if u["ranged"]:
				ranged_hp = maxi(ranged_hp, int(u["hp"]))
				ranged_pad = maxi(ranged_pad, int(u["padding"]))
			else:
				melee.append(u)
		ok(not melee.is_empty() and ranged_hp > 0, "tier %d has both kinds" % tier)
		for u in melee:
			ok(int(u["hp"]) * 2 >= ranged_hp * 3, "%s HP %d >= 1.5 x %d" % [u["id"], u["hp"], ranged_hp])
			ok(int(u["padding"]) > ranged_pad, "%s padding %d > %d" % [u["id"], u["padding"], ranged_pad])
		ok(ranged_pad >= 1, "ranged troops carry some padding at tier %d" % tier)


func test_damage_types_win_by_35_percent() -> void:
	var cat := catalog()
	var a := {"hit": 20, "attack": "blunt", "bypass": false}
	eq(cat.hit_damage(a, "heavy", 0), 27, "blunt vs heavy: 20 x 1.35")
	eq(cat.hit_damage(a, "medium", 0), 20, "blunt vs medium: no bonus")
	a["attack"] = "slashing"
	eq(cat.hit_damage(a, "light", 0), 27, "slashing vs light")
	a["attack"] = "piercing"
	eq(cat.hit_damage(a, "medium", 3), 24, "piercing vs medium, less 3 padding")


func test_siege_is_weak_on_troops_and_strong_on_towers() -> void:
	var cat := catalog()
	var ram: Dictionary = cat.units["ram"]
	eq(cat.hit_damage(ram, "light", 0), 5, "Ram vs a troop: 11 / 2")
	var pad := int(cat.defenses["fixed_conv"]["outer"]["armor_padding"])
	eq(cat.hit_damage(ram, "tower", pad, int(ram["structure_multiplier"])), 88 - pad, "Ram vs a tower: 11 x 8 less padding")
	var scout: Dictionary = cat.units["scout"]
	ok(cat.hit_damage(ram, "tower", pad, int(ram["structure_multiplier"])) > 10 * cat.hit_damage(scout, "tower", pad), "siege far outdoes a scout on towers")


## Mike (Dec 26): siege lived forever and formed a wall.
func test_siege_can_be_countered() -> void:
	var cat := catalog()
	for id in cat.units:
		if cat.units[id]["attack"] == "siege":
			eq(cat.units[id]["armor"], "siege", "%s wears siege armor" % id)
	for atk in ["slashing", "blunt", "heroic"]:
		eq(cat.hit_damage({"hit": 20, "attack": atk}, "siege", 0), 40, "%s deals double to siege" % atk)
	eq(cat.hit_damage({"hit": 20, "attack": "siege"}, "siege", 0), 30, "siege wrecks siege")
	eq(cat.hit_damage({"hit": 20, "attack": "siege"}, "heavy", 0), 10, "and stays weak against the rest")


func test_siege_walks_on_while_shooting_when_friends_wait() -> void:
	for crowded in [false, true]:
		var sim := new_sim()
		var foe := _unit(sim, 1, "guard", 2000 + 10 * T)
		foe["hp"] = 1 << 30
		foe["ready_tick"] = 1 << 40
		var front := _unit(sim, 0, "page_rider", 2000)
		if crowded:
			# A row that fills the road, and more behind it with no way on.
			for row in 4:
				for lat in range(-15 * T, 15 * T + 1, 140):
					if row > 0 or lat != 0:
						_unit(sim, 0, "page_rider", 2000 - row * 140, lat)
		sim.run_until(100)
		ok(int(foe["hp"]) < 1 << 30, "the siege shoots")
		if crowded:
			ok(int(front["pos"]) > 2000 + T, "and walks on to make room (%d)" % int(front["pos"]))
		else:
			eq(int(front["pos"]), 2000, "alone it holds still")


func test_tower_padding_cuts_troop_hits() -> void:
	var sim := new_sim([], 0, true)
	var outer := _outer(sim, 1)
	sim.state["structures"] = sim.state["structures"].filter(func(st): return st["team"] == 0 or st["id"] == outer["id"])
	var lat := (4 * T - 70) * signi(int(outer["lat"]))
	var scout := _unit(sim, 0, "scout", int(outer["pos"]) - 150, lat)
	scout["hp"] = 1 << 30
	var before := int(outer["hp"])
	sim.step()
	eq(before - int(outer["hp"]), 12 / 2 - 4, "Scout vs tower: 12 x 0.5 less 4 padding")


func test_towers_hit_hard_for_their_tier() -> void:
	# Mike, Dec 24: compared to units of their tier. A family tower whose hits
	# spread counts half of those they may reach.
	var cat := catalog()
	for tier in range(1, 11):
		var printed: int = tier if tier <= 3 else (3 if tier < 6 else 6)
		var dps: Array = []
		for id in cat.units:
			var u: Dictionary = cat.units[id]
			if u["kind"] == "regular" and u["attack"] != "siege" and int(u["tier"]) == printed:
				dps.append(float(u["hit"]) / int(u["gap_ticks"]) * (100 + int(cat.rank_up["hit_pct"]) * (tier - printed)) / 100.0)
		var average: float = dps.reduce(func(a, b): return a + b, 0.0) / dps.size()
		for kind in ["outer", "inner", "guard"]:
			var r: Dictionary = cat.defenses["fixed_conv"][kind]["ranks"][tier - 1]
			ok(float(r["hit"]) / int(r["gap_ticks"]) >= 1.9 * average, "%s tier %d out-damages the average troop about twice" % [kind, tier])
		for id in cat.defenses["ridge"]["tiers"]:
			var r: Dictionary = cat.defenses["ridge"]["tiers"][id]
			if int(r["tier"]) == tier:
				var reached := 1.0
				if r.has("splash"):
					reached += int(r["splash"]["targets"]) * int(r["splash"]["pct"]) / 200.0
				if r.has("chain"):
					for k in int(r["chain"]["jumps"]):
						reached += pow(1.0 - int(r["chain"]["falloff_pct"]) / 100.0, k + 1) / 2.0
				ok(float(r["hit"]) * reached * int(r["shots"]) / int(r["gap_ticks"]) >= 1.8 * average, "%s out-damages the average troop about twice" % id)


func test_towers_mend_slowly_and_faster_when_ranked_up() -> void:
	var sim := new_sim([], 0, true)
	var outer := _outer(sim, 0)
	var m := int(outer["max_hp"])
	outer["hp"] = 100
	sim.run_until(sim.current_tick() + 21)
	eq(outer["hp"], 100 + m * 2 / 1000, "tier 3 mends 0.2% per second")
	outer["rank"] = 10
	outer["hp"] = 100
	sim.run_until(sim.current_tick() + 20)
	eq(outer["hp"], 100 + m * 12 / 1000, "tier 10 mends 1.2% per second")
	outer["hp"] = m - 1
	sim.run_until(sim.current_tick() + 20)
	eq(outer["hp"], m, "never past the maximum")


func test_fixed_towers_upgrade_in_ranks() -> void:
	var seats := [
		{"seat": 0, "team": 0, "kind": "human"}, {"seat": 1, "team": 0, "kind": "human"},
		{"seat": 4, "team": 1, "kind": "human"}, {"seat": 5, "team": 1, "kind": "human"},
	]
	var sim := new_sim(seats, 0, true)
	var outer := _outer(sim, 0)
	var ranks: Array = sim.catalog.defenses["fixed_conv"]["outer"]["ranks"]
	eq(ranks.size(), 10, "ten tiers")
	outer["rank"] = 1
	outer["max_hp"] = int(ranks[0]["hp_per_n"]) * 2
	var r2: Dictionary = ranks[1]
	sim.seat(1)["coins"] = 1000
	sim.seat(4)["coins"] = 1000
	sim.submit({"seat": 4, "seq": 1, "type": "upgrade_fixed", "structure": outer["id"]})
	sim.submit({"seat": 1, "seq": 1, "type": "upgrade_fixed", "structure": outer["id"]})
	sim.step()
	eq(_rejections(sim), ["not_owner"], "the enemy cannot upgrade it")
	eq(sim.seat(1)["coins"], 1000 - int(r2["cost"]), "a teammate pays")
	eq(int(outer["rank"]), 1, "keeps rank 1 while working")
	outer["hp"] = 500
	var old_max := int(outer["max_hp"])
	sim.run_until(1 + int(r2["work_ticks"]) + 1)
	eq(int(outer["rank"]), 2, "rank 2 when done")
	eq(int(outer["max_hp"]), int(r2["hp_per_n"]) * 2, "rank 2 HP x N")
	ok(int(outer["hp"]) >= 500 + int(outer["max_hp"]) - old_max, "adds the gain in maximum HP")
	eq(sim.structure_stats(outer)["hit"], r2["hit"], "fires rank 2 bolts")
	sim.submit({"seat": 1, "seq": 2, "type": "upgrade_fixed", "structure": outer["id"]})
	sim.step()
	sim.submit({"seat": 1, "seq": 3, "type": "cancel_tower_upgrade", "structure": outer["id"]})
	sim.step()
	ok(outer["upgrade"].is_empty(), "the payer can cancel")
	sim.seat(0)["coins"] = 1000
	sim.submit({"seat": 0, "seq": 1, "type": "upgrade_fixed", "structure": outer["id"]})
	sim.step()
	sim.submit({"seat": 1, "seq": 4, "type": "cancel_tower_upgrade", "structure": outer["id"]})
	sim.step()
	ok(_rejections(sim).has("not_owner"), "only the payer can cancel")
	sim.seat(0)["coins"] = 0
	sim.run_until(sim.current_tick() + int(ranks[2]["work_ticks"]) + 1)
	eq(int(outer["rank"]), 3, "rank 3")
	sim.seat(0)["coins"] = 1000
	outer["rank"] = 10
	sim.submit({"seat": 0, "seq": 2, "type": "upgrade_fixed", "structure": outer["id"]})
	sim.step()
	ok(_rejections(sim).has("top_rank"), "no rank past the top")
