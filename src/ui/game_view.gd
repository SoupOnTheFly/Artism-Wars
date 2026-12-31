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

const Words := preload("res://src/text/words.gd")
const HERO_TAG_PX := 44.0     # room a hero's bars and name take above its head
const FLY_HEIGHT := 1.2
const Terrain := preload("res://src/ui/terrain.gd")
const Ground := preload("res://src/ui/ground.gd")
const Sprites := preload("res://src/ui/sprites.gd")
const Projectiles := preload("res://src/art/projectiles.gd")
const Keybinds := preload("res://src/ui/keybinds.gd")
const UserSettings := preload("res://src/ui/user_settings.gd")
const Sfx := preload("res://src/ui/sfx.gd")
const Troops := preload("res://src/ui/troops.gd")

const PITCH_DEG := 56.0
const FOV_DEG := 40.0
const MIN_DIST := 8.0
const MAX_DIST := 140.0
const CANVAS_TILES := 2.0

var catalog: RefCounted
var presentation: RefCounted
var my_seat: int = -1
var my_team: int = 0
var _named_casts: Dictionary = {}   # [team, ability name] -> when it was last shown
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
## TOWER for a tower, which may also go on a free ridge pad.
const TOWER := "tower"
var placing_building: String = ""
## My team's ridge pad (0-based) selected, or -1.
var selected_pad: int = -1
## Structure id of the selected tower of my team that is not on a pad, or -1.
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
var troops: Node3D                 # every troop on the field (src/ui/troops.gd)
var _interval: float = 0.05
var _since_update: float = 0.0
var _move_marks: Array = []        # {at: Vector2 tiles, t: float}: right-click move confirmations
const MOVE_MARK_S := 0.6
var _flashes: Array = []           # {from: Vector3, to: Vector3, ttl: float, color: Color}
var _shots: Array = []             # projectiles: {from, to, t, dur, arc, style, color} or, with a picture, {.., look}
var _pops: Dictionary = {}         # painting node key -> seconds of pop left
var _recoil: Dictionary = {}       # structure id -> seconds of firing kick left
var _tower_key: Dictionary = {}    # structure id -> node key
var _texts: Array = []             # {at: Vector3, text: String, ttl: float, rise: pixels above it}
var _seat_team: Dictionary = {}    # seat id -> team
var _seat_rank: Dictionary = {}    # seat id -> yard index within its team
var _unit_family: Dictionary = {}  # unit id (rules) -> families
var _ground: RefCounted
var _ground_mat: ShaderMaterial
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
var _env: Environment
var _world: Node3D                 # ground and props, rebuilt per map
var _actors: Node3D                # sprites that follow the state
var _nodes: Dictionary = {}        # key -> Node3D
var _disc_mats: Array = []
var _disc_mesh: QuadMesh
var _overlay_layer: CanvasLayer
var _overlay: Control
var _font: Font
var _hero_plate := StyleBoxFlat.new()   # behind a hero's name


func _ready() -> void:
	_font = ThemeDB.fallback_font
	_hero_plate.set_border_width_all(2)
	_hero_plate.set_corner_radius_all(5)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_energy = 0.22
	env.environment = e
	_env = e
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


## The player picked other team colors, maybe in the middle of a match.
func recolor() -> void:
	if terrain == null:
		return
	for t in 2:
		_disc_mats[t].albedo_color = presentation.team_color(t)
	_ground_mat.set_shader_parameter("tint_of", _ground.tints())
	troops.recolor()
	if _state.is_empty():
		return
	troops.update(_state, _interval)
	# Towers and the rest carry their color in the picture: stand them up anew.
	for key in _nodes:
		_nodes[key].queue_free()
	_nodes = {}
	_sync_actors()
	_pops = {}


func bars_by_team() -> bool:
	return UserSettings.value("access/health_bars") == "team"


## Fill of a health bar; `by_team` asks for the team's even if bars are green.
func health_color(team: int, by_team: bool = bars_by_team()) -> Color:
	return presentation.team_color(team).lightened(0.2) if by_team else Color.LIME_GREEN


