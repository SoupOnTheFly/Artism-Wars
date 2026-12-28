## The tower players build (Mike, Dec 28): anywhere a painting goes, one kind,
## upgraded along a series for each family of the loadout, each series with an
## attack style of its own.
extends "res://tests/test_base.gd"

const Presentation := preload("res://src/ui/presentation.gd")
const TowerText := preload("res://src/ui/tower_text.gd")

const T := 200


func _unit(sim: RefCounted, team: int, unit_id: String, pos: int, lat := 0) -> Dictionary:
	var u: Dictionary = sim._spawn_unit(team, unit_id, -1, 1, sim.current_tick())
	u["pos"] = pos
	u["lat"] = lat
	u["ready_tick"] = 1 << 40
	u["hp"] = 100000
	u["max_hp"] = 100000
	u.erase("joining")
	return u


## Map point on the open side of the lane, `out` tiles past its edge.
func _open(sim: RefCounted, team: int, d: int, out := 3) -> Array:
	var pos: int = sim.pos_of(team, d * T)
	var at: Vector2i = sim.road_to_map(pos, -int(sim.map["ridge_side"]) * (int(sim.map["lane_half_width_units"]) + out * T))
	return [at.x, at.y]


func _tower(sim: RefCounted, seat_id: int, tower: String, at: Array) -> Dictionary:
	sim._complete_tower(sim.seat(seat_id), {"tower": tower, "at": at, "pad": -1, "price": 120}, sim.current_tick())
	return sim.state["structures"][-1]


func _rejected(sim: RefCounted) -> String:
	for e in sim.events:
		if e["type"] == "rejected":
			return e["reason"]
	return ""


## A fight-free field: a family's tier 10 tower of team 0, and enemies near it.
func _range(family: String, foes := 3) -> Array:
	var sim := new_sim()
	var st := _tower(sim, 0, "tower_%s_10" % family, _open(sim, 0, 40))
	var list: Array = []
	for k in foes:
		list.append(_unit(sim, 1, "guard", int(st["pos"]), (k - 1) * T * 3 / 4))
	return [sim, st, list]


func test_goes_anywhere_a_painting_goes() -> void:
	var sim := new_sim([], 0, true)
	var s: Dictionary = sim.seat(0)
	s["coins"] = 2000
	for x in range(0, int(sim.map["length_units"]), 3 * T):
		for lat in range(-12 * T, 13 * T, 2 * T):
			var p: Vector2i = sim.road_to_map(x, lat)
			eq(sim.field_tower_block_reason(s, p.x, p.y), sim.placement_block_reason(p.x, p.y, 0), "the same ground at %s" % p)
	var at := _open(sim, 0, 40)
	sim.submit({"seat": 0, "seq": 1, "type": "build_tower", "at": at})
	sim.step()
	eq(_rejected(sim), "", "accepted")
	eq(sim.placement_block_reason(at[0], at[1], 0), "too_close", "the site is taken while the worker walks")
	sim.run_until(int(sim.lead_builder(s)["job"]["finish_tick"]) + 1)
	var st: Dictionary = sim.state["structures"][-1]
	eq([st["kind"], st["at"], int(st["pad"]), int(st["level"])], ["ridge", at, -1, 0], "it stands there, on low ground")
	eq(sim.placement_block_reason(at[0], at[1], 0), "near_tower", "and keeps its place")
	ok(not sim.objective_group(0).any(func(o): return o.has("at")), "it never bars the way to the Masterpiece")
	eq(sim.tower_block_reason(s, 0), "", "a player may build more than one")
	for bad in [[at[0]], "here", [0, 0, 0], null]:
		sim.submit({"seat": 1, "seq": 99, "type": "build_tower", "at": bad})
		sim.step()
		ok(_rejected(sim) != "", "nonsense is refused: %s" % str(bad))


