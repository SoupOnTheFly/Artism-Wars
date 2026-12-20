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
extends Node

const Catalog := preload("res://src/sim/catalog.gd")
const Simulation := preload("res://src/sim/simulation.gd")
const MatchHost := preload("res://src/sim/match_host.gd")

signal lobby_changed(players: Array)
signal status(text: String)
signal match_started(settings: Dictionary, my_seat: int)
signal snapshot(state: Dictionary, interval: float)
signal events(list: Array)
signal verified(tick: int, matches: bool, hash: String)
signal result(result: Dictionary, hash: String, matches: bool)
signal session_ended(reason: String)

enum Mode { NONE, OFFLINE, HOST, CLIENT }

const DEFAULT_PORT := 7777
const MAX_CLIENTS := 7
const SNAPSHOT_EVERY_TICKS := 2      # 10 per second
const CHECKPOINT_EVERY_TICKS := 20   # once per second
const PUBLISHED_EVENTS := ["built", "build_started", "launch", "rejected", "death", "result"]

var catalog: RefCounted
var mode: int = Mode.NONE
var my_seat: int = -1
var my_name: String = "Player"
## Host-only speed multiplier for automated smoke tests. 1 in normal play.
var sim_speed: int = 1

# Host state
var match_host: RefCounted
var _accum: float = 0.0
var _players: Dictionary = {}   # peer_id -> {name, seat}
var _match_running := false

# Client state
var _replay: RefCounted
var _last_snapshot_tick := -1
var _seq := 0


func _ready() -> void:
	catalog = Catalog.load_default()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


# --- starting a session ----------------------------------------------------

func start_offline(settings: Dictionary, seat_id: int) -> void:
	_reset()
	mode = Mode.OFFLINE
	_begin_host_match(settings, seat_id)


func host(port: int, player_name: String) -> Error:
	_reset()
	my_name = player_name
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_CLIENTS)
	if err != OK:
		status.emit("Could not host on UDP port %d (error %d). Is the port already in use?" % [port, err])
		return err
	multiplayer.multiplayer_peer = peer
	mode = Mode.HOST
	_players = {1: {"name": player_name, "seat": 0}}
	status.emit("Hosting on UDP port %d. Friends join with your address and this port." % port)
	_broadcast_lobby()
	return OK


func join(address: String, port: int, player_name: String) -> Error:
	_reset()
	my_name = player_name
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, port)
	if err != OK:
		status.emit("Could not start a connection to %s:%d (error %d)." % [address, port, err])
		return err
	multiplayer.multiplayer_peer = peer
	mode = Mode.CLIENT
	status.emit("Connecting to %s:%d..." % [address, port])
	return OK


func leave() -> void:
	_reset()


func _reset() -> void:
	if multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	mode = Mode.NONE
	match_host = null
	_replay = null
	_players = {}
	_match_running = false
	_accum = 0.0
	_seq = 0
	my_seat = -1
	_last_snapshot_tick = -1


func is_authority() -> bool:
	return mode == Mode.HOST or mode == Mode.OFFLINE


func players() -> Array:
	var out: Array = []
	var ids := _players.keys()
	ids.sort()
	for id in ids:
		out.append(_players[id])
	return out


## Host: true once every human seat is filled (Stage 1 needs two humans).
func can_start() -> bool:
	return mode == Mode.HOST and _players.size() == 2 and not _match_running


func host_start_match(time_limit_minutes: int, seed: int = 0, map_id: String = "straight") -> void:
	if not can_start():
		return
	var seats: Array = []
	for id in _players.keys():
		var p: Dictionary = _players[id]
		seats.append({"seat": p["seat"], "team": p["seat"], "kind": "human", "name": p["name"]})
	seats.sort_custom(func(a, b): return a["seat"] < b["seat"])
	if seed == 0:
		seed = randi() & 0x7fffffff
	if not catalog.maps.has(map_id):
		map_id = "straight"
	var settings := MatchHost.make_settings(seed, seats, time_limit_minutes, map_id)
	for id in _players.keys():
		if id != 1:
			_rpc_match_start.rpc_id(id, settings, _players[id]["seat"])
	_begin_host_match(settings, 0)


func _begin_host_match(settings: Dictionary, seat_id: int) -> void:
	match_host = MatchHost.new(catalog, settings)
	my_seat = seat_id
	_match_running = true
	_accum = 0.0
	match_started.emit(settings, seat_id)
	snapshot.emit(match_host.sim.snapshot(), 1.0 / catalog.tps)


# --- player commands -----------------------------------------------------

## Called by the local UI. Goes through the same validation for everyone.
func send_command(cmd: Dictionary) -> void:
	_seq += 1
	var c := cmd.duplicate(true)
	c["seq"] = _seq
	if is_authority():
		if match_host != null:
			match_host.submit(my_seat, c)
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
	match_host.submit(int(_players[sender]["seat"]), cmd)


# --- host loop -------------------------------------------------------------

func _process(delta: float) -> void:
	if not is_authority() or match_host == null or not _match_running:
		return
	var tick_len: float = 1.0 / catalog.tps
	_accum += delta * sim_speed
	# A late frame processes every missed tick in order (GDD 22).
	var budget := 20 * sim_speed
	while _accum >= tick_len and budget > 0 and _match_running:
		_accum -= tick_len
		budget -= 1
		_host_step()


