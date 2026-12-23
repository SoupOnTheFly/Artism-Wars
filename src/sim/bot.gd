## A bot occupying one player seat. It only makes purchases, through the
## same commands and validation as a human (GDD 19). Troops are never
## steered by bots; the team CPU inside the simulation fights.
##
## Each review the bot walks an ordered list of goals and acts on the first
## one it can pursue: when that goal is affordable it buys it (one purchase
## per review), otherwise it saves for it. Which goals a difficulty uses
## comes from data/rules/ai.json. The starting family rotates through the
## seat's loadout by match seed and seat; upgrade branches counter the enemy's most common armor.
extends RefCounted

const LEAD := "lead"
const MERCHANT := "merchant"
## Attack type that beats each armor class (GDD 7, 13).
const COUNTER := {"light": "slashing", "medium": "piercing", "heavy": "blunt"}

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
	# Continue the seat's command numbering (a takeover follows a human).
	_seq = maxi(_seq, int(s["last_seq"]))
	var order := _lane_order(sim, s, t)
	if not order.is_empty():
		_seq += 1
		order["seat"] = seat_id
		order["seq"] = _seq
		return [order]
	for goal in _goals(sim, s, t):
		var cmd: Dictionary = goal["cmd"]
		if cmd.is_empty():
			continue
		last_goal = str(goal["name"])
		if int(s["coins"]) < int(goal["cost"]):
			return []   # save for it
		_seq += 1
		cmd["seat"] = seat_id
		cmd["seq"] = _seq
		return [cmd]
	last_goal = ""
	return []


## Tick of the last lane order: a bot changes its mind about lanes slowly.
var _lane_tick := -(1 << 30)
const LANE_REST_S := 10
## A lane needs help once this many enemies are on our half of it.
const LANE_ALARM := 3


