## The chat (Mike, Dec 23), one for the match and the statistics page after
## it. In a match it sits in the bottom left corner: it shows for a few seconds
## when someone writes, or always with the option "game/chat_always", and
## never takes a click meant for the battlefield. On the statistics page it
## is `docked`: always open. Right-clicking it, or its Mute button, mutes
## players; that lasts until the game closes and is only on this computer.
extends PanelContainer

const Words := preload("res://src/text/words.gd")
const UserSettings := preload("res://src/ui/user_settings.gd")
const WordFilter := preload("res://src/net/word_filter.gd")
const TitleScreen := preload("res://src/ui/title_screen.gd")

const SHOW_S := 9.0
const FADE_S := 1.5
const KEEP := 100
const SIZE := Vector2(400, 190)
const TEAM_COLOR := Color(0.6, 1, 0.6)

var net: Node
var presentation: RefCounted
var docked := false
## Anyone else here who can read it? Without them there is no chat.
var available := false
## Writing a line in a match, or docked.
var open := false
var _me := -1
var _my_team := 0
var _team_only := false
var _seats: Dictionary = {}        # seat -> {"name", "team"} of the humans
## Seats I muted, and their names, so it carries over to the next match.
var _muted: Dictionary = {}
var _scroll: ScrollContainer
var _lines: VBoxContainer          # one RichTextLabel each, meta "seat" and "at"
var _entry: HBoxContainer
var _edit: LineEdit
var _to: Button
var _hint: Label
var _menu: PopupMenu
var _clock := 0.0
var _back: StyleBoxFlat
var _clear := StyleBoxEmpty.new()


func _init() -> void:
	theme = TitleScreen.menu_theme()
	_back = TitleScreen._style(Color(TitleScreen.INSET, 0.82), TitleScreen.GILT.darkened(0.3), 1, 6)
	_clear.set_content_margin_all(7)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(col)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_scroll)
	_lines = VBoxContainer.new()
	_lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lines.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lines.alignment = BoxContainer.ALIGNMENT_END
	_lines.add_theme_constant_override("separation", 1)
	_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll.add_child(_lines)
	_hint = Label.new()
	_hint.add_theme_font_size_override("font_size", 13)
	_hint.add_theme_color_override("font_color", Color(1, 0.8, 0.5))
	_hint.visible = false
	col.add_child(_hint)
	_entry = HBoxContainer.new()
	col.add_child(_entry)
	_to = _small_button("", _swap_to)
	_to.custom_minimum_size.x = 92
	_to.tooltip_text = Words.t("Who reads it. Tab switches while you write.")
	_entry.add_child(_to)
	_edit = LineEdit.new()
	_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_edit.placeholder_text = Words.t("Say something")
	_edit.keep_editing_on_text_submit = true
	_edit.context_menu_enabled = false
	_edit.text_submitted.connect(_send)
	_entry.add_child(_edit)
	_entry.add_child(_small_button(Words.t("Mute"), func(): _show_menu(-1, get_global_mouse_position())))
	_menu = PopupMenu.new()
	_menu.id_pressed.connect(toggle_mute)
	add_child(_menu)


func setup(p_net: Node, p_presentation: RefCounted) -> void:
	net = p_net
	presentation = p_presentation
	_edit.max_length = net.CHAT_MAX
	net.chat.connect(_on_chat)
	_refresh()


func _small_button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.y = 32
	b.add_theme_font_size_override("font_size", 14)
	b.pressed.connect(on_press)
	return b


## A new match: empty the chat, and keep a mute when that player is still
## here, also from another seat.
func start_match(seats: Array, my_seat: int) -> void:
	close()
	for l in _lines.get_children():
		_lines.remove_child(l)
		l.queue_free()
	var was := _muted
	_muted = {}
	_seats = {}
	_me = my_seat
	var mates := 0
	for s in seats:
		if str(s.get("kind", "human")) == "human":
			_seats[int(s["seat"])] = {"name": WordFilter.clean(str(s.get("name", "")), 24), "team": int(s["team"])}
	_my_team = int(_seats.get(my_seat, {}).get("team", 0))
	for seat in _seats:
		mates += int(seat != my_seat and _seats[seat]["team"] == _my_team)
	for seat in was:
		var same := _seats.keys().filter(func(k): return k != my_seat and _seats[k]["name"] == was[seat])
		if same.has(seat):
			_muted[seat] = was[seat]
		elif same.size() == 1:
			_muted[same[0]] = was[seat]
	available = net.mode != net.Mode.OFFLINE and _seats.size() > 1
	_to.disabled = mates == 0
	_team_only = _team_only and mates > 0
	_refresh()


## Move it to a page after the match (`into`) or back over the match.
func dock(into: Control, as_docked: bool) -> void:
	close()
	docked = as_docked
	if get_parent() != null:
		get_parent().remove_child(self)
	into.add_child(self)
	open = docked and available
	_refresh()


## Start writing. False when there is nobody to talk to.
func begin() -> bool:
	if not available:
		return false
	open = true
	_refresh()
	_edit.grab_focus()
	_edit.edit()
	_to_bottom()
	return true