## The player wants few flashes and little motion.
static func calm() -> bool:
	return UserSettings.value("access/calm")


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
	troops = Troops.new()
	_actors.add_child(troops)
	troops.setup(self)
	var colors := {}
	for k in Terrain.COLOR_KEYS + ["cliff"]:
		colors[k] = presentation.ground(k)
	var mi := MeshInstance3D.new()
	mi.mesh = terrain.build_mesh(colors)
	_ground = Ground.new(presentation, terrain)
	_ground_mat = _ground.material()
	var mat := _ground_mat
	var ground := _ground
	mi.material_override = mat
	_world.add_child(mi)
	# A wide grass apron so the edge of the map never shows.
	var apron := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = terrain.rect.size + Vector2(400, 400)
	apron.mesh = pm
	apron.material_override = mat
	var c: Vector2 = terrain.rect.get_center()
	apron.position = Vector3(c.x, -0.4, c.y)
	_world.add_child(apron)
	_world.add_child(ground.props())
	var light: Dictionary = presentation.skin(presentation.skin_id).get("light", {})
	_sun.light_color = Color.html(str(light.get("sun", "#ffffff")))
	_env.ambient_light_color = Color.html(str(light.get("ambient", "#d9d9f2")))
	_env.background_color = presentation.ground("sky")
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
	_state = state
	_interval = maxf(interval, 0.001)
	_since_update = 0.0
	if terrain != null:
		troops.update(state, interval)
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
	var beasts := {}
	for m in monsters():
		beasts[m["id"]] = m
	var casters := {}   # a miss of theirs was an ability, not a shot
	for e in list:
		if e["type"] == "cast":
			casters[e["from"]] = true
		if SWING_EVENTS.has(e["type"]) and e.has("from") and by_id.has(e["from"]) and not bool(e.get("splash", false)):
			troops.swing(e["from"])
		if e["type"] == "tower_shot" and st_by_id.has(e["from_structure"]) and by_id.has(e["to"]):
			var st: Dictionary = st_by_id[e["from_structure"]]
			if e.has("via"):
				if by_id.has(e["via"]):
					_tower_spreads(st, _unit_world(by_id[e["via"]]), _unit_world(by_id[e["to"]]))
				continue
			_tower_shoots(st, _unit_world(by_id[e["to"]]) + Vector3(0, 0.5, 0))
			_recoil[st["id"]] = RECOIL_S
			_sound(_structure_attack(st), _structure_world(st), true)
		elif e["type"] == "tower_shot" and st_by_id.has(e["from_structure"]) and e.has("builder"):
			var st2: Dictionary = st_by_id[e["from_structure"]]
			for s in _state["seats"]:
				if int(s["seat"]) == int(e["seat"]):
					for w in s["builders"]:
						if w["id"] == e["builder"]:
							_tower_shoots(st2, _world_point(_worker_map_point(s, w)) + Vector3(0, 0.6, 0))
			_recoil[st2["id"]] = RECOIL_S
			_sound(_structure_attack(st2), _structure_world(st2), true)
		elif e["type"] == "attack_monster" and by_id.has(e["from"]) and beasts.has(e["monster"]):
			_unit_sound(by_id[e["from"]])
			_strike(by_id[e["from"]], _structure_world(beasts[e["monster"]]) + Vector3(0, 1.4, 0))
		elif e["type"] == "monster_attack" and beasts.has(e["monster"]) and by_id.has(e["to"]):
			var beast: Dictionary = beasts[e["monster"]]
			var hue := Color(str(presentation.monster(beast["kind"])["color"]))
			var mouth := _structure_world(beast) + Vector3(0, presentation.sprite_height("monster", 4.6) * 0.5, 0)
			if not bool(e["splash"]):
				_add_shot(mouth, _unit_world(by_id[e["to"]]) + Vector3(0, 0.4, 0), "heavy_bolt", 0.3, 0.8, hue)
				_sound(str(query.monster_kind(beast)["attack"]) if query != null else "", mouth, true)
				_recoil[beast["id"]] = RECOIL_S
				_tower_key[beast["id"]] = "m%d" % int(beast["id"])
		elif e["type"] == "monster_slain" and int(e["coins"]) > 0 and int(e["team"]) == my_team:
			_texts.append({"at": _structure_world(e) + Vector3(0, 2.0, 0), "text": Words.t("+%d coins", int(e["coins"])), "ttl": 2.0})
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
				if e.has("from") and by_id.has(e["from"]) and not casters.has(e["from"]):
					_shoot(by_id[e["from"]], at)
				_texts.append({"at": at + Vector3(0, 2.0, 0), "text": Words.t("Miss"), "ttl": 0.7})
		elif e["type"] == "cast" and by_id.has(e["from"]) and catalog.abilities.has(str(e["skill"])):
			_troop_cast(e, by_id)
		elif e["type"] == "burst":
			_pop(e)
		elif e["type"] == "bolt" and by_id.has(e["to"]):
			# A thunderstorm strikes: straight down out of the sky.
			var ground := _unit_world(by_id[e["to"]])
			_add_bolt(ground + Vector3(0.6, 7.0, 0), ground + Vector3(0, 0.3, 0), Color(str(presentation.element("lightning")["color"])))
			_sound("blunt", ground)
		elif e["type"] == "attack" and e.has("skill"):
			pass   # drawn by its cast
		elif e["type"] == "cast" and by_id.has(e["from"]):
			var caster: Dictionary = by_id[e["from"]]
			if e.has("path"):
				var spark := Color(str(presentation.element("lightning")["color"]))
				var from := _unit_world(caster) + Vector3(0, 1.0, 0)
				for id in e["path"]:
					if by_id.has(id):
						_add_bolt(from, _unit_world(by_id[id]) + Vector3(0, 0.6, 0), spark)
						from = _unit_world(by_id[id]) + Vector3(0, 0.6, 0)
				_branches(e, by_id, spark)
				_sound("blunt", from)
			_texts.append({"at": _over_head(caster), "rise": HERO_TAG_PX, "text": presentation.hero_ability(caster["unit"], str(e.get("spell", "")), str(e["skill"])) + "!", "ttl": 1.0})
			if e.has("to") and by_id.has(e["to"]):
				_add_flash(_unit_world(caster), _unit_world(by_id[e["to"]]), int(caster["team"]))
			for id in e.get("allies", []).slice(0, SPELL_LINES):
				if by_id.has(id) and id != e["from"] and id != e["to"]:
					_flashes.append({"from": _unit_world(caster) + Vector3(0, 1.0, 0), "to": _unit_world(by_id[id]) + Vector3(0, 0.8, 0), "ttl": 0.3,
						"color": presentation.team_color(int(caster["team"])).lightened(0.4)})
		elif e["type"] == "bounty":
			if int(e["seat"]) == my_seat:
				_texts.append({"at": _world_point(route.point(_tiles(int(e["pos"])), _tiles(int(e["lat"])))) + Vector3(0, 1.0, 0), "text": "+%d" % int(e["coins"]), "ttl": 0.8})
		elif e["type"] == "hero_level":
			for u in _state.get("units", []):
				if u["id"] == e["unit"]:
					_texts.append({"at": _over_head(u), "rise": HERO_TAG_PX, "text": Words.t("Level %d", int(e["level"])), "ttl": 1.2})
		elif e["type"] == "attack" and by_id.has(e["from"]) and by_id.has(e["to"]) and bool(catalog.units[by_id[e["from"]]["unit"]]["ranged"]):
			var shooter: Dictionary = by_id[e["from"]]
			if not bool(e.get("splash", false)):
				_unit_sound(shooter)
			_shoot(shooter, _unit_world(by_id[e["to"]]))
		elif e["type"] == "attack" and by_id.has(e["from"]) and by_id.has(e["to"]):
			if not bool(e.get("splash", false)):
				_unit_sound(by_id[e["from"]])
			_add_flash(_unit_world(by_id[e["from"]]), _unit_world(by_id[e["to"]]), int(by_id[e["from"]]["team"]))
		elif e["type"] == "attack_structure" and by_id.has(e["from"]):
			_unit_sound(by_id[e["from"]])
			var sh: Dictionary = _state["strongholds"][int(e["team"])]
			_strike(by_id[e["from"]], _world_point(route.point(_tiles(int(sh["pos"])), 0.0)) + Vector3(0, 1.5, 0))


