## Are the towers of all families worth about the same? (Mike, Dec 28: one
## tower, a series of upgrades with its own attack style per family.)
##   godot --headless --path . -s tools/tower_lab.gd -- [--family=witches,ocean] [--tiers=2,6,10] [--fights=4] [--part=1/4]
## The same two armies meet beside the tower each time, the tower's side being
## the smaller one. The score is the health left on the tower's side minus the
## health left on the other, in percent of what each brought; the first line
## is a fight without any tower. A score 10 above the average is a tower
## clearly stronger than the others.
extends SceneTree

const Catalog := preload("res://src/sim/catalog.gd")
const Simulation := preload("res://src/sim/simulation.gd")
const GAP := 150
const ROW := 6
const SECONDS := 45
const SIZES := [[8, 10], [22, 27]]   # troops on the tower's side and against it

var cat: RefCounted
var opt := {"family": "", "tiers": "2,6,10", "fights": "4", "part": "1/1"}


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
	var list: Array = ["-"] + Array(str(opt["family"]).split(",")) if opt["family"] != "" else ["-"] + cat.distinct_families()
	var part: PackedStringArray = str(opt["part"]).split("/")
	for i in list.size():
		if i % int(part[1]) != int(part[0]) - 1:
			continue
		var line := "%-10s" % list[i]
		var sum := 0.0
		var n := 0
		for tier in str(opt["tiers"]).split(","):
			for size in SIZES:
				var score := 0.0
				for k in int(opt["fights"]):
					score += _fight(list[i], int(tier), size, k)
				line += " %6.1f" % (score / int(opt["fights"]))
				sum += score
				n += int(opt["fights"])
		print("%s  | %6.1f" % [line, sum / n])
	quit()


## A handful of creatures of this tier, the same for every tower.
func _army(rng: RandomNumberGenerator, tier: int, count: int) -> Array:
	var out: Array = []
	var families: Array = cat.distinct_families()
	for k in count:
		var role: String = ["tank", "dps", "dps", "support", "dps", "siege"][k % 6]
		var b: Dictionary = cat.buildings[cat.painting_of(families[rng.randi() % families.size()], role)]
		for id in b["tier_of"]:
			if int(b["tier_of"][id]) == mini(tier, 6 if tier >= 6 else 3):
				out.append(id)
	return out


func _fight(family: String, tier: int, size: Array, k: int) -> float:
	var seats: Array = []
	for team in 2:
		seats.append({"seat": team, "team": team, "kind": "human"})
	var sim: RefCounted = Simulation.new(cat, {"map": "straight", "seed": 5 + k, "seats": seats, "warmup": false, "defenses": false})
	var t := int(cat.units_per_tile)
	var mid := int(sim.map["length_units"]) / 2
	if family != "-":
		var at: Vector2i = sim.road_to_map(mid - 3 * t, -int(sim.map["ridge_side"]) * (int(sim.map["lane_half_width_units"]) + 2 * t))
		sim._complete_tower(sim.seat(0), {"tower": "tower_%s_%d" % [family, tier], "at": [at.x, at.y], "pad": -1, "price": 100}, 0)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([k, tier, size])
	for team in 2:
		_line_up(sim, team, _army(rng, tier, size[team]), tier, mid + (-3 if team == 0 else 5) * t)
	var start := _health(sim)
	for s in SECONDS:
		sim.run_until((s + 1) * int(cat.tps))
		var now := _health(sim)
		if now[0] == 0 or now[1] == 0:
			break
	var left := _health(sim)
	return 100.0 * left[0] / start[0] - 100.0 * left[1] / start[1]


func _line_up(sim: RefCounted, team: int, kinds: Array, tier: int, front: int) -> void:
	kinds.sort_custom(func(a, b): return int(cat.units[a]["ranged"]) < int(cat.units[b]["ranged"]) if cat.units[a]["ranged"] != cat.units[b]["ranged"] else a < b)
	for k in kinds.size():
		var u: Dictionary = sim._spawn_unit(team, kinds[k], -1, tier, 0)
		u["pos"] = front + (-1 if team == 0 else 1) * (k / ROW) * GAP
		u["lat"] = (k % ROW) * GAP - (ROW - 1) * GAP / 2
		u.erase("joining")


func _health(sim: RefCounted) -> Array:
	var out := [0, 0]
	for u in sim.state["units"]:
		out[int(u["team"])] += int(u["hp"])
	return out
