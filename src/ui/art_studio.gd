## The art studio (Mike, Dec 22): players draw their own creatures, tag the
## hands, body and legs, watch them walk and attack, and pick which of
## their troops wear the drawing. Looks only; rules never see a drawing.
extends Control

const Drawing := preload("res://src/art/drawing.gd")
const Puppet := preload("res://src/art/puppet.gd")
const DrawCanvas := preload("res://src/ui/draw_canvas.gd")
const TitleScreen := preload("res://src/ui/title_screen.gd")
const GameView := preload("res://src/ui/game_view.gd")

signal closed
## Which troops wear what, or a worn drawing, changed.
signal wardrobe_changed

const TOOLS := [
	["brush", "Brush", "B", "Draw. New paint counts as the part picked below."],
	["eraser", "Eraser", "E", "Rub out paint."],
	["fill", "Fill", "F", "Pour color into an area."],
	["tag", "Tag brush", "T", "Paint over the drawing to say which part it is. The picture stays as it is."],
	["tag_fill", "Tag a color", "G", "Click a patch of one color to tag all of it."],
]
const SWATCHES := ["2b2320", "7d7a78", "c9d3dc", "ffffff", "d6473f", "f0803c", "f7c948", "8fce4a",
	"2f9e52", "4fc3d9", "3f7fd6", "3a3f9e", "8a56c9", "f28cc0", "f5cfa3", "7a4a2a"]
const SIZES := [1.5, 3.0, 5.0, 8.0, 12.0, 18.0, 28.0]
const PREVIEW_WALK_S := 2.6
const PREVIEW_ATTACKS := 3

var catalog: RefCounted
var presentation: RefCounted
var profile: RefCounted
var library: RefCounted
var sprites: RefCounted

var canvas: Control
var _item: Dictionary = {}
var _tool_buttons: Dictionary = {}
var _part_buttons: Array = []
var _size_slider: HSlider
var _color_pick: ColorPickerButton
var _name_edit: LineEdit
var _strip: HBoxContainer
var _delete: Button
var _group: OptionButton
var _groups: Array = []
var _troops: HFlowContainer
var _worn_label: Label

# The preview is baked on a worker thread after each change.
var _preview: TextureRect
var _frame := AtlasTexture.new()
var _clock := 0.0
var _bake_task := -1
var _bake_again := false
var _baked: Dictionary = {}


func setup(p_catalog: RefCounted, p_presentation: RefCounted, p_profile: RefCounted, p_library: RefCounted, p_sprites: RefCounted) -> void:
	catalog = p_catalog
	presentation = p_presentation
	profile = p_profile
	library = p_library
	sprites = p_sprites
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = TitleScreen.menu_theme()
	visible = false
	var back := ColorRect.new()
	back.color = Color("2a2029")
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 18)
	col.add_theme_constant_override("separation", 10)
	add_child(col)
	col.add_child(_build_head())
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 14)
	col.add_child(split)
	split.add_child(_build_tools())
	canvas = DrawCanvas.new()
	canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas.edited.connect(_on_edited)
	canvas.size_wheel.connect(func(step): _size_slider.value += step)
	split.add_child(canvas)
	split.add_child(_build_side())
	col.add_child(_build_strip())


## Show the studio with the newest drawing, or the example on a first visit.
func open() -> void:
	visible = true
	_list_groups()
	if library.items.is_empty():
		_add(Drawing.example())
	else:
		_select(library.items[-1])
	_pick_tool("brush")


# --- layout -----------------------------------------------------------------------

func _build_head() -> Control:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	head.add_child(_button("Back", _close, 18, Vector2(100, 46)))
	head.add_child(_label("Art studio", 32))
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "Name your creature"
	_name_edit.max_length = Drawing.NAME_MAX
	_name_edit.custom_minimum_size = Vector2(260, 40)
	_name_edit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_name_edit.text_changed.connect(func(t):
		_item["drawing"].name = t
		_save())
	_name_edit.text_submitted.connect(func(_t): _name_edit.release_focus())
	head.add_child(_name_edit)
	var hint := _label("Draw it facing right. Tag the hands and legs, and it walks and fights.", 16)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.clip_text = true
	head.add_child(hint)
	_delete = _button("Delete", _on_delete, 15, Vector2(120, 40))
	head.add_child(_delete)
	return head


