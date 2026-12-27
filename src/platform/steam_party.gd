## A party on Steam: an invite-only Steam lobby. Steam delivers the invites,
## keeps the member list and picks a new leader (the lobby's owner) when the
## old one goes. It also connects the players of a match through Valve's
## relay, so nobody needs an address or an open port.
##
## With player_identity.gd this is the only file that knows Steam.
## party.gd drives it; both reach the add-on (GodotSteam) through its
## singleton, so the game runs without it.
extends RefCounted

const Words := preload("res://src/text/words.gd")
const PartyState := preload("res://src/net/party_state.gd")
const WordFilter := preload("res://src/net/word_filter.gd")

## The party changed (a dictionary like PartyState.to_dict).
signal updated(state: Dictionary)
## No party (any more), and why.
signal ended(reason: String)
## A friend invites me: their name and the lobby.
signal invited(from: String, lobby: int)

const LOBBY_PRIVATE := 0          # joined by invite only
const FRIENDS_REGULAR := 4        # k_EFriendFlagImmediate
const RESULT_OK := 1
const ENTER_OK := 1
const ENTER_FULL := 4

var steam: Object
## Players need the same rules to play together.
var rules := ""
var lobby := 0
var _creating := false
var _joining := 0
## Friends to invite once Steam has opened the lobby.
var _waiting: Array = []
var _status := "menu"


func _init(p_steam: Object, p_rules: String) -> void:
	steam = p_steam
	rules = p_rules
	steam.connect("lobby_created", _on_created)
	steam.connect("lobby_joined", _on_joined)
	steam.connect("lobby_invite", _on_invite)
	steam.connect("lobby_chat_update", func(_l, _who, _by, _what): refresh())
	steam.connect("lobby_data_update", func(_ok, _l, _who): refresh())
	steam.connect("lobby_kicked", func(l, _by, _why):
		if l == lobby:
			lobby = 0
			ended.emit(Words.t("Steam closed the party.")))
	steam.call("initRelayNetworkAccess")


func me() -> String:
	return str(steam.call("getSteamID"))


## Friends who are online: [{"id", "name", "playing"}], those in this game
## first, then by name.
func friends() -> Array:
	var out: Array = []
	for i in int(steam.call("getFriendCount", FRIENDS_REGULAR)):
		var id := int(steam.call("getFriendByIndex", i, FRIENDS_REGULAR))
		if int(steam.call("getFriendPersonaState", id)) > 0:
			var game: Dictionary = steam.call("getFriendGamePlayed", id)
			out.append({"id": id, "name": WordFilter.clean_name(str(steam.call("getFriendPersonaName", id))),
				"playing": int(game.get("id", 0)) == int(steam.call("getAppID"))})
	out.sort_custom(func(a, b): return a["name"].naturalnocasecmp_to(b["name"]) < 0 if a["playing"] == b["playing"] else a["playing"])
	return out


## Invite a friend; the first invite opens the party. False when Steam
## could not send it.
func invite(friend: int) -> bool:
	if lobby != 0:
		return steam.call("inviteUserToLobby", lobby, friend)
	_waiting.append(friend)
	if not _creating:
		_creating = true
		_joining = 0
		steam.call("createLobby", LOBBY_PRIVATE, PartyState.MAX_MEMBERS)
	return true


func join(id: int) -> void:
	leave()
	_joining = id
	steam.call("joinLobby", id)


func leave() -> void:
	if lobby != 0:
		steam.call("leaveLobby", lobby)
	lobby = 0
	_creating = false
	_joining = 0
	_waiting = []


func set_status(status: String) -> void:
	_status = status
	if lobby != 0:
		steam.call("setLobbyMemberData", lobby, "status", status)


func promote(id: String) -> void:
	steam.call("setLobbyOwner", lobby, id.to_int())
	refresh()


## Tell the party where I went. Only the lobby's owner may write this.
func move(to: Dictionary) -> void:
	var no := str(steam.call("getLobbyData", lobby, "moves")).to_int() + 1
	var where := to.duplicate()
	if not where.is_empty():
		where["no"] = no
	steam.call("setLobbyData", lobby, "moves", str(no))
	steam.call("setLobbyData", lobby, "where", JSON.stringify(where))
	refresh()


## Read the party from Steam. party.gd also asks now and then, because Steam
## has no message of its own for a new owner.
func refresh() -> void:
	if lobby == 0:
		return
	var members: Array = []
	for i in int(steam.call("getNumLobbyMembers", lobby)):
		var id := int(steam.call("getLobbyMemberByIndex", lobby, i))
		members.append({"id": str(id), "name": str(steam.call("getFriendPersonaName", id)),
			"status": str(steam.call("getLobbyMemberData", lobby, id, "status"))})
	var text := str(steam.call("getLobbyData", lobby, "where"))
	updated.emit({"members": members, "leader": str(steam.call("getLobbyOwner", lobby)),
		"where": JSON.parse_string(text) if text != "" else {}})


func _on_created(result: int, id: int) -> void:
	if result != RESULT_OK:
		if _creating:
			leave()
			ended.emit(Words.t("Steam could not open a party. Try again in a moment."))
		return
	if not _creating:
		steam.call("leaveLobby", id)   # I changed my mind meanwhile
		return
	_creating = false
	lobby = id
	steam.call("setLobbyData", id, "rules", rules)
	set_status(_status)
	for friend in _waiting:
		steam.call("inviteUserToLobby", id, friend)
	_waiting = []
	refresh()


## Steam also reports my own new lobby here, before or after _on_created.
func _on_joined(id: int, _permissions: int, _locked: bool, response: int) -> void:
	if id == lobby or _creating:
		return
	if id != _joining:
		if response == ENTER_OK:
			steam.call("leaveLobby", id)
		return
	_joining = 0
	if response != ENTER_OK:
		ended.emit(Words.t("That party is full.") if response == ENTER_FULL else Words.t("That party is no longer open."))
		return
	if str(steam.call("getLobbyData", id, "rules")) != rules:
		steam.call("leaveLobby", id)
		ended.emit(Words.t("That party plays another version of the game."))
		return
	lobby = id
	set_status(_status)
	refresh()


func _on_invite(from: int, id: int, _game: int) -> void:
	if id != lobby:
		invited.emit(WordFilter.clean_name(str(steam.call("getFriendPersonaName", from))), id)


# --- matches over Steam -------------------------------------------------------------

## Connections for net_session.gd, or null when Steam refuses.
static func host_peer() -> MultiplayerPeer:
	return _peer("create_host", [0])


static func guest_peer(host: String) -> MultiplayerPeer:
	return _peer("create_client", [host.to_int(), 0])


static func _peer(how: String, with: Array) -> MultiplayerPeer:
	if not ClassDB.class_exists("SteamMultiplayerPeer"):
		return null
	var peer: MultiplayerPeer = ClassDB.instantiate("SteamMultiplayerPeer")
	return peer if int(peer.callv(how, with)) == OK else null
