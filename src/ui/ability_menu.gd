## The list of abilities a player can give a drawn creature: search by name,
## family or effect, or show one kind. Made for hundreds of rows, by mouse or
## finger. Rows come from art_studio.gd _spell_rows.
extends PopupPanel

const Words := preload("res://src/text/words.gd")
const TitleScreen := preload("res://src/ui/title_screen.gd")
const ChoiceRow := preload("res://src/ui/choice_row.gd")
const SIZE := Vector2i(620, 560)

var _rows: Array = []
var _picked := ""
var _on_pick: Callable
var _search: LineEdit
var _kind: ChoiceRow
var _kinds: Array = []
var _list: ItemList
var _count: Label


func _init() -> void:
	add_theme_stylebox_override("panel", TitleScreen._style(TitleScreen.INSET, TitleScreen.GILT, 2, 12))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	add_child(v)
	var row := HBoxContainer.new()
	v.add_child(row)
	_search = LineEdit.new()
	_search.placeholder_text = Words.t("Search by name, family or effect")
	_search.clear_button_enabled = true
	_search.custom_minimum_size.y = 40
	_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search.text_changed.connect(func(_t): _fill())
	row.add_child(_search)
	_kind = ChoiceRow.new()
	_kind.wraps = true
	_kind.picked.connect(func(i):
		_kind.select(i)
		_fill())
	v.add_child(_kind)
	_list = ItemList.new()
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.add_theme_font_size_override("font_size", 16)
	_list.add_theme_constant_override("v_separation", 14)
	_list.add_theme_color_override("font_color", TitleScreen.CREAM)
	_list.item_clicked.connect(func(i, _at, button):
		if button == MOUSE_BUTTON_LEFT:
			_choose(i))
	_list.item_activated.connect(_choose)
	v.add_child(_list)
	_count = Label.new()
	_count.add_theme_font_size_override("font_size", 13)
	v.add_child(_count)


## Show `rows` and call `on_pick` with the id of the one chosen.
func open(rows: Array, picked: String, on_pick: Callable) -> void:
	_rows = rows.duplicate()
	_rows.sort_custom(func(a, b): return _order(a) < _order(b))
	_picked = picked
	_on_pick = on_pick
	_search.text = ""
	_kinds = [""]
	var names := [Words.t("Every kind")]
	for r in _rows:
		if r["kind"] != "" and not _kinds.has(r["kind"]):
			_kinds.append(r["kind"])
			names.append(r["kind_name"])
	_kind.setup(names.map(func(n): return {"text": n}), TitleScreen.GILT, 14, Vector2(0, 32), Vector2(10, 3))
	_kind.select(0)
	_kind.visible = _kinds.size() > 1
	_fill()
	popup_centered(SIZE)


## "None" first, then my own spells, unlocked families and locked ones.
func _order(r: Dictionary) -> Array:
	return [r["id"] != "", r["locked"], r["from"] != "", str(r["name"]).to_lower()]


## Ids of the rows that fit the search and the kind.
func matching() -> Array:
	var words := _search.text.to_lower().split(" ", false)
	var kind: String = _kinds[maxi(_kind.picked_index(), 0)]
	return _rows.filter(func(r):
		var text := ("%s %s %s %s" % [r["name"], r["from"], r["kind_name"], r["does"]]).to_lower()
		return (kind == "" or r["kind"] == kind) and Array(words).all(func(w): return text.contains(w))).map(func(r): return r["id"])


func _fill() -> void:
	_list.clear()
	var ids := matching()
	for r in _rows:
		if not ids.has(r["id"]):
			continue
		var text := "%s   -   %s" % [r["name"], r["does"]]
		if r["from"] != "":
			text += "   (%s)" % r["from"] if not r["locked"] else Words.t("   (unlock %s)", r["from"])
		var i := _list.add_item(text)
		_list.set_item_metadata(i, r["id"])
		_list.set_item_disabled(i, r["locked"])
		_list.set_item_tooltip_enabled(i, false)
		if r["id"] == _picked:
			_list.select(i)
	_list.ensure_current_is_visible()
	_count.text = Words.t("%d of %d", [ids.size(), _rows.size()])


func _choose(i: int) -> void:
	if _list.is_item_disabled(i):
		return
	hide()
	_on_pick.call(_list.get_item_metadata(i))
