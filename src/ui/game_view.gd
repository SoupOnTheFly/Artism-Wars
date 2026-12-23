## 2.5D view of a match, in the spirit of Warcraft III: tile terrain with
## cliffs and ramps, a tilted camera, and 2D billboard sprites for troops,
## paintings, workers and the Masterpiece.
##
## It draws whatever state it is given (a local simulation snapshot or a
## host snapshot) and interpolates only the visuals between updates. It
## never changes match state. Sprites come from the presentation catalog
## (see src/ui/sprites.gd), so real art replaces the placeholders by adding
## PNG files and one "sprite" line per entry.
extends Node3D

## Left click on the field: what is under the mouse (see pick_at()).
signal picked(what: Dictionary)
## Right click on the ground: the map point [x, y] in map units.
signal ground_right_clicked(at: Array)
## A left-drag box closed around some of my workers (ids in hiring order).
signal box_picked(ids: Array)

const FLY_HEIGHT := 1.2
const Terrain := preload("res://src/ui/terrain.gd")
const Sprites := preload("res://src/ui/sprites.gd")
const Projectiles := preload("res://src/art/projectiles.gd")
const Keybinds := preload("res://src/ui/keybinds.gd")
const UserSettings := preload("res://src/ui/user_settings.gd")
const Sfx := preload("res://src/ui/sfx.gd")

const PITCH_DEG := 56.0
const FOV_DEG := 40.0
const MIN_DIST := 8.0
const MAX_DIST := 140.0
const CANVAS_TILES := 2.0

var catalog: RefCounted
var presentation: RefCounted
var my_seat: int = -1
var my_team: int = 0
## Map point [x, y] (map units) of the selected painting, or [].
var selected_at: Array = []
## Read-only Simulation for rule questions (placement, home points).
var query: RefCounted
## Selected worker of mine ("lead" or a family), or "" for none.
var selected_worker: String = ""
## Every worker of mine in the selection (box select), primary first.
var selected_workers: Array = []
## Selected unit id, or -1.
var selected_unit: int = -1
## Building being placed: a ghost follows the mouse, green where it fits.
var placing_building: String = ""
## My team's ridge pad (0-based) selected, or -1.
var selected_pad: int = -1
## Structure id of the selected fixed tower of my team, or -1.
var selected_tower: int = -1
## Lane to point out on the ground and the minimap (where the selected
## painting sends its troops), or -1, and the road position it starts at.
var shown_lane: int = -1
var shown_lane_from := 0.0

var terrain: RefCounted
var route: RefCounted
var sprites: RefCounted
var sfx: Node                      # placeholder attack sounds (src/ui/sfx.gd)
var _state: Dictionary = {}
var _prev: Dictionary = {}         # unit id -> Vector2 (pos, lat) at previous update
var _interval: float = 0.05
var _since_update: float = 0.0
var _move_marks: Array = []        # {at: Vector2 tiles, t: float}: right-click move confirmations
const MOVE_MARK_S := 0.6
var _flashes: Array = []           # {from: Vector3, to: Vector3, ttl: float, color: Color}
var _shots: Array = []             # projectiles: {from, to, t, dur, arc, style, color} or, with a picture, {.., look}
var _pops: Dictionary = {}         # painting node key -> seconds of pop left
var _recoil: Dictionary = {}       # structure id -> seconds of firing kick left
var _tower_key: Dictionary = {}    # structure id -> node key
var _texts: Array = []             # {at: Vector3, text: String, ttl: float}
var _seat_team: Dictionary = {}    # seat id -> team
var _seat_rank: Dictionary = {}    # seat id -> yard index within its team
var _unit_family: Dictionary = {}  # unit id (rules) -> families
var _hover_map := Vector2.INF     # ground point under the mouse (tiles)
var _mouse_seen := false
var _mid_drag := false
## A menu is open over the match: the keys and the screen edge do not pan.
var input_blocked := false
var _sun: DirectionalLight3D
var _press_at := Vector2.INF       # left button press point while held
var _box := false                  # true once the left drag passes BOX_PX
const BOX_PX := 8.0
const EDGE_PX := 3.0

var _camera: Camera3D
var _focus := Vector2.ZERO        # map point shown just above the HUD panel
var _dist := 40.0
var _world: Node3D                 # terrain and decor, rebuilt per map
var _actors: Node3D                # sprites that follow the state
var _nodes: Dictionary = {}        # key -> Node3D
var _disc_mats: Array = []
var _disc_mesh: QuadMesh
var _overlay_layer: CanvasLayer
var _overlay: Control
var _font: Font


func _ready() -> void:
	_font = ThemeDB.fallback_font
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.61, 0.76, 0.9)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.85, 0.85, 0.95)
	e.ambient_light_energy = 0.22
	env.environment = e
	add_child(env)
	_sun = DirectionalLight3D.new()
	var sun := _sun
	sun.rotation_degrees = Vector3(-52, -38, 0)
	sun.light_energy = 0.6
	apply_shadows()
	sun.directional_shadow_max_distance = 120.0
	add_child(sun)
	_camera = Camera3D.new()
	_camera.fov = FOV_DEG
	_camera.far = 600.0
	_camera.near = 0.5
	add_child(_camera)
	_camera.make_current()
	sfx = Sfx.new()
	add_child(sfx)
	_overlay_layer = CanvasLayer.new()
	_overlay_layer.layer = 0
	add_child(_overlay_layer)
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	_overlay_layer.add_child(_overlay)
	_disc_mesh = QuadMesh.new()
	_disc_mesh.size = Vector2(1, 1)
	_disc_mesh.orientation = PlaneMesh.FACE_Y
	_update_camera()


func apply_shadows() -> void:
	_sun.shadow_enabled = UserSettings.value("video/shadows")


func setup(p_catalog: RefCounted, p_presentation: RefCounted, seat_id: int, team: int, map_id: String = "straight", seats: Array = []) -> void:
	catalog = p_catalog
	# Each seat's team and its yard's place among the team's seats.
	_seat_team = {}
	_seat_rank = {}
	var sizes := [0, 0]
	var ids: Array = seats.map(func(x): return int(x["seat"]))
	ids.sort()
	for id in ids:
		for x in seats:
			if int(x["seat"]) == id:
				_seat_team[id] = int(x["team"])
				_seat_rank[id] = sizes[int(x["team"])]
				sizes[int(x["team"])] += 1
	if not _seat_team.has(seat_id):
		_seat_team[seat_id] = team
		_seat_rank[seat_id] = 0
		sizes[team] = maxi(sizes[team], 1)
	presentation = p_presentation
	my_seat = seat_id
	my_team = team
	_state = {}
	_prev = {}
	_flashes = []
	_shots = []
	_recoil = {}
	_tower_key = {}
	selected_at = []
	selected_pad = -1
	selected_tower = -1
	shown_lane = -1
	selected_worker = ""
	selected_workers = []
	selected_unit = -1
	placing_building = ""
	_texts = []
	_unit_family = {}
	for bid in catalog.buildings:
		var b: Dictionary = catalog.buildings[bid]
		for uid in b["tier_of"]:
			_unit_family[uid] = b["families"]
	sprites = Sprites.new(presentation)
	sfx.setup(presentation.sounds())
	terrain = Terrain.new()
	terrain.setup(catalog, catalog.match_map(map_id, maxi(int(sizes[0]), int(sizes[1]))), sizes)
	route = terrain.route
	_disc_mats = []
	for t in 2:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_texture = sprites.disc_texture()
		m.albedo_color = presentation.team_color(t)
		_disc_mats.append(m)
	_build_world()
	center_on_yard()


func _build_world() -> void:
	if _world != null:
		_world.queue_free()
	if _actors != null:
		_actors.queue_free()
	_nodes = {}
	_world = Node3D.new()
	add_child(_world)
	_actors = Node3D.new()
	add_child(_actors)
	var colors := {}
	for k in Terrain.COLOR_KEYS + ["cliff"]:
		colors[k] = presentation.ground(k)
	var mi := MeshInstance3D.new()
	mi.mesh = terrain.build_mesh(colors)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 1.0
	mi.material_override = mat
	_world.add_child(mi)
	# A wide grass apron so the edge of the map never shows.
	var apron := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = terrain.rect.size + Vector2(400, 400)
	apron.mesh = pm
	var am := StandardMaterial3D.new()
	am.albedo_color = presentation.ground("grass").darkened(0.08)
	am.roughness = 1.0
	apron.material_override = am
	var c: Vector2 = terrain.rect.get_center()
	apron.position = Vector3(c.x, -0.4, c.y)
	_world.add_child(apron)
	_scatter_decor()
	_number_lanes()


## Each lane's number painted on its ground, near both teams' ridges and on
## both sides of the halfway line (maps with several lanes).
func _number_lanes() -> void:
	if route.lanes.is_empty():
		return
	var d: float = terrain.t["entry_d"] + 7.0
	var mid: float = route.length * 0.5
	for k in route.lane_count():
		for pos in [d, mid - 5.0, mid + 5.0, route.length - d]:
			var sign3 := Label3D.new()
			sign3.text = str(k + 1)
			sign3.font_size = 128
			sign3.pixel_size = 0.045
			sign3.outline_size = 24
			sign3.modulate = Color(1, 1, 1, 0.8)
			sign3.outline_modulate = Color(0.25, 0.2, 0.12, 0.7)
			sign3.rotation_degrees = Vector3(-90, 0, 0)
			sign3.position = _world_point(route.point(pos, route.lane_center(k, pos))) + Vector3(0, 0.03, 0)
			_world.add_child(sign3)


