## The Gallery of Shame (Mike, Dec 27), between the MVP ceremony and the
## statistics: the players' drawings from this match hang on a wall, moving,
## and everyone votes for the best and the worst. Then the winners get their
## rays and their tomatoes. NetSession and art_vote.gd hold the vote; this
## only shows it.
extends Control

const Words := preload("res://src/text/words.gd")
const TitleScreen := preload("res://src/ui/title_screen.gd")
const UserSettings := preload("res://src/ui/user_settings.gd")
const ArtVote := preload("res://src/net/art_vote.gd")
const GILT := TitleScreen.GILT
const CREAM := TitleScreen.CREAM
const GOLD := Color(1, 0.84, 0.3)
const WALL := Color("5a2230")
const PAPER := Color("f3ead6")
const TOMATO := Color("d8352a")
const TINTS := {"best": GOLD, "worst": Color("e8705c")}
const WORDS := {"best": "Best", "worst": "Worst"}
## Walking for a while, then a blow: columns and rows of a creature's sheet.
const STEPS := [[0, 0], [1, 0], [2, 0], [1, 0], [0, 0], [1, 0], [2, 0], [1, 0], [0, 0], [1, 0], [2, 0], [1, 0], [0, 1], [1, 1], [2, 1], [2, 1]]
const STEP_S := 0.2
const SPLATS := [Vector2(0.24, 0.3), Vector2(0.72, 0.22), Vector2(0.55, 0.66), Vector2(0.16, 0.76), Vector2(0.86, 0.7)]

signal voted(kind: String, piece: int)
signal finished

## Where the chat goes.
var chat_slot: Control
var closed := false
var _title: Label
var _sub: Label
var _wall: GridContainer
var _next: Button
var _foot: HBoxContainer
var _paper: ColorRect        # the wall itself
var _tiles: Array = []       # {"frame", "canvas", "buttons": {kind: Button}, "row", "note", "piece"}
var _t := 0.0
var _closed_at := 0.0
var _best: Array = []        # winning pieces
var _worst: Array = []


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = TitleScreen.menu_theme()
	visible = false
	var wall := ColorRect.new()
	wall.color = WALL
	wall.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wall.draw.connect(func():
		# Striped wallpaper above a wooden panel.
		for x in range(0, int(wall.size.x), 64):
			wall.draw_rect(Rect2(x, 0, 32, wall.size.y), WALL.lightened(0.05))
		var tall := _foot.custom_minimum_size.y + 26
		wall.draw_rect(Rect2(0, wall.size.y - tall, wall.size.x, tall), TitleScreen.WOOD)
		wall.draw_rect(Rect2(0, wall.size.y - tall - 6, wall.size.x, 6), GILT))
	add_child(wall)
	var pad := MarginContainer.new()
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 16 if side in ["left", "right"] else 10)
	add_child(pad)
	var col := VBoxContainer.new()
	pad.add_child(col)
	_title = _label(Words.t("Gallery of Shame"), 36, GOLD, 8)
	col.add_child(_title)
	_sub = _label("", 17, CREAM)
	col.add_child(_sub)
	var middle := CenterContainer.new()
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(middle)
	_wall = GridContainer.new()
	_wall.add_theme_constant_override("h_separation", 22)
	_wall.add_theme_constant_override("v_separation", 8)
	middle.add_child(_wall)
	_foot = HBoxContainer.new()
	_foot.add_theme_constant_override("separation", 14)
	col.add_child(_foot)
	_paper = wall
	chat_slot = MarginContainer.new()
	chat_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_foot.add_child(chat_slot)
	_next = Button.new()
	_next.focus_mode = Control.FOCUS_NONE
	_next.custom_minimum_size = Vector2(230, 48)
	_next.size_flags_vertical = Control.SIZE_SHRINK_END
	_next.pressed.connect(func(): finished.emit())
	_foot.add_child(_next)


func piece_name(i: int) -> String:
	return Words.t("%s by %s", [_tiles[i]["piece"]["name"], _tiles[i]["piece"]["by"]])


