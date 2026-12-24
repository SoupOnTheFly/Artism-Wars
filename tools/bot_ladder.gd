## Bot ladder: whole bot matches between difficulty levels, to check that the
## higher level wins (Mike, Dec 23: a bot must not beat its superiors).
## Families are drawn as in the lobby, and every matchup is played from both
## sides of the map.
##
##   godot --headless --path . -s tools/bot_ladder.gd --
##       [--pairs=easy:moderate,moderate:high,high:insane]
##       [--seeds=N]       seeds per pair and map (default 4), two matches each
##       [--first=N]       first seed (default 1)
##       [--maps=A,B]      default straight
##       [--per-team=N]    bots of the level on each side (default 1)
##       [--mirror]        both sides bring the same loadout and opening family
##       [--limit=N]       minutes until a match counts as a draw (default 30)
##       [--length=N]      play with this match length (default no limit)
##       [--pace=M,D,H]    try other money, defense and tower hit percents
##       [--shard=I/N]     play every Nth match starting at I, to share the
##                         work between processes
##       [--policy=JSON]   try other numbers: {"high": {"galleries": 3}, ...}
##       [--log]           print what each side bought and when
extends SceneTree

const Catalog := preload("res://src/sim/catalog.gd")
const Lobby := preload("res://src/sim/lobby.gd")
const MatchHost := preload("res://src/sim/match_host.gd")

var cat: RefCounted
var pairs: Array = ["easy:moderate", "moderate:high", "high:insane"]
var seeds := 4
var first := 1
var maps: Array = ["straight"]
var per_team := 1
var mirror := false
var limit := 30
var length := 0
var pace := []
var shard := [0, 1]
var tweaks := {}
var show_log := false


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		var v: String = a.get_slice("=", 1)
		match a.get_slice("=", 0):
			"--pairs": pairs = Array(v.split(","))
			"--seeds": seeds = int(v)
			"--first": first = int(v)
			"--maps": maps = Array(v.split(","))
			"--per-team": per_team = int(v)
			"--mirror": mirror = true
			"--limit": limit = int(v)
			"--length": length = int(v)
			"--pace": pace = Array(v.split(","))
			"--shard": shard = [int(v.get_slice("/", 0)), int(v.get_slice("/", 1))]
			"--policy": tweaks = JSON.parse_string(a.substr(9))
			"--log": show_log = true
	cat = Catalog.load_default()
	if not cat.is_valid():
		print("catalog errors: ", cat.errors)
		quit(1)
		return
	if not pace.is_empty():
		cat.economy["match_length"]["rows"] = [{"minutes": length, "money_pct": int(pace[0]), "defense_pct": int(pace[1]), "tower_hit_pct": int(pace[2])}]
	var total := {}
	var n := 0
	for map_id in maps:
		for pair in pairs:
			for k in seeds:
				for swap in [false, true]:
					n += 1
					if (n - 1) % int(shard[1]) != int(shard[0]):
						continue
					var res := _play(pair.get_slice(":", 0), pair.get_slice(":", 1), map_id, first + k, swap)
					var key := "%s %s" % [pair, map_id]
					var row: Array = total.get_or_add(key, [0, 0, 0])
					row[["higher", "lower", "draw"].find(res)] += 1
	for key in total:
		print("TOTAL %-26s higher %d  lower %d  draw %d" % [key, total[key][0], total[key][1], total[key][2]])
	quit(0)


## One match; returns which side won: "higher", "lower" or "draw".
func _play(low: String, high: String, map_id: String, seed: int, swap: bool) -> String:
	var lobby := Lobby.new(cat)
	var seats: Array = []
	for team in 2:
		var level: String = low if (team == 0) != swap else high
		for k in per_team:
			var slot: int = team * int(lobby.per_team) + k
			var draw := k if mirror else slot
			seats.append({"seat": slot, "team": team, "kind": "bot", "difficulty": level,
				"families": lobby.bot_loadout("high" if mirror else level, draw, seed)})
	var host := MatchHost.new(cat, MatchHost.make_settings(seed, seats, length, map_id))
	for bot in host.bots:
		bot.policy = bot.policy.duplicate()
		bot.policy.merge(tweaks.get(bot.difficulty, {}), true)
		bot.review_ticks = maxi(int(int(bot.policy["review_ms"]) * cat.tps / 1000), 1)
	while not host.sim.is_over() and host.sim.current_tick() < limit * 60 * cat.tps:
		host.step()
		if show_log and host.sim.current_tick() % (30 * cat.tps) == 0:
			_print_state(host.sim)
	var r: Dictionary = host.sim.state["result"]
	var out := "draw"
	if r.get("outcome") == "win":
		out = "lower" if (int(r["winner_team"]) == 0) != swap else "higher"
	print("%s v %s  %s seed %d %s  %s  %.1f min %s  %s | %s" % [low, high, map_id, seed, "R" if swap else "L", out,
		float(host.sim.current_tick()) / (60.0 * cat.tps), r.get("by", r.get("reason", "unfinished")), host.bots[0].families(host.sim)[0], host.bots[per_team].families(host.sim)[0]])
	if show_log:
		for bot in host.bots:
			var bought: Array = []
			for e in host.sim.command_log:
				if int(e["cmd"]["seat"]) == bot.seat_id:
					var c: Dictionary = e["cmd"]
					bought.append("%d:%s" % [int(e["tick"]) / cat.tps, c.get("building", c.get("hero", c["type"]))])
			print("    %s %s: %s" % [bot.difficulty, bot.families(host.sim), " ".join(bought)])
	return out


func _print_state(sim: RefCounted) -> void:
	var parts: Array = []
	for team in 2:
		var troops := {}
		var front := 0
		for u in sim.state["units"]:
			if int(u["team"]) == team:
				troops[u["unit"]] = int(troops.get(u["unit"], 0)) + 1
				front = maxi(front, sim.d_of(team, int(u["pos"])))
		var towers: int = sim.state["structures"].filter(func(st): return int(st["team"]) == team and int(st["hp"]) > 0).size()
		parts.append("%s towers %d front %d%%" % [troops, towers, front * 100 / int(sim.map["length_units"])])
	print("    %4d s  %s | %s" % [sim.current_tick() / cat.tps, parts[0], parts[1]])
