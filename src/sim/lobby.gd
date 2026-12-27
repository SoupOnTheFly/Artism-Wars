## Match setup (GDD 2): four slots on each team, each open, human, bot or
## closed, plus the battlefield and clock. The host's lobby, offline
## Singleplayer and the tests all use this model, then turn it into the
## simulation's seat list with `to_seats()`.
##
## Slot index = seat id: team 0 owns slots 0..per_team-1, team 1 the rest.
## A slot is {kind, difficulty, name, peer, ready}; kind is "open" (waiting
## for a human), "human", "bot" or "closed". `peer` is the network peer id
## of a human (1 for the host, 0 offline).
extends RefCounted

const MatchHost := preload("res://src/sim/match_host.gd")
const DIFFICULTIES := ["easy", "moderate", "high", "insane"]

var catalog: RefCounted
var per_team: int = 4
var slots: Array = []
var map_id: String = "straight"
var time_limit_minutes: int = 0
## "battle", or "waves": team 0 together against boss waves (waves.gd),
## with nobody in team 1's slots.
var mode := "battle"
var wave_level := ""
var wave_count := 0
## Neutral monsters in the middle of the map (Mike, Dec 27).
var monsters := false
## Everyone picks families in turns before the match (src/sim/draft.gd)
## instead of bringing their own.
var draft := false
## Network peer id -> the families that human brings (cleaned on the way in).
var loadouts: Dictionary = {}
## Network peer id -> stat points of their own family (cleaned likewise).
var points: Dictionary = {}
## Network peer id -> the map skins that player owns, and the one they vote
## for ("" for no vote).
var skins: Dictionary = {}
var skin_votes: Dictionary = {}
## Network peer id -> the Artist skin they wear (looks only).
var artists: Dictionary = {}
## Network peer id -> family -> mastery level (looks only).
var masteries: Dictionary = {}


func _init(p_catalog: RefCounted) -> void:
	catalog = p_catalog
	per_team = int(catalog.economy["seats_per_team"])
	wave_level = catalog.waves["default_level"]
	wave_count = catalog.waves["default_count"]
	for i in per_team * 2:
		slots.append(_slot("closed"))


static func _slot(kind: String, difficulty: String = "moderate") -> Dictionary:
	return {"kind": kind, "difficulty": difficulty, "name": "", "peer": -1, "ready": false}


func team_of(slot: int) -> int:
	return 0 if slot < per_team else 1


## Fill the slots from a preset id. Your own human goes to the first "you"
## seat with `you_peer` and `you_name`; extra "human" seats are left open.
func apply_preset(id: String, you_peer: int, you_name: String) -> bool:
	var preset := {}
	for p in catalog.lobby["presets"]:
		if p["id"] == id:
			preset = p
	if preset.is_empty():
		return false
	mode = "battle"
	var humans := _humans_except(you_peer)
	for i in slots.size():
		slots[i] = _slot("closed")
	for team in 2:
		var list: Array = preset["teams"][team]
		for k in list.size():
			var who := str(list[k])
			var i := team * per_team + k
			if who == "you":
				slots[i] = _human(you_peer, you_name)
			elif who == "human":
				slots[i] = _slot("open")
			else:
				slots[i] = _slot("bot", who)
	map_id = str(preset["map"])
	time_limit_minutes = int(preset["time_limit_minutes"])
	# Humans already in the lobby keep a place: open slots first, then any
	# bot slot, never a closed one.
	for h in humans:
		if seat_human(int(h["peer"]), str(h["name"])) < 0:
			var i := _first_slot("bot")
			if i >= 0:
				slots[i] = _human(int(h["peer"]), str(h["name"]))
	clear_ready()
	return true


## The preset whose teams the slots show right now, or "". The map and the
## match length are free to differ.
func matching_preset() -> String:
	if mode != "battle":
		return ""
	for p in catalog.lobby["presets"]:
		var same := true
		for i in slots.size():
			var team: Array = p["teams"][team_of(i)]
			var want := str(team[i % per_team]) if i % per_team < team.size() else "closed"
			var kind := str(slots[i]["kind"])
			match want:
				"you":
					same = same and kind == "human"
				"human":
					same = same and (kind == "human" or kind == "open")
				"closed":
					same = same and kind == "closed"
				_:
					same = same and kind == "bot" and str(slots[i]["difficulty"]) == want
		if same:
			return str(p["id"])
	return ""


