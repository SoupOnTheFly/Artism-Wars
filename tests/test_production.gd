## Stage 2 exit tests: GDD section 4 opening, section 23 clock, refund,
## cap and sale tests, the four roles of a family and order lists.
## Yard cell 13 is where the Artist starts; 14 is one cell away.
extends "res://tests/test_base.gd"

const START := 13
const NEXT := 14

var _seq := {}


func _cmd(sim: RefCounted, seat_id: int, cmd: Dictionary) -> void:
	_seq[seat_id] = int(_seq.get(seat_id, 0)) + 1
	var c := cmd.duplicate()
	c["seat"] = seat_id
	c["seq"] = _seq[seat_id]
	sim.submit(c)


## Strongholds made indestructible so production runs are never cut short.
func _fresh() -> RefCounted:
	_seq = {}
	var sim := new_sim()
	_tough(sim)
	return sim


func _tough(sim: RefCounted) -> void:
	for sh in sim.state["strongholds"]:
		sh["hp"] = 1 << 40
		sh["max_hp"] = 1 << 40


func _producer_on(sim: RefCounted, seat_id: int, plot: int) -> Dictionary:
	for p in sim.state["producers"]:
		if p["seat"] == seat_id and p["at"] == yard_at(sim, seat_id, plot):
			return p
	return {}


## Steps until just after `tick`, collecting launches (tick, unit, tier).
func _run_collect(sim: RefCounted, until_tick: int, out: Array) -> void:
	while sim.current_tick() <= until_tick and not sim.is_over():
		var t: int = sim.current_tick()
		sim.step()
		for e in sim.events:
			if e["type"] == "launch" and e["seat"] == 0:
				out.append([t, e["unit_type"]])


func _rejections(sim: RefCounted) -> Array:
	return sim.events.filter(func(e): return e["type"] == "rejected").map(func(e): return e["reason"])


## Tent at zero, Guard upgrade accepted on `upgrade_tick`.
func _opening(upgrade_tick: int) -> RefCounted:
	var sim := _fresh()
	_cmd(sim, 0, {"type": "build", "building": "army_tent", "at": yard_at(sim, 0, START)})
	sim.run_until(upgrade_tick)
	_cmd(sim, 0, {"type": "upgrade", "producer": _producer_on(sim, 0, START)["id"], "to": "guard"})
	return sim


# --- GDD 4: a reproducible opening ----------------------------------------------

func test_section4_upgrade_keeps_production_running() -> void:
	var sim := _opening(200)
	var launches: Array = []
	_run_collect(sim, 200, launches)
	eq(sim.seat(0)["coins"], 0, "spend 100 at 10 s leaves 0")
	_run_collect(sim, 240, launches)
	eq(sim.seat(0)["coins"], 4, "balance at 12 s")
	_run_collect(sim, 300, launches)
	eq(sim.seat(0)["coins"], 10, "balance at 15 s")
	var p := _producer_on(sim, 0, START)
	eq(p["unit"], "guard", "third unit became a Guard at 15 s")
	eq(p["due_tick"], 320, "promotion keeps the original deadline")
	_run_collect(sim, 320, launches)
	eq(sim.seat(0)["coins"], 12, "balance at 16 s")
	eq(sim.state["units"][0]["launch_tick"], 160, "first Scout at 8 s")
	eq(launches, [[240, "scout"], [320, "guard"]], "second Scout at 12, Guard at 16")
	var births: Array = sim.state["units"].map(func(u): return u["unit"])
	eq(births, ["scout", "scout", "guard"], "launched Scouts are unchanged")


func test_cancel_upgrade_at_14s() -> void:
	var sim := _opening(200)
	sim.run_until(280)
	var p := _producer_on(sim, 0, START)
	_cmd(sim, 0, {"type": "cancel_upgrade", "producer": p["id"]})
	_cmd(sim, 0, {"type": "cancel_upgrade", "producer": p["id"]})
	sim.step()
	eq(sim.seat(0)["coins"], 83, "refund 75 exactly once")
	eq(_rejections(sim), ["no_upgrade"], "second cancel is rejected")
	eq(sim.current_tick() - 1 - int(p["cycle_start"]), 40, "Scout keeps 50% progress")
	var launches: Array = []
	_run_collect(sim, 400, launches)
	eq(launches, [[320, "scout"], [400, "scout"]], "launches at 16 and repeats at 20")


