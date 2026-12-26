## Art studio: drawings, tags, the animation sheet cut from them, saving,
## and what the host accepts from other players.
extends "res://tests/test_base.gd"

const Drawing := preload("res://src/art/drawing.gd")
const Puppet := preload("res://src/art/puppet.gd")
const Parts := preload("res://src/art/parts.gd")
const Projectiles := preload("res://src/art/projectiles.gd")
const Presentation := preload("res://src/ui/presentation.gd")
const Shapes := preload("res://src/art/shapes.gd")
const DrawingFile := preload("res://src/art/drawing_file.gd")
const Library := preload("res://src/art/drawing_library.gd")
const DrawCanvas := preload("res://src/ui/draw_canvas.gd")
const Sprites := preload("res://src/ui/sprites.gd")
const ArtStudio := preload("res://src/ui/art_studio.gd")
const NetSession := preload("res://src/net/net_session.gd")
const ROOT := "user://test_studio"
const DIR := ROOT + "/mine"


func _cell(baked: Dictionary, f: int) -> Image:
	var c: Vector2i = baked["sheet"].get_size() / Vector2i(Puppet.COLS, Puppet.ROWS)
	return baked["sheet"].get_region(Rect2i(Vector2i(f % 3, f / 3) * c, c))


func test_strokes_take_the_picked_part() -> void:
	var d := Drawing.new()
	ok(d.is_empty(), "a new drawing is blank")
	d.stroke(Vector2(50, 50), Vector2(80, 50), 6, Color.RED, Drawing.HANDS)
	d.stroke(Vector2(50, 90), Vector2(80, 90), 6, Color.RED, Drawing.LEGS)
	eq(d.part_at(Vector2i(60, 50)), Drawing.HANDS, "hand stroke")
	eq(d.part_at(Vector2i(60, 90)), Drawing.LEGS, "leg stroke")
	d.tag_stroke(Vector2(60, 50), Vector2(60, 50), 4, Drawing.BODY)
	eq(d.part_at(Vector2i(60, 50)), Drawing.BODY, "retagged")
	ok(d.art.get_pixel(60, 50).is_equal_approx(Color.RED), "tagging keeps the picture")
	d.erase(Vector2(60, 90), Vector2(60, 90), 4)
	eq(d.art.get_pixel(60, 90).a, 0.0, "erased")
	d.stroke(Vector2(-40, 300), Vector2(400, -20), 20, Color.RED, Drawing.BODY)   # off the paper: no crash


func test_fill_stays_inside_the_outline() -> void:
	var d := Drawing.new()
	d.stroke(Vector2(100, 100), Vector2(100, 100), 40, Color.BLACK, Drawing.BODY)
	d.erase(Vector2(100, 100), Vector2(100, 100), 30)
	d.fill(Vector2i(100, 100), Color.GREEN, Drawing.HANDS)
	ok(d.art.get_pixel(110, 90).is_equal_approx(Color.GREEN), "inside is filled")
	eq(d.art.get_pixel(5, 5).a, 0.0, "outside is not")
	eq(d.part_at(Vector2i(110, 90)), Drawing.BODY, "the fill joins its outline")
	d.tag_fill(Vector2i(110, 90), Drawing.LEGS)
	eq(d.part_at(Vector2i(90, 110)), Drawing.LEGS, "tag a color")
	eq(d.part_at(Vector2i(100, 65)), Drawing.LEGS, "the outline comes along")
	d.fill(Vector2i(110, 90), Color.BLUE, Drawing.HANDS)
	eq(d.part_at(Vector2i(110, 90)), Drawing.LEGS, "a new color keeps the part")
	d.tag_fill(Vector2i(5, 5), Drawing.LEGS)
	eq(d.part_at(Vector2i(5, 5)), Drawing.BODY, "empty paper is not tagged")
	d.fill(Vector2i(-1, 900), Color.RED, Drawing.BODY)


func test_bytes_round_trip_and_garbage_is_refused() -> void:
	var d: RefCounted = Drawing.example()
	var bytes: PackedByteArray = d.to_bytes()
	ok(bytes.size() < Drawing.MAX_BYTES / 4, "a drawing is small (%d bytes)" % bytes.size())
	var back: RefCounted = Drawing.from_bytes(bytes)
	eq(back.snapshot(), d.snapshot(), "same pixels and tags")
	eq(Drawing.from_bytes(PackedByteArray()), null, "nothing")
	eq(Drawing.from_bytes("not a drawing at all".to_utf8_buffer()), null, "text")
	var small := PackedByteArray()
	small.resize(100)
	eq(Drawing.from_bytes(small.compress(FileAccess.COMPRESSION_ZSTD)), null, "wrong size")


## A body and a leg, both hollow, filled in the wrong parts as builds up to
## 0.5.48 let you: the fills must go with their outlines.
func test_old_fills_join_their_outlines() -> void:
	var d := Drawing.new()
	d.stroke(Vector2(128, 90), Vector2(128, 90), 60, Color.BLACK, Drawing.BODY)
	d.stroke(Vector2(128, 90), Vector2(128, 90), 50, Color.RED, Drawing.HANDS)
	d.stroke(Vector2(105, 100), Vector2(150, 100), 5, Color.BLACK, Drawing.BODY)   # a mouth
	d.stroke(Vector2(128, 195), Vector2(128, 195), 45, Color.BLACK, Drawing.LEGS)
	d.stroke(Vector2(128, 195), Vector2(128, 195), 37, Color.BLUE, Drawing.BODY)
	d.stroke(Vector2(70, 90), Vector2(20, 60), 6, Color.BLACK, Drawing.HANDS)
	d.stroke(Vector2(120, 60), Vector2(135, 60), 6, Color.GREEN, Drawing.HANDS)   # drawn on the body
	var parts: PackedByteArray = d.tags.get_data()
	Parts.mend(d.art.get_data().to_int32_array(), parts)
	var at := func(x, y): return parts[y * Drawing.SIZE + x]
	eq(at.call(128, 120), Drawing.BODY, "the body's fill")
	eq(at.call(128, 100), Drawing.BODY, "the mouth")
	eq(at.call(128, 195), Drawing.LEGS, "the leg's fill")
	eq(at.call(30, 66), Drawing.HANDS, "the arm")
	eq(at.call(128, 60), Drawing.HANDS, "a hand drawn on top is no fill")


func test_boots_tagged_by_color_take_their_outline() -> void:
	var d := Drawing.new()
	for x in [90, 160]:
		d.stroke(Vector2(x, 200), Vector2(x, 200), 30, Color.BLACK, Drawing.BODY)
	d.stroke(Vector2(125, 110), Vector2(125, 110), 75, Color.BLACK, Drawing.BODY)
	d.stroke(Vector2(125, 110), Vector2(125, 110), 67, Color.RED, Drawing.BODY)
	for x in [90, 160]:
		d.stroke(Vector2(x, 205), Vector2(x, 205), 18, Color.BLUE, Drawing.LEGS)
	var parts: PackedByteArray = d.tags.get_data()
	Parts.mend(d.art.get_data().to_int32_array(), parts)
	eq(parts[205 * Drawing.SIZE + 90], Drawing.LEGS, "the boot stays a leg")
	eq(parts[226 * Drawing.SIZE + 90], Drawing.LEGS, "with the line around it")
	eq(parts[40 * Drawing.SIZE + 125], Drawing.BODY, "but not the line up at the head")


func test_every_walk_and_attack_moves_and_stands() -> void:
	eq(Puppet.WALKS.keys(), Drawing.WALKS, "walks")
	eq(Puppet.ATTACKS.keys(), Drawing.ATTACKS, "attacks")
	var d: RefCounted = Drawing.example()
	var sheets := []
	for i in Drawing.WALKS.size():
		d.walk = Drawing.WALKS[i]
		d.attack = Drawing.ATTACKS[mini(i, Drawing.ATTACKS.size() - 1)]
		var back: RefCounted = Drawing.from_bytes(d.to_bytes())
		eq([back.walk, back.attack], [d.walk, d.attack], "the choice is saved and sent")
		eq(d.copy().walk, d.walk, "and copied")
		var baked := Puppet.bake(d)
		ok(_cell(baked, 0).get_data() != _cell(baked, 2).get_data(), "%s moves" % d.walk)
		ok(_cell(baked, 3).get_data() != _cell(baked, 4).get_data(), "%s moves" % d.attack)
		var foot := _cell(baked, 4).get_used_rect().end.y
		ok(absi(foot - _cell(baked, 4).get_height()) <= 8, "%s hits standing on the ground" % d.attack)
		ok(not sheets.has(baked["sheet"].get_data()), "%s looks like no other" % d.walk)
		sheets.append(baked["sheet"].get_data())
	var raw: PackedByteArray = d.art.get_data() + d.tags.get_data() + PackedByteArray([99, 200])
	var odd: RefCounted = Drawing.from_bytes(raw.compress(FileAccess.COMPRESSION_ZSTD))
	eq([odd.walk, odd.attack], ["step", "swing"], "unknown choices fall back")


