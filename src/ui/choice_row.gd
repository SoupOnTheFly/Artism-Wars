## A row of buttons of which one is picked, the menus' replacement for
## dropdowns (Mike, Dec 24). The picked one is filled with the row's color,
## also for guests, who see the host's choices but cannot change them. With
## `wraps` it goes on in a second line where the first is full.
extends HFlowContainer

signal picked(index: int)

const Look := preload("res://src/ui/title_screen.gd")
const INK := Color("1d140d")

var buttons: Array = []
var wraps := false
## Set to FOCUS_NONE where keys belong to something else.
var focus := Control.FOCUS_ALL
var locked := false
var _tint := Look.GILT
var _picked := -2


## `items`: each {"text"} plus optional "small" (a second line), "tip" and
## "icon" (a Callable that draws on the given control, in the text's color
## unless "tinted" is false).
func setup(items: Array, tint: Color, font_size: int = 15, min_size: Vector2 = Vector2.ZERO, pad: Vector2 = Vector2(12, 6), gap: int = 6) -> void:
	_tint = tint
	for old in buttons:
		remove_child(old["button"])
		old["button"].queue_free()
	buttons = []
	_picked = -2
	add_theme_constant_override("h_separation", gap)
	add_theme_constant_override("v_separation", gap)
	for i in items.size():
		var it: Dictionary = items[i]
		var b := Button.new()
		b.custom_minimum_size = min_size
		b.focus_mode = focus
		b.tooltip_text = str(it.get("tip", ""))
		b.pressed.connect(func(): picked.emit(i))
		var box := MarginContainer.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		for side in ["left", "right"]:
			box.add_theme_constant_override("margin_" + side, int(pad.x))
		for side in ["top", "bottom"]:
			box.add_theme_constant_override("margin_" + side, int(pad.y))
		b.add_child(box)
		var col := VBoxContainer.new()
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_theme_constant_override("separation", 0)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(col)
		var labels: Array = []
		if it.has("icon"):
			var pic := Control.new()
			pic.custom_minimum_size = Vector2(0, 26)
			pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pic.draw.connect((it["icon"] as Callable).bind(pic))
			col.add_child(pic)
			if it.get("tinted", true):
				labels.append(pic)
		labels.append(_line(col, str(it["text"]), font_size))
		if it.has("small"):
			labels.append(_line(col, str(it["small"]), 12))
		# Buttons don't grow around their children by themselves.
		box.minimum_size_changed.connect(func():
			b.custom_minimum_size = min_size.max(box.get_combined_minimum_size())
			_hold_line())
		b.custom_minimum_size = min_size.max(box.get_combined_minimum_size())
		add_child(b)
		buttons.append({"button": b, "labels": labels})
	_hold_line()
	select(-1)


## Unless it wraps, the row is as wide as all its buttons.
func _hold_line() -> void:
	if not wraps:
		var gap := get_theme_constant("h_separation")
		custom_minimum_size.x = buttons.reduce(func(w, e): return w + e["button"].custom_minimum_size.x + gap, 1.0 - gap)


func _line(col: Control, text: String, font_size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(l)
	return l


## Show which one is picked (-1 for none); never emits `picked`.
func select(index: int) -> void:
	if index == _picked:
		return
	_picked = index
	for i in buttons.size():
		var b: Button = buttons[i]["button"]
		var on := i == index
		var bg: Color = _tint if on else _tint.darkened(0.72)
		for st in ["normal", "hover", "pressed", "disabled"]:
			var fill := bg.lightened(0.12) if st == "hover" else bg
			b.add_theme_stylebox_override(st, Look._style(fill, _tint.lightened(0.35) if on else _tint.darkened(0.3), 2))
		for l in buttons[i]["labels"]:
			if l is Label:
				l.add_theme_color_override("font_color", INK if on else Look.CREAM)
			else:
				l.modulate = INK if on else Look.CREAM


func picked_index() -> int:
	return _picked


func set_locked(on: bool) -> void:
	locked = on
	for i in buttons.size():
		var b: Button = buttons[i]["button"]
		b.disabled = locked
		b.modulate.a = 0.55 if locked and i != _picked else 1.0