## Mike, Dec 28: as many towers as you want, only not in enemy territory.
func test_no_limit_but_only_the_own_half() -> void:
	var sim := new_sim([], 0, true)
	var s: Dictionary = sim.seat(0)
	s["coins"] = 5000
	for i in 8:
		sim.submit({"seat": 0, "seq": i + 1, "type": "build_tower", "at": _open(sim, 0, 40 + 4 * (i / 2), 3 + 4 * (i % 2))})
		sim.step()
		eq(_rejected(sim), "", "tower %d" % (i + 1))
		sim.run_until(int(sim.lead_builder(s)["job"]["finish_tick"]) + 1)
	eq(sim.state["structures"].filter(func(st): return st.has("at") and int(st["seat"]) == 0).size(), 8, "all eight stand")
	var there := _open(sim, 1, 40)
	sim.submit({"seat": 0, "seq": 20, "type": "build_tower", "at": there})
	sim.step()
	ok(_rejected(sim) in ["enemy_half", "enemy_grounds"], "none on the enemy's half")


func test_waits_on_the_list() -> void:
	var seats: Array = range(8).map(func(i): return {"seat": i, "team": i / 4, "kind": "human"})
	var sim := new_sim(seats, 0, true)
	sim.seat(0)["coins"] = 2000
	var a := _open(sim, 0, 40)
	var b := _open(sim, 0, 45)
	sim.submit({"seat": 0, "seq": 1, "type": "build_tower", "at": a, "queue": true})
	sim.submit({"seat": 0, "seq": 2, "type": "build_tower", "at": b, "queue": true})
	sim.submit({"seat": 0, "seq": 3, "type": "build_tower", "at": b, "queue": true})
	sim.step()
	eq(_rejected(sim), "too_close", "not twice on one spot")
	sim.run_until(20 * 90)
	eq(sim.state["structures"].filter(func(st): return st.has("at")).map(func(st): return st["at"]), [a, b], "one after the other")


func test_the_first_upgrade_picks_a_family_of_the_loadout() -> void:
	var sim := new_sim([{"seat": 0, "team": 0, "kind": "human", "families": ["army", "witches", "ocean", "anime"]}, {"seat": 1, "team": 1, "kind": "human"}], 0, true)
	var s: Dictionary = sim.seat(0)
	var st := _tower(sim, 0, "lookout", _open(sim, 0, 40))
	for f in sim.catalog.families:
		eq(sim.tower_upgrade_block_reason(s, st, "tower_%s_2" % f), "" if s["families"].has(f) else "not_in_loadout", f)
	eq(sim.tower_upgrade_block_reason(s, st, "tower_witches_3"), "bad_branch", "no skipping")
	st["tower"] = "tower_cats_2"
	eq(sim.tower_upgrade_block_reason(s, st, "tower_cats_3"), "", "a teammate's series may be paid by anyone")


func test_every_family_has_its_own_tower() -> void:
	var c := catalog()
	var looks := Presentation.load_default()
	var styles := {}
	var names := {}
	for f in c.distinct_families():
		var id := "tower_%s_10" % f
		var rules: Dictionary = c.defenses["ridge"]["tiers"][id]
		var look: Dictionary = looks.structure(id)
		ok(not names.has(look["name"]), "%s has its own name" % f)
		names[look["name"]] = true
		eq(look["sprites"].size(), 3, "%s: three looks" % f)
		for path in look["sprites"]:
			ok(FileAccess.file_exists(path), path)
		ok(not looks.projectile(look["shot"]).is_empty(), "%s: its shot %s exists" % [f, look["shot"]])
		if rules.has("effect"):
			ok(looks.data["tower_effects"].has(rules["effect"]["kind"]), "%s: a color for its effect" % f)
		var style := [rules["attack"], rules["gap_ticks"], rules["shots"], TowerText.style(c, rules)]
		ok(not styles.has(style), "%s attacks like nobody else" % f)
		styles[style] = true
		for key in c.TOWER_KEYS.slice(5):
			if rules.has(key) and rules[key] is Dictionary or rules.get(key, false) is bool and rules.get(key, false):
				ok(style[3] != "", "%s: %s is explained" % [f, key])
	for f in c.families:
		ok(looks.structure("tower_%s_2" % f).has("sprites"), "%s has a picture" % f)


