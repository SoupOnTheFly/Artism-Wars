## Minimal assertion helpers shared by the test suites.
extends RefCounted

const Catalog := preload("res://src/sim/catalog.gd")
const Simulation := preload("res://src/sim/simulation.gd")
const MatchHost := preload("res://src/sim/match_host.gd")

var failures: Array = []
var _catalog: RefCounted


func catalog() -> RefCounted:
	if _catalog == null:
		_catalog = Catalog.load_default()
	return _catalog


func two_seats(kind_a := "human", kind_b := "human") -> Array:
	return [
		{"seat": 0, "team": 0, "kind": kind_a, "difficulty": "easy"},
		{"seat": 1, "team": 1, "kind": kind_b, "difficulty": "easy"},
	]


## A match on Straight. Stage 1-2 rule tests run on a bare lane without
## the six fixed towers (GDD 22: test each part with unrelated rules off);
## pass defenses = true for the full Stage 3 battlefield.
func new_sim(seats: Array = [], time_limit := 0, defenses := false, map_id := "straight") -> RefCounted:
	if seats.is_empty():
		seats = two_seats()
	var settings := MatchHost.make_settings(42, seats, time_limit, map_id)
	settings["defenses"] = defenses
	return Simulation.new(catalog(), settings)


func eq(actual, expected, what: String) -> void:
	if actual != expected:
		failures.append("%s: expected %s, got %s" % [what, expected, actual])


func ok(cond: bool, what: String) -> void:
	if not cond:
		failures.append(what)
