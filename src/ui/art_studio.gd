## The art studio (Mike, Dec 22): players draw their own creatures, tag the
## hands, body and legs, watch them walk and attack, and give them a place
## in their own family (tank, support, DPS, siege) to bring to battle, and
## hand out each role's stat points.
## Drawings never join other families, and rules never see a drawing.
extends Control

const Drawing := preload("res://src/art/drawing.gd")
const Puppet := preload("res://src/art/puppet.gd")
const DrawCanvas := preload("res://src/ui/draw_canvas.gd")
const TitleScreen := preload("res://src/ui/title_screen.gd")
const GameView := preload("res://src/ui/game_view.gd")

signal closed
## The family's creatures or its name changed.
signal family_changed
signal loadout_changed(families: Array)
signal points_changed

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
var _family_edit: LineEdit
## The four role buttons, and the picked role's creatures and stat points.
var _tabs: HBoxContainer
var _role := 0
var _roles: VBoxContainer
var _note: Label
var _bring: Button
## The player-made family and its lines (catalog.drawn_lines()).
var _family := ""
var _lines: Array = []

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
	_family = str(catalog.progression["player_made"][0])
	_lines = catalog.drawn_lines()
	library.points = catalog.clean_points(library.points)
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
	_family_edit.text = library.family_name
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
	_preview.custom_minimum_size = Vector2(0, 170)
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	stage.add_child(_preview)
	_family_edit = LineEdit.new()
	_family_edit.placeholder_text = "Name your family"
	_family_edit.max_length = Drawing.NAME_MAX
	_family_edit.text_changed.connect(func(t):
		library.family_name = t
		_check(library.save_family()))
	_family_edit.text_submitted.connect(func(_t): _family_edit.release_focus())
	v.add_child(_family_edit)
	_tabs = HBoxContainer.new()
	v.add_child(_tabs)
	_roles = VBoxContainer.new()
	_roles.add_theme_constant_override("separation", 3)
	v.add_child(_roles)
	_note = _label("", 14)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_note)
	_bring = _button("", _on_bring, 16, Vector2(0, 40))
	v.add_child(_bring)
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
	refresh_family()


## A sheet left empty and unused is not kept.
func _drop_blank(next: Dictionary) -> void:
	if not _item.is_empty() and _item != next and _item["drawing"].is_empty() and not library.in_family(_item):
		library.remove(_item)


func _save() -> void:
	_check(library.save(_item))


func _check(saved: bool) -> void:
	if not saved:
		_note.text = "That could not be saved. Is the disk full?"


func _on_edited() -> void:
	_delete.text = "Delete"
	_save()
	_bake()
	_refresh_strip()


func _on_delete() -> void:
	if _delete.text == "Delete":
		_delete.text = "Really delete?"
		return
	var used: bool = library.in_family(_item)
	library.remove(_item)
	_item = {}
	if library.items.is_empty():
		_add(Drawing.new())
	else:
		_select(library.items[-1])
	if used:
		family_changed.emit()


func _close() -> void:
	_drop_blank({})
	_item = {}
	visible = false
	family_changed.emit()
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


# --- my family ---------------------------------------------------------------------

## The picked role: the creatures its painting grows into (an empty box
## borrows its neighbor's drawing) and the stat points they all share.
func refresh_family() -> void:
	for box in [_tabs, _roles]:
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free()
	var col: Color = presentation.family_color(_family)
	for i in _lines.size():
		var b := _button(str(presentation.building(_lines[i]["building"]).get("job", "")), func(): _pick_role(i), 14, Vector2(86, 58))
		b.icon = sprites.unit_icon(_lines[i]["units"][0], col)
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		_mark(b, col.darkened(0.55), i == _role)
		_tabs.add_child(b)
	var bid: String = _lines[_role]["building"]
	var line: Array = _lines[_role]["units"]
	var look: Dictionary = presentation.building(bid)
	_roles.add_child(_label("%s: %s" % [look.get("job", ""), look.get("hint", "")], 14))
	var row := HBoxContainer.new()
	_roles.add_child(row)
	for uid in line:
		row.add_child(_slot_button(line, uid, col))
	_add_points(bid, line)
	_note.text = "Click a box to put this drawing there. Click again to take it out."
	var at: int = profile.loadout.find(_family)
	_bring.disabled = at >= 0
	_bring.text = "In your loadout (slot %d)" % (at + 1) if at >= 0 \
		else "Bring to battle instead of %s" % presentation.family_name(profile.loadout[-1])


func _pick_role(i: int) -> void:
	_role = i
	refresh_family()


# --- stat points -----------------------------------------------------------------

func _spread(bid: String) -> Dictionary:
	return (library.points.get(bid, catalog.base_points(bid)) as Dictionary).duplicate()


