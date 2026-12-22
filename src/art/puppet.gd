## Turns a tagged drawing (drawing.gd) into the same 3 x 2 animation sheet
## the painted troops use (art/README.md): walking on top, attacking below.
##
## Legs and hands are cut out as separate limbs. Each limb turns around the
## place where it touches the body: legs swing in turn, hands swing the
## other way and strike forward (to the right) in an attack. A drawing with
## no tags still hops, leans and lunges.
##
## Pure pixel work without nodes, so it can run on a worker thread.
extends RefCounted

const Drawing := preload("res://src/art/drawing.gd")

const S := Drawing.SIZE
const COLS := 3
const ROWS := 2
## Room around the drawing for limbs that swing out of it.
const PAD := 160
## Specks smaller than this never become a limb of their own.
const SPECK_PX := 24
const MAX_LIMBS := 10
## Standing height of the finished creature in the sheet, in pixels.
const OUT_HEIGHT := 200
## Widest a creature may stand, relative to its height; wider drawings are
## shown smaller, so nobody fields a troop that covers the lane.
const MAX_WIDE := 1.5

const LEG_SWING := 0.42
const HAND_SWING := 0.3
const ATTACK_TURN := 1.75     # most a hand turns to wind up or strike
const WIND_UP := -1.9         # where hands point: up and a little back
const STRIKE := 0.65          # and at the hit: chopped down in front


## {"sheet": Image, "scale": sheet cell height / standing height,
## "icon": Rect2i of the standing creature}, or {} for an empty drawing.
static func bake(d: RefCounted) -> Dictionary:
	var box: Rect2i = d.art.get_used_rect()
	if not box.has_area():
		return {}
	var px: PackedInt32Array = d.art.get_data().to_int32_array()
	var parts: PackedByteArray = d.tags.get_data()
	for i in px.size():
		if px[i] == 0:
			parts[i] = 255
	var limbs := _limbs(px, parts)
	var body := _body_image(px, parts, box)
	for l in limbs:
		_add_joint(body, l)
	var frames: Array = []
	var bounds := Rect2i()
	for f in COLS * ROWS:
		var img := _frame(body, limbs, box, f)
		frames.append(img)
		var used := img.get_used_rect()
		bounds = used if f == 0 else bounds.merge(used)
	# Cells share one ground line and keep the body's middle in the center.
	var ground := PAD + box.end.y
	var mid := PAD + box.position.x + box.size.x / 2
	var half := maxi(mid - bounds.position.x, bounds.end.x - mid) + 2
	var top := bounds.position.y - 2
	var tall := ground - top
	var stand := maxf(box.size.y, box.size.x / MAX_WIDE)
	var k := minf(1.0, OUT_HEIGHT / stand)
	var cell := Vector2i(maxi(1, roundi(half * 2 * k)), maxi(1, roundi(tall * k)))
	var sheet := Image.create(cell.x * COLS, cell.y * ROWS, false, Image.FORMAT_RGBA8)
	var icon := Rect2i()
	for f in frames.size():
		var cut: Image = (frames[f] as Image).get_region(Rect2i(mid - half, top, half * 2, tall))
		cut.fix_alpha_edges()
		cut.resize(cell.x, cell.y, Image.INTERPOLATE_BILINEAR if k > 0.5 else Image.INTERPOLATE_TRILINEAR)
		var at := Vector2i(f % COLS * cell.x, f / COLS * cell.y)
		sheet.blit_rect(cut, Rect2i(Vector2i.ZERO, cell), at)
		if f == 1:
			icon = cut.get_used_rect()
			icon.position += at
	return {"sheet": sheet, "scale": tall / stand, "icon": icon}


# --- cutting the drawing up -------------------------------------------------------

