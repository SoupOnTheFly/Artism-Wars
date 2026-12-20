## A bot occupying one player seat. It only makes purchases, through the
## same commands and validation as a human (GDD 19). Troops are never
## steered by bots; the team CPU inside the simulation fights.
##
## Stage 1 policy: open with the configured workshop on tick zero, then add
## workshops of the same kind on the lowest free plot at each review until
## the difficulty's workshop count is reached.
extends RefCounted

var seat_id: int
var difficulty: String
var policy: Dictionary
var review_ticks: int
var _seq: int = 0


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
	if s.is_empty() or not s["builder"]["job"].is_empty():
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
	for plot in range(1, sim.plot_count() + 1):
		if sim.plot_is_free(seat_id, plot):
			_seq += 1
			return [{"seat": seat_id, "seq": _seq, "type": "build", "building": bid, "plot": plot}]
	return []
