## The one authoritative match simulation (GDD sections 3-8, 13, 18).
##
## Used unchanged by the multiplayer host, offline Singleplayer, a client's
## replay verifier and the automated tests. It has no nodes, no floats, no
## wall clock and no randomness outside its own seeded stream, so the same
## settings plus the same command log always give the same state hash.
##
## Coordinates: a unit has `pos` along the route and `lat` across the lane,
## both in integer map units (200 per tile). Team 0's stronghold gate is at
## pos 0 and team 1's at the route length; lat 0 is the lane's centerline.
## Units have round bodies and never overlap (no stacking).
extends RefCounted

const OUTCOME_WIN := "win"
const OUTCOME_DRAW := "draw"
const LEAD := "lead"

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
			"badges": {},
			"builders": [{"id": LEAD, "family": "", "spot": plot_spot(int(eco["lead_builder_start_plot"])), "job": {}}],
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


func plot_spot(plot: int) -> Array:
	var cols := int(catalog.economy["yard_columns"])
	return [(plot - 1) % cols, int((plot - 1) / cols)]


func plot_count() -> int:
	return int(catalog.economy["yard_columns"]) * int(catalog.economy["yard_rows"])


## Every grid spot a worker may stand on: the plots plus extra work spots.
func work_spots() -> Array:
	var out: Array = []
	for plot in range(1, plot_count() + 1):
		out.append(plot_spot(plot))
	for w in catalog.economy["work_spots"]:
		out.append(w.duplicate())
	return out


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


func builder(s: Dictionary, builder_id: String) -> Dictionary:
	for b in s.get("builders", []):
		if b["id"] == builder_id:
			return b
	return {}


func lead_builder(s: Dictionary) -> Dictionary:
	return builder(s, LEAD)


func producer(id: int) -> Dictionary:
	for p in state["producers"]:
		if int(p["id"]) == id:
			return p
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


# --- rule queries shared with the UI and bots --------------------------------

## True when the plot has neither a building nor a construction reservation.
func plot_is_free(seat_id: int, plot: int) -> bool:
	for p in state["producers"]:
		if p["seat"] == seat_id and p["plot"] == plot:
			return false
	for b in seat(seat_id).get("builders", []):
		var job: Dictionary = b["job"]
		if job.get("kind", "") == "construct" and int(job["plot"]) == plot:
			return false
	return true


## True when this seat's specialist for `family` has finished recruitment.
func has_specialist(s: Dictionary, family: String) -> bool:
	return not builder(s, family).is_empty()


func recruit_pending(s: Dictionary, family: String) -> bool:
	for b in s["builders"]:
		var job: Dictionary = b["job"]
		if job.get("kind", "") == "recruit" and job["family"] == family:
			return true
	return false


## Reason the given worker cannot build this workshop now, or "" if it can.
## Ignores the plot, money and whether the worker is busy.
func build_block_reason(s: Dictionary, builder_id: String, building_id: String) -> String:
	if not catalog.buildings.has(building_id):
		return "unknown_building"
	var b: Dictionary = catalog.buildings[building_id]
	var w := builder(s, builder_id)
	if w.is_empty():
		return "unknown_builder"
	if b["needs_badges"]:
		for f in b["families"]:
			if not s["badges"].has(f):
				return "needs_badges"
	if builder_id == LEAD:
		return "" if b["builders"].has("lead") else "needs_specialist"
	if b["builders"].has("family") and b["families"].has(w["family"]):
		return ""
	return "wrong_specialist"


## Reason this producer cannot take the upgrade to `to_unit` now, or "".
## Ignores money. A full unit cap or a busy worker never blocks (GDD 4).
func upgrade_block_reason(s: Dictionary, p: Dictionary, to_unit: String) -> String:
	if p.is_empty() or int(p["seat"]) != int(s["seat"]):
		return "not_owner"
	if not p["upgrade"].is_empty():
		return "upgrade_pending"
	var b: Dictionary = catalog.buildings[p["building"]]
	if not b["tree"].get(p["unit"], []).has(to_unit):
		return "bad_branch"
	var to_tier := int(p["tier"]) + 1
	if b["tier_needs_specialists"].has(to_tier):
		for f in b["families"]:
			if not has_specialist(s, f):
				return "needs_specialist"
	return ""


