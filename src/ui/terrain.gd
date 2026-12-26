## Tile terrain for the 2.5D battlefield (GDD 10): flat grass, the chalk
## road and courts, both construction yards, and each team's raised ridge
## with sheer cliff edges, two ramps and five tower pads, and the cliff wall
## that closes off each team's grounds, open only where the lane runs, and
## the painted halfway line between the two halves teams may build on.
##
## Everything is derived from the map and terrain rules in the catalog, so a
## new map JSON gets its ground for free. Presentation only: the simulation
## keeps its own integer elevation rules.
extends RefCounted

const Route := preload("res://src/ui/route.gd")

## World units per elevation level (one tile = 1.0).
const LEVEL_H := 0.9
## Terrain cells per tile edge.
const RES := 2
## Yard layout in tiles (from economy.json): first column's distance
## behind the gate, and the cell spacing.
var YARD_FRONT := 10.5
var CELL := 2.5

enum { GRASS, ROAD, COURT, YARD, RIDGE, WALK, PAD, RAMP, WALL, LINE_0, LINE_1 }

## Names of the ground colors, in the order of the kinds above.
const COLOR_KEYS := ["grass", "road", "court", "yard", "ridge", "walk", "pad", "ramp", "wall", "line_0", "line_1"]

## Half width of the halfway line in terrain cells (each half paints its
## own side of the line in its team's color).
const LINE_CELLS := 2

## Height of the cliff wall around each team's grounds (Mike).
const WALL_H := LEVEL_H * 1.6

var route: RefCounted
var t: Dictionary = {}      # ridge geometry in tiles
var cols := 6
var rows := 5
var court: Dictionary = {}
var wall_gap := 0.0          # half width of each base wall's opening, tiles
## Per team, each seat's yard offset: x = extra depth behind the first
## yard, y = sideways offset (see yard_offset()).
var yards: Array = [[Vector2.ZERO], [Vector2.ZERO]]
var leg := 0.0        # H: tiles from the road out to the yards at the leg tips
var leg_half := 0.0
var rect: Rect2
var _kind := PackedByteArray()
var _w := 0
var _h := 0


func setup(catalog: RefCounted, map: Dictionary, team_sizes: Array = [1, 1]) -> void:
	route = Route.new()
	route.setup(map, catalog.units_per_tile)
	var upt := float(catalog.units_per_tile)
	t = {}
	var ground: Dictionary = map["terrain"]
	for k in ground.keys():
		if k == "pad_d_units":
			t["pads"] = ground[k].map(func(v): return float(v) / upt)
		else:
			t[str(k).trim_suffix("_units")] = float(ground[k]) / upt
	YARD_FRONT = float(map["yard_front_units"]) / upt
	CELL = float(catalog.economy["yard_cell_units"]) / upt
	cols = int(catalog.economy["yard_columns"])
	rows = int(catalog.economy["yard_rows"])
	court = map.get("court", {})
	leg = float(map.get("leg_units", 0)) / upt
	leg_half = float(map.get("leg_half_width_units", 0)) / upt
	wall_gap = route.half_lane + (float(map["verge_units"]) + float(ground["wall_gap_extra_units"])) / upt
	yards = []
	for team in 2:
		var list: Array = []
		for k in maxi(int(team_sizes[team]), 1):
			list.append(yard_offset(maxi(int(team_sizes[team]), 1), k))
		yards.append(list)
	rect = route.bounds(yard_back() + 8.0)
	for team in 2:
		for o in yards[team]:
			for edge in [-1.0, 1.0]:
				rect = rect.expand(route.point(route.pos_of(team, 0.0), o.y + edge * (rows * CELL * 0.5 + 8.0)))
	rect.position = rect.position.floor()
	rect.size = rect.size.ceil()
	_w = int(rect.size.x) * RES
	_h = int(rect.size.y) * RES
	_kind.resize(_w * _h)
	# Finding the nearest road point is the slow part, so do it once per
	# cell; walls and the halfway line then compare neighbouring cells.
	var local := PackedVector2Array()
	local.resize(_w * _h)
	var half := PackedByteArray()
	half.resize(_w * _h)
	var grounds := PackedInt32Array()
	grounds.resize(_w * _h)
	for j in _h:
		for i in _w:
			var p := _cell_center(i, j)
			var near: Vector2 = route.nearest(p)
			var l: Vector2 = route.refine(p, near)
			half[j * _w + i] = route.half_of(p, near)
			local[j * _w + i] = l
			grounds[j * _w + i] = _grounds_at(l.x)
	var reach := roundi(t["wall_half_thickness"] * RES)
	for j in _h:
		for i in _w:
			var at := j * _w + i
			_kind[at] = WALL if _on_wall(local[at], grounds, i, j, reach) else _classify(local[at])
	_paint_halfway_line(half)


