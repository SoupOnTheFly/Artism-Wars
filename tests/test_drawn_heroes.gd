## Heroes of the player-made family (Mike, Dec 23): stat points, a picked
## spell, and a drawing and a name of their own.
extends "res://tests/test_base.gd"

const MELEE := "custom_hero_melee"
const RANGED := "custom_hero_ranged"
const Drawing := preload("res://src/art/drawing.gd")
const Library := preload("res://src/art/drawing_library.gd")
const NetSession := preload("res://src/net/net_session.gd")


func _spread(id: String, change := {}) -> Dictionary:
	return catalog().base_points(id).merged(change, true)


## Two seats that brought the player-made family, the first with these points.
func _sim(points := {}) -> RefCounted:
	var seats := two_seats()
	for s in seats:
		s["families"] = ["custom"]
	seats[0]["points"] = points
	return new_sim(seats)


func _put(sim: RefCounted, seat: int, id: String, pos: int) -> Dictionary:
	var u: Dictionary = sim._spawn_unit(seat, id, -1, 1, sim.current_tick())
	u["pos"] = pos
	u["lat"] = 0
	u.erase("joining")
	return u


func test_heroes_are_lines_of_the_family() -> void:
	var c := catalog()
	var lines: Array = c.drawn_lines(["custom"]).filter(func(l): return l.has("hero"))
	eq(lines.map(func(l): return [l["hero"], l["units"]]), [["melee", [MELEE]], ["ranged", [RANGED]]], "one melee, one ranged")
	for id in [MELEE, RANGED]:
		eq(c.pointed(id, id, c.base_points(id))["hp"], c.units[id]["hp"], "the base spread is the printed hero")
		eq(c.pointed_ability(id, c.base_points(id)), c.assaults["heroes"]["roster"][id]["ability"], "with its default spell")


func test_every_hero_spell_grows() -> void:
	var c := catalog()
	var p = load("res://src/ui/presentation.gd").load_default()
	for id in [MELEE, RANGED]:
		ok(c.spells[id]["choices"].size() >= 6, "spells to pick from")
		ok(not c.spells[id]["choices"].keys().any(func(s): return c.signatures.has(s)), "no troop abilities among them")
		for spell in c.spells[id]["choices"]:
			ok(p.hero_spell(spell)["hint"] != "", "%s has a name and hint" % spell)
			var ab: Dictionary = c.pointed_ability(id, _spread(id, {"spell": spell}))
			for key in c.HERO_SPELL_KEYS[ab["kind"]]:
				eq(ab[key].size(), 3, "%s: a number for each rank" % spell)
				ok(ab[key][0] < ab[key][1] and ab[key][1] < ab[key][2], "%s grows with the hero" % spell)
			var key: String = c.HERO_SPELL_KEYS[ab["kind"]][-1]
			var last := 0
			for n in int(c.points["max"]) + 1:
				var v := int(c.pointed_ability(id, _spread(id, {"spell": spell, "spell_power": n}))[key][-1])
				ok(v > last, "%s: point %d of spell power counts" % [spell, n])
				last = v


func test_hero_points_are_cleaned() -> void:
	var c := catalog()
	var mine := {MELEE: _spread(MELEE, {"spell": "war_cry"})}
	eq(c.clean_points(mine), mine, "a spell alone is a change")
	eq(c.clean_points({MELEE: _spread(MELEE, {"spell": "nuke"})}), {}, "an unknown spell is the default")
	eq(c.clean_points({MELEE: _spread(MELEE, {"health": 5})}), {}, "too many points: none count")
	eq(c.clean_points({"hall_monitor": {"health": 5}}), {}, "other families' heroes can't be changed")


func test_my_hero_is_mine_alone() -> void:
	var points := {MELEE: _spread(MELEE, {"health": 5, "damage": 1, "spell": "war_cry"})}
	var sim := _sim(points)
	var mine := _put(sim, 0, MELEE, 4000)
	var theirs := _put(sim, 1, MELEE, 9000)
	ok(int(mine["max_hp"]) > int(theirs["max_hp"]), "more health")
	eq([sim._ability(mine)["spell"], sim._ability(theirs)["spell"]], ["war_cry", "knockout"], "its own spell")
	eq(sim.hero_rules(0, MELEE)["cost"], sim.hero_rules(1, MELEE)["cost"], "at the same price")
	for u in [mine, theirs]:
		u["level"] = 4
	ok(int(sim.unit_stats(mine)["hp"]) > int(sim.unit_stats(theirs)["hp"]) and int(sim.unit_stats(mine)["hit"]) < int(sim.unit_stats(theirs)["hit"]), "also at higher levels")