const RECOIL_S := 0.18
const CAST_NAME_MS := 1500       # a team's casts of one ability show its name this often
const SPELL_LINES := 12         # troops a hero's spell draws a line to, at most
const OWN_SHOT_SPEED := 22.0   # tiles per second
const SIEGE_ARC := 1.4         # siege creatures lob whatever they shoot
const SIEGE_SHOT_SPEED := 16.0   # slower, so the eye can follow it
const SHOT_GROWTH := 0.12      # bigger per tier above the first
const SHOTS_MAX := 400
const SIEGE_SHOTS_MAX := 800   # siege still shows its shots when small ones fill the list


## Plays the attack sound of a type when the spot is on screen.
func _sound(attack_type: String, at: Vector3, tower: bool = false) -> void:
	if attack_type != "" and _camera.is_position_in_frustum(at):
		sfx.play_attack(attack_type, tower)


func _unit_sound(u: Dictionary) -> void:
	_sound(str(catalog.units[u["unit"]].get("attack", "")), _unit_world(u))


func _add_shot(a: Vector3, b: Vector3, style: String, dur: float, arc: float, col: Color) -> void:
	if _shots.size() < SHOTS_MAX:
		_shots.append({"from": a, "to": b, "t": 0.0, "dur": dur, "arc": arc, "style": style, "color": col})


## A point up a tower's picture, `part` of its height. Pictures face the
## camera, so up is the camera's up.
func _tower_top(st: Dictionary, part: float) -> Vector3:
	return _structure_world(st) + _camera.global_basis.y * _tower_tall(_tower_look(st)) * part


## What a tower looks like: a fixed kind, or the tier of a built one.
static func _tower_look(st: Dictionary) -> String:
	return st["tower"] if st["kind"] == "ridge" else st["kind"]


## Height in tiles of a tower's whole picture. "tall" in its look is a percent.
func _tower_picture(look_id: String) -> float:
	return presentation.sprite_height("guard" if look_id == "guard" else "tower", 3.2) * float(presentation.structure(look_id).get("tall", 100)) / 100.0


## Height in tiles up to the top of what is drawn: young towers are lower.
func _tower_tall(look_id: String) -> float:
	return _tower_picture(look_id) * sprites.tower_share(look_id)


## A tower's shot: what its family's look names, or the plain arrow or stone.
func _tower_shoots(st: Dictionary, to: Vector3) -> void:
	var a := _tower_top(st, 0.85)
	var heavy := _structure_attack(st) == "blunt"
	var look: Dictionary = _tower_shot_look(st)
	if look.is_empty():
		_add_shot(a, to, "stone" if heavy else "arrow", 0.45 if heavy else 0.25, 2.0 if heavy else 0.6, presentation.team_color(int(st["team"])))
	elif _shots.size() < SHOTS_MAX:
		_shots.append({"from": a, "to": to, "t": 0.0, "dur": 0.45 if heavy else 0.3, "arc": maxf(float(look["arc"]), 1.6 if heavy else 0.3), "look": look,
			"size": float(look["size"]) * (0.9 + 0.04 * int(catalog.defenses["ridge"]["tiers"][st["tower"]]["tier"]))})
	var e: Dictionary = catalog.defenses["ridge"]["tiers"][st["tower"]].get("effect", {}) if st["kind"] == "ridge" else {}
	if int(e.get("radius_units", 0)) > 0:
		_ring(to, _tiles(int(e["radius_units"])) * 0.8, Color(str(presentation.data["tower_effects"][e["kind"]])))


func _tower_shot_look(st: Dictionary) -> Dictionary:
	var id := str(presentation.structure(st["tower"]).get("shot", "")) if st["kind"] == "ridge" else ""
	return sprites.shot_look({"id": id}) if id != "" else {}


## A tower's hit going on from the troop it struck: a smaller shot down a
## chain, a spark to everyone a splash reaches.
func _tower_spreads(st: Dictionary, from: Vector3, to: Vector3) -> void:
	var look := _tower_shot_look(st)
	var up := Vector3(0, 0.5, 0)
	if catalog.defenses["ridge"]["tiers"][st["tower"]].has("chain") and not look.is_empty():
		if _shots.size() < SHOTS_MAX:
			_shots.append({"from": from + up, "to": to + up, "t": 0.0, "dur": 0.3, "arc": 0.3, "look": look, "size": float(look["size"])})
	else:
		_add_flash(from, to, int(st["team"]))


## Short sparks flying out in a circle.
func _ring(at: Vector3, r: float, col: Color) -> void:
	if calm():
		return
	for k in 8:
		var way := Vector3(cos(k * TAU / 8), 0.2, sin(k * TAU / 8))
		_flashes.append({"from": at + way * r * 0.5, "to": at + way * r, "ttl": 0.25, "color": col, "width": 3.0})


## Send off a ranged troop's projectile: its picture, or the plain bolt in
## its team's color (a thick one for siege). False when it fights up close.
func _shoot(u: Dictionary, to: Vector3) -> bool:
	var rules: Dictionary = catalog.units[u["unit"]]
	if not bool(rules["ranged"]):
		return false
	var siege: bool = rules["attack"] == "siege"
	if _shots.size() >= (SIEGE_SHOTS_MAX if siege else SHOTS_MAX):
		return true
	var a := _unit_world(u) + Vector3(0, presentation.sprite_height("unit", 1.6) * 0.5, 0)
	var b := to + Vector3(0, 0.5, 0)
	var look: Dictionary = sprites.shot(u["unit"], int(u["seat"]))
	var sh := {"from": a, "to": b, "t": 0.0, "dur": clampf(a.distance_to(b) / OWN_SHOT_SPEED, 0.2, 0.5), "arc": float(look.get("arc", 0.3))}
	if siege:
		sh["dur"] = clampf(a.distance_to(b) / SIEGE_SHOT_SPEED, 0.25, 0.7)
		sh["arc"] = maxf(sh["arc"], SIEGE_ARC)
	if look.is_empty():
		sh.merge({"style": "heavy_bolt" if siege else "bolt", "color": presentation.team_color(int(u["team"])).lightened(0.5)})
		if not siege:
			sh["dur"] = 0.2
	else:
		sh["look"] = look
		sh["size"] = float(look["size"]) * (1.0 + SHOT_GROWTH * (int(rules["tier"]) - 1) if look.has("grows") else 1.0)
	_shots.append(sh)
	return true