## Marks the open ground on both sides of the border between the halves
## (the simulation's half_of()): a team may build only on its own (Mike).
func _paint_halfway_line(half: PackedByteArray) -> void:
	for j in _h:
		for i in _w:
			var at := j * _w + i
			if (_kind[at] == GRASS or _kind[at] == ROAD) and _near_other_half(half, i, j):
				_kind[at] = LINE_0 if half[at] == 0 else LINE_1


func _near_other_half(half: PackedByteArray, i: int, j: int) -> bool:
	var at := j * _w + i
	var own := half[at]
	for n in range(1, LINE_CELLS + 1):
		if (i >= n and half[at - n] != own) or (i + n < _w and half[at + n] != own):
			return true
		if (j >= n and half[at - n * _w] != own) or (j + n < _h and half[at + n * _w] != own):
			return true
	return false


## Where the k-th seat's yard of a team with `count` seats sits: one yard
## is centered behind the Masterpiece, two sit side by side, three or four
## form two rows of two (GDD 3: every player owns a yard).
func yard_offset(count: int, k: int) -> Vector2:
	var side := rows * CELL + CELL
	var depth := cols * CELL + CELL
	if leg > 0.0:
		# H: the top and bottom leg tips, as the simulation places them.
		var out := leg + (side if k >= 2 else 0.0)
		return Vector2(0.0, out if k % 2 == 1 else -out)
	if count <= 1:
		return Vector2.ZERO
	var lat := side * (0.5 if k % 2 == 1 else -0.5)
	return Vector2(depth if k >= 2 else 0.0, lat)


func _one_yard_back() -> float:
	return YARD_FRONT + CELL * (cols - 1) + CELL * 0.5 + 1.0


func yard_back() -> float:
	var extra := 0.0
	for list in yards:
		for o in list:
			extra = maxf(extra, o.x)
	return _one_yard_back() + extra


func _cell_center(i: int, j: int) -> Vector2:
	return rect.position + (Vector2(i, j) + Vector2(0.5, 0.5)) / RES


## Road coordinates of a map point seen from one team's end:
## x = d outward from that team's gate, y = offset beyond the lane edge on
## the ridge side (negative inside the lane), one per lane.
func ridge_local(team: int, l: Vector2, lane: int) -> Vector2:
	return Vector2(route.d_of(team, l.x), float(route.ridge_side) * (l.y - route.lane_center(lane, l.x)) - route.lane_half(lane, l.x))


## Which team's walled grounds a road position lies in, or -1.
func _grounds_at(pos: float) -> int:
	for team in [0, 1]:
		if route.d_of(team, pos) < t["wall_d"]:
			return team
	return -1


## True when a cell `reach` cells away lies in different grounds, outside
## the wall's opening.
func _on_wall(l: Vector2, grounds: PackedInt32Array, i: int, j: int, reach: int) -> bool:
	if absf(l.y) <= wall_gap and l.x > -yard_back() and l.x < route.length + yard_back():
		return false
	var at := j * _w + i
	var g := grounds[at]
	return ((i >= reach and grounds[at - reach] != g) or (i + reach < _w and grounds[at + reach] != g)
		or (j >= reach and grounds[at - reach * _w] != g) or (j + reach < _h and grounds[at + reach * _w] != g))


