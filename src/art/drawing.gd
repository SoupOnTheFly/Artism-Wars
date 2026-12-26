## One player drawing from the art studio: a picture and, for every pixel,
## which part of the creature it is (body, hands or legs). puppet.gd turns
## the parts into walking and attacking frames.
##
## Drawings also arrive from other players, so `from_bytes` trusts nothing:
## a drawing is a fixed number of raw bytes, never an image file.
extends RefCounted

const Parts := preload("res://src/art/parts.gd")

const SIZE := 256
const VERSION := 1
## Largest compressed drawing accepted from another player.
const MAX_BYTES := 96 * 1024
const NAME_MAX := 24

## Part numbers stored in the tag map. Untagged pixels are body.
const BODY := 0
const HANDS := 1
const LEGS := 2
const PART_NAMES := ["Body", "Hands", "Legs"]

## How a creature walks and attacks (puppet.gd moves it). The first of each
## is what drawings without a choice do. Saved and sent by position: only
## ever add at the end.
const WALKS := ["step", "shuffle", "waddle", "hop", "glide"]
const ATTACKS := ["swing", "shoot", "lunge", "slam"]

## What a creature that fights from afar shoots: a ready-made projectile
## (data/presentation/projectiles.json) or "drawn", the player's own. Saved
## and sent by position like the moves above.
const SHOTS := ["bolt", "drawn", "arrow", "rock", "fireball", "snowball", "paint", "star", "heart",
	"lightning", "orb", "dagger", "note", "bone",
	"boulder", "cannonball", "bomb", "plasma", "spear", "fire_arrow", "water_balloon", "honey",
	"pollen", "hive", "dirt", "pumpkin", "ghost", "ice", "soup", "meatball",
	"piano", "cog", "anvil"]

const CLEAR := Color(0, 0, 0, 0)

## Colors, RGBA8. Every pixel is fully solid or fully empty: that keeps
## fills clean, files small and cut-out edges crisp.
var art: Image
## Part numbers, R8.
var tags: Image
var name := ""
var walk: String = WALKS[0]
var attack: String = ATTACKS[0]
var shot: String = SHOTS[0]
## The player's own projectile, on a paper as big as `art`; null without
## one. Kept when another projectile is picked.
var shot_art: Image = null
## Which of the player's projectiles (drawing_library.gd) `shot_art` is.
var shot_id := ""
## This drawing is itself a projectile, with `shot_spin` as its spin.
var flies := false
## Whether that one tumbles instead of pointing where it flies.
var shot_spin := false


func _init() -> void:
	art = Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	tags = Image.create(SIZE, SIZE, false, Image.FORMAT_R8)


## The color that stores a part number in the tag map. A quarter step up
## lands on the same byte whether the engine rounds or cuts off.
static func tag_color(part: int) -> Color:
	return Color((part + 0.25) / 255.0, 0, 0)


func part_at(p: Vector2i) -> int:
	return tags.get_pixelv(p).r8


