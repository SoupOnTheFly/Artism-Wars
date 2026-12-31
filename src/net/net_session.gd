## Runs a match as the authoritative host (network host or offline), or
## follows one as a client. Lives at the same node path ("/root/Main/Net")
## on every peer so its RPCs line up.
##
## Host: owns the only MatchHost, steps it at a fixed 20 ticks per second,
## validates who sent each command, and publishes command logs, snapshots
## (10 per second), hash checkpoints (once per second) and the final result.
##
## Client: renders host snapshots and keeps a replay Simulation fed with the
## host's command log. At every checkpoint and at the result it advances the
## replay and compares hashes, which proves both machines agree.
##
## Both simulations run on a worker thread ("the job"), so a crowded battle
## never holds up the picture. While a job runs, only the job may touch the
## simulation: orders wait in an inbox, and whatever else needs it calls
## _wait_for_job() first.
extends Node

const Words := preload("res://src/text/words.gd")
const Catalog := preload("res://src/sim/catalog.gd")
const Simulation := preload("res://src/sim/simulation.gd")
const MatchHost := preload("res://src/sim/match_host.gd")
const Lobby := preload("res://src/sim/lobby.gd")
const Draft := preload("res://src/sim/draft.gd")
const Drawing := preload("res://src/art/drawing.gd")
const WordFilter := preload("res://src/net/word_filter.gd")
const ArtVote := preload("res://src/net/art_vote.gd")
const SteamParty := preload("res://src/platform/steam_party.gd")

signal lobby_changed(lobby: Dictionary)
signal status(text: String)
## The family draft before a match moved on, or was called off (`draft` is
## null then). When it is over the match starts, without another signal.
signal draft_changed
signal match_started(settings: Dictionary, my_seat: int)
signal snapshot(state: Dictionary, interval: float)
signal events(list: Array)
signal verified(tick: int, matches: bool, hash: String)
signal result(result: Dictionary, hash: String, matches: bool)
signal session_ended(reason: String)
## A player's drawing for creatures of their own family (looks only, never
## rules) and what they call each one.
## `data` is unchecked: Drawing.from_bytes refuses anything malformed.
signal art_received(seat: int, units: Array, names: Array, data: PackedByteArray)

## Someone in the match wrote something, me included. `to_team` lines only
## reach that player's own team.
signal chat(seat: int, text: String, to_team: bool)

## The Gallery of Shame after a match (art_vote.gd): it opens (`gallery` says
## with what), someone is through voting, and the votes per drawing.
signal gallery_opened
signal gallery_voted(through: int, voters: int)
signal gallery_closed(best: Array, worst: Array)

enum Mode { NONE, OFFLINE, HOST, CLIENT }

const DEFAULT_PORT := 7777
const MAX_CLIENTS := 7
const SNAPSHOT_EVERY_TICKS := 2      # 10 per second
const CHECKPOINT_EVERY_TICKS := 20   # once per second
const PUBLISHED_EVENTS := ["built", "build_started", "launch", "rejected", "death", "result", "takeover", "surrender_vote",
	"sold", "hero_started", "hero_level", "hero_died", "workshop_destroyed",
	"monster_soon", "monster_came", "monster_slain"]
## Animation-only events: shown on the host at once and sent to clients in
## one unreliable batch per snapshot (at most VISUAL_BATCH_MAX).
const VISUAL_EVENTS := ["attack", "attack_tower", "attack_structure", "attack_painting", "tower_shot", "miss", "cast", "bolt", "burst", "bounty", "attack_monster", "monster_attack"]
const VISUAL_BATCH_MAX := 160

var catalog: RefCounted
var mode: int = Mode.NONE
var my_seat: int = -1
var my_name: String = "Player"
## The families I bring to battles (from my saved profile).
var my_loadout: Array = []
## Stat points of my own family (see catalog.clean_points).
var my_points: Dictionary = {}
## The Artist skin I wear (looks only; "mine" is my own drawing, sent along
## with the others in my_art).
var my_artist := ""
## Family -> mastery level, for the frames of my paintings.
var my_mastery: Dictionary = {}
## My drawings for this match: [{"units": [unit ids], "names": [names], "data": bytes}].
var my_art: Array = []
## The map skins I own, and the one I vote for ("" for none).
var my_skins: Array = []
var my_skin_vote := ""
## Most drawings and bytes one seat may show. A loadout of four player-made families is 72 creatures, and the Artist.
const ART_MAX_DRAWINGS := 80
const ART_MAX_BYTES := 4 << 20
## Host-only speed multiplier for automated smoke tests. 1 in normal play.
var sim_speed: int = 1
## Holds an offline match still (options menu). Never affects other people.
var paused := false

# Host state
## Drawings shown this match: seat -> [{"units", "names", "data"}], and the peers
## that are in the match and can receive them.
var _seat_art: Dictionary = {}
var _art_peers: Array = []
var match_host: RefCounted
var _accum: float = 0.0
## The running job's task id, or -1, and what finished ticks left to publish.
var _job := -1
var _done: Array = []
## Orders for the simulation, handed over between two jobs: [seat, command]
## on the host, the host's log entries on a client.
var _inbox: Array = []
## Client: checks the replay still has to make, oldest first.
var _checks: Array = []
var _players: Dictionary = {}   # peer_id -> {name, seat}
## The match setup. The host's copy is the truth; clients keep a read-only
## mirror for the lobby screen.
var lobby: RefCounted
## Host: seat -> session token for reclaiming it after a disconnect.
var _tokens: Dictionary = {}
var _settings: Dictionary = {}
## Client: where we joined, for the saved rejoin token.
var _join_address := ""
var _join_port := 0
## Steam: hosting or joined through Valve's relay instead of an address.
var through_steam := false
var _host_port := 0

const TOKEN_FILE := "user://rejoin.json"
var _match_running := false
## The running family draft (src/sim/draft.gd), or null. The host's copy is
## the truth; it holds the match's settings until everyone has picked.
var draft: RefCounted
var _draft_settings: Dictionary = {}

# Client state
var _replay: RefCounted
var _visual_batch: Array = []
var _last_snapshot_tick := -1
## Client: the host's result has arrived, though my replay may still be behind.
var _result_in := false
var _seq := 0


func _ready() -> void:
	catalog = Catalog.load_default()
	lobby = Lobby.new(catalog)
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


# --- starting a session ----------------------------------------------------

func start_offline(settings: Dictionary, seat_id: int) -> void:
	_reset()
	mode = Mode.OFFLINE
	if settings.get("draft", false):
		my_seat = seat_id
		_begin_draft(settings)
	else:
		_begin_host_match(settings, seat_id)


