## Pictures of what the player's own creatures shoot: the ready-made ones,
## painted from data/presentation/projectiles.json, and the player's own.
## Looks only: rules never see a projectile. All of them fly to the right.
extends RefCounted

const Drawing := preload("res://src/art/drawing.gd")
const Shapes := preload("res://src/art/shapes.gd")

## Longest side of a finished picture, in pixels.
const OUT := 64
const INK := Color("2b2320")
const EDGE := 9.0
## A player's own projectile is as long in battle as it is on its paper,
## where the whole width is this many tiles, but never tiny or huge.
const PAPER_TILES := 1.2
const MIN_TILES := 0.25
const MAX_TILES := 1.0


## A ready-made projectile from its layers.
static func paint(layers: Array) -> Image:
	var d := Drawing.new()
	for edges in [true, false]:
		for l in layers:
			var r := float(l["r"])
			var c := INK if edges else Color(str(l["color"]))
			if edges and l.get("flat", false):
				continue
			if l.has("line"):
				var p: Array = l["line"]
				d.stroke(Vector2(p[0], p[1]), Vector2(p[2], p[3]), r + (EDGE if edges else 0.0), c, Drawing.BODY)
			else:
				d.shape(_outline(l, r), EDGE * 2.0 if edges else 0.0, c, Drawing.BODY)
	return cut(d.art)


static func _outline(l: Dictionary, r: float) -> PackedVector2Array:
	var at := Vector2(l["at"][0], l["at"][1])
	var out := PackedVector2Array()
	for p in Shapes.outline(str(l["shape"]), Vector2.ZERO, r):
		out.append(at + (p * Vector2(float(l.get("wide", 1.0)), 1.0)).rotated(deg_to_rad(float(l.get("turn", 0.0)))))
	return out


## The painted part of a paper, small enough for the battlefield. Null when
## the paper is empty.
static func cut(art: Image) -> Image:
	var used := art.get_used_rect()
	if not used.has_area():
		return null
	var pic := art.get_region(used)
	pic.fix_alpha_edges()
	var most := maxi(used.size.x, used.size.y)
	if most > OUT:
		pic.resize(maxi(1, used.size.x * OUT / most), maxi(1, used.size.y * OUT / most), Image.INTERPOLATE_TRILINEAR)
	return pic


## Longest side in battle of a projectile drawn by a player, in tiles.
static func drawn_size(art: Image) -> float:
	var used := art.get_used_rect().size
	return clampf(float(maxi(used.x, used.y)) / Drawing.SIZE * PAPER_TILES, MIN_TILES, MAX_TILES)


## Draw a projectile `long` pixels long, flying along `way`, `t` seconds
## after it was shot. `look` is what sprites.shot() returns.
static func draw(on: CanvasItem, look: Dictionary, at: Vector2, way: Vector2, long: float, t: float) -> void:
	var tex: Texture2D = look["tex"]
	var size := tex.get_size() * long / maxf(tex.get_width(), tex.get_height())
	var left := way.x < 0.0
	var angle := way.angle()
	if look["spin"]:
		angle = t * (-SPIN if left else SPIN)
	# Flying left turns the picture around, not upside down.
	on.draw_set_transform(at, angle, Vector2(1, -1 if left else 1))
	on.draw_texture_rect(tex, Rect2(-size / 2.0, size), false)
	on.draw_set_transform(Vector2.ZERO)


const SPIN := 14.0   # radians per second
