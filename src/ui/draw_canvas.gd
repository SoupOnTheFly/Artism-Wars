## The sheet of paper in the art studio: shows a drawing, draws on it with
## the chosen tool, and keeps undo steps.
extends Control

const Words := preload("res://src/text/words.gd")
const Drawing := preload("res://src/art/drawing.gd")
const Shapes := preload("res://src/art/shapes.gd")

## The picture or its tags changed (a stroke ended, a fill, an undo).
signal edited
## The mouse wheel asks for a bigger (+1) or smaller (-1) brush.
signal size_wheel(step: int)
## The color picker tool was used on paint of this color; `second` when
## with the right button.
signal color_picked(c: Color, second: bool)

const GROUND_Y := 240.0
const UNDO_MAX := 40
## Shapes grow with the brush size, but a brush's width is far too small
## for a body: a shape reaches this many brush radii from its middle.
const SHAPE_GROW := 3.0
## Thickness of a hollow shape's edge, as a part of its reach.
const SHAPE_EDGE := 0.16
## Shift turns lines in steps of this angle.
const LINE_SNAP := PI / 12.0
## Tints of body, hands and legs; the studio's part buttons match.
const PART_COLORS := [Color("4d8dff"), Color("ff9430"), Color("37c25e")]
## Smooths the enlarged pixels (weighting by alpha, so edges get no dark
## rim) and tints them by part.
const TINT := "shader_type canvas_item;
uniform sampler2D tags : filter_nearest;
uniform float strength = 0.0;
uniform vec4 parts[3] : source_color;
void fragment() {
	ivec2 last = textureSize(TEXTURE, 0) - 1;
	vec2 at = UV * vec2(textureSize(TEXTURE, 0)) - 0.5;
	vec2 f = fract(at);
	vec4 sum = vec4(0.0);
	for (int i = 0; i < 4; i++) {
		ivec2 off = ivec2(i % 2, i / 2);
		ivec2 cell = clamp(ivec2(floor(at)) + off, ivec2(0), last);
		vec4 c = texelFetch(TEXTURE, cell, 0);
		int part = clamp(int(texelFetch(tags, cell, 0).r * 255.0 + 0.5), 0, 2);
		c.rgb = mix(c.rgb, parts[part].rgb, strength) * c.a;
		sum += c * mix(1.0 - f.x, f.x, float(off.x)) * mix(1.0 - f.y, f.y, float(off.y));
	}
	COLOR = vec4(sum.rgb / max(sum.a, 0.001), sum.a);
}"

var drawing: RefCounted
## The color behind the drawing. Never part of it: empty paper stays
## see-through in battle.
var paper := Color("f6efe0"):
	set(c):
		paper = c
		queue_redraw()
		_over.queue_redraw()
var tool := "brush"           # brush, line, shape, fill, eraser, pick, tag, tag_fill
var part := Drawing.BODY
var color := Color("2b2320")   # the left button's
var color2 := Color.WHITE       # the right button's
var radius := 5.0
var shape := "circle"
var hollow := false           # shapes: only the edge
var turn := 0.0               # shapes: radians
## Everything but the fills and the color picker works on both halves.
var symmetry := false
## The paper holds a projectile: no ground to stand on.
var flying := false

var _undo: Array = []
var _redo: Array = []
var _last := Vector2.INF      # last point of the stroke under way
var _start := Vector2.INF     # where the line or shape being placed was pressed
var _end := Vector2.INF       # where it is now; it lands when the button is let go
var _held := 0                # the mouse button that is drawing
var _mouse := Vector2.INF
var _art_tex: ImageTexture
var _tag_tex: ImageTexture
var _picture: TextureRect
var _over: Control


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_CLICK
	clip_contents = true
	_picture = TextureRect.new()
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sh := Shader.new()
	sh.code = TINT
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("parts", PackedColorArray(PART_COLORS))
	_picture.material = mat
	add_child(_picture)
	_over = Control.new()
	_over.set_anchors_preset(Control.PRESET_FULL_RECT)
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.draw.connect(func(): _draw_cursor(_over))
	add_child(_over)
	mouse_exited.connect(func():
		_mouse = Vector2.INF
		_over.queue_redraw())
	gui_input.connect(func(_e): _over.queue_redraw())
	resized.connect(_place)


## `steps` brings back the undo steps from `history`.
func open(d: RefCounted, steps := [[], []]) -> void:
	drawing = d
	_undo = steps[0]
	_redo = steps[1]
	_last = Vector2.INF
	_held = 0
	_start = Vector2.INF
	_art_tex = ImageTexture.create_from_image(d.art)
	_tag_tex = ImageTexture.create_from_image(d.tags)
	_picture.texture = _art_tex
	(_picture.material as ShaderMaterial).set_shader_parameter("tags", _tag_tex)
	show_tool()


