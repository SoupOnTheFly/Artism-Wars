extends "res://tests/test_base.gd"

const Sfx := preload("res://src/ui/sfx.gd")
const Presentation := preload("res://src/ui/presentation.gd")


func test_every_attack_type_has_a_sound() -> void:
	var damage = JSON.parse_string(FileAccess.get_file_as_string("res://data/rules/damage.json"))
	var sfx = Sfx.new()
	sfx.setup(Presentation.load_default().sounds())
	for kind in damage["attack_types"]:
		ok(sfx.has_sound("attacks:" + str(kind)), "attack sound for %s" % kind)
	var c := catalog()
	var tower_types := {}
	for k in c.defenses["fixed_conv"]:
		tower_types[str(c.defenses["fixed_conv"][k].get("attack", ""))] = true
	for k in c.defenses["ridge"]["tiers"]:
		tower_types[str(c.defenses["ridge"]["tiers"][k].get("attack", ""))] = true
	tower_types.erase("")
	eq(tower_types.size(), 2, "towers shoot piercing and blunt")
	for kind in tower_types:
		ok(sfx.has_sound("towers:" + str(kind)), "tower sound for %s" % kind)
	sfx.free()


func test_synthesized_sounds_are_short_and_not_silent() -> void:
	var sfx = Sfx.new()
	var sounds: Dictionary = Presentation.load_default().sounds()
	for group in ["attacks", "towers"]:
		for kind in sounds[group]:
			var w: AudioStreamWAV = sfx.synthesize(sounds[group][kind])
			ok(w.get_length() > 0.03 and w.get_length() <= 0.6, "%s:%s lasts %.2f s" % [group, kind, w.get_length()])
			var loud := 0
			for i in range(0, w.data.size(), 2):
				loud = maxi(loud, absi(w.data.decode_s16(i)))
			ok(loud > 20000, "%s:%s peak %d" % [group, kind, loud])
	sfx.free()