func _humans_except(peer: int) -> Array:
	var out: Array = []
	for s in slots:
		if s["kind"] == "human" and int(s["peer"]) != peer:
			out.append(s)
	return out


static func _human(peer: int, name: String) -> Dictionary:
	var s := _slot("human")
	s["peer"] = peer
	s["name"] = name
	return s


func _first_slot(kind: String, from: int = 0, to: int = slots.size()) -> int:
	for i in range(from, to):
		if slots[i]["kind"] == kind:
			return i
	return -1


## Play against each other or together against boss waves. False when more
## people are here than one team has seats.
func set_mode(wanted: String) -> bool:
	if wanted == mode or not ["battle", "waves"].has(wanted):
		return wanted == mode
	if wanted == "waves":
		if slots.filter(func(s): return s["kind"] == "human").size() > per_team:
			return false
		var friends := 0   # seats kept free for friends move over too
		for i in range(per_team, per_team * 2):
			friends += int(slots[i]["kind"] == "open")
			if slots[i]["kind"] == "human":
				for free in ["open", "closed", "bot"]:
					var to := _first_slot(free, 0, per_team)
					if to >= 0:
						slots[to] = slots[i]
						break
			slots[i] = _slot("closed")
		for k in friends:
			var spare := _first_slot("closed", 0, per_team)
			if spare >= 0:
				slots[spare] = _slot("open")
	else:
		# As many bots as there are of us.
		for k in per_team:
			slots[per_team + k] = _slot("closed" if slots[k]["kind"] == "closed" else "bot")
	mode = wanted
	clear_ready()
	return true


## How hard the waves are and how many come (0 for endless).
func set_waves(level: String, count: int) -> void:
	if catalog.waves["levels"].has(level) and catalog.waves["counts"].has(count) and [level, count] != [wave_level, wave_count]:
		wave_level = level
		wave_count = count
		clear_ready()


## Seat a joining human in the first open slot. Returns the slot or -1.
func seat_human(peer: int, name: String) -> int:
	var i := _first_slot("open")
	if i >= 0:
		slots[i] = _human(peer, name)
		clear_ready()
	return i


## The host's party plays together: `count` friends beside the host (the ones
## that don't fit go to the other side), against as many bots.
func set_party_match(count: int) -> void:
	var beside := mini(count, per_team - 1)
	for i in slots.size():
		if slots[i]["kind"] != "human":
			var k := i % per_team
			if team_of(i) == 0:
				slots[i] = _slot("open" if k <= beside else "closed")
			else:
				slots[i] = _slot("open" if k < count - beside else "bot" if k <= beside else "closed")
	clear_ready()


## Open seats until `count` people can come in: closed ones first, then
## bots', on the side of `peer` before the other.
func make_room(count: int, peer: int) -> void:
	var mine := team_of(maxi(slot_of_peer(peer), 0))
	var open := slots.filter(func(s): return s["kind"] == "open").size()
	for kind in ["closed", "bot"]:
		for team in [mine, 1 - mine] if mode == "battle" else [0]:
			for i in range(team * per_team, (team + 1) * per_team):
				if open < count and slots[i]["kind"] == kind:
					slots[i] = _slot("open")
					open += 1
					clear_ready()


## The families a human brings. The host checks them against the rules but
## cannot check what the player has unlocked: that is saved on their side.
func set_loadout(peer: int, wanted: Array, own_points: Dictionary = {}, artist: String = "") -> void:
	loadouts[peer] = catalog.clean_loadout(wanted.slice(0, 16))
	points[peer] = catalog.clean_points(own_points)
	artists[peer] = artist if catalog.skins("artist").has(artist) else catalog.default_skin("artist")


## How well a human knows their families. Taken on trust like the loadout: it
## only decides how their paintings are framed.
func set_mastery(peer: int, levels: Dictionary) -> void:
	masteries[peer] = catalog.clean_mastery(levels)


