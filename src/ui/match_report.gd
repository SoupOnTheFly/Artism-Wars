## The end of a match (Mike, Dec 23): a short MVP ceremony, then the
## statistics page with everyone's numbers, the Paint earned and the chat.
## Shows what src/sim/tally.gd counted; decides nothing itself.
extends Control

const Words := preload("res://src/text/words.gd")
const TitleScreen := preload("res://src/ui/title_screen.gd")
const UserSettings := preload("res://src/ui/user_settings.gd")
const GILT := TitleScreen.GILT
const CREAM := TitleScreen.CREAM
const GOLD := Color(1, 0.84, 0.3)
const CEREMONY_S := 5.0
## Columns after the player's name: tally key -> heading and what it means.
const COLUMNS := [
	["score", "Score", "Everything below added up. The best score is the MVP."],
	["kills", "Kills", "Enemy troops this player's troops finished off."],
	["troop_damage", "Troop damage", "Damage dealt to enemy troops."],
	["siege_damage", "Siege damage", "Damage dealt to towers, paintings and the Masterpiece."],
	["support", "Support", "Healing, damage blocked for allies, extra damage from speeding allies up, and damage enemies missed while slowed or stunned."],
	["absorbed", "Damage taken", "Damage this player's troops took for the team."],
	["economy", "Economy", "Points for the gold this player's galleries made. Point at a number to see the gold."],
	["troops", "Troops", "Troops sent into battle."],
]

signal ceremony_over

## Where the chat goes, and the row for the buttons under the table.
var chat_slot: Control
var buttons: HBoxContainer
var _stage: Control           # the ceremony
var _page: Control            # the statistics
var _title: Label
var _sub: Label
var _paint: Label
var _shame: Label             # who won the Gallery of Shame
var _mvp_row: HBoxContainer
var _news: MarginContainer    # mastery and achievements
var _table: GridContainer
var _t := -1.0                # seconds into the ceremony, -1 when over
var _mvp_col: VBoxContainer
var _rays: Control


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = TitleScreen.menu_theme()
	visible = false
	var shade := ColorRect.new()
	shade.color = Color(0.06, 0.04, 0.07, 0.78)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	_build_page()
	_stage = Control.new()
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and _t > 0.4:
			skip())
	add_child(_stage)


func _build_page() -> void:
	_page = CenterContainer.new()
	_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_page)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", TitleScreen._style(Color(TitleScreen.WOOD, 0.97), GILT, 3, 14))
	panel.custom_minimum_size.x = 1040
	_page.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	col.add_child(head)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(words)
	_title = _label("", 34, GOLD)
	words.add_child(_title)
	_sub = _label("", 16, CREAM)
	words.add_child(_sub)
	_paint = _label("", 17, TitleScreen.PAINT_COLOR)
	words.add_child(_paint)
	_shame = _label("", 15, CREAM)
	_shame.visible = false
	words.add_child(_shame)
	_mvp_row = HBoxContainer.new()
	_mvp_row.add_theme_constant_override("separation", 8)
	head.add_child(_mvp_row)
	_news = MarginContainer.new()
	col.add_child(_news)
	_table = GridContainer.new()
	_table.columns = COLUMNS.size() + 1
	_table.add_theme_constant_override("h_separation", 2)
	_table.add_theme_constant_override("v_separation", 2)
	col.add_child(_table)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 14)
	col.add_child(foot)
	chat_slot = MarginContainer.new()
	chat_slot.custom_minimum_size.y = 170
	chat_slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(chat_slot)
	buttons = HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	buttons.size_flags_vertical = Control.SIZE_SHRINK_END
	foot.add_child(buttons)