func close() -> void:
	_menu.hide()
	_hint.visible = false
	if _edit.is_inside_tree():
		_edit.release_focus()
	if not docked:
		open = false
		_edit.text = ""
	_refresh()


## True while keys belong to the line being written.
func typing() -> bool:
	return is_visible_in_tree() and _edit.has_focus()


func _swap_to() -> void:
	if not _to.disabled:
		_team_only = not _team_only
	_refresh()


func _send(text: String) -> void:
	if text.strip_edges() != "":
		if not net.say(text, _team_only):
			_hint.text = Words.t("Slow down a little, then press Enter again.")
			_hint.visible = true
			return
		_edit.text = ""
		_hint.visible = false
	if not docked:
		close()


func _on_chat(seat: int, text: String, to_team: bool) -> void:
	print("[chat] seat %d%s: %s" % [seat, " (team)" if to_team else "", text])
	if _muted.has(seat) or not _seats.has(seat):
		return
	var l := RichTextLabel.new()
	l.fit_content = true
	l.scroll_active = false
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("normal_font_size", 15)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	# Added as plain text, so nothing a player writes becomes markup.
	if to_team:
		l.push_color(TEAM_COLOR)
		l.add_text(Words.t("[Team] "))
		l.pop()
	l.push_color(presentation.team_color(int(_seats[seat]["team"])).lightened(0.35))
	l.add_text("%s: " % _seats[seat]["name"])
	l.pop()
	l.add_text(text)
	l.set_meta("seat", seat)
	l.set_meta("at", _clock)
	_lines.add_child(l)
	if _lines.get_child_count() > KEEP:
		var first := _lines.get_child(0)
		_lines.remove_child(first)
		first.queue_free()
	_refresh()
	_to_bottom()


func _to_bottom() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)


# --- muting -----------------------------------------------------------------------

func is_muted(seat: int) -> bool:
	return _muted.has(seat)


func toggle_mute(seat: int) -> void:
	if not _seats.has(seat) or seat == _me:
		return
	if _muted.has(seat):
		_muted.erase(seat)
	else:
		_muted[seat] = _seats[seat]["name"]
		for l in _lines.get_children():
			if l.get_meta("seat") == seat:
				_lines.remove_child(l)
				l.queue_free()
	_refresh()


## Mute or unmute the writer of the line under the mouse, then everyone else.
func _show_menu(seat: int, at: Vector2) -> void:
	_menu.clear()
	var order: Array = _seats.keys().filter(func(s): return s != _me)
	if order.has(seat):
		order.erase(seat)
		order.push_front(seat)
	for s in order:
		_menu.add_item("%s %s" % [Words.t("Unmute") if _muted.has(s) else Words.t("Mute"), _seats[s]["name"]], s)
	_menu.reset_size()
	# Beside the pointer, all of it on the screen.
	var room := Vector2i(get_viewport_rect().size) - _menu.size
	_menu.position = Vector2i(at).min(room).max(Vector2i.ZERO)
	_menu.popup()


## Before the battlefield and the buttons. Only a right click on the chat,
## and keys while writing, are taken; everything else passes.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _menu.visible:
		return
	if event is InputEventMouseButton and event.pressed:
		var inside := _holds(self, event)
		if event.button_index == MOUSE_BUTTON_RIGHT:
			var hit := -1
			for l in _lines.get_children():
				if l.visible and _holds(l, event) and _holds(_scroll, event):
					hit = l.get_meta("seat")
			# Unopened, only the words themselves are the chat.
			if hit >= 0 or (inside and _solid()):
				get_viewport().set_input_as_handled()
				_show_menu(hit, event.position)
		elif not inside and open and not docked:
			close()
	elif event is InputEventKey and event.pressed and _edit.has_focus():
		if event.keycode == KEY_TAB:
			get_viewport().set_input_as_handled()
			_swap_to()
		elif event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			close()


func _holds(c: Control, event: InputEventMouseButton) -> bool:
	return Rect2(Vector2.ZERO, c.size).has_point(c.get_global_transform_with_canvas().affine_inverse() * event.position)


# --- showing and hiding -----------------------------------------------------------

## With its background: open, or always on.
func _solid() -> bool:
	return open or bool(UserSettings.value("game/chat_always"))


func _process(delta: float) -> void:
	_clock += delta
	if available:
		_refresh()


func _refresh() -> void:
	var solid := _solid()
	var any := false
	for l in _lines.get_children():
		var left: float = SHOW_S - (_clock - float(l.get_meta("at")))
		l.visible = solid or left > 0.0
		l.modulate.a = 1.0 if solid else clampf(left / FADE_S, 0.0, 1.0)
		any = any or l.visible
	visible = available and (solid or any)
	var look: StyleBox = _back if solid else _clear
	if get_theme_stylebox("panel") != look:
		add_theme_stylebox_override("panel", look)
	_entry.visible = open
	# Clicks reach the battlefield unless the chat is being used.
	mouse_filter = Control.MOUSE_FILTER_STOP if open else Control.MOUSE_FILTER_IGNORE
	_scroll.mouse_filter = mouse_filter
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if open else ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_to.text = Words.t("To: Team") if _team_only else Words.t("To: All")