func test_legs_step_and_hands_strike() -> void:
	var baked := Puppet.bake(Drawing.example())
	var still := _cell(baked, 1)
	for f in [0, 2, 3, 4, 5]:
		ok(_cell(baked, f).get_data() != still.get_data(), "frame %d moves" % f)
	ok(_cell(baked, 0).get_data() != _cell(baked, 2).get_data(), "the two steps differ")
	# Every frame stands on the same ground line, within a few pixels.
	for f in 6:
		var foot := _cell(baked, f).get_used_rect().end.y
		ok(absi(foot - still.get_height()) <= 8, "frame %d stands on the ground (%d of %d)" % [f, foot, still.get_height()])
	ok(_cell(baked, 4).get_used_rect().end.x > still.get_used_rect().end.x, "the hit reaches forward")
	ok(float(baked["scale"]) >= 1.0 and float(baked["scale"]) < 1.6, "size on the field")


func test_untagged_and_blank_drawings() -> void:
	eq(Puppet.bake(Drawing.new()), {}, "blank paper has no sheet")
	var blob := Drawing.new()
	blob.stroke(Vector2(100, 100), Vector2(150, 100), 30, Color.RED, Drawing.BODY)
	var baked := Puppet.bake(blob)
	ok(_cell(baked, 0).get_data() != _cell(baked, 1).get_data(), "a blob hops")
	for part in [Drawing.HANDS, Drawing.LEGS]:
		var only := Drawing.new()
		only.stroke(Vector2(10, 10), Vector2(240, 250), 3, Color.RED, part)
		ok(not Puppet.bake(only).is_empty(), "a drawing of only part %d works" % part)
	var dot := Drawing.new()
	dot.stroke(Vector2(3, 3), Vector2(3, 3), 1, Color.RED, Drawing.LEGS)
	ok(not Puppet.bake(dot).is_empty(), "so does a dot")


func test_trousers_split_into_two_legs() -> void:
	var d := Drawing.new()
	d.stroke(Vector2(100, 150), Vector2(140, 150), 8, Color.BLUE, Drawing.LEGS)
	d.stroke(Vector2(100, 150), Vector2(95, 220), 8, Color.BLUE, Drawing.LEGS)
	d.stroke(Vector2(140, 150), Vector2(145, 220), 8, Color.BLUE, Drawing.LEGS)
	var groups := Puppet._groups(d.tags.get_data(), Drawing.LEGS)
	eq(groups.size(), 1, "one connected piece")
	eq(Puppet._split_legs(groups[0]).size(), 2, "two legs")


func test_shapes_fill_their_outline() -> void:
	for s in Shapes.LIST:
		for edge in [0.0, 6.0]:
			var d := Drawing.new()
			d.shape(Shapes.outline(s[0], Vector2(128, 128), 50.0), edge, Color.RED, Drawing.HANDS)
			var used: Rect2i = d.art.get_used_rect()
			ok(absi(maxi(used.size.x, used.size.y) - 100 - int(edge)) <= 4, "%s is as big as asked (%s)" % [s[1], used])
			var painted := 0
			for y in Drawing.SIZE:
				for x in Drawing.SIZE:
					if d.art.get_pixel(x, y).a > 0.5:
						painted += 1
			eq(d.tags.get_data().count(Drawing.HANDS), painted, "%s takes the part" % s[1])
	var ring := Drawing.new()
	ring.shape(Shapes.outline("circle", Vector2(128, 128), 50.0), 6.0, Color.RED, Drawing.BODY)
	ring.fill(Vector2i(128, 128), Color.BLUE, Drawing.BODY)
	eq(ring.art.get_pixel(5, 5).a, 0.0, "an outline holds a fill")
	ring.shape(Shapes.outline("star", Vector2(-20, 250), 80.0, 1.0), 0.0, Color.RED, Drawing.BODY)   # over the edge: no crash


func test_canvas_lines_shapes_and_color_picker() -> void:
	var c = DrawCanvas.new()
	var d := Drawing.new()
	c.open(d)
	c.color = Color.RED
	c.tool = "line"
	c._press(Vector2(50, 50))
	c._drag(Vector2(80, 90))
	c._drag(Vector2(100, 53), true)
	ok(d.is_empty(), "a line lands when the button is let go")
	c._release()
	ok(d.art.get_pixel(75, 50).a > 0.5 and d.art.get_pixel(99, 50).a > 0.5, "straight and level with Shift")
	c.undo()
	ok(d.is_empty(), "one undo step")
	c.tool = "shape"
	c.shape = "square"
	c.radius = 5.0
	c._press(Vector2(60, 60))
	c._release()
	var small: int = d.art.get_used_rect().size.x
	c.undo()
	c.radius = 12.0
	c.symmetry = true
	c._press(Vector2(60, 60))
	c._release()
	ok(d.art.get_pixel(60, 60).a > 0.5 and d.art.get_pixel(196, 60).a > 0.5, "symmetry draws both sides")
	ok(d.art.get_used_rect().position.x < 60 - small / 2, "a bigger brush makes a bigger shape")
	var steps: int = c._undo.size()
	c._press(Vector2(-900, 60))
	c._release()
	eq(c._undo.size(), steps, "a miss is no undo step")
	c._press(Vector2(128, 200))
	c.tool = "brush"
	c.show_tool()
	c._release()
	eq(d.art.get_pixel(128, 200).a, 0.0, "changing tools drops the shape")
	var got: Array = []
	c.color_picked.connect(func(x, second): got.append([x, second]))
	c.tool = "pick"
	c._press(Vector2(60, 60))
	c._press(Vector2(128, 200))
	eq(got, [[Color.RED, false]], "picks paint, not bare paper")
	c.free()


func test_each_mouse_button_has_its_color() -> void:
	var c = DrawCanvas.new()
	c.size = Vector2(256, 256)
	var d := Drawing.new()
	c.open(d)
	c.color = Color.RED
	c.color2 = Color.BLUE
	var click := func(button: int, down: bool, at: Vector2):
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.pressed = down
		e.position = at
		c._gui_input(e)
	for tool in ["brush", "line", "shape", "fill"]:
		d.wipe()
		c.tool = tool
		click.call(MOUSE_BUTTON_RIGHT, true, Vector2(60, 60))
		click.call(MOUSE_BUTTON_LEFT, true, Vector2(150, 150))   # ignored: the right one draws
		click.call(MOUSE_BUTTON_LEFT, false, Vector2(150, 150))
		click.call(MOUSE_BUTTON_RIGHT, false, Vector2(60, 60))
		eq(d.art.get_pixel(60, 60), Color.BLUE, "right click, %s" % tool)
		click.call(MOUSE_BUTTON_LEFT, true, Vector2(60, 60))
		click.call(MOUSE_BUTTON_LEFT, false, Vector2(60, 60))
		eq(d.art.get_pixel(60, 60), Color.RED, "left click, %s" % tool)
	c.free()


func test_canvas_undo_and_redo() -> void:
	var c = DrawCanvas.new()
	var d := Drawing.new()
	c.open(d)
	c._press(Vector2(50, 50))
	c._drag(Vector2(90, 50))
	c._release()
	ok(not d.is_empty(), "drew")
	c.undo()
	ok(d.is_empty(), "undone")
	c.redo()
	ok(not d.is_empty(), "redone")
	c.undo()
	c.undo()
	ok(d.is_empty(), "undo past the start does nothing")
	c.free()


func _clean() -> void:
	for d in [ROOT + "/drawings/moved", ROOT + "/drawings", ROOT + "/away", DIR, ROOT]:
		if DirAccess.dir_exists_absolute(d):
			for f in DirAccess.get_files_at(d):
				DirAccess.remove_absolute("%s/%s" % [d, f])
			DirAccess.remove_absolute(d)


func _put_file(path: String, bytes: PackedByteArray) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


func _files() -> Array:
	var out := Array(DirAccess.get_files_at(DIR))
	out.sort()
	return out


func test_drawing_files_are_real_pictures() -> void:
	var d := Drawing.example()
	d.walk = "hop"
	var file := DrawingFile.encode(d, {"id": "7"})
	var pic := Image.new()
	eq(pic.load_png_from_buffer(file), OK, "any program can show it")
	eq(pic.get_data(), d.art.get_data(), "and sees the drawing")
	var info := DrawingFile.info_of(file)
	eq(info["id"], "7", "extra keys")
	var back := DrawingFile.drawing_of(info)
	eq(back.to_bytes(), d.to_bytes(), "picture, parts and moves come back")
	eq(back.name, "Sir Scribble", "and the name")
	# Our chunk, as the PNG rules want it: size, name, body, checksum.
	var size := DrawingFile._u32(file, 33)
	var crc := 0xFFFFFFFF
	for i in range(37, 41 + size):
		crc ^= file[i]
		for bit in 8:
			crc = (crc >> 1) ^ (0xEDB88320 if crc & 1 else 0)
	eq(DrawingFile._u32(file, 41 + size), crc ^ 0xFFFFFFFF, "checksum")
	# Files nobody should trust.
	for bad in [PackedByteArray(), file.slice(0, 20), file.slice(0, 60), "hello, I am no picture at all, sorry".to_utf8_buffer()]:
		eq(DrawingFile.info_of(bad), {}, "no drawing in it")
	eq(DrawingFile.drawing_of({"data": "AAAA"}), null, "broken drawing")
	var huge := file.duplicate()
	huge[16] = 0x7F
	eq(DrawingFile.picture(huge), null, "a picture that claims to be huge")


