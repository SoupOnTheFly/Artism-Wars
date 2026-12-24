## Every projectile a creature can shoot, each a button with its picture,
## in groups. Items come from art_studio.gd _fill_shots:
## {"pick", "name", "tip", "icon", "group"}.
extends PopupPanel

const TitleScreen := preload("res://src/ui/title_screen.gd")
const ChoiceRow := preload("res://src/ui/choice_row.gd")
const SIZE := Vector2i(620, 400)

var _list: VBoxContainer


func _init() -> void:
	add_theme_stylebox_override("panel", TitleScreen._style(TitleScreen.INSET, TitleScreen.GILT, 2, 14))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)


## Show `items` with the one at `picked` marked; `on_pick` gets the index.
func open(items: Array, picked: int, on_pick: Callable) -> void:
	for c in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	var groups: Array = []
	for it in items:
		if not groups.has(it["group"]):
			groups.append(it["group"])
	for g in groups:
		var ids: Array = range(items.size()).filter(func(i): return items[i]["group"] == g)
		if g != "":
			var head := Label.new()
			head.text = g
			head.add_theme_color_override("font_color", TitleScreen.GILT.lightened(0.25))
			_list.add_child(head)
		var row := ChoiceRow.new()
		row.wraps = true
		row.setup(ids.map(func(i): return {"text": items[i]["name"], "tip": items[i]["tip"], "icon": _draw_icon.bind(items[i]["icon"]), "tinted": false}),
			TitleScreen.GILT, 13, Vector2(104, 0), Vector2(8, 5))
		row.select(ids.find(picked))
		row.picked.connect(func(k):
			hide()
			on_pick.call(ids[k]))
		_list.add_child(row)
	popup_centered(SIZE)


func _draw_icon(on: Control, tex: Texture2D) -> void:
	if tex == null:
		return
	var s := tex.get_size() * minf(on.size.x / tex.get_width(), on.size.y / tex.get_height())
	on.draw_texture_rect(tex, Rect2((on.size - s) / 2.0, s), false)