func host(port: int, player_name: String, steam: bool = false) -> Error:
	_reset()
	player_name = WordFilter.clean_name(player_name)
	my_name = player_name
	if steam:
		var relay := SteamParty.host_peer()
		if relay == null:
			status.emit(Words.t("Steam could not open the lobby. Try again in a moment."))
			return ERR_CANT_CREATE
		multiplayer.multiplayer_peer = relay
	else:
		var peer := ENetMultiplayerPeer.new()
		var err := peer.create_server(port, MAX_CLIENTS)
		if err != OK:
			status.emit(Words.t("Could not host on UDP port %d (error %d). Is the port already in use?", [port, err]))
			return err
		multiplayer.multiplayer_peer = peer
	through_steam = steam
	_host_port = port
	mode = Mode.HOST
	# Start as a duel: you on the Red side, one open seat on the Blue side.
	lobby = Lobby.new(catalog)
	lobby.slots[0] = Lobby._human(1, player_name)
	lobby.slots[lobby.per_team] = Lobby._slot("open")
	lobby.set_loadout(1, my_loadout, my_points, my_artist)
	lobby.set_skins(1, my_skins, my_skin_vote)
	lobby.set_mastery(1, my_mastery)
	_players = {1: {"name": player_name, "seat": 0}}
	status.emit(Words.t("Hosting through Steam for your party.") if steam else Words.t("Hosting on UDP port %d. Friends join with your address and this port.", port))
	_broadcast_lobby()
	return OK


## Alone in a lobby I host by address: open it again through Steam, set up
## the same, so that a Steam party can come in.
func host_through_steam() -> void:
	if mode != Mode.HOST or through_steam or not _lobby_open() or not multiplayer.get_peers().is_empty():
		return
	var kept := lobby
	var port := _host_port
	if host(port, my_name, true) != OK:
		host(port, my_name)
	lobby = kept
	_broadcast_lobby()


## Host: seats for `count` more of my party. In a lobby I just opened they
## sit on my team, against as many bots.
func host_seat_party(count: int, fresh: bool) -> void:
	if mode != Mode.HOST or not _lobby_open():
		return
	if fresh:
		lobby.set_party_match(count)
	lobby.make_room(count, 1)
	_broadcast_lobby()


## Where I am, for my party: {"hosting": port, "steam": bool} or
## {"address", "port"} or {"steam": host id}. {} outside a lobby, and until
## the host has given me a seat.
func place() -> Dictionary:
	if mode == Mode.HOST:
		return {"hosting": _host_port, "steam": through_steam}
	if mode != Mode.CLIENT or (my_seat < 0 and lobby.slot_of_peer(multiplayer.get_unique_id()) < 0):
		return {}
	if through_steam:
		return {"steam": _join_address.trim_prefix(STEAM_PREFIX)}
	return {"address": _join_address, "port": _join_port}


const STEAM_PREFIX := "steam:"


## Join a host through Steam's relay by their Steam id.
func join_steam(host_id: String, player_name: String) -> Error:
	_reset()
	my_name = WordFilter.clean_name(player_name)
	var peer := SteamParty.guest_peer(host_id)
	if peer == null:
		status.emit(Words.t("Steam could not reach the host."))
		return ERR_CANT_CONNECT
	multiplayer.multiplayer_peer = peer
	mode = Mode.CLIENT
	through_steam = true
	_join_address = STEAM_PREFIX + host_id
	_join_port = 0
	status.emit(Words.t("Connecting through Steam..."))
	return OK


func join(address: String, port: int, player_name: String) -> Error:
	_reset()
	player_name = WordFilter.clean_name(player_name)
	my_name = player_name
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		status.emit(Words.t("Could not start a connection to %s:%d (error %d).", [address, port, err]))
		return err
	multiplayer.multiplayer_peer = peer
	mode = Mode.CLIENT
	_join_address = address
	_join_port = port
	status.emit(Words.t("Connecting to %s:%d...", [address, port]))
	return OK


func leave() -> void:
	_reset()


func _exit_tree() -> void:
	_wait_for_job()


func _reset() -> void:
	_wait_for_job()
	_done = []
	_inbox = []
	_checks = []
	if multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	mode = Mode.NONE
	through_steam = false
	match_host = null
	_replay = null
	_players = {}
	_match_running = false
	draft = null
	_accum = 0.0
	_seq = 0
	my_seat = -1
	_last_snapshot_tick = -1
	_result_in = false
	_settings = {}
	_chat_times = {}
	gallery = null


func is_authority() -> bool:
	return mode == Mode.HOST or mode == Mode.OFFLINE


func players() -> Array:
	var out: Array = []
	var ids := _players.keys()
	ids.sort()
	for id in ids:
		out.append(_players[id])
	return out


## The lobby can still be changed: no match and no draft is running.
func _lobby_open() -> bool:
	return not _match_running and draft == null


## Host: true when the lobby passes the start checks (GDD 2).
func can_start() -> bool:
	return mode == Mode.HOST and _lobby_open() and lobby.start_problem() == ""


## Host: start with the lobby's seats, map and clock.
func host_start_match(seed: int = 0) -> void:
	if not can_start():
		return
	if seed == 0:
		seed = randi() & 0x7fffffff
	var settings: Dictionary = lobby.to_settings(seed)
	if lobby.draft:
		_begin_draft(settings)
	else:
		_launch(settings)


## Host: the match itself, for everyone in the lobby.
func _launch(settings: Dictionary) -> void:
	_players = {}
	for i in lobby.slots.size():
		var sl: Dictionary = lobby.slots[i]
		if sl["kind"] == "human":
			_players[int(sl["peer"])] = {"name": sl["name"], "seat": i}
	_tokens = {}
	_settings = settings
	for id in _players.keys():
		var seat_id: int = _players[id]["seat"]
		_tokens[seat_id] = "%08x%08x" % [randi(), randi()]
		if id != 1:
			_rpc_match_start.rpc_id(id, settings, seat_id, _tokens[seat_id])
	_begin_host_match(settings, int(_players[1]["seat"]))


## Host: play again with the same seats; currency, units and clocks reset
## (GDD 22). Humans who left get their seat opened and the lobby shows.
func host_rematch() -> bool:
	if mode != Mode.HOST or not _lobby_open():
		return false
	var peers := multiplayer.get_peers()
	for i in lobby.slots.size():
		var sl: Dictionary = lobby.slots[i]
		if sl["kind"] == "human" and int(sl["peer"]) != 1:
			if peers.has(int(sl["peer"])):
				sl["ready"] = true
			else:
				lobby.slots[i] = Lobby._slot("open")
	if not can_start():
		lobby.clear_ready()
		_rpc_back_to_lobby.rpc()
		_broadcast_lobby()
		return false
	host_start_match()
	return true


