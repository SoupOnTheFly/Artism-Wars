## Artist skins (Mike, Dec 23): ready-made ones for Paint and the one a
## player paints. Looks only, seen by everyone in the match.
extends "res://tests/test_base.gd"

const Lobby := preload("res://src/sim/lobby.gd")
const Library := preload("res://src/art/drawing_library.gd")
const Drawing := preload("res://src/art/drawing.gd")
const Puppet := preload("res://src/art/puppet.gd")
const Sprites := preload("res://src/ui/sprites.gd")
const Presentation := preload("res://src/ui/presentation.gd")
const ArtStudio := preload("res://src/ui/art_studio.gd")


func _cell(baked: Dictionary, f: int) -> Image:
	var c: Vector2i = baked["sheet"].get_size() / Vector2i(Puppet.COLS, Puppet.ARTIST_ROWS)
	return baked["sheet"].get_region(Rect2i(Vector2i(f % 3, f / 3) * c, c))


func test_every_skin_has_a_look() -> void:
	var p := Presentation.load_default()
	var sprites := Sprites.new(p)
	var ids: Array = catalog().skins("artist").keys()
	var looks: Array = p.data["artist_skins"].keys()
	looks.sort()
	var sorted_ids := ids.duplicate()
	sorted_ids.sort()
	eq(looks, sorted_ids, "rules and looks list the same skins")
	eq(catalog().default_skin("artist"), "classic", "everyone starts as the Artist")
	ok(ids.has(Sprites.OWN_SKIN) and catalog().skins("artist")[Sprites.OWN_SKIN] == 0, "painting your own is free")
	for i in ids.size():
		sprites.set_artist(i, ids[i])
		eq(sprites.worker_sheet("lead", i), Vector2i(3, 3), "%s walks, paints and bows" % ids[i])
		if not ids[i] in ["classic", "mine"]:
			ok(sprites.worker_texture("lead", Color.WHITE, Color.RED, i) != sprites.worker_texture("lead", Color.WHITE, Color.RED, 0), "%s looks different" % ids[i])


## Mike, Dec 26: an Artist skin for each family.
func test_every_family_has_an_artist() -> void:
	var p := Presentation.load_default()
	var with_skin := {}
	for id in catalog().skins("artist"):
		var f := str(p.artist_skin(id).get("family", ""))
		if f != "":
			ok(not with_skin.has(f), "%s has one Artist" % f)
			with_skin[f] = true
			ok(catalog().skins("artist")[id] > 0, "%s is for sale" % id)
	for f in catalog().families:
		eq(with_skin.has(f), not catalog().progression["player_made"].has(f), "%s and its Artist" % f)


func test_a_painted_artist_paints_and_bows() -> void:
	var blob := Drawing.new()
	blob.stroke(Vector2(128, 128), Vector2(128, 200), 30, Color.RED, Drawing.BODY)
	for d in [Drawing.example_artist(), blob]:
		var baked := Puppet.bake(d, true)
		eq(baked["rows"], 3, "three rows")
		for f in range(3, 9):
			ok(_cell(baked, f).get_data() != _cell(baked, 1).get_data(), "frame %d moves" % f)
			var foot := _cell(baked, f).get_used_rect().end.y
			ok(_cell(baked, f).get_height() - foot <= 16, "frame %d stays on the ground" % f)
	eq(Puppet.bake(Drawing.new(), true), {}, "blank paper is no Artist")


func test_only_that_seat_wears_the_drawing() -> void:
	var sprites := Sprites.new(Presentation.load_default())
	var plain := sprites.worker_texture("lead", Color.WHITE, Color.RED, 0)
	sprites.set_artist(1, "mine")
	eq(sprites.worker_texture("lead", Color.WHITE, Color.RED, 1).get_size(), plain.get_size(), "the plain Artist until the drawing arrives")
	var baked := Puppet.bake(Drawing.example_artist(), true)
	for seat in [1, 2]:
		sprites.set_skin(seat, ["lead"], baked)
	ok(sprites.worker_texture("lead", Color.WHITE, Color.RED, 1) != plain, "then the drawing")
	eq(sprites.worker_scale("lead", 1), float(baked["scale"]), "at its size")
	eq(sprites.worker_texture("lead", Color.WHITE, Color.RED, 2).get_size(), plain.get_size(), "a drawing nobody wears stays away")
	sprites.set_artist(3, "no such skin")
	eq(sprites.worker_sheet("lead", 3), Vector2i(3, 3), "an unknown skin is the plain Artist")


func test_the_skin_travels_and_changes_no_rules() -> void:
	var hashes: Array = []
	for skin in ["classic", "futurist", "mine", "nonsense"]:
		var lb := Lobby.new(catalog())
		lb.apply_preset("outnumbered", 0, "Me")
		lb.set_loadout(0, [], {}, skin)
		var seats: Array = lb.to_seats(5)
		eq(seats[0]["artist"], skin if skin != "nonsense" else "classic", "%s goes to everyone" % skin)
		var sim := Simulation.new(catalog(), MatchHost.make_settings(5, seats))
		sim.run_until(60)
		hashes.append(sim.state_hash())
	eq(hashes.count(hashes[0]), 4, "a match plays the same in every skin")


func test_painting_my_artist_in_the_studio() -> void:
	var look: RefCounted = Presentation.load_default()
	var lib := Library.new()
	var s: Control = ArtStudio.new()
	s.setup(catalog(), look, lib, Sprites.new(look))
	var worn := [0]
	s.artist_drawn.connect(func(): worn[0] += 1)
	s.open()
	s.start_artist()
	ok(not s._work(s._item).is_empty() and not lib.slots.has("lead"), "starts from the example, not worn yet")
	eq(s._save_slot.text, "Save as Artist", "until it is saved")
	s._on_save_slot()
	var made: String = lib.slots.get("lead", "")
	eq(made, s._item["id"], "saving makes it my Artist")
	eq(worn[0], 1, "and it is worn")
	eq([s._save_slot.text, s._attack_pick.locked, s._shot_pick.disabled], ["Artist is saved", true, true], "it does not fight")
	s._pick_role(0)
	ok(not s._attack_pick.locked, "troops do")
	s.start_artist()
	eq([lib.slots["lead"], lib.items.size(), worn[0]], [made, lib.items.size(), 1], "a second visit opens the same one")
	eq(lib.looks(catalog().drawn_lines()), [], "the Artist is no troop")
	eq(lib.looks([ArtStudio.ARTIST_LINE])[0]["units"], ["lead"], "but goes along as the Artist")
	if s._bake_task >= 0:
		WorkerThreadPool.wait_for_task_completion(s._bake_task)
	s.free()