func test_cancel_balance_at_16s() -> void:
	var sim := _opening(200)
	sim.run_until(280)
	_cmd(sim, 0, {"type": "cancel_upgrade", "producer": _producer_on(sim, 0, START)["id"]})
	sim.run_until(321)
	eq(sim.seat(0)["coins"], 87, "87 coins when the Scout launches at 16")


func test_expand_instead_at_10s() -> void:
	var sim := _fresh()
	_cmd(sim, 0, {"type": "build", "building": "army_tent", "at": yard_at(sim, 0, START)})
	sim.run_until(200)
	_cmd(sim, 0, {"type": "build", "building": "sketch_studio", "at": yard_at(sim, 0, NEXT)})
	var built := -1
	var launches: Array = []
	while sim.current_tick() <= 400:
		var t: int = sim.current_tick()
		sim.step()
		for e in sim.events:
			if e["type"] == "built" and e["at"] == yard_at(sim, 0, NEXT):
				built = t
			if e["type"] == "launch":
				launches.append([t, e["unit_type"]])
	# 13 ticks to walk one 2.5-tile cell, then 4 s of work and a 4 s cycle.
	eq(built, 293, "Studio finishes at 14.65 s")
	eq(launches.filter(func(l): return l[1] == "spark"), [[373, "spark"]], "Spark at 18.65 s")
	eq(launches.filter(func(l): return l[1] == "scout").size() + 1, 4, "four Scouts by 20 s (one before 10 s)")
	eq(sim.seat(0)["coins"], 40, "40 coins left at 20 s")


# --- GDD 23: production acceptance tests --------------------------------------

func test_free_launches_at_zero_coins() -> void:
	var sim := _opening(200)
	sim.run_until(241)
	eq(sim.seat(0)["coins"], 4, "4 at 12 s")
	sim.run_until(321)
	eq(sim.seat(0)["coins"], 12, "12 at 16 s")
	sim.run_until(1201)
	eq(sim.seat(0)["coins"], 100, "100 at 60 s")
	ok(sim.state["units"].size() >= 12, "units kept launching while broke")


func test_timing_boundary() -> void:
	var on_time := _opening(220)
	var a: Array = []
	_run_collect(on_time, 320, a)
	eq(a.back(), [320, "guard"], "upgrade begun at 11 s finishes before the 16 s release")
	var late := _opening(221)
	var b: Array = []
	_run_collect(late, 320, b)
	eq(b.back(), [320, "scout"], "one tick later the 16 s release is a Scout")
	var twice := _fresh()
	_cmd(twice, 0, {"type": "build", "building": "army_tent", "at": yard_at(twice, 0, START)})
	twice.run_until(220)
	var pid: int = _producer_on(twice, 0, START)["id"]
	_cmd(twice, 0, {"type": "upgrade", "producer": pid, "to": "guard"})
	_cmd(twice, 0, {"type": "upgrade", "producer": pid, "to": "breacher"})
	twice.step()
	eq(_rejections(twice), ["upgrade_pending"], "second input cannot charge twice")
	eq(twice.seat(0)["coins"], 160 - 80 + 22 - 100, "charged once")


func test_pure_army_captain_at_148s() -> void:
	# GDD 6 pure Army example and GDD 23 "Several launches".
	var sim := _opening(200)
	sim.run_until(1200)
	eq(sim.seat(0)["coins"], 98, "one tick before 60 s; the 60 s payday comes first on tick 1200")
	sim.run_until(2800)
	eq(sim.seat(0)["coins"], 100 + 160 - 2, "one tick before 140 s")
	var p := _producer_on(sim, 0, START)
	eq(p["due_tick"], 2800, "a Guard is due at 140 s")
	_cmd(sim, 0, {"type": "upgrade", "producer": p["id"], "to": "captain"})
	var launches: Array = []
	_run_collect(sim, 2960, launches)
	eq(launches, [[2800, "guard"], [2880, "guard"], [2960, "captain"]], "Guards at 140 and 144, Captain at 148")
	var guards: Array = sim.state["units"].filter(func(u): return u["unit"] == "guard" and u["birth_tier"] == 2)
	ok(guards.size() >= 2, "launched Guards keep their stats")
	eq(p["spent"], 80 + 100 + 160, "Tent, Guard and Captain total")


