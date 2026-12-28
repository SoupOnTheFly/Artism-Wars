## The lessons of the tutorial match (Mike, Dec 27): what a new player does
## next and what to point at. It only reads the match and what is selected,
## so every hint follows from where things stand: a player who closes a menu,
## sells a painting or runs ahead simply gets the hint that fits now.
## src/ui/tutorial.gd shows it, tests/test_tutorial.gd plays it.
extends RefCounted

const Words := preload("res://src/text/words.gd")
const Bot := preload("res://src/sim/bot.gd")

## The lessons in order. "read" ones wait for Next with the match paused.
const LESSONS := ["welcome", "walk", "tank", "march", "dps", "upgrade", "hero_painting", "summon", "siege", "finish"]
const TITLES := {
	"welcome": "Welcome, Artist!", "walk": "Walk around", "tank": "Paint your first portal", "march": "Your troops fight on their own",
	"dps": "Add some damage", "upgrade": "Upgrade a painting", "hero_painting": "Paint the Hero Painting",
	"summon": "Summon a hero", "siege": "Break their towers", "finish": "That's everything you need!",
}

## How far from the Artist, in tiles, a place is suggested.
const STEPS_AWAY := 4

var query: RefCounted          # Simulation holding the latest snapshot
var presentation: RefCounted
var seat_id := 0
var at_lesson := 0
var _home: Array = []          # where the Artist stood at the start
var _spot: Array = []          # the place suggested for a painting


func setup(p_query: RefCounted, p_presentation: RefCounted, p_seat: int) -> void:
	query = p_query
	presentation = p_presentation
	seat_id = p_seat


func lesson() -> String:
	return LESSONS[at_lesson] if at_lesson < LESSONS.size() else ""


func over() -> bool:
	return at_lesson >= LESSONS.size()


## Next was pressed.
func next() -> void:
	at_lesson += 1
	_spot = []


## Go on past every lesson that is done. Returns whether it changed.
func advance() -> bool:
	var was := at_lesson
	while not over() and _done(lesson()):
		next()
	return at_lesson != was


## The hint of the moment. `ui` is what the player has open: {"sel", "menu",
## "placing"} as in main.gd. Returns {"title", "text"} and, when they apply,
##   read:  true while the match waits for the Next button
##   slot:  the card button to press, as part of its action ({"building": id},
##          {"family": id}, {"type": command} or {"hero": id})
##   at:    the place on the map, [x, y], with "click": "left" or "right"
##   select: the painting to click, by id
##   cancel: true to stop placing a painting
##   portrait: true to point at the Artist's portrait
##   look:  what the camera shows when the lesson starts
func hint(ui: Dictionary) -> Dictionary:
	if over():
		return {}
	var id := lesson()
	var h := _put_away(id, str(ui["placing"].get("building", "")))
	if h.is_empty():
		h = _hint(id, ui)
	h["title"] = Words.t(TITLES[id])
	return h


## Something else than the lesson asks for sticks to the mouse (Shift keeps
## a painting there), and clicks would place it instead of selecting.
func _put_away(id: String, placing: String) -> Dictionary:
	if placing == "" or placing == _to_paint(id):
		return {}
	return {"cancel": true, "text": Words.t("You are still holding the %s. Right-click or press Esc to put it away.", presentation.building_name(placing) if query.catalog.buildings.has(placing) else presentation.structure(query.catalog.defenses["ridge"]["first"])["name"])}


## The painting a lesson needs next, or "" when it is about something else.
func _to_paint(id: String) -> String:
	match id:
		"tank", "dps", "siege":
			return _painting(id)
		"upgrade":
			return _painting("tank") if _troop_paintings().is_empty() else ""
		"hero_painting", "summon":
			return query.catalog.hero_building() if not _done("hero_painting") else ""
	return ""


