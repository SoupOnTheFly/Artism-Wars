## Do troops stand inside each other? Two checks, on ground troops only:
## a bot match, and a crowd (--crowd=N) that a small tough group holds up.
##   godot --headless --path . -s tools/stack_lab.gd -- [--map=m] [--per-team=4] [--seed=1] [--minutes=6] [--level=high] [--crowd=0] [--picture=1]
## Prints the share of looks at a troop whose nearest neighbour is closer than
## a full body (touching is fine), than 3/4 and than half of one, and how much
## of the free width around the fight the crowd uses.
extends SceneTree

const Catalog := preload("res://src/sim/catalog.gd")
const Lobby := preload("res://src/sim/lobby.gd")
const MatchHost := preload("res://src/sim/match_host.gd")
const Simulation := preload("res://src/sim/simulation.gd")
const EVERY := 10          # ticks between looks

var _looks := 0
var _inside := [0, 0, 0]   # closer than a body, 3/4 and half of one
var _joining := 0          # ... of the first, still walking in from a painting
var _friends := 0          # ... of the first, with a friend
var _most := 0             # largest heap: troops within half a body of one


func _init() -> void:
	var opt := {"map": "m", "per-team": "4", "seed": "1", "minutes": "6", "level": "high", "crowd": "0", "picture": "0"}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		if kv.size() == 2 and opt.has(kv[0]):
			opt[kv[0]] = kv[1]
	var cat: RefCounted = Catalog.load_default()
	var sim: RefCounted = _crowd(cat, opt) if int(opt["crowd"]) > 0 else _match(cat, opt)
	var n := maxf(_looks, 1.0) / 100.0
	print("map=%s crowd=%s looks=%d inside_another=%.1f%% (with_friend=%.1f%% joining=%.1f%%) under_3/4=%.1f%% under_half=%.1f%% largest_heap=%d hash=%s" % [
		opt["map"], opt["crowd"], _looks, _inside[0] / n, _friends / n, _joining / n, _inside[1] / n, _inside[2] / n, _most, sim.state_hash()])
	quit()


func _match(cat: RefCounted, opt: Dictionary) -> RefCounted:
	var lobby := Lobby.new(cat)
	var seats: Array = []
	for team in 2:
		for k in int(opt["per-team"]):
			var slot: int = team * int(lobby.per_team) + k
			seats.append({"seat": slot, "team": team, "kind": "bot", "difficulty": opt["level"],
				"families": lobby.bot_loadout(opt["level"], slot, int(opt["seed"]))})
	var host := MatchHost.new(cat, MatchHost.make_settings(int(opt["seed"]), seats, 0, opt["map"]))
	while not host.sim.is_over() and host.sim.current_tick() < int(opt["minutes"]) * 60 * int(cat.tps):
		host.step()
		if host.sim.current_tick() % EVERY == 0:
			look(host.sim)
	return host.sim


