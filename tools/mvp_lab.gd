## Does every role have a fair chance at the MVP? Plays 4v4 matches in which
## each seat owns only one of a family's paintings (tank, support, DPS and
## siege for the player-made one) and prints what each role scored.
## The score weights are "performance" in data/rules/progression.json.
##
##   godot --headless --path . -s tools/mvp_lab.gd -- [--family=custom]
##       [--map=straight] [--minutes=6] [--edge=1]
## --edge is how many tiers the red team is ahead. One match per run; run
## several at once for more.
extends SceneTree

const Catalog := preload("res://src/sim/catalog.gd")
const Simulation := preload("res://src/sim/simulation.gd")
const MatchHost := preload("res://src/sim/match_host.gd")

const PAINTINGS_EACH := 2
const TIER := 3


func _init() -> void:
	var o := {"family": "custom", "map": "straight", "minutes": "6", "edge": "1"}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		if kv.size() == 2:
			o[kv[0]] = kv[1]
	var cat: RefCounted = Catalog.load_default()
	var roles: Array = cat.buildings.keys().filter(func(b): return cat.buildings[b]["families"] == [o["family"]] and cat.buildings[b]["income"].is_empty())
	roles.sort()
	var seats: Array = []
	for i in roles.size() * 2:
		seats.append({"seat": i, "team": i / roles.size(), "kind": "human", "families": [o["family"]]})
	var settings := MatchHost.make_settings(7, seats, 0, o["map"])
	settings["warmup"] = false
	var sim := Simulation.new(cat, settings)
	for i in seats.size():
		var s: Dictionary = sim.seat(i)
		for k in PAINTINGS_EACH:
			var b: String = roles[i % roles.size()]
			var at: Vector2i = sim.yard_point(i, k * 2, 0)
			sim._complete_construction(s, {"building": b, "to": [at.x, at.y], "price": 0}, 0)
			var p: Dictionary = sim.state["producers"].back()
			var tier := TIER + (int(o["edge"]) if i < roles.size() else 0)
			p["tier"] = tier
			for u in cat.buildings[b]["tier_of"]:
				if int(cat.buildings[b]["tier_of"][u]) <= tier and int(cat.buildings[b]["tier_of"][u]) > int(cat.buildings[b]["tier_of"][p["unit"]]):
					p["unit"] = u
	sim.run_until(int(o["minutes"]) * 60 * cat.tps)
	print("%s edge %s: %s after %d s" % [o["map"], o["edge"], sim.state["result"], sim.current_tick() / cat.tps])
	for i in seats.size():
		print("  team %d %-18s score %6d  %s" % [i / roles.size(), roles[i % roles.size()], sim.tally.score(i), sim.tally.seats[i]])
	print("  MVP %s" % (roles[sim.tally.mvp() % roles.size()] if sim.tally.mvp() >= 0 else "nobody"))
	quit(0)