func history() -> Array:
	return [_undo, _redo]


## The tool or one of its settings changed. Tagging tools tint the picture
## by part. A line or shape not yet let go is dropped.
func show_tool() -> void:
	_start = Vector2.INF
	_over.queue_redraw()
	(_picture.material as ShaderMaterial).set_shader_parameter("strength", 0.62 if tool.begins_with("tag") else 0.0)
	queue_redraw()


## The square the paper fills, in the middle of the control.
func _paper() -> Rect2:
	var side := minf(size.x, size.y)
	return Rect2((size - Vector2(side, side)) / 2.0, Vector2(side, side))


func _paper_is_light() -> bool:
	return paper.get_luminance() > 0.4


func _place() -> void:
	var r := _paper()
	_picture.position = r.position
	_picture.size = r.size
	queue_redraw()


func _to_drawing(p: Vector2) -> Vector2:
	var r := _paper()
	return (p - r.position) / r.size.x * Drawing.SIZE


func _to_screen(p: Vector2) -> Vector2:
	var r := _paper()
	return r.position + p / Drawing.SIZE * r.size.x


func _draw() -> void:
	var r := _paper()
	var k := r.size.x / Drawing.SIZE
	draw_rect(r, paper)
	var faint := Color(0.45, 0.36, 0.28, 0.35) if _paper_is_light() else Color(1, 1, 1, 0.45)
	var y := r.get_center().y if flying else r.position.y + GROUND_Y * k
	draw_dashed_line(Vector2(r.position.x + 12, y), Vector2(r.end.x - 12, y), faint, 2.0, 10.0)
	var font := ThemeDB.fallback_font
	if not flying:
		draw_string(font, Vector2(r.position.x + 14, y + 22), Words.t("ground"), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, faint)
	draw_string(font, Vector2(r.position.x, r.position.y + 26), Words.t("flies this way") if flying else Words.t("faces this way"), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 84, 15, faint)
	var tip := Vector2(r.end.x - 22, r.position.y + 21)
	draw_line(tip - Vector2(52, 0), tip, faint, 3.0)
	draw_line(tip - Vector2(12, 8), tip, faint, 3.0)
	draw_line(tip - Vector2(12, -8), tip, faint, 3.0)


func _draw_cursor(on: Control) -> void:
	if symmetry:
		var sheet := _paper()
		var x := sheet.get_center().x
		on.draw_dashed_line(Vector2(x, sheet.position.y), Vector2(x, sheet.end.y),
			Color(0.3, 0.5, 0.9, 0.5) if _paper_is_light() else Color(1, 1, 1, 0.5), 1.5, 8.0)
	if _mouse == Vector2.INF:
		return
	if tool == "shape":
		_draw_shape_ghost(on)
		return
	if tool == "line" and _start != Vector2.INF:
		_draw_line_ghost(on)
	var r := maxf(radius * _paper().size.x / Drawing.SIZE, 2.0)
	if tool in ["fill", "tag_fill", "pick"]:
		r = 5.0
	on.draw_arc(_mouse, r + 1.0, 0, TAU, 40, Color(1, 1, 1, 0.9), 1.0)
	on.draw_arc(_mouse, r, 0, TAU, 40, PART_COLORS[part] if tool.begins_with("tag") else Color.BLACK, 1.5)


func _draw_line_ghost(on: Control) -> void:
	var r := maxf(radius * _paper().size.x / Drawing.SIZE, 1.0)
	for ends in _both_sides(PackedVector2Array([_start, _end])):
		var a := _to_screen(ends[0])
		var b := _to_screen(ends[1])
		on.draw_line(a, b, _ink(), r * 2.0)
		on.draw_circle(a, r, _ink())
		on.draw_circle(b, r, _ink())


## The shape as it would land, a little see-through.
func _draw_shape_ghost(on: Control) -> void:
	var at := _to_drawing(_mouse) if _start == Vector2.INF else _end
	for pts in _both_sides(_shape_points(at)):
		var seen := PackedVector2Array()
		for p in pts:
			seen.append(_to_screen(p))
		var closed := seen.duplicate()
		closed.append(seen[0])
		if hollow:
			on.draw_polyline(closed, Color(_ink(), 0.7), _shape_edge() * _paper().size.x / Drawing.SIZE)
		else:
			on.draw_colored_polygon(seen, Color(_ink(), 0.7))
			on.draw_polyline(closed, Color(1, 1, 1, 0.9), 3.0)
			on.draw_polyline(closed, Color.BLACK, 1.5)