## My hero with a spell among hurt friends, two enemy heroes and two tanks.
func _cast(id: String, spell: String) -> Array:
	var sim := _sim({id: _spread(id, {"health": 2, "spell_power": 4, "spell": spell})})
	var u := {"hero": _put(sim, 0, id, 4000), "friends": [], "foes": []}
	for k in 4:
		var f := _put(sim, 0, "custom_tank_3", 3700 - 200 * k)
		f["hp"] = 150
		u["friends"].append(f)
	for k in 4:
		var e := _put(sim, 1, [MELEE, RANGED, "custom_tank_3", "custom_tank_3"][k], 4250 + 200 * k)
		e["mana"] = 20 if k < 2 else 0
		if spell == "finishing_touch" and k == 0:
			e["hp"] = int(e["max_hp"]) * 2 / 5   # it waits for someone hurt
		u["foes"].append(e)
	var casts: Array = []
	for k in 5:
		sim.step()
		casts.append_array(sim.events.filter(func(e): return e["type"] == "cast" and e["from"] == u["hero"]["id"]))
	return [sim, u, casts]


func test_hero_spells_work_in_battle() -> void:
	for id in [MELEE, RANGED]:
		for spell in catalog().spells[id]["choices"]:
			var got := _cast(id, spell)
			var sim: RefCounted = got[0]
			var u: Dictionary = got[1]
			eq(got[2].map(func(e): return e["spell"]), [spell], "%s casts %s once" % [id, spell])
			var t: int = sim.current_tick()
			match spell:
				"knockout":
					ok(u["foes"].filter(func(e): return sim._has_fx(e, "stun", t)).size() >= 2, "stuns several")
				"splatter":
					ok(u["foes"].any(func(e): return sim._has_fx(e, "slow", t)), "slows")
				"mana_drain":
					ok(u["foes"].any(func(e): return e.has("hero") and int(e["mana"]) < 20), "drains")
				"war_cry":
					ok(u["friends"].all(func(f): return sim._has_fx(f, "haste", t)), "hastes friends")
				"patch_up":
					ok(u["friends"].any(func(f): return int(f["hp"]) > 150), "heals friends")
				"bubble_wrap", "varnish":
					ok(u["friends"].any(func(f): return sim._has_fx(f, "ward" if spell == "bubble_wrap" else "guard", t)), "%s covers friends" % spell)
				"toxic_paint", "scary_face", "wet_glue", "red_circle", "fade_out", "show_off":
					var fx: String = {"toxic_paint": "poison", "scary_face": "fear", "wet_glue": "snare", "red_circle": "mark", "fade_out": "weak", "show_off": "taunt"}[spell]
					ok(u["foes"].filter(func(e): return sim._has_fx(e, fx, t)).size() >= 2, "%s reaches several" % spell)
				"sketch_friends":
					ok(sim.state["units"].any(func(x): return x.has("ends")), "calls friends")


func test_nobody_hurt_no_patch_up() -> void:
	var sim := _sim({RANGED: _spread(RANGED, {"spell": "patch_up"})})
	var hero := _put(sim, 0, RANGED, 4000)
	for k in 3:
		_put(sim, 0, "custom_tank_3", 3700 - 200 * k)
	sim.run_until(sim.current_tick() + 20)
	eq(int(hero["mana"]), 100, "mana is kept for later")


func test_battles_with_drawn_heroes_replay() -> void:
	var hashes: Array = []
	for k in 2:
		var sim := _sim({MELEE: _spread(MELEE, {"spell": "patch_up"}), RANGED: _spread(RANGED, {"spell": "paint_storm"})})
		for n in 4:
			for seat in [0, 1]:
				_put(sim, seat, [MELEE, RANGED, "custom_tank_3", "custom_dps_3"][n], 5000 + 700 * seat + 200 * n)
		sim.run_until(sim.current_tick() + 400)
		hashes.append(sim.state_hash())
	eq(hashes[0], hashes[1], "same hash")


func test_a_hero_wears_its_drawing_and_name() -> void:
	var c := catalog()
	var lib := Library.new()
	var it: Dictionary = lib.add(Drawing.example())
	lib.put(MELEE, it)
	lib.name_unit(MELEE, "Sir Scribble")
	var looks: Array = lib.looks(c.drawn_lines(["custom"]))
	eq(looks.map(func(l): return [l["units"], l["names"]]), [[[MELEE], ["Sir Scribble"]]], "only that hero")
	var net = NetSession.new()
	net.catalog = c
	ok(net._art_ok([MELEE], ["Sir Scribble"], looks[0]["data"]), "the host passes it on")
	ok(not net._art_ok(["hall_monitor"], ["Sir Scribble"], looks[0]["data"]), "but not on another family's hero")
	net.free()
