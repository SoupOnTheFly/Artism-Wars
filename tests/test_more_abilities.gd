## The abilities that came with the 20 families of Dec 26 (Mike): one test per
## kind, for troops and for heroes.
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


## The first ability of a family's Support, given to seat 0's or 1's "spark".
func _spark_with(sim: RefCounted, seat: int, family: String, more := {}) -> Dictionary:
	var aid: String = sim.catalog.signatures[family][0]
	var r: Dictionary = sim.catalog.units["spark"].duplicate()
	r["abilities"] = [aid]
	r.merge(more, true)
	sim._own_rules[seat] = {"spark": r}
	return sim.catalog.abilities[aid]


## Seat 0's hero of a family with this ability kind, alone at 10 tiles.
func _hero_with(sim: RefCounted, kind: String) -> Dictionary:
	for id in sim.catalog.assaults["heroes"]["roster"]:
		if sim.catalog.assaults["heroes"]["roster"][id]["ability"]["kind"] == kind:
			return _unit(sim, 0, id, 10 * T)
	ok(false, "some hero has %s" % kind)
	return {}


func _casts(sim: RefCounted) -> int:
	return sim.events.filter(func(e): return e["type"] == "cast").size()


func test_every_new_family_plays_its_own_ability() -> void:
	var c := catalog()
	var seen := {}
	for f in ["cats", "chess", "garden", "mushrooms", "cacti", "skeletons", "ninjas", "vikings", "weather", "ocean",
			"candy", "monsters", "circus", "builders", "raccoons", "witches", "racers", "slimes", "cowboys", "birds"]:
		var ab: Dictionary = c.abilities[c.signatures[f][0]]
		var what := str(ab.get("stat", ab["kind"]))
		ok(not seen.has(what), "%s: nobody else has %s" % [f, what])
		seen[what] = true
	var kinds := {}
	for id in c.assaults["heroes"]["roster"]:
		kinds[c.assaults["heroes"]["roster"][id]["ability"]["kind"]] = true
	eq(kinds.size(), c.HERO_SPELL_KEYS.size(), "every kind of hero ability has a hero")


func test_nine_lives() -> void:
	var sim := new_sim()
	var ab := _spark_with(sim, 0, "cats")
	var cat := _unit(sim, 0, "spark", 10 * T, 0, true)
	var a := _unit(sim, 0, "scout", 11 * T, 0, true)
	var b := _unit(sim, 0, "scout", 11 * T, 300, true)
	a["hp"] = 0
	b["hp"] = 0
	sim.step()
	eq(a["hp"], a["max_hp"] * int(ab["hp_pct"]) / 100, "the first gets up again")
	ok(not sim.state["units"].has(b), "one at a time")
	eq(cat["save_ready"], int(ab["cooldown_ticks"]), "then the cat rests")


func test_mark_and_sunder() -> void:
	for fam in ["chess", "slimes"]:
		var sim := new_sim()
		var ab := _spark_with(sim, 0, fam)
		_unit(sim, 0, "spark", 10 * T)
		var foe := _unit(sim, 1, "guard", 14 * T, 0, true)
		sim.step()
		var first: int = foe["max_hp"] - foe["hp"]
		sim.state["units"][0]["ready_tick"] = sim.current_tick()
		sim.step()
		var second: int = foe["max_hp"] - foe["hp"] - first
		if fam == "chess":
			eq(second, first * (100 + int(ab["mark_pct"])) / 100, "marked: hit harder")
		else:
			eq(second, sim.catalog.hit_damage(sim.catalog.units["spark"], foe_armor(sim, foe), maxi(int(sim.catalog.units["guard"]["padding"]) - int(ab["amount"]), 0), 1, false, sim.catalog.matchup_pct("spark", "guard")), "less padding")


func foe_armor(sim: RefCounted, u: Dictionary) -> String:
	return sim.catalog.units[u["unit"]]["armor"]


func test_poison_ticks_past_armor() -> void:
	var sim := new_sim()
	var ab := _spark_with(sim, 0, "mushrooms")
	var w := _unit(sim, 0, "spark", 10 * T)
	var foe := _unit(sim, 1, "guard", 14 * T, 0, true)
	sim.step()
	w["ready_tick"] = 1 << 40
	var hp: int = foe["hp"]
	sim.run_until(20 * 6)
	eq(hp - foe["hp"], int(ab["damage"]) * int(ab["duration_ticks"]) / 20, "every second while it lasts")


