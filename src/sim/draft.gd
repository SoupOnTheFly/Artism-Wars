## Family draft (Mike, Dec 27): before a match everyone picks families in
## turns from a random pool, and a picked family is gone for all others. The
## match host (network or offline) runs it with `advance`; guests get a copy
## through to_dict(). It only decides which families each seat brings, so the
## simulation never knows about it. Numbers: "draft" in lobby.json.
extends RefCounted

var catalog: RefCounted
var rules: Dictionary
## [{"seat", "team", "kind", "name"}] as in the match settings.
var seats: Array = []
var pool: Array = []
## The seat of every turn, first to last.
var order: Array = []
## Seat -> the families it picked, in order.
var picks: Dictionary = {}
## Time for a human's turn; 0 when only one plays, who may take all day.
var turn_ms := 0
var _spent_ms := 0        # into this turn, or into the pause at the end
var _rng := RandomNumberGenerator.new()


func _init(p_catalog: RefCounted) -> void:
	catalog = p_catalog
	rules = catalog.lobby["draft"]


func start(p_seats: Array, seed: int) -> void:
	_rng.seed = hash("draft %d" % seed)
	# Boss waves bring families of their own.
	seats = p_seats.filter(func(s): return s["kind"] != "waves").map(func(s): return {"seat": int(s["seat"]), "team": int(s["team"]), "kind": str(s["kind"]), "name": str(s.get("name", ""))})
	picks = {}
	for s in seats:
		picks[s["seat"]] = []
	var each := int(catalog.progression["loadout_size"])
	var all := draftable(catalog)
	pool = []
	while pool.size() < seats.size() * (each + int(rules["extra_per_seat"])) and not all.is_empty():
		pool.append(all.pop_at(_rng.randi_range(0, all.size() - 1)))
	_add_answers(all)
	# The menus' order, so that a family is easy to find.
	pool.sort_custom(func(a, b): return catalog.families.find(a) < catalog.families.find(b))
	order = _turns(each)
	var human_turns: int = seats.filter(func(s): return s["kind"] == "human").size() * each
	turn_ms = 0
	if human_turns > each:
		turn_ms = clampi(int(rules["all_turns_ms"]) / human_turns, int(rules["min_turn_ms"]), int(rules["turn_ms"]))
	_spent_ms = 0


## Every kind of family in the pool finds its answer there too (Mike, Dec 30:
## drafting should be about matchups): families nobody needs make room.
func _add_answers(rest: Array) -> void:
	for tries in catalog.matchup_kinds.size() * 2:
		var open := _unanswered(pool)
		if open.is_empty():
			return
		var kind: String = open[_rng.randi_range(0, open.size() - 1)]
		var answers := rest.filter(func(f): return catalog.matchups[f]["beats"] == kind)
		var spare := range(pool.size()).filter(func(i):
			var without := pool.duplicate()
			without.remove_at(i)
			return _unanswered(without).size() <= open.size())
		if answers.is_empty() or spare.is_empty():
			return
		var comes: String = answers[_rng.randi_range(0, answers.size() - 1)]
		var at: int = spare[_rng.randi_range(0, spare.size() - 1)]
		rest.erase(comes)
		rest.append(pool[at])
		pool[at] = comes


## The kinds among these families that none of them beats.
func _unanswered(families: Array) -> Array:
	return catalog.matchup_kinds.filter(func(k):
		return families.any(func(f): return catalog.matchups[f]["is"] == k) and not families.any(func(f): return catalog.matchups[f]["beats"] == k))


## Families that can be drafted: every ready-made one, bought or not. The
## player-made ones exist only on their owner's computer.
static func draftable(catalog: RefCounted) -> Array:
	return catalog.families.filter(func(f): return not catalog.progression["player_made"].has(f))


## The teams take turns, a random one first, and every round runs the other
## way round, so that whoever picked last picks first in the next.
func _turns(each: int) -> Array:
	var teams := [[], []]
	for s in seats:
		teams[s["team"]].append(s["seat"])
	var first := _rng.randi_range(0, 1)
	var line: Array = []
	for k in maxi(teams[0].size(), teams[1].size()):
		for team in [first, 1 - first]:
			if k < teams[team].size():
				line.append(teams[team][k])
	var out: Array = []
	for r in each:
		out.append_array(line)
		line.reverse()
	return out


## How many turns are over.
func turn() -> int:
	return picks.values().reduce(func(n, list): return n + list.size(), 0)


func done() -> bool:
	return turn() >= order.size()


## Everyone has picked and had a moment to look at it.
func finished() -> bool:
	return done() and _spent_ms >= int(rules["end_ms"])


## The seat whose turn it is, or -1.
func current() -> int:
	return -1 if done() else int(order[turn()])


## Turns until this seat picks: 0 now, -1 when it is through.
func turns_until(seat: int) -> int:
	var at := order.find(seat, turn())
	return at - turn() if at >= 0 else -1


func info(seat: int) -> Dictionary:
	for s in seats:
		if s["seat"] == seat:
			return s
	return {}


## The seat that picked a family, or -1.
func taken_by(family: String) -> int:
	for seat in picks:
		if picks[seat].has(family):
			return seat
	return -1


func untaken() -> Array:
	return pool.filter(func(f): return taken_by(f) < 0)


func pick(seat: int, family: String) -> bool:
	if done() or seat != current() or not pool.has(family) or taken_by(family) >= 0:
		return false
	picks[seat].append(family)
	_spent_ms = 0
	return true


## Let time pass. True when somebody picked: a bot, which draws a family
## blindly, or a human who ran out of time and gets one the same way.
func advance(ms: int) -> bool:
	_spent_ms += ms
	if done():
		return false
	var bot: bool = info(current())["kind"] == "bot"
	var limit := int(rules["bot_ms"]) if bot else turn_ms
	if limit == 0 or _spent_ms < limit:
		return false
	var open := untaken()
	return pick(current(), open[_rng.randi_range(0, open.size() - 1)])


## What is left of a human's turn, 0 to 1; -1 without a clock.
func time_left() -> float:
	if turn_ms == 0 or done() or info(current())["kind"] == "bot":
		return -1.0
	return clampf(1.0 - float(_spent_ms) / turn_ms, 0.0, 1.0)


## Plain data for the guests.
func to_dict() -> Dictionary:
	return {"seats": seats, "pool": pool, "order": order, "picks": picks, "turn_ms": turn_ms, "spent_ms": _spent_ms}


func from_dict(d: Dictionary) -> void:
	seats = d.get("seats", [])
	pool = d.get("pool", [])
	order = d.get("order", [])
	picks = d.get("picks", {})
	turn_ms = int(d.get("turn_ms", 0))
	_spent_ms = int(d.get("spent_ms", 0))


## A guest's clock runs on its own until the host says something new.
func tick_clock(ms: int) -> void:
	_spent_ms += ms
