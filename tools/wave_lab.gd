## Boss waves with bots as the defenders: how far each bot level gets on each
## wave difficulty, to tune data/rules/waves.json.
##
##   godot --headless --path . -s tools/wave_lab.gd --
##       [--bots=moderate,high]    levels of the defending bots
##       [--levels=easy,moderate]  wave difficulties
##       [--players=N]   defenders (default 1)
##       [--count=N]     waves, 0 for endless (default 10)
##       [--maps=A,B]    default straight
##       [--seeds=N]     matches of each kind (default 2)
##       [--first=N]     first seed (default 1)
##       [--limit=N]     minutes until a match is given up (default 40)
##       [--shard=I/N]   play every Nth match starting at I
##       [--log]         one line per wave
extends SceneTree

const Catalog := preload("res://src/sim/catalog.gd")
const Lobby := preload("res://src/sim/lobby.gd")
const MatchHost := preload("res://src/sim/match_host.gd")


func _init() -> void:
	var o := {"bots": "moderate,high", "levels": "easy,moderate", "players": "1", "count": "10", "maps": "straight", "seeds": "2", "first": "1", "limit": "40", "shard": "0/1"}
	for a in OS.get_cmdline_user_args():
		o[a.get_slice("=", 0).trim_prefix("--")] = a.get_slice("=", 1)
	var cat := Catalog.load_default()
	if not cat.is_valid():
		print("catalog errors: ", cat.errors)
		quit(1)
		return
	var n := -1
	for map_id in o["maps"].split(","):
		for bot in o["bots"].split(","):
			for level in o["levels"].split(","):
				for k in int(o["seeds"]):
					n += 1
					if n % int(o["shard"].get_slice("/", 1)) == int(o["shard"].get_slice("/", 0)):
						_play(cat, map_id, bot, level, int(o["first"]) + k, o)
	quit(0)


func _play(cat: RefCounted, map_id: String, bot: String, level: String, seed: int, o: Dictionary) -> void:
	var lobby := Lobby.new(cat)
	lobby.set_mode("waves")
	for i in lobby.per_team:
		lobby.set_kind(i, "bot" if i < int(o["players"]) else "closed", bot)
	lobby.set_waves(level, int(o["count"]))
	lobby.set_map(map_id)
	var host := MatchHost.new(cat, lobby.to_settings(seed))
	var sim: RefCounted = host.sim
	var most := 0
	var slow := 0
	# From the third wave on: ticks with an army at 90% of the troop cap or
	# more, and how full it was on average. An army that is always full means
	# that the waves are too small to be a fight.
	var watched := 0
	var full := 0
	var army := 0
	var late := 0   # ticks over the 50 ms there is for one
	while not sim.is_over() and sim.current_tick() < int(o["limit"]) * 60 * cat.tps:
		var from := Time.get_ticks_msec()
		host.step()
		var took := Time.get_ticks_msec() - from
		slow = maxi(slow, took)
		late += int(took > 50)
		if int(sim.state["waves"]["number"]) >= 3:
			var ours := 0
			for u in sim.state["units"]:
				ours += int(int(u["team"]) == 0 and not u.has("hero"))
			var cap := int(sim.state["troop_cap"])
			watched += 1
			full += int(ours >= cap * 9 / 10)
			army += ours * 100 / cap
		most = maxi(most, sim.state["units"].size())
		if o.has("log"):
			for e in sim.events:
				if ["wave", "wave_cleared"].has(e["type"]):
					var ours: int = sim.state["units"].filter(func(u): return int(u["team"]) == 0).size()
					print("    %4d s %-12s %2d %-10s ours %3d theirs %3d towers %d masterpiece %d%% coins %d" % [sim.current_tick() / cat.tps, e["type"], e["wave"], e.get("family", ""), ours,
						sim.state["units"].size() - ours + sim.waves.waiting(cat, sim.state["waves"]), sim.state["structures"].size(), int(sim.state["strongholds"][0]["hp"]) * 100 / int(sim.state["strongholds"][0]["max_hp"]), int(sim.state["seats"][0]["coins"])])
	var w: Dictionary = sim.state["waves"]
	print("%s x%s v %s  %s seed %d  %s  waves %d of %d  %.1f min  at the cap %d%% of the time, army %d%% full  troops up to %d  heat %d  slowest tick %d ms, %d over 50" % [bot, o["players"], level, map_id, seed,
		"WON" if sim.state["result"].get("winner_team", 1) == 0 else ("lost" if sim.is_over() else "UNFINISHED"), w["cleared"], w["total"], sim.current_tick() / (60.0 * cat.tps), full * 100 / maxi(watched, 1), army / maxi(watched, 1), most, int(w["heat"]), slow, late])