func test_ordinary_pictures_become_drawings() -> void:
	var pic := Image.create(1024, 512, false, Image.FORMAT_RGBA8)
	pic.fill_rect(Rect2i(0, 0, 512, 512), Color.RED)
	pic.fill_rect(Rect2i(512, 0, 512, 512), Color(0, 0, 1, 0.2))
	var d := DrawingFile.picture(pic.save_png_to_buffer())
	eq(d.art.get_size(), Vector2i(256, 256), "fits the paper")
	eq(d.art.get_pixel(60, 128), Color.RED, "in the middle")
	eq(d.art.get_pixel(60, 40).a, 0.0, "nothing above it")
	eq(d.art.get_pixel(200, 128).a, 0.0, "faint paint is no paint")
	eq(d.part_at(Vector2i(60, 128)), Drawing.BODY, "all body")
	pic.fill(Color(0, 0, 0, 0))
	eq(DrawingFile.picture(pic.save_png_to_buffer()), null, "an empty picture is none")


func test_files_are_called_after_their_drawing() -> void:
	_clean()
	var lib := Library.new(DIR, ROOT)
	var a: Dictionary = lib.add(Drawing.example())
	a["drawing"].name = "Bob: the \"Great\"?"
	lib.save(a)
	eq(_files(), ["Bob_ the _Great__.png"], "no letters Windows refuses")
	a["drawing"].name = "Bob"
	lib.save(a)
	eq(_files(), ["Bob.png"], "the file follows a new name")
	var b: Dictionary = lib.add(a["drawing"].copy())
	lib.save(b)
	eq(_files(), ["Bob 2.png", "Bob.png"], "two Bobs")
	eq(Library._stem("con"), "con_", "a device name")
	eq(Library._stem(" ../..\n"), "_", "no way out of the folder")
	eq(Library._stem(""), "Drawing", "nameless")
	_clean()


func test_players_may_move_files_around() -> void:
	_clean()
	var lib := Library.new(DIR, ROOT)
	var a: Dictionary = lib.add(Drawing.example())
	a["drawing"].name = "Bob"
	lib.save(a)
	lib.put("custom_tank_1", a)
	var bytes := FileAccess.get_file_as_bytes(DIR + "/Bob.png")
	_put_file(DIR + "/Bob - Copy.png", bytes)
	_put_file(DIR + "/holiday.png", Image.create(8, 8, false, Image.FORMAT_RGBA8).save_png_to_buffer())
	lib.scan()
	eq(lib.items.size(), 2, "a copy turns up, a photo does not")
	var again := Library.new(DIR, ROOT)
	eq(again.items.map(func(it): return it["id"]), lib.items.map(func(it): return it["id"]), "with the same id every time")
	eq(again.find(a["id"])["path"], DIR + "/Bob.png", "the original stays the family's")
	DirAccess.rename_absolute(DIR + "/Bob.png", DIR + "/Robert.png")
	again.scan()
	eq(again.items.size(), 2, "renaming a file makes no new drawing")
	eq(again.find(a["id"])["path"], DIR + "/Robert.png", "it is followed")
	eq(FileAccess.get_file_as_bytes(DIR + "/Robert.png"), bytes, "loading changes nothing")
	_clean()


func test_save_as_and_load() -> void:
	_clean()
	var lib := Library.new(DIR, ROOT)
	var a: Dictionary = lib.add(Drawing.example())
	a["drawing"].name = ""
	lib.save(a)
	eq(_files(), ["Drawing.png"], "saves itself without a name")
	eq(lib.save_as(a, DIR + "/Bob")["id"], a["id"], "naming it keeps it")
	eq(_files(), ["Bob.png"], "one file")
	eq(a["drawing"].name, "Bob", "named")
	var b: Dictionary = lib.save_as(a, DIR + "/Rob.png")
	ok(b["id"] != a["id"] and b["drawing"] != a["drawing"], "another name is another drawing")
	eq(_files(), ["Bob.png", "Rob.png"], "both kept")
	b["drawing"].wipe()
	b["drawing"].stroke(Vector2(9, 9), Vector2(90, 90), 9, Color.RED, Drawing.LEGS)
	eq(lib.save_as(b, DIR + "/Bob.png")["id"], a["id"], "over another drawing")
	eq(a["drawing"].to_bytes(), b["drawing"].to_bytes(), "replaces it")
	eq(a["drawing"].name, "Bob", "under its own name")
	DirAccess.make_dir_recursive_absolute(ROOT + "/away")
	eq(lib.save_as(a, ROOT + "/away/gift.png")["id"], a["id"], "elsewhere is only a copy")
	eq(lib.items.size(), 2, "not a drawing of its own")
	eq(lib.save_as(a, ROOT + "/nowhere/gift.png"), {}, "a place that is not there")
	eq(lib.open_file(DIR + "/Bob.png")["id"], a["id"], "loading my own opens it")
	var gift: Dictionary = lib.open_file(ROOT + "/away/gift.png")
	ok(gift["id"] != a["id"], "loading from elsewhere is a new one")
	eq(gift["drawing"].to_bytes(), a["drawing"].to_bytes(), "with its parts")
	eq(_files(), ["Bob 2.png", "Bob.png", "Rob.png"], "kept in the folder")
	_put_file(DIR + "/photo.png", Drawing.example().art.save_png_to_buffer())
	var photo: Dictionary = lib.open_file(DIR + "/photo.png")
	eq(photo["path"], DIR + "/photo 2.png", "a picture is never overwritten")
	eq(lib.open_file(ROOT + "/my_family.json"), {}, "not a picture")
	_clean()


func test_drawings_of_older_builds_move_in() -> void:
	_clean()
	var d := Drawing.example()
	d.attack = "slam"
	_put_file(ROOT + "/drawings/123.json", JSON.stringify({"version": 1, "name": "Dongus", "stats": 4,
		"data": Marshalls.raw_to_base64(d.to_bytes())}).to_utf8_buffer())
	_put_file(ROOT + "/drawings/9.json", "{\"data\": \"AAAA\"}".to_utf8_buffer())
	_put_file(ROOT + "/my_family.json", "{\"name\": \"Us\", \"slots\": {\"custom_dps_1\": \"123\"}}".to_utf8_buffer())
	for time in 2:
		var lib := Library.new(DIR, ROOT)
		eq(lib.items.size(), 1, "moved in once")
		eq(_files(), ["Dongus.png"], "as a picture")
		eq(lib.find(lib.slots["custom_dps_1"])["drawing"].to_bytes(), d.to_bytes(), "still in the family, parts and moves too")
		eq(int(lib.items[0]["file"]["stats"]), 4, "unknown keys come along")
	ok(FileAccess.file_exists(ROOT + "/drawings/moved/123.json"), "the old file is set aside")
	ok(FileAccess.file_exists(ROOT + "/drawings/9.json"), "a broken one is left alone")
	# Where the documents can't be used the old place is the folder itself.
	DirAccess.rename_absolute(ROOT + "/drawings/moved/123.json", ROOT + "/drawings/123.json")
	eq(Library.new(ROOT + "/drawings", ROOT).items.size(), 1, "converted in place")
	DirAccess.remove_absolute(DIR + "/Dongus.png")
	eq(Library.new(DIR, ROOT).find("123")["drawing"].to_bytes(), d.to_bytes(), "and out again once they can")
	_clean()


func test_library_saves_drawings_and_the_family() -> void:
	_clean()
	var lib := Library.new(DIR, ROOT)
	var a: Dictionary = lib.add(Drawing.example())
	var b: Dictionary = lib.add(Drawing.example())
	ok(a["id"] != b["id"], "ids differ")
	a["file"]["stats"] = {"hp": 5}   # a later build's key
	a["file"]["troops"] = ["scout"]   # what 0.5.41 wrote
	lib.save(a)
	lib.save(b)
	lib.family_names["custom"] = "The Doodles"
	lib.put("custom_tank_1", a)
	lib.put("custom_dps_1", b)
	var again := Library.new(DIR, ROOT)
	eq(again.items.size(), 2, "both reload")
	eq(again.family_names["custom"], "The Doodles", "so does the family")
	eq(again.slots, {"custom_tank_1": a["id"], "custom_dps_1": b["id"]}, "and who is who")
	eq(again.find(a["id"])["drawing"].name, "Sir Scribble", "name")
	again.save(again.find(a["id"]))
	var file: Dictionary = Library.new(DIR, ROOT).find(a["id"])["file"]
	eq(int(file["stats"]["hp"]), 5, "unknown keys survive")
	ok(not file.has("troops"), "other families' troops are forgotten")
	again.put("custom_tank_1", {})
	ok(not again.in_family(again.find(a["id"])), "taken out")
	again.remove(again.find(b["id"]))
	eq(Library.new(DIR, ROOT).slots, {}, "a deleted drawing leaves the family")
	for path in [DIR + "/9.png", ROOT + "/my_family.json"]:
		var broken := FileAccess.open(path, FileAccess.WRITE)
		broken.store_string("{\"data\": \"AAAA\"}" if path.contains("9.png") else "[1")
		broken.close()
	var last := Library.new(DIR, ROOT)
	eq(last.items.size(), 1, "a broken file is skipped")
	ok(FileAccess.file_exists(DIR + "/9.png"), "and left alone")
	eq(last.slots, {}, "a broken family starts over")
	ok(Array(DirAccess.get_files_at(ROOT)).any(func(f): return f.contains("unreadable")), "and the old file is kept aside")
	_clean()


