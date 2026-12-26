## Do enemy troops walk past each other? Plays bot matches and counts, among
## ground troops, the ones that got past a living enemy: first at least GAP
## in front of it on the road, later at least GAP behind it. Also: how often a
## troop with no enemy around marches on the grass instead of in the lane.
##   godot --headless --path . -s tools/pass_lab.gd -- [--map=m] [--per-team=4] [--seeds=1] [--first=1] [--minutes=4] [--level=high] [--log=1]
extends SceneTree

const Catalog := preload("res://src/sim/catalog.gd")
const Lobby := preload("res://src/sim/lobby.gd")
const MatchHost := preload("res://src/sim/match_host.gd")
const GAP_TILES := 4
const SEEN_TILES := 24
const EVERY := 10          # ticks between looks


func _init() -> void:
	var opt := {"map": "m", "per-team": "4", "seeds": "1", "first": "1", "minutes": "4", "level": "high", "log": "0"}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		if kv.size() == 2 and opt.has(kv[0]):
			opt[kv[0]] = kv[1]
	var cat: RefCounted = Catalog.load_default()
	for k in int(opt["seeds"]):
		_play(cat, opt, int(opt["first"]) + k)
	quit()


static func isqrt_f(d2: int) -> float:
	return sqrt(float(d2))


func _play(cat: RefCounted, opt: Dictionary, seed: int) -> void:
	var lobby := Lobby.new(cat)
	var seats: Array = []
	for team in 2:
		for k in int(opt["per-team"]):
			var slot: int = team * int(lobby.per_team) + k
			seats.append({"seat": slot, "team": team, "kind": "bot", "difficulty": opt["level"],
				"families": lobby.bot_loadout(opt["level"], slot, seed)})
	var host := MatchHost.new(cat, MatchHost.make_settings(seed, seats, 0, opt["map"]))
	var gap: int = GAP_TILES * int(cat.units_per_tile)
	var ahead := {}        # team 0 troop -> {team 1 troop it still had in front}
	var past := {}         # troops that got past, or were passed by, an enemy
	var pairs := 0
	var ignored := 0       # ... passes where neither had fought anyone for 3 s
	var troops := {}
	var marching := 0      # looks at a troop with no enemy within SEEN of it
	var by_tower := {}     # troops that came within a tower's reach
	var ran_past := {}     # ... and walked past it or away from it for a troop further off
	var was_off := {}      # troop -> its distance from the tower last time
	var siege := 0
	var siege_out := 0     # siege more than two tiles off the lane
	var on_grass := 0      # ... that was outside the lane
	while not host.sim.is_over() and host.sim.current_tick() < int(opt["minutes"]) * 60 * int(cat.tps):
		host.step()
		if host.sim.current_tick() % EVERY != 0:
			continue
		var sides: Array = [[], []]
		for u in host.sim.state["units"]:
			if not bool(host.sim.rules_of(u)["flying"]) and not u.has("joining"):
				sides[int(u["team"])].append(u)
				troops[u["id"]] = true
		var now_off := {}
		for team in 2:
			var road: Array = sides[1 - team].map(func(e): return int(e["pos"]))
			road.sort()
			for u in sides[team]:
				var at := int(u["pos"])
				for st in host.sim.objective_group(1 - team, int(u.get("lane", 0))):
					var over: int = host.sim.d_of(1 - team, int(st["pos"])) - host.sim.d_of(1 - team, at)
					if absi(over) <= 8 * int(cat.units_per_tile) and str(st["kind"]) != "guard" and not u.has("detour"):
						var off := isqrt_f(host.sim._structure_d2(st, at, int(u["lat"])))
						by_tower[u["id"]] = true
						if over >= int(cat.units_per_tile) * 2 or off > float(was_off.get(u["id"], 1e9)) + 100.0:
							# Fine when an enemy before the tower is nearer.
							var drawn: bool = sides[1 - team].any(func(e):
								var ed: int = host.sim.d_of(1 - team, int(e["pos"]))
								return ed >= host.sim.d_of(1 - team, int(st["pos"])) - 100 and Vector2(int(e["pos"]) - at, int(e["lat"]) - int(u["lat"])).length() < off + 200.0)
							if not drawn:
								ran_past[u["id"]] = true
								if opt["log"] == "1":
									print("  left %s: %s off %d was %d past %d %s" % [st["kind"], u["unit"], off, was_off.get(u["id"], -1), over, [u.has("wander"), u.has("veer")]])
						now_off[u["id"]] = off
				if str(host.sim.rules_of(u)["targeting"]) == "objective_first":
					siege += 1
					var l := int(u.get("lane", 0))
					if absi(int(u["lat"]) - host.sim.lane_center(l, at)) > host.sim.lane_half(l, at) + 2 * int(cat.units_per_tile):
						siege_out += 1
				var k := road.bsearch(at - SEEN_TILES * int(cat.units_per_tile))
				if k < road.size() and road[k] <= at + SEEN_TILES * int(cat.units_per_tile):
					continue
				var lane := int(u.get("lane", 0))
				marching += 1
				if absi(int(u["lat"]) - host.sim.lane_center(lane, at)) > host.sim.lane_half(lane, at):
					on_grass += 1
		was_off = now_off
		for a in sides[0]:
			var mine: Dictionary = ahead.get_or_add(a["id"], {})
			var x := int(a["pos"])
			for b in sides[1]:
				if int(a.get("lane", 0)) != int(b.get("lane", 0)):
					continue   # the next lane is somebody else's fight
				var dx := int(b["pos"]) - x
				if dx >= gap:
					mine[b["id"]] = true
				elif dx <= -gap and mine.has(b["id"]):
					mine.erase(b["id"])
					pairs += 1
					var busy: int = host.sim.current_tick() - 3 * int(cat.tps)
					if int(a["ready_tick"]) < busy and int(b["ready_tick"]) < busy:
						ignored += 1
					past[a["id"]] = true
					past[b["id"]] = true
					if opt["log"] == "1":
						print("  %d s at %d%%  %s(%s) past %s(%s) lat %d %d" % [host.sim.current_tick() / int(cat.tps), x * 100 / int(host.sim.map["length_units"]),
							a["unit"], a.get("detour", {}).get("phase", ""), b["unit"], b.get("detour", {}).get("phase", ""), int(a["lat"]), int(b["lat"])])
	print("map=%s seed=%d %.1f min over=%s troops=%d walked_past=%d (%d%%) pairs=%d (%d without a fight) marching_on_grass=%.1f%% siege_on_grass=%.1f%% left_a_tower=%d of %d hash=%s" % [opt["map"], seed,
		host.sim.current_tick() / 60.0 / cat.tps, host.sim.is_over(), troops.size(), past.size(),
		past.size() * 100 / maxi(troops.size(), 1), pairs, ignored, 100.0 * on_grass / maxi(marching, 1), 100.0 * siege_out / maxi(siege, 1), ran_past.size(), by_tower.size(), host.sim.state_hash()])