## Trees and rocks on open grass, placed by a fixed hash so every machine
## shows the same forest. Purely cosmetic.
func _scatter_decor() -> void:
	var r: Rect2 = terrain.rect
	var tree_h: float = presentation.sprite_height("tree", 3.0)
	var rock_h: float = presentation.sprite_height("rock", 0.8)
	for j in range(int(r.position.y), int(r.end.y), 2):
		for i in range(int(r.position.x), int(r.end.x), 2):
			var h: int = Terrain._hash(i, j)
			var roll := h % 100
			if roll >= 9:
				continue
			var p := Vector2(i + 0.3 + float(h % 13) / 13.0 * 1.4, j + 0.3 + float((h >> 5) % 11) / 11.0 * 1.4)
			if not _open_grass(p, 2.5):
				continue
			var kind := "rock" if roll < 2 else "tree"
			var s := _billboard(sprites.decor_texture(kind), (tree_h if kind == "tree" else rock_h) * (0.85 + float(h % 5) * 0.08))
			s.position = _world_point(p)
			_world.add_child(s)


func _open_grass(p: Vector2, clear: float) -> bool:
	for off in [Vector2.ZERO, Vector2(clear, 0), Vector2(-clear, 0), Vector2(0, clear), Vector2(0, -clear)]:
		if terrain.kind_at(p + off) != Terrain.GRASS:
			return false
	return not route.in_lane(route.local_of(p), clear)


func _billboard(tex: Texture2D, height_tiles: float, grid: Vector2i = Vector2i.ONE) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = tex
	s.hframes = grid.x
	s.vframes = grid.y
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.shaded = false
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var th := float(tex.get_height()) / float(grid.y)
	s.pixel_size = height_tiles / th
	s.offset = Vector2(0, th * 0.5)
	return s


func set_state(state: Dictionary, interval: float) -> void:
	var prev := {}
	for u in _state.get("units", []):
		prev[u["id"]] = _lerped(u)
	_prev = prev
	_state = state
	_interval = maxf(interval, 0.001)
	_since_update = 0.0
	_sync_actors()


func show_events(list: Array) -> void:
	if _state.is_empty() or route == null:
		return
	var by_id := {}
	for u in _state.get("units", []):
		by_id[u["id"]] = u
	var st_by_id := {}
	for st in _state.get("structures", []):
		st_by_id[st["id"]] = st
	for e in list:
		if SWING_EVENTS.has(e["type"]) and e.has("from") and by_id.has(e["from"]) and not bool(e.get("splash", false)):
			_swing(e["from"])
		if e["type"] == "tower_shot" and st_by_id.has(e["from_structure"]) and by_id.has(e["to"]):
			var st: Dictionary = st_by_id[e["from_structure"]]
			var top: float = presentation.sprite_height("guard" if st["kind"] == "guard" else "tower", 3.0) * 0.85
			var heavy := _structure_attack(st) == "blunt"
			_add_shot(_structure_world(st) + Vector3(0, top, 0), _unit_world(by_id[e["to"]]) + Vector3(0, 0.5, 0),
				"stone" if heavy else "arrow", 0.45 if heavy else 0.25, 2.0 if heavy else 0.6, presentation.team_color(int(st["team"])))
			_recoil[st["id"]] = RECOIL_S
			_sound(_structure_attack(st), _structure_world(st), true)
		elif e["type"] == "tower_shot" and st_by_id.has(e["from_structure"]) and e.has("builder"):
			var st2: Dictionary = st_by_id[e["from_structure"]]
			var top2: float = presentation.sprite_height("guard" if st2["kind"] == "guard" else "tower", 3.0) * 0.85
			for s in _state["seats"]:
				if int(s["seat"]) == int(e["seat"]):
					for w in s["builders"]:
						if w["id"] == e["builder"]:
							_add_shot(_structure_world(st2) + Vector3(0, top2, 0), _world_point(_worker_map_point(s, w)) + Vector3(0, 0.6, 0),
								"arrow", 0.25, 0.6, presentation.team_color(int(st2["team"])))
			_recoil[st2["id"]] = RECOIL_S
			_sound(_structure_attack(st2), _structure_world(st2), true)
		elif e["type"] == "attack_painting" and by_id.has(e["from"]):
			_unit_sound(by_id[e["from"]])
			_strike(by_id[e["from"]], _world_point(_painting_point(int(e["producer"]))) + Vector3(0, 0.8, 0))
		elif e["type"] == "attack_tower" and by_id.has(e["from"]) and st_by_id.has(e["structure"]):
			_unit_sound(by_id[e["from"]])
			_strike(by_id[e["from"]], _structure_world(st_by_id[e["structure"]]) + Vector3(0, 0.8, 0))
		elif e["type"] == "miss":
			var at = null
			if e.has("structure") and st_by_id.has(e["structure"]):
				at = _structure_world(st_by_id[e["structure"]])
			elif e.has("to") and by_id.has(e["to"]):
				at = _unit_world(by_id[e["to"]])
			if at != null:
				_texts.append({"at": at + Vector3(0, 2.0, 0), "text": "Miss", "ttl": 0.7})
		elif e["type"] == "shell" and by_id.has(e["from"]):
			var dest := _world_point(_painting_point(int(e["producer"]))) + Vector3(0, 1.0, 0)
			_add_flash(_unit_world(by_id[e["from"]]), dest, int(by_id[e["from"]]["team"]))
			_sound("siege", _unit_world(by_id[e["from"]]))
			_texts.append({"at": dest + Vector3(0, 1.6, 0), "text": "-%d" % int(e["damage"]), "ttl": 1.2})
		elif e["type"] == "cast" and by_id.has(e["from"]) and catalog.abilities.has(str(e["skill"])):
			_troop_cast(e, by_id)
		elif e["type"] == "burst":
			_pop(e)
		elif e["type"] == "attack" and e.has("skill"):
			pass   # drawn by its cast
		elif e["type"] == "cast" and by_id.has(e["from"]):
			var caster: Dictionary = by_id[e["from"]]
			_texts.append({"at": _unit_world(caster) + Vector3(0, 2.6, 0), "text": presentation.hero_ability(caster["unit"], str(e.get("spell", "")), str(e["skill"])) + "!", "ttl": 1.0})
			if e.has("to") and by_id.has(e["to"]):
				_add_flash(_unit_world(caster), _unit_world(by_id[e["to"]]), int(caster["team"]))
		elif e["type"] == "hero_level":
			for u in _state.get("units", []):
				if u["id"] == e["unit"]:
					_texts.append({"at": _unit_world(u) + Vector3(0, 2.8, 0), "text": "Level %d" % int(e["level"]), "ttl": 1.2})
		elif e["type"] == "attack" and by_id.has(e["from"]) and by_id.has(e["to"]) and bool(catalog.units[by_id[e["from"]]["unit"]]["ranged"]):
			var shooter: Dictionary = by_id[e["from"]]
			if not bool(e.get("splash", false)):
				_unit_sound(shooter)
			var hit_at := _unit_world(by_id[e["to"]])
			if not _add_own_shot(shooter, hit_at):
				_add_shot(_unit_world(shooter) + Vector3(0, 0.8, 0), hit_at + Vector3(0, 0.5, 0),
					"bolt", 0.2, 0.3, presentation.team_color(int(shooter["team"])).lightened(0.5))
		elif e["type"] == "attack" and by_id.has(e["from"]) and by_id.has(e["to"]):
			if not bool(e.get("splash", false)):
				_unit_sound(by_id[e["from"]])
			_add_flash(_unit_world(by_id[e["from"]]), _unit_world(by_id[e["to"]]), int(by_id[e["from"]]["team"]))
		elif e["type"] == "attack_structure" and by_id.has(e["from"]):
			_unit_sound(by_id[e["from"]])
			var sh: Dictionary = _state["strongholds"][int(e["team"])]
			_strike(by_id[e["from"]], _world_point(route.point(_tiles(int(sh["pos"])), 0.0)) + Vector3(0, 1.5, 0))


const RECOIL_S := 0.18
const OWN_SHOT_SPEED := 22.0   # tiles per second
const SIEGE_ARC := 1.4         # siege creatures lob whatever they shoot


## Plays the attack sound of a type when the spot is on screen.
func _sound(attack_type: String, at: Vector3, tower: bool = false) -> void:
	if attack_type != "" and _camera.is_position_in_frustum(at):
		sfx.play_attack(attack_type, tower)


func _unit_sound(u: Dictionary) -> void:
	_sound(str(catalog.units[u["unit"]].get("attack", "")), _unit_world(u))


func _add_shot(a: Vector3, b: Vector3, style: String, dur: float, arc: float, col: Color) -> void:
	if _shots.size() < 400:
		_shots.append({"from": a, "to": b, "t": 0.0, "dur": dur, "arc": arc, "style": style, "color": col})


## The projectile a player gave this troop. False when it has none, or
## fights up close.
func _add_own_shot(u: Dictionary, to: Vector3) -> bool:
	var look: Dictionary = sprites.shot(u["unit"], int(u["seat"]))
	var rules: Dictionary = catalog.units[u["unit"]]
	if look.is_empty() or not bool(rules["ranged"]):
		return false
	if _shots.size() < 400:
		var a := _unit_world(u) + Vector3(0, 0.8, 0)
		var b := to + Vector3(0, 0.5, 0)
		_shots.append({"from": a, "to": b, "t": 0.0, "dur": clampf(a.distance_to(b) / OWN_SHOT_SPEED, 0.2, 0.5),
			"arc": maxf(look["arc"], SIEGE_ARC) if rules["attack"] == "siege" else look["arc"], "look": look})
	return true


## A hit on a painting, tower or Masterpiece.
func _strike(u: Dictionary, to: Vector3) -> void:
	if not _add_own_shot(u, to):
		_add_flash(_unit_world(u), to, int(u["team"]))


