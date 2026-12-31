## The family draft before a match (src/sim/draft.gd): both teams with what
## they picked on top, every family in a scrolling list on the left, the one
## you are looking at on the right. While others pick you can already choose
## your next family; it is taken the moment your turn comes. Shows the
## session's draft and sends picks, nothing more. Family cards and details are the title screen's.
extends Control

const Words := preload("res://src/text/words.gd")
const Look := preload("res://src/ui/title_screen.gd")

signal leave_pressed

var net: Node
var look: Control               # the title screen, for its pieces
## Picks the first free family at once (automated runs).
var auto := false
var _pool: Array = []           # what the cards show
var _cards: Dictionary = {}     # family -> {"button", "tag", "col"}
var _shown := ""                # family in the details panel
var _wish := ""                 # family for my next turn
var _asked := -1                # the turn I already sent a pick for
var _turn_label: Label
var _note: Label
var _clock: ProgressBar
var _teams: HBoxContainer
var _scroll: ScrollContainer
var _grid: GridContainer
## Lines of each color above the details.
const COUNT_ROWS := 2
var _counts: VBoxContainer
var _side: VBoxContainer
var _pick_button: Button


func setup(p_net: Node, p_look: Control) -> void:
	net = p_net
	look = p_look
	visible = false
	theme = Look.menu_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = Color("2a1e2e")
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 18)
	col.add_theme_constant_override("separation", 8)
	add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	col.add_child(head)
	head.add_child(look._button(Words.t("Leave"), func(): leave_pressed.emit(), 16, Vector2(90, 40)))
	_turn_label = look._label("", 28, Color.WHITE)
	head.add_child(_turn_label)
	_note = look._label("", 15, Look.CREAM)
	_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head.add_child(_note)
	_clock = ProgressBar.new()
	_clock.custom_minimum_size.y = 10
	_clock.show_percentage = false
	_clock.max_value = 1.0
	_clock.step = 0.0
	_clock.add_theme_stylebox_override("background", Look._style(Look.INSET, Look.GILT.darkened(0.5), 1, 0))
	_clock.add_theme_stylebox_override("fill", Look._style(Look.PAINT_COLOR, Look.PAINT_COLOR, 0, 0))
	col.add_child(_clock)
	_teams = HBoxContainer.new()
	_teams.add_theme_constant_override("separation", 12)
	col.add_child(_teams)
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 14)
	col.add_child(split)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	split.add_child(_scroll)
	_grid = GridContainer.new()
	_grid.columns = 5
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	_scroll.add_child(_grid)
	_side = VBoxContainer.new()
	_side.add_theme_constant_override("separation", 8)
	split.add_child(_side)
	_pick_button = look._button("", _on_pick_pressed, 22, Vector2(0, 58))


## The session's draft is new or moved on.
func show_draft() -> void:
	var d: RefCounted = net.draft
	if not visible or d.turn() == 0:
		_wish = ""
		_asked = -1
		_pool = []   # a new draft starts at the top of the list
		_note.text = Words.t("Alone there is no clock: take your time.") if d.turn_ms == 0 else Words.t("Click a family to read about it.")
	visible = true
	if _pool != d.pool:
		_build_cards()
	var me: int = net.draft_seat()
	if _wish != "" and d.taken_by(_wish) >= 0:
		if d.taken_by(_wish) != me:
			_note.text = Words.t("%s took %s.", [_name_of(d.taken_by(_wish)), look.presentation.family_name(_wish)])
		_wish = ""
	if auto and d.current() == me and _wish == "":
		_wish = d.untaken()[0]
	if _wish != "" and d.current() == me and _asked != d.turn():
		_ask_for(_wish)
		if net.draft != d or d.current() != me:
			return   # offline and on the host that was the whole pick, and the page is up to date
	_refresh()


func _ask_for(family: String) -> void:
	_asked = net.draft.turn()
	net.draft_pick(family)


func _process(_delta: float) -> void:
	if visible and net.draft != null:
		var left: float = net.draft.time_left()
		_clock.value = maxf(left, 0.0)
		_clock.modulate.a = 1.0 if left >= 0.0 else 0.25


func _name_of(seat: int) -> String:
	return Words.t("You") if seat == net.draft_seat() else Words.seat_name(net.draft.info(seat))


func _refresh() -> void:
	var d: RefCounted = net.draft
	var wait: int = d.turns_until(net.draft_seat())
	if d.done():
		_turn_label.text = Words.t("Everyone has picked. To the easels!")
		_note.text = ""
	elif wait == 0:
		_turn_label.text = Words.t("Your turn! Pick a family")
	else:
		var when := "" if wait < 0 else Words.t(". You are next") if wait == 1 else Words.t(". You pick in %d turns", wait)
		_turn_label.text = Words.t("%s picks%s", [_name_of(d.current()), when])
	_turn_label.add_theme_color_override("font_color", Look.GILT.lightened(0.35) if wait == 0 and not d.done() else Color.WHITE)
	_fill_teams()
	for f in _cards:
		_dress_card(f)
	if is_instance_valid(_counts):
		_show_counts()
	_refresh_button()