func test_empty_stages_borrow_a_drawing() -> void:
	var lib := Library.new()
	var bob: Dictionary = lib.add(Drawing.example())
	bob["drawing"].name = "Bob"
	var lines: Array = catalog().drawn_lines(["custom"])
	eq(lines.size(), 6, "tank, support, DPS, siege, two heroes")
	eq(lines[3]["units"].size(), 4, "four creatures, and no paid giant (Mike, Dec 26)")
	eq(lib.looks(lines), [], "nothing drawn, nothing sent")
	lib.put("custom_tank_2", bob)
	var tank: Array = lines[0]["units"]
	eq(lib.shown_slot(tank, "custom_tank_1"), "custom_tank_2", "the first stage looks ahead")
	eq(lib.shown_slot(tank, "custom_tank_prime"), "custom_tank_2", "later ones look back")
	eq(lib.shown_slot(lines[1]["units"], "custom_support_1"), "", "lines do not share")
	var looks := lib.looks(lines)
	eq(looks.size(), 1, "one drawing")
	eq(looks[0]["units"], tank, "for the whole line")
	eq(looks[0]["names"], ["Bob", "Bob II", "Bob III", "Bob IV"], "it grows up")
	lib.put("custom_tank_3", lib.add(Drawing.new()))
	eq(lib.shown_slot(tank, "custom_tank_3"), "custom_tank_2", "blank paper counts as empty")
	lib.put("custom_dps_1", bob)
	lib.empty_line(tank)
	eq(lib.slots, {"custom_dps_1": bob["id"]}, "only the emptied line loses its drawings")
	eq(lib.items.size(), 2, "which are kept")


func test_a_tier_can_start_from_the_one_before() -> void:
	var lib := Library.new()
	var tank: Array = catalog().drawn_lines()[0]["units"]
	var bob: Dictionary = lib.add(Drawing.example())
	bob["drawing"].name = "Bob"
	lib.put(tank[0], bob)
	eq(lib.earlier(tank, 0), {}, "nothing before the first tier")
	eq(lib.earlier(tank, 3)["id"], bob["id"], "empty tiers are skipped")
	var next: Dictionary = lib.add(bob["drawing"].copy())
	lib.put(tank[1], next)
	eq(lib.earlier(tank, 2)["id"], next["id"], "the nearest one counts")
	var before: PackedByteArray = bob["drawing"].to_bytes()
	next["drawing"].stroke(Vector2(5, 5), Vector2(40, 5), 6, Color.RED, Drawing.HANDS)
	eq(bob["drawing"].to_bytes(), before, "drawing on the copy leaves the original alone")
	var names := {}
	for l in lib.looks(catalog().drawn_lines()):
		for i in l["units"].size():
			names[l["units"][i]] = l["names"][i]
	eq(tank.map(func(u): return names[u]), ["Bob", "Bob II", "Bob III", "Bob IV"], "copies still count up")


func test_every_unit_has_its_own_name() -> void:
	_clean()
	var lib := Library.new(DIR, ROOT)
	var lines: Array = catalog().drawn_lines(["custom"])
	var tank: Array = lines[0]["units"]
	var dps: Array = lines[2]["units"]
	var bob: Dictionary = lib.add(Drawing.example())
	bob["drawing"].name = "Bob"
	lib.save(bob)
	lib.put(tank[0], bob)
	lib.put(dps[0], bob)
	lib.name_unit(dps[0], " Archie ")
	eq(lib.names(tank)[tank[0]], "Bob", "naming one unit leaves another with the same drawing alone")
	eq(lib.names(dps).values(), ["Archie", "Archie II", "Archie III", "Archie IV"], "tiers without a name follow")
	lib.name_unit(dps[1], "Archie II")
	eq(lib.names(dps).values(), ["Archie", "Archie II", "Archie III", "Archie IV"], "and go on counting")
	lib.name_unit(dps[0], "Rex")
	eq(lib.names(dps)[dps[1]], "Archie II", "renaming a tier keeps the others' names")
	eq(Library.new(DIR, ROOT).names(dps), lib.names(dps), "names are saved")
	lib.name_unit(dps[0], "")
	eq(lib.names(dps)[dps[0]], "Bob", "without a name it uses its drawing's")
	lib.empty_line(dps)
	eq(lib.unit_names, {}, "emptied tiers lose their names")
	lib.name_unit(tank[0], "Rob")
	eq(bob["drawing"].name, "Rob", "a drawing with one use is named along")
	eq(lib._next_name("Henry V", []), "Henry V", "a name may end in a number")
	_clean()


func test_redressing_keeps_the_old_picture_until_the_new_one() -> void:
	var sprites := Sprites.new(null)
	var baked := Puppet.bake(Drawing.example())
	sprites.set_skin(-1, ["custom_dps_1", "custom_dps_2"], baked)
	sprites.set_skin(4, ["custom_dps_2"], baked)
	var icon := sprites.unit_icon("custom_dps_1", Color.RED)
	sprites.keep_skins(-1, ["custom_dps_1"])
	eq(sprites.unit_icon("custom_dps_1", Color.RED), icon, "no placeholder in between")
	ok(sprites._skin("custom_dps_2", -1).is_empty(), "a troop taken out loses it")
	ok(not sprites._skin("custom_dps_2", 4).is_empty(), "other seats are left alone")


func test_host_limits_what_a_seat_may_send() -> void:
	var net = NetSession.new()
	net.catalog = catalog()
	net._settings = {"seed": 1}
	var got: Array = []
	net.art_received.connect(func(seat, units, names, _data): got.append([seat, units, names]))
	var data: PackedByteArray = Drawing.example().to_bytes()
	var tank := ["custom_tank_1"]
	net._accept_art(4, tank, ["Bob"], data)
	net._accept_art(4, tank, ["Bob"], data)
	eq(got, [[4, tank, ["Bob"]]], "shown once")
	net._accept_art(4, ["scout"], ["Bob"], data)
	eq(got.size(), 1, "other families keep their own look")
	net._accept_art(4, ["no_such_troop"], ["Bob"], data)
	net._accept_art(4, [], [], data)
	net._accept_art(4, [7], ["Bob"], data)
	net._accept_art(4, tank, [], data)
	net._accept_art(4, tank, [7], data)
	net._accept_art(4, tank, ["x".repeat(200)], data)
	net._accept_art(4, tank, ["two\nlines"], data)
	net._accept_art(4, ["merchant"], ["Bob"], data)
	var big := PackedByteArray()
	big.resize(Drawing.MAX_BYTES + 1)
	net._accept_art(4, tank, ["Bob"], big)
	eq(got.size(), 1, "bad units, bad names and oversized drawings are dropped")
	for i in NetSession.ART_MAX_DRAWINGS + 5:
		var other := data.duplicate()
		other.append(i)
		net._accept_art(4, ["custom_dps_1"], ["Bob"], other)
	eq(net._seat_art[4].size(), NetSession.ART_MAX_DRAWINGS, "a seat has a limit")
	net.free()


# --- projectiles -------------------------------------------------------------------

func _arrow_paper() -> Image:
	var d := Drawing.new()
	d.stroke(Vector2(68, 128), Vector2(188, 128), 10, Color.RED, Drawing.BODY)
	return d.art


func test_projectile_travels_with_the_drawing() -> void:
	var d := Drawing.example()
	var plain: PackedByteArray = d.to_bytes()
	eq(Drawing.from_bytes(plain).shot, "bolt", "without a choice")
	d.shot = "fireball"
	var back := Drawing.from_bytes(d.to_bytes())
	eq([back.shot, back.shot_art, back.walk], ["fireball", null, "step"], "a ready-made one")
	d.shot = "drawn"
	d.shot_art = _arrow_paper()
	d.shot_spin = true
	for it in [Drawing.from_bytes(d.to_bytes()), d.copy(), DrawingFile.drawing_of(DrawingFile.info_of(DrawingFile.encode(d, {})))]:
		eq([it.shot, it.shot_spin], ["drawn", true], "choice and spin")
		eq(it.shot_art.get_data(), d.shot_art.get_data(), "its own picture")
		eq(it.art.get_data(), d.art.get_data(), "the creature is untouched")
	ok(d.to_bytes().size() < Drawing.MAX_BYTES, "small enough to send")
	var raw: PackedByteArray = Drawing.example().art.get_data() + Drawing.example().tags.get_data()
	var odd := Drawing.from_bytes((raw + PackedByteArray([0, 0, 200, 9])).compress(FileAccess.COMPRESSION_ZSTD))
	eq([odd.shot, odd.shot_spin], ["bolt", false], "unknown projectiles become bolts")
	eq(Drawing.from_bytes((raw + PackedByteArray([0, 0, 1, 1, 7])).compress(FileAccess.COMPRESSION_ZSTD)), null, "half a projectile is refused")


func test_every_projectile_has_a_look() -> void:
	var p := Presentation.load_default()
	var sprites := Sprites.new(p)
	for id in Drawing.SHOTS:
		ok(str(p.projectile(id).get("name", "")) != "", "%s has a name" % id)
		if id in ["bolt", "drawn"]:
			continue
		var look: Dictionary = sprites.shot_look({"id": id})
		ok(look["size"] > 0.0 and look["size"] <= Projectiles.MAX_TILES, "%s size" % id)
		eq(maxi(look["tex"].get_width(), look["tex"].get_height()), Projectiles.OUT, "%s picture" % id)
	eq(p.data["projectiles"].keys().filter(func(id): return not id.begins_with("_") and not id in Drawing.SHOTS), [], "all can be picked")


