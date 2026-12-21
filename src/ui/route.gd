## Maps the simulation's road coordinates onto the battlefield picture.
##
## The simulation only knows `pos` (distance along the route from team 0's
## gate) and `lat` (offset to the right of the route direction, A to B).
## This helper turns those into map tiles (x right, y down, as in the GDD
## route tables) for the 3D view, and back again for mouse picking. It is
## presentation only and never feeds anything into the simulation.
extends RefCounted

var points: Array = []      # Vector2 tiles (the rounded road the simulation uses)
var normals: Array = []     # Vector2 lateral unit vector at each point
var seg_start: Array = []   # distance (tiles) where each segment starts
var seg_len: Array = []     # tiles
var length: float = 0.0
var half_lane: float = 4.0
var ridge_side: int = -1


func setup(map: Dictionary, units_per_tile: int) -> void:
	var upt := float(units_per_tile)
	points = []
	normals = []
	for p in map["road_units"]:
		points.append(Vector2(float(p[0]), float(p[1])) / upt)
	for n in map["normals"]:
		normals.append(Vector2(float(n[0]), float(n[1])).normalized())
	seg_start = []
	seg_len = []
	length = 0.0
	for l in map["segment_units"]:
		seg_start.append(length)
		seg_len.append(float(l) / upt)
		length += float(l) / upt
	half_lane = float(map["lane_half_width_units"]) / upt
	ridge_side = int(map.get("ridge_side", -1))


func segment_count() -> int:
	return seg_len.size()


func seg_dir(i: int) -> Vector2:
	return (points[i + 1] - points[i]).normalized()


## Right-hand normal of a direction on a y-down map.
static func right_of(dir: Vector2) -> Vector2:
	return Vector2(-dir.y, dir.x)


func _segment_at(pos: float) -> int:
	var lo := 0
	var hi := seg_len.size() - 1
	while lo < hi:
		var mid := (lo + hi + 1) / 2
		if pos >= seg_start[mid]:
			lo = mid
		else:
			hi = mid - 1
	return lo


## Lateral direction at a road position: blends between the two ends of a
## segment, as the simulation does, so the lane bends smoothly.
func _normal_at(i: int, along: float) -> Vector2:
	var f := clampf(along / maxf(seg_len[i], 0.0001), 0.0, 1.0)
	return normals[i].lerp(normals[i + 1], f)


## Map point (tiles) for a road coordinate. Before the start and past the
## end the first and last segments are extended (the courts and yards).
func point(pos: float, lat: float) -> Vector2:
	var i := _segment_at(pos)
	var along: float = pos - seg_start[i]
	return points[i] + (points[i + 1] - points[i]) * (along / seg_len[i]) + _normal_at(i, along) * lat


## Direction a team's troops march in at a road coordinate.
func march_dir(team: int, pos: float) -> Vector2:
	var d := seg_dir(_segment_at(pos))
	return d if team == 0 else -d


## Road coordinate (pos, lat) of the nearest point on the route, with the
## end segments extended without limit (refined round bends).
func local_of(p: Vector2) -> Vector2:
	var best := Vector2.ZERO
	var best_d2 := INF
	var n := seg_len.size()
	for i in n:
		var d := seg_dir(i)
		var t: float = (p - points[i]).dot(d)
		var lo := -INF if i == 0 else 0.0
		var hi := INF if i == n - 1 else float(seg_len[i])
		var tc := clampf(t, lo, hi)
		var foot: Vector2 = points[i] + d * tc
		var d2: float = p.distance_squared_to(foot)
		if d2 < best_d2 - 0.0001:
			best_d2 = d2
			best = Vector2(seg_start[i] + tc, (p - foot).dot(right_of(d)) if t == tc else signf((p - foot).dot(right_of(d))) * sqrt(d2))
	for _k in 2:
		var i2 := _segment_at(best.x)
		var e: Vector2 = p - point(best.x, best.y)
		if e.length_squared() < 0.0001:
			break
		best += Vector2(e.dot(seg_dir(i2)), e.dot(_normal_at(i2, best.x - seg_start[i2])))
	return best


## Distance outward from team `team`'s gate for a route position.
func d_of(team: int, pos: float) -> float:
	return pos if team == 0 else length - pos


func pos_of(team: int, d: float) -> float:
	return d if team == 0 else length - d


func bounds(margin: float) -> Rect2:
	var r := Rect2(points[0], Vector2.ZERO)
	for p in points:
		r = r.expand(p)
	return r.grow(margin)
