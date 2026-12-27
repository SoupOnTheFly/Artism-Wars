## The 4x3 command card in the console's right pane (WC3 layout): fixed
## slots whose hotkeys follow their place on the card (QERT, FGHJ, ZXCV by
## default; the card_ actions in keybinds.gd). main.gd fills it with actions
## for whatever is selected:
##   {slot: 0-11, icon: Texture2D or null, glyph: text shown without an
##    icon, caption: short text under the icon (a price), title, tip,
##    disabled: bool, family or building: what it is about (the tutorial finds
##    its button by it), cmd: command for the host, or fn: Callable}
extends GridContainer

const Keybinds := preload("res://src/ui/keybinds.gd")

signal activated(act: Dictionary)
## The action under the mouse, or {} when the mouse leaves the card.
signal hovered(act: Dictionary)

const COLS := 4
const SLOTS := COLS * 3
## First slot of the second and third rows, and the two last slots.
const ROW2 := COLS
const ROW3 := COLS * 2
const SELL := COLS * 3 - 2
const LAST := COLS * 3 - 1
const SLOT_PX := 60

var _buttons: Array = []
var _acts: Array = []
var _hover := -1


func _init() -> void:
	columns = COLS
	add_theme_constant_override("h_separation", 4)
	add_theme_constant_override("v_separation", 4)
	for i in SLOTS:
		var b := Button.new()
		b.custom_minimum_size = Vector2(SLOT_PX, SLOT_PX)
		b.focus_mode = Control.FOCUS_NONE
		var icon := TextureRect.new()
		icon.name = "Icon"
		icon.set_anchors_preset(Control.PRESET_FULL_RECT)
		icon.offset_left = 5
		icon.offset_top = 4
		icon.offset_right = -5
		icon.offset_bottom = -12
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(icon)
		var glyph := Label.new()
		glyph.name = "Glyph"
		glyph.set_anchors_preset(Control.PRESET_FULL_RECT)
		glyph.offset_bottom = -8
		glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		glyph.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		glyph.add_theme_font_size_override("font_size", 12)
		glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(glyph)
		var key := Label.new()
		key.name = "Key"
		key.position = Vector2(3, 0)
		key.add_theme_font_size_override("font_size", 11)
		key.add_theme_color_override("font_color", Color(1, 0.85, 0.35))
		key.add_theme_color_override("font_outline_color", Color.BLACK)
		key.add_theme_constant_override("outline_size", 4)
		key.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(key)
		var cap := Label.new()
		cap.name = "Caption"
		cap.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		cap.offset_top = -15
		cap.offset_bottom = -1
		cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cap.add_theme_font_size_override("font_size", 11)
		cap.add_theme_color_override("font_outline_color", Color.BLACK)
		cap.add_theme_constant_override("outline_size", 4)
		cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(cap)
		var idx := i
		b.pressed.connect(func(): _activate(idx))
		b.mouse_entered.connect(func():
			_hover = idx
			hovered.emit(_acts[idx] if idx < _acts.size() else {}))
		b.mouse_exited.connect(func():
			if _hover == idx:
				_hover = -1
				hovered.emit({}))
		add_child(b)
		_buttons.append(b)
	_acts.resize(SLOTS)
	_acts.fill({})


## Show these actions; slots not named stay empty. Buttons are never
## rebuilt, so one is never freed under the mouse.
func set_acts(acts: Array) -> void:
	var by_slot: Array = []
	by_slot.resize(SLOTS)
	by_slot.fill({})
	for a in acts:
		by_slot[int(a["slot"])] = a
	_acts = by_slot
	for i in SLOTS:
		var a: Dictionary = by_slot[i]
		var b: Button = _buttons[i]
		var empty := a.is_empty()
		b.disabled = empty or bool(a.get("disabled", false))
		b.self_modulate = Color(1, 1, 1, 0.25) if empty else Color.WHITE
		var icon: TextureRect = b.get_node("Icon")
		icon.texture = null if empty else a.get("icon", null)
		icon.modulate = Color(0.45, 0.45, 0.45) if b.disabled else Color.WHITE
		var glyph: Label = b.get_node("Glyph")
		glyph.text = "" if empty or icon.texture != null else str(a.get("glyph", a.get("title", "")))
		glyph.modulate = icon.modulate
		(b.get_node("Key") as Label).text = "" if empty else key_label(i)
		var cap: Label = b.get_node("Caption")
		cap.text = "" if empty else str(a.get("caption", ""))
		_fit(cap)
		cap.add_theme_color_override("font_color", Color(1, 0.55, 0.45) if not empty and bool(a.get("short", false)) else Color(1, 0.92, 0.6))
	# Rows without a button take no space.
	for i in SLOTS:
		var row := i / COLS * COLS
		(_buttons[i] as Button).visible = by_slot.slice(row, row + COLS).any(func(a): return not a.is_empty())
	if _hover >= 0:
		hovered.emit(_acts[_hover])


static func key_label(slot: int) -> String:
	return Keybinds.label(action_of(slot))


static func action_of(slot: int) -> String:
	return Keybinds.card_action(slot / COLS, slot % COLS)


## The slot a card action presses.
static func slot_of(action: String) -> int:
	for i in SLOTS:
		if action_of(i) == action:
			return i
	return -1


## Press a slot from the keyboard.
func press_slot(i: int) -> void:
	_activate(i)


func _activate(i: int) -> void:
	var a: Dictionary = _acts[i]
	if a.is_empty() or bool(a.get("disabled", false)):
		return
	activated.emit(a)


## Long names, common in some languages, get smaller letters, then an ellipsis.
func _fit(cap: Label) -> void:
	var size := 11
	var font := cap.get_theme_font("font")
	while size > 8 and font.get_string_size(cap.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > SLOT_PX - 4:
		size -= 1
	cap.add_theme_font_size_override("font_size", size)
	cap.clip_text = true
	cap.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
