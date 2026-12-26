## Unlockable families, loadouts, Paint and the saved profile, plus the
## troop abilities that arrived with the families: chill, burst, mend.
extends "res://tests/test_base.gd"

const Bot := preload("res://src/sim/bot.gd")
const Lobby := preload("res://src/sim/lobby.gd")
const Presentation := preload("res://src/ui/presentation.gd")
const Profile := preload("res://src/ui/profile.gd")
const TitleScreen := preload("res://src/ui/title_screen.gd")
const T := 200
const STARTERS := ["anime", "windup", "army"]


func _unit(sim: RefCounted, team: int, unit_id: String, pos: int, lat := 0, idle := false) -> Dictionary:
	var u: Dictionary = sim._spawn_unit(team, unit_id, -1, 1, sim.current_tick())
	u["pos"] = pos
	u["lat"] = lat
	u.erase("joining")
	if idle:
		u["ready_tick"] = 1 << 40
	return u


func _loadout_sim(fams: Array) -> RefCounted:
	var seats := two_seats()
	seats[0]["families"] = fams
	return new_sim(seats)


## The rules with Paint prices on, whatever the test build says.
func _priced() -> RefCounted:
	var c: RefCounted = Catalog.load_default()
	c.progression["all_free"] = false
	return c


func test_every_family_has_the_four_roles() -> void:
	var c := catalog()
	eq(c.progression["starters"], STARTERS, "everyone starts with the same three")
	eq(c.progression["prices"].size(), 30, "thirty families for sale")
	eq(c.progression["prices"].values().min(), c.progression["prices"].values().max(), "all at one price")
	for f in c.families:
		var roles: Array = c.buildings.values().filter(func(b): return b["families"] == [f]).map(func(b): return b["role"])
		roles.sort()
		eq(roles, ["dps", "siege", "support", "tank"], "%s: one painting per role" % f)
		ok(c.units[c.line_of(c.painting_of(f, "tank"))[0]]["reach_units"] == T, "%s: the tank fights up close" % f)
		for bid in c.buildings:
			var b: Dictionary = c.buildings[bid]
			if b["families"] == [f]:
				eq(c.line_of(bid).size(), 4, "%s: one line of four creatures" % bid)
				eq(b["upgrades"].size(), 9, "%s upgrades to tier 10" % bid)
				eq(b["tier_of"].values().max(), 6, "%s ends in a tier 6 creature" % bid)


func test_every_family_has_names_and_art() -> void:
	var c := catalog()
	var p: RefCounted = Presentation.load_default()
	for f in c.progression["prices"]:
		ok(p.family_name(f) != f and p.family_blurb(f) != "" and p.family_style(f) != "", "%s is described" % f)
	for uid in c.units:
		ok(p.data["units"].has(uid), "%s has a name" % uid)
	for id in p.data["units"]:
		var art := str(p.data["units"][id].get("sprite", ""))
		ok(art == "" or ResourceLoader.exists(art), "%s picture exists (%s)" % [id, art])
	for id in c.buildings:
		ok(p.building_name(id) != id, "%s has a name" % id)
	for aid in c.abilities:
		ok(p.ability_name(aid) != aid, "%s has a name" % aid)


func test_player_made_family_is_everyones_and_never_a_bots() -> void:
	var c := _priced()
	eq(c.progression["player_made"].slice(0, 2), ["custom", "custom2"], "families of the player's own")
	ok(not c.progression["prices"].has("custom"), "not for sale")
	var pr := Profile.new(c, "")
	ok(pr.owns("custom"), "owned from the start")
	ok(not pr.owns("soup"), "unlike the others")
	eq(pr.loadout, STARTERS + ["custom"], "and the fourth family of a new player")
	var lb := Lobby.new(c)
	lb.apply_preset("outnumbered", 0, "Me")
	for s in 40:
		for seat in lb.to_seats(s).slice(1):
			ok(not seat["families"].any(func(f): return c.progression["player_made"].has(f)), "a bot has nothing drawn")


func test_a_family_takes_the_players_names() -> void:
	var p: RefCounted = Presentation.load_default()
	var plain: String = p.unit_name("custom_tank_1")
	p.name_drawings(-1, ["custom_tank_1"], ["Bob"])
	p.name_drawings(4, ["custom_tank_1"], ["Ann"])
	eq([p.unit_name("custom_tank_1"), p.unit_name("custom_tank_1", 4), p.unit_name("custom_tank_1", 5)], ["Bob", "Ann", plain], "each seat its own")
	p.my_family_names["custom"] = "Scribbles"
	eq(p.family_name("custom"), "Scribbles", "family name")
	p.my_family_names["custom"] = ""
	eq(p.family_name("custom"), "My Family", "cleared: the plain one is back")


