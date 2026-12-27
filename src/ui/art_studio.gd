## The art studio (Mike, Dec 22): players draw their own creatures, tag the
## hands, body and legs, watch them walk and attack, and give them a place
## in their own family (tank, support, DPS, siege and two heroes) to bring to
## battle, hand out each role's stat points and pick its ability. A hero has
## one drawing, no tiers. A player can have several families (Mike, Dec 26):
## the panel on the right is about one, `_family`, picked at its top.
## A projectile the player draws is a drawing of its own, in its own tab.
## Drawings never join other families, and rules never see a drawing.
## The last place is the player's own Artist (Mike, Dec 23): one drawing that
## paints and bows instead of fighting, worn as the skin "mine".
extends Control

const Words := preload("res://src/text/words.gd")
const AbilityText := preload("res://src/ui/ability_text.gd")
const Drawing := preload("res://src/art/drawing.gd")
const Puppet := preload("res://src/art/puppet.gd")
const Shapes := preload("res://src/art/shapes.gd")
const Projectiles := preload("res://src/art/projectiles.gd")
const DrawCanvas := preload("res://src/ui/draw_canvas.gd")
const TitleScreen := preload("res://src/ui/title_screen.gd")
const Sprites := preload("res://src/ui/sprites.gd")
const GameView := preload("res://src/ui/game_view.gd")
const ChoiceRow := preload("res://src/ui/choice_row.gd")
const ShotMenu := preload("res://src/ui/shot_menu.gd")
const AbilityMenu := preload("res://src/ui/ability_menu.gd")
const UserSettings := preload("res://src/ui/user_settings.gd")

signal closed
## The families changed: their creatures, their names or which there are.
signal family_changed
signal points_changed
## A drawing became the player's Artist.
signal artist_drawn

const TOOLS := [
	["brush", "Pen", "P", "Draw freehand. New paint counts as the part picked below."],
	["line", "Line", "L", "Drag from one end to the other. Hold Shift for a tidy angle."],
	["shape", "Shape", "S", "Pick a shape, then click the paper to put it there. The brush size sets how big it is."],
	["fill", "Fill", "F", "Pour color into an area. Inside an outline it joins that part."],
	["eraser", "Eraser", "E", "Rub out paint."],
	["pick", "Pick color", "I", "Click the drawing to use a color that is already in it."],
	["tag", "Tag brush", "T", "Paint over the drawing to say which part it is. The picture stays as it is."],
	["tag_fill", "Tag color", "G", "Click a patch of one color to tag all of it."],
]
## Tools that use the picked color.
const PAINT_TOOLS := ["brush", "line", "shape", "fill"]
const SHAPE_TURN := PI / 12.0
const SWATCHES := ["2b2320", "7d7a78", "c9d3dc", "ffffff", "d6473f", "f0803c", "f7c948", "8fce4a",
	"2f9e52", "4fc3d9", "3f7fd6", "3a3f9e", "8a56c9", "f28cc0", "f5cfa3", "7a4a2a"]
## Backgrounds to draw on: paper, gray, night and the battlefield's grass.
const PAPERS := ["f6efe0", "8d8d95", "2f3040", "86a862"]
const SIZES := [1.5, 3.0, 5.0, 8.0, 12.0, 18.0, 28.0]
const THUMB := 60
const FAMILY_COLUMNS := 3
const FAMILY_ROW := 38
const HINT := "Draw it facing right. Tag the hands and legs, and it walks and fights."
## The moves of drawing.gd as the player sees them: name and hint.
const WALK_NAMES := {
	"step": ["Step", "Legs take full steps (hops without legs)"],
	"shuffle": ["Shuffle", "Small steps, keeps its shape"],
	"waddle": ["Waddle", "Rocks from side to side in one piece"],
	"hop": ["Hop", "Hops along in one piece"],
	"glide": ["Glide", "Floats along in one piece"],
}
const ATTACK_NAMES := {
	"swing": ["Swing", "Hands wind up and strike (lunges without hands)"],
	"shoot": ["Shoot", "Hands point forward and kick back (lunges without hands)"],
	"lunge": ["Lunge", "Throws its whole body forward"],
	"slam": ["Slam", "Jumps up and crashes down"],
}
const SHOT_HINT := "Draw it flying right. Its size on the paper is its size in battle."
## The Artist's place, shaped like the lines of catalog.drawn_lines().
const ARTIST_LINE := {"building": "", "units": [Sprites.ARTIST], "artist": true}
const PREVIEW_WALK_S := 2.6
const PREVIEW_ATTACKS := 3
const PREVIEW_PAINT_S := 2.0
## How long a projectile is on its way in the preview.
const FLIGHT_S := 0.4

var catalog: RefCounted
var presentation: RefCounted
var library: RefCounted
var sprites: RefCounted

var canvas: Control
var _item: Dictionary = {}
var _tools: Control
var _tool_buttons: Dictionary = {}
var _part_buttons: Array = []
var _paper_pick: ColorPickerButton
## The last paint tool used: picking a color goes back to it.
var _paint_tool := "brush"
var _symmetry: Button
## The menu beside the Shape button.
var _shape_menu: PanelContainer
var _shape_buttons: Dictionary = {}
var _solid: Button
var _hollow: Button
var _size_slider: HSlider
## The colors of the left and the right mouse button.
var _color_picks: Array[ColorPickerButton] = []
var _name_edit: LineEdit
var _save_name: Button
var _save_family: Button
## Names typed but not saved yet: unit id or family id -> text.
var _drafts: Dictionary = {}
## Like library.points, with the changes that are not saved yet.
var _points: Dictionary = {}
var _walk_pick: ChoiceRow
var _attack_pick: ChoiceRow
var _shot_pick: Button             # opens _shot_menu
var _shot_menu: PopupPanel
var _shot_items: Array = []        # what _shot_menu offers, see _fill_shots
## The open drawings, creatures and projectiles, one tab each above the paper:
## {"it", "work", "start", "steps"}. Players draw on "work", a copy; the
## library, and so the family, only gets it when they save (Mike, Dec 23).
## "start" is what a new drawing began as, null once it is saved.
var _open: Array = []
var _bar: TabBar
## Beside the tabs: with a projectile on the paper the way back to its
## creature, its name and its spin; with a creature the way to its projectile.
var _back: Button
var _shot_name: LineEdit
var _spin: Button
var _edit_shot: Button
## The projectile on the paper, or {} while that is a creature. `_item` is
## always a creature: the one the panel on the right is about.
var _shot: Dictionary = {}
var _recent: MenuButton
var _family_edit: LineEdit
## One button for each of my families, and the buttons beside their caption.
var _family_grid: GridContainer
var _family_scroll: ScrollContainer
var _new_family: Button
var _delete_family: Button
## A family just made: its page opens with an empty sheet.
var _fresh := ""
var _hint: Label
## The role and hero buttons, and the picked role's tiers and stat points.
var _tabs: HBoxContainer
var _role := 0
## The picked tier: an index into the role's creatures.
var _tier := 0
var _roles: VBoxContainer
var _save_slot: Button
var _save_to: MenuButton
var _empty_role: Button
## Tells whether the player has unlocked a family (profile.gd owns).
var owns := func(_family_id: String) -> bool: return true
var _spell_menu: PopupPanel
var _confirm: ConfirmationDialog
var _refuse: Button
var _on_confirmed: Callable
var _on_refused: Callable
var _files: FileDialog
## [button, unit id, color] for every button that shows a creature of the family.
var _icons: Array = []
## The picked family and its lines (catalog.drawn_lines()), then the lines of
## all my families. Every family has the same roles in the same order.
var _family := ""
var _lines: Array = []
var _lines_of: Dictionary = {}

# The preview is baked on a worker thread after each change.
var _preview: TextureRect
## Draws the projectile over the preview.
var _flight: Control
var _flight_t := -1.0
var _shot_look: Dictionary = {}
var _frame := AtlasTexture.new()
var _clock := 0.0
var _bake_task := -1
var _bake_again := false
## Whether the last bake was with the Artist's moves.
var _bake_artist := false
var _baked: Dictionary = {}


func setup(p_catalog: RefCounted, p_presentation: RefCounted, p_library: RefCounted, p_sprites: RefCounted) -> void:
	catalog = p_catalog
	presentation = p_presentation
	library = p_library
	sprites = p_sprites
	_read_families()
	_set_family(_lines_of.keys()[0])
	library.points = catalog.clean_points(library.points)
	_points = library.points.duplicate(true)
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
	col.add_child(_build_files())
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 14)
	col.add_child(split)
	_tools = _build_tools()
	split.add_child(_tools)
	canvas = DrawCanvas.new()
	canvas.paper = UserSettings.value("studio/paper")
	canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	canvas.edited.connect(_on_edited)
	canvas.size_wheel.connect(func(step): _size_slider.value += step)
	canvas.color_picked.connect(_pick_color)
	canvas.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			_shape_menu.hide())
	var middle := VBoxContainer.new()
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var above := HBoxContainer.new()
	above.add_theme_constant_override("separation", 12)
	above.add_child(_build_bar())
	_build_shot_bar(above)
	middle.add_child(above)
	canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.add_child(canvas)
	split.add_child(middle)
	split.add_child(_build_side())
	_confirm = ConfirmationDialog.new()
	_confirm.dialog_autowrap = true
	_confirm.min_size = Vector2i(460, 0)
	_confirm.add_theme_stylebox_override("panel", TitleScreen._style(TitleScreen.INSET, TitleScreen.GILT, 2, 14))
	_confirm.confirmed.connect(func(): _on_confirmed.call())
	_refuse = _confirm.add_button("", true, "no")
	_confirm.custom_action.connect(func(_id):
		_confirm.hide()
		_on_refused.call())
	add_child(_confirm)
	_spell_menu = AbilityMenu.new()
	add_child(_spell_menu)
	_shot_menu = ShotMenu.new()
	add_child(_shot_menu)
	_build_files_dialog()
	_build_shape_menu()
	visibility_changed.connect(_guard_quit)


## Closing the game asks about unsaved work first, like Paint.
func _guard_quit() -> void:
	if is_inside_tree():
		get_tree().auto_accept_quit = not is_visible_in_tree()
		get_tree().quit_on_go_back = not is_visible_in_tree()


func _notification(what: int) -> void:
	if canvas == null or not is_visible_in_tree():
		return
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_ask_to_save(func(): get_tree().quit())
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_close()