func test_only_that_seat_shoots_the_drawn_projectile() -> void:
	var sprites := Sprites.new(Presentation.load_default())
	var d := Drawing.example()
	d.shot = "drawn"
	eq(Puppet.bake(d)["shot"], {"id": "bolt"}, "an empty projectile paper shoots bolts")
	d.shot_art = _arrow_paper()
	sprites.set_skin(4, ["custom_dps_1"], Puppet.bake(d))
	var look: Dictionary = sprites.shot("custom_dps_1", 4)
	ok(look["tex"].get_width() > look["tex"].get_height() * 5, "cut to its paint")
	ok(absf(look["size"] - 140.0 / 256.0 * Projectiles.PAPER_TILES) < 0.02, "as long as on its paper")
	eq(sprites.shot("custom_dps_1", 0), {}, "other seats keep the bolt")
	eq(sprites.shot("scout", 4), {}, "and so do other troops")


# --- stat points -------------------------------------------------------------------

const GLASS := {"health": 0, "damage": 4, "attack_speed": 5, "range": 3}


func test_stat_points_are_cleaned() -> void:
	var c := catalog()
	for bid in c.points["lines"]:
		ok(c.points["lines"][bid]["stats"].size() >= 3, "%s has stats to pick from" % bid)
		eq(c.clean_points({bid: c.base_points(bid)}), {}, "the base spread is no change")
		for l in c.drawn_lines():
			if l["building"] == bid:
				for uid in l["units"]:
					var same: Dictionary = c.pointed(bid, uid, c.base_points(bid))
					for key in c.units[uid]:
						eq(same[key], c.units[uid][key], "%s %s at the base spread" % [uid, key])
	eq(c.clean_points({"custom_3_dps": GLASS, "army_tent": {"health": 5}, "x": 1}), {"custom_3_dps": GLASS}, "only the player's own paintings")
	eq(c.clean_points({"custom_3_dps": {"health": 5, "damage": 5, "attack_speed": 5, "range": 5}}), {}, "too many points: none count")
	eq(c.clean_points({"custom_3_dps": {"health": 99, "damage": -4, "attack_speed": "a", "speed": 3}}),
		{"custom_3_dps": {"health": 5, "damage": 0, "attack_speed": 0, "range": 0}}, "each stat within its limits")
	eq([c.clean_points([]), c.clean_points("x"), c.clean_points({"custom_3_dps": 7})], [{}, {}, {}], "garbage")


func test_every_point_changes_the_stat() -> void:
	var c := catalog()
	for l in c.drawn_lines():
		for stat in c.points["lines"][l["building"]]["stats"]:
			var key: String = c.POINT_STATS[stat]
			var last := -1
			for n in range(0, int(c.points["max"]) + 1):
				var sp: Dictionary = c.base_points(l["building"])
				sp[stat] = n
				# The top creature: small early numbers may round together.
				var v := int(c.pointed(l["building"], l["units"][mini(3, l["units"].size() - 1)], sp)[key])
				ok(last < 0 or (v < last if stat == "attack_speed" else v > last), "%s %s: point %d counts (%d after %d)" % [l["building"], stat, n, v, last])
				last = v


func test_points_only_change_that_seat() -> void:
	var seats := two_seats()
	seats[0]["points"] = {"custom_3_dps": GLASS}
	var sim := new_sim(seats)
	var base: Dictionary = catalog().units["custom_dps_1"]
	var mine: Dictionary = sim._spawn_unit(0, "custom_dps_1", -1, 1, 0)
	var theirs: Dictionary = sim._spawn_unit(1, "custom_dps_1", -1, 1, 0)
	ok(int(mine["max_hp"]) < int(base["hp"]) and int(theirs["max_hp"]) == int(base["hp"]), "health")
	ok(int(sim.rules_of(mine)["hit"]) > int(sim.rules_of(theirs)["hit"]), "damage")
	eq(sim.rules_of(theirs), base, "the other seat keeps the printed stats")
	mine["birth_tier"] = 3
	theirs["birth_tier"] = 3
	ok(int(sim.unit_stats(mine)["hit"]) > int(sim.unit_stats(theirs)["hit"]), "ranked up too")
	var sup: Dictionary = sim._spawn_unit(0, "custom_support_1", -1, 1, 0)
	eq(sim.rules_of(sup).get("own", false), false, "an untouched role keeps the base")
	var again := new_sim(seats)
	for s in [sim, again]:
		s.state["units"] = []
		for k in 6:
			for seat in [0, 1]:
				s._spawn_unit(seat, "custom_dps_1", -1, 1, s.current_tick())
	again.state["next_id"] = sim.state["next_id"]
	for i in again.state["units"].size():
		again.state["units"][i]["id"] = sim.state["units"][i]["id"]
	sim.run_until(600)
	again.run_until(600)
	eq(sim.state_hash(), again.state_hash(), "replays the same")


func test_points_travel_with_the_loadout() -> void:
	var lb = load("res://src/sim/lobby.gd").new(catalog())
	lb.apply_preset("outnumbered", 0, "Me")
	lb.set_loadout(0, ["custom"], {"custom_3_dps": GLASS, "junk": 1})
	var seats: Array = lb.to_seats(5)
	eq(seats[0]["points"], {"custom_3_dps": GLASS}, "the player's")
	ok(seats.slice(1).all(func(s): return not s.has("points")), "bots have none")
	_clean()
	var lib := Library.new(DIR, ROOT)
	lib.points = {"custom_3_dps": GLASS}
	lib.save_family()
	eq(catalog().clean_points(Library.new(DIR, ROOT).points), {"custom_3_dps": GLASS}, "saved with the family")
	_clean()


# --- support spells -----------------------------------------------------------------

const SUPPORT := "custom_2_support"


## The support's points with another spell, or with other points too.
func _with_spell(spell: String, change := {}) -> Dictionary:
	var sp: Dictionary = catalog().base_points(SUPPORT)
	sp["spell"] = spell
	sp.merge(change, true)
	return {SUPPORT: sp}


func test_every_spell_grows_with_tier_and_spell_power() -> void:
	var c := catalog()
	var p: RefCounted = Presentation.load_default()
	for bid in c.points["lines"]:
		if c.assaults["heroes"]["roster"].has(bid):
			continue   # heroes have their own spells: test_drawn_heroes.gd
		var choices: Dictionary = c.spells[bid]["choices"]
		for f in c.families:
			ok(choices.has(f) != c.progression["player_made"].has(f), "%s offers the ability of %s" % [bid, f])
		for spell in choices:
			var sp: Dictionary = c.base_points(bid)
			sp["spell"] = spell
			var kind := ""
			var last := 0
			for uid in c.line_of(bid):
				var u: Dictionary = c.pointed(bid, uid, sp)
				eq(u["abilities"].size(), 1, "one spell")
				var ab: Dictionary = c.abilities[u["abilities"][0]]
				var this_kind := str(ab.get("stat", ab["kind"]))
				ok(p.ability_kind(this_kind)["hint"] != "", "%s is explained" % this_kind)
				ok(kind == "" or kind == this_kind, "%s stays the same spell" % spell)
				kind = this_kind
				var n: int = c.spell_amount(ab["id"], u)
				ok(n > 0 and n >= last, "%s does not weaken on %s" % [spell, uid])
				last = n
			ok(last > c.spell_amount(choices[spell][0], c.pointed(bid, c.line_of(bid)[0], sp)), "%s grows on %s" % [spell, bid])
	for spell in c.spells[SUPPORT]["choices"]:
		var before := 0
		for k in int(c.points["max"]) + 1:
			var top: Dictionary = c.pointed(SUPPORT, c.line_of(SUPPORT)[-1], _with_spell(spell, {"spell_power": k})[SUPPORT])
			var n: int = c.spell_amount(top["abilities"][0], top)
			ok(n > before, "%s: point %d of spell power counts" % [spell, k])
			before = n


func test_other_roles_pay_for_an_ability() -> void:
	var c := catalog()
	for bid in ["custom_1_tank", "custom_3_dps", "custom_4_siege"]:
		var cost := int(c.spells[bid]["cost"])
		var sp: Dictionary = c.base_points(bid)
		ok(cost > 0 and not sp.has("spell"), "%s starts without one" % bid)
		sp["spell"] = "soup"
		eq(c.clean_points({bid: sp}), {}, "the host refuses one that is not paid for")
		var paid: Dictionary = c.afford(bid, sp)
		eq(c.spent_points(bid, paid), int(c.points["lines"][bid]["total"]), "the points come off the stats")
		eq(c.clean_points({bid: paid}), {bid: paid}, "and then it is legal")
		var own: Dictionary = c.pointed(bid, c.line_of(bid)[3], paid)
		eq(own["abilities"], [c.signatures["soup"][3]], "the family's ability")
		var support: Dictionary = c.pointed(SUPPORT, c.line_of(SUPPORT)[3], _with_spell("soup")[SUPPORT])
		ok(c.spell_amount(own["abilities"][0], own) < c.spell_amount(support["abilities"][0], support), "weaker than a Support's")
	var seats := two_seats()
	seats[0]["points"] = {"custom_4_siege": c.afford("custom_4_siege", {"health": 3, "damage": 3, "attack_speed": 3, "spell": "dogs"})}
	var sim := new_sim(seats)
	eq(sim._spawn_unit(0, "custom_siege_1", -1, 1, 0).has("skill_ready"), true, "and it is cast")


