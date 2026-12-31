## Stage 5 computer opponents (GDD 19): opening, family rotation, one
## purchase per review, saving, counters and what each difficulty buys.
extends "res://tests/test_base.gd"

const Bot := preload("res://src/sim/bot.gd")
const Lobby := preload("res://src/sim/lobby.gd")


func _host(seats: Array, seed := 5, map_id := "straight") -> RefCounted:
	return MatchHost.new(catalog(), MatchHost.make_settings(seed, seats, 0, map_id))


func _bot_vs_idle(difficulty: String, seed := 5) -> RefCounted:
	return _host([
		{"seat": 0, "team": 0, "kind": "bot", "difficulty": difficulty},
		{"seat": 4, "team": 1, "kind": "human"},
	], seed)


func _types(host: RefCounted, seat_id: int) -> Array:
	var out: Array = []
	for e in host.sim.command_log:
		if int(e["cmd"]["seat"]) == seat_id:
			out.append(str(e["cmd"]["type"]))
	return out


func _run(host: RefCounted, seconds: int) -> void:
	while host.sim.current_tick() < seconds * 20 and not host.sim.is_over():
		host.step()


func test_opening_in_own_yard_rotates_families() -> void:
	var seats: Array = []
	for i in 4:
		seats.append({"seat": i, "team": 0, "kind": "bot", "difficulty": "easy"})
	seats.append({"seat": 4, "team": 1, "kind": "human"})
	var host := _host(seats, 0)
	for i in host.sim.warmup_end() + 1:
		host.step()
	var first: Array = host.sim.command_log.map(func(e): return [int(e["cmd"]["seat"]), e["cmd"]["type"], e["cmd"]["at"], e["cmd"]["building"]])
	eq(first.size(), 4, "every bot buys as soon as the opening pause ends")
	ok(first.all(func(c): return c[1] == "build" and c[2] == yard_at(host.sim, int(c[0]), 13)), "a troop painting where the Artist stands")
	eq(first.map(func(c): return c[3]), ["signal_booth", "army_tent", "windup_tank", "signal_booth"], "starting families rotate by seat")
	var other := _host(seats, 1)
	for i in other.sim.warmup_end() + 1:
		other.step()
	eq(other.sim.command_log[0]["cmd"]["building"], "army_tent", "and by seed")


func test_one_purchase_per_review_and_saving() -> void:
	var host := _bot_vs_idle("moderate")
	var per_tick := {}
	_run(host, 120)
	for e in host.sim.command_log:
		per_tick[e["tick"]] = int(per_tick.get(e["tick"], 0)) + 1
	ok(per_tick.values().all(func(n): return n == 1), "never more than one purchase per review")
	ok(per_tick.keys().all(func(t): return int(t) % 100 == 0), "purchases only on 5 s reviews")
	var rejected: Array = host.sim.events.filter(func(e): return e["type"] == "rejected")
	eq(rejected.size(), 0, "bots pass the same validation as humans")
	var bot: RefCounted = host.bots[0]
	var s: Dictionary = host.sim.seat(0)
	s["coins"] = 0
	eq(bot.decide(host.sim, 2400), [], "an unaffordable goal makes the bot save")


func test_easy_skips_heroes_and_ridge() -> void:
	var host := _bot_vs_idle("easy")
	host.sim.state["strongholds"][1]["hp"] = 1 << 40   # it saves long for the siege painting
	_run(host, 8 * 60)
	var types := _types(host, 0)
	ok(not types.has("hire_hero") and not types.has("build_tower"), "but skips heroes and towers")
	var mine: Array = host.sim.state["producers"].filter(func(p): return int(p["seat"]) == 0)
	eq(mine.map(func(p): return catalog().buildings[p["building"]]["role"]), ["tank", "dps", "siege"], "three roles")
	eq(mine.map(func(p): return catalog().buildings[p["building"]]["families"]).all(func(f): return f == catalog().buildings[mine[0]["building"]]["families"]), true, "of one family")


func test_insane_uses_everything() -> void:
	var host := _bot_vs_idle("insane")
	_run(host, 20 * 60)
	ok(host.sim.is_over() and host.sim.state["result"].get("winner_team") == 0, "Insane breaks an idle opponent")
	# A long, rich game against an unbreakable Masterpiece shows every
	# kind of purchase.
	host = _bot_vs_idle("insane")
	host.sim.state["strongholds"][1]["hp"] = 1 << 40
	var kinds := ["build", "upgrade", "build_tower", "upgrade_tower", "hire_hero", "upgrade_fixed"]
	while host.sim.current_tick() < 20 * 60 * 20:
		host.step()
		if host.sim.current_tick() % 600 == 0:
			var seen := _types(host, 0)
			if kinds.all(func(t): return seen.has(t)):
				break
			# Losses at the front keep troop space free, as in a real fight.
			host.sim.state["units"] = host.sim.state["units"].filter(func(u): return u.has("hero"))
			host.sim.seat(0)["coins"] += 300
	var types := _types(host, 0)
	for t in kinds:
		ok(types.has(t), "Insane uses %s" % t)


