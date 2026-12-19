## Owns one Simulation plus the bot seats and steps them together.
## The network host, offline Singleplayer and the tests all drive matches
## through this class, so they share exactly one code path.
extends RefCounted

const Simulation := preload("res://src/sim/simulation.gd")
const Bot := preload("res://src/sim/bot.gd")

var catalog: RefCounted
var sim: RefCounted
var bots: Array = []
var ai_rules: Dictionary = {}


func _init(p_catalog: RefCounted, settings: Dictionary) -> void:
	catalog = p_catalog
	sim = Simulation.new(catalog, settings)
	ai_rules = catalog.ai
	for s in settings["seats"]:
		if str(s.get("kind", "human")) == "bot":
			bots.append(Bot.new(int(s["seat"]), str(s.get("difficulty", "easy")), catalog, ai_rules))


## Queue a command from a seat. The caller (network layer) has already
## checked that the sender really owns `seat_id`; the seat is forced here so
## a client can never act for another seat.
func submit(seat_id: int, cmd: Dictionary) -> int:
	var c := cmd.duplicate(true)
	c["seat"] = seat_id
	return sim.submit(c)


## Process one tick. Returns what the network layer needs to publish.
func step() -> Dictionary:
	var t: int = sim.current_tick()
	for bot in bots:
		for cmd in bot.decide(sim, t):
			sim.submit(cmd)
	var log_before: int = sim.command_log.size()
	sim.step()
	var applied: Array = sim.command_log.slice(log_before)
	return {"tick": t, "commands": applied, "events": sim.events}


## Seed-derived settings for a two-seat Stage 1 match.
static func make_settings(seed: int, seats: Array, time_limit_minutes: int = 0, map_id: String = "straight") -> Dictionary:
	return {"map": map_id, "seed": seed, "time_limit_minutes": time_limit_minutes, "seats": seats}
