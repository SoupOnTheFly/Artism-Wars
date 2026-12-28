## The tutorial match (Mike, Dec 27): its settings, its gentle bot, and hints
## that always lead on, whatever the player does.
## tools/tutorial_smoke.sh plays it through the real screen.
extends "res://tests/test_base.gd"

const Guide := preload("res://src/ui/tutorial_guide.gd")
const Presentation := preload("res://src/ui/presentation.gd")
const Profile := preload("res://src/ui/profile.gd")

const ARTIST := {"sel": {"kind": "worker", "id": "lead"}, "menu": "", "placing": {}}


func _host() -> RefCounted:
	return MatchHost.new(catalog(), MatchHost.tutorial_settings(catalog(), "Player", "classic", "meadow"))


func _guide(host: RefCounted) -> RefCounted:
	var g := Guide.new()
	g.setup(host.sim, Presentation.load_default(), 0)
	return g


func _order(host: RefCounted, cmd: Dictionary) -> void:
	cmd["seq"] = int(host.sim.seat(0)["last_seq"]) + 1
	host.submit(0, cmd)


## Do what the hint says, as main.gd would. Changes `ui`.
func _obey(host: RefCounted, h: Dictionary, ui: Dictionary) -> void:
	var sim: RefCounted = host.sim
	var want: Dictionary = h.get("slot", {})
	if h.has("cancel"):
		ui["placing"] = {}
	elif want.has("family"):
		ui["menu"] = "build_" + want["family"]
	elif want.has("building"):
		ui["placing"] = {"building": want["building"]}
	elif want.has("glyph"):
		ui["menu"] = ""
	elif want.has("type"):
		var p: Dictionary = sim.producer(int(ui["sel"]["id"]))
		var to: Array = sim.catalog.buildings[p["building"]]["tree"].get(p["unit"], [])
		_order(host, {"type": "upgrade", "producer": p["id"], "to": to[0]})
	elif want.has("hero"):
		_order(host, {"type": "hire_hero", "hero": want["hero"]})
	elif h.has("portrait") or h.has("select"):
		ui["sel"] = {"kind": "painting", "id": h["select"]} if h.has("select") else ARTIST["sel"]
		ui["menu"] = ""
	elif h.has("at"):
		if h["click"] == "right":
			_order(host, {"type": "move", "builder": "lead", "to": h["at"]})
		else:
			_order(host, {"type": "build", "building": ui["placing"]["building"], "at": h["at"], "builder": "lead", "queue": true})
			ui["placing"] = {}


## Follow the hints until a lesson starts. Returns the last tick.
func _play_to(host: RefCounted, g: RefCounted, ui: Dictionary, until: String, most := 6000) -> int:
	for t in most:
		g.advance()
		if g.over() or g.lesson() == until:
			return t
		if t % 10 == 0:
			var h: Dictionary = g.hint(ui)
			if h.get("read", false):
				g.next()
			else:
				_obey(host, h, ui)
		host.step()
	return -1


func test_following_the_hints_finishes_every_lesson() -> void:
	var host := _host()
	var g := _guide(host)
	var ui := ARTIST.duplicate(true)
	var t := _play_to(host, g, ui, "finish")
	ok(t > 0, "the last lesson is reached, stopped at %s" % g.lesson())
	ok(t < 20 * 180, "within three minutes of match time, took %d ticks" % t)
	var me: Dictionary = host.sim.seat(0)
	for role in ["tank", "dps", "siege"]:
		ok(not host.sim.owned_painting(me, catalog().painting_of(me["families"][0], role)).is_empty(), "has its %s" % role)
	ok(host.sim.has_active_hero(me), "has a hero")
	ok(g.hint(ui)["read"], "and the last text waits")


func test_beginner_who_stops_after_the_lessons_still_wins() -> void:
	var host := _host()
	var g := _guide(host)
	_play_to(host, g, ARTIST.duplicate(true), "finish")
	for t in 20 * 600:
		if not host.sim.state["result"].is_empty():
			break
		host.step()
	eq(host.sim.state["result"].get("winner_team", -1), 0, "the player's side wins within ten minutes")


func test_stuck_beginner_does_not_lose() -> void:
	var host := _host()
	_play_to(host, _guide(host), ARTIST.duplicate(true), "upgrade")
	for t in 20 * 900:
		if not host.sim.state["result"].is_empty():
			break
		host.step()
	ok(host.sim.state["result"].get("winner_team", 0) == 0, "two paintings hold for a quarter of an hour")


func test_bot_waits_for_the_second_painting() -> void:
	var host := _host()
	for t in 20 * 120:
		host.step()
	ok(host.sim.state["producers"].is_empty(), "nobody painted")
	ok(host.sim.seat(4)["builders"].all(func(w): return w["job"].is_empty()), "the bot leaves a slow reader alone")
	var g := _guide(host)
	_play_to(host, g, ARTIST.duplicate(true), "finish")
	ok(host.sim.state["producers"].any(func(p): return int(p["seat"]) == 4), "it joins in later")


func test_hints_fit_what_is_open() -> void:
	var host := _host()
	var g := _guide(host)
	var ui := ARTIST.duplicate(true)
	_play_to(host, g, ui, "tank")
	var fam: String = host.sim.seat(0)["families"][0]
	var tank: String = catalog().painting_of(fam, "tank")
	eq(g.hint(ui)["slot"], {"family": fam}, "first the family")
	eq(g.hint(ui.merged({"menu": "build_none"}, true))["slot"], {"glyph": "Back"}, "another page: Back")
	eq(g.hint(ui.merged({"menu": "build_" + fam}, true))["slot"], {"building": tank}, "then the painting")
	ok(g.hint(ui.merged({"sel": {}}, true)).has("portrait"), "nothing selected: the Artist")
	ok(not g.hint(ui.merged({"placing": {"building": "gallery"}}, true)).has("at"), "the wrong painting is not placed")
	var h: Dictionary = g.hint(ui.merged({"placing": {"building": tank}}, true))
	eq(host.sim.placement_block_reason(h["at"][0], h["at"][1], 0), "", "the marked spot is free")
	ok(g.hint(ui.merged({"placing": {"building": "gallery"}}, true)).has("cancel"), "but put away")
	ok(g.hint(ui.merged({"placing": {"building": "tower"}}, true)).has("cancel"), "and so is a tower")
	host.sim.seat(0)["coins"] = 0
	ok(not g.hint(ui.merged({"menu": "build_" + fam}, true)).has("slot"), "without coins it says to wait")


func test_sold_painting_is_painted_again() -> void:
	var host := _host()
	var g := _guide(host)
	var ui := ARTIST.duplicate(true)
	_play_to(host, g, ui, "upgrade")
	ok(g.hint(ui.merged({"placing": {"building": catalog().painting_of("anime", "tank")}}, true)).has("cancel"), "a second one on the mouse is in the way")
	host.sim.state["producers"].clear()
	ui = ARTIST.duplicate(true)
	ok(g.hint(ui).has("slot"), "the lesson goes back to painting")
	ok(_play_to(host, g, ui, "hero_painting") > 0, "and goes on from there")


func test_paint_is_paid_once() -> void:
	var p := Profile.new(catalog())
	ok(p.is_new(), "a first launch")
	p.open_tutorial()
	ok(not p.is_new(), "has seen it")
	eq(p.finish_tutorial(), int(catalog().progression["tutorial_paint"]), "first time")
	eq(p.finish_tutorial(), 0, "second time")
	eq([p.paint, p.matches], [int(catalog().progression["tutorial_paint"]), 0], "not counted as a match")
