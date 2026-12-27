## The Gallery of Shame's vote (Mike, Dec 27): after a match everyone names
## the best and the worst of the players' drawings that were in it. The host
## counts; a guest keeps one of these for its own votes, so that both follow
## the same rules. It is no part of the simulation. src/ui/shame_gallery.gd
## shows it.
extends RefCounted

const KINDS := ["best", "worst"]

## What hangs in the gallery: [{"seat", "unit"}], a drawing by the seat that
## drew it and one of the creatures (or the Artist) wearing it.
var pieces: Array = []
## The seats that may vote.
var voters: Array = []
## Kind -> seat -> index of the piece. Nobody hears about these until the end.
var votes := {"best": {}, "worst": {}}
var _done: Array = []


func _init(p_pieces: Array, p_voters: Array) -> void:
	pieces = p_pieces
	voters = p_voters.duplicate()


## Choose what hangs: `art` is seat -> [{"units", ...}] as NetSession keeps
## it. The players take turns, so everyone gets as many places as possible,
## and each hangs what did the most in battle first (`tally`), then their
## Artist, then drawings that never came out.
static func hang(art: Dictionary, tally: RefCounted, most: int, artist: String) -> Array:
	var by_seat := {}
	var seats: Array = art.keys()
	seats.sort()
	for seat in seats:
		var list: Array = []
		var seen: Array = []
		for a in art[seat]:
			if seen.has(a["data"]):
				continue
			seen.append(a["data"])
			var best: String = a["units"][0]
			var worth := 0
			for u in a["units"]:
				# Doubled, so that the Artist fits between something and nothing.
				var w: int = 1 if u == artist else 2 * tally.worth_of(int(seat), u)
				if w > worth:
					best = u
					worth = w
			list.append({"worth": worth, "at": list.size(), "piece": {"seat": int(seat), "unit": best}})
		list.sort_custom(func(a, b): return a["worth"] > b["worth"] if a["worth"] != b["worth"] else a["at"] < b["at"])
		by_seat[seat] = list
	var places := {}
	var left := most
	var turn := 0
	while left > 0 and seats.any(func(s): return by_seat[s].size() > turn):
		for seat in seats:
			if left > 0 and by_seat[seat].size() > turn:
				places[seat] = turn + 1
				left -= 1
		turn += 1
	var out: Array = []
	for seat in seats:
		for e in by_seat[seat].slice(0, places.get(seat, 0)):
			out.append(e["piece"])
	return out


## Nobody calls their own drawing the best, unless there are no others.
func may(seat: int, kind: String, piece: int) -> bool:
	return voters.has(seat) and KINDS.has(kind) and piece >= 0 and piece < pieces.size() \
		and (kind == "worst" or pieces[piece]["seat"] != seat or pieces.all(func(p): return p["seat"] == seat))


## A vote, or a change of mind. One drawing can't be both for one player: the
## later vote counts.
func cast(seat: int, kind: String, piece: int) -> bool:
	if not may(seat, kind, piece):
		return false
	votes[kind][seat] = piece
	for other in KINDS:
		if other != kind and votes[other].get(seat, -1) == piece:
			votes[other].erase(seat)
	return true


func picked(seat: int, kind: String) -> int:
	return votes[kind].get(seat, -1)


## This player is through, whatever they voted.
func finish(seat: int) -> void:
	if voters.has(seat) and not _done.has(seat):
		_done.append(seat)


## Somebody left. Their votes still count, but nobody waits for them.
func leave(seat: int) -> void:
	voters.erase(seat)
	_done.erase(seat)


func is_through(seat: int) -> bool:
	return _done.has(seat) or KINDS.all(func(k): return votes[k].has(seat))


func through() -> int:
	return voters.filter(is_through).size()


## Votes per piece.
func count(kind: String) -> Array:
	var out: Array = pieces.map(func(_p): return 0)
	for seat in votes[kind]:
		out[votes[kind][seat]] += 1
	return out


## The pieces with the most votes; several share a tie, none without votes.
static func winners(counts: Array) -> Array:
	return range(counts.size()).filter(func(i): return counts[i] > 0 and counts[i] == counts.max())