func upgrade_price(p: Dictionary) -> int:
	var rule: Dictionary = catalog.upgrade_rule(p["building"], int(p["tier"]) + 1)
	return int(rule.get("cost", 0))


func _scaled(amount: int, ratio: Array) -> int:
	return int(amount * int(ratio[0]) / int(ratio[1]))


## Refund for canceling this worker's job on tick `t` (GDD 3).
func cancel_refund(job: Dictionary, t: int) -> int:
	if job.get("kind", "") == "move" or job.is_empty():
		return 0
	if t < int(job["arrive_tick"]):
		return int(job["price"])
	return _scaled(int(job["price"]), catalog.economy["cancel_refund"])


func cancel_upgrade_refund(p: Dictionary) -> int:
	if p["upgrade"].is_empty():
		return 0
	return _scaled(int(p["upgrade"]["price"]), catalog.economy["cancel_refund"])


func sale_refund(p: Dictionary) -> int:
	return _scaled(int(p["spent"]), catalog.economy["sale_refund"])


# --- worker walking ------------------------------------------------------------

## The grid spot after `n` steps from `from` toward `to`, horizontal first.
static func spot_on_path(from: Array, to: Array, n: int) -> Array:
	var dx := int(to[0]) - int(from[0])
	var dy := int(to[1]) - int(from[1])
	var hx := mini(n, absi(dx))
	var x := int(from[0]) + signi(dx) * hx
	var vy := mini(maxi(n - hx, 0), absi(dy))
	var y := int(from[1]) + signi(dy) * vy
	return [x, y]


static func path_steps(from: Array, to: Array) -> int:
	return absi(int(to[0]) - int(from[0])) + absi(int(to[1]) - int(from[1]))


## Where a worker stands for planning a new job on tick `t`, and the tick it
## gets there. A walking, unassigned worker is redirected at its next grid
## center (GDD 3).
func _origin_for_new_job(w: Dictionary, t: int) -> Array:
	var job: Dictionary = w["job"]
	if job.get("kind", "") != "move":
		return [w["spot"].duplicate(), t]
	var k := int(catalog.economy["ticks_per_builder_step"])
	var elapsed := maxi(t - int(job["depart_tick"]), 0)
	var n := mini(int((elapsed + k - 1) / k), path_steps(job["from"], job["to"]))
	return [spot_on_path(job["from"], job["to"], n), maxi(int(job["depart_tick"]) + n * k, t)]


func _walk_job(kind: String, from: Array, depart: int, to: Array) -> Dictionary:
	var k := int(catalog.economy["ticks_per_builder_step"])
	return {"kind": kind, "from": from.duplicate(), "to": to.duplicate(), "depart_tick": depart,
		"arrive_tick": depart + path_steps(from, to) * k}


# --- phase 1: income and finished jobs ---------------------------------------

func _phase_timers(t: int) -> void:
	var eco: Dictionary = catalog.economy
	var every := int(eco["income_every_ticks"])
	if t > 0 and t % every == 0:
		for s in state["seats"]:
			s["coins"] += int(eco["income_coins"])
	for s in state["seats"]:
		for w in s["builders"].duplicate():
			var job: Dictionary = w["job"]
			if job.is_empty():
				continue
			if t >= int(job["arrive_tick"]):
				w["spot"] = job["to"].duplicate()
			match str(job["kind"]):
				"move":
					if t >= int(job["arrive_tick"]):
						w["job"] = {}
				"construct":
					if t == int(job["finish_tick"]):
						_complete_construction(s, job, t)
						w["job"] = {}
				"recruit":
					if t == int(job["finish_tick"]):
						s["builders"].append({"id": job["family"], "family": job["family"], "spot": w["spot"].duplicate(), "job": {}})
						events.append({"type": "hired", "seat": s["seat"], "family": job["family"]})
						w["job"] = {}
	for p in state["producers"]:
		var up: Dictionary = p["upgrade"]
		if not up.is_empty() and t == int(up["finish_tick"]):
			_complete_upgrade(p, t)


