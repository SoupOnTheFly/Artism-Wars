## Parties: who leads, who may do what, and the Steam lobby behind them.
extends "res://tests/test_base.gd"

const PartyState := preload("res://src/net/party_state.gd")
const SteamParty := preload("res://src/platform/steam_party.gd")
const Lobby := preload("res://src/sim/lobby.gd")


func _three() -> RefCounted:
	var s := PartyState.new()
	s.add("1", "Ann")
	s.add("20", "Ben")
	s.add("30", "Cid")
	return s


func test_the_first_one_leads_and_hands_over() -> void:
	var s := _three()
	eq(s.leader, "1", "whoever opened it leads")
	ok(not s.promote("20", "20"), "nobody takes the lead")
	ok(not s.promote("1", "99"), "only members can lead")
	ok(s.promote("1", "20"), "the leader hands it over")
	eq(s.leader, "20", "new leader")
	ok(not s.move("1", {"address": "a", "port": 7777}), "the old leader no longer moves the party")
	ok(s.move("20", {"address": "a", "port": 7777}), "the new one does")
	s.remove("20")
	eq(s.leader, "1", "the longest member follows a leader who left")


func test_a_party_has_eight_places() -> void:
	var s := PartyState.new()
	for i in 8:
		ok(s.add(str(i), "P"), "place %d" % i)
	ok(not s.add("9", "P"), "full")


func test_everyone_gets_an_address_that_works_for_them() -> void:
	var s := _three()
	var seen := {"20": "192.168.1.20", "30": "192.168.1.30"}
	s.move("1", {"host": "1", "port": 7777})
	eq(s.for_member("20", "1", seen)["where"]["address"], "", "the opener's computer: the address I typed")
	s.promote("1", "20")
	s.move("20", {"host": "20", "port": 7777})
	eq(s.for_member("30", "1", seen)["where"]["address"], "192.168.1.20", "another member's computer")
	ok(s.for_member("20", "1", seen)["where"].get("mine", false), "my own lobby")
	seen["20"] = "127.0.0.1"
	eq(s.for_member("30", "1", seen)["where"]["address"], "", "a second game on the opener's computer")
	eq(s.for_member("1", "1", seen)["where"]["address"], "127.0.0.1", "the opener itself")
	s.remove("20")
	eq(s.where, {}, "a host who left takes the lobby along")


func test_copies_from_others_are_checked() -> void:
	var s := PartyState.new()
	for bad in [{}, {"members": 3}, {"members": [{"id": 1, "name": "A"}], "leader": "1"}, {"members": [{"id": "1", "name": "A"}], "leader": "2"},
			{"members": [{"id": "1", "name": "A"}, {"id": "1", "name": "B"}], "leader": "1"}]:
		ok(not s.from_dict(bad), "refused: %s" % [bad])
	ok(s.from_dict({"members": [{"id": "1", "name": "A\nB", "status": "x"}], "leader": "1", "where": {"no": 1, "address": "a b", "port": 5}}), "usable")
	eq(s.members[0], {"id": "1", "name": "A B", "status": "menu"}, "tidied")
	eq(s.where, {}, "no such address")
	eq(PartyState.clean_where({"no": 1.0, "steam": "765"}), {"no": 1, "steam": "765"}, "a Steam host")
	eq(PartyState.clean_where({"no": 1, "address": "a", "port": 70000}), {}, "no such port")


