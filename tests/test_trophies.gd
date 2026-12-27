## Achievements and family mastery (Mike, Dec 27).
extends "res://tests/test_base.gd"

const Profile := preload("res://src/ui/profile.gd")
const Trophies := preload("res://src/ui/trophies.gd")
const TrophyPage := preload("res://src/ui/trophy_page.gd")
const TitleScreen := preload("res://src/ui/title_screen.gd")
const Presentation := preload("res://src/ui/presentation.gd")
const Sprites := preload("res://src/ui/sprites.gd")
const Lobby := preload("res://src/sim/lobby.gd")
const Tally := preload("res://src/sim/tally.gd")

const TICKS := 10 * 60 * 20


func _troop(family: String) -> String:
	return catalog().line_of(catalog().painting_of(family, "dps"))[0]


## What a seat did whose troops of these families fought.
func _did(families: Array, kills := 10) -> Dictionary:
	var stats := {}
	for k in Tally.KEYS:
		stats[k] = 0
	stats["kills"] = kills * families.size()
	var units := {}
	for f in families:
		units[_troop(f)] = {"kills": kills, "troops": 3}
	return {"stats": stats, "units": units}


func test_every_achievement_can_be_reached_and_has_words() -> void:
	var c := catalog()
	var p: RefCounted = Presentation.load_default()
	var words: Dictionary = p.data["trophies"]
	eq(words["achievements"].keys(), c.achievements["achievements"].map(func(a): return a["id"]), "a name and text each")
	eq(words["mastery"].size(), c.achievements["mastery"].size(), "a name per mastery level")
	for l in c.achievements["mastery"]:
		ok(l["reward"] == "" or words["rewards"].has(l["reward"]), "%s has a name" % l["reward"])
	# A few huge matches fill every statistic the file asks for.
	var pr := Profile.new(c)
	var did := _did(c.progression["starters"] + ["custom"], 1000000)
	for k in Tally.KEYS:
		did["stats"][k] = 10000000
	did["units"][c.assaults["heroes"]["roster"].keys()[0]] = {"kills": 1000}
	for i in 100:
		pr.record_match(TICKS, "win", "mvp", did)
	eq(c.achievements["achievements"].filter(func(a): return not pr.trophies.done.has(a["id"])), [], "all reached")
	eq(c.achievements["stats"].keys().filter(func(s): return not pr.trophies.counts.has(s)), [], "every stat is counted")


func test_achievements_pay_once() -> void:
	var p := Profile.new(catalog())
	var got: Dictionary = p.record_match(TICKS, "win", "", _did(["army"]))
	eq(got["achievements"].map(func(a): return a["id"]), ["first_win"], "the first win")
	eq(p.paint, got["achievements"][0]["paint"], "is paid")
	eq(p.record_match(TICKS, "loss", "", _did(["army"]))["achievements"].filter(func(a): return a["id"] == "first_win"), [], "only once")
	eq(p.trophies.counts["streak"], 0, "a loss ends the streak")
	p.record_match(TICKS, "win", "", _did(["army"]))
	var before: int = p.trophies.family_points("army")
	p.record_match(TICKS, "loss", "", _did(["army"]), 12)
	eq([p.trophies.counts["streak"], p.trophies.family_points("army") - before], [1, catalog().paint_reward(TICKS, "loss", 12)], "boss waves pay by the wave and end no streak")
	eq(p.record_match(20, "win", "mvp", _did(["army"])), {"mastery": [], "achievements": []}, "too short to count")
	eq(p.trophies.counts["wins"], 2, "not even as a win")
	p.trophies.count("best_kills", 50)
	p.trophies.count("best_kills", 20)
	eq(p.trophies.counts["best_kills"], 50, "the best stays")


