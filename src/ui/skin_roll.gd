## The map skin roll at the start of a match (Mike: 3 votes out of 5 win 3
## times out of 5). A brush runs along a bar with one stretch per skin, as
## long as its share of the votes, and stops on the winner. The host has
## already rolled (lobby.gd roll_skin): this only shows it, over the opening
## pause, and hides the field until the winner is known.
extends Control

const UserSettings := preload("res://src/ui/user_settings.gd")
const Words := preload("res://src/text/words.gd")

const SPIN_S := 2.8
const HOLD_S := 1.1
const FADE_S := 0.5
const GILT := Color("c9a24a")
const CREAM := Color(1, 0.93, 0.78)

var presentation: RefCounted
var _parts: Array = []        # [{"id", "votes", "tex"}]
var _total := 0
var _stop := 0.0              # where the brush ends, 0..1 along the bar
var _winner := ""
var _age := -1.0


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


## Show the roll in these match settings; nothing to show without a
## contested vote. The settings come from the host, so check them.
func start(p_presentation: RefCounted, settings: Dictionary) -> void:
	presentation = p_presentation
	visible = false
	_parts = []
	_total = 0
	_winner = presentation.skin_id
	var votes: Variant = settings.get("skin_votes", {})
	if not votes is Dictionary:
		return
	var before := 0
	for id in votes:
		if id is String and presentation.skins.has(id) and votes[id] is int and votes[id] > 0 and votes[id] <= 64:
			if id == _winner:
				before = _total
			_parts.append({"id": id, "votes": votes[id], "tex": presentation.skin_art(id, "preview")})
			_total += votes[id]
	if _parts.size() < 2 or not votes.has(_winner):
		return
	var ticket: Variant = settings.get("skin_ticket", 0)
	var last: int = before + int(votes[_winner]) - 1
	_stop = (clampi(ticket if ticket is int else before, before, last) + 0.5) / _total
	_age = SPIN_S if UserSettings.value("access/calm") else 0.0   # only the result, without the spin
	modulate.a = 1.0
	visible = true


func _process(delta: float) -> void:
	if visible:
		_age += minf(delta, 0.1)   # setting up the field can take a moment
		modulate.a = clampf((SPIN_S + HOLD_S + FADE_S - _age) / FADE_S, 0.0, 1.0)
		mouse_filter = Control.MOUSE_FILTER_STOP if _age < SPIN_S else Control.MOUSE_FILTER_IGNORE
		queue_redraw()
		if modulate.a <= 0.0:
			visible = false


## A click hurries it along.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_age = maxf(_age, SPIN_S)
		accept_event()


## The brush's place on the bar: back and forth, slowing onto its stop.
func brush_at(age: float) -> float:
	var t := 1.0 - pow(1.0 - clampf(age / SPIN_S, 0.0, 1.0), 3.0)
	return pingpong(t * (6.0 + _stop), 1.0)


func _draw() -> void:
	var font := get_theme_default_font()
	var done := _age >= SPIN_S
	draw_rect(Rect2(Vector2.ZERO, size), Color("2a1e2e"))
	var w := minf(size.x * 0.8, 1000.0)
	var bar := Rect2((size.x - w) * 0.5, size.y * 0.5 - 100.0, w, 200.0)
	_text(font, Vector2(size.x * 0.5, bar.position.y - 100.0), "%s!" % presentation.skin_name(_winner) if done else Words.t("Rolling for the map skin"), 44, GILT.lightened(0.35) if done else CREAM)
	var x := bar.position.x
	for part in _parts:
		var r := Rect2(x, bar.position.y, w * part["votes"] / _total, bar.size.y)
		x += r.size.x
		var lit: bool = not done or part["id"] == _winner
		var tint := Color.WHITE if lit else Color(0.35, 0.33, 0.36)
		var tex: Texture2D = part["tex"]
		if tex != null:
			# Crop the preview to the stretch instead of squashing it.
			var ts := tex.get_size()
			var k := minf(ts.x / r.size.x, ts.y / r.size.y)
			draw_texture_rect_region(tex, r, Rect2((ts - r.size * k) * 0.5, r.size * k), tint)
		else:
			draw_rect(r, Color.html(str(presentation.skin(part["id"]).get("ground", {}).get("grass", "#777777"))) * tint)
		draw_rect(r, GILT if lit else GILT.darkened(0.5), false, 6.0 if done and lit else 3.0)
		var mid := r.get_center().x
		var fit := clampi(int(r.size.x / 9.0), 12, 24)
		_text(font, Vector2(mid, bar.end.y + 34.0), presentation.skin_name(part["id"]), fit, Color.WHITE if lit else Color.GRAY)
		_text(font, Vector2(mid, bar.end.y + 62.0), Words.t("%d of %d votes", [part["votes"], _total]), fit - 4 if fit > 16 else fit, CREAM if lit else Color.GRAY)
	# The brush: a wooden handle with a dab of paint on its tip.
	var tip := Vector2(bar.position.x + w * brush_at(_age), bar.position.y + 26.0)
	draw_line(tip + Vector2(0, -30), tip + Vector2(16, -92), Color("1c1512"), 16.0, true)
	draw_line(tip + Vector2(0, -30), tip + Vector2(16, -92), Color("b5793f"), 10.0, true)
	draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-13, -32), tip + Vector2(13, -28)]), Color("1c1512"))
	draw_colored_polygon(PackedVector2Array([tip + Vector2(0, -5), tip + Vector2(-9, -30), tip + Vector2(9, -27)]), Color("ff8fc0"))


func _text(font: Font, at: Vector2, text: String, px: int, col: Color) -> void:
	var o := at - Vector2(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5, 0)
	draw_string_outline(font, o, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 8, Color(0.08, 0.05, 0.04))
	draw_string(font, o, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