## A stream of mixed troops against a few that cannot be killed, on one side
## of the lane: the crowd has to spread out beside and behind the fight.
func _crowd(cat: RefCounted, opt: Dictionary) -> RefCounted:
	var seats: Array = []
	for i in int(opt["per-team"]):
		seats.append({"seat": i, "team": 0, "kind": "human"})
		seats.append({"seat": 4 + i, "team": 1, "kind": "human"})
	var sim: RefCounted = Simulation.new(cat, {"map": opt["map"], "seed": 7, "seats": seats, "warmup": false, "defenses": false})
	var kinds: Array = []
	for id in cat.units:
		if str(cat.units[id]["kind"]) == "regular" and not bool(cat.units[id]["flying"]):
			kinds.append(id)
	kinds.sort()
	var tile := int(cat.units_per_tile)
	var mid := int(sim.map["length_units"]) / 2
	var half := int(sim.map["lane_half_width_units"]) - 100
	for k in 12:
		var e: Dictionary = put(sim, 4 + k % int(opt["per-team"]), kinds[k * 7 % kinds.size()], mid + (k / 6) * 150, -half + (k % 6) * 150)
		e["hp"] = 1 << 40
		e["max_hp"] = 1 << 40
		e["fx"] = {"stun": [100, 0, 1 << 40]}
	var sent := 0
	var usec := 0
	var ticks := int(opt["minutes"]) * 60 * int(cat.tps)
	for t in ticks:
		if t % 10 == 0 and sent < int(opt["crowd"]):
			for k in 10:
				var n := sent + k
				put(sim, n % int(opt["per-team"]), kinds[n * 5 % kinds.size()], mid - 40 * tile, -half + k * 2 * half / 9)
			sent += 10
		var a := Time.get_ticks_usec()
		sim.step()
		usec += Time.get_ticks_usec() - a
		if t % EVERY == 0:
			look(sim)
	var pos: Array = []
	var lat: Array = []
	var busy := 0
	for u in sim.state["units"]:
		if int(u["team"]) == 0:
			pos.append((int(u["pos"]) - mid) / float(tile))
			lat.append(int(u["lat"]) / float(tile))
			if int(u["ready_tick"]) > ticks - 60:
				busy += 1
	pos.sort()
	lat.sort()
	var m := pos.size() - 1
	print("crowd of %d: fighting=%d along %.0f..%.0f (middle half %.0f..%.0f) across %.0f..%.0f (middle half %.0f..%.0f) tiles, %.1f ms per tick" % [m + 1, busy,
		pos[0], pos[m], pos[m / 4], pos[m * 3 / 4], lat[0], lat[m], lat[m / 4], lat[m * 3 / 4], usec / 1000.0 / ticks])
	if opt["picture"] == "1":
		picture(sim, mid)
	return sim


## The crowd from above, one letter per tile: F fighting, w waiting, m moving,
## E the held enemies. The road runs left to right.
static func picture(sim: RefCounted, mid: int) -> void:
	var rows: Array = []
	for y in 48:
		rows.append(" ".repeat(70))
	for u in sim.state["units"]:
		var x := (int(u["pos"]) - mid) / 200 + 40
		var y := int(u["lat"]) / 200 + 24
		if x < 0 or x >= 70 or y < 0 or y >= 48:
			continue
		var c := "E" if int(u["team"]) == 1 else "F" if int(u["ready_tick"]) > sim.current_tick() - 40 else "w" if u.has("stuck") else "m"
		var row: String = rows[y]
		rows[y] = row.substr(0, x) + c + row.substr(x + 1)
	print("\n".join(rows))


static func put(sim: RefCounted, seat: int, kind: String, pos: int, lat: int) -> Dictionary:
	var u: Dictionary = sim._spawn_unit(seat, kind, -1, 1, sim.current_tick())
	u["pos"] = pos
	u["lat"] = lat
	u.erase("joining")
	return u


func look(sim: RefCounted) -> void:
	var body := 2 * int(sim.catalog.economy["unit_body_radius_units"])
	var cells := {}
	var ground: Array = []
	for u in sim.state["units"]:
		if bool(sim.rules_of(u)["flying"]):
			continue
		ground.append(u)
		cells.get_or_add(Vector2i(floori(float(u["pos"]) / body), floori(float(u["lat"]) / body)), []).append(u)
	for u in ground:
		_looks += 1
		var c := Vector2i(floori(float(u["pos"]) / body), floori(float(u["lat"]) / body))
		var best := 1 << 40
		var near: Dictionary = {}
		var heap := 1
		for dx in 3:
			for dy in 3:
				for o in cells.get(c + Vector2i(dx - 1, dy - 1), []):
					if o["id"] == u["id"]:
						continue
					var d2: int = (int(o["pos"]) - int(u["pos"])) ** 2 + (int(o["lat"]) - int(u["lat"])) ** 2
					if d2 * 4 < body * body:
						heap += 1
					if d2 < best:
						best = d2
						near = o
		_most = maxi(_most, heap)
		if best < body * body:
			_inside[0] += 1
			_friends += int(near["team"] == u["team"])
			_joining += int(u.has("joining") or near.has("joining"))
		if best * 16 < body * body * 9:
			_inside[1] += 1
		if best * 4 < body * body:
			_inside[2] += 1
