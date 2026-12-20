extends "res://tests/test_base.gd"


func test_default_catalog_is_valid() -> void:
	var c := catalog()
	eq(c.errors, PackedStringArray(), "catalog errors")
	ok(c.version.length() == 16, "catalog has a version hash")


func test_converted_values() -> void:
	var c := catalog()
	eq(c.units.values().filter(func(u): return u["kind"] == "regular").size(), 45, "33 recurring units and 12 tier 6 primes")
	eq(c.buildings.size(), 10, "nine workshops and the gallery")
	eq(c.families, ["anime", "army", "windup"], "three families")
	eq(c.units["flurry"]["gap_ticks"], 8, "0.40 s gap is 8 ticks")
	eq(c.units["mouse"]["speed_units_per_tick"], 40, "speed 4 moves 40 units per tick")
	eq(c.buildings["army_tent"]["tier_of"]["captain"], 3, "captain is tier 3")
	eq(c.buildings["army_tent"]["tier_of"]["captain_prime"], 6, "its prime is tier 6 (Mike: tier 10)")
	eq(c.upgrade_rule("army_tent", 10), {"cost": 1000, "ticks": 440}, "tier 10 is the top")
	eq(c.upgrade_rule("army_tent", 11), {}, "nothing past 10")
	eq(c.buildings["motor_pool"]["build_cost"], 140, "advanced price")
	eq(c.buildings["signal_booth"]["build_cost"], 160, "mixed price")
	eq(c.upgrade_rule("army_tent", 2), {"cost": 100, "ticks": 100}, "basic tier 2 upgrade")
	eq(c.upgrade_rule("gear_foundry", 3), {"cost": 180, "ticks": 160}, "advanced tier 3 upgrade")
	eq(c.specialists["army"]["ticks"], 120, "specialist hire takes 6 s")
	eq(c.units["scout"]["gap_ticks"], 20, "scout gap ticks")
	eq(c.units["scout"]["speed_units_per_tick"], 30, "speed 3 moves 30 units per tick")
	eq(c.units["scout"]["reach_units"], 200, "melee reach")
	eq(c.buildings["army_tent"]["build_ticks"], 80, "tent build ticks")
	eq(c.buildings["army_tent"]["launch_ticks"], 80, "tent launch ticks")
	eq(c.economy["builder_units_per_tick"], 40, "workers walk 4 tiles per second")
	eq(c.economy["builder_respawn_ticks"], 200, "workers come back after 10 s")
	eq(c.maps["straight"]["length_units"], 120 * 200, "straight length")


func test_damage_matchups() -> void:
	var c := catalog()
	var scout: Dictionary = c.units["scout"]
	eq(c.hit_damage(scout, "light", 0), 16, "Scout vs light Mouse: 12 x 1.35")
	eq(c.hit_damage(scout, "medium", 0), 12, "Scout vs medium")
	eq(c.hit_damage(scout, "tower", 0), 6, "Scout vs tower")
	eq(c.hit_damage(scout, "stronghold", 0), 12, "Scout vs stronghold")
	eq(c.hit_damage({"hit": 22, "attack": "blunt"}, "heavy", 6), 23, "Breacher vs Guard: 22 x 1.35 less 6")
	eq(c.hit_damage({"hit": 9, "attack": "siege"}, "tower", 0, 10), 90, "Ram vs tower")
	eq(c.hit_damage({"hit": 2, "attack": "slashing"}, "heavy", 9), 1, "minimum damage on hit")
	# GDD 7, 8 and 13 worked examples with the real unit stats.
	eq(c.hit_damage(c.units["flurry"], "medium", 0), 13, "Flurry vs Breacher")
	eq(c.hit_damage(c.units["flurry"], "heavy", 6), 4, "Flurry vs Guard after padding")
	eq(c.hit_damage(c.units["breacher"], "heavy", 9), 20, "Breacher vs Captain")
	eq(c.hit_damage(c.units["beacon"], "heavy", 6), 17, "Beacon bypasses padding")
	eq(c.hit_damage(c.units["flicker"], "light", 0, 1, true), 35, "Flicker pursuit vs Spark")
	eq(c.hit_damage(c.units["ram"], "tower", 0, 10), 90, "Ram vs tower")
	eq(c.hit_damage(c.units["page_rider"], "tower", 0, 4), 60, "Page Rider vs tower")
	eq(c.hit_damage(c.units["ram"], "light", 0), 4, "siege does half damage to troops")


func test_rejects_bad_data() -> void:
	var dir := "user://bad_rules"
	DirAccess.make_dir_recursive_absolute(dir)
	for f in ["economy", "damage", "units", "defenses", "terrain", "assaults", "abilities", "ai", "lobby"]:
		var src := FileAccess.get_file_as_string("res://data/rules/%s.json" % f)
		var fa := FileAccess.open("%s/%s.json" % [dir, f], FileAccess.WRITE)
		fa.store_string(src)
		fa.close()
	var bad := FileAccess.open("%s/buildings.json" % dir, FileAccess.WRITE)
	bad.store_string('{"classes": {"basic": {"build_cost": 0, "build_ms": 4000, "launch_ms": 0, "upgrades": []}}, "specialists": {"army": {"recruit_cost": 100, "recruit_ms": 6000}}, "workshops": {"army_tent": {"class": "basic", "families": ["army"], "root": "nobody", "tree": {}}}}')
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
	for f in ["economy", "damage", "units", "defenses", "terrain", "assaults", "abilities", "ai", "lobby"]:
		var fa := FileAccess.open("%s/%s.json" % [dir, f], FileAccess.WRITE)
		fa.store_string(FileAccess.get_file_as_string("res://data/rules/%s.json" % f))
		fa.close()
	var src: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rules/buildings.json"))
	# A tier 2 unit may not sit under a tier 3 one (tiers only go up).
	src["workshops"]["army_tent"]["tree"]["scout"] = ["guard"]
	src["workshops"]["army_tent"]["tree"]["captain"] = ["breacher"]
	var bad := FileAccess.open("%s/buildings.json" % dir, FileAccess.WRITE)
	bad.store_string(JSON.stringify(src))
	bad.close()
	var c := Catalog.new()
	c.load_from(dir, "res://data/maps")
	ok("\n".join(c.errors).contains("is tier 2 but sits at tier 4"), "tier depth must match the unit")


func test_all_three_maps() -> void:
	var c := catalog()
	eq(c.maps["straight"]["length_units"], 120 * 200, "Straight is 120 tiles")
	eq(c.maps["h"]["length_units"], 120 * 200, "H is 120 tiles")
	eq(c.maps["m"]["length_units"], 144 * 200, "M is 144 tiles (24 x 32 diagonals are 40 long)")
	eq(c.maps["m"]["segment_units"], [6400, 8000, 8000, 6400], "M segment lengths")
	eq(c.terrain["entry_d_units"], 24 * 200, "ridge entry ramp at d = 24")
	eq(c.terrain["exit_d_units"], 16 * 200, "ridge exit ramp at d = 16")
	eq(c.terrain["pad_d_units"].size(), 5, "five ridge pads per side")