func test_full_cap_upgrade_then_release() -> void:
	var sim := _fresh()
	sim.state["troop_cap"] = 48   # a small cap keeps the scene short
	_cmd(sim, 0, {"type": "build", "building": "army_tent", "at": yard_at(sim, 0, START)})
	sim.run_until(150)
	for i in 48:
		sim.state["units"].append({"id": 10000 + i, "team": 0, "seat": 0, "producer": -1, "unit": "scout",
			"birth_tier": 1, "launch_tick": 0, "pos": -100000 - i * 200, "lat": 0, "hp": 120, "ready_tick": 0})
	sim.run_until(200)
	var p := _producer_on(sim, 0, START)
	ok(p["waiting"], "Ready, waiting for space")
	_cmd(sim, 0, {"type": "upgrade", "producer": p["id"], "to": "guard"})
	sim.run_until(301)
	eq(p["unit"], "guard", "upgrade converts the waiting output")
	eq(sim.live_units_of_seat(0), 48, "nothing launched at the cap")
	sim.state["units"].pop_back()
	var launches: Array = []
	_run_collect(sim, sim.current_tick(), launches)
	eq(launches.size(), 1, "exactly one unit released")
	eq(launches[0][1], "guard", "the released unit is promoted")
	_run_collect(sim, sim.current_tick() + 5, launches)
	eq(launches.size(), 1, "no burst banked while waiting")


func test_spawns_off_holds_one_troop() -> void:
	var sim := _fresh()
	_cmd(sim, 0, {"type": "build", "building": "army_tent", "at": yard_at(sim, 0, START)})
	sim.run_until(150)
	var p := _producer_on(sim, 0, START)
	var cycle := int(sim.catalog.buildings["army_tent"]["launch_ticks"])
	var due := int(p["due_tick"])
	_cmd(sim, 0, {"type": "set_spawns", "producer": p["id"], "on": false})
	var launches: Array = []
	_run_collect(sim, due + cycle * 3, launches)
	eq(launches.size(), 0, "nobody leaves while spawns are off")
	ok(p["waiting"], "one troop is finished and held")
	_cmd(sim, 0, {"type": "upgrade", "producer": p["id"], "to": "guard"})
	_run_collect(sim, due + cycle * 6, launches)
	eq(p["unit"], "guard", "upgrades go on")
	eq(launches.size(), 0, "still nobody")
	_cmd(sim, 0, {"type": "set_spawns", "producer": p["id"], "on": true})
	var on_at: int = sim.current_tick()
	_run_collect(sim, on_at + 5, launches)
	eq(launches, [[on_at, "guard"]], "the held troop leaves at once, and only that one")
	eq(int(p["due_tick"]), on_at + int(sim.catalog.buildings["army_tent"]["launch_ticks"]), "then a full cycle")


func test_spawns_off_leaves_the_cap_to_others() -> void:
	var sim := _fresh()
	_cmd(sim, 0, {"type": "build", "building": "army_tent", "at": yard_at(sim, 0, START)})
	sim.run_until(150)
	var a := _producer_on(sim, 0, START)
	var b: Dictionary = a.duplicate(true)
	b["id"] = 9000
	b["at"] = yard_at(sim, 0, NEXT)
	sim.state["producers"].append(b)
	sim.state["troop_cap"] = 1
	_cmd(sim, 0, {"type": "set_spawns", "producer": a["id"], "on": false})
	sim.run_until(int(a["due_tick"]) + 2)
	eq(sim.state["units"].filter(func(u): return u["seat"] == 0).map(func(u): return u["producer"]), [9000], "the only place goes to the painting that is on")