func test_flying_families_have_a_walking_tank() -> void:
	var c := catalog()
	for uid in c.line_of("bees_dps"):
		ok(c.units[uid]["flying"], "%s flies" % uid)
	for uid in c.line_of("bees_tank"):
		ok(not c.units[uid]["flying"], "%s walks and holds the road (Mike, Dec 22)" % uid)


func test_soup_on_the_fly_flies() -> void:
	var c := catalog()
	var p: RefCounted = Presentation.load_default()
	var line: Array = c.line_of(c.painting_of("soup", "dps"))
	eq(p.unit_name(line[0]), "Soup on the Fly", "Mike's unit, in the Soup family")
	ok(line.all(func(uid): return bool(c.units[uid]["flying"])), "it flies, and so do its bigger relatives")


func test_loadout_is_four_known_families() -> void:
	var c := catalog()
	eq(c.clean_loadout([]), STARTERS + ["custom"], "nothing picked: the starters and the player's own")
	eq(c.clean_loadout(["soup", "soup", "nope", "bees"]), ["soup", "bees", "anime", "windup"], "no doubles, no unknown ids, filled up")
	eq(c.clean_loadout(["soup", "bees", "dogs", "snow", "army"]), ["soup", "bees", "dogs", "snow"], "never more than four")


func test_only_loadout_families_can_be_used() -> void:
	var sim := _loadout_sim(["soup", "bees", "dogs", "snow"])
	var s: Dictionary = sim.state["seats"][0]
	eq(sim.build_block_reason(s, "lead", "soup_tank"), "", "own family")
	eq(sim.build_block_reason(s, "lead", "army_tent"), "not_in_loadout", "a starter left at home")
	eq(sim.build_block_reason(s, "lead", "gallery"), "", "galleries are always there")
	sim.submit({"seat": 0, "seq": 1, "type": "build", "building": "army_tent", "at": yard_at(sim, 0, 13)})
	sim.submit({"seat": 0, "seq": 2, "type": "build", "building": "soup_tank", "at": yard_at(sim, 0, 13)})
	sim.run_until(200)
	eq(sim.state["producers"].map(func(p): return p["building"]), ["soup_tank"], "the sim itself refuses the other one")


func test_lobby_carries_loadouts() -> void:
	var lb := Lobby.new(catalog())
	lb.apply_preset("outnumbered", 0, "Me")
	lb.set_loadout(0, ["ghosts", "soup", 7, "ghosts"])
	var seats: Array = lb.to_seats(99)
	eq(seats[0]["families"], ["ghosts", "soup", "anime", "windup"], "a peer's list is cleaned")
	eq(lb.to_seats(99), seats, "same seed, same bots")
	for i in range(1, 5):
		var f: Array = seats[i]["families"]
		ok(f.size() == 4 and catalog().clean_loadout(f) == f, "bot %d has a legal loadout %s" % [i, f])
	ok(lb.to_seats(7) != seats, "another seed, other bot families")
	var easy: Array = lb.bot_loadout("easy", 4, 99)
	eq(easy.slice(0, 3), STARTERS, "Easy bots bring the starters")
	ok(easy.size() == 4 and catalog().progression["prices"].has(easy[3]), "and one family for sale")


func test_paint_is_paid_win_or_lose() -> void:
	var c := catalog()
	var minute := 60 * 20
	eq(c.paint_reward(10 * minute, "loss"), 60, "50 for finishing, 1 per minute")
	eq(c.paint_reward(10 * minute, "win"), 140, "plus 80 for the win")
	eq(c.paint_reward(10 * minute, "draw"), 100, "plus 40 for a draw")
	eq(c.paint_reward(90 * minute, "loss"), 75, "25 minutes at most")
	eq(c.paint_reward(2 * minute, "loss"), 26, "half the time to full pay, half the Paint")
	eq(c.paint_reward(minute - 20, "win"), 0, "nothing under a minute")


## Mike, Dec 23: a new family takes about 3-5 wins or 7-10 losses.
func test_a_family_takes_a_few_matches() -> void:
	var c := catalog()
	var minute := 60 * 20
	for f in c.progression["prices"]:
		for m in range(4, 41):
			var w := ceili(float(c.progression["prices"][f]) / c.paint_reward(m * minute, "win"))
			var l := ceili(float(c.progression["prices"][f]) / c.paint_reward(m * minute, "loss"))
			ok(w >= 3 and w <= 5, "%s: %d wins of %d minutes" % [f, w, m])
			ok(l >= 7 and l <= 10, "%s: %d losses of %d minutes" % [f, l, m])
	# Giving up early never earns more per minute than winning in 4 to 10
	# minutes does.
	for s in range(60, 240, 10):
		for m in range(4, 11):
			ok(c.paint_reward(s * 20, "loss") * m * 60 <= c.paint_reward(m * minute, "win") * s, "giving up at %d s against a %d minute win" % [s, m])