## A human's map skins and vote. As with families, the host checks that the
## skins exist but cannot check that they were bought.
func set_skins(peer: int, owned: Array, vote: String) -> void:
	skins[peer] = catalog.skins("map").keys().filter(func(id): return owned.has(id) or catalog.skins("map")[id] == 0)
	skin_votes[peer] = vote


## Skins on offer: all that anyone in the lobby owns.
func skins_on_offer() -> Array:
	return catalog.skins("map").keys().filter(func(id):
		return catalog.skins("map")[id] == 0 or _voters().any(func(p): return skins.get(p, []).has(id)))


## Seated humans. Bots never vote (Mike).
func _voters() -> Array:
	return slots.filter(func(s): return s["kind"] == "human").map(func(s): return int(s["peer"]))


## The votes that count: skin -> how many humans want it, in catalog order.
func skin_tally() -> Dictionary:
	var out := {}
	for id in skins_on_offer():
		var n: int = _voters().filter(func(p): return skin_votes.get(p, "") == id).size()
		if n > 0:
			out[id] = n
	return out


## The skin of the next match, as match settings. Every vote is one ticket
## in a draw, so 3 votes out of 5 win 3 times out of 5 (Mike). The settings
## keep the votes, so everyone can be shown the roll.
func roll_skin(seed: int) -> Dictionary:
	var tally := skin_tally()
	var tickets: Array = []
	for id in tally:
		for k in tally[id]:
			tickets.append(id)
	if tickets.is_empty():
		return {"skin": catalog.default_skin("map"), "skin_votes": {}, "skin_ticket": 0}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("skin %d" % seed)
	var ticket := rng.randi_range(0, tickets.size() - 1)
	return {"skin": tickets[ticket], "skin_votes": tally, "skin_ticket": ticket}


## A human left the lobby: their slot opens again.
func remove_peer(peer: int) -> void:
	loadouts.erase(peer)
	points.erase(peer)
	skins.erase(peer)
	skin_votes.erase(peer)
	artists.erase(peer)
	masteries.erase(peer)
	for i in slots.size():
		if slots[i]["kind"] == "human" and int(slots[i]["peer"]) == peer:
			slots[i] = _slot("open")
	clear_ready()


func slot_of_peer(peer: int) -> int:
	for i in slots.size():
		if slots[i]["kind"] == "human" and int(slots[i]["peer"]) == peer:
			return i
	return -1


## Host edits a slot that no human sits in. Returns false when refused.
func set_kind(slot: int, kind: String, difficulty: String = "") -> bool:
	if slot < 0 or slot >= slots.size() or slots[slot]["kind"] == "human":
		return false
	if not ["open", "bot", "closed"].has(kind) or (mode == "waves" and team_of(slot) == 1):
		return false
	var d: String = difficulty if DIFFICULTIES.has(difficulty) else str(slots[slot]["difficulty"])
	slots[slot] = _slot(kind, d)
	clear_ready()
	return true


## A seated human moves to an open slot (either team).
func move_human(peer: int, to_slot: int) -> bool:
	var from := slot_of_peer(peer)
	if from < 0 or to_slot < 0 or to_slot >= slots.size() or slots[to_slot]["kind"] != "open":
		return false
	slots[to_slot] = slots[from]
	slots[from] = _slot("open")
	clear_ready()
	return true


func set_map(id: String) -> void:
	if catalog.maps.has(id) and id != map_id:
		map_id = id
		clear_ready()


func set_time_limit(minutes: int) -> void:
	var lim: Dictionary = catalog.economy["time_limit_minutes"]
	var m := minutes
	if m != 0:
		m = clampi(m, int(lim["min_custom"]), int(lim["max_custom"]))
	if m != time_limit_minutes:
		time_limit_minutes = m
		clear_ready()


func set_monsters(on: bool) -> void:
	if on != monsters:
		monsters = on
		clear_ready()


## Match options that are on, for the simulation's settings. Neutral monsters
## are something to fight the other team for, so boss waves have none.
func options() -> Dictionary:
	return {"monsters": true} if monsters and mode == "battle" else {}


func set_draft(on: bool) -> void:
	if on != draft:
		draft = on
		clear_ready()


## Changing the clock, map, seats or difficulty clears human ready states.
func clear_ready() -> void:
	for s in slots:
		s["ready"] = false