func test_snare_fear_and_daze() -> void:
	for fam in ["garden", "monsters", "circus"]:
		var sim := new_sim()
		var ab := _spark_with(sim, 0, fam)
		_unit(sim, 0, "spark", 10 * T)
		sim.state["units"][0]["ready_tick"] = 0
		var foe := _unit(sim, 1, "scout", 14 * T)
		sim.step()
		sim.state["units"][0]["ready_tick"] = 1 << 40
		sim.state["units"][0]["skill_ready"] = 1 << 40
		var at: int = foe["pos"]
		sim.run_until(int(ab["duration_ticks"]))
		if fam == "monsters":
			ok(foe["pos"] > at + T, "runs for its own side")
		else:
			eq(foe["pos"], at, "%s: stays where it is" % fam)
		at = foe["pos"]
		sim.run_until(int(ab["duration_ticks"]) + 20)
		ok(foe["pos"] < at, "%s: then comes on" % fam)


func test_thorns_dodge_might() -> void:
	var plain := {}
	for fam in ["", "cacti", "ninjas", "vikings"]:
		var sim := new_sim()
		if fam != "":
			var ab := _spark_with(sim, 0, fam)
			_unit(sim, 0, "spark", 10 * T - 400, 0, true)
			sim.injected_rolls = [0]
			if fam == "ninjas":
				ok(int(ab["amount"]) > 0, "some chance")
		var mine := _unit(sim, 0, "scout", 10 * T)
		var melee := _unit(sim, 1, "scout", 10 * T + 150)
		var archer: Dictionary = {}
		if fam == "ninjas" or fam == "":
			melee["ready_tick"] = 1 << 40
			archer = _unit(sim, 1, "spark", 14 * T)
		sim.step()
		var got := [mine["max_hp"] - mine["hp"], melee["max_hp"] - melee["hp"]]
		if fam == "":
			plain = {"shot": got[0], "hit": got[1]}
			continue
		match fam:
			"cacti":
				ok(got[1] > plain["hit"], "the attacker is hurt too")
			"ninjas":
				eq(got[0], 0, "the shot misses")
			"vikings":
				ok(got[1] > plain["hit"], "hits harder")


## One attack on a troop of seat 0 with this built-in dodge, by a foe whose
## hex makes it miss `hexed` percent of the time. True when it lands.
func _lands(reach: String, own: int, aura: bool, hexed: int, rolls: Array) -> bool:
	var sim := new_sim()
	if aura:
		_spark_with(sim, 0, "ghosts")
		_unit(sim, 0, "spark", 10 * T - 400, 0, true)
	var r: Dictionary = sim.catalog.units["scout"].duplicate()
	r["dodge_pct"] = own
	sim._own_rules[0] = sim._own_rules.get(0, {}).merged({"scout": r})
	var mine := _unit(sim, 0, "scout", 10 * T, 0, true)
	var foe := _unit(sim, 1, reach, 10 * T + 150)
	if hexed > 0:
		foe["fx"] = {"curse": [hexed, 0, 1000]}
	sim.injected_rolls = rolls
	sim.step()
	return int(mine["hp"]) < int(mine["max_hp"])


func test_ghosts_dodge_and_their_support_adds_to_it() -> void:
	var c := catalog()
	for id in c.units:
		eq(int(c.units[id]["dodge_pct"]) > 0, c.units[id]["id"].begins_with("ghosts_"), "%s: every Ghost dodges, nobody else" % id)
	var aura := int(c.abilities[c.signatures["ghosts"][0]]["amount"])
	for foe in ["scout", "spark"]:
		ok(not _lands(foe, 10, false, 0, [9]), "%s: misses below the built-in chance" % foe)
		ok(_lands(foe, 10, false, 0, [10]), "%s: hits from there on" % foe)
		ok(not _lands(foe, 0, true, 0, [aura - 1]), "%s: other troops get the aura" % foe)
		ok(not _lands(foe, 10, true, 0, [10 + aura - 1]), "%s: the aura adds to a Ghost's own" % foe)
		ok(_lands(foe, 10, true, 0, [10 + aura]), "%s: and no more than that" % foe)


func _paint(sim: RefCounted, bid: String) -> void:
	sim._complete_construction(sim.seat(0), {"building": bid, "price": 0, "to": yard_at(sim, 0, 1)}, sim.current_tick())


