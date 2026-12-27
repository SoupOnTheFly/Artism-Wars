## Player options that live on this computer only (never sent to the host):
## sound, video, interface size, accessibility and keys. Saved in user://settings.cfg so
## they survive restarts. The menu that edits them is options_menu.gd.
extends RefCounted

const Keybinds := preload("res://src/ui/keybinds.gd")
const Words := preload("res://src/text/words.gd")

const FILE := "user://settings.cfg"
## Every option by "section/key" in the file. The volume starts lower than
## full: attack sounds add up in big fights.
const DEFAULTS := {
	"audio/volume": 0.6,           # Master bus, 0..1
	"audio/effects": 1.0,          # Effects bus: attack sounds
	"audio/music": 1.0,            # Music bus
	"audio/muted": false,
	"audio/background": true,      # keep playing when another window is in front
	"ui/scale": 0.8,               # multiplies the window's stretch
	"video/mode": "window",
	"video/size": Vector2i(1280, 720),
	"video/vsync": true,
	"video/fps": 0,                # 0 = no limit
	"video/shadows": true,
	"video/msaa": 0,               # Viewport.MSAA_*
	"video/render_scale": 1.0,     # 3D resolution; the interface stays sharp
	"game/chat_always": false,     # keep the chat on screen without new messages
	"language/code": "",           # Words.LANGUAGES; "" = like the computer
	"game/edge_pan": true,         # the mouse at the screen's edge moves the camera
	"game/camera_speed": 1.0,      # of the pan keys and the screen edge
	"access/team_colors": "red_blue",   # a palette of the presentation catalog
	"access/health_bars": "green",      # or in the colors of the teams
	"access/calm": false,          # no flashes, less motion
	"studio/paper": Color("f6efe0"),   # behind a drawing in the art studio only
}
## Options limited to a list; anything else in the file becomes the default.
const CHOICES := {
	"ui/scale": [0.7, 0.8, 0.9, 1.0, 1.15, 1.3],
	"game/camera_speed": [0.5, 0.75, 1.0, 1.5, 2.0],
	"access/team_colors": ["red_blue", "yellow_purple"],
	"access/health_bars": ["green", "team"],
	"video/mode": ["window", "borderless", "fullscreen"],
	"video/size": [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3200, 1800), Vector2i(3840, 2160)],
	"video/fps": [0, 30, 60, 120, 144, 240],
	"video/msaa": [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X],
	"video/render_scale": [0.5, 0.75, 1.0],
}
const WINDOW_MODES := {
	"window": Window.MODE_WINDOWED,
	"borderless": Window.MODE_FULLSCREEN,
	"fullscreen": Window.MODE_EXCLUSIVE_FULLSCREEN,
}
const BUSES := {"audio/effects": "Effects", "audio/music": "Music"}

## "" keeps options in memory only, for automated runs and tests.
static var path := FILE
## Silence for this run only (--mute), not saved.
static var force_mute := false
static var focused := true
static var _values: Dictionary = DEFAULTS.duplicate()


static func value(key: String):
	return _values[key]


## The language to show: the picked one, or the computer's until then. An
## automated run is in English unless told otherwise (--language=CODE).
static func language() -> String:
	var code: String = _values["language/code"]
	return code if Words.LANGUAGES.has(code) else "en" if path == "" else Words.best_for(OS.get_locale())


## Change an option and save it. Applying it is up to the caller.
static func put(key: String, v) -> void:
	_values[key] = _clean(key, v)
	save()


## Put every option of a section ("audio", "video") back to its default.
static func reset(section: String) -> void:
	for key in DEFAULTS:
		if key.get_slice("/", 0) == section:
			_values[key] = DEFAULTS[key]
	save()


static func _clean(key: String, v):
	var def = DEFAULTS[key]
	if typeof(v) != typeof(def):
		return def
	if CHOICES.has(key):
		for c in CHOICES[key]:
			if c == v or (v is float and is_equal_approx(c, v)):
				return c
		return def
	return clampf(v, 0.0, 1.0) if v is float else v


