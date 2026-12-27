## The achievements and family mastery pages of the title screen (Mike,
## Dec 27), and the pieces the end of a match shows of them. Medals, badges
## and frames are pictures from art/trophies; a plain medal stands in for
## each one that isn't there yet.
extends RefCounted

const Words := preload("res://src/text/words.gd")
const MEDAL := Color("ffd24a")
const DULL := Color("5a524a")


## Fill a page of the title screen. `t` is the title screen, whose labels and
## styles it borrows.
static func fill(t: Control, col: VBoxContainer) -> void:
	var trophies: RefCounted = t.profile.trophies
	if t.page == "mastery":
		col.add_child(t._wrapped(Words.t("A family whose troops fight in a finished match earns mastery points, win or lose. Stick with a family to earn a bronze, silver and gold frame for its paintings."), 16, t.CREAM))
	else:
		var all: Array = t.catalog.achievements["achievements"]
		col.add_child(t._wrapped(Words.t("%d of %d reached. Each one pays Paint once.", [all.filter(func(a): return trophies.done.has(a["id"])).size(), all.size()]), 16, t.CREAM))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var grid: Control = t._card_grid(scroll)
	if t.page == "mastery":
		for f in _families(t):
			grid.add_child(_family_card(t, f))
	else:
		for a in t.catalog.achievements["achievements"]:
			grid.add_child(_achievement_card(t, a))


## Every family with a mastery of its own, the best known first.
static func _families(t: Control) -> Array:
	var out: Array = []
	for f in t.profile.loadout + t.profile.owned() + t.profile.for_sale():
		var m: String = t.catalog.mastery_family(f)
		if not out.has(m):
			out.append(m)
	var at := {}
	for i in out.size():
		at[out[i]] = i
	out.sort_custom(func(a, b):
		var pa: int = t.profile.trophies.family_points(a)
		var pb: int = t.profile.trophies.family_points(b)
		return pa > pb if pa != pb else at[a] < at[b])
	return out


static func family_name(catalog: RefCounted, presentation: RefCounted, f: String) -> String:
	return Words.t("Your own families") if catalog.progression["player_made"].has(f) else presentation.family_name(f)


static func _card(t: Control, border: Color, size: Vector2, content: Array) -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = size
	panel.add_theme_stylebox_override("panel", t._style(Color(t.INSET, 0.94), border, 2, 10))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	for c in content:
		row.add_child(c)
	return panel


static func _achievement_card(t: Control, a: Dictionary) -> Control:
	var words: Dictionary = t.presentation.achievement(a["id"])
	var trophies: RefCounted = t.profile.trophies
	var got: bool = trophies.done.has(a["id"])
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 3)
	v.add_child(t._label(words["name"], 18, Color.WHITE if got else t.CREAM))
	v.add_child(t._wrapped(words["text"], 14, Color(0.92, 0.9, 0.86)))
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	v.add_child(foot)
	if got:
		foot.add_child(t._label(Words.t("Reached"), 14, MEDAL))
	else:
		foot.add_child(bar(trophies.value(a), a["goal"], "%s / %s" % [commas(trophies.value(a)), commas(a["goal"])], t.GILT))
	if int(a["paint"]) > 0 and not got:
		foot.add_child(t._price_tag(a["paint"], 14))
	return _card(t, t.GILT if got else DULL, Vector2(502, 104), [medal(t.presentation.trophy_art(a["id"]), MEDAL if got else DULL, "", 64, got), v])


static func _family_card(t: Control, f: String) -> Control:
	var trophies: RefCounted = t.profile.trophies
	var level: int = trophies.level(f)
	var look: Dictionary = t.presentation.mastery(level)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 3)
	v.add_child(t._one_line(family_name(t.catalog, t.presentation, f), 18, t.presentation.family_color(f).lightened(0.4)))
	v.get_child(0).horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	v.add_child(t._label(Words.t("Mastery %d: %s", [level, look["name"]]) if level > 0 else look["name"], 14, t.CREAM))
	v.add_child(progress(trophies, t.catalog, f, t.presentation.family_color(f)))
	var next := next_reward(t.catalog, t.presentation, level)
	v.add_child(t._wrapped(next if next != "" else Words.t("Every reward earned"), 14, t.GILT.lightened(0.3)))
	return _card(t, Color(look["color"]) if level > 0 else DULL, Vector2(502, 104), [
		badge(t.presentation, level, 56), t._icon(t._first_troop(f), t.presentation.family_color(f), Vector2(64, 76)), v])


## "Mastery 3 brings: Bronze frame", or "" when nothing more is to come.
static func next_reward(catalog: RefCounted, presentation: RefCounted, level: int) -> String:
	var levels: Array = catalog.achievements["mastery"]
	for i in range(level, levels.size()):
		if levels[i]["reward"] != "":
			var r: Dictionary = presentation.reward(levels[i]["reward"])
			return Words.t("At mastery %d: %s %s", [i + 1, r["name"], r["text"]])
	return ""


## The reward a family's paintings wear at a level: the last one passed.
static func frame_at(catalog: RefCounted, level: int) -> String:
	var out := ""
	for l in catalog.achievements["mastery"].slice(0, level):
		if l["reward"] != "":
			out = l["reward"]
	return out