func _structure_attack(st: Dictionary) -> String:
	if st["kind"] == "ridge":
		return str(catalog.defenses["ridge"]["tiers"][st["tower"]].get("attack", ""))
	return str(catalog.defenses["fixed_conv"][st["kind"]].get("attack", ""))


func _shot_point(sh: Dictionary, k: float) -> Vector3:
	return sh["from"].lerp(sh["to"], k) + Vector3(0, float(sh["arc"]) * 4.0 * k * (1.0 - k), 0)


## A troop ability: its name over the caster, a jagged bolt along a chain,
## or a burst line to every ally a war cry reached.
func _troop_cast(e: Dictionary, by_id: Dictionary) -> void:
	var caster: Dictionary = by_id[e["from"]]
	var look: Dictionary = presentation.ability(str(e["skill"]))
	var col := Color(str(look.get("color", "#ffffff")))
	var at := _unit_world(caster)
	_texts.append({"at": at + Vector3(0, 2.4, 0), "text": presentation.ability_name(str(e["skill"])) + "!", "ttl": 1.0})
	var from := at + Vector3(0, 1.0, 0)
	for id in e.get("path", []):
		if not by_id.has(id):
			break
		var to := _unit_world(by_id[id]) + Vector3(0, 0.6, 0)
		_add_bolt(from, to, col)
		from = to
	if e.has("path"):
		_sound("blunt", at)
	for id in e.get("allies", []):
		if by_id.has(id) and id != e["from"]:
			_flashes.append({"from": at + Vector3(0, 1.0, 0), "to": _unit_world(by_id[id]) + Vector3(0, 1.0, 0), "ttl": 0.35, "color": col})


## A troop that pops when it falls: a ring of short sparks and its name.
func _pop(e: Dictionary) -> void:
	var look: Dictionary = presentation.ability(str(e["skill"]))
	var col := Color(str(look.get("color", "#ffffff")))
	var at := _world_point(route.point(_tiles(int(e["pos"])), _tiles(int(e["lat"])))) + Vector3(0, 0.5, 0)
	var r := _tiles(int(catalog.abilities[e["skill"]]["radius_units"])) * 0.6
	for k in 8:
		var way := Vector3(cos(k * TAU / 8), 0.35, sin(k * TAU / 8))
		_flashes.append({"from": at + way * r * 0.3, "to": at + way * r, "ttl": 0.3, "color": col, "width": 4.0})
	_texts.append({"at": at + Vector3(0, 1.4, 0), "text": presentation.ability_name(str(e["skill"])) + "!", "ttl": 0.6})
	_sound("blunt", at)


## Lightning: a zig-zag of short flashes between two points.
func _add_bolt(a: Vector3, b: Vector3, col: Color) -> void:
	var prev := a
	var side := (b - a).cross(Vector3.UP).normalized() * 0.25
	for k in range(1, 6):
		var p := a.lerp(b, k / 5.0)
		if k < 5:
			p += side * (1.0 if k % 2 == 0 else -1.0) + Vector3(0, 0.1 * (k % 3), 0)
		_flashes.append({"from": prev, "to": p, "ttl": 0.3, "color": col, "width": 3.0})
		prev = p


func _add_flash(a: Vector3, b: Vector3, team: int) -> void:
	_flashes.append({"from": a + Vector3(0, 0.6, 0), "to": b + Vector3(0, 0.6, 0), "ttl": 0.12, "color": presentation.team_color(team).lightened(0.5)})


# --- coordinates -------------------------------------------------------------

func _tiles(units: int) -> float:
	return float(units) / float(catalog.units_per_tile)


func _rows() -> int:
	return int(catalog.economy["yard_rows"])


func _cols() -> int:
	return int(catalog.economy["yard_columns"])


func _world_point(p: Vector2) -> Vector3:
	return Vector3(p.x, terrain.height_at(p), p.y)


func team_of_seat(seat_id: int) -> int:
	return int(_seat_team.get(seat_id, 0))


func _yard_of(seat_id: int) -> Vector2:
	var team := team_of_seat(seat_id)
	var list: Array = terrain.yards[team]
	return list[clampi(int(_seat_rank.get(seat_id, 0)), 0, list.size() - 1)]


func _arr(v: Vector2i) -> Array:
	return [v.x, v.y]


## Map units [x, y] to map tiles.
func _mp(at: Array) -> Vector2:
	return Vector2(float(at[0]), float(at[1])) / float(catalog.units_per_tile)


func _painting_point(producer_id: int) -> Vector2:
	for p in _state.get("producers", []):
		if int(p["id"]) == producer_id:
			return _mp(p["at"])
	return Vector2.ZERO


## Where a unit stands on the map (tiles), eased between snapshots in map
## space. Flyers carry their own map point `at` (they leave the road).
func _lerped(u: Dictionary) -> Vector2:
	var cur: Vector2 = _mp(u["at"]) if u.has("at") else route.point(_tiles(int(u["pos"])), _tiles(int(u.get("lat", 0))))
	if not _prev.has(u["id"]):
		return cur
	var a := clampf(_since_update / _interval, 0.0, 1.0)
	return (_prev[u["id"]] as Vector2).lerp(cur, a)


func _structure_world(st: Dictionary) -> Vector3:
	return _world_point(route.point(_tiles(int(st["pos"])), _tiles(int(st["lat"]))))


## Map point of one of a team's ridge pads.
func pad_map_point(team: int, pad: int) -> Vector2:
	var t: Dictionary = terrain.t
	var per: int = t["pads"].size()   # numbered lane by lane, as in the simulation
	var pos: float = route.pos_of(team, t["pads"][pad % per])
	return route.point(pos, route.lane_center(pad / per, pos) + float(route.ridge_side) * (route.lane_half(pad / per, pos) + t["pad_offset"]))


func pad_count() -> int:
	return terrain.t["pads"].size() * route.lane_count()


## My pad near a map point (picked on the ridge top), or -1.
func pad_at(p: Vector2) -> int:
	if terrain == null:
		return -1
	for i in pad_count():
		if pad_map_point(my_team, i).distance_to(p) <= 0.75:
			return i
	return -1


func _unit_world(u: Dictionary) -> Vector3:
	return _world_point(_lerped(u))


## Screen point under the mouse projected onto the ground (level 0).
func _ground_at_screen(screen: Vector2, height: float = 0.0) -> Variant:
	var o := _camera.project_ray_origin(screen)
	var n := _camera.project_ray_normal(screen)
	if absf(n.y) < 0.0001:
		return null
	var t := (height - o.y) / n.y
	if t < 0:
		return null
	var hit := o + n * t
	return Vector2(hit.x, hit.z)


# --- camera and input -----------------------------------------------------------

func _update_camera() -> void:
	if _camera == null:
		return
	var p := deg_to_rad(PITCH_DEG)
	# Aim a little below the focus so it sits above the bottom HUD panel.
	var target := Vector3(_focus.x, 0, _focus.y + _dist * 0.1)
	_camera.position = target + Vector3(0, sin(p), cos(p)) * _dist
	_camera.look_at(target, Vector3.UP)


func fit_camera() -> void:
	if terrain == null:
		return
	var r: Rect2 = route.bounds(terrain.yard_back())
	var aspect := get_viewport().get_visible_rect().size.aspect()
	var half_fov := deg_to_rad(FOV_DEG) * 0.5
	var need_w := r.size.x * 0.5 / (tan(half_fov) * aspect)
	# Only about 60% of the screen height is free between the HUD panels.
	var need_h := r.size.y * 0.5 * sin(deg_to_rad(PITCH_DEG)) / tan(half_fov) / 0.6
	_dist = clampf(maxf(need_w, need_h) * 1.05, MIN_DIST, MAX_DIST)
	_look_at_map(r.get_center())


## Larger zoom means closer, like the old 2D camera's zoom factor.
func set_zoom(z: float) -> void:
	_dist = clampf(48.0 / maxf(z, 0.05), MIN_DIST, MAX_DIST)
	_update_camera()


func _look_at_map(p: Vector2) -> void:
	_focus = p
	_update_camera()


func center_on_yard() -> void:
	if route == null:
		return
	_dist = 26.0
	if query != null and my_seat >= 0:
		_look_at_map(_mp(_arr(query.home_point(my_seat))))
	else:
		_look_at_map(_yard_of(my_seat) if my_seat >= 0 else route.point(0, 0))


func center_on_ridge() -> void:
	if terrain == null:
		return
	_dist = 30.0
	_look_at_map(pad_map_point(my_team, 2))


func center_on_worker(builder_id: String) -> void:
	for s in _state.get("seats", []):
		if int(s["seat"]) != my_seat:
			continue
		for w in s["builders"]:
			if w["id"] == builder_id:
				_look_at_map(_worker_map_point(s, w))


func center_on_fight() -> void:
	var units: Array = _state.get("units", [])
	if units.is_empty():
		fit_camera()
		return
	var best: Dictionary = {}
	var dir := 1 if my_team == 0 else -1
	for u in units:
		if u["team"] == my_team and (best.is_empty() or int(u["pos"]) * dir > int(best["pos"]) * dir):
			best = u
	if best.is_empty():
		best = units[0]
	var w := _unit_world(best)
	_look_at_map(Vector2(w.x, w.z))


## Look at one of my team's towers ("outer", "inner"); false when gone.
func center_on_tower(kind: String) -> bool:
	for st in _state.get("structures", []):
		if st["kind"] == kind and int(st["team"]) == my_team:
			var w := _structure_world(st)
			_look_at_map(Vector2(w.x, w.z))
			return true
	return false


