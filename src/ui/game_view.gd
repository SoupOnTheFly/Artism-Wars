## Top-down placeholder view of a match. Draws whatever state it is given
## (a local simulation snapshot or a host snapshot) and interpolates only the
## visuals between updates. It never changes match state.
##
## Workshops are drawn as framed paintings with a portal in the middle;
## troops are drawn by role (circle front line, triangle ranged, square
## siege) in their team color with a ring in their dimension's color.
extends Node2D

signal spot_clicked(spot: Array)
signal spot_right_clicked(spot: Array)

const TILE_PX := 16.0
const CELL_TILES := 2.5
const CANVAS_TILES := 2.0
const YARD_FRONT_TILES := 9.0

var catalog: RefCounted
var presentation: RefCounted
var my_seat: int = -1
var my_team: int = 0
## Grid spot [col, row] selected in my yard, or [] for none.
var selected_spot: Array = []
var selected_worker: String = "lead"

var _state: Dictionary = {}
var _prev: Dictionary = {}         # unit id -> Vector2 at previous update
var _interval: float = 0.05
var _since_update: float = 0.0
var _flashes: Array = []           # {from: Vector2, to: Vector2, ttl: float, color: Color}
var _camera: Camera2D
var _font: Font
var _unit_family: Dictionary = {}  # unit id (rules) -> family for the ring color
var _hover_spot: Array = []


func _ready() -> void:
	_font = ThemeDB.fallback_font
	_camera = Camera2D.new()
	add_child(_camera)
	_camera.make_current()
	if catalog != null:
		_fit_camera()


func setup(p_catalog: RefCounted, p_presentation: RefCounted, seat_id: int, team: int) -> void:
	catalog = p_catalog
	presentation = p_presentation
	my_seat = seat_id
	my_team = team
	_state = {}
	_prev = {}
	_flashes = []
	selected_spot = []
	selected_worker = "lead"
	_unit_family = {}
	for bid in catalog.buildings:
		var b: Dictionary = catalog.buildings[bid]
		for uid in b["tier_of"]:
			_unit_family[uid] = b["families"]
	if _camera:
		_fit_camera()
		center_on_yard()


func set_state(state: Dictionary, interval: float) -> void:
	var prev := {}
	for u in _state.get("units", []):
		prev[u["id"]] = _lerped(u)
	_prev = prev
	_state = state
	_interval = maxf(interval, 0.001)
	_since_update = 0.0
	queue_redraw()


func show_events(list: Array) -> void:
	if _state.is_empty():
		return
	var by_id := {}
	for u in _state.get("units", []):
		by_id[u["id"]] = u
	for e in list:
		if e["type"] == "attack" and by_id.has(e["from"]) and by_id.has(e["to"]):
			_add_flash(_unit_point(by_id[e["from"]]), _unit_point(by_id[e["to"]]), int(by_id[e["from"]]["team"]))
		elif e["type"] == "attack_structure" and by_id.has(e["from"]):
			var sh: Dictionary = _state["strongholds"][int(e["team"])]
			_add_flash(_unit_point(by_id[e["from"]]), Vector2(_tiles(int(sh["pos"])) * TILE_PX, 0), int(by_id[e["from"]]["team"]))


func _add_flash(a: Vector2, b: Vector2, team: int) -> void:
	_flashes.append({"from": a, "to": b, "ttl": 0.12, "color": presentation.team_color(team).lightened(0.5)})


# --- coordinates -------------------------------------------------------------

func _tiles(units: int) -> float:
	return float(units) / float(catalog.units_per_tile)


func route_length_tiles() -> float:
	return _tiles(int(catalog.maps["straight"]["length_units"]))


func gate_x_tiles(team: int) -> float:
	return 0.0 if team == 0 else route_length_tiles()


func _rows() -> int:
	return int(catalog.economy["yard_rows"])


func _cols() -> int:
	return int(catalog.economy["yard_columns"])


## World position (pixels) of a yard grid spot for a team. Column 0 is
## nearest the Masterpiece; rows run across the lane.
func spot_point(team: int, spot: Array) -> Vector2:
	var back := YARD_FRONT_TILES + float(spot[0]) * CELL_TILES
	var x := gate_x_tiles(team) + (-back if team == 0 else back)
	var y := (float(spot[1]) - float(_rows() - 1) * 0.5) * CELL_TILES
	return Vector2(x, y) * TILE_PX