## Which frame each painting of a seat hangs in: painting -> reward id.
static func frames(catalog: RefCounted, levels: Dictionary) -> Dictionary:
	var out := {}
	for f in levels:
		var id := frame_at(catalog, int(levels[f]))
		if id != "" and catalog.families.has(f):
			for role in catalog.ROLES:
				out[catalog.painting_of(f, role)] = id
	return out


static func progress(trophies: RefCounted, catalog: RefCounted, f: String, col: Color) -> Control:
	var left: Array = trophies.to_next(f)
	if left.is_empty():
		return bar(1, 1, Words.t("%s points", commas(trophies.family_points(f))), col)
	return bar(left[0], left[1], "%s / %s" % [commas(left[0]), commas(left[1])], col)


static func badge(presentation: RefCounted, level: int, px: float) -> Control:
	return medal(presentation.trophy_art("mastery_%d" % level), Color(presentation.mastery(level)["color"]), str(level) if level > 0 else "", px, level > 0)


## The picture, or a plain medal in `col` with a number or a star on it.
static func medal(art: Texture2D, col: Color, text: String, px: float, got: bool) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(px, px)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var mid := c.size / 2.0
		var r := px * 0.46
		if art != null:
			var s := art.get_size() * (px / maxf(art.get_width(), art.get_height()))
			c.draw_texture_rect(art, Rect2(mid - s / 2.0, s), false, Color.WHITE if got else Color(0.35, 0.33, 0.32))
			return
		c.draw_circle(mid, r, col.darkened(0.45), true, -1.0, true)
		c.draw_circle(mid, r * 0.86, col, true, -1.0, true)
		c.draw_circle(mid, r * 0.72, col.darkened(0.2), true, -1.0, true)
		if text == "":
			var star := PackedVector2Array()
			for i in 10:
				star.append(mid + Vector2.from_angle(-PI / 2.0 + TAU * i / 10.0) * r * (0.55 if i % 2 == 0 else 0.24))
			c.draw_colored_polygon(star, col.lightened(0.45 if got else 0.15))
		else:
			var font := c.get_theme_default_font()
			var size := int(px * 0.5)
			var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
			var at := mid + Vector2(-w.x / 2.0, size * 0.36)
			c.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(0.1, 0.07, 0.05))
			c.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color.WHITE))
	return c


static func bar(have: int, need: int, text: String, col: Color) -> Control:
	var b := ProgressBar.new()
	b.max_value = maxi(need, 1)
	b.value = have
	b.show_percentage = false
	b.custom_minimum_size.y = 18
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for part in [["background", Color("2a221b")], ["fill", col.darkened(0.3)]]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = part[1]
		sb.set_corner_radius_all(4)
		b.add_theme_stylebox_override(part[0], sb)
	var l := Label.new()
	l.text = text
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.04))
	l.add_theme_constant_override("outline_size", 4)
	b.add_child(l)
	return b


static func commas(n: int) -> String:
	var s := str(n)
	var i := s.length() - 3
	while i > 0:
		s = s.insert(i, ",")
		i -= 3
	return s


# --- end of a match -------------------------------------------------------------

## Entries after the first few in the end screen's row are only counted.
const NEWS_SHOWN := 2


## What a match brought (profile.record_match), for the statistics page:
## every family's progress and the new achievements, or null for nothing.
static func news(catalog: RefCounted, presentation: RefCounted, trophies: RefCounted, got: Dictionary) -> Control:
	if got["mastery"].is_empty() and got["achievements"].is_empty():
		return null
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	for m in got["mastery"]:
		var f: String = m["family"]
		var up: bool = m["level"] > m["before"]
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 1)
		v.custom_minimum_size.x = 118
		v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var name := _small(family_name(catalog, presentation, f) + (Words.t(", level %d!", m["level"]) if up else ""), MEDAL if up else presentation.family_color(f).lightened(0.4))
		name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		v.add_child(name)
		v.add_child(progress(trophies, catalog, f, presentation.family_color(f)))
		var cell := HBoxContainer.new()
		cell.tooltip_text = Words.t("%s: +%d mastery points. %s", [family_name(catalog, presentation, f), m["gained"], next_reward(catalog, presentation, m["level"])])
		cell.add_child(badge(presentation, m["level"], 36))
		cell.add_child(v)
		row.add_child(cell)
	for a in got["achievements"].slice(0, NEWS_SHOWN):
		var words: Dictionary = presentation.achievement(a["id"])
		var m := medal(presentation.trophy_art(a["id"]), MEDAL, "", 40, true)
		m.mouse_filter = Control.MOUSE_FILTER_STOP
		m.tooltip_text = Words.t("%s: %s. +%d Paint", [words["name"], words["text"], a["paint"]])
		row.add_child(m)
	if not got["achievements"].is_empty():
		var n: int = got["achievements"].size()
		var paid := 0
		for a in got["achievements"]:
			paid += int(a["paint"])
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		v.add_child(_small(presentation.achievement(got["achievements"][0]["id"])["name"] if n == 1 else Words.t("%d new achievements", n), MEDAL))
		v.add_child(_small(Words.t("Achievement, +%d Paint", paid) if n == 1 else Words.t("+%d Paint", paid), Color("ff8fc0")))
		row.add_child(v)
	return row


static func _small(text: String, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.04))
	l.add_theme_constant_override("outline_size", 4)
	return l
