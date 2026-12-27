## The party: friends who stay together from lobby to lobby (Mike, Dec 27).
## Whoever sends the first invite leads it; when the leader enters a lobby,
## everyone follows (src/ui/party_ui.gd does the following).
##
## There are two kinds. "steam" is a Steam lobby (src/platform/steam_party.gd).
## "address" needs no store: the first player opens a UDP port, the others
## type the address, and that first player's game passes everything on. It
## has a connection of its own, so it outlives lobbies and matches, and lives
## at the same node path ("/root/Main/Party") on every computer.
extends Node

const Words := preload("res://src/text/words.gd")
const PartyState := preload("res://src/net/party_state.gd")
const SteamParty := preload("res://src/platform/steam_party.gd")

signal changed
## Something to tell the player.
signal notice(text: String)
signal invited

const DEFAULT_PORT := 7778
const REFRESH_S := 1.0

## "", "address" or "steam".
var kind := ""
var state := PartyState.new()
## Invites I have not answered: [{"from", "lobby"}].
var invites: Array = []
## Rules version; a party plays together, so everyone needs the same.
var rules := ""
## Set when Steam runs.
var steam: RefCounted
var port := 0
## The address I typed to join; the opener's own computer is there too.
var address_used := ""

var _api := SceneMultiplayer.new()
var _my_name := ""
var _my_status := "menu"
var _refresh_in := 0.0
## The opener's own way to the leader's lobby; the true copy names a member.
var _mine: Dictionary = {}


func _ready() -> void:
	_api.server_relay = false
	get_tree().set_multiplayer(_api, get_path())
	_api.peer_disconnected.connect(_on_peer_gone)
	_api.connected_to_server.connect(func(): _rpc_hello.rpc_id(1, _my_name, rules))
	_api.connection_failed.connect(func(): _end(Words.t("Nobody answers at that address. Is the party open there?")))
	_api.server_disconnected.connect(func(): _end(Words.t("The party is over: the player who opened it left.")))


func _exit_tree() -> void:
	leave()
	get_tree().set_multiplayer(null, get_path())


func use_steam(singleton: Object) -> void:
	steam = SteamParty.new(singleton, rules)
	steam.updated.connect(func(d):
		var was := hash([kind, state.to_dict()])
		if state.from_dict(d):
			kind = "steam"
			if hash([kind, state.to_dict()]) != was:
				changed.emit())
	steam.ended.connect(func(why): _end(why))
	steam.invited.connect(func(from, lobby):
		invites = invites.filter(func(i): return i["from"] != from and i["lobby"] != lobby)
		invites.append({"from": from, "lobby": lobby})
		invited.emit()
		changed.emit())


# --- asking ------------------------------------------------------------------------

func active() -> bool:
	return kind != "" and not state.members.is_empty()


## My id among the members.
func me() -> String:
	if kind == "steam":
		return steam.me()
	return str(_api.get_unique_id()) if kind == "address" else ""


func leading() -> bool:
	return active() and state.leader == me()


func leader_name() -> String:
	return str(state.find(state.leader).get("name", ""))


## Only in an address party: am I the one whose leaving ends it?
func opened_by_me() -> bool:
	return kind == "address" and _api.is_server()


# --- starting and ending ---------------------------------------------------------------

## Open a party that others join with my address.
func open(p_port: int, my_name: String) -> Error:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(p_port, PartyState.MAX_MEMBERS - 1)
	if err != OK:
		notice.emit(Words.t("Could not open a party on UDP port %d. Is it already in use?", p_port))
		return err
	_api.multiplayer_peer = peer
	port = p_port
	_my_name = my_name
	state = PartyState.new()
	state.add("1", my_name)
	state.set_member("1", my_name, _my_status)
	kind = "address"
	changed.emit()
	return OK


func join_address(address: String, p_port: int, my_name: String) -> Error:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, p_port)
	if err != OK:
		notice.emit(Words.t("That is not an address the game can reach."))
		return err
	_api.multiplayer_peer = peer
	address_used = address
	port = p_port
	_my_name = my_name
	kind = "address"
	changed.emit()
	notice.emit(Words.t("Looking for the party..."))
	return OK


## Invite a Steam friend, opening the party if there is none.
func invite(friend: int) -> bool:
	if steam == null or kind == "address":
		return false
	return steam.invite(friend)


func answer(lobby: int, yes: bool) -> void:
	invites = invites.filter(func(i): return i["lobby"] != lobby)
	if yes:
		join_steam(lobby)
	changed.emit()


func join_steam(lobby: int) -> void:
	if steam == null or lobby == steam.lobby:
		return
	leave()
	steam.join(lobby)


func leave() -> void:
	var was := kind != ""
	if steam != null:
		steam.leave()
	if _api.multiplayer_peer is ENetMultiplayerPeer:
		_api.multiplayer_peer.close()
	_api.multiplayer_peer = OfflineMultiplayerPeer.new()
	kind = ""
	state = PartyState.new()
	if was:
		changed.emit()


func _end(why: String) -> void:
	leave()
	notice.emit(why)


# --- what members do -----------------------------------------------------------------------

