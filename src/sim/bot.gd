## A bot occupying one player seat. It only makes purchases, through the
## same commands and validation as a human (GDD 19). Troops are never
## steered by bots; the team CPU inside the simulation fights.
##
## Each review the bot walks an ordered list of goals and acts on the first
## one it can pursue: when that goal is affordable it buys it (one purchase
## per review), otherwise it saves for it. Which goals a difficulty uses
## comes from data/rules/ai.json. The starting family rotates through the
## seat's loadout by match seed and seat. A bot fields a family's roles in
## turn (Mike, Dec 23): tank, DPS, siege, then support. Levels with the
## policy "counter" choose the painting that does best against the enemy
## instead. Each level must beat the ones below it: tools/bot_ladder.gd.
extends RefCounted

## Under pressure any tower may go up to this tier, whatever the paintings are.
const PUSHED_TOWER_TIER := 4
const LEAD := "lead"
## The troop paintings of a family in the order bots want them.
const TROOP_ROLES := ["tank", "dps", "support"]

var seat_id: int
var difficulty: String
var policy: Dictionary
var review_ticks: int
var _seq: int = 0
## True for a bot that took over a disconnected human's seat.
var takeover := false
## Why the last review acted or waited (for logs and tests).
var last_goal := ""


func _init(p_seat: int, p_difficulty: String, catalog: RefCounted, ai_rules: Dictionary) -> void:
	seat_id = p_seat
	difficulty = p_difficulty
	policy = ai_rules.get(p_difficulty, ai_rules.get("easy", {}))
	review_ticks = maxi(int(int(policy.get("review_ms", 10000)) * catalog.tps / 1000), 1)


## Returns the commands this bot submits on tick `t` (possibly none).
func decide(sim: RefCounted, t: int) -> Array:
	if t % review_ticks != 0 or t < sim.warmup_end():
		return []
	var s: Dictionary = sim.seat(seat_id)
	if s.is_empty():
		return []
	if not _started:
		_started = _enemy_paintings(sim, int(s["team"])) >= int(policy.get("wait_for_paintings", 0))
		if not _started:
			return []
	# Continue the seat's command numbering (a takeover follows a human).
	_seq = maxi(_seq, int(s["last_seq"]))
	var purse := _purse(int(s["coins"]))
	var order := _spawn_order(sim)
	if order.is_empty():
		order = _lane_order(sim, s, t)
	if not order.is_empty():
		_seq += 1
		order["seat"] = seat_id
		order["seq"] = _seq
		return [order]
	for goal in _goals(sim, s):
		var cmd: Dictionary = goal["cmd"]
		if cmd.is_empty():
			continue
		last_goal = str(goal["name"])
		# Nobody hesitates over the first painting.
		if (int(s["coins"]) if last_goal == "opening" else purse) < int(goal["cost"]):
			return []   # save for it
		_seen_coins -= int(goal["cost"])
		_seq += 1
		cmd["seat"] = seat_id
		cmd["seq"] = _seq
		return [cmd]
	last_goal = ""
	return []


## The tutorial's bot leaves the field to the player until they have this many
## troop paintings (policy "wait_for_paintings").
var _started := false


func _enemy_paintings(sim: RefCounted, team: int) -> int:
	return sim.state["producers"].filter(func(p): return sim.seat(int(p["seat"]))["team"] != team and sim.catalog.buildings[p["building"]]["role"] != "").size()


## Coins at the last review, less what was spent then, and the hundredths of
## coins this bot has let lie since the match began.
var _seen_coins := 0
var _idle_coins := 0


## What the bot lets itself spend. Weaker levels sit on a share of every coin
## that comes in (policy "spend_pct"), as players do who forget to buy, so
## they fall behind steadily whatever the families are.
func _purse(coins: int) -> int:
	_idle_coins += maxi(coins - _seen_coins, 0) * (100 - int(policy.get("spend_pct", 100)))
	_seen_coins = coins
	return coins - _idle_coins / 100


## Bots never stop a painting; one that takes over a player's seat starts
## those the player had stopped.
func _spawn_order(sim: RefCounted) -> Dictionary:
	for p in sim.state["producers"]:
		if int(p["seat"]) == seat_id and bool(p.get("paused", false)):
			return {"type": "set_spawns", "producer": p["id"], "on": true}
	return {}