## A hit on a painting, tower or Masterpiece.
func _strike(u: Dictionary, to: Vector3) -> void:
	if not _shoot(u, to):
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
	# A crowd of Supports casts all the time: one name says it for all.
	_name_cast(int(caster["team"]), str(e["skill"]), at + Vector3(0, 2.4, 0), 1.0)
	var from := at + Vector3(0, 1.0, 0)
	for id in e.get("path", []):
		if not by_id.has(id):
			break
		var to := _unit_world(by_id[id]) + Vector3(0, 0.6, 0)
		_add_bolt(from, to, col)
		from = to
	_branches(e, by_id, col)
	if e.has("path"):
		_sound("blunt", at)
	for id in e.get("allies", []):
		if by_id.has(id) and id != e["from"]:
			_flashes.append({"from": at + Vector3(0, 1.0, 0), "to": _unit_world(by_id[id]) + Vector3(0, 1.0, 0), "ttl": 0.35, "color": col})


## Where a forked bolt goes on from the troop it hit.
func _branches(e: Dictionary, by_id: Dictionary, col: Color) -> void:
	if not e.has("branches") or not by_id.has(e["path"][0]):
		return
	var stem := _unit_world(by_id[e["path"][0]]) + Vector3(0, 0.6, 0)
	for id in e["branches"]:
		if by_id.has(id):
			_add_bolt(stem, _unit_world(by_id[id]) + Vector3(0, 0.6, 0), col)


## A troop that pops when it falls: a ring of short sparks and its name.
func _pop(e: Dictionary) -> void:
	var look: Dictionary = presentation.ability(str(e["skill"]))
	var col := Color(str(look.get("color", "#ffffff")))
	var at := _world_point(route.point(_tiles(int(e["pos"])), _tiles(int(e["lat"])))) + Vector3(0, 0.5, 0)
	var r := _tiles(int(catalog.abilities[e["skill"]]["radius_units"])) * 0.6
	for k in 8:
		var way := Vector3(cos(k * TAU / 8), 0.35, sin(k * TAU / 8))
		_flashes.append({"from": at + way * r * 0.3, "to": at + way * r, "ttl": 0.3, "color": col, "width": 4.0})
	_name_cast(int(e.get("team", -1)), str(e["skill"]), at + Vector3(0, 1.4, 0), 0.6)
	_sound("blunt", at)


## The name of an ability over its spot, now and then: a crowd of the same
## casters would cover the field with it.
func _name_cast(team: int, skill: String, at: Vector3, seconds: float) -> void:
	var who := [team, presentation.ability_name(skill)]
	var now := Time.get_ticks_msec()
	if now - int(_named_casts.get(who, -CAST_NAME_MS)) >= CAST_NAME_MS:
		_named_casts[who] = now
		_texts.append({"at": at, "text": who[1] + "!", "ttl": seconds})


## Lightning: a zig-zag of short flashes between two points, with a corner
## every tile or so, however long it is.
func _add_bolt(a: Vector3, b: Vector3, col: Color) -> void:
	var steps := clampi(int(a.distance_to(b) / 0.9), 3, 14)
	var prev := a
	var side := (b - a).cross(Vector3.FORWARD if absf((b - a).normalized().y) > 0.8 else Vector3.UP).normalized()
	for k in range(1, steps + 1):
		var p := a.lerp(b, float(k) / steps)
		if k < steps:
			var out := randf_range(0.2, 0.5) * (1.0 if k % 2 == 0 else -1.0)
			p += side * out + Vector3(0, randf_range(0.0, 0.35), 0)
		_flashes.append({"from": prev, "to": p, "ttl": 0.35, "color": col, "width": 3.5})
		prev = p


func _add_flash(a: Vector3, b: Vector3, team: int) -> void:
	if calm():
		return   # troops lunge anyway, and hundreds of these flicker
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


## Where a unit is shown right now, eased between snapshots in map space.
## Flyers carry their own map point `at` (they leave the road).
func _unit_world(u: Dictionary) -> Vector3:
	var shown = troops.spot_of(int(u["id"]))
	if shown != null:
		return shown
	return _world_point(_mp(u["at"]) if u.has("at") else route.point(_tiles(int(u["pos"])), _tiles(int(u.get("lat", 0)))))


## The neutral monsters on the field, if this match has them.
func monsters() -> Array:
	return _state["monsters"]["live"] if _state.has("monsters") else []


func _structure_world(st: Dictionary) -> Vector3:
	return _world_point(_structure_map(st))


## Map point a tower is going up on: open ground, or a ridge pad.
func tower_site(team: int, job: Dictionary) -> Vector2:
	return _mp(job["at"]) if job.has("at") else pad_map_point(team, int(job["pad"]))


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


## Look at the neutral monster; false when none is on the field.
func center_on_monster() -> bool:
	for m in monsters():
		var w := _structure_world(m)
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
	if not input_blocked and _mouse_seen and UserSettings.value("game/edge_pan") and DisplayServer.window_is_focused():
		var m := get_viewport().get_mouse_position()
		var sz := get_viewport().get_visible_rect().size
		if Rect2(Vector2.ZERO, sz).has_point(m):
			pan += Vector2(float(m.x >= sz.x - EDGE_PX) - float(m.x <= EDGE_PX), float(m.y >= sz.y - EDGE_PX) - float(m.y <= EDGE_PX))
	if pan != Vector2.ZERO:
		var step := pan.normalized() * _dist * 1.2 * delta * float(UserSettings.value("game/camera_speed"))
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
			var h: float = _hero_height(u) if u.has("hero") else unit_h
			var d2 := _pick_distance(screen, _unit_world(u) + Vector3(0, h * 0.5, 0), h * 0.5)
			if d2 < best_d:
				best_d = d2
				best = {"kind": "unit", "id": int(u["id"])}
		if not best.is_empty():
			return best
		for m in monsters():
			if _pick_distance(screen, _structure_world(m) + Vector3(0, presentation.sprite_height("monster", 4.6) * 0.4, 0), 1.6) < INF:
				return {"kind": "monster", "id": int(m["id"])}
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
				var job2: Dictionary = w2["job"]
				if job2.get("kind", "") == "construct" or job2.get("kind", "") == "tower" and job2.has("at"):
					var d4 := _pick_distance(screen, _world_point(_mp(job2.get("at", job2["to"]))) + Vector3(0, paint_h * 0.5, 0), CANVAS_TILES * 0.6)
					if d4 < best_d:
						best_d = d4
						best = {"kind": "site", "builder": w2["id"]}
		if not best.is_empty():
			return best
		var top = _ground_at_screen(screen, Terrain.LEVEL_H)
		var pad: int = pad_at(top) if top != null else -1
		if pad >= 0:
			return {"kind": "pad", "pad": pad}
		# My towers off the pads and either Masterpiece, by their sprites; the
		# nearest wins so guards beside the frame stay clickable.
		var best2 := {}
		var best2_d := INF
		for st in _state.get("structures", []):
			if int(st.get("pad", -1)) >= 0 or int(st["team"]) != my_team:
				continue
			var h2 := _tower_tall(_tower_look(st))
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
		var tid: int = tower_at(low) if low != null else -1
		if tid >= 0:
			return {"kind": "tower", "id": tid}
	elif placing_building == TOWER:
		var spot := _tower_spot(screen)
		if spot.has("pad"):
			return {"kind": "pad", "pad": spot["pad"]}
	var g = _ground_at_screen(screen)
	if g == null:
		return {}
	return {"kind": "ground", "at": _to_units(g)}


