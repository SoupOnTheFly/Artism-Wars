extends "res://tests/test_base.gd"


func test_default_catalog_is_valid() -> void:
	var c := catalog()
	eq(c.errors, PackedStringArray(), "catalog errors")
	ok(c.version.length() == 16, "catalog has a version hash")


func test_converted_values() -> void:
	var c := catalog()
	eq(c.units["scout"]["gap_ticks"], 20, "scout gap ticks")
	eq(c.units["scout"]["speed_units_per_tick"], 30, "speed 3 moves 30 units per tick")
	eq(c.units["scout"]["reach_units"], 200, "melee reach")
	eq(c.buildings["army_tent"]["build_ticks"], 80, "tent build ticks")
	eq(c.buildings["army_tent"]["launch_ticks"], 80, "tent launch ticks")
	eq(c.economy["ticks_per_builder_step"], 4, "five grid steps per second")
	eq(c.maps["straight"]["length_units"], 120 * 200, "straight length")


func test_damage_matchups() -> void:
	var c := catalog()
	var scout: Dictionary = c.units["scout"]
	eq(c.hit_damage(scout, "light", 0), 18, "Scout vs light Mouse")
	eq(c.hit_damage(scout, "medium", 0), 12, "Scout vs medium")
	eq(c.hit_damage(scout, "tower", 0), 6, "Scout vs tower")
	eq(c.hit_damage(scout, "stronghold", 0), 12, "Scout vs stronghold")
	eq(c.hit_damage({"hit": 22, "attack": "blunt"}, "heavy", 6), 27, "Breacher vs Guard")
	eq(c.hit_damage({"hit": 9, "attack": "siege"}, "tower", 0, 10), 90, "Ram vs tower")
	eq(c.hit_damage({"hit": 2, "attack": "slashing"}, "heavy", 9), 1, "minimum damage on hit")


func test_rejects_bad_data() -> void:
	var dir := "user://bad_rules"
	DirAccess.make_dir_recursive_absolute(dir)
	for f in ["economy", "damage", "units", "defenses", "ai"]:
		var src := FileAccess.get_file_as_string("res://data/rules/%s.json" % f)
		var fa := FileAccess.open("%s/%s.json" % [dir, f], FileAccess.WRITE)
		fa.store_string(src)
		fa.close()
	var bad := FileAccess.open("%s/buildings.json" % dir, FileAccess.WRITE)
	bad.store_string('{"army_tent": {"class": "basic", "builder": "lead", "build_cost": 0, "build_ms": 4000, "launch_ms": 0, "tiers": [{"tier": 1, "unit": "nobody"}]}}')
	bad.close()
	var c := Catalog.new()
	c.load_from(dir, "res://data/maps")
	ok(not c.is_valid(), "invalid catalog is rejected")
	var joined := "\n".join(c.errors)
	ok(joined.contains("positive price"), "zero price rejected")
	ok(joined.contains("launch_ms"), "zero interval rejected")
	ok(joined.contains("unknown unit"), "unknown unit rejected")