func _build_tools() -> Control:
	var v := _panel(210)
	v.add_child(_label("Tool", 16))
	for t in TOOLS:
		var id: String = t[0]
		var b := _button("%s  [%s]" % [t[1], t[2]], func(): _pick_tool(id), 16, Vector2(0, 31))
		b.tooltip_text = t[3]
		_tool_buttons[id] = b
		v.add_child(b)
	v.add_child(_label("Part", 16))
	for p in Drawing.PART_NAMES.size():
		var b := _button("%s  [%d]" % [Drawing.PART_NAMES[p], p + 1], func(): _pick_part(p), 17, Vector2(0, 34))
		_part_buttons.append(b)
		v.add_child(b)
	v.add_child(_label("Brush size", 16))
	_size_slider = HSlider.new()
	_size_slider.max_value = SIZES.size() - 1
	_size_slider.value = 2
	_size_slider.focus_mode = Control.FOCUS_NONE
	_size_slider.value_changed.connect(func(i): canvas.radius = SIZES[int(i)])
	v.add_child(_size_slider)
	v.add_child(_label("Color", 16))
	var grid := GridContainer.new()
	grid.columns = 4
	v.add_child(grid)
	for hex in SWATCHES:
		var c := Color(hex)
		var b := _button("", func(): _pick_color(c), 10, Vector2(42, 26))
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, TitleScreen._style(c, Color.WHITE if st == "hover" else Color("17140f"), 2))
		grid.add_child(b)
	_color_pick = ColorPickerButton.new()
	_color_pick.custom_minimum_size.y = 28
	_color_pick.edit_alpha = false
	_color_pick.focus_mode = Control.FOCUS_NONE
	_color_pick.tooltip_text = "The color in use. Click for any other color."
	_color_pick.color = Color(SWATCHES[0])
	_color_pick.color_changed.connect(_pick_color)
	v.add_child(_color_pick)
	var edits := GridContainer.new()
	edits.columns = 2
	v.add_child(edits)
	for e in [["Undo", func(): canvas.undo(), "Ctrl+Z"], ["Redo", func(): canvas.redo(), "Ctrl+Y"],
			["Flip", func(): canvas.mirror(), "Mirror the drawing left to right"], ["Clear", func(): canvas.wipe(), "Empty the paper (Undo brings it back)"]]:
		var b := _button(e[0], e[1], 15, Vector2(90, 30))
		b.tooltip_text = e[2]
		edits.add_child(b)
	return v.get_meta("outer")


func _build_side() -> Control:
	var v := _panel(380)
	var stage := PanelContainer.new()
	stage.add_theme_stylebox_override("panel", TitleScreen._style(Color("86a862"), TitleScreen.GILT.darkened(0.3), 1, 8))
	v.add_child(stage)
	_preview = TextureRect.new()
	_preview.custom_minimum_size = Vector2(0, 220)
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	stage.add_child(_preview)
	v.add_child(_label("Which troops look like this?", 18))
	_group = OptionButton.new()
	_group.focus_mode = Control.FOCUS_NONE
	_group.item_selected.connect(func(_i): _refresh_troops())
	v.add_child(_group)
	var both := HBoxContainer.new()
	v.add_child(both)
	for on in [true, false]:
		var b := _button("Use for all" if on else "Use for none", func(): _wear(_groups[_group.selected]["units"], on), 14, Vector2(0, 32))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		both.add_child(b)
	_troops = HFlowContainer.new()
	v.add_child(_troops)
	_worn_label = _label("", 14)
	_worn_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_worn_label)
	return v.get_meta("outer")


func _build_strip() -> Control:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 96
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_strip = HBoxContainer.new()
	scroll.add_child(_strip)
	return scroll


