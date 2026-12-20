## The one authoritative match simulation (GDD sections 3, 4, 13, 18).
##
## Used unchanged by the multiplayer host, offline Singleplayer, a client's
## replay verifier and the automated tests. It has no nodes, no floats, no
## wall clock and no randomness outside its own seeded stream, so the same
## settings plus the same command log always give the same state hash.
##
## Coordinates: a unit's position is a single integer `pos` along the route,
## in map units (200 per tile). Team 0's stronghold gate is at 0 and team 1's
## at the route length. Team 0 advances toward +pos, team 1 toward -pos.
extends RefCounted

const OUTCOME_WIN := "win"
const OUTCOME_DRAW := "draw"

var catalog: RefCounted
var settings: Dictionary
var map: Dictionary
## Everything that defines the match. Hashed for result checks.
var state: Dictionary = {}
## tick -> Array of commands waiting to be processed on that tick.
var pending: Dictionary = {}
## Every command handed to the simulation, in processing order. Replaying
## this list against the same settings reproduces the match exactly.
var command_log: Array = []
## Events produced by the most recent step (launches, rejections, deaths...).
var events: Array = []


func _init(p_catalog: RefCounted, p_settings: Dictionary) -> void:
	catalog = p_catalog
	settings = p_settings.duplicate(true)
	map = catalog.maps[settings.get("map", "straight")]
	_init_state()


# --- setup ---------------------------------------------------------------

func _init_state() -> void:
	var eco: Dictionary = catalog.economy
	var seats: Array = []
	var team_counts := [0, 0]
	for s in settings["seats"]:
		team_counts[int(s["team"])] += 1
		seats.append({
			"seat": int(s["seat"]),
			"team": int(s["team"]),
			"kind": str(s.get("kind", "human")),
			"coins": int(eco["start_coins"]),
			"last_seq": -1,
			"builder": {"spot": _plot_spot(int(eco["lead_builder_start_plot"])), "job": {}},
		})
	seats.sort_custom(func(a, b): return a["seat"] < b["seat"])
	# N is the larger starting team's seat count (GDD 11). Never changes.
	var n := maxi(maxi(team_counts[0], team_counts[1]), 1)
	var sh_hp := int(catalog.defenses["stronghold"]["hp_per_seat_count"]) * n
	var limit_minutes := int(settings.get("time_limit_minutes", 0))
	state = {
		"tick": 0,
		"next_id": 1,
		"n": n,
		"time_limit_ticks": limit_minutes * 60 * catalog.tps,
		"result": {},
		"seats": seats,
		"producers": [],
		"units": [],
		"strongholds": [
			{"team": 0, "hp": sh_hp, "max_hp": sh_hp, "pos": 0},
			{"team": 1, "hp": sh_hp, "max_hp": sh_hp, "pos": int(map["length_units"])},
		],
		"rng": int(settings.get("seed", 1)) & 0x7fffffff,
	}


func _plot_spot(plot: int) -> Array:
	var cols := int(catalog.economy["yard_columns"])
	return [(plot - 1) % cols, int((plot - 1) / cols)]


func plot_count() -> int:
	return int(catalog.economy["yard_columns"]) * int(catalog.economy["yard_rows"])


# --- public API ------------------------------------------------------------

## Number of the next tick that step() will process.
func current_tick() -> int:
	return int(state["tick"])


func is_over() -> bool:
	return not state["result"].is_empty()


func seat(seat_id: int) -> Dictionary:
	for s in state["seats"]:
		if s["seat"] == seat_id:
			return s
	return {}


## Queue a command for the next tick. Commands must carry `seat` and `seq`.
## Returns the tick it will be processed on.
func submit(cmd: Dictionary) -> int:
	var t := current_tick()
	queue_at(t, cmd)
	return t


## Queue a command for a specific future tick (used by replays).
func queue_at(tick: int, cmd: Dictionary) -> void:
	if tick < current_tick():
		push_error("Command queued for a past tick %d (now %d)" % [tick, current_tick()])
		return
	if not pending.has(tick):
		pending[tick] = []
	pending[tick].append(cmd.duplicate(true))