## Host: everyone returns to the lobby screen.
func host_back_to_lobby(why: String = "") -> void:
	if mode == Mode.HOST and not _match_running:
		draft = null
		var peers := multiplayer.get_peers()
		for i in lobby.slots.size():
			var sl: Dictionary = lobby.slots[i]
			if sl["kind"] == "human" and int(sl["peer"]) != 1 and not peers.has(int(sl["peer"])):
				lobby.slots[i] = Lobby._slot("open")
		lobby.clear_ready()
		gallery = null
		_rpc_back_to_lobby.rpc(why)
		_broadcast_lobby()


signal back_to_lobby


@rpc("authority", "call_remote", "reliable")
func _rpc_back_to_lobby(why: String = "") -> void:
	draft = null
	gallery = null
	back_to_lobby.emit()
	if why != "":
		status.emit(Words.unpack(why))


# --- family draft ----------------------------------------------------------------

## Host and offline: everyone picks families, then the match starts.
func _begin_draft(settings: Dictionary) -> void:
	gallery = null
	_draft_settings = settings
	draft = Draft.new(catalog)
	draft.start(settings["seats"], int(settings["seed"]))
	_publish_draft()


func _publish_draft() -> void:
	if mode == Mode.HOST:
		_rpc_draft.rpc(draft.to_dict())
	draft_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _rpc_draft(d: Dictionary) -> void:
	if lobby.slot_of_peer(multiplayer.get_unique_id()) < 0:
		return   # connected, but without a seat
	gallery = null
	draft = Draft.new(catalog)
	draft.from_dict(d)
	draft_changed.emit()


## My seat in the running draft.
func draft_seat() -> int:
	return my_seat if mode == Mode.OFFLINE else lobby.slot_of_peer(multiplayer.get_unique_id())


## Pick a family; the host decides whether it is my turn.
func draft_pick(family: String) -> void:
	if draft == null:
		return
	if mode == Mode.CLIENT:
		_rpc_draft_pick.rpc_id(1, family)
	elif draft.pick(draft_seat(), family):
		_publish_draft()


@rpc("any_peer", "call_remote", "reliable")
func _rpc_draft_pick(family: String) -> void:
	# As with commands, the seat comes from the connection.
	if mode == Mode.HOST and draft != null and draft.pick(lobby.slot_of_peer(multiplayer.get_remote_sender_id()), family):
		_publish_draft()


func _step_draft(delta: float) -> void:
	var ms := roundi(delta * 1000.0)
	if mode == Mode.CLIENT:
		draft.tick_clock(ms)
		return
	if draft.advance(ms):
		_publish_draft()
	elif draft.finished():
		var settings := _draft_settings
		for s in settings["seats"]:
			if draft.picks.has(int(s["seat"])):
				s["families"] = draft.picks[int(s["seat"])]
		draft = null
		if mode == Mode.HOST:
			_launch(settings)
		else:
			_begin_host_match(settings, my_seat)


## My drawings for this match. In a draft nobody brings a family of their
## own, so only my Artist comes along.
func _art_to_show() -> Array:
	if not _settings.get("draft", false):
		return my_art
	return my_art.filter(func(a): return a["units"].has(Simulation.LEAD))


# --- lobby edits ---------------------------------------------------------------

## Host edits: each one clears ready states and goes out to every client.
func host_set_slot(slot: int, kind: String, difficulty: String = "") -> void:
	if mode == Mode.HOST and _lobby_open() and lobby.set_kind(slot, kind, difficulty):
		_broadcast_lobby()


func host_apply_preset(id: String) -> void:
	if mode == Mode.HOST and _lobby_open():
		lobby.apply_preset(id, 1, my_name)
		_broadcast_lobby()


func host_set_map(map_id: String) -> void:
	if mode == Mode.HOST and _lobby_open():
		lobby.set_map(map_id)
		_broadcast_lobby()


func host_set_draft(on: bool) -> void:
	if mode == Mode.HOST and _lobby_open():
		lobby.set_draft(on)
		_broadcast_lobby()


func host_set_time_limit(minutes: int) -> void:
	if mode == Mode.HOST and _lobby_open():
		lobby.set_time_limit(minutes)
		_broadcast_lobby()


func host_set_mode(wanted: String) -> void:
	if mode == Mode.HOST and _lobby_open():
		if not lobby.set_mode(wanted):
			status.emit(Words.t("Boss waves are for up to %d players.", lobby.per_team))
		_broadcast_lobby()


func host_set_waves(level: String, count: int) -> void:
	if mode == Mode.HOST and _lobby_open():
		lobby.set_waves(level, count)
		_broadcast_lobby()


func host_set_monsters(on: bool) -> void:
	if mode == Mode.HOST and _lobby_open():
		lobby.set_monsters(on)
		_broadcast_lobby()


## Any human: move to an open slot (the host applies it directly).
func request_move(slot: int) -> void:
	if mode == Mode.HOST:
		if _lobby_open() and lobby.move_human(1, slot):
			_broadcast_lobby()
	elif mode == Mode.CLIENT:
		_rpc_request_move.rpc_id(1, slot)


## Bring other families: applied at once to my own lobby, sent to the host
## when I am a guest. A running match keeps what it started with.
func set_loadout(families: Array) -> void:
	my_loadout = families.duplicate()
	_send_loadout()


## My family's stat points changed; they travel with the loadout.
func set_points(own_points: Dictionary) -> void:
	my_points = catalog.clean_points(own_points)
	_send_loadout()


## Another Artist skin; it travels with the loadout too.
func set_artist(skin: String) -> void:
	my_artist = skin
	_send_loadout()


func _send_loadout() -> void:
	if mode == Mode.CLIENT:
		if multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
			_rpc_set_loadout.rpc_id(1, my_loadout, my_points, my_artist)
	else:
		lobby.set_loadout(1 if mode == Mode.HOST else 0, my_loadout, my_points, my_artist)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_set_loadout(families: Array, own_points: Dictionary, artist: String) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if mode == Mode.HOST and _lobby_open() and lobby.slot_of_peer(sender) >= 0:
		lobby.set_loadout(sender, families, own_points, artist)


