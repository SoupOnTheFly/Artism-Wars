## Headless test runner:
##   godot --headless --path . -s tests/run_tests.gd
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
	"res://tests/test_assaults.gd",
	"res://tests/test_toughness.gd",
	"res://tests/test_lobby.gd",
	"res://tests/test_ai.gd",
]


func _initialize() -> void:
	var passed := 0
	var failed := 0
	for path in SUITES:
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