func test_ability_menu_and_locked_families() -> void:
	_clean()
	var s := _studio(Library.new(DIR, ROOT))
	var mine: Array = ["soup"]
	s.owns = func(f): return mine.has(f)
	var rows: Array = s._spell_rows("custom_1_tank")
	eq(rows.size(), catalog().signatures.size() + 1, "every family's ability, and none")
	eq(rows.filter(func(r): return not r["locked"]).map(func(r): return r["id"]), ["", "soup"], "only unlocked ones can be picked")
	var menu: PopupPanel = s._spell_menu
	menu._rows = rows
	menu._kinds = ["", "mend"]
	menu._kind.setup([{"text": "All"}, {"text": "Healing"}], Color.WHITE)
	menu._search.text = "broth"
	eq(menu.matching(), ["soup"], "found by name")
	menu._search.text = ""
	menu._kind.select(1)
	ok(menu.matching().has("soup") and not menu.matching().has("snow"), "one kind")
	menu._fill()
	for r in rows:
		ok(r["name"] != "" and r["does"] != "", "%s is described" % r["id"])
	s._pick_spell("custom_1_tank", "soup")
	ok(not s.battle_points().has("custom_1_tank"), "a pick waits until it is saved")
	s._save_points("custom_1_tank")
	eq(s.battle_points()["custom_1_tank"].get("spell"), "soup", "taken to battle")
	mine.clear()
	ok(not s.battle_points().get("custom_1_tank", {}).has("spell"), "not without the family")
	eq(s.library.points["custom_1_tank"]["spell"], "soup", "but the pick is kept")
	s._pick_spell("custom_1_tank", "")
	ok(s._points_left("custom_1_tank") == int(catalog().spells["custom_1_tank"]["cost"]), "dropping it gives the points back")
	_put_away(s)
	_clean()


func test_every_role_and_hero_shows_its_page() -> void:
	_clean()
	var s := _studio(Library.new(DIR, ROOT))
	for i in catalog().drawn_lines(["custom"]).size():
		s._pick_role(i)
		var bid: String = s._lines[i]["building"]
		var minus: Array = s._roles.find_children("*", "Button", true, false).filter(func(b): return b.text == "-")
		eq(minus.size(), catalog().points["lines"][bid]["stats"].size(), "%s: a row for every stat" % bid)
		var rows: Array = s._spell_rows(bid)
		ok(rows.size() > 1 and rows.all(func(r): return r["name"] != "" and r["does"] != ""), "%s: abilities to pick from" % bid)
		s._pick_spell(bid, rows[-1]["id"])
		eq(s._spread(bid)["spell"], rows[-1]["id"], "%s: picked" % bid)
	_put_away(s)
	_clean()


func test_spell_choice_is_cleaned() -> void:
	var c := catalog()
	eq(c.clean_points(_with_spell("frost")), _with_spell("frost"), "a spell alone is a change")
	eq(c.clean_points(_with_spell("nuke")), {}, "an unknown spell is the default")
	eq(c.clean_points({SUPPORT: {"health": 3, "damage": 3, "attack_speed": 3, "spell_power": 3, "spell": 4}}), {}, "garbage")
	eq(c.clean_points({SUPPORT: {"health": 2, "damage": 3, "attack_speed": 3, "healing": 4}}),
		_with_spell("mending", {"health": 2, "spell_power": 4}), "families saved before the spells keep their healing")
	eq(c.clean_points({"custom_3_dps": {"health": 0, "damage": 4, "attack_speed": 5, "range": 3, "spell": "frost"}}), {"custom_3_dps": GLASS}, "a Support's own spells are only for it")


## My support, a friend and an enemy close by, after a second and a half.
func _cast(spell: String, change := {}) -> Array:
	var seats := two_seats()
	if spell != "":
		seats[0]["points"] = _with_spell(spell, change)
	var sim := new_sim(seats)
	var t: int = sim.current_tick()
	var all: Array = [sim._spawn_unit(0, "custom_support_1", -1, 1, t), sim._spawn_unit(0, "custom_tank_1", -1, 1, t), sim._spawn_unit(1, "custom_tank_1", -1, 1, t)]
	for i in 3:
		all[i]["pos"] = 4000 + [0, 200, 600][i]
		all[i]["lat"] = 0
		all[i].erase("joining")
	all[1]["hp"] = 100
	sim.run_until(t + 30)
	return [sim] + all


func test_spells_work_in_battle() -> void:
	var c := catalog()
	var plain := _cast("")
	var plain_hp := int(plain[2]["hp"])
	var shield := _cast("shield")
	ok(int(shield[2]["hp"]) != plain_hp, "a shield does not heal like mending")
	var sim: RefCounted = _cast("frost")[0]
	ok(sim.state["units"].any(func(u): return int(u["team"]) == 1 and sim._has_fx(u, "chill", sim.current_tick())), "frost slows the enemy")
	for change in [{}, {"attack_speed": 1, "spell_power": 5}]:
		var rally := _cast("rally", change)
		var want: int = c.spell_amount("custom_rally_1", rally[0].rules_of(rally[1]))
		eq(rally[0]._fx_pct(rally[2], "haste", rally[0].current_tick()), want, "rally hastes the friend")
	for pair in [["mending", 3], ["shield", 0], ["haste", 1], ["lifesteal", 2]]:
		var s := _cast(pair[0])
		var units: Array = [s[1]]
		var auras: Array = s[0]._troop_auras(units, PackedInt64Array([0]), PackedInt64Array([0]), [{0: [0]}, {}], 100000)
		for k in 4:
			eq(auras[k][0], c.spell_amount("custom_%s_1" % pair[0], {}) if k == pair[1] else 0, "%s, aura %d" % [pair[0], k])


func test_spells_travel_and_replay_the_same() -> void:
	var lb = load("res://src/sim/lobby.gd").new(catalog())
	lb.apply_preset("outnumbered", 0, "Me")
	lb.set_loadout(0, ["custom"], _with_spell("haste"))
	eq(lb.to_seats(5)[0]["points"], _with_spell("haste"), "sent with the loadout")
	for spell in catalog().spells[SUPPORT]["choices"]:
		eq(_cast(spell)[0].state_hash(), _cast(spell)[0].state_hash(), "%s replays the same" % spell)


func _studio(lib: RefCounted) -> Control:
	var look: RefCounted = Presentation.load_default()
	var s: Control = ArtStudio.new()
	s.setup(catalog(), look, lib, Sprites.new(look))
	s.open()
	return s


func _put_away(s: Control) -> void:
	if s._bake_task >= 0:
		WorkerThreadPool.wait_for_task_completion(s._bake_task)
	s.free()


func _scribble(s: Control, y: float) -> void:
	s.canvas._remember()
	s._work(s._item).stroke(Vector2(20, y), Vector2(60, y), 6, Color.RED, Drawing.BODY)
	s._on_edited()


func test_old_save_becomes_the_first_family() -> void:
	_clean()
	var old := {"version": 1, "name": "Us", "slots": {"custom_dps_1": "123", "lead": "9"}, "unit_names": {"custom_dps_1": "Rex"}, "points": {"custom_3_dps": GLASS}}
	_put_file(ROOT + "/my_family.json", JSON.stringify(old).to_utf8_buffer())
	var lib := Library.new(DIR, ROOT)
	eq([lib.families, lib.family_names], [["custom"], {"custom": "Us"}], "one family, with its name")
	eq([lib.slots, lib.unit_names, catalog().clean_points(lib.points)], [old["slots"], old["unit_names"], old["points"]], "and everything in it")
	var ids: Array = catalog().progression["player_made"]
	eq(lib.add_family(ids), "custom2", "a second one")
	lib.family_names["custom2"] = "Them"
	lib.put("custom2_dps_1", {"id": "123"})
	var again := Library.new(DIR, ROOT)
	eq([again.families, again.family_names], [["custom", "custom2"], {"custom": "Us", "custom2": "Them"}], "both are saved")
	eq(again.slots, {"custom_dps_1": "123", "lead": "9", "custom2_dps_1": "123"}, "side by side")
	ok(again.remove_family("custom", catalog().drawn_lines(["custom"])), "the first can go too")
	again = Library.new(DIR, ROOT)
	eq([again.families, again.slots, again.unit_names, again.points], [["custom2"], {"lead": "9", "custom2_dps_1": "123"}, {}, {}], "with all that was its own, but not the Artist")
	ok(not again.remove_family("custom2", []), "the last one stays")
	eq(again.add_family(ids), "custom", "a free place is used again")
	for i in 40:
		again.add_family(ids)
	eq(again.families.size(), ids.size(), "until all are taken")
	again.families = ["junk"]
	eq(again.mine(ids), ["custom"], "a broken list still gives one family")
	_clean()