## My map skins and my vote for the next match.
func set_skins(owned: Array, vote: String) -> void:
	my_skins = owned.duplicate()
	my_skin_vote = vote
	if mode == Mode.CLIENT:
		if multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
			_rpc_set_skins.rpc_id(1, my_skins, my_skin_vote)
	else:
		lobby.set_skins(1 if mode == Mode.HOST else 0, my_skins, my_skin_vote)
		if mode == Mode.HOST and _lobby_open():
			_broadcast_lobby()


@rpc("any_peer", "call_remote", "reliable")
func _rpc_set_skins(owned: Array, vote: String) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if mode == Mode.HOST and _lobby_open() and lobby.slot_of_peer(sender) >= 0:
		lobby.set_skins(sender, owned, vote)
		_broadcast_lobby()


## My mastery levels; others see them as frames in the next match.
func set_mastery(levels: Dictionary) -> void:
	my_mastery = levels.duplicate()
	if mode == Mode.CLIENT:
		if multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
			_rpc_set_mastery.rpc_id(1, my_mastery)
	else:
		lobby.set_mastery(1 if mode == Mode.HOST else 0, my_mastery)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_set_mastery(levels: Dictionary) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if mode == Mode.HOST and lobby.slot_of_peer(sender) >= 0:
		lobby.set_mastery(sender, levels)


func request_ready_state(ready: bool) -> void:
	if mode == Mode.CLIENT:
		_rpc_request_ready.rpc_id(1, ready)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_move(slot: int) -> void:
	if mode == Mode.HOST and _lobby_open() and lobby.move_human(multiplayer.get_remote_sender_id(), slot):
		_broadcast_lobby()


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_ready(ready: bool) -> void:
	if mode == Mode.HOST and _lobby_open():
		lobby.set_ready(multiplayer.get_remote_sender_id(), ready)
		_broadcast_lobby()


func _begin_host_match(settings: Dictionary, seat_id: int) -> void:
	_seq = 0
	match_host = MatchHost.new(catalog, settings)
	my_seat = seat_id
	_match_running = true
	_wait_for_job()
	_done = []
	_inbox = []
	_accum = 0.0
	_seat_art = {}
	_art_peers = []
	gallery = null
	_settings = settings
	match_started.emit(settings, seat_id)
	for a in _art_to_show():
		_accept_art(seat_id, a["units"], a["names"], a["data"])
	snapshot.emit(match_host.sim.snapshot(), 1.0 / catalog.tps)


# --- player commands -----------------------------------------------------

## Called by the local UI. Goes through the same validation for everyone.
func send_command(cmd: Dictionary) -> void:
	_seq += 1
	var c := cmd.duplicate(true)
	c["seq"] = _seq
	if is_authority():
		if match_host != null:
			_inbox.append([my_seat, c])
	elif mode == Mode.CLIENT:
		_rpc_submit.rpc_id(1, c)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_submit(cmd: Dictionary) -> void:
	if mode != Mode.HOST or match_host == null:
		return
	var sender := multiplayer.get_remote_sender_id()
	if not _players.has(sender):
		return
	# The seat always comes from the connection, never from the message.
	_inbox.append([int(_players[sender]["seat"]), cmd])


# --- player drawings ---------------------------------------------------------
# Drawings travel on their own channel, so a slow line never holds back the
# match. A guest asks for them once its match is set up; every message names
# the match by its seed, so leftovers from the last match are ignored.

func _share_my_art() -> void:
	var match_id := int(_settings["seed"])
	_rpc_art_ready.rpc_id(1, match_id)
	for a in _art_to_show():
		art_received.emit(my_seat, a["units"], a["names"], a["data"])   # the host only passes on the others'
		_rpc_share_art.rpc_id(1, match_id, a["units"], a["names"], a["data"])


## Host: a guest is in the match and wants everyone's drawings.
@rpc("any_peer", "call_remote", "reliable", 1)
func _rpc_art_ready(match_id: int) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if mode != Mode.HOST or not _players.has(sender) or match_id != int(_settings.get("seed", -1)) or _art_peers.has(sender):
		return
	_art_peers.append(sender)
	for seat_id in _seat_art:
		if seat_id != int(_players[sender]["seat"]):
			for a in _seat_art[seat_id]:
				_rpc_seat_art.rpc_id(sender, match_id, seat_id, a["units"], a["names"], a["data"])


@rpc("any_peer", "call_remote", "reliable", 1)
func _rpc_share_art(match_id: int, units: Array, names: Array, data: PackedByteArray) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if mode == Mode.HOST and _players.has(sender) and match_id == int(_settings.get("seed", -1)):
		# As with commands, the seat comes from the connection.
		_accept_art(int(_players[sender]["seat"]), units, names, data)


## Host and offline: keep a seat's drawing, show it and pass it on.
func _accept_art(seat_id: int, units: Array, names: Array, data: PackedByteArray) -> void:
	var list: Array = _seat_art.get_or_add(seat_id, [])
	var bytes := data.size()
	for a in list:
		if a["data"] == data and a["units"] == units and a["names"] == names:
			return   # a rejoining player sends theirs again
		bytes += (a["data"] as PackedByteArray).size()
	if not _art_ok(units, names, data) or list.size() >= ART_MAX_DRAWINGS or bytes > ART_MAX_BYTES:
		return
	list.append({"units": units, "names": names, "data": data})
	art_received.emit(seat_id, units, names, data)
	for id in _art_peers:
		if _players.has(id) and int(_players[id]["seat"]) != seat_id:
			_rpc_seat_art.rpc_id(id, int(_settings["seed"]), seat_id, units, names, data)


## Drawings only ever show as creatures of the player-made family, or as the
## Artist of their seat.
func _art_ok(units: Array, names: Array, data: PackedByteArray) -> bool:
	var drawn: Array = [Simulation.LEAD]
	for l in catalog.drawn_lines():
		drawn.append_array(l["units"])
	return data.size() <= Drawing.MAX_BYTES and not units.is_empty() and units.size() <= drawn.size() \
		and units.all(func(u): return u is String and drawn.has(u)) and names.size() == units.size() \
		and names.all(func(n): return n is String and n.length() <= Drawing.NAME_MAX + 4 and not n.contains("\n"))


@rpc("authority", "call_remote", "reliable", 1)
func _rpc_seat_art(match_id: int, seat_id: int, units: Array, names: Array, data: PackedByteArray) -> void:
	if _replay != null and match_id == int(_settings.get("seed", -1)) and _art_ok(units, names, data):
		art_received.emit(seat_id, units, names, data)