## Look at this player's hero; false when none is on the field.
func center_on_hero() -> bool:
	for u in _state.get("units", []):
		if u.has("hero") and int(u["team"]) == my_team:
			var w := _unit_world(u)
			_look_at_map(Vector2(w.x, w.z))
			return true
	return false


func _process(delta: float) -> void:
	_since_update += delta
	_overlay_layer.visible = visible
	for f in _flashes:
		f["ttl"] -= delta
	_flashes = _flashes.filter(func(f): return f["ttl"] > 0.0)
	for mk in _move_marks:
		mk["t"] += delta
	_move_marks = _move_marks.filter(func(mk): return mk["t"] < MOVE_MARK_S)
	for sh in _shots:
		sh["t"] += delta
	_shots = _shots.filter(func(sh): return sh["t"] < sh["dur"])
	for id in _recoil.keys():
		_recoil[id] -= delta
		var n: Node3D = _nodes.get(_tower_key.get(id, ""))
		var k := clampf(float(_recoil[id]) / RECOIL_S, 0.0, 1.0)
		if n != null:
			n.scale = Vector3(1.0 + 0.07 * k, 1.0 - 0.1 * k, 1.0)
		if _recoil[id] <= 0.0:
			_recoil.erase(id)
	for x in _texts:
		x["ttl"] -= delta
		x["at"] += Vector3(0, delta * 1.5, 0)
	_texts = _texts.filter(func(x): return x["ttl"] > 0.0)
	if not visible or catalog == null:
		return
	# The pan keys (WASD and the arrows) and the screen edge move the camera.
	var pan := Vector2.ZERO
	if not input_blocked:
		pan = Vector2(
			float(Keybinds.held("cam_right")) - float(Keybinds.held("cam_left")),
			float(Keybinds.held("cam_down")) - float(Keybinds.held("cam_up")))
	if not input_blocked and _mouse_seen and DisplayServer.window_is_focused():
		var m := get_viewport().get_mouse_position()
		var sz := get_viewport().get_visible_rect().size
		if Rect2(Vector2.ZERO, sz).has_point(m):
			pan += Vector2(float(m.x >= sz.x - EDGE_PX) - float(m.x <= EDGE_PX), float(m.y >= sz.y - EDGE_PX) - float(m.y <= EDGE_PX))
	if pan != Vector2.ZERO:
		var step := pan.normalized() * _dist * 1.2 * delta
		_focus += step
		_update_camera()
	var g = _ground_at_screen(get_viewport().get_mouse_position())
	_hover_map = g if g != null else Vector2.INF
	_move_units(delta)
	_overlay.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not visible or catalog == null:
		return
	if event is InputEventMouseMotion:
		_mouse_seen = true
		if _mid_drag and not Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE):
			_mid_drag = false
		if _press_at != Vector2.INF:
			if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
				_press_at = Vector2.INF
				_box = false
			elif placing_building == "" and event.position.distance_to(_press_at) > BOX_PX:
				_box = true
		if _mid_drag:
			# Middle-drag: grab the ground and drag it along with the mouse.
			var h := get_viewport().get_visible_rect().size.y
			var per_px := 2.0 * _dist * tan(deg_to_rad(FOV_DEG) * 0.5) / maxf(h, 1.0)
			_focus -= Vector2(event.relative.x, event.relative.y / sin(deg_to_rad(PITCH_DEG))) * per_px
			_update_camera()
			get_viewport().set_input_as_handled()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if _press_at != Vector2.INF:
			if _box:
				box_picked.emit(workers_in_box(Rect2(_press_at, Vector2.ZERO).expand(event.position)))
			else:
				picked.emit(pick_at(_press_at))
			get_viewport().set_input_as_handled()
		_press_at = Vector2.INF
		_box = false
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE:
		_mid_drag = event.pressed
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				_dist = clampf(_dist / 1.1, MIN_DIST, MAX_DIST)
				_update_camera()
			MOUSE_BUTTON_WHEEL_DOWN:
				_dist = clampf(_dist * 1.1, MIN_DIST, MAX_DIST)
				_update_camera()
			MOUSE_BUTTON_LEFT:
				# Decided on release: a click picks, a drag boxes workers.
				_press_at = event.position
				_box = false
				get_viewport().set_input_as_handled()
			MOUSE_BUTTON_RIGHT:
				var g = _ground_at_screen(event.position)
				ground_right_clicked.emit(_to_units(g) if g != null else [])
				get_viewport().set_input_as_handled()


## What a left click at a screen point picks, nearest first: one of my
## workers {kind: "worker", id}, any unit {kind: "unit", id}, any painting
## {kind: "painting", id}, a painting of mine going up {kind: "site",
## builder}, one of my ridge pads {kind: "pad", pad}, else the ground
## {kind: "ground", at: [x, y] map units}, or {} off the map.
func pick_at(screen: Vector2) -> Dictionary:
	if _state.is_empty() or terrain == null:
		return {}
	if placing_building == "":
		var best := {}
		var best_d := INF
		for s in _state["seats"]:
			if int(s["seat"]) != my_seat:
				continue
			for w in s["builders"]:
				if int(w.get("dead_until", 0)) > 0:
					continue
				var at := _world_point(_worker_map_point(s, w)) + Vector3(0, presentation.sprite_height("worker", 1.4) * 0.5, 0)
				var d := _pick_distance(screen, at, 0.75)
				if d < best_d:
					best_d = d
					best = {"kind": "worker", "id": w["id"]}
		var unit_h: float = presentation.sprite_height("unit", 1.3)
		for u in _state["units"]:
			var h: float = presentation.sprite_height("hero", 2.1) if u.has("hero") else unit_h
			var d2 := _pick_distance(screen, _unit_world(u) + Vector3(0, h * 0.5, 0), h * 0.5)
			if d2 < best_d:
				best_d = d2
				best = {"kind": "unit", "id": int(u["id"])}
		if not best.is_empty():
			return best
		var paint_h: float = presentation.sprite_height("painting", 2.2)
		for p in _state["producers"]:
			var d3 := _pick_distance(screen, _world_point(_mp(p["at"])) + Vector3(0, paint_h * 0.5, 0), CANVAS_TILES * 0.6)
			if d3 < best_d:
				best_d = d3
				best = {"kind": "painting", "id": int(p["id"])}
		for s2 in _state["seats"]:
			if int(s2["seat"]) != my_seat:
				continue
			for w2 in s2["builders"]:
				if w2["job"].get("kind", "") == "construct":
					var d4 := _pick_distance(screen, _world_point(_mp(w2["job"]["to"])) + Vector3(0, paint_h * 0.5, 0), CANVAS_TILES * 0.6)
					if d4 < best_d:
						best_d = d4
						best = {"kind": "site", "builder": w2["id"]}
		if not best.is_empty():
			return best
		var top = _ground_at_screen(screen, Terrain.LEVEL_H)
		var pad: int = pad_at(top) if top != null else -1
		if pad >= 0:
			return {"kind": "pad", "pad": pad}
		# My fixed towers and either Masterpiece, by their sprites; the
		# nearest wins so guards beside the frame stay clickable.
		var best2 := {}
		var best2_d := INF
		var tower_h: float = presentation.sprite_height("tower", 3.2)
		var guard_h: float = presentation.sprite_height("guard", 2.4)
		for st in _state.get("structures", []):
			if st["kind"] == "ridge" or int(st["team"]) != my_team:
				continue
			var h2: float = guard_h if st["kind"] == "guard" else tower_h
			var dt := _pick_distance(screen, _structure_world(st) + Vector3(0, h2 * 0.5, 0), 0.7)
			if dt < best2_d:
				best2_d = dt
				best2 = {"kind": "tower", "id": int(st["id"])}
		var sh_h: float = presentation.sprite_height("stronghold", 4.2)
		var size := float(presentation.structure("stronghold").get("size_tiles", 3))
		for sh in _state["strongholds"]:
			var at := _world_point(route.point(_tiles(int(sh["pos"])), 0.0)) + Vector3(0, sh_h * 0.65, 0)
			var dm := _pick_distance(screen, at, size * 0.45)
			if dm < best2_d:
				best2_d = dm
				best2 = {"kind": "masterpiece", "team": int(sh["team"])}
		if not best2.is_empty():
			return best2
		var low = _ground_at_screen(screen)
		var tid: int = fixed_tower_at(low) if low != null else -1
		if tid >= 0:
			return {"kind": "tower", "id": tid}
	var g = _ground_at_screen(screen)
	if g == null:
		return {}
	return {"kind": "ground", "at": _to_units(g)}


## My live workers whose feet are inside a screen rectangle, hiring order.
func workers_in_box(r: Rect2) -> Array:
	var out: Array = []
	for s in _state.get("seats", []):
		if int(s["seat"]) != my_seat:
			continue
		for w in s["builders"]:
			if int(w.get("dead_until", 0)) > 0:
				continue
			var c = _screen(_world_point(_worker_map_point(s, w)) + Vector3(0, 0.5, 0))
			if c != null and r.grow(6.0).has_point(c):
				out.append(w["id"])
	return out


func _to_units(p: Vector2) -> Array:
	return [roundi(p.x * catalog.units_per_tile), roundi(p.y * catalog.units_per_tile)]


## Screen distance from a click to a sprite, or INF when the click is
## outside a circle of `radius_tiles` around it.
## Id of my team's fixed tower (lane or Masterpiece guard) near a ground
## point, or -1.
func fixed_tower_at(p: Vector2) -> int:
	for st in _state.get("structures", []):
		if st["kind"] != "ridge" and int(st["team"]) == my_team and _structure_map(st).distance_to(p) <= 0.9:
			return int(st["id"])
	return -1


func _structure_map(st: Dictionary) -> Vector2:
	return route.point(_tiles(int(st["pos"])), _tiles(int(st["lat"])))