func test_studio_switches_between_families() -> void:
	_clean()
	var lib := Library.new(DIR, ROOT)
	var bob: Dictionary = lib.add(Drawing.example())
	bob["drawing"].name = "Bob"
	lib.save(bob)
	lib.put("custom_tank_1", bob)
	var s := _studio(lib)
	s._step("custom_1_tank", "damage", -1)
	s._on_new_family()
	eq([s._family, s._unit(), lib.families], ["custom2", "custom2_tank_1", ["custom", "custom2"]], "a new one opens at once")
	ok(s._work(s._item).is_empty(), "with an empty sheet")
	eq(s._family_edit.text, "", "and no name yet")
	s._family_edit.text = "Bugs"
	s._type_name("custom2", "Bugs")
	_scribble(s, 30.0)
	s._put_into(0, 0)
	var bug: Dictionary = s._item
	eq([lib.slots["custom_tank_1"], lib.slots["custom2_tank_1"]], [bob["id"], bug["id"]], "each family has its own tank")
	s._pick_role(2)
	s.pick_family("custom")
	eq([s._family, s._unit(), s._family_edit.text], ["custom", "custom_dps_1", ""], "the role stays picked")
	eq(s._unsaved(), ["%s Tank stat points" % s.presentation.family_name("custom"), "the family name \"Bugs\""], "both wait for save, wherever I am")
	s._select(bug)
	eq([s._family, s._role], ["custom2", 0], "a drawing brings up its family")
	ok(s._save_all(), "saved")
	eq([lib.family_names, lib.points.keys()], [{"custom2": "Bugs"}, ["custom_1_tank"]], "all of it")
	s._select(bob)
	s._put_into(1, 0)
	s.pick_family("custom2")
	s._select(bob)
	eq(s._family, "custom", "back to the family that has it")
	s.pick_family("custom2")
	s._drop_family("custom2")
	eq([s._family, lib.families, lib.slots.has("custom2_tank_1")], ["custom", ["custom"], false], "deleted")
	ok(lib.items.has(bug), "its drawings are kept")
	ok(s._delete_family.disabled, "the last one can't go")
	_put_away(s)
	_clean()


func test_loadout_of_four_families_of_my_own() -> void:
	var c := catalog()
	var mine: Array = c.progression["player_made"].slice(0, 4)
	eq(c.clean_loadout(mine), mine, "a legal loadout")
	var sim := new_sim([{"seat": 0, "team": 0, "families": mine, "points": {"custom3_3_dps": GLASS}}, {"seat": 1, "team": 1, "families": ["army"]}])
	ok(sim.in_loadout(sim.seat(0), mine) and not sim.in_loadout(sim.seat(1), mine), "mine to paint")
	ok(sim.unit_rules(0, "custom3_dps_1")["hit"] != sim.unit_rules(0, "custom_dps_1")["hit"], "points count for their own family only")
	for l in c.drawn_lines(["custom"]):
		var twin: String = "custom4" + str(l["building"]).trim_prefix("custom")
		eq(c.points["lines"][twin], c.points["lines"][l["building"]], "same points")
		eq(c.spells[twin], c.spells[l["building"]], "same abilities")


func test_clicking_a_tier_opens_its_drawing_in_a_tab() -> void:
	var lib := Library.new()
	var bob: Dictionary = lib.add(Drawing.example())
	var amy: Dictionary = lib.add(Drawing.example())
	lib.put("custom_support_prime", bob)
	var s := _studio(lib)
	eq(s._item["id"], amy["id"], "starts with the newest")
	s._pick_role(1)
	eq(s._item["id"], amy["id"], "an empty tier leaves the paper alone")
	s._pick_tier(3)
	eq(s._item["id"], bob["id"], "a drawn one opens")
	eq(s._bar.tab_count, 2, "in a tab of its own")
	_scribble(s, 20.0)
	var drawn: Array = s._work(bob).snapshot()
	s._select(amy)
	_scribble(s, 40.0)
	eq([s._role, s._tier], [1, 3], "a drawing without a place leaves the panel alone")
	s._pick_tier(3)
	eq(s._work(bob).snapshot(), drawn, "unfinished work is still there")
	s.canvas.undo()
	ok(s._work(bob).snapshot() != drawn, "and so is its undo")
	eq(s._bar.tab_count, 2, "no second tab for the same drawing")
	s._close()
	s._confirm.confirmed.emit()
	s.open()
	eq([s._item["id"], s._bar.tab_count], [bob["id"], 2], "tabs are there after leaving the studio")
	_put_away(s)


func test_saving_into_any_tier() -> void:
	var lib := Library.new()
	var bob: Dictionary = lib.add(Drawing.example())
	bob["drawing"].name = "Bob"
	var amy: Dictionary = lib.add(Drawing.example())
	amy["drawing"].name = "Amy"
	lib.put("custom_dps_1", bob)
	lib.put("custom_tank_1", amy)
	var s := _studio(lib)
	s._pick_role(2)
	ok(s._save_slot.disabled and s._save_slot.text == "DPS Tier 1 is saved", "already there")
	s._put_into(0, 0)
	eq(lib.slots["custom_tank_1"], bob["id"], "the open drawing takes a filled place")
	eq([s._role, s._tier, s._item["id"]], [0, 0, bob["id"]], "which is then picked")
	ok(not lib.find(amy["id"]).is_empty(), "the old drawing is kept")
	_put_away(s)


func test_closing_tabs() -> void:
	var lib := Library.new()
	var bob: Dictionary = lib.add(Drawing.example())
	lib.put("custom_tank_1", bob)
	var s := _studio(lib)
	s._on_new()
	var sheet: Dictionary = s._item
	s._pick_role(0)
	s._on_new()
	eq([s._item["id"], s._bar.tab_count], [sheet["id"], 2], "one untouched sheet is enough")
	s._close_tab(1)
	eq([s._item["id"], lib.items.size()], [bob["id"], 1], "an empty sheet goes with its tab")
	s._close_tab(0)
	eq(lib.slots, {"custom_tank_1": bob["id"]}, "a closed drawing stays in the family")
	ok(s._item["drawing"].is_empty() and s._bar.tab_count == 1, "the last tab makes room for a new sheet")
	s._select(bob)
	s._delete_drawing()
	eq([lib.slots, s._bar.tab_count], [{}, 1], "deleting closes the tab")
	_put_away(s)


## What is on disk, as the next start of the game would find it.
func _on_disk(id: String) -> RefCounted:
	return Library.new(DIR, ROOT).find(id).get("drawing")


func test_nothing_saves_itself() -> void:
	_clean()
	var lib := Library.new(DIR, ROOT)
	var bob: Dictionary = lib.add(Drawing.example())
	bob["drawing"].name = "Bob"
	lib.save(bob)
	lib.put("custom_dps_1", bob)
	var before: PackedByteArray = bob["drawing"].to_bytes()
	var s := _studio(lib)
	s._pick_role(2)
	_scribble(s, 20.0)
	s._walk_pick.picked.emit(Drawing.WALKS.find("hop"))
	s._step("custom_3_dps", "damage", -1)
	s._type_name("custom_dps_1", "Rob")
	eq(lib.looks(s._lines)[0]["data"], before, "battle gets what was saved")
	eq(_on_disk(bob["id"]).to_bytes(), before, "and so does the file")
	ok(lib.points.is_empty() and lib.unit_names.is_empty(), "stat points and names wait too")
	ok(s._bar.get_tab_title(0).begins_with("*"), "the tab tells")
	eq(s._save_slot.text, "Save and update DPS Tier 1", "one button")
	s._on_save_slot()
	eq([s._save_slot.text, s._save_slot.disabled, s._bar.get_tab_title(0)], ["DPS Tier 1 is saved", true, "Rob"], "saves it all")
	var disk := _on_disk(bob["id"])
	ok(disk.same(s._work(bob)) and disk.walk == "hop", "drawing and walk")
	ok(lib.points.has("custom_3_dps") and lib.unit_names["custom_dps_1"] == "Rob", "points and name")
	s.canvas.undo()
	ok(s._changed(bob) and disk.same(lib.find(bob["id"])["drawing"]), "undo is a change like any other")
	_put_away(s)
	_clean()


func test_unsaved_work_is_asked_about() -> void:
	_clean()
	var lib := Library.new(DIR, ROOT)
	var bob: Dictionary = lib.add(Drawing.example())
	lib.save(bob)
	lib.put("custom_dps_1", bob)
	var before: PackedByteArray = bob["drawing"].to_bytes()
	var s := _studio(lib)
	s._close()
	ok(not s.visible, "nothing to ask")
	s.open()
	_scribble(s, 20.0)
	s._close_tab(0)
	eq(s._bar.tab_count, 1, "closing a tab asks")
	s._confirm.custom_action.emit("no")
	eq(lib.find(bob["id"])["drawing"].to_bytes(), before, "Don't save leaves the drawing as it was")
	s._select(bob)
	_scribble(s, 20.0)
	s._step("custom_1_tank", "damage", -1)
	s._on_new()
	_scribble(s, 30.0)
	s._close()
	ok(s.visible and s._confirm.dialog_text.contains("Tank stat points"), "leaving asks and names it all")
	s._confirm.custom_action.emit("no")
	ok(not s.visible and lib.points.is_empty() and lib.items.size() == 1, "nothing new is kept")
	s.open()
	eq([s._work(bob).to_bytes(), s._points], [before, {}], "back to what was saved")
	_scribble(s, 20.0)
	s._on_new()
	_scribble(s, 30.0)
	s._close()
	s._confirm.confirmed.emit()
	eq([_files().size(), _on_disk(bob["id"]).to_bytes() != before], [2, true], "Save all saves every tab")
	_put_away(s)
	_clean()