## Limbs as {"part", "img": Image, "at": Vector2i of its top left corner,
## "pivot": Vector2, "side": 1 or -1 (which way it swings first), "aim": the
## angle it points at}. Legs come first, each kind from left to right.
static func _limbs(px: PackedInt32Array, parts: PackedByteArray) -> Array:
	var body_mid := _middle(parts, Drawing.BODY)
	var out: Array = []
	for part in [Drawing.LEGS, Drawing.HANDS]:
		var groups := _groups(parts, part)
		if part == Drawing.LEGS and groups.size() == 1:
			groups = _split_legs(groups[0])
		groups.sort_custom(func(a, b): return _mean(a).x < _mean(b).x)
		for g in groups.size():
			var limb := _limb(px, parts, groups[g], part, body_mid)
			limb["side"] = 1 if g % 2 == 0 else -1
			out.append(limb)
	return out


static func _mean(cells: PackedInt32Array) -> Vector2:
	var sx := 0
	var sy := 0
	for i in cells:
		sx += i % S
		sy += i / S
	return Vector2(float(sx) / cells.size() + 0.5, float(sy) / cells.size() + 0.5)


## Middle of a part, or Vector2.INF when nothing is tagged with it.
static func _middle(parts: PackedByteArray, part: int) -> Vector2:
	var cells := PackedInt32Array()
	for i in parts.size():
		if parts[i] == part:
			cells.append(i)
	return _mean(cells) if not cells.is_empty() else Vector2.INF


## Separate patches of one part, largest first. Specks and patches past
## MAX_LIMBS join the nearest kept patch.
static func _groups(parts: PackedByteArray, part: int) -> Array:
	var seen := PackedByteArray()
	seen.resize(parts.size())
	var found: Array = []
	for start in parts.size():
		if parts[start] != part or seen[start] == 1:
			continue
		var cells := PackedInt32Array([start])
		seen[start] = 1
		var k := 0
		while k < cells.size():
			var i := cells[k]
			k += 1
			var x := i % S
			for dy in [-S, 0, S]:
				for dx in range(-1 if x > 0 else 0, 2 if x < S - 1 else 1):
					var j: int = i + dy + dx
					if j >= 0 and j < parts.size() and parts[j] == part and seen[j] == 0:
						seen[j] = 1
						cells.append(j)
		found.append(cells)
	found.sort_custom(func(a, b): return a.size() > b.size())
	var kept: Array = []
	for cells in found:
		if kept.is_empty() or (cells.size() >= SPECK_PX and kept.size() < MAX_LIMBS):
			kept.append(cells)
			continue
		var best := 0
		for g in kept.size():
			if _mean(kept[g]).distance_squared_to(_mean(cells)) < _mean(kept[best]).distance_squared_to(_mean(cells)):
				best = g
		var joined: PackedInt32Array = kept[best]
		joined.append_array(cells)
		kept[best] = joined
	return kept


## Legs drawn as one piece (trousers) are parted at the widest gap between
## the feet. One foot or a skirt stays whole.
static func _split_legs(cells: PackedInt32Array) -> Array:
	var top := S
	var bottom := 0
	for i in cells:
		top = mini(top, i / S)
		bottom = maxi(bottom, i / S)
	var from := bottom - (bottom - top) / 4
	var filled := PackedByteArray()
	filled.resize(S)
	for i in cells:
		if i / S >= from:
			filled[i % S] = 1
	var last := -1
	var cut := -1
	var widest := 2
	for x in S:
		if filled[x] == 0:
			continue
		if last >= 0 and x - last - 1 > widest:
			widest = x - last - 1
			cut = (x + last) / 2
		last = x
	if cut < 0:
		return [cells]
	var left := PackedInt32Array()
	var right := PackedInt32Array()
	for i in cells:
		if i % S <= cut:
			left.append(i)
		else:
			right.append(i)
	return [left, right]