# --- chat ---------------------------------------------------------------------
# One chat from the start of a match until the statistics page closes. Every
# line goes through the host, which names the writer by the connection. It
# has its own channel, so it never holds back the match.

const CHAT_MAX := 160
## At most this many lines from one player in this many milliseconds.
const CHAT_BURST := 5
const CHAT_WINDOW_MS := 6000
var _chat_times: Dictionary = {}   # seat -> times of the latest lines


## Send a line. False when I write too fast or there is nobody to write to.
func say(text: String, to_team: bool) -> bool:
	text = WordFilter.clean(text, CHAT_MAX)
	if text == "" or my_seat < 0 or _settings.is_empty() or not (mode == Mode.HOST or mode == Mode.CLIENT):
		return false
	if mode == Mode.HOST:
		return _pass_on(my_seat, text, to_team)
	if not _may_talk(my_seat):
		return false
	_rpc_say.rpc_id(1, text, to_team)
	return true


func _may_talk(seat_id: int) -> bool:
	var now := Time.get_ticks_msec()
	var times: Array = _chat_times.get(seat_id, []).filter(func(x): return now - x < CHAT_WINDOW_MS)
	_chat_times[seat_id] = times
	if times.size() >= CHAT_BURST:
		return false
	times.append(now)
	return true


@rpc("any_peer", "call_remote", "reliable", 2)
func _rpc_say(text: String, to_team: bool) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if mode == Mode.HOST and not _settings.is_empty() and _players.has(sender):
		_pass_on(int(_players[sender]["seat"]), WordFilter.clean(text, CHAT_MAX), to_team)


## Host: hand a line to everyone it is meant for.
func _pass_on(seat_id: int, text: String, to_team: bool) -> bool:
	if text == "" or not _may_talk(seat_id):
		return false
	for id in _players:
		var to := int(_players[id]["seat"])
		if to_team and seat_team(to) != seat_team(seat_id):
			continue
		if id == 1:
			chat.emit(seat_id, text, to_team)
		elif multiplayer.get_peers().has(id):
			_rpc_chat.rpc_id(id, seat_id, text, to_team)
	return true


@rpc("authority", "call_remote", "reliable", 2)
func _rpc_chat(seat_id: int, text: String, to_team: bool) -> void:
	if _replay != null and seat_team(seat_id) >= 0:
		chat.emit(seat_id, WordFilter.clean(text, CHAT_MAX), to_team)


## The team of a seat in this match, or -1.
func seat_team(seat_id: int) -> int:
	for s in _settings.get("seats", []):
		if int(s["seat"]) == seat_id:
			return int(s["team"])
	return -1


## What everyone did (src/sim/tally.gd), complete once the result is in. A
## guest reads its own replay, which has just been checked against the host.
func match_tally() -> RefCounted:
	_wait_for_job()
	if is_authority():
		return match_host.sim.tally if match_host != null else null
	return _replay.tally if _replay != null else null


# --- the Gallery of Shame -------------------------------------------------------
# After the result the host hangs the players' drawings and collects votes
# for the best and the worst, until everyone is through or time is up.
# Everybody already has the drawings, so only seats and unit ids travel.

## The vote of the match that just ended, or null. A guest's holds only its
## own votes.
var gallery: RefCounted = null
## Seconds left to vote; 0 once the votes are counted.
var gallery_left := 0.0


## Host and offline.
func _open_gallery() -> void:
	if _settings.get("tutorial", false):
		return
	var numbers: Dictionary = catalog.progression["gallery"]
	var pieces: Array = ArtVote.hang(_seat_art, match_tally(), numbers["most_drawings"], Simulation.LEAD)
	if pieces.is_empty():
		return
	var voters: Array = [my_seat] if mode == Mode.OFFLINE else _players.values().map(func(p): return int(p["seat"]))
	gallery = ArtVote.new(pieces, voters)
	gallery_left = numbers["vote_seconds"]
	if mode == Mode.HOST:
		_rpc_gallery.rpc(int(_settings["seed"]), pieces, gallery_left)
	else:
		_bots_vote()
	gallery_opened.emit()


## Alone against bots, the bots are the critics. They have no taste.
func _bots_vote() -> void:
	for s in _settings["seats"]:
		var seat_id := int(s["seat"])
		if seat_id == my_seat:
			continue
		gallery.voters.append(seat_id)
		for kind in ArtVote.KINDS:
			gallery.cast(seat_id, kind, randi() % gallery.pieces.size())
		gallery.leave(seat_id)


## Vote for a piece as "best" or "worst". False when that isn't allowed.
func vote_art(kind: String, piece: int) -> bool:
	if gallery == null or gallery_left <= 0.0 or not gallery.cast(my_seat, kind, piece):
		return false
	if mode == Mode.CLIENT:
		_rpc_vote_art.rpc_id(1, int(_settings["seed"]), kind, piece)
	else:
		_count_votes()
	return true


## I am through; nobody needs to wait for me.
func finish_voting() -> void:
	if gallery == null or gallery_left <= 0.0:
		return
	if mode == Mode.CLIENT:
		_rpc_vote_art.rpc_id(1, int(_settings["seed"]), "done", -1)
	else:
		gallery.finish(my_seat)
		_count_votes()


@rpc("any_peer", "call_remote", "reliable")
func _rpc_vote_art(match_id: int, kind: String, piece: int) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if mode != Mode.HOST or gallery == null or gallery_left <= 0.0 or not _players.has(sender) or match_id != int(_settings["seed"]):
		return
	# As with commands, the seat comes from the connection.
	var seat_id := int(_players[sender]["seat"])
	if kind == "done":
		gallery.finish(seat_id)
	else:
		gallery.cast(seat_id, kind, piece)
	_count_votes()


## Host and offline: close once everyone is through, or tell how many are.
func _count_votes() -> void:
	var through: int = gallery.through()
	if through >= gallery.voters.size():
		_close_gallery()
		return
	if mode == Mode.HOST:
		_rpc_gallery_voted.rpc(through, gallery.voters.size())
	gallery_voted.emit(through, gallery.voters.size())


func _close_gallery() -> void:
	gallery_left = 0.0
	var best: Array = gallery.count("best")
	var worst: Array = gallery.count("worst")
	if mode == Mode.HOST:
		_rpc_gallery_closed.rpc(best, worst)
	gallery_closed.emit(best, worst)


func _tick_gallery(delta: float) -> void:
	if gallery == null or gallery_left <= 0.0:
		return
	gallery_left -= delta
	if gallery_left <= 0.0:
		if mode == Mode.CLIENT:
			gallery_left = 0.01   # the host closes it
		else:
			_close_gallery()


