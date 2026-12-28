## Draws every troop on the field: thousands at once (Mike, Dec 24: 1200 per
## team). One draw per picture instead of a node per troop, and the graphics
## card moves and animates them between updates, so a frame costs the same
## however many there are. Working out an update (who stands where, faces
## which way, is hurt) runs on a worker thread; the picture switches to it
## once it is ready, usually a frame later.
##
## Presentation only, like the game view that owns it.
extends Node3D

const SPRITE_SHADER := preload("res://src/ui/troop_sprite.gdshader")
const GROUND_SHADER := preload("res://src/ui/troop_ground.gdshader")
const MARKS_SHADER := preload("res://src/ui/troop_marks.gdshader")

const RANK_GROWTH := 0.07     # size added per rank-up tier (up to 4)
const MARK_BAR := 0.0
const MARK_PIPS := 1.0
const MARK_HASTE := 2.0
const MARK_CHILL := 3.0
const MARK_EFFECT := 4.0      # what others did to it, from left to right: value
const EFFECTS := ["ward", "guard", "poison", "mark", "sunder", "weak", "snare", "fear", "stun", "curse"]
const STRIDE := 12            # numbers per instance: a 3 x 4 matrix
const STRIDE_COLOR := 16
const STRIDE_DOT := 12        # 2D matrix and color, for the minimap
const BIG_ARMY := 800         # troops on the field
const BIG_ARMY_S := 0.1       # seconds between updates past that
const EVERYWHERE := AABB(Vector3(-4000, -100, -4000), Vector3(8000, 200, 8000))

## The view, for its catalog, route, terrain and pictures.
var view: Node3D
## Troops as dots on the map, in tiles, for the minimap to draw. Heroes
## are not among them: the minimap draws those as stars.
var dots: MultiMesh

var _looks: Dictionary = {}        # seat -> unit id -> how it is drawn
var _batches: Dictionary = {}      # picture key -> MultiMeshInstance3D
var _rings: MultiMeshInstance3D
var _auras: MultiMeshInstance3D
var _marks: MultiMeshInstance3D
var _mats: Array = []              # every material, for the clock
var _clock := 0.0
var _since := 0.0                  # since the shown update
var _interval := 0.05
var _job := -1
var _next: Array = []              # [state, interval] waiting for the job
var _swings: Dictionary = {}       # unit id -> clock when it struck, not yet shown
## The shown update: {index: id -> n, from, to, face, walk, struck: per troop,
## heroes, and the numbers for each draw}. Never changed once it is made.
var _now: Dictionary = {}
var _made: Dictionary = {}         # what the job made


func setup(p_view: Node3D) -> void:
	view = p_view
	_mats = []
	var flat := QuadMesh.new()
	flat.orientation = PlaneMesh.FACE_Y
	var ring_mat := _material(GROUND_SHADER)
	ring_mat.set_shader_parameter("picture", view.sprites.disc_texture())
	_rings = _batch(flat, ring_mat, true)
	var aura_mat := _material(GROUND_SHADER)
	aura_mat.set_shader_parameter("thin", true)
	aura_mat.render_priority = 1
	_auras = _batch(flat, aura_mat, true)
	var marks_mat := _material(MARKS_SHADER)
	marks_mat.render_priority = 2
	_marks = _batch(QuadMesh.new(), marks_mat, false)
	recolor()
	dots = MultiMesh.new()
	dots.transform_format = MultiMesh.TRANSFORM_2D
	dots.use_colors = true
	dots.mesh = QuadMesh.new()


## The player's colors for health bars; rings and dots follow with the next
## update.
func recolor() -> void:
	var colors := PackedVector3Array()
	for c: Color in [Color.LIME_GREEN, view.health_color(0, true), view.health_color(1, true)]:
		colors.append(Vector3(c.r, c.g, c.b))
	(_marks.material_override as ShaderMaterial).set_shader_parameter("bar_colors", colors)


func _exit_tree() -> void:
	_wait()


func _wait() -> void:
	if _job != -1:
		WorkerThreadPool.wait_for_task_completion(_job)
		_job = -1


