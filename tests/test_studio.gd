## Art studio: drawings, tags, the animation sheet cut from them, saving,
## and what the host accepts from other players.
extends "res://tests/test_base.gd"

const Drawing := preload("res://src/art/drawing.gd")
const Puppet := preload("res://src/art/puppet.gd")
const Library := preload("res://src/art/drawing_library.gd")
const DrawCanvas := preload("res://src/ui/draw_canvas.gd")
const NetSession := preload("res://src/net/net_session.gd")
const DIR := "user://test_drawings"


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
	eq(d.part_at(Vector2i(110, 90)), Drawing.HANDS, "the fill is tagged")
	d.tag_fill(Vector2i(110, 90), Drawing.LEGS)
	eq(d.part_at(Vector2i(90, 110)), Drawing.LEGS, "tag a color")
	eq(d.part_at(Vector2i(100, 65)), Drawing.BODY, "the outline keeps its tag")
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


func test_library_saves_and_troops_wear_one_drawing() -> void:
	for f in DirAccess.get_files_at(DIR) if DirAccess.dir_exists_absolute(DIR) else []:
		DirAccess.remove_absolute("%s/%s" % [DIR, f])
	var lib := Library.new(DIR)
	var a: Dictionary = lib.add(Drawing.example())
	var b: Dictionary = lib.add(Drawing.example())
	ok(a["id"] != b["id"], "ids differ")
	a["file"]["stats"] = {"hp": 5}   # a later build's key
	lib.wear(a, ["scout", "guard"], true)
	lib.wear(b, ["guard", "gone_unit"], true)
	var again := Library.new(DIR)
	eq(again.items.size(), 2, "both reload")
	eq(again.find(a["id"])["troops"], ["scout"], "a troop changes clothes")
	eq(again.worn_by("guard")["id"], b["id"], "to the newer drawing")
	eq(again.find(a["id"])["drawing"].name, "Sir Scribble", "name")
	again.save(again.find(a["id"]))
	eq(int(Library.new(DIR).find(a["id"])["file"]["stats"]["hp"]), 5, "unknown keys survive")
	var sent := again.for_match(catalog().units)
	eq(sent.map(func(x): return x["units"]), [["scout"], ["guard"]], "only troops that exist are sent")
	again.wear(again.find(a["id"]), ["scout"], false)
	eq(again.worn_by("scout"), {}, "undressed")
	var broken := FileAccess.open(DIR + "/9.json", FileAccess.WRITE)
	broken.store_string("{\"data\": \"AAAA\"}")
	broken.close()
	eq(Library.new(DIR).items.size(), 2, "a broken file is skipped")
	ok(FileAccess.file_exists(DIR + "/9.json"), "and left alone")
	for f in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute("%s/%s" % [DIR, f])


func test_host_limits_what_a_seat_may_send() -> void:
	var net = NetSession.new()
	net.catalog = catalog()
	net._settings = {"seed": 1}
	var got: Array = []
	net.art_received.connect(func(seat, units, _data): got.append([seat, units]))
	var data: PackedByteArray = Drawing.example().to_bytes()
	net._accept_art(4, ["scout"], data)
	net._accept_art(4, ["scout"], data)
	eq(got, [[4, ["scout"]]], "shown once")
	net._accept_art(4, ["no_such_troop"], data)
	net._accept_art(4, [], data)
	net._accept_art(4, [7], data)
	var big := PackedByteArray()
	big.resize(Drawing.MAX_BYTES + 1)
	net._accept_art(4, ["scout"], big)
	eq(got.size(), 1, "bad units and oversized drawings are dropped")
	for i in NetSession.ART_MAX_DRAWINGS + 5:
		var other := data.duplicate()
		other.append(i)
		net._accept_art(4, ["guard"], other)
	eq(net._seat_art[4].size(), NetSession.ART_MAX_DRAWINGS, "a seat has a limit")
	net.free()