## Maps with several lanes: which painting should send its troops elsewhere,
## or {} when all is well. The first troop painting and all siege go to the
## seat's own lane, each further troop painting to the next one along.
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
		var siege: bool = sim.catalog.buildings[p["building"]]["class"] == "advanced"
		want.append(home if siege else (home + troops) % sim.lane_count())
		troops += 0 if siege else 1
	var alarm := _threatened_lane(sim, int(s["team"])) if bool(policy.get("defend_when_pushed", false)) else -1
	if alarm >= 0 and not want.has(alarm):
		for i in shops.size():
			if sim.catalog.buildings[shops[i]["building"]]["class"] != "advanced":
				want[i] = alarm
				break
	var order := {}
	for i in shops.size():
		if int(shops[i]["lane"]) != int(want[i]):
			order = {"type": "set_lane", "producer": shops[i]["id"], "lane": want[i]}
			break
	var rally := alarm if alarm >= 0 else home
	if order.is_empty() and int(s["rally_lane"]) != rally:
		order = {"type": "rally_lane", "lane": rally}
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
func _goals(sim: RefCounted, s: Dictionary, t: int) -> Array:
	var cat: RefCounted = sim.catalog
	var fams := families(sim)
	var main_f: String = fams[0]
	var mine: Array = sim.state["producers"].filter(func(p): return int(p["seat"]) == seat_id)
	var building := _constructing(s)
	var shops := mine.filter(func(p): return cat.buildings[p["building"]]["income"].is_empty())
	var count := shops.size() + building
	var out: Array = []
	# 1. Opening: a basic workshop of the starting family in the yard.
	if count == 0:
		out.append(_build_goal(sim, s, "opening", _basic_of(cat, main_f, mine, policy.get("paint_first", [])), LEAD))
		return out
	# 1b. Under pressure, with production running, shore up the towers (Mike): a ridge Lookout,
	# a rank on the most battered fixed tower, or a Lookout upgrade.
	# These are bought only when the coins are already there, never saved
	# for, so a push does not starve the paintings that win the game.
	if count >= 2 and _pushed(sim, s):
		var guards: Array = [_fixed_upgrade_goal(sim, s), _tower_upgrade_goal(sim, s)]
		if bool(policy.get("ridge_tower", false)):
			guards.push_front(_ridge_goal(sim, s))
		for g in guards:
			if not g["cmd"].is_empty() and int(s["coins"]) >= int(g["cost"]):
				out.append(g)
				break
	# 2. Earn the first badge: a basic workshop to tier 2.
	if not s["badges"].has(main_f):
		out.append(_upgrade_goal(sim, s, mine, 2, main_f))
	# 2b. The balance lab's wide opening: this many troop paintings before
	# siege, one family after the other.
	if count < int(policy.get("early_workshops", 0)):
		out.append(_build_goal(sim, s, "workshop", _basic_of(cat, fams[count % fams.size()], mine, policy.get("paint_first", [])), LEAD))
	# 3. Siege: the advanced workshop of the family, once the badge allows it.
	if bool(policy.get("siege", true)) and not mine.any(func(p): return cat.buildings[p["building"]]["class"] == "advanced"):
		out.append(_build_goal(sim, s, "siege", _advanced_of(cat, main_f), LEAD))
	# 4. Finish one branch: tier 3 on the main family.
	out.append(_upgrade_goal(sim, s, mine, 3, main_f))
	# 5. A ridge tower once the first branch is done, while the outer
	# tower still protects the build.
	if bool(policy.get("ridge_tower", false)):
		out.append(_ridge_goal(sim, s))
	# 6. Economy, once the first branch is finished: hire the merchant and paint galleries (Mike).
	var want_galleries := int(policy.get("galleries", 0))
	if want_galleries > 0:
		var galleries := mine.filter(func(p): return not cat.buildings[p["building"]]["income"].is_empty()).size()
		if not sim.has_specialist(s, MERCHANT):
			out.append(_recruit_goal(sim, s, MERCHANT))
		elif galleries < want_galleries:
			out.append(_build_goal(sim, s, "gallery", _economy_building(cat), MERCHANT))
	# 7. More workshops up to the difficulty's count, then a second family.
	if count < int(policy.get("max_workshops", 2)):
		var f2: String = fams[1] if bool(policy.get("second_family", false)) and count >= 2 else main_f
		out.append(_build_goal(sim, s, "workshop", _basic_of(cat, f2, mine, policy.get("paint_first", [])), LEAD))
	# 8. Upgrade every workshop before heroes and paid troops: tier 1
	# troops barely scratch padded tier 3 ones.
	if bool(policy.get("upgrades", true)):
		out.append(_upgrade_goal(sim, s, mine, 3, ""))
	# 9. Heroes when allies can cover the wait.
	if bool(policy.get("heroes", false)) and count >= int(policy.get("hero_after_workshops", 3)):
		out.append(_hero_goal(sim, s, t))
	# 10. One paid assault unit at a time.
	if bool(policy.get("direct", false)):
		for f in fams:
			out.append(_direct_goal(sim, s, f))
	# 11. Ridge tower upgrades, then ranks on the starting towers.
	if bool(policy.get("tower_upgrades", false)):
		out.append(_tower_upgrade_goal(sim, s))
		out.append(_fixed_upgrade_goal(sim, s))
	# 12. Past tier 3, up to the difficulty's top tier (Mike: tier 10).
	if bool(policy.get("upgrades", true)) and int(policy.get("max_tier", 3)) > 3:
		out.append(_upgrade_goal(sim, s, mine, int(policy.get("max_tier", 3)), ""))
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
## (ties: lowest id). Any teammate may pay for it.
func _fixed_upgrade_goal(sim: RefCounted, s: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	for st in sim.state["structures"]:
		if st["kind"] == "ridge" or sim.fixed_upgrade_block_reason(s, st) != "":
			continue
		if best.is_empty() or int(st["hp"]) * int(best["max_hp"]) < int(best["hp"]) * int(st["max_hp"]):
			best = st
	if best.is_empty():
		return _goal("fixed_upgrade", 0, {})
	var rank: Dictionary = sim.fixed_rank(best, int(best["rank"]) + 1)
	return _goal("fixed_upgrade", int(rank["cost"]), {"type": "upgrade_fixed", "structure": best["id"]})


func _constructing(s: Dictionary) -> int:
	var n := 0
	for w in s["builders"]:
		if w["job"].get("kind", "") == "construct" and str(w["id"]) != MERCHANT:
			n += 1
	return n


## The family's troop painting this seat has fewest of, so a family with an
## air and a ground painting fields both. Ties: walking troops first (they
## hold the road and escort flying siege), then `first` (the balance lab
## asks for certain paintings), then catalog order.
static func _basic_of(cat: RefCounted, family: String, mine: Array, first: Array = []) -> String:
	var best := ""
	var best_key := []
	for id in cat.buildings:
		var b: Dictionary = cat.buildings[id]
		if b["class"] != "basic" or b["families"] != [family]:
			continue
		var key := [mine.filter(func(p): return p["building"] == id).size(), int(cat.units[b["root"]]["flying"]), first.find(id) if first.has(id) else first.size()]
		if best == "" or key < best_key:
			best = id
			best_key = key
	return best


static func _economy_building(cat: RefCounted) -> String:
	for id in cat.buildings:
		if not cat.buildings[id]["income"].is_empty():
			return id
	return ""


static func _advanced_of(cat: RefCounted, family: String) -> String:
	for id in cat.buildings:
		var b: Dictionary = cat.buildings[id]
		if b["class"] == "advanced" and b["families"] == [family]:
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
## `family` ("" = any). The branch counters the enemy's armor when the
## policy says so, otherwise it is the first branch.
func _upgrade_goal(sim: RefCounted, s: Dictionary, mine: Array, max_tier: int, family: String) -> Dictionary:
	var best := _goal("upgrade", 0, {})
	var best_key := []
	for p in mine:
		var b: Dictionary = sim.catalog.buildings[p["building"]]
		if family != "" and not b["families"].has(family):
			continue
		if int(p["tier"]) >= max_tier or not p["upgrade"].is_empty():
			continue
		# A printed unit at the next tier is a branch to pick; any other tier
		# is a rank-up ("") of the current unit, as for galleries.
		var branches: Array = b["tree"].get(p["unit"], [])
		var to := ""
		if b["income"].is_empty() and not branches.is_empty() and int(sim.catalog.units[branches[0]]["tier"]) == int(p["tier"]) + 1:
			to = _pick_branch(sim, branches)
		if sim.upgrade_block_reason(s, p, to) != "":
			continue
		var key := [int(p["tier"]), int(p["id"])]
		if best_key.is_empty() or key < best_key:
			best_key = key
			best = _goal("upgrade", sim.upgrade_price(p), {"type": "upgrade", "producer": p["id"], "to": to})
	return best


func _pick_branch(sim: RefCounted, branches: Array) -> String:
	if branches.is_empty():
		return ""
	if not bool(policy.get("counter", false)) or branches.size() == 1:
		return branches[0]
	var want: String = COUNTER.get(_enemy_armor(sim), "")
	for to in branches:
		if str(sim.catalog.units[to]["attack"]) == want:
			return to
	return branches[0]


## The most common armor among visible enemy troops (ties: light first).
func _enemy_armor(sim: RefCounted) -> String:
	var team := int(sim.seat(seat_id)["team"])
	var counts := {"light": 0, "medium": 0, "heavy": 0}
	for u in sim.state["units"]:
		if int(u["team"]) != team:
			var a := str(sim.catalog.units[u["unit"]]["armor"])
			if counts.has(a):
				counts[a] = int(counts[a]) + 1
	var best := "light"
	for a in ["light", "medium", "heavy"]:
		if int(counts[a]) > int(counts[best]):
			best = a
	return best


func _recruit_goal(sim: RefCounted, s: Dictionary, family: String) -> Dictionary:
	var none := _goal("merchant", 0, {})
	if sim.has_specialist(s, family) or sim.recruit_pending(s, family):
		return none
	if not _idle(sim.lead_builder(s)):
		return none
	return _goal("merchant", int(sim.catalog.specialists[family]["cost"]), {"type": "recruit", "family": family})


## Stage 3 policy: once a workshop runs, put a Lookout on the free pad
## farthest out.
func _ridge_goal(sim: RefCounted, s: Dictionary) -> Dictionary:
	var none := _goal("ridge", 0, {})
	var team := int(s["team"])
	if str(s["ridge"]) != "" or not _idle(sim.lead_builder(s)):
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


func _tower_upgrade_goal(sim: RefCounted, s: Dictionary) -> Dictionary:
	var ridge: Dictionary = sim.catalog.defenses["ridge"]
	for st in sim.state["structures"]:
		if st["kind"] == "ridge" and int(st["seat"]) == seat_id and st["upgrade"].is_empty():
			var nexts: Array = ridge["tiers"][st["tower"]]["next"]
			if not nexts.is_empty():
				return _goal("tower_upgrade", int(ridge["tiers"][nexts[0]]["cost"]), {"type": "upgrade_tower", "structure": st["id"], "to": nexts[0]})
	return _goal("tower_upgrade", 0, {})


## Hero Club, then the Captain's Pin (elite policy), then a hero.
func _hero_goal(sim: RefCounted, s: Dictionary, t: int) -> Dictionary:
	var none := _goal("hero", 0, {})
	if not _idle(sim.lead_builder(s)):
		return none
	var h: Dictionary = sim.catalog.assaults["heroes"]
	if not bool(s["hero_club"]):
		return _goal("hero", int(h["club"]["cost"]), {"type": "hero_club"}) if sim.hero_block_reason(s, "club", t) == "" else none
	var elite := bool(policy.get("elite_heroes", false))
	if elite and not bool(s["hero_pin"]):
		return _goal("hero", int(h["pin"]["cost"]), {"type": "hero_pin"}) if sim.hero_block_reason(s, "pin", t) == "" else none
	var ids: Array = h["roster"].keys()
	ids.sort()
	var pick := ""
	for id in ids:
		if bool(h["roster"][id]["elite"]) == elite:
			pick = id
			break
	# Rotate the hero by seat so teammates bring different auras (GDD 19),
	# taking the next free one when the bot leads several (Mike).
	if sim.hero_count(s) >= int(policy.get("max_heroes", 1)):
		return none
	var same: Array = ids.filter(func(id): return bool(h["roster"][id]["elite"]) == elite)
	pick = ""
	for k in same.size():
		var id: String = same[(seat_id + k) % same.size()]
		if sim.hero_block_reason(s, id, t) == "":
			pick = id
			break
	if pick == "":
		return none
	return _goal("hero", int(h["roster"][pick]["cost"]), {"type": "hire_hero", "hero": pick})


func _direct_goal(sim: RefCounted, s: Dictionary, family: String) -> Dictionary:
	var none := _goal("assault", 0, {})
	var a: Dictionary = sim.catalog.assaults
	if not a["direct_orders"].has(family) or sim.direct_block_reason(s, family) != "":
		return none
	if sim.direct_units_of_seat(seat_id) > 0:
		return none
	if not _idle(sim.lead_builder(s)):
		return none
	return _goal("assault", int(a["direct_orders"][family]["cost"]), {"type": "order_direct", "family": family})


## The free cell of the seat's yard nearest a map point (ties: column,
## then row), as [x, y], or [] when the yard is full.
static func free_build_point(sim: RefCounted, seat_id: int, near: Vector2i) -> Array:
	var eco: Dictionary = sim.catalog.economy
	var best: Array = []
	var best_d2 := 1 << 62
	for col in int(eco["yard_columns"]):
		for row in int(eco["yard_rows"]):
			var p: Vector2i = sim.yard_point(seat_id, col, row)
			if sim.placement_block_reason(p.x, p.y, int(sim.seat(seat_id)["team"])) != "":
				continue
			var dx := p.x - near.x
			var dy := p.y - near.y
			if dx * dx + dy * dy < best_d2:
				best_d2 = dx * dx + dy * dy
				best = [p.x, p.y]
	return best