func test_troops_storm_a_tower_beside_the_lane() -> void:
	for troop in ["guard", "spark", "siege"]:
		var sim := new_sim()
		var st := _tower(sim, 0, "lookout", _open(sim, 0, 40, 2))
		st["hp"] = 60
		st["ready_tick"] = 1 << 40
		var id: String = troop
		if troop == "siege":
			id = sim.catalog.buildings[sim.catalog.painting_of("army", "siege")]["root"]
		var u := _unit(sim, 1, id, int(st["pos"]) + 10 * T)
		u["ready_tick"] = 0
		sim.run_until(20 * 60)
		ok(sim.structure(int(st["id"])).is_empty(), "%s brings it down" % troop)
		var home: int = sim.pos_of(0, 0)
		ok(not sim.state["units"].is_empty() and absi(int(sim.state["units"][0]["pos"]) - home) < absi(int(st["pos"]) - home), "%s then walks on" % troop)


func test_out_of_reach_it_is_left_alone() -> void:
	var sim := new_sim()
	var st := _tower(sim, 0, "lookout", _open(sim, 0, 40, 14))
	st["ready_tick"] = 1 << 40
	var u := _unit(sim, 1, "guard", int(st["pos"]) + 10 * T)
	sim.run_until(20 * 30)
	ok(absi(int(u["pos"]) - sim.pos_of(0, 0)) < absi(int(st["pos"]) - sim.pos_of(0, 0)), "melee troops walk past a tower far off the lane")


func test_witches_curse_an_area_and_the_cursed_miss() -> void:
	# Mike, Dec 28: "single target attacks that curse enemies in an area when
	# their attack lands, causing the enemies to have an increased chance to miss".
	var r := _range("witches", 4)
	var sim: RefCounted = r[0]
	var rules: Dictionary = sim.structure_stats(r[1])
	sim.step()
	var hurt: Array = r[2].filter(func(u): return int(u["hp"]) < 100000)
	eq(hurt.size(), 1, "one target takes the damage")
	eq(r[2].filter(func(u): return sim._has_fx(u, "curse", sim.current_tick())).size(), 4, "all around are cursed")
	r[1]["hp"] = 0
	var foe: Dictionary = hurt[0]
	var pct := int(rules["effect"]["amount"])
	var mine := _unit(sim, 0, "guard", int(foe["pos"]), int(foe["lat"]) + 150)
	foe["ready_tick"] = 0
	sim.injected_rolls = [pct - 1]
	sim.step()
	eq(int(mine["hp"]), 100000, "a roll below the chance misses")
	ok(sim.events.any(func(e): return e["type"] == "miss" and e.get("from") == foe["id"]), "and shows as a miss")
	foe["ready_tick"] = 0
	sim.injected_rolls = [pct]
	sim.step()
	ok(int(mine["hp"]) < 100000, "the next roll hits")
	sim.run_until(sim.current_tick() + int(rules["effect"]["ticks"]) + 1)
	ok(not sim._has_fx(foe, "curse", sim.current_tick()), "the curse wears off")


func test_effects_land_with_the_hit() -> void:
	for fam_kind in [["snow", "chill"], ["mushrooms", "poison"], ["chess", "mark"], ["slimes", "sunder"], ["dogs", "weak"], ["circus", "stun"], ["garden", "snare"], ["monsters", "fear"]]:
		var r := _range(fam_kind[0])
		var sim: RefCounted = r[0]
		sim.step()
		var got: Array = r[2].filter(func(u): return sim._has_fx(u, fam_kind[1], sim.current_tick()))
		eq(got.size(), mini(int(sim.structure_stats(r[1])["effect"]["targets"]), 3), "%s: %s" % fam_kind)


func test_nobody_is_held_for_good() -> void:
	for f in ["circus", "garden", "monsters", "windup"]:
		var r := _range(f, 1)
		var sim: RefCounted = r[0]
		var kind: String = sim.structure_stats(r[1])["effect"]["kind"]
		var held := 0
		for t in 20 * 30:
			sim.step()
			held += int(sim._has_fx(r[2][0], kind, sim.current_tick()))
		ok(held > 0 and held < 20 * 15, "%s holds less than half the time (%d ticks of 600)" % [f, held])


