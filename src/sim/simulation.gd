## The one authoritative match simulation (GDD sections 3-8, 13, 18).
##
## Used unchanged by the multiplayer host, offline Singleplayer, a client's
## replay verifier and the automated tests. It has no nodes, no floats, no
## wall clock and no randomness outside its own seeded stream, so the same
## settings plus the same command log always give the same state hash.
##
## Coordinates: a unit has `pos` along the route and `lat` across the lane,
## both in integer map units (200 per tile). Team 0's stronghold gate is at
## pos 0 and team 1's at the route length; lat 0 is the lane's centerline.
## Units have round bodies and never overlap (no stacking).
##
## Workers and paintings live off the road, so they use map coordinates
## instead: `at` = [x, y] in map units (x right, y down, the map JSON's
## tiles times 200). road_to_map() and map_to_road() convert between the
## two with integer math.
extends RefCounted

const Tally := preload("res://src/sim/tally.gd")
const Waves := preload("res://src/sim/waves.gd")
const OUTCOME_WIN := "win"
const OUTCOME_DRAW := "draw"
const LEAD := "lead"

var catalog: RefCounted
var settings: Dictionary
var map: Dictionary
## Ridge and wall geometry as it lies on this map (catalog.match_map).
var terrain: Dictionary
## Teams that gave up this tick (the match ends within it).
var _surrendered: Array = []
## Everything that defines the match. Hashed for result checks.
var state: Dictionary = {}
## tick -> Array of commands waiting to be processed on that tick.
var pending: Dictionary = {}
## Every command handed to the simulation, in processing order. Replaying
## this list against the same settings reproduces the match exactly.
var command_log: Array = []
## Events produced by the most recent step (launches, rejections, deaths...).
var events: Array = []
## Test hook: uphill rolls to use before drawing from the combat stream.
var injected_rolls: Array = []
## What each seat did, for the statistics page (tally.gd). Not match state.
var tally: RefCounted
## Boss waves instead of an enemy team (waves.gd), or null.
var waves: RefCounted
## Troops waiting at their post this tick (boss waves): they don't wander.
var _resting: Dictionary = {}


func _init(p_catalog: RefCounted, p_settings: Dictionary) -> void:
	catalog = p_catalog
	settings = p_settings.duplicate(true)
	var counts := [0, 0]
	for s in settings["seats"]:
		counts[int(s["team"])] += 1
	for s in settings["seats"]:
		var own: Dictionary = catalog.pointed_units(s.get("points", {}))
		if not own.is_empty():
			_own_rules[int(s["seat"])] = own
			_own_heroes[int(s["seat"])] = catalog.pointed_heroes(s["points"])
	map = catalog.match_map(settings.get("map", "straight"), maxi(counts[0], counts[1]))
	terrain = map["terrain"]
	_lanes = map["lanes"]
	_multi = not _lanes.is_empty()
	_pace = settings.get("pace", catalog.match_pace(int(settings.get("time_limit_minutes", 0))))   # the tutorial brings its own
	_scale_fixed_defenses()
	if settings.has("waves"):
		waves = Waves.new(catalog, settings, int(map["length_units"]), lane_count())
	_init_state()
	tally = Tally.new(state["seats"].filter(func(s): return s["kind"] != "waves"), catalog.progression["performance"]["score"])


## The chosen match length's money and defenses (catalog.match_pace).
var _pace: Dictionary = {}


## Coins at this match's pace: short matches pay more (Mike, Dec 24).
func paced(coins: int) -> int:
	return coins * int(_pace["money_pct"]) / 100


## What the trickle pays every seat at tick `t`. Rounding evens out over time.
func trickle_at(t: int) -> int:
	var k := t / int(catalog.economy["income_every_ticks"])
	var each := int(catalog.economy["income_coins"])
	return paced(each * k) - paced(each * (k - 1))


## What a seat's galleries add to its income, in hundredths of a coin per
## minute at this match's pace (whole numbers, so nothing is lost).
func gallery_rate(seat_id: int) -> int:
	var per_minute := 0
	for p in state["producers"]:
		if int(p["seat"]) == seat_id:
			var income: Array = catalog.buildings[p["building"]]["income"]
			if not income.is_empty():
				per_minute += int(income[int(p["tier"]) - 1])
	return paced(per_minute * 100)


## The tick the final push begins (Mike, Dec 24: a timed match should end in
## a fight, not a draw), or -1 without a time limit.
func push_start() -> int:
	var limit := int(state["time_limit_ticks"])
	if limit <= 0:
		return -1
	var ml: Dictionary = catalog.economy["match_length"]
	return maxi(limit - clampi(limit * int(ml["push_pct"]) / 100, int(ml["push_min_ticks"]), int(ml["push_max_ticks"])), 0)


func in_final_push(t: int) -> bool:
	var start := push_start()
	return start >= 0 and t >= start


## Seat -> unit id -> rules, for creatures whose player moved their stat
## points (Mike, Dec 22). Everything else follows the catalog.
var _own_rules: Dictionary = {}
## Seat -> hero id -> hero_rules, likewise.
var _own_heroes: Dictionary = {}


## The rules of one seat's kind of troop.
func unit_rules(seat_id: int, unit_id: String) -> Dictionary:
	if not _own_rules.is_empty() and _own_rules.has(seat_id) and _own_rules[seat_id].has(unit_id):
		return _own_rules[seat_id][unit_id]
	return catalog.units[unit_id]


## The rules of a live troop.
func rules_of(u: Dictionary) -> Dictionary:
	if _own_rules.is_empty():
		return catalog.units[u["unit"]]
	return unit_rules(int(u["seat"]), u["unit"])


## A hero's price, summoning time and ability (fighting stats are in
## unit_rules). Asked per seat, so that a seat may bring heroes of its own.
func hero_rules(seat_id: int, hero_id: String) -> Dictionary:
	if not _own_heroes.is_empty() and _own_heroes.has(seat_id) and _own_heroes[seat_id].has(hero_id):
		return _own_heroes[seat_id][hero_id]
	return catalog.assaults["heroes"]["roster"][hero_id]


# --- setup ---------------------------------------------------------------

func _init_state() -> void:
	var eco: Dictionary = catalog.economy
	var seats: Array = []
	var team_counts := [0, 0]
	for s in settings["seats"]:
		team_counts[int(s["team"])] += 1
		seats.append({
			"seat": int(s["seat"]),
			"team": int(s["team"]),
			"kind": str(s.get("kind", "human")),
			"coins": paced(int(eco["start_coins"])),
			"coin_part": 0,   # the galleries' fraction of a coin (_pay_galleries)
			"last_seq": -1,
			# The families this seat brought to the battle (Mike, Dec 21).
			"families": catalog.clean_loadout(s["families"]) if s.has("families") else catalog.progression["starters"].duplicate(),
			"builders": [],
		})
	seats.sort_custom(func(a, b): return a["seat"] < b["seat"])
	# N is the larger starting team's seat count (GDD 11). Never changes.
	var n := maxi(maxi(team_counts[0], team_counts[1]), 1)
	var sh_hp := int(catalog.defenses["stronghold"]["hp_per_seat_count"]) * n * int(_pace["defense_pct"]) / 100
	var limit_minutes := int(settings.get("time_limit_minutes", 0))
	state = {
		"tick": 0,
		"next_id": 1,
		"n": n,
		"troop_cap": int(eco["troops_per_team"]),
		"time_limit_ticks": limit_minutes * 60 * catalog.tps,
		"result": {},
		"seats": seats,
		"producers": [],
		"units": [],
		"strongholds": [
			{"team": 0, "hp": sh_hp, "max_hp": sh_hp, "pos": 0},
			{"team": 1, "hp": sh_hp, "max_hp": sh_hp, "pos": int(map["length_units"])},
		],
		"rng": int(settings.get("seed", 1)) & 0x7fffffff,
		# Uphill rolls use their own stream (GDD 14).
		"combat_rng": (int(settings.get("seed", 1)) * 7919 + 104729) & 0x7fffffff,
		"structures": [],
	}
	if bool(settings.get("defenses", true)):
		_place_fixed_defenses()
	if bool(settings.get("monsters", false)):
		# Only there when the match has them, so other matches are untouched.
		state["monsters"] = {"next": warmup_end() + _monster_wait("first_ticks"), "count": 0, "live": [], "boons": [{}, {}]}
	for s in seats:
		if s["kind"] != "waves":
			s["builders"].append(_new_builder(LEAD, "", home_point(int(s["seat"]))))
	if waves != null:
		state["waves"] = waves.start_state(warmup_end())
		state["troop_cap"] = int(waves.rules["troops_per_player"]) * waves.players


## Live troops this seat may have (Mike, Dec 24): its team's troops split
## evenly over the team's seats, so both teams field the same number.
func troop_cap(seat_id: int) -> int:
	var team := int(seat(seat_id)["team"])
	var mates := 0
	for s in state["seats"]:
		if int(s["team"]) == team:
			mates += 1
	return int(state["troop_cap"]) / mates


func _new_builder(id: String, family: String, at: Vector2i) -> Dictionary:
	var hp := int(catalog.economy["builder_hp"])
	return {"id": id, "family": family, "at": [at.x, at.y], "hp": hp, "max_hp": hp, "dead_until": 0, "job": {}, "queue": []}


## Six active towers per side from the first tick (GDD 11): the outer and
## inner lane towers beside the road, and four guards around the gate.
## With several lanes each one has its own outer and inner tower.
func _place_fixed_defenses() -> void:
	var fixed: Dictionary = catalog.defenses["fixed_conv"]
	var side := int(map["ridge_side"])
	for team in [0, 1] if waves == null else [Waves.DEFENDERS]:
		for lane in lane_count():
			for kind in ["outer", "inner"]:
				var f: Dictionary = fixed[kind]
				var pos := pos_of(team, int(f["d_units"]) + int(map["defense_shift_units"]))
				var lat := lane_center(lane, pos) - side * (lane_half(lane, pos) + int(f["offset_units"]))
				var st := _add_fixed(team, kind, pos, lat)
				if _multi:
					st["lane"] = lane
		for spot in fixed["guard"]["spots_units"]:
			_add_fixed(team, "guard", pos_of(team, int(spot[0])), int(spot[1]))


## A fixed tower at the tier its kind starts the match with.
func _add_fixed(team: int, kind: String, pos: int, lat: int) -> Dictionary:
	var rank := int(catalog.defenses["fixed_conv"][kind]["start_rank"])
	var st := _add_structure(team, kind, pos, lat, 0, int(fixed_ranks(kind)[rank - 1]["hp_per_n"]) * int(state["n"]))
	st["rank"] = rank
	return st


func _add_structure(team: int, kind: String, pos: int, lat: int, level: int, hp: int) -> Dictionary:
	var st := {"id": _new_id(), "team": team, "kind": kind, "tower": "", "seat": -1, "pad": -1,
		"pos": pos, "lat": lat, "level": level, "rank": 1, "hp": hp, "max_hp": hp, "ready_tick": 0, "upgrade": {}}
	state["structures"].append(st)
	return st


# --- lanes (Mike, Dec 23: maps with two, three and four lanes) ----------------
#
# All lanes share the one road frame: `pos` runs along the road and `lat`
# across it, so distances between troops of different lanes are true. A lane
# is a centerline beside the road (catalog._lane_tables). Troops, paintings
# and lane towers carry `lane`, only on maps that have several; everywhere
# else the single lane is the road itself.

var _lanes: Array = []
var _multi := false
## Ranks of the fixed towers where this match changes them: lanes share the
## defense, and the match length scales it. "outer"/"inner"/"guard" -> [rank, ...].
var _own_ranks: Dictionary = {}


func lane_count() -> int:
	return maxi(_lanes.size(), 1)


## Lateral position of a lane's centerline at a road position.
func lane_center(lane: int, pos: int) -> int:
	return _tabled(_lanes[lane]["center"], pos) if _multi else 0


## Half width of a lane at a road position, measured across the road.
func lane_half(lane: int, pos: int) -> int:
	return _tabled(_lanes[lane]["half"], pos) if _multi else int(map["lane_half_width_units"])


func _tabled(table: PackedInt32Array, pos: int) -> int:
	var step: int = catalog.LANE_STEP
	var p := clampi(pos, 0, int(map["length_units"]))
	var i := p / step
	return table[i] + (table[i + 1] - table[i]) * (p % step) / step


## True inside any lane, which runs on past each gate to the rally point.
func in_any_lane(pos: int, lat: int) -> bool:
	var ext := int(map["rally_behind_units"])
	if pos < -ext or pos > int(map["length_units"]) + ext:
		return false
	for k in lane_count():
		if absi(lat - lane_center(k, pos)) <= lane_half(k, pos):
			return true
	return false


## The lane a seat starts out with: its team's seats spread over the lanes
## from top to bottom as their yards lie, one alone takes the middle.
func home_lane(seat_id: int) -> int:
	if not _multi:
		return 0
	var team := int(seat(seat_id)["team"])
	var yards: Array = []
	for s in state["seats"]:
		if int(s["team"]) == team:
			var id := int(s["seat"])
			yards.append([_yard_offset(id).y, id])
	yards.sort()
	for k in yards.size():
		if int(yards[k][1]) == seat_id:
			return (2 * k + 1) * lane_count() / (2 * yards.size())
	return 0


## The lane a new painting at this road position sends its troops to: the
## nearest one, or the seat's own when it stands in the team's grounds.
func default_lane(seat_id: int, pos: int, lat: int) -> int:
	if not _multi:
		return 0
	if d_of(int(seat(seat_id)["team"]), pos) < int(terrain["wall_d_units"]):
		return home_lane(seat_id)
	var best := 0
	for k in lane_count():
		if absi(lat - lane_center(k, pos)) < absi(lat - lane_center(best, pos)):
			best = k
	return best


## Lane towers split the defense between the lanes: `defense_pct` of the
## health, rate of fire and upgrade price they have on a map with one lane.
## The match length then scales the health and hits of every fixed tower.
func _scale_fixed_defenses() -> void:
	if _multi:
		_scale_lane_towers()
	if int(_pace["defense_pct"]) == 100 and int(_pace["tower_hit_pct"]) == 100:
		return
	for kind in catalog.defenses["fixed_conv"]:
		_own_ranks[kind] = fixed_ranks(kind).map(func(r):
			var own: Dictionary = r.duplicate()
			own["hp_per_n"] = maxi(int(r["hp_per_n"]) * int(_pace["defense_pct"]) / 100, 1)
			own["hit"] = maxi(int(r["hit"]) * int(_pace["tower_hit_pct"]) / 100, 1)
			return own)


func _scale_lane_towers() -> void:
	var pct := int(map["lane_rules"]["defense_pct"])
	for kind in ["outer", "inner"]:
		var ranks: Array = catalog.defenses["fixed_conv"][kind]["ranks"].map(func(r): return r.duplicate())
		for r in ranks:
			r["hp_per_n"] = int(r["hp_per_n"]) * pct / 100
			r["gap_ticks"] = int(r["gap_ticks"]) * 100 / pct
			if r.has("cost"):
				r["cost"] = maxi(int(r["cost"]) * pct / 100 / 5 * 5, 5)
		_own_ranks[kind] = ranks


## Every rank of a kind of fixed tower on this map.
func fixed_ranks(kind: String) -> Array:
	return _own_ranks[kind] if _own_ranks.has(kind) else catalog.defenses["fixed_conv"][kind]["ranks"]


## Where to walk toward a goal further along the road: a few tiles ahead
## in the lane, keeping one's own track, while the lane still bends there.
func _along_lane(lane: int, x: int, y: int, goal: Vector2i, r: int) -> Vector2i:
	if not _multi:
		return goal
	var ahead := 3 * int(catalog.units_per_tile)
	var bend := int(map["lane_rules"]["fan_end"])
	var length := int(map["length_units"])
	var straight: bool = mini(x, goal.x) >= bend and maxi(x, goal.x) <= length - bend
	if straight or absi(goal.x - x) <= ahead:
		return goal
	var nx := x + signi(goal.x - x) * ahead
	var half := maxi(lane_half(lane, nx) - r, 0)
	return Vector2i(nx, lane_center(lane, nx) + clampi(y - lane_center(lane, x), -half, half))


# --- road geometry (GDD 10, 12, 14) -------------------------------------------

## Distance outward from a team's gate for a route position, and back.
func d_of(team: int, pos: int) -> int:
	return pos if team == 0 else int(map["length_units"]) - pos


func pos_of(team: int, d: int) -> int:
	return d if team == 0 else int(map["length_units"]) - d


## Elevation of a point: 1 on either team's ridge or the upper half of its
## ramps, 0 everywhere else (the road, courts and lane towers).
func level_at(pos: int, lat: int) -> int:
	var tr: Dictionary = terrain
	if _multi:
		return 1 if _ridge_at(pos, lat, int(tr["level_one_offset_units"]), 0) >= 0 else 0
	var o := int(map["ridge_side"]) * lat - int(map["lane_half_width_units"])
	if o < int(tr["level_one_offset_units"]):
		return 0
	var rh := int(tr["ramp_half_width_units"])
	for team in [0, 1]:
		var d := d_of(team, pos)
		if d >= int(tr["exit_d_units"]) - rh and d <= int(tr["entry_d_units"]) + rh:
			return 1
	return 0


## With several lanes: the lane whose raised ground (from `from` beyond the
## lane edge to the back of its bank) covers this point, widened along the
## road by `extra`, or -1.
func _ridge_at(pos: int, lat: int, from: int, extra: int) -> int:
	var rh := int(terrain["ramp_half_width_units"]) + extra
	var d := mini(pos, int(map["length_units"]) - pos)
	if d < int(terrain["exit_d_units"]) - rh or d > int(terrain["entry_d_units"]) + rh:
		return -1
	var back := int(terrain["back_offset_units"]) + int(terrain["bank_extra_units"])
	for k in _lanes.size():
		var o := int(map["ridge_side"]) * (lat - lane_center(k, pos)) - lane_half(k, pos)
		if o >= from and o <= back:
			return k
	return -1


## Ridge pads per team: one ridge beside every lane, numbered lane by lane.
func pad_count() -> int:
	return pads_per_lane() * lane_count()


func pads_per_lane() -> int:
	return terrain["pad_d_units"].size()


func lane_of_pad(pad: int) -> int:
	return pad / pads_per_lane()


## Road position [pos, lat] of a team's ridge pad (0-based).
func pad_point(team: int, pad: int) -> Array:
	return _by_pad(team, pad, int(terrain["pad_offset_units"]))


## Road position [pos, lat] on a pad's stretch of ridge, `offset` beyond
## the lane edge.
func _by_pad(team: int, pad: int, offset: int) -> Array:
	var pos := pos_of(team, int(terrain["pad_d_units"][pad % pads_per_lane()]))
	var lane := lane_of_pad(pad)
	return [pos, lane_center(lane, pos) + int(map["ridge_side"]) * (lane_half(lane, pos) + offset)]


## Map point [x, y] of a pad's centre (where its Lookout stands).
func pad_map_point(team: int, pad: int) -> Vector2i:
	var at := pad_point(team, pad)
	return road_to_map(int(at[0]), int(at[1]))


## Map point [x, y] where a worker stands to build on a pad: in front of it,
## toward the lane, so the finished Lookout does not hide the worker (Mike's playtest).
func pad_stand_point(team: int, pad: int) -> Vector2i:
	var at := _by_pad(team, pad, int(terrain["stand_offset_units"]))
	return road_to_map(int(at[0]), int(at[1]))


# --- field geometry (map units) ----------------------------------------------

var _segs: Array = []   # per road segment: [x, y, dx, dy, length, start pos, nx0, ny0, nx1, ny1, bent]
var _bent := false      # any segment whose lateral direction turns along it


## The road as integer segments. Lateral vectors (scaled by NORMAL_ONE)
## are the bisectors at each vertex; on a bent segment they blend from one
## end to the other, so road coordinates stay continuous round a bend.
func _route_segments() -> Array:
	if _segs.is_empty():
		var pts: Array = map["road_units"]
		var nrm: Array = map["normals"]
		var one: int = catalog.NORMAL_ONE
		var start := 0
		for i in range(1, pts.size()):
			var a: Array = pts[i - 1]
			var b: Array = pts[i]
			var length := int(map["segment_units"][i - 1])
			var dx := int(b[0]) - int(a[0])
			var dy := int(b[1]) - int(a[1])
			# A segment whose ends share its own normal maps exactly, as before.
			var own := Vector2i(roundi(-dy * one / float(length)), roundi(dx * one / float(length)))
			var n0 := Vector2i(int(nrm[i - 1][0]), int(nrm[i - 1][1]))
			var n1 := Vector2i(int(nrm[i][0]), int(nrm[i][1]))
			var bent := (n0 - own).length_squared() > 4 or (n1 - own).length_squared() > 4
			_bent = _bent or bent
			_segs.append([int(a[0]), int(a[1]), dx, dy, length, start, n0.x, n0.y, n1.x, n1.y, bent])
			start += length
		_flies_free = _segs.size() > 1
	return _segs


func _seg_index(pos: int) -> int:
	var segs := _route_segments()
	var lo := 0
	var hi := segs.size() - 1
	while lo < hi:
		var mid := (lo + hi + 1) / 2
		if pos >= int(segs[mid][5]):
			lo = mid
		else:
			hi = mid - 1
	return lo


## Lateral vector (scaled by NORMAL_ONE) of segment g at `along` units.
static func _seg_normal(g: Array, along: int) -> Vector2i:
	var l := int(g[4])
	var a := clampi(along, 0, l)
	return Vector2i((int(g[6]) * (l - a) + int(g[8]) * a) / l, (int(g[7]) * (l - a) + int(g[9]) * a) / l)


## Mike (Dec 21): on bent maps flyers leave the road and fly straight at
## their goal in map space, keeping their own map point `at`; their road
## coordinates follow from it, so they still fight whatever is in reach.
var _flies_free := false


## True on maps where flyers may leave the road (those with bends).
func flies_free() -> bool:
	_route_segments()
	return _flies_free


func _fly(u: Dictionary, want: Array, speed: int) -> void:
	var here := Vector2i(int(u["pos"]), int(u["lat"]))
	var cur := road_to_map(here.x, here.y)
	if u.has("at"):
		var at := Vector2i(int(u["at"][0]), int(u["at"][1]))
		# Something else moved it on the road (a pull, a push): follow that.
		# _flown remembers the last answer per flyer, only to save the search.
		var was: PackedInt64Array = _flown.get(u["id"], PackedInt64Array())
		if was.size() == 4 and was[0] == at.x and was[1] == at.y:
			if was[2] == here.x and was[3] == here.y:
				cur = at
		elif map_to_road(at.x, at.y) == here:
			cur = at
	var goal := road_to_map(here.x + int(want[0]), here.y + int(want[1]))
	var dx := goal.x - cur.x
	var dy := goal.y - cur.y
	var dist := isqrt(dx * dx + dy * dy)
	if dist == 0:
		return
	var mv := mini(speed, dist)
	var nxt := Vector2i(cur.x + dx * mv / dist, cur.y + dy * mv / dist)
	u["at"] = [nxt.x, nxt.y]
	var road := map_to_road(nxt.x, nxt.y)
	u["pos"] = road.x
	u["lat"] = road.y
	if _flown.size() > FLOWN_MAX:
		_flown.clear()   # mostly the fallen by now; the living come back next tick
	_flown[u["id"]] = PackedInt64Array([nxt.x, nxt.y, road.x, road.y])
	u.erase("stuck")


const FLOWN_MAX := 5000
var _flown: Dictionary = {}   # unit id -> [map x, map y, pos, lat]


## Map point of a road coordinate; the end segments run on past the gates.
func road_to_map(pos: int, lat: int) -> Vector2i:
	var g: Array = _route_segments()[_seg_index(pos)]
	var along := pos - int(g[5])
	var l := int(g[4])
	if not g[10]:
		return Vector2i(int(g[0]) + (int(g[2]) * along - int(g[3]) * lat) / l, int(g[1]) + (int(g[3]) * along + int(g[2]) * lat) / l)
	var n := _seg_normal(g, along)
	var one: int = catalog.NORMAL_ONE
	return Vector2i(int(g[0]) + int(g[2]) * along / l + n.x * lat / one, int(g[1]) + int(g[3]) * along / l + n.y * lat / one)


## Road coordinate (pos, lat) of the nearest route point to a map point.
## Round a bend the estimate is refined twice against road_to_map.
func map_to_road(x: int, y: int) -> Vector2i:
	var segs := _route_segments()
	var best := _nearest_road(x, y)
	if _bent:
		var one: int = catalog.NORMAL_ONE
		for _k in 2:
			var g2: Array = segs[_seg_index(best.x)]
			if not g2[10]:
				break
			var p := road_to_map(best.x, best.y)
			var ex := x - p.x
			var ey := y - p.y
			var l2 := int(g2[4])
			var n := _seg_normal(g2, best.x - int(g2[5]))
			best = Vector2i(best.x + (ex * int(g2[2]) + ey * int(g2[3])) / l2, best.y + (ex * n.x + ey * n.y) / one)
	return best


## map_to_road() before the refinement: the nearest point on the straight
## pieces of the route, the end segments extended without limit; ties go to
## the lower segment. Every free flyer asks each tick and M has over a hundred
## segments, so whole stretches farther away than the best so far are skipped.
func _nearest_road(x: int, y: int) -> Vector2i:
	var segs := _route_segments()
	if _seg_boxes.is_empty():
		_index_segments(segs)
	var last := segs.size() - 1
	var best_seg := -1
	var best_a := 0
	var best_d2 := 1 << 62
	# The two ends have no box: they run on past the gates.
	var from := 0
	var to := 0
	var block := -2
	var near := -1
	var near_d2 := 1 << 62
	var blocks := _seg_boxes.size() / 4
	while block < blocks + 1:
		if block == -2:
			from = 0
			to = 1
		elif block == -1:
			from = last
			to = last + 1
			# The closest stretch goes first, so that it rules out the others.
			for k in blocks:
				var d2k := _stretch_d2(k, x, y)
				if d2k < near_d2:
					near_d2 = d2k
					near = k
		else:
			var k := near if block == 0 else block - 1
			if k < 0 or (block > 0 and k == near) or _stretch_d2(k, x, y) > best_d2:
				block += 1
				continue
			from = 1 + k * SEG_BLOCK
			to = mini(from + SEG_BLOCK, last)
		for i in range(from, to):
			var o := i * 5
			var gx := _seg_flat[o]
			var gy := _seg_flat[o + 1]
			var dx := _seg_flat[o + 2]
			var dy := _seg_flat[o + 3]
			var l := _seg_flat[o + 4]
			var a := ((x - gx) * dx + (y - gy) * dy) / l
			if i > 0:
				a = maxi(a, 0)
			if i < last:
				a = mini(a, l)
			var ex := x - gx - dx * a / l
			var ey := y - gy - dy * a / l
			var d2 := ex * ex + ey * ey
			if d2 < best_d2 or (d2 == best_d2 and i < best_seg):
				best_d2 = d2
				best_seg = i
				best_a = a
		block += 1
	var g: Array = segs[best_seg]
	return Vector2i(int(g[5]) + best_a, ((y - int(g[1])) * int(g[2]) - (x - int(g[0])) * int(g[3])) / int(g[4]))


const SEG_BLOCK := 8
var _seg_flat := PackedInt64Array()    # per segment: x, y, dx, dy, length
var _seg_boxes := PackedInt64Array()   # per SEG_BLOCK inner segments: x0, y0, x1, y1


func _index_segments(segs: Array) -> void:
	for g in segs:
		for k in 5:
			_seg_flat.append(int(g[k]))
	for from in range(1, segs.size() - 1, SEG_BLOCK):
		var box := [1 << 60, 1 << 60, -(1 << 60), -(1 << 60)]
		for i in range(from, mini(from + SEG_BLOCK, segs.size() - 1)):
			for e in 2:
				var ex := int(segs[i][0]) + e * int(segs[i][2])
				var ey := int(segs[i][1]) + e * int(segs[i][3])
				# Points on a segment are rounded, by less than one unit.
				box = [mini(box[0], ex - 1), mini(box[1], ey - 1), maxi(box[2], ex + 1), maxi(box[3], ey + 1)]
		_seg_boxes.append_array(PackedInt64Array(box))


## Squared distance from a map point to a stretch's box: no segment in it is
## nearer than this.
func _stretch_d2(k: int, x: int, y: int) -> int:
	var o := k * 4
	var dx := maxi(maxi(_seg_boxes[o] - x, x - _seg_boxes[o + 2]), 0)
	var dy := maxi(maxi(_seg_boxes[o + 1] - y, y - _seg_boxes[o + 3]), 0)
	return dx * dx + dy * dy


## Squared distance from a map point to the lane's centerline. The lane
## runs on past each gate to the rally point where troops appear.
func _lane_d2(x: int, y: int) -> int:
	var segs := _route_segments()
	var ext := int(map["rally_behind_units"])
	var best := 1 << 62
	for i in segs.size():
		var g: Array = segs[i]
		var l := int(g[4])
		var rx := x - int(g[0])
		var ry := y - int(g[1])
		var a := clampi((rx * int(g[2]) + ry * int(g[3])) / l, -ext if i == 0 else 0, l + ext if i == segs.size() - 1 else l)
		var fx := int(g[0]) + int(g[2]) * a / l
		var fy := int(g[1]) + int(g[3]) * a / l
		best = mini(best, (x - fx) * (x - fx) + (y - fy) * (y - fy))
	return best


## How far behind its gate the deepest yard reaches.
func yard_back_units() -> int:
	var eco: Dictionary = catalog.economy
	var back := 0
	for s in state["seats"]:
		back = maxi(back, int(map["yard_front_units"]) + _yard_offset(int(s["seat"])).x + int(eco["yard_columns"]) * int(eco["yard_cell_units"]))
	return back


## The playable field: the route's bounding box grown by the deepest yard
## plus the build margin, so every yard and the ground beside the lane fit.
func field_rect() -> Rect2i:
	var segs := _route_segments()
	var lo := Vector2i(1 << 30, 1 << 30)
	var hi := -lo
	for g in segs:
		for p in [Vector2i(int(g[0]), int(g[1])), Vector2i(int(g[0]) + int(g[2]), int(g[1]) + int(g[3]))]:
			lo = Vector2i(mini(lo.x, p.x), mini(lo.y, p.y))
			hi = Vector2i(maxi(hi.x, p.x), maxi(hi.y, p.y))
	var m := yard_back_units() + int(catalog.economy["build_margin_units"])
	lo -= Vector2i(m, m)
	hi += Vector2i(m, m)
	if _multi:
		# The outermost lanes and some grass beyond them to paint on.
		var edge := int(map["lane_rules"]["edge"])
		for offset in map["lane_rules"]["offsets"]:
			var y := int(_segs[0][1]) + int(offset)
			lo.y = mini(lo.y, y - edge)
			hi.y = maxi(hi.y, y + edge)
	if int(map.get("leg_units", 0)) > 0:
		# H yards lie out to the sides of the road: take in every yard.
		var eco: Dictionary = catalog.economy
		var pad := int(eco["yard_cell_units"]) + int(eco["build_margin_units"])
		for s in state["seats"]:
			for c in [[0, 0], [int(eco["yard_columns"]) - 1, int(eco["yard_rows"]) - 1]]:
				var p := yard_point(int(s["seat"]), c[0], c[1])
				lo = Vector2i(mini(lo.x, p.x - pad), mini(lo.y, p.y - pad))
				hi = Vector2i(maxi(hi.x, p.x + pad), maxi(hi.y, p.y + pad))
	return Rect2i(lo, hi - lo)


func in_field(x: int, y: int) -> bool:
	var r := field_rect()
	return x >= r.position.x and y >= r.position.y and x <= r.end.x and y <= r.end.y


## Either team's raised ridge or the bank around it, where no painting fits.
func _on_ridge_bank(pos: int, lat: int) -> bool:
	var tr: Dictionary = terrain
	var extra := int(tr["bank_extra_units"])
	if _multi:
		return _ridge_at(pos, lat, 0, extra) >= 0
	var o := int(map["ridge_side"]) * lat - int(map["lane_half_width_units"])
	if o < 0 or o > int(tr["back_offset_units"]) + extra:
		return false
	var rh := int(tr["ramp_half_width_units"])
	for team in [0, 1]:
		var d := d_of(team, pos)
		if d >= int(tr["exit_d_units"]) - rh - extra and d <= int(tr["entry_d_units"]) + rh + extra:
			return true
	return false


static func _d2(a: Vector2i, b: Vector2i) -> int:
	var dx := a.x - b.x
	var dy := a.y - b.y
	return dx * dx + dy * dy


## Reason a painting cannot go at this map point, or "" (ignores money and
## the worker). Paintings stay off the lane, the ridges, the base walls,
## each other, the towers and the Masterpieces, and on the team's own half
## of the map when `team` is given; any seat may paint anywhere else.
func placement_block_reason(x: int, y: int, team := -1) -> String:
	var ground := _ground_block_reason(x, y, team)
	return ground if ground != "" else _crowd_block_reason(x, y)


## The cells of a seat's yard as [column, row, map point, why the ground
## there is no good or ""]. Bots ask about their whole yard at every review,
## and all of this is slow to work out on maps with bends but never changes
## during a match, so it is kept; a cell's ground is null until first asked.
var _yards: Dictionary = {}   # seat -> cells; not match state


func yard_cells(seat_id: int) -> Array:
	if not _yards.has(seat_id):
		var cells: Array = []
		for col in int(catalog.economy["yard_columns"]):
			for row in int(catalog.economy["yard_rows"]):
				cells.append([col, row, yard_point(seat_id, col, row), null])
		_yards[seat_id] = cells
	return _yards[seat_id]


## placement_block_reason() for one of the seat's yard_cells().
func yard_block_reason(seat_id: int, cell: Array) -> String:
	var p: Vector2i = cell[2]
	if cell[3] == null:
		cell[3] = _ground_block_reason(p.x, p.y, int(seat(seat_id)["team"]))
	return cell[3] if cell[3] != "" else _crowd_block_reason(p.x, p.y)


## The part of placement_block_reason() that only depends on the map.
func _ground_block_reason(x: int, y: int, team: int) -> String:
	var eco: Dictionary = catalog.economy
	var r := int(eco["painting_radius_units"])
	var fr := field_rect()
	if x - r < fr.position.x or y - r < fr.position.y or x + r > fr.end.x or y + r > fr.end.y:
		return "out_of_bounds"
	# Mike: nobody paints in the enemy's walled grounds (troops there could
	# never reach the lane), nor against a wall.
	if team >= 0 and grounds_of(x, y) == 1 - team:
		return "enemy_grounds"
	if team >= 0 and not on_own_half(team, x, y, r):
		return "enemy_half"
	if near_wall(x, y, r + int(terrain["wall_clearance_units"])):
		return "near_wall"
	var lane := int(map["lane_half_width_units"]) + int(eco["lane_clearance_units"]) + r
	var road := map_to_road(x, y)
	if _multi:
		if in_any_lane(road.x, road.y) or _ring(int(eco["lane_clearance_units"]) + r).any(func(o): return in_any_lane(road.x + o.x, road.y + o.y)):
			return "in_lane"
	elif _lane_d2(x, y) < lane * lane:
		return "in_lane"
	if _on_ridge_bank(road.x, road.y):
		return "on_ridge"
	return ""


