## Turns a hand-made animation sheet (for example one made in ChatGPT) into
## the clean grid the game view animates: every frame the same size, the
## background transparent, the creature centered on its feet and standing on
## the bottom edge of its cell.
##
## The source does not have to be a precise grid. The background is either
## real transparency or a flat color (a fake checkerboard counts too), found
## from the image border. Rows and columns are split at the widest empty
## bands between the drawings, so uneven spacing is fine. Specks far smaller
## than the drawing in a cell are dropped.
##
## Command line: tools/slice_sheet.gd. Layout and use: art/README.md.
extends RefCounted

const BG_TOLERANCE := 36        # max per-channel difference from a background color
const SPECK_SHARE := 0.03       # pieces under this share of a cell's biggest piece are dropped
const LABEL_BOX := Vector2(0.24, 0.1)   # corner share where the prompts ask for a picture code
const FEET_SHARE := 0.12        # bottom share of a frame used to find where it stands


## Returns {"image": Image, "cell": Vector2i} or {"error": String}.
## `line_up` says what stays put from frame to frame: "feet" is the lowest
## part of the drawing; "body" is its middle, for animals that lunge with a
## paw; "fly" is the middle too, and creatures hover at the height they were
## drawn instead of standing on a stinger or a lance.
static func slice(src: Image, cols: int, rows: int, cell_h: int = 256, flip: bool = false, line_up: String = "feet") -> Dictionary:
	if src == null or src.is_empty():
		return {"error": "no image"}
	var img := src.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var w := img.get_width()
	var h := img.get_height()
	var data := img.get_data()
	var found := _foreground(data, w, h)
	var mask: PackedByteArray = found[0]
	var palette: Array = found[1]
	# Pixels outside the mask become clear. On a flat background, edge pixels
	# that are partly background color fade out so no colored rim is left.
	for i in w * h:
		if mask[i] == 0:
			data[i * 4 + 3] = 0
		elif not palette.is_empty() and _touches_clear(mask, i, w, h):
			var d := _distance(data, i, palette)
			if d < BG_TOLERANCE * 3:
				var a := clampi((d - BG_TOLERANCE) * 255 / (BG_TOLERANCE * 2), 40, 255)
				data[i * 4 + 3] = a
				# Take the background's share back out of the color, so the
				# rim is not tinted magenta (or green) against the grass.
				var bg: Array = _closest(data, i, palette)
				for k in 3:
					data[i * 4 + k] = clampi((data[i * 4 + k] * 255 - (255 - a) * int(bg[k])) / a, 0, 255)
	_drop_label(mask, w, h)
	var row_cuts := _cuts(_profile(mask, w, h, Rect2i(0, 0, w, h), true), rows)
	var frames: Array = []   # {rect: Rect2i, foot: int}
	for r in rows:
		var band := Rect2i(0, row_cuts[r], w, row_cuts[r + 1] - row_cuts[r])
		var col_cuts := _cuts(_profile(mask, w, h, band, false), cols)
		for c in cols:
			var cell := Rect2i(col_cuts[c], band.position.y, col_cuts[c + 1] - col_cuts[c], band.size.y)
			_drop_specks(mask, w, cell)
			var f := _frame(mask, w, cell)
			if f.is_empty():
				return {"error": "frame %d of row %d is empty (found %d rows x %d columns of drawings?)" % [c + 1, r + 1, rows, cols]}
			frames.append(f)
	if line_up != "feet":
		_line_up_bodies(frames, mask, w, cols, rows, line_up == "fly")
	# One cell size for every frame: tall enough for the tallest drawing and
	# wide enough for the widest reach on either side of the feet.
	var tall := 1
	var half := 1
	for f in frames:
		var rect: Rect2i = f["rect"]
		tall = maxi(tall, rect.size.y + int(f.get("lift", 0)))
		half = maxi(half, maxi(int(f["foot"]) - rect.position.x, rect.end.x - int(f["foot"])))
	var scale := float(cell_h) / float(tall)
	var cw := int(ceil(half * 2 * scale / 2.0)) * 2
	var ch := cell_h
	var clean := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data)
	var out := Image.create_empty(cw * cols, ch * rows, false, Image.FORMAT_RGBA8)
	for i in frames.size():
		var f: Dictionary = frames[i]
		var rect: Rect2i = f["rect"]
		var canvas := Image.create_empty(half * 2, tall, false, Image.FORMAT_RGBA8)
		canvas.blit_rect(clean, rect, Vector2i(half - (int(f["foot"]) - rect.position.x), tall - rect.size.y - int(f.get("lift", 0))))
		canvas.fix_alpha_edges()
		canvas.resize(cw, ch, Image.INTERPOLATE_LANCZOS)
		if flip:
			canvas.flip_x()
		out.blit_rect(canvas, Rect2i(0, 0, cw, ch), Vector2i((i % cols) * cw, (i / cols) * ch))
	out.fix_alpha_edges()
	return {"image": out, "cell": Vector2i(cw, ch)}


