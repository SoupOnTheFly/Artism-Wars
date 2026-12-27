## The options menu: Audio, Video, Game, Accessibility and Keys pages over whatever is on screen
## (title, lobby or a match). It edits UserSettings and Keybinds and applies
## changes at once; main.gd decides what opening it means for the match.
extends CanvasLayer

const Words := preload("res://src/text/words.gd")
const UserSettings := preload("res://src/ui/user_settings.gd")
const Keybinds := preload("res://src/ui/keybinds.gd")
const ChoiceRow := preload("res://src/ui/choice_row.gd")
const TitleScreen := preload("res://src/ui/title_screen.gd")

signal opened
signal closed
signal shadows_changed
signal keys_changed
signal colors_changed
## A volume moved: let the player hear how loud it is now.
signal sample_wanted

const PAGES := [["audio", "Audio"], ["video", "Video"], ["game", "Game"], ["access", "Accessibility"], ["keys", "Keys"]]
const LABEL_W := 250.0
const ROW_H := 40.0

var page := "audio"
## Screens underneath, which must not take keyboard focus meanwhile.
var behind: Array = []
var has_music := false
## Team color palettes: id -> name.
var palettes: Dictionary = {}
## Buttons that end the match, set before opening it during one:
## [{text, ask: Callable -> {text, yes: "" when it can't be done}, fn}].
var match_actions: Array = []
var _actions_row: HBoxContainer
var _asking := false
var _tabs: Dictionary = {}
var _note: Label
var _scroll: ScrollContainer
var _list: VBoxContainer
var _hint: Label
var _reset: Button
var _done: Button
var _mute: Button
## Key button waiting for a press: [action, slot], or [].
var _capture: Array = []


func _init() -> void:
	layer = 50
	visible = false


func _ready() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.04, 0.03, 0.04, 0.6)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	panel.theme = TitleScreen.menu_theme()
	panel.add_theme_stylebox_override("panel", TitleScreen._style(Color(TitleScreen.WOOD, 0.98), TitleScreen.GILT, 3, 18))
	panel.custom_minimum_size = Vector2(700, 600)
	center.add_child(panel)
	# A large interface or a small window shrinks the menu until it fits.
	center.set_anchors_preset(Control.PRESET_TOP_LEFT)
	var fit := func():
		var room := get_viewport().get_visible_rect().size
		var need := panel.get_combined_minimum_size() + Vector2(16, 16)
		var k := minf(1.0, minf(room.x / need.x, room.y / need.y))
		center.scale = Vector2(k, k)
		center.size = room / k
	panel.minimum_size_changed.connect(fit)
	get_viewport().size_changed.connect(fit)
	fit.call_deferred()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	col.add_child(head)
	head.add_child(_label(Words.t("Options"), 30))
	_note = _label("", 14)
	_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note.modulate.a = 0.75
	head.add_child(_note)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	col.add_child(tabs)
	for p in PAGES:
		if p[0] == "keys" and OS.has_feature("mobile"):
			continue
		var b := _button(Words.t(p[1]), func(): show_page(p[0]))
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(b)
		_tabs[p[0]] = b
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_scroll)
	_hint = _label("", 14)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_hint)
	var foot := HBoxContainer.new()
	col.add_child(foot)
	_reset = _button(Words.t("Reset this page"), _reset_page)
	foot.add_child(_reset)
	_actions_row = HBoxContainer.new()
	foot.add_child(_actions_row)
	foot.add_theme_constant_override("separation", 8)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(gap)
	_done = _button(Words.t("Done"), close)
	_done.custom_minimum_size.x = 140
	foot.add_child(_done)


## `note` is a short line beside the heading (whether the match waits).
func open(p_page: String = "", note: String = "") -> void:
	_note.text = note
	for b in _actions_row.get_children():
		_actions_row.remove_child(b)
		b.queue_free()
	for a in match_actions:
		var b := _button(a["text"], _ask.bind(a))
		b.add_theme_color_override("font_color", Color(1, 0.6, 0.5))
		_actions_row.add_child(b)
	visible = true
	for c in behind:
		c.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	show_page(p_page if _tabs.has(p_page) else page)
	_done.grab_focus()
	opened.emit()