func test_spawn_switch_is_checked() -> void:
	var sim := _fresh()
	_cmd(sim, 0, {"type": "build", "building": "army_tent", "at": yard_at(sim, 0, START)})
	sim.run_until(150)
	var p := _producer_on(sim, 0, START)
	_cmd(sim, 1, {"type": "set_spawns", "producer": p["id"], "on": false})
	sim.step()
	eq(_rejections(sim), ["not_owner"], "not the enemy's painting")
	ok(not p["paused"], "it stays on")
	var others: Array = sim.catalog.buildings.keys().filter(func(id): return not sim.catalog.buildings[id]["income"].is_empty())
	ok(not others.is_empty(), "there is a gallery to try")
	for bid in others + [sim.catalog.hero_building()]:
		p["building"] = bid
		_cmd(sim, 0, {"type": "set_spawns", "producer": p["id"], "on": false})
		sim.step()
		eq(_rejections(sim), ["no_spawns"], "%s sends no troops" % bid)


func test_takeover_bot_switches_spawns_on() -> void:
	var sim := _fresh()
	_cmd(sim, 0, {"type": "build", "building": "army_tent", "at": yard_at(sim, 0, START)})
	sim.run_until(150)
	var p := _producer_on(sim, 0, START)
	p["paused"] = true
	var bot := preload("res://src/sim/bot.gd").new(0, "easy", sim.catalog, sim.catalog.ai)
	for cmd in bot.decide(sim, bot.review_ticks * 100):
		sim.submit(cmd)
	sim.step()
	ok(not p["paused"], "the bot starts it again")


func test_sell_and_rebuild_without_timer() -> void:
	var sim := _opening(200)
	sim.run_until(400)
	var p := _producer_on(sim, 0, START)
	var coins: int = sim.seat(0)["coins"]
	_cmd(sim, 0, {"type": "sell", "producer": p["id"]})
	sim.step()
	eq(sim.seat(0)["coins"], coins + 2 + 90, "half of 80 + 100 (plus that second's income)")
	ok(_producer_on(sim, 0, START).is_empty(), "workshop removed")
	var units_before: int = sim.state["units"].size()
	ok(units_before >= 3, "launched troops stay")
	_cmd(sim, 0, {"type": "build", "building": "army_tent", "at": yard_at(sim, 0, START)})
	var start: int = sim.current_tick()
	sim.run_until(start + 81)
	var q := _producer_on(sim, 0, START)
	ok(q["id"] != p["id"], "rebuilt workshop is a new producer")
	eq(q["unit"], "scout", "rebuilt at tier 1")
	eq(q["due_tick"], start + 80 + 80, "fresh timer, nothing inherited")


func test_sell_rejected_during_upgrade() -> void:
	var sim := _opening(200)
	sim.run_until(210)
	_cmd(sim, 0, {"type": "sell", "producer": _producer_on(sim, 0, START)["id"]})
	sim.step()
	eq(_rejections(sim), ["upgrade_pending"], "cannot sell with a pending upgrade")
	var other := _fresh()
	_cmd(other, 0, {"type": "build", "building": "army_tent", "at": yard_at(other, 0, START)})
	other.run_until(100)
	_cmd(other, 1, {"type": "sell", "producer": _producer_on(other, 0, START)["id"]})
	_cmd(other, 1, {"type": "upgrade", "producer": _producer_on(other, 0, START)["id"], "to": "guard"})
	other.step()
	eq(_rejections(other), ["not_owner", "not_owner"], "foreign building orders are rejected")


