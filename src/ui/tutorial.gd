## Shows the tutorial's lessons over the match: a panel at the top with the
## hint of the moment, a glow around the button to press and an arrow at the
## place to click. What to say comes from tutorial_guide.gd; main.gd owns the
## match and does what the signals ask.
extends Control

const Words := preload("res://src/text/words.gd")
const TitleScreen := preload("res://src/ui/title_screen.gd")

## The match should wait, or go on.
signal reading_changed(on: bool)
## The last lesson was reached.
signal learned
signal leave_pressed

const GLOW := Color("ffe04a")
const PANEL_W := 560.0
const CHECK_S := 0.1

var guide: RefCounted
## True while the player reads and the match waits.
var reading := false
var hint: Dictionary = {}
var _view: Node3D
var _card: Control
var _portraits: Control
## Returns {"sel", "menu", "placing"}: what the player has open.
var _ui: Callable
var _panel: PanelContainer
var _count: Label
var _title: Label
var _text: Label
var _next: Button
var _leave: Button
var _wait := 0.0
var _t := 0.0
var _looked := ""
var _learned := false
## An extra line under the last lesson, such as the Paint it earned.
var note := ""


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	theme = TitleScreen.menu_theme()
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.offset_top = 38
	_panel.custom_minimum_size.x = PANEL_W
	var box := StyleBoxFlat.new()
	box.bg_color = Color("241a13f2")
	box.border_color = TitleScreen.GILT
	box.set_border_width_all(2)
	box.set_corner_radius_all(8)
	box.content_margin_left = 18
	box.content_margin_right = 18
	box.content_margin_top = 10
	box.content_margin_bottom = 12
	_panel.add_theme_stylebox_override("panel", box)
	add_child(_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	_panel.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	_title = Label.new()
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.add_theme_font_size_override("font_size", 21)
	_title.add_theme_color_override("font_color", GLOW)
	head.add_child(_title)
	_count = Label.new()
	_count.add_theme_font_size_override("font_size", 13)
	_count.add_theme_color_override("font_color", TitleScreen.CREAM)
	head.add_child(_count)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.x = PANEL_W - 40
	_text.add_theme_font_size_override("font_size", 16)
	col.add_child(_text)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 10)
	col.add_child(row)
	_leave = _button(Words.t("Back to title"), func(): leave_pressed.emit())
	row.add_child(_leave)
	_next = _button(Words.t("Next"), press_next)
	row.add_child(_next)


func _button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(140, 38)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(on_press)
	return b


func start(p_guide: RefCounted, view: Node3D, card: Control, portraits: Control, ui: Callable) -> void:
	guide = p_guide
	_view = view
	_card = card
	_portraits = portraits
	_ui = ui
	_wait = 0.0
	_looked = ""
	_learned = false
	note = ""
	hint = {}
	visible = true


## The match is over or left behind.
func stop() -> void:
	visible = false
	guide = null
	hint = {}
	_set_reading(false)


func press_next() -> void:
	if guide != null and hint.get("read", false):
		guide.next()
		_refresh()


func _set_reading(on: bool) -> void:
	if on != reading:
		reading = on
		reading_changed.emit(on)


func _process(delta: float) -> void:
	if not visible or guide == null or guide.query.state.is_empty():
		return
	_t += delta
	_wait -= delta
	if _wait <= 0.0:
		_wait = CHECK_S
		_refresh()
	queue_redraw()


func _refresh() -> void:
	if guide.advance():
		print("[tutorial] %s" % guide.lesson())
	if guide.over():
		stop()
		return
	hint = guide.hint(_ui.call())
	var last: bool = guide.at_lesson == guide.LESSONS.size() - 1
	_title.text = hint["title"]
	_count.text = Words.t("%d of %d", [guide.at_lesson + 1, guide.LESSONS.size()])
	_text.text = hint["text"] + ("\n" + note if last and note != "" else "")
	_next.visible = hint.get("read", false)
	_next.text = Words.t("Keep playing") if last else Words.t("Next")
	_leave.visible = last
	_panel.reset_size()
	_set_reading(hint.get("read", false))
	# Once per lesson and place, so the player's own scrolling is left alone.
	var look: String = hint.get("look", "")
	if look != "" and _looked != guide.lesson() + look:
		_looked = guide.lesson() + look
		_look(look)
	if last and not _learned:
		_learned = true
		learned.emit()


