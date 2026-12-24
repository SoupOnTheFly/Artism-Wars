extends SceneTree
# 4v4: seat 0 is a "tower" player, "normal" or "greedy" bot; its team mates greedy or normal.
const Catalog := preload("res://src/sim/catalog.gd")
const Lobby := preload("res://src/sim/lobby.gd")
const MatchHost := preload("res://src/sim/match_host.gd")
func _init():
	var cat = Catalog.load_default()
	if not cat.is_valid(): print(cat.errors); quit(1); return
	var a := OS.get_cmdline_user_args()
	var mode: String = a[0]
	var seed := int(a[1])
	var map: String = a[2]
	var lobby := Lobby.new(cat)
	var seats: Array = []
	for team in 2:
		for k in 4:
			var human: bool = mode == "tower" and team == 0 and k == 0
			seats.append({"seat": team * 4 + k, "team": team, "kind": "human" if human else "bot", "difficulty": "high", "families": lobby.bot_loadout("high", k, seed)})
	var host := MatchHost.new(cat, MatchHost.make_settings(seed, seats, 25, map))
	for b in host.bots:
		b.policy = b.policy.duplicate()
		if b.seat_id < 4 and mode != "normal":
			b.policy.merge({"gallery_after": 1, "early_galleries": 3, "galleries": 3, "ridge_tower": false, "defend_when_pushed": false}, true)
	var sim = host.sim
	var seq := 0
	var bought := {}
	while not sim.is_over():
		if mode == "tower" and sim.current_tick() % 20 == 0 and sim.current_tick() >= sim.warmup_end():
			var c := _tower_cmd(sim)
			if not c.is_empty():
				seq += 1
				c["seat"] = 0
				c["seq"] = seq
				sim.submit(c)
				bought[c["type"]] = int(bought.get(c["type"], 0)) + 1
		host.step()
		if sim.current_tick() % (20 * 120) == 0:
			var p: Array = []
			for team in 2:
				p.append("T%d %d troops" % [sim.state["structures"].filter(func(st): return int(st["team"]) == team).size(), sim.state["units"].filter(func(u): return int(u["team"]) == team).size()])
			print("   %s %d min %s" % [mode, sim.current_tick() / 1200, p])
	var r: Dictionary = sim.state["result"]
	print("%s seed %d %s: %s %s at %.1f min %s scores %s" % [mode, seed, map, r.get("outcome"), {0: "TEAM0", 1: "team1"}.get(int(r.get("winner_team", -1)), "-"), r["tick"] / 1200.0, bought, range(8).map(func(i): return sim.tally.score(i))])
	quit()
func _tower_cmd(sim) -> Dictionary:
	var s: Dictionary = sim.seat(0)
	var coins := int(s["coins"])
	if coins >= 120 and s["builders"][0]["job"].is_empty():
		for pad in range(sim.pad_count() - 1, -1, -1):
			if sim.lane_of_pad(pad) == sim.home_lane(0) and sim.tower_block_reason(s, pad) == "":
				return {"type": "build_tower", "pad": pad}
	if sim.team_ridge_towers(0) < sim.team_ridge_limit(0) and coins < 320 and s["builders"][0]["job"].is_empty(): return {}
	var best := {}
	var price := 1 << 30
	for st in sim.objective_group(0) + sim.state["structures"]:
		if int(st["team"]) != 0 or not st["upgrade"].is_empty(): continue
		var c := {}
		var cost := 0
		if st["kind"] == "ridge":
			var nx: Array = sim.catalog.defenses["ridge"]["tiers"][st["tower"]]["next"]
			if nx.is_empty(): continue
			cost = int(sim.catalog.defenses["ridge"]["tiers"][nx[0]]["cost"])
			c = {"type": "upgrade_tower", "structure": st["id"], "to": nx[0]}
		else:
			if sim.fixed_upgrade_block_reason(s, st) != "" or st["kind"] == "guard": continue
			cost = int(sim.fixed_rank(st, int(st["rank"]) + 1)["cost"])
			c = {"type": "upgrade_fixed", "structure": st["id"]}
		if cost < price:
			price = cost
			best = c
	return best if coins >= price else {}