## Tick of the last lane order: a bot changes its mind about lanes slowly.
var _lane_tick := -(1 << 30)
const LANE_REST_S := 10
## A lane needs help once this many enemies are on our half of it.
const LANE_ALARM := 3


## Maps with several lanes: which painting should send its troops elsewhere,
## or {} when all is well. The first two troop paintings, all siege and the
## heroes go to the seat's own lane, the next two one lane further, and so on.
## Bots that answer pushes send their first troop painting, and whatever
## they hire, to the lane where the enemy outnumbers us most.
func _lane_order(sim: RefCounted, s: Dictionary, t: int) -> Dictionary:
	if sim.lane_count() < 2 or t - _lane_tick < LANE_REST_S * int(sim.catalog.tps):
		return {}
	var home: int = sim.home_lane(seat_id)
	var shops: Array = sim.state["producers"].filter(func(p): return int(p["seat"]) == seat_id and sim.catalog.buildings[p["building"]]["income"].is_empty())
	var want: Array = []
	var troops := 0
	for p in shops:
		if ["siege", ""].has(sim.catalog.buildings[p["building"]]["role"]):
			want.append(home)
		else:
			want.append((home + troops / 2) % sim.lane_count())
			troops += 1
	var alarm := _threatened_lane(sim, int(s["team"])) if bool(policy.get("defend_when_pushed", false)) else -1
	if alarm >= 0 and not want.has(alarm):
		for i in shops.size():
			if not ["siege", ""].has(sim.catalog.buildings[shops[i]["building"]]["role"]):
				want[i] = alarm
				break
	var order := {}
	for i in shops.size():
		if int(shops[i]["lane"]) != int(want[i]):
			order = {"type": "set_lane", "producer": shops[i]["id"], "lane": want[i]}
			break
	if not order.is_empty():
		_lane_tick = t
	return order


## The lane where the most enemies on our half go unanswered, or -1.
func _threatened_lane(sim: RefCounted, team: int) -> int:
	var foes := PackedInt32Array()
	var margin := PackedInt32Array()
	foes.resize(sim.lane_count())
	margin.resize(sim.lane_count())
	var half := int(sim.map["length_units"]) / 2
	for u in sim.state["units"]:
		if sim.d_of(team, int(u["pos"])) >= half:
			continue
		var lane := int(u["lane"])
		if int(u["team"]) == team:
			margin[lane] -= 1
		else:
			margin[lane] += 1
			foes[lane] += 1
	var worst := -1
	for k in foes.size():
		if foes[k] >= LANE_ALARM and margin[k] > 0 and (worst < 0 or margin[k] > margin[worst]):
			worst = k
	return worst


## Families in the order this seat opens them: rotated by seed and seat.
func families(sim: RefCounted) -> Array:
	var fams: Array = sim.seat(seat_id)["families"].duplicate()
	fams.sort()
	var k := (int(sim.settings.get("seed", 0)) + seat_id) % fams.size()
	var out: Array = []
	for i in fams.size():
		out.append(fams[(k + i) % fams.size()])
	return out


func _goal(name: String, cost: int, cmd: Dictionary) -> Dictionary:
	return {"name": name, "cost": cost, "cmd": cmd}