func test_save_as_goes_on_with_the_new_file() -> void:
	_clean()
	var lib := Library.new(DIR, ROOT)
	var bob: Dictionary = lib.add(Drawing.example())
	bob["drawing"].name = "Bob"
	lib.save(bob)
	var before: PackedByteArray = bob["drawing"].to_bytes()
	var s := _studio(lib)
	_scribble(s, 20.0)
	s._files.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	s._on_file(ROOT + "/gift.png")
	ok(s._changed(bob), "a copy elsewhere saves nothing here")
	s._on_file(DIR + "/Rob.png")
	eq([s._bar.tab_count, s._title(s._item), s._changed(s._item)], [1, "Rob", false], "the tab is the new drawing")
	eq([_on_disk(bob["id"]).to_bytes(), _files()], [before, ["Bob.png", "Rob.png"]], "the old one stays as it was saved")
	s.canvas.undo()
	eq(s._work(s._item).snapshot(), bob["drawing"].snapshot(), "undo goes on")
	_put_away(s)
	_clean()


func test_previous_tier_waits_for_save() -> void:
	var lib := Library.new()
	var bob: Dictionary = lib.add(Drawing.example())
	bob["drawing"].name = "Bob"
	lib.put("custom_dps_1", bob)
	var s := _studio(lib)
	s._pick_role(2)
	s._pick_tier(1)
	s._on_take_previous()
	var uid: String = s._unit()
	ok(not lib.slots.has(uid) and s._title(s._item) == "Bob II" and s._changed(s._item), "a copy to work on")
	s._on_save_slot()
	eq([lib.slots.get(uid), lib.names(s._lines[2]["units"])[uid]], [s._item["id"], "Bob II"], "the tier gets it when saved")
	_put_away(s)


func test_a_creature_brings_its_new_projectile() -> void:
	_clean()
	var lib := Library.new(DIR, ROOT)
	var bob: Dictionary = lib.add(Drawing.example())
	lib.save(bob)
	lib.put("custom_dps_1", bob)
	var s := _studio(lib)
	s._pick_shot("drawn")
	_red_line(s)
	var p: Dictionary = s._shot
	s._back_to_creature()
	s._on_save()
	ok(_on_disk(p["id"]) != null and _on_disk(bob["id"]).shot_art != null, "saved with the creature that shoots it")
	s._select(p)
	s.canvas._remember()
	s._work(p).stroke(Vector2(20, 90), Vector2(60, 90), 6, Color.BLUE, Drawing.BODY)
	s._on_edited()
	s._back_to_creature()
	_scribble(s, 20.0)
	s._on_save()
	ok(s._changed(p) and bob["drawing"].shot_art.get_data() == p["drawing"].art.get_data(), "later changes to it wait for their own save")
	_put_away(s)
	_clean()


func _red_line(s: Control) -> void:
	s.canvas._remember()
	s._work(s._paper()).stroke(Vector2(20, 20), Vector2(60, 20), 6, Color.RED, Drawing.BODY)
	s._on_edited()


func _menu(s: Control) -> Array:
	return s._shot_items.map(func(it): return it["name"])


func test_a_new_projectile_opens_its_own_tab() -> void:
	var lib := Library.new()
	var bob: Dictionary = lib.add(Drawing.example())
	bob["drawing"].name = "Bob"
	lib.put("custom_dps_1", bob)
	var s := _studio(lib)
	_scribble(s, 40.0)
	s._pick_shot("drawn")
	eq(s._bar.tab_count, 2, "a tab beside the creature's")
	var p: Dictionary = s._shot
	ok(p["drawing"].flies and s._item == bob, "the panel stays with the creature")
	_red_line(s)
	ok(p["drawing"].is_empty() and bob["drawing"].shot_id == "", "nothing is saved yet")
	eq(s._save_slot.text, "Save projectile", "the button is about the paper")
	s._on_save_slot()
	eq(s._work(bob).shot_art.get_data(), s._work(p).art.get_data(), "a saved one reaches the creature being drawn")
	eq(bob["drawing"].shot_id, p["id"], "and the unit in battle shoots it from now on (Mike, Dec 26)")
	ok(bob["drawing"].art.get_data() != s._work(bob).art.get_data() and s._changed(bob), "whose own changes still wait")
	ok(s._back.visible and s._back.text.contains("Bob"), "a way back")
	s._back_to_creature()
	eq([s.canvas.drawing, s._bar.current_tab], [s._work(bob), 0], "to the creature's tab")
	eq(s.canvas.history()[0].size(), 1, "with its undo steps")
	s._edit_shot.pressed.emit()
	eq(s.canvas.drawing, s._work(p), "and there again")
	s._pick_tier(0)
	eq(s.canvas.drawing, s._work(bob), "clicking the creature's tier goes back too")
	s._select(p)
	s.canvas.undo()
	ok(s._changed(p), "undoing past the save is a change")
	s.canvas.redo()
	ok(not s._changed(p), "and redoing it none")
	s._close_tab(1)
	eq([s.canvas.drawing, s._bar.tab_count], [s._work(bob), 1], "closing the projectile shows its creature")
	s._on_save()
	eq(bob["drawing"].shot_id, p["id"], "which keeps it")
	_put_away(s)


func test_drawn_projectiles_stay_in_the_menu() -> void:
	var lib := Library.new()
	var bob: Dictionary = lib.add(Drawing.example())
	var amy: Dictionary = lib.add(Drawing.example())
	var s := _studio(lib)
	s._pick_shot("drawn")
	_red_line(s)
	var p: Dictionary = s._shot
	s._shot_name.text_changed.emit("Carrot")
	s._on_save()
	s._back_to_creature()
	s._on_save()
	s._select(bob)
	ok(_menu(s).has("Carrot"), "on offer for every creature")
	s._pick_shot("drawn", p["id"])
	eq([s._item, s._shot, s._work(bob).shot_art.get_data()], [bob, {}, p["drawing"].art.get_data()], "picking it opens nothing")
	eq(s._shot_items[s._shot_index()]["name"], "Carrot", "and shows it")
	s._pick_shot("star")
	eq([s._work(bob).shot, s._work(bob).shot_art, s._work(bob).shot_id], ["star", null, ""], "a ready-made one replaces it")
	ok(_menu(s).has("Carrot"), "the drawn one is kept")
	s._pick_shot("drawn", p["id"])
	s._on_save()
	s._select(p)
	s._spin.pressed.emit()
	ok(not amy["drawing"].shot_spin and not bob["drawing"].shot_spin, "a change waits")
	s._on_save()
	ok(amy["drawing"].shot_spin and bob["drawing"].shot_spin, "all its creatures follow a change")
	s._delete_drawing()
	eq([amy["drawing"].shot, bob["drawing"].shot, s._work(bob).shot], ["bolt", "bolt", "bolt"], "deleting it leaves the bolt")
	ok(not _menu(s).has("Carrot"), "and takes it off the menu")
	s._pick_shot("drawn")
	s._close_tab(s._tab_of(s._shot))
	eq([lib.projectiles(), s._work(s._item).shot], [[], "bolt"], "one left empty is not kept")
	s._close()
	_put_away(s)


func test_projectile_tab_without_its_creature() -> void:
	var lib := Library.new()
	var bob: Dictionary = lib.add(Drawing.new())
	var s := _studio(lib)
	s._pick_shot("drawn")
	_red_line(s)
	s._close_tab(0)
	ok(not lib.items.has(bob) and lib.items.has(s._item), "an empty creature goes, the panel finds another")
	s._on_new()
	ok(not s._paper()["drawing"].flies, "New drawing is always a creature")
	s._close()
	s._confirm.confirmed.emit()
	s.open()
	eq(lib.projectiles().size(), 1, "the projectile is still there")
	_put_away(s)


func test_projectiles_are_saved_as_their_own_files() -> void:
	_clean()
	var lib := Library.new(DIR, ROOT)
	# A creature from before projectiles had files, one with a spare one.
	var a: Dictionary = lib.add(Drawing.example())
	a["drawing"].shot = "drawn"
	a["drawing"].shot_art = _arrow_paper()
	var b: Dictionary = lib.add(Drawing.example())
	b["drawing"].shot = "star"
	b["drawing"].shot_art = _arrow_paper()
	lib.save(a)
	lib.save(b)
	var again := Library.new(DIR, ROOT)
	eq(again.projectiles().size(), 1, "the same picture is one projectile")
	var p: Dictionary = again.projectiles()[0]
	eq([again.find(a["id"])["drawing"].shot_id, again.find(b["id"])["drawing"].shot], [p["id"], "star"], "the creatures keep what they shoot")
	p["drawing"].stroke(Vector2(20, 200), Vector2(60, 200), 6, Color.BLUE, Drawing.BODY)
	p["drawing"].name = "Carrot"
	again.save(p)   # the game closes before the creature is saved
	var last := Library.new(DIR, ROOT)
	eq([last.items.size(), last.projectiles()[0]["drawing"].name], [3, "Carrot"], "reloaded once")
	eq(last.find(a["id"])["drawing"].shot_art.get_data(), p["drawing"].art.get_data(), "the creature catches up")
	eq(last.save_as(last.find(a["id"]), last.projectiles()[0]["path"]), {}, "a creature never overwrites a projectile")
	DirAccess.remove_absolute(last.projectiles()[0]["path"])
	eq(Library.new(DIR, ROOT).projectiles().map(func(it): return it["id"]), [p["id"]], "a projectile still in use comes back")
	_clean()