static func _limb(px: PackedInt32Array, parts: PackedByteArray, cells: PackedInt32Array, part: int, body_mid: Vector2) -> Dictionary:
	var lo := Vector2i(S, S)
	var hi := Vector2i.ZERO
	var touch := PackedInt32Array()
	for i in cells:
		var p := Vector2i(i % S, i / S)
		lo = lo.min(p)
		hi = hi.max(p)
		if (p.x > 0 and parts[i - 1] == Drawing.BODY) or (p.x < S - 1 and parts[i + 1] == Drawing.BODY) \
				or (p.y > 0 and parts[i - S] == Drawing.BODY) or (p.y < S - 1 and parts[i + S] == Drawing.BODY):
			touch.append(i)
	var size := hi - lo + Vector2i.ONE
	var data := PackedInt32Array()
	data.resize(size.x * size.y)
	for i in cells:
		data[(i / S - lo.y) * size.x + i % S - lo.x] = px[i]
	var mid := _mean(cells)
	var pivot := Vector2(mid.x, lo.y)   # no body around: hang from the top
	if not touch.is_empty():
		pivot = _mean(touch)
	elif part == Drawing.HANDS and body_mid != Vector2.INF:
		# A hand floating beside the body turns around its near end.
		var best := INF
		for i in cells:
			var p := Vector2(i % S + 0.5, i / S + 0.5)
			if p.distance_squared_to(body_mid) < best:
				best = p.distance_squared_to(body_mid)
				pivot = p
	var aim := mid - pivot
	# Half the limb's thickness, from its area and length.
	var joint := clampf(cells.size() / maxf(aim.length() * 4.0, 1.0), 2.0, minf(size.x, size.y) * 0.5)
	return {"part": part, "img": Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBA8, data.to_byte_array()),
		"at": lo, "pivot": pivot, "side": 1, "reach": aim.length(), "joint": joint,
		"aim": aim.angle() if aim.length() > 1.0 else PI / 2}


## The body alone, with the holes behind hands and legs painted over from
## the body on both sides of them.
static func _body_image(px: PackedInt32Array, parts: PackedByteArray, box: Rect2i) -> Image:
	var data := PackedInt32Array()
	data.resize(px.size())
	for y in range(box.position.y, box.end.y):
		var last := -1       # last body pixel of this row
		var covered := false  # only limb pixels since then
		for x in range(box.position.x, box.end.x):
			var i := y * S + x
			if parts[i] == Drawing.BODY:
				data[i] = px[i]
				if covered and last >= 0:
					for k in range(last + 1, i):
						data[k] = px[last] if k - last <= i - k else px[i]
				last = i
				covered = false
			elif parts[i] == 255:
				last = -1
				covered = false
			else:
				covered = true
	return Image.create_from_data(S, S, false, Image.FORMAT_RGBA8, data.to_byte_array())


## Leave a round stump of the limb on the body, so a turned limb never
## shows a gap at the shoulder or hip.
static func _add_joint(body: Image, limb: Dictionary) -> void:
	var src: Image = limb["img"]
	var c: Vector2 = limb["pivot"] - Vector2(limb["at"])
	var r: float = limb["joint"]
	for y in range(maxi(floori(c.y - r), 0), mini(ceili(c.y + r), src.get_height())):
		var half := r * r - (y + 0.5 - c.y) * (y + 0.5 - c.y)
		if half <= 0.0:
			continue
		half = sqrt(half)
		var x0 := maxi(roundi(c.x - half), 0)
		var x1 := mini(roundi(c.x + half), src.get_width())
		if x1 > x0:
			body.blend_rect(src, Rect2i(x0, y, x1 - x0, 1), limb["at"] + Vector2i(x0, y))


# --- posing -------------------------------------------------------------------------