## The part that changes during a match: other paintings and the towers.
func _crowd_block_reason(x: int, y: int) -> String:
	var eco: Dictionary = catalog.economy
	var r := int(eco["painting_radius_units"])
	var at := Vector2i(x, y)
	var gap := 2 * r + int(eco["painting_gap_units"])
	for p in state["producers"]:
		if _d2(at, Vector2i(int(p["at"][0]), int(p["at"][1]))) < gap * gap:
			return "too_close"
	for s in state["seats"]:
		for w in s["builders"]:
			var site: Array = w["job"].get("at", w["job"]["to"] if w["job"].get("kind", "") == "construct" else [])   # a tower's or a painting's
			if not site.is_empty() and _d2(at, Vector2i(int(site[0]), int(site[1]))) < gap * gap:
				return "too_close"
	var sc := r + int(eco["structure_clearance_units"])
	for st in state["structures"]:
		if _d2(at, structure_point(st)) < sc * sc:
			return "near_tower"
	for side in [0, 1]:
		var shc := sc + int(eco["structure_clearance_units"])
		if _d2(at, road_to_map(int(state["strongholds"][side]["pos"]), 0)) < shc * shc:
			return "near_tower"
	return ""


# --- halves (Mike: each team builds only on its own half of the map) --------

## Whose half of the map a point lies in: the team whose gate is nearer
## along the road, so the halves follow the route's bends. Near the road's
## midpoint the straight line across the road there decides, because
## map_to_road() gets unsteady far out on the outside of a bend.
func half_of(x: int, y: int) -> int:
	var mid := int(map["length_units"]) / 2
	var pos := _nearest_road(x, y).x
	if absi(pos - mid) > int(_route_segments()[_seg_index(mid)][4]):
		return 0 if pos < mid else 1
	var c := road_to_map(mid, 0)
	var across := road_to_map(mid, 10 * int(catalog.units_per_tile)) - c
	return 0 if (x - c.x) * across.y - (y - c.y) * across.x < 0 else 1


## True when a circle of radius `r` around this map point stays on the
## team's own half, so a painting never overhangs the halfway line.
func on_own_half(team: int, x: int, y: int, r: int) -> bool:
	if half_of(x, y) != team:
		return false
	for o in _ring(r):
		if half_of(x + o.x, y + o.y) != team:
			return false
	return true


## Eight points around the origin at distance `r`.
static func _ring(r: int) -> Array:
	var k := r * 707 / 1000
	return [Vector2i(r, 0), Vector2i(-r, 0), Vector2i(0, r), Vector2i(0, -r), Vector2i(k, k), Vector2i(k, -k), Vector2i(-k, k), Vector2i(-k, -k)]


# --- base walls (Mike: each team's starting grounds are walled off) ----------

## Which team's walled grounds a map point lies in, or -1 for the open
## field. The wall crosses the field wall_d out from each gate, measured
## along the road, so it follows the route's bends.
func grounds_of(x: int, y: int) -> int:
	var pos := map_to_road(x, y).x
	var w := int(terrain["wall_d_units"])
	for team in [0, 1]:
		if d_of(team, pos) < w:
			return team
	return -1


## Half width of the opening in each base wall: the lane, its verge and a
## little more, so troops never meet the cliff.
func wall_gap_units() -> int:
	return int(map["lane_half_width_units"]) + int(map["verge_units"]) + int(terrain["wall_gap_extra_units"])


## True when a base wall (its own thickness plus `extra`) reaches this map
## point: some point that close lies in different grounds.
func near_wall(x: int, y: int, extra: int) -> bool:
	var g := grounds_of(x, y)
	var rr := int(terrain["wall_half_thickness_units"]) + extra
	for o in _ring(rr):
		if grounds_of(x + o.x, y + o.y) != g:
			return true
	return false


## Map point on the lane just inside (or outside) a team's wall opening.
func gate_point(team: int, inside: bool) -> Vector2i:
	var tr: Dictionary = terrain
	var step: int = int(tr["wall_half_thickness_units"]) + int(catalog.units_per_tile)
	var d: int = int(tr["wall_d_units"]) + (-step if inside else step)
	return road_to_map(pos_of(team, d), 0)


## Waypoints a worker walks from a to b (b last): straight within the same
## grounds, otherwise out through its own wall opening, along the lane and
## in through the other.
func walk_route(a: Vector2i, b: Vector2i) -> Array:
	var za := grounds_of(a.x, a.y)
	var zb := grounds_of(b.x, b.y)
	if za == zb:
		return [b]
	var pts: Array = []
	if za >= 0:
		pts.append(gate_point(za, true))
		pts.append(gate_point(za, false))
	if za >= 0 and zb >= 0:
		pts.append(road_to_map(int(map["length_units"]) / 2, 0))
	if zb >= 0:
		pts.append(gate_point(zb, false))
		pts.append(gate_point(zb, true))
	pts.append(b)
	return pts


## A seat's yard and home (the middle of the yard's front column), where
## its workers start and come back after falling. Yards sit behind the Masterpiece: one in the
## middle, two side by side, three or four in two rows of two (GDD 3).
func _yard_offset(seat_id: int) -> Vector2i:
	var s := seat(seat_id)
	var team := int(s["team"])
	var k := 0
	var count := 0
	for other in state["seats"]:
		if int(other["team"]) == team:
			if int(other["seat"]) < seat_id:
				k += 1
			count += 1
	var eco: Dictionary = catalog.economy
	var cell := int(eco["yard_cell_units"])
	var side := int(eco["yard_rows"]) * cell + cell
	var leg := int(map.get("leg_units", 0))
	if leg > 0:
		# H: the top and bottom leg tips of the team's side, the second
		# pair of seats one yard further out.
		var out := leg + (side if k >= 2 else 0)
		return Vector2i(0, out if k % 2 == 1 else -out)
	if count <= 1:
		return Vector2i.ZERO
	var depth := int(eco["yard_columns"]) * cell + cell
	return Vector2i(depth if k >= 2 else 0, side / 2 if k % 2 == 1 else -side / 2)


## Map point of a cell of a seat's yard (column 0 nearest the Masterpiece).
func yard_point(seat_id: int, col: int, row: int) -> Vector2i:
	var eco: Dictionary = catalog.economy
	var o := _yard_offset(seat_id)
	var cell := int(eco["yard_cell_units"])
	var team := int(seat(seat_id)["team"])
	var d := -(int(map["yard_front_units"]) + o.x + col * cell)
	var lat := o.y + (2 * row - (int(eco["yard_rows"]) - 1)) * cell / 2
	return road_to_map(pos_of(team, d), lat)


func home_point(seat_id: int) -> Vector2i:
	return yard_point(seat_id, 0, int(catalog.economy["yard_rows"]) / 2)


func ridge_tower_on(team: int, pad: int) -> Dictionary:
	for st in state["structures"]:
		if st["kind"] == "ridge" and int(st["team"]) == team and int(st["pad"]) == pad:
			return st
	return {}


## Reason a seat cannot start a tower at this map point now, or "". Mike, Dec
## 28: a tower goes anywhere a painting goes (so never on the enemy's half), or
## on a ridge pad, and a player may build as many as they want.
func field_tower_block_reason(s: Dictionary, x: int, y: int) -> String:
	return placement_block_reason(x, y, int(s["team"]))


## The same for whatever a build_tower command names: "at" or a "pad".
func _tower_order_block_reason(s: Dictionary, cmd: Dictionary) -> String:
	if not cmd.has("at"):
		return tower_block_reason(s, int(cmd.get("pad", -1)))
	var raw = cmd["at"]
	if typeof(raw) != TYPE_ARRAY or raw.size() != 2:
		return "bad_spot"
	return field_tower_block_reason(s, int(raw[0]), int(raw[1]))


## Where the worker stands while a tower goes up on open ground: in front of
## it, on the camera's side, as on the ridge.
func tower_stand_point(x: int, y: int) -> Vector2i:
	return Vector2i(x, y + int(catalog.units_per_tile))


## Map point a tower stands on.
func structure_point(st: Dictionary) -> Vector2i:
	return Vector2i(int(st["at"][0]), int(st["at"][1])) if st.has("at") else road_to_map(int(st["pos"]), int(st["lat"]))


## Reason a seat cannot start a tower on this pad now, or "" (ignores
## money and whether the Artist is busy).
func tower_block_reason(s: Dictionary, pad: int) -> String:
	var team := int(s["team"])
	if pad < 0 or pad >= pad_count():
		return "bad_pad"
	if not ridge_tower_on(team, pad).is_empty():
		return "pad_taken"
	for other in state["seats"]:
		if int(other["team"]) != team:
			continue
		for w in other["builders"]:
			if w["job"].get("kind", "") == "tower" and int(w["job"]["pad"]) == pad:
				return "pad_taken"
	return ""


## Reason this built tower cannot take the upgrade to `to` now, or "". Any
## seat of the team may pay (Mike, Dec 24). The first upgrade picks the family,
## one of the paying player's loadout (Mike, Dec 28); the rest follow it.
func tower_upgrade_block_reason(s: Dictionary, st: Dictionary, to: String) -> String:
	if st.is_empty() or st["kind"] != "ridge" or int(st["team"]) != int(s["team"]) or int(st["hp"]) <= 0:
		return "not_owner"
	if not st["upgrade"].is_empty():
		return "upgrade_pending"
	var tiers: Dictionary = catalog.defenses["ridge"]["tiers"]
	if not tiers[st["tower"]]["next"].has(to):
		return "bad_branch"
	if tiers[st["tower"]]["family"] == "" and not in_loadout(s, [tiers[to]["family"]]):
		return "not_in_loadout"
	return ""


## Rank `rank` (1-based) of a fixed tower's upgrade line, or {} past the top.
func fixed_rank(st: Dictionary, rank: int) -> Dictionary:
	var ranks := fixed_ranks(str(st["kind"]))
	return ranks[rank - 1] if rank >= 1 and rank <= ranks.size() else {}


## Reason this seat cannot start the next rank of a fixed tower now, or "".
## Any seat of the owning team may pay for it (Mike's playtest).
func fixed_upgrade_block_reason(s: Dictionary, st: Dictionary) -> String:
	if st.is_empty() or st["kind"] == "ridge" or int(st["team"]) != int(s["team"]) or int(st["hp"]) <= 0:
		return "not_owner"
	if not st["upgrade"].is_empty():
		return "upgrade_pending"
	if fixed_rank(st, int(st["rank"]) + 1).is_empty():
		return "top_rank"
	return ""


func structure(id: int) -> Dictionary:
	for st in state["structures"]:
		if int(st["id"]) == id:
			return st
	return {}


# --- public API ------------------------------------------------------------

## Number of the next tick that step() will process.
func current_tick() -> int:
	return int(state["tick"])


func is_over() -> bool:
	return not state["result"].is_empty()


func seat(seat_id: int) -> Dictionary:
	for s in state["seats"]:
		if s["seat"] == seat_id:
			return s
	return {}


func builder(s: Dictionary, builder_id: String) -> Dictionary:
	for b in s.get("builders", []):
		if b["id"] == builder_id:
			return b
	return {}


func lead_builder(s: Dictionary) -> Dictionary:
	return builder(s, LEAD)


func producer(id: int) -> Dictionary:
	for p in state["producers"]:
		if int(p["id"]) == id:
			return p
	return {}


## Queue a command for the next tick. Commands must carry `seat` and `seq`.
## Returns the tick it will be processed on.
func submit(cmd: Dictionary) -> int:
	var t := current_tick()
	queue_at(t, cmd)
	return t


## Queue a command for a specific future tick (used by replays).
func queue_at(tick: int, cmd: Dictionary) -> void:
	if tick < current_tick():
		push_error("Command queued for a past tick %d (now %d)" % [tick, current_tick()])
		return
	if not pending.has(tick):
		pending[tick] = []
	pending[tick].append(cmd.duplicate(true))


## Process exactly one tick in the GDD section 18 order.
func step() -> void:
	events = []
	if is_over():
		return
	var t := current_tick()
	_phase_timers(t)
	_phase_commands(t)
	_phase_launches(t)
	_phase_combat(t)
	_phase_cleanup(t)
	state["tick"] = t + 1


## Advance until current_tick() == tick (or the match ends).
func run_until(tick: int) -> void:
	while current_tick() < tick and not is_over():
		step()


## Deterministic fingerprint of the match state.
func state_hash() -> String:
	return JSON.stringify(state, "", true).sha256_text().substr(0, 16)


func snapshot() -> Dictionary:
	return state.duplicate(true)


# --- rule queries shared with the UI and bots --------------------------------

## How many paintings of this kind the seat may own; 0 is no limit. A seat of
## the smaller team gets a share of what the larger team may own in total,
## rounded up (Mike, Dec 24; classes with "share_with_larger_team").
func building_limit(s: Dictionary, building_id: String) -> int:
	var b: Dictionary = catalog.buildings[building_id]
	var limit := int(b.get("max_per_seat", 0))
	if not bool(b.get("share_with_larger_team", false)):
		return limit
	var ours := 0
	var theirs := 0
	for other in state["seats"]:
		if int(other["team"]) == int(s["team"]):
			ours += 1
		else:
			theirs += 1
	if theirs <= ours:
		return limit
	return (limit * theirs + ours - 1) / ours


## Paintings of this kind the seat owns or has a worker on the way to paint.
func owned_count(s: Dictionary, building_id: String) -> int:
	var c := 0
	for p in state["producers"]:
		if int(p["seat"]) == int(s["seat"]) and str(p["building"]) == building_id:
			c += 1
	for w in s["builders"]:
		var job: Dictionary = w["job"]
		if str(job.get("kind", "")) == "construct" and str(job.get("building", "")) == building_id:
			c += 1
	return c


## True when the seat brought every one of these families.
func in_loadout(s: Dictionary, fams: Array) -> bool:
	return fams.all(func(f): return s["families"].has(f))


## Reason the given worker cannot build this workshop now, or "" if it can.
## Ignores the place, money and whether the worker is busy or fallen.
func build_block_reason(s: Dictionary, builder_id: String, building_id: String) -> String:
	if not catalog.buildings.has(building_id):
		return "unknown_building"
	var b: Dictionary = catalog.buildings[building_id]
	var w := builder(s, builder_id)
	if w.is_empty():
		return "unknown_builder"
	if not in_loadout(s, b["families"]):
		return "not_in_loadout"
	var limit := building_limit(s, building_id)
	if limit > 0 and owned_count(s, building_id) >= limit:
		return "building_limit"
	return ""


## Reason this producer cannot take the upgrade to `to_unit` now, or "".
## Ignores money. A full unit cap or a busy worker never blocks (GDD 4).
func upgrade_block_reason(s: Dictionary, p: Dictionary, to_unit: String) -> String:
	if p.is_empty() or int(p["seat"]) != int(s["seat"]):
		return "not_owner"
	if not p["upgrade"].is_empty():
		return "hero_busy" if p["upgrade"].has("hero") else "upgrade_pending"
	var b: Dictionary = catalog.buildings[p["building"]]
	if not b["income"].is_empty():
		# Economic buildings have one line of tiers: `to_unit` is "".
		return "bad_branch" if to_unit != "" or int(p["tier"]) >= b["income"].size() else ""
	var to_tier := int(p["tier"]) + 1
	if to_tier > b["upgrades"].size() + 1:
		return "top_tier"
	# A printed unit at the next tier must be chosen; otherwise the tier is
	# a rank-up of the current unit, asked for with `to_unit` "" (Mike).
	var children: Array = b["tree"].get(p["unit"], [])
	if not children.is_empty() and int(catalog.units[children[0]]["tier"]) == to_tier:
		if not children.has(to_unit):
			return "bad_branch"
	elif to_unit != "":
		return "bad_branch"
	return ""


func upgrade_price(p: Dictionary) -> int:
	var rule: Dictionary = catalog.upgrade_rule(p["building"], int(p["tier"]) + 1)
	return int(rule.get("cost", 0))


func _scaled(amount: int, ratio: Array) -> int:
	return int(amount * int(ratio[0]) / int(ratio[1]))


## Refund for canceling this worker's job on tick `t` (GDD 3).
func cancel_refund(job: Dictionary, t: int) -> int:
	if job.get("kind", "") == "move" or job.is_empty():
		return 0
	if t < int(job["arrive_tick"]):
		return int(job["price"])
	return _scaled(int(job["price"]), catalog.economy["cancel_refund"])


func cancel_upgrade_refund(p: Dictionary) -> int:
	if p["upgrade"].is_empty():
		return 0
	return _scaled(int(p["upgrade"]["price"]), catalog.economy["cancel_refund"])


func sale_refund(p: Dictionary) -> int:
	return _scaled(int(p["spent"]), catalog.economy["sale_refund"])


# --- worker walking ------------------------------------------------------------

## Where a worker is on tick `t`: walking jobs go in a straight line.
func builder_at(w: Dictionary, t: int) -> Vector2i:
	var job: Dictionary = w["job"]
	if job.is_empty():
		return Vector2i(int(w["at"][0]), int(w["at"][1]))
	var a := Vector2i(int(job["from"][0]), int(job["from"][1]))
	var b := Vector2i(int(job["to"][0]), int(job["to"][1]))
	var dep := int(job["depart_tick"])
	var arr := int(job["arrive_tick"])
	if t >= arr:
		return b
	if t <= dep:
		return a
	if job.has("via"):
		# Leg by leg through the wall openings.
		var left := t - dep
		for p in job["via"] + [job["to"]]:
			var q := Vector2i(int(p[0]), int(p[1]))
			var lt := walk_ticks(a, q)
			if left < lt:
				return Vector2i(a.x + (q.x - a.x) * left / lt, a.y + (q.y - a.y) * left / lt)
			left -= lt
			a = q
		return b
	return Vector2i(a.x + (b.x - a.x) * (t - dep) / (arr - dep), a.y + (b.y - a.y) * (t - dep) / (arr - dep))


## Ticks a worker needs to walk between two map points.
func walk_ticks(from: Vector2i, to: Vector2i) -> int:
	var speed := int(catalog.economy["builder_units_per_tick"])
	return (isqrt(_d2(from, to)) + speed - 1) / speed


## A new job starts where the worker is now; a walk is redirected there.
func _walk_job(kind: String, w: Dictionary, t: int, to: Vector2i) -> Dictionary:
	var from := builder_at(w, t)
	w["at"] = [from.x, from.y]
	var route := walk_route(from, to)
	if route.size() == 1:
		return {"kind": kind, "from": [from.x, from.y], "to": [to.x, to.y], "depart_tick": t,
			"arrive_tick": t + walk_ticks(from, to)}
	# Through the wall openings (Mike: the lane is the only way in).
	var ticks := 0
	var via: Array = []
	var a := from
	for q in route:
		ticks += walk_ticks(a, q)
		a = q
		if q != to:
			via.append([q.x, q.y])
	return {"kind": kind, "from": [from.x, from.y], "via": via, "to": [to.x, to.y], "depart_tick": t,
		"arrive_tick": t + ticks}


func is_down(w: Dictionary) -> bool:
	return int(w.get("dead_until", 0)) > 0


# --- phase 1: income and finished jobs ---------------------------------------

func _phase_timers(t: int) -> void:
	_phase_hero_timers(t)
	if state.has("monsters"):
		_monsters_arrive(t)
	var eco: Dictionary = catalog.economy
	var every := int(eco["income_every_ticks"])
	if t > 0 and t % every == 0:
		for s in state["seats"]:
			s["coins"] += trickle_at(t)
			_pay_galleries(s, every)
	for s in state["seats"]:
		for w in s["builders"].duplicate():
			if is_down(w) and t >= int(w["dead_until"]):
				w["dead_until"] = 0
				w["hp"] = int(w["max_hp"])
				events.append({"type": "builder_back", "seat": s["seat"], "builder": w["id"]})
			var job: Dictionary = w["job"]
			if job.is_empty():
				_next_on_list(s, w, t)
				continue
			if t >= int(job["arrive_tick"]):
				w["at"] = job["to"].duplicate()
			match str(job["kind"]):
				"move":
					if t >= int(job["arrive_tick"]):
						w["job"] = {}
				"construct":
					if t == int(job["finish_tick"]):
						_complete_construction(s, job, t)
						w["job"] = {}
				"tower":
					if t == int(job["finish_tick"]):
						_complete_tower(s, job, t)
						w["job"] = {}
			_next_on_list(s, w, t)
	for p in state["producers"]:
		var up: Dictionary = p["upgrade"]
		if not up.is_empty() and t == int(up["finish_tick"]):
			if up.has("hero"):
				_complete_hero(p, t)
			else:
				_complete_upgrade(p, t)
	for st in state["structures"]:
		var tup: Dictionary = st["upgrade"]
		if not tup.is_empty() and t == int(tup["finish_tick"]):
			_complete_tower_upgrade(st, t)
	if t > 0 and t == push_start():
		events.append({"type": "final_push", "tick": t})
	# Towers mend a per mille of their maximum HP each whole second, until
	# the final push.
	if t > 0 and t % catalog.tps == 0 and not in_final_push(t):
		for st in state["structures"]:
			var pm := int(structure_stats(st)["regen_pm"])
			if pm > 0 and int(st["hp"]) > 0 and int(st["hp"]) < int(st["max_hp"]):
				st["hp"] = mini(int(st["max_hp"]), int(st["hp"]) + maxi(1, int(st["max_hp"]) * pm / 1000))


## A finished tower starts ready to fire (GDD 11). On a pad it has the high
## ground; on open ground it carries its map point, `at`, and no pad.
func _complete_tower(s: Dictionary, job: Dictionary, t: int) -> void:
	var tier: Dictionary = catalog.defenses["ridge"]["tiers"][job["tower"]]
	var st: Dictionary
	if job.has("at"):
		var road := map_to_road(int(job["at"][0]), int(job["at"][1]))
		st = _add_structure(int(s["team"]), "ridge", road.x, road.y, 0, int(tier["hp"]))
		st["at"] = job["at"]
	else:
		var at := pad_point(int(s["team"]), int(job["pad"]))
		st = _add_structure(int(s["team"]), "ridge", int(at[0]), int(at[1]), 1, int(tier["hp"]))
	st["tower"] = job["tower"]
	st["seat"] = s["seat"]
	st["pad"] = int(job["pad"])
	if _multi and not job.has("at"):
		st["lane"] = lane_of_pad(int(job["pad"]))
	st["ready_tick"] = t
	st["spent"] = int(job["price"])
	events.append({"type": "tower_built", "seat": s["seat"], "pad": job["pad"], "structure": st["id"], "tower": st["tower"]})


## Upgrade in place: keep the cooldown, add only the gain in maximum HP.
func _complete_tower_upgrade(st: Dictionary, t: int) -> void:
	var up: Dictionary = st["upgrade"]
	if st["kind"] != "ridge":
		var rank: Dictionary = fixed_rank(st, int(up["rank"]))
		var new_max := int(rank["hp_per_n"]) * int(state["n"])
		st["hp"] = int(st["hp"]) + new_max - int(st["max_hp"])
		st["max_hp"] = new_max
		st["rank"] = int(up["rank"])
		st["paid_by"] = int(up["seat"])
		st["upgrade"] = {}
		events.append({"type": "tower_upgraded", "seat": up["seat"], "structure": st["id"], "rank": st["rank"], "tick": t})
		return
	var tier: Dictionary = catalog.defenses["ridge"]["tiers"][up["to"]]
	var gain := int(tier["hp"]) - int(st["max_hp"])
	st["tower"] = up["to"]
	st["max_hp"] = int(tier["hp"])
	st["hp"] = int(st["hp"]) + gain
	st["spent"] = int(st.get("spent", 0)) + int(up["price"])
	st["upgrade"] = {}
	events.append({"type": "tower_upgraded", "seat": up["seat"], "structure": st["id"], "tower": st["tower"], "tick": t})


func _complete_construction(s: Dictionary, job: Dictionary, t: int) -> void:
	var b: Dictionary = catalog.buildings[job["building"]]
	var id := _new_id()
	# First full cycle begins on the completion tick (GDD 4).
	var road := map_to_road(int(job["to"][0]), int(job["to"][1]))
	state["producers"].append({
		"id": id,
		"seat": s["seat"],
		"at": job["to"].duplicate(),
		"pos": road.x,
		"lat": road.y,
		"building": job["building"],
		"unit": b["root"],
		"tier": 1,
		"spent": int(job["price"]),
		"cycle_start": t,
		"due_tick": t + int(b["launch_ticks"]),
		"waiting": false,
		"paused": false,
		"upgrade": {},
		"hp": int(catalog.assaults["workshop_hp"][0]),
		"max_hp": int(catalog.assaults["workshop_hp"][0]),
	})
	if _multi:
		state["producers"][-1]["lane"] = default_lane(int(s["seat"]), road.x, road.y)
	events.append({"type": "built", "seat": s["seat"], "at": job["to"], "building": job["building"], "producer": id})


## A summoned hero steps out of the Hero Painting (Mike, Dec 23).
func _complete_hero(p: Dictionary, t: int) -> void:
	var id := str(p["upgrade"]["hero"])
	p["upgrade"] = {}
	var u := _spawn_unit(int(p["seat"]), id, int(p["id"]), 0, t)
	events.append({"type": "launch", "unit": u["id"], "unit_type": id, "seat": p["seat"], "team": u["team"], "tier": 0, "paid": true})


## The building and its unlaunched output change together; elapsed work and
## the due tick stay as they are (GDD 4).
func _complete_upgrade(p: Dictionary, t: int) -> void:
	var up: Dictionary = p["upgrade"]
	if str(up["to"]) != "":
		p["unit"] = up["to"]   # "" is a rank-up of the same unit
	p["tier"] = int(p["tier"]) + 1
	p["spent"] = int(p["spent"]) + int(up["price"])
	p["upgrade"] = {}
	var whp: Array = catalog.assaults["workshop_hp"]
	var new_max := int(whp[mini(int(p["tier"]), whp.size()) - 1])
	p["hp"] = int(p.get("hp", new_max)) + new_max - int(p.get("max_hp", new_max))
	p["max_hp"] = new_max
	events.append({"type": "upgraded", "seat": p["seat"], "producer": p["id"], "unit": p["unit"], "tier": p["tier"], "tick": t})


# --- phase 2: commands, then due launches ----------------------------------

func _phase_commands(t: int) -> void:
	if not pending.has(t):
		return
	var cmds: Array = pending[t]
	pending.erase(t)
	cmds.sort_custom(func(a, b):
		if int(a.get("seat", -1)) != int(b.get("seat", -1)):
			return int(a.get("seat", -1)) < int(b.get("seat", -1))
		return int(a.get("seq", -1)) < int(b.get("seq", -1)))
	for cmd in cmds:
		command_log.append({"tick": t, "cmd": cmd})
		var reason := _apply_command(cmd, t)
		if reason != "":
			events.append({"type": "rejected", "seat": int(cmd.get("seat", -1)), "seq": int(cmd.get("seq", -1)), "cmd": str(cmd.get("type", "")), "reason": reason})


func _apply_command(cmd: Dictionary, t: int) -> String:
	if str(cmd.get("type", "")) == "surrender":
		# Only the match host issues this, once a team's vote has passed.
		_surrendered.append(int(cmd["team"]))
		return ""
	var s := seat(int(cmd.get("seat", -1)))
	if s.is_empty():
		return "unknown_seat"
	var seq := int(cmd.get("seq", -1))
	if seq <= int(s["last_seq"]):
		return "duplicate_sequence"
	s["last_seq"] = seq
	var listed: bool = bool(cmd.get("queue", false)) and LISTED.has(str(cmd.get("type", "")))
	if t < warmup_end() and not listed and not PAUSE_COMMANDS.has(str(cmd.get("type", ""))):
		return "warmup"
	if listed:
		var w := builder(s, _worker_of(cmd))
		if not w.is_empty() and must_queue(w):
			return _cmd_queue(s, w, cmd)
	return _give_order(s, cmd, t)


func _give_order(s: Dictionary, cmd: Dictionary, t: int) -> String:
	match str(cmd.get("type", "")):
		"build":
			return _cmd_build(s, cmd, t)
		"move":
			return _cmd_move(s, cmd, t)
		"cancel_job":
			return _cmd_cancel_job(s, cmd, t)
		"unqueue":
			return _cmd_unqueue(s, cmd)
		"upgrade":
			return _cmd_upgrade(s, cmd, t)
		"cancel_upgrade":
			return _cmd_cancel_upgrade(s, cmd)
		"sell":
			return _cmd_sell(s, cmd)
		"set_lane":
			return _cmd_set_lane(s, cmd)
		"set_spawns":
			return _cmd_set_spawns(s, cmd)
		"build_tower":
			return _cmd_build_tower(s, cmd, t)
		"upgrade_tower":
			return _cmd_upgrade_tower(s, cmd, t)
		"cancel_tower_upgrade":
			return _cmd_cancel_tower_upgrade(s, cmd)
		"upgrade_fixed":
			return _cmd_upgrade_fixed(s, cmd, t)
		"hire_hero":
			return _cmd_hire_hero(s, cmd, t)
		_:
			return "unknown_command"


# --- order lists (Mike, Dec 22) ----------------------------------------------

## Orders that take a worker's time. One sent with "queue": true while the
## worker is busy waits on its list. A listed order costs nothing until the
## worker starts it, and the worker waits for the coins when they run short.
const LISTED := ["build", "build_tower"]

## Commands that work at once during the opening pause. Listed orders are
## taken too, but wait on the list until it ends (Mike, Dec 23: everyone
## plans the first move at the same time).
const PAUSE_COMMANDS := ["move", "cancel_job", "unqueue", "cancel_upgrade", "cancel_tower_upgrade", "set_lane", "set_spawns"]


func _worker_of(cmd: Dictionary) -> String:
	return str(cmd.get("builder", LEAD)) if str(cmd.get("type", "")) == "build" else LEAD


## True when a new order for this worker has to wait its turn.
func must_queue(w: Dictionary) -> bool:
	return current_tick() < warmup_end() or is_down(w) or not w["queue"].is_empty() or not ["", "move"].has(str(w["job"].get("kind", "")))


func order_price(cmd: Dictionary) -> int:
	match str(cmd["type"]):
		"build":
			return int(catalog.buildings[cmd["building"]]["build_cost"])
		"build_tower":
			return int(catalog.defenses["ridge"]["tiers"][catalog.defenses["ridge"]["first"]]["cost"])
	return 0


## True when an order that makes sense only once already waits on a list.
func on_list(s: Dictionary, cmd: Dictionary) -> bool:
	if str(cmd["type"]) == "build":
		return false
	for w in s["builders"]:
		for o in w["queue"]:
			if o["type"] == cmd["type"]:
				return true
	return false


## True when a painting here would touch one still on this seat's lists.
func near_listed(s: Dictionary, x: int, y: int) -> bool:
	var gap := 2 * int(catalog.economy["painting_radius_units"]) + int(catalog.economy["painting_gap_units"])
	for w in s.get("builders", []):
		for o in w["queue"]:
			if o.has("at") and _d2(Vector2i(x, y), Vector2i(int(o["at"][0]), int(o["at"][1]))) < gap * gap:
				return true
	return false


## Reason an order cannot go on the list, or "". The same rules are asked
## again when its turn comes.
func _order_block_reason(s: Dictionary, cmd: Dictionary) -> String:
	match str(cmd["type"]):
		"build":
			var bid := str(cmd.get("building", ""))
			var why := build_block_reason(s, _worker_of(cmd), bid)
			if why != "":
				return why
			var raw = cmd.get("at", [])
			if typeof(raw) != TYPE_ARRAY or raw.size() != 2:
				return "bad_spot"
			if near_listed(s, int(raw[0]), int(raw[1])):
				return "too_close"
			return placement_block_reason(int(raw[0]), int(raw[1]), int(s["team"]))
		"build_tower":
			var no := _tower_order_block_reason(s, cmd)
			if no == "" and cmd.has("at") and near_listed(s, int(cmd["at"][0]), int(cmd["at"][1])):
				return "too_close"
			return no
	return "unknown_command"


func _cmd_queue(s: Dictionary, w: Dictionary, cmd: Dictionary) -> String:
	var why := _order_block_reason(s, cmd)
	if why != "":
		return why
	if on_list(s, cmd):
		return "already_listed"
	if w["queue"].size() >= int(catalog.economy["builder_queue_max"]):
		return "list_full"
	# Only what the order needs: the rest of a peer's message stays out of
	# the match state.
	var o := {"id": _new_id(), "type": str(cmd["type"])}
	for key in ["building", "builder"]:
		if cmd.has(key):
			o[key] = str(cmd[key])
	if cmd.has("at"):
		o["at"] = [int(cmd["at"][0]), int(cmd["at"][1])]
	elif o["type"] == "build_tower":
		o["pad"] = int(cmd["pad"])
	w["queue"].append(o)
	events.append({"type": "listed", "seat": s["seat"], "builder": w["id"], "order": o["type"]})
	return ""


func _cmd_unqueue(s: Dictionary, cmd: Dictionary) -> String:
	for w in s["builders"]:
		for o in w["queue"]:
			if int(o["id"]) == int(cmd.get("order", -1)):
				w["queue"].erase(o)
				return ""
	return "no_job"


## A free worker takes the next order on its list once the coins are there.
## An order that is no longer possible is dropped. Nothing starts during the
## opening pause; when it ends, a planned order turns a walking worker round.
func _next_on_list(s: Dictionary, w: Dictionary, t: int) -> void:
	if t < warmup_end():
		return
	while not w["queue"].is_empty() and not is_down(w):
		if not w["job"].is_empty() and not (t == warmup_end() and str(w["job"]["kind"]) == "move"):
			return
		var o: Dictionary = w["queue"][0]
		if int(s["coins"]) < order_price(o):
			return
		w["queue"].pop_front()   # off the list first, so it never blocks itself
		var why := _give_order(s, o, t)
		if why != "":
			events.append({"type": "order_dropped", "seat": s["seat"], "builder": w["id"], "order": o["type"], "reason": why})


## First tick on which anything may be started, built or bought (settings
## "warmup": false turns the opening pause off, for rule tests).
func warmup_end() -> int:
	return int(catalog.economy["warmup_ticks"]) if bool(settings.get("warmup", true)) else 0