func _points_left(bid: String) -> int:
	var spent := 0
	for n in _spread(bid).values():
		spent += int(n)
	return int(catalog.points["lines"][bid]["total"]) - spent


func _add_points(bid: String, units: Array) -> void:
	var head := HBoxContainer.new()
	_roles.add_child(head)
	var left := _points_left(bid)
	var l := _label("Stat points: %s" % ("all spent" if left == 0 else "%d left to spend" % left), 16)
	l.add_theme_color_override("font_color", TitleScreen.CREAM if left == 0 else Color("7fe08a"))
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(l)
	var again := _button("Even out", func(): _set_spread(bid, catalog.base_points(bid)), 13, Vector2(84, 28))
	again.disabled = _spread(bid) == catalog.base_points(bid)
	head.add_child(again)
	var spread := _spread(bid)
	var rules: Dictionary = catalog.pointed(bid, units[0], spread)
	var top: Dictionary = catalog.pointed(bid, units[-1], spread)
	for stat in spread:
		var row := HBoxContainer.new()
		_roles.add_child(row)
		var name_l := _label(_stat_name(stat), 14)
		name_l.custom_minimum_size.x = 104
		row.add_child(name_l)
		var less := _button("-", func(): _step(bid, stat, -1), 16, Vector2(30, 28))
		less.disabled = int(spread[stat]) <= 0
		row.add_child(less)
		var pips := HBoxContainer.new()
		pips.add_theme_constant_override("separation", 3)
		row.add_child(pips)
		for i in int(catalog.points["max"]):
			var pip := ColorRect.new()
			pip.custom_minimum_size = Vector2(18, 14)
			pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			pip.color = presentation.family_color(_family) if i < int(spread[stat]) else Color("3a3128")
			pips.add_child(pip)
		var more := _button("+", func(): _step(bid, stat, 1), 16, Vector2(30, 28))
		more.disabled = left <= 0 or int(spread[stat]) >= int(catalog.points["max"])
		row.add_child(more)
		row.add_child(_label(_stat_text(stat, rules, top), 14))


func _stat_name(stat: String) -> String:
	return stat[0].to_upper() + stat.substr(1).replace("_", " ")


## What the first creature of the role has with these points.
func _stat_text(stat: String, u: Dictionary, top: Dictionary) -> String:
	var tile := float(catalog.units_per_tile)
	var tps := float(catalog.tps)
	match stat:
		"health":
			return "%d" % int(u["hp"])
		"damage":
			return "%d a hit" % int(u["hit"])
		"attack_speed":
			return "every %ss" % str(snappedf(float(u["gap_ticks"]) / tps, 0.01))
		"armor":
			# The first creatures' small numbers round together: show the last too.
			return "blocks %d-%d" % [int(u["padding"]), int(top["padding"])]
		"range":
			return "%s tiles" % str(snappedf(float(u["reach_units"]) / tile, 0.1))
	var heal := 0
	for aid in u["abilities"]:
		if str(catalog.abilities[aid].get("stat", "")) == "mend":
			heal = int(catalog.abilities[aid]["amount"]) * int(u.get("mend_pct", 100)) / 100
	return "%d per second" % heal


func _step(bid: String, stat: String, by: int) -> void:
	var spread := _spread(bid)
	spread[stat] = int(spread[stat]) + by
	_set_spread(bid, spread)


func _set_spread(bid: String, spread: Dictionary) -> void:
	library.points[bid] = spread
	library.points = catalog.clean_points(library.points)
	refresh_family()
	_check(library.save_family())
	points_changed.emit()


func _slot_button(line: Array, uid: String, col: Color) -> Button:
	var mine: bool = library.slots.get(uid, "") == _item["id"]
	var b := _button("", func(): _put(uid), 11, Vector2(62, 62))
	_mark(b, col.darkened(0.55), mine)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.icon = sprites.unit_icon(uid, col)
	if not library.slots.has(uid):
		for st in ["icon_normal_color", "icon_hover_color", "icon_pressed_color"]:
			b.add_theme_color_override(st, Color(1, 1, 1, 0.35))
	var tier := int(catalog.units[uid].get("tier", 0))
	b.tooltip_text = "%s\n%s" % [presentation.unit_name(uid),
		"From tier %d" % tier if tier > 0 else "The giant your %s can be paid to paint" % presentation.worker_name("lead")]
	if not library.slots.has(uid) and library.shown_slot(line, uid) != "":
		b.tooltip_text += " (borrows a neighbor's drawing)"
	return b


func _put(uid: String) -> void:
	library.put(uid, {} if library.slots.get(uid, "") == _item["id"] else _item)
	family_changed.emit()
	refresh_family()


func _on_bring() -> void:
	if profile.set_slot(profile.loadout.size() - 1, _family):
		loadout_changed.emit(profile.loadout)
	refresh_family()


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