## Show the studio as it was left, else with the newest drawing, or the example
## on a first visit. `role` opens one of the family's lines (automated runs).
func open(role := -1) -> void:
	visible = true
	_show_names()
	library.scan()
	_open = _open.filter(func(t): return library.items.has(t["it"]))
	if not _open.is_empty():
		_select(_open[clampi(_bar.current_tab, 0, _open.size() - 1)]["it"])
	elif library.creatures().is_empty():
		_add(Drawing.example())
	else:
		_select(library.creatures()[-1])
	if role >= 0:
		_go_to(mini(role, _lines.size() - 1), 0)
	_pick_tool("brush")


# --- layout -----------------------------------------------------------------------

func _build_head() -> Control:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	head.add_child(_button(Words.t("Back"), _close, 18, Vector2(100, 46)))
	head.add_child(_label(Words.t("Art studio"), 32))
	_hint = _label(Words.t(HINT), 16)
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint.clip_text = true
	head.add_child(_hint)
	return head


func _build_tools() -> Control:
	var v := _panel(236)
	v.add_child(_label(Words.t("Tool"), 16))
	var tools := GridContainer.new()
	tools.columns = 2
	v.add_child(tools)
	for t in TOOLS:
		var id: String = t[0]
		var b := _button("%s [%s]" % [Words.t(t[1]), t[2]], func(): _press_tool(id), 14, Vector2(0, 34))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.tooltip_text = Words.t(t[3])
		_tool_buttons[id] = b
		tools.add_child(b)
	_symmetry = _button("", _flip_symmetry, 14, Vector2(0, 31))
	_symmetry.tooltip_text = Words.t("Pen, line, shape, eraser and tag brush also work on the other half of the paper.")
	v.add_child(_symmetry)
	_show_symmetry()
	v.add_child(_label(Words.t("Part"), 16))
	var parts := HBoxContainer.new()
	v.add_child(parts)
	for p in Drawing.PART_NAMES.size():
		var b := _button("%s [%d]" % [Words.t(Drawing.PART_NAMES[p]), p + 1], func(): _pick_part(p), 13, Vector2(0, 34))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_part_buttons.append(b)
		parts.add_child(b)
	v.add_child(_label(Words.t("Brush size"), 16))
	_size_slider = HSlider.new()
	_size_slider.max_value = SIZES.size() - 1
	_size_slider.value = 2
	_size_slider.focus_mode = Control.FOCUS_NONE
	_size_slider.value_changed.connect(func(i): canvas.radius = SIZES[int(i)])
	v.add_child(_size_slider)
	v.add_child(_label(Words.t("Color (left or right click)"), 14))
	var grid := GridContainer.new()
	grid.columns = 4
	v.add_child(grid)
	for hex in SWATCHES:
		var c := Color(hex)
		var b := _button("", func(): _pick_color(c), 10, Vector2(48, 26))
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, TitleScreen._style(c, Color.WHITE if st == "hover" else Color("17140f"), 2))
		b.gui_input.connect(func(e):
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
				_pick_color(c, true))
		grid.add_child(b)
	var pair := HBoxContainer.new()
	v.add_child(pair)
	for second in [false, true]:
		var side := "right" if second else "left"
		var box := VBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_theme_constant_override("separation", 0)
		pair.add_child(box)
		var pick := ColorPickerButton.new()
		pick.custom_minimum_size.y = 28
		pick.edit_alpha = false
		pick.focus_mode = Control.FOCUS_NONE
		pick.tooltip_text = Words.t("The color of the left mouse button. Click for any other color." if side == "left" else "The color of the right mouse button. Click for any other color.")
		pick.color = Color(SWATCHES[3 if second else 0])
		pick.color_changed.connect(func(c): _pick_color(c, second))
		_color_picks.append(pick)
		box.add_child(pick)
		var l := _label(Words.t(side.capitalize()), 13)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(l)
		if not second:
			var swap := _button(Words.t("Swap [X]"), _swap_colors, 13, Vector2(0, 30))
			swap.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			pair.add_child(swap)
	v.add_child(_label(Words.t("Background"), 14))
	var papers := HBoxContainer.new()
	v.add_child(papers)
	for hex in PAPERS:
		var c := Color(hex)
		var b := _button("", func(): _pick_paper(c), 10, Vector2(36, 26))
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, TitleScreen._style(c, Color.WHITE if st == "hover" else Color("17140f"), 2))
		papers.add_child(b)
	_paper_pick = ColorPickerButton.new()
	_paper_pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_paper_pick.edit_alpha = false
	_paper_pick.focus_mode = Control.FOCUS_NONE
	_paper_pick.tooltip_text = Words.t("The background in use. Click for any other color.")
	_paper_pick.color = UserSettings.value("studio/paper")
	_paper_pick.color_changed.connect(func(c): canvas.paper = c)
	_paper_pick.popup_closed.connect(func(): _pick_paper(_paper_pick.color))
	papers.add_child(_paper_pick)
	var see_through := _label(Words.t("Only a drawing aid. It is always transparent in battle."), 12)
	see_through.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(see_through)
	var edits := HBoxContainer.new()
	v.add_child(edits)
	for e in [[Words.t("Undo"), func(): canvas.undo(), "Ctrl+Z"], [Words.t("Redo"), func(): canvas.redo(), "Ctrl+Y"],
			[Words.t("Flip"), func(): canvas.mirror(), Words.t("Mirror the drawing left to right")], [Words.t("Clear"), func(): canvas.wipe(), Words.t("Empty the paper (Undo brings it back)")]]:
		var b := _button(e[0], e[1], 13, Vector2(0, 30))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.tooltip_text = e[2]
		edits.add_child(b)
	return v.get_meta("outer")


func _build_side() -> Control:
	var v := _panel(440)
	_build_family_picker(v)
	_family_edit = _name_row(v, Words.t("Family name"), Words.t("Name your family"), func(t): _type_name(_family, t), _on_save_family)
	_save_family = _family_edit.get_parent().get_child(-1)
	var stage := PanelContainer.new()
	stage.add_theme_stylebox_override("panel", TitleScreen._style(Color("86a862"), TitleScreen.GILT.darkened(0.3), 1, 8))
	v.add_child(stage)
	_preview = TextureRect.new()
	_preview.custom_minimum_size = Vector2(0, 132)
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	stage.add_child(_preview)
	_flight = Control.new()
	_flight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flight.clip_contents = true
	_flight.draw.connect(_draw_flight)
	stage.add_child(_flight)
	_walk_pick = _move_picker(v, Words.t("Walk"), WALK_NAMES, Drawing.WALKS, 0.0, func(id): _editing().walk = id)
	_attack_pick = _move_picker(v, Words.t("Attack"), ATTACK_NAMES, Drawing.ATTACKS, PREVIEW_WALK_S, func(id): _editing().attack = id)
	_shot_pick = _button("", _open_shots, 14, Vector2(300, 32))
	_shot_pick.clip_text = true
	_shot_pick.expand_icon = true
	_shot_pick.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_captioned(v, Words.t("Projectile"), _shot_pick)
	_name_edit = _name_row(v, Words.t("Unit name"), Words.t("Name this unit"), func(t): _type_name(_unit(), t), _on_save_name)
	_save_name = _name_edit.get_parent().get_child(-1)
	_tabs = HBoxContainer.new()
	v.add_child(_tabs)
	_roles = VBoxContainer.new()
	_roles.add_theme_constant_override("separation", 3)
	v.add_child(_roles)
	# The save buttons stay in sight below the part that scrolls.
	var outer: Control = v.get_meta("outer")
	var scroll := outer.get_child(0)
	outer.remove_child(scroll)
	var parts := VBoxContainer.new()
	outer.add_child(parts)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parts.add_child(scroll)
	var saves := HBoxContainer.new()
	parts.add_child(saves)
	_save_slot = _button("", _on_save_slot, 18, Vector2(0, 44))
	_save_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	saves.add_child(_save_slot)
	_save_to = MenuButton.new()
	_save_to.text = Words.t("Save to  ▾")
	_save_to.tooltip_text = Words.t("Put the open drawing in any other place of your family.")
	_save_to.flat = false
	_save_to.focus_mode = Control.FOCUS_NONE
	_save_to.custom_minimum_size = Vector2(104, 44)
	var menu := _save_to.get_popup()
	menu.add_theme_stylebox_override("panel", TitleScreen._style(TitleScreen.INSET, TitleScreen.GILT, 2, 8))
	menu.max_size.y = 640
	menu.about_to_popup.connect(_fill_save_to)
	menu.id_pressed.connect(func(id): _put_into(id / 100, id % 100))
	saves.add_child(_save_to)
	_empty_role = _button("", _on_empty_role, 15, Vector2(0, 34))
	parts.add_child(_empty_role)
	return outer


## My families, one button each: up to two rows, the rest by scrolling.
func _build_family_picker(into: Control) -> void:
	var head := HBoxContainer.new()
	into.add_child(head)
	var l := _label(Words.t("My families"), 16)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(l)
	_new_family = _button(Words.t("+ New family"), _on_new_family, 14, Vector2(116, 30))
	_delete_family = _button(Words.t("Delete family"), _on_delete_family, 14, Vector2(110, 30))
	head.add_child(_new_family)
	head.add_child(_delete_family)
	_family_scroll = ScrollContainer.new()
	_family_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	into.add_child(_family_scroll)
	_family_grid = GridContainer.new()
	_family_grid.columns = FAMILY_COLUMNS
	_family_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_family_scroll.add_child(_family_grid)


## One tab for each open drawing.
func _build_bar() -> Control:
	_bar = TabBar.new()
	_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar.custom_minimum_size.y = 36
	_bar.focus_mode = Control.FOCUS_NONE
	_bar.tab_close_display_policy = TabBar.CLOSE_BUTTON_SHOW_ALWAYS
	_bar.max_tab_width = 200
	_bar.add_theme_font_size_override("font_size", 15)
	_bar.add_theme_constant_override("icon_max_width", 24)
	var dark := Color("4a3524")
	_bar.add_theme_stylebox_override("tab_selected", TitleScreen._style(dark.lightened(0.18), Color.WHITE, 2, 5))
	_bar.add_theme_stylebox_override("tab_unselected", TitleScreen._style(dark.darkened(0.3), TitleScreen.GILT.darkened(0.35), 1, 5))
	_bar.add_theme_stylebox_override("tab_hovered", TitleScreen._style(dark, TitleScreen.GILT, 1, 5))
	for st in ["font_selected_color", "font_unselected_color", "font_hovered_color"]:
		_bar.add_theme_color_override(st, TitleScreen.CREAM)
	# Deferred: both change the tabs while the bar is still at work.
	_bar.tab_clicked.connect(func(i):
		if i != _tab_of(_paper()):
			_select(_open[i]["it"]), CONNECT_DEFERRED)
	_bar.tab_close_pressed.connect(_close_tab, CONNECT_DEFERRED)
	return _bar