## `info`: title, sub, paint (texts), won, my_seat, mvp (seat or -1) and
## players: [{seat, team, name, color, stats, score, economy, worker, star, star_name}]
## with textures in worker and star (star may be null). "news" is the row of
## mastery and achievements (trophy_page.gd), or null.
func show_report(info: Dictionary) -> void:
	visible = true
	_title.text = info["title"]
	_title.add_theme_color_override("font_color", GOLD if info["won"] else CREAM)
	_sub.text = info["sub"]
	_paint.text = info["paint"]
	_fill_table(info)
	for c in _news.get_children():
		_news.remove_child(c)
		c.queue_free()
	_news.visible = info.get("news") != null
	if _news.visible:
		_news.add_child(info["news"])
	for c in _mvp_row.get_children():
		_mvp_row.remove_child(c)
		c.queue_free()
	for c in _stage.get_children():
		_stage.remove_child(c)
		c.queue_free()
	var best: Array = info["players"].filter(func(p): return p["seat"] == info["mvp"])
	if best.is_empty():
		_end_ceremony()
		return
	var p: Dictionary = best[0]
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 0)
	words.add_child(_label(Words.t("MVP"), 17, GOLD, HORIZONTAL_ALIGNMENT_RIGHT))
	words.add_child(_label(p["name"], 22, p["color"].lightened(0.35), HORIZONTAL_ALIGNMENT_RIGHT))
	if p["star_name"] != "":
		words.add_child(_label(Words.t("Best creature: ") + p["star_name"], 13, CREAM, HORIZONTAL_ALIGNMENT_RIGHT))
	_mvp_row.add_child(words)
	_mvp_row.add_child(_picture(p["worker"], 78))
	if p["star"] != null:
		_mvp_row.add_child(_picture(p["star"], 78))
	_build_ceremony(p)
	_page.visible = false
	_stage.visible = true
	_t = 0.0
	_animate()


## Something is wrong with the result.
func warn(text: String) -> void:
	_sub.text += "  " + text


## A line about the Gallery of Shame.
func tell_shame(text: String) -> void:
	_shame.text = text
	_shame.visible = text != ""


func hide_report() -> void:
	visible = false
	tell_shame("")   # here, as a guest can hear of the votes before its result
	_t = -1.0


func in_ceremony() -> bool:
	return visible and _t >= 0.0


func skip() -> void:
	if in_ceremony():
		_end_ceremony()


func _end_ceremony() -> void:
	_t = -1.0
	_stage.visible = false
	_page.visible = true
	ceremony_over.emit()


func _process(delta: float) -> void:
	if not in_ceremony():
		return
	_t += delta
	if _t >= CEREMONY_S:
		_end_ceremony()
	else:
		_animate()


## Any key skips the ceremony, before it can do anything else.
func _input(event: InputEvent) -> void:
	if in_ceremony() and event is InputEventKey:
		get_viewport().set_input_as_handled()
		if event.pressed and not event.echo and _t > 0.4:
			skip()


# --- ceremony ---------------------------------------------------------------------

func _build_ceremony(p: Dictionary) -> void:
	_rays = Control.new()
	_rays.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tint: Color = p["color"]
	_rays.draw.connect(func():
		var c := _rays.size / 2.0
		var far := _rays.size.length()
		for i in 12:
			var a := TAU * i / 12.0 + (0.0 if UserSettings.value("access/calm") else _t * 0.25)
			_rays.draw_colored_polygon(PackedVector2Array([c, c + Vector2.from_angle(a) * far, c + Vector2.from_angle(a + TAU / 24.0) * far]), Color(tint.lightened(0.3), 0.16)))
	_stage.add_child(_rays)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(center)
	_mvp_col = VBoxContainer.new()
	_mvp_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(_mvp_col)
	_mvp_col.add_child(_label(Words.t("MVP"), 96, GOLD, HORIZONTAL_ALIGNMENT_CENTER, 14))
	var pics := HBoxContainer.new()
	pics.alignment = BoxContainer.ALIGNMENT_CENTER
	pics.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pics.add_theme_constant_override("separation", 24)
	_mvp_col.add_child(pics)
	pics.add_child(_picture(p["worker"], 200))
	if p["star"] != null:
		pics.add_child(_picture(p["star"], 200))
	_mvp_col.add_child(_label(p["name"], 48, tint.lightened(0.4), HORIZONTAL_ALIGNMENT_CENTER, 10))
	if p["star_name"] != "":
		_mvp_col.add_child(_label(Words.t("Best creature: ") + p["star_name"], 22, CREAM, HORIZONTAL_ALIGNMENT_CENTER))
	_mvp_col.add_child(_label(p["praise"], 22, CREAM, HORIZONTAL_ALIGNMENT_CENTER))
	# Paint splatters rain down in every color.
	var drops := CPUParticles2D.new()
	drops.amount = 160
	drops.lifetime = 4.0
	drops.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	drops.direction = Vector2.DOWN
	drops.spread = 25.0
	drops.gravity = Vector2(0, 160)
	drops.initial_velocity_min = 80.0
	drops.initial_velocity_max = 260.0
	drops.scale_amount_min = 5.0
	drops.scale_amount_max = 14.0
	var colors := Gradient.new()
	colors.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	colors.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8])
	colors.colors = PackedColorArray([Color("ff8fc0"), Color("ffd24a"), Color("5fd08a"), Color("5aa9ff"), Color("b46cf0")])
	drops.color_initial_ramp = colors
	var place := func():
		drops.position = Vector2(_stage.size.x / 2.0, -30)
		drops.emission_rect_extents = Vector2(_stage.size.x / 2.0, 10)
	place.call()
	_stage.add_child(drops)
	_stage.add_child(_corner_note(Words.t("Click or press any key to continue")))