static func inside(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < SIZE and p.y < SIZE


func is_empty() -> bool:
	return not art.get_used_rect().has_area()


# --- drawing --------------------------------------------------------------------

## A round brush dragged from `a` to `b`. New paint takes the part `part`.
func stroke(a: Vector2, b: Vector2, radius: float, color: Color, part: int) -> void:
	var c := Color(color, 1.0)
	var t := tag_color(part)
	_sweep(a, b, radius, func(r: Rect2i):
		art.fill_rect(r, c)
		tags.fill_rect(r, t))


## A closed outline: filled, or with `line` above 0 only its edge, that thick.
func shape(pts: PackedVector2Array, line: float, color: Color, part: int) -> void:
	if line > 0.0:
		for i in pts.size():
			stroke(pts[i], pts[(i + 1) % pts.size()], line / 2.0, color, part)
		return
	var c := Color(color, 1.0)
	var t := tag_color(part)
	for y in SIZE:
		# Where the outline crosses the middle of this row; paint between pairs.
		var cuts: Array[float] = []
		for i in pts.size():
			var a := pts[i]
			var b := pts[(i + 1) % pts.size()]
			if (a.y <= y + 0.5) != (b.y <= y + 0.5):
				cuts.append(a.x + (y + 0.5 - a.y) / (b.y - a.y) * (b.x - a.x))
		cuts.sort()
		for i in range(0, cuts.size() - 1, 2):
			var x0 := clampi(roundi(cuts[i]), 0, SIZE)
			var x1 := clampi(roundi(cuts[i + 1]), 0, SIZE)
			if x1 > x0:
				art.fill_rect(Rect2i(x0, y, x1 - x0, 1), c)
				tags.fill_rect(Rect2i(x0, y, x1 - x0, 1), t)


func erase(a: Vector2, b: Vector2, radius: float) -> void:
	_sweep(a, b, radius, func(r: Rect2i):
		art.fill_rect(r, CLEAR)
		tags.fill_rect(r, tag_color(BODY)))


## Change the part under the brush without touching the picture.
func tag_stroke(a: Vector2, b: Vector2, radius: float, part: int) -> void:
	var t := tag_color(part)
	_sweep(a, b, radius, func(r: Rect2i): tags.fill_rect(r, t))


## Calls `paint` with the row spans of discs placed along the line.
func _sweep(a: Vector2, b: Vector2, radius: float, paint: Callable) -> void:
	var r := maxf(radius, 0.5)
	var steps := maxi(1, ceili(a.distance_to(b) / maxf(r * 0.4, 1.0)))
	for i in range(0 if a == b else 1, steps + 1):
		var c := a.lerp(b, float(i) / steps)
		for y in range(maxi(floori(c.y - r), 0), mini(ceili(c.y + r), SIZE)):
			var dy := y + 0.5 - c.y
			var half := r * r - dy * dy
			if half <= 0.0:
				continue
			half = sqrt(half)
			var x0 := clampi(roundi(c.x - half), 0, SIZE)
			var x1 := clampi(roundi(c.x + half), 0, SIZE)
			if x1 > x0:
				paint.call(Rect2i(x0, y, x1 - x0, 1))


## Fill the area of one color around `at`, empty areas included. Paint keeps
## its part when it changes color. A filled-in outline takes the part of that
## outline, so the two move together; other empty paper takes `part`.
func fill(at: Vector2i, color: Color, part: int) -> void:
	if not inside(at):
		return
	var c := Color(color, 1.0)
	var runs := _same_color_runs(at)
	if art.get_pixelv(at).a < 0.5:
		var px := art.get_data().to_int32_array()
		var line := Parts.outline(px, tags.get_data(), _cells(runs))
		var t := tag_color(part if line.is_empty() else line["part"])
		for r in runs:
			tags.fill_rect(r, t)
	for r in runs:
		art.fill_rect(r, c)


## Tag the whole patch of one color around `at`, and with a filled shape the
## line around it. Empty paper has no part.
func tag_fill(at: Vector2i, part: int) -> void:
	if not inside(at) or art.get_pixelv(at).a < 0.5:
		return
	var px := art.get_data().to_int32_array()
	var parts := tags.get_data()
	var from := part_at(at)
	var cells := _cells(_same_color_runs(at))
	var line := Parts.outline(px, parts, cells)
	for i in cells:
		parts[i] = part
	if not line.is_empty() and from != part:
		Parts.claim_outline(px, parts, cells, line, from, part)
	tags.set_data(SIZE, SIZE, false, Image.FORMAT_R8, parts)


static func _cells(runs: Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	for r in runs:
		for x in r.size.x:
			out.append(r.position.y * SIZE + r.position.x + x)
	return out


## One-pixel-high runs covering the connected area with the color at `at`.
func _same_color_runs(at: Vector2i) -> Array:
	var out: Array = []
	if not inside(at):
		return out
	var px := art.get_data().to_int32_array()
	var want := px[at.y * SIZE + at.x]
	var seen := PackedByteArray()
	seen.resize(SIZE * SIZE)
	var open := PackedInt32Array([at.y * SIZE + at.x])
	while not open.is_empty():
		var i := open[-1]
		open.remove_at(open.size() - 1)
		if seen[i] == 1:
			continue
		var row := i - i % SIZE
		var x0 := i
		while x0 > row and px[x0 - 1] == want:
			x0 -= 1
		var x1 := i
		while x1 < row + SIZE - 1 and px[x1 + 1] == want:
			x1 += 1
		out.append(Rect2i(x0 - row, row / SIZE, x1 - x0 + 1, 1))
		for k in range(x0, x1 + 1):
			seen[k] = 1
		for next in [-SIZE, SIZE]:
			if row + next < 0 or row + next >= SIZE * SIZE:
				continue
			var was := false
			for k in range(x0 + next, x1 + next + 1):
				var hit := px[k] == want and seen[k] == 0
				if hit and not was:
					open.append(k)
				was = hit
	return out


func mirror() -> void:
	art.flip_x()
	tags.flip_x()


func wipe() -> void:
	art.fill(CLEAR)
	tags.fill(tag_color(BODY))


# --- undo -----------------------------------------------------------------------

func snapshot() -> Array:
	return [art.get_data(), tags.get_data()]


func restore(s: Array) -> void:
	art = Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGBA8, s[0])
	tags = Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_R8, s[1])