func test_heroes_rotate_between_teammates() -> void:
	var cat := catalog()
	var sim := new_sim([
		{"seat": 0, "team": 0, "kind": "bot", "difficulty": "high"},
		{"seat": 1, "team": 0, "kind": "bot", "difficulty": "high"},
		{"seat": 4, "team": 1, "kind": "human"},
	])
	var picks: Array = []
	for id in [0, 1]:
		var s: Dictionary = sim.seat(id)
		eq(Bot.new(id, "high", cat, cat.ai)._hero_goal(sim, s)["cmd"].get("building", ""), "hero_painting", "the Hero Painting first")
		sim._complete_construction(s, {"building": "hero_painting", "price": 0, "to": yard_at(sim, id, 13)}, 0)
		s["coins"] = 5000
		var b := Bot.new(id, "high", cat, cat.ai)
		picks.append(b._hero_goal(sim, s)["cmd"].get("hero", ""))
	ok(picks[0] != "" and picks[0] != picks[1], "teammates hire different heroes: %s" % [picks])


## The Hero Painting rises a tier behind the troops, as far as the level says.
func test_bots_upgrade_the_hero_painting() -> void:
	var host := _bot_vs_idle("high")
	var sim: RefCounted = host.sim
	var s: Dictionary = sim.seat(0)
	var bot: RefCounted = host.bots[0]
	eq(bot._hero_painting_goal(sim, s, 3)["cmd"], {}, "nothing to upgrade yet")
	sim._complete_construction(s, {"building": "hero_painting", "price": 0, "to": yard_at(sim, 0, 13)}, 0)
	var p: Dictionary = sim.state["producers"].back()
	eq(bot._hero_painting_goal(sim, s, 3)["cmd"], {"type": "upgrade", "producer": p["id"], "to": ""}, "the next tier")
	eq(bot._upgrade_goal(sim, s, [p], 3, "")["cmd"], {}, "it is no troop painting")
	p["tier"] = 3
	eq(bot._hero_painting_goal(sim, s, 3)["cmd"], {}, "no further than told")


## Mike (Dec 23): a family is a tank, a support, a DPS and a siege line.
func test_bots_field_every_role() -> void:
	var host := _bot_vs_idle("high")
	host.sim.state["strongholds"][1]["hp"] = 1 << 40
	_run(host, 8 * 60)
	var roles := {}
	for p in host.sim.state["producers"]:
		roles[catalog().buildings[p["building"]]["role"]] = true
	for role in catalog().ROLES:
		ok(roles.has(role), "a High bot paints a %s" % role)


func test_outnumbered_bots_win() -> void:
	var seats: Array = [{"seat": 0, "team": 0, "kind": "human"}]
	for i in 4:
		seats.append({"seat": 4 + i, "team": 1, "kind": "bot", "difficulty": "moderate"})
	var host := _host(seats, 2)
	_run(host, 20 * 60)
	eq(host.sim.state["result"].get("winner_team"), 1, "four Moderate bots beat an idle player")
	for i in 4:
		ok(host.sim.state["producers"].any(func(p): return int(p["seat"]) == 4 + i), "bot %d built with its own budget" % i)


## Mike (Dec 23): a bot must not beat its superiors. Best of three per step of
## the ladder, since both draw their families blindly and one unlucky draw can
## cost a match; tools/bot_ladder.gd plays them by the dozen.
func test_higher_levels_beat_lower_ones() -> void:
	var levels := ["easy", "moderate", "high", "insane"]
	for i in 3:
		var won := [0, 0]
		for seed in [51, 52, 53]:
			var winner: int = _ladder_match(levels[i], levels[i + 1], seed)
			if winner >= 0:
				won[winner] += 1
			if won[0] == 2 or won[1] == 2 or (won[1] == 1 and won[0] == 0):
				break   # a clean first win is enough, a lost one is played on
		ok(won[1] > won[0], "%s beats %s (%d to %d)" % [levels[i + 1], levels[i], won[1], won[0]])


## The team that won: 0 the lower level, 1 the higher one, -1 nobody.
func _ladder_match(lower: String, higher: String, seed: int) -> int:
	var lobby := Lobby.new(catalog())
	var seats: Array = []
	for team in 2:
		var level: String = [lower, higher][team]
		seats.append({"seat": team * 4, "team": team, "kind": "bot", "difficulty": level,
			"families": lobby.bot_loadout(level, team * 4, seed)})
	var host := _host(seats, seed)
	_run(host, 20 * 60)
	return int(host.sim.state["result"].get("winner_team", -1))


## Weaker levels leave a share of their coins lying; nobody gets extra.
func test_levels_spend_their_share() -> void:
	var share := 0
	for level in ["easy", "moderate", "high", "insane"]:
		var pct := int(catalog().ai[level]["spend_pct"])
		ok(pct > share and pct <= 100, "%s spends more than the level below, and no more than it has" % level)
		share = pct
	var bot := Bot.new(0, "easy", catalog(), {"easy": {"review_ms": 1000, "spend_pct": 40}})
	eq(bot._purse(200), 80, "40% of the first 200 coins")
	bot._seen_coins -= 80   # it spent them
	eq(bot._purse(120), 0, "nothing new came in")
	eq(bot._purse(220), 40, "40% of the next 100")