func _material(shader: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	_mats.append(m)
	return m


func _batch(mesh: Mesh, mat: Material, colors: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors
	mm.mesh = mesh
	mm.custom_aabb = EVERYWHERE
	var out := MultiMeshInstance3D.new()
	out.multimesh = mm
	out.material_override = mat
	out.custom_aabb = EVERYWHERE
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(out)
	return out


# --- updates --------------------------------------------------------------------

## Show this state next. A newer one replaces one that is still waiting.
func update(state: Dictionary, interval: float) -> void:
	# With big armies every other tick will do, eased over twice the time:
	# what guests see anyway, who get ten snapshots a second.
	if state["units"].size() > BIG_ARMY and interval < BIG_ARMY_S * 0.75 and state["result"].is_empty():
		if int(state["tick"]) % 2 == 1:
			return
		interval = BIG_ARMY_S
	_next = [state, maxf(interval, 0.001)]
	_start()


## A troop struck: play its attack row.
func swing(id: int) -> void:
	_swings[id] = _clock


## Some troops look different now (a drawing arrived).
func forget_looks() -> void:
	_looks = {}


func _start() -> void:
	if _job != -1 or _next.is_empty():
		return
	var swings := _swings
	_swings = {}
	_job = WorkerThreadPool.add_task(_prepare.bind(_next[0], _next[1], _now, _looks, swings, _clock), true, "troop picture")
	_next = []


func _process(delta: float) -> void:
	_clock += delta
	_since += delta
	if _job != -1 and WorkerThreadPool.is_task_completed(_job):
		_wait()
		_show_made()
		_start()
	var px := get_viewport().get_visible_rect().size
	var ui_scale := float(get_viewport().size.x) / maxf(px.x, 1.0) if get_viewport() is Window else 1.0
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("blend", blend())
		m.set_shader_parameter("now", _clock)
	(_marks.material_override as ShaderMaterial).set_shader_parameter("ui_scale", ui_scale)


func blend() -> float:
	return clampf(_since / _interval, 0.0, 1.0)


func _show_made() -> void:
	_now = _made
	_interval = _now["interval"]
	_since = 0.0
	# Pictures are made here, on the main thread. Troops of a kind seen for
	# the first time show with the next update, which starts right away.
	for want in _now["unknown"]:
		_looks.get_or_add(want[0], {})[want[1]] = _look(want[0], want[1])
	if not _now["unknown"].is_empty() and _next.is_empty():
		_next = [_now["state"], _interval]
	for key in _batches:
		_fill(_batches[key].multimesh, _now["sprites"].get(key, PackedFloat32Array()), STRIDE)
	_fill(_rings.multimesh, _now["rings"], STRIDE_COLOR)
	_fill(_auras.multimesh, _now["auras"], STRIDE_COLOR)
	_fill(_marks.multimesh, _now["marks"], STRIDE)
	_fill(dots, _now["dots"], STRIDE_DOT)


## Hand the numbers over. The room for instances only grows, in big steps.
func _fill(mm: MultiMesh, numbers: PackedFloat32Array, stride: int) -> void:
	var n := numbers.size() / stride
	if n > mm.instance_count:
		mm.instance_count = (n / 256 + 1) * 256
	mm.visible_instance_count = n
	if n > 0:
		numbers.resize(mm.instance_count * stride)
		mm.buffer = numbers


## How one seat's kind of troop is drawn.
func _look(seat: int, unit_id: String) -> Dictionary:
	var p: RefCounted = view.presentation
	var sprites: RefCounted = view.sprites
	var rules: Dictionary = view.catalog.units[unit_id]
	var tex: Texture2D = sprites.unit_texture(unit_id, view.unit_tint(unit_id), seat)
	var grid: Vector2i = sprites.unit_sheet(unit_id, seat)
	var key := "%d:%d:%d" % [tex.get_instance_id(), grid.x, grid.y]
	if not _batches.has(key):
		var mat := _material(SPRITE_SHADER)
		mat.set_shader_parameter("picture", tex)
		mat.set_shader_parameter("grid", Vector2(grid))
		mat.set_shader_parameter("aspect", (float(tex.get_width()) / grid.x) / (float(tex.get_height()) / grid.y))
		mat.set_shader_parameter("walk_frame_s", view.WALK_FRAME_S)
		mat.set_shader_parameter("swing_s", view.SWING_S)
		var quad := QuadMesh.new()
		quad.center_offset = Vector3(0, 0.5, 0)   # the feet stand on the spot
		_batches[key] = _batch(quad, mat, false)
	var hero: bool = str(rules["kind"]) == "hero"
	var auras: Array = []
	for aid in (view.query.unit_rules(seat, unit_id) if view.query != null else rules).get("abilities", []):
		var ab: Dictionary = view.catalog.abilities[aid]
		if str(ab["kind"]) == "aura":
			auras.append([view._tiles(int(ab["radius_units"])) * 2.0, Color(str(p.ability(aid).get("color", "#ffffff")), 0.35)])
	return {
		"key": key,
		"height": float(p.sprite_height("hero", 2.1) if hero else p.sprite_height("unit", 1.3)) * sprites.unit_scale(unit_id, seat),
		"lift": float(view.FLY_HEIGHT) if bool(rules.get("flying", false)) else 0.0,
		"tier": int(rules.get("tier", 0)),
		"auras": auras,
	}


## On the worker thread: everything the next picture needs. Reads the state,
## the last update and the map; changes nothing but what it returns.
func _prepare(state: Dictionary, interval: float, last: Dictionary, looks: Dictionary, swings: Dictionary, clock: float) -> void:
	var units: Array = state["units"]
	var n := units.size()
	var tick := float(state["tick"])
	var upt := float(view.catalog.units_per_tile)
	var ring_w: float = float(view.catalog.economy["unit_body_radius_units"]) / upt * 2.1   # just past the body, so rings of neighbours touch
	var unit_h: float = view.presentation.sprite_height("unit", 1.3)
	var team_colors := [view.presentation.team_color(0), view.presentation.team_color(1)]
	var bars_by_team: bool = view.bars_by_team()
	var index := {}
	var from := PackedVector3Array()
	var to := PackedVector3Array()
	var face := PackedFloat32Array()      # 1 or -1 (left)
	var walk := PackedFloat32Array()      # clock when it began to walk, or -1
	var struck := PackedFloat32Array()    # clock of the last strike
	for arr in [from, to, face, walk, struck]:
		arr.resize(n)
	var sprites := {}
	var rings := PackedFloat32Array()
	var auras := PackedFloat32Array()
	var marks := PackedFloat32Array()
	var spots := PackedFloat32Array()
	var heroes: Array = []
	var unknown := {}
	var was: Dictionary = last.get("index", {})
	for i in n:
		var u: Dictionary = units[i]
		var id: int = u["id"]
		var team: int = u["team"]
		var seat: int = u["seat"]
		var kind: String = u["unit"]
		var hero: bool = u.has("hero")
		index[id] = i
		var road := Vector2(u["pos"], u["lat"]) / upt
		var flat: Vector2 = Vector2(u["at"][0], u["at"][1]) / upt if u.has("at") else view.route.point(road.x, road.y)
		var here := Vector3(flat.x, view.terrain.height_on_road(flat, road), flat.y)
		var back := Vector3.ZERO
		var old: int = was.get(id, -1)
		if old >= 0:
			back = last["to"][old] - here
			struck[i] = last["struck"][old]
			face[i] = last["face"][old]
			walk[i] = last["walk"][old]
		else:
			struck[i] = -100.0
			walk[i] = -1.0
			var march: Vector2 = view.route.march_dir(team, u["pos"] / upt)
			face[i] = -1.0 if march.x < -0.1 or (absf(march.x) <= 0.1 and team == 1) else 1.0
		if absf(back.x) > 0.002:
			face[i] = -1.0 if back.x > 0.0 else 1.0
		if back.length_squared() < 0.000001:
			walk[i] = -1.0
		elif walk[i] < 0.0:
			walk[i] = clock
		if swings.has(id):
			struck[i] = swings[id]
		to[i] = here
		from[i] = here + back
		if hero:
			heroes.append(u)
		var c: Color = team_colors[team]
		if not hero:
			var light := c.lightened(0.15)
			spots.append_array([1.0, 0.0, 0.0, flat.x, 0.0, 1.0, 0.0, flat.y, light.r, light.g, light.b, 1.0])
		if not looks.has(seat) or not looks[seat].has(kind):
			unknown[[seat, kind]] = true
			continue
		var look: Dictionary = looks[seat][kind]
		# Tiers past a creature's own art are rank-ups: a bit bigger, with
		# gold pips over its head (one per rank).
		var rank := maxi(0, int(u.get("birth_tier", 0)) - int(look["tier"])) if not hero and look["tier"] > 0 else 0
		var grown := 1.0 + RANK_GROWTH * mini(rank, 4)
		if u.has("giant"):
			grown = u["giant"][0] / 100.0
		if not sprites.has(look["key"]):
			sprites[look["key"]] = PackedFloat32Array()
		sprites[look["key"]].append_array([
			back.x, look["height"] * grown, walk[i], here.x,
			back.y, face[i], struck[i], here.y,
			back.z, look["lift"], 0.0, here.z])
		var w := ring_w * (1.3 if hero else 1.0) * grown
		rings.append_array([back.x, w, 0.0, here.x, back.y, 0.0, 0.0, here.y + 0.03, back.z, 0.0, 0.0, here.z, c.r, c.g, c.b, c.a])
		for a in look["auras"]:
			var ac: Color = a[1]
			auras.append_array([back.x, a[0], 0.0, here.x, back.y, 0.0, 0.0, here.y + 0.04, back.z, 0.0, 0.0, here.z, ac.r, ac.g, ac.b, ac.a])
		if not hero and u["hp"] < u["max_hp"]:
			_mark(marks, here + Vector3(0, unit_h + 0.1, 0), back, MARK_BAR, float(u["hp"]) / u["max_hp"], 1.0 + team if bars_by_team else 0.0)
		if rank > 0:
			_mark(marks, here + Vector3(0, unit_h * grown + 0.05 + look["lift"], 0), back, MARK_PIPS, rank)
		if u.has("fx"):
			var fx: Dictionary = u["fx"]
			if fx.has("haste") and fx["haste"][2] > tick:   # by a war cry or drum roll
				_mark(marks, here + Vector3(0, 0.2, 0), back, MARK_HASTE, 0.0)
			if fx.has("chill") and fx["chill"][2] > tick:
				_mark(marks, here + Vector3(0, 0.2, 0), back, MARK_CHILL, 0.0)
			var shown := 0
			for k in EFFECTS.size():
				var effect: String = EFFECTS[k]
				if fx.has(effect) and fx[effect][2] > tick:
					_mark(marks, here + Vector3(0, unit_h + look["lift"], 0), back, MARK_EFFECT, k + shown * 16)
					shown += 1
	_made = {"state": state, "interval": interval, "index": index, "from": from, "to": to, "face": face, "walk": walk, "struck": struck,
		"sprites": sprites, "rings": rings, "auras": auras, "marks": marks, "dots": spots, "heroes": heroes, "unknown": unknown.keys()}


func _mark(marks: PackedFloat32Array, at: Vector3, back: Vector3, kind: float, value: float, color: float = 0.0) -> void:
	marks.append_array([back.x, kind, 0.0, at.x, back.y, value, 0.0, at.y, back.z, color, 0.0, at.z])


# --- questions ------------------------------------------------------------------

## Where a troop is shown right now, or null before it first shows.
func spot_of(id: int) -> Variant:
	var i: int = _now["index"].get(id, -1) if not _now.is_empty() else -1
	if i < 0:
		return null
	return (_now["from"][i] as Vector3).lerp(_now["to"][i], blend())


## The heroes on the field, as in the shown state.
func heroes() -> Array:
	return _now.get("heroes", [])