func test_splash_chain_and_leech() -> void:
	for f in ["dinos", "weather"]:
		var r := _range(f)
		r[0].step()
		var lost: Array = r[2].map(func(u): return 100000 - int(u["hp"]))
		lost.sort()
		ok(lost[0] > 0 and lost[0] < lost[2], "%s: everyone is hit, one the hardest %s" % [f, lost])
		eq(r[0].events.filter(func(e): return e["type"] == "tower_shot" and e.has("via")).size(), 2, "two of them second-hand")
	var g := _range("ghosts", 1)
	g[1]["hp"] = 100
	g[0].step()
	ok(int(g[1]["hp"]) > 100, "the Haunted Belfry feeds on its hits")


func test_strongest_execute_and_bounty() -> void:
	var v := _range("vikings")
	v[2][2]["hp"] = 100001
	v[0].step()
	ok(int(v[2][2]["hp"]) < 100000 and int(v[2][0]["hp"]) == 100000, "axes fly at the healthiest")
	var full := _range("skeletons", 1)
	full[0].step()
	var low := _range("skeletons", 1)
	low[2][0]["hp"] = 30000
	low[0].step()
	ok(30000 - int(low[2][0]["hp"]) > (100000 - int(full[2][0]["hp"])) * 3 / 2, "the Bone Tower finishes the hurt")
	var c := _range("raccoons", 1)
	c[2][0]["hp"] = 1
	var coins := int(c[0].seat(0)["coins"])
	c[0].step()
	ok(int(c[0].seat(0)["coins"]) >= coins + int(c[0].structure_stats(c[1])["bounty"]), "the Trash Heap finds coins")


func test_help_for_friends() -> void:
	for f in ["orchestra", "candy", "ocean", "soup", "builders"]:
		var r := _range(f, 1)
		var sim: RefCounted = r[0]
		var aid: Dictionary = sim.structure_stats(r[1])["aid"]
		var friend := _unit(sim, 0, "guard", int(r[1]["pos"]) - 2 * T)
		friend["hp"] = 50000
		var other := _tower(sim, 0, "lookout", _open(sim, 0, 44))
		other["ready_tick"] = 1 << 40
		other["hp"] = 100
		sim.step()
		match aid["kind"]:
			"mend":
				eq(int(friend["hp"]), 50000 + int(aid["amount"]), "soup heals")
			"repair":
				ok(int(other["hp"]) >= 100 + int(aid["amount"]), "the crane repairs")
			_:
				ok(sim._has_fx(friend, aid["kind"], sim.current_tick()), "%s: %s" % [f, aid["kind"]])


func test_replays_match() -> void:
	var make := func() -> RefCounted:
		var sim := new_sim([{"seat": 0, "team": 0, "kind": "human", "families": ["witches", "weather", "ocean", "army"]}, {"seat": 1, "team": 1, "kind": "human"}], 0, true)
		sim.seat(0)["coins"] = 5000
		return sim
	var a: RefCounted = make.call()
	a.submit({"seat": 0, "seq": 1, "type": "build_tower", "at": _open(a, 0, 40)})
	for k in 12:
		a.submit({"seat": 1, "seq": k + 1, "type": "move", "builder": "lead", "to": [0, 0]})
	a.run_until(20 * 40)
	var st: Dictionary = a.state["structures"][-1]
	a.submit({"seat": 0, "seq": 2, "type": "upgrade_tower", "structure": st["id"], "to": "tower_witches_2"})
	a.run_until(20 * 90)
	eq(st["tower"], "tower_witches_2", "built and upgraded by commands")
	var b: RefCounted = make.call()
	for entry in a.command_log:
		b.queue_at(entry["tick"], entry["cmd"])
	b.run_until(20 * 90)
	eq(b.state_hash(), a.state_hash(), "same commands, same match")