## Where a tower would go up under a screen point: {"pad", "map"} on a ridge
## pad, else {"map"}, or {} off the map.
func _tower_spot(screen: Vector2) -> Dictionary:
	var top = _ground_at_screen(screen, Terrain.LEVEL_H)
	var pad: int = pad_at(top) if top != null else -1
	if pad >= 0:
		return {"pad": pad, "map": pad_map_point(my_team, pad)}
	var g = _ground_at_screen(screen)
	return {} if g == null else {"map": g}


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
## Id of my team's tower off the pads near a ground point, or -1.
func tower_at(p: Vector2) -> int:
	for st in _state.get("structures", []):
		if int(st.get("pad", -1)) < 0 and int(st["team"]) == my_team and _structure_map(st).distance_to(p) <= 0.9:
			return int(st["id"])
	return -1


func _structure_map(st: Dictionary) -> Vector2:
	return _mp(st["at"]) if st.has("at") else route.point(_tiles(int(st["pos"])), _tiles(int(st["lat"])))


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


## The color of a troop without art of its own.
func unit_tint(unit_id: String) -> Color:
	var look: Dictionary = presentation.unit(unit_id)
	return Color.html(str(look["color"])) if look.has("color") else _family_color(_unit_family.get(unit_id, []))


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
	troops.forget_looks()
	for p in _state.get("producers", []):
		var pkey := "p%d:%s" % [int(p["id"]), p["unit"]]
		if int(p["seat"]) == seat and unit_ids.has(p["unit"]) and _nodes.has(pkey):
			_nodes[pkey].queue_free()
			_nodes.erase(pkey)
	var wkey := "w%d:%s" % [seat, Sprites.ARTIST]
	if unit_ids.has(Sprites.ARTIST) and _nodes.has(wkey):
		_nodes[wkey].queue_free()
		_nodes.erase(wkey)
	_sync_actors()


func _sprite_of(n: Node3D) -> Sprite3D:
	return n.get_node("Sprite") as Sprite3D


## Create, update and remove sprites so they match the current state.
func _sync_actors() -> void:
	if terrain == null or _state.is_empty():
		return
	var keep := {}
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
				_nodes[wkey] = _make_actor(sprites.worker_texture(w["id"], body, presentation.team_color(team), int(s["seat"])),
					presentation.sprite_height("worker", 1.4) * sprites.worker_scale(w["id"], int(s["seat"])), team, 0.9, sprites.worker_sheet(w["id"], int(s["seat"])))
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
	for st in _state.get("structures", []):
		var look_id := _tower_look(st)
		var key := "t%d:%s" % [int(st["id"]), look_id]
		keep[key] = true
		if not _nodes.has(key):
			var nt := _make_actor(sprites.tower_texture(look_id, presentation.team_color(int(st["team"]))), _tower_picture(look_id), int(st["team"]), 1.3)
			nt.position = _structure_world(st)
			_nodes[key] = nt
		_tower_key[st["id"]] = key
	for m in monsters():
		var mkey := "m%d" % int(m["id"])
		keep[mkey] = true
		if not _nodes.has(mkey):
			var nm := _make_actor(sprites.monster_texture(m["kind"]), presentation.sprite_height("monster", 4.6), 0, 0.0)
			nm.position = _structure_world(m)
			_nodes[mkey] = nm
			_pops[mkey] = POP_S
	for s4 in _state["seats"]:
		for w4 in s4["builders"]:
			var job4: Dictionary = w4["job"]
			if job4.get("kind", "") == "tower":
				var site4 := tower_site(int(s4["team"]), job4)
				var key4 := "tj%d:%s" % [int(s4["seat"]), site4]
				keep[key4] = true
				if not _nodes.has(key4):
					var nj := _make_actor(sprites.tower_texture(job4["tower"], presentation.team_color(int(s4["team"]))), _tower_picture(job4["tower"]), int(s4["team"]), 1.3)
					nj.position = _world_point(site4)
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
	# Boss waves: the flanks step out of a smaller canvas on each side.
	if query != null and query.waves != null and query.waves.flanks:
		for side in [-1, 1]:
			var key7 := "flank%d" % side
			keep[key7] = true
			if not _nodes.has(key7):
				var n7 := _make_actor(sprites.stronghold_texture(presentation.team_color(1)), _flank_height(), 1, 1.8)
				n7.position = _flank_point(side)
				_nodes[key7] = n7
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


func _unit_by_id(id: int) -> Dictionary:
	if id >= 0:
		for u in _state.get("units", []):
			if u["id"] == id:
				return u
	return {}


func _team_of_seat(seat_id: int) -> int:
	for s in _state.get("seats", []):
		if int(s["seat"]) == seat_id:
			return int(s["team"])
	return 0


