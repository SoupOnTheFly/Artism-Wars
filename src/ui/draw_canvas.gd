## The sheet of paper in the art studio: shows a drawing, draws on it with
## the chosen tool, and keeps undo steps.
extends Control

const Drawing := preload("res://src/art/drawing.gd")

## The picture or its tags changed (a stroke ended, a fill, an undo).
signal edited
## The mouse wheel asks for a bigger (+1) or smaller (-1) brush.
signal size_wheel(step: int)

const PAPER := Color("f6efe0")
const GROUND_Y := 240.0
const UNDO_MAX := 40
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
var tool := "brush"           # brush, eraser, fill, tag, tag_fill
var part := Drawing.BODY
var color := Color("2b2320")
var radius := 5.0

var _undo: Array = []
var _redo: Array = []
var _last := Vector2.INF      # last point of the stroke under way
var _mouse := Vector2.INF
var _art_tex: ImageTexture
var _tag_tex: ImageTexture
var _picture: TextureRect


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
	var over := Control.new()
	over.set_anchors_preset(Control.PRESET_FULL_RECT)
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	over.draw.connect(func(): _draw_cursor(over))
	add_child(over)
	mouse_exited.connect(func():
		_mouse = Vector2.INF
		over.queue_redraw())
	gui_input.connect(func(_e): over.queue_redraw())
	resized.connect(_place)


func open(d: RefCounted) -> void:
	drawing = d
	_undo = []
	_redo = []
	_last = Vector2.INF
	_art_tex = ImageTexture.create_from_image(d.art)
	_tag_tex = ImageTexture.create_from_image(d.tags)
	_picture.texture = _art_tex
	(_picture.material as ShaderMaterial).set_shader_parameter("tags", _tag_tex)
	show_tool()


## Tagging tools tint the picture by part.
func show_tool() -> void:
	(_picture.material as ShaderMaterial).set_shader_parameter("strength", 0.62 if tool.begins_with("tag") else 0.0)
	queue_redraw()


## The square the paper fills, in the middle of the control.
func _paper() -> Rect2:
	var side := minf(size.x, size.y)
	return Rect2((size - Vector2(side, side)) / 2.0, Vector2(side, side))


func _place() -> void:
	var r := _paper()
	_picture.position = r.position
	_picture.size = r.size
	queue_redraw()


func _to_drawing(p: Vector2) -> Vector2:
	var r := _paper()
	return (p - r.position) / r.size.x * Drawing.SIZE


func _draw() -> void:
	var r := _paper()
	var k := r.size.x / Drawing.SIZE
	draw_rect(r, PAPER)
	var faint := Color(0.45, 0.36, 0.28, 0.35)
	var y := r.position.y + GROUND_Y * k
	draw_dashed_line(Vector2(r.position.x + 12, y), Vector2(r.end.x - 12, y), faint, 2.0, 10.0)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(r.position.x + 14, y + 22), "ground", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, faint)
	draw_string(font, Vector2(r.end.x - 190, r.position.y + 26), "faces this way", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, faint)
	var tip := Vector2(r.end.x - 22, r.position.y + 21)
	draw_line(tip - Vector2(52, 0), tip, faint, 3.0)
	draw_line(tip - Vector2(12, 8), tip, faint, 3.0)
	draw_line(tip - Vector2(12, -8), tip, faint, 3.0)


func _draw_cursor(on: Control) -> void:
	if _mouse == Vector2.INF:
		return
	var r := maxf(radius * _paper().size.x / Drawing.SIZE, 2.0)
	if tool == "fill" or tool == "tag_fill":
		r = 5.0
	on.draw_arc(_mouse, r + 1.0, 0, TAU, 40, Color(1, 1, 1, 0.9), 1.0)
	on.draw_arc(_mouse, r, 0, TAU, 40, PART_COLORS[part] if tool.begins_with("tag") else Color.BLACK, 1.5)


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
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_press(_to_drawing(event.position))
			else:
				_release()
			accept_event()
	elif event is InputEventMouseMotion:
		_mouse = event.position
		if _last != Vector2.INF:
			_drag(_to_drawing(event.position))
		accept_event()


func _press(p: Vector2) -> void:
	var cell := Vector2i(p.floor())
	if (tool == "fill" or tool == "tag_fill") and not Drawing.inside(cell):
		return
	_remember()
	match tool:
		"fill":
			drawing.fill(cell, color, part)
			_changed()
		"tag_fill":
			drawing.tag_fill(cell, part)
			_changed()
		_:
			_last = p
			_apply(p, p)


func _drag(p: Vector2) -> void:
	_apply(_last, p)
	_last = p


func _release() -> void:
	if _last != Vector2.INF:
		_last = Vector2.INF
		edited.emit()


func _apply(a: Vector2, b: Vector2) -> void:
	match tool:
		"brush":
			drawing.stroke(a, b, radius, color, part)
		"eraser":
			drawing.erase(a, b, radius)
		"tag":
			drawing.tag_stroke(a, b, radius, part)
	_show_pixels()


func _show_pixels() -> void:
	_art_tex.update(drawing.art)
	_tag_tex.update(drawing.tags)


func _changed() -> void:
	_show_pixels()
	edited.emit()


func _remember() -> void:
	_undo.append(drawing.snapshot())
	if _undo.size() > UNDO_MAX:
		_undo.pop_front()
	_redo = []


func undo() -> void:
	_step(_undo, _redo)


func redo() -> void:
	_step(_redo, _undo)


func _step(from: Array, to: Array) -> void:
	if from.is_empty() or _last != Vector2.INF:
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
