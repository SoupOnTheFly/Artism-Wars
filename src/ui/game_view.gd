## Top-down placeholder view of a match. Draws whatever state it is given
## (a local simulation snapshot or a host snapshot) and interpolates only the
## visuals between updates. It never changes match state.
extends Node2D

signal plot_selected(plot: int)

const TILE_PX := 16.0
const PLOT_SIZE_TILES := 2.0

var catalog: RefCounted
var presentation: RefCounted
var my_seat: int = -1
var my_team: int = 0
var selected_plot: int = 1

var _state: Dictionary = {}
var _prev_pos: Dictionary = {}     # unit id -> pos at previous update
var _interval: float = 0.05
var _since_update: float = 0.0
var _flashes: Array = []           # {from: Vector2, to: Vector2, ttl: float, color: Color}
var _camera: Camera2D
var _font: Font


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
	_prev_pos = {}
	_flashes = []
	selected_plot = 1
	if _camera:
		_fit_camera()
		center_on_yard()


func set_state(state: Dictionary, interval: float) -> void:
	var prev := {}
	for u in _state.get("units", []):
		prev[u["id"]] = _lerped_pos(u)
	_prev_pos = prev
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


## World position (pixels) of a yard spot for a team. Column 3 is the
## seventh work spot that leads to the ridge in later stages.
func spot_point(team: int, spot: Array) -> Vector2:
	var back := 9.0 + float(spot[0]) * 2.5
	var x := gate_x_tiles(team) + (-back if team == 0 else back)
	var y := (float(spot[1]) - 0.5) * 3.0
	return Vector2(x, y) * TILE_PX


func plot_point(team: int, plot: int) -> Vector2:
	var cols := int(catalog.economy["yard_columns"])
	return spot_point(team, [(plot - 1) % cols, int((plot - 1) / cols)])


func _lerped_pos(u: Dictionary) -> float:
	var cur := float(u["pos"])
	if not _prev_pos.has(u["id"]):
		return cur
	var a := clampf(_since_update / _interval, 0.0, 1.0)
	return lerpf(float(_prev_pos[u["id"]]), cur, a)


func _unit_point(u: Dictionary) -> Vector2:
	# Small deterministic lateral spread so stacked units stay readable.
	var lateral := (float((int(u["id"]) * 37) % 7) - 3.0) * 0.25
	return Vector2(_lerped_pos(u) / catalog.units_per_tile, lateral) * TILE_PX


# --- camera and input -----------------------------------------------------------

func fit_camera() -> void:
	_fit_camera()


func _fit_camera() -> void:
	var view := get_viewport_rect().size
	var world_w := (route_length_tiles() + 40.0) * TILE_PX
	var z := clampf(view.x / world_w, 0.2, 3.0)
	_camera.zoom = Vector2(z, z)
	_camera.position = Vector2(route_length_tiles() * 0.5 * TILE_PX, 0)


func center_on_yard() -> void:
	_camera.position = plot_point(my_team, 2)
	_camera.zoom = Vector2(1.5, 1.5)


func center_on_fight() -> void:
	var units: Array = _state.get("units", [])
	if units.is_empty():
		_fit_camera()
		return
	var best: Dictionary = units[0]
	for u in units:
		if u["team"] == my_team and (int(u["pos"]) * (1 if my_team == 0 else -1)) > (int(best["pos"]) * (1 if my_team == 0 else -1)):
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
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				_camera.zoom = (_camera.zoom * 1.1).clamp(Vector2(0.2, 0.2), Vector2(4, 4))
			MOUSE_BUTTON_WHEEL_DOWN:
				_camera.zoom = (_camera.zoom / 1.1).clamp(Vector2(0.2, 0.2), Vector2(4, 4))
			MOUSE_BUTTON_LEFT:
				var p := get_global_mouse_position()
				for plot in range(1, 7):
					var c := plot_point(my_team, plot)
					if absf(p.x - c.x) <= PLOT_SIZE_TILES * TILE_PX * 0.6 and absf(p.y - c.y) <= PLOT_SIZE_TILES * TILE_PX * 0.6:
						selected_plot = plot
						plot_selected.emit(plot)
						get_viewport().set_input_as_handled()
						return
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE:
			center_on_yard()
		elif event.keycode == KEY_F:
			center_on_fight()