## My name and what I am doing, for the others to see.
func set_me(my_name: String, status: String) -> void:
	if my_name == _my_name and status == _my_status:
		return
	_my_name = my_name
	_my_status = status
	if steam != null:
		steam.set_status(status)
	if kind == "address" and active():
		_ask(_do_set_me.bind(my_name, status), func(): _rpc_set_me.rpc_id(1, my_name, status))


## Leader: hand the lead to another member.
func promote(id: String) -> void:
	if not leading() or state.find(id).is_empty():
		return
	if kind == "steam":
		steam.promote(id)
	else:
		_ask(_do_promote.bind(id), func(): _rpc_promote.rpc_id(1, id))


## Leader: take the party to `place` (net_session.gd place()), {} for none.
func move_to(place: Dictionary) -> void:
	if not leading():
		return
	var to := followable(place)
	if kind == "steam":
		steam.move(to)
	else:
		_ask(_do_move.bind(to), func(): _rpc_move.rpc_id(1, to))


## The place as the others can use it, or {} when they cannot get there.
func followable(place: Dictionary) -> Dictionary:
	if kind == "steam":
		if place.has("hosting"):
			return {"steam": me()} if place["steam"] else {}
		return {} if PartyState.is_loopback(str(place.get("address", ""))) else place
	if place.has("hosting"):
		return {} if place["steam"] else {"host": me(), "port": place["hosting"]}
	if PartyState.is_loopback(str(place.get("address", ""))):
		return {"host": me(), "port": place["port"]}
	return place


# --- the address party's connection -----------------------------------------------------------

## Do it here when this game keeps the party, else ask the one that does.
func _ask(here: Callable, there: Callable) -> void:
	if _api.is_server():
		here.call("1")
	elif _api.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		there.call()


func _sender() -> String:
	return str(_api.get_remote_sender_id())


func _do_set_me(by: String, my_name: String, status: String) -> void:
	state.set_member(by, my_name, status)
	_share()


func _do_promote(by: String, id: String) -> void:
	if state.promote(by, id):
		_share()


func _do_move(by: String, to: Dictionary) -> void:
	if state.move(by, to):
		_share()


## Send everyone the party as it is now.
func _share() -> void:
	var peer := _api.multiplayer_peer as ENetMultiplayerPeer
	var addresses := {}
	for id in _api.get_peers():
		var line := peer.get_peer(id)
		if line != null:
			addresses[str(id)] = line.get_remote_address()
	for id in _api.get_peers():
		if not state.find(str(id)).is_empty():
			_rpc_state.rpc_id(id, state.for_member(str(id), "1", addresses))
	_mine = PartyState.clean_where(state.for_member("1", "1", addresses)["where"])
	changed.emit()


## The leader's lobby, ready to join: {} or PartyState.where.
func where() -> Dictionary:
	if not active():
		return {}
	var out: Dictionary = (_mine if opened_by_me() else state.where).duplicate()
	if out.get("address", "x") == "":
		out["address"] = address_used
	return out


@rpc("any_peer", "call_remote", "reliable")
func _rpc_hello(their_name: String, their_rules: String) -> void:
	if not opened_by_me():
		return
	var id := _api.get_remote_sender_id()
	if their_rules != rules or not state.add(str(id), their_name):
		_rpc_refused.rpc_id(id, Words.pack("That party plays another version of the game." if their_rules != rules else "That party is full."))
		await get_tree().create_timer(0.5).timeout
		if opened_by_me() and _api.get_peers().has(id):
			_api.multiplayer_peer.disconnect_peer(id)
		return
	_share()


@rpc("authority", "call_remote", "reliable")
func _rpc_refused(why: String) -> void:
	_end(Words.unpack(why.left(120)))


@rpc("any_peer", "call_remote", "reliable")
func _rpc_set_me(their_name: String, status: String) -> void:
	if opened_by_me():
		_do_set_me(_sender(), their_name, status)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_promote(id: String) -> void:
	if opened_by_me():
		_do_promote(_sender(), id)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_move(to: Dictionary) -> void:
	if not opened_by_me():
		return
	# A member speaks for its own computer only.
	var clean := {}
	if to.has("host"):
		clean = PartyState.clean_where({"no": 0, "address": "", "port": to.get("port")})
		if not clean.is_empty():
			clean = {"host": _sender(), "port": clean["port"]}
	elif not to.is_empty():
		clean = PartyState.clean_where(to.merged({"no": 0, "mine": false}, true))
	_do_move(_sender(), clean)


@rpc("authority", "call_remote", "reliable")
func _rpc_state(d: Dictionary) -> void:
	var first := not active()
	if not state.from_dict(d):
		return
	if first and not state.find(me()).is_empty():
		# What I was doing before I came.
		_rpc_set_me.rpc_id(1, _my_name, _my_status)
	changed.emit()


func _on_peer_gone(id: int) -> void:
	if opened_by_me() and not state.find(str(id)).is_empty():
		state.remove(str(id))
		_share()


func _process(delta: float) -> void:
	_refresh_in -= delta
	if kind == "steam" and _refresh_in <= 0.0:
		_refresh_in = REFRESH_S
		steam.refresh()