## Whether nothing the player drew or picked differs. What a creature carries
## of its own projectile follows that projectile, so it doesn't count.
func same(other: RefCounted) -> bool:
	return [name, walk, attack, shot, shot_id] == [other.name, other.walk, other.attack, other.shot, other.shot_id] \
		and (not flies or shot_spin == other.shot_spin) and snapshot() == other.snapshot()


func copy() -> RefCounted:
	var d = load("res://src/art/drawing.gd").new()
	d.restore(snapshot())
	d.name = name
	d.walk = walk
	d.attack = attack
	d.shot = shot
	d.shot_spin = shot_spin
	d.shot_id = shot_id
	d.flies = flies
	if shot_art != null:
		d.shot_art = shot_art.duplicate()
	return d


# --- saving and sending ---------------------------------------------------------

## Colors, parts and then only as much as this drawing uses: the walk and the
## attack, the projectile and its spin, the projectile the player drew.
func to_bytes() -> PackedByteArray:
	var raw := art.get_data() + tags.get_data()
	var shoots := shot != SHOTS[0] or shot_spin or shot_art != null
	if walk != WALKS[0] or attack != ATTACKS[0] or shoots:
		raw.append(maxi(WALKS.find(walk), 0))
		raw.append(maxi(ATTACKS.find(attack), 0))
	if shoots:
		raw.append(maxi(SHOTS.find(shot), 0))
		raw.append(int(shot_spin))
	if shot_art != null:
		raw.append_array(shot_art.get_data())
	return raw.compress(FileAccess.COMPRESSION_ZSTD)


## A drawing from `to_bytes`, or null when the bytes are anything else.
static func from_bytes(data: PackedByteArray) -> RefCounted:
	const ART := SIZE * SIZE * 4
	const TOTAL := SIZE * SIZE * 5
	# A zstd stream starts with this magic; checked here because the engine
	# logs an error for anything it cannot unpack.
	if data.size() < 8 or data.decode_u32(0) != 0xFD2FB528:
		return null
	var raw := data.decompress(TOTAL + 4 + ART, FileAccess.COMPRESSION_ZSTD)
	if not raw.size() in [TOTAL, TOTAL + 2, TOTAL + 4, TOTAL + 4 + ART]:
		return null
	var d = load("res://src/art/drawing.gd").new()
	d.restore([raw.slice(0, ART), raw.slice(ART, TOTAL)])
	if raw.size() > TOTAL:
		d.walk = WALKS[raw[TOTAL] if raw[TOTAL] < WALKS.size() else 0]
		d.attack = ATTACKS[raw[TOTAL + 1] if raw[TOTAL + 1] < ATTACKS.size() else 0]
	if raw.size() > TOTAL + 2:
		d.shot = SHOTS[raw[TOTAL + 2] if raw[TOTAL + 2] < SHOTS.size() else 0]
		d.shot_spin = raw[TOTAL + 3] == 1
	if raw.size() > TOTAL + 4:
		d.shot_art = Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGBA8, raw.slice(TOTAL + 4))
	return d


# --- the examples ---------------------------------------------------------------