func test_an_army_of_only_ghosts_dodges_less() -> void:
	var c := catalog()
	var crowd: Dictionary = c.dodge_crowd
	var free := int(crowd["free"])
	var least := int(crowd["least_pct"])
	eq(c.crowd_dodge(30, free, free), 30, "the first few cost nothing")
	eq(c.crowd_dodge(30, 2 * free, 4 * free), 30, "nor does half an army")
	eq(c.crowd_dodge(30, 3 * free, 3 * free), least, "nothing but Ghosts")
	var some: int = c.crowd_dodge(30, 9 * free, 10 * free)
	ok(some > least and some < 30, "in between: %d" % some)
	eq(c.crowd_dodge(least - 1, 3 * free, 3 * free), least - 1, "never more than before")
	# In a match: a full wall of Ghost paintings, then as many of others too.
	var sim := new_sim()
	var ghost := _unit(sim, 0, "ghosts_dps_1", 10 * T, 0, true)
	var own := int(c.units["ghosts_dps_1"]["dodge_pct"])
	for k in 2 * free:
		_paint(sim, "ghosts_dps")
	sim.step()
	eq(sim.own_dodge(ghost), least, "all of them Ghosts")
	for k in 2 * free:
		_paint(sim, "army_tent")
	sim.step()
	eq(sim.own_dodge(ghost), own, "half of them Ghosts")
	eq(sim.own_dodge(_unit(sim, 1, "ghosts_dps_1", 40 * T, 0, true)), own, "the other side's paintings don't matter")


func test_a_hex_adds_to_dodging() -> void:
	ok(not _lands("scout", 0, false, 25, [24]), "the hexed miss")
	ok(_lands("scout", 0, false, 25, [25]), "some of the time")
	# 25 hexed and 30 dodged make 55: after the hex, 40 of the other 75.
	ok(not _lands("scout", 30, false, 25, [25, 39]), "the two add up")
	ok(_lands("scout", 30, false, 25, [25, 40]), "and no more than that")
	# Up to 75 together: after a hex of 60, 15 of the other 40 are left.
	ok(not _lands("scout", 30, false, 60, [60, 36]), "up to the cap")
	ok(_lands("scout", 30, false, 60, [60, 37]), "and not past it")


func test_the_witches_hex_makes_enemies_miss() -> void:
	var sim := new_sim()
	var ab := _spark_with(sim, 0, "witches")
	var witch := _unit(sim, 0, "spark", 10 * T)
	witch["skill_ready"] = 0
	var foes: Array = []
	for k in int(ab["max_targets"]) + 1:
		foes.append(_unit(sim, 1, "guard", 13 * T + (k / 4) * 190, (k % 4 - 2) * 190, true))
	sim.step()
	var hexed := foes.filter(func(f): return f.has("fx") and f["fx"].has("curse"))
	eq(hexed.size(), int(ab["max_targets"]), "as many as it can reach at once")
	eq(int(hexed[0]["fx"]["curse"][0]), int(ab["miss_pct"]), "by its strength")
	eq(_casts(sim), 1, "one cast")
	eq(int(witch["skill_ready"]) - sim.current_tick() + 1, int(ab["cooldown_ticks"]), "then it waits")


func test_dread_weakens_enemies() -> void:
	# No family has this one since the Witches' hex, but the rule stays.
	var dealt := []
	for dread in [false, true]:
		var sim := new_sim()
		var r: Dictionary = sim.catalog.units["spark"].duplicate()
		sim._own_rules[0] = {"spark": r}
		if dread:
			sim.catalog.abilities["test_dread"] = {"id": "test_dread", "kind": "aura", "stat": "dread", "radius_units": 8 * T, "amount": 20}
			r["abilities"] = ["test_dread"]
		_unit(sim, 0, "spark", 10 * T - 400, 0, true)
		var mine := _unit(sim, 0, "scout", 10 * T, 0, true)
		_unit(sim, 1, "scout", 10 * T + 150)
		sim.step()
		dealt.append(int(mine["max_hp"]) - int(mine["hp"]))
		sim.catalog.abilities.erase("test_dread")
	ok(dealt[1] < dealt[0], "the enemy hits weaker")


func test_swift_troops_arrive_first() -> void:
	var sim := new_sim()
	_spark_with(sim, 0, "racers")
	_unit(sim, 0, "spark", 10 * T, 500, true)
	var fast := _unit(sim, 0, "scout", 10 * T)
	var slow := _unit(sim, 1, "scout", 60 * T)
	sim.run_until(20)
	ok(fast["pos"] - 10 * T > 60 * T - slow["pos"], "faster than the enemy's")


