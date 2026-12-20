## Entry scene: lobby (Singleplayer / Host / Join), the match HUD and the
## result screen. All match logic lives in the simulation and NetSession;
## this script only turns input into commands and state into widgets.
##
## Automation flags (after `--` on the Godot command line), used by
## tools/net_smoke.sh and handy for local testing:
##   --offline | --host | --join=ADDRESS   start without the lobby
##   --port=7777 --name=NAME --time-limit=MINUTES --sim-speed=N (host only)
##   --auto-tents=N   buy Army Tents on free plots until N are owned
##   --quit-on-result print a RESULT line and exit when the match ends
##   --screenshot=PATH --screenshot-at=SECONDS   save the window and exit
extends Control

const NetSession := preload("res://src/net/net_session.gd")
const MatchHost := preload("res://src/sim/match_host.gd")
const Presentation := preload("res://src/ui/presentation.gd")
const GameView := preload("res://src/ui/game_view.gd")

const TIME_PRESETS := [0, 10, 15, 20, 30]

var net: Node
var presentation: RefCounted
var view: Node2D
var state: Dictionary = {}
var settings: Dictionary = {}

# Lobby widgets
var lobby: PanelContainer
var lobby_layer: CanvasLayer
var name_edit: LineEdit
var address_edit: LineEdit
var port_spin: SpinBox
var limit_option: OptionButton
var custom_limit: SpinBox
var start_button: Button
var players_label: Label
var lobby_status: Label

# HUD widgets
var hud: CanvasLayer
var top_label: Label
var sync_label: Label
var build_button: Button
var info_label: Label
var result_panel: PanelContainer
var result_label: Label

# Automation
var args: Dictionary = {}
var _auto_timer: float = 0.0
var _mismatches := 0
var _checkpoints := 0
var _shot_timer := 0.0
var _shot_taken := false


func _ready() -> void:
	presentation = Presentation.load_default()
	net = NetSession.new()
	net.name = "Net"
	add_child(net)
	if not net.catalog.is_valid():
		push_error("Rule catalog is invalid:\n" + "\n".join(net.catalog.errors))
	view = GameView.new()
	view.visible = false
	add_child(view)
	view.plot_selected.connect(func(_p): _refresh_hud())
	_build_lobby()
	_build_hud()
	net.status.connect(_on_status)
	net.lobby_changed.connect(_on_lobby_changed)
	net.match_started.connect(_on_match_started)
	net.snapshot.connect(_on_snapshot)
	net.events.connect(_on_events)
	net.verified.connect(_on_verified)
	net.result.connect(_on_result)
	net.session_ended.connect(_on_session_ended)
	_parse_args()
	_auto_start()


# --- lobby ---------------------------------------------------------------------

func _build_lobby() -> void:
	# The lobby sits on its own canvas layer so the match camera never moves it.
	lobby_layer = CanvasLayer.new()
	add_child(lobby_layer)
	var layer := lobby_layer
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(center)
	lobby = PanelContainer.new()
	lobby.custom_minimum_size = Vector2(520, 0)
	center.add_child(lobby)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	lobby.add_child(box)
	var title := Label.new()
	title.text = presentation.title()
	title.add_theme_font_size_override("font_size", 32)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var sub := Label.new()
	sub.text = "Stage 1 prototype: Straight map, Army Tents, CPU Scouts"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	name_edit = _labeled_line(box, "Your name", "Player")
	var limit_row := HBoxContainer.new()
	box.add_child(limit_row)
	var ll := Label.new()
	ll.text = "Match clock"
	ll.custom_minimum_size.x = 140
	limit_row.add_child(ll)
	limit_option = OptionButton.new()
	for m in TIME_PRESETS:
		limit_option.add_item("No limit" if m == 0 else "%d minutes" % m)
	limit_option.add_item("Custom")
	limit_row.add_child(limit_option)
	custom_limit = SpinBox.new()
	custom_limit.min_value = 1
	custom_limit.max_value = 120
	custom_limit.value = 5
	custom_limit.suffix = "min"
	limit_row.add_child(custom_limit)
	var sp := Button.new()
	sp.text = "Singleplayer vs Easy bot"
	sp.pressed.connect(_start_offline)
	box.add_child(sp)
	box.add_child(HSeparator.new())
	address_edit = _labeled_line(box, "Host address", "127.0.0.1")
	var port_row := HBoxContainer.new()
	box.add_child(port_row)
	var pl := Label.new()
	pl.text = "UDP port"
	pl.custom_minimum_size.x = 140
	port_row.add_child(pl)
	port_spin = SpinBox.new()
	port_spin.min_value = 1024
	port_spin.max_value = 65535
	port_spin.value = NetSession.DEFAULT_PORT
	port_row.add_child(port_spin)
	var buttons := HBoxContainer.new()
	box.add_child(buttons)
	var host_b := Button.new()
	host_b.text = "Host"
	host_b.pressed.connect(func(): net.host(int(port_spin.value), name_edit.text))
	buttons.add_child(host_b)
	var join_b := Button.new()
	join_b.text = "Join"
	join_b.pressed.connect(func(): net.join(address_edit.text.strip_edges(), int(port_spin.value), name_edit.text))
	buttons.add_child(join_b)
	start_button = Button.new()
	start_button.text = "Start match"
	start_button.disabled = true
	start_button.pressed.connect(func(): net.host_start_match(_chosen_limit()))
	buttons.add_child(start_button)
	var leave_b := Button.new()
	leave_b.text = "Leave"
	leave_b.pressed.connect(func():
		net.leave()
		_on_lobby_changed([])
		_on_status("Left the session."))
	buttons.add_child(leave_b)
	players_label = Label.new()
	box.add_child(players_label)
	lobby_status = Label.new()
	lobby_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(lobby_status)