func _shape_points(at: Vector2) -> PackedVector2Array:
	return Shapes.outline(shape, at, radius * SHAPE_GROW, turn)


## Thickness of the edge to draw, 0 for a solid shape.
func _shape_edge() -> float:
	return maxf(radius * SHAPE_GROW * SHAPE_EDGE, 2.0) if hollow else 0.0


## The points, and with symmetry on also their mirror image.
func _both_sides(pts: PackedVector2Array) -> Array:
	return [pts, Shapes.mirrored(pts, Drawing.SIZE)] if symmetry else [pts]


func _gui_input(event: InputEvent) -> void:
	if drawing == null:
		return
	if event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			size_wheel.emit(1)
			accept_event()
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			size_wheel.emit(-1)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT:
			_mouse = event.position
			# One button draws at a time.
			if event.pressed and _held == 0:
				_held = event.button_index
				_press(_to_drawing(event.position))
			elif not event.pressed and _held == event.button_index:
				_release()
				_held = 0
			accept_event()
	elif event is InputEventMouseMotion:
		_mouse = event.position
		if _last != Vector2.INF or _start != Vector2.INF:
			_drag(_to_drawing(event.position), event.shift_pressed)
		accept_event()


## The color of the button that is drawing.
func _ink() -> Color:
	return color2 if _held == MOUSE_BUTTON_RIGHT else color


func _press(p: Vector2) -> void:
	var cell := Vector2i(p.floor())
	if (tool == "fill" or tool == "tag_fill") and not Drawing.inside(cell):
		return
	if tool == "line" or tool == "shape":
		_start = p
		_end = p
		return
	if tool == "pick":
		if Drawing.inside(cell) and drawing.art.get_pixelv(cell).a > 0.5:
			color_picked.emit(drawing.art.get_pixelv(cell), _held == MOUSE_BUTTON_RIGHT)
		return
	_remember()
	match tool:
		"fill":
			drawing.fill(cell, _ink(), part)
			_changed()
		"tag_fill":
			drawing.tag_fill(cell, part)
			_changed()
		_:
			_last = p
			_apply(p, p)


func _drag(p: Vector2, snap := false) -> void:
	if _start != Vector2.INF:
		_end = p
		if snap and tool == "line":
			_end = _start + Vector2.from_angle(snappedf((p - _start).angle(), LINE_SNAP)) * p.distance_to(_start)
		return
	_apply(_last, p)
	_last = p


func _release() -> void:
	if _start != Vector2.INF:
		_land()
	if _last != Vector2.INF:
		_last = Vector2.INF
		edited.emit()


## Paint the line or shape being placed. One that missed the paper is no
## undo step.
func _land() -> void:
	var before: Array = drawing.snapshot()
	if tool == "line":
		for ends in _both_sides(PackedVector2Array([_start, _end])):
			drawing.stroke(ends[0], ends[1], radius, _ink(), part)
	else:
		for pts in _both_sides(_shape_points(_end)):
			drawing.shape(pts, _shape_edge(), _ink(), part)
	_start = Vector2.INF
	if drawing.snapshot() != before:
		_remember(before)
		_changed()


func _apply(a: Vector2, b: Vector2) -> void:
	for ends in _both_sides(PackedVector2Array([a, b])):
		match tool:
			"brush":
				drawing.stroke(ends[0], ends[1], radius, _ink(), part)
			"eraser":
				drawing.erase(ends[0], ends[1], radius)
			"tag":
				drawing.tag_stroke(ends[0], ends[1], radius, part)
	_show_pixels()


func _show_pixels() -> void:
	_art_tex.update(drawing.art)
	_tag_tex.update(drawing.tags)


func _changed() -> void:
	_show_pixels()
	edited.emit()


## Keep an undo step: the drawing as it is now, or `before`.
func _remember(before: Array = drawing.snapshot()) -> void:
	_undo.append(before)
	if _undo.size() > UNDO_MAX:
		_undo.pop_front()
	_redo = []


func undo() -> void:
	_step(_undo, _redo)


func redo() -> void:
	_step(_redo, _undo)


func _step(from: Array, to: Array) -> void:
	if from.is_empty() or _last != Vector2.INF or _start != Vector2.INF:
		return
	to.append(drawing.snapshot())
	drawing.restore(from.pop_back())
	_changed()


func mirror() -> void:
	_remember()
	drawing.mirror()
	_changed()


func wipe() -> void:
	_remember()
	drawing.wipe()
	_changed()