## Every goal in priority order; an empty command means "not possible now".
func _goals(sim: RefCounted, s: Dictionary) -> Array:
	var cat: RefCounted = sim.catalog
	var fams := families(sim)
	var main_f: String = fams[0]
	var mine: Array = sim.state["producers"].filter(func(p): return int(p["seat"]) == seat_id)
	var building := _constructing(cat, s)
	var roles := _roles(sim, main_f)
	var shops := mine.filter(func(p): return cat.buildings[p["building"]]["role"] != "")
	var count := shops.size() + building
	var sieges := shops.filter(func(p): return cat.buildings[p["building"]]["role"] == "siege").size()
	# Towers are not raised past this bot's best painting: troops come first.
	var best_tier: int = shops.reduce(func(m, p): return maxi(m, int(p["tier"])), 1)
	# Boss waves have nothing to besiege (Mike, Dec 28).
	var besiege: bool = sim.waves == null
	var out: Array = []
	# 1. Opening: the starting family's tank painting in the yard.
	if count == 0:
		var first := _best_troops(sim, s, fams, mine) if bool(policy.get("counter", false)) else _troops_of(cat, main_f, mine, roles)
		out.append(_build_goal(sim, s, "opening", first, LEAD))
		return out
	# 1b. Under pressure, with production running, shore up the towers (Mike): a ridge Lookout,
	# a rank on the most battered fixed tower, or a Lookout upgrade.
	# These are bought only when the coins are already there, never saved
	# for, so a push does not starve the paintings that win the game.
	if count >= 2 and _pushed(sim, s):
		var top := maxi(best_tier, PUSHED_TOWER_TIER)
		var guards: Array = [_fixed_upgrade_goal(sim, s, top), _tower_upgrade_goal(sim, s, top)]
		if bool(policy.get("ridge_tower", false)):
			guards.push_front(_ridge_goal(sim, s))
		for g in guards:
			if not g["cmd"].is_empty() and _seen_coins - _idle_coins / 100 >= int(g["cost"]):
				out.append(g)
				break
	# 1c. Early galleries: "early_galleries" of them after "gallery_after" troop
	# paintings. Bots without that policy wait for step 6.
	if policy.has("gallery_after") and count >= int(policy["gallery_after"]):
		if mine.filter(func(p): return not cat.buildings[p["building"]]["income"].is_empty()).size() < int(policy.get("early_galleries", 1)):
			out.append(_build_goal(sim, s, "gallery", _economy_building(cat), LEAD))
	# 1d. Siege the moment our troops stand before the enemy's towers.
	if besiege and policy.has("siege_front") and count >= 2 and _front(sim, s) >= int(policy["siege_front"]):
		if sieges < 1 + count / 6:
			out.append(_build_goal(sim, s, "siege", cat.painting_of(main_f, "siege"), LEAD))
	# 2. Damage behind the tank: this many troop paintings before siege. Bots
	# that counter pick from the whole loadout, the others keep to one family
	# (or take them in turn, for the balance lab).
	if count - sieges < int(policy.get("early_workshops", 2)):
		if bool(policy.get("counter", false)):
			out.append(_build_goal(sim, s, "workshop", _best_troops(sim, s, fams, mine), LEAD))
		else:
			var early: String = fams[count % int(policy.get("early_families", 1)) % fams.size()]
			out.append(_build_goal(sim, s, "workshop", _troops_of(cat, early, mine, _roles(sim, early)), LEAD))
	# 3. Siege as soon as troops hold the road (nothing has to be unlocked
	# first), so that a won fight can break towers; then tier 2.
	if besiege and bool(policy.get("siege", true)) and not mine.any(func(p): return cat.buildings[p["building"]]["role"] == "siege"):
		out.append(_build_goal(sim, s, "siege", cat.painting_of(main_f, "siege"), LEAD))
	# 3b. Cheap heroes, early enough to live and grow (Mike, Dec 24).
	if int(policy.get("early_heroes", 0)) > sim.hero_count(s):
		out.append(_hero_goal(sim, s))
	# Bots that counter mix families, so they raise all their paintings.
	var raise_f: String = "" if bool(policy.get("counter", false)) else main_f
	if not shops.any(func(p): return int(p["tier"]) >= 2):
		out.append(_upgrade_goal(sim, s, mine, 2, raise_f))
	# 4. The family's last role, then tier 3 on it.
	if shops.size() < int(policy.get("max_workshops", 2)):
		for role in roles:
			if count <= roles.size() and not mine.any(func(p): return p["building"] == cat.painting_of(main_f, role)):
				out.append(_build_goal(sim, s, "workshop", cat.painting_of(main_f, role), LEAD))
				break
	out.append(_upgrade_goal(sim, s, mine, 3, raise_f))
	# 5. A ridge tower once that is done, while the outer
	# tower still protects the build.
	if bool(policy.get("ridge_tower", false)):
		out.append(_ridge_goal(sim, s))
	# 6. Economy: paint galleries (Mike).
	var want_galleries := int(policy.get("galleries", 0))
	if want_galleries > 0:
		var galleries := mine.filter(func(p): return not cat.buildings[p["building"]]["income"].is_empty()).size()
		if galleries < want_galleries:
			out.append(_build_goal(sim, s, "gallery", _economy_building(cat), LEAD))
	# 7. More workshops up to the difficulty's count, then a second family.
	if count < int(policy.get("max_workshops", 2)):
		var f2: String = fams[1] if bool(policy.get("second_family", false)) and count > TROOP_ROLES.size() and fams.size() > 1 else main_f
		var next := _best_troops(sim, s, fams, mine) if bool(policy.get("counter", false)) else _troops_of(cat, f2, mine, _roles(sim, f2))
		out.append(_build_goal(sim, s, "workshop", next, LEAD))
	# 8. Upgrade every workshop before more heroes: tier 1
	# troops barely scratch padded tier 3 ones.
	if bool(policy.get("upgrades", true)):
		out.append(_upgrade_goal(sim, s, mine, 3, ""))
	# 8b. An outnumbered team may own more galleries (Mike, Dec 24): bots that
	# paint any add the extra ones once their troops are up to date.
	if want_galleries > 0:
		var extra: int = sim.building_limit(s, _economy_building(cat)) - int(cat.buildings[_economy_building(cat)]["max_per_seat"])
		if extra > 0 and sim.owned_count(s, _economy_building(cat)) < want_galleries + extra:
			out.append(_build_goal(sim, s, "gallery", _economy_building(cat), LEAD))
	# 9. Heroes when allies can cover the wait.
	if bool(policy.get("heroes", false)) and count >= int(policy.get("hero_after_workshops", 3)):
		out.append(_hero_goal(sim, s))
		out.append(_hero_painting_goal(sim, s, mini(int(policy.get("hero_tier", 1)), best_tier - 1)))
	# 10. The ridge tower up to tier 3.
	if bool(policy.get("tower_upgrades", false)):
		out.append(_tower_upgrade_goal(sim, s, 3))
	# 11. Past tier 3, up to the difficulty's top tier (Mike: tier 10). The
	# lane towers follow to tier 5 once every painting has tier 4.
	if bool(policy.get("upgrades", true)) and int(policy.get("max_tier", 3)) > 3:
		out.append(_upgrade_goal(sim, s, mine, 4, ""))
		if bool(policy.get("tower_upgrades", false)):
			out.append(_fixed_upgrade_goal(sim, s, mini(best_tier + 1, 5)))
		out.append(_upgrade_goal(sim, s, mine, int(policy.get("max_tier", 3)), ""))
	# 12. With nothing left to paint, every tower as high as the paintings.
	if bool(policy.get("tower_upgrades", false)):
		out.append(_tower_upgrade_goal(sim, s, best_tier))
		out.append(_fixed_upgrade_goal(sim, s, best_tier))
	return out