func _complete_construction(s: Dictionary, job: Dictionary, t: int) -> void:
	var b: Dictionary = catalog.buildings[job["building"]]
	var id := _new_id()
	# First full cycle begins on the completion tick (GDD 4).
	state["producers"].append({
		"id": id,
		"seat": s["seat"],
		"plot": int(job["plot"]),
		"building": job["building"],
		"unit": b["root"],
		"tier": 1,
		"spent": int(job["price"]),
		"cycle_start": t,
		"due_tick": t + int(b["launch_ticks"]),
		"waiting": false,
		"upgrade": {},
	})
	events.append({"type": "built", "seat": s["seat"], "plot": job["plot"], "building": job["building"], "producer": id})


## The building and its unlaunched output change together; elapsed work and
## the due tick stay as they are (GDD 4).
func _complete_upgrade(p: Dictionary, t: int) -> void:
	var up: Dictionary = p["upgrade"]
	p["unit"] = up["to"]
	p["tier"] = int(p["tier"]) + 1
	p["spent"] = int(p["spent"]) + int(up["price"])
	p["upgrade"] = {}
	events.append({"type": "upgraded", "seat": p["seat"], "producer": p["id"], "unit": p["unit"], "tier": p["tier"], "tick": t})
	var b: Dictionary = catalog.buildings[p["building"]]
	if int(b["earns_badge_at_tier"]) == int(p["tier"]):
		var s := seat(int(p["seat"]))
		for f in b["families"]:
			if not s["badges"].has(f):
				s["badges"][f] = t
				events.append({"type": "badge", "seat": s["seat"], "family": f})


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
			events.append({"type": "rejected", "seat": int(cmd.get("seat", -1)), "seq": int(cmd.get("seq", -1)), "cmd": str(cmd.get("type", "")), "reason": reason})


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
		"recruit":
			return _cmd_recruit(s, cmd, t)
		"move":
			return _cmd_move(s, cmd, t)
		"cancel_job":
			return _cmd_cancel_job(s, cmd, t)
		"upgrade":
			return _cmd_upgrade(s, cmd, t)
		"cancel_upgrade":
			return _cmd_cancel_upgrade(s, cmd)
		"sell":
			return _cmd_sell(s, cmd)
		_:
			return "unknown_command"


func _idle_worker(s: Dictionary, builder_id: String) -> Array:
	var w := builder(s, builder_id)
	if w.is_empty():
		return [{}, "unknown_builder"]
	var kind := str(w["job"].get("kind", ""))
	if kind != "" and kind != "move":
		return [w, "builder_busy"]
	return [w, ""]


func _cmd_build(s: Dictionary, cmd: Dictionary, t: int) -> String:
	var bid := str(cmd.get("building", ""))
	var builder_id := str(cmd.get("builder", LEAD))
	var why := build_block_reason(s, builder_id, bid)
	if why != "":
		return why
	var b: Dictionary = catalog.buildings[bid]
	var plot := int(cmd.get("plot", 0))
	if plot < 1 or plot > plot_count():
		return "bad_plot"
	if not plot_is_free(s["seat"], plot):
		return "plot_taken"
	var got := _idle_worker(s, builder_id)
	if got[1] != "":
		return got[1]
	var w: Dictionary = got[0]
	var price := int(b["build_cost"])
	if int(s["coins"]) < price:
		return "not_enough_coins"
	s["coins"] -= price
	var origin := _origin_for_new_job(w, t)
	var job := _walk_job("construct", origin[0], origin[1], plot_spot(plot))
	job["building"] = bid
	job["plot"] = plot
	job["price"] = price
	job["start_tick"] = t
	job["finish_tick"] = int(job["arrive_tick"]) + int(b["build_ticks"])
	w["job"] = job
	w["spot"] = origin[0].duplicate()
	if int(job["arrive_tick"]) <= t:
		w["spot"] = job["to"].duplicate()
	events.append({"type": "build_started", "seat": s["seat"], "plot": plot, "building": bid, "builder": builder_id})
	return ""


