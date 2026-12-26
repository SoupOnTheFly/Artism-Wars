## Every ranged troop shows what it shoots, whatever it shoots at (Mike,
## Dec 26: siege seemed to have no projectiles).
extends "res://tests/test_base.gd"

const Presentation := preload("res://src/ui/presentation.gd")
const Sprites := preload("res://src/ui/sprites.gd")
const GameView := preload("res://src/ui/game_view.gd")
const NetSession := preload("res://src/net/net_session.gd")
const Drawing := preload("res://src/art/drawing.gd")
const Puppet := preload("res://src/art/puppet.gd")


func test_every_siege_troop_names_its_projectile() -> void:
	var p := Presentation.load_default()
	var sprites := Sprites.new(p)
	for id in catalog().units:
		var shot := str(p.unit(id).get("shot", ""))
		if catalog().units[id]["attack"] == "siege":
			ok(shot not in ["", "bolt"], "%s needs a \"shot\" in its family's look file (ids: projectiles.json)" % id)
		if shot != "":
			ok(catalog().units[id]["ranged"], "%s fights up close and shoots nothing" % id)
			ok(shot == "bolt" or not sprites.shot(id, 0).is_empty(), "%s shoots \"%s\", which is not in projectiles.json" % [id, shot])


func test_every_kind_of_attack_is_shown() -> void:
	var find := RegEx.create_from_string("\"type\": \"(attack\\w*)\"")
	for m in find.search_all(FileAccess.get_file_as_string("res://src/sim/simulation.gd")):
		ok(NetSession.VISUAL_EVENTS.has(m.get_string(1)), "%s reaches the picture" % m.get_string(1))
		ok(GameView.SWING_EVENTS.has(m.get_string(1)), "%s swings" % m.get_string(1))


## The match view without what only works inside a running tree.
class QuietView extends "res://src/ui/game_view.gd":
	func _update_camera() -> void:
		pass

	func _sound(_attack_type: String, _at: Vector3, _tower: bool = false) -> void:
		pass


func _view(sim: RefCounted) -> Node:
	var view: Node = QuietView.new()
	view._ready()   # the tests run before the tree does
	view.setup(catalog(), Presentation.load_default(), 0, 0, "straight", two_seats())
	view._state = sim.snapshot()
	return view


func test_every_ranged_troop_shoots_at_everything() -> void:
	var sim := new_sim([], 0, true)
	var ids: Array = catalog().units.keys().filter(func(id): return catalog().units[id]["ranged"])
	var foe: Dictionary = sim._spawn_unit(1, "scout", -1, 1, 0)
	var shooters := {}
	for id in ids:
		shooters[id] = sim._spawn_unit(0, id, -1, 1, 0)["id"]
	var tower: int = sim.objective_group(1)[0]["id"]
	sim._complete_construction(sim.seat(1), {"building": "army_tent", "price": 1, "to": yard_at(sim, 1, 13)}, 0)
	var view := _view(sim)
	for id in ids:
		for e in [{"type": "attack", "to": foe["id"]}, {"type": "attack_tower", "structure": tower}, {"type": "attack_structure", "team": 1},
				{"type": "attack_painting", "producer": sim.state["producers"][0]["id"]},
				{"type": "miss", "to": foe["id"]}, {"type": "miss", "structure": tower}]:
			view._shots = []
			view.show_events([e.merged({"from": shooters[id]})])
			eq(view._shots.size(), 1, "%s shows a projectile for %s" % [id, e])
			if catalog().units[id]["attack"] == "siege" and view._shots.size() == 1:
				ok(view._shots[0].has("look") and view._shots[0]["arc"] >= GameView.SIEGE_ARC, "%s lobs a picture" % id)
	view.free()


func test_siege_shots_show_in_a_crowd_and_grow_with_the_tier() -> void:
	var sim := new_sim()
	var small: Dictionary = sim._spawn_unit(0, "page_rider", -1, 1, 0)
	var big: Dictionary = sim._spawn_unit(0, "frame_breaker_prime", -1, 6, 0)
	var elf: Dictionary = sim._spawn_unit(0, "spark", -1, 1, 0)
	var view := _view(sim)
	for i in GameView.SHOTS_MAX + 5:
		view._shoot(elf, Vector3.ZERO)
	eq(view._shots.size(), GameView.SHOTS_MAX, "small shots stop at their limit")
	view._shoot(small, Vector3.ZERO)
	view._shoot(big, Vector3.ZERO)
	eq(view._shots.size(), GameView.SHOTS_MAX + 2, "siege still shows")
	ok(view._shots[-1]["size"] > view._shots[-2]["size"], "a titan's boulder is bigger")
	view.free()


func test_a_drawn_siege_creature_keeps_the_players_choice() -> void:
	var sim := new_sim()
	var u: Dictionary = sim._spawn_unit(0, "custom_siege_1", -1, 1, 0)
	var view := _view(sim)
	view._shoot(u, Vector3.ZERO)
	ok(view._shots[-1].has("look"), "without a drawing it throws paint")
	var d := Drawing.example()
	view.sprites.set_skin(0, ["custom_siege_1"], Puppet.bake(d))
	view._shoot(u, Vector3.ZERO)
	eq(view._shots[-1].get("style", ""), "heavy_bolt", "a drawing with the bolt shoots a thick one")
	d.shot = "fireball"
	view.sprites.set_skin(0, ["custom_siege_1"], Puppet.bake(d))
	view._shoot(u, Vector3.ZERO)
	eq(view._shots[-1]["look"], view.sprites.shot_look({"id": "fireball"}), "and one with a fireball a fireball, at its own size")
	view.free()


## The session only passes on the kinds of event it knows.
func test_every_event_the_picture_shows_is_sent() -> void:
	var find := RegEx.create_from_string("e\\[\"type\"\\] == \"(\\w+)\"")
	var found := find.search_all(FileAccess.get_file_as_string("res://src/ui/game_view.gd"))
	ok(found.size() > 5, "found the events in the view")
	for m in found:
		var type := m.get_string(1)
		ok(NetSession.VISUAL_EVENTS.has(type) or NetSession.PUBLISHED_EVENTS.has(type), "%s reaches the picture" % type)