## Mike: moderate and harder bots notice a push. Pushed means enough enemy
## troops in our half of the road, or a standing tower of ours hurt below
## the policy's share of its HP.
func _pushed(sim: RefCounted, s: Dictionary) -> bool:
	if not bool(policy.get("defend_when_pushed", false)):
		return false
	var team := int(s["team"])
	var gate: int = sim.pos_of(team, 0)
	var half := int(sim.map["length_units"]) / 2
	var near := 0
	for u in sim.state["units"]:
		if int(u["team"]) != team and absi(int(u["pos"]) - gate) < half:
			near += 1
	if near >= int(policy.get("pushed_troops", 6)):
		return true
	var pct := int(policy.get("pushed_tower_hp_pct", 75))
	for st in sim.state["structures"]:
		if int(st["team"]) == team and int(st["hp"]) > 0 and int(st["hp"]) * 100 < int(st["max_hp"]) * pct:
			return true
	return false


## The next rank on our standing fixed tower with the lowest share of HP
## (ties: lowest id), up to tier `top`. Any teammate may pay for it.
func _fixed_upgrade_goal(sim: RefCounted, s: Dictionary, top: int) -> Dictionary:
	var best: Dictionary = {}
	for st in sim.state["structures"]:
		if st["kind"] == "ridge" or int(st["rank"]) >= top or sim.fixed_upgrade_block_reason(s, st) != "":
			continue
		if best.is_empty() or int(st["hp"]) * int(best["max_hp"]) < int(best["hp"]) * int(st["max_hp"]):
			best = st
	if best.is_empty():
		return _goal("fixed_upgrade", 0, {})
	var rank: Dictionary = sim.fixed_rank(best, int(best["rank"]) + 1)
	return _goal("fixed_upgrade", int(rank["cost"]), {"type": "upgrade_fixed", "structure": best["id"]})