func _hint(id: String, ui: Dictionary) -> Dictionary:
	var me: Dictionary = query.seat(seat_id)
	match id:
		"welcome":
			return {"read": true, "look": "yard", "text": Words.t("You are the %s in the middle of the screen. You paint portals, creatures walk out of them, and they march down the road to the enemy.\nBreak the enemy %s to win, and keep yours standing.", [
				presentation.worker_name("lead"), presentation.structure("stronghold").get("name", "Masterpiece")])}
		"walk":
			return {"text": Words.t("Right-click the marked spot to walk your %s there.", presentation.worker_name("lead")), "at": _suggest(me), "click": "right"}
		"tank":
			return _paint(me, ui, _painting("tank"), Words.t("Start with a Tank: tough creatures that soak up hits for everyone behind them."))
		"march":
			var u := first_troop()
			if u.is_empty():
				return {"look": "tank", "text": Words.t("Done! The painting now sends a new creature every few seconds, for free. Watch for the first one...")}
			return {"read": true, "look": "troop", "text": Words.t("You never command troops. They walk down the road and attack whatever they meet: troops, then towers, then the %s.\nYour job is choosing what to paint, and when.", presentation.structure("stronghold").get("name", "Masterpiece"))}
		"dps":
			return _paint(me, ui, _painting("dps"), Words.t("Tanks don't hit very hard. A DPS painting sends the creatures that do."))
		"upgrade":
			return _upgrade(me, ui)
		"hero_painting":
			return _paint(me, ui, query.catalog.hero_building(), Words.t("Heroes are strong fighters with an ability of their own. They need a Hero Painting first, and it's free."))
		"summon":
			return _summon(me, ui)
		"siege":
			return _paint(me, ui, _painting("siege"), Words.t("Towers block the road, and ordinary troops are slow to break them. Siege creatures do it from far away."))
	return {"read": true, "look": "hero", "text": Words.t("Your hero gains levels from every enemy that falls, anywhere on the map, so one that stays alive gets very strong.\nTwo tips for later: upgrades go up to tier 10, and an %s earns extra coins.\nNow paint, upgrade and break their %s!", [
		_gallery_name(), presentation.structure("stronghold").get("name", "Masterpiece")])}


func _done(id: String) -> bool:
	var me: Dictionary = query.seat(seat_id)
	match id:
		"walk":
			var lead: Dictionary = query.lead_builder(me)
			if _home.is_empty():
				_home = lead["at"].duplicate()
			return lead["job"].get("kind", "") == "move" or Vector2(lead["at"][0] - _home[0], lead["at"][1] - _home[1]).length() > int(query.catalog.units_per_tile)
		"tank", "dps", "siege":
			return not query.owned_painting(me, _painting(id)).is_empty()
		"upgrade":
			return _troop_paintings().any(func(p): return int(p["tier"]) > 1)
		"hero_painting":
			return not query.owned_painting(me, query.catalog.hero_building()).is_empty()
		"summon":
			return query.state["units"].any(func(u): return int(u["seat"]) == seat_id and u.has("hero"))
	return false   # the ones to read end with Next


# --- lessons with several clicks --------------------------------------------------

func _painting(role: String) -> String:
	return query.catalog.painting_of(query.seat(seat_id)["families"][0], role)


## From an idle Artist to a finished painting, one click at a time.
func _paint(me: Dictionary, ui: Dictionary, bid: String, why: String) -> Dictionary:
	var name: String = presentation.building_name(bid)
	var artist: String = presentation.worker_name("lead")
	var lead: Dictionary = query.lead_builder(me)
	var b: Dictionary = query.catalog.buildings[bid]
	if query.is_down(lead):
		return {"text": Words.t("Your %s fell! They will be back at home in a few seconds.", artist)}
	if str(lead["job"].get("building", "")) == bid or lead["queue"].any(func(o): return o.get("building", "") == bid):
		return {"text": Words.t("Your %s walks over and paints the %s. Give them a moment.", [artist, name])}
	var placing := str(ui["placing"].get("building", ""))
	if placing == bid:
		return {"text": Words.t("Left-click the marked spot to paint the %s there. Any green spot beside the road will do.", name), "at": _suggest(me), "click": "left"}
	if ui["sel"].get("kind", "") != "worker":
		return {"text": why + Words.t("\nClick your %s, or their portrait on the left.", artist), "portrait": true}
	var page := "" if b["heroes"] else "build_" + str(b["families"][0])
	if ui["menu"] == page:
		if int(me["coins"]) < int(b["build_cost"]):
			return _save_up(me, int(b["build_cost"]), Words.t("the %s", name))
		return {"text": why + Words.t("\nPress the glowing %s button.", name), "slot": {"building": bid}}
	if ui["menu"] == "":
		return {"text": why + Words.t("\nPress the glowing %s button to see that family's paintings.", presentation.family_name(b["families"][0])), "slot": {"family": b["families"][0]}}
	return {"text": why + Words.t("\nPress Back first: this painting is on another page."), "slot": {"glyph": Words.t("Back")}}