@rpc("authority", "call_remote", "reliable")
func _rpc_gallery(match_id: int, pieces: Array, seconds: float) -> void:
	if _replay == null or match_id != int(_settings.get("seed", -1)) or pieces.is_empty() \
			or not pieces.all(func(p): return p is Dictionary and p.get("seat") is int and p.get("unit") is String):
		return
	gallery = ArtVote.new(pieces, [my_seat])
	gallery_left = seconds
	gallery_opened.emit()


@rpc("authority", "call_remote", "reliable")
func _rpc_gallery_voted(through: int, voters: int) -> void:
	if gallery != null:
		gallery_voted.emit(through, voters)


@rpc("authority", "call_remote", "reliable")
func _rpc_gallery_closed(best: Array, worst: Array) -> void:
	if gallery != null and [best, worst].all(func(c): return c.size() == gallery.pieces.size() and c.all(func(n): return n is int)):
		gallery_left = 0.0
		gallery_closed.emit(best, worst)


# --- host loop -------------------------------------------------------------

## Most missed ticks one job makes up for at normal speed, and how far (in
## seconds) a computer may fall behind before the match slows down instead.
const CATCH_UP_TICKS := 4
const MAX_BEHIND_S := 2.0


func _process(delta: float) -> void:
	_tick_gallery(delta)
	if draft != null:
		_step_draft(delta)
	if mode == Mode.CLIENT:
		_step_replay()
		return
	if not is_authority() or match_host == null or not _match_running:
		return
	if paused and mode == Mode.OFFLINE:
		return
	var tick_len: float = 1.0 / catalog.tps
	_accum = minf(_accum + delta * sim_speed, MAX_BEHIND_S * sim_speed)
	if not _job_finished():
		return
	_publish_done()
	# A late frame processes every missed tick in order (GDD 22).
	var ticks := mini(int(_accum / tick_len), CATCH_UP_TICKS if sim_speed == 1 else 20 * sim_speed)
	if ticks <= 0 or not _match_running or match_host == null:
		return
	_accum -= ticks * tick_len
	for order in _inbox:
		match_host.submit(order[0], order[1])
	_inbox = []
	_job = WorkerThreadPool.add_task(_run_ticks.bind(match_host, ticks, mode == Mode.HOST, sim_speed > 1), true, "match ticks")


func _job_finished() -> bool:
	if _job != -1:
		if not WorkerThreadPool.is_task_completed(_job):
			return false
		_wait_for_job()
	return true


## After this the simulation is ours until the next job starts.
func _wait_for_job() -> void:
	if _job != -1:
		WorkerThreadPool.wait_for_task_completion(_job)
		_job = -1


## Host: everything simulated so far is out, and the simulation is ours.
func _catch_up() -> void:
	_wait_for_job()
	_publish_done()


## On the worker thread: simulate, and prepare all that is heavy to make.
func _run_ticks(running: RefCounted, ticks: int, online: bool, show_all: bool) -> void:
	var sim: RefCounted = running.sim
	for k in ticks:
		var out: Dictionary = running.step()
		var t: int = out["tick"]
		var over: bool = sim.is_over()
		out["over"] = over
		if show_all or over or k == ticks - 1:
			out["state"] = sim.snapshot()
		if online and (t % SNAPSHOT_EVERY_TICKS == 0 or over):
			out["packed"] = _pack(sim.state)
		if over or (online and t % CHECKPOINT_EVERY_TICKS == 0):
			out["hash"] = sim.state_hash()
		_done.append(out)
		if over:
			return


## Host: show and send what the last job simulated, tick by tick.
func _publish_done() -> void:
	var list := _done
	_done = []
	for out in list:
		if match_host == null:
			return   # somebody left on the way
		_publish(out)


func _publish(out: Dictionary) -> void:
	var t: int = out["tick"]
	var over: bool = out["over"]
	var notable: Array = out["events"].filter(func(e): return PUBLISHED_EVENTS.has(e["type"]))
	for e in notable:
		if e["type"] == "takeover":
			print("[takeover] seat %d tick %d" % [int(e["seat"]), int(e["tick"])])
	var visual: Array = out["events"].filter(func(e): return VISUAL_EVENTS.has(e["type"]))
	events.emit(notable + visual)
	if out.has("state"):
		snapshot.emit(out["state"], 1.0 / catalog.tps)
	if mode == Mode.HOST:
		if not out["commands"].is_empty():
			_rpc_commands.rpc(out["commands"])
		if not notable.is_empty():
			_rpc_events.rpc(notable)
		_visual_batch.append_array(visual)
		if out.has("packed"):
			_rpc_snapshot.rpc(out["packed"][0], out["packed"][1])
			if not _visual_batch.is_empty():
				_rpc_visuals.rpc(_visual_batch.slice(0, VISUAL_BATCH_MAX))
			_visual_batch = []
		if t % CHECKPOINT_EVERY_TICKS == 0 and out.has("hash"):
			_rpc_checkpoint.rpc(t, out["hash"])
	if over and mode != Mode.NONE:
		_match_running = false
		var final: Dictionary = out["state"]["result"]
		if mode == Mode.HOST:
			_rpc_result.rpc(final, out["hash"])
		result.emit(final, out["hash"], true)
		if mode != Mode.NONE and not _match_running:
			_open_gallery()


# --- lobby -------------------------------------------------------------------

func _on_peer_connected(id: int) -> void:
	if mode == Mode.HOST:
		status.emit(Words.t("Peer %d connected, waiting for hello.", id))


func _on_peer_disconnected(id: int) -> void:
	if mode != Mode.HOST:
		return
	if _match_running:
		_catch_up()
	if _match_running:
		if _players.has(id):
			var p: Dictionary = _players[id]
			_players.erase(id)
			_art_peers.erase(id)
			match_host.seat_dropped(int(p["seat"]))
			var secs: int = int(catalog.economy["takeover_ticks"]) / catalog.tps
			status.emit(Words.t("%s disconnected. Income and production continue; a bot takes the seat in %d s unless they rejoin.", [p["name"], secs]))
			print("[drop] seat %d tick %d" % [int(p["seat"]), match_host.sim.current_tick()])
		return
	if gallery != null and gallery_left > 0.0 and _players.has(id):
		gallery.leave(int(_players[id]["seat"]))
		_count_votes()
	var i: int = lobby.slot_of_peer(id)
	if i >= 0:
		var why: String = Words.pack("%s left, so the draft was called off." if draft != null else "%s left the lobby.", [lobby.slots[i]["name"]])
		status.emit(Words.unpack(why))
		lobby.remove_peer(id)
		if draft != null:
			host_back_to_lobby(why)
			draft_changed.emit()
		else:
			_broadcast_lobby()