func _labeled_line(parent: Node, label: String, value: String) -> LineEdit:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var l := Label.new()
	l.text = label
	l.custom_minimum_size.x = 140
	row.add_child(l)
	var e := LineEdit.new()
	e.text = value
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(e)
	return e


func _chosen_limit() -> int:
	var i := limit_option.selected
	if i >= 0 and i < TIME_PRESETS.size():
		return TIME_PRESETS[i]
	return int(custom_limit.value)


func _start_offline() -> void:
	var seats := [
		{"seat": 0, "team": 0, "kind": "human", "name": name_edit.text},
		{"seat": 1, "team": 1, "kind": "bot", "difficulty": "easy", "name": "Easy bot"},
	]
	net.start_offline(MatchHost.make_settings(randi() & 0x7fffffff, seats, _chosen_limit()), 0)


func _on_status(text: String) -> void:
	lobby_status.text = text
	print("[status] ", text)


func _on_lobby_changed(list: Array) -> void:
	var names: Array = []
	for p in list:
		names.append("%s (%s)" % [p["name"], presentation.team_name(int(p["seat"]))])
	players_label.text = "Players: " + (", ".join(names) if not names.is_empty() else "none")
	start_button.disabled = not net.can_start()
	if args.has("host") and net.can_start():
		net.host_start_match(int(args.get("time-limit", "0")))


# --- HUD -----------------------------------------------------------------------

func _build_hud() -> void:
	hud = CanvasLayer.new()
	hud.visible = false
	add_child(hud)
	var top := PanelContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	hud.add_child(top)
	var row := VBoxContainer.new()
	top.add_child(row)
	top_label = Label.new()
	top_label.add_theme_font_size_override("font_size", 18)
	row.add_child(top_label)
	sync_label = Label.new()
	row.add_child(sync_label)
	var bottom := PanelContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -64
	hud.add_child(bottom)
	var brow := HBoxContainer.new()
	bottom.add_child(brow)
	build_button = Button.new()
	build_button.pressed.connect(_build_on_selected_plot)
	brow.add_child(build_button)
	info_label = Label.new()
	info_label.text = "Click a plot in your yard, then B to build.  Space: yard  F: fight  WASD: pan  Wheel: zoom"
	brow.add_child(info_label)
	var result_center := CenterContainer.new()
	result_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	result_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(result_center)
	result_panel = PanelContainer.new()
	result_panel.visible = false
	result_center.add_child(result_panel)
	var rbox := VBoxContainer.new()
	result_panel.add_child(rbox)
	result_label = Label.new()
	result_label.add_theme_font_size_override("font_size", 22)
	rbox.add_child(result_label)
	var back := Button.new()
	back.text = "Return to lobby"
	back.pressed.connect(_return_to_lobby)
	rbox.add_child(back)


