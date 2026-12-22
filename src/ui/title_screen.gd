## Title screen and family menus: Play, change the loadout, buy families
## with Paint, and the free family of the first launch (Mike, Dec 21).
## It only edits the player's Profile; main.gd decides what Play opens.
extends Control

const Profile := preload("res://src/ui/profile.gd")
const Sprites := preload("res://src/ui/sprites.gd")

signal play_pressed
signal loadout_changed(families: Array)
signal studio_pressed
signal options_pressed
## Back from a page that was opened from somewhere else (the lobby).
signal closed

const WOOD := Color("3b2a1d")
const GILT := Color("c9a24a")
const INSET := Color("17140f")
const CREAM := Color(1, 0.93, 0.78)
const PAINT_COLOR := Color("ff8fc0")
const CARD_SIZE := Vector2(196, 176)

var catalog: RefCounted
var presentation: RefCounted
var profile: RefCounted
var sprites: RefCounted
## "home", "loadout", "shop" or "first".
var page := "home"
var _outside := false       # opened from the lobby: Back closes the screen
var _slot := 0              # loadout slot the next family goes into
var _shown := ""            # family in the details panel
var _body: Control


func setup(p_catalog: RefCounted, p_presentation: RefCounted, p_profile: RefCounted) -> void:
	catalog = p_catalog
	presentation = p_presentation
	profile = p_profile
	sprites = Sprites.new(presentation)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = menu_theme()
	var back := ColorRect.new()
	back.color = Color("3a2b3f")
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var art := _picture("title_background")
	if art != null:
		var bg := TextureRect.new()
		bg.texture = art
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bg)


## Buttons of the title pages and the lobby.
static func menu_theme() -> Theme:
	var th := Theme.new()
	th.set_stylebox("normal", "Button", _style(Color("4a3524"), GILT.darkened(0.25), 2))
	th.set_stylebox("hover", "Button", _style(Color("614630"), GILT, 2))
	th.set_stylebox("pressed", "Button", _style(Color("2c2016"), GILT.lightened(0.3), 2))
	th.set_stylebox("disabled", "Button", _style(Color("2a221b"), Color("4b4034"), 2))
	th.set_stylebox("focus", "Button", _style(Color.TRANSPARENT, Color.WHITE, 2))
	th.set_color("font_color", "Button", CREAM)
	return th


## Show a page. `outside` means Back should hand control back to whoever
## opened it instead of going to the title page.
func open(p_page: String, outside: bool = false) -> void:
	page = p_page
	_outside = outside
	if page == "home" and profile.first_pick_open and not profile.first_pick_options().is_empty():
		page = "first"
	match page:
		"shop":
			var sale: Array = profile.for_sale()
			_shown = sale[0] if not sale.is_empty() else str(profile.loadout[0])
		"first":
			_shown = str(profile.first_pick_options()[0])
		"loadout":
			_shown = str(profile.loadout[_slot])
	visible = true
	refresh()


func refresh() -> void:
	if _body != null:
		remove_child(_body)
		_body.queue_free()
	_body = Control.new()
	_body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_body)
	match page:
		"shop", "loadout", "first":
			_build_families()
		_:
			_build_home()


# --- title page -----------------------------------------------------------------

func _build_home() -> void:
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.offset_top = 14
	col.offset_bottom = -14
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 10)
	_body.add_child(col)
	col.add_child(_logo())
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(gap)
	var strip := HBoxContainer.new()
	strip.alignment = BoxContainer.ALIGNMENT_CENTER
	strip.add_theme_constant_override("separation", 10)
	col.add_child(strip)
	for i in profile.loadout.size():
		strip.add_child(_loadout_slot(i, func(): _go_to_slot(i)))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	col.add_child(row)
	row.add_child(_button("Change loadout", func(): open("loadout"), 20, Vector2(230, 58)))
	var play := _button("PLAY", func(): play_pressed.emit(), 34, Vector2(280, 74))
	play.add_theme_stylebox_override("normal", _style(Color("a8322c"), GILT, 4))
	play.add_theme_stylebox_override("hover", _style(Color("c9423a"), GILT.lightened(0.3), 4))
	row.add_child(play)
	row.add_child(_button("Art studio", func(): studio_pressed.emit(), 20, Vector2(230, 58)))
	if not profile.all_free():
		row.add_child(_button("Buy families", func(): open("shop"), 20, Vector2(230, 58)))
	var foot := _label("Version %s   -   %d matches, %d wins" % [ProjectSettings.get_setting("application/config/version", "dev"), profile.matches, profile.wins], 13, CREAM)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(foot)
	var corner := HBoxContainer.new()
	corner.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	corner.offset_top = 12
	corner.offset_right = -14
	corner.add_theme_constant_override("separation", 10)
	corner.add_child(_paint_badge())
	corner.add_child(_button("Options", func(): options_pressed.emit(), 15, Vector2(90, 40)))
	corner.add_child(_button("Quit", func(): get_tree().quit(), 15, Vector2(70, 40)))
	_body.add_child(corner)
	_focus_later.call_deferred(play.get_instance_id())