func test_cancel_construction_refunds() -> void:
	var sim := _fresh()
	_cmd(sim, 0, {"type": "build", "building": "army_tent", "at": yard_at(sim, 0, START + 2)})  # two steps away
	sim.run_until(3)
	_cmd(sim, 0, {"type": "cancel_job"})
	sim.step()
	eq(sim.seat(0)["coins"], 160, "traveling job refunded in full")
	var far: Array = yard_at(sim, 0, START + 2)
	eq(sim.placement_block_reason(int(far[0]), int(far[1])), "", "reservation released")
	var lead: Dictionary = sim.lead_builder(sim.seat(0))
	ok(lead["at"] != yard_at(sim, 0, START) and lead["at"] != far, "worker stops part-way")
	_cmd(sim, 0, {"type": "build", "building": "army_tent", "at": yard_at(sim, 0, START + 1)})
	sim.run_until(30)
	_cmd(sim, 0, {"type": "cancel_job"})
	sim.step()
	eq(sim.seat(0)["coins"], 160 - 80 + 60 + 2, "75% back after work begins")
	ok(_producer_on(sim, 0, START + 1).is_empty(), "unfinished workshop cleared")
	var late := _fresh()
	_cmd(late, 0, {"type": "build", "building": "army_tent", "at": yard_at(late, 0, START)})
	late.run_until(80)
	_cmd(late, 0, {"type": "cancel_job"})
	late.step()
	eq(_rejections(late), ["no_job"], "cancel on the completion tick is too late")


func test_one_tick_interval() -> void:
	# GDD 23 speed test: an interval of one tick releases on every tick.
	var sim := _fresh()
	sim.catalog = _fast_catalog()
	_cmd(sim, 0, {"type": "build", "building": "army_tent", "at": yard_at(sim, 0, START)})
	var launches: Array = []
	_run_collect(sim, 85, launches)
	eq(launches.map(func(l): return l[0]), [81, 82, 83, 84, 85], "first release one tick after completion, then every tick")
	_catalog = null


func _fast_catalog() -> RefCounted:
	var c := Catalog.load_default()
	c.buildings["army_tent"]["launch_ticks"] = 1
	return c


# --- Mike, Dec 23: four roles per family, open from the start ------------

## Any of a family's four paintings can be the first one, and gold alone
## takes it up its line.
func test_every_role_is_open_from_the_start() -> void:
	for family in ["army", "anime", "windup"]:
		for role in catalog().ROLES:
			var sim := _fresh()
			var bid: String = sim.catalog.painting_of(family, role)
			var line: Array = sim.catalog.line_of(bid)
			eq(line.size(), 4, "%s %s has four creatures" % [family, role])
			_cmd(sim, 0, {"type": "build", "building": bid, "at": yard_at(sim, 0, START)})
			sim.step()
			eq(_rejections(sim), [], "%s %s is a legal first painting with the starting coins" % [family, role])
			sim.seat(0)["coins"] = 100000
			sim.run_until(sim.current_tick() + int(sim.catalog.buildings[bid]["build_ticks"]))
			var p := _producer_on(sim, 0, START)
			eq(p["unit"], line[0], "opens with its first creature")
			for tier in [2, 3, 4, 5, 6]:
				var to: String = line[tier - 1] if tier <= 3 else (line[3] if tier == 6 else "")
				_cmd(sim, 0, {"type": "upgrade", "producer": p["id"], "to": to})
				sim.run_until(sim.current_tick() + int(sim.catalog.upgrade_rule(bid, tier)["ticks"]) + 1)
				eq(p["tier"], tier, "%s %s reaches tier %d" % [family, role, tier])
			eq(p["unit"], line[3], "and ends in its last creature")
			eq(sim.seat(0)["builders"].size(), 1, "the Artist did it all")


func test_branch_locks_per_building() -> void:
	var sim := _opening(200)
	sim.run_until(400)
	sim.seat(0)["coins"] = 1000
	var p := _producer_on(sim, 0, START)
	_cmd(sim, 0, {"type": "upgrade", "producer": p["id"], "to": "demolisher"})
	sim.step()
	eq(_rejections(sim), ["bad_branch"], "a Guard cannot become another painting's Demolisher")