## Process exactly one tick in the GDD section 18 order.
func step() -> void:
	events = []
	if is_over():
		return
	var t := current_tick()
	_phase_timers(t)
	_phase_commands(t)
	_phase_launches(t)
	_phase_combat(t)
	_phase_cleanup(t)
	state["tick"] = t + 1


## Advance until current_tick() == tick (or the match ends).
func run_until(tick: int) -> void:
	while current_tick() < tick and not is_over():
		step()


## Deterministic fingerprint of the match state.
func state_hash() -> String:
	return JSON.stringify(state, "", true).sha256_text().substr(0, 16)


func snapshot() -> Dictionary:
	return state.duplicate(true)


# --- phase 1: income and finished jobs ---------------------------------------

func _phase_timers(t: int) -> void:
	var eco: Dictionary = catalog.economy
	var every := int(eco["income_every_ticks"])
	if t > 0 and t % every == 0:
		for s in state["seats"]:
			s["coins"] += int(eco["income_coins"])
	for s in state["seats"]:
		var job: Dictionary = s["builder"]["job"]
		if job.is_empty():
			continue
		if t >= int(job["arrive_tick"]):
			s["builder"]["spot"] = _plot_spot(int(job["plot"]))
		if job["kind"] == "construct" and t == int(job["finish_tick"]):
			_complete_construction(s, job, t)
			s["builder"]["job"] = {}


func _complete_construction(s: Dictionary, job: Dictionary, t: int) -> void:
	var b: Dictionary = catalog.buildings[job["building"]]
	var id := _new_id()
	# First full cycle begins on the completion tick (GDD 4).
	state["producers"].append({
		"id": id,
		"seat": s["seat"],
		"plot": int(job["plot"]),
		"building": job["building"],
		"tier": 1,
		"cycle_start": t,
		"due_tick": t + int(b["launch_ticks"]),
		"waiting": false,
	})
	events.append({"type": "built", "seat": s["seat"], "plot": job["plot"], "building": job["building"], "producer": id})


# --- phase 2: commands, then due launches ----------------------------------

func _phase_commands(t: int) -> void:
	if not pending.has(t):
		return
	var cmds: Array = pending[t]
	pending.erase(t)
	cmds.sort_custom(func(a, b):
		if int(a.get("seat", -1)) != int(b.get("seat", -1)):
			return int(a.get("seat", -1)) < int(b.get("seat", -1))
		return int(a.get("seq", -1)) < int(b.get("seq", -1)))
	for cmd in cmds:
		command_log.append({"tick": t, "cmd": cmd})
		var reason := _apply_command(cmd, t)
		if reason != "":
			events.append({"type": "rejected", "seat": int(cmd.get("seat", -1)), "seq": int(cmd.get("seq", -1)), "reason": reason})


func _apply_command(cmd: Dictionary, t: int) -> String:
	var s := seat(int(cmd.get("seat", -1)))
	if s.is_empty():
		return "unknown_seat"
	var seq := int(cmd.get("seq", -1))
	if seq <= int(s["last_seq"]):
		return "duplicate_sequence"
	s["last_seq"] = seq
	match str(cmd.get("type", "")):
		"build":
			return _cmd_build(s, cmd, t)
		_:
			return "unknown_command"