func _build_shot_bar(into: Control) -> void:
	_back = _button("", _back_to_creature, 15, Vector2(0, 34))
	_shot_name = LineEdit.new()
	_shot_name.max_length = Drawing.NAME_MAX
	_shot_name.placeholder_text = Words.t("Name it")
	_shot_name.tooltip_text = Words.t("What the Projectile menu calls it.")
	_shot_name.custom_minimum_size.x = 130
	_shot_name.text_changed.connect(func(t):
		_work(_shot).name = t
		_show_tabs()
		_show_save()
		_fill_shots())
	_shot_name.text_submitted.connect(func(_t): _shot_name.release_focus())
	_spin = _button("", func():
		_work(_shot).shot_spin = not _work(_shot).shot_spin
		_clock = PREVIEW_WALK_S
		_refresh_shot()
		_on_edited(), 15, Vector2(88, 34))
	_spin.tooltip_text = Words.t("Tumble through the air, or point where it flies.")
	_edit_shot = _button(Words.t("Edit projectile"), func(): _select(library.find(_work(_item).shot_id)), 15, Vector2(124, 34))
	for c in [_back, _shot_name, _spin, _edit_shot]:
		into.add_child(c)


func _captioned(into: Control, caption: String, what: Control) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 34
	into.add_child(row)
	var l := _label(caption, 16)
	l.custom_minimum_size.x = 104
	row.add_child(l)
	what.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(what)


## A caption with a button per move beside it. Picking one shows it at once:
## the preview jumps to `shows_at`.
func _move_picker(into: Control, caption: String, names: Dictionary, ids: Array, shows_at: float, on_pick: Callable) -> ChoiceRow:
	var pick := ChoiceRow.new()
	pick.focus = Control.FOCUS_NONE
	pick.setup(ids.map(func(id): return {"text": Words.t(names[id][0]), "tip": Words.t(names[id][1])}), TitleScreen.GILT, 14, Vector2(0, 30), Vector2(8, 2), 4)
	pick.picked.connect(func(i):
		pick.select(i)
		on_pick.call(ids[i])
		_clock = shows_at
		_on_edited())
	_captioned(into, caption, pick)
	return pick


## A caption with a text field and its "Save name" button. Enter saves too.
func _name_row(into: Control, caption: String, hint: String, on_change: Callable, on_save: Callable) -> LineEdit:
	var row := HBoxContainer.new()
	into.add_child(row)
	var l := _label(caption, 16)
	l.custom_minimum_size.x = 104
	row.add_child(l)
	var edit := LineEdit.new()
	edit.placeholder_text = hint
	edit.max_length = Drawing.NAME_MAX
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.text_changed.connect(on_change)
	edit.text_submitted.connect(func(_t):
		edit.release_focus()
		on_save.call())
	row.add_child(edit)
	row.add_child(_button("", on_save, 14, Vector2(110, 28)))
	return edit


## New, load, save, the drawings so far, delete and the drawings folder.
func _build_files() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.add_child(_button(Words.t("New drawing"), _on_new, 16, Vector2(140, 38)))
	var load_b := _button(Words.t("Load drawing"), _on_load, 16, Vector2(140, 38))
	load_b.tooltip_text = Words.t("Ctrl+O. Opens a drawing or any PNG picture from this computer.")
	row.add_child(load_b)
	var save_b := _button(Words.t("Save"), _on_save, 16, Vector2(80, 38))
	save_b.tooltip_text = Words.t("Ctrl+S. Saves the open drawing. If your family uses it, the family gets the changes too.")
	row.add_child(save_b)
	var as_b := _button(Words.t("Save as"), _on_save_as, 16, Vector2(90, 38))
	as_b.tooltip_text = Words.t("Ctrl+Shift+S. Saves it as a new drawing, under a name and place you pick.")
	row.add_child(as_b)
	_recent = MenuButton.new()
	_recent.text = Words.t("Recent drawings  ▾")
	_recent.flat = false
	_recent.focus_mode = Control.FOCUS_NONE
	_recent.custom_minimum_size = Vector2(190, 38)
	_recent.add_theme_font_size_override("font_size", 16)
	var menu := _recent.get_popup()
	menu.add_theme_stylebox_override("panel", TitleScreen._style(TitleScreen.INSET, TitleScreen.GILT, 2, 8))
	menu.add_theme_font_size_override("font_size", 16)
	menu.max_size.y = 640
	menu.about_to_popup.connect(_fill_recent)
	menu.id_pressed.connect(_on_recent)
	row.add_child(_recent)
	row.add_child(_button(Words.t("Delete drawing"), _on_delete, 16, Vector2(150, 38)))
	if library.dir != "" and not OS.has_feature("mobile"):
		var folder := _button(Words.t("Open folder"), _on_open_folder, 16, Vector2(130, 38))
		folder.tooltip_text = Words.t("Your drawings are kept in\n%s", library.dir)
		row.add_child(folder)
	return row


## The system's own window for picking a file, where there is one.
func _build_files_dialog() -> void:
	_files = FileDialog.new()
	_files.access = FileDialog.ACCESS_FILESYSTEM
	_files.use_native_dialog = not OS.has_feature("mobile")
	_files.filters = PackedStringArray(["*.png;" + Words.t("Drawings")])
	_files.min_size = Vector2i(900, 600)
	_files.file_selected.connect(_on_file)
	add_child(_files)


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
	v.add_theme_constant_override("separation", 2)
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


func _build_shape_menu() -> void:
	_shape_menu = PanelContainer.new()
	_shape_menu.add_theme_stylebox_override("panel", TitleScreen._style(TitleScreen.INSET, TitleScreen.GILT, 2, 10))
	_shape_menu.hide()
	add_child(_shape_menu)
	var v := VBoxContainer.new()
	_shape_menu.add_child(v)
	var grid := GridContainer.new()
	grid.columns = 4
	v.add_child(grid)
	for s in Shapes.LIST:
		var id: String = s[0]
		var b := _button("", func(): _pick_shape(id), 10, Vector2(58, 58))
		b.tooltip_text = Words.t(s[1])
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_shape_buttons[id] = b
		grid.add_child(b)
	var row := HBoxContainer.new()
	v.add_child(row)
	_solid = _button(Words.t("Solid"), func(): _set_hollow(false), 14, Vector2(0, 34))
	_hollow = _button(Words.t("Outline"), func(): _set_hollow(true), 14, Vector2(0, 34))
	var turn := _button(Words.t("Turn [R]"), _turn_shape, 14, Vector2(0, 34))
	turn.tooltip_text = Words.t("Turn the shape a little. Hold R to keep turning.")
	for b in [_solid, _hollow, turn]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	_mark(turn, Color("4a3524"), false)


# --- tools ------------------------------------------------------------------------

## A click on a tool or its key. The Shape tool opens and closes its menu.
func _press_tool(id: String) -> void:
	if not _shot.is_empty() and id.begins_with("tag"):
		return   # a projectile has no parts
	var menu: bool = id == "shape" and not _shape_menu.visible
	_pick_tool(id)
	if menu:
		_refresh_shapes()
		_shape_menu.show()
		# Beside the tools, over the edge of the paper.
		_shape_menu.global_position = Vector2(_tools.get_global_rect().end.x + 8, _tool_buttons["shape"].global_position.y)


func _pick_shape(id: String) -> void:
	canvas.shape = id
	_shape_menu.hide()
	canvas.show_tool()


func _set_hollow(on: bool) -> void:
	canvas.hollow = on
	canvas.show_tool()
	_refresh_shapes()


func _turn_shape() -> void:
	canvas.turn = fposmod(canvas.turn + SHAPE_TURN, TAU)
	canvas.show_tool()
	if _shape_menu.visible:
		_refresh_shapes()


## The menu shows each shape the way it will land.
func _refresh_shapes() -> void:
	var middle := Vector2.ONE * Drawing.SIZE / 2.0
	for id in _shape_buttons:
		var d := Drawing.new()
		d.shape(Shapes.outline(id, middle, 80.0, canvas.turn), 18.0 if canvas.hollow else 0.0, TitleScreen.CREAM, Drawing.BODY)
		d.art.resize(64, 64, Image.INTERPOLATE_LANCZOS)
		_shape_buttons[id].icon = ImageTexture.create_from_image(d.art)
		_mark(_shape_buttons[id], Color("4a3524"), id == canvas.shape)
	_mark(_solid, Color("4a3524"), not canvas.hollow)
	_mark(_hollow, Color("4a3524"), canvas.hollow)


func _flip_symmetry() -> void:
	canvas.symmetry = not canvas.symmetry
	canvas.show_tool()
	_show_symmetry()


func _show_symmetry() -> void:
	var on: bool = canvas != null and canvas.symmetry
	_symmetry.text = Words.t("Symmetry: on [M]") if on else Words.t("Symmetry: off [M]")
	_mark(_symmetry, Color("4a3524"), on)


func _pick_tool(id: String) -> void:
	_shape_menu.hide()
	if id in PAINT_TOOLS:
		_paint_tool = id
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


## Give a mouse button its color: the left one, or with `second` the right.
func _pick_color(c: Color, second := false) -> void:
	if second:
		canvas.color2 = c
	else:
		canvas.color = c
	_color_picks[int(second)].color = c
	if canvas.tool not in PAINT_TOOLS:
		_pick_tool(_paint_tool)


func _pick_paper(c: Color) -> void:
	canvas.paper = c
	_paper_pick.color = c
	UserSettings.put("studio/paper", c)


func _swap_colors() -> void:
	var left: Color = canvas.color
	_pick_color(canvas.color2)
	_pick_color(left, true)


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.pressed:
		return
	var key: int = event.keycode
	if event.is_command_or_control_pressed():
		if key == KEY_Z and not event.shift_pressed:
			canvas.undo()
		elif key == KEY_Y or key == KEY_Z:
			canvas.redo()
		elif key == KEY_S and not event.is_echo():
			if event.shift_pressed:
				_on_save_as()
			else:
				_on_save()
		elif key == KEY_O and not event.is_echo():
			_on_load()
		else:
			return
	elif key == KEY_ESCAPE:
		if _shape_menu.visible:
			_shape_menu.hide()
		else:
			_close()
	elif key == KEY_R and canvas.tool == "shape":
		_turn_shape()
	elif event.is_echo():
		return
	elif key == KEY_X:
		_swap_colors()
	elif key == KEY_M:
		_flip_symmetry()
	elif key >= KEY_1 and key < KEY_1 + _part_buttons.size():
		_pick_part(key - KEY_1)
	else:
		var hit := TOOLS.filter(func(t): return OS.find_keycode_from_string(t[2]) == key)
		if hit.is_empty():
			return
		_press_tool(hit[0][0])
	get_viewport().set_input_as_handled()