func _pick_distance(screen: Vector2, at: Vector3, radius_tiles: float) -> float:
	var c = _screen(at)
	if c == null:
		return INF
	var d: float = (c as Vector2).distance_to(screen)
	return d if d <= maxf(_px_per_tile(at) * radius_tiles, 12.0) else INF


## Ground points under the four screen corners (the minimap's view box).
func view_corners() -> PackedVector2Array:
	var out := PackedVector2Array()
	var sz := get_viewport().get_visible_rect().size
	for c in [Vector2(0, 0), Vector2(sz.x, 0), Vector2(sz.x, sz.y), Vector2(0, sz.y)]:
		var g = _ground_at_screen(c)
		if g == null:
			return PackedVector2Array()
		out.append(g)
	return out


func look_at_map(p: Vector2) -> void:
	_look_at_map(p)


## Look at a unit by id; false when it is gone.
func center_on_unit(unit_id: int) -> bool:
	for u in _state.get("units", []):
		if int(u["id"]) == unit_id:
			var w := _unit_world(u)
			_look_at_map(Vector2(w.x, w.z))
			return true
	return false


func center_on_at(at: Array) -> void:
	_look_at_map(_mp(at))


func center_on_structure(id: int) -> void:
	for st in _state.get("structures", []):
		if int(st["id"]) == id:
			_look_at_map(_structure_map(st))


func center_on_pad(pad: int) -> void:
	_look_at_map(pad_map_point(my_team, pad))


# --- actors (sprites that follow the state) ------------------------------------------

func _family_colors(families: Array) -> Array:
	return families.map(func(f): return presentation.family_color(f))


func _family_color(families: Array) -> Color:
	if families.is_empty():
		return Color.GRAY
	var c: Color = presentation.family_color(families[0])
	for i in range(1, families.size()):
		c = c.lerp(presentation.family_color(families[i]), 0.5)
	return c


## A billboard sprite plus a team-colored ring on the ground beneath it.
func _make_actor(tex: Texture2D, height_tiles: float, team: int, ring_tiles: float, grid: Vector2i = Vector2i.ONE) -> Node3D:
	var root := Node3D.new()
	if ring_tiles > 0.0:
		var ring := MeshInstance3D.new()
		ring.mesh = _disc_mesh
		ring.material_override = _disc_mats[team]
		ring.scale = Vector3(ring_tiles, 1, ring_tiles)
		ring.position.y = 0.03
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(ring)
	var s := _billboard(tex, height_tiles, grid)
	s.name = "Sprite"
	root.add_child(s)
	_actors.add_child(root)
	return root


## A player's drawing arrived: use it for these troops of their seat,
## including the ones already marching.
func set_skin(seat: int, unit_ids: Array, baked: Dictionary) -> void:
	sprites.set_skin(seat, unit_ids, baked)
	for u in _state.get("units", []):
		var key := "u%d" % int(u["id"])
		if int(u["seat"]) == seat and unit_ids.has(u["unit"]) and _nodes.has(key):
			_nodes[key].queue_free()
			_nodes.erase(key)
	for p in _state.get("producers", []):
		var pkey := "p%d:%s" % [int(p["id"]), p["unit"]]
		if int(p["seat"]) == seat and unit_ids.has(p["unit"]) and _nodes.has(pkey):
			_nodes[pkey].queue_free()
			_nodes.erase(pkey)
	_sync_actors()


func _sprite_of(n: Node3D) -> Sprite3D:
	return n.get_node("Sprite") as Sprite3D


## Create, update and remove sprites so they match the current state.
func _sync_actors() -> void:
	if terrain == null or _state.is_empty():
		return
	var keep := {}
	var unit_h: float = presentation.sprite_height("unit", 1.3)
	var ring := _tiles(int(catalog.economy["unit_body_radius_units"])) * 2.6
	for u in _state["units"]:
		var key := "u%d" % int(u["id"])
		keep[key] = true
		if not _nodes.has(key):
			var look: Dictionary = presentation.unit(u["unit"])
			var tint: Color = Color.html(str(look["color"])) if look.has("color") else _family_color(_unit_family.get(u["unit"], []))
			var tex: Texture2D = sprites.unit_texture(u["unit"], tint, int(u["seat"]))
			var h: float = presentation.sprite_height("hero", 2.1) if u.has("hero") else unit_h
			h *= sprites.unit_scale(u["unit"], int(u["seat"]))
			var grid: Vector2i = sprites.unit_sheet(u["unit"], int(u["seat"]))
			_nodes[key] = _make_actor(tex, h, int(u["team"]), ring * (1.3 if u.has("hero") else 1.0), grid)
			if grid != Vector2i.ONE:
				_sprite_of(_nodes[key]).frame = _walk_frame(grid.x, 0.0)
			# Tiers past a creature's own art are rank-ups: a bit bigger, with
			# gold pips over its head (one per rank).
			var rank := _rank(u)
			if rank > 0:
				_nodes[key].scale = Vector3.ONE * (1.0 + RANK_GROWTH * mini(rank, 4))
			_nodes[key].position = _unit_world(u)
	var paint_h: float = presentation.sprite_height("painting", 2.2)
	for p in _state["producers"]:
		var team := _team_of_seat(int(p["seat"]))
		var key := "p%d:%s" % [int(p["id"]), p["unit"]]
		keep[key] = true
		if not _nodes.has(key):
			var fams: Array = catalog.buildings[p["building"]]["families"]
			var n := _make_actor(sprites.painting_texture(p["building"], p["unit"], _family_colors(fams), int(p["seat"])), paint_h, team, CANVAS_TILES * 1.1)
			n.position = _world_point(_mp(p["at"]))
			_nodes[key] = n
			if int(_state["tick"]) > 1:
				_pops[key] = POP_S   # the frame goes on: a finished or upgraded painting
	for s in _state["seats"]:
		var team := int(s["team"])
		for w in s["builders"]:
			var job: Dictionary = w["job"]
			if job.get("kind", "") == "construct":
				var key := "c%d:%s:%s" % [int(s["seat"]), w["id"], job["building"]]
				keep[key] = true
				if not _nodes.has(key):
					var n2: Node3D
					if sprites.easel_texture() != null:
						n2 = _make_actor(sprites.easel_texture(), paint_h, team, CANVAS_TILES * 1.1, sprites.easel_sheet())
					else:
						var fams2: Array = catalog.buildings[job["building"]]["families"]
						n2 = _make_actor(sprites.painting_texture(job["building"], "", _family_colors(fams2)), paint_h, team, CANVAS_TILES * 1.1)
					n2.position = _world_point(_mp(job["to"]))
					_nodes[key] = n2
			var wkey := "w%d:%s" % [int(s["seat"]), w["id"]]
			keep[wkey] = true
			if not _nodes.has(wkey):
				var body: Color = Color(0.95, 0.95, 0.95) if w["family"] == "" else presentation.family_color(w["family"])
				_nodes[wkey] = _make_actor(sprites.worker_texture(w["id"], body, presentation.team_color(team)), presentation.sprite_height("worker", 1.4), team, 0.9, sprites.worker_sheet(w["id"]))
			# A painting just finished under this worker's brush: flourish and bow.
			var wn: Node3D = _nodes[wkey]
			if job.get("kind", "") == "construct":
				wn.set_meta("site", job["to"])
			elif wn.has_meta("site"):
				var site: Array = wn.get_meta("site")
				wn.remove_meta("site")
				for p in _state["producers"]:
					if int(p["at"][0]) == int(site[0]) and int(p["at"][1]) == int(site[1]):
						wn.set_meta("bow", BOW_S)
	var tower_h: float = presentation.sprite_height("tower", 3.2)
	var guard_h: float = presentation.sprite_height("guard", 2.4)
	for st in _state.get("structures", []):
		var look_id: String = st["tower"] if st["kind"] == "ridge" else st["kind"]
		var key := "t%d:%s" % [int(st["id"]), look_id]
		keep[key] = true
		if not _nodes.has(key):
			var nt := _make_actor(sprites.tower_texture(look_id, presentation.team_color(int(st["team"]))), guard_h if st["kind"] == "guard" else tower_h, int(st["team"]), 1.3)
			nt.position = _structure_world(st)
			_nodes[key] = nt
		_tower_key[st["id"]] = key
	for s4 in _state["seats"]:
		for w4 in s4["builders"]:
			var job4: Dictionary = w4["job"]
			if job4.get("kind", "") == "tower":
				var key4 := "tj%d:%d" % [int(s4["seat"]), int(job4["pad"])]
				keep[key4] = true
				if not _nodes.has(key4):
					var nj := _make_actor(sprites.tower_texture(job4["tower"], presentation.team_color(int(s4["team"]))), tower_h, int(s4["team"]), 1.3)
					nj.position = _world_point(pad_map_point(int(s4["team"]), int(job4["pad"])))
					_sprite_of(nj).modulate = Color(1, 1, 1, 0.45)
					_sprite_of(nj).alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
					_nodes[key4] = nj
	for sh in _state["strongholds"]:
		var key := "s%d:%s" % [int(sh["team"]), "down" if int(sh["hp"]) <= 0 else "up"]
		keep[key] = true
		if not _nodes.has(key):
			var col: Color = presentation.team_color(int(sh["team"])) if int(sh["hp"]) > 0 else Color(0.2, 0.2, 0.2)
			var size := float(presentation.structure("stronghold").get("size_tiles", 3))
			var n3 := _make_actor(sprites.stronghold_texture(col), presentation.sprite_height("stronghold", 4.2), int(sh["team"]), size * 1.3)
			n3.position = _world_point(route.point(_tiles(int(sh["pos"])), 0.0))
			_nodes[key] = n3
	for key in _nodes.keys():
		if not keep.has(key):
			_nodes[key].queue_free()
			_nodes.erase(key)
	# Constructions fade in as the work progresses.
	var tick := float(_state["tick"])
	for s in _state["seats"]:
		for w in s["builders"]:
			var job: Dictionary = w["job"]
			if job.get("kind", "") == "construct":
				var n4: Node3D = _nodes["c%d:%s:%s" % [int(s["seat"]), w["id"], job["building"]]]
				var arrive := float(job["arrive_tick"])
				var frac := 0.0 if tick < arrive else (tick - arrive) / maxf(float(job["finish_tick"]) - arrive, 1.0)
				var easel := _sprite_of(n4)
				if easel.hframes * easel.vframes > 1:
					# Blank canvas first, then each stage of the painting.
					easel.frame = clampi(int(clampf(frac, 0, 1) * easel.hframes * easel.vframes), 0, easel.hframes * easel.vframes - 1)
				else:
					easel.modulate = Color(1, 1, 1, 0.35 + 0.6 * clampf(frac, 0, 1))
					easel.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED


func _team_of_seat(seat_id: int) -> int:
	for s in _state.get("seats", []):
		if int(s["seat"]) == seat_id:
			return int(s["team"])
	return 0


## Seconds per walking frame and per attack swing (sheets: art/README.md).
const WALK_FRAME_S := 0.16
const SWING_EVENTS := ["attack", "attack_painting", "attack_tower", "attack_structure", "shell", "cast"]
const SWING_S := 0.36
const PAINT_FRAME_S := 0.13   # brush strokes while painting
const BOW_S := 1.5            # flourish, bow and stand back up
const POP_S := 0.35           # a finished painting's frame pops on
const RANK_GROWTH := 0.07     # size added per rank-up tier (up to 4)


## How many tiers a troop was made above the tier its art belongs to
## (`birth_tier` minus the unit's own tier); 0 for heroes and base tiers.
func _rank(u: Dictionary) -> int:
	if u.has("hero"):
		return 0
	var own := int(catalog.units[u["unit"]].get("tier", 0))
	return maxi(0, int(u.get("birth_tier", own)) - own) if own > 0 else 0


## Walking cycles 0, 1, 2, 1 (step, pass, step, pass); standing uses the
## passing frame.
func _walk_frame(cols: int, walked: float) -> int:
	if cols < 3:
		return int(walked / WALK_FRAME_S) % cols
	if walked <= 0.0:
		return 1
	var k := int(walked / WALK_FRAME_S) % 4
	return 1 if k == 3 else k


## Starts the attack row on a unit that has an animation sheet.
func _swing(unit_id) -> void:
	var n: Node3D = _nodes.get("u%d" % int(unit_id))
	if n != null and _sprite_of(n).vframes > 1:
		n.set_meta("swing", SWING_S)


## Picks the frame of an animated unit: attack row while swinging, walk row
## while moving, the standing frame otherwise.
func _animate(n: Node3D, spr: Sprite3D, moving: bool, delta: float) -> void:
	var swing: float = n.get_meta("swing", 0.0)
	if swing > 0.0:
		swing -= delta
		n.set_meta("swing", swing)
		var k := clampi(int((1.0 - swing / SWING_S) * spr.hframes), 0, spr.hframes - 1)
		spr.frame = spr.hframes + k
		return
	var walked: float = n.get_meta("walked", 0.0)
	walked = walked + delta if moving else 0.0
	n.set_meta("walked", walked)
	spr.frame = _walk_frame(spr.hframes, walked)


## Per-frame interpolation of everything that moves.
func _move_units(delta: float) -> void:
	if _state.is_empty():
		return
	for u in _state["units"]:
		var n: Node3D = _nodes.get("u%d" % int(u["id"]))
		if n == null:
			continue
		var w := _unit_world(u)
		var moved := w - n.position
		n.position = w
		var spr := _sprite_of(n)
		if bool(catalog.units[u["unit"]].get("flying", false)) and not n.has_meta("lifted"):
			spr.position.y += FLY_HEIGHT   # flyers hover above the crowd
			n.set_meta("lifted", true)
		if absf(moved.x) > 0.002:
			spr.flip_h = moved.x < 0
		elif not n.has_meta("faced"):
			var md: Vector2 = route.march_dir(int(u["team"]), _tiles(int(u["pos"])))
			spr.flip_h = md.x < -0.1 or (absf(md.x) <= 0.1 and int(u["team"]) == 1)
		n.set_meta("faced", true)
		if spr.hframes > 1 or spr.vframes > 1:
			_animate(n, spr, moved.length() > 0.0005, delta)
	for s in _state["seats"]:
		for w in s["builders"]:
			var n2: Node3D = _nodes.get("w%d:%s" % [int(s["seat"]), w["id"]])
			if n2 != null:
				n2.visible = int(w.get("dead_until", 0)) == 0
				var wp := _world_point(_worker_map_point(s, w))
				var step := wp - n2.position
				n2.position = wp
				var spr2 := _sprite_of(n2)
				if spr2.hframes > 1 or spr2.vframes > 1:
					_animate_worker(n2, spr2, w, int(s["team"]), step, delta)
	for key in _pops.keys():
		_pops[key] -= delta
		var pn: Node3D = _nodes.get(key)
		if pn != null:
			var k := clampf(1.0 - float(_pops[key]) / POP_S, 0.0, 1.0)
			pn.scale = Vector3.ONE * (0.6 + 0.4 * k + 0.12 * sin(k * PI))
		if _pops[key] <= 0.0:
			_pops.erase(key)


## Worker sheets: row 0 walks, row 1 paints (looping while working at a
## painting or tower), row 2 is the flourish and bow after a painting is done.
func _animate_worker(n: Node3D, spr: Sprite3D, w: Dictionary, team: int, step: Vector3, delta: float) -> void:
	var job: Dictionary = w["job"]
	if absf(step.x) > 0.002:
		spr.flip_h = step.x < 0
	var bow: float = n.get_meta("bow", 0.0)
	if bow > 0.0 and spr.vframes >= 3:
		bow -= delta
		n.set_meta("bow", bow)
		spr.frame = spr.hframes * 2 + clampi(int((1.0 - bow / BOW_S) * spr.hframes), 0, spr.hframes - 1)
		return
	var working: bool = ["construct", "tower"].has(job.get("kind", "")) and job.has("arrive_tick") \
		and float(_state["tick"]) >= float(job["arrive_tick"])
	if working and spr.vframes >= 2:
		var site: Vector2 = _mp(job["to"]) if job.get("kind", "") == "construct" else pad_map_point(team, int(job["pad"]))
		var to_site := _world_point(site) - n.position
		if absf(to_site.x) > 0.01:
			spr.flip_h = to_site.x < 0
		var painted: float = n.get_meta("painted", 0.0) + delta
		n.set_meta("painted", painted)
		spr.frame = spr.hframes + int(painted / PAINT_FRAME_S) % spr.hframes
		return
	_animate(n, spr, step.length() > 0.0005, delta)


## Where each painter stood to paint, by "seat:id": {"site": [x, y], "point": map point}.
## The sim leaves a worker at the painting's own spot when the job ends; the
## view keeps showing it beside the canvas (bowing) until it walks off.
var _stood: Dictionary = {}


## Where a worker stands now: walking jobs glide from `from` to `to`.
func _worker_map_point(s: Dictionary, w: Dictionary) -> Vector2:
	var job: Dictionary = w["job"]
	var key := "%d:%s" % [int(s.get("seat", -1)), w["id"]]
	var stood: Dictionary = _stood.get(key, {})
	if job.is_empty() or not job.has("from"):
		if not stood.is_empty() and _same_spot(w["at"], stood["site"]):
			return stood["point"]
		return _mp(w["at"])
	var tick := float(_state["tick"]) + clampf(_since_update / _interval, 0, 1)
	var dep := float(job["depart_tick"])
	var arr := float(job["arrive_tick"])
	var k := 1.0 if arr <= dep else clampf((tick - dep) / (arr - dep), 0, 1)
	var a := _mp(job["from"])
	if not stood.is_empty() and _same_spot(job["from"], stood["site"]):
		a = stood["point"]   # walk off from beside the last canvas
	var b := _mp(job["to"])
	if job.get("kind", "") == "construct":
		# Stop beside the easel, not inside it.
		var off := (a - b).normalized() * CANVAS_TILES * 0.6 if a.distance_to(b) > 0.01 else Vector2(0.8, 0)
		b += off
		_stood[key] = {"site": job["to"], "point": b}
	if job.has("via"):
		# Through the wall openings: share the walk out by leg length.
		var pts: Array = [a]
		for p in job["via"]:
			pts.append(_mp(p))
		pts.append(b)
		var total := 0.0
		for i in range(1, pts.size()):
			total += (pts[i] as Vector2).distance_to(pts[i - 1])
		var go := k * total
		for i in range(1, pts.size()):
			var leg: float = (pts[i] as Vector2).distance_to(pts[i - 1])
			if go <= leg and leg > 0.0:
				return (pts[i - 1] as Vector2).lerp(pts[i], go / leg)
			go -= leg
		return b
	return a.lerp(b, k)


static func _same_spot(p: Array, q: Array) -> bool:
	return int(p[0]) == int(q[0]) and int(p[1]) == int(q[1])


# --- overlay: bars, outlines, labels, shots --------------------------------------

func _screen(p: Vector3) -> Variant:
	if _camera.is_position_behind(p):
		return null
	return _camera.unproject_position(p)