func _cmd_build(s: Dictionary, cmd: Dictionary, t: int) -> String:
	var bid := str(cmd.get("building", ""))
	if not catalog.buildings.has(bid):
		return "unknown_building"
	var b: Dictionary = catalog.buildings[bid]
	if b["builder"] != "lead":
		return "needs_specialist"
	var plot := int(cmd.get("plot", 0))
	if plot < 1 or plot > plot_count():
		return "bad_plot"
	if not plot_is_free(s["seat"], plot):
		return "plot_taken"
	if not s["builder"]["job"].is_empty():
		return "builder_busy"
	var price := int(b["build_cost"])
	if int(s["coins"]) < price:
		return "not_enough_coins"
	s["coins"] -= price
	var from: Array = s["builder"]["spot"]
	var to := _plot_spot(plot)
	var steps := absi(to[0] - from[0]) + absi(to[1] - from[1])
	var arrive := t + steps * int(catalog.economy["ticks_per_builder_step"])
	s["builder"]["job"] = {
		"kind": "construct",
		"building": bid,
		"plot": plot,
		"price": price,
		"from": from.duplicate(),
		"start_tick": t,
		"arrive_tick": arrive,
		"finish_tick": arrive + int(b["build_ticks"]),
	}
	if steps == 0:
		s["builder"]["spot"] = to
	events.append({"type": "build_started", "seat": s["seat"], "plot": plot, "building": bid})
	return ""


## True when the plot has neither a building nor a reserved job.
func plot_is_free(seat_id: int, plot: int) -> bool:
	for p in state["producers"]:
		if p["seat"] == seat_id and p["plot"] == plot:
			return false
	var s := seat(seat_id)
	var job: Dictionary = s["builder"]["job"]
	if not job.is_empty() and int(job.get("plot", 0)) == plot:
		return false
	return true


func live_units_of_seat(seat_id: int) -> int:
	var c := 0
	for u in state["units"]:
		if u["seat"] == seat_id:
			c += 1
	return c


func _phase_launches(t: int) -> void:
	var due: Array = []
	for p in state["producers"]:
		if int(p["due_tick"]) <= t:
			due.append(p)
	# Release by oldest due tick, then plot (GDD 18, Capacity).
	due.sort_custom(func(a, b):
		if a["due_tick"] != b["due_tick"]:
			return a["due_tick"] < b["due_tick"]
		if a["seat"] != b["seat"]:
			return a["seat"] < b["seat"]
		return a["plot"] < b["plot"])
	var cap := int(catalog.economy["combat_slots_per_seat"])
	for p in due:
		if live_units_of_seat(p["seat"]) >= cap:
			p["waiting"] = true
			continue
		_launch(p, t)


func _launch(p: Dictionary, t: int) -> void:
	var b: Dictionary = catalog.buildings[p["building"]]
	var unit_id: String = b["tiers"][int(p["tier"]) - 1]["unit"]
	var stats: Dictionary = catalog.units[unit_id]
	var s := seat(p["seat"])
	var team := int(s["team"])
	var rally := int(map["rally_behind_units"])
	var pos := -rally if team == 0 else int(map["length_units"]) + rally
	var id := _new_id()
	# Units belong to the team CPU; seat/producer/tier are attribution only.
	state["units"].append({
		"id": id,
		"team": team,
		"seat": p["seat"],
		"producer": p["id"],
		"unit": unit_id,
		"birth_tier": p["tier"],
		"launch_tick": t,
		"pos": pos,
		"hp": int(stats["hp"]),
		"ready_tick": t,
	})
	# Next cycle is scheduled from the actual release.
	p["cycle_start"] = t
	p["due_tick"] = t + int(b["launch_ticks"])
	p["waiting"] = false
	events.append({"type": "launch", "unit": id, "unit_type": unit_id, "seat": p["seat"], "team": team})


# --- phase 3: targeting, movement and attacks ------------------------------