## A framed, scrolling column. Add to the column; put its "outer" meta in
## the layout.
func _panel(width: int) -> VBoxContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size.x = width
	p.add_theme_stylebox_override("panel", TitleScreen._style(TitleScreen.INSET, TitleScreen.GILT, 2, 10))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(scroll)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4)
	scroll.add_child(v)
	v.set_meta("outer", p)
	return v


func _button(text: String, on_press: Callable, font: int, min_size: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# Keys belong to the tools here, not to the last button clicked.
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font)
	b.pressed.connect(on_press)
	return b


func _label(text: String, font: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font)
	l.add_theme_color_override("font_color", TitleScreen.CREAM)
	return l


# --- tools ------------------------------------------------------------------------

func _pick_tool(id: String) -> void:
	canvas.tool = id
	canvas.show_tool()
	for t in _tool_buttons:
		_mark(_tool_buttons[t], Color("4a3524"), t == id)
	_pick_part(canvas.part)


func _pick_part(p: int) -> void:
	canvas.part = p
	for i in _part_buttons.size():
		_mark(_part_buttons[i], (DrawCanvas.PART_COLORS[i] as Color).darkened(0.45), i == p)


func _mark(b: Button, base: Color, on: bool) -> void:
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, TitleScreen._style(base.lightened(0.18) if on or st == "hover" else base,
			Color.WHITE if on else TitleScreen.GILT.darkened(0.35), 3 if on else 1))


func _pick_color(c: Color) -> void:
	canvas.color = c
	_color_pick.color = c
	if canvas.tool != "fill":
		_pick_tool("brush")


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.pressed:
		return
	var key: int = event.keycode
	if event.is_command_or_control_pressed():
		if key == KEY_Z and not event.shift_pressed:
			canvas.undo()
		elif key == KEY_Y or key == KEY_Z:
			canvas.redo()
		else:
			return
	elif key == KEY_ESCAPE:
		_close()
	elif key >= KEY_1 and key < KEY_1 + _part_buttons.size():
		_pick_part(key - KEY_1)
	else:
		var hit := TOOLS.filter(func(t): return OS.find_keycode_from_string(t[2]) == key)
		if hit.is_empty():
			return
		_pick_tool(hit[0][0])
	get_viewport().set_input_as_handled()


# --- drawings ----------------------------------------------------------------------

func _add(drawing: RefCounted) -> void:
	_select(library.add(drawing))


func _select(it: Dictionary) -> void:
	_drop_blank(it)
	_item = it
	_name_edit.text = it["drawing"].name
	_delete.text = "Delete"
	canvas.open(it["drawing"])
	_baked = {}
	_preview.texture = null
	_bake()
	_refresh_strip()
	_refresh_troops()


## A sheet left empty and unused is not kept.
func _drop_blank(next: Dictionary) -> void:
	if not _item.is_empty() and _item != next and _item["drawing"].is_empty() and _item["troops"].is_empty():
		library.remove(_item)


func _save() -> void:
	if not library.save(_item):
		_worn_label.text = "This drawing could not be saved. Is the disk full?"


func _on_edited() -> void:
	_delete.text = "Delete"
	_save()
	_bake()
	_refresh_strip()


func _on_delete() -> void:
	if _delete.text == "Delete":
		_delete.text = "Really delete?"
		return
	var worn: bool = not _item["troops"].is_empty()
	library.remove(_item)
	_item = {}
	if library.items.is_empty():
		_add(Drawing.new())
	else:
		_select(library.items[-1])
	if worn:
		wardrobe_changed.emit()


func _close() -> void:
	_drop_blank({})
	_item = {}
	visible = false
	wardrobe_changed.emit()
	closed.emit()


func _refresh_strip() -> void:
	for c in _strip.get_children():
		_strip.remove_child(c)
		c.queue_free()
	_strip.add_child(_button("New\ndrawing", func(): _add(Drawing.new()), 16, Vector2(96, 88)))
	_strip.add_child(_button("Example\nknight", func(): _add(Drawing.example()), 16, Vector2(96, 88)))
	for i in range(library.items.size() - 1, -1, -1):
		var it: Dictionary = library.items[i]
		var b := _button("", func(): _select(it), 10, Vector2(88, 88))
		_mark(b, DrawCanvas.PAPER.darkened(0.12), it["id"] == _item["id"])
		b.tooltip_text = it["drawing"].name if it["drawing"].name != "" else "No name yet"
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var used: Rect2i = it["drawing"].art.get_used_rect()
		if used.has_area():
			b.icon = ImageTexture.create_from_image(it["drawing"].art.get_region(used))
		_strip.add_child(b)


