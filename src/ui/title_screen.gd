## Title screen and family menus: Play, change the loadout, buy families
## with Paint, and the free family of the first launch (Mike, Dec 21).
## It only edits the player's Profile; main.gd decides what Play opens.
extends Control

const Words := preload("res://src/text/words.gd")
const Profile := preload("res://src/ui/profile.gd")
const TrophyPage := preload("res://src/ui/trophy_page.gd")
const Sprites := preload("res://src/ui/sprites.gd")
const HudIcon := preload("res://src/ui/hud_icon.gd")

signal play_pressed
signal tutorial_pressed
signal loadout_changed(families: Array)
signal studio_pressed
## Draw this family of mine.
signal family_studio_pressed(family: String)
## Start another family of my own.
signal new_family_pressed
## Paint my own Artist.
signal artist_studio_pressed
## A skin of this kind was bought, or my pick changed.
signal skins_changed(kind: String)
signal options_pressed
signal language_picked(code: String)
signal volume_pressed
## Back from a page that was opened from somewhere else (the lobby).
signal closed

const WOOD := Color("3b2a1d")
const GILT := Color("c9a24a")
const INSET := Color("17140f")
const CREAM := Color(1, 0.93, 0.78)
const PAINT_COLOR := Color("ff8fc0")
## Pages that sell one kind of skin (catalog.skins). A new kind needs an entry
## here and its names and pictures in _skin_look.
const SKIN_PAGES := {
	"map_skins": {"kind": "map", "title": "Map skins",
		"hint": "A skin repaints the battlefield and changes nothing else. Your pick is what you play on alone, and your vote when you play with others."},
	"artist_skins": {"kind": "artist", "title": "Artist skins",
		"hint": "How your Artist looks to everyone in the match. Paint your own for free, or wear a ready-made one. Looks only."},
}
const TROPHY_PAGES := {"achievements": "Achievements", "mastery": "Family mastery"}
const CARD_SIZE := Vector2(196, 176)

var catalog: RefCounted
var presentation: RefCounted
var profile: RefCounted
var sprites: RefCounted
## "home", "loadout", "shop", "first", "language" or a page of SKIN_PAGES or
## TROPHY_PAGES.
var page := "home"
## Why the language can't be changed right now, or "" (main.gd sets it).
var language_locked := func() -> String: return ""
var _outside := false       # opened from the lobby: Back closes the screen
var _slot := 0              # loadout slot the next family goes into
var _shown := ""            # family in the details panel
## Whether the player has drawn an Artist of their own (main.gd keeps it).
var artist_painted := false
var _skin := ""             # skin in the details panel
var _body: Control
var _list: ScrollContainer  # the page's list of cards, if it has one
var _list_at := -1          # where a list just built is still going, else -1
## The title page's top left corner, for the party (party_ui.gd fills it).
var party_corner := PanelContainer.new()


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
	party_corner.position = Vector2(12, 12)
	party_corner.custom_minimum_size.x = 226
	party_corner.add_theme_stylebox_override("panel", _style(Color(INSET, 0.88), GILT.darkened(0.25), 2, 8))
	add_child(party_corner)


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
	if SKIN_PAGES.has(page):
		var kind: String = SKIN_PAGES[page]["kind"]
		_skin = profile.chosen_skin(kind) if profile.chosen_skin(kind) != "" else catalog.default_skin(kind)
	visible = true
	_list = null  # a page just opened starts at the top
	_list_at = -1
	refresh()


## Build the page again. Its list stays where the player scrolled it.
func refresh() -> void:
	# Built twice in one go, the list in between never got its places.
	if _list != null and _list_at < 0:
		_list_at = _list.scroll_vertical
	_list = null
	if _body != null:
		remove_child(_body)
		_body.queue_free()
	_body = Control.new()
	_body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_body)
	party_corner.visible = page == "home"
	party_corner.move_to_front()
	match page:
		"shop", "loadout", "first":
			_build_families()
		"language":
			_build_languages()
		_:
			if SKIN_PAGES.has(page):
				_build_skins()
			elif TROPHY_PAGES.has(page):
				_build_trophies()
			else:
				_build_home()
	if _list != null and _list_at > 0 and is_inside_tree():
		_scroll_back(_list, _list_at)
	else:
		_list_at = -1