## Troop and siege paintings on the easel.
func _constructing(cat: RefCounted, s: Dictionary) -> int:
	var n := 0
	for w in s["builders"]:
		if w["job"].get("kind", "") == "construct" and cat.buildings[w["job"]["building"]]["role"] != "":
			n += 1
	return n


## The order in which this bot wants a family's troop roles: TROOP_ROLES, or
## what the balance lab asks for (policy "roles"). On a bent map a DPS that
## flies its own way across the field leaves the tank alone, so the support
## comes before it there.
func _roles(sim: RefCounted, family: String) -> Array:
	var roles: Array = policy.get("roles", TROOP_ROLES)
	var line: Array = sim.catalog.line_of(sim.catalog.painting_of(family, "dps"))
	if not policy.has("roles") and sim.flies_free() and not line.is_empty():
		var u: Dictionary = sim.unit_rules(seat_id, line[0])
		if bool(u["flying"]):
			return ["tank", "support", "dps"]
	return roles


## How far down the road our fighting troops stand, in percent: the place
## that at least FRONT_TROOPS of them have reached.
const FRONT_TROOPS := 6


func _front(sim: RefCounted, s: Dictionary) -> int:
	var team := int(s["team"])
	var reached: Array = []
	for u in sim.state["units"]:
		if int(u["team"]) == team:
			reached.append(sim.d_of(team, int(u["pos"])))
	if reached.size() < FRONT_TROOPS:
		return 0
	reached.sort()
	return reached[-FRONT_TROOPS] * 100 / int(sim.map["length_units"])


## The troop painting, of any family of the loadout, whose troops do best
## against what the enemy has (all troops of the game while that is unknown).
## Every third painting is a tank, to stand in front, and the fifth is the
## one support: its aura or healing does not show in a trade of blows.
func _best_troops(sim: RefCounted, s: Dictionary, fams: Array, mine: Array) -> String:
	var cat: RefCounted = sim.catalog
	var foes := {}
	for u in sim.state["units"]:
		if int(u["team"]) != int(s["team"]) and sim.rules_of(u)["attack"] != "siege":
			foes[u["unit"]] = int(foes.get(u["unit"], 0)) + 1
	for p in sim.state["producers"]:
		if int(sim.seat(int(p["seat"]))["team"]) != int(s["team"]) and TROOP_ROLES.has(cat.buildings[p["building"]]["role"]):
			foes[p["unit"]] = int(foes.get(p["unit"], 0)) + 5
	if foes.is_empty():
		for f in cat.distinct_families():
			for role in TROOP_ROLES:
				foes[cat.line_of(cat.painting_of(f, role))[0]] = 1
	var tanks := mine.filter(func(p): return cat.buildings[p["building"]]["role"] == "tank").size()
	var troops := mine.filter(func(p): return TROOP_ROLES.has(cat.buildings[p["building"]]["role"])).size()
	var supports := mine.filter(func(p): return cat.buildings[p["building"]]["role"] == "support").size()
	var wanted := "dps"
	if tanks * 3 <= troops:
		wanted = "tank"
	elif supports == 0 and troops >= 4:
		wanted = "support"
	var best := ""
	var most := -1
	for f in fams:
		var id: String = cat.painting_of(f, wanted)
		var worth := _worth(sim, id, foes)
		if worth > most:
			most = worth
			best = id
	return best


## How well a painting's first troops trade against `foes` (unit id -> how
## many), in per mille, scaled by how fast it makes them.
func _worth(sim: RefCounted, bid: String, foes: Dictionary) -> int:
	var cat: RefCounted = sim.catalog
	var u: Dictionary = sim.unit_rules(seat_id, cat.line_of(bid)[0])
	var sum := 0
	var weight := 0
	for id in foes:
		var e: Dictionary = cat.units[id]
		var ours := _power(cat, u, e)
		var theirs := _power(cat, e, u)
		sum += int(foes[id]) * 1000 * ours / maxi(ours + theirs, 1)
		weight += int(foes[id])
	return sum / maxi(weight, 1) * 80 / int(cat.buildings[bid]["launch_ticks"])