func test_wreckers_break_towers_faster() -> void:
	var got: Array = []
	for with_aura in [false, true]:
		var sim := new_sim([], 0, true)
		if with_aura:
			_spark_with(sim, 0, "builders")
		var tower: Dictionary = sim.state["structures"].filter(func(s): return s["team"] == 1 and s["kind"] == "outer")[0]
		_unit(sim, 0, "ram", int(tower["pos"]) - 8 * T, int(tower["lat"]))
		_unit(sim, 0, "spark", int(tower["pos"]) - 10 * T, int(tower["lat"]), true)
		sim.step()
		got.append(tower["max_hp"] - tower["hp"])
	ok(got[1] > got[0] and got[0] > 0, "more damage to the tower: %s" % [got])


func test_ward_soaks_and_runs_out() -> void:
	var sim := new_sim()
	var ab := _spark_with(sim, 0, "ocean")
	_unit(sim, 0, "spark", 10 * T - 300)
	var mine := _unit(sim, 0, "scout", 10 * T, 0, true)
	var foe := _unit(sim, 1, "scout", 10 * T + 150, 0, true)
	sim.step()
	eq(mine["fx"]["ward"][0], int(ab["amount"]), "wrapped")
	foe["hp"] = 5000
	foe["ready_tick"] = sim.current_tick()
	sim.step()
	eq(mine["hp"], mine["max_hp"], "no harm done")
	ok(mine["fx"]["ward"][0] < int(ab["amount"]), "but the bubble is thinner")
	sim.run_until(20 * 15)
	ok(mine["hp"] < mine["max_hp"], "and does not last")


func test_rescue_and_farewell_heal() -> void:
	var sim := new_sim()
	var ab := _spark_with(sim, 0, "candy")
	_unit(sim, 0, "spark", 10 * T)
	var a := _unit(sim, 0, "guard", 11 * T, 0, true)
	a["hp"] = 5
	sim.step()
	eq(a["hp"], mini(5 + int(ab["amount"]), a["max_hp"]), "the lollipop")
	sim = new_sim()
	ab = _spark_with(sim, 0, "birds")
	var bird := _unit(sim, 0, "spark", 10 * T, 0, true)
	a = _unit(sim, 0, "guard", 11 * T, 0, true)
	a["hp"] = 5
	bird["hp"] = 0
	sim.step()
	eq(a["hp"], mini(5 + int(ab["amount"]), a["max_hp"]), "the last song")


func test_volley_hits_several() -> void:
	var sim := new_sim()
	var ab := _spark_with(sim, 0, "cowboys")
	_unit(sim, 0, "spark", 10 * T)
	for k in 6:
		_unit(sim, 1, "scout", 14 * T, (k - 3) * 150, true)
	sim.step()
	eq(sim.state["units"].filter(func(u): return u["hp"] < u["max_hp"]).size(), int(ab["max_targets"]), "as many as it says")


func test_raised_troops_come_and_go() -> void:
	var sim := new_sim()
	var ab := _spark_with(sim, 0, "skeletons")
	_unit(sim, 0, "spark", 10 * T, 0, true)
	var hero := _unit(sim, 1, "hall_monitor", 40 * T, 0, true)
	var foe := _unit(sim, 1, "scout", 12 * T, 0, true)
	foe["hp"] = 0
	sim.step()
	var called: Array = sim.state["units"].filter(func(u): return u.has("ends"))
	eq(called.size(), 1, "one rises")
	eq([called[0]["team"], called[0]["unit"]], [0, sim.catalog.line_of("sketch_studio")[0] if ab["role"] == "dps" else sim.catalog.line_of("signal_booth")[0]], "of the caller's own family and side")
	var xp: int = hero["xp"]
	sim.run_until(int(ab["life_ticks"]) + 5)
	eq(sim.state["units"].filter(func(u): return u.has("ends")).size(), 0, "and is gone again")
	eq(hero["xp"], xp, "worth nothing to the enemy")


func test_bounty_pays() -> void:
	var sim := new_sim()
	var ab := _spark_with(sim, 0, "raccoons")
	_unit(sim, 0, "spark", 10 * T, 0, true)
	var near := _unit(sim, 1, "scout", 12 * T, 0, true)
	var far := _unit(sim, 1, "scout", 40 * T, 0, true)
	var before: int = sim.seat(0)["coins"]
	near["hp"] = 0
	far["hp"] = 0
	sim.step()
	eq(sim.seat(0)["coins"] - before, int(ab["coins"]), "only the one that fell nearby")


