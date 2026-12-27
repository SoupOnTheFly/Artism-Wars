extends "res://tests/test_base.gd"


func test_default_catalog_is_valid() -> void:
	var c := catalog()
	eq(c.errors, PackedStringArray(), "catalog errors")
	ok(c.version.length() == 16, "catalog has a version hash")


func test_converted_values() -> void:
	var c := catalog()
	eq(c.units.values().filter(func(u): return u["kind"] == "regular").size(), c.families.size() * 4 * 4, "every family, four roles, four creatures each")
	eq(c.buildings.size(), c.families.size() * 4 + 2, "four paintings per family, the gallery and the Hero Painting")
	eq(c.distinct_families().size(), 34, "three starting families, thirty to unlock and the player's own")
	eq(c.units["flurry"]["gap_ticks"], 11, "0.55 s gap is 11 ticks")
	eq(c.units["mouse"]["speed_units_per_tick"], 50, "speed 5 moves 50 units per tick")
	eq(c.buildings["army_tent"]["tier_of"]["captain"], 3, "captain is tier 3")
	eq(c.buildings["army_tent"]["tier_of"]["captain_prime"], 6, "its prime is tier 6 (Mike: tier 10)")
	eq(c.upgrade_rule("army_tent", 10), {"cost": 1000, "ticks": 440}, "tier 10 is the top")
	eq(c.upgrade_rule("army_tent", 11), {}, "nothing past 10")
	eq(c.buildings["motor_pool"]["build_cost"], 140, "advanced price")
	eq(c.buildings["signal_booth"]["build_cost"], 80, "every troop painting costs the same")
	eq(c.upgrade_rule("army_tent", 2), {"cost": 100, "ticks": 100}, "basic tier 2 upgrade")
	eq(c.upgrade_rule("gear_foundry", 3), {"cost": 180, "ticks": 160}, "advanced tier 3 upgrade")
	eq(c.units["page_rider"]["gap_ticks"], 30, "1.5 s gap is 30 ticks")
	eq(c.units["scout"]["speed_units_per_tick"], 30, "speed 3 moves 30 units per tick")
	eq(c.units["scout"]["reach_units"], 200, "melee reach")
	eq(c.buildings["army_tent"]["build_ticks"], 80, "tent build ticks")
	eq(c.buildings["army_tent"]["launch_ticks"], 80, "tent launch ticks")
	eq(c.economy["builder_units_per_tick"], 40, "workers walk 4 tiles per second")
	eq(c.economy["builder_respawn_ticks"], 200, "workers come back after 10 s")
	eq(c.maps["straight"]["length_units"], 120 * 200, "straight length")


func test_damage_matchups() -> void:
	var c := catalog()
	var scout := {"hit": 12, "attack": "slashing"}
	eq(c.hit_damage(scout, "light", 0), 16, "slashing vs light: 12 x 1.35")
	eq(c.hit_damage(scout, "medium", 0), 12, "Scout vs medium")
	eq(c.hit_damage(scout, "tower", 0), 6, "Scout vs tower")
	eq(c.hit_damage(scout, "stronghold", 0), 12, "Scout vs stronghold")
	eq(c.hit_damage({"hit": 22, "attack": "blunt"}, "heavy", 6), 23, "Breacher vs Guard: 22 x 1.35 less 6")
	eq(c.hit_damage({"hit": 9, "attack": "siege"}, "tower", 0, 10), 90, "Ram vs tower")
	eq(c.hit_damage({"hit": 2, "attack": "slashing"}, "heavy", 9), 1, "minimum damage on hit")
	# GDD 7, 8 and 13 worked examples.
	eq(c.hit_damage({"hit": 20, "attack": "piercing"}, "medium", 0), 27, "Flurry vs Breacher: 20 x 1.35")
	eq(c.hit_damage({"hit": 20, "attack": "piercing"}, "heavy", 6), 14, "Flurry vs Guard after padding")
	eq(c.hit_damage({"hit": 17, "attack": "piercing", "bypass": true}, "heavy", 6), 17, "bypass ignores padding")
	eq(c.hit_damage({"hit": 13, "attack": "slashing", "pursuit": 2}, "light", 0, 1, true), 35, "pursuit doubles against ranged troops")
	eq(c.hit_damage(c.units["ram"], "tower", 0, 8), 88, "Ram vs tower")
	eq(c.hit_damage(c.units["page_rider"], "tower", 0, 4), 60, "Page Rider vs tower")
	eq(c.hit_damage(c.units["ram"], "light", 0), 5, "siege does half damage to troops")