## What shooting from behind the front and hitting neighbours are worth in a
## crowd, tuned with tools/bot_ladder.gd: with less for range, bots painted
## melee troops only and lost to anyone who shoots.
const RANGED_PCT := 800
const SPLASH_PCT := 300


## Damage per second times health of troop `a` against troop `b`.
static func _power(cat: RefCounted, a: Dictionary, b: Dictionary) -> int:
	var dmg: int = cat.hit_damage(a, b["armor"], int(b["padding"]), 1, bool(a.get("pursuit", false)) and bool(b["ranged"]))
	var p := dmg * 100 / int(a["gap_ticks"]) * int(a["hp"]) / 10
	p = p * 100 / (100 - int(a.get("dodge_pct", 0)))   # dodging is worth health
	if bool(a["ranged"]):
		p = p * RANGED_PCT / 100
	if bool(a["splash"]):
		p = p * SPLASH_PCT / 100
	return p


## The family's troop painting this seat has fewest of; ties go by `roles`.
func _troops_of(cat: RefCounted, family: String, mine: Array, roles: Array) -> String:
	var best := ""
	var fewest := 0
	for role in roles:
		var id: String = cat.painting_of(family, role)
		var n := mine.filter(func(p): return p["building"] == id).size()
		if id != "" and (best == "" or n < fewest):
			best = id
			fewest = n
	return best


static func _economy_building(cat: RefCounted) -> String:
	for id in cat.buildings:
		if not cat.buildings[id]["income"].is_empty():
			return id
	return ""


static func _idle(w: Dictionary) -> bool:
	var kind := str(w.get("job", {}).get("kind", ""))
	return int(w.get("dead_until", 0)) == 0 and (kind == "" or kind == "move") and w.get("queue", []).is_empty()


func _build_goal(sim: RefCounted, s: Dictionary, name: String, bid: String, builder_id: String) -> Dictionary:
	var none := _goal(name, 0, {})
	if bid == "":
		return none
	var w: Dictionary = sim.builder(s, builder_id)
	if w.is_empty() or not _idle(w) or sim.build_block_reason(s, builder_id, bid) != "":
		return none
	var at := free_build_point(sim, seat_id, sim.builder_at(w, int(sim.state["tick"])))
	if at.is_empty():
		return none
	var cmd := {"type": "build", "building": bid, "at": at}
	if builder_id != LEAD:
		cmd["builder"] = builder_id
	return _goal(name, int(sim.catalog.buildings[bid]["build_cost"]), cmd)


## The cheapest legal upgrade to `max_tier` or below, in workshops of
## `family` ("" = any).
func _upgrade_goal(sim: RefCounted, s: Dictionary, mine: Array, max_tier: int, family: String) -> Dictionary:
	var best := _goal("upgrade", 0, {})
	var best_key := []
	for p in mine:
		var b: Dictionary = sim.catalog.buildings[p["building"]]
		if family != "" and not b["families"].has(family):
			continue
		if int(p["tier"]) >= max_tier or not p["upgrade"].is_empty() or b["heroes"]:
			continue   # the Hero Painting has its own goal
		if b["role"] == "siege" and sim.waves != null:
			continue
		# A printed unit at the next tier is named; any other tier is a
		# rank-up ("") of the current unit, as for galleries.
		var nexts: Array = b["tree"].get(p["unit"], [])
		var to := ""
		if not nexts.is_empty() and int(sim.catalog.units[nexts[0]]["tier"]) == int(p["tier"]) + 1:
			to = nexts[0]
		if sim.upgrade_block_reason(s, p, to) != "":
			continue
		# Of paintings at one tier, troops first: siege wins nothing alone.
		var key := [int(p["tier"]), int(b["role"] == "siege" and family == ""), int(p["id"])]
		if best_key.is_empty() or key < best_key:
			best_key = key
			best = _goal("upgrade", sim.upgrade_price(p), {"type": "upgrade", "producer": p["id"], "to": to})
	return best