# --- drawing -------------------------------------------------------------------

func _draw() -> void:
	if catalog == null:
		return
	var L := route_length_tiles()
	var T := TILE_PX
	draw_rect(Rect2(Vector2(-400, -200) * T, Vector2(L + 800, 400) * T), presentation.ground("grass"))
	draw_rect(Rect2(Vector2(-4, -1.2) * T, Vector2(L + 8, 2.4) * T), presentation.ground("road"))
	for team in [0, 1]:
		var g := gate_x_tiles(team)
		var court_x := g - 4.0 if team == 0 else g - 6.0
		draw_rect(Rect2(Vector2(court_x, -3) * T, Vector2(10, 6) * T), presentation.ground("road").darkened(0.08))
		var yard_from := spot_point(team, [3, 0]).x / T
		var yard_to := spot_point(team, [0, 0]).x / T
		var yx := minf(yard_from, yard_to) - 1.5
		draw_rect(Rect2(Vector2(yx, -4) * T, Vector2(absf(yard_to - yard_from) + 3.0, 8) * T), presentation.ground("yard"))
		draw_rect(Rect2(Vector2(yx, -4) * T, Vector2(absf(yard_to - yard_from) + 3.0, 8) * T), presentation.team_color(team), false, 2.0)
	if _state.is_empty():
		return
	for team in [0, 1]:
		_draw_yard(team)
	for sh in _state["strongholds"]:
		_draw_stronghold(sh)
	for s in _state["seats"]:
		_draw_builder(s)
	for u in _state["units"]:
		_draw_unit(u)
	for f in _flashes:
		draw_line(f["from"], f["to"], f["color"], 2.0)


func _draw_yard(team: int) -> void:
	var T := TILE_PX
	var producers := {}
	var seat_of_team := -1
	for s in _state["seats"]:
		if s["team"] == team:
			seat_of_team = s["seat"]
	for p in _state["producers"]:
		if p["seat"] == seat_of_team:
			producers[int(p["plot"])] = p
	var job := {}
	for s in _state["seats"]:
		if s["seat"] == seat_of_team:
			job = s["builder"]["job"]
	for plot in range(1, 7):
		var c := plot_point(team, plot)
		var half := Vector2.ONE * PLOT_SIZE_TILES * T * 0.5
		draw_rect(Rect2(c - half, half * 2), presentation.ground("plot"))
		var outline: Color = presentation.team_color(team).darkened(0.3)
		var width := 1.0
		if team == my_team and plot == selected_plot:
			outline = Color.WHITE
			width = 3.0
		draw_rect(Rect2(c - half, half * 2), outline, false, width)
		draw_string(_font, c - half + Vector2(2, 9), str(plot), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0, 0, 0, 0.6))
		if producers.has(plot):
			_draw_producer(team, c, producers[plot])
		elif not job.is_empty() and int(job["plot"]) == plot:
			_draw_construction(team, c, job)


func _shape(shape: String, center: Vector2, radius: float, color: Color) -> void:
	match shape:
		"triangle":
			draw_colored_polygon(PackedVector2Array([center + Vector2(0, -radius), center + Vector2(radius, radius * 0.8), center + Vector2(-radius, radius * 0.8)]), color)
		"square":
			draw_rect(Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2), color)
		"diamond":
			draw_colored_polygon(PackedVector2Array([center + Vector2(0, -radius), center + Vector2(radius, 0), center + Vector2(0, radius), center + Vector2(-radius, 0)]), color)
		_:
			draw_circle(center, radius, color)


func _bar(origin: Vector2, width: float, frac: float, fill: Color) -> void:
	draw_rect(Rect2(origin, Vector2(width, 3)), Color(0, 0, 0, 0.6))
	draw_rect(Rect2(origin, Vector2(width * clampf(frac, 0, 1), 3)), fill)


