## Can siege be beaten, and does it still beat towers? (Mike, Dec 26: siege
## stood in a wall and lived forever.)
##   godot --headless --path . -s tools/siege_lab.gd -- [--tier=3] [--count=60] [--seconds=90] [--only=wall|troops|tower]
## wall:   siege of both teams face to face, how many are left over time
## troops: siege against as many tanks and DPS troops, on open road
## tower:  a third of the siege against an outer tower, alone
extends SceneTree

const Catalog := preload("res://src/sim/catalog.gd")
const Simulation := preload("res://src/sim/simulation.gd")
const GAP := 150

var cat: RefCounted
var opt := {"tier": "3", "count": "60", "seconds": "90", "only": ""}


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		if kv.size() == 2 and opt.has(kv[0]):
			opt[kv[0]] = kv[1]
	cat = Catalog.load_default()
	if not cat.is_valid():
		print("catalog errors: ", cat.errors)
		quit(1)
		return
	for test in ["wall", "troops", "tower"]:
		if str(opt["only"]) in ["", test]:
			_run(test)
	quit()


## The creatures of these roles at the tier, over all families.
func _kinds(roles: Array) -> Array:
	var out: Array = []
	for b in cat.buildings:
		if cat.buildings[b].get("role", "") in roles:
			for id in cat.buildings[b]["tier_of"]:
				if int(cat.units[id]["tier"]) == int(opt["tier"]):
					out.append(id)
	out.sort()
	return out


func _run(test: String) -> void:
	var seats: Array = []
	for team in 2:
		for k in 4:
			seats.append({"seat": team * 4 + k, "team": team, "kind": "human"})
	var sim: RefCounted = Simulation.new(cat, {"map": "straight", "seed": 3, "seats": seats, "warmup": false})
	var count := int(opt["count"])
	var mid := int(sim.map["length_units"]) / 2
	if test == "tower":
		count /= 3
		var tower: Dictionary = sim.objective_group(1)[0]
		_line_up(sim, 0, _kinds(["siege"]), count, int(tower["pos"]) - 15 * int(cat.units_per_tile))
	else:
		_line_up(sim, 0, _kinds(["siege"]), count, mid - 1300)
		_line_up(sim, 1, _kinds(["siege"] if test == "wall" else ["tank", "dps"]), count, mid + 1300)
	var line := "%-7s" % test
	for s in range(0, int(opt["seconds"]) + 1, 10):
		sim.run_until(s * int(cat.tps))
		var left := [0, 0]
		for u in sim.state["units"]:
			left[int(u["team"])] += 1
		line += " | %ds %d:%d" % [s, left[0], left[1]]
		if test == "tower":
			var g: Array = sim.objective_group(1)
			line += " " + ("%s %d%%" % [g[0]["kind"], int(g[0]["hp"]) * 100 / int(g[0]["max_hp"])] if not g.is_empty() else "all down")
	print(line)


func _line_up(sim: RefCounted, team: int, kinds: Array, count: int, front: int) -> void:
	var half := int(sim.map["lane_half_width_units"]) - 100
	var per_row := 2 * half / GAP + 1
	for k in count:
		var u: Dictionary = sim._spawn_unit(team * 4 + k % 4, kinds[k % kinds.size()], -1, int(opt["tier"]), sim.current_tick())
		u["pos"] = front + (-1 if team == 0 else 1) * (k / per_row) * GAP
		u["lat"] = -half + (k % per_row) * GAP
		u.erase("joining")