func test_ally_siege_never_counts() -> void:
	var seats := [
		{"seat": 0, "team": 0, "kind": "human"},
		{"seat": 1, "team": 0, "kind": "human"},
		{"seat": 2, "team": 1, "kind": "human"},
	]
	_seq = {}
	var sim := new_sim(seats)
	_tough(sim)
	sim.seat(1)["coins"] = 1000
	sim._complete_construction(sim.seat(0), {"building": "motor_pool", "price": 140, "to": yard_at(sim, 0, START)}, 0)
	_cmd(sim, 1, {"type": "order_direct", "family": "army"})
	sim.step()
	eq(_rejections(sim), ["needs_siege"], "a teammate's siege painting does not open your paid troop")


## Mike (Dec 22): orders to a busy worker wait on its list, and are paid for
## when their turn comes.
func test_orders_wait_on_a_list() -> void:
	var sim := _fresh()
	var s: Dictionary = sim.seat(0)
	s["coins"] = 100
	_cmd(sim, 0, {"type": "build", "building": "army_tent", "at": yard_at(sim, 0, START), "queue": true})
	_cmd(sim, 0, {"type": "build", "building": "army_tent", "at": yard_at(sim, 0, NEXT)})
	_cmd(sim, 0, {"type": "build", "building": "army_tent", "at": yard_at(sim, 0, NEXT), "queue": true, "junk": "x"})
	_cmd(sim, 0, {"type": "build", "building": "army_tent", "at": yard_at(sim, 0, NEXT), "queue": true})
	_cmd(sim, 0, {"type": "build", "building": "soup_tank", "at": yard_at(sim, 0, 15), "queue": true})
	_cmd(sim, 0, {"type": "build_tower", "pad": 0, "queue": true})
	_cmd(sim, 0, {"type": "build_tower", "pad": 0, "queue": true})
	sim.step()
	eq(_rejections(sim), ["builder_busy", "too_close", "not_in_loadout", "already_listed"], "only what could be built goes on the list")
	var w: Dictionary = sim.lead_builder(s)
	eq(w["queue"].map(func(o): return o["type"]), ["build", "build_tower"], "in order")
	ok(not w["queue"][0].has("junk"), "nothing else of the message is kept")
	eq(s["coins"], 20, "only the first painting is paid")
	sim.run_until(100)
	eq(w["job"], {}, "not enough coins yet: the Artist waits")
	s["coins"] = 85
	sim.step()
	eq([w["job"].get("kind", ""), int(s["coins"]) < 10], ["construct", true], "starts and pays once the coins are there")
	_cmd(sim, 0, {"type": "unqueue", "order": w["queue"][0]["id"]})
	sim.step()
	eq(w["queue"], [], "taken off for free")


func test_list_survives_a_fall_and_drops_what_is_impossible() -> void:
	var sim := _fresh()
	var s: Dictionary = sim.seat(0)
	s["coins"] = 5000
	var w: Dictionary = sim.lead_builder(s)
	_cmd(sim, 0, {"type": "build", "building": "army_tent", "at": yard_at(sim, 0, START)})
	for plot in [NEXT, 15, 16, 7, 8, 9, 10]:
		_cmd(sim, 0, {"type": "build", "building": "army_tent", "at": yard_at(sim, 0, plot), "queue": true})
	sim.step()
	eq(w["queue"].size(), int(sim.catalog.economy["builder_queue_max"]), "the list has a limit")
	eq(_rejections(sim), ["list_full"], "and says so")
	sim._builder_falls(s, w, sim.current_tick())
	sim.step()
	eq([w["job"], w["queue"].size()], [{}, 6], "a fallen Artist keeps the list")
	# Another painting lands on the next spot meanwhile.
	sim._complete_construction(s, {"building": "army_tent", "price": 80, "to": yard_at(sim, 0, NEXT)}, sim.current_tick())
	var dropped: Array = []
	while w["queue"].size() > 4 and sim.current_tick() < 1000:
		sim.step()
		dropped.append_array(sim.events.filter(func(e): return e["type"] == "order_dropped").map(func(e): return e["reason"]))
	eq(dropped, ["too_close"], "the blocked order is dropped")
	eq(w["job"].get("to", []), yard_at(sim, 0, 15), "and the next one starts")