func _look(at: String) -> void:
	match at:
		"yard":
			_view.center_on_yard()
		"troop":
			var u: Dictionary = guide.first_troop()
			_view.center_on_unit(int(u["id"]))
		"hero":
			_view.center_on_hero()
		_:
			var p: Dictionary = guide.look_painting(at)
			if not p.is_empty():
				_view.center_on_at(p["at"])


# --- pointing ---------------------------------------------------------------------

## The card slot whose action has every value in `want`, or -1.
func slot_with(want: Dictionary) -> int:
	if want.is_empty():
		return -1
	for i in _card._acts.size():
		var a: Dictionary = _card._acts[i]
		if want.keys().all(func(k): return a.get(k, a.get("cmd", {}).get(k)) == want[k]):
			return i
	return -1


func _draw() -> void:
	if hint.is_empty():
		return
	var slot := slot_with(hint.get("slot", {}))
	if slot >= 0:
		var b: Control = _card._buttons[slot]
		_glow(b)
		_arrow(b.get_global_transform_with_canvas() * Vector2(b.size.x / 2.0, -6), Vector2.DOWN, Words.t("Press"))
	if hint.has("portrait") and _portraits.get_child_count() > 0:
		_glow(_portraits.get_child(0))
	if not hint.get("at", []).is_empty():
		_point_at(hint["at"], hint.get("click", "left"))


func _glow(c: Control) -> void:
	var r: Rect2 = c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)
	var k := 0.5 + 0.5 * sin(_t * 6.0)
	for i in 3:
		draw_rect(r.grow(2.0 + i * 3.0 + k * 3.0), Color(GLOW, 0.95 - i * 0.3), false, 3.0)


## A bouncing arrow over a map point, held inside the screen when the point
## is out of sight, with the mouse button to use.
func _point_at(at: Array, click: String) -> void:
	var s = _view.screen_of(at)
	if s == null:
		return
	var tip: Vector2 = s
	var area := Rect2(Vector2(60, 190), size - Vector2(120, 250))
	var seen := area.has_point(tip)
	var dir := Vector2.DOWN
	if not seen:
		tip = tip.clamp(area.position, area.end)
		dir = (s - tip).normalized()
	if seen:
		_view.ring_on(self, at, 0.9 + 0.12 * sin(_t * 5.0), GLOW)
	_arrow(tip, dir, Words.t("Right-click") if click == "right" else Words.t("Left-click"))


## A bouncing arrow with its tip at a point, and a word at its tail.
func _arrow(tip: Vector2, dir: Vector2, text: String) -> void:
	var bounce := 8.0 + 7.0 * absf(sin(_t * 4.0))
	var end := tip - dir * bounce
	var side := dir.orthogonal()
	var shape := PackedVector2Array([end, end - dir * 22 + side * 17, end - dir * 22 + side * 7, end - dir * 48 + side * 7,
		end - dir * 48 - side * 7, end - dir * 22 - side * 7, end - dir * 22 - side * 17])
	draw_colored_polygon(shape, GLOW)
	draw_polyline(shape + PackedVector2Array([shape[0]]), Color("3b2a1d"), 2.5, true)
	var font := get_theme_default_font()
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	var o := (end - dir * 60 + Vector2(-w / 2.0, 0)).clamp(Vector2(8, 24), size - Vector2(w + 8, 8))
	draw_string_outline(font, o, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 7, Color("241a13"))
	draw_string(font, o, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, GLOW)