func _idle_worker(s: Dictionary, builder_id: String) -> Array:
	var w := builder(s, builder_id)
	if w.is_empty():
		return [{}, "unknown_builder"]
	if is_down(w):
		return [w, "builder_down"]
	var kind := str(w["job"].get("kind", ""))
	if kind != "" and kind != "move":
		return [w, "builder_busy"]
	return [w, ""]


func _cmd_build(s: Dictionary, cmd: Dictionary, t: int) -> String:
	var bid := str(cmd.get("building", ""))
	var builder_id := str(cmd.get("builder", LEAD))
	var why := build_block_reason(s, builder_id, bid)
	if why != "":
		return why
	var b: Dictionary = catalog.buildings[bid]
	var raw = cmd.get("at", [])
	if typeof(raw) != TYPE_ARRAY or raw.size() != 2:
		return "bad_spot"
	var to := Vector2i(int(raw[0]), int(raw[1]))
	var where := placement_block_reason(to.x, to.y, int(s["team"]))
	if where != "":
		return where
	var got := _idle_worker(s, builder_id)
	if got[1] != "":
		return got[1]
	var w: Dictionary = got[0]
	var price := int(b["build_cost"])
	if int(s["coins"]) < price:
		return "not_enough_coins"
	s["coins"] -= price
	var job := _walk_job("construct", w, t, to)
	job["building"] = bid
	job["price"] = price
	job["start_tick"] = t
	job["finish_tick"] = int(job["arrive_tick"]) + int(b["build_ticks"])
	w["job"] = job
	events.append({"type": "build_started", "seat": s["seat"], "at": [to.x, to.y], "building": bid, "builder": builder_id})
	return ""


## The Artist walks to a spot ("at") or a free friendly pad and builds the
## first tier of a tower there (GDD 11; Mike, Dec 28).
func _cmd_build_tower(s: Dictionary, cmd: Dictionary, t: int) -> String:
	var open: bool = cmd.has("at")
	var pad := -1 if open else int(cmd.get("pad", -1))
	var why := _tower_order_block_reason(s, cmd)
	if why != "":
		return why
	var got := _idle_worker(s, LEAD)
	if got[1] != "":
		return got[1]
	var w: Dictionary = got[0]
	var ridge: Dictionary = catalog.defenses["ridge"]
	var tier: Dictionary = ridge["tiers"][ridge["first"]]
	var price := int(tier["cost"])
	if int(s["coins"]) < price:
		return "not_enough_coins"
	s["coins"] -= price
	var job := _walk_job("tower", w, t, tower_stand_point(int(cmd["at"][0]), int(cmd["at"][1])) if open else pad_stand_point(int(s["team"]), pad))
	if open:
		job["at"] = [int(cmd["at"][0]), int(cmd["at"][1])]
	job["tower"] = ridge["first"]
	job["pad"] = pad
	job["price"] = price
	job["start_tick"] = t
	job["finish_tick"] = int(job["arrive_tick"]) + int(tier["work_ticks"])
	w["job"] = job
	events.append({"type": "tower_started", "seat": s["seat"], "pad": pad})
	return ""


func _cmd_upgrade_tower(s: Dictionary, cmd: Dictionary, t: int) -> String:
	var st := structure(int(cmd.get("structure", -1)))
	var to := str(cmd.get("to", ""))
	var why := tower_upgrade_block_reason(s, st, to)
	if why != "":
		return why
	var tier: Dictionary = catalog.defenses["ridge"]["tiers"][to]
	var price := int(tier["cost"])
	if int(s["coins"]) < price:
		return "not_enough_coins"
	s["coins"] -= price
	st["upgrade"] = {"to": to, "seat": s["seat"], "price": price, "start_tick": t, "finish_tick": t + int(tier["work_ticks"])}
	events.append({"type": "tower_upgrade_started", "seat": s["seat"], "structure": st["id"], "to": to})
	return ""


func _cmd_upgrade_fixed(s: Dictionary, cmd: Dictionary, t: int) -> String:
	var st := structure(int(cmd.get("structure", -1)))
	var why := fixed_upgrade_block_reason(s, st)
	if why != "":
		return why
	var rank := fixed_rank(st, int(st["rank"]) + 1)
	var price := int(rank["cost"])
	if int(s["coins"]) < price:
		return "not_enough_coins"
	s["coins"] -= price
	st["upgrade"] = {"rank": int(rank["rank"]), "seat": s["seat"], "price": price, "start_tick": t, "finish_tick": t + int(rank["work_ticks"])}
	events.append({"type": "tower_upgrade_started", "seat": s["seat"], "structure": st["id"], "rank": rank["rank"]})
	return ""


func _cmd_cancel_tower_upgrade(s: Dictionary, cmd: Dictionary) -> String:
	var st := structure(int(cmd.get("structure", -1)))
	if st.is_empty():
		return "not_owner"
	if int(st["team"]) != int(s["team"]):
		return "not_owner"
	if st["upgrade"].is_empty():
		return "no_upgrade"
	if int(st["upgrade"]["seat"]) != int(s["seat"]):
		return "not_owner"
	var refund := _scaled(int(st["upgrade"]["price"]), catalog.economy["cancel_refund"])
	s["coins"] += refund
	st["upgrade"] = {}
	events.append({"type": "tower_upgrade_canceled", "seat": s["seat"], "structure": st["id"], "refund": refund})
	return ""


## A job done where the worker stands (a walk stops where it is).
func has_active_hero(s: Dictionary) -> bool:
	return hero_count(s) > 0


## This seat's first finished painting of a kind, or {}.
func owned_painting(s: Dictionary, building_id: String) -> Dictionary:
	for p in state["producers"]:
		if int(p["seat"]) == int(s["seat"]) and str(p["building"]) == building_id:
			return p
	return {}


## The heroes this seat leads or is summoning, by id.
func heroes_of_seat(s: Dictionary) -> Array:
	var out: Array = []
	for u in state["units"]:
		if int(u["seat"]) == int(s["seat"]) and u.has("hero"):
			out.append(str(u["unit"]))
	for p in state["producers"]:
		if int(p["seat"]) == int(s["seat"]) and p["upgrade"].has("hero"):
			out.append(str(p["upgrade"]["hero"]))
	return out


func hero_count(s: Dictionary) -> int:
	return heroes_of_seat(s).size()


## Reason this seat's Hero Painting cannot summon hero `id` now, or ""
## (GDD 16; Mike, Dec 23: the painting replaces the Hero Club and Pin).
func hero_block_reason(s: Dictionary, id: String) -> String:
	var h: Dictionary = catalog.assaults["heroes"]
	if not h["roster"].has(id):
		return "unknown_hero"
	if not in_loadout(s, [h["roster"][id]["family"]]):
		return "not_in_loadout"
	var from := owned_painting(s, catalog.hero_building())
	if from.is_empty():
		return "needs_hero_painting"
	# Mike: several heroes at once (each one only once), no wait after a
	# death, and they take no troop space.
	var mine := heroes_of_seat(s)
	if mine.has(id):
		return "hero_owned"
	if mine.size() >= int(h["max_alive"]):
		return "hero_limit"
	if from["upgrade"].is_empty():
		return ""
	return "hero_busy" if from["upgrade"].has("hero") else "upgrade_pending"


## The level at which a Hero Painting's next hero arrives (Mike, Dec 26).
func hero_start_level(p: Dictionary) -> int:
	return int(catalog.buildings[p["building"]]["start_level"][int(p["tier"]) - 1])


## How fast this seat's heroes learn, in percent: by the tier of its Hero
## Painting while that stands, also for heroes already in the field.
func hero_xp_pct(s: Dictionary) -> int:
	var p := owned_painting(s, catalog.hero_building())
	return 100 if p.is_empty() else int(catalog.buildings[p["building"]]["xp_pct"][int(p["tier"]) - 1])


func _cmd_hire_hero(s: Dictionary, cmd: Dictionary, t: int) -> String:
	var hero := str(cmd.get("hero", ""))
	var why := hero_block_reason(s, hero)
	if why != "":
		return why
	var rule := hero_rules(int(s["seat"]), hero)
	if int(s["coins"]) < int(rule["cost"]):
		return "not_enough_coins"
	s["coins"] -= int(rule["cost"])
	# The summoning is the painting's running work, so it cancels, shows and
	# blocks a sale like an upgrade.
	owned_painting(s, catalog.hero_building())["upgrade"] = {"hero": hero, "price": int(rule["cost"]), "start_tick": t, "finish_tick": t + int(rule["ticks"])}
	events.append({"type": "hero_started", "seat": s["seat"], "hero": hero})
	return ""


func _cmd_move(s: Dictionary, cmd: Dictionary, t: int) -> String:
	var got := _idle_worker(s, str(cmd.get("builder", LEAD)))
	if got[1] != "":
		return got[1]
	var w: Dictionary = got[0]
	var raw = cmd.get("to", [])
	if typeof(raw) != TYPE_ARRAY or raw.size() != 2:
		return "bad_spot"
	var to := Vector2i(int(raw[0]), int(raw[1]))
	if not in_field(to.x, to.y):
		return "bad_spot"
	var job := _walk_job("move", w, t, to)
	w["job"] = {} if int(job["arrive_tick"]) <= t else job
	return ""


func _cmd_cancel_job(s: Dictionary, cmd: Dictionary, t: int) -> String:
	var w := builder(s, str(cmd.get("builder", LEAD)))
	if w.is_empty():
		return "unknown_builder"
	var job: Dictionary = w["job"]
	if job.is_empty():
		return "no_job"
	var refund := cancel_refund(job, t)
	s["coins"] += refund
	# A worker still walking stops where it is.
	var at := builder_at(w, t)
	w["at"] = [at.x, at.y]
	w["job"] = {}
	events.append({"type": "job_canceled", "seat": s["seat"], "builder": w["id"], "kind": job["kind"], "refund": refund})
	return ""


func _cmd_upgrade(s: Dictionary, cmd: Dictionary, t: int) -> String:
	var p := producer(int(cmd.get("producer", -1)))
	var to_unit := str(cmd.get("to", ""))
	var why := upgrade_block_reason(s, p, to_unit)
	if why != "":
		return why
	var rule: Dictionary = catalog.upgrade_rule(p["building"], int(p["tier"]) + 1)
	if rule.is_empty():
		return "bad_branch"
	var price := int(rule["cost"])
	if int(s["coins"]) < price:
		return "not_enough_coins"
	s["coins"] -= price
	p["upgrade"] = {"to": to_unit, "price": price, "start_tick": t, "finish_tick": t + int(rule["ticks"])}
	events.append({"type": "upgrade_started", "seat": s["seat"], "producer": p["id"], "to": to_unit})
	return ""


func _cmd_cancel_upgrade(s: Dictionary, cmd: Dictionary) -> String:
	var p := producer(int(cmd.get("producer", -1)))
	if p.is_empty() or int(p["seat"]) != int(s["seat"]):
		return "not_owner"
	if p["upgrade"].is_empty():
		return "no_upgrade"
	var refund := cancel_upgrade_refund(p)
	s["coins"] += refund
	p["upgrade"] = {}
	events.append({"type": "upgrade_canceled", "seat": s["seat"], "producer": p["id"], "refund": refund})
	return ""


## Send a painting's future troops down another lane (Mike, Dec 23). Free,
## at any time; troops already out keep their lane.
func _cmd_set_lane(s: Dictionary, cmd: Dictionary) -> String:
	var p := producer(int(cmd.get("producer", -1)))
	if p.is_empty() or int(p["seat"]) != int(s["seat"]):
		return "not_owner"
	var lane := int(cmd.get("lane", -1))
	if not _multi or lane < 0 or lane >= lane_count():
		return "bad_lane"
	p["lane"] = lane
	return ""


## Stop a troop painting from sending troops, or start it again (Mike, Dec
## 26: too many paintings fill the troop cap). Free, at any time. The troop
## being made is finished and held, as at a full cap, so nothing piles up.
func _cmd_set_spawns(s: Dictionary, cmd: Dictionary) -> String:
	var p := producer(int(cmd.get("producer", -1)))
	if p.is_empty() or int(p["seat"]) != int(s["seat"]):
		return "not_owner"
	var b: Dictionary = catalog.buildings[p["building"]]
	if b["heroes"] or not b["income"].is_empty():
		return "no_spawns"
	p["paused"] = not bool(cmd.get("on", true))
	return ""


func _cmd_sell(s: Dictionary, cmd: Dictionary) -> String:
	var p := producer(int(cmd.get("producer", -1)))
	if p.is_empty() or int(p["seat"]) != int(s["seat"]):
		return "not_owner"
	if not p["upgrade"].is_empty():
		return "upgrade_pending"
	var refund := sale_refund(p)
	s["coins"] += refund
	state["producers"].erase(p)
	events.append({"type": "sold", "seat": s["seat"], "producer": p["id"], "refund": refund})
	return ""


func live_units_of_seat(seat_id: int) -> int:
	var c := 0
	for u in state["units"]:
		if u["seat"] == seat_id and not u.has("hero"):   # heroes take no troop space (Mike)
			c += 1
	return c


func _phase_launches(t: int) -> void:
	var due: Array = []
	for p in state["producers"]:
		# Only troop paintings have a cycle: heroes are summoned, and galleries
		# raise the income (_pay_galleries).
		if int(p["due_tick"]) <= t and int(catalog.buildings[p["building"]]["launch_ticks"]) > 0:
			due.append(p)
	# Release by oldest due tick, then seat and age (GDD 18, Capacity).
	due.sort_custom(func(a, b):
		if a["due_tick"] != b["due_tick"]:
			return a["due_tick"] < b["due_tick"]
		if a["seat"] != b["seat"]:
			return a["seat"] < b["seat"]
		return a["id"] < b["id"])
	var used := {}   # seat -> slots taken, counted once per tick
	for p in due:
		if bool(p.get("paused", false)):
			p["waiting"] = true   # one finished troop, held until spawns are on
			continue
		var owner := int(p["seat"])
		if not used.has(owner):
			used[owner] = live_units_of_seat(owner)
		if used[owner] >= troop_cap(owner):
			p["waiting"] = true
			continue
		_launch(p, t)
		used[owner] += 1


## Galleries raise their owner's coins per second (Mike, Dec 26). Coins are
## whole, so what is left of one waits in the seat's `coin_part`.
func _pay_galleries(s: Dictionary, ticks: int) -> void:
	var rate := gallery_rate(int(s["seat"]))
	if rate <= 0:
		return
	var whole := 100 * 60 * int(catalog.tps)
	var part := int(s["coin_part"]) + rate * ticks
	var coins := part / whole
	s["coin_part"] = part % whole
	s["coins"] += coins
	tally.add(int(s["seat"]), "", "gold", coins)
	events.append({"type": "income", "seat": s["seat"], "coins": coins})


func _launch(p: Dictionary, t: int) -> void:
	var b: Dictionary = catalog.buildings[p["building"]]
	var u := _spawn_unit(int(p["seat"]), str(p["unit"]), int(p["id"]), int(p["tier"]), t)
	# Next cycle is scheduled from the actual release.
	p["cycle_start"] = t
	p["due_tick"] = t + int(b["launch_ticks"])
	p["waiting"] = false
	events.append({"type": "launch", "unit": u["id"], "unit_type": u["unit"], "seat": p["seat"], "team": u["team"], "tier": p["tier"]})


## A new unit at the rally point behind its stronghold. Units belong to the
## team CPU; seat, producer and tier are attribution only.
func _spawn_unit(seat_id: int, unit_id: String, producer_id: int, tier: int, t: int) -> Dictionary:
	var stats := unit_rules(seat_id, unit_id)
	var s := seat(seat_id)
	var team := int(s["team"])
	var rally := int(map["rally_behind_units"])
	var dir := 1 if team == 0 else -1
	_spawned_inside = false
	var spawn := _free_spawn(-rally if team == 0 else int(map["length_units"]) + rally, dir)
	var from := producer(producer_id) if producer_id >= 0 else {}
	if not from.is_empty() and from.has("pos"):
		# Mike: troops step out of their own painting and walk to the lane.
		_spawned_inside = false
		spawn = _painting_spawn(from)
	var u := {
		"id": _new_id(),
		"team": team,
		"seat": seat_id,
		"producer": producer_id,
		"unit": unit_id,
		"birth_tier": tier,
		"launch_tick": t,
		"pos": spawn[0],
		"lat": spawn[1],
		"hp": int(stats["hp"]),
		"max_hp": int(stats["hp"]),
		"ready_tick": t,
	}
	if _spawned_inside and not bool(stats["flying"]):
		u["inside"] = true   # no room anywhere: step out of the others
	if str(stats["kind"]) == "regular":
		var ranked := unit_stats(u)   # born above its unit's tier: ranked up
		u["hp"] = int(ranked["hp"])
		u["max_hp"] = int(ranked["hp"])
	match str(stats["kind"]):
		"hero":
			var h: Dictionary = catalog.assaults["heroes"]
			u["hero"] = true
			u["level"] = hero_start_level(from) if not from.is_empty() else 1
			u["xp"] = int(h["level_xp"][int(u["level"]) - 1])
			u["hp"] = int(unit_stats(u)["hp"])
			u["max_hp"] = u["hp"]
			u["mana"] = int(h["mana_start"])
			u["cast_ready"] = t
	for aid in stats.get("abilities", []):
		if catalog.is_active_ability(aid):
			u["skill_ready"] = t
	var lane := 0
	if _multi:
		lane = int(from["lane"]) if from.has("lane") else home_lane(seat_id)
		u["lane"] = lane
	if absi(int(u["lat"]) - lane_center(lane, int(u["pos"]))) > lane_half(lane, int(u["pos"])) - int(catalog.economy["unit_body_radius_units"]):
		u["joining"] = true
	state["units"].append(u)
	tally.add(seat_id, unit_id, "troops", 1)
	return u


## A free body-sized spot beside a painting, on the side facing the lane.
func _painting_spawn(p: Dictionary) -> Array:
	var r := int(catalog.economy["unit_body_radius_units"])
	var gap := 2 * r + 10
	var pos := int(p["pos"])
	var lat := int(p["lat"])
	var lane := int(p.get("lane", 0))
	var off := lat - lane_center(lane, pos)
	var toward := -signi(off) if off != 0 else 1
	var base := lat + toward * (int(catalog.economy["painting_radius_units"]) + r)
	if _on_ridge_bank(pos, base):
		# Painted right behind a ridge: step out on the side away from it.
		toward = -toward
		base = lat + toward * (int(catalog.economy["painting_radius_units"]) + r)
	if absi(off) <= lane_half(lane, pos):
		base = lat
	var near := _bodies_along(pos - 7 * gap, pos + 7 * gap)
	for ring in 6:
		for k in range(0, 2 * ring + 1):
			var dp := ((k + 1) / 2) * gap * (1 if k % 2 == 1 else -1)
			var dl := toward * ring * gap
			if _point_free(pos + dp, base + dl, near):
				return [pos + dp, base + dl]
	_spawned_inside = true
	return [pos, base]


## First free body-sized slot at the rally point: across the lane first,
## then one row further back, so new troops never appear on top of others.
func _free_spawn(rally_pos: int, dir: int) -> Array:
	var r := int(catalog.economy["unit_body_radius_units"])
	var gap := 2 * r + 10
	var half := int(map["lane_half_width_units"]) - r
	var near := _bodies_along(rally_pos - 9 * gap, rally_pos + 9 * gap)
	for row in 8:
		var pos := rally_pos - dir * row * gap
		var lat := 0
		var k := 0
		while absi(lat) <= half:
			if _point_free(pos, lat, near):
				return [pos, lat]
			k += 1
			lat = ((k + 1) / 2) * gap * (1 if k % 2 == 1 else -1)
	_spawned_inside = true
	return [rally_pos, 0]


## Every troop on a stretch of road, as [pos, lat, pos, lat, ...].
func _bodies_along(from: int, to: int) -> PackedInt64Array:
	var out := PackedInt64Array()
	for u in state["units"]:
		var x: int = u["pos"]
		if x >= from and x <= to:
			out.append(x)
			out.append(int(u["lat"]))
	return out


func _point_free(pos: int, lat: int, near: PackedInt64Array) -> bool:
	var r := int(catalog.economy["unit_body_radius_units"])
	var min_d2 := 4 * r * r
	for k in range(0, near.size(), 2):
		var dx := near[k] - pos
		var dy := near[k + 1] - lat
		if dx * dx + dy * dy < min_d2:
			return false
	return true


# --- phase 3: targeting, movement and attacks ------------------------------

## Integer square root (floor), so distances never use floats.
static func isqrt(n: int) -> int:
	if n <= 0:
		return 0
	var x := n
	var y := (x + 1) / 2
	while y < x:
		x = y
		y = (x + n / x) / 2
	return x


## Squared distance from a point to a square footprint.
static func _box_d2(cx: int, cy: int, half: int, pos: int, lat: int) -> int:
	var dx := maxi(absi(pos - cx) - half, 0)
	var dy := maxi(absi(lat - cy) - half, 0)
	return dx * dx + dy * dy


## Squared distance from a point to the enemy stronghold's square footprint.
func _stronghold_d2(team_of_stronghold: int, pos: int, lat: int) -> int:
	var sh: Dictionary = state["strongholds"][team_of_stronghold]
	return _box_d2(int(sh["pos"]), 0, int(catalog.defenses["stronghold_half_units"]), pos, lat)


func _structure_d2(st: Dictionary, pos: int, lat: int) -> int:
	return _box_d2(int(st["pos"]), int(st["lat"]), int(catalog.defenses["tower_half_units"]), pos, lat)


## Firing stats of a live structure: a fixed defense or a ridge tower tier.
func structure_stats(st: Dictionary) -> Dictionary:
	if st["kind"] == "ridge":
		return catalog.defenses["ridge"]["tiers"][st["tower"]]
	return fixed_ranks(str(st["kind"]))[int(st.get("rank", 1)) - 1]


func structure_shots(st: Dictionary) -> int:
	var stats := structure_stats(st)
	if st["kind"] == "ridge":
		return int(stats["shots"])
	return int(stats["shots_per_n"]) * int(state["n"])


## Next uniform roll in [0, roll_range) from the combat stream (GDD 14).
## Tests may inject exact rolls through `injected_rolls`.
func _combat_roll() -> int:
	if not injected_rolls.is_empty():
		return int(injected_rolls.pop_front())
	var x := (int(state["combat_rng"]) * 1103515245 + 12345) & 0x7fffffff
	state["combat_rng"] = x
	return (x >> 8) % int(catalog.damage["roll_range"])


## Ranged shots from level 0 at level 1 roll; true means the shot misses.
func _uphill_miss(from_level: int, to_level: int, from_id: int, to_id: int, t: int) -> bool:
	if from_level >= to_level:
		return false
	var roll := _combat_roll()
	var miss := roll < int(catalog.damage["uphill_miss_below"])
	events.append({"type": "roll", "from": from_id, "to": to_id, "roll": roll, "hit": not miss, "tick": t})
	return miss