func _phase_combat(t: int) -> void:
	var units: Array = state["units"]
	# Read every target from the same start-of-tick positions.
	var start_pos := {}
	for u in units:
		start_pos[u["id"]] = u["pos"]
	var hits_on_units := {}      # unit id -> total damage
	var hits_on_strongholds := {0: 0, 1: 0}
	var moves := {}
	for u in units:
		var stats: Dictionary = catalog.units[u["unit"]]
		var team := int(u["team"])
		var dir := 1 if team == 0 else -1
		var my_pos := int(start_pos[u["id"]])
		var reach := int(stats["reach_units"])
		# Nearest enemy troop in reach; ties by lowest id (launch order).
		var target_id := -1
		var best := 1 << 62
		var nearest_ahead := 1 << 62
		for e in units:
			if e["team"] == team:
				continue
			var d := absi(int(start_pos[e["id"]]) - my_pos)
			if d <= reach and (d < best or (d == best and e["id"] < target_id)):
				best = d
				target_id = e["id"]
			var ahead := (int(start_pos[e["id"]]) - my_pos) * dir
			if ahead >= 0 and ahead < nearest_ahead:
				nearest_ahead = ahead
		var enemy_sh: Dictionary = state["strongholds"][1 - team]
		var sh_dist := absi(int(enemy_sh["pos"]) - my_pos)
		var target_sh := target_id == -1 and sh_dist <= reach and _stronghold_exposed(1 - team)
		if target_id != -1 or target_sh:
			if t >= int(u["ready_tick"]):
				u["ready_tick"] = t + int(stats["gap_ticks"])
				if target_id != -1:
					var tgt := _unit_by_id(target_id)
					var ts: Dictionary = catalog.units[tgt["unit"]]
					var dmg: int = catalog.hit_damage(stats, ts["armor"], int(ts["padding"]))
					hits_on_units[target_id] = int(hits_on_units.get(target_id, 0)) + dmg
					events.append({"type": "attack", "from": u["id"], "to": target_id, "damage": dmg})
				else:
					var dmg_s: int = catalog.hit_damage(stats, catalog.defenses["stronghold"]["armor"], 0)
					hits_on_strongholds[1 - team] += dmg_s
					events.append({"type": "attack_structure", "from": u["id"], "team": 1 - team, "damage": dmg_s})
			continue
		# No target: advance, never past an enemy body or the enemy stronghold.
		var step := int(stats["speed_units_per_tick"])
		var limit := mini(nearest_ahead, sh_dist if (int(enemy_sh["pos"]) - my_pos) * dir >= 0 else 0)
		step = mini(step, maxi(limit, 0))
		moves[u["id"]] = my_pos + dir * step
	# Apply movement and all hits together.
	for u in units:
		if moves.has(u["id"]):
			u["pos"] = moves[u["id"]]
		if hits_on_units.has(u["id"]):
			u["hp"] = int(u["hp"]) - int(hits_on_units[u["id"]])
	for team in [0, 1]:
		if hits_on_strongholds[team] > 0:
			var sh: Dictionary = state["strongholds"][team]
			sh["hp"] = maxi(int(sh["hp"]) - int(hits_on_strongholds[team]), 0)


## Stage 1 has no guard towers, so the stronghold is always exposed.
## Stage 3 adds the outer, inner and guard objective order (GDD 12).
func _stronghold_exposed(_team: int) -> bool:
	return true


func _unit_by_id(id: int) -> Dictionary:
	for u in state["units"]:
		if u["id"] == id:
			return u
	return {}


# --- phase 4: removals and the result ----------------------------------------

func _phase_cleanup(t: int) -> void:
	var survivors: Array = []
	for u in state["units"]:
		if int(u["hp"]) > 0:
			survivors.append(u)
		else:
			events.append({"type": "death", "unit": u["id"], "team": u["team"]})
	state["units"] = survivors
	var lost := []
	for sh in state["strongholds"]:
		if int(sh["hp"]) <= 0:
			lost.append(int(sh["team"]))
	if lost.size() == 2:
		_finish({"outcome": OUTCOME_DRAW, "reason": "both_strongholds", "tick": t})
	elif lost.size() == 1:
		_finish({"outcome": OUTCOME_WIN, "winner_team": 1 - lost[0], "reason": "stronghold", "tick": t})
	elif int(state["time_limit_ticks"]) > 0 and t >= int(state["time_limit_ticks"]):
		_finish({"outcome": OUTCOME_DRAW, "reason": "time", "tick": t})


func _finish(result: Dictionary) -> void:
	state["result"] = result
	events.append({"type": "result", "result": result})


func _new_id() -> int:
	var id := int(state["next_id"])
	state["next_id"] = id + 1
	return id
