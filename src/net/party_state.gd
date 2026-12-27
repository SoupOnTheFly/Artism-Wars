## Who is in a party, who leads it and which lobby the leader is in. Pure
## data and rules: the player who opened a party by address keeps the true
## copy (party.gd), a Steam party reads it from Steam (steam_party.gd), and
## everybody else gets a copy, checked by `from_dict`.
extends RefCounted

const WordFilter := preload("res://src/net/word_filter.gd")

## Two teams of four.
const MAX_MEMBERS := 8
## What a member is doing: in the menus, playing alone, in a lobby or in a
## match with others.
const STATUSES := ["menu", "alone", "lobby", "match"]

## [{"id", "name", "status"}], in the order they came. Ids are text: network
## peer ids, or Steam ids.
var members: Array = []
var leader := ""
## The leader's lobby: {} when there is none, else "no" (goes up with every
## move) and how to get there: {"address", "port"} or {"steam"}.
## The true copy may say {"host": member id, "port"}; see `for_member`.
var where: Dictionary = {}
var _moves := 0


func find(id: String) -> Dictionary:
	for m in members:
		if m["id"] == id:
			return m
	return {}


## The first one in is the leader (Mike: whoever sends the first invite).
func add(id: String, name: String) -> bool:
	if members.size() >= MAX_MEMBERS or not find(id).is_empty():
		return false
	members.append({"id": id, "name": WordFilter.clean_name(name), "status": "menu"})
	if members.size() == 1:
		leader = id
	return true


## Somebody left. Without its leader the party follows whoever has been in
## it longest.
func remove(id: String) -> void:
	members = members.filter(func(m): return m["id"] != id)
	if leader == id:
		leader = members[0]["id"] if not members.is_empty() else ""
	if str(where.get("host", "")) == id:
		where = {}


func set_member(id: String, name: String, status: String) -> void:
	var m := find(id)
	if not m.is_empty() and STATUSES.has(status):
		m["name"] = WordFilter.clean_name(name)
		m["status"] = status


## Only the leader hands the lead over.
func promote(by: String, id: String) -> bool:
	if by != leader or id == leader or find(id).is_empty():
		return false
	leader = id
	return true


## The leader entered a lobby, or left it ({}).
func move(by: String, to: Dictionary) -> bool:
	if by != leader:
		return false
	_moves += 1
	where = to.duplicate()
	if not where.is_empty():
		where["no"] = _moves
	return true


## The state as one member needs it. "host" means "on that member's own
## computer", which every other one reaches at a different address:
## `addresses` has the ones the party's opener (`opener`) sees, and "" stands
## for the opener's own, which each member already knows.
func for_member(id: String, opener: String, addresses: Dictionary) -> Dictionary:
	var out := {"members": members.duplicate(true), "leader": leader, "where": where.duplicate()}
	if where.has("host"):
		var host: String = where["host"]
		out["where"].erase("host")
		var at := "" if host == opener else str(addresses.get(host, ""))
		if is_loopback(at):
			at = ""   # a second game on the opener's computer
		out["where"]["address"] = "127.0.0.1" if at == "" and id == opener else at
		if host == id:
			out["where"]["mine"] = true
	return out


func to_dict() -> Dictionary:
	return {"members": members, "leader": leader, "where": where}


## Take over a copy that came from another computer. Anything odd is left
## out or repaired; false when it makes no sense at all.
func from_dict(d: Dictionary) -> bool:
	var list: Array = []
	var seen := {}
	var raw = d.get("members")
	if not raw is Array:
		return false
	for m in raw.slice(0, MAX_MEMBERS):
		if not m is Dictionary or not m.get("id") is String or not m.get("name") is String or seen.has(m["id"]):
			return false
		seen[m["id"]] = true
		var status: String = m["status"] if m.get("status") is String else ""
		list.append({"id": m["id"], "name": WordFilter.clean_name(m["name"]), "status": status if STATUSES.has(status) else "menu"})
	if not d.get("leader") is String or not seen.has(d["leader"]):
		return false
	members = list
	leader = d["leader"]
	where = clean_where(d.get("where"))
	return true


## Where to go, or {} when that is no usable place.
static func clean_where(raw: Variant) -> Dictionary:
	if not raw is Dictionary or not (raw.get("no") is int or raw.get("no") is float):
		return {}
	var out := {"no": int(raw["no"])}
	if raw.get("steam") is String and raw["steam"].is_valid_int():
		out["steam"] = raw["steam"]
		return out
	var port = raw.get("port")
	if not raw.get("address") is String or not (port is int or port is float) or port < 1 or port > 65535:
		return {}
	var address: String = raw["address"]
	if address.length() > 253 or address.contains(" "):
		return {}
	out["address"] = address
	out["port"] = int(port)
	if raw.get("mine") == true:
		out["mine"] = true
	return out


static func is_loopback(address: String) -> bool:
	return address == "localhost" or address.begins_with("127.") or address == "::1" or address == "0:0:0:0:0:0:0:1"