## All but Easy pick what trades best with the enemy's troops.
func test_counter_picks() -> void:
	var host := _bot_vs_idle("insane")
	var sim: RefCounted = host.sim
	var cat := catalog()
	var bot: RefCounted = host.bots[0]
	var s: Dictionary = sim.seat(0)
	var fams: Array = bot.families(sim)
	eq(cat.buildings[bot._best_troops(sim, s, fams, [])]["role"], "tank", "a tank first")
	var own: Array = [{"building": cat.painting_of(fams[0], "tank")}]
	eq(cat.buildings[bot._best_troops(sim, s, fams, own)]["role"], "dps", "then damage behind it")
	for role in ["dps", "dps", "tank"]:
		own.append({"building": cat.painting_of(fams[0], role)})
	eq(cat.buildings[bot._best_troops(sim, s, fams, own)]["role"], "support", "the fifth is the support")
	var shooter := {"hit": 10, "gap_ticks": 20, "hp": 100, "attack": "piercing", "armor": "light", "padding": 0, "ranged": true, "splash": false}
	var other := shooter.duplicate()
	other["armor"] = "medium"
	ok(Bot._power(cat, shooter, other) > Bot._power(cat, shooter, shooter), "piercing is worth more against medium armor")


## Troops rise before siege at the same tier, whatever their family, and High
## and Insane summon heroes while the match is young.
func test_top_bots_raise_troops_first_and_summon_early() -> void:
	var host := _bot_vs_idle("insane")
	host.sim.state["strongholds"][1]["hp"] = 1 << 40
	_run(host, 6 * 60)
	var types := _types(host, 0)
	ok(types.has("hire_hero"), "a hero within six minutes")
	var sim: RefCounted = host.sim
	var bot: RefCounted = host.bots[0]
	var siege: Dictionary = {}
	var troop: Dictionary = {}
	for p in sim.state["producers"].duplicate():
		var role: String = catalog().buildings[p["building"]]["role"]
		if int(p["seat"]) == 0 and role == "siege" and siege.is_empty():
			siege = p
		elif int(p["seat"]) == 0 and role == "dps" and troop.is_empty():
			troop = p
	ok(not siege.is_empty() and not troop.is_empty(), "it has a siege and a DPS painting")
	for p in [siege, troop]:
		p["tier"] = 1
		p["unit"] = catalog().line_of(p["building"])[0]
		p["upgrade"] = {}
	var goal: Dictionary = bot._upgrade_goal(sim, sim.seat(0), [siege, troop], 2, "")
	eq(goal["cmd"].get("producer"), troop["id"], "troops before siege")


## Mike: moderate and harder bots shore up the towers when pushed.
func test_pushed_bots_shore_up_towers() -> void:
	for difficulty in ["easy", "moderate"]:
		var host := _bot_vs_idle(difficulty)
		_run(host, 150)   # production running (two paintings)
		var s: Dictionary = host.sim.seat(0)
		var bot: RefCounted = host.bots[0]
		var review: int = bot.review_ticks * 100
		s["coins"] = 5000
		bot.policy = bot.policy.duplicate()
		bot.policy["ridge_tower"] = false
		var calm: Array = bot.decide(host.sim, review)
		ok(calm.is_empty() or calm[0]["type"] != "upgrade_fixed", "%s: no tower rank while calm" % difficulty)
		var outer: Dictionary = host.sim.state["structures"].filter(func(st): return st["kind"] == "outer" and int(st["team"]) == 0)[0]
		outer["hp"] = int(outer["max_hp"]) / 2
		var pushed: Array = bot.decide(host.sim, review)
		if difficulty == "easy":
			ok(pushed.is_empty() or pushed[0]["type"] != "upgrade_fixed", "Easy does not notice the push")
		else:
			eq(pushed.size(), 1, "one purchase")
			eq(pushed[0]["type"], "upgrade_fixed", "Moderate ranks up a tower when pushed")
			eq(int(pushed[0]["structure"]), int(outer["id"]), "the battered one")
	# Enemy troops pouring into our half count as a push too.
	var host2 := _bot_vs_idle("moderate")
	_run(host2, 150)
	var s2: Dictionary = host2.sim.seat(0)
	s2["coins"] = 5000
	var bot2: RefCounted = host2.bots[0]
	bot2.policy = bot2.policy.duplicate()
	bot2.policy["ridge_tower"] = false
	var gate: int = host2.sim.pos_of(0, 0)
	for i in 8:
		host2.sim.state["units"].append({"team": 1, "seat": 4, "unit": "scout", "birth_tier": 1, "hp": 1, "max_hp": 1, "pos": gate + 2000 + i * 100, "id": -1 - i})
	var got: Array = bot2.decide(host2.sim, bot2.review_ticks * 100)
	eq(got.map(func(c): return c["type"]), ["upgrade_fixed"], "eight enemies in our half")