# --- drawings ----------------------------------------------------------------------

## A new drawing, not saved yet. `counts` is for one that is worth asking about
## before it is even touched.
func _add(drawing: RefCounted, counts := false) -> void:
	var saved := Drawing.new()
	saved.flies = drawing.flies
	var it: Dictionary = library.add(saved)
	_open_tab(it, drawing, null if counts else drawing.copy())
	_select(it)


func _open_tab(it: Dictionary, work: RefCounted, start: RefCounted = null) -> void:
	_open.append({"it": it, "work": work, "start": start, "steps": [[], []]})


## A drawing as the player sees it, with the changes not saved yet.
func _work(it: Dictionary) -> RefCounted:
	var at := _tab_of(it)
	return _open[at]["work"] if at >= 0 else it["drawing"]


## The panel's creature, to change it. It gets a tab if it has none, so the
## change is there to save.
func _editing() -> RefCounted:
	if _tab_of(_item) < 0:
		_open_tab(_item, _item["drawing"].copy())
	return _work(_item)


## Whether a drawing has changes that are not saved.
func _changed(it: Dictionary) -> bool:
	var at := _tab_of(it)
	if at < 0 or _is_new(it) and _work(it).is_empty():
		return false   # an empty sheet is nothing to save
	var start: RefCounted = _open[at]["start"]
	return not _open[at]["work"].same(it["drawing"] if start == null else start)


## Never saved with something on it.
func _is_new(it: Dictionary) -> bool:
	return it["drawing"].is_empty() and it["path"] == ""


## The drawing on the paper: a projectile or a creature.
func _paper() -> Dictionary:
	return _item if _shot.is_empty() else _shot


## Put a drawing on the paper, in the tab it has or a new one. The panel goes
## to the place the drawing has in the family; for a projectile, to a creature
## that shoots it.
func _select(it: Dictionary) -> void:
	_leave_paper()
	if it["drawing"].flies:
		_shot = it
		var users: Array = _shooters(it)
		if not users.is_empty() and not users.has(_item):
			_item = users[-1]
		elif not library.items.has(_item):
			_item = library.creatures()[-1] if not library.creatures().is_empty() else library.add(Drawing.new())
	else:
		_shot = {}
		_item = it
	if _tab_of(it) < 0:
		_open_tab(it, it["drawing"].copy())
	canvas.open(_work(it), _open[_tab_of(it)]["steps"])
	if it["drawing"].flies and canvas.tool.begins_with("tag"):
		_pick_tool(_paint_tool)
	_walk_pick.select(Drawing.WALKS.find(_work(_item).walk))
	_attack_pick.select(Drawing.ATTACKS.find(_work(_item).attack))
	_baked = {}
	_preview.texture = null
	_bake()
	_follow()
	_refresh_shot()
	refresh_family()


func _tab_of(it: Dictionary) -> int:
	for i in _open.size():
		if _open[i]["it"]["id"] == it.get("id", ""):
			return i
	return -1


## The tab on the paper takes its undo steps along.
func _leave_paper() -> void:
	var at := _tab_of(_paper())
	if at >= 0:
		_open[at]["steps"] = canvas.history()


## Pick the role and tier of the drawing on the paper, if it has one.
func _follow() -> void:
	if library.slots.get(_unit(), "") == _item["id"]:
		return
	for f in [_family] + _lines_of.keys():
		for i in _lines_of[f].size():
			for k in _lines_of[f][i]["units"].size():
				if library.slots.get(_lines_of[f][i]["units"][k], "") == _item["id"]:
					_set_family(f)
					_role = i
					_tier = k
					return


func _show_tabs() -> void:
	_bar.tab_count = _open.size()
	for i in _open.size():
		var it: Dictionary = _open[i]["it"]
		var changed := _changed(it)
		_bar.set_tab_title(i, ("*" if changed else "") + _title(it))
		_bar.set_tab_icon(i, _thumb(_work(it).art))
		var tip := _shot_by(it) if it["drawing"].flies else ", ".join(_places(it))
		_bar.set_tab_tooltip(i, (tip + Words.t("\nChanges not saved yet")).strip_edges() if changed else tip)
	var at := _tab_of(_paper())
	if at >= 0:
		_bar.current_tab = at
		_bar.ensure_tab_visible(at)


## What to call a drawing: its name, else its place in the family.
func _title(it: Dictionary) -> String:
	var called: String = _work(it).name.strip_edges()
	if called != "":
		return called
	if it["drawing"].flies:
		return Words.t("Projectile")
	var places := _places(it)
	return places[0] if not places.is_empty() else Words.t("New drawing")


## Where my families use a drawing: ["DPS Tier 1", "Siege Tier 2"], with the
## family's name in front when there are several.
func _places(it: Dictionary) -> Array:
	var out: Array = []
	for f in _lines_of:
		for i in _lines.size():
			for uid in _lines_of[f][i]["units"]:
				if library.slots.get(uid, "") != it["id"]:
					continue
				var place := _place(i, uid)
				if _lines_of.size() > 1 and not _is_artist(i):
					place = "%s %s" % [presentation.family_name(f), place]
				if not out.has(place):   # the Artist belongs to no family
					out.append(place)
	return out


## Closing a tab keeps the drawing as it was last saved: it stays in the
## folder and the family. Asks first when there are changes.
func _close_tab(at: int) -> void:
	var it: Dictionary = _open[at]["it"]
	if not _changed(it):
		_drop_tab(it)
		return
	_ask(Words.t("Close %s", _title(it)), Words.t("Save the changes to \"%s\"?%s", [_title(it), _where(it)]), Words.t("Save"), func():
		if _save_item(it):
			_drop_tab(it)
			_saved(Words.t("Saved."))
		else:
			_check(false), Words.t("Don't save"), _drop_tab.bind(it))


## Who gets the changes when a drawing is saved, for a question.
func _where(it: Dictionary) -> String:
	if it["drawing"].flies:
		return "" if library.shooters(it).is_empty() else "\n\n%s." % _shot_by(it)
	var places := _places(it)
	return "" if places.is_empty() else Words.t("\n\nYou use it for: %s.", ", ".join(places))


func _drop_tab(it: Dictionary) -> void:
	var on_paper: bool = it["id"] == _paper()["id"]
	if on_paper:
		_leave_paper()
	var at := _tab_of(it)
	_open.remove_at(at)
	_drop_blank(it)
	if on_paper:
		_open_next(at)
	elif not library.items.has(_item):
		_select(_shot)   # the panel needs another creature
	else:
		_select(_paper())


## The tab on the paper is gone: from a projectile back to its creature, else
## to the neighbor, or a new sheet.
func _open_next(at: int) -> void:
	if not _shot.is_empty():
		_shot = {}
		if library.items.has(_item):
			_select(_item)
			return
	_item = {}
	if _open.is_empty():
		_add(Drawing.new())
	else:
		_select(_open[mini(at, _open.size() - 1)]["it"])


## A new sheet, or the one still untouched.
func _on_new() -> void:
	for tab in _open:
		if not tab["it"]["drawing"].flies and _is_blank(tab["it"]) and tab["steps"][0].is_empty() \
				and (tab["it"]["id"] != _paper()["id"] or canvas.history()[0].is_empty()):
			_select(tab["it"])
			return
	_add(Drawing.new())


func _is_blank(it: Dictionary) -> bool:
	return _work(it).is_empty() and it["drawing"].is_empty() and not library.in_family(it)


## A drawing never saved, or left empty and unused, is not kept once its tab
## closes.
func _drop_blank(it: Dictionary) -> void:
	if _is_blank(it):
		_remove(it)


## Creatures that shot a removed projectile go back to the bolt.
func _remove(it: Dictionary) -> void:
	library.remove(it)
	for tab in _open:
		if tab["work"].shot_id == it["id"]:
			library.use_shot({"drawing": tab["work"]}, "bolt")


# --- saving -----------------------------------------------------------------------
# Nothing here saves itself (Mike, Dec 23): drawings, stat points and names
# reach the files and the family when the player presses a button.

## Hand a drawing's changes to the library and its file, and so to every
## place that uses it.
func _save_item(it: Dictionary) -> bool:
	var at := _tab_of(it)
	if at < 0:
		return true
	var work: RefCounted = _open[at]["work"]
	if not _save_new_shot(work):
		return false
	var before: RefCounted = it["drawing"]
	it["drawing"] = work.copy()
	if not library.save(it):
		it["drawing"] = before
		return false
	_open[at]["start"] = null
	return _pass_on(it)


## A creature brings along a projectile that was never saved: nothing else
## uses it yet, and without it the creature would shoot nothing.
func _save_new_shot(work: RefCounted) -> bool:
	var p: Dictionary = library.find(work.shot_id)
	return p.is_empty() or not _is_new(p) or _work(p).is_empty() or _save_item(p)


## A saved projectile reaches its creatures, those being drawn too. One that
## was given it but not saved since gets the projectile alone, as saved: Mike
## (Dec 26) drew one, saved it, and his unit went on without it. The rest of
## that creature's changes still wait for their own save.
func _pass_on(p: Dictionary) -> bool:
	if not p["drawing"].flies:
		return true
	for tab in _open:
		if tab["work"].shot_id == p["id"]:
			library.use_shot({"drawing": tab["work"]}, "drawn", p)
			if not p["drawing"].is_empty() and not tab["it"]["drawing"].is_empty():
				library.use_shot(tab["it"], "drawn", p)
	return library.save_shooters(p)


## Show what was saved everywhere.
func _saved(text: String) -> void:
	family_changed.emit()
	refresh_family()
	_refresh_shot()
	_hint.text = text


## Save the open drawing. A new creature asks for a name first, like Paint.
func _on_save() -> void:
	var it := _paper()
	if library.dir != "" and it["path"] == "" and not it["drawing"].flies:
		_on_save_as()
	elif it["drawing"].flies:
		_save_projectile()
	elif library.slots.get(_unit(), "") == it["id"]:
		_save_unit()
	elif _save_item(it):
		_saved(Words.t("Saved."))
	else:
		_check(false)


func _save_projectile() -> void:
	if not _save_item(_shot):
		_check(false)
		return
	_saved(Words.t("Saved."))
	if _work(_item).shot_id == _shot["id"]:
		_hint.text = Words.t("Projectile saved. %s", (Words.t("%s shoots it now.", _title(_item)) if _item["drawing"].shot_id == _shot["id"] \
			else Words.t("Save %s too, so it shoots it.", _title(_item))))