## By id: the page may be rebuilt before the deferred call runs.
func _focus_later(id: int) -> void:
	var b := instance_from_id(id) as Control
	if b != null and b.is_inside_tree():
		b.grab_focus()


## The logo picture when there is one, else the name on a brush stroke.
func _logo() -> Control:
	var box := Control.new()
	box.custom_minimum_size = Vector2(0, 150)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var art := _picture("logo")
	var stroke := art if art != null else _picture("logo_stroke")
	if stroke != null:
		var t := TextureRect.new()
		t.texture = stroke
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(t)
	if art == null:
		var l := _label(presentation.title(), 76, Color.WHITE)
		l.add_theme_constant_override("outline_size", 18)
		l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		box.add_child(l)
	return box


func _go_to_slot(i: int) -> void:
	_slot = i
	open("loadout")


## A framed slot with the family's first troop, for the title page and the
## top of the loadout page.
func _loadout_slot(i: int, on_press: Callable, picked: bool = false) -> Button:
	var f: String = profile.loadout[i]
	var b := Button.new()
	b.custom_minimum_size = Vector2(150, 122)
	b.pressed.connect(on_press)
	b.tooltip_text = presentation.family_style(f)
	for st in ["normal", "hover", "pressed"]:
		var dark: Color = presentation.family_color(f).darkened(0.62 if st == "normal" else 0.5)
		b.add_theme_stylebox_override(st, _style(dark, Color.WHITE if picked else GILT, 5 if picked else 3))
	var v := _fill(b)
	v.add_child(_icon(_first_troop(f), presentation.family_color(f), Vector2(84, 80)))
	v.add_child(_centered(presentation.family_name(f), 17, CREAM))
	return b


# --- family pages ---------------------------------------------------------------

func _build_families() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.06, 0.04, 0.05, 0.72)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_body.add_child(shade)
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["offset_left", "offset_top"]:
		col.set(side, 24)
	for side in ["offset_right", "offset_bottom"]:
		col.set(side, -24)
	col.add_theme_constant_override("separation", 12)
	_body.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	col.add_child(head)
	if page != "first":
		head.add_child(_button("Back", _back, 18, Vector2(100, 46)))
	var titles := {"shop": "Buy families", "loadout": "Your loadout", "first": "Welcome! Pick a family to keep"}
	head.add_child(_label(titles[page], 32, Color.WHITE))
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(space)
	if page == "shop":
		head.add_child(_button("Change loadout", func(): open("loadout", _outside), 16, Vector2(160, 46)))
	elif page == "loadout" and not _outside and not profile.all_free():
		head.add_child(_button("Buy families", func(): open("shop"), 16, Vector2(160, 46)))
	head.add_child(_paint_badge())
	col.add_child(_label(_hint(), 16, CREAM))
	if page == "loadout":
		var slots := HBoxContainer.new()
		slots.add_theme_constant_override("separation", 12)
		col.add_child(slots)
		for i in profile.loadout.size():
			slots.add_child(_loadout_slot(i, func(): _pick_slot(i), i == _slot))
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 16)
	col.add_child(split)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	split.add_child(scroll)
	var grid := HFlowContainer.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(grid)
	var list := _listed()
	for f in list:
		grid.add_child(_family_card(f))
	if list.is_empty():
		grid.add_child(_label("You own every family. More are on the way!", 20, CREAM))
	split.add_child(_details(_shown))