@rpc("any_peer", "call_remote", "reliable")
func _rpc_hello(player_name: String, catalog_version: String, token: String = "", loadout: Array = [], own_points: Dictionary = {}, artist: String = "") -> void:
	if mode != Mode.HOST:
		return
	player_name = WordFilter.clean_name(player_name)
	var sender := multiplayer.get_remote_sender_id()
	if catalog_version != catalog.version:
		_rpc_refused.rpc_id(sender, Words.pack("Rules version mismatch (host %s, you %s). Use the same build.", [catalog.version, catalog_version]))
		_kick_later(sender)
		return
	if _match_running:
		_catch_up()
	if _match_running:
		var seat_id := _seat_for_token(token)
		if seat_id >= 0:
			_rejoin(sender, player_name, seat_id)
			return
		_rpc_refused.rpc_id(sender, Words.pack("That match is already running."))
		_kick_later(sender)
		return
	if draft != null:
		_rpc_refused.rpc_id(sender, Words.pack("They are picking families for a match right now."))
		_kick_later(sender)
		return
	var slot: int = lobby.seat_human(sender, player_name)
	if slot < 0:
		_rpc_refused.rpc_id(sender, Words.pack("No open seat. Ask the host to open one."))
		_kick_later(sender)
		return
	lobby.set_loadout(sender, loadout, own_points, artist)
	status.emit(Words.t("%s joined team %d.", [player_name, lobby.team_of(slot) + 1]))
	_broadcast_lobby()


## A dropped seat whose token matches, or -1. A connected seat can't be
## taken over by a copied token.
func _seat_for_token(token: String) -> int:
	if token == "":
		return -1
	for seat_id in _tokens:
		if _tokens[seat_id] == token and match_host.dropped.has(seat_id):
			return int(seat_id)
	return -1


## Hand a reconnecting human their seat back: the takeover bot stops, and
## the client rebuilds the match from the full command log (GDD 20).
func _rejoin(peer_id: int, player_name: String, seat_id: int) -> void:
	match_host.seat_returned(seat_id)
	_players[peer_id] = {"name": player_name, "seat": seat_id}
	var sim: RefCounted = match_host.sim
	_rpc_rejoin.rpc_id(peer_id, _settings, seat_id, _tokens[seat_id], sim.command_log, sim.current_tick())
	var packed := _pack(sim.state)
	_rpc_snapshot.rpc_id(peer_id, packed[0], packed[1])
	status.emit(Words.t("%s rejoined and reclaimed their seat.", player_name))
	print("[rejoin] seat %d tick %d" % [seat_id, sim.current_tick()])


@rpc("authority", "call_remote", "reliable")
func _rpc_rejoin(settings: Dictionary, seat_id: int, token: String, log: Array, tick: int) -> void:
	_save_token(token)
	my_seat = seat_id
	_wait_for_job()
	_inbox = []
	_replay = Simulation.new(catalog, settings)
	for e in log:
		_replay.queue_at(int(e["tick"]), e["cmd"])
	# The replay catches up in the background; the picture comes from the
	# host's snapshots, and the first one tells where my orders left off.
	_checks = [{"until": tick}]
	_seq = -1
	_last_snapshot_tick = -1
	_result_in = false
	_settings = settings
	match_started.emit(settings, seat_id)
	_share_my_art()
	status.emit(Words.t("Rejoined the match."))


func _save_token(token: String) -> void:
	var f := FileAccess.open(TOKEN_FILE, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"address": _join_address, "port": _join_port, "token": token}))


func _saved_token() -> String:
	var d = JSON.parse_string(FileAccess.get_file_as_string(TOKEN_FILE))
	if typeof(d) == TYPE_DICTIONARY and str(d.get("address", "")) == _join_address and int(d.get("port", 0)) == _join_port:
		return str(d.get("token", ""))
	return ""


func _kick_later(peer_id: int) -> void:
	await get_tree().create_timer(0.5).timeout
	if mode == Mode.HOST and multiplayer.get_peers().has(peer_id):
		multiplayer.multiplayer_peer.disconnect_peer(peer_id)


func _broadcast_lobby() -> void:
	var d: Dictionary = lobby.to_dict()
	lobby_changed.emit(d)
	if mode == Mode.HOST:
		_rpc_lobby.rpc(d)


@rpc("authority", "call_remote", "reliable")
func _rpc_lobby(d: Dictionary) -> void:
	lobby.from_dict(d)
	lobby_changed.emit(d)


@rpc("authority", "call_remote", "reliable")
func _rpc_refused(reason: String) -> void:
	status.emit(Words.unpack(reason))


func _on_connected_to_server() -> void:
	status.emit(Words.t("Connected. Waiting for the host to start."))
	_rpc_hello.rpc_id(1, my_name, catalog.version, _saved_token(), my_loadout, my_points, my_artist)
	_rpc_set_skins.rpc_id(1, my_skins, my_skin_vote)
	_rpc_set_mastery.rpc_id(1, my_mastery)


func _on_connection_failed() -> void:
	status.emit(Words.t("Connection failed. Check the address and port, and that the host's UDP port is reachable."))
	_reset()


func _on_server_disconnected() -> void:
	var was_running := _replay != null
	# The host may leave right after the match: a slower guest that already
	# has the result still finishes its replay, so the match counts for it.
	while _replay != null and _result_in and (_job != -1 or not _done.is_empty() or not _checks.is_empty()):
		_wait_for_job()
		_step_replay()
	var finished := _result_in
	_reset()
	session_ended.emit(Words.t("The match is over and the host left.") if finished else Words.t("The host left. The session has ended with no winner.") if was_running else Words.t("Disconnected from host."))


# --- client side of a running match ------------------------------------------

@rpc("authority", "call_remote", "reliable")
func _rpc_match_start(settings: Dictionary, seat_id: int, token: String = "") -> void:
	_save_token(token)
	_seq = 0
	my_seat = seat_id
	_wait_for_job()
	_inbox = []
	_checks = []
	draft = null
	_replay = Simulation.new(catalog, settings)
	_last_snapshot_tick = -1
	_result_in = false
	gallery = null
	_settings = settings
	match_started.emit(settings, seat_id)
	_share_my_art()


@rpc("authority", "call_remote", "reliable")
func _rpc_commands(entries: Array) -> void:
	if _replay == null:
		return
	_inbox.append_array(entries)