func _bar(at: Vector3, width_px: float, frac: float, fill: Color, row: int = 0) -> void:
	var s = _screen(at)
	if s == null:
		return
	var o: Vector2 = s + Vector2(-width_px * 0.5, row * 6)
	_overlay.draw_rect(Rect2(o - Vector2.ONE, Vector2(width_px + 2, 6)), Color(0, 0, 0, 0.7))
	_overlay.draw_rect(Rect2(o, Vector2(width_px * clampf(frac, 0, 1), 4)), fill)


## Pixels per tile at a world point, so bars shrink when zooming out.
func _px_per_tile(at: Vector3) -> float:
	var a = _screen(at)
	var b = _screen(at + Vector3(1, 0, 0))
	if a == null or b == null:
		return 10.0
	return (b - a).length()


## WC3-style move confirmation: a green ring that shrinks onto the spot
## with four arrowheads closing in, gone in MOVE_MARK_S seconds.
func mark_move(at: Array) -> void:
	_move_marks.append({"at": _mp(at), "t": 0.0})


func _draw_move_marks() -> void:
	for mk in _move_marks:
		var k: float = mk["t"] / MOVE_MARK_S
		var c: Vector2 = mk["at"]
		var col := Color(0.35, 1.0, 0.4, 1.0 - k * k)
		var r := lerpf(1.4, 0.3, k)
		_ground_circle(c, r, Color(0, 0, 0, col.a * 0.6), 6.0)
		_ground_circle(c, r, col, 3.5)
		_ground_circle(c, r * 0.45, Color(col, col.a * 0.7), 1.5)
		var h: float = terrain.height_at(c) + 0.03
		for q in 4:
			var a := TAU * (q + 0.5) / 4.0
			var dir := Vector2(cos(a), sin(a))
			var tip = _screen(Vector3(c.x + dir.x * r * 1.15, h, c.y + dir.y * r * 1.15))
			var back = _screen(Vector3(c.x + dir.x * (r * 1.15 + 0.6), h, c.y + dir.y * (r * 1.15 + 0.6)))
			if tip == null or back == null:
				continue
			var along: Vector2 = (tip - back).normalized()
			var side := Vector2(-along.y, along.x) * 8.0
			var tri := PackedVector2Array([tip, back + side, back - side])
			_overlay.draw_colored_polygon(tri, col)
			_overlay.draw_polyline(PackedVector2Array([tip, back + side, back - side, tip]), Color(0, 0, 0, col.a * 0.6), 1.0)


func _ground_circle(c: Vector2, radius: float, col: Color, width: float) -> void:
	var pts := PackedVector2Array()
	var h: float = terrain.height_at(c) + 0.03
	for k in 33:
		var a := TAU * k / 32.0
		var sp = _screen(Vector3(c.x + cos(a) * radius, h, c.y + sin(a) * radius))
		if sp == null:
			return
		pts.append(sp)
	_overlay.draw_polyline(pts, col, width)