func _cmd_recruit(s: Dictionary, cmd: Dictionary, t: int) -> String:
	var family := str(cmd.get("family", ""))
	if not catalog.specialists.has(family):
		return "unknown_family"
	if not s["badges"].has(family):
		return "needs_badge"
	if has_specialist(s, family) or recruit_pending(s, family):
		return "already_hired"
	var got := _idle_worker(s, LEAD)
	if got[1] != "":
		return got[1]
	var w: Dictionary = got[0]
	var rule: Dictionary = catalog.specialists[family]
	if int(s["coins"]) < int(rule["cost"]):
		return "not_enough_coins"
	s["coins"] -= int(rule["cost"])
	# Hire at the current grid spot: a walking worker stops at its next center.
	var origin := _origin_for_new_job(w, t)
	var job := _walk_job("recruit", origin[0], origin[1], origin[0])
	job["family"] = family
	job["price"] = int(rule["cost"])
	job["start_tick"] = t
	job["finish_tick"] = int(job["arrive_tick"]) + int(rule["ticks"])
	w["job"] = job
	w["spot"] = origin[0].duplicate()
	events.append({"type": "recruit_started", "seat": s["seat"], "family": family})
	return ""


func _cmd_move(s: Dictionary, cmd: Dictionary, t: int) -> String:
	var got := _idle_worker(s, str(cmd.get("builder", LEAD)))
	if got[1] != "":
		return got[1]
	var w: Dictionary = got[0]
	var raw = cmd.get("spot", [])
	if typeof(raw) != TYPE_ARRAY or raw.size() != 2:
		return "bad_spot"
	var to := [int(raw[0]), int(raw[1])]
	if not work_spots().has(to):
		return "bad_spot"
	var origin := _origin_for_new_job(w, t)
	w["spot"] = origin[0].duplicate()
	if origin[0] == to:
		w["job"] = {}
		return ""
	w["job"] = _walk_job("move", origin[0], origin[1], to)
	return ""


func _cmd_cancel_job(s: Dictionary, cmd: Dictionary, t: int) -> String:
	var w := builder(s, str(cmd.get("builder", LEAD)))
	if w.is_empty():
		return "unknown_builder"
	var job: Dictionary = w["job"]
	if job.is_empty():
		return "no_job"
	var refund := cancel_refund(job, t)
	s["coins"] += refund
	# A worker still walking stops at its next grid center.
	w["spot"] = _origin_for_new_job({"job": _walk_job("move", job["from"], int(job["depart_tick"]), job["to"]), "spot": w["spot"]}, t)[0]
	w["job"] = {}
	events.append({"type": "job_canceled", "seat": s["seat"], "builder": w["id"], "kind": job["kind"], "refund": refund})
	return ""


func _cmd_upgrade(s: Dictionary, cmd: Dictionary, t: int) -> String:
	var p := producer(int(cmd.get("producer", -1)))
	var to_unit := str(cmd.get("to", ""))
	var why := upgrade_block_reason(s, p, to_unit)
	if why != "":
		return why
	var rule: Dictionary = catalog.upgrade_rule(p["building"], int(p["tier"]) + 1)
	if rule.is_empty():
		return "bad_branch"
	var price := int(rule["cost"])
	if int(s["coins"]) < price:
		return "not_enough_coins"
	s["coins"] -= price
	p["upgrade"] = {"to": to_unit, "price": price, "start_tick": t, "finish_tick": t + int(rule["ticks"])}
	events.append({"type": "upgrade_started", "seat": s["seat"], "producer": p["id"], "to": to_unit})
	return ""