## `pieces`: [{"name", "by", "color", "best_ok", "tex", "sheet"}],
## in the order of the vote; `with_chat` keeps room for the chat; `tex` and `sheet` are Callables, because a
## drawing may still be on its way.
func open(pieces: Array, with_chat: bool) -> void:
	_foot.custom_minimum_size.y = 150 if with_chat else 48
	_paper.queue_redraw()
	closed = false
	_t = 0.0
	_best = []
	_worst = []
	_tiles = []
	for c in _wall.get_children():
		_wall.remove_child(c)
		c.queue_free()
	_wall.columns = pieces.size() if pieces.size() <= 4 else ceili(pieces.size() / 2.0)
	var small := pieces.size() > 4
	for i in pieces.size():
		_add_tile(i, pieces[i], small)
	_next.text = Words.t("Skip to the statistics")
	tell(0, 0, 0)


func _add_tile(i: int, p: Dictionary, small: bool) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	_wall.add_child(box)
	var frame := PanelContainer.new()
	var gilt := TitleScreen._style(PAPER, GILT, 7, 7)
	gilt.set_corner_radius_all(2)
	gilt.shadow_color = Color(0, 0, 0, 0.45)
	gilt.shadow_size = 6
	gilt.shadow_offset = Vector2(3, 5)
	frame.add_theme_stylebox_override("panel", gilt)
	box.add_child(frame)
	var canvas := Control.new()
	canvas.custom_minimum_size = Vector2(250, 112 if small else 236)
	canvas.draw.connect(_draw_piece.bind(canvas, i))
	frame.add_child(canvas)
	var plate := _label(p["name"], 16, CREAM)
	plate.clip_text = true
	box.add_child(plate)
	var by := _label(Words.t("by %s", p["by"]), 13, p["color"].lightened(0.45), 4)
	by.clip_text = true
	box.add_child(by)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	var buttons := {}
	for kind in ArtVote.KINDS:
		var b := Button.new()
		b.text = Words.t(WORDS[kind])
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(110, 34)
		b.pressed.connect(func(): voted.emit(kind, i))
		if kind == "best" and not p["best_ok"]:
			b.disabled = true
			b.tooltip_text = Words.t("This one is yours.")
		row.add_child(b)
		buttons[kind] = b
	var note := _label("", 15, CREAM)
	note.custom_minimum_size.y = 34
	note.visible = false
	box.add_child(note)
	_tiles.append({"frame": frame, "canvas": canvas, "buttons": buttons, "row": row, "note": note, "piece": p})
	_paint_buttons(i, "")


func _paint_buttons(i: int, picked: String) -> void:
	for kind in _tiles[i]["buttons"]:
		var b: Button = _tiles[i]["buttons"][kind]
		var tint: Color = TINTS[kind]
		var on: bool = kind == picked
		for st in ["normal", "hover", "pressed"]:
			var bg := tint if on else tint.darkened(0.72)
			b.add_theme_stylebox_override(st, TitleScreen._style(bg.lightened(0.12) if st == "hover" else bg, tint.lightened(0.3) if on else tint.darkened(0.3), 2))
		for c in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(c, Color("1d140d") if on else CREAM)


## Fill in the buttons of my own votes (-1 for none).
func show_votes(best: int, worst: int) -> void:
	for i in _tiles.size():
		_paint_buttons(i, "best" if i == best else ("worst" if i == worst else ""))


## How the voting goes. Alone, nobody else needs counting.
func tell(seconds: int, through: int, voters: int) -> void:
	if closed:
		return
	_sub.text = Words.t("Vote for the best and the worst drawing of this match.")
	if voters > 1:
		_sub.text += Words.t("   %d of %d are done.", [through, voters])
	if seconds > 0:
		_sub.text += Words.t("   %d s left", seconds)


## The votes are in. `text` names the winners.
func reveal(best: Array, worst: Array, text: String) -> void:
	closed = true
	_closed_at = _t
	_best = ArtVote.winners(best)
	_worst = ArtVote.winners(worst)
	_sub.text = text
	_next.text = Words.t("See the statistics")
	for i in _tiles.size():
		var tile: Dictionary = _tiles[i]
		tile["row"].visible = false
		tile["note"].visible = true
		var parts: Array = []
		if best[i] > 0:
			parts.append(Words.t("%d x best", best[i]))
		if worst[i] > 0:
			parts.append(Words.t("%d x worst", worst[i]))
		tile["note"].text = Words.t("No votes") if parts.is_empty() else ",  ".join(parts)
		if _best.has(i):
			tile["note"].add_theme_color_override("font_color", GOLD)
		elif _worst.has(i):
			tile["note"].add_theme_color_override("font_color", TINTS["worst"])


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	for i in _tiles.size():
		_tiles[i]["canvas"].queue_redraw()
		# The worst one slips off its nail.
		var frame: Control = _tiles[i]["frame"]
		frame.pivot_offset = Vector2(frame.size.x / 2.0, 0)
		var k := clampf((_t - _closed_at - 0.6) / 0.5, 0.0, 1.0) if closed and _worst.has(i) and not _best.has(i) else 0.0
		frame.rotation = -0.05 * ease(k, 0.3)


