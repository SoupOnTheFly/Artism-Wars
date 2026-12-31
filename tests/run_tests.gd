## Headless test runner:
##   godot --headless --path . -s tests/run_tests.gd
##   ... -s tests/run_tests.gd -- --only=production,ai   (suites by name)
## Exits with code 0 when every test passes, 1 otherwise.
extends SceneTree

const SUITES := [
	"res://tests/test_catalog.gd",
	"res://tests/test_economy.gd",
	"res://tests/test_combat.gd",
	"res://tests/test_production.gd",
	"res://tests/test_collision.gd",
	"res://tests/test_determinism.gd",
	"res://tests/test_defense.gd",
	"res://tests/test_towers.gd",
	"res://tests/test_assaults.gd",
	"res://tests/test_abilities.gd",
	"res://tests/test_more_abilities.gd",
	"res://tests/test_third_abilities.gd",
	"res://tests/test_counters.gd",
	"res://tests/test_elements.gd",
	"res://tests/test_toughness.gd",
	"res://tests/test_gallery.gd",
	"res://tests/test_lanes.gd",
	"res://tests/test_spotting.gd",
	"res://tests/test_multilane.gd",
	"res://tests/test_lobby.gd",
	"res://tests/test_draft.gd",
	"res://tests/test_length.gd",
	"res://tests/test_field.gd",
	"res://tests/test_skins.gd",
	"res://tests/test_families.gd",
	"res://tests/test_sfx.gd",
	"res://tests/test_shots.gd",
	"res://tests/test_options.gd",
	"res://tests/test_words.gd",
	"res://tests/test_surrender.gd",
	"res://tests/test_report.gd",
	"res://tests/test_trophies.gd",
	"res://tests/test_art_vote.gd",
	"res://tests/test_sheets.gd",
	"res://tests/test_studio.gd",
	"res://tests/test_identity.gd",
	"res://tests/test_party.gd",
	"res://tests/test_waves.gd",
	"res://tests/test_drawn_heroes.gd",
	"res://tests/test_artist.gd",
	"res://tests/test_monsters.gd",
	"res://tests/test_ai.gd",
	"res://tests/test_tutorial.gd",
]


func _initialize() -> void:
	var passed := 0
	var failed := 0
	var only: Array = []
	for a in OS.get_cmdline_user_args():
		if str(a).begins_with("--only="):
			only = str(a).trim_prefix("--only=").split(",")
	for path in SUITES:
		if not only.is_empty() and not only.has(path.get_file().trim_prefix("test_").trim_suffix(".gd")):
			continue
		var script = load(path)
		if script == null or not script.can_instantiate():
			failed += 1
			print("  FAIL  %s could not be loaded" % path)
			continue
		var suite = script.new()
		var names: Array = []
		for m in suite.get_method_list():
			if str(m["name"]).begins_with("test_"):
				names.append(str(m["name"]))
		names.sort()
		for n in names:
			suite.failures = []
			suite.call(n)
			if suite.failures.is_empty():
				passed += 1
				print("  ok    %s::%s" % [path.get_file(), n])
			else:
				failed += 1
				print("  FAIL  %s::%s" % [path.get_file(), n])
				for f in suite.failures:
					print("        - %s" % f)
	print("\n%d passed, %d failed" % [passed, failed])
	quit(0 if failed == 0 else 1)