func _phase_combat(t: int) -> void:
	_now_tick = t
	_resting = {}
	var units: Array = state["units"]
	var n := units.size()
	# Read every target from the same start-of-tick positions.
	var px := PackedInt64Array()
	var py := PackedInt64Array()
	var lv := PackedInt32Array()
	px.resize(n)
	py.resize(n)
	lv.resize(n)
	for i in n:
		px[i] = int(units[i]["pos"])
		py[i] = int(units[i]["lat"])
		lv[i] = level_at(px[i], py[i])
	# Start-of-tick positions bucketed along the road per team, so each unit
	# only scans enemies that can be in reach or sight. Buckets hold indices
	# in ascending order and ties still go to the lowest index. Troops of one
	# team in one square of buckets share the list of what may be near them.
	var around: Array = [{}, {}]
	var spotted: Array = [{}, {}]   # what each square spots far off (_spot_foe)
	var bw := 2 * int(catalog.units_per_tile)
	var by_team := _buckets(units, px, py, bw)
	var columns := [_columns(by_team[0]), _columns(by_team[1])]
	var structs: Array = state["structures"]
	# What each lane's attackers of a team may damage: team -> lane -> group.
	var objective: Array = [[], []]
	for side in [0, 1]:
		for k in lane_count():
			objective[side].append(objective_group(side, k))
	var hits_on_units := {}      # unit id -> total damage
	var hits_on_structs := {}    # structure id -> total damage
	var hits_on_strongholds := {0: 0, 1: 0}
	var resting: Array = []      # defenders with nobody to fight (boss waves)
	var intents := {}            # unit index -> [dx, dy] wanted this tick
	if waves != null:
		waves.find_front(units, px)
	var sight := int(catalog.economy["unit_sight_units"])
	var sight2 := sight * sight
	var splash_r := int(catalog.damage["splash_radius_units"])
	var splash_r2 := splash_r * splash_r
	var splash_n := int(catalog.damage["splash_extra_targets"])
	var waiting := _waiting_cells(units, px, py, bw) if catalog.damage["siege_press"] else [{}, {}]
	var splash_pct := int(catalog.damage["splash_damage_pct"])
	var tower_armor := str(catalog.defenses["tower_armor"])
	var tower_half := int(catalog.defenses["tower_half_units"])
	var auras := _rally_auras(units, t)
	_combat_units = units
	# Troop auras per unit index: extra padding, attack speed %, lifesteal %.
	var ta := _troop_auras(units, px, py, by_team, bw)
	var aura_armor: PackedInt32Array = ta[0]
	_aura_armor = aura_armor.duplicate()   # before sundering
	var aura_haste: PackedInt32Array = ta[1]
	_aura_haste = aura_haste
	var aura_steal: PackedInt32Array = ta[2]
	var aura_mend: PackedInt32Array = ta[3]
	var aura_thorns: PackedInt32Array = ta[4]
	_aura_swift = ta[5]
	var aura_might: PackedInt32Array = ta[6]
	_aura_dodge = ta[7]
	var aura_wreck: PackedInt32Array = ta[8]
	_aura_dread = ta[9]
	_aura_phase = ta[15]
	_aura_luck = ta[10]
	var aura_mirror: PackedInt32Array = ta[11]
	_aura_drowsy = ta[12]
	_aura_frenzy = ta[13]
	var aura_cull: PackedInt32Array = ta[14]
	_aura_aim = ta[16]
	var aura_breach: PackedInt32Array = ta[17]
	_aura_cover = ta[18]
	_aura_parry = ta[20]
	var aura_flak: PackedInt32Array = ta[19]
	var aura_smite: PackedInt32Array = ta[21]
	_extra = []
	_dodgers = {}
	_sunder_armor(units, aura_armor, t)
	var taunters := _heroes_by_id(units)
	var mend_now: bool = t % int(catalog.tps) == 0
	var heals := {}              # unit id -> lifesteal healing
	var healers := {}            # unit id -> [[index of the healing troop, amount]]
	var drains: Array = []
	# Paintings close enough to the lane for some troop to reach, per team.
	var paint_r := int(catalog.economy["painting_radius_units"])
	var near_lane := int(map["lane_half_width_units"]) + _max_reach() + paint_r
	var exposed: Array = [[], []]
	for pt in state["producers"]:
		if _multi or absi(int(pt["lat"])) <= near_lane:
			exposed[int(seat(int(pt["seat"]))["team"])].append(pt)
	var hits_on_paintings := {}
	# The neutral monster in the middle, and what earlier ones gave each team.
	var forts := [_open_towers(0), _open_towers(1)]
	var fort_far := maxi(_max_reach(), int(catalog.economy["unit_spot_units"]))
	var beast: Dictionary = {}
	var boons: Array = [{}, {}]
	var hits_on_beast := [0, 0]   # per attacking team
	var notice2 := 0
	if state.has("monsters"):
		if not state["monsters"]["live"].is_empty():
			beast = state["monsters"]["live"][0]
		boons = [boon_of(0, t), boon_of(1, t)]
		notice2 = int(catalog.monsters["notice_units"]) * int(catalog.monsters["notice_units"])
		for i in n:
			var swift := int(boons[int(units[i]["team"])].get("swift_pct", 0))
			if swift > _aura_swift[i]:
				_aura_swift[i] = swift
	var far := maxi(sight, _max_reach())
	# Stretch of road, per team and lane, that holds what its attackers may hit.
	var obj_span: Array = [[], []]
	for side in [0, 1]:
		for group in objective[side]:
			obj_span[side].append(_road_span(side, group))
	var ctx := {"units": units, "px": px, "py": py, "lv": lv, "hits": hits_on_units, "struct_hits": hits_on_structs, "objective": objective, "heals": heals, "healers": healers, "drains": drains, "t": t,
		"by_team": by_team, "bw": bw, "armor": aura_armor, "beast": beast, "beast_hits": hits_on_beast}
	for i in n:
		var u: Dictionary = units[i]
		var stats := unit_stats(u)
		var team := int(u["team"])
		var foe := 1 - team
		var ranged: bool = stats["ranged"]
		if u.has("tempest"):
			_tempest(u, ctx)
		# A stunned unit cannot move, attack or cast; cooldowns keep ticking.
		if u.has("fx"):
			if _has_fx(u, "stun", t):
				continue
			if _has_fx(u, "fear", t):
				# Runs for home and does nothing else.
				var flee := _flee_goal(u, px[i], py[i])
				intents[i] = [flee.x - px[i], flee.y - py[i]]
				continue
		if t >= int(u["ready_tick"]):
			if u.has("hero") and (_cast_at_monster(i, u, ctx, true) or _try_cast(i, u, stats, ctx) or _cast_at_monster(i, u, ctx, false)):
				u["ready_tick"] = t + _attack_gap(u, stats, t, aura_haste[i], _aura_drowsy[i])
				continue
			if u.has("skill_ready") and t >= int(u["skill_ready"]):
				if _try_skill(i, u, stats, ctx):
					u["ready_tick"] = t + _attack_gap(u, stats, t, aura_haste[i], _aura_drowsy[i])
					continue
				# Nothing to cast on: look again a little later, not every tick.
				u["skill_ready"] = t + int(catalog.ability_recheck_ticks)
		var aura := 0
		var aura_from: Dictionary = {}
		if not auras.is_empty():
			aura = _aura_at(auras, team, px[i], py[i])
			aura_from = _aura_source
		if aura_might[i] > aura:
			aura = aura_might[i]
			aura_from = units[_aura_from[AURA_INDEX["might"]][i]]
		# A monster's blessing comes on top of any aura.
		var power := aura + int(boons[team].get("might_pct", 0))
		var reach := int(stats["reach_units"])
		var reach2 := reach * reach
		# Nearest reachable enemy troop and nearest in sight; ties by lowest id.
		# Melee needs the same elevation (GDD 14).
		var target := -1
		var best := 1 << 62
		var seen := -1
		var seen_best := 1 << 62
		# Both are the nearest eligible enemy (ties by lowest index), kept if
		# it lies within reach or sight. Enemy cells come nearest first, and
		# the search stops once no farther cell can hold anything nearer.
		var x := px[i]
		var y := py[i]
		var scan := maxi(reach, sight)
		var near_j := -1
		var near_d2 := scan * scan + 1
		var home := _bucket(x, HOME * bw) * 65536 + _bucket(y, HOME * bw)
		var spots: Dictionary = around[team]
		var spot: Array
		if spots.has(home):
			spot = spots[home]
		else:
			spot = _home_view(home, by_team[foe], columns[foe], exposed[foe], bw, far, _max_reach() + paint_r, forts[foe], fort_far)
			spots[home] = spot
		var order: PackedInt64Array = spot[0]
		var boxes: PackedInt64Array = spot[1]
		var groups: Array = spot[2]
		for e in order:
			if (e >> 16) > near_d2:
				break
			var g := e & 0xFFFF
			var gx := boxes[2 * g]
			var gy := boxes[2 * g + 1]
			gx = gx - x if x < gx else maxi(x - gx - bw + 1, 0)
			gy = gy - y if y < gy else maxi(y - gy - bw + 1, 0)
			if gx * gx + gy * gy > near_d2:
				continue
			var group: PackedInt32Array = groups[g]
			for j in group:
				var dx := px[j] - x
				var dy := py[j] - y
				var d2 := dx * dx + dy * dy
				if d2 <= near_d2 and (d2 < near_d2 or j < near_j) and (ranged or lv[j] == lv[i]):
					near_d2 = d2
					near_j = j
		if near_j != -1 and near_d2 <= reach2:
			best = near_d2
			target = near_j
		if near_j != -1 and near_d2 <= sight2:
			seen_best = near_d2
			seen = near_j
		# A taunting hero comes before whoever is nearer. Siege ignores it.
		if u.has("fx") and stats["targeting"] != "objective_first" and _has_fx(u, "taunt", t):
			var bully: int = taunters.get(int(u["fx"]["taunt"][0]), -1)
			if bully != -1 and (ranged or lv[bully] == lv[i]):
				var bx := px[bully] - x
				var by := py[bully] - y
				if bx * bx + by * by <= reach2:
					target = bully
					seen = bully
				elif target == -1:
					seen = bully
		# The exposed objective: one structure group, or the stronghold.
		var obj: Array = objective[foe][int(u.get("lane", 0))]
		var obj_target: Dictionary = {}
		var obj_d2 := 1 << 62
		var sh_in_reach := false
		var span: Vector2i = obj_span[foe][int(u.get("lane", 0))]
		if x + reach < span.x or x - reach > span.y:
			pass   # nothing to hit on this stretch of road
		elif obj.is_empty():
			sh_in_reach = (lv[i] == 0 or ranged) and (waves == null or foe == Waves.DEFENDERS)
			sh_in_reach = sh_in_reach and _stronghold_d2(foe, px[i], py[i]) <= reach2
		else:
			for st in obj:
				if not ranged and int(st["level"]) != lv[i]:
					continue
				var d2s := _structure_d2(st, px[i], py[i])
				if d2s <= reach2 and d2s < obj_d2:
					obj_d2 = d2s
					obj_target = st
		var near_forts: Array = spot[4]   # nearest squares first
		if not sh_in_reach and not near_forts.is_empty() and (lv[i] == 0 or ranged):
			var fi := -1
			for f in near_forts:
				if f[0] > reach2 or f[0] > obj_d2:
					break
				var d2f := _box_d2(f[4], f[5], tower_half, x, y)
				if d2f <= reach2 and (d2f < obj_d2 or (d2f == obj_d2 and f[1] < fi)):
					obj_d2 = d2f
					obj_target = f[2]
					fi = f[1]
		var obj_ok := sh_in_reach or not obj_target.is_empty()
		var hit_obj := false
		if stats["targeting"] == "objective_first":
			hit_obj = obj_ok
		else:
			hit_obj = target == -1 and obj_ok
		# An enemy painting in reach comes after the objective; troops-first
		# units also finish the troops in reach before it. Paintings stand
		# on the ground, so melee only reaches them from the ground.
		var paint: Dictionary = {}
		var paints: Array = spot[3]
		if not paints.is_empty() and not hit_obj and (target == -1 or stats["targeting"] == "objective_first") and (lv[i] == 0 or ranged):
			var pr := reach + paint_r
			var pd2 := pr * pr
			for pt in paints:
				var dxp := int(pt["pos"]) - px[i]
				var dyp := int(pt["lat"]) - py[i]
				var d2p := dxp * dxp + dyp * dyp
				if d2p < pd2 or (d2p == pd2 and (paint.is_empty() or int(pt["id"]) < int(paint["id"]))):
					pd2 = d2p
					paint = pt
		var hit_paint := not paint.is_empty()
		# Nobody else to hit: the monster, if it is in reach.
		var beast_d2 := 1 << 62
		if not beast.is_empty():
			beast_d2 = _structure_d2(beast, px[i], py[i])
		var hit_beast: bool = beast_d2 <= reach2 and target == -1 and not hit_obj and not hit_paint and (lv[i] == 0 or ranged)
		if hit_obj or hit_paint or hit_beast or target != -1:
			u.erase("idle_from")
			u.erase("wander")
			# Hold position for a valid target, even while reloading.
			if t >= int(u["ready_tick"]):
				u["ready_tick"] = t + _attack_gap(u, stats, t, aura_haste[i], _aura_drowsy[i])
				power += _extra_power(u, i, power, t)
				if u.has("fx") and _aura_aim[i] <= 0 and _curse_misses(u, stats, t):
					var wide := {"type": "miss", "from": u["id"]}
					if hit_obj and not sh_in_reach:
						wide["structure"] = obj_target["id"]
					elif target != -1 and not hit_obj and not hit_paint:
						wide["to"] = units[target]["id"]
					events.append(wide)
				elif hit_obj and sh_in_reach:
					var dmg_s: int = catalog.hit_damage(stats, catalog.defenses["stronghold"]["armor"], 0, int(stats["structure_multiplier"]), false, power)
					dmg_s = _on_building(u, dmg_s, aura_wreck[i], i, t)
					_note_siege(u, dmg_s, int(state["strongholds"][foe]["hp"]) - int(hits_on_strongholds[foe]), aura, aura_from, i, t)
					hits_on_strongholds[foe] += dmg_s
					events.append({"type": "attack_structure", "from": u["id"], "team": foe, "damage": dmg_s})
				elif hit_paint:
					var dmg_p: int = catalog.hit_damage(stats, catalog.assaults["workshop_armor"], 0, int(stats["structure_multiplier"]), false, power)
					dmg_p = _on_building(u, dmg_p, aura_wreck[i], i, t)
					_note_siege(u, dmg_p, int(paint["hp"]) - int(hits_on_paintings.get(paint["id"], 0)), aura, aura_from, i, t)
					hits_on_paintings[paint["id"]] = int(hits_on_paintings.get(paint["id"], 0)) + dmg_p
					events.append({"type": "attack_painting", "from": u["id"], "producer": paint["id"], "damage": dmg_p})
				elif hit_beast:
					var dmg_b: int = catalog.hit_damage(stats, catalog.monsters["armor"], int(monster_kind(beast)["padding"]), 1, false, power)
					dmg_b = _weakened(u, dmg_b, i, t)
					var real_b := clampi(int(beast["hp"]) - int(hits_on_beast[0]) - int(hits_on_beast[1]), 0, dmg_b)
					tally.add(int(u["seat"]), str(u["unit"]), "troop_damage", real_b)
					_note_boosts(u, real_b, aura, aura_from, i, t)
					hits_on_beast[team] += dmg_b
					events.append({"type": "attack_monster", "from": u["id"], "monster": beast["id"], "damage": dmg_b})
				elif hit_obj:
					if ranged and _aura_aim[i] <= 0 and _uphill_miss(lv[i], int(obj_target["level"]), int(u["id"]), int(obj_target["id"]), t):
						events.append({"type": "miss", "from": u["id"], "structure": obj_target["id"]})
					else:
						var dmg_t: int = catalog.hit_damage(stats, tower_armor, int(structure_stats(obj_target)["armor_padding"]), int(stats["structure_multiplier"]), false, power)
						dmg_t = _on_building(u, dmg_t, aura_wreck[i], i, t)
						_note_siege(u, dmg_t, int(obj_target["hp"]) - int(hits_on_structs.get(obj_target["id"], 0)), aura, aura_from, i, t)
						hits_on_structs[obj_target["id"]] = int(hits_on_structs.get(obj_target["id"], 0)) + dmg_t
						events.append({"type": "attack_tower", "from": u["id"], "structure": obj_target["id"], "damage": dmg_t})
				else:
					if ranged and _aura_aim[i] <= 0 and _uphill_miss(lv[i], lv[target], int(u["id"]), int(units[target]["id"]), t):
						events.append({"type": "miss", "from": u["id"], "to": units[target]["id"]})
					else:
						var victims: Array = [target]
						var share: int = stats.get("splash_pct", splash_pct)
						if stats["splash"]:
							victims.append_array(_splash_targets(ctx, target, team, splash_r, int(stats.get("splash_targets", splash_n))))
						for j in victims:
							var tgt: Dictionary = units[j]
							var ts: Dictionary = unit_stats(tgt)
							var cull := aura_cull[i] if aura_cull[i] > 0 and _is_low(tgt) else 0
							# Against flyers all of it, a fifth against everyone else.
							var flak := aura_flak[i] if ts["flying"] else aura_flak[i] / FLAK_REST
							var better: int = catalog.matchup_pct(u["unit"], tgt["unit"])
							# Against a tag, the family's own edge doesn't add to it.
							var smite := aura_smite[i] if aura_smite[i] > 0 and catalog.tag_of(tgt["unit"]) == "undead" else 0
							var more := power + cull + flak + maxi(better, smite)
							var hunts: bool = stats["pursuit"] and ts["ranged"]
							var pad := int(ts["padding"]) + aura_armor[j]
							# A breach takes no notice of what friends do to protect
							# the target, hits harder where they do, and ignores a
							# part of its own armor.
							var breach := aura_breach[i]
							var thin := pad
							var plain := more
							if breach > 0:
								if _is_shielded(j, tgt, t):
									more += breach
								thin = mini(pad, int(ts["padding"]))
								thin -= thin * breach / 100
							var dmg: int = catalog.hit_damage(stats, ts["armor"], thin, 1, hunts, more)
							if thin < pad or more > plain:
								_note_aura("breach", i, (dmg - catalog.hit_damage(stats, ts["armor"], pad, 1, hunts, plain)) * (100 if j == target else share) / 100)
							if j != target:
								dmg = maxi(dmg * share / 100, 1)
							dmg = _weakened(u, dmg, i, t)
							if breach <= 0:
								dmg = _covered(j, dmg) if ranged else _parried(j, dmg)
							if _aura_aim[i] > 0:
								_note_aim(i, j, own_dodge(tgt), dmg, ranged, _fx_pct(u, "curse", t))
							elif (ts["dodge_pct"] > 0 or _aura_phase[j] > 0 or (ranged and _aura_dodge[j] > 0)) and _dodges(j, own_dodge(tgt), int(u["id"]), int(tgt["id"]), dmg, t, ranged, _fx_pct(u, "curse", t)):
								events.append({"type": "miss", "from": u["id"], "to": tgt["id"]})
								continue
							if aura_armor[j] > 0 and breach <= 0:
								var bare: int = catalog.hit_damage(stats, ts["armor"], int(ts["padding"]), 1, hunts, more)
								var held: int = bare - catalog.hit_damage(stats, ts["armor"], thin, 1, hunts, more)
								_note_blocked(j, held if j == target else held * share / 100)
							elif aura_armor[j] < 0:
								_note_by("sunder", tgt, -aura_armor[j])
							var dealt := _hurt(hits_on_units, int(u["seat"]), str(u["unit"]), tgt, dmg, breach > 0)
							_note_boosts(u, dealt, aura, aura_from, i, t)
							if cull > 0:
								_note_aura("cull", i, dealt * cull / (100 + more))
							if flak > 0:
								_note_aura("flak", i, dealt * flak / (100 + more))
							if smite > better:
								_note_aura("smite_undead", i, dealt * (smite - better) / (100 + more))
							if tgt.has("fx") and _has_fx(tgt, "juice", t):
								var sip := maxi(dmg * int(tgt["fx"]["juice"][0]) / 100, 1)
								heals[u["id"]] = int(heals.get(u["id"], 0)) + sip
								healers.get_or_add(u["id"], []).append([_fx_by["juice"].get(tgt["id"], [int(u["seat"]), ""]), sip])
							if aura_steal[i] > 0:
								heals[u["id"]] = int(heals.get(u["id"], 0)) + dmg * aura_steal[i] / 100
								healers.get_or_add(u["id"], []).append([_aura_from[AURA_INDEX["lifesteal"]][i], dmg * aura_steal[i] / 100])
							if aura_thorns[j] > 0 and not ranged:
								var by: Dictionary = units[_aura_from[AURA_INDEX["thorns"]][j]]
								_hurt(hits_on_units, int(by["seat"]), str(by["unit"]), u, maxi(dmg * aura_thorns[j] / 100, 1))
							if aura_mirror[j] > 0 and ranged:
								var by2: Dictionary = units[_aura_from[AURA_INDEX["mirror"]][j]]
								_hurt(hits_on_units, int(by2["seat"]), str(by2["unit"]), u, maxi(dmg * aura_mirror[j] / 100, 1))
							_on_hit(stats, tgt, t, u)
							events.append({"type": "attack", "from": u["id"], "to": tgt["id"], "damage": dmg, "splash": j != target})
			# Siege with more siege waiting behind it goes on while it shoots, so
			# the ones behind get into reach too (Mike, Dec 26).
			if hit_beast or stats["targeting"] != "objective_first" or not _friends_wait(waiting[team], team, x, y, bw):
				continue
			if hit_obj and obj_target.has("at"):
				var there := _along_lane(int(u.get("lane", 0)), x, y, Vector2i(int(obj_target["pos"]), int(obj_target["lat"])), int(catalog.economy["unit_body_radius_units"]))
				intents[i] = [there.x - x, there.y - y]
				continue
			var on := _movement_goal(u, px[i], py[i], lv[i], stats, -1, px, py, obj)
			if _resting.has(u["id"]):
				resting.append(i)
			intents[i] = [on.x - px[i], on.y - py[i]]
			continue
		# Nobody close by to go for: look far up and down the road (Mike,
		# Dec 26: troops never let an enemy pass). Everyone in one square of
		# buckets shares the answer.
		var own_lane := int(u.get("lane", 0))
		# Flyers off the road fly straight at their goal (Mike, Dec 21) and
		# only turn for what is close.
		if (seen == -1 or not _in_strip(own_lane, px[seen], py[seen])) and not u.has("at"):
			var key := ((home * 64 + own_lane) * 2 + lv[i]) * 2 + (1 if ranged else 0)
			var known: Dictionary = spotted[team]
			if not known.has(key):
				known[key] = _spot_foe(home, columns[foe], by_team[foe], bw, px, py, lv, team, own_lane, lv[i], ranged, span,
					int(map["length_units"]) if waves != null and team == Waves.DEFENDERS else int(catalog.economy["unit_spot_units"]))
			seen = known[key]
		# Towers are spotted like troops: whichever is nearer comes first
		# (Mike, Dec 26: don't leave a tower for a fight further off).
		var defends := waves != null and team == Waves.DEFENDERS   # with nothing to march on
		if seen != -1 and not defends and _objective_first(foe, obj, span, x, y, px[seen], py[seen]):
			seen = -1
		if defends and seen != -1 and not waves.goes_after(self, own_lane, x, px[seen]):
			seen = -1   # too far out: let it come
		var goal: Vector2i
		var fort: Dictionary = {}
		if not near_forts.is_empty():
			fort = _fort_to_storm(u, near_forts, own_lane, x, y, reach, span, foe, obj, Vector2i(px[seen], py[seen]) if seen != -1 else Vector2i(1 << 29, 0), beast_d2 if beast_d2 <= notice2 else 1 << 62)
		if not fort.is_empty():
			goal = _along_lane(own_lane, x, y, Vector2i(int(fort["pos"]), int(fort["lat"])), int(catalog.economy["unit_body_radius_units"]))
		elif beast_d2 <= notice2 and _goes_for_monster(u, beast, beast_d2, Vector2i(px[seen], py[seen]) if seen != -1 else Vector2i(1 << 29, 0)):
			goal = _along_lane(own_lane, x, y, Vector2i(int(beast["pos"]), int(beast["lat"])), int(catalog.economy["unit_body_radius_units"]))
		else:
			goal = _movement_goal(u, px[i], py[i], lv[i], stats, seen, px, py, obj)
		intents[i] = [goal.x - px[i], goal.y - py[i]]
		if _resting.has(u["id"]):
			resting.append(i)
	if not resting.is_empty():
		waves.line_up(self, units, resting, px, py, intents)
	_towers_fire(t, ctx)
	if not beast.is_empty():
		_monster_fights(beast, t, ctx)
	_apply_drains(drains, hits_on_units)
	for p in state["producers"]:
		if hits_on_paintings.has(p["id"]):
			p["hp"] = int(p["hp"]) - int(hits_on_paintings[p["id"]])
	_resolve_movement(units, intents, t)
	if mend_now:
		for u in units:
			if u.has("fx") and _has_fx(u, "poison", t):
				var from: Array = _fx_by["poison"].get(u["id"], [-1, ""])
				_hurt(hits_on_units, int(from[0]), str(from[1]), u, int(u["fx"]["poison"][0]))
		# Mending auras heal once a second, like lifesteal after the hits.
		for i in n:
			if aura_mend[i] > 0 and int(units[i]["hp"]) < int(units[i]["max_hp"]):
				heals[units[i]["id"]] = int(heals.get(units[i]["id"], 0)) + aura_mend[i]
				healers.get_or_add(units[i]["id"], []).append([_aura_from[AURA_INDEX["mend"]][i], aura_mend[i]])
			var pm := int(boons[int(units[i]["team"])].get("mend_pm", 0))
			if pm > 0:   # nobody's work, so nobody's points
				heals[units[i]["id"]] = int(heals.get(units[i]["id"], 0)) + maxi(int(units[i]["max_hp"]) * pm / 1000, 1)
				healers.get_or_add(units[i]["id"], [])
	for u in units:
		if hits_on_units.has(u["id"]):
			u["hp"] = int(u["hp"]) - int(hits_on_units[u["id"]])
		# Healing lands after the hits and cannot save a fallen troop.
		if heals.has(u["id"]) and int(u["hp"]) > 0:
			var room := int(u["max_hp"]) - int(u["hp"])
			u["hp"] = mini(int(u["hp"]) + int(heals[u["id"]]), int(u["max_hp"]))
			for h in healers[u["id"]]:
				var healed := mini(int(h[1]), room)
				room -= healed
				if h[0] is Array:   # whoever left the effect that heals
					tally.add(int(h[0][0]), str(h[0][1]), "support", healed)
				elif int(h[0]) < 0:
					tally.add(-1 - int(h[0]), "", "support", healed)   # a tower's work
				else:
					tally.add(int(units[h[0]]["seat"]), str(units[h[0]]["unit"]), "support", healed)
	var push := int(catalog.economy["match_length"]["push_damage_pct"]) if in_final_push(t) else 100
	for st in structs:
		if hits_on_structs.has(st["id"]):
			st["hp"] = maxi(int(st["hp"]) - int(hits_on_structs[st["id"]]) * push / 100, 0)
	for team in [0, 1]:
		if hits_on_strongholds[team] > 0:
			var sh: Dictionary = state["strongholds"][team]
			sh["hp"] = maxi(int(sh["hp"]) - int(hits_on_strongholds[team]) * push / 100, 0)
	if not beast.is_empty():
		_hit_monster(beast, hits_on_beast, t)


# --- neutral monsters (Mike, Dec 27), a match option --------------------------
#
# One creature at a time stands in the middle of the road, solid like a tower
# and hostile to both teams (monsters.json). It is no unit: it has no team, no
# seat and never walks. `state["monsters"]` holds the live one, the tick the
# next one comes ("next", -1 while one lives) and each team's blessing.

## Hero abilities that deal damage, so they work on a monster.
const MONSTER_SPELLS := ["burst", "storm", "smash", "execute", "line", "siphon", "volley", "snare"]


func monster_kind(m: Dictionary) -> Dictionary:
	for k in catalog.monsters["kinds"]:
		if k["id"] == m["kind"]:
			return k
	return {}


## The blessing a team is under at tick `t`: its reward plus "until", or {}.
func boon_of(team: int, t: int) -> Dictionary:
	if not state.has("monsters"):
		return {}
	var b: Dictionary = state["monsters"]["boons"][team]
	return b if t < int(b.get("until", 0)) else {}


## How long to wait for a monster: short matches see them sooner.
func _monster_wait(key: String) -> int:
	var wait := int(catalog.monsters[key])
	var limit := int(state["time_limit_ticks"])
	return wait if limit <= 0 else mini(wait, limit * int(catalog.monsters["wait_pct"]) / 100)


## Which monster the n-th one (from 0) is and the lane it stands in. Both take
## turns from a start the seed picks, so nobody knows the first one.
func monster_plan(n: int) -> Dictionary:
	var kinds: Array = catalog.monsters["kinds"]
	var start := hash("monsters %d" % int(settings.get("seed", 1))) & 0x7fffffff
	return {"kind": kinds[(start + n) % kinds.size()]["id"], "lane": (start / kinds.size() + n) % lane_count()}


func _monsters_arrive(t: int) -> void:
	var ms: Dictionary = state["monsters"]
	var next := int(ms["next"])
	if next < 0:
		return
	var plan := monster_plan(int(ms["count"]))
	if t == next - int(catalog.monsters["warn_ticks"]):
		events.append({"type": "monster_soon", "kind": plan["kind"], "lane": plan["lane"], "tick": t})
	if t < next:
		return
	var kind := monster_kind(plan)
	var grown := mini(int(ms["count"]), int(catalog.monsters["growth_max"]))
	var hp := int(kind["hp_per_n"]) * int(state["n"]) * (100 + int(catalog.monsters["growth_hp_pct"]) * grown) / 100
	var pos := int(map["length_units"]) / 2
	var m := {"id": _new_id(), "kind": plan["kind"], "pos": pos, "lat": lane_center(int(plan["lane"]), pos),
		"hp": hp, "max_hp": hp, "hit": int(kind["hit"]) * (100 + int(catalog.monsters["growth_hit_pct"]) * grown) / 100,
		"ready_tick": t + int(kind["gap_ticks"]), "hurt_by": [0, 0], "turn": int(ms["count"]) % 2}
	if _multi:
		m["lane"] = plan["lane"]
	ms["live"].append(m)
	ms["count"] = int(ms["count"]) + 1
	ms["next"] = -1
	events.append({"type": "monster_came", "monster": m["id"], "kind": m["kind"], "lane": plan["lane"], "tick": t})


## Whether a troop with nothing in reach walks to the monster: it is at least
## as near as the enemy the troop would go for, and stands in its lane. Those
## still joining, climbing a ridge or stepping out of a jam finish that first.
func _goes_for_monster(u: Dictionary, m: Dictionary, d2: int, foe_at: Vector2i) -> bool:
	if u.has("joining") or u.has("detour") or u.has("wander"):
		return false
	if _multi and int(u.get("lane", 0)) != int(m["lane"]):
		return false
	var dx := foe_at.x - int(u["pos"])
	var dy := foe_at.y - int(u["lat"])
	return d2 <= dx * dx + dy * dy


## A hero's damaging spell at the monster (Mike, Dec 27: a well-timed hero
## should be a huge boon): before anything else when it lands the last blow
## (`finish`), otherwise only when the spell found no use on enemy troops. A
## spell for groups hits as often as the troops it needs, a smash as on towers.
func _cast_at_monster(i: int, u: Dictionary, ctx: Dictionary, finish: bool) -> bool:
	var m: Dictionary = ctx["beast"]
	if m.is_empty():
		return false
	var t: int = ctx["t"]
	var ab := _ability(u)
	if not MONSTER_SPELLS.has(ab["kind"]) or int(u["mana"]) < int(ab["mana"]) or t < int(u["cast_ready"]):
		return false
	var reach := int(ab["reach_units"])
	if _structure_d2(m, ctx["px"][i], ctx["py"][i]) > reach * reach:
		return false
	var hits: Array = ctx["beast_hits"]
	var left := int(m["hp"]) - int(hits[0]) - int(hits[1])
	if left <= 0 or (ab.has("below_pct") and left * 100 > int(m["max_hp"]) * int(ab["below_pct"])):
		return false
	var times := int(ab.get("structure_multiplier", ab.get("min_targets", 1)))
	var dmg: int = times * catalog.hit_damage({"hit": _ranked(ab["damage"], u), "attack": str(ab.get("attack", "heroic"))}, catalog.monsters["armor"], int(monster_kind(m)["padding"]))
	if finish and dmg < left:
		return false
	u["mana"] = int(u["mana"]) - int(ab["mana"])
	u["cast_ready"] = t + int(ab["cooldown_ticks"])
	hits[int(u["team"])] += dmg
	tally.add(int(u["seat"]), str(u["unit"]), "troop_damage", mini(dmg, left))
	events.append({"type": "cast", "from": u["id"], "skill": ab["kind"], "spell": ab.get("spell", "")})
	events.append({"type": "attack_monster", "from": u["id"], "monster": m["id"], "damage": dmg})
	return true


## The monster hits the nearest troop and those around it, of either team. It
## turns to the teams by turns, or whoever is nearest would take every blow.
func _monster_fights(m: Dictionary, t: int, ctx: Dictionary) -> void:
	if t < int(m["ready_tick"]):
		return
	var kind := monster_kind(m)
	var units: Array = ctx["units"]
	var near: Array = []
	for team in [0, 1]:
		for c in _within(ctx, team, int(m["pos"]), int(m["lat"]), int(kind["reach_units"])):
			var uj: Dictionary = units[c[1]]
			near.append([0 if team == int(m["turn"]) else 1, c[0], int(uj["launch_tick"]), int(uj["id"]), c[1]])
	if near.is_empty():
		return
	near.sort()
	m["ready_tick"] = t + int(kind["gap_ticks"])
	var first: int = near[0][4]
	m["turn"] = 1 - int(units[first]["team"])
	var px: PackedInt64Array = ctx["px"]
	var py: PackedInt64Array = ctx["py"]
	var splash2 := int(kind["splash_units"]) * int(kind["splash_units"])
	var victims: Array = [first]
	for c in near.slice(1):
		if victims.size() > int(kind["extra_targets"]):
			break
		var dx := px[c[4]] - px[first]
		var dy := py[c[4]] - py[first]
		if dx * dx + dy * dy <= splash2:
			victims.append(c[4])
	var armor: PackedInt32Array = ctx["armor"]
	var blow := {"attack": kind["attack"], "hit": int(m["hit"])}
	for j in victims:
		var tgt: Dictionary = units[j]
		var ts := unit_stats(tgt)
		var dmg: int = catalog.hit_damage(blow, ts["armor"], int(ts["padding"]) + armor[j])
		if armor[j] > 0:
			_note_blocked(j, catalog.hit_damage(blow, ts["armor"], int(ts["padding"])) - dmg)
		_hurt(ctx["hits"], -1, "", tgt, dmg)
		events.append({"type": "monster_attack", "monster": m["id"], "to": tgt["id"], "damage": dmg, "splash": j != first})


## This tick's blows land. The team whose blow fells the monster gets the
## reward; when both strike in that tick, the one that hit harder, then the
## one that did more over the whole fight.
func _hit_monster(m: Dictionary, hits: Array, t: int) -> void:
	for team in 2:
		m["hurt_by"][team] = int(m["hurt_by"][team]) + int(hits[team])
	m["hp"] = maxi(int(m["hp"]) - int(hits[0]) - int(hits[1]), 0)
	if int(m["hp"]) > 0:
		return
	var by: Array = hits if int(hits[0]) != int(hits[1]) else m["hurt_by"]
	var winner := int(m["id"]) % 2
	if int(by[0]) != int(by[1]):
		winner = 0 if int(by[0]) > int(by[1]) else 1
	var ms: Dictionary = state["monsters"]
	ms["live"].erase(m)
	ms["next"] = t + _monster_wait("again_ticks")
	var reward: Dictionary = monster_kind(m)["reward"]
	var coins := 0
	if reward.has("coins_per_n"):
		var mates: Array = state["seats"].filter(func(s): return int(s["team"]) == winner)
		coins = paced(int(reward["coins_per_n"]) * int(state["n"])) / mates.size()
		for s in mates:
			s["coins"] += coins
	else:
		var boon := reward.duplicate()
		boon.erase("ticks")
		boon["kind"] = m["kind"]
		boon["until"] = t + 1 + int(reward["ticks"])
		ms["boons"][winner] = boon
	events.append({"type": "monster_slain", "monster": m["id"], "kind": m["kind"], "team": winner, "coins": coins, "pos": m["pos"], "lat": m["lat"], "tick": t})
	_award_xp([{"team": 1 - winner, "worth": int(catalog.monsters["xp"])}], t)


# --- counting who did what (tally.gd); never changes the match ----------------

## The troops of this tick's combat, which the indices below point into.
var _combat_units: Array = []
## Per aura stat, the index of the troop whose aura each troop is under.
var _aura_from: Array = []
## Attack speed percent each troop gets from auras this tick.
var _aura_haste := PackedInt32Array()
## Unit id -> [seat, unit id] of who last hit, hastened or chilled it.
var _last_hit: Dictionary = {}
var _haste_by: Dictionary = {}
var _chill_by: Dictionary = {}
## The same for every other effect: kind -> unit id -> [seat, unit id].
var _fx_by: Dictionary = {"poison": {}, "mark": {}, "sunder": {}, "ward": {}, "guard": {}, "weak": {}, "curse": {}, "juice": {}, "charge": {}}
## Walking speed %, chance to dodge shots % and damage lost % from auras this
## tick, by unit index.
var _aura_swift := PackedInt32Array()
var _aura_dodge := PackedInt32Array()
var _aura_phase := PackedInt32Array()   # like dodge, but against every attack
var _aura_dread := PackedInt32Array()
var _aura_luck := PackedInt32Array()
var _aura_drowsy := PackedInt32Array()
var _aura_frenzy := PackedInt32Array()
var _aura_aim := PackedInt32Array()     # never misses, and more damage %
var _aura_armor := PackedInt32Array()
var _aura_cover := PackedInt32Array()   # damage % that shots lose
var _aura_parry := PackedInt32Array()   # the same for blows from up close
## Who made the hit being dealt bigger, besides might: [seat, unit id, share
## of the damage per mille].
var _extra: Array = []
var _now_tick := 0


## Credit whoever put this effect on a troop.
func _note_by(kind: String, u: Dictionary, amount: int) -> void:
	var by: Array = _fx_by[kind].get(u["id"], [])
	if not by.is_empty():
		tally.add(int(by[0]), str(by[1]), "support", amount)


## Put an effect on a troop and remember who did.
func _afflict(u: Dictionary, kind: String, amount: int, t: int, ticks: int, from: Dictionary) -> void:
	_add_fx(u, kind, amount, t + 1, ticks)
	_fx_by[kind][u["id"]] = [int(from["seat"]), str(from["unit"])]


## What a hit does to a troop after its armor: a mark makes it worse, a
## guarding hero softens it, and a ward takes the rest until it is used up. A
## breach goes past the guard and the ward.
func _through_fx(u: Dictionary, dmg: int, breach := false) -> int:
	var t := _now_tick
	var mark := _fx_pct(u, "mark", t)
	if mark > 0:
		_note_by("mark", u, dmg * mark / 100)
		dmg = dmg * (100 + mark) / 100
	if breach:
		return dmg
	var guard := _fx_pct(u, "guard", t)
	if guard > 0:
		var less := maxi(dmg * (100 - guard) / 100, 1)
		_note_by("guard", u, dmg - less)
		dmg = less
	if _has_fx(u, "ward", t):
		var ward: Array = u["fx"]["ward"]
		var held := mini(int(ward[0]), dmg)
		_note_by("ward", u, held)
		dmg -= held
		ward[0] = int(ward[0]) - held
		if int(ward[0]) <= 0:
			u["fx"].erase("ward")
			if u["fx"].is_empty():
				u.erase("fx")
	return dmg


## A troop's hit after enemies who sap its strength (dread, weakness).
func _weakened(u: Dictionary, dmg: int, i: int, t: int) -> int:
	var dread := _aura_dread[i]
	var weak := _fx_pct(u, "weak", t) if u.has("fx") else 0
	if dread <= 0 and weak <= 0:
		return dmg
	var less := maxi(dmg * (100 - maxi(dread, weak)) / 100, 1)
	if weak > dread:
		_note_by("weak", u, dmg - less)
	else:
		var by: Dictionary = _combat_units[_aura_from[AURA_INDEX["dread"]][i]]
		tally.add(int(by["seat"]), str(by["unit"]), "support", dmg - less)
	return less


func _note_aura(stat: String, i: int, amount: int) -> void:
	var by: Dictionary = _combat_units[_aura_from[AURA_INDEX[stat]][i]]
	tally.add(int(by["seat"]), str(by["unit"]), "support", amount)


## Badly hurt, for the abilities that ask (abilities.json low_health_pct).
func _is_low(u: Dictionary) -> bool:
	return int(u["hp"]) * 100 < int(u["max_hp"]) * int(catalog.ability_low_pct)


## Damage percent this one attack gets on top of `power`: a lucky double hit,
## the fury of a badly hurt troop, a charge from a friend (which it uses up).
func _extra_power(u: Dictionary, i: int, power: int, t: int) -> int:
	_extra = []
	var by: Array = []
	if _aura_luck[i] > 0 and _combat_roll() < _aura_luck[i]:
		var from: Dictionary = _combat_units[_aura_from[AURA_INDEX["luck"]][i]]
		by.append([int(from["seat"]), str(from["unit"]), 100])
	if _aura_frenzy[i] > 0 and _is_low(u):
		var from: Dictionary = _combat_units[_aura_from[AURA_INDEX["frenzy"]][i]]
		by.append([int(from["seat"]), str(from["unit"]), _aura_frenzy[i]])
	if _aura_aim[i] > 0:
		var from: Dictionary = _combat_units[_aura_from[AURA_INDEX["aim"]][i]]
		by.append([int(from["seat"]), str(from["unit"]), _aura_aim[i]])
	if u.has("fx") and _has_fx(u, "charge", t):
		var who: Array = _fx_by["charge"].get(u["id"], [int(u["seat"]), ""])
		by.append([who[0], who[1], int(u["fx"]["charge"][0])])
		u["fx"].erase("charge")
		if u["fx"].is_empty():
			u.erase("fx")
	var more := 0
	for e in by:
		more += int(e[2])
	for e in by:
		_extra.append([e[0], e[1], int(e[2]) * 1000 / (100 + power + more)])
	return more


## The same for a hit on a tower, painting or Masterpiece, plus what a
## wrecking aura adds.
func _on_building(u: Dictionary, dmg: int, wreck: int, i: int, t: int) -> int:
	if wreck > 0:
		var by: Dictionary = _combat_units[_aura_from[AURA_INDEX["wreck"]][i]]
		tally.add(int(by["seat"]), str(by["unit"]), "support", dmg * wreck / 100)
		dmg = dmg * (100 + wreck) / 100
	return _weakened(u, dmg, i, t)


## Per seat, its troop paintings that make dodging troops and all of them,
## counted at most once a tick.
var _dodgers: Dictionary = {}


## How much a troop dodges by itself now: less in an army of little else
## (Mike, Dec 30; catalog.crowd_dodge).
func own_dodge(u: Dictionary) -> int:
	var own := int(rules_of(u)["dodge_pct"])
	if own <= 0:
		return 0
	var id := int(u["seat"])
	if not _dodgers.has(id):
		_dodgers[id] = catalog.count_dodgers(id, state["producers"])
	return catalog.crowd_dodge(own, _dodgers[id][0], _dodgers[id][1])


## Whether an attack misses the troop with index j, which dodges `own` percent
## of everything by itself. A dodging aura adds to that: "dodge" against shots
## only, "phase" against every attack, the stronger of the two.
func _dodges(j: int, own: int, from_id: int, to_id: int, dmg: int, t: int, shot: bool, hexed := 0) -> bool:
	var stat := "dodge" if shot and _aura_dodge[j] > _aura_phase[j] else "phase"
	var cap := int(catalog.ability_miss_cap_pct)
	var pct := mini(own + (_aura_dodge[j] if stat == "dodge" else _aura_phase[j]), cap)
	if hexed > 0 and hexed < 100:
		# This attack already got past the hex, so its chance is raised until
		# both together miss as often as the two added up, or the cap.
		pct = maxi(pct, mini(pct, cap - hexed) * 100 / (100 - hexed))
	var roll := _combat_roll()
	var miss := roll < pct
	events.append({"type": "roll", "from": from_id, "to": to_id, "roll": roll, "hit": not miss, "tick": t})
	if miss and roll >= own:
		var by: Dictionary = _combat_units[_aura_from[AURA_INDEX[stat]][j]]
		tally.add(int(by["seat"]), str(by["unit"]), "support", dmg)
	return miss


## A shot at the troop with index j, less what a wall of shields (the aura
## "cover") takes off it. Unlike dodging it always works, a little.
func _covered(j: int, dmg: int) -> int:
	if j >= _aura_cover.size() or _aura_cover[j] <= 0:
		return dmg
	var less := maxi(dmg * (100 - _aura_cover[j]) / 100, 1)
	_note_aura("cover", j, dmg - less)
	return less


## The same for blows from up close (the aura "parry").
func _parried(j: int, dmg: int) -> int:
	if j >= _aura_parry.size() or _aura_parry[j] <= 0:
		return dmg
	var less := maxi(dmg * (100 - _aura_parry[j]) / 100, 1)
	_note_aura("parry", j, dmg - less)
	return less


## Whether friends protect the troop with index j: an aura against hits or
## shots, a ward, or someone who makes it hold out.
func _is_shielded(j: int, u: Dictionary, t: int) -> bool:
	return _aura_armor[j] > 0 or _aura_cover[j] > 0 or _aura_parry[j] > 0 or (u.has("fx") and (_has_fx(u, "ward", t) or _has_fx(u, "guard", t)))


## Credit the aura "aim" for the hits that would have missed: the target's
## dodging and the attacker's own hex, as _dodges adds them up.
func _note_aim(i: int, j: int, own: int, dmg: int, shot: bool, hexed: int) -> void:
	var dodge := maxi(_aura_phase[j], _aura_dodge[j] if shot else 0)
	var pct := mini(own + dodge + hexed, int(catalog.ability_miss_cap_pct))
	if pct > 0:
		_note_aura("aim", i, dmg * pct / 100)