## Save everything about the picked unit: its drawing, the name typed for it
## and its role's stat points.
func _save_unit() -> void:
	var ok := _save_item(_item)
	if ok and _drafts.has(_unit()):
		ok = _keep_name(_unit())
	if ok:
		ok = _save_points(_lines[_role]["building"])
	if ok:
		_saved(Words.t("%s is saved and updated.", _place(_role, _unit())))
	else:
		_check(false)


## Give a unit the name typed for it, and its drawing along.
func _keep_name(uid: String) -> bool:
	var ok: bool = library.name_unit(uid, str(_drafts[uid]))
	_drafts.erase(uid)
	var it: Dictionary = library.find(str(library.slots.get(uid, "")))
	if _tab_of(it) >= 0:
		_work(it).name = it["drawing"].name
	return ok


func _points_changed(bid: String) -> bool:
	return _points.get(bid) != library.points.get(bid)


func _save_points(bid: String) -> bool:
	if not _points_changed(bid):
		return true
	if _points.has(bid):
		library.points[bid] = _points[bid].duplicate()
	else:
		library.points.erase(bid)
	points_changed.emit()
	return library.save_family()


func _on_save_points() -> void:
	if _save_points(_lines[_role]["building"]):
		_saved(Words.t("Stat points saved."))
	else:
		_check(false)


## A name typed for a unit that has no drawing yet can't be saved.
func _unsaved_names() -> Array:
	var out: Array = []
	for f in _lines_of:
		for l in _lines_of[f]:
			out.append_array(l["units"].filter(func(u): return _drafts.has(u) and not out.has(u) and library.shown_slot(l["units"], u) != ""))
	return out


## Everything that is not saved, in words.
func _unsaved() -> Array:
	var out: Array = _open.filter(func(t): return _changed(t["it"])).map(func(t): return "\"%s\"" % _title(t["it"]))
	for f in _lines_of:
		for i in _lines.size():
			if _points_changed(_lines_of[f][i]["building"]):
				out.append(Words.t("%s%s stat points", [presentation.family_name(f) + " " if _lines_of.size() > 1 else "", _job(i)]))
	for uid in _unsaved_names():
		out.append(Words.t("the unit name \"%s\"", _drafts[uid]))
	for f in _lines_of:
		if _drafts.has(f):
			out.append(Words.t("the family name \"%s\"", _drafts[f]))
	return out


func _save_all() -> bool:
	var ok := true
	for tab in _open:
		if _changed(tab["it"]):
			ok = _save_item(tab["it"]) and ok
	for f in _lines_of:
		for l in _lines_of[f]:
			ok = _save_points(l["building"]) and ok
	for uid in _unsaved_names():
		ok = _keep_name(uid) and ok
	for f in _lines_of:
		ok = _keep_family_name(f) and ok
	family_changed.emit()
	return ok


## Back to what is saved.
func _drop_changes() -> void:
	_drafts = {}
	_points = library.points.duplicate(true)
	for tab in _open:
		if _changed(tab["it"]):
			tab["work"] = tab["it"]["drawing"].copy()
			tab["steps"] = [[], []]


## Go on with `then`, after asking about unsaved work if there is any.
func _ask_to_save(then: Callable) -> void:
	_leave_paper()
	var left := _unsaved()
	if left.is_empty():
		then.call()
		return
	_ask(Words.t("Unsaved changes"), Words.t("Save your changes before you leave?\n\nNot saved yet: %s.", ", ".join(left)), Words.t("Save all"), func():
		if _save_all():
			then.call()
		else:
			refresh_family()
			_check(false), Words.t("Don't save"), func():
		_drop_changes()
		then.call())


func _check(saved: bool) -> void:
	_hint.text = Words.t(HINT if _shot.is_empty() else SHOT_HINT) if saved else Words.t("That could not be saved. Is the disk full?")


# --- projectile -------------------------------------------------------------------

## What the Projectile menu offers: the bolt, a new one, the player's own and
## the ready-made ones. "pick" is [shot, projectile id]. The button shows the
## one in use.
func _fill_shots() -> void:
	_shot_items = []
	for id in ["bolt", "drawn"]:
		_add_shot_item(id, "")
	for p in library.projectiles().filter(func(p): return not _is_blank(p) or p["id"] == _work(_item).shot_id):
		var pic := Projectiles.cut(_work(p).art)
		_shot_items.append({"pick": ["drawn", p["id"]], "name": _title(p), "tip": _shot_by(p), "group": Words.t("Your projectiles"),
			"icon": ImageTexture.create_from_image(pic) if pic != null else null})
	for id in presentation.data["projectiles"]:
		if id in Drawing.SHOTS and not id in ["bolt", "drawn"]:
			_add_shot_item(id, Words.t("Ready-made"))
	var at := _shot_index()
	_shot_pick.text = "%s  ..." % (_shot_items[at]["name"] if at >= 0 else "")
	_shot_pick.icon = _shot_items[at]["icon"] if at >= 0 else null


## Where the creature's projectile is in _shot_items, or -1.
func _shot_index() -> int:
	var now := [_work(_item).shot, _work(_item).shot_id]
	for i in _shot_items.size():
		if _shot_items[i]["pick"] == now:
			return i
	return -1


func _add_shot_item(id: String, group: String) -> void:
	var look: Dictionary = presentation.projectile(id)
	_shot_items.append({"pick": [id, ""], "name": look["name"], "tip": look["hint"], "group": group, "icon": sprites.projectile_texture(id)})


func _open_shots() -> void:
	_fill_shots()
	_shot_menu.open(_shot_items, _shot_index(), func(i):
		_pick_shot(_shot_items[i]["pick"][0], _shot_items[i]["pick"][1])
		_clock = PREVIEW_WALK_S
		_on_edited())


## Give the creature a projectile. A new one opens in a tab of its own
## (Mike, Dec 23); the creature's tab stays as it is.
func _pick_shot(shot: String, id := "") -> void:
	if shot == "drawn" and id == "":
		var p: Dictionary = library.add_projectile()
		library.use_shot({"drawing": _editing()}, shot, p)
		_select(p)
		return
	library.use_shot({"drawing": _editing()}, shot, library.find(id))
	_refresh_shot()


func _back_to_creature() -> void:
	_select(_item)


## The creatures that shoot a projectile, as they are being drawn.
func _shooters(p: Dictionary) -> Array:
	return library.creatures().filter(func(it): return _work(it).shot_id == p["id"])


## Who shoots a projectile, in words.
func _shot_by(p: Dictionary) -> String:
	var users := _shooters(p)
	return Words.t("Not in use") if users.is_empty() else Words.t("Shot by %s", ", ".join(users.map(_title)))


func _refresh_shot() -> void:
	var on := not _shot.is_empty()
	_fill_shots()
	for c in [_back, _shot_name, _spin]:
		c.visible = on
	_edit_shot.visible = not on and _work(_item).shot == "drawn"
	if on:
		_back.text = Words.t("‹ Back to %s", _title(_item).left(14))
		if _shot_name.text != _work(_shot).name:
			_shot_name.text = _work(_shot).name
		_spin.text = Words.t("Spin: on") if _work(_shot).shot_spin else Words.t("Spin: off")
		_mark(_spin, Color("4a3524"), _work(_shot).shot_spin)
	canvas.flying = on
	canvas.queue_redraw()
	for b in _part_buttons + [_tool_buttons["tag"], _tool_buttons["tag_fill"]]:
		b.disabled = on
	_hint.text = Words.t(SHOT_HINT if on else HINT)


## Tanks hit up close and shoot nothing.
func _role_shoots() -> bool:
	return not _is_artist(_role) and bool(catalog.units[_unit()]["ranged"])


## The projectile leaves the creature with the hit and crosses the preview.
func _draw_flight() -> void:
	if _flight_t < 0.0 or _flight_t >= FLIGHT_S or _preview.texture == null or not _role_shoots():
		return
	var tile: float = _flight.size.y / float(_baked.get("scale", 1.0)) / presentation.sprite_height("unit", 1.6)
	var k := _flight_t / FLIGHT_S
	var from := Vector2(_flight.size.x * 0.5 + tile * 0.3, _flight.size.y - tile * 0.8)
	var to := Vector2(_flight.size.x + tile * 0.5, from.y)
	var lift := func(q: float) -> Vector2: return from.lerp(to, q) - Vector2(0, float(_shot_look.get("arc", 0.0)) * tile * 1.6 * q * (1.0 - q))
	var at: Vector2 = lift.call(k)
	if _shot_look.is_empty():
		_flight.draw_line(lift.call(maxf(k - 0.2, 0.0)), at, presentation.team_color(0).lightened(0.5), 4.0)
		return
	Projectiles.draw(_flight, _shot_look, at, lift.call(k + 0.05) - at, tile * float(_shot_look["size"]), _flight_t)


func _on_edited() -> void:
	_check(true)
	_bake()
	_show_save()
	_show_names()
	_show_tabs()


func _on_load() -> void:
	_pick_file(FileDialog.FILE_MODE_OPEN_FILE, Words.t("Load drawing"), "")


func _on_save_as() -> void:
	_pick_file(FileDialog.FILE_MODE_SAVE_FILE, Words.t("Save drawing as"), library.file_name(_paper()))


func _pick_file(mode: FileDialog.FileMode, title: String, file: String) -> void:
	_shape_menu.hide()
	_files.file_mode = mode
	_files.title = title
	_files.current_dir = library.dir if library.dir != "" else OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	_files.current_file = file
	_files.popup_centered()


func _on_file(path: String) -> void:
	if not visible or _item.is_empty():
		return
	if _files.file_mode == FileDialog.FILE_MODE_OPEN_FILE:
		var it: Dictionary = library.open_file(path)
		if it.is_empty():
			_hint.text = Words.t("%s could not be loaded. Pick a drawing or a PNG picture.", path.get_file())
		elif it["id"] != _paper()["id"]:
			_select(it)
		return
	var tab: Dictionary = _open[_tab_of(_paper())]
	var saved: Dictionary = library.save_as(_paper(), path, tab["work"]) if _save_new_shot(tab["work"]) else {}
	_check(not saved.is_empty())
	if saved.is_empty():
		var there: Dictionary = library.at_path(path)
		if not there.is_empty() and there["drawing"].flies != _paper()["drawing"].flies:
			_hint.text = Words.t("%s is a projectile. Pick another name.", path.get_file()) if there["drawing"].flies else Words.t("%s is a creature. Pick another name.", path.get_file())
		return
	if not library.holds(path):
		_hint.text = Words.t("A copy is saved as %s.", path.get_file())
		return
	tab["start"] = null
	if saved["id"] == _paper()["id"]:
		tab["work"].name = saved["drawing"].name
	else:
		# The tab goes on with the new file, like Paint. The drawing it came
		# from stays as it was last saved.
		var at := _tab_of(saved)
		if at >= 0:
			_open.remove_at(at)
		tab["steps"] = canvas.history()
		tab["it"] = saved
		tab["work"] = saved["drawing"].copy()
		_select(saved)
	_check(_pass_on(saved))
	_saved(Words.t("Saved as %s.", path.get_file()))


