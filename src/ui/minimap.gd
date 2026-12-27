## Minimap in the top right corner: the battlefield seen from
## above, with troops, towers, paintings and the Masterpieces as dots,
## heroes as stars, and the camera's view as a box. Click or drag to move the camera.
## Presentation only: it reads the game view and its last state.
extends Control

const Terrain := preload("res://src/ui/terrain.gd")

var view: Node3D
var _tex: ImageTexture
var _dot: ImageTexture        # a white disc
var _star := _star_picture()  # a hero, white
const DOT_PX := 1.6           # radius of a troop's dot
const STAR_PX := 7.5          # from the middle of a hero's star to its tips
var _most := Vector2.ZERO
var _rect := Rect2()          # map tiles shown
var _dragging := false


## Draw this view's map, as large as its shape allows within `most`.
func setup(p_view: Node3D, most: Vector2) -> void:
	view = p_view
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_most = most
	var terrain: RefCounted = view.terrain
	_rect = terrain.rect
	custom_minimum_size = (_rect.size * minf(most.x / _rect.size.x, most.y / _rect.size.y)).ceil()
	var cols: Array = Terrain.COLOR_KEYS.map(func(k): return view.presentation.ground(k))
	var w := int(_rect.size.x)
	var h := int(_rect.size.y)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for j in h:
		for i in w:
			var k: int = terrain.kind_at(_rect.position + Vector2(i + 0.5, j + 0.5))
			var c: Color = cols[k]
			if k == Terrain.RIDGE or k == Terrain.WALK or k == Terrain.PAD or k == Terrain.WALL:
				c = c.lightened(0.12)
			img.set_pixel(i, j, c)
	_tex = ImageTexture.create_from_image(img)
	var disc := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for j in 16:
		for i in 16:
			disc.set_pixel(i, j, Color(1, 1, 1, clampf(8.0 - Vector2(i - 7.5, j - 7.5).length(), 0.0, 1.0)))
	_dot = ImageTexture.create_from_image(disc)
	queue_redraw()


## The teams have other colors now.
func recolor() -> void:
	setup(view, _most)


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		queue_redraw()


## Screen rect inside this control where the map is drawn (aspect kept).
func _map_box() -> Rect2:
	if _rect.size.x <= 0:
		return Rect2(Vector2.ZERO, size)
	var s := minf(size.x / _rect.size.x, size.y / _rect.size.y)
	var box := _rect.size * s
	return Rect2((size - box) * 0.5, box)


func _to_px(p: Vector2) -> Vector2:
	var b := _map_box()
	return b.position + (p - _rect.position) / _rect.size * b.size