func plot_spot(plot: int) -> Array:
	return [(plot - 1) % _cols(), int((plot - 1) / _cols())]


func spot_plot(spot: Array) -> int:
	return int(spot[1]) * _cols() + int(spot[0]) + 1


func plot_point(team: int, plot: int) -> Vector2:
	return spot_point(team, plot_spot(plot))


## Grid spot in my yard under a world point, or [] when outside the yard.
func spot_at(world: Vector2) -> Array:
	var t := world / TILE_PX
	var back := (gate_x_tiles(my_team) - t.x) if my_team == 0 else (t.x - gate_x_tiles(my_team))
	var col := roundi((back - YARD_FRONT_TILES) / CELL_TILES)
	var row := roundi(t.y / CELL_TILES + float(_rows() - 1) * 0.5)
	if col < 0 or col >= _cols() or row < 0 or row >= _rows():
		return []
	return [col, row]


func yard_rect(team: int) -> Rect2:
	var a := spot_point(team, [0, 0])
	var b := spot_point(team, [_cols() - 1, _rows() - 1])
	var r := Rect2(a, Vector2.ZERO).expand(b)
	return r.grow(CELL_TILES * 0.5 * TILE_PX)


func _lerped(u: Dictionary) -> Vector2:
	var cur := Vector2(float(u["pos"]), float(u.get("lat", 0)))
	if not _prev.has(u["id"]):
		return cur
	var a := clampf(_since_update / _interval, 0.0, 1.0)
	return (_prev[u["id"]] as Vector2).lerp(cur, a)


func _unit_point(u: Dictionary) -> Vector2:
	return _lerped(u) / float(catalog.units_per_tile) * TILE_PX


# --- camera and input -----------------------------------------------------------

func fit_camera() -> void:
	_fit_camera()


func _fit_camera() -> void:
	var view := get_viewport_rect().size
	var world_w := (route_length_tiles() + 2.0 * (YARD_FRONT_TILES + CELL_TILES * _cols()) + 4.0) * TILE_PX
	var z := clampf(view.x / world_w, 0.2, 3.0)
	_camera.zoom = Vector2(z, z)
	_camera.position = Vector2(route_length_tiles() * 0.5 * TILE_PX, 0)


func set_zoom(z: float) -> void:
	_camera.zoom = Vector2(z, z)


func center_on_yard() -> void:
	# Shift down so the yard sits above the bottom HUD panel.
	_camera.position = spot_point(my_team, [2, 2]) + Vector2((1 if my_team == 0 else -1) * 4 * TILE_PX, 4 * TILE_PX)
	_camera.zoom = Vector2(1.4, 1.4)


func center_on_worker(builder_id: String) -> void:
	for s in _state.get("seats", []):
		if int(s["seat"]) != my_seat:
			continue
		for w in s["builders"]:
			if w["id"] == builder_id:
				_camera.position = _worker_point(s, w)


func center_on_fight() -> void:
	var units: Array = _state.get("units", [])
	if units.is_empty():
		_fit_camera()
		return
	var best: Dictionary = units[0]
	var dir := 1 if my_team == 0 else -1
	for u in units:
		if u["team"] == my_team and int(u["pos"]) * dir > int(best["pos"]) * dir:
			best = u
	_camera.position = _unit_point(best)


