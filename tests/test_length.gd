## Match length (Mike, Dec 24): pace by length, the final push and who wins
## when the clock runs out.
extends "res://tests/test_base.gd"


func test_pace_follows_the_length() -> void:
	var cat := catalog()
	eq(cat.match_pace(0), {"money_pct": 100, "defense_pct": 100, "tower_hit_pct": 100}, "no limit changes nothing")
	var rows: Array = cat.economy["match_length"]["rows"]
	for r in rows:
		eq(cat.match_pace(int(r["minutes"]))["money_pct"], r["money_pct"], "%d minutes" % r["minutes"])
	eq(cat.match_pace(1), cat.match_pace(int(rows[0]["minutes"])), "shorter than the first row takes the first")
	eq(cat.match_pace(120), cat.match_pace(int(rows[-1]["minutes"])), "longer than the last row takes the last")
	var a: Dictionary = rows[0]
	var b: Dictionary = rows[1]
	var mid: int = cat.match_pace((int(a["minutes"]) + int(b["minutes"])) / 2)["money_pct"]
	ok(mid < int(a["money_pct"]) and mid > int(b["money_pct"]), "lengths in between are blended")


func test_short_match_pays_faster_and_defends_less() -> void:
	var usual := new_sim([], 0, true)
	var quick := new_sim([], 5, true)
	var pct: Dictionary = catalog().match_pace(5)
	eq(quick.seat(0)["coins"], usual.seat(0)["coins"] * pct["money_pct"] / 100, "starting coins")
	eq(quick.state["strongholds"][0]["max_hp"], usual.state["strongholds"][0]["max_hp"] * pct["defense_pct"] / 100, "Masterpiece")
	eq(quick.state["structures"][0]["max_hp"], usual.state["structures"][0]["max_hp"] * pct["defense_pct"] / 100, "outer tower")
	usual.run_until(20 * 60 + 1)
	quick.run_until(20 * 60 + 1)
	eq(quick.seat(0)["coins"], usual.seat(0)["coins"] * pct["money_pct"] / 100, "coins after a minute, rounding included")


func test_final_push_doubles_damage_and_stops_mending() -> void:
	var sim := new_sim([], 5, true)
	var start: int = sim.push_start()
	eq(start, 4 * 60 * 20, "the last minute of five")
	eq(new_sim([], 0, true).push_start(), -1, "no push without a limit")
	eq(new_sim([], 60, true).push_start(), 57 * 60 * 20, "three minutes at most")
	var tower: Dictionary = sim.state["structures"][0]
	tower["hp"] = int(tower["max_hp"]) / 2
	sim.state["tick"] = 20 * 20
	sim.step()
	ok(int(tower["hp"]) > int(tower["max_hp"]) / 2, "towers mend before the push")
	tower["hp"] = int(tower["max_hp"]) / 2
	sim.state["tick"] = start
	sim.step()
	eq(tower["hp"], int(tower["max_hp"]) / 2, "and no longer once it starts")
	ok(sim.events.any(func(e): return e["type"] == "final_push"), "the push is announced")
	var lost: Array = []
	for t in [start - 100, start + 100]:
		var s := new_sim([], 5)
		var sh: Dictionary = s.state["strongholds"][1]
		s.state["tick"] = t
		s._spawn_unit(0, "scout", -1, 1, t)
		var u: Dictionary = s.state["units"][-1]
		u["pos"] = int(sh["pos"]) - 100
		u["lat"] = 0
		u["ready_tick"] = 0
		s.step()
		lost.append(int(sh["max_hp"]) - int(sh["hp"]))
	ok(lost[0] > 0, "the Masterpiece is hit")
	eq(lost[1], lost[0] * 2, "twice as hard in the push")


func test_time_goes_to_the_healthier_masterpiece() -> void:
	var sim := new_sim([], 1, true)
	sim.state["strongholds"][0]["hp"] -= 1
	sim.state["structures"].filter(func(st): return int(st["team"]) == 1)[0]["hp"] = 1
	sim.run_until(100000)
	eq(sim.state["result"], {"outcome": "win", "winner_team": 1, "reason": "time", "by": "masterpiece", "tick": 1200}, "Masterpiece before towers")


func test_time_goes_to_the_healthier_towers_next() -> void:
	var sim := new_sim([], 1, true)
	for st in sim.state["structures"]:
		if int(st["team"]) == 1:
			sim.state["structures"].erase(st)
			break
	sim.run_until(100000)
	eq(sim.state["result"].get("winner_team"), 0, "a fallen tower counts as nothing")
	eq(sim.state["result"].get("by"), "towers", "decided by towers")


func test_level_match_is_a_draw() -> void:
	var sim := new_sim([], 1, true)
	sim.run_until(100000)
	eq(sim.state["result"], {"outcome": "draw", "reason": "time", "tick": 1200}, "nobody touched anything")


func test_quick_setup_is_recognized() -> void:
	var lb := preload("res://src/sim/lobby.gd").new(catalog())
	for p in catalog().lobby["presets"]:
		lb.apply_preset(p["id"], 0, "Me")
		lb.set_time_limit(5)
		eq(lb.matching_preset(), p["id"], "teams of %s" % p["id"])
	lb.set_kind(5, "closed")
	lb.set_kind(6, "bot", "insane")
	eq(lb.matching_preset(), "", "changed teams are no preset")