## Scroll a list that was just built. Its cards get their places in several
## steps before the next picture, so this tries again each time the list grows.
func _scroll_back(list: ScrollContainer, to: int) -> void:
	var bar := list.get_v_scroll_bar()
	var again := func(): list.scroll_vertical = to
	bar.changed.connect(again)
	await get_tree().process_frame
	if is_instance_valid(bar):
		bar.changed.disconnect(again)
	if list == _list:
		_list_at = -1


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
	# Someone who has never played is pointed at the tutorial first.
	var fresh: bool = profile.is_new()
	var learn := _button(Words.t("New here?\nPlay the tutorial") if fresh else Words.t("Tutorial"), func(): tutorial_pressed.emit(), 20, Vector2(230, 74 if fresh else 58))
	learn.tooltip_text = Words.t("A short match that shows you painting, upgrading and heroes.")
	if fresh:
		learn.add_theme_stylebox_override("normal", _style(Color("2f7a3a"), GILT, 4))
		learn.add_theme_stylebox_override("hover", _style(Color("3c9649"), GILT.lightened(0.3), 4))
	row.add_child(learn)
	row.add_child(_button(Words.t("Change loadout"), func(): open("loadout"), 20, Vector2(230, 58)))
	var play := _button(Words.t("PLAY"), func(): play_pressed.emit(), 34, Vector2(280, 74))
	play.add_theme_stylebox_override("normal", _style(Color("a8322c"), GILT, 4))
	play.add_theme_stylebox_override("hover", _style(Color("c9423a"), GILT.lightened(0.3), 4))
	row.add_child(play)
	row.add_child(_button(Words.t("Art studio"), func(): studio_pressed.emit(), 20, Vector2(230, 58)))
	if profile.all_free():
		row.add_child(_button(Words.t("Skins"), func(): open("artist_skins"), 20, Vector2(230, 58)))
	else:
		row.add_child(_button(Words.t("Paint shop"), func(): open("shop"), 20, Vector2(230, 58)))
	var foot := _label(Words.t("Version %s   -   %d matches, %d wins", [ProjectSettings.get_setting("application/config/version", "dev"), profile.matches, profile.wins]), 13, CREAM)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(foot)
	var corner := HBoxContainer.new()
	corner.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	corner.offset_top = 12
	corner.offset_right = -14
	corner.add_theme_constant_override("separation", 10)
	corner.add_child(_language_button())
	corner.add_child(_paint_badge())
	corner.add_child(_button(Words.t("Achievements"), func(): open("achievements"), 15, Vector2(120, 40)))
	var volume := _button("", func(): volume_pressed.emit(), 15, Vector2(44, 40))
	volume.tooltip_text = Words.t("Volume")
	var speaker := HudIcon.new("sound", 26)
	speaker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	volume.add_child(speaker)
	corner.add_child(volume)
	corner.add_child(_button(Words.t("Options"), func(): options_pressed.emit(), 15, Vector2(90, 40)))
	corner.add_child(_button(Words.t("Quit"), func(): get_tree().quit(), 15, Vector2(70, 40)))
	_body.add_child(corner)
	_focus_later.call_deferred((learn if fresh else play).get_instance_id())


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
	v.add_child(_one_line(presentation.family_name(f), 17, CREAM))
	return b


# --- family pages ---------------------------------------------------------------

## The shade, margins, Back button and title that family and skin pages share.
## Returns the column to fill; its first child is the head row.
func _page_frame(text: String) -> VBoxContainer:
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
		head.add_child(_button(Words.t("Back"), _back, 18, Vector2(100, 46)))
	head.add_child(_label(text, 32, Color.WHITE))
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(space)
	if page == "first":
		head.add_child(_language_button())
	return col


