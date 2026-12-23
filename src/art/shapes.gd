## The ready-made shapes of the art studio's shape tool, as outlines.
extends RefCounted

## Id and name, in menu order.
const LIST := [
	["circle", "Circle"], ["square", "Square"], ["triangle", "Triangle"], ["diamond", "Diamond"],
	["star", "Star"], ["heart", "Heart"], ["hexagon", "Hexagon"], ["drop", "Drop"],
	["half", "Half circle"], ["moon", "Moon"], ["bolt", "Lightning"], ["arrow", "Arrow"],
]
const ROUND := 40   # corners of a full circle


## The corners of a shape around `at`. It reaches `radius` from its middle
## along its longer side, before it is turned by `turn` radians.
static func outline(id: String, at: Vector2, radius: float, turn := 0.0) -> PackedVector2Array:
	var pts := _corners(id)
	var box := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		box = box.expand(p)
	var k := radius * 2.0 / maxf(box.size.x, box.size.y)
	var out := PackedVector2Array()
	for p in pts:
		out.append(at + ((p - box.get_center()) * k).rotated(turn))
	return out


## The same outline on the other side of a paper `width` wide.
static func mirrored(pts: PackedVector2Array, width: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(Vector2(width - p.x, p.y))
	return out


static func _corners(id: String) -> PackedVector2Array:
	match id:
		"square":
			return PackedVector2Array([Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)])
		"triangle":
			return _ring(3)
		"diamond":
			return PackedVector2Array([Vector2(0, -1), Vector2(0.7, 0), Vector2(0, 1), Vector2(-0.7, 0)])
		"hexagon":
			return _ring(6)
		"star":
			var star := _ring(10)
			for i in range(1, 10, 2):
				star[i] *= 0.45
			return star
		"heart":
			var heart := PackedVector2Array()
			for i in ROUND:
				var t := TAU * i / ROUND
				heart.append(Vector2(16.0 * pow(sin(t), 3),
					-13.0 * cos(t) + 5.0 * cos(2 * t) + 2.0 * cos(3 * t) + cos(4 * t)))
			return heart
		"drop":
			var drop := _arc(Vector2.ZERO, 1.0, deg_to_rad(-30), deg_to_rad(210))
			drop.append(Vector2(0, -2))
			return drop
		"half":
			return _arc(Vector2.ZERO, 1.0, -PI, 0.0)
		"moon":
			var tip := sqrt(0.75)
			var moon := _arc(Vector2.ZERO, 1.0, deg_to_rad(60), deg_to_rad(300))
			var inner := _arc(Vector2(0.5, 0), tip, deg_to_rad(270), deg_to_rad(90))
			# Both arcs end on the two tips.
			moon.append_array(inner.slice(1, -1))
			return moon
		"bolt":
			return PackedVector2Array([Vector2(0.2, -1), Vector2(-0.6, 0.15), Vector2(-0.05, 0.15),
				Vector2(-0.25, 1), Vector2(0.6, -0.25), Vector2(0.05, -0.25), Vector2(0.5, -1)])
		"arrow":
			return PackedVector2Array([Vector2(-1, -0.3), Vector2(0.1, -0.3), Vector2(0.1, -0.8), Vector2(1, 0),
				Vector2(0.1, 0.8), Vector2(0.1, 0.3), Vector2(-1, 0.3)])
	return _ring(ROUND)


## Evenly spread corners, the first one at the top.
static func _ring(n: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		out.append(Vector2.UP.rotated(TAU * i / n))
	return out


static func _arc(middle: Vector2, radius: float, from: float, to: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := ROUND / 2
	for i in n + 1:
		out.append(middle + Vector2.from_angle(lerpf(from, to, float(i) / n)) * radius)
	return out