func _hint() -> String:
	match page:
		"shop":
			return "Every finished match earns Paint, win or lose. Spend it on new families."
		"first":
			return "Everyone starts with %s. Choose one more for free; you can buy the rest with Paint." % _and_list(catalog.progression["starters"])
	var hint := "You bring %d families to a battle. Click a slot, then the family to put in it." % profile.loadout.size()
	return "Test build: every family is free. " + hint if profile.all_free() else hint


func _and_list(fams: Array) -> String:
	var names: Array = fams.map(func(f): return presentation.family_name(f))
	return ", ".join(names.slice(0, -1)) + " and " + str(names[-1])


func _listed() -> Array:
	match page:
		"shop":
			return profile.for_sale()
		"first":
			return profile.first_pick_options()
	return profile.owned()


func _back() -> void:
	if _outside:
		visible = false
		closed.emit()
	else:
		open("home")


func _pick_slot(i: int) -> void:
	_slot = i
	_shown = str(profile.loadout[i])
	refresh()


func _family_card(f: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = CARD_SIZE
	b.clip_contents = true
	var col: Color = presentation.family_color(f)
	var on := f == _shown
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, _style(col.darkened(0.66 if st == "normal" else 0.55), Color.WHITE if on else col, 4 if on else 2))
	b.pressed.connect(func(): _on_card(f))
	var v := _fill(b)
	v.add_child(_centered(presentation.family_name(f), 20, Color.WHITE))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(row)
	var tree := _branches(f)
	var show: Array = [tree["root"]]
	for line in tree["lines"]:
		show.append(line[mini(1, line.size() - 1)])
	if _is_mine(f):
		# My own family: the first creature of each role.
		show = catalog.drawn_lines().map(func(l): return l["units"][0])
	for uid in show.slice(0, 4):
		row.add_child(_icon(uid, col, Vector2(58 if show.size() < 4 else 43, 76)))
	if page == "loadout":
		var at: int = profile.loadout.find(f)
		v.add_child(_centered("In slot %d" % (at + 1) if at >= 0 else "Owned", 15, CREAM))
	elif page == "first":
		v.add_child(_centered("Free", 17, PAINT_COLOR))
	else:
		v.add_child(_price_tag(profile.price(f)))
	return b


func _on_card(f: String) -> void:
	_shown = f
	if page == "loadout" and profile.loadout[_slot] != f:
		profile.set_slot(_slot, f)
		loadout_changed.emit(profile.loadout)
	refresh()


func _details(f: String) -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(470, 0)
	panel.add_theme_stylebox_override("panel", _style(Color(INSET, 0.94), presentation.family_color(f), 3, 12))
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	panel.add_child(outer)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 5)
	scroll.add_child(v)
	v.add_child(_label(presentation.family_name(f), 26, presentation.family_color(f).lightened(0.35)))
	v.add_child(_wrapped(presentation.family_style(f), 16, GILT.lightened(0.3)))
	v.add_child(_wrapped(presentation.family_blurb(f), 14, Color(0.92, 0.9, 0.86)))
	for bid in _own_buildings(f):
		v.add_child(_label(presentation.building_name(bid), 15, GILT.lightened(0.15)))
		for line in _lines(catalog.buildings[bid]):
			v.add_child(_tree_row(line, presentation.family_color(f)))
	v.add_child(_wrapped("Every painting upgrades to tier %d. The tiers in between make its troops tougher." % (catalog.buildings[_own_buildings(f)[0]]["upgrades"].size() + 1), 13, Color(0.8, 0.86, 0.95)))
	var extra: Array = []
	for bid in catalog.buildings:
		var b: Dictionary = catalog.buildings[bid]
		if b["families"].size() > 1 and b["families"].has(f):
			var other: Array = b["families"].filter(func(x): return x != f)
			extra.append("%s (with %s)" % [presentation.building_name(bid), _name_list(other)])
	if not extra.is_empty():
		v.add_child(_wrapped("Combo paintings: " + ", ".join(extra), 13, Color(0.8, 0.86, 0.95)))
	var act := _action(f)
	if act != null:
		outer.add_child(act)
	return panel


func _name_list(fams: Array) -> String:
	return " + ".join(fams.map(func(x): return presentation.family_name(x)))