func _process(delta: float) -> void:
	_since_update += delta
	for f in _flashes:
		f["ttl"] -= delta
	_flashes = _flashes.filter(func(f): return f["ttl"] > 0.0)
	var pan := Vector2(
		Input.get_axis(&"ui_left", &"ui_right") + (float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A))),
		Input.get_axis(&"ui_up", &"ui_down") + (float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W))))
	if pan != Vector2.ZERO and _camera:
		_camera.position += pan.normalized() * 900.0 * delta / _camera.zoom.x
	if catalog != null and is_inside_tree():
		_hover_spot = spot_at(get_global_mouse_position())
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				_camera.zoom = (_camera.zoom * 1.1).clamp(Vector2(0.2, 0.2), Vector2(4, 4))
			MOUSE_BUTTON_WHEEL_DOWN:
				_camera.zoom = (_camera.zoom / 1.1).clamp(Vector2(0.2, 0.2), Vector2(4, 4))
			MOUSE_BUTTON_LEFT:
				var spot := spot_at(get_global_mouse_position())
				if not spot.is_empty():
					selected_spot = spot
					spot_clicked.emit(spot)
					get_viewport().set_input_as_handled()
			MOUSE_BUTTON_RIGHT:
				var spot2 := spot_at(get_global_mouse_position())
				if not spot2.is_empty():
					spot_right_clicked.emit(spot2)
					get_viewport().set_input_as_handled()


# --- drawing -------------------------------------------------------------------

func _draw() -> void:
	if catalog == null:
		return
	var L := route_length_tiles()
	var T := TILE_PX
	var half_lane := _tiles(int(catalog.maps["straight"]["lane_half_width_units"]))
	var yard_depth := YARD_FRONT_TILES + CELL_TILES * _cols() + 2.0
	draw_rect(Rect2(Vector2(-400, -200) * T, Vector2(L + 800, 400) * T), presentation.ground("grass"))
	draw_rect(Rect2(Vector2(-yard_depth, -half_lane) * T, Vector2(L + 2 * yard_depth, 2 * half_lane) * T), presentation.ground("road"))
	for team in [0, 1]:
		var yr := yard_rect(team)
		draw_rect(yr, presentation.ground("yard"))
		draw_rect(yr, presentation.team_color(team), false, 2.0)
	if _state.is_empty():
		return
	for team in [0, 1]:
		_draw_yard(team)
	for sh in _state["strongholds"]:
		_draw_stronghold(sh)
	for s in _state["seats"]:
		for w in s["builders"]:
			_draw_worker(s, w)
	for u in _state["units"]:
		_draw_unit(u)
	for f in _flashes:
		draw_line(f["from"], f["to"], f["color"], 2.0)


func _draw_yard(team: int) -> void:
	var T := TILE_PX
	var seats := []
	for s in _state["seats"]:
		if s["team"] == team:
			seats.append(s)
	# Faint grid of open build spots in my own yard.
	if team == my_team:
		for col in _cols():
			for row in _rows():
				var c := spot_point(team, [col, row])
				draw_rect(Rect2(c - Vector2.ONE * T * 0.12, Vector2.ONE * T * 0.24), Color(0, 0, 0, 0.18))
		if not _hover_spot.is_empty():
			_canvas_outline(spot_point(team, _hover_spot), Color(1, 1, 1, 0.5), 1.0)
		if not selected_spot.is_empty():
			_canvas_outline(spot_point(team, selected_spot), Color.WHITE, 2.5)
	for s in seats:
		for p in _state["producers"]:
			if p["seat"] == s["seat"]:
				_draw_producer(team, plot_point(team, int(p["plot"])), p)
		for w in s["builders"]:
			var job: Dictionary = w["job"]
			if job.get("kind", "") == "construct":
				_draw_construction(team, plot_point(team, int(job["plot"])), job)


func _canvas_outline(c: Vector2, col: Color, width: float) -> void:
	var half := Vector2.ONE * CANVAS_TILES * TILE_PX * 0.5
	draw_rect(Rect2(c - half - Vector2.ONE * 2, half * 2 + Vector2.ONE * 4), col, false, width)


func _shape(shape: String, center: Vector2, radius: float, color: Color) -> void:
	match shape:
		"triangle":
			draw_colored_polygon(PackedVector2Array([center + Vector2(0, -radius), center + Vector2(radius, radius * 0.8), center + Vector2(-radius, radius * 0.8)]), color)
		"square":
			draw_rect(Rect2(center - Vector2.ONE * radius * 0.85, Vector2.ONE * radius * 1.7), color)
		"diamond":
			draw_colored_polygon(PackedVector2Array([center + Vector2(0, -radius), center + Vector2(radius, 0), center + Vector2(0, radius), center + Vector2(-radius, 0)]), color)
		_:
			draw_circle(center, radius, color)