func _on_open_folder() -> void:
	DirAccess.make_dir_recursive_absolute(library.dir)
	OS.shell_open(library.dir)


## Ask before something that cannot be undone. `no` is a third answer beside
## Cancel.
func _ask(title: String, text: String, yes: String, on_yes: Callable, no := "", on_no := Callable()) -> void:
	_confirm.title = title
	_confirm.dialog_text = text
	_confirm.ok_button_text = yes
	_on_confirmed = on_yes
	_refuse.text = no
	_refuse.visible = no != ""
	_on_refused = on_no
	if not is_inside_tree():
		return   # tests answer by themselves
	_confirm.reset_size()
	_confirm.popup_centered()
	_confirm.get_cancel_button().grab_focus()   # Enter must not delete


func _on_delete() -> void:
	var it := _paper()
	var called: String = _work(it).name.strip_edges()
	var text := Words.t("Delete %s for good? This can't be undone.", ("\"%s\"" % called if called != "" else Words.t("this drawing")))
	var used := _places(it)
	if it["drawing"].flies and not _shooters(it).is_empty():
		text += Words.t("\n\n%s. They go back to the bolt.", _shot_by(it))
	elif not used.is_empty():
		text += Words.t("\n\nYou use it for: %s.", ", ".join(used))
	_ask(Words.t("Delete drawing"), text, Words.t("Delete drawing"), _delete_drawing)


func _delete_drawing() -> void:
	var it := _paper()
	var used: bool = library.in_family(it) or it["drawing"].flies
	var at := _tab_of(it)
	_open.remove_at(at)
	_remove(it)
	_open_next(at)
	if used:
		family_changed.emit()
		refresh_family()


func _close() -> void:
	_ask_to_save(_leave)


func _leave() -> void:
	var tabs := _open
	_open = []
	for tab in tabs:
		_drop_blank(tab["it"])
	_open = tabs.filter(func(t): return library.items.has(t["it"]))
	_item = {}
	_shot = {}
	_shape_menu.hide()
	visible = false
	family_changed.emit()
	closed.emit()


## The drawings, newest first, then the example. Item ids are places in
## library.items; the example's is one past the last.
func _fill_recent() -> void:
	var menu := _recent.get_popup()
	menu.clear()
	library.scan()
	for flies in [false, true]:
		if flies and not library.projectiles().is_empty():
			menu.add_separator(Words.t("Projectiles"))
		for i in range(library.items.size() - 1, -1, -1):
			var it: Dictionary = library.items[i]
			if it["drawing"].flies != flies:
				continue
			var called: String = _work(it).name.strip_edges()
			menu.add_icon_radio_check_item(_thumb(_work(it).art), called if called != "" else Words.t("No name yet"), i)
			menu.set_item_checked(-1, it["id"] == _paper()["id"])
	menu.add_separator()
	menu.add_item(Words.t("Start from the example knight"), library.items.size())


func _on_recent(id: int) -> void:
	if id >= library.items.size():
		_add(Drawing.example())
	elif library.items[id]["id"] != _paper()["id"]:
		_select(library.items[id])


## A small picture of a drawing on the background in use.
func _thumb(art: Image) -> Texture2D:
	var paper := Image.create(THUMB, THUMB, false, Image.FORMAT_RGBA8)
	paper.fill(canvas.paper)
	var used := art.get_used_rect()
	if used.has_area():
		var pic := art.get_region(used)
		pic.convert(Image.FORMAT_RGBA8)
		var fit := Vector2(used.size) * (THUMB - 6.0) / maxi(used.size.x, used.size.y)
		pic.resize(maxi(1, int(fit.x)), maxi(1, int(fit.y)), Image.INTERPOLATE_LANCZOS)
		paper.blend_rect(pic, Rect2i(Vector2i.ZERO, pic.get_size()), (paper.get_size() - pic.get_size()) / 2)
	return ImageTexture.create_from_image(paper)


# --- my families --------------------------------------------------------------------

## Which families I have, from the library.
func _read_families() -> void:
	_lines_of = {}
	for f in library.mine(catalog.progression["player_made"]):
		_lines_of[f] = catalog.drawn_lines([f]) + [ARTIST_LINE]


func _set_family(f: String) -> void:
	_family = f
	_lines = _lines_of[f]


func _show_families() -> void:
	for f in _lines_of:
		var col: Color = presentation.family_color(f)
		var b := _button(presentation.family_name(f), func(): pick_family(f), 14, Vector2(0, FAMILY_ROW - 4))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.expand_icon = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.tooltip_text = presentation.family_name(f)
		_mark(b, col.darkened(0.55), f == _family)
		_icons.append([b, _lines_of[f][0]["units"][0], col])
		_family_grid.add_child(b)
	# An empty cell keeps a single button from filling the row.
	for i in range(_lines_of.size(), FAMILY_COLUMNS):
		var gap := Control.new()
		gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_family_grid.add_child(gap)
	_family_scroll.custom_minimum_size.y = FAMILY_ROW * mini(ceili(_lines_of.size() / float(FAMILY_COLUMNS)), 2)
	var most: int = catalog.progression["player_made"].size()
	_new_family.disabled = _lines_of.size() >= most
	_new_family.tooltip_text = Words.t("You have %d families, the most there can be.", most) if _new_family.disabled else Words.t("Start another family. The others stay as they are.")
	_delete_family.disabled = _lines_of.size() < 2
	_delete_family.tooltip_text = Words.t("This is your only family.") if _delete_family.disabled else Words.t("Its drawings are kept.")


## Show another of my families, on the same role and tier. What is not saved
## in the one before waits there.
func pick_family(f: String) -> void:
	if not _lines_of.has(f):
		return
	_set_family(f)
	if f == _fresh:
		_fresh = ""
		_role = 0
		_tier = 0
		_on_new()
		refresh_family()
		_hint.text = Words.t("Name your new family, then draw its creatures. \"Save as\" puts the drawing in the picked place.")
		if is_inside_tree() and not DisplayServer.is_touchscreen_available():
			_family_edit.grab_focus()
	else:
		_go_to(_role, _tier)
	_scroll_to_family.call_deferred()


func _scroll_to_family() -> void:
	var at: int = _lines_of.keys().find(_family)
	if at >= 0 and at < _family_grid.get_child_count():
		_family_scroll.ensure_control_visible(_family_grid.get_child(at))


## Start another family. Returns its id, or "" when there is no room;
## `pick_family` shows it.
func new_family() -> String:
	var f: String = library.add_family(catalog.progression["player_made"])
	if f == "":
		return ""
	_fresh = f
	_read_families()
	family_changed.emit()
	return f


func _on_new_family() -> void:
	pick_family(new_family())


func _on_delete_family() -> void:
	var f := _family
	var called: String = presentation.family_name(f)
	_ask(Words.t("Delete family"), Words.t("Delete the family \"%s\", with its unit names and stat points? This can't be undone.\n\nYour drawings are kept under Recent drawings.", called),
		Words.t("Delete family"), _drop_family.bind(f))


func _drop_family(f: String) -> void:
	var at: int = _lines_of.keys().find(f)
	var lines: Array = _lines_of[f].slice(0, -1)   # the Artist stays
	if not library.remove_family(f, lines):
		_check(false)
	_drafts.erase(f)
	for l in lines:
		_points.erase(l["building"])
		for uid in l["units"]:
			_drafts.erase(uid)
	_read_families()
	_set_family(_lines_of.keys()[mini(at, _lines_of.size() - 1)])
	family_changed.emit()
	_go_to(_role, _tier)


# --- the picked family ----------------------------------------------------------------

## The picked role: the creatures its painting grows into, tier by tier (an
## empty tier borrows its neighbor's drawing), and the stat points they share.
func refresh_family() -> void:
	_icons = []
	for box in [_tabs, _roles, _family_grid]:
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free()
	_show_families()
	var col: Color = presentation.family_color(_family)
	for i in _lines.size():
		var hint := Words.t("You, in battle: walks, paints and takes a bow. Not part of the family.") if _is_artist(i) \
			else Words.t("Leads your troops. Summoned at your Hero Painting in battle.") if _is_hero(i) \
			else str(presentation.building(_lines[i]["building"]).get("hint", ""))
		var b := _button(_job(i), func(): _pick_role(i), 12, Vector2(70 if _is_hero(i) else 52, 58))
		b.tooltip_text = "%s: %s" % [_job(i), hint]
		_icons.append([b, _lines[i]["units"][0], col])
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		_mark(b, col.darkened(0.55), i == _role)
		_tabs.add_child(b)
	var bid: String = _lines[_role]["building"]
	var line: Array = _lines[_role]["units"]
	var row := HBoxContainer.new()
	_roles.add_child(row)
	if _is_artist(_role):
		row.add_child(_artist_note())
	elif _is_hero(_role):
		row.add_child(_hero_note())   # no tiers: its button shows its picture
	else:
		for i in line.size():
			row.add_child(_tier_box(line, i, col))
		row.add_child(_take_button(line))
	if catalog.spells.has(bid):
		_add_spells(bid)
	if not _is_artist(_role):
		_add_points(bid, line)
	_empty_role.text = Words.t("Delete %s", _whole(_role))
	_empty_role.tooltip_text = Words.t("Takes the drawings out of every %s tier. The drawings themselves are kept.", _job(_role)) if _has_tiers(_role) \
		else Words.t("Takes the drawing off your %s. The drawing itself is kept.", _job(_role))
	_empty_role.disabled = not line.any(func(uid): return library.slots.has(uid))
	refresh_icons()
	_show_names()
	_show_save()
	_show_tabs()
	_shot_pick.disabled = not _role_shoots()
	_attack_pick.set_locked(_is_artist(_role))
	_attack_pick.tooltip_text = Words.t("Your Artist never fights: it paints and bows.") if _is_artist(_role) else ""
	_shot_pick.tooltip_text = _attack_pick.tooltip_text if _is_artist(_role) else Words.t("What it shoots. Only the look: damage and range stay the same.") if _role_shoots() \
		else Words.t("%s creatures hit up close, so they shoot nothing.", _job(_role)) if not _is_hero(_role) \
		else Words.t("A melee hero hits up close, so it shoots nothing.")
	if _is_artist(_role) != _bake_artist and not _item.is_empty():
		_bake()   # the preview shows other moves