func _cmd_cancel_upgrade(s: Dictionary, cmd: Dictionary) -> String:
	var p := producer(int(cmd.get("producer", -1)))
	if p.is_empty() or int(p["seat"]) != int(s["seat"]):
		return "not_owner"
	if p["upgrade"].is_empty():
		return "no_upgrade"
	var refund := cancel_upgrade_refund(p)
	s["coins"] += refund
	p["upgrade"] = {}
	events.append({"type": "upgrade_canceled", "seat": s["seat"], "producer": p["id"], "refund": refund})
	return ""


func _cmd_sell(s: Dictionary, cmd: Dictionary) -> String:
	var p := producer(int(cmd.get("producer", -1)))
	if p.is_empty() or int(p["seat"]) != int(s["seat"]):
		return "not_owner"
	if not p["upgrade"].is_empty():
		return "upgrade_pending"
	var refund := sale_refund(p)
	s["coins"] += refund
	state["producers"].erase(p)
	events.append({"type": "sold", "seat": s["seat"], "producer": p["id"], "plot": p["plot"], "refund": refund})
	return ""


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
	var unit_id: String = p["unit"]
	var stats: Dictionary = catalog.units[unit_id]
	var s := seat(p["seat"])
	var team := int(s["team"])
	var rally := int(map["rally_behind_units"])
	var dir := 1 if team == 0 else -1
	var spawn := _free_spawn(-rally if team == 0 else int(map["length_units"]) + rally, dir)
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
		"pos": spawn[0],
		"lat": spawn[1],
		"hp": int(stats["hp"]),
		"ready_tick": t,
	})
	# Next cycle is scheduled from the actual release.
	p["cycle_start"] = t
	p["due_tick"] = t + int(b["launch_ticks"])
	p["waiting"] = false
	events.append({"type": "launch", "unit": id, "unit_type": unit_id, "seat": p["seat"], "team": team, "tier": p["tier"]})


## First free body-sized slot at the rally point: across the lane first,
## then one row further back, so new troops never appear on top of others.
func _free_spawn(rally_pos: int, dir: int) -> Array:
	var r := int(catalog.economy["unit_body_radius_units"])
	var gap := 2 * r + 10
	var half := int(map["lane_half_width_units"]) - r
	for row in 8:
		var pos := rally_pos - dir * row * gap
		var lat := 0
		var k := 0
		while absi(lat) <= half:
			if _point_free(pos, lat, -1):
				return [pos, lat]
			k += 1
			lat = ((k + 1) / 2) * gap * (1 if k % 2 == 1 else -1)
	return [rally_pos, 0]


func _point_free(pos: int, lat: int, ignore_id: int) -> bool:
	var r := int(catalog.economy["unit_body_radius_units"])
	var min_d2 := 4 * r * r
	for u in state["units"]:
		if u["id"] == ignore_id:
			continue
		var dx := int(u["pos"]) - pos
		var dy := int(u["lat"]) - lat
		if dx * dx + dy * dy < min_d2:
			return false
	return true


# --- phase 3: targeting, movement and attacks ------------------------------

## Integer square root (floor), so distances never use floats.
static func isqrt(n: int) -> int:
	if n <= 0:
		return 0
	var x := n
	var y := (x + 1) / 2
	while y < x:
		x = y
		y = (x + n / x) / 2
	return x


## Squared distance from a point to the enemy stronghold's square footprint.
func _stronghold_d2(team_of_stronghold: int, pos: int, lat: int) -> int:
	var sh: Dictionary = state["strongholds"][team_of_stronghold]
	var half := int(catalog.defenses["stronghold_half_units"])
	var dx := maxi(absi(pos - int(sh["pos"])) - half, 0)
	var dy := maxi(absi(lat) - half, 0)
	return dx * dx + dy * dy