## The button under the details: buy it, take it for free, or nothing.
func _action(f: String) -> Button:
	if page == "first":
		return _button("Keep %s" % presentation.family_name(f), func(): _take_first(f), 22, Vector2(0, 58))
	if _is_mine(f):
		return _button("Draw it in the art studio", func(): studio_pressed.emit(), 20, Vector2(0, 50))
	if page == "shop" and not profile.owns(f):
		var cost: int = profile.price(f)
		var short: int = cost - profile.paint
		var b := _button("Buy for %d Paint" % cost if short <= 0 else "%d more Paint needed" % short, func(): _buy(f), 22, Vector2(0, 58))
		b.disabled = short > 0
		return b
	return null


func _take_first(f: String) -> void:
	if profile.pick_first(f):
		open("loadout")
		_shown = f
		refresh()


func _buy(f: String) -> void:
	if profile.buy(f):
		open("loadout", _outside)
		_shown = f
		refresh()


func _is_mine(f: String) -> bool:
	return catalog.progression["player_made"].has(f)


## The family's own paintings: troops first, then siege.
func _own_buildings(f: String) -> Array:
	var out: Array = []
	for cls in ["basic", "advanced"]:
		for bid in catalog.buildings:
			var b: Dictionary = catalog.buildings[bid]
			if b["class"] == cls and b["families"] == [f]:
				out.append(bid)
	return out


## Every way through a painting's tree, as lists of unit ids.
func _lines(b: Dictionary) -> Array:
	var out: Array = []
	var open_lines: Array = [[b["root"]]]
	while not open_lines.is_empty():
		var line: Array = open_lines.pop_front()
		var next: Array = b["tree"].get(line[-1], [])
		if next.is_empty():
			out.append(line)
		for uid in next:
			open_lines.append(line + [uid])
	return out


func _branches(f: String) -> Dictionary:
	var b: Dictionary = catalog.buildings[_own_buildings(f)[0]]
	return {"root": b["root"], "lines": _lines(b)}


func _first_troop(f: String) -> String:
	return str(catalog.buildings[_own_buildings(f)[0]]["root"])


func _tree_row(line: Array, col: Color) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	for uid in line:
		var cell := VBoxContainer.new()
		cell.custom_minimum_size.x = 104
		cell.add_theme_constant_override("separation", 0)
		cell.add_child(_icon(uid, col, Vector2(48, 48)))
		var l := _centered(presentation.unit_name(uid), 12, Color.WHITE)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cell.add_child(l)
		cell.add_child(_centered("Tier %d" % int(catalog.units[uid]["tier"]), 11, GILT))
		row.add_child(cell)
	return row


# --- pieces ---------------------------------------------------------------------

func _picture(slot: String) -> Texture2D:
	var path: String = presentation.menu_art(slot)
	return load(path) as Texture2D if path != "" and ResourceLoader.exists(path) else null


func _paint_badge() -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style(Color(INSET, 0.88), GILT, 2, 6))
	p.add_child(_price_tag(profile.paint, 22))
	p.tooltip_text = "Paint: earned by playing, spent on families"
	return p


func _price_tag(amount: int, size: int = 17) -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex := _picture("paint")
	if tex != null:
		row.add_child(_texture(tex, Vector2(size + 8, size + 8)))
	row.add_child(_label(str(amount) if tex != null else "%d Paint" % amount, size, PAINT_COLOR))
	return row


func _icon(uid: String, col: Color, size: Vector2) -> TextureRect:
	return _texture(sprites.unit_icon(uid, col), size)


func _texture(tex: Texture2D, size: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.custom_minimum_size = size
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## A column filling a button, ignoring the mouse so the button gets it.
func _fill(b: Button) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_top = 6
	v.offset_bottom = -6
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	return v


func _button(text: String, on_press: Callable, size: int, min_size: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", size)
	b.pressed.connect(on_press)
	return b


func _label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.04))
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _centered(text: String, size: int, col: Color) -> Label:
	var l := _label(text, size, col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _wrapped(text: String, size: int, col: Color) -> Label:
	var l := _label(text, size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func _style(bg: Color, border: Color, width: int, pad: int = 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(pad)
	return sb
