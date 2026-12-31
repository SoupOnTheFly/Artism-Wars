extends "res://tests/test_base.gd"

const Slicer := preload("res://src/ui/sheet_slicer.gd")
const Sprites := preload("res://src/ui/sprites.gd")
const Presentation := preload("res://src/ui/presentation.gd")

const MAGENTA := Color(1, 0, 1)
const BODY := Color(0.2, 0.5, 0.9)
const HEAD := Color(0.95, 0.8, 0.6)


## A sheet like an image tool makes: uneven spacing, different poses, a
## sword that reaches out in the attack row, a stray speck, soft edges.
func _sheet(background: String) -> Image:
	var img := Image.create_empty(1000, 640, false, Image.FORMAT_RGBA8)
	for y in 640:
		for x in 1000:
			var c := MAGENTA
			if background == "checker":
				c = Color(0.8, 0.8, 0.8) if ((x / 16) + (y / 16)) % 2 == 0 else Color(1, 1, 1)
			elif background == "clear":
				c = Color(0, 0, 0, 0)
			img.set_pixel(x, y, c)
	var feet := [[140, 280], [470, 290], [820, 275], [160, 600], [500, 610], [850, 590]]
	for i in 6:
		var fx: int = feet[i][0]
		var fy: int = feet[i][1]
		var lean := (i % 3 - 1) * 10
		img.fill_rect(Rect2i(fx - 30, fy - 40, 22, 40), BODY)            # legs
		img.fill_rect(Rect2i(fx + 8, fy - 40, 22, 40), BODY)
		img.fill_rect(Rect2i(fx - 40 + lean, fy - 150, 80, 112), BODY)    # body
		_disc(img, Vector2(fx + lean, fy - 185), 34, HEAD)
		if i >= 3:
			img.fill_rect(Rect2i(fx + 40 + lean, fy - 120, 40 + 30 * (i - 3), 12), Color(0.55, 0.55, 0.6))
		if background != "clear":
			for y in range(fy - 150, fy):   # a soft, half background edge
				img.set_pixel(fx - 41 + lean, y, img.get_pixel(fx - 41 + lean, y).lerp(BODY, 0.5))
	img.fill_rect(Rect2i(30, 30, 3, 3), Color(0.1, 0.1, 0.1))          # stray speck
	return img


func _disc(img: Image, c: Vector2, r: float, col: Color) -> void:
	for y in range(int(c.y - r), int(c.y + r) + 1):
		for x in range(int(c.x - r), int(c.x + r) + 1):
			if Vector2(x, y).distance_to(c) <= r:
				img.set_pixel(x, y, col)


func _check_clean(out: Image, cell: Vector2i, what: String) -> void:
	eq(out.get_size(), Vector2i(cell.x * 3, cell.y * 2), "%s: 3 x 2 cells" % what)
	eq(cell.y, 256, "%s: cell height" % what)
	ok(cell.x > 100 and cell.x < 400, "%s: cell width %d" % [what, cell.x])
	var leftover := 0
	for y in out.get_height():
		for x in out.get_width():
			var c := out.get_pixel(x, y)
			if c.a > 0.8 and c.r > 0.8 and c.b > 0.8 and c.g < 0.3:
				leftover += 1
	eq(leftover, 0, "%s: no background color left" % what)
	for r in 2:
		for k in 3:
			var o := Vector2i(k * cell.x, r * cell.y)
			ok(out.get_pixel(o.x + 1, o.y + 1).a < 0.1, "%s: frame %d,%d corner is clear" % [what, r, k])
			# Stands on the bottom edge, feet centered.
			var sum := 0
			var n := 0
			for x in cell.x:
				if out.get_pixel(o.x + x, o.y + cell.y - 2).a > 0.5:
					sum += x
					n += 1
			ok(n > 10, "%s: frame %d,%d touches the bottom" % [what, r, k])
			ok(absi(sum / maxi(n, 1) - cell.x / 2) <= 4, "%s: frame %d,%d feet centered (%d of %d)" % [what, r, k, sum / maxi(n, 1), cell.x])
			var top := cell.y
			for y in cell.y:
				for x in cell.x:
					if out.get_pixel(o.x + x, o.y + y).a > 0.5:
						top = mini(top, y)
			ok(top <= 6, "%s: frame %d,%d keeps its full height (top %d)" % [what, r, k, top])