func _on_match_started(p_settings: Dictionary, my_seat: int) -> void:
	settings = p_settings
	var team := 0
	for s in settings["seats"]:
		if int(s["seat"]) == my_seat:
			team = int(s["team"])
	view.setup(net.catalog, presentation, my_seat, team)
	view.visible = true
	lobby_layer.visible = false
	hud.visible = true
	result_panel.visible = false
	match str(args.get("camera", "")):
		"fit":
			view.fit_camera()
		"fight":
			view.call_deferred("center_on_fight")
	sync_label.text = "Host simulation" if net.is_authority() else "Waiting for first checkpoint..."
	_mismatches = 0
	_checkpoints = 0
	print("[match] started seat=%d seed=%d limit=%d" % [my_seat, int(settings["seed"]), int(settings["time_limit_minutes"])])


func _on_snapshot(s: Dictionary, interval: float) -> void:
	state = s
	view.set_state(s, interval)
	_refresh_hud()


func _on_events(list: Array) -> void:
	view.show_events(list)
	for e in list:
		if e["type"] == "rejected" and int(e["seat"]) == net.my_seat:
			info_label.text = "Rejected: %s" % str(e["reason"]).replace("_", " ")


func _my_seat_state() -> Dictionary:
	for s in state.get("seats", []):
		if int(s["seat"]) == net.my_seat:
			return s
	return {}


func _refresh_hud() -> void:
	if state.is_empty():
		return
	var me := _my_seat_state()
	var tps: int = net.catalog.tps
	var tick := int(state["tick"])
	var secs := tick / tps
	var clock := "%d:%02d" % [secs / 60, secs % 60]
	var limit := int(state.get("time_limit_ticks", 0))
	if limit > 0:
		var left := maxi(limit - tick, 0) / tps
		clock = "%d:%02d left%s" % [left / 60, left % 60, "  FINAL MINUTE" if left <= 60 else ""]
	var sh: Array = state["strongholds"]
	var eco: Dictionary = net.catalog.economy
	var income_per_s := int(eco["income_coins"]) * tps / int(eco["income_every_ticks"])
	top_label.text = "%s   Coins %d (+%d/s)   %s stronghold %d/%d   %s stronghold %d/%d   Your units %d/%d" % [
		clock, int(me.get("coins", 0)), income_per_s,
		presentation.team_name(0), int(sh[0]["hp"]), int(sh[0]["max_hp"]),
		presentation.team_name(1), int(sh[1]["hp"]), int(sh[1]["max_hp"]),
		_count_units(net.my_seat), int(eco["combat_slots_per_seat"])]
	var tent: Dictionary = net.catalog.buildings["army_tent"]
	var tent_name: String = presentation.building("army_tent").get("name", "Army Tent")
	var busy: bool = not me.get("builder", {}).get("job", {}).is_empty()
	var coins := int(me.get("coins", 0))
	var price := int(tent["build_cost"])
	var label := "B  Build %s on plot %d  (%d coins)" % [tent_name, view.selected_plot, price]
	if not _plot_free(view.selected_plot):
		view.selected_plot = _first_free_plot()
		label = "B  Build %s on plot %d  (%d coins)" % [tent_name, view.selected_plot, price]
	if view.selected_plot == 0:
		label = "Yard full"
	elif busy:
		label += "  builder busy"
	elif coins < price:
		label += "  ready in %ds" % ceili(float(price - coins) / maxf(income_per_s, 1))
	build_button.text = label
	build_button.disabled = busy or coins < price or view.selected_plot == 0 or not state["result"].is_empty()


func _plot_free(plot: int) -> bool:
	if plot < 1:
		return false
	for p in state.get("producers", []):
		if int(p["seat"]) == net.my_seat and int(p["plot"]) == plot:
			return false
	var job: Dictionary = _my_seat_state().get("builder", {}).get("job", {})
	return job.is_empty() or int(job["plot"]) != plot


func _first_free_plot() -> int:
	for plot in range(1, 7):
		if _plot_free(plot):
			return plot
	return 0


func _count_units(seat_id: int) -> int:
	var n := 0
	for u in state.get("units", []):
		if int(u["seat"]) == seat_id:
			n += 1
	return n


func _build_on_selected_plot() -> void:
	net.send_command({"type": "build", "building": "army_tent", "plot": view.selected_plot})


func _unhandled_input(event: InputEvent) -> void:
	if not hud.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_B:
		_build_on_selected_plot()