## Sundered troops lose padding, down to none.
func _sunder_armor(units: Array, armor: PackedInt32Array, t: int) -> void:
	for i in units.size():
		var u: Dictionary = units[i]
		if u.has("fx") and _has_fx(u, "sunder", t):
			armor[i] -= mini(int(u["fx"]["sunder"][0]), int(unit_stats(u)["padding"]) + armor[i])


func _heroes_by_id(units: Array) -> Dictionary:
	var out := {}
	for i in units.size():
		if units[i].has("hero"):
			out[int(units[i]["id"])] = i
	return out


## Where a frightened troop runs: back along its lane, not past its gate.
func _flee_goal(u: Dictionary, x: int, y: int) -> Vector2i:
	var team := int(u["team"])
	if d_of(team, x) <= 0:
		return Vector2i(x, y)
	var nx := x - (1 if team == 0 else -1) * 2 * int(catalog.units_per_tile)
	var lane := int(u.get("lane", 0))
	return Vector2i(nx, y + lane_center(lane, nx) - lane_center(lane, x))


## Add a hit on a troop to this tick's hits and credit both sides with the
## part that found health left. Returns that part.
func _hurt(hits: Dictionary, seat_id: int, unit_id: String, target: Dictionary, dmg: int, breach := false) -> int:
	if target.has("fx"):
		dmg = _through_fx(target, dmg, breach)
	var before := int(hits.get(target["id"], 0))
	hits[target["id"]] = before + dmg
	var real := clampi(int(target["hp"]) - before, 0, dmg)
	if real > 0:
		tally.add(seat_id, unit_id, "troop_damage", real)
		tally.add(int(target["seat"]), str(target["unit"]), "absorbed", real)
		_last_hit[target["id"]] = [seat_id, unit_id]
	return real


func _note_siege(u: Dictionary, dmg: int, hp_left: int, aura: int, aura_from: Dictionary, i: int, t: int) -> void:
	var real := clampi(hp_left, 0, dmg)
	tally.add(int(u["seat"]), str(u["unit"]), "siege_damage", real)
	_note_boosts(u, real, aura, aura_from, i, t)


## Damage that an armor aura kept off the troop with index j.
func _note_blocked(j: int, amount: int) -> void:
	var by: Dictionary = _combat_units[_aura_from[AURA_INDEX["armor"]][j]]
	tally.add(int(by["seat"]), str(by["unit"]), "support", amount)


## Credit those who made this attacker's hit bigger or its attacks faster,
## and the enemy who slowed it down for what it could not deal.
func _note_boosts(u: Dictionary, dealt: int, aura: int, aura_from: Dictionary, i: int, t: int) -> void:
	if aura > 0:
		tally.add(int(aura_from["seat"]), str(aura_from["unit"]), "support", dealt * aura / (100 + aura))
	for e in _extra:
		tally.add(int(e[0]), str(e[1]), "support", dealt * int(e[2]) / 1000)
	var from_aura := int(_aura_haste[i])
	var from_fx := _fx_pct(u, "haste", t)
	if from_fx > from_aura:
		if _haste_by.has(u["id"]):
			tally.add(_haste_by[u["id"]][0], _haste_by[u["id"]][1], "support", dealt * from_fx / (100 + from_fx))
	elif from_aura > 0:
		var by: Dictionary = _combat_units[_aura_from[AURA_INDEX["haste"]][i]]
		tally.add(int(by["seat"]), str(by["unit"]), "support", dealt * from_aura / (100 + from_aura))
	var chill := _fx_pct(u, "chill", t)
	if _aura_drowsy[i] > chill:
		_note_aura("drowsy", i, dealt * _aura_drowsy[i] / (100 - _aura_drowsy[i]))
	elif chill > 0 and _chill_by.has(u["id"]):
		tally.add(_chill_by[u["id"]][0], _chill_by[u["id"]][1], "support", dealt * chill / (100 - chill))


## A ground troop that has neither moved nor attacked for idle_wander
## after_ms starts to wander out of the lane on its own side (Mike, Dec 21).
## How far from the lane's middle a troop may stand at `pos` on one side
## (-1 or 1), taking up to `grass` of the ground beside the lane. `half` is
## the lane itself.
func grass_beside(pos: int, half: int, grass: int, side: int) -> int:
	var r := int(catalog.economy["unit_body_radius_units"])
	var lim := _lat_limit(pos, side * int(map["ridge_side"]) > 0, half, int(map["verge_units"]), r, side)
	return clampi(half + grass, half, maxi(lim, half))


func _note_idle(u: Dictionary, t: int) -> void:
	if u.has("wander") or u.has("joining") or u.has("detour") or u.has("at") or _resting.has(u["id"]):
		return
	if not u.has("idle_from"):
		u["idle_from"] = t
		return
	var iw: Dictionary = catalog.economy["idle_wander"]
	if t - int(u["idle_from"]) < int(iw["after_ticks"]):
		return
	# Measured from the lane's centerline, so it holds where a lane bends.
	var pos := int(u["pos"])
	var lane := int(u.get("lane", 0))
	var lat := int(u["lat"]) - lane_center(lane, pos)
	var side := signi(lat) if lat != 0 else (1 if int(u["id"]) % 2 == 0 else -1)
	var r := int(catalog.economy["unit_body_radius_units"])
	var lim := _lat_limit(pos, side * int(map["ridge_side"]) > 0, lane_half(lane, pos) - r, int(map["verge_units"]), r, side)
	if absi(lat) + r >= lim:
		side = -side   # already at the edge: try the other side
		lim = _lat_limit(pos, side * int(map["ridge_side"]) > 0, lane_half(lane, pos) - r, int(map["verge_units"]), r, side)
	u["wander"] = {"until": t + int(iw["for_ticks"]), "lat": side * mini(lim - r, absi(lat) + int(iw["step_units"]))}
	u.erase("stuck")


## Width, in cells, of the squares whose troops look around together.
const HOME := 2
const STUCK_RETRY_TICKS := 4
## How far a troop slips through a firing line, in body widths.
const SLIP_BODIES := 4

var _reach_cache := -1
var _spawned_inside := false         # the last spawn found no free place


## The longest reach of any troop or hero.
func _max_reach() -> int:
	if _reach_cache < 0:
		_reach_cache = 0
		for id in catalog.units:
			_reach_cache = maxi(_reach_cache, int(catalog.units[id]["reach_units"]))
		for own in _own_rules.values():
			for id in own:
				_reach_cache = maxi(_reach_cache, int(own[id]["reach_units"]))
	return _reach_cache


## Troops by road cell of width `bw`, per team: cell key -> indices.
func _buckets(units: Array, px: PackedInt64Array, py: PackedInt64Array, bw: int) -> Array:
	var out: Array = [{}, {}]
	for i in units.size():
		var key := _bucket(px[i], bw) * 65536 + _bucket(py[i], bw)
		var bt: Dictionary = out[int(units[i]["team"])]
		if not bt.has(key):
			bt[key] = PackedInt32Array()
		bt[key].append(i)
	return out


## The cells of _buckets, per team, where siege stands that found no way
## forward last tick. Troops with a shorter reach don't count: they slip
## through a firing line on their own.
func _waiting_cells(units: Array, px: PackedInt64Array, py: PackedInt64Array, bw: int) -> Array:
	var out: Array = [{}, {}]
	for i in units.size():
		if units[i].has("idle_from") and rules_of(units[i])["targeting"] == "objective_first":
			out[int(units[i]["team"])][_bucket(px[i], bw) * 65536 + _bucket(py[i], bw)] = true
	return out


## True when a friend waits in the cells right behind this spot.
func _friends_wait(cells: Dictionary, team: int, x: int, y: int, bw: int) -> bool:
	if cells.is_empty():
		return false
	var key := (_bucket(x, bw) + (-1 if team == 0 else 1)) * 65536 + _bucket(y, bw)
	return cells.has(key) or cells.has(key - 1) or cells.has(key + 1)


## The occupied cells of _buckets by column: cell along the road -> cells
## across it.
func _columns(cells: Dictionary) -> Dictionary:
	var out := {}
	for key in cells:
		var cy: int = ((key + 32768) & 0xFFFF) - 32768
		var cx: int = (key - cy) / 65536
		if not out.has(cx):
			out[cx] = PackedInt32Array()
		out[cx].append(cy)
	return out


## What troops standing in one home square (HOME cells wide) may find around
## them: [the enemy cells within `far`, nearest first, as distance2 << 16 | n;
## the corners of cell n; the troops in cell n; the paintings within
## `paint_far`; the open-ground towers within `fort_far`, nearest square first,
## as [least distance2, place in `forts`, tower, gaps, pos, lat]].
func _home_view(home: int, foes: Dictionary, columns: Dictionary, paintings: Array, bw: int, far: int, paint_far: int, forts: Array, fort_far: int) -> Array:
	var cy := ((home + 32768) & 0xFFFF) - 32768
	var cx := (home - cy) / 65536 * HOME   # its first cell
	cy *= HOME
	var order := PackedInt64Array()
	var boxes := PackedInt64Array()
	var groups: Array = []
	var rings := far / bw + 1
	for col in range(cx - rings, cx + HOME + rings):
		if not columns.has(col):
			continue
		# Cells between the two squares, and the least distance that makes.
		var gx := maxi(maxi(cx - col, col - cx - HOME + 1) - 1, -1) * bw + 1
		gx = maxi(gx, 0)
		for row in columns[col]:
			var gy := maxi(cy - row, row - cy - HOME + 1)
			if gy > rings:
				continue
			gy = maxi((gy - 1) * bw + 1, 0)
			order.append(((gx * gx + gy * gy) << 16) | groups.size())
			boxes.append(col * bw)
			boxes.append(row * bw)
			groups.append(foes[col * 65536 + row])
	order.sort()
	var paints: Array = []
	for pt in paintings:
		var dx := int(pt["pos"]) - cx * bw
		var dy := int(pt["lat"]) - cy * bw
		if dx >= -paint_far and dx <= HOME * bw + paint_far and dy >= -paint_far and dy <= HOME * bw + paint_far:
			paints.append(pt)
	var near: Array = []
	var half := int(catalog.defenses["tower_half_units"])
	for k in forts.size():
		var st: Dictionary = forts[k][0]
		var pos := int(st["pos"])
		var lat := int(st["lat"])
		var ax := maxi(maxi(cx * bw - pos, pos - (cx + HOME) * bw) - half, 0)
		var ay := maxi(maxi(cy * bw - lat, lat - (cy + HOME) * bw) - half, 0)
		if ax * ax + ay * ay <= fort_far * fort_far:
			near.append([ax * ax + ay * ay, k, st, forts[k][1], pos, lat])
	near.sort_custom(func(a, b): return a[0] < b[0] if a[0] != b[0] else a[1] < b[1])
	return [order, boxes, groups, paints, near]


## The stretch of road from the first to the last structure of an objective
## group (the stronghold when there is none), footprints included.
func _road_span(team: int, group: Array) -> Vector2i:
	if group.is_empty():
		var at := int(state["strongholds"][team]["pos"])
		var half := int(catalog.defenses["stronghold_half_units"])
		return Vector2i(at - half, at + half)
	var out := Vector2i(1 << 30, -(1 << 30))
	for st in group:
		out = Vector2i(mini(out.x, int(st["pos"])), maxi(out.y, int(st["pos"])))
	var wide := int(catalog.defenses["tower_half_units"])
	return Vector2i(out.x - wide, out.y + wide)


## Troops of `team` within `reach` of a point, as [distance2, index], in no
## particular order.
func _within(ctx: Dictionary, team: int, x: int, y: int, reach: int) -> Array:
	var px: PackedInt64Array = ctx["px"]
	var py: PackedInt64Array = ctx["py"]
	var bw: int = ctx["bw"]
	var bt: Dictionary = ctx["by_team"][team]
	var r2 := reach * reach
	var out: Array = []
	for bx in range(_bucket(x - reach, bw), _bucket(x + reach, bw) + 1):
		for by in range(_bucket(y - reach, bw), _bucket(y + reach, bw) + 1):
			var key := bx * 65536 + by
			if not bt.has(key):
				continue
			for j in bt[key]:
				var dx := px[j] - x
				var dy := py[j] - y
				var d2 := dx * dx + dy * dy
				if d2 <= r2:
					out.append([d2, j])
	return out


## The `count` nearest troops of `team` within `reach` of a point, as
## [distance2, launch tick, seat, id, index] in that order. Cells that lie
## farther out than the last of them are skipped.
func _nearest(ctx: Dictionary, team: int, x: int, y: int, reach: int, count: int) -> Array:
	var units: Array = ctx["units"]
	var px: PackedInt64Array = ctx["px"]
	var py: PackedInt64Array = ctx["py"]
	var bw: int = ctx["bw"]
	var bt: Dictionary = ctx["by_team"][team]
	var cells := PackedInt64Array()   # least distance2 << 32 | cell key
	for bx in range(_bucket(x - reach, bw), _bucket(x + reach, bw) + 1):
		var gx := maxi(maxi(bx * bw - x, x - (bx + 1) * bw + 1), 0)
		for by in range(_bucket(y - reach, bw), _bucket(y + reach, bw) + 1):
			if bt.has(bx * 65536 + by):
				var gy := maxi(maxi(by * bw - y, y - (by + 1) * bw + 1), 0)
				cells.append(((gx * gx + gy * gy) << 32) | ((bx * 65536 + by) + (1 << 31)))
	cells.sort()
	var worst := reach * reach
	var out: Array = []
	for c in cells:
		if (c >> 32) > worst:
			break
		for j in bt[(c & 0xFFFFFFFF) - (1 << 31)]:
			var dx := px[j] - x
			var dy := py[j] - y
			var d2 := dx * dx + dy * dy
			if d2 > worst:
				continue
			var u: Dictionary = units[j]
			var key := [d2, int(u["launch_tick"]), int(u["seat"]), int(u["id"]), j]
			if out.size() == count and key > out[-1]:
				continue
			out.insert(out.bsearch(key), key)
			if out.size() > count:
				out.pop_back()
			if out.size() == count:
				worst = out[-1][0]
	return out


## Every live tower fires its volley at the nearest distinct enemies,
## cycling through them when there are fewer enemies than shots (GDD 18).
## With no troop in reach it shoots the nearest enemy worker instead.
func _towers_fire(t: int, ctx: Dictionary) -> void:
	var units: Array = ctx["units"]
	var workers: Array = []   # [team, map point, worker, seat id]
	for s in state["seats"]:
		for w in s["builders"]:
			if not is_down(w):
				workers.append([int(s["team"]), builder_at(w, t), w, int(s["seat"])])
	for st in state["structures"]:
		if t < int(st["ready_tick"]):
			continue
		var stats := structure_stats(st)
		var reach := int(stats["reach_units"])
		var cands: Array = []
		var shots := structure_shots(st)
		if stats.has("strongest"):
			for c in _within(ctx, 1 - int(st["team"]), int(st["pos"]), int(st["lat"]), reach):
				var uj: Dictionary = units[c[1]]
				cands.append([-int(uj["hp"]), int(uj["id"]), 0, 0, c[1]])
			cands.sort()
		else:
			cands = _nearest(ctx, 1 - int(st["team"]), int(st["pos"]), int(st["lat"]), reach, shots)
		if cands.is_empty():
			_tower_shoots_worker(st, stats, workers, t)
			continue
		st["ready_tick"] = t + int(stats["gap_ticks"])
		for k in shots:
			var j: int = cands[k % cands.size()][4]
			if not _tower_hits(st, stats, j, ctx, 100, -1):
				continue
			var from := j
			for more in _tower_spread(stats, j, ctx):
				_tower_hits(st, stats, more[0], ctx, more[1], from)
				if stats.has("chain"):
					from = more[0]
			if stats.has("effect"):
				_tower_effect(st, stats["effect"], j, ctx)
		if stats.has("aid"):
			_tower_aid(st, stats["aid"], ctx)


## One tower shot at the troop with index j, worth `pct` of a full hit; `via`
## is the troop it came on from when it splashed or jumped (-1: the tower
## itself). False when it missed.
func _tower_hits(st: Dictionary, stats: Dictionary, j: int, ctx: Dictionary, pct: int, via: int) -> bool:
	var units: Array = ctx["units"]
	var t: int = ctx["t"]
	var hits: Dictionary = ctx["hits"]
	var armor: PackedInt32Array = ctx["armor"]
	var tgt: Dictionary = units[j]
	if via == -1 and _uphill_miss(int(st["level"]), ctx["lv"][j], int(st["id"]), int(tgt["id"]), t):
		events.append({"type": "miss", "from_structure": st["id"], "to": tgt["id"]})
		return false
	var ts: Dictionary = unit_stats(tgt)
	var pad := int(ts["padding"]) + (armor[j] if j < armor.size() else 0)
	var bonus := 0
	if stats.has("execute") and int(tgt["hp"]) * 100 < int(tgt["max_hp"]) * int(stats["execute"]["below_pct"]):
		bonus = int(stats["execute"]["bonus_pct"])
	var hunts: bool = stats.has("pursuit") and bool(ts["ranged"])
	var dmg: int = catalog.hit_damage(stats, ts["armor"], pad, 1, hunts, bonus)
	if pct != 100:
		dmg = maxi(dmg * pct / 100, 1)
	var shot := dmg
	dmg = _covered(j, dmg)
	if via == -1 and j < _aura_dodge.size() and (ts["dodge_pct"] > 0 or _aura_dodge[j] > 0 or _aura_phase[j] > 0) and _dodges(j, own_dodge(tgt), int(st["id"]), int(tgt["id"]), dmg, t, true):
		events.append({"type": "miss", "from_structure": st["id"], "to": tgt["id"]})
		return false
	if pad > int(ts["padding"]):
		_note_blocked(j, catalog.hit_damage(stats, ts["armor"], int(ts["padding"]), 1, hunts, bonus) * pct / 100 - shot)
	var seat_id := int(st.get("paid_by", st["seat"]))
	var stood := int(tgt["hp"]) > int(hits.get(tgt["id"], 0))
	var real := _hurt(hits, seat_id, "", tgt, dmg)
	var e := {"type": "tower_shot", "from_structure": st["id"], "to": tgt["id"], "damage": dmg}
	if via != -1:
		e["via"] = units[via]["id"]
	events.append(e)
	if stats.has("leech_pct") and not in_final_push(t):
		st["hp"] = mini(int(st["max_hp"]), int(st["hp"]) + real * int(stats["leech_pct"]) / 100)
	if stats.has("bounty") and stood and int(tgt["hp"]) <= int(hits[tgt["id"]]) and not tgt.has("ends"):
		var coins := paced(int(stats["bounty"]))
		seat(seat_id)["coins"] += coins
		tally.add(seat_id, "", "support", coins * 5)
		events.append({"type": "bounty", "seat": seat_id, "coins": coins, "pos": tgt["pos"], "lat": tgt["lat"]})
	return true


## Who else a tower's hit on troop j reaches, as [index, percent of the hit]:
## those around it, or one after another down a chain.
func _tower_spread(stats: Dictionary, j: int, ctx: Dictionary) -> Array:
	var units: Array = ctx["units"]
	var team := 1 - int(units[j]["team"])
	var out: Array = []
	if stats.has("splash"):
		var sp: Dictionary = stats["splash"]
		for k in _splash_targets(ctx, j, team, int(sp["radius_units"]), int(sp["targets"])):
			out.append([k, int(sp["pct"])])
	elif stats.has("chain"):
		var ch: Dictionary = stats["chain"]
		var been := {j: true}
		var at := j
		var pct := 100
		for _n in int(ch["jumps"]):
			var next: Array = []
			for c in _within(ctx, 1 - team, ctx["px"][at], ctx["py"][at], int(ch["jump_units"])):
				var key := [c[0], int(units[c[1]]["id"]), c[1]]
				if not been.has(c[1]) and (next.is_empty() or key < next):
					next = key
			if next.is_empty():
				break
			at = next[2]
			been[at] = true
			pct = pct * (100 - int(ch["falloff_pct"])) / 100
			out.append([at, pct])
	return out


## What a landed tower hit leaves on troop j and those around it.
func _tower_effect(st: Dictionary, e: Dictionary, j: int, ctx: Dictionary) -> void:
	var t: int = ctx["t"]
	if int(e["every_ticks"]) > 0 and t < int(st.get("skill_ready", 0)):
		return
	var units: Array = ctx["units"]
	var near: Array = [[-1, 0, j]]
	if int(e["radius_units"]) > 0:
		for c in _within(ctx, int(units[j]["team"]), ctx["px"][j], ctx["py"][j], int(e["radius_units"])):
			if c[1] != j:
				near.append([c[0], int(units[c[1]]["id"]), c[1]])
		near.sort()
	var by := {"seat": int(st["seat"]), "unit": ""}
	var kind: String = e["kind"]
	var holds: bool = catalog.TOWER_HOLDS.has(kind)
	var done := 0
	for c in near:
		if done >= int(e["targets"]):
			break
		var foe: Dictionary = units[c[2]]
		if holds:
			if foe.has("giant") or t < int(foe.get("stun_immune", 0)) or _has_fx(foe, "stun", t + 1) or _has_fx(foe, "fear", t + 1) or _has_fx(foe, "snare", t + 1):
				continue
			_hinder(by, foe, kind, int(e["ticks"]), int(catalog.tps) * 2, t)
		elif kind == "chill":
			_add_fx(foe, "chill", int(e["amount"]), t + 1, int(e["ticks"]))
			_chill_by[foe["id"]] = [by["seat"], ""]
		else:
			_afflict(foe, kind, int(e["amount"]), t, int(e["ticks"]), by)
		done += 1
	if done > 0 and int(e["every_ticks"]) > 0:
		st["skill_ready"] = t + int(e["every_ticks"])


## What a tower that just fired does for friends around it, nearest first; it
## heals the most hurt ones.
func _tower_aid(st: Dictionary, e: Dictionary, ctx: Dictionary) -> void:
	var t: int = ctx["t"]
	if int(e["every_ticks"]) > 0 and t < int(st.get("skill_ready", 0)):
		return
	var units: Array = ctx["units"]
	var seat_id := int(st["seat"])
	var amount := int(e["amount"])
	var kind: String = e["kind"]
	var done := 0
	if kind == "repair":
		if in_final_push(t):
			return
		var here := structure_point(st)
		var hurt: Array = []
		for other in state["structures"]:
			if int(other["team"]) == int(st["team"]) and int(other["hp"]) > 0 and int(other["hp"]) < int(other["max_hp"]) \
					and _d2(here, structure_point(other)) <= int(e["radius_units"]) * int(e["radius_units"]):
				hurt.append([int(other["hp"]) * 1000 / int(other["max_hp"]), int(other["id"]), other])
		hurt.sort_custom(func(a, b): return a[0] < b[0] if a[0] != b[0] else a[1] < b[1])
		for h in hurt.slice(0, int(e["targets"])):
			var fixed := mini(amount, int(h[2]["max_hp"]) - int(h[2]["hp"]))
			h[2]["hp"] = int(h[2]["hp"]) + fixed
			tally.add(seat_id, "", "support", fixed)
			done += 1
	else:
		var near: Array = []
		for c in _within(ctx, int(st["team"]), int(st["pos"]), int(st["lat"]), int(e["radius_units"])):
			var u: Dictionary = units[c[1]]
			var missing := int(u["max_hp"]) - int(u["hp"])
			if int(u["hp"]) > 0 and (kind != "mend" or missing > 0) and (kind != "ward" or not _has_fx(u, "ward", t + 1)):
				near.append([-missing if kind == "mend" else c[0], int(u["id"]), c[1]])
		near.sort()
		for c in near.slice(0, int(e["targets"])):
			var u: Dictionary = units[c[2]]
			match kind:
				"mend":
					ctx["heals"][u["id"]] = int(ctx["heals"].get(u["id"], 0)) + amount
					ctx["healers"].get_or_add(u["id"], []).append([-1 - seat_id, amount])   # no troop: the seat itself
				"haste":
					_add_fx(u, "haste", amount, t + 1, int(e["ticks"]))
					_haste_by[u["id"]] = [seat_id, ""]
				_:
					_afflict(u, kind, amount, t, int(e["ticks"]), {"seat": seat_id, "unit": ""})
			done += 1
	if done > 0 and int(e["every_ticks"]) > 0:
		st["skill_ready"] = t + int(e["every_ticks"])


## Whether a cursed troop's attack goes wide (Mike, Dec 28).
func _curse_misses(u: Dictionary, stats: Dictionary, t: int) -> bool:
	var pct := _fx_pct(u, "curse", t)
	if pct <= 0 or _combat_roll() >= pct:
		return false
	_note_by("curse", u, int(stats["hit"]))
	return true


## A tower with no troop in reach shoots the nearest enemy worker in
## reach, ties by seat (no uphill roll: workers are small targets anyway).
func _tower_shoots_worker(st: Dictionary, stats: Dictionary, workers: Array, t: int) -> void:
	var reach := int(stats["reach_units"])
	var at := structure_point(st)
	var best: Array = []
	var best_d2 := reach * reach + 1
	for wk in workers:
		if int(wk[0]) == int(st["team"]) or int(wk[2]["hp"]) <= 0:
			continue
		var d2 := _d2(at, wk[1])
		if d2 < best_d2:
			best_d2 = d2
			best = wk
	if best.is_empty():
		return
	st["ready_tick"] = t + int(stats["gap_ticks"])
	var w: Dictionary = best[2]
	for k in structure_shots(st):
		var dmg: int = catalog.hit_damage(stats, catalog.economy["builder_armor"], 0)
		w["hp"] = int(w["hp"]) - dmg
		events.append({"type": "tower_shot", "from_structure": st["id"], "builder": w["id"], "seat": best[3], "damage": dmg})


## Where a unit with nothing in reach walks this tick (GDD 14, 18).
## `seen` is the enemy to go for, or -1.
func _movement_goal(u: Dictionary, x: int, y: int, level: int, stats: Dictionary, seen: int, px: PackedInt64Array, py: PackedInt64Array, obj: Array) -> Vector2i:
	var team := int(u["team"])
	var foe := 1 - team
	var ranged: bool = stats["ranged"]
	var lane := int(u.get("lane", 0))
	if seen != -1 and u.has("joining") and _on_strip(lane, x, y):
		var near := int(catalog.economy["unit_sight_units"])
		if absi(px[seen] - x) <= near and absi(py[seen] - y) <= near:
			u.erase("joining")   # no need to reach the lane first: fight from here
	if u.has("joining"):
		# Fresh from a painting on the grass: head for the lane edge, a
		# little forward, before anything else.
		var r0 := int(catalog.economy["unit_body_radius_units"])
		var edge := lane_half(lane, x) - 2 * r0
		var mid := lane_center(lane, x)
		var ty := mid + clampi(y - mid, -edge, edge)
		if d_of(team, x) < int(terrain["wall_d_units"]):
			return Vector2i(x, ty)   # straight out: the base wall is just ahead
		return _join_goal(team, x, y, ty, r0)
	if seen != -1 and u.has("detour") and str(u["detour"]["phase"]) == "approach":
		u.erase("detour")   # still on the road: the enemy comes before the climb
	if u.has("detour"):
		var g = _detour_goal(u, x, y, obj)
		if g != null:
			return g
	if u.has("wander"):
		# Mike (Dec 21): a troop jammed in the crowd steps out onto the
		# grass beside the lane, a little forward, then rejoins.
		var w: Dictionary = u["wander"]
		var out := lane_center(lane, x) + int(w["lat"])
		if current_tick() < int(w["until"]) and absi(y - out) > int(catalog.economy["unit_body_radius_units"]):
			var ahead := 1 if team == 0 else -1
			if seen != -1:
				ahead = signi(px[seen] - x)   # not away from the enemy
			return Vector2i(x + ahead * int(catalog.units_per_tile), out)
		u.erase("wander")
		u.erase("idle_from")
	if seen != -1:
		# A far one is walked to over the lane, not along the grass.
		var over := _back_to_lane(lane, x, y, px[seen])
		if over.x != x:
			return over
		return _along_lane(lane, x, y, Vector2i(px[seen], py[seen]), int(catalog.economy["unit_body_radius_units"]))
	if waves != null and team == Waves.DEFENDERS:
		_resting[u["id"]] = true
		return Vector2i(x, y)   # waves.line_up says where, once all are known
	var near_x := int(state["strongholds"][foe]["pos"]) if obj.is_empty() else int(obj[0]["pos"])
	var back := _back_to_lane(lane, x, y, near_x)
	if back.x != x:
		return back
	if obj.is_empty():
		var sh: Dictionary = state["strongholds"][foe]
		var half := int(catalog.defenses["stronghold_half_units"])
		var front := int(sh["pos"]) - (1 if team == 0 else -1) * half
		return _along_lane(lane, x, y, Vector2i(front, clampi(y, -half, half)), int(catalog.economy["unit_body_radius_units"]))
	var near: Dictionary = {}
	var near_d2 := 1 << 62
	for st in obj:
		var d2 := _structure_d2(st, x, y)
		if d2 < near_d2:
			near_d2 = d2
			near = st
	if int(near["level"]) > level and not ranged:
		# Melee walks around the cliff: take the nearer ramp up.
		var d := d_of(foe, x)
		var tr: Dictionary = terrain
		var mid := (int(tr["entry_d_units"]) + int(tr["exit_d_units"])) / 2
		var ramp_in := int(tr["entry_d_units"]) if d >= mid else int(tr["exit_d_units"])
		var ramp_out := int(tr["exit_d_units"]) if ramp_in == int(tr["entry_d_units"]) else int(tr["entry_d_units"])
		u["detour"] = {"foe": foe, "in": ramp_in, "out": ramp_out, "phase": "approach"}
		var g2 = _detour_goal(u, x, y, obj)
		if g2 != null:
			return g2
	return _along_lane(lane, x, y, Vector2i(int(near["pos"]), int(near["lat"])), int(catalog.economy["unit_body_radius_units"]))


var _fort_gaps := {}   # tower id -> its gaps; they never change, so not match state


## A team's towers on open ground (Mike, Dec 28), as [tower, per lane how far
## its wall is from where that lane's troops can walk].
func _open_towers(team: int) -> Array:
	var out: Array = []
	var r := int(catalog.economy["unit_body_radius_units"])
	var side := int(map["ridge_side"])
	for st in state["structures"]:
		if int(st["team"]) != team or not st.has("at"):
			continue
		if _fort_gaps.has(st["id"]):
			out.append([st, _fort_gaps[st["id"]]])
			continue
		var gaps := PackedInt32Array()
		for k in lane_count():
			var pos := clampi(int(st["pos"]), 0, int(map["length_units"]))
			var off := int(st["lat"]) - lane_center(k, pos)
			var lim := _lat_limit(pos, side * off > 0, lane_half(k, pos) - r, int(map["verge_units"]), r, signi(off))
			var dx := maxi(absi(int(st["pos"]) - pos) - int(catalog.defenses["tower_half_units"]), 0)
			gaps.append(dx + maxi(absi(off) - lim - int(catalog.defenses["tower_half_units"]), 0))
		_fort_gaps[st["id"]] = gaps
		out.append([st, gaps])
	return out


## The open-ground tower that a troop with nothing in reach walks to, or {}:
## the nearest one it can get at, when that is nearer than the enemy it would
## go for (`foe_at`), the monster and its objective. As with enemies, what
## stands behind the objective waits.
func _fort_to_storm(u: Dictionary, forts: Array, lane: int, x: int, y: int, reach: int, span: Vector2i, foe: int, obj: Array, foe_at: Vector2i, beast_d2: int) -> Dictionary:
	if u.has("joining") or u.has("detour") or u.has("wander"):
		return {}
	var flies := u.has("at")
	var notice := int(catalog.economy["unit_sight_units" if flies else "unit_spot_units"])
	var best := mini(notice * notice, beast_d2)
	var ex := foe_at.x - x
	var ey := foe_at.y - y
	best = mini(best, ex * ex + ey * ey)
	if obj.is_empty():
		best = mini(best, _stronghold_d2(foe, x, y))
	for st in obj:
		best = mini(best, _structure_d2(st, x, y))
	var out: Dictionary = {}
	if waves != null and foe != Waves.DEFENDERS:
		return out
	var half := int(catalog.defenses["tower_half_units"])
	var fi := -1
	for f in forts:   # as in _home_view: once a square is too far, so is the rest
		if f[0] > best:
			break
		if f[4] > span.y if foe == 1 else f[4] < span.x:
			continue
		if not flies and f[3][lane] >= reach:
			continue
		var d2 := _box_d2(f[4], f[5], half, x, y)
		if d2 < best or (d2 == best and f[1] < fi):
			best = d2
			out = f[2]
			fi = f[1]
	return out


## True when a troop at (x, y) goes for the tower (or the Masterpiece) it may
## attack rather than the enemy troop at (ex, ey): the tower is at least as
## near, or the enemy stands behind it (`span` is the tower's stretch of road).
func _objective_first(foe: int, obj: Array, span: Vector2i, x: int, y: int, ex: int, ey: int) -> bool:
	var d2 := (ex - x) * (ex - x) + (ey - y) * (ey - y)
	if ex > span.y if foe == 1 else ex < span.x:
		return true
	if obj.is_empty():
		return _stronghold_d2(foe, x, y) <= d2
	for st in obj:
		if _structure_d2(st, x, y) <= d2:
			return true
	return false


## Troops leave the lane to get around friends or after an enemy. With nobody
## to fight they come back in, instead of marching on over the grass: a point
## a little ahead on the lane's edge, or where they stand when they are in
## the lane or nearly at their goal (`goal_x`).
func _back_to_lane(lane: int, x: int, y: int, goal_x: int) -> Vector2i:
	var ahead := 6 * int(catalog.units_per_tile)
	var r := int(catalog.economy["unit_body_radius_units"])
	if absi(goal_x - x) <= 2 * ahead or absi(y - lane_center(lane, x)) <= lane_half(lane, x) - r:
		return Vector2i(x, y)
	var nx := x + signi(goal_x - x) * ahead
	return Vector2i(nx, lane_center(lane, nx) + signi(y - lane_center(lane, x)) * maxi(lane_half(lane, nx) - 2 * r, 0))