# --- languages ------------------------------------------------------------------

## A globe and the language in use by its own name, so that people find it
## without reading the language the game happens to be in.
func _language_button() -> Button:
	var b := _button("       " + Words.LANGUAGES[Words.language]["name"], func(): open("language"), 15, Vector2(110, 40))
	b.tooltip_text = "Language" if Words.language == "en" else "%s / Language" % Words.t("Language")
	var globe := HudIcon.new("globe", 26)
	globe.position = Vector2(8, 7)
	b.add_child(globe)
	return b


## One big button per language, each in its own words.
func _build_languages() -> void:
	var col := _page_frame(Words.t("Language"))
	var globe := HudIcon.new("globe", 40)
	col.get_child(0).add_child(globe)
	col.get_child(0).move_child(globe, 1)
	var why: String = language_locked.call()
	if why != "":
		col.add_child(_label(why, 18, CREAM))
	var middle := CenterContainer.new()
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(middle)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 14)
	middle.add_child(grid)
	for code in Words.LANGUAGES:
		var b := _button(Words.LANGUAGES[code]["name"], func(): _pick_language(code), 26, Vector2(360, 72))
		if code == Words.language:
			b.add_theme_stylebox_override("normal", _style(GILT, GILT.lightened(0.35), 3))
			b.add_theme_stylebox_override("hover", _style(GILT.lightened(0.12), GILT.lightened(0.35), 3))
			b.add_theme_color_override("font_color", Color("1d140d"))
			b.add_theme_color_override("font_hover_color", Color("1d140d"))
		b.disabled = why != "" and code != Words.language
		grid.add_child(b)


func _pick_language(code: String) -> void:
	if code == Words.language:
		_back()
	else:
		language_picked.emit(code)


func _build_families() -> void:
	var titles := {"shop": Words.t("Paint shop"), "loadout": Words.t("Your loadout"), "first": Words.t("Welcome! Pick a family to keep")}
	var col := _page_frame(titles[page])
	var head := col.get_child(0)
	if page == "shop":
		_shop_tabs(head)
		head.add_child(_button(Words.t("Change loadout"), func(): open("loadout", _outside), 16, Vector2(160, 46)))
	elif page == "loadout" and not _outside and not profile.all_free():
		head.add_child(_button(Words.t("Buy families"), func(): open("shop"), 16, Vector2(160, 46)))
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
	_list = scroll
	var lists := VBoxContainer.new()
	lists.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lists.add_theme_constant_override("separation", 8)
	scroll.add_child(lists)
	var list := _listed()
	if page == "loadout":
		# My own on top, so they never get lost among the others.
		lists.add_child(_label(Words.t("Your own families"), 18, CREAM))
		var own := _card_grid(lists)
		for f in profile.mine:
			own.add_child(_family_card(f))
		if profile.mine.size() < catalog.progression["player_made"].size():
			own.add_child(_new_card())
		lists.add_child(_label(Words.t("Ready-made families"), 18, CREAM))
		list = list.filter(func(f): return not _is_mine(f))
	var grid := _card_grid(lists)
	for f in list:
		grid.add_child(_family_card(f))
	if list.is_empty():
		grid.add_child(_label(Words.t("You own every family. More are on the way!"), 20, CREAM))
	split.add_child(_details(_shown))


func _card_grid(into: Control) -> Control:
	var grid := HFlowContainer.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	into.add_child(grid)
	return grid


## The card that starts another family of my own.
func _new_card() -> Button:
	var b := _button(Words.t("+\nNew family"), func(): new_family_pressed.emit(), 20, CARD_SIZE)
	b.tooltip_text = Words.t("Start another family in the art studio. It takes the picked slot; the family there now stays yours.")
	return b


## Bring a family in the picked slot.
func put_in_slot(f: String) -> void:
	if profile.set_slot(_slot, f):
		loadout_changed.emit(profile.loadout)