func close() -> void:
	_capture = []
	visible = false
	for c in behind:
		c.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	closed.emit()


func show_page(p: String) -> void:
	if p != page:
		_scroll.scroll_vertical = 0
	page = p
	_capture = []
	_asking = false
	_reset.disabled = false
	_say("")
	for id in _tabs:
		_tabs[id].set_pressed_no_signal(id == page)
	_rebuild()


## Ask before ending the match, in place of the page.
func _ask(action: Dictionary) -> void:
	var q: Dictionary = (action["ask"] as Callable).call()
	show_page(page)
	_asking = true
	_reset.disabled = true
	for id in _tabs:
		_tabs[id].set_pressed_no_signal(false)
	_scroll.scroll_vertical = 0
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_list.add_theme_constant_override("separation", 18)
	_list.add_child(_label(action["text"], 24))
	var l := _label(q["text"], 17)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_list.add_child(l)
	_say("")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_list.add_child(row)
	if q["yes"] != "":
		var yes := _button(q["yes"], func():
			close()
			(action["fn"] as Callable).call())
		yes.add_theme_stylebox_override("normal", TitleScreen._style(Color("a8322c"), TitleScreen.GILT, 2))
		yes.add_theme_stylebox_override("hover", TitleScreen._style(Color("c9423a"), TitleScreen.GILT, 2))
		yes.custom_minimum_size.x = 200
		row.add_child(yes)
	var no := _button(Words.t("Go back"), func(): show_page(page))
	no.custom_minimum_size.x = 140
	row.add_child(no)
	no.grab_focus()


## The line under the page; empty, it leaves its room to the page.
func _say(text: String) -> void:
	_hint.text = text
	_hint.visible = text != ""


func _rebuild() -> void:
	if _list != null:
		_scroll.remove_child(_list)
		_list.queue_free()
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	_scroll.add_child(_list)
	match page:
		"audio":
			_build_audio()
		"video":
			_build_video()
		"game":
			_check(Words.t("Always show the chat"), "game/chat_always")
			_check(Words.t("Screen edge moves the camera"), "game/edge_pan")
			_choice(Words.t("Camera speed"), "game/camera_speed", _percents("game/camera_speed"))
			_say(Words.t("Without \"Always show the chat\" it shows for a few seconds when someone writes. Right-click it, or use its Mute button, to mute a player."))
		"access":
			_build_access()
		"keys":
			_build_keys()


# --- pages ------------------------------------------------------------------------

func _build_audio() -> void:
	_slider(Words.t("Overall volume"), "audio/volume")
	_slider(Words.t("Attack sounds"), "audio/effects")
	if has_music:
		_slider(Words.t("Music"), "audio/music")
	_mute = _check(Words.t("Mute all sound"), "audio/muted")
	_check(Words.t("Play sound in the background"), "audio/background")
	_say(Words.t("Moving a volume plays a sample. %s turns all sound on or off during a match.", Keybinds.label("mute")) if not OS.has_feature("mobile") else Words.t("Moving a volume plays a sample."))


func _build_video() -> void:
	if UserSettings.can_change_window():
		_choice(Words.t("Display mode"), "video/mode", {"window": Words.t("Window"), "borderless": Words.t("Borderless"), "fullscreen": Words.t("Fullscreen")})
		var sizes := {}
		for s in UserSettings.window_sizes(get_window()):
			sizes[s] = "%d x %d" % [s.x, s.y]
		_choice(Words.t("Window size"), "video/size", sizes).set_locked(UserSettings.value("video/mode") != "window")
	elif Engine.is_embedded_in_editor():
		_say(Words.t("Window mode and size are hidden because the game is running inside the Godot editor. Turn off \"Embed Game on Next Play\" in the editor's Game tab to use them."))
	_choice(Words.t("Interface size"), "ui/scale", _percents("ui/scale"))
	_check(Words.t("VSync (no screen tearing)"), "video/vsync")
	var fps := {}
	for f in UserSettings.CHOICES["video/fps"]:
		fps[f] = Words.t("No limit") if f == 0 else str(f)
	_choice(Words.t("Frames per second"), "video/fps", fps)
	_check(Words.t("Shadows"), "video/shadows")
	_choice(Words.t("Smooth edges"), "video/msaa", {Viewport.MSAA_DISABLED: Words.t("Off"), Viewport.MSAA_2X: "2x", Viewport.MSAA_4X: "4x"})
	_choice(Words.t("Battlefield resolution"), "video/render_scale", _percents("video/render_scale"))