## The frames of a sliced sheet as pictures of their own, all as tall as the
## cell, so a low stage of a tower stays lower than the next. Each is only as
## wide as its drawing needs with the feet in the middle. One lower than
## `least` percent of the cell grows to that height.
static func stages(sheet: Image, cell: Vector2i, least: int = 0) -> Array[Image]:
	var out: Array[Image] = []
	for y in range(0, sheet.get_height(), cell.y):
		for x in range(0, sheet.get_width(), cell.x):
			var frame := sheet.get_region(Rect2i(Vector2i(x, y), cell))
			var used := frame.get_used_rect()
			var half := maxi(cell.x / 2 - used.position.x, used.end.x - cell.x / 2)
			var part := frame.get_region(Rect2i(cell.x / 2 - half, used.position.y, half * 2, cell.y - used.position.y))
			var low := cell.y * least / 100
			if part.get_height() < low:
				part.resize(half * 2 * low / part.get_height(), low, Image.INTERPOLATE_LANCZOS)
			var img := Image.create_empty(part.get_width(), cell.y, false, Image.FORMAT_RGBA8)
			img.blit_rect(part, Rect2i(Vector2i.ZERO, part.get_size()), Vector2i(0, cell.y - part.get_height()))
			out.append(img)
	return out


## [mask, palette]: the mask is 1 for drawing and 0 for background, one byte
## per pixel; the palette lists the flat background colors (empty when the
## image had real transparency).
static func _foreground(data: PackedByteArray, w: int, h: int) -> Array:
	var mask := PackedByteArray()
	mask.resize(w * h)
	var border: Array = []
	for x in w:
		border.append(x)
		border.append((h - 1) * w + x)
	for y in range(1, h - 1):
		border.append(y * w)
		border.append(y * w + w - 1)
	var clear := 0
	for i in border:
		if data[i * 4 + 3] < 128:
			clear += 1
	if clear * 2 > border.size():
		# Real transparency: the alpha channel already says what is drawing.
		for i in w * h:
			mask[i] = 1 if data[i * 4 + 3] >= 128 else 0
		return [mask, []]
	var palette := _border_palette(data, border)
	mask.fill(1)
	var queue := PackedInt32Array()
	for i in border:
		if mask[i] == 1 and _near(data, i, palette):
			mask[i] = 0
			queue.append(i)
	var head := 0
	while head < queue.size():
		var i := queue[head]
		head += 1
		var x := i % w
		for n in [i - 1 if x > 0 else -1, i + 1 if x < w - 1 else -1, i - w, i + w]:
			if n >= 0 and n < w * h and mask[n] == 1 and _near(data, n, palette):
				mask[n] = 0
				queue.append(n)
	# A chroma key color (flat magenta or green) is never part of a drawing,
	# so pockets of it closed in by the drawing (between an arm and a shield,
	# inside a loop of smoke) are background too. Not done for gray or white
	# backgrounds, whose colors also show up in the art.
	if not palette.is_empty() and palette.all(_is_key_color):
		for i in w * h:
			if mask[i] == 1 and _near(data, i, palette):
				mask[i] = 0
	return [mask, palette]


static func _is_key_color(c: Array) -> bool:
	return maxi(c[0], maxi(c[1], c[2])) - mini(c[0], mini(c[1], c[2])) >= 160