func _bar(origin: Vector2, width: float, frac: float, fill: Color) -> void:
	draw_rect(Rect2(origin, Vector2(width, 3)), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(origin, Vector2(width * clampf(frac, 0, 1), 3)), fill)


func _family_color(families: Array) -> Color:
	if families.is_empty():
		return Color.GRAY
	var c: Color = presentation.family_color(families[0])
	for i in range(1, families.size()):
		c = c.lerp(presentation.family_color(families[i]), 0.5)
	return c


## A painting: wooden frame, canvas, team stripe and a swirling portal in
## the dimension's color with the current creature's silhouette inside.
func _draw_painting(team: int, c: Vector2, building_id: String, unit_id: String, alpha: float) -> void:
	var T := TILE_PX
	var half := Vector2.ONE * CANVAS_TILES * T * 0.5
	var fams: Array = catalog.buildings[building_id]["families"]
	var mod := Color(1, 1, 1, alpha)
	draw_rect(Rect2(c - half, half * 2), presentation.ground("frame") * mod)
	draw_rect(Rect2(c - half * 0.82, half * 1.64), presentation.ground("canvas") * mod)
	draw_rect(Rect2(c + Vector2(-half.x * 0.82, half.y * 0.6), Vector2(half.x * 1.64, half.y * 0.22)), presentation.team_color(team) * mod)
	var portal := _family_color(fams)
	for i in fams.size():
		var pc: Color = presentation.family_color(fams[i])
		draw_arc(c + Vector2(0, -T * 0.08), T * (0.55 - 0.12 * i), 0.0, TAU, 20, pc * mod, 2.0)
	draw_circle(c + Vector2(0, -T * 0.08), T * 0.38, portal.darkened(0.45) * mod)
	if unit_id != "":
		_shape(str(presentation.unit(unit_id).get("shape", "circle")), c + Vector2(0, -T * 0.08), T * 0.22, Color.WHITE * mod)


func _draw_producer(team: int, c: Vector2, p: Dictionary) -> void:
	_draw_painting(team, c, p["building"], p["unit"], 1.0)
	var b: Dictionary = catalog.buildings[p["building"]]
	var interval := float(b["launch_ticks"])
	var tick := float(_state["tick"])
	var frac := 1.0 if p["waiting"] else (tick - float(p["cycle_start"])) / interval
	var w := CANVAS_TILES * TILE_PX
	_bar(c + Vector2(-w * 0.5, w * 0.5 + 2), w, frac, Color.GOLD)
	var up: Dictionary = p["upgrade"]
	if not up.is_empty():
		var span := maxf(float(up["finish_tick"]) - float(up["start_tick"]), 1.0)
		_bar(c + Vector2(-w * 0.5, w * 0.5 + 7), w, (tick - float(up["start_tick"])) / span, Color.LIGHT_SKY_BLUE)
	for i in int(p["tier"]):
		draw_circle(c + Vector2(-w * 0.5 + 3 + i * 5, -w * 0.5 - 3), 1.8, Color.GOLD)
	if p["waiting"] and team == my_team:
		draw_string(_font, c + Vector2(-w * 0.5, w * 0.5 + 18), "Ready, waiting for space", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color.WHITE)


func _draw_construction(team: int, c: Vector2, job: Dictionary) -> void:
	var tick := float(_state["tick"])
	var arrive := float(job["arrive_tick"])
	var finish := float(job["finish_tick"])
	var frac := 0.0 if tick < arrive else (tick - arrive) / maxf(finish - arrive, 1.0)
	_draw_painting(team, c, job["building"], "", 0.35 + 0.5 * clampf(frac, 0, 1))
	var w := CANVAS_TILES * TILE_PX
	_bar(c + Vector2(-w * 0.5, w * 0.5 + 2), w, frac, Color.LIGHT_SKY_BLUE)