func _corner_note(text: String) -> Label:
	var l := _label(text, 14, Color(CREAM, 0.7), HORIZONTAL_ALIGNMENT_CENTER)
	l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	l.offset_top = -40
	l.offset_bottom = -14
	return l


## Each line of the middle column pops in after the one above it.
func _animate() -> void:
	_rays.queue_redraw()
	for i in _mvp_col.get_child_count():
		var c: Control = _mvp_col.get_child(i)
		var k := clampf((_t - i * 0.35) / 0.35, 0.0, 1.0)
		c.modulate.a = k
		c.pivot_offset = c.size / 2.0
		c.scale = Vector2.ONE * (1.0 + 0.7 * (1.0 - k) * (1.0 - k))


# --- table ------------------------------------------------------------------------

func _fill_table(info: Dictionary) -> void:
	for c in _table.get_children():
		_table.remove_child(c)
		c.queue_free()
	_cell(Words.t("Player"), CREAM, Color(TitleScreen.INSET, 0.9), true)
	for c in COLUMNS:
		_cell(Words.t(c[1]), CREAM, Color(TitleScreen.INSET, 0.9)).tooltip_text = Words.t(c[2])
	var top := {}
	for c in COLUMNS:
		top[c[0]] = info["players"].map(func(p): return _value(p, c[0])).max()
	for p in info["players"]:
		var bg := Color(p["color"].darkened(0.55), 0.6)
		if p["seat"] == info["my_seat"]:
			bg = Color(p["color"].darkened(0.25), 0.7)
		_cell(p["name"] + (Words.t("  (MVP)") if p["seat"] == info["mvp"] else ""), p["color"].lightened(0.5), bg, true)
		for c in COLUMNS:
			var v := _value(p, c[0])
			var cell := _cell(commas(v), GOLD if v > 0 and v == top[c[0]] else CREAM, bg)
			if c[0] == "economy":
				cell.tooltip_text = Words.t("%s gold from galleries", commas(int(p["stats"]["gold"])))


static func _value(p: Dictionary, key: String) -> int:
	return int(p[key]) if key in ["score", "economy"] else int(p["stats"][key])


static func commas(n: int) -> String:
	var s := str(n)
	var i := s.length() - 3
	while i > 0:
		s = s.insert(i, ",")
		i -= 3
	return s


func _cell(text: String, col: Color, bg: Color, left := false) -> Control:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	pc.add_theme_stylebox_override("panel", sb)
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if left:
		pc.custom_minimum_size.x = 230
	var l := _label(text, 16, col, HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_RIGHT, 3)
	l.clip_text = left
	pc.add_child(l)
	_table.add_child(pc)
	return pc


func _label(text: String, size: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, outline := 5) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.04))
	l.add_theme_constant_override("outline_size", outline)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _picture(tex: Texture2D, px: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.custom_minimum_size = Vector2(px, px)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t