# --- both teams -------------------------------------------------------------------

func _fill_teams() -> void:
	for c in _teams.get_children():
		_teams.remove_child(c)
		c.queue_free()
	for team in 2:
		if not net.draft.seats.any(func(s): return s["team"] == team):
			continue   # boss waves: nobody on the other side
		var tint: Color = look.presentation.team_color(team)
		var panel := PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.add_theme_stylebox_override("panel", Look._style(tint.darkened(0.78), tint.darkened(0.25), 2, 6))
		_teams.add_child(panel)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		panel.add_child(row)
		for s in net.draft.seats:
			if s["team"] == team:
				row.add_child(_seat(s, tint))


func _seat(s: Dictionary, tint: Color) -> Control:
	var d: RefCounted = net.draft
	var on: bool = d.current() == s["seat"]
	var box := PanelContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_stylebox_override("panel", Look._style(tint.darkened(0.45 if on else 0.65), Color.WHITE if on else tint.darkened(0.4), 3 if on else 1, 3))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	box.add_child(v)
	v.add_child(look._one_line(_name_of(s["seat"]), 14, Look.GILT.lightened(0.35) if s["seat"] == net.draft_seat() else Color.WHITE))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 3)
	v.add_child(row)
	var got: Array = d.picks[s["seat"]]
	for k in int(net.catalog.progression["loadout_size"]):
		var cell := PanelContainer.new()
		cell.custom_minimum_size = Vector2(32, 38)
		var col: Color = look.presentation.family_color(got[k]) if k < got.size() else tint
		cell.add_theme_stylebox_override("panel", Look._style(col.darkened(0.6) if k < got.size() else Color(Look.INSET, 0.6), col.darkened(0.0 if k < got.size() else 0.5), 1, 1))
		if k < got.size():
			cell.tooltip_text = look.presentation.family_name(got[k])
			cell.add_child(look._icon(look._first_troop(got[k]), col, Vector2(28, 32)))
		row.add_child(cell)
	return box


# --- the pool ----------------------------------------------------------------------

func _build_cards() -> void:
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	_cards = {}
	_pool = net.draft.pool.duplicate()
	_shown = str(_pool[0])
	_scroll.scroll_vertical = 0
	for f in _pool:
		var b := Button.new()
		b.custom_minimum_size = Vector2(86, 158)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_contents = true
		b.tooltip_text = look.presentation.family_style(f)
		b.pressed.connect(func():
			_shown = f
			_refresh()
			_show_details())
		var v: VBoxContainer = look._fill(b)
		v.add_theme_constant_override("separation", 0)
		var icons := HBoxContainer.new()
		icons.alignment = BoxContainer.ALIGNMENT_CENTER
		icons.size_flags_vertical = Control.SIZE_EXPAND_FILL
		icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(icons)
		var pic: TextureRect = look._icon(look._first_troop(f), look.presentation.family_color(f), Vector2(36, 32))
		pic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		icons.add_child(pic)
		v.add_child(look._one_line(look.presentation.family_name(f), 17, Color.WHITE))
		var tag: Label = look._one_line("", 13, Look.CREAM)
		v.add_child(tag)
		_grid.add_child(b)
		var matchup := VBoxContainer.new()
		matchup.add_theme_constant_override("separation", 0)
		matchup.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(matchup)
		_cards[f] = {"button": b, "tag": tag, "fill": v, "matchup": matchup}
	_show_details()


func _dress_card(f: String) -> void:
	var c: Dictionary = _cards[f]
	var by: int = net.draft.taken_by(f)
	var col: Color = look.presentation.family_color(f)
	var edge := Color.WHITE if f == _shown else Look.PAINT_COLOR if f == _wish else col
	if by >= 0:
		var team: Color = look.presentation.team_color(net.draft.info(by)["team"])
		c["tag"].text = _name_of(by)
		c["tag"].add_theme_color_override("font_color", team.lightened(0.4))
		col = Color(0.3, 0.28, 0.3)
		edge = Color.WHITE if f == _shown else team
	else:
		c["tag"].text = Words.t("Your next pick") if f == _wish else ""
		c["tag"].add_theme_color_override("font_color", Look.PAINT_COLOR)
	c["tag"].visible = c["tag"].text != ""
	_dress_matchup(c["matchup"], f, by >= 0)
	c["fill"].get_child(0).modulate = Color(0.45, 0.45, 0.45) if by >= 0 else Color.WHITE
	for st in ["normal", "hover", "pressed"]:
		c["button"].add_theme_stylebox_override(st, Look._style(col.darkened(0.55 if st == "hover" else 0.66), edge, 4 if f == _shown or f == _wish else 2))