func _draw_producer(team: int, c: Vector2, p: Dictionary) -> void:
	var look: Dictionary = presentation.building(p["building"])
	_shape(str(look.get("shape", "square")), c, TILE_PX * 0.7, presentation.team_color(team))
	var b: Dictionary = catalog.buildings[p["building"]]
	var interval := float(b["launch_ticks"])
	var tick := float(_state["tick"])
	var frac := 1.0 if p["waiting"] else (tick - float(p["cycle_start"])) / interval
	var w := PLOT_SIZE_TILES * TILE_PX
	_bar(c + Vector2(-w * 0.5, w * 0.5 + 2), w, frac, Color.GOLD)
	if p["waiting"]:
		draw_string(_font, c + Vector2(-w * 0.5, w * 0.5 + 14), "Ready, waiting for space", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color.WHITE)


func _draw_construction(team: int, c: Vector2, job: Dictionary) -> void:
	var tick := float(_state["tick"])
	var arrive := float(job["arrive_tick"])
	var finish := float(job["finish_tick"])
	var frac := 0.0 if tick < arrive else (tick - arrive) / maxf(finish - arrive, 1.0)
	var look: Dictionary = presentation.building(job["building"])
	_shape(str(look.get("shape", "square")), c, TILE_PX * 0.7, presentation.team_color(team).darkened(0.5) * Color(1, 1, 1, 0.5))
	var w := PLOT_SIZE_TILES * TILE_PX
	_bar(c + Vector2(-w * 0.5, w * 0.5 + 2), w, frac, Color.LIGHT_SKY_BLUE)


func _draw_builder(s: Dictionary) -> void:
	var team := int(s["team"])
	var job: Dictionary = s["builder"]["job"]
	var at := spot_point(team, s["builder"]["spot"])
	if not job.is_empty():
		var from := spot_point(team, job["from"])
		var to := plot_point(team, int(job["plot"]))
		var span := float(job["arrive_tick"]) - float(job["start_tick"])
		var a := 1.0 if span <= 0 else clampf((float(_state["tick"]) - float(job["start_tick"])) / span, 0, 1)
		at = from.lerp(to, a)
	_shape("diamond", at + Vector2(0, -TILE_PX * 0.9), TILE_PX * 0.35, Color.WHITE)
	_shape("diamond", at + Vector2(0, -TILE_PX * 0.9), TILE_PX * 0.25, presentation.team_color(team))


func _draw_stronghold(sh: Dictionary) -> void:
	var team := int(sh["team"])
	var look: Dictionary = presentation.structure("stronghold")
	var size := float(look.get("size_tiles", 3)) * TILE_PX
	var c := Vector2(gate_x_tiles(team) * TILE_PX, 0)
	var col: Color = presentation.team_color(team)
	if int(sh["hp"]) <= 0:
		col = Color(0.2, 0.2, 0.2)
	_shape(str(look.get("shape", "square")), c, size * 0.5, col.darkened(0.2))
	draw_rect(Rect2(c - Vector2.ONE * size * 0.5, Vector2.ONE * size), Color.BLACK, false, 2.0)
	_bar(c + Vector2(-size * 0.75, -size * 0.5 - 8), size * 1.5, float(sh["hp"]) / float(sh["max_hp"]), Color.LIME_GREEN)


func _draw_unit(u: Dictionary) -> void:
	var look: Dictionary = presentation.unit(u["unit"])
	var r := float(look.get("radius_tiles", 0.5)) * TILE_PX
	var p := _unit_point(u)
	_shape(str(look.get("shape", "circle")), p, r + 1.0, Color.BLACK)
	_shape(str(look.get("shape", "circle")), p, r, presentation.team_color(int(u["team"])))
	var max_hp := float(catalog.units[u["unit"]]["hp"])
	if int(u["hp"]) < max_hp:
		_bar(p + Vector2(-r, -r - 5), r * 2, float(u["hp"]) / max_hp, Color.LIME_GREEN)