func _worker_point(s: Dictionary, w: Dictionary) -> Vector2:
	var team := int(s["team"])
	var job: Dictionary = w["job"]
	var at := spot_point(team, w["spot"])
	if not job.is_empty() and job["from"] != job["to"]:
		var k := float(catalog.economy["ticks_per_builder_step"])
		var steps := float(absi(int(job["to"][0]) - int(job["from"][0])) + absi(int(job["to"][1]) - int(job["from"][1])))
		var walked := clampf((float(_state["tick"]) + clampf(_since_update / _interval, 0, 1) - float(job["depart_tick"])) / k, 0.0, steps)
		var hx := absf(float(job["to"][0]) - float(job["from"][0]))
		var a := spot_point(team, job["from"])
		var corner := spot_point(team, [job["to"][0], job["from"][1]])
		var b := spot_point(team, job["to"])
		if walked <= hx:
			at = a.lerp(corner, 0.0 if hx == 0 else walked / hx)
		else:
			var vy := steps - hx
			at = corner.lerp(b, 0.0 if vy == 0 else (walked - hx) / vy)
	return at + Vector2(TILE_PX * 0.9 * (1 if team == 0 else -1), -TILE_PX * 0.6)


func _draw_worker(s: Dictionary, w: Dictionary) -> void:
	var team := int(s["team"])
	var at := _worker_point(s, w)
	var col: Color = Color.WHITE if w["family"] == "" else presentation.family_color(w["family"])
	if int(s["seat"]) == my_seat and w["id"] == selected_worker:
		draw_arc(at, TILE_PX * 0.6, 0, TAU, 16, Color.WHITE, 1.5)
	_shape("diamond", at, TILE_PX * 0.42, Color.BLACK)
	_shape("diamond", at, TILE_PX * 0.33, col)
	_shape("diamond", at, TILE_PX * 0.16, presentation.team_color(team))
	if w["job"].get("kind", "") == "recruit":
		var j: Dictionary = w["job"]
		var span := maxf(float(j["finish_tick"]) - float(j["start_tick"]), 1.0)
		_bar(at + Vector2(-TILE_PX * 0.5, TILE_PX * 0.5), TILE_PX, (float(_state["tick"]) - float(j["start_tick"])) / span, presentation.family_color(j["family"]))


func _draw_stronghold(sh: Dictionary) -> void:
	var team := int(sh["team"])
	var look: Dictionary = presentation.structure("stronghold")
	var size := float(look.get("size_tiles", 3)) * TILE_PX
	var c := Vector2(gate_x_tiles(team) * TILE_PX, 0)
	var col: Color = presentation.team_color(team)
	if int(sh["hp"]) <= 0:
		col = Color(0.2, 0.2, 0.2)
	# A big framed canvas: the Masterpiece.
	draw_rect(Rect2(c - Vector2.ONE * size * 0.6, Vector2.ONE * size * 1.2), presentation.ground("frame"))
	draw_rect(Rect2(c - Vector2.ONE * size * 0.5, Vector2.ONE * size), presentation.ground("canvas"))
	draw_circle(c, size * 0.3, col)
	for i in 3:
		draw_arc(c, size * (0.12 + 0.1 * i), i * 1.3, i * 1.3 + 4.0, 12, col.darkened(0.4), 2.0)
	draw_rect(Rect2(c - Vector2.ONE * size * 0.6, Vector2.ONE * size * 1.2), Color.BLACK, false, 2.0)
	_bar(c + Vector2(-size * 0.75, -size * 0.6 - 8), size * 1.5, float(sh["hp"]) / float(sh["max_hp"]), Color.LIME_GREEN)
	draw_string(_font, c + Vector2(-size * 0.75, -size * 0.6 - 11), str(look.get("name", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)


func _draw_unit(u: Dictionary) -> void:
	var look: Dictionary = presentation.unit(u["unit"])
	var r := _tiles(int(catalog.economy["unit_body_radius_units"])) * TILE_PX
	var p := _unit_point(u)
	var shape := str(look.get("shape", "circle"))
	_shape(shape, p, r + 1.5, _family_color(_unit_family.get(u["unit"], [])))
	_shape(shape, p, r - 0.5, presentation.team_color(int(u["team"])))
	var max_hp := float(catalog.units[u["unit"]]["hp"])
	if int(u["hp"]) < max_hp:
		_bar(p + Vector2(-r, -r - 5), r * 2, float(u["hp"]) / max_hp, Color.LIME_GREEN)