## Whether this page was opened from the lobby.
func is_from_outside() -> bool:
	return _outside


func _hint() -> String:
	match page:
		"shop":
			return Words.t("Every finished match earns Paint, win or lose. Spend it on new families and skins.")
		"first":
			return Words.t("Everyone starts with %s. Choose one more for free; you can buy the rest with Paint.", _and_list(catalog.progression["starters"]))
	var hint := Words.t("You bring %d families to a battle. Click a slot, then the family to put in it.", profile.loadout.size())
	return Words.t("Test build: every family is free. ") + hint if profile.all_free() else hint


func _and_list(fams: Array) -> String:
	var names: Array = fams.map(func(f): return presentation.family_name(f))
	return ", ".join(names.slice(0, -1)) + Words.t(" and ") + str(names[-1])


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
	v.add_child(_one_line(presentation.family_name(f), 20, Color.WHITE))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(row)
	# The first creature of each role.
	for bid in _own_buildings(f):
		row.add_child(_icon(catalog.buildings[bid]["root"], col, Vector2(43, 76)))
	if page == "loadout":
		var at: int = profile.loadout.find(f)
		v.add_child(_centered(Words.t("In slot %d", (at + 1)) if at >= 0 else Words.t("Owned"), 15, CREAM))
	elif page == "first":
		v.add_child(_centered(Words.t("Free"), 17, PAINT_COLOR))
	else:
		v.add_child(_price_tag(profile.price(f)))
	return b


func _on_card(f: String) -> void:
	_shown = f
	if page == "loadout" and profile.loadout[_slot] != f:
		put_in_slot(f)
	refresh()


## Everything about a family; `with_action` adds this page's button for it.
func _details(f: String, with_action: bool = true) -> Control:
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
	if catalog.matchups.has(f):
		_add_matchup(v, f)
	var known: int = profile.trophies.level(f)
	var next := TrophyPage.next_reward(catalog, presentation, known)
	v.add_child(_wrapped("%s%s" % [Words.t("Mastery %d, %s.", [known, presentation.mastery(known)["name"]]) if known > 0 else Words.t("Mastery not started."), " %s." % next if next != "" else ""], 14, CREAM))
	for bid in _own_buildings(f):
		var job: Dictionary = presentation.job(catalog.buildings[bid]["role"])
		v.add_child(_label("%s: %s" % [job["name"], presentation.building_name(bid)], 15, GILT.lightened(0.15)))
		v.add_child(_tree_row(catalog.line_of(bid), presentation.family_color(f)))
	if catalog.signatures.has(f):
		var ab: Dictionary = catalog.abilities[catalog.signatures[f][0]]
		v.add_child(_wrapped(Words.t("Ability: %s, %s. Owning this family unlocks it for your own drawn creatures.", [
			presentation.ability_name(ab["id"]), presentation.ability_kind(str(ab.get("stat", ab["kind"])))["hint"]]), 14, Color(0.8, 0.86, 0.95)))
	v.add_child(_label(Words.t("Heroes: %s", presentation.building_name(catalog.hero_building())), 15, GILT.lightened(0.15)))
	v.add_child(_tree_row(catalog.heroes_of([f]), presentation.family_color(f)))
	v.add_child(_wrapped(Words.t("Every painting upgrades to tier %d. The tiers in between make its troops tougher.", (catalog.buildings[_own_buildings(f)[0]]["upgrades"].size() + 1)), 13, Color(0.8, 0.86, 0.95)))
	var act := _action(f) if with_action else null
	if act != null:
		outer.add_child(act)
	return panel