func test_profile_buys_and_swaps() -> void:
	var p := Profile.new(_priced())
	eq(p.loadout, STARTERS + ["custom"], "starters in the loadout")
	eq(p.first_pick_options().size(), 30, "any family for sale can be the free one")
	ok(not p.pick_first("anime"), "not one already owned")
	ok(p.pick_first("soup"), "first family")
	ok(not p.pick_first("dogs"), "only once")
	ok(not p.buy("bees"), "no Paint yet")
	eq(p.award(20 * 60 * 20, "win"), {"base": 150, "bonus": 0}, "a long win")
	p.paint = 550
	ok(p.buy("bees"), "500 Paint")
	eq(p.paint, 50, "paid")
	ok(not p.buy("bees"), "not twice")
	ok(p.set_slot(0, "soup"), "soup in slot 1")
	eq(p.loadout, ["soup", "windup", "army", "custom"], "it replaced the first")
	ok(p.set_slot(2, "soup"), "soup to slot 3")
	eq(p.loadout, ["army", "windup", "soup", "custom"], "the two trade places")
	ok(not p.set_slot(0, "pirates"), "not owned")


func test_profile_is_saved() -> void:
	var path := "user://test_profile.json"
	DirAccess.remove_absolute(path)
	var p := Profile.new(_priced(), path)
	p.pick_first("dogs")
	p.set_slot(1, "dogs")
	p.award(5 * 60 * 20, "loss")
	var q := Profile.new(_priced(), path)
	eq([q.paint, q.unlocked, q.loadout, q.first_pick_open, q.matches, q.wins], [55, ["dogs"], ["anime", "dogs", "army", "custom"], false, 1, 0], "reads back")
	# A family this build does not know keeps its place in the file.
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string('{"paint": 5, "unlocked": ["robots"], "loadout": ["robots", "pirates", "army"], "first_pick_open": false}')
	f.close()
	q = Profile.new(_priced(), path)
	eq([q.unlocked, q.loadout, q.owned()], [["robots"], ["army", "anime", "windup", "custom"], STARTERS + ["custom"]], "unknown and unowned families are not playable")
	q.save()
	eq(Profile.new(_priced(), path).unlocked, ["robots"], "but the purchase is kept")
	DirAccess.remove_absolute(path)


func test_unreadable_profile_is_kept_aside() -> void:
	var dir := "user://profile_test"
	DirAccess.make_dir_recursive_absolute(dir)
	for old in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + "/" + old)
	var f := FileAccess.open(dir + "/p.json", FileAccess.WRITE)
	f.store_string("[1, 2]")
	f.close()
	var p := Profile.new(_priced(), dir + "/p.json")
	eq(p.paint, 0, "a fresh profile")
	var kept := DirAccess.get_files_at(dir)
	ok(kept.size() == 1 and kept[0].contains("unreadable"), "the old file is still there: %s" % [kept])
	eq(FileAccess.get_file_as_string(dir + "/" + kept[0]), "[1, 2]", "unchanged")


func test_title_screen_flow() -> void:
	var p := Profile.new(_priced())
	var t := TitleScreen.new()
	t.setup(p.catalog, Presentation.load_default(), p)
	t.open("home")
	eq(t.page, "first", "a new player picks a family first")
	t._take_first("soup")
	eq([t.page, p.unlocked], ["loadout", ["soup"]], "then sees the loadout")
	t._pick_slot(1)
	t._on_card("soup")
	eq(p.loadout, ["anime", "soup", "army", "custom"], "clicking a card fills the picked slot")
	t.open("shop")
	t._buy("dogs")
	eq([t.page, p.unlocked], ["shop", ["soup"]], "no Paint, no family")
	p.paint = 500
	t._buy("dogs")
	eq([t.page, p.unlocked, p.paint], ["loadout", ["soup", "dogs"], 0], "bought")
	t._back()
	eq(t.page, "home", "back to the title")
	t.free()


func test_looks_and_rules_have_the_same_families() -> void:
	var c := catalog()
	var p: RefCounted = Presentation.load_default()
	var colors := {}
	for f in c.progression["player_made"]:
		ok(p.data["families"].has(f), "%s has a look" % f)
		colors[p.family_color(f)] = p.family_name(f)
	eq(colors.size(), c.progression["player_made"].size(), "a color each")
	eq(p.data["families"].keys().filter(func(f): return not c.families.has(f)), [], "and none too many")
	eq([p.family_name("custom"), p.family_name("custom2")], ["My Family", "My Family 2"], "names until the player gives one")