@rpc("authority", "call_remote", "reliable")
func _rpc_events(list: Array) -> void:
	if _replay == null:
		return   # connected, but not part of the running match
	events.emit(list)


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_visuals(list: Array) -> void:
	if _replay == null:
		return
	events.emit(list)


## Snapshots travel as zstd-compressed bytes: a 4v4 battle's state is
## ~20x smaller that way, a few UDP fragments instead of hundreds.
const SNAPSHOT_MAX_BYTES := 64 << 20


## What the picture needs of every troop. These travel as one column per key,
## which packs far tighter than troop by troop. Whatever else a troop carries
## (effects, a hero's mana) travels beside them in "rest", by the troop's
## index, except the simulation's own notes: a guest has those in its replay.
const UNIT_NUMBERS := ["id", "team", "seat", "birth_tier", "pos", "lat", "hp", "max_hp"]
const UNIT_NOTES := ["producer", "launch_tick", "ready_tick", "stuck", "idle_from", "veer", "inside", "wander", "detour", "joining", "skill_ready", "cast_ready", "stun_immune", "xp_part", "ends", "save_ready", "tempest"]


static func to_columns(state: Dictionary) -> Dictionary:
	var out := state.duplicate()   # shallow: the troops are replaced, the rest only read
	var units: Array = state["units"]
	var n := units.size()
	var cols := {"n": n, "rest": {}}
	for key in UNIT_NUMBERS:
		var col := PackedInt32Array()
		col.resize(n)
		for i in n:
			col[i] = units[i][key]
		if key == "id":   # counted from the troop before: small numbers
			for i in range(n - 1, 0, -1):
				col[i] -= col[i - 1]
		cols[key] = col
	var kinds: Array = []
	var kind_no := {}
	var unit_col := PackedInt32Array()
	unit_col.resize(n)
	var packed := {"unit": true}
	for key in UNIT_NUMBERS + UNIT_NOTES:
		packed[key] = true
	for i in n:
		var u: Dictionary = units[i]
		var kind: String = u["unit"]
		if not kind_no.has(kind):
			kind_no[kind] = kinds.size()
			kinds.append(kind)
		unit_col[i] = kind_no[kind]
		var more := {}
		for key in u:
			if not packed.has(key):
				more[key] = u[key]
		if not more.is_empty():
			cols["rest"][i] = more
	cols["kinds"] = kinds
	cols["unit"] = unit_col
	out["units"] = cols
	return out


## The state as it was, or {} when it makes no sense (it came over the net).
static func from_columns(state: Dictionary) -> Dictionary:
	var cols = state.get("units")
	if not cols is Dictionary or not cols.get("n") is int or not cols.get("rest") is Dictionary or not cols.get("kinds") is Array:
		return {}
	var n: int = cols["n"]
	for key in UNIT_NUMBERS + ["unit"]:
		if not cols.get(key) is PackedInt32Array or cols[key].size() != n:
			return {}
	var kinds: Array = cols["kinds"]
	var units: Array = []
	units.resize(n)
	for i in n:
		var kind: int = cols["unit"][i]
		if kind < 0 or kind >= kinds.size():
			return {}
		units[i] = {"unit": kinds[kind]}
	for key in UNIT_NUMBERS:
		var col: PackedInt32Array = cols[key]
		var last := 0
		for i in n:
			last = col[i] + (last if key == "id" else 0)
			units[i][key] = last
	for i in cols["rest"]:
		if not i is int or i < 0 or i >= n or not cols["rest"][i] is Dictionary:
			return {}
		units[i].merge(cols["rest"][i])
	state["units"] = units
	return state


static func _pack(state: Dictionary) -> Array:
	var raw := var_to_bytes(to_columns(state))
	return [raw.compress(FileAccess.COMPRESSION_ZSTD), raw.size()]


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_snapshot(data: PackedByteArray, size: int) -> void:
	if _replay == null or size <= 0 or size > SNAPSHOT_MAX_BYTES:
		return
	var raw := data.decompress(size, FileAccess.COMPRESSION_ZSTD)
	if raw.size() != size:
		return
	var state = bytes_to_var(raw)   # never objects: bytes_to_var refuses them
	if typeof(state) != TYPE_DICTIONARY:
		return
	state = from_columns(state)
	if state.is_empty():
		return
	var t := int(state.get("tick", 0))
	if t <= _last_snapshot_tick:
		return  # stale
	_last_snapshot_tick = t
	if _seq < 0:
		for s in state["seats"]:
			if int(s["seat"]) == my_seat:
				_seq = int(s["last_seq"])
	snapshot.emit(state, float(SNAPSHOT_EVERY_TICKS) / catalog.tps)


@rpc("authority", "call_remote", "reliable")
func _rpc_checkpoint(tick: int, host_hash: String) -> void:
	if _replay == null:
		return
	_checks.append({"until": tick + 1, "tick": tick, "hash": host_hash})


@rpc("authority", "call_remote", "reliable")
func _rpc_result(host_result: Dictionary, host_hash: String) -> void:
	if _replay == null:
		return
	_result_in = true
	_checks.append({"until": int(host_result.get("tick", 0)) + 1, "result": host_result, "hash": host_hash})


## Client: report the check the last job made and start the next one.
func _step_replay() -> void:
	if _replay == null or not _job_finished():
		return
	var made := _done
	_done = []
	for c in made:
		if c.has("result"):
			var same: bool = c["mine"] == c["hash"] and _replay.state["result"] == c["result"]
			# The last snapshot may have got lost: end on my replay's picture.
			if same and _last_snapshot_tick < int(_replay.state["tick"]):
				_last_snapshot_tick = int(_replay.state["tick"])
				snapshot.emit(_replay.snapshot(), 1.0 / catalog.tps)
			result.emit(c["result"], c["mine"], same)
		elif c.has("hash"):
			verified.emit(c["tick"], c["mine"] == c["hash"], c["mine"])
	if _checks.is_empty() or _replay == null:
		return
	# Orders reach us before the check that covers them, on the same channel.
	for e in _inbox:
		_replay.queue_at(int(e["tick"]), e["cmd"])
	_inbox = []
	_job = WorkerThreadPool.add_task(_run_check.bind(_replay, _checks.pop_front()), false, "match check")


## On the worker thread.
func _run_check(replay: RefCounted, check: Dictionary) -> void:
	replay.run_until(check["until"])
	if check.has("hash"):
		check["mine"] = replay.state_hash()
	_done.append(check)