func test_only_families_that_fought_grow() -> void:
	var c := catalog()
	var p := Profile.new(c)
	var did := _did(["army", "custom2", "custom3"])
	did["units"][_troop("anime")] = {"troops": 5}
	var got: Array = p.record_match(TICKS, "loss", "", did)["mastery"]
	var worth: int = c.paint_reward(TICKS, "loss")
	eq(got.map(func(m): return [m["family"], m["gained"]]), [["army", worth], ["custom", worth]], "my own count together, once")
	eq([p.trophies.family_points("anime"), p.trophies.family_points("custom3")], [0, worth], "sent out but never fought")
	var levels: Array = c.achievements["mastery"]
	p.trophies.points["army"] = levels[1]["points"] - 1
	eq([p.trophies.level("army"), p.trophies.to_next("army")], [1, [levels[1]["points"] - 1 - levels[0]["points"], levels[1]["points"] - levels[0]["points"]]], "nearly there")
	var up: Dictionary = p.record_match(TICKS, "loss", "", _did(["army"]))["mastery"][0]
	eq([up["before"], up["level"]], [1, 2], "a new level")
	p.trophies.points["army"] = levels[-1]["points"] * 3
	eq([p.trophies.level("army"), p.trophies.to_next("army")], [levels.size(), []], "the last level")


func test_progress_is_saved() -> void:
	var path := "user://test_trophies.json"
	DirAccess.remove_absolute(path)
	var p := Profile.new(catalog(), path)
	p.record_match(TICKS, "win", "", _did(["army"]))
	p.trophies.done.append("from_a_newer_build")
	p.save()
	var q := Profile.new(catalog(), path)
	eq(q.trophies.to_dict(), p.trophies.to_dict(), "reads back")
	# A profile from before achievements keeps its matches and wins.
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string('{"paint": 5, "matches": 30, "wins": 12}')
	f.close()
	q = Profile.new(catalog(), path)
	eq([q.trophies.counts["matches"], q.trophies.counts["wins"]], [30, 12], "old matches count")
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_string('{"trophies": {"counts": [1], "done": 3, "mastery": {"army": "x"}}}')
	f.close()
	eq(Profile.new(catalog(), path).trophies.to_dict(), {"counts": {}, "done": [], "mastery": {}}, "nonsense is dropped")
	DirAccess.remove_absolute(path)


func test_mastery_reaches_the_match_and_frames_need_a_picture() -> void:
	var c := catalog()
	var lb := Lobby.new(c)
	lb.apply_preset(str(c.lobby["default_preset"]), 0, "Me")
	lb.set_mastery(0, {"army": 99, "anime": 0, "robots": 3, "soup": "x", 7: 7})
	var me: Dictionary = lb.to_seats()[0]
	eq(me["mastery"], {"army": c.achievements["mastery"].size()}, "cut down to what exists")
	var frames := TrophyPage.frames(c, me["mastery"])
	eq(frames.size(), 4, "each painting of the family")
	eq(TrophyPage.frames(c, {"army": 1}), {}, "no frame at level 1")
	var p: RefCounted = Presentation.load_default()
	var s := Sprites.new(p)
	var bid: String = c.painting_of("army", "tank")
	var bare: Texture2D = s.painting_texture(bid, "", [Color.RED], 0)
	s.set_frames(0, {bid: "no_such_picture"})
	eq(s.painting_texture(bid, "", [Color.RED], 0), bare, "nothing changes without a picture")
	var red := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	red.fill(Color.RED)
	var img := Sprites.framed(bare, ImageTexture.create_from_image(red), [10, 20, 50, 40]).get_image()
	var at := func(x: int, y: int): return img.get_pixel(img.get_width() * x / 100, img.get_height() * y / 100)
	ok(at.call(35, 40) == Color.RED and at.call(35, 15) != Color.RED and at.call(70, 40) != Color.RED, "the frame covers its area only")
	eq(img.get_size(), Vector2i(bare.get_size()), "same size")


func test_pages_open() -> void:
	var p := Profile.new(catalog())
	p.first_pick_open = false
	p.trophies.points["army"] = 1300
	var got: Dictionary = p.record_match(TICKS, "win", "mvp", _did(["army", "anime"]))
	var look: RefCounted = Presentation.load_default()
	var t := TitleScreen.new()
	t.setup(catalog(), look, p)
	for page in TitleScreen.TROPHY_PAGES:
		t.open(page)
		eq(t.page, page, "opens")
	eq(TrophyPage._families(t).slice(0, 2), ["army", "anime"], "best known first")
	eq(TrophyPage._families(t).filter(func(f): return str(f).begins_with("custom")), ["custom"], "my own once")
	t.free()
	var row := TrophyPage.news(catalog(), look, p.trophies, got)
	ok(row.get_child_count() > 2, "the end screen has a row")
	row.free()
	eq(TrophyPage.news(catalog(), look, p.trophies, {"mastery": [], "achievements": []}), null, "or none")