static func load_saved() -> void:
	_values = DEFAULTS.duplicate()
	Keybinds.reset()
	var cfg := ConfigFile.new()
	if path == "" or cfg.load(path) != OK:
		return
	for key in DEFAULTS:
		var at: PackedStringArray = key.split("/")
		_values[key] = _clean(key, cfg.get_value(at[0], at[1], DEFAULTS[key]))
	var keys := {}
	if cfg.has_section("keys"):
		for action in cfg.get_section_keys("keys"):
			keys[action] = cfg.get_value("keys", action)
	Keybinds.restore(keys)


static func save() -> void:
	if path == "":
		return
	var cfg := ConfigFile.new()
	for key in DEFAULTS:
		var at: PackedStringArray = key.split("/")
		cfg.set_value(at[0], at[1], _values[key])
	var keys := Keybinds.changes()
	for action in keys:
		cfg.set_value("keys", action, keys[action])
	cfg.save(path)


# --- applying ---------------------------------------------------------------------

## Everything, once at the start of the game.
static func apply_all(window: Window) -> void:
	apply_audio()
	apply_ui_scale(window)
	apply_video(window)
	# A fresh install keeps the window the project opened.
	if _values["video/mode"] != "window" or _values["video/size"] != DEFAULTS["video/size"]:
		apply_window(window)


static func apply_audio() -> void:
	for key in BUSES:
		var bus := AudioServer.get_bus_index(BUSES[key])
		if bus < 0:
			AudioServer.add_bus()
			bus = AudioServer.bus_count - 1
			AudioServer.set_bus_name(bus, BUSES[key])
		_set_bus(bus, _values[key], false)
	_set_bus(0, _values["audio/volume"], force_mute or _values["audio/muted"] or not (focused or _values["audio/background"]))


static func _set_bus(bus: int, volume: float, mute: bool) -> void:
	AudioServer.set_bus_mute(bus, mute or volume <= 0.001)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(volume, 0.001)))


## Whether nothing can be heard, for the speaker buttons.
static func is_silent() -> bool:
	return force_mute or _values["audio/muted"] or _values["audio/volume"] <= 0.001


## Turn all sound on or off; returns true when it is now off.
static func toggle_mute() -> bool:
	var off: bool = not (force_mute or _values["audio/muted"])
	force_mute = false
	put("audio/muted", off)
	apply_audio()
	return off


static func apply_ui_scale(window: Window) -> void:
	window.content_scale_factor = _values["ui/scale"]


## Quality options. The sun's shadows belong to the match view.
static func apply_video(window: Window) -> void:
	window.msaa_3d = _values["video/msaa"]
	window.scaling_3d_scale = _values["video/render_scale"]
	Engine.max_fps = _values["video/fps"]
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if _values["video/vsync"] else DisplayServer.VSYNC_DISABLED)


## Phones always fill the screen, and a game shown inside the Godot editor
## does not own its window.
static func can_change_window() -> bool:
	return not OS.has_feature("mobile") and not Engine.is_embedded_in_editor()


## Window mode and size. Separate from the rest, so changing another option
## never undoes a window the player resized or maximized by hand.
static func apply_window(window: Window) -> void:
	if not can_change_window():
		return
	window.mode = WINDOW_MODES[_values["video/mode"]]
	if _values["video/mode"] == "window":
		var room := DisplayServer.screen_get_usable_rect(window.current_screen).size
		var size: Vector2i = _values["video/size"]
		window.size = size.min(room) if room.x > 0 and room.y > 0 else size
		window.move_to_center()


## Window sizes that fit on the player's screen.
static func window_sizes(window: Window) -> Array:
	var room := DisplayServer.screen_get_size(window.current_screen)
	var fits: Array = CHOICES["video/size"].filter(func(s): return s.x <= room.x and s.y <= room.y)
	return fits if not fits.is_empty() else [DEFAULTS["video/size"]]