func _build_access() -> void:
	_choice(Words.t("Team colors"), "access/team_colors", palettes)
	_choice(Words.t("Health bars"), "access/health_bars", {"green": Words.t("All green"), "team": Words.t("In team colors")})
	_choice(Words.t("Text and button size"), "ui/scale", _percents("ui/scale"))
	_check(Words.t("Fewer flashes, less motion"), "access/calm")
	_say(Words.t("Yellow and purple stay apart with every kind of color blindness, and what used to be green or red turns blue or orange. Only you see your colors."))


func _build_keys() -> void:
	if _hint.text == "":
		_say(Words.t("Click a key, then press the new one. Esc always goes back, and Shift paints several."))
	for g in Keybinds.GROUPS:
		var title := _label(Words.t(g[0]), 18)
		title.add_theme_color_override("font_color", TitleScreen.GILT.lightened(0.25))
		_list.add_child(title)
		for a in g[1]:
			var row := _row(Words.t(a[1]))
			for slot in 2:
				var waiting := _capture == [a[0], slot]
				var b := _button(Words.t("Press a key") if waiting else Keybinds.key_name(Keybinds.keys_of(a[0])[slot]), _start_capture.bind(a[0], slot))
				b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				b.size_flags_stretch_ratio = 1.0
				b.custom_minimum_size.x = 150
				if waiting:
					b.add_theme_color_override("font_color", Color(1, 0.85, 0.3))
				row.add_child(b)


func _reset_page() -> void:
	if page == "keys":
		Keybinds.reset()
		UserSettings.save()
		keys_changed.emit()
	else:
		var window_was := [UserSettings.value("video/mode"), UserSettings.value("video/size")]
		UserSettings.reset(page)
		if page == "video":
			UserSettings.reset("ui")
			UserSettings.apply_ui_scale(get_window())
			UserSettings.apply_video(get_window())
			if window_was != [UserSettings.value("video/mode"), UserSettings.value("video/size")]:
				UserSettings.apply_window(get_window())
			shadows_changed.emit()
		elif page == "audio":
			UserSettings.force_mute = false
			UserSettings.apply_audio()
		elif page == "access":
			UserSettings.reset("ui")
			UserSettings.apply_ui_scale(get_window())
			colors_changed.emit()
	show_page(page)
	_say(Words.t("Everything on this page is back to its default."))


func _set_option(key: String, v) -> void:
	UserSettings.put(key, v)
	match key:
		"ui/scale":
			UserSettings.apply_ui_scale(get_window())
		"video/mode", "video/size":
			UserSettings.apply_window(get_window())
			_rebuild.call_deferred()
		"video/shadows":
			shadows_changed.emit()
		"access/team_colors", "access/health_bars":
			colors_changed.emit()
		_:
			if key.begins_with("audio/"):
				UserSettings.apply_audio()
				get_tree().call_group("sound_icons", "queue_redraw")
			elif key.begins_with("video/"):
				UserSettings.apply_video(get_window())


# --- rebinding --------------------------------------------------------------------

func _start_capture(action: String, slot: int) -> void:
	_capture = [action, slot]
	_say(Words.t("Press the new key for \"%s\". Esc keeps the old one, Delete leaves it empty.", Keybinds.name_of(action)))
	_rebuild_keeping_scroll()