# --- troops --------------------------------------------------------------------------

## Families in the loadout first, then the others I own, then heroes and
## paid reinforcements.
func _list_groups() -> void:
	_groups = []
	var fams: Array = profile.loadout.duplicate()
	for f in profile.owned():
		if not fams.has(f):
			fams.append(f)
	for f in fams:
		var units: Array = []
		for bid in catalog.buildings:
			if catalog.buildings[bid]["families"].has(f):
				for u in catalog.buildings[bid]["tier_of"]:
					if not units.has(u):
						units.append(u)
		_groups.append({"name": presentation.family_name(f), "color": presentation.family_color(f), "units": units})
	for kind in [["hero", "Heroes"], ["direct", "Paid reinforcements"]]:
		_groups.append({"name": kind[1], "color": Color.GRAY,
			"units": catalog.units.keys().filter(func(u): return str(catalog.units[u].get("kind", "")) == kind[0])})
	_group.clear()
	for g in _groups:
		_group.add_item(g["name"])
	_group.select(0)


func _refresh_troops() -> void:
	for c in _troops.get_children():
		_troops.remove_child(c)
		c.queue_free()
	var g: Dictionary = _groups[_group.selected]
	for uid in g["units"]:
		var on: bool = _item["troops"].has(uid)
		var b := _button("", func(): _wear([uid], not _item["troops"].has(uid)), 10, Vector2(68, 68))
		_mark(b, (g["color"] as Color).darkened(0.55), on)
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.icon = sprites.unit_icon(uid, g["color"])
		b.tooltip_text = presentation.unit_name(uid)
		_troops.add_child(b)
	var n: int = _item["troops"].size()
	_worn_label.text = "Click a troop to give it this look. Its stats stay the same." if n == 0 \
		else "%d %s this look. Other players see it too." % [n, "troop has" if n == 1 else "troops have"]


func _wear(units: Array, on: bool) -> void:
	library.wear(_item, units, on)
	wardrobe_changed.emit()
	_refresh_troops()


# --- preview --------------------------------------------------------------------------

func _bake() -> void:
	if _bake_task >= 0:
		_bake_again = true
		return
	var d: RefCounted = _item["drawing"].copy()
	_bake_task = WorkerThreadPool.add_task(func(): _baked = Puppet.bake(d))


func _process(delta: float) -> void:
	if _bake_task >= 0 and WorkerThreadPool.is_task_completed(_bake_task):
		WorkerThreadPool.wait_for_task_completion(_bake_task)
		_bake_task = -1
		if _bake_again and not _item.is_empty():
			_bake()
		else:
			_show_baked()
		_bake_again = false
	if not visible or _preview.texture == null:
		return
	_clock += delta
	var attacks := PREVIEW_ATTACKS * GameView.SWING_S * 1.8
	var t := fmod(_clock, PREVIEW_WALK_S + attacks)
	var f: int = [0, 1, 2, 1][int(t / GameView.WALK_FRAME_S) % 4]
	if t > PREVIEW_WALK_S:
		# Swing, then a short rest on the standing frame.
		var k := fmod((t - PREVIEW_WALK_S) / GameView.SWING_S, 1.8)
		f = 3 + int(k * 3.0) if k < 1.0 else 1
	var cell := _frame.atlas.get_size() / Vector2(Puppet.COLS, Puppet.ROWS)
	_frame.region = Rect2(Vector2(f % Puppet.COLS, f / Puppet.COLS) * cell, cell)


func _show_baked() -> void:
	if _baked.is_empty():
		_preview.texture = null
		return
	_frame.atlas = ImageTexture.create_from_image(_baked["sheet"])
	_preview.texture = _frame


func _exit_tree() -> void:
	if _bake_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_bake_task)
		_bake_task = -1