## The one or two flat colors that fill the border (two for a checkerboard).
static func _border_palette(data: PackedByteArray, border: Array) -> Array:
	var buckets := {}
	for i in border:
		var key := (data[i * 4] >> 4) << 8 | (data[i * 4 + 1] >> 4) << 4 | (data[i * 4 + 2] >> 4)
		if not buckets.has(key):
			buckets[key] = [0, 0, 0, 0]
		var b: Array = buckets[key]
		b[0] += 1
		b[1] += data[i * 4]
		b[2] += data[i * 4 + 1]
		b[3] += data[i * 4 + 2]
	var ranked: Array = buckets.values()
	ranked.sort_custom(func(a, b): return a[0] > b[0])
	var palette: Array = []
	for b in ranked.slice(0, 3):
		if palette.is_empty() or b[0] * 8 >= border.size():
			palette.append([b[1] / b[0], b[2] / b[0], b[3] / b[0]])
	return palette


static func _closest(data: PackedByteArray, i: int, palette: Array) -> Array:
	var best: Array = palette[0]
	var best_d := 256
	for c in palette:
		var d := maxi(absi(data[i * 4] - c[0]), maxi(absi(data[i * 4 + 1] - c[1]), absi(data[i * 4 + 2] - c[2])))
		if d < best_d:
			best_d = d
			best = c
	return best


static func _near(data: PackedByteArray, i: int, palette: Array) -> bool:
	return _distance(data, i, palette) <= BG_TOLERANCE


## Largest channel difference to the closest background color.
static func _distance(data: PackedByteArray, i: int, palette: Array) -> int:
	var best := 255
	for c in palette:
		best = mini(best, maxi(absi(data[i * 4] - c[0]), maxi(absi(data[i * 4 + 1] - c[1]), absi(data[i * 4 + 2] - c[2]))))
	return best


static func _touches_clear(mask: PackedByteArray, i: int, w: int, h: int) -> bool:
	var x := i % w
	return (x > 0 and mask[i - 1] == 0) or (x < w - 1 and mask[i + 1] == 0) \
		or (i >= w and mask[i - w] == 0) or (i + w < w * h and mask[i + w] == 0)


## Drawing pixels per row (`by_row`) or per column inside `area`.
static func _profile(mask: PackedByteArray, w: int, _h: int, area: Rect2i, by_row: bool) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(area.size.y if by_row else area.size.x)
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			if mask[y * w + x] == 1:
				out[y - area.position.y if by_row else x - area.position.x] += 1
	return out


## Splits a profile into `parts` at the empty bands between drawings.
## Returns parts + 1 positions (the profile starts at 0 in the image).
## Each cut is the widest empty band near where an even split would fall
## (within half a drawing of it), so a thrown rock or a long sword that
## leaves a gap inside one drawing does not pull the cut into it. Where
## drawings touch, the cut goes through the emptiest column there.
static func _cuts(profile: PackedInt32Array, parts: int) -> Array:
	var n := profile.size()
	var first := -1
	var last := -1
	for i in n:
		if profile[i] > 1:
			if first < 0:
				first = i
			last = i
	if parts <= 1 or first < 0:
		var even: Array = [0]
		for k in range(1, parts):
			even.append(n * k / parts)
		return even + [n]
	var gaps: Array = []   # [width, middle]
	var start := -1
	for i in range(first, last + 1):
		if profile[i] <= 1:
			if start < 0:
				start = i
		elif start >= 0:
			gaps.append([i - start, (start + i) / 2])
			start = -1
	var window := n / parts / 2
	var cuts: Array = [0]
	for k in range(1, parts):
		var target := n * k / parts
		var lo := maxi(target - window, int(cuts[-1]) + 1)
		var hi := mini(target + window, n - 1)
		var best := -1
		var best_w := 0
		for g in gaps:
			if g[1] >= lo and g[1] <= hi and (g[0] > best_w or (g[0] == best_w and absi(g[1] - target) < absi(best - target))):
				best = g[1]
				best_w = g[0]
		if best < 0:
			best = target
			for i in range(lo, hi + 1):
				if profile[i] < profile[best] or (profile[i] == profile[best] and absi(i - target) < absi(best - target)):
					best = i
		cuts.append(best)
	return cuts + [n]


## Clears the small code ("FA01") that the ChatGPT prompts ask for in the top
## left corner: only pieces that lie completely inside that corner, so a hat
## or a sword reaching into it stays.
static func _drop_label(mask: PackedByteArray, w: int, h: int) -> void:
	var box := Vector2i(int(w * LABEL_BOX.x), int(h * LABEL_BOX.y))
	var seen := {}
	for y in box.y:
		for x in box.x:
			var at := y * w + x
			if mask[at] == 0 or seen.has(at):
				continue
			var piece := PackedInt32Array([at])
			seen[at] = true
			var inside := true
			var head := 0
			while head < piece.size():
				var p := piece[head]
				head += 1
				var px := p % w
				var py := p / w
				if px >= box.x or py >= box.y:
					inside = false
					continue   # leaves the corner: part of a drawing
				for n in [p - 1 if px > 0 else -1, p + 1 if px < w - 1 else -1, p - w, p + w]:
					if n >= 0 and n < w * h and mask[n] == 1 and not seen.has(n):
						seen[n] = true
						piece.append(n)
			if inside:
				for p in piece:
					mask[p] = 0