func _on_verified(tick: int, matches: bool, hash: String) -> void:
	_checkpoints += 1
	if not matches:
		_mismatches += 1
		push_warning("Desync at tick %d" % tick)
	sync_label.text = "Replay check: %s at tick %d (%s)%s" % [
		"matches host" if matches else "MISMATCH", tick, hash,
		"" if _mismatches == 0 else "  [%d mismatches]" % _mismatches]


func _result_text(r: Dictionary) -> String:
	if r.get("outcome") == "draw":
		return "Draw (%s)" % ("time ran out" if r.get("reason") == "time" else "both strongholds fell")
	var winner := int(r.get("winner_team", 0))
	var mine := false
	for s in settings.get("seats", []):
		if int(s["seat"]) == net.my_seat and int(s["team"]) == winner:
			mine = true
	return "%s wins. %s" % [presentation.team_name(winner), "Victory!" if mine else "Defeat."]


func _on_result(r: Dictionary, hash: String, matches: bool) -> void:
	result_panel.visible = true
	var check := "" if net.is_authority() else ("\nResult and state hash match the host." if matches else "\nWARNING: result differs from host.")
	result_label.text = "%s\nState hash %s%s" % [_result_text(r), hash, check]
	var role := "offline" if net.mode == NetSession.Mode.OFFLINE else ("host" if net.mode == NetSession.Mode.HOST else "client")
	var tents := [0, 0]
	for p in state.get("producers", []):
		tents[int(p["seat"]) % 2] += 1
	print("RESULT role=%s outcome=%s winner=%s reason=%s tick=%d hash=%s tents=%d/%d matches=%s checkpoints=%d mismatches=%d" % [
		role, r.get("outcome"), r.get("winner_team", "-"), r.get("reason"), int(r.get("tick", -1)), hash,
		tents[0], tents[1], matches, _checkpoints, _mismatches])
	if args.has("quit-on-result"):
		await get_tree().create_timer(1.5).timeout
		get_tree().quit(0 if matches and _mismatches == 0 else 2)


func _on_session_ended(reason: String) -> void:
	_return_to_lobby()
	_on_status(reason)
	if args.has("quit-on-result"):
		get_tree().quit(3)


func _return_to_lobby() -> void:
	if net.mode == NetSession.Mode.OFFLINE:
		net.leave()
	hud.visible = false
	view.visible = false
	lobby_layer.visible = true
	state = {}
	start_button.disabled = not net.can_start()


# --- automation --------------------------------------------------------------------

func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		var s := str(a).trim_prefix("--")
		var eq := s.find("=")
		if eq >= 0:
			args[s.substr(0, eq)] = s.substr(eq + 1)
		else:
			args[s] = "1"


func _auto_start() -> void:
	if args.has("name"):
		name_edit.text = args["name"]
	var port := int(args.get("port", str(NetSession.DEFAULT_PORT)))
	net.sim_speed = maxi(int(args.get("sim-speed", "1")), 1)
	if args.has("offline"):
		var seats := [
			{"seat": 0, "team": 0, "kind": "human", "name": name_edit.text},
			{"seat": 1, "team": 1, "kind": "bot", "difficulty": "easy", "name": "Easy bot"},
		]
		net.start_offline(MatchHost.make_settings(int(args.get("seed", "1")), seats, int(args.get("time-limit", "0"))), 0)
	elif args.has("host"):
		net.host(port, name_edit.text)
	elif args.has("join"):
		net.join(args["join"], port, name_edit.text)


func _process(delta: float) -> void:
	if args.has("screenshot"):
		_shot_timer += delta
		if _shot_timer >= float(args.get("screenshot-at", "5")) and not _shot_taken:
			_shot_taken = true
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(args["screenshot"])
			print("[screenshot] ", args["screenshot"])
			get_tree().quit(0)
	if not args.has("auto-tents") or state.is_empty() or not state["result"].is_empty():
		return
	_auto_timer -= delta
	if _auto_timer > 0:
		return
	_auto_timer = 0.5
	var me := _my_seat_state()
	if me.is_empty() or not me["builder"]["job"].is_empty():
		return
	var owned := 0
	var used := {}
	for p in state["producers"]:
		if int(p["seat"]) == net.my_seat:
			owned += 1
			used[int(p["plot"])] = true
	if owned >= int(args["auto-tents"]) or int(me["coins"]) < int(net.catalog.buildings["army_tent"]["build_cost"]):
		return
	for plot in range(1, 7):
		if not used.has(plot):
			view.selected_plot = plot
			_build_on_selected_plot()
			return
