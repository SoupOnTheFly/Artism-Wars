extends "res://tests/test_base.gd"

const UserSettings := preload("res://src/ui/user_settings.gd")
const Keybinds := preload("res://src/ui/keybinds.gd")
const CommandCard := preload("res://src/ui/command_card.gd")
const NetSession := preload("res://src/net/net_session.gd")

const TMP := "user://test_settings.cfg"


## Runs against a scratch file, never the player's own options.
func _fresh() -> void:
	UserSettings.path = TMP
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))
	UserSettings.load_saved()


func _done() -> void:
	_fresh()
	UserSettings.path = ""


func test_default_keys_are_unique() -> void:
	Keybinds.reset()
	var seen := {}
	for g in Keybinds.GROUPS:
		for a in g[1]:
			for k in a[2]:
				if k != KEY_NONE:
					ok(not seen.has(k), "%s used by %s and %s" % [Keybinds.key_name(k), a[0], seen.get(k)])
					ok(not Keybinds.RESERVED.has(k), "%s is reserved" % a[0])
					seen[k] = a[0]
	for i in CommandCard.SLOTS:
		ok(CommandCard.key_label(i) != "-", "card slot %d has a key" % i)
	# Every card key in the options menu presses a place on the card.
	for g in Keybinds.GROUPS:
		for a in g[1]:
			if a[0].begins_with("card_"):
				ok(CommandCard.slot_of(a[0]) >= 0, "%s has a place" % a[0])
	eq([CommandCard.slot_of("card_1"), CommandCard.slot_of("card_6"), CommandCard.slot_of("card_14")], [0, 4, 11], "keys saved for the old 5-wide card keep their button")


func test_rebinding_swaps_keys() -> void:
	Keybinds.reset()
	eq(Keybinds.rebind("card_1", 0, KEY_P), "", "P was free")
	eq(Keybinds.action_for(KEY_P), "card_1", "P")
	eq(Keybinds.action_for(KEY_Q), "", "Q is free now")
	eq(Keybinds.rebind("card_1", 0, KEY_W), "cam_up", "W panned the camera")
	eq(Keybinds.keys_of("cam_up"), [KEY_P, KEY_UP], "the camera got P")
	eq(Keybinds.rebind("cam_up", 0, KEY_UP), "", "swapping inside one action")
	eq(Keybinds.keys_of("cam_up"), [KEY_UP, KEY_P], "both keys kept")
	eq(Keybinds.rebind("mute", 0, KEY_ESCAPE), "", "Esc is refused")
	eq(Keybinds.label("mute"), "M", "mute unchanged")
	Keybinds.rebind("mute", 0, KEY_NONE)
	eq(Keybinds.label("mute"), "-", "no key left")
	eq(Keybinds.action_for(KEY_NONE), "", "an empty key does nothing")
	eq(Keybinds.action_for(KEY_KP_3), "portrait_3", "number pad")
	Keybinds.reset()


func test_options_survive_a_restart() -> void:
	_fresh()
	UserSettings.put("audio/effects", 0.35)
	UserSettings.put("video/size", Vector2i(1920, 1080))
	UserSettings.put("video/fps", 60)
	Keybinds.rebind("card_1", 0, KEY_W)
	UserSettings.save()
	UserSettings.load_saved()
	eq(UserSettings.value("audio/effects"), 0.35, "attack sounds")
	eq(UserSettings.value("video/size"), Vector2i(1920, 1080), "window size")
	eq(UserSettings.value("video/fps"), 60, "frame limit")
	eq(Keybinds.action_for(KEY_W), "card_1", "W")
	eq(Keybinds.action_for(KEY_Q), "cam_up", "Q")
	UserSettings.reset("video")
	eq(UserSettings.value("video/fps"), 0, "video page reset")
	eq(UserSettings.value("audio/effects"), 0.35, "audio page untouched")
	_done()


func test_older_and_broken_files_load() -> void:
	_fresh()
	var cfg := ConfigFile.new()
	# What v0.5.29 to v0.5.44 saved.
	cfg.set_value("audio", "volume", 0.25)
	cfg.set_value("ui", "scale", 0.9)
	cfg.set_value("video", "mode", "sideways")
	cfg.set_value("video", "fps", "fast")
	cfg.set_value("video", "render_scale", -4.0)
	cfg.set_value("audio", "music", 7.0)
	cfg.set_value("keys", "card_1", [KEY_M, KEY_M])
	cfg.set_value("keys", "card_2", "Q")
	cfg.set_value("keys", "gone", [KEY_L, KEY_NONE])
	cfg.save(TMP)
	UserSettings.load_saved()
	eq(UserSettings.value("audio/volume"), 0.25, "volume kept")
	eq(UserSettings.value("ui/scale"), 0.9, "interface size kept")
	eq(UserSettings.value("video/mode"), "window", "unknown mode")
	eq(UserSettings.value("video/fps"), 0, "wrong type")
	eq(UserSettings.value("video/render_scale"), 1.0, "not in the list")
	eq(UserSettings.value("audio/music"), 1.0, "clamped")
	eq(Keybinds.keys_of("card_1"), [KEY_M, KEY_NONE], "one key once")
	eq(Keybinds.keys_of("mute"), [KEY_NONE, KEY_NONE], "a saved key beats a default")
	eq(Keybinds.label("card_2"), "E", "nonsense ignored")
	_done()


func test_sound_buses_and_mute() -> void:
	_fresh()
	UserSettings.put("audio/effects", 0.5)
	UserSettings.apply_audio()
	var bus := AudioServer.get_bus_index("Effects")
	ok(bus > 0 and AudioServer.get_bus_index("Music") > 0, "buses exist")
	ok(absf(AudioServer.get_bus_volume_db(bus) - linear_to_db(0.5)) < 0.01, "effects at half")
	ok(UserSettings.toggle_mute() and AudioServer.is_bus_mute(0), "muted")
	ok(not UserSettings.toggle_mute() and not AudioServer.is_bus_mute(0), "back on")
	UserSettings.put("audio/background", false)
	UserSettings.focused = false
	UserSettings.apply_audio()
	ok(AudioServer.is_bus_mute(0), "silent in the background")
	UserSettings.focused = true
	UserSettings.apply_audio()
	ok(not AudioServer.is_bus_mute(0), "sound returns")
	_done()
	UserSettings.apply_audio()


func test_an_offline_match_waits_while_paused() -> void:
	var net := NetSession.new()
	net.catalog = catalog()
	net.match_host = MatchHost.new(catalog(), MatchHost.make_settings(3, two_seats(), 0, "straight"))
	net.mode = NetSession.Mode.OFFLINE
	net._match_running = true
	net.paused = true
	net._process(0.5)
	net._catch_up()
	eq(int(net.match_host.sim.state["tick"]), 0, "paused")
	net.paused = false
	net._process(0.5)
	net._catch_up()   # ticks run on a worker thread
	ok(int(net.match_host.sim.state["tick"]) > 0, "goes on")
	net.free()
