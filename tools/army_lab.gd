## How long one tick takes with both armies at the troop cap.
##   godot --headless --path . -s tools/army_lab.gd -- [--map=straight] [--seats=4] [--troops=1200] [--ticks=100] [--towers=0]
## Two full armies start face to face and the fallen are replaced, so every
## tick is the worst case. Prints milliseconds per tick (a match has 50) and
## the final state hash, which must not change when only speed was worked on.
extends SceneTree

const Catalog := preload("res://src/sim/catalog.gd")
const Simulation := preload("res://src/sim/simulation.gd")
const NetSession := preload("res://src/net/net_session.gd")
const GAP := 90


func _init() -> void:
	var opt := {"map": "straight", "seats": "4", "troops": "1200", "ticks": "100", "towers": "0"}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		if kv.size() == 2 and opt.has(kv[0]):
			opt[kv[0]] = kv[1]
	var catalog: RefCounted = Catalog.load_default()
	var per_team := int(opt["seats"])
	var troops := int(opt["troops"])
	var seats: Array = []
	for i in per_team:
		for team in 2:
			seats.append({"seat": team * 4 + i, "team": team, "kind": "human"})
	var sim: RefCounted = Simulation.new(catalog, {"map": opt["map"], "seed": 7, "seats": seats, "warmup": false})
	var kinds: Array = []
	for id in catalog.units:
		if str(catalog.units[id]["kind"]) == "regular":
			kinds.append(id)
	kinds.sort()
	var rows := [0, 0]
	for team in 2:
		fill(sim, team, troops, kinds, per_team, true)
	for team in 2:
		towers(sim, team, int(opt["towers"]), per_team)
	var names := ["launch", "combat", "cleanup", "hash", "copy", "pack"]
	var sums := {}
	for n in names:
		sums[n] = 0
	var worst := 0
	var ticks := int(opt["ticks"])
	var bytes := 0
	var moved := 0
	for k in ticks:
		for team in 2:
			fill(sim, team, troops, kinds, per_team, false)
		if sim.is_over():
			print("over at ", k)
			break
		var t: int = sim.current_tick()
		sim.events = []
		var a := Time.get_ticks_usec()
		sim._phase_timers(t)
		sim._phase_commands(t)
		sim._phase_launches(t)
		var b := Time.get_ticks_usec()
		sim._phase_combat(t)
		var c := Time.get_ticks_usec()
		sim._phase_cleanup(t)
		sim.state["tick"] = t + 1
		var d := Time.get_ticks_usec()
		sums["launch"] += b - a
		sums["combat"] += c - b
		sums["cleanup"] += d - c
		worst = maxi(worst, d - a)
		if k % 20 == 0:
			a = Time.get_ticks_usec()
			sim.state_hash()
			b = Time.get_ticks_usec()
			sim.snapshot()
			c = Time.get_ticks_usec()
			bytes = NetSession._pack(sim.state)[0].size()
			d = Time.get_ticks_usec()
			sums["hash"] += (b - a) * 20
			sums["copy"] += (c - b) * 20
			sums["pack"] += (d - c) * 20
	var line := "map=%s seats=%d troops=%d" % [opt["map"], per_team, sim.state["units"].size()]
	for n in names:
		line += " %s=%.1f" % [n, sums[n] / 1000.0 / ticks]
	print(line, " worst=%.1f ms snapshot=%d KB hash=%s" % [worst / 1000.0, bytes / 1024, sim.state_hash()])
	quit()


## Give a team `count` family towers at tier 10 on open ground, those closest
## to the middle of the road first.
static func towers(sim: RefCounted, team: int, count: int, per_team: int) -> void:
	var tiers: Array = sim.catalog.defenses["ridge"]["tiers"].keys().filter(func(id): return str(id).ends_with("_10"))
	var tile := int(sim.catalog.units_per_tile)
	var half := int(sim.map["length_units"]) / 2
	var n := 0
	for back in range(0, half, tile / 2):
		for out in range(-24 * tile, 24 * tile, tile / 2):
			if n >= count:
				return
			var p: Vector2i = sim.road_to_map(half - back if team == 0 else half + back, out)
			var s: Dictionary = sim.seat(team * 4 + n % per_team)
			if sim.field_tower_block_reason(s, p.x, p.y) == "":
				sim._complete_tower(s, {"tower": tiers[n % tiers.size()], "at": [p.x, p.y], "pad": -1, "price": 0}, 0)
				n += 1
	print("team %d has room for only %d towers" % [team, n])


## Top a team up to `troops`: at the start in a block facing the middle of
## the road, later just behind its own rearmost troops.
static func fill(sim: RefCounted, team: int, troops: int, kinds: Array, per_team: int, first: bool) -> void:
	var have := 0
	var back := 0
	var dir := 1 if team == 0 else -1
	var mid := int(sim.map["length_units"]) / 2
	for u in sim.state["units"]:
		if int(u["team"]) == team:
			have += 1
	var half := int(sim.map["lane_half_width_units"]) - 60
	var per_row := 2 * half / GAP + 1
	for k in range(have, troops):
		var n: int = int(sim.state["next_id"])
		var u: Dictionary = sim._spawn_unit(team * 4 + k % per_team, kinds[n % kinds.size()], -1, 1, sim.current_tick())
		var spot := k if first else troops + k % (per_row * 4)
		u["pos"] = mid - dir * (600 + (spot / per_row) * GAP)
		u["lat"] = -half + (spot % per_row) * GAP
		u.erase("joining")