## Frames 0-2 walk (step, feet together, step), 3-5 attack (wind up, hit,
## follow through).
static func _frame(body: Image, limbs: Array, box: Rect2i, f: int) -> Image:
	var img := Image.create(S + PAD * 2, S + PAD * 2, false, Image.FORMAT_RGBA8)
	var legs := limbs.filter(func(l): return l["part"] == Drawing.LEGS)
	var hands := limbs.filter(func(l): return l["part"] == Drawing.HANDS)
	var tall := float(box.size.y)
	var step: float = [1.0, 0.0, -1.0, 0.45, -0.8, -0.4][f]
	# How far the top leans (right is forward) and the whole body moves.
	var lean: float = [0.0, 0.0, 0.0, -0.1, 0.16, 0.08][f]
	var move := Vector2([0.0, 0.0, 0.0, -0.06, 0.16, 0.08][f] * tall, 0)
	if legs.is_empty():
		# Nothing to walk on: hop along, rocking a little.
		lean += [-0.07, 0.0, 0.07, 0.0, 0.0, 0.0][f]
		move.y = [0.0, -0.09, 0.0, 0.0, -0.04, 0.0][f] * tall
	if hands.is_empty() and f >= 3:
		lean *= 1.7
		move.x *= 1.6
	# Swung legs reach less far down, so the body sinks to keep them on
	# the ground.
	var turns := {}
	var short := 0.0
	for l in legs:
		var a: float = l["side"] * step * LEG_SWING
		turns[l] = a
		short = maxf(short, l["reach"] * 2.0 * (1.0 - cos(a)))
	move.y += short
	var ground := float(box.end.y)
	for l in legs:
		_draw_limb(img, l, turns[l], _leaned(l["pivot"], ground, lean) + move)
	_draw_leaning(img, body, box, ground, lean, move)
	for l in hands:
		var a: float = -l["side"] * step * HAND_SWING
		if f >= 3:
			var full: float = 1.0 if f < 5 else 0.55
			a = clampf(wrapf((WIND_UP if f == 3 else STRIKE) - l["aim"], -PI, PI), -ATTACK_TURN, ATTACK_TURN) * full
		_draw_limb(img, l, a, _leaned(l["pivot"], ground, lean) + move)
	return img


## Where a point ends up when everything above the ground leans.
static func _leaned(p: Vector2, ground: float, lean: float) -> Vector2:
	return Vector2(p.x + (ground - p.y) * lean, p.y)


static func _draw_leaning(img: Image, body: Image, box: Rect2i, ground: float, lean: float, move: Vector2) -> void:
	var dy := PAD + roundi(move.y)
	if lean == 0.0:
		img.blend_rect(body, box, box.position + Vector2i(PAD + roundi(move.x), dy))
		return
	for y in range(box.position.y, box.end.y):
		var x := PAD + box.position.x + roundi(move.x + (ground - y) * lean)
		img.blend_rect(body, Rect2i(box.position.x, y, box.size.x, 1), Vector2i(x, y + dy))


## The limb turned by `angle` around its pivot, which lands on `to`.
static func _draw_limb(img: Image, limb: Dictionary, angle: float, to: Vector2) -> void:
	var src: Image = limb["img"]
	var w := src.get_width()
	var h := src.get_height()
	var hold: Vector2 = limb["pivot"] - Vector2(limb["at"])
	var dest := to + Vector2(PAD, PAD)
	if angle == 0.0:
		img.blend_rect(src, Rect2i(0, 0, w, h), Vector2i((dest - hold).round()))
		return
	var turn := Transform2D(angle, Vector2.ZERO)
	var area := turn * Rect2(-hold, Vector2(w, h))
	var x0 := floori(area.position.x)
	var y0 := floori(area.position.y)
	var nw := ceili(area.end.x) - x0
	var nh := ceili(area.end.y) - y0
	var from := src.get_data().to_int32_array()
	var out := PackedInt32Array()
	out.resize(nw * nh)
	# Walk the turned rectangle and look up each source pixel.
	var c := cos(angle)
	var s := sin(angle)
	for y in nh:
		var ry := y0 + y + 0.5
		var sx := (x0 + 0.5) * c + ry * s + hold.x
		var sy := -(x0 + 0.5) * s + ry * c + hold.y
		var row := y * nw
		for x in nw:
			if sx >= 0.0 and sy >= 0.0 and sx < w and sy < h:
				out[row + x] = from[int(sy) * w + int(sx)]
			sx += c
			sy -= s
	var turned := Image.create_from_data(nw, nh, false, Image.FORMAT_RGBA8, out.to_byte_array())
	img.blend_rect(turned, Rect2i(0, 0, nw, nh), Vector2i(dest.round()) + Vector2i(x0, y0))
