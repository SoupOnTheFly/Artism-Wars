## Owns one Simulation plus the bot seats and steps them together.
## The network host, offline Singleplayer and the tests all drive matches
## through this class, so they share exactly one code path.
extends RefCounted

const Simulation := preload("res://src/sim/simulation.gd")
const Bot := preload("res://src/sim/bot.gd")
const Surrender := preload("res://src/sim/surrender.gd")

var catalog: RefCounted
var sim: RefCounted
var bots: Array = []
var ai_rules: Dictionary = {}
## Human seats whose connection dropped: seat -> tick it dropped (GDD 20).
var dropped: Dictionary = {}
## Surrender votes. They run on the host only; the simulation just gets the
## final "surrender" command.
var surrender: RefCounted
## Seats that changed hands and votes that moved this tick, for the network layer to announce.
var notices: Array = []


func _init(p_catalog: RefCounted, settings: Dictionary) -> void:
	catalog = p_catalog
	sim = Simulation.new(catalog, settings)
	ai_rules = catalog.ai
	surrender = Surrender.new(catalog.economy["surrender"], settings["seats"])
	for s in settings["seats"]:
		if str(s.get("kind", "human")) == "bot":
			bots.append(Bot.new(int(s["seat"]), str(s.get("difficulty", "easy")), catalog, ai_rules))


## Queue a command from a seat. The caller (network layer) has already
## checked that the sender really owns `seat_id`; the seat is forced here so
## a client can never act for another seat.
func submit(seat_id: int, cmd: Dictionary) -> int:
	match str(cmd.get("type", "")):
		"surrender":
			return -1   # a player asks for a vote, never for the result
		"surrender_vote":
			surrender.cast(seat_id, cmd.get("yes"), sim.current_tick(), dropped)
			return -1
	var c := cmd.duplicate(true)
	c["seat"] = seat_id
	return sim.submit(c)


## Process one tick. Returns what the network layer needs to publish.
func step() -> Dictionary:
	var t: int = sim.current_tick()
	notices = []
	# After the takeover delay a Moderate bot plays the empty seat.
	var takeover := int(catalog.economy["takeover_ticks"])
	for seat_id in dropped.keys():
		if t - int(dropped[seat_id]) >= takeover and not bots.any(func(b): return b.seat_id == seat_id):
			var b := Bot.new(int(seat_id), str(catalog.economy["takeover_difficulty"]), catalog, ai_rules)
			b.takeover = true
			bots.append(b)
			notices.append({"type": "takeover", "seat": seat_id, "tick": t})
	for bot in bots:
		for cmd in bot.decide(sim, t):
			sim.submit(cmd)
	notices.append_array(surrender.step(t, dropped))
	for team in surrender.passed:
		sim.submit({"type": "surrender", "team": team, "seat": -1, "seq": 0})
	surrender.passed = []
	var log_before: int = sim.command_log.size()
	sim.step()
	var applied: Array = sim.command_log.slice(log_before)
	return {"tick": t, "commands": applied, "events": sim.events + notices}


## A human seat lost its connection on the coming tick. Income and
## production continue; a bot takes over after the delay.
func seat_dropped(seat_id: int) -> void:
	if not dropped.has(seat_id):
		dropped[seat_id] = sim.current_tick()


## The human reclaimed the seat at a tick boundary: the takeover bot leaves
## and nothing it planned for the seat is applied.
func seat_returned(seat_id: int) -> void:
	dropped.erase(seat_id)
	bots = bots.filter(func(b): return not (b.takeover and b.seat_id == seat_id))


## The guided match for new players (lobby.json "tutorial"): seat 0 against
## one very gentle bot, with ready-made families whatever the player owns.
static func tutorial_settings(p_catalog: RefCounted, player: String, artist: String, skin: String) -> Dictionary:
	var rules: Dictionary = p_catalog.lobby["tutorial"]
	var fams: Array = p_catalog.clean_loadout(rules["families"])
	var s := make_settings(1, [
		{"seat": 0, "team": 0, "kind": "human", "name": player, "families": fams, "points": {}, "artist": artist},
		{"seat": int(p_catalog.economy["seats_per_team"]), "team": 1, "kind": "bot", "difficulty": rules["bot"], "name": "Practice bot", "families": fams},
	], 0, rules["map"])
	s.merge({"tutorial": true, "warmup": false, "pace": rules["pace"], "skin": skin})
	return s


## Seed-derived settings for a two-seat Stage 1 match.
static func make_settings(seed: int, seats: Array, time_limit_minutes: int = 0, map_id: String = "straight") -> Dictionary:
	return {"map": map_id, "seed": seed, "time_limit_minutes": time_limit_minutes, "seats": seats}