func test_seats_for_the_party() -> void:
	for friends in [1, 3, 5, 7]:
		var lb := Lobby.new(catalog())
		lb.slots[0] = Lobby._human(1, "Ann")
		lb.set_party_match(friends)
		lb.make_room(friends, 1)
		eq(lb.slots.filter(func(s): return s["kind"] == "open").size(), friends, "a seat for each of %d friends" % friends)
		for i in friends:
			eq(lb.seat_human(10 + i, "F"), i + 1, "friend %d of %d sits next to the others" % [i, friends])
			lb.set_ready(10 + i, true)
		for i in friends:
			lb.set_ready(10 + i, true)
		eq(lb.start_problem(), "", "ready to start with %d friends" % friends)
	var full := Lobby.new(catalog())
	full.apply_preset("full_squads", 1, "Ann")
	full.make_room(1, 1)
	eq(full.slots[1]["kind"], "open", "a bot of my team makes room")
	full.make_room(1, 1)
	eq(full.slots.filter(func(s): return s["kind"] == "open").size(), 1, "one is enough")


# --- Steam -------------------------------------------------------------------------

## Valve's side: lobbies that several players share.
class FakeServer extends RefCounted:
	var lobbies: Dictionary = {}   # id -> {"members", "owner", "data", "mdata"}
	var players: Dictionary = {}

	func tell(id: int, what: String, args: Array) -> void:
		for m in lobbies[id]["members"]:
			players[m].callv("emit_signal", [what] + args)


class FakeSteam extends Object:
	signal lobby_created(connect: int, lobby: int)
	signal lobby_joined(lobby: int, permissions: int, locked: bool, response: int)
	signal lobby_invite(inviter: int, lobby: int, game: int)
	signal lobby_chat_update(lobby: int, changed: int, by: int, what: int)
	signal lobby_data_update(success: int, lobby: int, member: int)
	signal lobby_kicked(lobby: int, admin: int, why: int)
	var server: FakeServer
	var id := 0

	func _init(p_server: FakeServer, p_id: int) -> void:
		server = p_server
		id = p_id
		server.players[id] = self

	func initRelayNetworkAccess() -> void:
		pass

	func getSteamID() -> int:
		return id

	func getAppID() -> int:
		return 480

	func getFriendCount(_flags: int) -> int:
		return server.players.size() - 1

	func getFriendByIndex(i: int, _flags: int) -> int:
		return server.players.keys().filter(func(p): return p != id)[i]

	func getFriendPersonaState(friend: int) -> int:
		return 0 if friend == 4 else 1

	func getFriendGamePlayed(friend: int) -> Dictionary:
		return {"id": 480} if friend == 3 else {}

	func getFriendPersonaName(friend: int) -> String:
		return "P%d" % friend

	var made := 0

	func createLobby(_type: int, _max: int) -> void:
		made = 100 + id
		server.lobbies[made] = {"members": [id], "owner": id, "data": {}, "mdata": {}}

	func finish_creating() -> void:
		lobby_joined.emit(made, 0, false, 1)
		lobby_created.emit(1, made)

	func joinLobby(lobby: int) -> void:
		if not server.lobbies.has(lobby):
			lobby_joined.emit(lobby, 0, false, 2)
			return
		server.lobbies[lobby]["members"].append(id)
		lobby_joined.emit(lobby, 0, false, 1)
		server.tell(lobby, "lobby_chat_update", [lobby, id, id, 1])

	func leaveLobby(lobby: int) -> void:
		var l: Dictionary = server.lobbies[lobby]
		l["members"].erase(id)
		if l["owner"] == id and not l["members"].is_empty():
			l["owner"] = l["members"][0]
		server.tell(lobby, "lobby_chat_update", [lobby, id, id, 2])

	func inviteUserToLobby(lobby: int, friend: int) -> bool:
		server.players[friend].lobby_invite.emit(id, lobby, 480)
		return true

	func getNumLobbyMembers(lobby: int) -> int:
		return server.lobbies[lobby]["members"].size()

	func getLobbyMemberByIndex(lobby: int, i: int) -> int:
		return server.lobbies[lobby]["members"][i]

	func getLobbyOwner(lobby: int) -> int:
		return server.lobbies[lobby]["owner"]

	func setLobbyOwner(lobby: int, to: int) -> bool:
		if server.lobbies[lobby]["owner"] != id:
			return false
		server.lobbies[lobby]["owner"] = to
		return true

	func getLobbyData(lobby: int, key: String) -> String:
		return server.lobbies[lobby]["data"].get(key, "")

	func setLobbyData(lobby: int, key: String, value: String) -> bool:
		if server.lobbies[lobby]["owner"] != id:
			return false
		server.lobbies[lobby]["data"][key] = value
		server.tell(lobby, "lobby_data_update", [1, lobby, lobby])
		return true

	func getLobbyMemberData(lobby: int, who: int, key: String) -> String:
		return server.lobbies[lobby]["mdata"].get([who, key], "")

	func setLobbyMemberData(lobby: int, key: String, value: String) -> void:
		server.lobbies[lobby]["mdata"][[id, key]] = value
		server.tell(lobby, "lobby_data_update", [1, lobby, id])