func test_move_and_redirect() -> void:
	var sim := _fresh()
	_cmd(sim, 0, {"type": "move", "to": yard_at(sim, 0, 18)})
	sim.run_until(6)   # 6 ticks into a 63-tick walk
	_cmd(sim, 0, {"type": "build", "building": "army_tent", "at": yard_at(sim, 0, START)})
	var built := -1
	while built < 0 and sim.current_tick() < 300:
		var t: int = sim.current_tick()
		sim.step()
		for e in sim.events:
			if e["type"] == "built":
				built = t
	# 6 ticks out (240 units), so 6 ticks back, then 4 s of work.
	eq(built, 6 + 6 + 80, "turns back from where it is")
	_cmd(sim, 0, {"type": "move", "to": [-999999, 0]})
	sim.step()
	eq(_rejections(sim), ["bad_spot"], "cannot walk off the field")


func test_replay_with_every_command() -> void:
	var sim := _opening(200)
	sim.run_until(1200)
	_cmd(sim, 0, {"type": "build", "building": "army_tent", "at": yard_at(sim, 0, NEXT)})
	_cmd(sim, 0, {"type": "build", "building": "motor_pool", "at": yard_at(sim, 0, NEXT + 1), "queue": true})
	sim.run_until(2720)
	_cmd(sim, 0, {"type": "build", "building": "gallery", "at": yard_at(sim, 0, NEXT + 2)})
	sim.run_until(2740)
	_cmd(sim, 0, {"type": "cancel_job"})
	_cmd(sim, 0, {"type": "move", "to": yard_at(sim, 0, 10)})
	sim.run_until(3000)
	_cmd(sim, 0, {"type": "sell", "producer": _producer_on(sim, 0, START)["id"]})
	sim.run_until(3400)
	var kinds: Array = sim.command_log.map(func(e): return e["cmd"]["type"])
	eq(kinds, ["build", "upgrade", "build", "build", "build", "cancel_job", "move", "sell"], "every command accepted into the log")
	var replay := Simulation.new(rules(), sim.settings)
	_tough(replay)
	for entry in sim.command_log:
		replay.queue_at(entry["tick"], entry["cmd"])
	replay.run_until(3400)
	eq(replay.state_hash(), sim.state_hash(), "replay of the command log matches")


## Mike: paintings upgrade to tier 10. Tiers 4-5 rank up the tier 3 unit,
## tier 6 brings its _prime creature, tiers 7-10 rank that up.
func test_tiers_up_to_ten() -> void:
	var sim := _fresh()
	sim.seat(0)["coins"] = 100000
	_tough(sim)
	_cmd(sim, 0, {"type": "build", "building": "army_tent", "at": yard_at(sim, 0, START)})
	sim.run_until(400)
	var p := _producer_on(sim, 0, START)
	var path := ["guard", "captain", "", "", "captain_prime", "", "", "", ""]
	for to in path:
		if to == "":
			eq(sim.upgrade_block_reason(sim.seat(0), p, "captain_prime" if p["unit"] == "captain" else "guard"), "bad_branch", "tier %d is a rank-up, not a new unit" % (int(p["tier"]) + 1))
		var was := int(p["tier"])
		_cmd(sim, 0, {"type": "upgrade", "producer": p["id"], "to": to})
		sim.step()
		eq(_rejections(sim), [], "upgrade to tier %d accepted" % (was + 1))
		sim.run_until(sim.current_tick() + 30 * 20)
	eq(int(p["tier"]), 10, "tier 10")
	eq(p["unit"], "captain_prime", "a Star Admiral painting")
	eq(sim.upgrade_block_reason(sim.seat(0), p, ""), "top_tier", "nothing past 10")
	var u: Dictionary = sim.state["units"].filter(func(x): return int(x["producer"]) == int(p["id"]) and int(x["birth_tier"]) == 10)[0]
	var base: Dictionary = sim.catalog.units["captain_prime"]
	eq(int(u["max_hp"]), int(base["hp"]) * (100 + 20 * 4) / 100, "four ranks above tier 6: +80% HP")
	eq(int(sim.unit_stats(u)["padding"]), int(base["padding"]) + 4, "and +4 padding")