## A painter to start an own Artist from: beret, smock, palette and brush.
static func example_artist() -> RefCounted:
	var d = load("res://src/art/drawing.gd").new()
	d.name = "My Artist"
	var ink := Color("2b2320")
	var smock := Color("f4ead2")
	var skin := Color("f5cfa3")
	var beret := Color("8a56c9")
	var wood := Color("c98f52")
	# [from, to, radius, color, part], each with an ink line around it.
	for s in [
			[Vector2(110, 196), Vector2(108, 234), 9, Color("3a3f9e"), LEGS],
			[Vector2(140, 196), Vector2(144, 234), 9, Color("3a3f9e"), LEGS],
			[Vector2(124, 128), Vector2(124, 176), 30, smock, BODY],
			[Vector2(128, 74), Vector2(128, 74), 32, skin, BODY],
			[Vector2(100, 46), Vector2(146, 40), 15, beret, BODY],
			[Vector2(120, 24), Vector2(120, 20), 3, beret, BODY],
			[Vector2(98, 122), Vector2(74, 150), 8, smock, HANDS],
			[Vector2(64, 158), Vector2(54, 150), 18, wood, HANDS],
			[Vector2(152, 122), Vector2(182, 142), 8, smock, HANDS],
			[Vector2(186, 146), Vector2(216, 108), 3, wood, HANDS],
			[Vector2(218, 104), Vector2(224, 94), 6, Color("4fc3d9"), HANDS],
			[Vector2(186, 144), Vector2(186, 144), 8, skin, HANDS]]:
		d.stroke(s[0], s[1], s[2] + 4.0, ink, s[4])
		d.stroke(s[0], s[1], s[2], s[3], s[4])
	for x in [136, 150]:
		d.stroke(Vector2(x, 70), Vector2(x, 74), 4, ink, BODY)
	d.stroke(Vector2(132, 86), Vector2(139, 91), 2, ink, BODY)
	d.stroke(Vector2(139, 91), Vector2(149, 86), 2, ink, BODY)
	for blob in [[Vector2(56, 142), "d6473f"], [Vector2(70, 152), "f7c948"], [Vector2(56, 160), "3f7fd6"]]:
		d.stroke(blob[0], blob[0], 5, Color(blob[1]), HANDS)
	for blob in [[Vector2(112, 150), "d6473f"], [Vector2(138, 166), "4fc3d9"], [Vector2(116, 184), "f7c948"]]:
		d.stroke(blob[0], blob[0], 4, Color(blob[1]), BODY)
	return d


## A small knight with every part tagged, to show how a drawing works.
static func example() -> RefCounted:
	var d = load("res://src/art/drawing.gd").new()
	d.name = "Sir Scribble"
	var ink := Color("2b2320")
	var shirt := Color("3f8fd6")
	var skin := Color("f5cfa3")
	var boot := Color("7a4a2a")
	var steel := Color("c9d3dc")
	for leg in [[Vector2(110, 178), Vector2(104, 232)], [Vector2(142, 178), Vector2(148, 232)]]:
		for pass_i in 2:
			var grow := 5.0 if pass_i == 0 else 0.0
			var c := ink if pass_i == 0 else boot
			d.stroke(leg[0], leg[1], 9 + grow, c, LEGS)
			d.stroke(leg[1], leg[1] + Vector2(12, 2), 9 + grow, c, LEGS)
	d.stroke(Vector2(126, 130), Vector2(126, 160), 35, ink, BODY)
	d.stroke(Vector2(126, 130), Vector2(126, 160), 30, shirt, BODY)
	d.stroke(Vector2(130, 66), Vector2(130, 66), 41, ink, BODY)
	d.stroke(Vector2(130, 66), Vector2(130, 66), 36, skin, BODY)
	for x in [138, 156]:
		d.stroke(Vector2(x, 60), Vector2(x, 64), 5, ink, BODY)
	d.stroke(Vector2(136, 84), Vector2(152, 82), 2.5, ink, BODY)
	d.stroke(Vector2(98, 44), Vector2(160, 40), 6, Color("d6473f"), BODY)
	for pass_i in 2:
		var grow := 5.0 if pass_i == 0 else 0.0
		var c := ink if pass_i == 0 else shirt.darkened(0.2)
		d.stroke(Vector2(98, 124), Vector2(72, 156), 8 + grow, c, HANDS)
		d.stroke(Vector2(156, 124), Vector2(186, 150), 8 + grow, c, HANDS)
	d.stroke(Vector2(190, 152), Vector2(222, 96), 8, ink, HANDS)
	d.stroke(Vector2(190, 152), Vector2(222, 96), 4, steel, HANDS)
	d.stroke(Vector2(184, 134), Vector2(206, 146), 5, Color("d9a92f"), HANDS)
	for at in [Vector2(70, 160), Vector2(190, 152)]:
		d.stroke(at, at, 11, ink, HANDS)
		d.stroke(at, at, 7, skin, HANDS)
	return d
