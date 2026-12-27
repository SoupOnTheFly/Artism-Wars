## What every seat did in a match, for the statistics page, the MVP and the
## Paint bonus (Mike, Dec 23). The simulation fills it while it runs. It is
## not part of the match state: it never changes a rule, the state hash or a
## snapshot. Host and guests each count the same numbers, because a guest's
## replay plays the same match.
##
## Nothing here names a troop or a family. A player's troops earn it for what
## they do: fighting, breaking buildings, helping others or taking hits. The
## gold its galleries made counts too, as its economy score.
extends RefCounted

## "support" is healing, damage blocked for allies, the extra damage of allies
## it sped up or strengthened, and the damage enemies missed by being slowed
## or stunned. "absorbed" is damage the seat's own troops took.
## "gold" is what the seat's galleries paid (Mike, Dec 26). The trickle that
## everyone gets, starting coins and refunds are not earned, so not counted.
const KEYS := ["kills", "troop_damage", "siege_damage", "support", "absorbed", "troops", "gold"]

## Seat -> key -> total.
var seats: Dictionary = {}
## Seat -> team.
var teams: Dictionary = {}
## Seat -> unit id -> key -> total.
var units: Dictionary = {}
## Score per 100 of each key (progression.json "performance").
var weights: Dictionary = {}


func _init(seat_list: Array, p_weights: Dictionary) -> void:
	weights = p_weights
	for s in seat_list:
		var id := int(s["seat"])
		seats[id] = {}
		units[id] = {}
		teams[id] = int(s["team"])
		for k in KEYS:
			seats[id][k] = 0


## Credit a seat, and the kind of troop that did it unless that is "".
## Seat -1 (a tower the team started with that nobody has upgraded) is
## nobody's; an upgraded one counts for the seat that last paid for it.
func add(seat_id: int, unit_id: String, key: String, amount: int) -> void:
	if amount <= 0 or not seats.has(seat_id):
		return
	seats[seat_id][key] += amount
	if unit_id != "":
		var u: Dictionary = units[seat_id].get_or_add(unit_id, {})
		u[key] = int(u.get(key, 0)) + amount


func _worth(counts: Dictionary) -> int:
	var sum := 0
	for k in counts:
		sum += int(counts[k]) * int(weights.get(k, 0))
	return sum / 100


func score(seat_id: int) -> int:
	return _worth(seats[seat_id])


## What one kind of troop earned this seat.
func worth_of(seat_id: int, unit_id: String) -> int:
	return _worth(units.get(seat_id, {}).get(unit_id, {}))


## The part of the score that came from gold.
func economy(seat_id: int) -> int:
	return _worth({"gold": seats[seat_id]["gold"]})


## The kind of troop that earned this seat the most, or "".
func star(seat_id: int) -> String:
	var best := ""
	var best_worth := 0
	for id in units[seat_id]:
		var w := _worth(units[seat_id][id])
		if w > best_worth:
			best = id
			best_worth = w
	return best


## The seat with the best score, or -1 when nobody did anything. A tie goes
## to the winning team, then to the lower seat.
func mvp(winner_team: int = -1) -> int:
	var best := -1
	for id in seats:
		if score(id) <= 0:
			continue
		if best < 0 or score(id) > score(best) \
				or (score(id) == score(best) and teams[id] == winner_team and teams[best] != winner_team):
			best = id
	return best


## How a seat did: "mvp", "good" (at least the match's average) or "".
func grade(seat_id: int, winner_team: int = -1) -> String:
	if not seats.has(seat_id) or score(seat_id) <= 0:
		return ""
	if mvp(winner_team) == seat_id:
		return "mvp"
	var sum := 0
	for id in seats:
		sum += score(id)
	return "good" if score(seat_id) * seats.size() >= sum else ""