## Kind of ground at a road coordinate, walls and the halfway line aside.
func _classify(l: Vector2) -> int:
	for team in [0, 1]:
		var d: float = route.d_of(team, l.x)
		for o in yards[team]:
			if d < -(YARD_FRONT + o.x - CELL * 0.5 - 0.5) and d > -(_one_yard_back() + o.x) and absf(l.y - o.y) <= rows * CELL * 0.5 + 0.5:
				return YARD
		if d < 0.0 or d > t["entry_d"] + t["ramp_half_width"] + BANK_EXTRA:
			continue
		for lane in route.lane_count():
			var rl := ridge_local(team, l, lane)
			var ridge := _ridge_kind(rl.x, rl.y)
			if ridge >= 0:
				return ridge
	if leg > 0.0:
		# H: the legs run out from each Masterpiece to the yards at the tips.
		for team in [0, 1]:
			var far := 0.0
			for o in yards[team]:
				far = maxf(far, absf(o.y))
			if absf(route.d_of(team, l.x)) <= leg_half and absf(l.y) <= far:
				return ROAD
	if l.x > -yard_back() and l.x < route.length + yard_back() and route.in_lane(l):
		for team in [0, 1]:
			var d2: float = route.d_of(team, l.x)
			if d2 >= -float(court.get("behind_tiles", 4)) and d2 <= float(court.get("ahead_tiles", 6)) and absf(l.y) <= float(court.get("half_width_tiles", 3)):
				return COURT
		return ROAD
	return GRASS


func _on_ramp(d: float) -> bool:
	return absf(d - t["entry_d"]) <= t["ramp_half_width"] or absf(d - t["exit_d"]) <= t["ramp_half_width"]


## Cosmetic: the raised bank runs this far past the ramps and behind the
## pads, so the ridge reads as a hillside instead of a table. Units never
## walk there; the simulation has its own walkable area.
const BANK_EXTRA := 5.0


func _ridge_kind(d: float, o: float) -> int:
	var lo: float = t["exit_d"] - t["ramp_half_width"] - BANK_EXTRA
	var hi: float = t["entry_d"] + t["ramp_half_width"] + BANK_EXTRA
	if d < lo or d > hi or o < 0.0 or o > t["back_offset"] + BANK_EXTRA:
		return -1
	if o < t["top_offset"]:
		return RAMP if _on_ramp(d) else -1
	for pd in t["pads"]:
		if absf(d - pd) <= 0.5 and absf(o - t["pad_offset"]) <= 0.5:
			return PAD
	if absf(o - t["walk_offset"]) <= 0.5:
		return WALK
	return RIDGE


## Ground height (world units) under a map point, continuous on ramps.
func height_at(p: Vector2) -> float:
	return WALL_H if kind_at(p) == WALL else _open_height(route.local_of(p))


## height_at() for something whose road coordinate `l` (tiles) is known, as
## every troop's is: finding it from the map point is slow on maps with
## bends, too slow for a whole army at every update.
func height_on_road(p: Vector2, l: Vector2) -> float:
	return WALL_H if kind_at(p) == WALL else _open_height(l)


## Height of ground that is no wall, at a road coordinate.
func _open_height(l: Vector2) -> float:
	for team in [0, 1]:
		var d: float = route.d_of(team, l.x)
		if d < 0.0 or d > t["entry_d"] + t["ramp_half_width"] + BANK_EXTRA:
			continue
		for lane in route.lane_count():
			var rl := ridge_local(team, l, lane)
			var k := _ridge_kind(rl.x, rl.y)
			if k == RAMP:
				return LEVEL_H * clampf(rl.y / t["top_offset"], 0.0, 1.0)
			if k >= 0:
				return LEVEL_H
	return 0.0


func kind_at(p: Vector2) -> int:
	var c := ((p - rect.position) * RES).floor()
	if c.x < 0 or c.y < 0 or c.x >= _w or c.y >= _h:
		return GRASS
	return _kind[int(c.y) * _w + int(c.x)]


## The kind of every cell as a one-channel picture, for the ground shader.
func kind_image() -> Image:
	return Image.create_from_data(_w, _h, false, Image.FORMAT_R8, _kind)


## Cheap integer hash for deterministic cosmetic variation.
static func _hash(i: int, j: int) -> int:
	var h := (i * 73856093) ^ (j * 19349663)
	h = (h ^ (h >> 13)) * 1274126177
	return absi(h ^ (h >> 16))


func _corner_height(kind: int, p: Vector2) -> float:
	if kind == RAMP:
		return height_at(p)
	if kind == WALL:
		return WALL_H
	return LEVEL_H if kind == RIDGE or kind == WALK or kind == PAD else 0.0