func test_deleted_families_leave_the_loadout() -> void:
	var p := Profile.new(_priced())
	p.set_mine(["custom", "custom2", "custom3"])
	eq(p.owned(), STARTERS + ["custom", "custom2", "custom3"], "all mine to pick")
	p.set_slot(0, "custom2")
	p.set_slot(1, "custom3")
	eq(p.loadout, ["custom2", "custom3", "army", "custom"], "several in one loadout")
	ok(p.set_mine(["custom3"]), "two are deleted")
	eq(p.loadout, ["anime", "custom3", "army", "windup"], "others take their slots")
	ok(not p.set_mine(["custom3", "custom"]), "a new one waits to be picked")


func test_loadout_page_starts_a_family() -> void:
	var p := Profile.new(_priced())
	p.first_pick_open = false
	var t := TitleScreen.new()
	t.setup(p.catalog, Presentation.load_default(), p)
	t._go_to_slot(1)
	var asked := [0]
	t.new_family_pressed.connect(func(): asked[0] += 1)
	t._new_card().pressed.emit()
	eq(asked[0], 1, "the card asks for one")
	p.set_mine(["custom", "custom2"])
	t.put_in_slot("custom2")
	eq(p.loadout, ["anime", "custom2", "army", "custom"], "it goes into the picked slot")
	t.free()


func test_free_build_opens_every_family() -> void:
	var c := _priced()
	c.progression["all_free"] = true
	var p := Profile.new(c)
	eq(p.loadout, STARTERS + ["custom"], "the first three stay the default")
	eq(p.owned().size(), 34, "every family can be used")
	eq(p.for_sale(), [], "nothing to buy")
	var t := TitleScreen.new()
	t.setup(c, Presentation.load_default(), p)
	t.open("home")
	eq(t.page, "home", "no first pick")
	t._go_to_slot(0)
	t._on_card("pirates")
	eq(p.loadout, ["pirates", "windup", "army", "custom"], "any family fits a slot")
	t.free()
	eq([p.unlocked, p.first_pick_open], [[], true], "nothing is marked as bought")
	c.progression["all_free"] = false
	ok(not p.owns("pirates"), "prices come back with the switch")


func test_chill_slows_the_target() -> void:
	var sim := new_sim()
	_unit(sim, 0, "snow_support_2", 10 * T)
	var foe := _unit(sim, 1, "scout", 15 * T, 0, true)
	sim.step()
	var t: int = sim.current_tick()
	var frost: Dictionary = catalog().abilities[catalog().units["snow_support_2"]["abilities"][0]]
	eq(sim._fx_pct(foe, "chill", t), int(frost["slow_pct"]), "chilled by the hit")
	ok(sim._attack_gap(foe, catalog().units["scout"], t) > int(catalog().units["scout"]["gap_ticks"]), "attacks slower")
	eq(sim._fx_pct(foe, "chill", t + int(frost["duration_ticks"]) + 1), 0, "and it wears off")


func test_balloons_pop_when_they_fall() -> void:
	var sim := new_sim()
	var b := _unit(sim, 0, "balloons_tank_1", 10 * T, 0, true)
	var near := _unit(sim, 1, "scout", 11 * T, 0, true)
	var far := _unit(sim, 1, "scout", 14 * T, 0, true)
	var ally := _unit(sim, 0, "scout", 10 * T, 300, true)
	b["hp"] = 0
	sim.step()
	var pop: Dictionary = catalog().abilities[catalog().units["balloons_tank_1"]["abilities"][0]]
	eq(near["hp"], 120 - (int(pop["damage"]) - 2), "hurt less 2 padding")
	eq(far["hp"], 120, "4 tiles away is safe")
	eq(ally["hp"], 120, "allies are never hurt")
	eq(sim.events.filter(func(e): return e["type"] == "burst").size(), 1, "one pop")


func test_broth_mends_allies() -> void:
	var sim := new_sim()
	_unit(sim, 0, "soup_support_2", 10 * T, 0, true)
	var ally := _unit(sim, 0, "scout", 10 * T, 300, true)
	var full := _unit(sim, 0, "scout", 10 * T, -300, true)
	ally["hp"] = 50
	sim.run_until(41)
	var amount := int(catalog().abilities[catalog().signatures["soup"][1]]["amount"])
	ok(ally["hp"] == 50 + 2 * amount or ally["hp"] == 50 + 3 * amount, "mended once a second (%d)" % ally["hp"])
	eq(full["hp"], 120, "never past full")


func test_new_families_replay_the_same() -> void:
	var hashes: Array = []
	for run in 2:
		var seats := two_seats("bot", "bot")
		seats[0]["families"] = ["soup", "balloons", "snow"]
		seats[1]["families"] = ["ghosts", "bees", "orchestra"]
		var host := MatchHost.new(catalog(), MatchHost.make_settings(5, seats, 0, "straight"))
		while host.sim.current_tick() < 150 * 20 and not host.sim.is_over():
			host.step()
		ok(host.sim.state["producers"].size() >= 2, "the bots build their own families")
		hashes.append(host.sim.state_hash())
	eq(hashes[0], hashes[1], "same seed, same hash")
