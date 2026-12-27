## Monster lab: whole bot matches with and without the neutral monsters, to see
## how long each one lives, who gets it and what it does to the match.
##
##   godot --headless --path . -s tools/monster_lab.gd --
##       [--level=ID]     bots on both sides (default high)
##       [--per-team=N]   default 1
##       [--maps=A,B]     default straight
##       [--seeds=N] [--first=N]   default 4 seeds from 1
##       [--limit=N]      stop after this many minutes (default 25)
##       [--length=N]     play with this match length (default no limit)
##       [--mode=on|off|both]      default both
##       [--shard=I/N]    play every Nth match starting at I
extends SceneTree

const Catalog := preload("res://src/sim/catalog.gd")
const Lobby := preload("res://src/sim/lobby.gd")
const MatchHost := preload("res://src/sim/match_host.gd")


func _init() -> void:
	var o := {"level": "high", "per-team": "1", "maps": "straight", "seeds": "4", "first": "1", "limit": "25", "length": "0", "mode": "both", "shard": "0/1"}
	for a in OS.get_cmdline_user_args():
		o[a.get_slice("=", 0).trim_prefix("--")] = a.get_slice("=", 1)
	var cat: RefCounted = Catalog.load_default()
	if not cat.is_valid():
		print("catalog errors: ", cat.errors)
		quit(1)
		return
	var k := 0
	for map_id in o["maps"].split(","):
		for seed in range(int(o["first"]), int(o["first"]) + int(o["seeds"])):
			for on in {"on": [true], "off": [false]}.get(o["mode"], [false, true]):
				if k % int(o["shard"].get_slice("/", 1)) == int(o["shard"].get_slice("/", 0)):
					_play(cat, o, map_id, seed, on)
				k += 1
	quit(0)


func _play(cat: RefCounted, o: Dictionary, map_id: String, seed: int, on: bool) -> void:
	var lb: RefCounted = Lobby.new(cat)
	for i in lb.slots.size():
		lb.set_kind(i, "bot" if i % lb.per_team < int(o["per-team"]) else "closed", o["level"])
	lb.set_monsters(on)
	var settings := MatchHost.make_settings(seed, lb.to_seats(seed), int(o["length"]), map_id)
	settings.merge(lb.options())
	var host: RefCounted = MatchHost.new(cat, settings)
	var notes: Array = []
	var came := 0
	var worst := 0
	while not host.sim.is_over() and host.sim.current_tick() < int(o["limit"]) * 60 * cat.tps:
		var from := Time.get_ticks_usec()
		var out: Dictionary = host.step()
		worst = maxi(worst, Time.get_ticks_usec() - from)
		for e in out["events"]:
			if e["type"] == "monster_came":
				came = int(e["tick"])
			elif e["type"] == "monster_slain":
				notes.append("%s %d:%02d +%ds team %d" % [e["kind"], came / cat.tps / 60, came / cat.tps % 60, (int(e["tick"]) - came) / cat.tps, int(e["team"])])
	var t: int = host.sim.current_tick() / cat.tps
	print("%s seed %d %s: winner %s after %d:%02d, slowest tick %d ms, %s  %s" % [map_id, seed, "monsters" if on else "without ",
		host.sim.state["result"].get("winner_team", "none"), t / 60, t % 60, worst / 1000, host.sim.state_hash(), "; ".join(notes)])