func _draw_piece(on: Control, i: int) -> void:
	var p: Dictionary = _tiles[i]["piece"]
	var area := Rect2(Vector2.ZERO, on.size)
	var since := _t - _closed_at if closed else 0.0
	if _best.has(i):
		var c := area.get_center()
		var a := clampf(since / 0.5, 0.0, 1.0)
		on.draw_rect(area, Color(GOLD, 0.35 * a))
		for r in 10:
			var turn := TAU * r / 10.0 + (0.0 if UserSettings.value("access/calm") else _t * 0.3)
			var ray := PackedVector2Array([c, c + Vector2.from_angle(turn) * area.size.x, c + Vector2.from_angle(turn + TAU / 20.0) * area.size.x])
			var box := PackedVector2Array([area.position, Vector2(area.end.x, 0), area.end, Vector2(0, area.end.y)])
			for cut in Geometry2D.intersect_polygons(ray, box):
				on.draw_colored_polygon(cut, Color(1, 0.75, 0.15, 0.5 * a))
	var tex: Texture2D = p["tex"].call()
	if tex != null:
		var grid: Vector2i = p["sheet"].call()
		var cell := Vector2(tex.get_width() / grid.x, tex.get_height() / grid.y)
		var step: Array = STEPS[(int(_t / STEP_S) + i * 5) % STEPS.size()]
		var at := Vector2(mini(step[0], grid.x - 1), mini(step[1], grid.y - 1)) * cell
		var k := minf(area.size.x / cell.x, area.size.y / cell.y)
		var size := cell * k
		# Without its top edge, where the feet of the row above shine through.
		var cut := Vector2(0, 1.5 if cell.y > 8.0 else 0.0)
		on.draw_texture_rect_region(tex, Rect2(Vector2((area.size.x - size.x) / 2.0, area.size.y - size.y) + cut * k, size - cut * k), Rect2(at + cut, cell - cut))
	if _worst.has(i):
		for s in SPLATS.size():
			var hit := clampf((since - 0.3 - s * 0.22) / 0.12, 0.0, 1.0)
			if hit > 0.0:
				_draw_splat(on, SPLATS[s] * area.size, area.size.y * 0.1 * (1.6 - 0.6 * hit), s, clampf(since - 0.6, 0.0, 6.0))
	var ribbon := Words.t("BEST AND WORST") if _best.has(i) and _worst.has(i) else (Words.t("BEST") if _best.has(i) else (Words.t("WORST") if _worst.has(i) else ""))
	if ribbon != "":
		var font := get_theme_default_font()
		var wide := font.get_string_size(ribbon, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 20
		var band := Rect2(-4, -4, wide, 23)   # in the corner, off the creature's head
		on.draw_rect(band, Color("a8781c") if _best.has(i) else Color("8f2219"))
		on.draw_string(font, band.position + Vector2(10, 17), ribbon, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)


## A thrown tomato: a blot with drops around it and one slowly running down.
func _draw_splat(on: Control, at: Vector2, r: float, turn: int, runs: float) -> void:
	on.draw_circle(at, r, TOMATO)
	for d in 7:
		var dir := Vector2.from_angle(TAU * d / 7.0 + turn)
		on.draw_circle(at + dir * r * (1.05 + 0.3 * (d % 3)), r * (0.3 - 0.06 * (d % 3)), TOMATO)
	var low := minf(at.y + r + runs * r * 0.35, on.size.y - 3)
	on.draw_line(at, Vector2(at.x + r * 0.2, low), TOMATO, r * 0.35)
	on.draw_circle(at + Vector2(-0.25, -0.25) * r, r * 0.4, TOMATO.lightened(0.25))


func _label(text: String, size: int, col: Color, outline := 5) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.04))
	l.add_theme_constant_override("outline_size", outline)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