func set_ready(peer: int, ready: bool) -> void:
	var i := slot_of_peer(peer)
	if i >= 0:
		slots[i]["ready"] = ready


## Why the match cannot start yet, or "" (GDD 2 start checks). The host
## (peer 1) and offline players count as ready.
func start_problem() -> String:
	var humans := 0
	for team in 2:
		var occupied := 0
		for k in per_team:
			var s: Dictionary = slots[team * per_team + k]
			match str(s["kind"]):
				"open":
					return "fill_or_close"
				"human":
					occupied += 1
					humans += 1
					if not bool(s["ready"]) and int(s["peer"]) > 1:
						return "not_ready"
				"bot":
					occupied += 1
		if occupied == 0 and (team == 0 or mode == "battle"):
			return "empty_team"
	if humans == 0:
		return "no_human"
	return ""


## Everything the match is made from.
func to_settings(seed: int) -> Dictionary:
	var seats := to_seats(seed)
	if mode == "waves":
		seats.append({"seat": per_team, "team": 1, "kind": "waves", "name": ""})
	var out := MatchHost.make_settings(seed, seats, 0 if mode == "waves" else time_limit_minutes, map_id)
	if mode == "waves":
		out["waves"] = {"level": wave_level, "count": wave_count}
	out.merge(options())
	out.merge(roll_skin(seed))
	if draft:
		out["draft"] = true
	return out


## The simulation's seat list: seat id = slot, team from the slot. Bots
## draw families from `seed`; see bot_loadout.
func to_seats(seed: int = 0) -> Array:
	var out: Array = []
	for i in slots.size():
		var s: Dictionary = slots[i]
		match str(s["kind"]):
			"human":
				out.append({"seat": i, "team": team_of(i), "kind": "human", "name": s["name"],
					"families": loadouts.get(int(s["peer"]), catalog.clean_loadout([])),
					"points": points.get(int(s["peer"]), {}),
					"artist": artists.get(int(s["peer"]), catalog.default_skin("artist")),
					"mastery": masteries.get(int(s["peer"]), {})})
			"bot":
				out.append({"seat": i, "team": team_of(i), "kind": "bot", "difficulty": s["difficulty"],
					"name": "%s bot" % str(s["difficulty"]).capitalize(), "families": bot_loadout(str(s["difficulty"]), i, seed)})
	return out


## A bot's families. Bots cannot draw, so they leave player-made families
## alone. Those whose policy says "starters" bring what a new player owns:
## the starters and one family for sale. The others draw every one.
func bot_loadout(difficulty: String, slot: int, seed: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 31 + slot
	var pool: Array = catalog.families.filter(func(f): return not catalog.progression["player_made"].has(f))
	var out: Array = []
	if seed == 0 or str(catalog.ai.get(difficulty, {}).get("loadout", "starters")) != "random":
		out = catalog.progression["starters"].duplicate()
		pool = pool.filter(func(f): return catalog.progression["prices"].has(f))
	while out.size() < int(catalog.progression["loadout_size"]) and not pool.is_empty():
		out.append(pool.pop_at(rng.randi_range(0, pool.size() - 1)))
	return out


## Plain data for the network (clients show it read-only).
func to_dict() -> Dictionary:
	return {"slots": slots.duplicate(true), "map": map_id, "time_limit_minutes": time_limit_minutes,
		"draft": draft, "monsters": monsters, "mode": mode, "wave_level": wave_level, "wave_count": wave_count,
		"skins": skins.duplicate(true), "skin_votes": skin_votes.duplicate()}


func from_dict(d: Dictionary) -> void:
	slots = d.get("slots", slots).duplicate(true)
	map_id = str(d.get("map", map_id))
	time_limit_minutes = int(d.get("time_limit_minutes", time_limit_minutes))
	mode = str(d.get("mode", mode))
	wave_level = str(d.get("wave_level", wave_level))
	wave_count = int(d.get("wave_count", wave_count))
	monsters = bool(d.get("monsters", monsters))
	draft = bool(d.get("draft", draft))
	skins = d.get("skins", skins).duplicate(true)
	skin_votes = d.get("skin_votes", skin_votes).duplicate()
