## A bot occupying one player seat. It only makes purchases, through the
## same commands and validation as a human (GDD 19). Troops are never
## steered by bots; the team CPU inside the simulation fights.
##
## Stage 2 policy: open with the configured workshop on tick zero, then add
## workshops of the same kind on the free spot nearest the Artist at each
## review until the difficulty's workshop count is reached. Policies with
## "upgrades" also take the first branch of an affordable upgrade.
## Stage 5 replaces this with the full economic AI.
extends RefCounted

var seat_id: int
var difficulty: String
var policy: Dictionary
var review_ticks: int
var _seq: int = 0
## True for a bot that took over a disconnected human's seat.
var takeover := false


func _init(p_seat: int, p_difficulty: String, catalog: RefCounted, ai_rules: Dictionary) -> void:
	seat_id = p_seat
	difficulty = p_difficulty
	policy = ai_rules.get(p_difficulty, ai_rules.get("easy", {}))
	review_ticks = maxi(int(int(policy.get("review_ms", 10000)) * catalog.tps / 1000), 1)


## Returns the commands this bot submits on tick `t` (possibly none).
func decide(sim: RefCounted, t: int) -> Array:
	if t % review_ticks != 0:
		return []
	var s: Dictionary = sim.seat(seat_id)
	if s.is_empty():
		return []
	# Continue the seat's command numbering (a takeover follows a human).
	_seq = maxi(_seq, int(s["last_seq"]))
	if bool(policy.get("upgrades", false)):
		for p in sim.state["producers"]:
			if p["seat"] != seat_id or not p["upgrade"].is_empty():
				continue
			var branches: Array = sim.catalog.buildings[p["building"]]["tree"].get(p["unit"], [])
			if branches.is_empty() or sim.upgrade_block_reason(s, p, branches[0]) != "":
				continue
			if int(s["coins"]) >= sim.upgrade_price(p):
				_seq += 1
				return [{"seat": seat_id, "seq": _seq, "type": "upgrade", "producer": p["id"], "to": branches[0]}]
	var lead: Dictionary = sim.lead_builder(s)
	if bool(policy.get("ridge_tower", false)):
		var tower_cmd := _ridge_tower_command(sim, s, lead)
		if not tower_cmd.is_empty():
			_seq += 1
			tower_cmd["seat"] = seat_id
			tower_cmd["seq"] = _seq
			return [tower_cmd]
	if not lead["job"].is_empty():
		return []
	var owned := 0
	for p in sim.state["producers"]:
		if p["seat"] == seat_id:
			owned += 1
	if owned >= int(policy.get("max_workshops", 2)):
		return []
	var bid := str(policy.get("opening", "army_tent"))
	var b: Dictionary = sim.catalog.buildings.get(bid, {})
	if b.is_empty() or int(s["coins"]) < int(b["build_cost"]):
		return []
	var plot := nearest_free_plot(sim, seat_id, lead["spot"])
	if plot > 0:
		_seq += 1
		return [{"seat": seat_id, "seq": _seq, "type": "build", "building": bid, "plot": plot}]
	return []


## Stage 3 policy: once a workshop runs, put a Lookout on the free pad
## farthest out, then follow the first branch when it can pay.
func _ridge_tower_command(sim: RefCounted, s: Dictionary, lead: Dictionary) -> Dictionary:
	var team := int(s["team"])
	if sim.state["ridge_closed"][team]:
		return {}
	var ridge: Dictionary = sim.catalog.defenses["ridge"]
	for st in sim.state["structures"]:
		if st["kind"] == "ridge" and int(st["seat"]) == seat_id and st["upgrade"].is_empty():
			var nexts: Array = ridge["tiers"][st["tower"]]["next"]
			if bool(policy.get("upgrades", false)) and not nexts.is_empty() and int(s["coins"]) >= int(ridge["tiers"][nexts[0]]["cost"]):
				return {"type": "upgrade_tower", "structure": st["id"], "to": nexts[0]}
			return {}
	if str(s["ridge"]) != "" or not lead["job"].is_empty():
		return {}
	var owned: bool = sim.state["producers"].any(func(p): return int(p["seat"]) == seat_id)
	if not owned or int(s["coins"]) < int(ridge["tiers"][ridge["first"]]["cost"]):
		return {}
	for pad in range(sim.pad_count() - 1, -1, -1):
		if sim.tower_block_reason(s, pad) == "":
			return {"type": "build_tower", "pad": pad}
	return {}


## Free build spot with the fewest walking steps from `spot`, ties by number.
static func nearest_free_plot(sim: RefCounted, seat_id: int, spot: Array) -> int:
	var best := 0
	var best_steps := 1 << 30
	for plot in range(1, sim.plot_count() + 1):
		if not sim.plot_is_free(seat_id, plot):
			continue
		var steps: int = sim.path_steps(spot, sim.plot_spot(plot))
		if steps < best_steps:
			best_steps = steps
			best = plot
	return best