## A player: their Steam, the party on it and what it told them.
func _player(server: FakeServer, id: int, rules_version := "v1") -> Dictionary:
	var p := {"steam": FakeSteam.new(server, id), "state": PartyState.new(), "ended": [], "invites": []}
	p["party"] = SteamParty.new(p["steam"], rules_version)
	p["party"].updated.connect(func(d): p["state"].from_dict(d))
	p["party"].ended.connect(func(why): p["ended"].append(why))
	p["party"].invited.connect(func(from, lobby): p["invites"].append([from, lobby]))
	return p


func test_steam_party() -> void:
	var server := FakeServer.new()
	var ann := _player(server, 1)
	var ben := _player(server, 2)
	var cid := _player(server, 3)
	var old := _player(server, 4, "v0")
	eq(ann["party"].friends().map(func(f): return f["id"]), [3, 2], "friends online, those in the game first")
	ann["party"].invite(2)
	ann["party"].invite(3)
	eq(ben["invites"], [], "nothing before Steam opened the party")
	ann["steam"].finish_creating()
	eq(ben["invites"], [["P1", 101]], "the first invite")
	eq(cid["invites"].size(), 1, "and the second")
	eq(ann["state"].leader, "1", "the first to invite leads")
	ben["party"].join(101)
	cid["party"].join(101)
	eq(ann["state"].members.size(), 3, "all in")
	eq(ben["state"].leader, "1", "Ben sees who leads")
	cid["party"].set_status("alone")
	eq(ben["state"].find("3")["status"], "alone", "what the others do")

	ben["party"].move({"steam": "2"})
	eq(ann["state"].where, {}, "only the leader moves the party")
	ann["party"].move({"steam": "1"})
	eq(ben["state"].where, {"no": 1, "steam": "1"}, "the leader's lobby")
	ben["party"].promote("2")
	ben["party"].refresh()
	eq(ben["state"].leader, "1", "nobody takes the lead")
	ann["party"].promote("2")
	ben["party"].refresh()
	eq(ben["state"].leader, "2", "the leader hands it over")
	ben["party"].move({"address": "10.0.0.5", "port": 7777})
	eq(cid["state"].where, {"no": 2, "address": "10.0.0.5", "port": 7777}, "the next move has the next number")

	old["party"].join(101)
	eq(old["ended"].size(), 1, "another version cannot come in")
	eq(cid["state"].members.size(), 3, "and is gone again")
	ben["party"].leave()
	eq(cid["state"].members.size(), 2, "Ben left")
	eq(cid["state"].leader, "1", "Steam names the next leader")
	old["party"].join(999)
	eq(old["ended"].size(), 2, "a party that is gone")
	# Changing my mind before Steam has opened the party.
	ben["party"].invite(3)
	ben["party"].leave()
	ben["steam"].finish_creating()
	eq(server.lobbies[102]["members"], [], "not left open")
	eq(cid["invites"].size(), 1, "no invite went out")
	for p in [ann, ben, cid, old]:
		p["steam"].free()
		p.clear()   # its own connections hold on to it