## What the family is, whom it is strong against and who has an answer to it.
func _add_matchup(v: VBoxContainer, f: String) -> void:
	var kind: String = catalog.matchups[f]
	var known: Dictionary = presentation.matchup(kind)
	v.add_child(_wrapped("%s: %s" % [known["name"], known["hint"]], 15, Color.WHITE))
	# With a number where only some of its creatures are.
	var crew: int = catalog.crew_size([f])
	var prey: Array = catalog.counter_counts([f], []).map(func(row): return presentation.mark(row["mark"]) + ("" if row["units"] == crew else " (%d/%d)" % [row["units"], crew]))
	if catalog.tags.has(f):
		var mine: Dictionary = presentation.tag(catalog.tags[f])
		v.add_child(_wrapped("%s: %s" % [mine["name"], mine["hint"]], 15, Color.WHITE))
	for m in catalog.family_materials.get(f, []):
		var stuff: Dictionary = presentation.tag(m)
		v.add_child(_wrapped("%s: %s" % [stuff["name"], stuff["hint"]], 15, Color.WHITE))
	var element: String = catalog.family_elements.get(f, "")
	if element != "":
		var what: Dictionary = presentation.element(element)
		var hurt: Array = [presentation.tag(catalog.elements[element])["name"]] if catalog.elements[element] != "" else []
		hurt.append_array(catalog.materials.get(element, []).map(func(m): return presentation.material(m)))
		v.add_child(_wrapped(Words.t("Element: %s. Its abilities do %d%% more damage to %s.", [what["name"], catalog.element_bonus, ", ".join(hurt)]), 15, Color(str(what["color"]))))
	var good: Color = presentation.good_color().lightened(0.3)
	v.add_child(_wrapped(Words.t("Strong against: %s. Hits them %d%% harder.", [", ".join(prey), catalog.matchup_bonus]), 15, good))
	if catalog.smites(f) != "":
		v.add_child(_wrapped(Words.t("Strong against: %s (%s). Its Support helps every friend nearby.", [presentation.tag(catalog.smites(f))["name"], _names_of(catalog.families.filter(func(o): return catalog.tags.get(o, "") == catalog.smites(f)))]), 15, good))
	var spared: Array = catalog.spared_from(catalog.family_made_of(f)).map(func(e): return presentation.material(e))
	if not spared.is_empty():
		v.add_child(_wrapped(Words.t("Takes no extra damage from: %s.", ", ".join(spared)), 15, good))
	# By name, those it wins and loses against once both sides are counted, and
	# those where only some creatures of the two families do.
	var bad: Color = presentation.bad_color().lightened(0.35)
	var led := func(ok: Callable) -> Array: return catalog.families.filter(func(o): return ok.call(catalog.family_lead(f, o)))
	v.add_child(_wrapped(Words.t("Beats: %s", _names_of(led.call(func(n): return n == 100))), 14, good))
	var partly: Array = led.call(func(n): return n > 0 and n < 100)
	if not partly.is_empty():
		v.add_child(_wrapped(Words.t("Beats in part: %s", _names_of(partly)), 14, good))
	v.add_child(_wrapped(Words.t("Weak against: %s", _names_of(led.call(func(n): return n == -100))), 14, bad))
	partly = led.call(func(n): return n < 0 and n > -100)
	if not partly.is_empty():
		v.add_child(_wrapped(Words.t("Weak in part against: %s", _names_of(partly)), 14, bad))


func _names_of(fams: Array) -> String:
	return ", ".join(fams.map(func(o): return presentation.family_name(o)))


## The button under the details: buy it, take it for free, or nothing.
func _action(f: String) -> Button:
	if page == "first":
		return _button(Words.t("Keep %s", presentation.family_name(f)), func(): _take_first(f), 22, Vector2(0, 58))
	if _is_mine(f):
		return _button(Words.t("Draw it in the art studio"), func(): family_studio_pressed.emit(f), 20, Vector2(0, 50))
	if page == "shop" and not profile.owns(f):
		var cost: int = profile.price(f)
		var short: int = cost - profile.paint
		var b := _button(Words.t("Buy for %d Paint", cost) if short <= 0 else Words.t("%d more Paint needed", short), func(): _buy(f), 22, Vector2(0, 58))
		b.disabled = short > 0
		return b
	return null