func test_slices_a_flat_background_sheet() -> void:
	var res := Slicer.slice(_sheet("flat"), 3, 2)
	ok(not res.has("error"), "sliced: %s" % res.get("error", ""))
	if not res.has("error"):
		_check_clean(res["image"], res["cell"], "flat")
		# The longest sword (last attack frame) sets the width and survives.
		var out: Image = res["image"]
		var cell: Vector2i = res["cell"]
		var reach := 0
		for y in cell.y:
			for x in range(cell.x * 3 / 4, cell.x):
				if out.get_pixel(2 * cell.x + x, cell.y + y).a > 0.5:
					reach += 1
		ok(reach > 20, "the sword is kept (%d pixels)" % reach)
		var walk_reach := 0
		for y in cell.y:
			for x in range(cell.x * 3 / 4, cell.x):
				if out.get_pixel(2 * cell.x + x, y).a > 0.5:
					walk_reach += 1
		eq(walk_reach, 0, "walking frames have no sword")


func test_slices_a_fake_checkerboard_sheet() -> void:
	var res := Slicer.slice(_sheet("checker"), 3, 2)
	ok(not res.has("error"), "sliced: %s" % res.get("error", ""))
	if not res.has("error"):
		_check_clean(res["image"], res["cell"], "checker")


func test_slices_a_transparent_sheet_and_flips() -> void:
	var res := Slicer.slice(_sheet("clear"), 3, 2, 256, true)
	ok(not res.has("error"), "sliced: %s" % res.get("error", ""))
	if not res.has("error"):
		_check_clean(res["image"], res["cell"], "clear")
		# The sword reached right; flipped, it reaches left of the feet.
		var out: Image = res["image"]
		var cell: Vector2i = res["cell"]
		var left := 0
		var right := 0
		for x in cell.x:
			if out.get_pixel(2 * cell.x + x, cell.y + 140).a > 0.5:
				if x < cell.x / 2:
					left += 1
				else:
					right += 1
		ok(left > right, "flipped attack reaches left (%d vs %d)" % [left, right])


## Magenta closed in by a drawing (between an arm and a shield) is cleared
## too, and its rim loses the magenta tint.
func test_clears_enclosed_background_pockets() -> void:
	var img := _sheet("flat")
	var feet := [[140, 280], [470, 290], [820, 275], [160, 600], [500, 610], [850, 590]]
	for f in feet:
		# A hollow shield: a ring of body color around a magenta hole.
		img.fill_rect(Rect2i(f[0] - 90, f[1] - 140, 46, 70), BODY)
		img.fill_rect(Rect2i(f[0] - 80, f[1] - 130, 26, 50), MAGENTA)
	var res := Slicer.slice(img, 3, 2)
	ok(not res.has("error"), "sliced: %s" % res.get("error", ""))
	if not res.has("error"):
		_check_clean(res["image"], res["cell"], "pockets")


