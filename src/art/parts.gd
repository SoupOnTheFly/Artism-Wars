## Keeps a filled shape and the line around it in the same part, so a
## moving limb never leaves its color behind or slides out of its outline.
##
## Works on raw drawings: `px` holds one 32 bit color per pixel (0 is empty
## paper), `parts` one part number per pixel.
extends RefCounted

const S := 256          # drawing.gd SIZE
const BODY := 0
const PARTS := 3
## Paint around a patch counts as a line when it ends within this many pixels.
const LINE_MAX := 22
## Most of a fill's rim that may touch empty paper, in percent.
const OPEN_MAX := 25
## A limb filled inside a body outline is meant as a limb only while it is
## smaller than this part of the picture, in percent.
const LIMB_MAX := 35
const NEAR := [-1, 1, -S, S]


## The connected pixels with the color of pixel `start`. Marks them in `seen`.
static func patch(px: PackedInt32Array, start: int, seen: PackedByteArray) -> PackedInt32Array:
	var want := px[start]
	var cells := PackedInt32Array([start])
	seen[start] = 1
	var k := 0
	while k < cells.size():
		var i := cells[k]
		k += 1
		var x := i % S
		if x > 0 and seen[i - 1] == 0 and px[i - 1] == want:
			seen[i - 1] = 1
			cells.append(i - 1)
		if x < S - 1 and seen[i + 1] == 0 and px[i + 1] == want:
			seen[i + 1] = 1
			cells.append(i + 1)
		if i >= S and seen[i - S] == 0 and px[i - S] == want:
			seen[i - S] = 1
			cells.append(i - S)
		if i < S * (S - 1) and seen[i + S] == 0 and px[i + S] == want:
			seen[i + S] = 1
			cells.append(i + S)
	return cells


## Pixels of other colors along the rim of a patch; -1 for empty paper and
## for the edge of the sheet.
static func _rim(px: PackedInt32Array, cells: PackedInt32Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	var want := px[cells[0]]
	for i in cells:
		var x := i % S
		for step in NEAR:
			var j: int = i + step
			if j < 0 or j >= S * S or (step == -1 and x == 0) or (step == 1 and x == S - 1):
				out.append(-1)
			elif px[j] != want:
				out.append(j if px[j] != 0 else -1)
	return out


## How far the paint of one color reaches out from a rim before most of it
## ends, or 0 when it goes on past LINE_MAX (a surface, not a line).
static func _thickness(px: PackedInt32Array, rim: PackedInt32Array, color: int) -> int:
	var seen := {}
	var edge := PackedInt32Array()
	for j in rim:
		if j >= 0 and px[j] == color and not seen.has(j):
			seen[j] = true
			edge.append(j)
	var most := edge.size()
	for n in range(1, LINE_MAX + 1):
		var next := PackedInt32Array()
		for i in edge:
			var x := i % S
			for step in NEAR:
				var j: int = i + step
				if j >= 0 and j < S * S and not (step == -1 and x == 0) and not (step == 1 and x == S - 1) \
						and px[j] == color and not seen.has(j):
					seen[j] = true
					next.append(j)
		edge = next
		if edge.size() * 2 < most:
			return n
	return 0


## The line around a patch: {"part": the part most of it has, "thick",
## "color"}, or {} when the patch is not a fill inside a line.
static func outline(px: PackedInt32Array, parts: PackedByteArray, cells: PackedInt32Array) -> Dictionary:
	var rim := _rim(px, cells)
	var open := 0
	var colors := {}
	for j in rim:
		if j < 0:
			open += 1
		else:
			colors[px[j]] = colors.get(px[j], 0) + 1
	if colors.is_empty() or open * 100 > rim.size() * OPEN_MAX:
		return {}
	var color: int = colors.keys()[0]
	for c in colors:
		if colors[c] > colors[color]:
			color = c
	var votes := [0, 0, 0]
	for j in rim:
		if j >= 0 and px[j] == color:
			votes[mini(parts[j], PARTS - 1)] += 1
	var thick := _thickness(px, rim, color)
	if thick == 0:
		return {}   # drawn on top of something, not filled in
	return {"part": votes.find(votes.max()), "thick": thick, "color": color}


## Give the line around a patch the part `to`, where it was `from`.
static func claim_outline(px: PackedInt32Array, parts: PackedByteArray, cells: PackedInt32Array, line: Dictionary, from: int, to: int) -> void:
	var edge := cells
	for n in ceili(line["thick"] * 1.3):
		var next := PackedInt32Array()
		for i in edge:
			var x := i % S
			for step in NEAR:
				var j: int = i + step
				if j < 0 or j >= S * S or (step == -1 and x == 0) or (step == 1 and x == S - 1):
					continue
				if px[j] == line["color"] and parts[j] == from:
					parts[j] = to
					next.append(j)
		edge = next


## Bring every fill and its line together. A fill joins its line, except
## when it is the only sign of a limb (say, boots tagged by color inside one
## outline round the whole creature): then the line goes with the limb.
## Fills tagged in several parts were tagged by brush and stay as they are.
static func mend(px: PackedInt32Array, parts: PackedByteArray) -> void:
	var seen := PackedByteArray()
	seen.resize(px.size())
	var odd: Array = []
	var painted := 0
	var count := [0, 0, 0]       # pixels per part
	var inside := [0, 0, 0]      # of them in fills at odds with their line
	for start in px.size():
		if px[start] == 0 or seen[start] == 1:
			continue
		var cells := patch(px, start, seen)
		painted += cells.size()
		var mine := [0, 0, 0]
		for i in cells:
			mine[mini(parts[i], PARTS - 1)] += 1
		for p in PARTS:
			count[p] += mine[p]
		var part: int = parts[start]
		if part >= PARTS or mine[part] != cells.size():
			continue
		var line := outline(px, parts, cells)
		if not line.is_empty() and line["part"] != part:
			odd.append([cells, line, part])
			inside[part] += cells.size()
	for o in odd:
		var cells: PackedInt32Array = o[0]
		var line: Dictionary = o[1]
		var part: int = o[2]
		if part != BODY and line["part"] == BODY and inside[part] == count[part] and cells.size() * 100 < painted * LIMB_MAX:
			claim_outline(px, parts, cells, line, BODY, part)
		else:
			for i in cells:
				parts[i] = line["part"]