## What the Artist's drawing is for, and a figure to start from.
func _artist_note() -> Control:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var l := _label(Words.t("This is you in battle. Tag the brush as part of the hands: they paint. Everyone in the match sees your Artist while you wear it. Pick another look under Skins on the title page."), 13)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(l)
	if not library.slots.has(Sprites.ARTIST):
		v.add_child(_button(Words.t("Start from an example Artist"), start_artist, 16, Vector2(0, 40)))
	return v


## Open my Artist, or make one from the example when there is none.
func start_artist() -> void:
	_go_to(_lines.size() - 1, 0)
	if not library.slots.has(Sprites.ARTIST):
		_add(Drawing.example_artist())
		_hint.text = Words.t("Change it as you like, then press \"Save as Artist\" to wear it.")


## Where a hero comes from.
func _hero_note() -> Control:
	var l := _label(Words.t("Paint a Hero Painting in battle to summon this hero. It keeps this drawing and gets stronger as it levels up."), 13)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func _take_button(line: Array) -> Button:
	var from: Dictionary = library.earlier(line, _tier)
	var take := _button(Words.t("Take\nprevious\ntier data"), _on_take_previous, 13, Vector2(88, 62))
	take.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	take.disabled = from.is_empty()
	take.tooltip_text = Words.t("Nothing to copy: no tier before %s has a drawing yet.", _tier_name(line[_tier])) if from.is_empty() \
		else Words.t("Opens a copy of the drawing before it, so you can add to it and save it as %s %s. The original stays as it is.", [_job(_role), _tier_name(line[_tier])])
	return take


## Pictures only, so nothing is rebuilt under the mouse.
func refresh_icons() -> void:
	for pair in _icons:
		pair[0].icon = sprites.artist_picture(Sprites.OWN_SKIN) if pair[1] == Sprites.ARTIST \
			else sprites.unit_icon(pair[1], pair[2])


func _is_hero(i: int) -> bool:
	return _lines[i].has("hero")


func _is_artist(i: int) -> bool:
	return _lines[i].has("artist")


## Heroes and the Artist are one drawing each.
func _has_tiers(i: int) -> bool:
	return not _is_hero(i) and not _is_artist(i)


func _job(i: int) -> String:
	if _is_artist(i):
		return Words.t("Artist")
	if _is_hero(i):
		return Words.t("Melee hero") if _lines[i]["hero"] == "melee" else Words.t("Ranged hero")
	return str(presentation.building(_lines[i]["building"]).get("job", ""))


## One place of the family: "DPS Tier 1" or "Melee hero".
func _place(i: int, uid: String) -> String:
	return "%s %s" % [_job(i), _tier_name(uid)] if _has_tiers(i) else _job(i)


## Everything drawn for a role, as the delete button calls it.
func _whole(i: int) -> String:
	return Words.t("all %s tiers", _job(i)) if _has_tiers(i) else Words.t("the %s", Words.lower(_job(i)))


func _tier_name(uid: String) -> String:
	return Words.t("Tier %d", int(catalog.units[uid]["tier"]))


func _pick_role(i: int) -> void:
	_go_to(i, 0)


func _pick_tier(i: int) -> void:
	_go_to(_role, i)


## Pick a place of the family and open its drawing (Mike, Dec 23). A place
## without one leaves the paper as it is.
func _go_to(role: int, tier: int) -> void:
	_role = role
	_tier = tier
	var it: Dictionary = library.find(str(library.slots.get(_unit(), "")))
	if it.is_empty():
		refresh_family()
		_hint.text = Words.t("%s has no drawing of its own yet. \"Save as\" puts the open one there.", _place(_role, _unit()))
	elif it["id"] != _paper()["id"]:
		_select(it)
	else:
		refresh_family()
		_check(true)


## --- names -----------------------------------------------------------------------

func _unit() -> String:
	return _lines[_role]["units"][_tier]


## The picked unit's name in battle. "" for one that only borrows its picture
## and was never given a name.
func _unit_name() -> String:
	return str(library.names(_lines[_role]["units"]).get(_unit(), "")) \
		if library.has_own_name(_unit()) else ""


func _type_name(key: String, text: String) -> void:
	_drafts[key] = text
	_show_names()
	_show_save()


## Both fields and their buttons. A name typed but not saved is kept until it is.
func _show_names() -> void:
	_show_name(_family, _family_edit, _save_family, str(library.family_names.get(_family, "")), true)
	var drawn: bool = library.shown_slot(_lines[_role]["units"], _unit()) != ""
	_show_name(_unit(), _name_edit, _save_name, _unit_name(), drawn)
	_save_name.tooltip_text = "" if drawn else Words.t("Save a drawing as %s first. The name you typed is saved with it.", _place(_role, _unit()))


func _show_name(key: String, edit: LineEdit, save: Button, saved: String, can_save: bool) -> void:
	if _drafts.get(key, saved) == saved:
		_drafts.erase(key)
	var text := str(_drafts.get(key, saved))
	if edit.text != text:   # setting it moves the cursor
		edit.text = text
	save.disabled = not _drafts.has(key) or not can_save
	save.text = Words.t("Name saved") if saved != "" and not _drafts.has(key) else Words.t("Save name")


func _on_save_family() -> void:
	if not _drafts.has(_family):
		return
	_check(_keep_family_name(_family))
	family_changed.emit()
	refresh_family()


func _keep_family_name(f: String) -> bool:
	if not _drafts.has(f):
		return true
	library.family_names[f] = str(_drafts[f]).strip_edges()
	_drafts.erase(f)
	return library.save_family()


func _on_save_name() -> void:
	if _save_name.disabled:
		return
	_check(_keep_name(_unit()))
	family_changed.emit()
	refresh_family()


# --- stat points -----------------------------------------------------------------

func _spread(bid: String) -> Dictionary:
	return (_points.get(bid, catalog.base_points(bid)) as Dictionary).duplicate()


func _points_left(bid: String) -> int:
	return int(catalog.points["lines"][bid]["total"]) - catalog.spent_points(bid, _spread(bid))


## The ability every creature of the painting has, and the way to change it.
func _add_spells(bid: String) -> void:
	var row := HBoxContainer.new()
	_roles.add_child(row)
	var l := _label(Words.t("Ability"), 14)
	l.custom_minimum_size.x = 104
	row.add_child(l)
	var spell := str(_spread(bid).get("spell", ""))
	var text := Words.t("None")
	if spell != "":
		text = "%s: %s" % [_spell_name(bid, spell), presentation.hero_spell(spell)["hint"] if _is_hero(_role) \
			else presentation.ability_kind(_spell_kind(bid, spell))["hint"]]
		if not owns_spell(spell):
			text = Words.t("%s (locked)", _spell_name(bid, spell))
	var pick := _button(text + "  ...", func(): _spell_menu.open(_spell_rows(bid), spell, func(id): _pick_spell(bid, id)), 14, Vector2(300, 30))
	pick.clip_text = true
	pick.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var cost := int(catalog.spells[bid]["cost"])
	pick.tooltip_text = Words.t("Every tier has it, stronger each time. ") + (Words.t("It is free, and spell power makes it stronger still.") if cost == 0 \
		else Words.t("Costs in stat points: %d. It works at %d%% of a Support's strength.", [cost, int(catalog.spells[bid]["strength_pct"])]))
	pick.tooltip_text += Words.t("\nUnlocking a family unlocks its ability here.")
	if _is_hero(_role):
		pick.tooltip_text = Words.t("It is free. It grows at hero levels %s, and spell power makes it stronger still.", Words.t(" and ").join(catalog.assaults["heroes"]["rank_at_level"].slice(1).map(func(n): return str(n))))
	row.add_child(pick)


## A family's signature ability needs that family; the others are mine.
func owns_spell(spell: String) -> bool:
	return not catalog.signatures.has(spell) or owns.call(spell)


func _spell_name(bid: String, spell: String) -> String:
	if catalog.assaults["heroes"]["roster"].has(bid):
		return presentation.hero_spell(spell)["name"]
	return presentation.ability_name(catalog.spells[bid]["choices"][spell][0])


func _spell_kind(bid: String, spell: String) -> String:
	var ab: Dictionary = catalog.abilities[catalog.spells[bid]["choices"][spell][0]]
	return str(ab.get("stat", ab["kind"]))


## Everything the painting could have, as rows for the ability menu.
func _spell_rows(bid: String) -> Array:
	if catalog.assaults["heroes"]["roster"].has(bid):
		return catalog.spells[bid]["choices"].keys().map(func(spell): return {"id": spell, "name": _spell_name(bid, spell),
			"does": "%s, %s" % [presentation.hero_spell(spell)["hint"], _hero_spell_numbers(bid, spell)],
			"from": "", "kind": "", "kind_name": "", "locked": false})
	var line: Array = catalog.line_of(bid)
	var out: Array = []
	if catalog.spells[bid]["default"] == "":
		out.append({"id": "", "name": Words.t("None"), "does": Words.t("keeps all stat points"), "from": "", "kind": "", "kind_name": "", "locked": false})
	for spell in catalog.spells[bid]["choices"]:
		var spread := _spread(bid)
		spread["spell"] = spell
		var kind := _spell_kind(bid, spell)
		out.append({"id": spell, "name": _spell_name(bid, spell), "kind": kind, "kind_name": presentation.ability_kind(kind)["name"],
			"does": _spell_numbers(catalog.pointed(bid, line[0], spread), catalog.pointed(bid, line[-1], spread)),
			"from": presentation.family_name(spell) if catalog.signatures.has(spell) else "", "locked": not owns_spell(spell)})
	return out


## Pick an ability ("" for none). If it costs more points than are left, they
## come off the highest stats.
func _pick_spell(bid: String, spell: String) -> void:
	var spread := _spread(bid)
	spread["spell"] = spell
	_set_spread(bid, catalog.afford(bid, spread))


## The stat points to take to battle: without abilities of families that are
## not unlocked. What was picked stays saved for when they are.
func battle_points() -> Dictionary:
	var out: Dictionary = library.points.duplicate(true)
	for bid in out:
		if not owns_spell(str(out[bid].get("spell", ""))):
			out[bid].erase("spell")
	return catalog.clean_points(out)


## What a hero's spell does as the hero levels up.
func _hero_spell_numbers(id: String, spell: String) -> String:
	var ab: Dictionary = catalog.pointed_ability(id, _spread(id).merged({"spell": spell}, true))
	return AbilityText.hero_short(catalog, ab)