## Under a family: what it is, how many of the other team's creatures it counters
## and how many counter it, and how it does against the family you are looking at.
func _dress_matchup(box: VBoxContainer, f: String, taken: bool) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	var cat: RefCounted = net.catalog
	if not cat.matchups.has(f):
		return
	var good: Color = look.presentation.good_color().lightened(0.3)
	var bad: Color = look.presentation.bad_color().lightened(0.35)
	if not taken:
		var known: String = look.presentation.matchup(cat.matchups[f])["name"]
		if cat.tags.has(f):   # on one line: the card is full
			known += " · " + str(look.presentation.tag(cat.tags[f])["name"])
		box.add_child(look._one_line(known, 14, Look.CREAM))
		var foes: Array = net.draft.enemy_picks(net.draft_seat())
		var counts: Array = cat.countered_and_countering(f, foes)
		if counts[0] > 0:
			box.add_child(look._one_line(Words.t("Counters %d of theirs", counts[0]), 13, good))
		if counts[1] > 0:
			box.add_child(look._one_line(Words.t("%d of theirs counter it", counts[1]), 13, bad))
	var shown: String = look.presentation.family_name(_shown)
	var lead: int = cat.family_lead(f, _shown)
	if lead > 0:
		box.add_child(look._one_line(Words.t("Beats %s" if lead == 100 else "Beats part of %s", shown), 13, Look.PAINT_COLOR))
	elif lead < 0:
		box.add_child(look._one_line(Words.t("Weak to %s" if lead == -100 else "Weak to part of %s", shown), 13, Look.CREAM.darkened(0.15)))


## Above the details: how many creatures of the family you are looking at counter
## which tag, and how many of those the other team has picked so far (Mike, Dec 31).
func _show_counts() -> void:
	for c in _counts.get_children():
		_counts.remove_child(c)
		c.queue_free()
	var cat: RefCounted = net.catalog
	if not cat.matchups.has(_shown):
		return
	var foes: Array = net.draft.enemy_picks(net.draft_seat())
	var crew: int = cat.crew_size([_shown])
	var good: Color = look.presentation.good_color().lightened(0.3)
	var bad: Color = look.presentation.bad_color().lightened(0.35)
	var rows: Array = cat.counter_counts([_shown], foes).filter(func(r): return foes.is_empty() or r["targets"] > 0)
	for r in rows.slice(0, COUNT_ROWS):
		var name: String = look.presentation.mark(r["mark"])
		_counts.add_child(look._wrapped(Words.t("%d of %d units counter %s.", [r["units"], crew, name]) if foes.is_empty()
			else Words.t("%d of %d units counter %s. They have %d.", [r["units"], crew, name, r["targets"]]), 15, good))
	for r in cat.counter_counts(foes, [_shown]).filter(func(x): return x["targets"] > 0).slice(0, COUNT_ROWS):
		_counts.add_child(look._wrapped(Words.t("%d of their units counter %s. This has %d.", [r["units"], look.presentation.mark(r["mark"]), r["targets"]]), 15, bad))


func _show_details() -> void:
	if _pick_button.get_parent() != null:
		_side.remove_child(_pick_button)
	for c in _side.get_children():
		_side.remove_child(c)
		c.queue_free()
	_counts = VBoxContainer.new()
	_counts.add_theme_constant_override("separation", 1)
	_counts.custom_minimum_size.y = 24 * 2 * COUNT_ROWS   # stays put while picks come in
	_side.add_child(_counts)
	_show_counts()
	var details: Control = look._details(_shown, false)
	details.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_side.add_child(details)
	_side.add_child(_pick_button)


func _refresh_button() -> void:
	var d: RefCounted = net.draft
	var by: int = d.taken_by(_shown)
	var wait: int = d.turns_until(net.draft_seat())
	var family: String = look.presentation.family_name(_shown)
	_pick_button.disabled = by >= 0 or wait < 0 or _asked == d.turn()
	if by >= 0:
		_pick_button.text = Words.t("%s picked it", _name_of(by))
	elif wait < 0:
		_pick_button.text = Words.t("You have all your families")
	elif wait == 0:
		_pick_button.text = Words.t("Pick %s", family)
	else:
		_pick_button.text = Words.t("Your next pick (click to clear)") if _wish == _shown else Words.t("Pick %s on my next turn", family)
	for st in ["normal", "hover", "pressed"]:
		var bg := Color("a8322c") if wait == 0 else Color("4a3524")
		_pick_button.add_theme_stylebox_override(st, Look._style(bg.lightened(0.12 if st == "hover" else 0.0), Look.GILT, 3))


func _on_pick_pressed() -> void:
	var d: RefCounted = net.draft
	if d == null:
		return
	if d.current() == net.draft_seat():
		_ask_for(_shown)
		if net.draft == d:
			_refresh()
	else:
		_wish = "" if _wish == _shown else _shown
		_refresh()