func _phase_combat(t: int) -> void:
	var units: Array = state["units"]
	var n := units.size()
	# Read every target from the same start-of-tick positions.
	var px := PackedInt64Array()
	var py := PackedInt64Array()
	px.resize(n)
	py.resize(n)
	for i in n:
		px[i] = int(units[i]["pos"])
		py[i] = int(units[i]["lat"])
	var hits_on_units := {}      # unit id -> total damage
	var hits_on_strongholds := {0: 0, 1: 0}
	var intents := {}            # unit index -> [dx, dy] wanted this tick
	var sight := int(catalog.economy["unit_sight_units"])
	var sight2 := sight * sight
	var splash_r := int(catalog.damage["splash_radius_units"])
	var splash_r2 := splash_r * splash_r
	var splash_n := int(catalog.damage["splash_extra_targets"])
	for i in n:
		var u: Dictionary = units[i]
		var stats: Dictionary = catalog.units[u["unit"]]
		var team := int(u["team"])
		var reach := int(stats["reach_units"])
		var reach2 := reach * reach
		# Nearest enemy troop in reach and nearest in sight; ties by lowest id.
		var target := -1
		var best := 1 << 62
		var seen := -1
		var seen_best := 1 << 62
		for j in n:
			if units[j]["team"] == team:
				continue
			var dx := px[j] - px[i]
			var dy := py[j] - py[i]
			var d2 := dx * dx + dy * dy
			if d2 <= reach2 and d2 < best:
				best = d2
				target = j
			if d2 <= sight2 and d2 < seen_best:
				seen_best = d2
				seen = j
		var foe := 1 - team
		var sh_in_reach := _stronghold_exposed(foe) and _stronghold_d2(foe, px[i], py[i]) <= reach2
		var hit_sh := false
		if stats["targeting"] == "objective_first":
			hit_sh = sh_in_reach
		else:
			hit_sh = target == -1 and sh_in_reach
		if hit_sh or target != -1:
			# Hold position for a valid target, even while reloading.
			if t >= int(u["ready_tick"]):
				u["ready_tick"] = t + int(stats["gap_ticks"])
				if hit_sh:
					var dmg_s: int = catalog.hit_damage(stats, catalog.defenses["stronghold"]["armor"], 0, int(stats["structure_multiplier"]))
					hits_on_strongholds[foe] += dmg_s
					events.append({"type": "attack_structure", "from": u["id"], "team": foe, "damage": dmg_s})
				else:
					var victims: Array = [target]
					if stats["splash"]:
						victims.append_array(_splash_targets(units, px, py, target, team, splash_r2, splash_n))
					for j in victims:
						var tgt: Dictionary = units[j]
						var ts: Dictionary = catalog.units[tgt["unit"]]
						var dmg: int = catalog.hit_damage(stats, ts["armor"], int(ts["padding"]), 1, stats["pursuit"] and ts["ranged"])
						hits_on_units[tgt["id"]] = int(hits_on_units.get(tgt["id"], 0)) + dmg
						events.append({"type": "attack", "from": u["id"], "to": tgt["id"], "damage": dmg, "splash": j != target})
			continue
		# No target: head for the nearest enemy in sight, else the objective.
		var goal := Vector2i()
		if seen != -1 and stats["targeting"] != "objective_first":
			goal = Vector2i(px[seen], py[seen])
		else:
			var sh: Dictionary = state["strongholds"][foe]
			var half := int(catalog.defenses["stronghold_half_units"])
			var front := int(sh["pos"]) - (1 if team == 0 else -1) * half
			goal = Vector2i(front, clampi(py[i], -half, half))
		intents[i] = [goal.x - px[i], goal.y - py[i]]
	_resolve_movement(units, intents)
	for u in units:
		if hits_on_units.has(u["id"]):
			u["hp"] = int(u["hp"]) - int(hits_on_units[u["id"]])
	for team in [0, 1]:
		if hits_on_strongholds[team] > 0:
			var sh: Dictionary = state["strongholds"][team]
			sh["hp"] = maxi(int(sh["hp"]) - int(hits_on_strongholds[team]), 0)