## What the spell does, from the role's first creature to its last.
func _spell_numbers(u: Dictionary, top: Dictionary) -> String:
	var aid: String = u["abilities"][0]
	return AbilityText.troop_short(catalog, catalog.abilities[aid], catalog.spell_amount(aid, u), catalog.spell_amount(top["abilities"][0], top))


func _add_points(bid: String, units: Array) -> void:
	var left := _points_left(bid)
	var total := int(catalog.points["lines"][bid]["total"])
	var cost: int = catalog.spell_cost(bid, _spread(bid))
	var l := _label(Words.t("Stat points: %d/%d  (%s)", [total - left, total,
		Words.t("%d on the ability", cost) if cost > 0 else Words.t("at level 1") if _is_hero(_role) else Words.t("every %s tier", _job(_role))]), 16)
	l.add_theme_color_override("font_color", TitleScreen.CREAM if left == 0 else Color("7fe08a"))
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var head := HBoxContainer.new()
	_roles.add_child(head)
	head.add_child(l)
	var changed := _points_changed(bid)
	var save := _button(Words.t("Save points") if changed else Words.t("Points saved"), _on_save_points, 14, Vector2(110, 28))
	save.disabled = not changed
	head.add_child(save)
	var spread := _spread(bid)
	var rules: Dictionary = catalog.pointed(bid, units[0], spread)
	var top: Dictionary = catalog.pointed(bid, units[-1], spread)
	for stat in catalog.points["lines"][bid]["stats"]:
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
	return Words.t(stat[0].to_upper() + stat.substr(1).replace("_", " "))


## What the first creature of the role has with these points.
func _stat_text(stat: String, u: Dictionary, top: Dictionary) -> String:
	var tile := float(catalog.units_per_tile)
	var tps := float(catalog.tps)
	match stat:
		"health":
			return "%d" % int(u["hp"])
		"damage":
			return Words.t("%d a hit", int(u["hit"]))
		"attack_speed":
			return Words.t("every %ss", str(snappedf(float(u["gap_ticks"]) / tps, 0.01)))
		"armor":
			# The first creatures' small numbers round together: show the last too.
			return Words.t("blocks %d", int(u["padding"])) if u["kind"] == "hero" else Words.t("blocks %d-%d", [int(u["padding"]), int(top["padding"])])
		"range":
			return Words.t("%s tiles", str(snappedf(float(u["reach_units"]) / tile, 0.1)))
	return _hero_spell_numbers(_lines[_role]["building"], _spread(_lines[_role]["building"])["spell"]) if u["kind"] == "hero" else _spell_numbers(u, top)


func _step(bid: String, stat: String, by: int) -> void:
	var spread := _spread(bid)
	spread[stat] = int(spread[stat]) + by
	_set_spread(bid, spread)


func _set_spread(bid: String, spread: Dictionary) -> void:
	_points[bid] = spread
	_points = catalog.clean_points(_points)
	refresh_family()


## One tier of the picked role: its picture over its label.
func _tier_box(line: Array, i: int, col: Color) -> Control:
	var uid: String = line[i]
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	var b := _button("", func(): _pick_tier(i), 11, Vector2(62, 62))
	_mark(b, col.darkened(0.55), i == _tier)
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_icons.append([b, uid, col])
	if not library.slots.has(uid):
		for st in ["icon_normal_color", "icon_hover_color", "icon_pressed_color"]:
			b.add_theme_color_override(st, Color(1, 1, 1, 0.35))
	b.tooltip_text = Words.t("%s\nFrom tier %d", [presentation.unit_name(uid), int(catalog.units[uid]["tier"])])
	if not library.slots.has(uid) and library.shown_slot(line, uid) != "":
		b.tooltip_text += Words.t(" (borrows a neighbor's drawing)")
	box.add_child(b)
	var l := _label(_tier_name(uid), 13)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(l)
	return box


func _show_save() -> void:
	if not _shot.is_empty():
		var fresh := _is_new(_shot)
		var ready := _changed(_shot) or fresh
		_save_slot.text = Words.t("Projectile saved") if not ready else Words.t("Save projectile") if fresh else Words.t("Save and update projectile")
		_save_slot.tooltip_text = _shot_by(_shot)
		_save_slot.disabled = not ready or fresh and _work(_shot).is_empty()
		_save_to.disabled = true
		return
	var place := _place(_role, _unit())
	var blank: bool = _item.is_empty() or _work(_item).is_empty()
	if library.slots.get(_unit(), "") == _item.get("id", "none"):
		var changed := _changed(_item) or _drafts.has(_unit()) or _points_changed(_lines[_role]["building"])
		_save_slot.text = Words.t("Save and update %s", place) if changed else Words.t("%s is saved", place)
		_save_slot.tooltip_text = Words.t("Your %s stays as it was until you press this.", place) if changed else ""
		_save_slot.disabled = not changed
	else:
		_save_slot.text = Words.t("Save as %s", place)
		_save_slot.tooltip_text = ""
		_save_slot.disabled = blank
	_save_to.disabled = blank


func _on_save_slot() -> void:
	if not _shot.is_empty():
		_save_projectile()
		return
	if library.slots.get(_unit(), "") == _item["id"]:
		_save_unit()
		return
	var there: Dictionary = library.find(str(library.slots.get(_unit(), "")))
	if there.is_empty() or there["drawing"].is_empty():
		_put_into(_role, _tier)
		return
	_ask(Words.t("Replace %s", _place(_role, _unit())),
		Words.t("%s already has a drawing, \"%s\". Put \"%s\" there instead?\n\nThe old drawing is kept under Recent drawings.", [_place(_role, _unit()), _title(there), _title(_item)]),
		Words.t("Replace"), _put_into.bind(_role, _tier))


## Every place of the family, with what is there now.
func _fill_save_to() -> void:
	var menu := _save_to.get_popup()
	menu.clear()
	for i in _lines.size():
		if i > 0:
			menu.add_separator()
		var line: Array = _lines[i]["units"]
		for k in line.size():
			var there: Dictionary = library.find(str(library.slots.get(line[k], "")))
			var text := _place(i, line[k])
			if there.get("id", "") == _item["id"]:
				text += Words.t("  (this drawing)")
			elif not there.is_empty():
				text += Words.t("  (replaces %s)", _title(there))
			menu.add_item(text, i * 100 + k)
			menu.set_item_disabled(-1, there.get("id", "") == _item["id"])


## Make the open drawing the creature of this role and tier.
func _put_into(role: int, tier: int) -> void:
	_role = role
	_tier = tier
	_show_names()
	# The unit keeps its name when it is redrawn. A drawing that has a name
	# already keeps that too.
	var typed := _name_edit.text.strip_edges()
	if typed != "" and _work(_item).name.strip_edges() == "":
		_editing().name = typed
	if not _save_item(_item):
		refresh_family()
		_check(false)
		return
	library.put(_unit(), _item)
	if typed != "":
		library.unit_names[_unit()] = typed
	_drafts.erase(_unit())
	var kept := _save_points(_lines[role]["building"])
	if _is_artist(role):
		artist_drawn.emit()
	if library.save_family() and kept:
		_saved(Words.t("Saved as %s.", _place(role, _unit())))
	else:
		_saved("")
		_check(false)


## Start the picked tier from a copy of the one before it. The tier gets it
## when the player saves.
func _on_take_previous() -> void:
	var line: Array = _lines[_role]["units"]
	var copy: RefCounted = _work(library.earlier(line, _tier)).copy()
	copy.name = library.name_after(line, _tier)   # after Bob comes Bob II
	_add(copy, true)
	_hint.text = Words.t("This is a copy. Press \"Save as %s\" when it is ready.", _place(_role, _unit()))


func _on_empty_role() -> void:
	var line: Array = _lines[_role]["units"]
	var job := _job(_role)
	var ask := Words.t("Empty every %s tier (%s)? They go back to the placeholder picture and lose their unit names.", [job, ", ".join(line.map(_tier_name))])
	if not _has_tiers(_role):
		ask = Words.t("Take the drawing off your %s? It goes back to the placeholder picture and loses its name.", Words.lower(job))
	_ask(Words.t("Delete %s", _whole(_role)),
		ask + Words.t("\n\nYour drawings are kept under Recent drawings, and your stat points stay as they are."),
		Words.t("Delete %s", _whole(_role)), func():
			library.empty_line(line)
			for uid in line:
				_drafts.erase(uid)
			family_changed.emit()
			refresh_family())


# --- preview --------------------------------------------------------------------------

func _bake() -> void:
	if _bake_task >= 0:
		_bake_again = true
		return
	var d: RefCounted = _work(_item).copy()
	var as_artist := _is_artist(_role)
	_bake_artist = as_artist
	_bake_task = WorkerThreadPool.add_task(func(): _baked = Puppet.bake(d, as_artist))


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
	var rows := int(_baked.get("rows", Puppet.ROWS))
	var artist := rows == Puppet.ARTIST_ROWS
	var attacks := PREVIEW_ATTACKS * GameView.SWING_S * 1.8 if not artist else PREVIEW_PAINT_S + GameView.BOW_S + 0.4
	var t := fmod(_clock, PREVIEW_WALK_S + attacks)
	var f: int = [0, 1, 2, 1][int(t / GameView.WALK_FRAME_S) % 4]
	_flight_t = -1.0
	if artist and t > PREVIEW_WALK_S:
		var bow := (t - PREVIEW_WALK_S - PREVIEW_PAINT_S) / GameView.BOW_S
		f = 3 + int(t / GameView.PAINT_FRAME_S) % 3 if bow < 0.0 else 6 + int(bow * 3.0) if bow < 1.0 else 1
	elif t > PREVIEW_WALK_S:
		# Swing, then a short rest on the standing frame.
		var k := fmod((t - PREVIEW_WALK_S) / GameView.SWING_S, 1.8)
		f = 3 + int(k * 3.0) if k < 1.0 else 1
		_flight_t = (k - 1.0 / 3.0) * GameView.SWING_S
	_flight.queue_redraw()
	var cell := _frame.atlas.get_size() / Vector2(Puppet.COLS, rows)
	_frame.region = Rect2(Vector2(f % Puppet.COLS, f / Puppet.COLS) * cell, cell)


func _show_baked() -> void:
	if _baked.is_empty():
		_preview.texture = null
		return
	_frame.atlas = ImageTexture.create_from_image(_baked["sheet"])
	_preview.texture = _frame
	var p := _shot
	if p.is_empty() and not _item.is_empty():
		p = library.find(_work(_item).shot_id)
	_shot_look = sprites.shot_look(_baked["shot"] if p.is_empty() else Puppet.shot_of(_work(p)))


func _exit_tree() -> void:
	if _bake_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_bake_task)
		_bake_task = -1