## Stage 3 policy: once a workshop runs, put a Lookout on the free pad
## farthest out.
func _ridge_goal(sim: RefCounted, s: Dictionary) -> Dictionary:
	var none := _goal("ridge", 0, {})
	var team := int(s["team"])
	# One each, though the rules set no limit: more troops serve a bot better.
	if sim.state["structures"].any(func(st): return st["kind"] == "ridge" and int(st["seat"]) == seat_id) or not _idle(sim.lead_builder(s)):
		return none
	# Bots only build out there while their outer tower covers the ridge;
	# past that a Lookout falls fast and rebuilding it wastes the coins.
	# With several lanes it goes beside one that still has its outer tower:
	# the seat's own lane first.
	var lanes: Array = sim.state["structures"].filter(func(st): return st["kind"] == "outer" and int(st["team"]) == team).map(func(st): return int(st.get("lane", 0)))
	if lanes.is_empty():
		return none
	var home: int = sim.home_lane(seat_id)
	var lane: int = home if lanes.has(home) else lanes[0]
	var ridge: Dictionary = sim.catalog.defenses["ridge"]
	for pad in range(sim.pad_count() - 1, -1, -1):
		if sim.lane_of_pad(pad) == lane and sim.tower_block_reason(s, pad) == "":
			return _goal("ridge", int(ridge["tiers"][ridge["first"]]["cost"]), {"type": "build_tower", "pad": pad})
	return none


func _tower_upgrade_goal(sim: RefCounted, s: Dictionary, top: int) -> Dictionary:
	var ridge: Dictionary = sim.catalog.defenses["ridge"]
	for st in sim.state["structures"]:
		if st["kind"] == "ridge" and int(st["seat"]) == seat_id and st["upgrade"].is_empty():
			var nexts: Array = ridge["tiers"][st["tower"]]["next"].filter(func(to): return sim.tower_upgrade_block_reason(s, st, to) == "")
			if not nexts.is_empty() and int(ridge["tiers"][nexts[0]]["tier"]) <= top:
				return _goal("tower_upgrade", int(ridge["tiers"][nexts[0]]["cost"]), {"type": "upgrade_tower", "structure": st["id"], "to": nexts[0]})
	return _goal("tower_upgrade", 0, {})


## The Hero Painting, then heroes up to the policy's `max_heroes`, starting
## with the family the bot opened with; every other seat starts with the
## ranged hero, so teammates bring different ones (GDD 19).
func _hero_goal(sim: RefCounted, s: Dictionary) -> Dictionary:
	var none := _goal("hero", 0, {})
	var cat: RefCounted = sim.catalog
	if sim.owned_count(s, cat.hero_building()) == 0:
		return _build_goal(sim, s, "hero", cat.hero_building(), LEAD)
	if sim.hero_count(s) >= int(policy.get("max_heroes", 1)):
		return none
	var ids: Array = cat.heroes_of(families(sim))
	for k in ids.size():
		var id: String = ids[(k + seat_id % 2) % ids.size()]
		if sim.hero_block_reason(s, id) == "":
			return _goal("hero", int(sim.hero_rules(int(s["seat"]), id)["cost"]), {"type": "hire_hero", "hero": id})
	return none


## The Hero Painting's next tier, up to `top`.
func _hero_painting_goal(sim: RefCounted, s: Dictionary, top: int) -> Dictionary:
	var p: Dictionary = sim.owned_painting(s, sim.catalog.hero_building())
	if p.is_empty() or int(p["tier"]) >= top or sim.upgrade_block_reason(s, p, "") != "":
		return _goal("hero_painting", 0, {})
	return _goal("hero_painting", sim.upgrade_price(p), {"type": "upgrade", "producer": p["id"], "to": ""})


## The free cell of the seat's yard nearest a map point (ties: column,
## then row), as [x, y], or [] when the yard is full.
static func free_build_point(sim: RefCounted, seat_id: int, near: Vector2i) -> Array:
	# Nearest first, so the search ends at the first free cell.
	var cells: Array = sim.yard_cells(seat_id)
	var order: Array = []
	for i in cells.size():
		var p: Vector2i = cells[i][2]
		var dx := p.x - near.x
		var dy := p.y - near.y
		order.append([dx * dx + dy * dy, i])
	order.sort()
	for o in order:
		var cell: Array = cells[o[1]]
		if sim.yard_block_reason(seat_id, cell) == "":
			return [cell[2].x, cell[2].y]
	return []