func _end_capture(hint: String) -> void:
	_capture = []
	_say(hint)
	_rebuild_keeping_scroll()


func _rebuild_keeping_scroll() -> void:
	var at := _scroll.scroll_vertical
	_rebuild()
	await get_tree().process_frame
	_scroll.scroll_vertical = at


## Before the GUI, so Space or Enter can be bound and never press a button.
func _input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey):
		return
	var key: int = event.keycode
	if not _capture.is_empty():
		get_viewport().set_input_as_handled()
		if event.pressed and not event.echo:
			_captured(key)
	elif event.pressed and not event.echo and (key == KEY_ESCAPE or Keybinds.action_for(key) == "options"):
		get_viewport().set_input_as_handled()
		if _asking:
			show_page(page)
		else:
			close()


func _captured(key: int) -> void:
	var action: String = _capture[0]
	if key == KEY_ESCAPE:
		_end_capture("")
		return
	if key == KEY_DELETE:
		key = KEY_NONE
	elif Keybinds.RESERVED.has(key):
		_say(Words.t("That key can't be used here. Press another one, or Esc to keep the old one."))
		return
	var other := Keybinds.rebind(action, _capture[1], key)
	UserSettings.save()
	keys_changed.emit()
	if key == KEY_NONE:
		_end_capture(Words.t("Key removed."))
	elif other != "":
		_end_capture(Words.t("%s was \"%s\", so the two swapped keys.", [Keybinds.key_name(Keybinds.normalize(key)), Keybinds.name_of(other)]))
	else:
		_end_capture(Words.t("Saved."))


# --- widgets ----------------------------------------------------------------------

func _label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", TitleScreen.CREAM)
	return l


func _button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = ROW_H
	b.pressed.connect(on_press)
	return b


func _row(text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = ROW_H
	row.add_theme_constant_override("separation", 10)
	_list.add_child(row)
	var l := _label(text, 16)
	l.custom_minimum_size.x = LABEL_W
	row.add_child(l)
	return row


func _slider(text: String, key: String) -> void:
	var row := _row(text)
	var s := HSlider.new()
	s.max_value = 100
	s.step = 5
	s.value = roundf(UserSettings.value(key) * 100)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_FILL
	row.add_child(s)
	var pct := _label("%d%%" % int(s.value), 16)
	pct.custom_minimum_size.x = 56
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(pct)
	s.value_changed.connect(func(v: float):
		pct.text = "%d%%" % int(v)
		_set_option(key, v / 100.0)
		# Whoever turns the sound up wants to hear it.
		if key == "audio/volume" and v > 0 and _mute.button_pressed:
			_mute.button_pressed = false
		if key != "audio/music":
			sample_wanted.emit())


func _check(text: String, key: String) -> Button:
	var row := _row(text)
	var on := bool(UserSettings.value(key)) or (key == "audio/muted" and UserSettings.force_mute)
	var b := _button(Words.t("On") if on else Words.t("Off"), func(): pass)
	b.toggle_mode = true
	b.button_pressed = on
	b.custom_minimum_size.x = 100
	row.add_child(b)
	b.toggled.connect(func(now: bool):
		b.text = Words.t("On") if now else Words.t("Off")
		if key == "audio/muted":
			UserSettings.force_mute = false
		_set_option(key, now))
	return b


## `names`: value -> text, in menu order.
func _choice(text: String, key: String, names: Dictionary) -> ChoiceRow:
	var row := _row(text)
	var pick := ChoiceRow.new()
	pick.wraps = true
	pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var values := names.keys()
	pick.setup(names.values().map(func(n): return {"text": n}), TitleScreen.GILT, 15, Vector2(0, ROW_H), Vector2(12, 4))
	pick.select(values.find(UserSettings.value(key)))
	pick.picked.connect(func(i: int):
		pick.select(i)
		_set_option(key, values[i]))
	row.add_child(pick)
	return pick


func _percents(key: String) -> Dictionary:
	var out := {}
	for f in UserSettings.CHOICES[key]:
		out[f] = "%d%%" % roundi(f * 100)
	return out