## Clears pieces that are tiny next to the biggest piece in the cell.
static func _drop_specks(mask: PackedByteArray, w: int, cell: Rect2i) -> void:
	var seen := PackedByteArray()
	seen.resize(cell.size.x * cell.size.y)
	var pieces: Array = []
	for y in cell.size.y:
		for x in cell.size.x:
			var li := y * cell.size.x + x
			if seen[li] == 1 or mask[(y + cell.position.y) * w + x + cell.position.x] == 0:
				continue
			var piece := PackedInt32Array([li])
			seen[li] = 1
			var head := 0
			while head < piece.size():
				var p := piece[head]
				head += 1
				var px := p % cell.size.x
				var py := p / cell.size.x
				for d in [[-1, 0], [1, 0], [0, -1], [0, 1]]:
					var nx: int = px + d[0]
					var ny: int = py + d[1]
					if nx < 0 or ny < 0 or nx >= cell.size.x or ny >= cell.size.y:
						continue
					var nl := ny * cell.size.x + nx
					if seen[nl] == 0 and mask[(ny + cell.position.y) * w + nx + cell.position.x] == 1:
						seen[nl] = 1
						piece.append(nl)
			pieces.append(piece)
	var biggest := 0
	for p in pieces:
		biggest = maxi(biggest, p.size())
	for p in pieces:
		if p.size() < biggest * SPECK_SHARE:
			for li in p:
				mask[(li / cell.size.x + cell.position.y) * w + li % cell.size.x + cell.position.x] = 0


## Bounding box of the drawing in a cell and the x where it stands.
static func _frame(mask: PackedByteArray, w: int, cell: Rect2i) -> Dictionary:
	var x0 := cell.end.x
	var y0 := cell.end.y
	var x1 := -1
	var y1 := -1
	for y in range(cell.position.y, cell.end.y):
		for x in range(cell.position.x, cell.end.x):
			if mask[y * w + x] == 1:
				x0 = mini(x0, x)
				x1 = maxi(x1, x)
				y0 = mini(y0, y)
				y1 = maxi(y1, y)
	if x1 < 0:
		return {}
	var rect := Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1)
	var from_y := y1 - maxi(1, int(rect.size.y * FEET_SHARE))
	var sum := 0
	var count := 0
	for y in range(from_y, y1 + 1):
		for x in range(x0, x1 + 1):
			if mask[y * w + x] == 1:
				sum += x
				count += 1
	return {"rect": rect, "foot": sum / maxi(count, 1)}


## Puts each frame's "foot" under the middle of its body: the point with as
## much drawing on either side, so thin spears hardly move it. With `hover`
## a frame also gets a "lift", the pixels it hangs above the bottom of the
## cell: within a row the drawings keep their heights, and the rows are
## matched to each other.
static func _line_up_bodies(frames: Array, mask: PackedByteArray, w: int, cols: int, rows: int, hover: bool) -> void:
	var lows: Array = []
	for r in rows:
		var middles: Array = []
		for c in cols:
			var f: Dictionary = frames[r * cols + c]
			var rect: Rect2i = f["rect"]
			f["foot"] = rect.position.x + _half_way(_profile(mask, w, 0, rect, false))
			middles.append(rect.position.y + _half_way(_profile(mask, w, 0, rect, true)))
		middles.sort()
		for c in cols:
			lows.append((frames[r * cols + c]["rect"] as Rect2i).end.y - int(middles[cols / 2]))
	if hover:
		for i in frames.size():
			frames[i]["lift"] = int(lows.max()) - int(lows[i])


## The index with half of the profile's drawing before it.
static func _half_way(profile: PackedInt32Array) -> int:
	var total := 0
	for n in profile:
		total += n
	var seen := 0
	for i in profile.size():
		seen += profile[i]
		if seen * 2 >= total:
			return i
	return 0