func test_taunt_draws_fire() -> void:
	var sim := new_sim()
	var hero := _hero_with(sim, "taunt")
	var mine := _unit(sim, 0, "scout", 11 * T, 0, true)
	for k in 3:
		_unit(sim, 1, "spark", 15 * T, k * 150, k > 0)
	sim.step()
	ok(sim._has_fx(hero, "guard", sim.current_tick()), "ready for it")
	var hp: int = mine["hp"]
	var own: int = hero["hp"]
	for u in sim.state["units"]:
		if u["team"] == 1:
			u["ready_tick"] = sim.current_tick()
	sim.step()
	eq(mine["hp"], hp, "nobody shoots the nearer troop")
	ok(hero["hp"] < own, "but the hero")


func test_heroes_shield_and_guard() -> void:
	for kind in ["barrier", "guard"]:
		var sim := new_sim()
		_hero_with(sim, kind)
		var mates: Array = range(3).map(func(k): return _unit(sim, 0, "scout", 10 * T + 200, 150 * (k + 1), true))
		_unit(sim, 1, "scout", 15 * T, 0, true)
		sim.step()
		var fx := "ward" if kind == "barrier" else "guard"
		ok(mates.all(func(u): return sim._has_fx(u, fx, sim.current_tick())), "%s covers the friends around" % kind)


func test_execute_finishes_the_hurt() -> void:
	var sim := new_sim()
	var hero := _hero_with(sim, "execute")
	var well := _unit(sim, 1, "captain", 12 * T, 0, true)
	sim.step()
	eq(_casts(sim), 0, "nobody hurt enough")
	well["hp"] = 20
	hero["ready_tick"] = sim.current_tick()
	var mana: int = hero["mana"]
	sim.step()
	ok(not sim.state["units"].has(well), "finished off")
	var ab: Dictionary = sim._ability(hero)
	eq(hero["mana"], mana - int(ab["mana"]) + int(ab["refund"]), "and some mana comes back")


func test_summon_calls_the_family() -> void:
	var sim := new_sim()
	var hero := _hero_with(sim, "summon")
	_unit(sim, 1, "scout", 15 * T, 0, true)
	sim.step()
	var called: Array = sim.state["units"].filter(func(u): return u.has("ends"))
	eq(called.size(), int(sim._ability(hero)["count"][0]), "helpers arrive")
	var fam: String = sim.catalog.assaults["heroes"]["roster"][hero["unit"]]["family"]
	ok(called.all(func(u): return sim.catalog.line_of(sim.catalog.painting_of(fam, "tank")).has(u["unit"])), "its own family's")


func test_smash_likes_towers() -> void:
	var sim := new_sim([], 0, true)
	var hero := _hero_with(sim, "smash")
	var tower: Dictionary = sim.state["structures"].filter(func(s): return s["team"] == 1 and s["kind"] == "outer")[0]
	hero["pos"] = int(tower["pos"]) - 3 * T
	hero["lat"] = int(tower["lat"])
	sim.step()
	eq(_casts(sim), 1, "cast")
	ok(tower["max_hp"] - tower["hp"] > int(sim._ability(hero)["damage"][0]), "a big hole in the tower")


func test_crowd_spells() -> void:
	var fx := {"plague": "poison", "fear": "fear", "snare": "snare", "mark": "mark", "weaken": "weak"}
	for kind in ["plague", "fear", "snare", "mark", "weaken", "line", "siphon", "volley"]:
		var sim := new_sim()
		var hero := _hero_with(sim, kind)
		hero["hp"] = 100
		for k in 4:
			_unit(sim, 1, "guard", 12 * T + k * 160, 0, true)
		sim.step()
		eq(_casts(sim), 1, "%s is cast" % kind)
		var foes: Array = sim.state["units"].filter(func(u): return u["team"] == 1)
		if fx.has(kind):
			ok(foes.filter(func(u): return sim._has_fx(u, fx[kind], sim.current_tick())).size() >= 2, "%s reaches several" % kind)
		else:
			ok(foes.filter(func(u): return u["hp"] < u["max_hp"]).size() >= 2, "%s hurts several" % kind)
		if kind == "siphon":
			ok(hero["hp"] > 100, "and heals the hero")


## Every new effect in one long match: the same twice, and through a snapshot.
func test_new_abilities_replay_the_same() -> void:
	var hashes: Array = []
	for run in 2:
		var seats := two_seats("bot", "bot")
		seats[0]["families"] = ["skeletons", "monsters", "ninjas", "raccoons"]
		seats[1]["families"] = ["ocean", "cacti", "chess", "cats"]
		var host := MatchHost.new(catalog(), MatchHost.make_settings(5, seats, 0, "u"))
		while host.sim.current_tick() < 120 * 20 and not host.sim.is_over():
			host.step()
		hashes.append(host.sim.state_hash())
	eq(hashes[0], hashes[1], "same seed, same hash")