func _host_step() -> void:
	var out: Dictionary = match_host.step()
	var t: int = out["tick"]
	var sim: RefCounted = match_host.sim
	var notable: Array = out["events"].filter(func(e): return PUBLISHED_EVENTS.has(e["type"]))
	var attacks: Array = out["events"].filter(func(e): return e["type"].begins_with("attack"))
	events.emit(notable + attacks)
	snapshot.emit(sim.snapshot(), 1.0 / catalog.tps)
	if mode == Mode.HOST:
		if not out["commands"].is_empty():
			_rpc_commands.rpc(out["commands"])
		if not notable.is_empty():
			_rpc_events.rpc(notable)
		if t % SNAPSHOT_EVERY_TICKS == 0 or sim.is_over():
			_rpc_snapshot.rpc(sim.snapshot())
		if t % CHECKPOINT_EVERY_TICKS == 0:
			_rpc_checkpoint.rpc(t, sim.state_hash())
	if sim.is_over():
		_match_running = false
		var h: String = sim.state_hash()
		if mode == Mode.HOST:
			_rpc_result.rpc(sim.state["result"], h)
		result.emit(sim.state["result"], h, true)


# --- lobby -------------------------------------------------------------------

func _on_peer_connected(id: int) -> void:
	if mode == Mode.HOST:
		status.emit("Peer %d connected, waiting for hello." % id)


func _on_peer_disconnected(id: int) -> void:
	if mode != Mode.HOST:
		return
	if _players.has(id):
		var p: Dictionary = _players[id]
		_players.erase(id)
		status.emit("%s left. Their income and production continue." % p["name"])
		_broadcast_lobby()


@rpc("any_peer", "call_remote", "reliable")
func _rpc_hello(player_name: String, catalog_version: String) -> void:
	if mode != Mode.HOST:
		return
	var sender := multiplayer.get_remote_sender_id()
	if catalog_version != catalog.version:
		_rpc_refused.rpc_id(sender, "Rules version mismatch (host %s, you %s). Use the same build." % [catalog.version, catalog_version])
		_kick_later(sender)
		return
	if _match_running or _players.size() >= 2:
		_rpc_refused.rpc_id(sender, "This Stage 1 match is full or already running.")
		_kick_later(sender)
		return
	_players[sender] = {"name": player_name.substr(0, 24), "seat": 1}
	status.emit("%s joined on the Blue side." % player_name)
	_broadcast_lobby()


func _kick_later(peer_id: int) -> void:
	await get_tree().create_timer(0.5).timeout
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer and mode == Mode.HOST:
		(multiplayer.multiplayer_peer as ENetMultiplayerPeer).disconnect_peer(peer_id)


func _broadcast_lobby() -> void:
	var list := players()
	lobby_changed.emit(list)
	if mode == Mode.HOST:
		_rpc_lobby.rpc(list)


@rpc("authority", "call_remote", "reliable")
func _rpc_lobby(list: Array) -> void:
	lobby_changed.emit(list)


@rpc("authority", "call_remote", "reliable")
func _rpc_refused(reason: String) -> void:
	status.emit(reason)


func _on_connected_to_server() -> void:
	status.emit("Connected. Waiting for the host to start.")
	_rpc_hello.rpc_id(1, my_name, catalog.version)


func _on_connection_failed() -> void:
	status.emit("Connection failed. Check the address and port, and that the host's UDP port is reachable.")
	_reset()


func _on_server_disconnected() -> void:
	var was_running := _replay != null
	_reset()
	session_ended.emit("The host left. The session has ended with no winner." if was_running else "Disconnected from host.")


# --- client side of a running match ------------------------------------------

@rpc("authority", "call_remote", "reliable")
func _rpc_match_start(settings: Dictionary, seat_id: int) -> void:
	my_seat = seat_id
	_replay = Simulation.new(catalog, settings)
	_last_snapshot_tick = -1
	match_started.emit(settings, seat_id)


@rpc("authority", "call_remote", "reliable")
func _rpc_commands(entries: Array) -> void:
	if _replay == null:
		return
	for e in entries:
		_replay.queue_at(int(e["tick"]), e["cmd"])


@rpc("authority", "call_remote", "reliable")
func _rpc_events(list: Array) -> void:
	events.emit(list)


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_snapshot(state: Dictionary) -> void:
	var t := int(state.get("tick", 0))
	if t <= _last_snapshot_tick:
		return  # stale
	_last_snapshot_tick = t
	snapshot.emit(state, float(SNAPSHOT_EVERY_TICKS) / catalog.tps)


@rpc("authority", "call_remote", "reliable")
func _rpc_checkpoint(tick: int, host_hash: String) -> void:
	if _replay == null:
		return
	_replay.run_until(tick + 1)
	var mine: String = _replay.state_hash()
	verified.emit(tick, mine == host_hash, mine)


@rpc("authority", "call_remote", "reliable")
func _rpc_result(host_result: Dictionary, host_hash: String) -> void:
	if _replay == null:
		return
	_replay.run_until(int(host_result.get("tick", 0)) + 1)
	var mine: String = _replay.state_hash()
	var same: bool = mine == host_hash and _replay.state["result"] == host_result
	result.emit(host_result, mine, same)