## A rock thrown far behind a drawing leaves the widest gap in the row; the
## cuts still go between the drawings, near where an even split would fall.
func test_cuts_near_the_even_split() -> void:
	var img := Image.create_empty(900, 600, false, Image.FORMAT_RGBA8)
	img.fill(MAGENTA)
	for r in 2:
		var fy := 280 + r * 300
		for k in 3:
			img.fill_rect(Rect2i(120 + k * 300, fy - 200, 60, 200), BODY)
		img.fill_rect(Rect2i(180, fy - 120, 220, 12), BODY)   # long swords that
		img.fill_rect(Rect2i(480, fy - 120, 220, 12), BODY)   # nearly touch
		img.fill_rect(Rect2i(10, fy - 60, 30, 30), HEAD)      # the rock
	var res := Slicer.slice(img, 3, 2)
	ok(not res.has("error"), "sliced: %s" % res.get("error", ""))
	if not res.has("error"):
		var out: Image = res["image"]
		var cell: Vector2i = res["cell"]
		for r in 2:
			var counts := [[0, 0], [0, 0], [0, 0]]   # [body, rock] per frame
			for k in 3:
				for y in cell.y:
					for x in cell.x:
						var c := out.get_pixel(k * cell.x + x, r * cell.y + y)
						if c.a > 0.5:
							counts[k][1 if c.g > 0.7 else 0] += 1
			ok(counts[0][0] > 100 and counts[0][1] > 50, "row %d: the rock stays with the first drawing %s" % [r, str(counts)])
			eq(counts[1][1] + counts[2][1], 0, "row %d: no rock in the other frames" % r)


## A hovering creature whose lance points up, ahead or down stays where it is
## while the lance moves, and keeps its bobbing.
func test_flyers_are_lined_up_on_their_bodies() -> void:
	var img := Image.create_empty(900, 600, false, Image.FORMAT_RGBA8)
	img.fill(MAGENTA)
	var bob := [0, -20, 0, 0, 0, 0]
	for i in 6:
		var at := Vector2i(100 + (i % 3) * 300, 100 + (i / 3) * 300 + int(bob[i]))
		img.fill_rect(Rect2i(at, Vector2i(80, 80)), BODY)
		if i == 5:   # the lance, down and to the right
			for k in 60:
				img.fill_rect(Rect2i(at + Vector2i(78 + k, 78 + k), Vector2i(8, 8)), HEAD)
	for way in ["fly", "body"]:
		var res := Slicer.slice(img, 3, 2, 256, false, way)
		ok(not res.has("error"), "sliced: %s" % res.get("error", ""))
		if res.has("error"):
			continue
		var out: Image = res["image"]
		var cell: Vector2i = res["cell"]
		var spots: Array = []
		for i in 6:
			var spot := Vector2i(cell.x, cell.y)
			for y in cell.y:
				for x in cell.x:
					var c := out.get_pixel((i % 3) * cell.x + x, (i / 3) * cell.y + y)
					if c.a > 0.5 and c.b > 0.7:
						spot = Vector2i(mini(spot.x, x), mini(spot.y, y))
			spots.append(spot)
		for i in 6:
			ok(absi(spots[i].x - spots[0].x) <= 14, "%s: frame %d stays in place %s" % [way, i, str(spots)])
		if way == "fly":
			ok(absi(spots[5].y - spots[0].y) <= 8, "the lance does not lift the body %s" % str(spots))
			ok(spots[1].y < spots[0].y - 10, "the bobbing is kept %s" % str(spots))


func test_reports_missing_frames() -> void:
	var img := Image.create_empty(300, 300, false, Image.FORMAT_RGBA8)
	img.fill(MAGENTA)
	img.fill_rect(Rect2i(100, 100, 60, 120), BODY)
	ok(Slicer.slice(img, 3, 2).has("error"), "one drawing is not a 3 x 2 sheet")


func test_unit_sheets_in_the_catalog_are_well_formed() -> void:
	var p := Presentation.load_default()
	var sprites = Sprites.new(p)
	for id in p.data["units"]:
		var look: Dictionary = p.data["units"][id]
		if look.has("sheet"):
			ok(look.has("sprite"), "%s: a sheet needs a sprite path" % id)
			ok(look["sheet"] is Array and look["sheet"].size() == 2 and int(look["sheet"][0]) >= 1 and int(look["sheet"][1]) >= 1,
				"%s: sheet is [columns, rows]" % id)
		# Icons are always one frame, whatever the art is.
		var icon: Texture2D = sprites.unit_icon(id, Color.WHITE)
		var grid: Vector2i = sprites.unit_sheet(id)
		var full: Texture2D = sprites.unit_texture(id, Color.WHITE)
		eq(icon.get_width() * grid.x, full.get_width(), "%s: icon is one column" % id)
		eq(icon.get_height() * grid.y, full.get_height(), "%s: icon is one row" % id)