func test_rejects_bad_data() -> void:
	var dir := "user://bad_rules"
	DirAccess.make_dir_recursive_absolute(dir)
	for f in ["economy", "damage", "units", "defenses", "terrain", "assaults", "abilities", "ai", "lobby", "waves", "monsters"]:
		var src := FileAccess.get_file_as_string("res://data/rules/%s.json" % f)
		var fa := FileAccess.open("%s/%s.json" % [dir, f], FileAccess.WRITE)
		fa.store_string(src)
		fa.close()
	var bad := FileAccess.open("%s/buildings.json" % dir, FileAccess.WRITE)
	bad.store_string('{"classes": {"basic": {"build_cost": 0, "build_ms": 4000, "launch_ms": 0, "upgrades": []}}, "families": ["army"], "workshops": {"army_tent": {"class": "basic", "families": ["army"], "root": "nobody", "tree": {}}}}')
	bad.close()
	var c := Catalog.new()
	c.load_from(dir, "res://data/maps")
	ok(not c.is_valid(), "invalid catalog is rejected")
	var joined := "\n".join(c.errors)
	ok(joined.contains("positive price"), "zero price rejected")
	ok(joined.contains("launch_ms"), "zero interval rejected")
	ok(joined.contains("unknown unit"), "unknown unit rejected")


func test_tier_mismatch_rejected() -> void:
	var dir := "user://bad_tiers"
	DirAccess.make_dir_recursive_absolute(dir)
	for f in ["economy", "damage", "units", "defenses", "terrain", "assaults", "abilities", "ai", "lobby", "waves", "monsters"]:
		var fa := FileAccess.open("%s/%s.json" % [dir, f], FileAccess.WRITE)
		fa.store_string(FileAccess.get_file_as_string("res://data/rules/%s.json" % f))
		fa.close()
	var src: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rules/buildings.json"))
	# A tier 2 unit may not sit under a tier 3 one (tiers only go up).
	src["workshops"]["army_tent"]["tree"]["scout"] = ["guard"]
	src["workshops"]["army_tent"]["tree"]["captain"] = ["breacher"]
	src["workshops"].erase("army_dps")   # its line already holds the breacher
	var bad := FileAccess.open("%s/buildings.json" % dir, FileAccess.WRITE)
	bad.store_string(JSON.stringify(src))
	bad.close()
	var c := Catalog.new()
	c.load_from(dir, "res://data/maps")
	ok("\n".join(c.errors).contains("is tier 2 but sits at tier 4"), "tier depth must match the unit")


func test_all_maps() -> void:
	var c := catalog()
	eq(c.maps["straight"]["length_units"], 120 * 200, "Straight is 120 tiles")
	for id in ["u", "m", "s"]:
		var m: Dictionary = c.maps[id]
		ok(m["road_units"].size() > m["path_tiles"].size(), "%s: corners are rounded into arcs" % id)
		var total := 0
		for l in m["segment_units"]:
			total += int(l)
		eq(total, m["length_units"], "%s: segment lengths add up" % id)
		var first: Array = m["road_units"][0]
		var last: Array = m["road_units"][-1]
		eq(first, [int(m["path_tiles"][0][0]) * 200, int(m["path_tiles"][0][1]) * 200], "%s: road starts at the first gate" % id)
		eq(last, [int(m["path_tiles"][-1][0]) * 200, int(m["path_tiles"][-1][1]) * 200], "%s: road ends at the second gate" % id)
		ok(int(m["segment_units"][0]) >= 25 * 200 and int(m["segment_units"][-1]) >= 25 * 200, "%s: home legs stay straight past the ridge" % id)
	eq(c.terrain["entry_d_units"], 24 * 200, "ridge entry ramp at d = 24")
	eq(c.terrain["exit_d_units"], 16 * 200, "ridge exit ramp at d = 16")
	eq(c.terrain["pad_d_units"].size(), 5, "five ridge pads per side")