func _draw_overlay() -> void:
	if catalog == null or _state.is_empty() or not visible:
		return
	_draw_move_marks()
	if _box and _press_at != Vector2.INF:
		var box := Rect2(_press_at, Vector2.ZERO).expand(get_viewport().get_mouse_position())
		_overlay.draw_rect(box, Color(0.3, 1, 0.4, 0.12))
		_overlay.draw_rect(box, Color(0.3, 1, 0.4, 0.9), false, 1.5)
	var tick := float(_state["tick"])
	# Placement ghost: green where the painting fits, red where it does not.
	if placing_building != "" and _hover_map != Vector2.INF and query != null:
		var at := _to_units(_hover_map)
		var ok: bool = query.placement_block_reason(int(at[0]), int(at[1]), my_team) == "" and not query.near_listed(query.seat(my_seat), int(at[0]), int(at[1]))
		var r := float(catalog.economy["painting_radius_units"]) / float(catalog.units_per_tile)
		var c := Color(0.3, 1, 0.4) if ok else Color(1, 0.3, 0.3)
		_ground_circle(_hover_map, r, c, 3.0)
		_ground_circle(_hover_map, r * 0.6, Color(c, 0.6), 2.0)
	if not selected_at.is_empty():
		_ground_circle(_mp(selected_at), CANVAS_TILES * 0.6, Color.WHITE, 3.0)
	_draw_shown_lane()
	_draw_pads()
	var tower_h2: float = presentation.sprite_height("tower", 3.2)
	var guard_h2: float = presentation.sprite_height("guard", 2.4)
	for st in _state.get("structures", []):
		var top := _structure_world(st) + Vector3(0, (guard_h2 if st["kind"] == "guard" else tower_h2) + 0.15, 0)
		_bar(top, _px_per_tile(top) * 1.3, float(st["hp"]) / maxf(float(st["max_hp"]), 1.0), Color.LIME_GREEN)
		var up: Dictionary = st.get("upgrade", {})
		if not up.is_empty():
			var span := maxf(float(up["finish_tick"]) - float(up["start_tick"]), 1.0)
			_bar(top, _px_per_tile(top) * 1.3, (tick - float(up["start_tick"])) / span, Color.LIGHT_SKY_BLUE, 1)
	for s5 in _state["seats"]:
		for w5 in s5["builders"]:
			var job5: Dictionary = w5["job"]
			if job5.get("kind", "") == "tower":
				var at7 := _world_point(pad_map_point(int(s5["team"]), int(job5["pad"]))) + Vector3(0, tower_h2 + 0.15, 0)
				var arrive7 := float(job5["arrive_tick"])
				var fr7 := 0.0 if tick < arrive7 else (tick - arrive7) / maxf(float(job5["finish_tick"]) - arrive7, 1.0)
				_bar(at7, _px_per_tile(at7) * 1.3, fr7, Color.LIGHT_SKY_BLUE)
	for x in _texts:
		var sx = _screen(x["at"])
		if sx != null:
			_overlay.draw_string(_font, sx + Vector2(-12, 0), x["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, clampf(x["ttl"] / 0.4, 0, 1)))
	var paint_h: float = presentation.sprite_height("painting", 2.2)
	for p in _state["producers"]:
		var team := _team_of_seat(int(p["seat"]))
		var at := _world_point(_mp(p["at"])) + Vector3(0, paint_h + 0.15, 0)
		var w := CANVAS_TILES * _px_per_tile(at) * 0.9
		var b: Dictionary = catalog.buildings[p["building"]]
		if int(b["launch_ticks"]) > 0:
			var frac := 1.0 if p["waiting"] else (tick - float(p["cycle_start"])) / float(b["launch_ticks"])
			_bar(at, w, frac, Color.GOLD)
		var up: Dictionary = p["upgrade"]
		if not up.is_empty():
			var span := maxf(float(up["finish_tick"]) - float(up["start_tick"]), 1.0)
			_bar(at, w, (tick - float(up["start_tick"])) / span, Color.LIGHT_SKY_BLUE, 1)
		if int(p.get("hp", 0)) < int(p.get("max_hp", 0)):
			_bar(at, w, float(p["hp"]) / float(p["max_hp"]), Color.LIME_GREEN, 2)
		var s = _screen(at)
		if s != null:
			for i in int(p["tier"]):
				_overlay.draw_circle(s + Vector2(-w * 0.5 + 4 + i * 8, -6), 3.0, Color.GOLD)
			if p["waiting"] and team == my_team:
				_overlay.draw_string(_font, s + Vector2(-w * 0.5, -12), "Troop cap full", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)
	for s2 in _state["seats"]:
		for wk in s2["builders"]:
			if int(wk.get("dead_until", 0)) > 0:
				continue
			var job: Dictionary = wk["job"]
			if int(s2["seat"]) == my_seat:
				# Paintings still on a worker's list: a numbered ring each.
				for qi in wk["queue"].size():
					var o: Dictionary = wk["queue"][qi]
					if o.has("at"):
						_ground_circle(_mp(o["at"]), CANVAS_TILES * 0.5, Color(0.6, 0.85, 1, 0.8), 2.0)
						var sq = _screen(_world_point(_mp(o["at"])))
						if sq != null:
							_overlay.draw_string(_font, sq + Vector2(-4, 5), str(qi + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
			if int(wk.get("hp", 0)) < int(wk.get("max_hp", 0)):
				var atw := _world_point(_worker_map_point(s2, wk)) + Vector3(0, presentation.sprite_height("worker", 1.4) + 0.1, 0)
				_bar(atw, _px_per_tile(atw) * 0.9, float(wk["hp"]) / float(wk["max_hp"]), Color.LIME_GREEN, -1)
			if job.get("kind", "") == "construct":
				var at2 := _world_point(_mp(job["to"])) + Vector3(0, paint_h + 0.15, 0)
				var arrive := float(job["arrive_tick"])
				var fr := 0.0 if tick < arrive else (tick - arrive) / maxf(float(job["finish_tick"]) - arrive, 1.0)
				_bar(at2, CANVAS_TILES * _px_per_tile(at2) * 0.9, fr, Color.LIGHT_SKY_BLUE)
			elif str(job.get("kind", "")) == "direct":
				var at3 := _world_point(_worker_map_point(s2, wk)) + Vector3(0, 1.6, 0)
				var span2 := maxf(float(job["finish_tick"]) - float(job["start_tick"]), 1.0)
				_bar(at3, _px_per_tile(at3) * 1.2, (tick - float(job["start_tick"])) / span2, presentation.family_color(job["family"]) if job.has("family") else (presentation.family_color(wk["family"]) if wk["family"] != "" else Color.GOLD))
			if int(s2["seat"]) == my_seat and (wk["id"] == selected_worker or selected_workers.has(wk["id"])):
				var at4 := _world_point(_worker_map_point(s2, wk))
				var c4 = _screen(at4)
				if c4 != null:
					var r := _px_per_tile(at4) * 0.55
					_overlay.draw_arc(c4, r, 0, TAU, 24, Color.WHITE, 2.0)
	var unit_h: float = presentation.sprite_height("unit", 1.3)
	for u in _state["units"]:
		var max_hp := float(u.get("max_hp", catalog.units[u["unit"]]["hp"]))
		if u.has("hero"):
			var hero_h: float = presentation.sprite_height("hero", 2.1)
			var ath := _unit_world(u) + Vector3(0, hero_h + 0.1, 0)
			var wh := _px_per_tile(ath) * 1.3
			_bar(ath, wh, float(u["hp"]) / maxf(max_hp, 1.0), Color.LIME_GREEN)
			_bar(ath, wh, float(u["mana"]) / maxf(float(catalog.assaults["heroes"]["mana_max"]), 1.0), Color(0.35, 0.55, 1.0), 1)
			var sh5 = _screen(ath)
			if sh5 != null:
				_overlay.draw_string(_font, sh5 + Vector2(-wh * 0.5, -6), "%s  Lv %d" % [presentation.unit_name(u["unit"]), int(u["level"])], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)
		elif int(u["hp"]) < max_hp:
			var at5 := _unit_world(u) + Vector3(0, unit_h + 0.1, 0)
			_bar(at5, _px_per_tile(at5) * 0.9, float(u["hp"]) / max_hp, Color.LIME_GREEN)
		if int(u["id"]) == selected_unit:
			var atu := _unit_world(u)
			var cu = _screen(atu)
			if cu != null:
				_overlay.draw_arc(cu, _px_per_tile(atu) * (0.7 if u.has("hero") else 0.5), 0, TAU, 24, Color(0.4, 1, 0.4) if int(u["team"]) == my_team else Color(1, 0.4, 0.4), 2.0)
		# Troop auras: a faint ring of the aura's reach under the carrier.
		for aid in (query.rules_of(u) if query != null else catalog.units[u["unit"]]).get("abilities", []):
			var ab: Dictionary = catalog.abilities[aid]
			if str(ab["kind"]) == "aura":
				var ac := Color(str(presentation.ability(aid).get("color", "#ffffff")), 0.35)
				_ground_circle(_lerped(u), _tiles(int(ab["radius_units"])), ac, 1.5)
		# Hasted by a war cry or drum roll: a small orange spark at the feet.
		if u.has("fx") and u["fx"].has("haste") and float(u["fx"]["haste"][2]) > tick:
			var hs = _screen(_unit_world(u) + Vector3(0, 0.2, 0))
			if hs != null:
				_overlay.draw_circle(hs, 3.5, Color(1.0, 0.55, 0.2))
		# Chilled: a pale blue spark, like the orange one of a war cry.
		if u.has("fx") and u["fx"].has("chill") and float(u["fx"]["chill"][2]) > tick:
			var fs = _screen(_unit_world(u) + Vector3(0, 0.2, 0))
			if fs != null:
				_overlay.draw_circle(fs + Vector2(7, 0), 3.5, Color(0.6, 0.9, 1.0))
		var rank := _rank(u)
		if rank > 0:
			var lift := FLY_HEIGHT if bool(catalog.units[u["unit"]].get("flying", false)) else 0.0
			var atr := _unit_world(u) + Vector3(0, unit_h * (1.0 + RANK_GROWTH * mini(rank, 4)) + 0.05 + lift, 0)
			var cr = _screen(atr)
			if cr != null:
				var pip := maxf(2.0, _px_per_tile(atr) * 0.09)
				for i in rank:
					var c: Vector2 = cr + Vector2((i - (rank - 1) * 0.5) * pip * 2.4, -pip * 2.0)
					_overlay.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -pip), c + Vector2(pip, 0), c + Vector2(0, pip), c + Vector2(-pip, 0)]), Color(1.0, 0.84, 0.25))
		if u.has("shell"):
			var sc = _screen(_unit_world(u) + Vector3(0, unit_h + 0.1, 0))
			if sc != null:
				_overlay.draw_circle(sc + Vector2(0, -10), 4.0, Color.ORANGE_RED)
	var sh_h: float = presentation.sprite_height("stronghold", 4.2)
	for sh in _state["strongholds"]:
		var at6 := _world_point(route.point(_tiles(int(sh["pos"])), 0.0)) + Vector3(0, sh_h + 0.2, 0)
		var w6 := _px_per_tile(at6) * 4.0
		_bar(at6, w6, float(sh["hp"]) / float(sh["max_hp"]), Color.LIME_GREEN)
		var s6 = _screen(at6)
		if s6 != null:
			_overlay.draw_string(_font, s6 + Vector2(-w6 * 0.5, -4), str(presentation.structure("stronghold").get("name", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
	for f in _flashes:
		var a = _screen(f["from"])
		var b2 = _screen(f["to"])
		if a != null and b2 != null:
			_overlay.draw_line(a, b2, f["color"], float(f.get("width", 2.0)))
	for sh in _shots:
		var k := float(sh["t"]) / float(sh["dur"])
		var p = _screen(_shot_point(sh, k))
		var back = _screen(_shot_point(sh, maxf(k - 0.12, 0.0)))
		if p == null or back == null:
			continue
		if sh.has("look"):
			Projectiles.draw(_overlay, sh["look"], p, p - back if k > 0.0 else Vector2.RIGHT, _px_per_tile(_shot_point(sh, k)) * float(sh["look"]["size"]), sh["t"])
			continue
		match str(sh["style"]):
			"stone":
				_overlay.draw_circle(p, 7.0, Color(0.12, 0.1, 0.09))
				_overlay.draw_circle(p, 5.0, Color(0.62, 0.58, 0.52))
			"arrow":
				var dir: Vector2 = (p - back).normalized() * 16.0
				_overlay.draw_line(p - dir, p, Color(0.1, 0.07, 0.05), 4.0)
				_overlay.draw_line(p - dir, p, Color(0.93, 0.85, 0.65), 2.0)
				_overlay.draw_circle(p, 3.0, sh["color"].lightened(0.3))
			_:
				_overlay.draw_line(back, p, sh["color"], 3.0)


## Arrows running down the lane the selected painting sends its troops to.
func _draw_shown_lane() -> void:
	if shown_lane < 0 or shown_lane >= route.lane_count():
		return
	var dir := 1.0 if my_team == 0 else -1.0
	var gap := 4.0
	var pos := clampf(shown_lane_from, 0.0, route.length) + dir * fmod(Time.get_ticks_msec() / 1000.0 * 3.0, gap)
	while pos >= 0.0 and pos <= route.length:
		var tip = _screen(_world_point(route.point(pos + dir, route.lane_center(shown_lane, pos + dir))))
		var a = _screen(_world_point(route.point(pos, route.lane_center(shown_lane, pos) - 1.2)))
		var b = _screen(_world_point(route.point(pos, route.lane_center(shown_lane, pos) + 1.2)))
		if tip != null and a != null and b != null:
			_overlay.draw_polyline(PackedVector2Array([a, tip, b]), Color(0, 0, 0, 0.45), 6.0)
			_overlay.draw_polyline(PackedVector2Array([a, tip, b]), Color(1, 0.9, 0.3, 0.9), 3.0)
		pos += dir * gap


## Corner brackets on my ridge pads (GDD 10 placement preview): white when
## open, grey when taken, plus the range ring of the selected pad.
func _draw_pads() -> void:
	if terrain == null:
		return
	var taken := {}
	for st in _state.get("structures", []):
		if st["kind"] == "ridge" and int(st["team"]) == my_team:
			taken[int(st["pad"])] = true
	for s in _state["seats"]:
		for w in s["builders"]:
			if w["job"].get("kind", "") == "tower" and int(s["team"]) == my_team:
				taken[int(w["job"]["pad"])] = true
	for i in pad_count():
		var open := not taken.has(i)
		var col := Color(1, 1, 1, 0.8) if open else Color(0.3, 0.3, 0.3, 0.6)
		if i == selected_pad:
			col = Color(1, 0.9, 0.3)
		_brackets(pad_map_point(my_team, i), Terrain.LEVEL_H + 0.02, 0.45, col, 3.0 if i == selected_pad else 1.5)
	var c := Vector2.INF
	var reach := 0.0
	if selected_pad >= 0:
		reach = _tiles(int(catalog.defenses["ridge"]["tiers"][catalog.defenses["ridge"]["first"]]["reach_units"]))
		c = pad_map_point(my_team, selected_pad)
	for st in _state.get("structures", []):
		if int(st["id"]) == selected_tower:
			c = _structure_map(st)
			reach = _tiles(int(catalog.defenses["fixed_conv"][st["kind"]]["reach_units"]))
			_brackets(c, 0.02, 0.6, Color(1, 0.9, 0.3), 3.0)
	if c != Vector2.INF:
		var pts := PackedVector2Array()
		for k in 49:
			var a := TAU * k / 48.0
			var p := c + Vector2(cos(a), sin(a)) * reach
			var sp = _screen(Vector3(p.x, 0.05, p.y))
			if sp == null:
				return
			pts.append(sp)
		_overlay.draw_polyline(pts, Color(1, 0.9, 0.3, 0.7), 2.0)


func _brackets(c: Vector2, h: float, half: float, col: Color, width: float) -> void:
	var arm := half * 0.45
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var p: Vector2 = c + corner * half
		var a = _screen(Vector3(p.x, h, p.y))
		var b = _screen(Vector3(p.x - corner.x * arm, h, p.y))
		var d = _screen(Vector3(p.x, h, p.y - corner.y * arm))
		if a == null or b == null or d == null:
			continue
		_overlay.draw_line(a, b, col, width)
		_overlay.draw_line(a, d, col, width)
