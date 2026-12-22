## Surrender votes (Mike, Dec 22), one at a time per team. A team's connected
## human players vote and more than half must agree; bots and dropped seats
## don't count, so nobody waits for someone who is gone. The match host owns
## this and tells everyone about each change; only a passed vote reaches the
## simulation. Works in ticks, like everything else in the match.
extends RefCounted

## {"after", "vote", "cooldown"} in ticks (economy.json "surrender").
var rules: Dictionary
## Teams whose vote passed on the last step.
var passed: Array = []
var _humans: Dictionary = {}    # human seat -> team
var _votes: Dictionary = {}     # team -> {"by", "yes": [seats], "no": [seats], "ends"}
var _again: Dictionary = {}     # team -> first tick a new vote may start
var _told: Dictionary = {}      # team -> last news sent


func _init(p_rules: Dictionary, seats: Array) -> void:
	rules = p_rules
	for s in seats:
		if str(s.get("kind", "human")) == "human":
			_humans[int(s["seat"])] = int(s["team"])


## A seat says yes (which starts a vote when none is running) or no. Each
## seat answers once. `yes` comes from a player's message, so it is checked.
func cast(seat_id: int, yes, t: int, dropped: Dictionary) -> bool:
	if not (yes is bool) or not _humans.has(seat_id) or dropped.has(seat_id):
		return false
	var team: int = _humans[seat_id]
	if not _votes.has(team):
		if not yes or t < maxi(int(rules["after"]), int(_again.get(team, 0))):
			return false
		_votes[team] = {"by": seat_id, "yes": [], "no": [], "ends": t + int(rules["vote"])}
	var v: Dictionary = _votes[team]
	if v["yes"].has(seat_id) or v["no"].has(seat_id):
		return false
	v["yes" if yes else "no"].append(seat_id)
	return true


## Settle the running votes; returns the news as events.
func step(t: int, dropped: Dictionary) -> Array:
	var news: Array = []
	for team in _votes.keys():
		var v: Dictionary = _votes[team]
		var voters: Array = _humans.keys().filter(func(s): return _humans[s] == team and not dropped.has(s))
		var yes: Array = v["yes"].filter(func(s): return voters.has(s))
		var no: Array = v["no"].filter(func(s): return voters.has(s))
		var needed := voters.size() / 2 + 1
		var over := ""
		if yes.size() >= needed:
			over = "passed"
			passed.append(team)
		elif t >= int(v["ends"]) or voters.size() - no.size() < needed:
			over = "failed"
			_again[team] = t + int(rules["cooldown"])
		var e := {"type": "surrender_vote", "team": team, "by": v["by"], "yes": yes, "no": no,
			"needed": needed, "voters": voters.size(), "ends": v["ends"], "over": over, "again": int(_again.get(team, 0))}
		if e != _told.get(team, {}):
			_told[team] = e
			news.append(e)
		if over != "":
			_votes.erase(team)
	return news