func test_worker_and_easel_sheets_are_well_formed() -> void:
	var p := Presentation.load_default()
	var sprites = Sprites.new(p)
	var looks := {"construction": p.construction(), "lead": p.worker("lead")}
	for id in looks:
		var look: Dictionary = looks[id]
		if look.has("sheet"):
			ok(str(look.get("sprite", "")) != "", "%s: a sheet needs a sprite path" % id)
			ok(look["sheet"] is Array and look["sheet"].size() == 2, "%s: sheet is [columns, rows]" % id)
	for id in looks:
		if id == "construction":
			continue
		var grid: Vector2i = sprites.worker_sheet(id)
		var full: Texture2D = sprites.worker_texture(id, Color.WHITE, Color.RED)
		var icon: Texture2D = sprites.worker_icon(id, Color.WHITE, Color.RED)
		eq(icon.get_width() * grid.x, full.get_width(), "%s: worker icon is one column" % id)
	ok(sprites.easel_texture() == null or sprites.easel_sheet().x >= 1, "easel art is a sheet or absent")


func test_drops_the_picture_code_in_the_corner() -> void:
	var img := _sheet("flat")
	var clean := Slicer.slice(img, 3, 2)
	# Four letters, then a boxed code: both vanish without moving a frame.
	var letters := img.duplicate() as Image
	for k in 4:
		letters.fill_rect(Rect2i(12 + k * 28, 10, 22, 34), Color(0.05, 0.05, 0.05))
	var boxed := img.duplicate() as Image
	boxed.fill_rect(Rect2i(8, 8, 200, 48), Color(1, 1, 1))
	for labelled in [letters, boxed]:
		var res := Slicer.slice(labelled, 3, 2)
		ok(not res.has("error"), "sliced: %s" % res.get("error", ""))
		eq(res["cell"], clean["cell"], "same cell size as without a code")
		ok((res["image"] as Image).get_data() == (clean["image"] as Image).get_data(), "same frames as without a code")


func test_stages_of_a_tower_become_files_of_their_own() -> void:
	var img := Image.create_empty(900, 400, false, Image.FORMAT_RGBA8)
	img.fill(MAGENTA)
	for i in 3:   # three towers on one line: 100, 200 and 300 tall
		img.fill_rect(Rect2i(120 + i * 300, 260 - i * 100, 60, 100 + i * 100), BODY)
	var res := Slicer.slice(img, 3, 1, 300)
	var tall: Array = []
	for least in [0, 60]:
		for s in Slicer.stages(res["image"], res["cell"], least):
			eq(s.get_height(), 300, "every stage is as tall as the cell")
			tall.append(s.get_used_rect().size.y)
	eq(tall, [100, 200, 300, 180, 200, 300], "as drawn, and a tiny one grown to 60 percent")


func test_the_masterpiece_is_painted_in_the_team_color() -> void:
	var sprites := Sprites.new(Presentation.load_default())
	var colors := [Color.RED, Color.BLUE, Color.YELLOW]
	var seen: Array = []
	for c in colors:
		var img := sprites.stronghold_texture(c).get_image()
		var hits := 0
		for y in range(0, img.get_height(), 8):
			for x in range(0, img.get_width(), 8):
				var p := img.get_pixel(x, y)
				if p.a > 0.9 and p.s > 0.9 and absf(p.h - c.h) < 0.02 and p.v > 0.7:
					hits += 1
		seen.append(hits)
	ok(seen.all(func(n): return n > 200), "each swirl has its team's color: %s" % [seen])