## Seconds per walking frame (sheets: art/README.md).
const WALK_FRAME_S := 0.16
const SWING_S := 0.36         # one attack swing
const SWING_EVENTS := ["attack", "attack_monster", "attack_painting", "attack_tower", "attack_structure", "cast"]
const PAINT_FRAME_S := 0.13   # brush strokes while painting
const BOW_S := 1.5            # flourish, bow and stand back up
const POP_S := 0.35           # a finished painting's frame pops on


## Walking cycles 0, 1, 2, 1 (step, pass, step, pass); standing uses the
## passing frame.
func _walk_frame(cols: int, walked: float) -> int:
	if cols < 3:
		return int(walked / WALK_FRAME_S) % cols
	if walked <= 0.0:
		return 1
	var k := int(walked / WALK_FRAME_S) % 4
	return 1 if k == 3 else k


## Walks a worker's sheet while it moves, and shows it standing otherwise.
func _animate(n: Node3D, spr: Sprite3D, moving: bool, delta: float) -> void:
	var walked: float = n.get_meta("walked", 0.0)
	walked = walked + delta if moving else 0.0
	n.set_meta("walked", walked)
	spr.frame = _walk_frame(spr.hframes, walked)


## Per-frame interpolation of everything that moves (troops move themselves).
func _move_units(delta: float) -> void:
	if _state.is_empty():
		return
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
		var site: Vector2 = _mp(job["to"]) if job.get("kind", "") == "construct" else tower_site(team, job)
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
	_bar_px(s + Vector2(-width_px * 0.5, row * 6), width_px, frac, fill)


## The same with its top left corner given on the screen.
func _bar_px(o: Vector2, width_px: float, frac: float, fill: Color) -> void:
	_overlay.draw_rect(Rect2(o - Vector2.ONE, Vector2(width_px + 2, 6)), Color(0, 0, 0, 0.7))
	_overlay.draw_rect(Rect2(o, Vector2(width_px * clampf(frac, 0, 1), 4)), fill)


## The point where a hero's picture ends. Pictures face the camera, so up
## in the picture is the camera's up, not the world's.
func _over_head(u: Dictionary) -> Vector3:
	var lift := FLY_HEIGHT if bool(catalog.units[u["unit"]].get("flying", false)) else 0.0
	return _unit_world(u) + Vector3(0, lift, 0) + _camera.global_basis.y * _hero_height(u)


## Height of a hero's picture in tiles; a giant's is a few times that.
func _hero_height(u: Dictionary) -> float:
	return presentation.sprite_height("hero", 2.1) * (u["giant"][0] / 100.0 if u.has("giant") else 1.0)


## A hero's health and mana above its head, and its name and level on a
## plate above those: dark in the team's color with a golden border.
func _draw_hero_tag(u: Dictionary) -> void:
	var at := _over_head(u)
	var s = _screen(at)
	if s == null:
		return
	var w := _px_per_tile(at) * 1.3
	var bars: Vector2 = s + Vector2(-w * 0.5, -14)
	_bar_px(bars, w, float(u["hp"]) / maxf(float(u["max_hp"]), 1.0), health_color(int(u["team"])))
	_bar_px(bars + Vector2(0, 6), w, float(u["mana"]) / maxf(float(catalog.assaults["heroes"]["mana_max"]), 1.0), Color(0.35, 0.55, 1.0))
	var text: String = presentation.giant_name(u["unit"]) if u.has("giant") else Words.t("%s  Lv %d", [presentation.unit_name(u["unit"]), int(u["level"])])
	_name_plate(s, text, presentation.team_color(int(u["team"])), presentation.hero_border())


## Text on the battlefield, always with a dark outline so that it reads on
## any ground. The outline fades together with the text.
func _write(at: Vector2, text: String, px: int, color: Color) -> void:
	_overlay.draw_string_outline(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(0, 0, 0, color.a))
	_overlay.draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


## A bordered plate with a name, above the bars over somebody's head.
func _name_plate(s: Vector2, text: String, tint: Color, border: Color) -> void:
	var text_size := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
	var plate_size := (text_size + Vector2(14, 4)).ceil()
	var plate := Rect2((s + Vector2(-plate_size.x * 0.5, -18 - plate_size.y)).round(), plate_size)
	_hero_plate.bg_color = Color(tint.darkened(0.72), 0.92)
	_hero_plate.border_color = border
	_overlay.draw_style_box(_hero_plate, plate)
	_write(plate.position + Vector2(7, 2 + _font.get_ascent(13)), text, 13, Color.WHITE)


## A neutral monster's health and name, like a hero's but twice as wide.
func _draw_monster_tag(m: Dictionary) -> void:
	var at: Vector3 = _structure_world(m) + _camera.global_basis.y * presentation.sprite_height("monster", 4.6)
	var s = _screen(at)
	if s == null:
		return
	var hue := Color(str(presentation.monster(m["kind"])["color"]))
	var w := _px_per_tile(at) * 3.2
	_bar_px(s + Vector2(-w * 0.5, -10), w, float(m["hp"]) / maxf(float(m["max_hp"]), 1.0), hue)
	_name_plate(s, str(presentation.monster(m["kind"])["name"]), hue, hue)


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


## Where a map point in map units shows on the screen, or null.
func screen_of(at: Array) -> Variant:
	var p := _mp(at)
	return _screen(Vector3(p.x, terrain.height_at(p) + 0.03, p.y))


## Boss waves: the canvas the creatures of one flank come out of.
func _flank_point(side: int) -> Vector3:
	var at: Array = query.waves.entry_at(query, side)
	return _world_point(route.point(_tiles(int(at[0])), _tiles(int(at[1]))))


func _flank_height() -> float:
	return presentation.sprite_height("stronghold", 4.2) * 0.6


## A circle on the ground around a map point, drawn by another control.
func ring_on(on: CanvasItem, at: Array, radius: float, col: Color) -> void:
	_ground_circle(_mp(at), radius, col, 3.5, on)


func _ground_circle(c: Vector2, radius: float, col: Color, width: float, on: CanvasItem = _overlay) -> void:
	var pts := PackedVector2Array()
	var h: float = terrain.height_at(c) + 0.03
	for k in 33:
		var a := TAU * k / 32.0
		var sp = _screen(Vector3(c.x + cos(a) * radius, h, c.y + sin(a) * radius))
		if sp == null:
			return
		pts.append(sp)
	on.draw_polyline(pts, col, width)