## Builds the terrain mesh: one top quad per cell (sloped on ramps) and a
## vertical wall wherever two neighbouring cells meet at different heights.
func build_mesh(colors: Dictionary) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols_out := PackedColorArray()
	var s := 1.0 / RES
	var heights: Array = []   # per cell: [h00, h10, h01, h11]
	heights.resize(_w * _h)
	for j in _h:
		for i in _w:
			var k := _kind[j * _w + i]
			var o := rect.position + Vector2(i, j) * s
			heights[j * _w + i] = [_corner_height(k, o), _corner_height(k, o + Vector2(s, 0)), _corner_height(k, o + Vector2(0, s)), _corner_height(k, o + Vector2(s, s))]
	for j in _h:
		for i in _w:
			var k := _kind[j * _w + i]
			var hs: Array = heights[j * _w + i]
			var o := rect.position + Vector2(i, j) * s
			var c := _cell_color(k, i, j, colors)
			var a := Vector3(o.x, hs[0], o.y)
			var b := Vector3(o.x + s, hs[1], o.y)
			var cc := Vector3(o.x, hs[2], o.y + s)
			var d := Vector3(o.x + s, hs[3], o.y + s)
			_quad(verts, norms, cols_out, a, b, d, cc, c)
			# Walls toward the +x and +y neighbours.
			if i + 1 < _w:
				var hn: Array = heights[j * _w + i + 1]
				_wall(verts, norms, cols_out, Vector3(o.x + s, 0, o.y), Vector3(o.x + s, 0, o.y + s), hs[1], hs[3], hn[0], hn[2], Vector3(1, 0, 0), colors, i, j)
			if j + 1 < _h:
				var hn2: Array = heights[(j + 1) * _w + i]
				_wall(verts, norms, cols_out, Vector3(o.x, 0, o.y + s), Vector3(o.x + s, 0, o.y + s), hs[2], hs[3], hn2[0], hn2[1], Vector3(0, 0, 1), colors, i, j)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols_out
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _cell_color(k: int, i: int, j: int, colors: Dictionary) -> Color:
	var key: String = COLOR_KEYS[k]
	var c: Color = colors.get(key, Color.MAGENTA)
	var tile_h := _hash(int(floor(float(i) / RES)), int(floor(float(j) / RES)))
	var h := _hash(i, j)
	# A little per-tile noise so the ground reads as tiles.
	var shade := 1.0 + float(tile_h % 7 - 3) * 0.015 + float(h % 3 - 1) * 0.006
	if k == RAMP and (i + j) % 2 == 0:
		shade -= 0.12   # tread marks
	if k == WALL:
		shade += float(h % 5 - 2) * 0.05   # rough rock
	if k == PAD:
		shade += 0.08 if (h % 3 == 0) else 0.0
	return Color(c.r * shade, c.g * shade, c.b * shade)


func _quad(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, a: Vector3, b: Vector3, d: Vector3, cc: Vector3, col: Color) -> void:
	# Two triangles a-b-d and a-d-cc, wound clockwise seen from above
	# (Godot's front faces).
	var nrm := (d - a).cross(b - a).normalized()
	if nrm.y < 0:
		nrm = -nrm
	for p in [a, b, d, a, d, cc]:
		v.append(p)
		n.append(nrm)
		c.append(col)


func _wall(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, e0: Vector3, e1: Vector3, h0: float, h1: float, g0: float, g1: float, axis: Vector3, colors: Dictionary, i: int, j: int) -> void:
	if absf(h0 - g0) < 0.001 and absf(h1 - g1) < 0.001:
		return
	# The wall faces the lower side.
	var facing := axis if (h0 + h1) > (g0 + g1) else -axis
	var top0 := maxf(h0, g0)
	var bot0 := minf(h0, g0)
	var top1 := maxf(h1, g1)
	var bot1 := minf(h1, g1)
	var rock: Color = colors.get("cliff", Color(0.42, 0.35, 0.28))
	var shade := 1.0 + float(_hash(i, j) % 5 - 2) * 0.04
	var col := Color(rock.r * shade, rock.g * shade, rock.b * shade)
	var p0 := Vector3(e0.x, bot0, e0.z)
	var p1 := Vector3(e1.x, bot1, e1.z)
	var p2 := Vector3(e1.x, top1, e1.z)
	var p3 := Vector3(e0.x, top0, e0.z)
	var tris := [p0, p3, p2, p0, p2, p1]
	# Make the winding face the lower side.
	if (p3 - p0).cross(p1 - p0).dot(facing) < 0:
		tris = [p0, p2, p3, p0, p1, p2]
	for p in tris:
		v.append(p)
		n.append(facing)
		c.append(col)
