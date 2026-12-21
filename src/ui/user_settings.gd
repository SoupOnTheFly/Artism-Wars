## Player options that live on this computer only (never sent to the host):
## sound volume and the size of the on-screen interface. Saved in
## user://settings.cfg so they survive restarts.
extends RefCounted

const FILE := "user://settings.cfg"
## Interface sizes offered in the options (multiplies the window's stretch).
const UI_SIZES := [0.7, 0.8, 0.9, 1.0]

## 0..1, applied to the Master bus. Starts lower than full: attack sounds
## add up in big fights.
static var volume := 0.6
static var ui_scale := 0.8


static func load_saved() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(FILE) == OK:
		volume = clampf(float(cfg.get_value("audio", "volume", volume)), 0.0, 1.0)
		ui_scale = clampf(float(cfg.get_value("ui", "scale", ui_scale)), 0.5, 1.5)


static func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "volume", volume)
	cfg.set_value("ui", "scale", ui_scale)
	cfg.save(FILE)


static func set_volume(v: float) -> void:
	volume = clampf(v, 0.0, 1.0)
	apply_volume()


static func apply_volume() -> void:
	var bus := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_mute(bus, volume <= 0.001)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(volume, 0.001)))


static func apply_ui_scale(window: Window) -> void:
	window.content_scale_factor = ui_scale