func _draw_overlay() -> void:
	if catalog == null or _state.is_empty() or not visible:
		return
	_draw_move_marks()
	if _box and _press_at != Vector2.INF:
		var box := Rect2(_press_at, Vector2.ZERO).expand(get_viewport().get_mouse_position())
		_overlay.draw_rect(box, Color(0.3, 1, 0.4, 0.12))
		_overlay.draw_rect(box, Color(0.3, 1, 0.4, 0.9), false, 1.5)
	var tick := float(_state["tick"])
	_draw_ghost()
	if not selected_at.is_empty():
		_ground_circle(_mp(selected_at), CANVAS_TILES * 0.6, Color.WHITE, 3.0)
	_draw_shown_lane()
	_draw_pads()
	for st in _state.get("structures", []):
		var top := _tower_top(st, 1.0) + Vector3(0, 0.15, 0)
		_bar(top, _px_per_tile(top) * 1.3, float(st["hp"]) / maxf(float(st["max_hp"]), 1.0), health_color(int(st["team"])))
		var up: Dictionary = st.get("upgrade", {})
		if not up.is_empty():
			var span := maxf(float(up["finish_tick"]) - float(up["start_tick"]), 1.0)
			_bar(top, _px_per_tile(top) * 1.3, (tick - float(up["start_tick"])) / span, Color.LIGHT_SKY_BLUE, 1)
	for s5 in _state["seats"]:
		for w5 in s5["builders"]:
			var job5: Dictionary = w5["job"]
			if job5.get("kind", "") == "tower":
				var at7 := _world_point(tower_site(int(s5["team"]), job5)) + _camera.global_basis.y * _tower_tall(job5["tower"]) + Vector3(0, 0.15, 0)
				var arrive7 := float(job5["arrive_tick"])
				var fr7 := 0.0 if tick < arrive7 else (tick - arrive7) / maxf(float(job5["finish_tick"]) - arrive7, 1.0)
				_bar(at7, _px_per_tile(at7) * 1.3, fr7, Color.LIGHT_SKY_BLUE)
	for x in _texts:
		var sx = _screen(x["at"])
		if sx != null:
			_write(sx + Vector2(-12, -float(x.get("rise", 0.0))), x["text"], 13, Color(1, 1, 1, clampf(x["ttl"] / 0.4, 0, 1)))
	var paint_h: float = presentation.sprite_height("painting", 2.2)
	for p in _state["producers"]:
		var team := _team_of_seat(int(p["seat"]))
		var at := _world_point(_mp(p["at"])) + Vector3(0, paint_h + 0.15, 0)
		var w := CANVAS_TILES * _px_per_tile(at) * 0.9
		var b: Dictionary = catalog.buildings[p["building"]]
		if int(b["launch_ticks"]) > 0:
			var frac := 1.0 if p["waiting"] else (tick - float(p["cycle_start"])) / float(b["launch_ticks"])
			_bar(at, w, frac, Color.DIM_GRAY if p.get("paused", false) and team == my_team else Color.GOLD)
		var up: Dictionary = p["upgrade"]
		if not up.is_empty():
			var span := maxf(float(up["finish_tick"]) - float(up["start_tick"]), 1.0)
			_bar(at, w, (tick - float(up["start_tick"])) / span, Color.LIGHT_SKY_BLUE, 1)
		if int(p.get("hp", 0)) < int(p.get("max_hp", 0)):
			_bar(at, w, float(p["hp"]) / float(p["max_hp"]), health_color(team), 2)
		var s = _screen(at)
		if s != null:
			for i in int(p["tier"]):
				_overlay.draw_circle(s + Vector2(-w * 0.5 + 4 + i * 8, -6), 3.0, Color.GOLD)
			if p.get("paused", false) and team == my_team:
				_write(s + Vector2(-w * 0.5, -12), Words.t("Spawns off"), 13, Color(1, 0.6, 0.5))
			elif p["waiting"] and team == my_team:
				_write(s + Vector2(-w * 0.5, -12), Words.t("Troop cap full"), 11, Color.WHITE)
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
							_write(sq + Vector2(-4, 5), str(qi + 1), 16, Color.WHITE)
			if int(wk.get("hp", 0)) < int(wk.get("max_hp", 0)):
				var atw := _world_point(_worker_map_point(s2, wk)) + Vector3(0, presentation.sprite_height("worker", 1.4) + 0.1, 0)
				_bar(atw, _px_per_tile(atw) * 0.9, float(wk["hp"]) / float(wk["max_hp"]), health_color(int(s2["team"])), -1)
			if job.get("kind", "") == "construct":
				var at2 := _world_point(_mp(job["to"])) + Vector3(0, paint_h + 0.15, 0)
				var arrive := float(job["arrive_tick"])
				var fr := 0.0 if tick < arrive else (tick - arrive) / maxf(float(job["finish_tick"]) - arrive, 1.0)
				_bar(at2, CANVAS_TILES * _px_per_tile(at2) * 0.9, fr, Color.LIGHT_SKY_BLUE)
			if int(s2["seat"]) == my_seat and (wk["id"] == selected_worker or selected_workers.has(wk["id"])):
				var at4 := _world_point(_worker_map_point(s2, wk))
				var c4 = _screen(at4)
				if c4 != null:
					var r := _px_per_tile(at4) * 0.55
					_overlay.draw_arc(c4, r, 0, TAU, 24, Color.WHITE, 2.0)
	# Troops' bars and marks are drawn with them (troops.gd).
	var su: Dictionary = _unit_by_id(selected_unit)
	if not su.is_empty():
		var atu := _unit_world(su)
		var cu = _screen(atu)
		if cu != null:
			_overlay.draw_arc(cu, _px_per_tile(atu) * (0.7 if su.has("hero") else 0.5), 0, TAU, 24, presentation.good_color() if int(su["team"]) == my_team else presentation.bad_color(), 2.0)
	var sh_h: float = presentation.sprite_height("stronghold", 4.2)
	for sh in _state["strongholds"]:
		var at6 := _world_point(route.point(_tiles(int(sh["pos"])), 0.0)) + Vector3(0, sh_h + 0.2, 0)
		var w6 := _px_per_tile(at6) * 4.0
		var source: bool = _state.has("waves") and int(sh["team"]) == 1   # where the waves come from
		if not source:
			_bar(at6, w6, float(sh["hp"]) / float(sh["max_hp"]), health_color(int(sh["team"])))
		var s6 = _screen(at6)
		if s6 != null:
			_write(s6 + Vector2(-w6 * 0.5, -4), str(presentation.data["waves"]["source"]) if source else str(presentation.structure("stronghold").get("name", "")), 12, Color.WHITE)
	if query != null and query.waves != null and query.waves.flanks:
		for side in [-1, 1]:
			var s8 = _screen(_flank_point(side) + Vector3(0, _flank_height() + 0.2, 0))
			if s8 != null:
				var name8 := str(presentation.data["waves"]["source"])
				_write(s8 - Vector2(_font.get_string_size(name8, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x * 0.5, 4), name8, 12, Color.WHITE)
	for f in _flashes:
		var a = _screen(f["from"])
		var b2 = _screen(f["to"])
		if a != null and b2 != null:
			_overlay.draw_line(a, b2, Color(f["color"], 0.4) if calm() else f["color"], float(f.get("width", 2.0)))
	for sh in _shots:
		var k := float(sh["t"]) / float(sh["dur"])
		var p = _screen(_shot_point(sh, k))
		var back = _screen(_shot_point(sh, maxf(k - 0.12, 0.0)))
		if p == null or back == null:
			continue
		if sh.has("look"):
			Projectiles.draw(_overlay, sh["look"], p, p - back if k > 0.0 else Vector2.RIGHT, _px_per_tile(_shot_point(sh, k)) * float(sh["size"]), sh["t"])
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
			"heavy_bolt":
				_overlay.draw_line(back, p, Color(0.1, 0.07, 0.05), 9.0)
				_overlay.draw_circle(p, 7.0, Color(0.1, 0.07, 0.05))
				_overlay.draw_line(back, p, sh["color"], 6.0)
				_overlay.draw_circle(p, 5.5, sh["color"])
			_:
				_overlay.draw_line(back, p, sh["color"], 3.0)
	# Over the shots, to stay readable in a fight; nearer heroes on top.
	var heroes: Array = troops.heroes().duplicate()
	heroes.sort_custom(func(a, b): return _unit_world(a).z < _unit_world(b).z)
	for m in monsters():
		_draw_monster_tag(m)
	for u in heroes:
		_draw_hero_tag(u)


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


## Placement ghost: green where the painting or tower fits, red where it does
## not. A tower also shows how far it will shoot.
func _draw_ghost() -> void:
	if placing_building == "" or _hover_map == Vector2.INF or query == null:
		return
	var spot := _hover_map
	var me: Dictionary = query.seat(my_seat)
	var at := _to_units(spot)
	var why := ""
	if placing_building == TOWER:
		var under := _tower_spot(get_viewport().get_mouse_position())
		if under.has("pad"):
			spot = under["map"]
			why = query.tower_block_reason(me, under["pad"])
		else:
			why = query.field_tower_block_reason(me, int(at[0]), int(at[1]))
		var first: String = catalog.defenses["ridge"]["first"]
		_reach_ring(spot, _tiles(int(catalog.defenses["ridge"]["tiers"][first]["reach_units"])))
		var tex: Texture2D = sprites.tower_texture(first, presentation.team_color(my_team))
		var foot = _screen(_world_point(spot))
		if foot != null:
			var h: float = _tower_picture(first) * _px_per_tile(_world_point(spot))
			var w := h * tex.get_width() / tex.get_height()
			_overlay.draw_texture_rect(tex, Rect2(foot.x - w * 0.5, foot.y - h, w, h), false, Color(1, 1, 1, 0.6))
		if under.has("pad"):
			at = []
	else:
		why = query.placement_block_reason(int(at[0]), int(at[1]), my_team)
	var ok: bool = why == "" and (at.is_empty() or not query.near_listed(me, int(at[0]), int(at[1])))
	var r := float(catalog.economy["painting_radius_units"]) / float(catalog.units_per_tile)
	var c: Color = presentation.good_color() if ok else presentation.bad_color()
	_ground_circle(spot, r, c, 3.0)
	if ok:
		_ground_circle(spot, r * 0.6, Color(c, 0.6), 2.0)
		return
	# A cross as well, for whoever can't tell the colors apart.
	for way in [Vector2(1, 1), Vector2(1, -1)]:
		var a = _screen(_world_point(spot - way * r * 0.7))
		var b = _screen(_world_point(spot + way * r * 0.7))
		if a != null and b != null:
			_overlay.draw_line(a, b, c, 3.0)


## The circle a tower at a map point shoots across.
func _reach_ring(c: Vector2, reach: float) -> void:
	var pts := PackedVector2Array()
	for k in 49:
		var a := TAU * k / 48.0
		var p := c + Vector2(cos(a), sin(a)) * reach
		var sp = _screen(Vector3(p.x, 0.05, p.y))
		if sp == null:
			return
		pts.append(sp)
	_overlay.draw_polyline(pts, Color(1, 0.9, 0.3, 0.7), 2.0)


## Corner brackets on my ridge pads (GDD 10 placement preview): white when
## open, grey when taken, plus the range ring of the selected pad.
func _draw_pads() -> void:
	if terrain == null:
		return
	var taken := {}
	for st in _state.get("structures", []):
		if st["kind"] == "ridge" and int(st["team"]) == my_team:
			taken[int(st["pad"])] = true   # -1 off the pads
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
	if selected_pad >= 0:
		var on: Dictionary = query.ridge_tower_on(my_team, selected_pad) if query != null else {}
		_reach_ring(pad_map_point(my_team, selected_pad), _tower_reach(on if not on.is_empty() else {"kind": "ridge", "tower": catalog.defenses["ridge"]["first"]}))
	for st in _state.get("structures", []):
		if int(st["id"]) == selected_tower:
			_reach_ring(_structure_map(st), _tower_reach(st))
			_brackets(_structure_map(st), 0.02, 0.6, Color(1, 0.9, 0.3), 3.0)


func _tower_reach(st: Dictionary) -> float:
	var rules: Dictionary = catalog.defenses["ridge"]["tiers"][st["tower"]] if st["kind"] == "ridge" else catalog.defenses["fixed_conv"][st["kind"]]
	return _tiles(int(rules["reach_units"]))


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