func _to_map(px: Vector2) -> Vector2:
	var b := _map_box()
	return _rect.position + (px - b.position) / b.size * _rect.size


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.05, 0.06))
	if view == null or _tex == null:
		return
	var b := _map_box()
	draw_texture_rect(_tex, b, false)
	var st: Dictionary = view._state
	if st.is_empty():
		return
	var p: RefCounted = view.presentation
	var tcol := [p.team_color(0), p.team_color(1)]
	for sh in st["strongholds"]:
		var c := _to_px(view.route.point(view._tiles(int(sh["pos"])), 0.0))
		draw_rect(Rect2(c - Vector2(5, 5), Vector2(10, 10)), tcol[int(sh["team"])] if int(sh["hp"]) > 0 else Color.DIM_GRAY)
		draw_rect(Rect2(c - Vector2(5, 5), Vector2(10, 10)), Color.BLACK, false, 1.0)
	for s in st.get("structures", []):
		var c2 := _to_px(view.route.point(view._tiles(int(s["pos"])), view._tiles(int(s["lat"]))))
		draw_rect(Rect2(c2 - Vector2(2.5, 2.5), Vector2(5, 5)), tcol[int(s["team"])].darkened(0.2))
	for pr in st["producers"]:
		var c3 := _to_px(view._mp(pr["at"]))
		draw_rect(Rect2(c3 - Vector2(2, 2), Vector2(4, 4)), Color(0.96, 0.92, 0.8))
	# Troops: dots in map tiles, all in one draw (troops.gd).
	var chosen = view.troops.spot_of(view.selected_unit)
	if chosen != null and not view.troops.heroes().any(func(u): return int(u["id"]) == view.selected_unit):
		draw_circle(_to_px(Vector2(chosen.x, chosen.z)), 4.5, Color.WHITE)
	var scale_px := b.size.x / _rect.size.x
	(view.troops.dots.mesh as QuadMesh).size = Vector2.ONE * DOT_PX * 2.0 / scale_px
	draw_set_transform(b.position - _rect.position * scale_px, 0.0, Vector2.ONE * scale_px)
	draw_multimesh(view.troops.dots, _dot)
	draw_set_transform(Vector2.ZERO)
	for s2 in st["seats"]:
		if int(s2["seat"]) != view.my_seat:
			continue
		for w in s2["builders"]:
			if int(w.get("dead_until", 0)) > 0:
				continue
			var c5 := _to_px(view._worker_map_point(s2, w))
			draw_circle(c5, 2.5, Color.WHITE if view.selected_workers.has(w["id"]) or w["id"] == view.selected_worker else Color(1, 1, 0.6))
	_draw_lanes()
	var corners: PackedVector2Array = view.view_corners()
	if corners.size() == 4:
		var pts := PackedVector2Array()
		for c6 in corners:
			pts.append(_to_px(c6).clamp(b.position, b.end))
		pts.append(pts[0])
		draw_polyline(pts, Color.WHITE, 1.0)
	for m in view.monsters():
		var c7 := _to_px(view.route.point(view._tiles(int(m["pos"])), view._tiles(int(m["lat"]))))
		draw_circle(c7, 7.5, Color.BLACK)
		draw_circle(c7, 6.0, Color(str(p.monster(m["kind"])["color"])))
		draw_circle(c7, 2.0, Color.BLACK)
	for u in view.troops.heroes():
		var spot = view.troops.spot_of(int(u["id"]))
		if spot != null:
			_draw_star(_to_px(Vector2(spot.x, spot.z)), tcol[int(u["team"])].lightened(0.15), Color.WHITE if int(u["id"]) == view.selected_unit else p.hero_border())


## A hero: a star in its team's color with a bright border, and a thin
## black line around that so it stands out on any ground.
func _draw_star(at: Vector2, fill: Color, border: Color) -> void:
	for layer in [[4.5, Color.BLACK], [3.0, border], [0.0, fill]]:
		var half: Vector2 = Vector2.ONE * (STAR_PX + layer[0])
		draw_texture_rect(_star, Rect2(at - half, half * 2.0), false, layer[1])


## A white star with soft edges, its tips on the rim of the picture.
static func _star_picture() -> ImageTexture:
	var n := 64
	var pts := PackedVector2Array()
	for k in 10:
		pts.append(Vector2.UP.rotated(TAU * k / 10.0) * (n * 0.5 if k % 2 == 0 else n * 0.27))
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for j in n:
		for i in n:
			var inside := Geometry2D.is_point_in_polygon(Vector2(i + 0.5 - n * 0.5, j + 0.5 - n * 0.5), pts)
			img.set_pixel(i, j, Color(1, 1, 1, 1.0 if inside else 0.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## The number of each lane, and the one the selected painting feeds.
func _draw_lanes() -> void:
	var route: RefCounted = view.route
	if route.lanes.is_empty():
		return
	if view.shown_lane >= 0:
		var line := PackedVector2Array()
		var to: float = route.length if view.my_team == 0 else 0.0
		for i in 41:
			var pos := lerpf(view.shown_lane_from, to, i / 40.0)
			line.append(_to_px(route.point(pos, route.lane_center(view.shown_lane, pos))))
		draw_polyline(line, Color(1, 0.9, 0.3), 2.0)
	var font := get_theme_default_font()
	var mid: float = route.length * 0.5
	for k in route.lane_count():
		var at := _to_px(route.point(mid, route.lane_center(k, mid)))
		var text := str(k + 1)
		var half := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13) * 0.5
		var from := at + Vector2(-half.x, half.y * 0.6)
		draw_string_outline(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color.BLACK)
		draw_string(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 0.9, 0.3) if k == view.shown_lane else Color.WHITE)


func _gui_input(event: InputEvent) -> void:
	if view == null:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		if event.pressed:
			view.look_at_map(_to_map(event.position))
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		view.look_at_map(_to_map(event.position))
		accept_event()