## The enemy that troops in one home square go for when none is close: the
## nearest to the square's middle (ties by lowest index) within `spot`
## (`unit_spot_tiles`) along the road, over the whole width of the lane and its
## grass, so that nobody slips past on the other side. Left out are enemies
## these troops cannot get at and, so that nobody runs past a tower to its
## death, those beyond the objective (`span`). Returns -1 for none.
func _spot_foe(home: int, columns: Dictionary, cells: Dictionary, bw: int, px: PackedInt64Array, py: PackedInt64Array, lv: PackedInt32Array, team: int, lane: int, level: int, ranged: bool, span: Vector2i, spot: int) -> int:
	var row := ((home + 32768) & 0xFFFF) - 32768
	var x := (home - row) / 65536 * HOME * bw + HOME * bw / 2
	var y := row * HOME * bw + HOME * bw / 2
	var lo := x - spot
	var hi := x + spot
	if team == 0:
		hi = mini(hi, span.y)
	else:
		lo = maxi(lo, span.x)
	var best := -1
	var best_d2 := 1 << 62
	var mid := _bucket(x, bw)
	for k in spot / bw + 2:
		# Columns k cells away on either side hold nothing nearer than this.
		var gap := maxi(k - 1, 0) * bw
		if gap * gap > best_d2:
			break
		for col in ([mid] if k == 0 else [mid - k, mid + k]):
			if not columns.has(col):
				continue
			for r in columns[col]:
				var gy := maxi(maxi(r * bw - y, y - (r + 1) * bw), 0)
				if gap * gap + gy * gy > best_d2:
					continue
				for j in cells[col * 65536 + r]:
					var dx := px[j] - x
					var dy := py[j] - y
					var d2 := dx * dx + dy * dy
					if d2 > best_d2 or (d2 == best_d2 and j > best) or px[j] < lo or px[j] > hi:
						continue
					if not ranged and lv[j] != level:
						continue
					if lv[j] == 0 and not _on_strip(lane, px[j], py[j]):
						continue
					if _multi and not _in_strip(lane, px[j], py[j]):
						continue
					best_d2 = d2
					best = j
	return best


## True when a troop on foot can stand there (or a body's width from there):
## the lane and its grass, but not a ridge bank or what lies behind it.
func _on_strip(lane: int, pos: int, lat: int) -> bool:
	var r := int(catalog.economy["unit_body_radius_units"])
	var off := lat - lane_center(lane, pos)
	var half := lane_half(lane, pos) - r
	return absi(off) <= _lat_limit(pos, int(map["ridge_side"]) * off > 0, half, int(map["verge_units"]), r, signi(off)) + 2 * r


## True when a troop of this lane may go after an enemy standing there: one
## in the next lane is somebody else's fight, unless it comes within reach.
func _in_strip(lane: int, pos: int, lat: int) -> bool:
	return not _multi or absi(lat - lane_center(lane, pos)) <= lane_half(lane, pos) + int(map["verge_units"])


## Where a troop fresh from its painting walks to reach a lane anywhere on
## the field: across the grass and any lanes between, slightly forward at
## the end, and round the ends of its team's ridges, never over them.
func _join_goal(team: int, x: int, y: int, ty: int, r: int) -> Vector2i:
	var tile := int(catalog.units_per_tile)
	var side := int(map["ridge_side"])
	var back := int(terrain["back_offset_units"]) + int(terrain["bank_extra_units"])
	var bank := _bank_span(0)
	var lo := bank.x
	var hi := bank.y
	var d := d_of(team, x)
	for k in lane_count():
		var edge := lane_center(k, x) + side * lane_half(k, x)
		var far := edge + side * back
		if maxi(y, ty) <= mini(edge, far) or mini(y, ty) >= maxi(edge, far):
			continue
		if d > lo - r and d < hi + r:
			return Vector2i(pos_of(team, lo - 2 * r if d - lo < hi - d else hi + 2 * r), y)
		if d <= lo - r:
			return Vector2i(x, ty)   # straight across, not up against the bank
	return Vector2i(x + (1 if team == 0 else -1) * mini(absi(y - ty), 3 * tile), ty)


## Road point for the foe's local (d, offset beyond the lane edge).
func _ridge_point(foe: int, d: int, offset: int, lane: int) -> Vector2i:
	var pos := pos_of(foe, d)
	return Vector2i(pos, lane_center(lane, pos) + int(map["ridge_side"]) * (lane_half(lane, pos) + offset))


## The waypoints of a ridge climb: the foot of a ramp, its top, the tower
## being attacked, then across the walkway and down the other ramp.
## Returns null once the detour is over (or abandoned before the ramp).
func _detour_goal(u: Dictionary, x: int, y: int, obj: Array):
	var dt: Dictionary = u["detour"]
	var foe := int(dt["foe"])
	var tr: Dictionary = terrain
	var r := int(catalog.economy["unit_body_radius_units"])
	var walk := int(tr["walk_offset_units"])
	var close := 2 * r
	var lane := int(u.get("lane", 0))
	var ridge_target: Dictionary = {}
	if not obj.is_empty() and obj[0]["kind"] == "ridge" and int(obj[0]["team"]) == foe:
		ridge_target = obj[0]
	# A cliff runs along the ridge between its ramps. A troop still on a ramp
	# finishes the climb before it walks along the top, and one beside a ramp
	# lines up with it first; heading there slantwise it got caught at the
	# cliff's corner for good (Mike, Dec 26).
	var o := int(map["ridge_side"]) * (y - lane_center(lane, x)) - lane_half(lane, x)
	var d := d_of(foe, x)
	var ramp := int(dt["in"]) if absi(d - int(dt["in"])) <= absi(d - int(dt["out"])) else int(dt["out"])
	var fits := int(tr["ramp_half_width_units"]) - r
	for _i in 4:
		var goal := Vector2i()
		if (dt["phase"] == "across" or (dt["phase"] == "ridge" and not ridge_target.is_empty())) and o <= int(tr["top_offset_units"]):
			return _ridge_point(foe, ramp, walk, lane)
		if (dt["phase"] == "up" and o <= int(tr["top_offset_units"]) or dt["phase"] == "down" and o > int(tr["top_offset_units"])) and absi(d - ramp) > fits:
			return Vector2i(pos_of(foe, ramp), y)
		match str(dt["phase"]):
			"approach":
				if ridge_target.is_empty():
					u.erase("detour")
					return null
				goal = _ridge_point(foe, int(dt["in"]), -(r + 20), lane)
				if _near(x, y, goal, close):
					dt["phase"] = "up"
					continue
			"up":
				goal = _ridge_point(foe, int(dt["in"]), walk, lane)
				if _near(x, y, goal, close):
					dt["phase"] = "ridge"
					continue
			"ridge":
				if ridge_target.is_empty():
					dt["phase"] = "across"
					continue
				return Vector2i(int(ridge_target["pos"]), _ridge_point(foe, d_of(foe, int(ridge_target["pos"])), walk, lane).y)
			"across":
				goal = _ridge_point(foe, int(dt["out"]), walk, lane)
				if _near(x, y, goal, close):
					dt["phase"] = "down"
					continue
			"down":
				goal = _ridge_point(foe, int(dt["out"]), -(r + 60), lane)
				if _near(x, y, goal, close):
					u.erase("detour")
					return null
		return goal
	return null


static func _near(x: int, y: int, g: Vector2i, dist: int) -> bool:
	var dx := x - g.x
	var dy := y - g.y
	return dx * dx + dy * dy <= dist * dist


## Up to `count` other enemies within the splash radius of the primary
## target on the same level, nearest first, ties by id. Structures never
## take splash.
func _splash_targets(ctx: Dictionary, primary: int, team: int, radius: int, count: int) -> Array:
	var units: Array = ctx["units"]
	var lv: PackedInt32Array = ctx["lv"]
	var cands: Array = []
	for c in _within(ctx, 1 - team, ctx["px"][primary], ctx["py"][primary], radius):
		if c[1] != primary and lv[c[1]] == lv[primary]:
			cands.append([c[0], int(units[c[1]]["id"]), c[1]])
	cands.sort()
	var out: Array = []
	for c in cands.slice(0, count):
		out.append(c[2])
	return out


const STRAIGHT_ON: PackedByteArray = [0, 1, 2, 3, 4]
const STEERED: PackedByteArray = [1, 0, 2, 3, 4]


## Move every unit that wants to move, in launch order, against the
## positions of units that already moved this tick. Bodies never overlap:
## a blocked unit tries to sidestep at 45 and 90 degrees, else holds.
func _resolve_movement(units: Array, intents: Dictionary, t: int = 0) -> void:
	_route_segments()   # sets _flies_free
	var r := int(catalog.economy["unit_body_radius_units"])
	var half_lane := int(map["lane_half_width_units"]) - r
	var length := int(map["length_units"])
	var fence: int = int(map["court"].get("behind_tiles", 4)) * int(catalog.units_per_tile)
	var side := int(map["ridge_side"])
	_index_bodies(units, r)
	for i in intents.keys():
		if units[i].has("fx") and _has_fx(units[i], "snare", t):
			intents.erase(i)   # rooted: may fight, not walk
	# Enemy towers near the fight, per team, for the body checks.
	_solid = [[], []]
	for st in state["structures"]:
		_solid[1 - int(st["team"])].append(st)
	if state.has("monsters"):
		for m in state["monsters"]["live"]:
			_solid[0].append(m)
			_solid[1].append(m)
	_going = PackedByteArray()
	_going.resize(units.size())
	_slipping = PackedByteArray()
	_slipping.resize(units.size())
	for i in intents:
		_going[i] = 1
	var look := int(catalog.economy["steer_look_units"])
	var verge := int(map["verge_units"])
	for i in units.size():
		if _going[i] == 0:
			continue
		var u: Dictionary = units[i]
		# A troop that found no way forward last time only looks again every
		# few ticks (staggered by id): a jam costs little, and it still
		# follows as soon as the troops ahead move on.
		if u.has("stuck") and (t + int(u["id"])) % STUCK_RETRY_TICKS != 0:
			_note_idle(u, t)
			continue
		var speed := _body_speed[i]
		if i < _aura_swift.size() and _aura_swift[i] > 0:
			speed = speed * (100 + _aura_swift[i]) / 100
		var slow := maxi(_fx_pct(u, "slow", t), _fx_pct(u, "chill", t)) if u.has("fx") else 0
		if slow > 0:
			speed = speed * (100 - slow) / 100   # round slowed movement down
		var want: Array = intents[i]
		var dist := isqrt(int(want[0]) * int(want[0]) + int(want[1]) * int(want[1]))
		if dist == 0:
			continue
		if _flies_free and _body_flies[i] == 1 and not u.has("joining"):
			_fly(u, want, speed)
			continue
		var step := mini(speed, dist)
		var vx := int(int(want[0]) * step / dist)
		var vy := int(int(want[1]) * step / dist)
		var sidestep := 1 if int(u["id"]) % 2 == 0 else -1
		# Mike: look ahead and start going around a friendly troop that is
		# standing still or slower, instead of bumping into its back.
		var steer := _steer_side(i, vx, vy, step, r, look)
		if steer != 0:
			sidestep = steer
		# Keep going around the same side while still blocked, instead of
		# flip-flopping between two blockers.
		if u.has("veer"):
			sidestep = int(u["veer"])
		# Straight on, then 45 degrees to each side, then 90; a troop that
		# steers around somebody starts with the turn.
		var tries: PackedByteArray = STEERED if steer != 0 else STRAIGHT_ON
		var climbing := u.has("detour")
		var lane := int(u.get("lane", 0))
		# A troop first tries to walk around; if friendly troops with a
		# longer reach wall it in (a firing line), it slips between them
		# (Mike's playtest: no butt sniffers).
		var ground := _body_flies[i] == 0
		var moved := false
		_around_slack = -1   # whatever was gathered for the last troop is stale
		_blocked_by_longer = false
		for attempt in (2 if ground else 1):
			if moved:
				break
			if attempt == 1 and not u.has("inside"):
				if not _blocked_by_longer or not _room_beyond(i, vx, vy, step, r, side):
					break   # nothing to slip through, or no room to come out
			for ti in 5:
				var dx := vx
				var dy := vy
				match tries[ti]:
					1:
						dx = (vx - sidestep * vy) * 707 / 1000
						dy = (sidestep * vx + vy) * 707 / 1000
					2:
						dx = (vx + sidestep * vy) * 707 / 1000
						dy = (-sidestep * vx + vy) * 707 / 1000
					3:
						dx = -sidestep * vy
						dy = sidestep * vx
					4:
						dx = sidestep * vy
						dy = -sidestep * vx
				if dx == 0 and dy == 0:
					continue
				var nx := _body_x[i] + dx
				var ny := _body_y[i] + dy
				var mid := 0   # the lane's centerline there
				if _multi:
					mid = lane_center(lane, nx)
					half_lane = lane_half(lane, nx) - r
				var off := ny - mid
				if u.has("joining"):
					pass   # still walking in from the grass
				elif climbing:
					# Only the side away from the ridge is clamped; the ridge side
					# is checked against the cliff below.
					off = clampi(off, -half_lane, half_lane) if side * off <= half_lane else off
				else:
					var lim := _lat_limit(nx, side * off > 0, half_lane, verge, r, signi(off))
					off = clampi(off, -lim, lim)
				ny = mid + off
				# Never walk past the enemy's back fence.
				if int(u["team"]) == 0:
					nx = mini(nx, length + fence)
				else:
					nx = maxi(nx, -fence)
				if climbing and not _ridge_walkable(int(u["detour"]["foe"]), nx, ny, r, lane):
					continue
				if _can_stand(i, nx, ny, r, step, attempt == 1):
					_shift_body(i, nx, ny)
					if attempt == 1:
						u["inside"] = true
						_slipping[i] = 1
					u["pos"] = nx
					u["lat"] = ny
					if u.has("joining") and absi(off) <= half_lane:
						u.erase("joining")
					# Remember the side while going around; forget it once
					# the way straight ahead is clear again.
					if dx == vx and dy == vy:
						u.erase("veer")
					elif ti > 0 or steer != 0:
						u["veer"] = sidestep
					moved = true
					break
		if moved:
			u.erase("stuck")
			if not u.has("wander"):
				u.erase("idle_from")
		else:
			u["stuck"] = true
			_note_idle(u, t)
	_step_apart(units, r, verge, side)
	_solid = [[], []]


## Slipping through friends is for passing only (Mike, Dec 26: troops stood
## stacked). A troop that stopped inside another one no longer stays there:
## the friend with the longer reach steps aside, or else the troop itself
## steps out. Troops still on their way through are left alone. `inside`
## marks who has to be looked at; nobody else can overlap.
func _step_apart(units: Array, r: int, verge: int, side: int) -> void:
	for i in units.size():
		var u: Dictionary = units[i]
		if not u.has("inside"):
			continue
		var over := _overlapping(i, r)
		if over.is_empty():
			u.erase("inside")
			continue
		if _slipping[i] == 1:
			continue
		var free := true
		for j in over:
			if not _step_away(units[j], j, i, r, verge, side):
				free = false
		if not free and not _step_away(u, i, over[0], r, verge, side):
			# Walled in: it squeezes outward anyway, and the next one is
			# pushed on in the same way.
			_step_away(u, i, over[0], r, verge, side, true)