func _upgrade(me: Dictionary, ui: Dictionary) -> Dictionary:
	var why := Words.t("Every painting can be upgraded, and its new creatures come out stronger.")
	var mine := _troop_paintings()
	if mine.is_empty():   # sold or destroyed
		return _paint(me, ui, _painting("tank"), why)
	if mine.any(func(p): return not p["upgrade"].is_empty()):
		return {"text": Words.t("Upgrading! Creatures keep coming meanwhile. Give it a moment.")}
	var p: Dictionary = mine[0]
	if ui["sel"].get("kind", "") == "painting" and mine.any(func(q): return int(q["id"]) == int(ui["sel"]["id"])):
		p = query.producer(int(ui["sel"]["id"]))
		var cost := int(query.catalog.upgrade_rule(p["building"], int(p["tier"]) + 1)["cost"])
		if int(me["coins"]) < cost:
			return _save_up(me, cost, Words.t("the upgrade"))
		return {"text": why + Words.t("\nPress the glowing button to upgrade the %s to tier 2.", presentation.building_name(p["building"])), "slot": {"type": "upgrade"}}
	return {"text": why + Words.t("\nClick your %s.", presentation.building_name(p["building"])), "at": p["at"], "click": "left", "select": int(p["id"]), "look": "tank"}


func _summon(me: Dictionary, ui: Dictionary) -> Dictionary:
	var bid: String = query.catalog.hero_building()
	var why := Words.t("Your Hero Painting can summon two heroes from each of your families: one that fights up close and one that shoots.")
	var p: Dictionary = query.owned_painting(me, bid)
	if p.is_empty():
		return _paint(me, ui, bid, why)
	if p["upgrade"].has("hero"):
		return {"text": Words.t("%s is on the way!", presentation.unit_name(p["upgrade"]["hero"]))}
	if not p["upgrade"].is_empty():
		return {"text": Words.t("The Hero Painting is being upgraded. After that it can summon again.")}
	if ui["sel"].get("kind", "") == "painting" and int(ui["sel"]["id"]) == int(p["id"]):
		var hero: String = query.catalog.heroes_of([me["families"][0]])[0]
		var cost := int(query.hero_rules(seat_id, hero)["cost"])
		if int(me["coins"]) < cost:
			return _save_up(me, cost, Words.t("a hero"))
		return {"text": why + Words.t("\nPress the glowing button to summon %s, or pick any other.", presentation.unit_name(hero)), "slot": {"hero": hero}}
	return {"text": why + Words.t("\nClick the Hero Painting."), "at": p["at"], "click": "left", "select": int(p["id"]), "look": "hero_painting"}


func _save_up(me: Dictionary, cost: int, what: String) -> Dictionary:
	return {"text": Words.t("You need %d coins for %s and have %d. Coins come in by themselves, so wait a moment.", [cost, what, int(me["coins"])])}


# --- the field --------------------------------------------------------------------

func _troop_paintings() -> Array:
	return query.state["producers"].filter(func(p): return int(p["seat"]) == seat_id and query.catalog.buildings[p["building"]]["role"] != "")


## My painting that a lesson looks at: "tank" or "hero_painting".
func look_painting(what: String) -> Dictionary:
	return query.owned_painting(query.seat(seat_id), query.catalog.hero_building() if what == "hero_painting" else _painting(what))


func first_troop() -> Dictionary:
	for u in query.state["units"]:
		if int(u["seat"]) == seat_id:
			return u
	return {}


## A free place for a painting a few steps from the Artist, never right under
## them. It stays put while it is free.
func _suggest(me: Dictionary) -> Array:
	if _spot.is_empty() or query.placement_block_reason(int(_spot[0]), int(_spot[1]), int(me["team"])) != "":
		var at: Array = query.lead_builder(me)["at"]
		_spot = Bot.free_build_point(query, seat_id, Vector2i(int(at[0]), int(at[1]) + STEPS_AWAY * int(query.catalog.units_per_tile)))
	return _spot


func _gallery_name() -> String:
	for bid in query.catalog.buildings:
		if not query.catalog.buildings[bid]["income"].is_empty():
			return presentation.building_name(bid)
	return ""