func _take_first(f: String) -> void:
	if profile.pick_first(f):
		loadout_changed.emit(profile.loadout)
		open("loadout")
		_shown = f
		refresh()


func _buy(f: String) -> void:
	if profile.buy(f):
		loadout_changed.emit(profile.loadout)
		open("loadout", _outside)
		_shown = f
		refresh()


func _is_mine(f: String) -> bool:
	return catalog.progression["player_made"].has(f)


## The family's four paintings, by role.
func _own_buildings(f: String) -> Array:
	return catalog.ROLES.map(func(role): return catalog.painting_of(f, role))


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
		var r: Dictionary = catalog.assaults["heroes"]["roster"].get(uid, {})
		cell.add_child(_centered(Words.t("Tier %d", int(catalog.units[uid]["tier"])) if r.is_empty() else Words.t(str(r["side"]).capitalize()), 11, GILT))
		for m in catalog.material_tags(uid):
			cell.add_child(_centered(presentation.material(m), 11, CREAM))
		row.add_child(cell)
	return row


# --- achievements and mastery ---------------------------------------------------

func _build_trophies() -> void:
	var col := _page_frame(Words.t(TROPHY_PAGES[page]))
	var head := col.get_child(0)
	for p in TROPHY_PAGES:
		var b := _button(Words.t(TROPHY_PAGES[p]), func(): open(p, _outside), 16, Vector2(150, 46))
		b.disabled = p == page
		head.add_child(b)
	head.add_child(_paint_badge())
	TrophyPage.fill(self, col)


# --- skins ----------------------------------------------------------------------

## Name, blurb and picture of a skin.
func _skin_look(kind: String, id: String) -> Dictionary:
	match kind:
		"map":
			return {"name": presentation.skin_name(id), "blurb": str(presentation.skin(id).get("blurb", "")), "picture": presentation.skin_art(id, "preview")}
		"artist":
			var look: Dictionary = presentation.artist_skin(id)
			return {"name": look.get("name", id.capitalize()), "blurb": look.get("blurb", ""), "picture": sprites.artist_picture(id),
				"family": look.get("family", "")}
	return {"name": id.capitalize(), "blurb": "", "picture": null}


## Buttons to the pages of the shop: families, then each kind of skin. In a
## test build, where every family is free, only the skins.
func _shop_tabs(head: Control) -> void:
	var tabs := {} if profile.all_free() else {"shop": Words.t("Families")}
	for p in SKIN_PAGES:
		tabs[p] = Words.t(SKIN_PAGES[p]["title"])
	for p in tabs:
		if tabs.size() > 1:
			var b := _button(tabs[p], func(): open(p, _outside), 16, Vector2(130, 46))
			b.disabled = p == page
			head.add_child(b)


func _build_skins() -> void:
	var kind: String = SKIN_PAGES[page]["kind"]
	var col := _page_frame(Words.t(SKIN_PAGES[page]["title"]) if profile.all_free() else Words.t("Paint shop"))
	var head := col.get_child(0)
	_shop_tabs(head)
	head.add_child(_paint_badge())
	col.add_child(_wrapped((Words.t("Test build: every skin is free. ") if profile.all_free() else "") + Words.t(SKIN_PAGES[page]["hint"]), 16, CREAM))
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 16)
	col.add_child(split)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	split.add_child(scroll)
	_list = scroll
	var grid := HFlowContainer.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(grid)
	for id in catalog.skins(kind):
		grid.add_child(_skin_card(kind, id))
	split.add_child(_skin_details(kind, _skin))