## The ground troops whose bodies overlap troop i's.
func _overlapping(i: int, r: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var x := _body_x[i]
	var y := _body_y[i]
	var min_d2 := 4 * r * r
	for col in range(_grid_col(x - 2 * r), _grid_col(x + 2 * r) + 1):
		for c in range(col * _grid_rows + _grid_row(y - 2 * r), col * _grid_rows + _grid_row(y + 2 * r) + 1):
			var j := _grid_head[c]
			while j != -1:
				if j != i:
					var dx := _body_x[j] - x
					var dy := _body_y[j] - y
					if dx * dx + dy * dy < min_d2:
						out.append(j)
				j = _grid_next[j]
	return out


## Troop i takes one step away from troop `from`: straight away, or up to 90
## degrees to either side of that. False when every way is closed. With
## `squeeze` friends don't close it.
func _step_away(u: Dictionary, i: int, from: int, r: int, verge: int, side: int, squeeze: bool = false) -> bool:
	if u.has("detour"):
		return false   # on a ridge there is nowhere to go
	var dx := _body_x[i] - _body_x[from]
	var dy := _body_y[i] - _body_y[from]
	if dx == 0 and dy == 0:
		dx = -1 if _body_team[i] == 0 else 1   # right on top: back off
	var dist := maxi(isqrt(dx * dx + dy * dy), 1)
	var step := _body_speed[i]
	var vx := dx * step / dist
	var vy := dy * step / dist
	var turn := 1 if _body_id[i] % 2 == 0 else -1
	var lane := int(u.get("lane", 0))
	_around_slack = -1
	for k in 5:
		var wx := vx
		var wy := vy
		match k:
			1, 2:
				var s := turn if k == 1 else -turn
				wx = (vx - s * vy) * 707 / 1000
				wy = (s * vx + vy) * 707 / 1000
			3, 4:
				var s := turn if k == 3 else -turn
				wx = -s * vy
				wy = s * vx
		var nx := _body_x[i] + wx
		var ny := _body_y[i] + wy
		if not u.has("joining"):
			var mid := lane_center(lane, nx)
			var off := ny - mid
			if absi(off) > _lat_limit(nx, side * off > 0, lane_half(lane, nx) - r, verge, r, signi(off)):
				continue
		if (wx != 0 or wy != 0) and _can_stand(i, nx, ny, r, step, false, squeeze):
			_shift_body(i, nx, ny)
			u["pos"] = nx
			u["lat"] = ny
			return true
	return false


## True when troop i, held up by friends with a longer reach, finds a free
## place to stand within SLIP_BODIES behind them on its way (vx, vy).
## Anyone else in between closes the way.
func _room_beyond(i: int, vx: int, vy: int, step: int, r: int, side: int) -> bool:
	var u: Dictionary = _combat_units[i]
	var lane := int(u.get("lane", 0))
	var min_d2 := 4 * r * r
	for k in range(1, 2 * SLIP_BODIES + 1):
		var x := _body_x[i] + vx * k * r / step
		var y := _body_y[i] + vy * k * r / step
		var off := y - lane_center(lane, x)
		if not u.has("joining") and absi(off) > _lat_limit(x, side * off > 0, lane_half(lane, x) - r, int(map["verge_units"]), r, signi(off)):
			return false
		var free := true
		for col in range(_grid_col(x - 2 * r), _grid_col(x + 2 * r) + 1):
			for c in range(col * _grid_rows + _grid_row(y - 2 * r), col * _grid_rows + _grid_row(y + 2 * r) + 1):
				var j := _grid_head[c]
				while j != -1:
					var dx := _body_x[j] - x
					var dy := _body_y[j] - y
					if j != i and dx * dx + dy * dy < min_d2:
						if _body_team[j] != _body_team[i] or _body_reach[j] <= _body_reach[i]:
							return false
						free = false
					j = _grid_next[j]
		if free:
			return true
	return false


## How far from the road's centre a troop's body may go at road position
## `pos`: the lane plus a grass verge (Mike: troops may leave the lane to get
## around allies), but not onto the raised bank of either ridge, as long as it
## is drawn. Before and after a bank the grass narrows at 45 degrees, so that
## a crowd out there is led into the lane instead of piling up at the bank
## (Mike, Dec 26: troops got stuck on the platforms).
func _lat_limit(pos: int, toward_ridge: bool, half_lane: int, verge: int, r: int, lat_sign: int = 0) -> int:
	if not toward_ridge or verge <= 0:
		return _bend_cap(pos, lat_sign, half_lane, half_lane + verge)
	var bank := _bank_span(r)
	var d := mini(pos, int(map["length_units"]) - pos)
	var off_bank := maxi(bank.x - d, d - bank.y)
	if off_bank <= 0:
		return half_lane
	return _bend_cap(pos, lat_sign, half_lane, half_lane + mini(verge, off_bank))


## The stretch of a ridge's raised bank, as distances from its team's gate,
## widened by a body of radius `r`.
func _bank_span(r: int) -> Vector2i:
	var wide := int(terrain["ramp_half_width_units"]) + int(terrain["bank_extra_units"]) + r
	return Vector2i(int(terrain["exit_d_units"]) - wide, int(terrain["entry_d_units"]) + wide)


## On the inside of a rounded corner the verge stops two tiles short of the
## arc's centre, so troops never fold over the bend (never below the lane).
func _bend_cap(pos: int, lat_sign: int, half_lane: int, lim: int) -> int:
	var radius := int(map.get("corner_radius_units", 0))
	if lat_sign == 0 or radius <= 0 or lim <= radius - 2 * int(catalog.units_per_tile):
		return lim
	var g: Array = _route_segments()[_seg_index(pos)]
	if not g[10]:
		return lim
	# Turning toward +lat when the lateral vector swings against the travel.
	var swing := (int(g[8]) - int(g[6])) * int(g[2]) + (int(g[9]) - int(g[7])) * int(g[3])
	var inside := -1 if swing > 0 else 1
	if inside != lat_sign:
		return lim
	return maxi(half_lane, mini(lim, radius - 2 * int(catalog.units_per_tile)))


## True when a climbing body can stand here: the lane, a ramp, or the
## ridge top. The cliff between them is impassable (GDD 10, 14).
func _ridge_walkable(foe: int, pos: int, lat: int, r: int, lane: int = 0) -> bool:
	var tr: Dictionary = terrain
	var o := int(map["ridge_side"]) * (lat - lane_center(lane, pos)) - lane_half(lane, pos)
	if o <= -r:
		return true
	var d := d_of(foe, pos)
	var rh := int(tr["ramp_half_width_units"])
	var on_ramp_d := absi(d - int(tr["entry_d_units"])) <= rh - r or absi(d - int(tr["exit_d_units"])) <= rh - r
	if o <= int(tr["top_offset_units"]):
		return on_ramp_d
	var in_ridge_d := d >= int(tr["exit_d_units"]) - rh + r and d <= int(tr["entry_d_units"]) + rh - r
	return in_ridge_d and o <= int(tr["back_offset_units"]) - r


## Movement-phase body index. One entry per troop, same order as the units
## list, in packed arrays: reading a troop's dictionary for every neighbour
## of every troop was most of a big battle's cost.
var _body_x := PackedInt64Array()
var _body_y := PackedInt64Array()
var _body_id := PackedInt64Array()
var _body_team := PackedByteArray()
var _body_flies := PackedByteArray()
var _body_reach := PackedInt32Array()
var _body_speed := PackedInt32Array()
var _going := PackedByteArray()      # 1 for troops that want to move this tick
var _slipping := PackedByteArray()   # 1 for troops that slipped through friends this tick
## Ground troops by square cell as wide as a body, each cell a linked list
## in the order the troops entered it (flyers never block anyone).
var _grid_head := PackedInt32Array()
var _grid_tail := PackedInt32Array()
var _grid_next := PackedInt32Array()
var _grid_prev := PackedInt32Array()
var _grid_w := 1                     # cell width in map units
var _grid_x0 := 0                    # first cell along and across the road
var _grid_y0 := 0
var _grid_cols := 1
var _grid_rows := 1
var _solid: Array = [[], []]         # team -> enemy structures its troops bump into


func _index_bodies(units: Array, r: int) -> void:
	var n := units.size()
	for arr in [_body_x, _body_y, _body_id, _body_team, _body_flies, _body_reach, _body_speed, _grid_next, _grid_prev]:
		arr.resize(n)
	_grid_w = maxi(2 * r, 1)
	# Reach, speed and flight per kind of troop, looked up once per tick.
	var kinds := {}
	var x0 := 0
	var y0 := 0
	var x1 := 0
	var y1 := 0
	for i in n:
		var u: Dictionary = units[i]
		var x: int = u["pos"]
		var y: int = u["lat"]
		var kind = u["unit"] if _own_rules.is_empty() else [u["seat"], u["unit"]]
		if not kinds.has(kind):
			var ru := rules_of(u)
			kinds[kind] = PackedInt32Array([int(ru["reach_units"]), int(ru["speed_units_per_tick"]), 1 if bool(ru["flying"]) else 0])
		var k: PackedInt32Array = kinds[kind]
		_body_x[i] = x
		_body_y[i] = y
		_body_id[i] = u["id"]
		_body_team[i] = u["team"]
		_body_reach[i] = k[0]
		_body_speed[i] = k[1]
		_body_flies[i] = k[2]
		if i == 0:
			x0 = x
			x1 = x
			y0 = y
			y1 = y
		x0 = mini(x0, x)
		x1 = maxi(x1, x)
		y0 = mini(y0, y)
		y1 = maxi(y1, y)
	# Cells past the edge count as the edge cell, so a body may leave the
	# box; distances are always checked exactly.
	_grid_x0 = _bucket(x0, _grid_w) - 2
	_grid_y0 = _bucket(y0, _grid_w) - 2
	_grid_cols = _bucket(x1, _grid_w) + 3 - _grid_x0
	_grid_rows = _bucket(y1, _grid_w) + 3 - _grid_y0
	_grid_head.resize(_grid_cols * _grid_rows)
	_grid_tail.resize(_grid_cols * _grid_rows)
	_grid_head.fill(-1)
	_grid_tail.fill(-1)
	for i in n:
		if _body_flies[i] == 0:
			_enter_cell(i, _grid_col(_body_x[i]) * _grid_rows + _grid_row(_body_y[i]))


func _grid_col(x: int) -> int:
	return clampi(_bucket(x, _grid_w) - _grid_x0, 0, _grid_cols - 1)


func _grid_row(y: int) -> int:
	return clampi(_bucket(y, _grid_w) - _grid_y0, 0, _grid_rows - 1)


func _enter_cell(i: int, c: int) -> void:
	var last := _grid_tail[c]
	_grid_prev[i] = last
	_grid_next[i] = -1
	if last == -1:
		_grid_head[c] = i
	else:
		_grid_next[last] = i
	_grid_tail[c] = i


## Troop i now stands at (nx, ny).
func _shift_body(i: int, nx: int, ny: int) -> void:
	if _body_flies[i] == 0:
		var c0 := _grid_col(_body_x[i]) * _grid_rows + _grid_row(_body_y[i])
		var c1 := _grid_col(nx) * _grid_rows + _grid_row(ny)
		if c0 != c1:
			var before := _grid_prev[i]
			var after := _grid_next[i]
			if before == -1:
				_grid_head[c0] = after
			else:
				_grid_next[before] = after
			if after == -1:
				_grid_tail[c0] = before
			else:
				_grid_prev[after] = before
			_enter_cell(i, c1)
	_body_x[i] = nx
	_body_y[i] = ny


## Floor division of a road position into buckets of width w.
static func _bucket(x: int, w: int) -> int:
	return x / w if x >= 0 else -((-x + w - 1) / w)


## Which way to veer (1 or -1, matching the sidestep rotation) around the
## nearest friendly ground body ahead within `look` that is holding still or
## slower, or 0 when the way ahead is clear.
func _steer_side(i: int, vx: int, vy: int, step: int, r: int, look: int) -> int:
	if look <= 0 or step <= 0 or _body_flies[i] == 1:
		return 0
	var my_speed := _body_speed[i]
	var my_reach := _body_reach[i]
	var my_team := _body_team[i]
	var best_t := look + 1
	var side := 0
	var ux := _body_x[i]
	var uy := _body_y[i]
	var wide := 2 * r
	# Only the cells around the look-ahead segment, widened by a body.
	var ex := ux + vx * look / step
	var ey := uy + vy * look / step
	var row0 := _grid_row(mini(uy, ey) - wide)
	var row1 := _grid_row(maxi(uy, ey) + wide)
	for col in range(_grid_col(mini(ux, ex) - wide), _grid_col(maxi(ux, ex) + wide) + 1):
		for c in range(col * _grid_rows + row0, col * _grid_rows + row1 + 1):
			var j := _grid_head[c]
			while j != -1:
				var o := j
				j = _grid_next[j]
				if _body_team[o] != my_team or (_going[o] == 1 and _body_speed[o] >= my_speed) or o == i:
					continue
				if _body_reach[o] > my_reach:
					continue   # slips through a longer-reach firing line instead
				var dx := _body_x[o] - ux
				var dy := _body_y[o] - uy
				var along := (dx * vx + dy * vy) / step
				if along <= 0 or along >= best_t:
					continue
				var across := (vx * dy - vy * dx) / step
				if absi(across) >= wide:
					continue
				best_t = along
				# Veer away from the side the blocker sits on; dead ahead
				# keeps the unit's own preference.
				if across == 0:
					side = 1 if _body_id[i] % 2 == 0 else -1
				else:
					side = -1 if across > 0 else 1
	return side


## The bodies and towers around the troop being moved: every step it may try
## lies within _around_slack of (_around_x, _around_y), so they are looked
## up once instead of once per try.
var _around := PackedInt32Array()
var _around_solid: Array = []
var _around_stronghold := false
var _around_x := 0
var _around_y := 0
var _around_slack := -1


func _look_around(i: int, x: int, y: int, r: int, slack: int) -> void:
	_around_x = x
	_around_y = y
	_around_slack = slack
	_around.clear()
	_around_solid.clear()
	var foe := 1 - _body_team[i]
	_around_stronghold = absi(int(state["strongholds"][foe]["pos"]) - x) <= int(catalog.defenses["stronghold_half_units"]) + r + slack
	var span := int(catalog.defenses["tower_half_units"]) + 2 * r + slack
	for st in _solid[_body_team[i]]:
		if absi(int(st["pos"]) - x) <= span:
			_around_solid.append(st)
	if _body_flies[i] == 1:
		return   # flyers pass over every troop
	var near := 2 * r + slack
	var row0 := _grid_row(y - near)
	var row1 := _grid_row(y + near)
	for col in range(_grid_col(x - near), _grid_col(x + near) + 1):
		for c in range(col * _grid_rows + row0, col * _grid_rows + row1 + 1):
			var j := _grid_head[c]
			while j != -1:
				if j != i and absi(_body_x[j] - x) < near and absi(_body_y[j] - y) < near:
					_around.append(j)
				j = _grid_next[j]


## True when troop i may stand at (nx, ny), a step of at most `step` away.
## `through_ranged`: friendly bodies with a longer reach don't block (a
## shorter-reach troop slipping through a firing line). `squeeze`: no
## friendly body does.
func _can_stand(i: int, nx: int, ny: int, r: int, step: int, through_ranged: bool, squeeze: bool = false) -> bool:
	var min_d2 := 4 * r * r
	var foe := 1 - _body_team[i]
	var r2 := r * r
	var ux := _body_x[i]
	var uy := _body_y[i]
	if _around_slack < 0:
		_look_around(i, ux, uy, r, step)
	if absi(nx - _around_x) > _around_slack or absi(ny - _around_y) > _around_slack:
		_look_around(i, nx, ny, r, step)   # clamped back from far outside
	if _around_stronghold:
		var sd_new := _stronghold_d2(foe, nx, ny)
		if sd_new < r2 and sd_new < _stronghold_d2(foe, ux, uy):
			return false
	# Enemy towers are solid; friendly troops pass their own (the arch).
	for st in _around_solid:
		var d_new := _structure_d2(st, nx, ny)
		if d_new < r2 and d_new < _structure_d2(st, ux, uy):
			return false
	var my_reach := _body_reach[i]
	var my_team := _body_team[i]
	for o in _around:
		var ox := _body_x[o]
		var oy := _body_y[o]
		var dx := ox - nx
		var dy := oy - ny
		var d2 := dx * dx + dy * dy
		if d2 >= min_d2:
			continue
		var longer := _body_team[o] == my_team and _body_reach[o] > my_reach
		if (through_ranged and longer) or (squeeze and _body_team[o] == my_team):
			continue
		# Already overlapping (for example spawned on top): allow separating.
		dx = ox - ux
		dy = oy - uy
		if d2 <= dx * dx + dy * dy:
			if longer:
				_blocked_by_longer = true
			return false
	return true


## Set when a body check fails on a friendly troop with a longer reach,
## so the mover knows slipping through might help.
var _blocked_by_longer := false


## The structures the attackers of `team` may damage right now (GDD 12):
## the outer tower, then completed ridge towers from highest d to lowest,
## then the inner tower, then all four guards together. Empty means the
## stronghold itself is exposed. With several lanes each lane's attackers
## have to break that lane's own towers; the guards protect all of them.
## Towers built on open ground bar no way: they can be hit at any time
## (_open_towers).
## The creatures of boss waves leave the ridge alone: a boss got stuck on its
## ramp, where the defenders can't follow, and the match never ended.
func objective_group(team: int, lane: int = 0) -> Array:
	var outer: Array = []
	var ridge: Array = []
	var inner: Array = []
	var guards: Array = []
	for st in state["structures"]:
		if int(st["team"]) != team or int(st["hp"]) <= 0 or int(st.get("lane", lane)) != lane:
			continue
		match str(st["kind"]):
			"outer":
				outer.append(st)
			"ridge":
				if not st.has("at") and waves == null:
					ridge.append(st)
			"inner":
				inner.append(st)
			"guard":
				guards.append(st)
	if not outer.is_empty():
		return outer
	if not ridge.is_empty():
		ridge.sort_custom(func(a, b):
			var da := d_of(team, int(a["pos"]))
			var db := d_of(team, int(b["pos"]))
			return da > db if da != db else int(a["id"]) < int(b["id"]))
		return [ridge[0]]
	if not inner.is_empty():
		return inner
	return guards


func _stronghold_exposed(team: int) -> bool:
	return objective_group(team).is_empty()


func _unit_by_id(id: int) -> Dictionary:
	for u in state["units"]:
		if u["id"] == id:
			return u
	return {}


# --- heroes and effects (GDD 16-17) ------------------------------------------

var _stat_cache: Dictionary = {}


## Combat stats of a live unit: the catalog entry, grown by level for heroes
## (a percent of the base per level, less past the early levels, rounded down).
func unit_stats(u: Dictionary) -> Dictionary:
	var base: Dictionary = rules_of(u)
	if not u.has("hero"):
		var rank := int(u.get("birth_tier", 0)) - int(base["tier"])
		if rank < 0 or str(base["kind"]) != "regular":
			rank = 0
		if u.has("wild"):   # comes with a boss wave and hits harder
			var wild := _grown_of(u, base)
			var key := "%d wild %d" % [rank, int(u["wild"])]
			if not wild.has(key):
				var plain: Dictionary = u.duplicate()
				plain.erase("wild")
				wild[key] = unit_stats(plain).duplicate()
				wild[key]["hit"] = int(wild[key]["hit"]) * int(u["wild"]) / 100
			return wild[key]
		if rank == 0:
			return base
		var ranks := _grown_of(u, base)
		if not ranks.has(rank):
			var ru: Dictionary = catalog.rank_up
			var up := base.duplicate()
			up["hp"] = int(base["hp"]) * (100 + int(ru["hp_pct"]) * rank) / 100
			up["hit"] = int(base["hit"]) * (100 + int(ru["hit_pct"]) * rank) / 100
			up["padding"] = int(base["padding"]) + int(ru["padding"]) * rank
			ranks[rank] = up
		return ranks[rank]
	if u.has("giant"):
		return _grown_of(u, base).get_or_add(u["giant"], waves.giant_stats(base, u["giant"]))
	if int(u["level"]) <= 1:
		return base
	var levels := _grown_of(u, base)
	if not levels.has(int(u["level"])):
		var h: Dictionary = catalog.assaults["heroes"]
		var grown := base.duplicate()
		var lv := mini(int(u["level"]), int(h["early_levels"])) - 1
		var late := int(u["level"]) - 1 - lv
		grown["hp"] = int(base["hp"]) * (100 + int(h["hp_gain_pct"]) * lv + int(h["late_hp_gain_pct"]) * late) / 100
		grown["hit"] = int(base["hit"]) * (100 + int(h["hit_gain_pct"]) * lv + int(h["late_hit_gain_pct"]) * late) / 100
		levels[int(u["level"])] = grown
	return levels[int(u["level"])]


## Rank or level -> grown stats, for this troop's kind (a kind with its
## player's own stat points has one per seat).
func _grown_of(u: Dictionary, base: Dictionary) -> Dictionary:
	var kinds: Dictionary = _stat_cache.get_or_add(int(u["seat"]) if base.has("own") else -1, {})
	return kinds.get_or_add(u["unit"], {})


func hero_rank(u: Dictionary) -> int:
	var r := 0
	for at in catalog.assaults["heroes"]["rank_at_level"]:
		if int(u.get("level", 1)) >= int(at):
			r += 1
	return maxi(r, 1)


func _ability(u: Dictionary) -> Dictionary:
	return hero_rules(int(u["seat"]), u["unit"])["ability"]


func _ranked(values, u: Dictionary) -> int:
	if typeof(values) != TYPE_ARRAY:
		return int(values)
	return int(values[mini(hero_rank(u), values.size()) - 1])


func _has_fx(u: Dictionary, kind: String, t: int) -> bool:
	var fx: Dictionary = u.get("fx", {})
	if not fx.has(kind):
		return false
	var e: Array = fx[kind]
	return t >= int(e[1]) and t < int(e[2])


func _fx_pct(u: Dictionary, kind: String, t: int) -> int:
	return int(u["fx"][kind][0]) if _has_fx(u, kind, t) else 0


## Add a timed effect that starts next tick; keep only the strongest one
## per stat (GDD 18, Effects).
func _add_fx(u: Dictionary, kind: String, pct: int, start: int, ticks: int) -> void:
	if not u.has("fx"):
		u["fx"] = {}
	var fx: Dictionary = u["fx"]
	if fx.has(kind) and int(fx[kind][2]) > start and int(fx[kind][0]) > pct:
		return
	fx[kind] = [pct, start, start + ticks]


func _expire_fx(t: int) -> void:
	for u in state["units"]:
		if not u.has("fx"):
			continue
		var fx: Dictionary = u["fx"]
		for k in fx.keys():
			if int(fx[k][2]) <= t:
				fx.erase(k)
		if fx.is_empty():
			u.erase("fx")


## Base gap divided by one plus the strongest speed bonus, rounded up to
## whole ticks, at least one (GDD 18).
func _attack_gap(u: Dictionary, stats: Dictionary, t: int, aura_haste: int = 0, drowsy: int = 0) -> int:
	var bonus := maxi(_fx_pct(u, "haste", t), aura_haste)
	if u.has("hero"):
		var ab := _ability(u)
		if ab.has("overdrive_pct") and int(u["hp"]) * 2 < int(u["max_hp"]):
			bonus = maxi(bonus, _ranked(ab["overdrive_pct"], u))
	var base := int(stats["gap_ticks"])
	var chill := maxi(_fx_pct(u, "chill", t), drowsy)
	if chill > 0:
		base = (base * 100 + 99 - chill) / (100 - chill)   # rounded up
	if bonus <= 0:
		return base
	return maxi((base * 100 + 100 + bonus - 1) / (100 + bonus), 1)


## Every live Marshal's Rally aura: [team, pos, lat, radius2, pct, hero].
func _rally_auras(units: Array, _t: int) -> Array:
	var out: Array = []
	for u in units:
		if not u.has("hero"):
			continue
		var ab := _ability(u)
		if str(ab["kind"]) == "rally":
			var r := int(ab["aura_units"])
			out.append([int(u["team"]), int(u["pos"]), int(u["lat"]), r * r, _ranked(ab["aura_pct"], u), u])
	return out


## The hero behind the aura that _aura_at found last, or {}.
var _aura_source: Dictionary = {}


## Strongest friendly attack aura at a point, in percent.
func _aura_at(auras: Array, team: int, x: int, y: int) -> int:
	var best := 0
	_aura_source = {}
	for a in auras:
		if int(a[0]) != team:
			continue
		var dx := x - int(a[1])
		var dy := y - int(a[2])
		if dx * dx + dy * dy <= int(a[3]):
			if int(a[4]) > best:
				best = int(a[4])
				_aura_source = a[5]
	return best


## Enemies of `team` within `reach` of unit i, as [d2, id, index], nearest
## first. `same_level` keeps only those on the caster's level.
func _enemies_near(ctx: Dictionary, x: int, y: int, team: int, reach: int, level: int = -1) -> Array:
	var units: Array = ctx["units"]
	var lv: PackedInt32Array = ctx["lv"]
	var out: Array = []
	for c in _within(ctx, 1 - team, x, y, reach):
		if level < 0 or lv[c[1]] == level:
			out.append([c[0], int(units[c[1]]["id"]), c[1]])
	out.sort()
	return out


## Cast the hero's active skill if it is eligible (GDD 17). Returns true
## when a cast happened; the caller starts the attack gap.
func _try_cast(i: int, u: Dictionary, _stats: Dictionary, ctx: Dictionary) -> bool:
	var t: int = ctx["t"]
	var ab := _ability(u)
	if not ab.has("mana") or int(u["mana"]) < int(ab["mana"]) or t < int(u["cast_ready"]):
		return false
	var units: Array = ctx["units"]
	var px: PackedInt64Array = ctx["px"]
	var py: PackedInt64Array = ctx["py"]
	var lv: PackedInt32Array = ctx["lv"]
	var team := int(u["team"])
	var x := px[i]
	var y := py[i]
	if catalog.HERO_SPELL_NEEDS.has(ab["kind"]):
		if not _cast_spell(i, u, ab, ctx):
			return false
		u["mana"] = mini(int(u["mana"]) - int(ab["mana"]), int(catalog.assaults["heroes"]["mana_max"]))
		u["cast_ready"] = t + int(ab["cooldown_ticks"])
		return true
	var targets: Array = []     # unit indices
	var primary := -1
	match str(ab["kind"]):
		"burst", "storm":
			var radius := int(ab["radius_units"])
			var need := int(ab["min_targets"])
			var best_count := 0
			for c in _enemies_near(ctx, x, y, team, int(ab["reach_units"])):
				var group := _enemies_near(ctx, px[c[2]], py[c[2]], team, radius, lv[c[2]])
				if group.size() < need:
					continue
				if str(ab["kind"]) == "storm":
					primary = c[2]   # the closest group
					break
				if group.size() > best_count:
					best_count = group.size()
					primary = c[2]   # densest cluster; ties keep the nearer
			if primary == -1:
				return false
			for g in _enemies_near(ctx, px[primary], py[primary], team, radius, lv[primary]).slice(0, int(ab["max_targets"])):
				targets.append(g[2])
		"stun":
			var cands: Array = []
			for c in _enemies_near(ctx, x, y, team, int(ab["reach_units"]), lv[i]):
				var e: Dictionary = units[c[2]]
				if e.has("giant") or t < int(e.get("stun_immune", 0)) or _has_fx(e, "stun", t + 1):
					continue
				var est: Dictionary = rules_of(e)
				var pref := 0 if e.has("hero") else (1 if est["attack"] == "siege" else 2)
				cands.append([pref, c[0], c[1], c[2]])
			if cands.is_empty():
				return false
			cands.sort()
			primary = cands[0][3]
			for c in cands.slice(0, int(ab.get("max_targets", 1))):
				targets.append(c[3])
		"drain":
			var cands2: Array = []
			for c in _enemies_near(ctx, x, y, team, int(ab["reach_units"])):
				var e2: Dictionary = units[c[2]]
				if e2.has("hero") and int(e2["mana"]) > 0:
					cands2.append([-int(e2["mana"]), c[0], c[1], c[2]])
			if cands2.is_empty():
				return false
			cands2.sort()
			primary = cands2[0][3]
			targets = [primary]
		"rally":
			var allies := 0
			var r := int(ab["aura_units"])
			for j in units.size():
				if j != i and int(units[j]["team"]) == team:
					var dx := px[j] - x
					var dy := py[j] - y
					if dx * dx + dy * dy <= r * r:
						allies += 1
			if allies < int(ab["min_allies"]):
				return false
			var foe_near := not _enemies_near(ctx, x, y, team, int(ab["enemy_units"])).is_empty()
			var er := int(ab["enemy_units"])
			for st in state["structures"]:
				if int(st["team"]) != team and _structure_d2(st, x, y) <= er * er:
					foe_near = true
			if not foe_near:
				return false
			u["mana"] = int(u["mana"]) - int(ab["mana"])
			u["cast_ready"] = t + int(ab["cooldown_ticks"])
			var pct := _ranked(ab["haste_pct"], u)
			for j in units.size():
				if int(units[j]["team"]) != team:
					continue
				_haste_by[units[j]["id"]] = [int(u["seat"]), str(u["unit"])]
				var dx2 := px[j] - x
				var dy2 := py[j] - y
				if dx2 * dx2 + dy2 * dy2 <= r * r:
					_add_fx(units[j], "haste", pct, t + 1, int(ab["haste_ticks"]))
			events.append({"type": "cast", "from": u["id"], "skill": "drum_roll", "spell": ab.get("spell", "")})
			return true
		"heal":
			# The most hurt friends around, the hero included, each missing
			# at least what the spell gives back.
			var amount := _ranked(ab["heal"], u)
			var hurt: Array = []
			var hr := int(ab["radius_units"])
			for j in units.size():
				var missing := int(units[j]["max_hp"]) - int(units[j]["hp"])
				if int(units[j]["team"]) != team or missing < amount or int(units[j]["hp"]) <= 0:
					continue
				var hx := px[j] - x
				var hy := py[j] - y
				if hx * hx + hy * hy <= hr * hr:
					hurt.append([-missing, int(units[j]["id"]), j])
			if hurt.size() < int(ab["min_targets"]):
				return false
			hurt.sort()
			u["mana"] = int(u["mana"]) - int(ab["mana"])
			u["cast_ready"] = t + int(ab["cooldown_ticks"])
			var heals: Dictionary = ctx["heals"]
			for c in hurt.slice(0, int(ab["max_targets"])):
				heals[c[1]] = int(heals.get(c[1], 0)) + amount
				ctx["healers"].get_or_add(c[1], []).append([i, amount])
			events.append({"type": "cast", "from": u["id"], "skill": "heal", "spell": ab.get("spell", "")})
			return true
	# Spend mana and cooldown; one uphill roll for the whole cast.
	u["mana"] = int(u["mana"]) - int(ab["mana"])
	u["cast_ready"] = t + int(ab["cooldown_ticks"])
	events.append({"type": "cast", "from": u["id"], "skill": ab["kind"], "spell": ab.get("spell", ""), "to": units[primary]["id"]})
	if str(ab["kind"]) != "stun" and _uphill_miss(lv[i], lv[primary], int(u["id"]), int(units[primary]["id"]), t):
		events.append({"type": "miss", "from": u["id"], "to": units[primary]["id"]})
		return true
	var hits: Dictionary = ctx["hits"]
	match str(ab["kind"]):
		"burst", "storm":
			var dmg_rule := {"hit": _ranked(ab["damage"], u), "attack": ab["attack"]}
			for j in targets:
				var ts: Dictionary = unit_stats(units[j])
				var more := _element_pct(u, units[j])
				var dmg: int = catalog.hit_damage(dmg_rule, ts["armor"], int(ts["padding"]) + _aura_pad(ctx, j), 1, false, more)
				if _aura_pad(ctx, j) > 0:
					_note_blocked(j, catalog.hit_damage(dmg_rule, ts["armor"], int(ts["padding"]), 1, false, more) - dmg)
				_hurt(hits, int(u["seat"]), str(u["unit"]), units[j], dmg)
				events.append({"type": "attack", "from": u["id"], "to": units[j]["id"], "damage": dmg, "splash": j != primary})
				if ab.has("slow_pct"):
					_add_fx(units[j], "slow", _ranked(ab["slow_pct"], u), t + 1, int(ab["slow_ticks"]))
		"stun":
			var dur := _ranked(ab["stun_ticks"], u)
			for j in targets:
				_add_fx(units[j], "stun", 100, t + 1, dur)
				units[j]["stun_immune"] = t + 1 + dur + int(ab["immune_ticks"])
				# What the target would have dealt in that time.
				var idle: Dictionary = unit_stats(units[j])
				tally.add(int(u["seat"]), str(u["unit"]), "support", int(idle["hit"]) * dur / maxi(int(idle["gap_ticks"]), 1))
		"drain":
			ctx["drains"].append([units[primary], _ranked(ab["drain"], u), int(ab["damage_per_mana"]), int(u["id"]), int(u["seat"]), str(u["unit"])])
	return true


## The middle of the densest group of enemies in reach as an index, or -1.
func _crowd(ctx: Dictionary, x: int, y: int, team: int, ab: Dictionary) -> int:
	var px: PackedInt64Array = ctx["px"]
	var py: PackedInt64Array = ctx["py"]
	var best := -1
	var best_n := int(ab["min_targets"]) - 1
	for c in _enemies_near(ctx, x, y, team, int(ab["reach_units"])):
		var k := _within(ctx, 1 - team, px[c[2]], py[c[2]], int(ab["radius_units"])).size()
		if k > best_n:
			best_n = k
			best = c[2]
	return best


## Whether an enemy troop or tower is within `reach`.
func _foe_within(ctx: Dictionary, x: int, y: int, team: int, reach: int) -> bool:
	if _nearest_of(ctx, 1 - team, x, y, reach, {}) != -1:
		return true
	return state["structures"].any(func(st): return int(st["team"]) != team and _structure_d2(st, x, y) <= reach * reach)


## The hero abilities of HERO_SPELL_NEEDS. Returns false, having done
## nothing, when there is no use for it now; the caller pays.
func _cast_spell(i: int, u: Dictionary, ab: Dictionary, ctx: Dictionary) -> bool:
	var t: int = ctx["t"]
	var units: Array = ctx["units"]
	var x: int = ctx["px"][i]
	var y: int = ctx["py"][i]
	var team := int(u["team"])
	var kind := str(ab["kind"])
	var amount := _ranked(ab[catalog.HERO_SPELL_KEYS[kind][0]], u)
	var cast := {"type": "cast", "from": u["id"], "skill": kind, "spell": ab.get("spell", "")}
	var struck: Array = []     # indices, the first is where the picture points
	match kind:
		"barrier", "guard":
			if not _foe_within(ctx, x, y, team, int(ab["enemy_units"])):
				return false
			var fx := "ward" if kind == "barrier" else "guard"
			var friends := _friends_near(ctx, x, y, team, int(ab["radius_units"])).filter(func(c): return not _has_fx(units[c[2]], fx, t + 1))
			if friends.size() < int(ab["min_allies"]):
				return false
			for c in friends.slice(0, int(ab.get("max_targets", friends.size()))):
				_afflict(units[c[2]], fx, amount, t, int(ab[fx + "_ticks"]), u)
				struck.append(c[2])
		"summon":
			if not _foe_within(ctx, x, y, team, int(ab["enemy_units"])):
				return false
			var uid: String = catalog.called_unit(u["unit"], str(ab.get("role", "tank")), hero_rank(u) - 1)
			var came := 0
			for k in _ranked(ab["count"], u):
				came += int(_call_later(int(u["seat"]), uid, u, amount))
			if came == 0:
				return false
		"smash":
			# Towers first; without one in reach, the toughest enemy.
			var reach := int(ab["reach_units"])
			var tower: Dictionary = {}
			for st in ctx["objective"][1 - team][int(u.get("lane", 0))]:
				if _structure_d2(st, x, y) <= reach * reach and (tower.is_empty() or _structure_d2(st, x, y) < _structure_d2(tower, x, y)):
					tower = st
			if not tower.is_empty():
				var hit: int = catalog.hit_damage({"hit": amount * int(ab["structure_multiplier"]), "attack": "heroic"}, str(catalog.defenses["tower_armor"]), int(structure_stats(tower)["armor_padding"]))
				_note_siege(u, hit, int(tower["hp"]) - int(ctx["struct_hits"].get(tower["id"], 0)), 0, {}, i, t)
				ctx["struct_hits"][tower["id"]] = int(ctx["struct_hits"].get(tower["id"], 0)) + hit
				events.append({"type": "attack_tower", "from": u["id"], "structure": tower["id"], "damage": hit})
			else:
				var big: Array = []
				for c in _enemies_near(ctx, x, y, team, reach):
					big.append([-int(units[c[2]]["hp"]), c[1], c[2]])
				if big.is_empty():
					return false
				big.sort()
				struck = [big[0][2]]
				_spell_hit(ctx, u, big[0][2], amount, "heroic")
		"execute":
			# The strongest enemy that is badly hurt; mana comes back if it falls.
			var weak: Array = []
			for c in _enemies_near(ctx, x, y, team, int(ab["reach_units"])):
				var e: Dictionary = units[c[2]]
				var left := int(e["hp"]) - int(ctx["hits"].get(e["id"], 0))
				if left > 0 and left * 100 <= int(e["max_hp"]) * int(ab["below_pct"]):
					weak.append([-int(e["max_hp"]), c[1], c[2]])
			if weak.is_empty():
				return false
			weak.sort()
			struck = [weak[0][2]]
			var prey: Dictionary = units[struck[0]]
			_spell_hit(ctx, u, struck[0], amount, "heroic")
			if int(ctx["hits"].get(prey["id"], 0)) >= int(prey["hp"]):
				u["mana"] = int(u["mana"]) + int(ab["refund"])
		"plague", "snare", "mark":
			var mid := _crowd(ctx, x, y, team, ab)
			if mid == -1:
				return false
			for c in _enemies_near(ctx, ctx["px"][mid], ctx["py"][mid], team, int(ab["radius_units"])).slice(0, int(ab["max_targets"])):
				struck.append(c[2])
			for j in struck:
				if kind == "plague":
					_afflict(units[j], "poison", amount * (100 + _element_pct(u, units[j])) / 100, t, int(ab["poison_ticks"]), u)
				elif kind == "mark":
					_afflict(units[j], "mark", amount, t, int(ab["mark_ticks"]), u)
				else:
					_hinder(u, units[j], "snare", amount, 0, t)
					_spell_hit(ctx, u, j, _ranked(ab["damage"], u), "heroic", "", j != mid)
		"line":
			struck = _best_line(i, ab, ctx)
			if struck.size() < int(ab["min_targets"]):
				return false
			for j in struck:
				_spell_hit(ctx, u, j, amount, str(ab.get("attack", "heroic")), "", j != struck[0])
		"chain", "fork":
			var foes := _enemies_near(ctx, x, y, team, int(ab["reach_units"]))
			if foes.size() < int(ab["min_targets"]):
				return false
			struck = [foes[0][2]]
			cast["path"] = [foes[0][1]]
			if kind == "chain":
				cast["path"] = _chain(ctx, u, struck[0], ab, amount)
			else:
				cast["branches"] = _fork(ctx, u, struck[0], ab, amount)
		"tempest":
			var under := _crowd(ctx, x, y, team, ab)
			if under == -1:
				return false
			struck = [under]
			u["tempest"] = [ctx["px"][under], ctx["py"][under], t + 1, t + 1 + int(ab["tempest_ticks"]), amount]
		"taunt", "fear", "siphon", "weaken", "volley":
			for c in _enemies_near(ctx, x, y, team, int(ab["reach_units"])):
				var e3: Dictionary = units[c[2]]
				if kind == "fear" and (e3.has("giant") or t < int(e3.get("stun_immune", 0)) or _has_fx(e3, "fear", t + 1) or _has_fx(e3, "stun", t + 1)):
					continue
				struck.append(c[2])
				if struck.size() >= int(ab.get("max_targets", 1 << 30)):
					break
			if struck.size() < int(ab["min_targets"]):
				return false
			var drunk := 0
			for j in struck:
				match kind:
					"taunt":
						# The amount of a taunt is who to go for.
						if not units[j].has("fx"):
							units[j]["fx"] = {}
						units[j]["fx"]["taunt"] = [int(u["id"]), t + 1, t + 1 + int(ab["taunt_ticks"])]
					"fear":
						_hinder(u, units[j], "fear", amount, int(ab["immune_ticks"]), t)
					"weaken":
						_afflict(units[j], "weak", amount, t, int(ab["weak_ticks"]), u)
					_:
						drunk += _spell_hit(ctx, u, j, amount, str(ab.get("attack", "heroic")), "", j != struck[0])
			if kind == "taunt":
				_afflict(u, "guard", amount, t, int(ab["taunt_ticks"]), u)
			elif kind == "siphon" and drunk > 0:
				var back := maxi(drunk * int(ab["heal_pct"]) / 100, 1)
				ctx["heals"][u["id"]] = int(ctx["heals"].get(u["id"], 0)) + back
				ctx["healers"].get_or_add(u["id"], []).append([i, back])
	if not struck.is_empty():
		cast["to"] = units[struck[0]]["id"]
		cast["allies"] = struck.map(func(j): return units[j]["id"])   # everyone it reached
	events.append(cast)
	return true


## The enemies one bolt from troop i goes through, nearest first: straight at
## whichever of the nearest few has the most others in line with it.
func _best_line(i: int, ab: Dictionary, ctx: Dictionary) -> Array:
	var px: PackedInt64Array = ctx["px"]
	var py: PackedInt64Array = ctx["py"]
	var foes := _enemies_near(ctx, px[i], py[i], int(ctx["units"][i]["team"]), int(ab["reach_units"]))
	var best: Array = []
	var half := int(ab["width_units"]) / 2
	for k in range(0, foes.size(), maxi(foes.size() / 8, 1)):
		var ax := px[foes[k][2]] - px[i]
		var ay := py[foes[k][2]] - py[i]
		var l := isqrt(ax * ax + ay * ay)
		if l == 0:
			continue
		var on: Array = []
		for c in foes:
			var bx := px[c[2]] - px[i]
			var by := py[c[2]] - py[i]
			if ax * bx + ay * by > 0 and absi(ax * by - ay * bx) <= half * l:
				on.append(c[2])
				if on.size() == int(ab["max_targets"]):
					break
		if on.size() > best.size():
			best = on
	return best


## Troops called during combat step onto the field when it is over, so that
## nobody's place in the list moves meanwhile.
var _calls: Array = []


func _call_later(seat_id: int, unit_id: String, at: Dictionary, life: int) -> bool:
	if live_units_of_seat(seat_id) + _calls.size() >= troop_cap(seat_id):
		return false
	_calls.append([seat_id, unit_id, at, life])
	return true


func _answer_calls(t: int) -> void:
	for c in _calls:
		_call_troop(c[0], c[1], c[2], c[3], 100, t)
	_calls.clear()


# --- troop abilities (abilities.json) -----------------------------------------

## Per unit index, the strongest friendly troop aura of each stat:
## the stats of AURA_INDEX (padding, HP a second, or percent; ON_ENEMIES fall on
## enemies). Each carrier marks the
## allies in the body cells around it, so the cost follows the carriers.
func _troop_auras(units: Array, px: PackedInt64Array, py: PackedInt64Array, by_team: Array, bw: int) -> Array:
	var n := units.size()
	var out := []
	_aura_from = []
	# Per stat and team, the weakest aura found in each cell so far: a carrier
	# no stronger than that has nothing to add there.
	var full: Array = []
	# The same for a carrier's whole surroundings, by its own cell.
	var settled: Array = []
	for stat in AURA_INDEX:
		for list in [out, _aura_from]:
			var arr := PackedInt32Array()
			arr.resize(n)
			list.append(arr)
		full.append([{}, {}])
		settled.append([{}, {}])
	var kinds := {}   # rules -> its auras as [stat, radius, amount]
	for i in n:
		var u: Dictionary = units[i]
		var kind = u["unit"] if _own_rules.is_empty() else [u["seat"], u["unit"]]
		if not kinds.has(kind):
			var found: Array = []
			var ru := rules_of(u)
			for aid in ru.get("abilities", []):
				var ab: Dictionary = catalog.abilities[aid]
				if str(ab["kind"]) == "aura":
					found.append([AURA_INDEX[str(ab["stat"])], int(ab["radius_units"]), int(catalog.spell_amount(aid, ru))])
					# Holy Light mends a little besides, by the same spell power.
					if ab.has("mend"):
						found.append([AURA_INDEX["mend"], int(ab["radius_units"]), maxi(int(ab["mend"]) * int(catalog.spell_amount(aid, ru)) / int(ab["amount"]), 1)])
			kinds[kind] = found
		for ab in kinds[kind]:
			var stat: int = ab[0]
			var r: int = ab[1]
			var amount: int = ab[2]
			var team := int(u["team"])
			if ON_ENEMIES.has(stat):
				team = 1 - team
			var here := _bucket(px[i], bw) * 65536 + _bucket(py[i], bw)
			var calm: Dictionary = settled[stat][team]
			if int(calm.get(here, 0)) >= amount:
				continue
			var least_near := amount
			var r2 := r * r
			var arr: PackedInt32Array = out[stat]
			var from: PackedInt32Array = _aura_from[stat]
			var mine: Dictionary = by_team[team]
			var done: Dictionary = full[stat][team]
			var rings := (r + bw - 1) / bw
			for bx in range(_bucket(px[i], bw) - rings, _bucket(px[i], bw) + rings + 1):
				for by in range(_bucket(py[i], bw) - rings, _bucket(py[i], bw) + rings + 1):
					var key := bx * 65536 + by
					if not mine.has(key) or int(done.get(key, 0)) >= amount:
						continue
					var least := amount
					for j in mine[key]:
						if arr[j] >= amount:
							continue
						var dx := px[j] - px[i]
						var dy := py[j] - py[i]
						if dx * dx + dy * dy <= r2:
							arr[j] = amount
							from[j] = i
						else:
							least = mini(least, arr[j])
					done[key] = least
					least_near = mini(least_near, least)
			calm[here] = least_near
	return out


const AURA_INDEX := {"armor": 0, "haste": 1, "lifesteal": 2, "mend": 3, "thorns": 4, "swift": 5, "might": 6, "dodge": 7, "wreck": 8, "dread": 9,
	"luck": 10, "mirror": 11, "drowsy": 12, "frenzy": 13, "cull": 14, "phase": 15, "aim": 16, "breach": 17, "cover": 18, "flak": 19, "parry": 20, "smite_undead": 21}
## The auras that fall on enemies: dread and drowsy.
const ON_ENEMIES := {9: true, 12: true}
## The aura "flak" is for flyers; against everyone else it is this much smaller.
const FLAK_REST := 5


## What a troop's hit leaves on its target for a while: chill slows its walk
## and attacks, poison hurts it every second past any armor, a mark makes
## every hit on it worse and sunder takes padding off.
func _on_hit(stats: Dictionary, target: Dictionary, t: int, from: Dictionary) -> void:
	for aid in stats.get("abilities", []):
		var ab: Dictionary = catalog.abilities[aid]
		if str(ab["kind"]) == "chill":
			_add_fx(target, "chill", catalog.spell_amount(aid, stats), t + 1, int(ab["duration_ticks"]))
			_chill_by[target["id"]] = [int(from["seat"]), str(from["unit"])]
		elif PLANTED.has(ab["kind"]):
			# These act later, so they carry who planted them.
			if not _has_fx(target, ab["kind"], t + 1) and not (ab["kind"] == "infect" and (target.has("hero") or target.has("ends"))):
				_add_fx(target, ab["kind"], catalog.spell_amount(aid, stats), t + 1, int(ab["duration_ticks"]))
				target["fx"][ab["kind"]].append_array([int(from["seat"]), str(from["unit"]), aid])
		elif HIT_KINDS.has(ab["kind"]):
			var dose: int = catalog.spell_amount(aid, stats)
			if ab["kind"] == "poison":
				dose = dose * (100 + _element_pct(from, target, aid)) / 100
			_afflict(target, HIT_KINDS[ab["kind"]], dose, t, int(ab["duration_ticks"]), from)


## Kind of ability -> the effect its hits leave.
const HIT_KINDS := {"poison": "poison", "mark": "mark", "sunder": "sunder", "blind": "curse", "sap": "weak", "juice": "juice"}
const PLANTED := {"fuse": true, "infect": true}
## What a cure washes off.
const BAD_FX := ["poison", "mark", "sunder", "weak", "curse", "chill", "slow", "snare", "fear", "stun", "juice", "fuse", "infect"]


## Lit fuses go off when their time is up or their bearer falls, and hurt it
## and the nearest of its friends. One blast can set off the next.
func _fuses(t: int) -> void:
	var units: Array = state["units"]
	var queue: Array = []
	for u in units:
		if u.has("fx") and u["fx"].has("fuse") and (int(u["hp"]) <= 0 or t >= int(u["fx"]["fuse"][2]) - 1):
			queue.append(u)
	if queue.is_empty():
		return
	var ctx := _field_ctx()
	var k := 0
	while k < queue.size():
		var u: Dictionary = queue[k]
		k += 1
		if not u.has("fx") or not u["fx"].has("fuse"):
			continue   # already went off
		var f: Array = u["fx"]["fuse"]
		u["fx"].erase("fuse")
		if u["fx"].is_empty():
			u.erase("fx")
		var ab: Dictionary = catalog.abilities[f[5]]
		var near: Array = [[-1, 0, u]]
		for c in _within(ctx, int(u["team"]), int(u["pos"]), int(u["lat"]), int(ab["radius_units"])):
			var e: Dictionary = units[c[1]]
			if int(e["hp"]) > 0 and int(e["id"]) != int(u["id"]):
				near.append([c[0], int(e["id"]), e])
		near.sort_custom(func(a, b): return a[0] < b[0] if a[0] != b[0] else a[1] < b[1])
		for c in near.slice(0, int(ab["max_targets"])):
			if int(c[2]["hp"]) > 0:
				_blast(int(f[3]), str(f[4]), c[2], int(f[0]), str(ab["attack"]), ab)
				if int(c[2]["hp"]) <= 0 and c[2].has("fx") and c[2]["fx"].has("fuse"):
					queue.append(c[2])
		events.append({"type": "burst", "skill": f[5], "team": 1 - int(u["team"]), "pos": u["pos"], "lat": u["lat"]})


## Damage outside the combat step, taken at once.
func _blast(seat_id: int, unit_id: String, foe: Dictionary, hit: int, attack: String, ab: Dictionary) -> void:
	var fs: Dictionary = unit_stats(foe)
	var took := {}
	_hurt(took, seat_id, unit_id, foe, catalog.hit_damage({"hit": hit, "attack": attack}, fs["armor"], int(fs["padding"]), 1, false, catalog.element_pct(ab, unit_id, foe["unit"])))
	foe["hp"] = int(foe["hp"]) - int(took[foe["id"]])


## Where everybody stands now, for _within.
func _field_ctx() -> Dictionary:
	var units: Array = state["units"]
	var px := PackedInt64Array()
	var py := PackedInt64Array()
	for u in units:
		px.append(int(u["pos"]))
		py.append(int(u["lat"]))
	var bw := 2 * int(catalog.units_per_tile)
	return {"px": px, "py": py, "bw": bw, "by_team": _buckets(units, px, py, bw)}


## Troops with a "burst" ability pop when they fall, hurting the nearest
## enemies around them; a "farewell" heals the most hurt friends instead. A pop can set off another in the same tick; they
## go in unit order. Allies' armor auras do not soften a pop.
func _death_bursts() -> void:
	var units: Array = state["units"]
	var queue: Array = []
	for u in units:
		if int(u["hp"]) <= 0 and _burst_of(u) != "":
			queue.append(u)
	if queue.is_empty():
		return
	var ctx := _field_ctx()
	var k := 0
	while k < queue.size():
		var u: Dictionary = queue[k]
		k += 1
		var aid := _burst_of(u)
		var ab: Dictionary = catalog.abilities[aid]
		if ab["kind"] == "farewell":
			_farewell(u, aid, ctx)
			continue
		if ab["kind"] == "grudge":
			_grudge(u, aid, ctx)
			continue
		var near: Array = []
		for c in _within(ctx, 1 - int(u["team"]), int(u["pos"]), int(u["lat"]), int(ab["radius_units"])):
			var e: Dictionary = units[c[1]]
			if int(e["hp"]) > 0:
				near.append([c[0], int(e["id"]), e])
		near.sort_custom(func(a, b): return a[0] < b[0] if a[0] != b[0] else a[1] < b[1])
		for c in near.slice(0, int(ab["max_targets"])):
			var foe: Dictionary = c[2]
			_blast(int(u["seat"]), str(u["unit"]), foe, catalog.spell_amount(aid, rules_of(u)), str(ab["attack"]), ab)
			if int(foe["hp"]) <= 0 and _burst_of(foe) != "":
				queue.append(foe)
		events.append({"type": "burst", "skill": aid, "team": u["team"], "pos": u["pos"], "lat": u["lat"]})


func _farewell(u: Dictionary, aid: String, ctx: Dictionary) -> void:
	var units: Array = state["units"]
	var ab: Dictionary = catalog.abilities[aid]
	var hurt: Array = []
	for c in _within(ctx, int(u["team"]), int(u["pos"]), int(u["lat"]), int(ab["radius_units"])):
		var e: Dictionary = units[c[1]]
		if int(e["hp"]) > 0 and int(e["hp"]) < int(e["max_hp"]):
			hurt.append([int(e["hp"]) - int(e["max_hp"]), int(e["id"]), c[1]])
	hurt.sort()
	for c in hurt.slice(0, int(ab["max_targets"])):
		var healed := mini(catalog.spell_amount(aid, rules_of(u)), -int(c[0]))
		units[c[2]]["hp"] = int(units[c[2]]["hp"]) + healed
		tally.add(int(u["seat"]), str(u["unit"]), "support", healed)
	events.append({"type": "burst", "skill": aid, "team": u["team"], "pos": u["pos"], "lat": u["lat"]})


## The nearest friends of a fallen troop fight faster for a while.
func _grudge(u: Dictionary, aid: String, ctx: Dictionary) -> void:
	var units: Array = state["units"]
	var ab: Dictionary = catalog.abilities[aid]
	var near: Array = []
	for c in _within(ctx, int(u["team"]), int(u["pos"]), int(u["lat"]), int(ab["radius_units"])):
		if int(units[c[1]]["hp"]) > 0:
			near.append([c[0], int(units[c[1]]["id"]), c[1]])
	near.sort()
	for c in near.slice(0, int(ab["max_allies"])):
		_add_fx(units[c[2]], "haste", catalog.spell_amount(aid, rules_of(u)), _now_tick + 1, int(ab["duration_ticks"]))
		_haste_by[c[1]] = [int(u["seat"]), str(u["unit"])]
	events.append({"type": "burst", "skill": aid, "team": u["team"], "pos": u["pos"], "lat": u["lat"]})


## The ability a troop sets off as it falls (FALL_KINDS), or "".
func _burst_of(u: Dictionary) -> String:
	if u.has("ends"):
		return ""   # called troops leave quietly
	for aid in rules_of(u).get("abilities", []):
		if FALL_KINDS.has(catalog.abilities[aid]["kind"]):
			return aid
	return ""


# --- abilities that wait for somebody to fall ---------------------------------

const FALL_KINDS := ["burst", "farewell", "grudge"]
const WATCHERS := ["guardian", "raise", "bounty", "feast"]
var _watch_kinds: Dictionary = {}   # rules key -> its watching ability id, or ""


## Living troops with an ability of these kinds: [troop, ability id].
func _watchers(kinds: Array) -> Array:
	var out: Array = []
	for u in state["units"]:
		var key = u["unit"] if _own_rules.is_empty() else [u["seat"], u["unit"]]
		if not _watch_kinds.has(key):
			var found := ""
			for aid in rules_of(u).get("abilities", []):
				if WATCHERS.has(catalog.abilities[aid]["kind"]):
					found = aid
			_watch_kinds[key] = found
		var aid2: String = _watch_kinds[key]
		if aid2 != "" and int(u["hp"]) > 0 and kinds.has(catalog.abilities[aid2]["kind"]):
			out.append([u, aid2])
	return out


## The nearest watcher in range of a spot, ready and of this team (-1: any),
## as [troop, ability id], or []. Ties go to the lowest id.
func _watcher_at(watchers: Array, team: int, u: Dictionary, t: int) -> Array:
	var best: Array = []
	var best_d2 := 1 << 62
	for w in watchers:
		var c: Dictionary = w[0]
		if (team >= 0 and int(c["team"]) != team) or t < int(c.get("save_ready", 0)) or int(c["id"]) == int(u["id"]):
			continue
		var dx := int(c["pos"]) - int(u["pos"])
		var dy := int(c["lat"]) - int(u["lat"])
		var d2 := dx * dx + dy * dy
		var r := int(catalog.abilities[w[1]]["radius_units"])
		if d2 <= r * r and d2 < best_d2:
			best = w
			best_d2 = d2
	return best


## Guardians keep a falling friend on its feet, one each cooldown. Not
## heroes, and not troops that were only called for a while.
func _guardians(t: int) -> void:
	var falling: Array = state["units"].filter(func(u): return int(u["hp"]) <= 0 and not u.has("hero") and not u.has("ends"))
	if falling.is_empty():
		return
	var watchers := _watchers(["guardian"])
	if watchers.is_empty():
		return
	for u in falling:
		var w := _watcher_at(watchers, int(u["team"]), u, t)
		if w.is_empty():
			continue
		var ab: Dictionary = catalog.abilities[w[1]]
		u["hp"] = maxi(int(u["max_hp"]) * catalog.spell_amount(w[1], rules_of(w[0])) / 100, 1)
		if u.has("fx"):
			u["fx"].erase("poison")
		w[0]["save_ready"] = t + int(ab["cooldown_ticks"])
		tally.add(int(w[0]["seat"]), str(w[0]["unit"]), "support", int(u["hp"]))
		events.append({"type": "cast", "from": w[0]["id"], "skill": w[1], "allies": [u["id"]]})


## After the fallen are gone: some raise a helper where one fell, others
## collect a few coins for each enemy.
func _after_deaths(dead: Array, t: int) -> void:
	for d in dead:
		if d.has("fx") and d["fx"].has("infect") and not d.has("ends"):
			# It gets up again on the other side.
			var f: Array = d["fx"]["infect"]
			var ill: Dictionary = catalog.abilities[f[5]]
			if _call_troop(int(f[3]), catalog.called_unit(str(f[4]), str(ill["role"]), int(ill["step"])), d, int(f[0]), int(ill["hp_pct"]), t):
				events.append({"type": "burst", "skill": f[5], "team": 1 - int(d["team"]), "pos": d["pos"], "lat": d["lat"]})
	var watchers := _watchers(["raise", "bounty", "feast"])
	if watchers.is_empty():
		return
	var cooks := watchers.filter(func(w): return catalog.abilities[w[1]]["kind"] == "feast")
	var raisers := watchers.filter(func(w): return catalog.abilities[w[1]]["kind"] == "raise")
	var hunters := watchers.filter(func(w): return catalog.abilities[w[1]]["kind"] == "bounty")
	for d in dead:
		if d.has("ends"):
			continue
		var h := _watcher_at(hunters, 1 - int(d["team"]), d, t)
		if not h.is_empty():
			var coins: int = paced(catalog.spell_amount(h[1], rules_of(h[0])))
			var s := seat(int(h[0]["seat"]))
			s["coins"] += coins
			tally.add(int(s["seat"]), str(h[0]["unit"]), "support", coins * 5)
			events.append({"type": "bounty", "seat": s["seat"], "from": h[0]["id"], "coins": coins, "pos": d["pos"], "lat": d["lat"]})
		var cook := _watcher_at(cooks, 1 - int(d["team"]), d, t)
		if not cook.is_empty():
			_feast(cook[0], cook[1], t)
		var w := _watcher_at(raisers, -1, d, t)
		if w.is_empty():
			continue
		var c: Dictionary = w[0]
		var ab: Dictionary = catalog.abilities[w[1]]
		var uid: String = catalog.called_unit(c["unit"], str(ab["role"]), int(ab["step"]))
		if _call_troop(int(c["seat"]), uid, d, catalog.spell_amount(w[1], rules_of(c)), int(ab["hp_pct"]), t):
			c["save_ready"] = t + int(ab["cooldown_ticks"])
			events.append({"type": "cast", "from": c["id"], "skill": w[1]})


## An enemy fell: the most hurt friends around the cook get a bite.
func _feast(cook: Dictionary, aid: String, _t: int) -> void:
	var ab: Dictionary = catalog.abilities[aid]
	var r := int(ab["radius_units"])
	var hurt: Array = []
	for u in state["units"]:
		if int(u["team"]) != int(cook["team"]) or int(u["hp"]) >= int(u["max_hp"]) or int(u["hp"]) <= 0:
			continue
		var dx := int(u["pos"]) - int(cook["pos"])
		var dy := int(u["lat"]) - int(cook["lat"])
		if dx * dx + dy * dy <= r * r:
			hurt.append([int(u["hp"]) - int(u["max_hp"]), int(u["id"]), u])
	hurt.sort_custom(func(a, b): return a[0] < b[0] if a[0] != b[0] else a[1] < b[1])
	var fed: Array = []
	for h in hurt.slice(0, int(ab["max_allies"])):
		var healed := mini(catalog.spell_amount(aid, rules_of(cook)), -int(h[0]))
		h[2]["hp"] = int(h[2]["hp"]) + healed
		tally.add(int(cook["seat"]), str(cook["unit"]), "support", healed)
		fed.append(h[1])
	if not fed.is_empty():
		events.append({"type": "cast", "from": cook["id"], "skill": aid, "allies": fed})


## A troop that fights for a while and then vanishes (`ends`), at the spot of
## `at` (any troop). It pays no XP or bounty. False when the seat is full.
func _call_troop(seat_id: int, unit_id: String, at: Dictionary, life: int, hp_pct: int, t: int) -> bool:
	if live_units_of_seat(seat_id) >= troop_cap(seat_id):
		return false
	var spot := _spot_near(int(at["pos"]), int(at["lat"]))
	var u := _spawn_unit(seat_id, unit_id, -1, int(catalog.units[unit_id]["tier"]), t)
	u["pos"] = spot[0]
	u["lat"] = spot[1]
	u["max_hp"] = maxi(int(u["max_hp"]) * hp_pct / 100, 1)
	u["hp"] = u["max_hp"]
	u["ends"] = t + life
	u.erase("joining")
	if at.has("lane"):
		u["lane"] = at["lane"]
	var lane := int(u.get("lane", 0))
	if absi(int(u["lat"]) - lane_center(lane, int(u["pos"]))) > lane_half(lane, int(u["pos"])) - int(catalog.economy["unit_body_radius_units"]):
		u["joining"] = true
	return true


## The free body-sized spot nearest to a point, over a few rings around it.
func _spot_near(pos: int, lat: int) -> Array:
	var gap := 2 * int(catalog.economy["unit_body_radius_units"]) + 10
	var near := _bodies_along(pos - 5 * gap, pos + 5 * gap)
	for ring in 5:
		for a in range(-ring, ring + 1):
			for b in range(-ring, ring + 1):
				if maxi(absi(a), absi(b)) == ring and _point_free(pos + a * gap, lat + b * gap, near):
					return [pos + a * gap, lat + b * gap]
	return [pos, lat]


## Called troops whose time is up.
func _end_called(t: int) -> void:
	for u in state["units"]:
		if u.has("ends") and t >= int(u["ends"]):
			u["hp"] = 0
			_last_hit.erase(u["id"])


func _aura_pad(ctx: Dictionary, j: int) -> int:
	var arr: PackedInt32Array = ctx.get("armor", PackedInt32Array())
	return arr[j] if j < arr.size() else 0


## Nearest unit of `team` within `reach` of (x, y) that is not in `skip`,
## through the body cells; ties by lowest index. -1 if none.
func _nearest_of(ctx: Dictionary, team: int, x: int, y: int, reach: int, skip: Dictionary) -> int:
	var px: PackedInt64Array = ctx["px"]
	var py: PackedInt64Array = ctx["py"]
	var bw: int = ctx["bw"]
	var bt: Dictionary = ctx["by_team"][team]
	var best := -1
	var best_d2 := reach * reach + 1
	for bx in range(_bucket(x - reach, bw), _bucket(x + reach, bw) + 1):
		for by in range(_bucket(y - reach, bw), _bucket(y + reach, bw) + 1):
			var key := bx * 65536 + by
			if not bt.has(key):
				continue
			for j in bt[key]:
				if skip.has(j):
					continue
				var dx := px[j] - x
				var dy := py[j] - y
				var d2 := dx * dx + dy * dy
				if d2 < best_d2 or (d2 == best_d2 and j < best):
					best_d2 = d2
					best = j
	return best


## Cast a troop's active ability when it has a use (abilities.json). Returns
## true when it cast; the caller then starts the attack gap.
func _try_skill(i: int, u: Dictionary, stats: Dictionary, ctx: Dictionary) -> bool:
	var t: int = ctx["t"]
	var units: Array = ctx["units"]
	var px: PackedInt64Array = ctx["px"]
	var py: PackedInt64Array = ctx["py"]
	var lv: PackedInt32Array = ctx["lv"]
	var team := int(u["team"])
	for aid in stats.get("abilities", []):
		var ab: Dictionary = catalog.abilities[aid]
		match str(ab["kind"]):
			"chain":
				var first := _nearest_of(ctx, 1 - team, px[i], py[i], int(ab["reach_units"]), {})
				if first == -1:
					continue
				u["skill_ready"] = t + int(ab["cooldown_ticks"])
				var path: Array = [int(units[first]["id"])]
				events.append({"type": "cast", "from": u["id"], "skill": aid, "to": units[first]["id"], "path": path})
				if _uphill_miss(lv[i], lv[first], int(u["id"]), int(units[first]["id"]), t):
					events.append({"type": "miss", "from": u["id"], "to": units[first]["id"]})
					return true
				path.assign(_chain(ctx, u, first, ab, catalog.spell_amount(aid, stats), aid))
				return true
			"fork":
				var stem := _nearest_of(ctx, 1 - team, px[i], py[i], int(ab["reach_units"]), {})
				if stem == -1:
					continue
				u["skill_ready"] = t + int(ab["cooldown_ticks"])
				var fork := {"type": "cast", "from": u["id"], "skill": aid, "to": units[stem]["id"], "path": [int(units[stem]["id"])]}
				events.append(fork)
				if _uphill_miss(lv[i], lv[stem], int(u["id"]), int(units[stem]["id"]), t):
					events.append({"type": "miss", "from": u["id"], "to": units[stem]["id"]})
					return true
				fork["branches"] = _fork(ctx, u, stem, ab, catalog.spell_amount(aid, stats), aid)
				return true
			"breath":
				var burnt := _best_line(i, ab, ctx)
				if burnt.is_empty():
					continue
				u["skill_ready"] = t + int(ab["cooldown_ticks"])
				for j in burnt:
					_spell_hit(ctx, u, j, catalog.spell_amount(aid, stats), ab["attack"], aid, j != burnt[0])
				events.append({"type": "cast", "from": u["id"], "skill": aid, "allies": burnt.map(func(j): return int(units[j]["id"]))})
				return true
			"berserk":
				if _nearest_of(ctx, 1 - team, px[i], py[i], int(ab["trigger_units"]), {}) == -1:
					continue
				u["skill_ready"] = t + int(ab["cooldown_ticks"])
				var taken := {}
				var ids: Array = []
				for k in int(ab["max_allies"]):
					var a := _nearest_of(ctx, team, px[i], py[i], int(ab["radius_units"]), taken)
					if a == -1:
						break
					taken[a] = true
					_add_fx(units[a], "haste", catalog.spell_amount(aid, stats), t + 1, int(ab["duration_ticks"]))
					_haste_by[units[a]["id"]] = [int(u["seat"]), str(u["unit"])]
					ids.append(int(units[a]["id"]))
				events.append({"type": "cast", "from": u["id"], "skill": aid, "allies": ids})
				return true
			"ward":
				if _nearest_of(ctx, 1 - team, px[i], py[i], int(ab["trigger_units"]), {}) == -1:
					continue
				var held := {}
				for c in _friends_near(ctx, px[i], py[i], team, int(ab["radius_units"])):
					if held.size() < int(ab["max_allies"]) and not _has_fx(units[c[2]], "ward", t + 1):
						held[int(units[c[2]]["id"])] = true
						_afflict(units[c[2]], "ward", catalog.spell_amount(aid, stats), t, int(ab["duration_ticks"]), u)
				if held.is_empty():
					continue
				u["skill_ready"] = t + int(ab["cooldown_ticks"])
				events.append({"type": "cast", "from": u["id"], "skill": aid, "allies": held.keys()})
				return true
			"brace", "charge":
				if _nearest_of(ctx, 1 - team, px[i], py[i], int(ab["trigger_units"]), {}) == -1:
					continue
				var effect: String = "guard" if ab["kind"] == "brace" else "charge"
				var got: Array = []
				for c in _friends_near(ctx, px[i], py[i], team, int(ab["radius_units"])):
					if got.size() < int(ab["max_allies"]) and not _has_fx(units[c[2]], effect, t + 1):
						_afflict(units[c[2]], effect, catalog.spell_amount(aid, stats), t, int(ab["duration_ticks"]), u)
						got.append(c[1])
				if got.is_empty():
					continue
				u["skill_ready"] = t + int(ab["cooldown_ticks"])
				events.append({"type": "cast", "from": u["id"], "skill": aid, "allies": got})
				return true
			"cure":
				var dose: int = catalog.spell_amount(aid, stats)
				var sick: Array = []
				for c in _within(ctx, team, px[i], py[i], int(ab["radius_units"])):
					var f: Dictionary = units[c[1]]
					var ill: bool = f.has("fx") and BAD_FX.any(func(k): return f["fx"].has(k))
					var missing := int(f["max_hp"]) - int(f["hp"])
					if int(f["hp"]) > 0 and (ill or missing >= dose):
						sick.append([-missing - (dose if ill else 0), int(f["id"]), c[1]])
				if sick.is_empty():
					continue
				sick.sort()
				u["skill_ready"] = t + int(ab["cooldown_ticks"])
				var treated: Array = []
				for c in sick.slice(0, int(ab["max_allies"])):
					var f: Dictionary = units[c[2]]
					for k in BAD_FX:
						if f.has("fx"):
							f["fx"].erase(k)
							if f["fx"].is_empty():
								f.erase("fx")
					ctx["heals"][c[1]] = int(ctx["heals"].get(c[1], 0)) + dose
					ctx["healers"].get_or_add(c[1], []).append([i, dose])
					treated.append(c[1])
				events.append({"type": "cast", "from": u["id"], "skill": aid, "allies": treated})
				return true
			"transfuse", "stomp":
				var prey := _enemies_near(ctx, px[i], py[i], team, int(ab["reach_units"]))
				if prey.is_empty():
					continue
				u["skill_ready"] = t + int(ab["cooldown_ticks"])
				var bitten: Array = []
				var blood := 0
				for c in prey.slice(0, int(ab["max_targets"])):
					blood += _spell_hit(ctx, u, c[2], catalog.spell_amount(aid, stats), ab["attack"], aid)
					bitten.append(c[1])
					if ab["kind"] == "stomp":
						_add_fx(units[c[2]], "chill", int(ab["slow_pct"]), t + 1, int(ab["duration_ticks"]))
						_chill_by[c[1]] = [int(u["seat"]), str(u["unit"])]
				if ab["kind"] == "transfuse":
					var thirsty := _most_hurt(ctx, px[i], py[i], team, int(ab["radius_units"]), 1).slice(0, int(ab["max_allies"]))
					for c in thirsty:
						ctx["heals"][c[1]] = int(ctx["heals"].get(c[1], 0)) + blood / thirsty.size()
						ctx["healers"].get_or_add(c[1], []).append([i, blood / thirsty.size()])
				events.append({"type": "cast", "from": u["id"], "skill": aid, "allies": bitten})
				return true
			"hex":
				# The nearest enemies who still aim straight.
				var jinxed: Array = []
				for c in _enemies_near(ctx, px[i], py[i], team, int(ab["reach_units"])):
					if jinxed.size() < int(ab["max_targets"]) and not _has_fx(units[c[2]], "curse", t + 1):
						_afflict(units[c[2]], "curse", catalog.spell_amount(aid, stats), t, int(ab["duration_ticks"]), u)
						jinxed.append(c[1])
				if jinxed.is_empty():
					continue
				u["skill_ready"] = t + int(ab["cooldown_ticks"])
				events.append({"type": "cast", "from": u["id"], "skill": aid, "allies": jinxed})
				return true
			"snipe", "shrink":
				# The healthiest enemies in reach, not the nearest.
				var big: Array = []
				for c in _enemies_near(ctx, px[i], py[i], team, int(ab["reach_units"])):
					if ab["kind"] == "snipe" or not _has_fx(units[c[2]], "weak", t + 1):
						big.append([-int(units[c[2]]["hp"]), c[1], c[2]])
				if big.is_empty():
					continue
				big.sort()
				u["skill_ready"] = t + int(ab["cooldown_ticks"])
				var picked: Array = []
				for c in big.slice(0, int(ab["max_targets"])):
					if ab["kind"] == "snipe":
						_spell_hit(ctx, u, c[2], catalog.spell_amount(aid, stats), ab["attack"], aid)
					else:
						for effect in ["weak", "mark"]:
							_afflict(units[c[2]], effect, catalog.spell_amount(aid, stats), t, int(ab["duration_ticks"]), u)
					picked.append(c[1])
				events.append({"type": "cast", "from": u["id"], "skill": aid, "allies": picked})
				return true
			"call":
				if _nearest_of(ctx, 1 - team, px[i], py[i], int(ab["trigger_units"]), {}) == -1:
					continue
				if not _call_later(int(u["seat"]), catalog.called_unit(u["unit"], str(ab["role"]), int(ab["step"])), u, catalog.spell_amount(aid, stats)):
					continue
				u["skill_ready"] = t + int(ab["cooldown_ticks"])
				events.append({"type": "cast", "from": u["id"], "skill": aid})
				return true
			"rescue":
				var heal: int = catalog.spell_amount(aid, stats)
				var hurt := _most_hurt(ctx, px[i], py[i], team, int(ab["radius_units"]), heal)
				if hurt.is_empty():
					continue
				u["skill_ready"] = t + int(ab["cooldown_ticks"])
				var saved: Array = []
				for c in hurt.slice(0, int(ab["max_allies"])):
					ctx["heals"][c[1]] = int(ctx["heals"].get(c[1], 0)) + heal
					ctx["healers"].get_or_add(c[1], []).append([i, heal])
					saved.append(c[1])
				events.append({"type": "cast", "from": u["id"], "skill": aid, "allies": saved})
				return true
			"snare", "fear", "daze", "volley":
				var foes: Array = []
				for c in _enemies_near(ctx, px[i], py[i], team, int(ab["reach_units"])):
					var e: Dictionary = units[c[2]]
					if ab["kind"] == "snare" and (e.has("giant") or _has_fx(e, "snare", t + 1)):
						continue
					if ab.has("immune_ticks") and (e.has("giant") or t < int(e.get("stun_immune", 0)) or _has_fx(e, "stun", t + 1) or _has_fx(e, "fear", t + 1)):
						continue
					foes.append(c[2])
					if foes.size() == int(ab["max_targets"]):
						break
				if foes.is_empty():
					continue
				u["skill_ready"] = t + int(ab["cooldown_ticks"])
				var struck: Array = []
				for j in foes:
					struck.append(int(units[j]["id"]))
					if ab["kind"] == "volley":
						_spell_hit(ctx, u, j, catalog.spell_amount(aid, stats), ab["attack"], aid)
					else:
						_hinder(u, units[j], {"snare": "snare", "fear": "fear", "daze": "stun"}[ab["kind"]], catalog.spell_amount(aid, stats), int(ab.get("immune_ticks", 0)), t)
				events.append({"type": "cast", "from": u["id"], "skill": aid, "allies": struck})
				return true
	return false


## Friends within `reach`, the caster included, as [d2, id, index], nearest first.
func _friends_near(ctx: Dictionary, x: int, y: int, team: int, reach: int) -> Array:
	return _enemies_near(ctx, x, y, 1 - team, reach)


## Friends within `reach` who miss at least `amount` health, the worst first,
## as [-missing, id, index].
func _most_hurt(ctx: Dictionary, x: int, y: int, team: int, reach: int, amount: int) -> Array:
	var units: Array = ctx["units"]
	var out: Array = []
	for c in _within(ctx, team, x, y, reach):
		var u: Dictionary = units[c[1]]
		var missing := int(u["max_hp"]) - int(u["hp"])
		if missing >= amount and int(u["hp"]) > 0:
			out.append([-missing, int(u["id"]), c[1]])
	out.sort()
	return out


## Root, frighten or stun a troop, credited as the damage it would have done
## (half for a rooted one, which may still reach somebody).
func _hinder(from: Dictionary, target: Dictionary, kind: String, ticks: int, immune: int, t: int) -> void:
	if target.has("giant"):
		return   # nothing holds a giant
	_add_fx(target, kind, 100, t + 1, ticks)
	if immune > 0:
		target["stun_immune"] = t + 1 + ticks + immune
	var idle: Dictionary = unit_stats(target)
	tally.add(int(from["seat"]), str(from["unit"]), "support", int(idle["hit"]) * ticks / maxi(int(idle["gap_ticks"]), 1) / (2 if kind == "snare" else 1))


## What the element of a troop's ability `skill`, or of a hero's own one, adds
## against this target.
func _element_pct(from: Dictionary, target: Dictionary, skill := "") -> int:
	return catalog.element_pct(catalog.abilities[skill] if skill != "" else _ability(from) if from.has("hero") else {}, from["unit"], target["unit"])


## Lightning that jumps from troop j to the nearest enemy it has not hit yet,
## weaker each time. Returns the ids it went through.
func _chain(ctx: Dictionary, u: Dictionary, j: int, ab: Dictionary, hit: int, aid := "") -> Array:
	var units: Array = ctx["units"]
	var done := {j: true}
	var path: Array = [int(units[j]["id"])]
	for k in int(ab["jumps"]) + 1:
		_spell_hit(ctx, u, j, hit, ab["attack"], aid, k > 0)
		if k == int(ab["jumps"]):
			break
		j = _nearest_of(ctx, 1 - int(u["team"]), ctx["px"][j], ctx["py"][j], int(ab["jump_units"]), done)
		if j == -1:
			break
		done[j] = true
		path.append(int(units[j]["id"]))
		hit = hit * (100 - int(ab.get("falloff_pct", 0))) / 100
	return path


## Lightning that splits at troop j into one branch for each of the nearest
## enemies around it. Returns the ids of the branches.
func _fork(ctx: Dictionary, u: Dictionary, j: int, ab: Dictionary, hit: int, aid := "") -> Array:
	var branches: Array = []
	_spell_hit(ctx, u, j, hit, ab["attack"], aid)
	for c in _enemies_near(ctx, ctx["px"][j], ctx["py"][j], int(u["team"]), int(ab["radius_units"])):
		if branches.size() == int(ab["max_targets"]) - 1:
			break
		if c[2] != j:
			_spell_hit(ctx, u, c[2], hit * (100 - int(ab.get("falloff_pct", 0))) / 100, ab["attack"], aid, true)
			branches.append(c[1])
	return branches


## A hero's thunderstorm hangs where it was cast and strikes someone under it
## every so often, until it is over or the hero falls.
func _tempest(u: Dictionary, ctx: Dictionary) -> void:
	var t: int = ctx["t"]
	var storm: Array = u["tempest"]     # [x, y, next strike, end, damage]
	if t >= int(storm[3]):
		u.erase("tempest")
		return
	if t < int(storm[2]):
		return
	var ab := _ability(u)
	storm[2] = t + int(ab["every_ticks"])
	var under := _enemies_near(ctx, storm[0], storm[1], int(u["team"]), int(ab["radius_units"]))
	if under.is_empty():
		return
	var j: int = under[_combat_roll() * under.size() / int(catalog.damage["roll_range"])][2]
	var struck: Array = []
	for c in _enemies_near(ctx, ctx["px"][j], ctx["py"][j], int(u["team"]), int(ab["blast_units"])).slice(0, int(ab["max_targets"])):
		_spell_hit(ctx, u, c[2], int(storm[4]), ab["attack"], "", true)
		struck.append(c[1])
	events.append({"type": "bolt", "from": u["id"], "to": struck[0], "allies": struck})


## A spell's damage on the troop with index j, after its armor. Returns what
## it took.
func _spell_hit(ctx: Dictionary, from: Dictionary, j: int, amount: int, attack: String, skill: String = "", splash := false) -> int:
	var e: Dictionary = ctx["units"][j]
	var ts: Dictionary = unit_stats(e)
	var rule := {"hit": amount, "attack": attack}
	var pad := _aura_pad(ctx, j)
	var more := _element_pct(from, e, skill)
	var dmg: int = catalog.hit_damage(rule, ts["armor"], int(ts["padding"]) + pad, 1, false, more)
	if pad > 0:
		_note_blocked(j, catalog.hit_damage(rule, ts["armor"], int(ts["padding"]), 1, false, more) - dmg)
	var e2 := {"type": "attack", "from": from["id"], "to": e["id"], "damage": dmg, "splash": splash}
	if skill != "":
		e2["skill"] = skill
	events.append(e2)
	return _hurt(ctx["hits"], int(from["seat"]), str(from["unit"]), e, dmg)


## Mana drains resolve after every cast has paid, in attacker order,
## against the target's remaining mana, clamped at zero (GDD 18).
func _apply_drains(drains: Array, hits: Dictionary) -> void:
	for d in drains:
		var e: Dictionary = d[0]
		var taken := mini(int(e["mana"]), int(d[1]))
		e["mana"] = int(e["mana"]) - taken
		if taken > 0:
			var dmg := taken * int(d[2])
			_hurt(hits, int(d[4]), str(d[5]), e, dmg)
			events.append({"type": "attack", "from": d[3], "to": e["id"], "damage": dmg, "drain": taken})


## Phase 1 for heroes: expire effects and regenerate mana each whole
## second after launch (GDD 17, 18).
func _phase_hero_timers(t: int) -> void:
	_expire_fx(t)
	var h: Dictionary = catalog.assaults["heroes"]
	for u in state["units"]:
		if u.has("hero"):
			var age := t - int(u["launch_tick"])
			if age > 0 and age % catalog.tps == 0:
				u["mana"] = mini(int(u["mana"]) + int(h["mana_per_second"]), int(h["mana_max"]))


## Experience for every defeated unit, wherever it fell (Mike, Dec 26), split
## evenly among the living heroes of the other team; then levels (GDD 16).
## Each hero's share grows with its owner's Hero Painting; hundredths wait in
## `xp_part`, so that no hero misses out when many share.
func _award_xp(dead: Array, t: int) -> void:
	var award: Dictionary = catalog.assaults["heroes"]["xp_award"]
	var heroes: Array = [[], []]
	for u in state["units"]:
		if u.has("hero") and int(u["hp"]) > 0 and not u.has("giant"):
			heroes[int(u["team"])].append(u)
	if heroes[0].is_empty() and heroes[1].is_empty():
		return
	var rates := {}
	for s in state["seats"]:
		rates[int(s["seat"])] = hero_xp_pct(s)
	for d in dead:
		var xp := int(d.get("worth", award.get("hero" if d.has("hero") else "regular", 0)))
		if d.has("giant"):
			xp = int(waves.rules["boss"]["xp"])
		var sharing: Array = heroes[1 - int(d["team"])]
		for u in sharing:
			var part := int(u.get("xp_part", 0)) + xp * int(rates[int(u["seat"])]) / sharing.size()
			u["xp"] = int(u["xp"]) + part / 100
			if part % 100 != 0:
				u["xp_part"] = part % 100
			else:
				u.erase("xp_part")
	for u in heroes[0] + heroes[1]:
		_level_up(u, t)


func _level_up(u: Dictionary, t: int) -> void:
	var levels: Array = catalog.assaults["heroes"]["level_xp"]
	var lvl := int(u["level"])
	while lvl < levels.size() and int(u["xp"]) >= int(levels[lvl]):
		lvl += 1
	if lvl <= int(u["level"]):
		return
	var old_max := int(u["max_hp"])
	u["level"] = lvl
	var new_max := int(unit_stats(u)["hp"])
	u["max_hp"] = new_max
	u["hp"] = int(u["hp"]) + new_max - old_max
	events.append({"type": "hero_level", "unit": u["id"], "seat": u["seat"], "level": lvl, "tick": t})


# --- phase 4: removals and the result ----------------------------------------

func _phase_cleanup(t: int) -> void:
	_answer_calls(t)
	_end_called(t)
	_guardians(t)
	_fuses(t)
	_death_bursts()
	var survivors: Array = []
	var dead: Array = []
	for u in state["units"]:
		if int(u["hp"]) > 0:
			survivors.append(u)
		else:
			dead.append(u)
			if _last_hit.has(u["id"]):
				tally.add(_last_hit[u["id"]][0], _last_hit[u["id"]][1], "kills", 1)
			for by in [_last_hit, _haste_by, _chill_by] + _fx_by.values():
				by.erase(u["id"])
			events.append({"type": "death", "unit": u["id"], "team": u["team"]})
			if u.has("hero"):
				# The hero and its XP are lost; it may be hired again at once (Mike).
				var owner := seat(int(u["seat"]))
				events.append({"type": "hero_died", "seat": owner["seat"], "unit": u["id"]})
	state["units"] = survivors
	if not dead.is_empty():
		_award_xp(dead.filter(func(d): return not d.has("ends")), t)
		_after_deaths(dead, t)
	for s in state["seats"]:
		for w in s["builders"]:
			if not is_down(w) and int(w["hp"]) <= 0:
				_builder_falls(s, w, t)
	# A destroyed workshop loses its pending troop, timer and upgrade.
	var kept: Array = []
	for p in state["producers"]:
		if int(p.get("hp", 1)) > 0:
			kept.append(p)
		else:
			events.append({"type": "workshop_destroyed", "seat": p["seat"], "producer": p["id"], "tick": t})
	state["producers"] = kept
	var standing: Array = []
	for st in state["structures"]:
		if int(st["hp"]) > 0:
			standing.append(st)
		else:
			_structure_lost(st, t)
	state["structures"] = standing
	var lost := []
	for sh in state["strongholds"]:
		if int(sh["hp"]) <= 0:
			lost.append(int(sh["team"]))
	if lost.size() == 2:
		_finish({"outcome": OUTCOME_DRAW, "reason": "both_strongholds", "tick": t})
	elif lost.size() == 1:
		_finish({"outcome": OUTCOME_WIN, "winner_team": 1 - lost[0], "reason": "stronghold", "tick": t})
	elif _surrendered.size() == 2:
		_finish({"outcome": OUTCOME_DRAW, "reason": "surrender", "tick": t})
	elif _surrendered.size() == 1:
		_finish({"outcome": OUTCOME_WIN, "winner_team": 1 - int(_surrendered[0]), "reason": "surrender", "tick": t})
	elif int(state["time_limit_ticks"]) > 0 and t >= int(state["time_limit_ticks"]):
		_finish(_time_result(t))
	elif waves != null and waves.step(self, t):
		_finish({"outcome": OUTCOME_WIN, "winner_team": Waves.DEFENDERS, "reason": "waves", "tick": t})


## Time is up and both Masterpieces stand (Mike, Dec 24: the length players
## choose should settle the match): the healthier Masterpiece wins, then the
## healthier fixed towers, fallen ones counting as nothing. A draw takes an
## exact tie.
func _time_result(t: int) -> Dictionary:
	var hp := [int(state["strongholds"][0]["hp"]), int(state["strongholds"][1]["hp"])]
	var by := "masterpiece"
	if hp[0] == hp[1]:
		by = "towers"
		hp = [0, 0]
		for st in state["structures"]:
			if st["kind"] != "ridge":
				hp[int(st["team"])] += int(st["hp"]) * 100000 / int(st["max_hp"])
	if hp[0] == hp[1]:
		return {"outcome": OUTCOME_DRAW, "reason": "time", "tick": t}
	return {"outcome": OUTCOME_WIN, "winner_team": 0 if hp[0] > hp[1] else 1, "reason": "time", "by": by, "tick": t}


## A fallen worker drops its job (refunded like a cancel), and comes back
## at its home behind the Masterpiece after the respawn time.
func _builder_falls(s: Dictionary, w: Dictionary, t: int) -> void:
	var job: Dictionary = w["job"]
	var refund := cancel_refund(job, t)
	s["coins"] += refund
	var home := home_point(int(s["seat"]))
	w["job"] = {}
	w["at"] = [home.x, home.y]
	w["hp"] = 0
	w["dead_until"] = t + int(catalog.economy["builder_respawn_ticks"])
	events.append({"type": "builder_down", "seat": s["seat"], "builder": w["id"], "refund": refund, "back_tick": w["dead_until"]})


## A fallen tower stays down: no repair or sale. The ridge never closes
## (Mike): a fallen tower's spot is free again and the team may build anew.
func _structure_lost(st: Dictionary, t: int) -> void:
	events.append({"type": "tower_lost", "team": int(st["team"]), "kind": st["kind"], "structure": st["id"], "tick": t})


func _finish(result: Dictionary) -> void:
	if waves != null:
		result["waves"] = int(state["waves"]["cleared"])
	state["result"] = result
	events.append({"type": "result", "result": result})


func _new_id() -> int:
	var id := int(state["next_id"])
	state["next_id"] = id + 1
	return id