## Up to `count` other enemies within the splash radius of the primary
## target, nearest first, ties by id. Structures never take splash.
func _splash_targets(units: Array, px: PackedInt64Array, py: PackedInt64Array, primary: int, team: int, r2: int, count: int) -> Array:
	var cands: Array = []
	for j in units.size():
		if j == primary or units[j]["team"] == team:
			continue
		var dx := px[j] - px[primary]
		var dy := py[j] - py[primary]
		var d2 := dx * dx + dy * dy
		if d2 <= r2:
			cands.append([d2, int(units[j]["id"]), j])
	cands.sort()
	var out: Array = []
	for c in cands.slice(0, count):
		out.append(c[2])
	return out


## Move every unit that wants to move, in launch order, against the
## positions of units that already moved this tick. Bodies never overlap:
## a blocked unit tries to sidestep at 45 and 90 degrees, else holds.
func _resolve_movement(units: Array, intents: Dictionary) -> void:
	var r := int(catalog.economy["unit_body_radius_units"])
	var half_lane := int(map["lane_half_width_units"]) - r
	var length := int(map["length_units"])
	for i in units.size():
		if not intents.has(i):
			continue
		var u: Dictionary = units[i]
		var speed := int(catalog.units[u["unit"]]["speed_units_per_tick"])
		var want: Array = intents[i]
		var dist := isqrt(int(want[0]) * int(want[0]) + int(want[1]) * int(want[1]))
		if dist == 0:
			continue
		var step := mini(speed, dist)
		var vx := int(int(want[0]) * step / dist)
		var vy := int(int(want[1]) * step / dist)
		var side := 1 if int(u["id"]) % 2 == 0 else -1
		var tries := [
			[vx, vy],
			[(vx - side * vy) * 707 / 1000, (side * vx + vy) * 707 / 1000],
			[(vx + side * vy) * 707 / 1000, (-side * vx + vy) * 707 / 1000],
			[-side * vy, side * vx],
			[side * vy, -side * vx],
		]
		for tr in tries:
			if tr[0] == 0 and tr[1] == 0:
				continue
			var nx := int(u["pos"]) + int(tr[0])
			var ny := clampi(int(u["lat"]) + int(tr[1]), -half_lane, half_lane)
			# Never walk past the enemy stronghold's line.
			if int(u["team"]) == 0:
				nx = mini(nx, length)
			else:
				nx = maxi(nx, 0)
			if _can_stand(u, nx, ny, r):
				u["pos"] = nx
				u["lat"] = ny
				break


func _can_stand(u: Dictionary, nx: int, ny: int, r: int) -> bool:
	var min_d2 := 4 * r * r
	var foe := 1 - int(u["team"])
	if _stronghold_d2(foe, nx, ny) < r * r and _stronghold_d2(foe, nx, ny) < _stronghold_d2(foe, int(u["pos"]), int(u["lat"])):
		return false
	for o in state["units"]:
		if o["id"] == u["id"]:
			continue
		var dx := int(o["pos"]) - nx
		var dy := int(o["lat"]) - ny
		var d2 := dx * dx + dy * dy
		if d2 >= min_d2:
			continue
		# Already overlapping (for example spawned on top): allow separating.
		var ox := int(o["pos"]) - int(u["pos"])
		var oy := int(o["lat"]) - int(u["lat"])
		if d2 <= ox * ox + oy * oy:
			return false
	return true


## Stage 2 has no guard towers, so the stronghold is always exposed.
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