func _skin_card(kind: String, id: String) -> Button:
	var b := Button.new()
	var look := _skin_look(kind, id)
	b.custom_minimum_size = Vector2(250, 200)
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, _style(INSET.lightened(0.0 if st == "normal" else 0.1), Color.WHITE if id == _skin else GILT, 4 if id == _skin else 2))
	b.pressed.connect(func():
		_skin = id
		refresh())
	var v := _fill(b)
	v.add_child(_texture(look["picture"], Vector2(232, 124)))
	v.add_child(_centered(look["name"], 18, Color.WHITE))
	if not profile.owns_skin(kind, id):
		v.add_child(_price_tag(profile.skin_price(kind, id)))
	else:
		v.add_child(_centered(Words.t("Your pick") if id == _worn(kind) else Words.t("Owned"), 15, PAINT_COLOR if id == _worn(kind) else CREAM))
	return b


func _skin_details(kind: String, id: String) -> Control:
	var look := _skin_look(kind, id)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(470, 0)
	panel.add_theme_stylebox_override("panel", _style(Color(INSET, 0.94), GILT, 3, 12))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	v.add_child(_label(look["name"], 26, GILT.lightened(0.35)))
	if look.get("family", "") != "":
		var f: String = look["family"]
		v.add_child(_label(Words.t("The %s family's Artist", presentation.family_name(f)), 16, presentation.family_color(f).lightened(0.3)))
	v.add_child(_texture(look["picture"], Vector2(440, 250)))
	var blurb := _wrapped(look["blurb"], 16, Color(0.92, 0.9, 0.86))
	blurb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(blurb)
	if not profile.owns_skin(kind, id):
		var short: int = profile.skin_price(kind, id) - profile.paint
		var buy := _button(Words.t("Buy for %d Paint", profile.skin_price(kind, id)) if short <= 0 else Words.t("%d more Paint needed", short), func(): _buy_skin(kind, id), 22, Vector2(0, 58))
		buy.disabled = short > 0
		v.add_child(buy)
	elif kind == "artist":
		var own: bool = id == Sprites.OWN_SKIN
		if own:
			v.add_child(_button(Words.t("Change it in the art studio") if artist_painted else Words.t("Paint my Artist"), func(): artist_studio_pressed.emit(), 20, Vector2(0, 50)))
		if not own or artist_painted:
			var worn: bool = id == _worn(kind)
			var wear := _button(Words.t("Wearing it") if worn else Words.t("Wear it"), func(): _pick_skin(kind, id), 22, Vector2(0, 58))
			wear.disabled = worn
			v.add_child(wear)
	else:
		var mine: bool = id == profile.chosen_skin(kind)
		v.add_child(_button(Words.t("Your pick (click to clear)") if mine else Words.t("Make it my pick"), func(): _pick_skin(kind, "" if mine else id), 22, Vector2(0, 58)))
	return panel


## The skin in use. An Artist always wears one; a map vote may be empty.
func _worn(kind: String) -> String:
	var id: String = profile.chosen_skin(kind)
	return catalog.default_skin(kind) if kind == "artist" and (id == "" or id == Sprites.OWN_SKIN and not artist_painted) else id


func _buy_skin(kind: String, id: String) -> void:
	if profile.buy_skin(kind, id):
		_pick_skin(kind, id)


func _pick_skin(kind: String, id: String) -> void:
	profile.choose_skin(kind, id)
	skins_changed.emit(kind)
	refresh()


# --- pieces ---------------------------------------------------------------------

func _picture(slot: String) -> Texture2D:
	var path: String = presentation.menu_art(slot)
	return load(path) as Texture2D if path != "" and ResourceLoader.exists(path) else null


func _paint_badge() -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style(Color(INSET, 0.88), GILT, 2, 6))
	p.add_child(_price_tag(profile.paint, 22))
	p.tooltip_text = Words.t("Paint: earned by playing, spent on families and skins")
	return p


func _price_tag(amount: int, size: int = 17) -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex := _picture("paint")
	if tex != null:
		row.add_child(_texture(tex, Vector2(size + 8, size + 8)))
	row.add_child(_label(str(amount) if tex != null else Words.t("%d Paint", amount), size, PAINT_COLOR))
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


## A name a player typed may be too long for its card: it ends in dots there.
func _one_line(text: String, size: int, col: Color) -> Label:
	var l := _centered(text, size, col)
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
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
