## Entry scene: lobby (Singleplayer / Host / Join), the match HUD and the
## result screen. All match logic lives in the simulation and NetSession;
## this script only turns input into commands and state into widgets.
##
## Automation flags (after `--` on the Godot command line), used by
## tools/net_smoke.sh and handy for local testing:
##   --offline | --host | --join=ADDRESS   start without the lobby
##   --port=7777 --name=NAME --time-limit=MINUTES --sim-speed=N (host only)
##   --map=straight|h|m  battlefield for --offline and --host
##   --auto-tents=N   buy Starport Paintings near the Artist until N are owned
##   --select-spot=C,R  select a yard spot at start (for screenshots)
##   --select-pad=N     select ridge pad N (0-4) at start
##   --auto-tower=N     build a Lookout on ridge pad N when affordable
##   --auto-hero=ID     found the Hero Club (and Pin) and hire hero ID
##   --quit-on-result print a RESULT line and exit when the match ends
##   --screenshot=PATH --screenshot-at=SECONDS   save the window and exit
##   --screenshot-game=SECONDS  take it at this match time instead
##   --camera=fit|fight|ridge|hero  framing for the screenshot
extends Control

const NetSession := preload("res://src/net/net_session.gd")
const MatchHost := preload("res://src/sim/match_host.gd")
const Presentation := preload("res://src/ui/presentation.gd")
const GameView := preload("res://src/ui/game_view.gd")
const Simulation := preload("res://src/sim/simulation.gd")
const Bot := preload("res://src/sim/bot.gd")

const TIME_PRESETS := [0, 10, 15, 20, 30]
const MAP_ORDER := ["straight", "h", "m"]

var net: Node
var presentation: RefCounted
var view: Node3D
var state: Dictionary = {}
var settings: Dictionary = {}

# Lobby widgets
var lobby: PanelContainer
var lobby_layer: CanvasLayer
var name_edit: LineEdit
var address_edit: LineEdit
var port_spin: SpinBox
var limit_option: OptionButton
var map_option: OptionButton
var custom_limit: SpinBox
var start_button: Button
var players_label: Label
var lobby_status: Label

# HUD widgets
var hud: CanvasLayer
var top_label: Label
var sync_label: Label
var badge_label: Label
var worker_label: Label
var worker_actions: HFlowContainer
var spot_actions: HFlowContainer
var message_label: Label
var info_label: Label
## Read-only Simulation whose state is replaced by each snapshot, so the
## HUD asks the same rule questions (prices, locks, refunds) as the host.
var query: RefCounted
var result_panel: PanelContainer
var result_label: Label

# Automation
var args: Dictionary = {}
var _auto_timer: float = 0.0
var _mismatches := 0
var _checkpoints := 0
var _shot_timer := 0.0
var _shot_taken := false
var _result_exit_code := -1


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
	view.spot_clicked.connect(func(_s): _refresh_hud())
	view.pad_clicked.connect(func(_p): _refresh_hud())
	view.spot_right_clicked.connect(_on_spot_right_clicked)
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
	sub.text = "Prototype: paint portals to the Sci-fi, Fantasy and Cartoon dimensions"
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
	var map_row := HBoxContainer.new()
	box.add_child(map_row)
	var ml := Label.new()
	ml.text = "Battlefield"
	ml.custom_minimum_size.x = 140
	map_row.add_child(ml)
	map_option = OptionButton.new()
	for id in MAP_ORDER:
		map_option.add_item(presentation.map_name(id))
	map_row.add_child(map_option)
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
	start_button.pressed.connect(func(): net.host_start_match(_chosen_limit(), 0, _chosen_map()))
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


func _chosen_map() -> String:
	var i := map_option.selected
	return MAP_ORDER[i] if i >= 0 and i < MAP_ORDER.size() else "straight"


func _start_offline() -> void:
	var seats := [
		{"seat": 0, "team": 0, "kind": "human", "name": name_edit.text},
		{"seat": 1, "team": 1, "kind": "bot", "difficulty": "easy", "name": "Easy bot"},
	]
	net.start_offline(MatchHost.make_settings(randi() & 0x7fffffff, seats, _chosen_limit(), _chosen_map()), 0)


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
		net.host_start_match(int(args.get("time-limit", "0")), 0, str(args.get("map", "straight")))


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
	badge_label = Label.new()
	row.add_child(badge_label)
	sync_label = Label.new()
	row.add_child(sync_label)
	var bottom := PanelContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -236
	hud.add_child(bottom)
	var box := VBoxContainer.new()
	bottom.add_child(box)
	worker_label = Label.new()
	box.add_child(worker_label)
	worker_actions = HFlowContainer.new()
	box.add_child(worker_actions)
	box.add_child(HSeparator.new())
	info_label = Label.new()
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(info_label)
	spot_actions = HFlowContainer.new()
	box.add_child(spot_actions)
	message_label = Label.new()
	message_label.modulate = Color(1, 0.85, 0.5)
	box.add_child(message_label)
	var hint := Label.new()
	hint.text = "Click your yard to pick a spot. 1-9 choose, U upgrade, H hire, X sell, C cancel. Right-click: walk there. Tab: next worker  Space: find worker  F: fight  WASD/wheel: camera"
	hint.add_theme_font_size_override("font_size", 12)
	box.add_child(hint)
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
	query = Simulation.new(net.catalog, settings)
	view.setup(net.catalog, presentation, my_seat, team, str(settings.get("map", "straight")))
	view.visible = true
	lobby_layer.visible = false
	hud.visible = true
	result_panel.visible = false
	message_label.text = ""
	match str(args.get("camera", "")):
		"fit":
			view.fit_camera()
		"fight":
			view.call_deferred("center_on_fight")
		"ridge":
			view.call_deferred("center_on_ridge")
	if args.has("select-pad"):
		view.selected_pad = int(args["select-pad"])
	if args.has("select-spot"):
		var parts: PackedStringArray = str(args["select-spot"]).split(",")
		view.selected_spot = [int(parts[0]), int(parts[1])]
	sync_label.text = "Host simulation" if net.is_authority() else "Waiting for first checkpoint..."
	_mismatches = 0
	_checkpoints = 0
	print("[match] started seat=%d seed=%d limit=%d" % [my_seat, int(settings["seed"]), int(settings["time_limit_minutes"])])


func _on_snapshot(s: Dictionary, interval: float) -> void:
	state = s
	if query != null:
		query.state = s
	view.set_state(s, interval)
	_refresh_hud()


const REASONS := {
	"not_enough_coins": "Not enough coins.",
	"builder_busy": "That worker is busy.",
	"plot_taken": "That spot is taken.",
	"needs_specialist": "Needs a specialist.",
	"wrong_specialist": "That specialist paints a different dimension.",
	"needs_badges": "Needs both dimension badges.",
	"needs_badge": "Upgrade a painting of that dimension to tier 2 first.",
	"already_hired": "Already hired.",
	"upgrade_pending": "An upgrade is already running.",
	"bad_branch": "That upgrade is not on this painting's branch.",
	"no_job": "Nothing to cancel.",
	"no_upgrade": "No upgrade to cancel.",
	"ridge_closed": "The ridge is closed: your outer tower has fallen.",
	"one_tower_per_seat": "You already have a ridge tower.",
	"pad_taken": "That pad is taken.",
	"bad_pad": "That is not one of your pads.",
	"direct_limit": "You already have the most paid troops allowed.",
	"no_space": "No troop space left.",
	"needs_club": "Found the Hero Club first.",
	"needs_pin": "Earn the Captain's Pin first.",
	"hero_alive": "Your hero is still in the fight.",
	"hero_lockout": "Your hero is resting after falling. Try again soon.",
	"already_owned": "You already have that.",
}


func _on_events(list: Array) -> void:
	view.show_events(list)
	for e in list:
		if int(e.get("seat", -1)) != net.my_seat:
			continue
		match str(e["type"]):
			"rejected":
				message_label.text = "Rejected: %s" % REASONS.get(str(e["reason"]), str(e["reason"]).replace("_", " "))
			"badge":
				message_label.text = "%s badge earned: you can hire the %s." % [presentation.family_name(e["family"]), presentation.worker_name(e["family"])]
			"hired":
				message_label.text = "The %s joined your studio." % presentation.worker_name(e["family"])
			"sold":
				message_label.text = "Sold for %d coins." % int(e["refund"])
			"hero_club", "hero_pin":
				message_label.text = "%s ready." % presentation.hero_unlock_name(str(e["type"]).trim_prefix("hero_"))
			"hero_level":
				message_label.text = "Your hero reached level %d." % int(e["level"])
			"hero_died":
				message_label.text = "Your hero fell. You can hire one again in %ds." % (int(net.catalog.assaults["heroes"]["rehire_ticks"]) / net.catalog.tps)
			"shell_unlocked":
				message_label.text = "Special shell unlocked: your next %s carries one." % presentation.unit_name(str(net.catalog.assaults["shell"]["fired_by"]))
			"workshop_destroyed":
				message_label.text = "One of your paintings was destroyed."


func _my_seat_state() -> Dictionary:
	for s in state.get("seats", []):
		if int(s["seat"]) == net.my_seat:
			return s
	return {}


func _secs(ticks: int) -> String:
	var tps: int = net.catalog.tps
	return "%.1fs" % (float(ticks) / tps)


func _income_per_s() -> int:
	var eco: Dictionary = net.catalog.economy
	return int(eco["income_coins"]) * net.catalog.tps / int(eco["income_every_ticks"])


func _coin_gate(coins: int, price: int) -> String:
	if coins >= price:
		return ""
	return "need %d more (%ds)" % [price - coins, ceili(float(price - coins) / maxf(_income_per_s(), 1))]


func _refresh_hud() -> void:
	if state.is_empty() or query == null:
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
	var mp: String = presentation.structure("stronghold").get("name", "Stronghold")
	top_label.text = "%s   Coins %d (+%d/s)   %s %s %d/%d   %s %s %d/%d   Your troops %d/%d" % [
		clock, int(me.get("coins", 0)), _income_per_s(),
		presentation.team_name(0), mp, int(sh[0]["hp"]), int(sh[0]["max_hp"]),
		presentation.team_name(1), mp, int(sh[1]["hp"]), int(sh[1]["max_hp"]),
		_count_units(net.my_seat), int(eco["combat_slots_per_seat"])]
	var towers := [0, 0]
	for st in state.get("structures", []):
		towers[int(st["team"])] += 1
	top_label.text += "   Towers %d / %d" % [towers[0], towers[1]]
	var badges: Array = []
	for f in net.catalog.families:
		var got: bool = me.get("badges", {}).has(f)
		var hired: bool = query.has_specialist(me, f)
		badges.append("%s %s%s" % [presentation.family_name(f), "badge" if got else "-", ", " + presentation.worker_name(f) if hired else ""])
	badge_label.text = "Dimensions:  " + "   |   ".join(badges)
	_refresh_workers(me)
	_refresh_spot(me)


func _refresh_workers(me: Dictionary) -> void:
	var lines: Array = []
	var ids: Array = []
	for w in me.get("builders", []):
		ids.append(w["id"])
		var job: Dictionary = w["job"]
		var status := "idle"
		match str(job.get("kind", "")):
			"construct":
				status = "painting %s" % presentation.building_name(job["building"])
			"recruit":
				status = "hiring the %s" % presentation.worker_name(job["family"])
			"tower":
				status = "building a %s on the ridge" % _tower_name(job["tower"])
			"direct":
				status = "painting a %s" % presentation.unit_name(job["unit"])
			"hero":
				status = "summoning the %s" % presentation.unit_name(job["unit"])
			"club", "pin":
				status = "earning the %s" % presentation.hero_unlock_name(job["kind"])
			"move":
				status = "walking"
		var mark := ">" if w["id"] == view.selected_worker else " "
		lines.append("%s%s: %s" % [mark, presentation.worker_name(w["id"]), status])
	if not ids.has(view.selected_worker):
		view.selected_worker = "lead"
	worker_label.text = "Workers   " + "    ".join(lines)
	var acts: Array = []
	var coins := int(me.get("coins", 0))
	var lead: Dictionary = query.lead_builder(me)
	var lead_busy := ["construct", "recruit", "tower", "club", "pin", "hero"].has(str(lead.get("job", {}).get("kind", "")))
	for f in net.catalog.families:
		if query.has_specialist(me, f) or query.recruit_pending(me, f) or not me["badges"].has(f):
			continue
		var rule: Dictionary = net.catalog.specialists[f]
		var gate := _coin_gate(coins, int(rule["cost"]))
		if lead_busy:
			gate = "%s busy" % presentation.worker_name("lead")
		acts.append({"key": "hire_" + f, "hotkey": "H",
			"text": "Hire the %s (%s) %dc, %s%s" % [presentation.worker_name(f), presentation.family_name(f), int(rule["cost"]), _secs(int(rule["ticks"])), "" if gate == "" else "  [" + gate + "]"],
			"disabled": gate != "", "cmd": {"type": "recruit", "family": f}})
	_assault_actions(me, coins, lead_busy, acts)
	var w: Dictionary = query.builder(me, view.selected_worker)
	if not w.is_empty() and not w["job"].is_empty():
		var refund: int = query.cancel_refund(w["job"], int(state["tick"]))
		acts.append({"key": "cancel_job", "hotkey": "C", "text": "C  Cancel %s's job (refund %d)" % [presentation.worker_name(w["id"]), refund],
			"disabled": false, "cmd": {"type": "cancel_job", "builder": w["id"]}})
	_sync_buttons(worker_actions, acts)


var _auto_hero_tick := -1


## --auto-hero: one step of the hero path whenever the Artist is free.
func _auto_hero(id: String) -> void:
	var me := _my_seat_state()
	if me.is_empty() or not query.lead_builder(me)["job"].is_empty() or int(state["tick"]) == _auto_hero_tick:
		return
	if query.has_active_hero(me):
		args.erase("auto-hero")
		return
	_auto_hero_tick = int(state["tick"])
	var h: Dictionary = net.catalog.assaults["heroes"]
	var coins := int(me["coins"])
	if not bool(me["hero_club"]):
		if coins >= int(h["club"]["cost"]):
			net.send_command({"type": "hero_club"})
	elif bool(h["roster"][id]["elite"]) and not bool(me["hero_pin"]):
		if coins >= int(h["pin"]["cost"]):
			net.send_command({"type": "hero_pin"})
	elif coins >= int(h["roster"][id]["cost"]):
		net.send_command({"type": "hire_hero", "hero": id})


## Paid reinforcements from each specialist, and the Artist's hero path
## (Hero Club, Captain's Pin, hire a hero) (GDD 15, 16).
func _assault_actions(me: Dictionary, coins: int, lead_busy: bool, acts: Array) -> void:
	var a: Dictionary = net.catalog.assaults
	var tick := int(state["tick"])
	for f in net.catalog.families:
		if not a["direct_orders"].has(f) or not query.has_specialist(me, f):
			continue
		var order: Dictionary = a["direct_orders"][f]
		var why: String = query.direct_block_reason(me, f)
		var gate: String = str(REASONS.get(why, why)) if why != "" else _coin_gate(coins, int(order["cost"]))
		var spec: Dictionary = query.builder(me, f)
		if gate == "" and not spec.is_empty() and ["construct", "recruit", "direct", "tower"].has(str(spec["job"].get("kind", ""))):
			gate = "%s busy" % presentation.worker_name(f)
		acts.append({"key": "direct_" + f, "hotkey": "",
			"text": "Paid %s (%s) %dc, %s%s" % [presentation.unit_name(order["unit"]), presentation.worker_name(f), int(order["cost"]), _secs(int(order["ticks"])), "" if gate == "" else "  [" + gate + "]"],
			"disabled": gate != "", "cmd": {"type": "order_direct", "builder": f}})
	var h: Dictionary = a["heroes"]
	for what in ["club", "pin"]:
		if bool(me.get("hero_" + what, false)):
			continue
		var why2: String = query.hero_block_reason(me, what, tick)
		if why2 == "already_owned":
			continue
		var gate2: String = str(REASONS.get(why2, why2)) if why2 != "" else _coin_gate(coins, int(h[what]["cost"]))
		if gate2 == "" and lead_busy:
			gate2 = "%s busy" % presentation.worker_name("lead")
		acts.append({"key": "hero_" + what, "hotkey": "",
			"text": "%s %dc, %s%s" % [presentation.hero_unlock_name(what), int(h[what]["cost"]), _secs(int(h[what]["ticks"])), "" if gate2 == "" else "  [" + gate2 + "]"],
			"disabled": gate2 != "", "cmd": {"type": "hero_" + what}})
	if not bool(me.get("hero_club", false)) or query.has_active_hero(me):
		return
	for id in h["roster"]:
		var r: Dictionary = h["roster"][id]
		var why3: String = query.hero_block_reason(me, id, tick)
		if why3 == "needs_pin":
			continue
		var gate3: String = ""
		if why3 == "hero_lockout":
			gate3 = "back in %s" % _secs(int(me["hero_rehire_tick"]) - tick)
		elif why3 != "":
			gate3 = str(REASONS.get(why3, why3))
		else:
			gate3 = _coin_gate(coins, int(r["cost"]))
		if gate3 == "" and lead_busy:
			gate3 = "%s busy" % presentation.worker_name("lead")
		acts.append({"key": "hire_hero_" + id, "hotkey": "",
			"text": "Hero: %s (%s) %dc%s" % [presentation.unit_name(id), str(presentation.unit(id).get("ability", "")), int(r["cost"]), "" if gate3 == "" else "  [" + gate3 + "]"],
			"disabled": gate3 != "", "cmd": {"type": "hire_hero", "hero": id}})


## Pick the worker for a build: the selected one if it can paint this,
## otherwise the first idle worker that can.
func _worker_for(me: Dictionary, bid: String) -> String:
	var order: Array = [view.selected_worker]
	for w in me["builders"]:
		if not order.has(w["id"]):
			order.append(w["id"])
	var fallback := ""
	for id in order:
		if query.build_block_reason(me, id, bid) != "":
			continue
		var kind := str(query.builder(me, id)["job"].get("kind", ""))
		if kind == "" or kind == "move":
			return id
		if fallback == "":
			fallback = id
	return fallback


func _producer_at(plot: int) -> Dictionary:
	for p in state.get("producers", []):
		if int(p["seat"]) == net.my_seat and int(p["plot"]) == plot:
			return p
	return {}


func _construction_at(me: Dictionary, plot: int) -> Dictionary:
	for w in me.get("builders", []):
		if w["job"].get("kind", "") == "construct" and int(w["job"]["plot"]) == plot:
			return w
	return {}


func _tower_name(tier: String) -> String:
	return str(presentation.structure(tier).get("name", tier))


func _tower_line(tier: String) -> String:
	var t: Dictionary = net.catalog.defenses["ridge"]["tiers"][tier]
	return "%d HP, %d %s shot%s of %d every %s" % [int(t["hp"]), int(t["shots"]), t["attack"], "" if int(t["shots"]) == 1 else "s", int(t["hit"]), _secs(int(t["gap_ticks"]))]


## The ridge pad panel: build a Lookout, upgrade it along one branch, or
## cancel an upgrade (GDD 11).
func _refresh_pad(me: Dictionary) -> void:
	var acts: Array = []
	var coins := int(me.get("coins", 0))
	var tick := int(state["tick"])
	var pad: int = view.selected_pad
	var team := int(me["team"])
	var ridge: Dictionary = net.catalog.defenses["ridge"]
	var st: Dictionary = query.ridge_tower_on(team, pad)
	var job_owner := {}
	for s in state["seats"]:
		for w in s["builders"]:
			if w["job"].get("kind", "") == "tower" and int(w["job"]["pad"]) == pad and int(s["team"]) == team:
				job_owner = {"seat": s, "job": w["job"]}
	if not st.is_empty():
		var mine: bool = int(st["seat"]) == net.my_seat
		var up: Dictionary = st["upgrade"]
		info_label.text = "Ridge pad %d: %s (%s), %d/%d HP.%s" % [pad + 1, _tower_name(st["tower"]), _tower_line(st["tower"]), int(st["hp"]), int(st["max_hp"]),
			"" if up.is_empty() else "  Upgrading to %s, %s left." % [_tower_name(up["to"]), _secs(int(up["finish_tick"]) - tick)]]
		if not mine:
			info_label.text += "  It belongs to a teammate."
		elif up.is_empty():
			var n := 0
			for to in ridge["tiers"][st["tower"]]["next"]:
				n += 1
				var t: Dictionary = ridge["tiers"][to]
				var why: String = query.tower_upgrade_block_reason(me, st, to)
				var gate: String = _coin_gate(coins, int(t["cost"])) if why == "" else str(REASONS.get(why, why))
				acts.append({"key": "tup_" + to, "hotkey": str(n), "upgrade": true,
					"text": "%d  Upgrade to %s %dc, %s (%s)%s" % [n, _tower_name(to), int(t["cost"]), _secs(int(t["work_ticks"])), _tower_line(to), "" if gate == "" else "  [" + gate + "]"],
					"disabled": gate != "", "cmd": {"type": "upgrade_tower", "structure": st["id"], "to": to}})
		else:
			acts.append({"key": "tcancel", "hotkey": "C", "text": "C  Cancel upgrade (refund %d, keeps shooting)" % query._scaled(int(up["price"]), net.catalog.economy["cancel_refund"]),
				"disabled": false, "cmd": {"type": "cancel_tower_upgrade", "structure": st["id"]}})
	elif not job_owner.is_empty():
		var job: Dictionary = job_owner["job"]
		info_label.text = "A %s is going up on pad %d: ready in %s." % [_tower_name(job["tower"]), pad + 1, _secs(int(job["finish_tick"]) - tick)]
		if int(job_owner["seat"]["seat"]) == net.my_seat:
			acts.append({"key": "tcancel_build", "hotkey": "C", "text": "C  Cancel (refund %d)" % query.cancel_refund(job, tick),
				"disabled": false, "cmd": {"type": "cancel_job", "builder": "lead"}})
	else:
		var first: String = ridge["first"]
		var t2: Dictionary = ridge["tiers"][first]
		var why2: String = query.tower_block_reason(me, pad)
		var lead: Dictionary = query.lead_builder(me)
		var kind := str(lead["job"].get("kind", ""))
		var gate2: String = REASONS.get(why2, why2) if why2 != "" else ""
		if gate2 == "" and kind != "" and kind != "move":
			gate2 = "%s busy" % presentation.worker_name("lead")
		if gate2 == "":
			gate2 = _coin_gate(coins, int(t2["cost"]))
		info_label.text = "Ridge pad %d. The %s climbs the stairs and builds here. Towers fire across the cliff; troops below miss uphill shots one time in three." % [pad + 1, presentation.worker_name("lead")]
		acts.append({"key": "tbuild", "hotkey": "1",
			"text": "1  Build a %s %dc, %s + stairs (%s)%s" % [_tower_name(first), int(t2["cost"]), _secs(int(t2["work_ticks"])), _tower_line(first), "" if gate2 == "" else "  [" + gate2 + "]"],
			"disabled": gate2 != "", "cmd": {"type": "build_tower", "pad": pad}})
	_sync_buttons(spot_actions, acts)


func _refresh_spot(me: Dictionary) -> void:
	var acts: Array = []
	var coins := int(me.get("coins", 0))
	var tick := int(state["tick"])
	if view.selected_pad >= 0 and state["result"].is_empty():
		_refresh_pad(me)
		return
	if view.selected_spot.is_empty() or not state["result"].is_empty():
		info_label.text = "Click an open spot in your yard to paint a portal, click a painting to upgrade or sell it, or click a ridge pad to build a tower."
		_sync_buttons(spot_actions, acts)
		return
	var plot: int = view.spot_plot(view.selected_spot)
	var p := _producer_at(plot)
	var builder_w := _construction_at(me, plot)
	if not p.is_empty():
		var b: Dictionary = net.catalog.buildings[p["building"]]
		var up: Dictionary = p["upgrade"]
		var next_in := maxi(int(p["due_tick"]) - tick, 0)
		var promoted := not up.is_empty() and int(up["finish_tick"]) <= int(p["due_tick"])
		var prod := "Ready, waiting for space" if p["waiting"] else "next %s in %s" % [presentation.unit_name(p["unit"]), _secs(next_in)]
		if promoted:
			prod = "next unit in %s becomes a %s" % [_secs(next_in), presentation.unit_name(up["to"])]
		info_label.text = "%s (tier %d, %s): %s.%s" % [presentation.building_name(p["building"]), int(p["tier"]),
			" + ".join(b["families"].map(func(f): return presentation.family_name(f))), prod,
			"" if up.is_empty() else "  Upgrading to %s, %s left." % [presentation.unit_name(up["to"]), _secs(int(up["finish_tick"]) - tick)]]
		if up.is_empty():
			var n := 0
			for to in b["tree"].get(p["unit"], []):
				n += 1
				var why: String = query.upgrade_block_reason(me, p, to)
				var rule: Dictionary = net.catalog.upgrade_rule(p["building"], int(p["tier"]) + 1)
				var gate := _coin_gate(coins, int(rule.get("cost", 0)))
				if why == "needs_specialist":
					gate = "needs the " + " and ".join(b["families"].map(func(f): return presentation.worker_name(f)))
				acts.append({"key": "up_" + to, "hotkey": str(n), "upgrade": true,
					"text": "%d  Upgrade to %s %dc, %s%s" % [n, presentation.unit_name(to), int(rule.get("cost", 0)), _secs(int(rule.get("ticks", 0))), "" if gate == "" else "  [" + gate + "]"],
					"disabled": gate != "", "cmd": {"type": "upgrade", "producer": p["id"], "to": to}})
		else:
			acts.append({"key": "cancel_up", "hotkey": "C", "text": "C  Cancel upgrade (refund %d, production keeps running)" % query.cancel_upgrade_refund(p),
				"disabled": false, "cmd": {"type": "cancel_upgrade", "producer": p["id"]}})
		acts.append({"key": "sell", "hotkey": "X", "text": "X  Sell (refund %d)%s" % [query.sale_refund(p), "  [finish or cancel the upgrade]" if not up.is_empty() else ""],
			"disabled": not up.is_empty(), "cmd": {"type": "sell", "producer": p["id"]}})
	elif not builder_w.is_empty():
		var job: Dictionary = builder_w["job"]
		info_label.text = "The %s is painting a %s here: ready in %s." % [presentation.worker_name(builder_w["id"]), presentation.building_name(job["building"]), _secs(int(job["finish_tick"]) - tick)]
		acts.append({"key": "cancel_build", "hotkey": "C", "text": "C  Cancel (refund %d)" % query.cancel_refund(job, tick),
			"disabled": false, "cmd": {"type": "cancel_job", "builder": builder_w["id"]}})
	else:
		info_label.text = "Open spot. Choose a painting:"
		var n := 0
		for bid in _building_order():
			n += 1
			var who := _worker_for(me, bid)
			var b: Dictionary = net.catalog.buildings[bid]
			var gate := ""
			var timing := ""
			if who == "":
				gate = _build_gate(me, bid)
			else:
				var w: Dictionary = query.builder(me, who)
				var kind := str(w["job"].get("kind", ""))
				if kind != "" and kind != "move":
					gate = "%s busy" % presentation.worker_name(who)
				else:
					var steps: int = query.path_steps(w["spot"], view.selected_spot)
					var walk := steps * int(net.catalog.economy["ticks_per_builder_step"])
					timing = ", first troop in %s" % _secs(walk + int(b["build_ticks"]) + int(b["launch_ticks"]))
				if gate == "":
					gate = _coin_gate(coins, int(b["build_cost"]))
			acts.append({"key": "build_" + bid, "hotkey": str(n) if n <= 9 else "",
				"text": "%s %s (%s) %dc%s%s" % [str(n) if n <= 9 else " ", presentation.building_name(bid),
					" + ".join(b["families"].map(func(f): return presentation.family_name(f))), int(b["build_cost"]), timing,
					"" if gate == "" else "  [" + gate + "]"],
				"disabled": gate != "", "cmd": {"type": "build", "building": bid, "plot": plot, "builder": who}})
	_sync_buttons(spot_actions, acts)


func _building_order() -> Array:
	var out: Array = []
	for cls in ["basic", "advanced", "mixed"]:
		for f in net.catalog.families:
			for bid in net.catalog.buildings:
				var b: Dictionary = net.catalog.buildings[bid]
				if b["class"] == cls and b["families"][0] == f and not out.has(bid):
					out.append(bid)
	return out


func _build_gate(me: Dictionary, bid: String) -> String:
	var b: Dictionary = net.catalog.buildings[bid]
	var missing: Array = []
	if b["needs_badges"]:
		for f in b["families"]:
			if not me["badges"].has(f):
				missing.append(presentation.family_name(f) + " badge")
	if missing.is_empty():
		for f in b["families"]:
			missing.append("the " + presentation.worker_name(f))
		return "needs " + " or ".join(missing)
	return "needs " + " + ".join(missing)


## Rebuild a row of buttons only when its set of actions changes, so a
## button is never freed under the mouse; otherwise update text in place.
func _sync_buttons(container: Container, acts: Array) -> void:
	var keys := ",".join(acts.map(func(a): return a["key"]))
	if container.get_meta("keys", "") != keys:
		for c in container.get_children():
			c.queue_free()
		for i in acts.size():
			var btn := Button.new()
			btn.focus_mode = Control.FOCUS_NONE
			btn.add_theme_font_size_override("font_size", 13)
			var idx := i
			btn.pressed.connect(func(): _press(container, idx))
			container.add_child(btn)
		container.set_meta("keys", keys)
	container.set_meta("acts", acts)
	var buttons := container.get_children().filter(func(c): return not c.is_queued_for_deletion())
	for i in mini(buttons.size(), acts.size()):
		buttons[i].text = acts[i]["text"]
		buttons[i].disabled = acts[i]["disabled"]


func _press(container: Container, idx: int) -> void:
	var acts: Array = container.get_meta("acts", [])
	if idx < acts.size() and not acts[idx]["disabled"]:
		net.send_command(acts[idx]["cmd"])


## Trigger the first enabled action with this hotkey (or any upgrade for U).
func _hotkey(key: String) -> bool:
	for container in [spot_actions, worker_actions]:
		for a in container.get_meta("acts", []):
			var hit: bool = str(a.get("hotkey", "")) == key or (key == "U" and a.get("upgrade", false))
			if hit and not a["disabled"]:
				net.send_command(a["cmd"])
				return true
	return false


func _count_units(seat_id: int) -> int:
	var n := 0
	for u in state.get("units", []):
		if int(u["seat"]) == seat_id:
			n += 1
	return n


func _cycle_worker() -> void:
	var ids: Array = _my_seat_state().get("builders", []).map(func(w): return w["id"])
	if ids.is_empty():
		return
	var i := ids.find(view.selected_worker)
	view.selected_worker = ids[(i + 1) % ids.size()]
	view.center_on_worker(view.selected_worker)
	_refresh_hud()


func _on_spot_right_clicked(spot: Array) -> void:
	net.send_command({"type": "move", "builder": view.selected_worker, "spot": spot})


func _unhandled_input(event: InputEvent) -> void:
	if not hud.visible or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var k: int = event.keycode
	if k >= KEY_1 and k <= KEY_9:
		_hotkey(str(k - KEY_0))
	elif k == KEY_U:
		_hotkey("U")
	elif k == KEY_H:
		_hotkey("H")
	elif k == KEY_X:
		_hotkey("X")
	elif k == KEY_C:
		_hotkey("C")
	elif k == KEY_TAB:
		_cycle_worker()
	elif k == KEY_SPACE:
		view.center_on_worker(view.selected_worker)
	elif k == KEY_F:
		view.center_on_fight()
	elif k == KEY_ESCAPE:
		view.selected_spot = []
		view.selected_pad = -1
	elif k == KEY_B:
		var me := _my_seat_state()
		if not me.is_empty():
			var plot: int = Bot.nearest_free_plot(query, net.my_seat, query.builder(me, view.selected_worker)["spot"])
			if plot > 0:
				view.selected_spot = view.plot_spot(plot)
				view.selected_pad = -1
	else:
		return
	get_viewport().set_input_as_handled()
	_refresh_hud()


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
		_result_exit_code = 0 if matches and _mismatches == 0 else 2
		await get_tree().create_timer(1.5).timeout
		get_tree().quit(_result_exit_code)


func _on_session_ended(reason: String) -> void:
	_return_to_lobby()
	_on_status(reason)
	if args.has("quit-on-result"):
		# The host may close the session right after the result arrives;
		# keep the result's exit code instead of reporting a lost session.
		get_tree().quit(_result_exit_code if _result_exit_code >= 0 else 3)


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
		net.start_offline(MatchHost.make_settings(int(args.get("seed", "1")), seats, int(args.get("time-limit", "0")), str(args.get("map", "straight"))), 0)
	elif args.has("host"):
		net.host(port, name_edit.text)
	elif args.has("join"):
		net.join(args["join"], port, name_edit.text)


func _process(delta: float) -> void:
	if args.has("screenshot"):
		_shot_timer += delta
		var due := _shot_timer >= float(args.get("screenshot-at", "5"))
		if args.has("screenshot-game"):
			due = not state.is_empty() and int(state["tick"]) >= int(float(args["screenshot-game"]) * net.catalog.tps)
		if due and not _shot_taken:
			_shot_taken = true
			if str(args.get("camera", "")) == "fight":
				view.center_on_fight()
				view.set_zoom(float(args.get("zoom", "2.5")))
			elif str(args.get("camera", "")) == "hero":
				if not view.center_on_hero():
					view.center_on_fight()
				view.set_zoom(float(args.get("zoom", "2.5")))
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(args["screenshot"])
			print("[screenshot] ", args["screenshot"])
			get_tree().quit(0)
	if args.has("auto-tower") and not state.is_empty() and query != null and state["result"].is_empty():
		var me0 := _my_seat_state()
		if not me0.is_empty() and str(me0.get("ridge", "")) == "" and query.lead_builder(me0)["job"].is_empty() and int(me0["coins"]) >= 120:
			net.send_command({"type": "build_tower", "pad": int(args["auto-tower"])})
			args.erase("auto-tower")
	if args.has("auto-hero") and not state.is_empty() and query != null and state["result"].is_empty():
		_auto_hero(str(args["auto-hero"]))
	if not args.has("auto-tents") or state.is_empty() or not state["result"].is_empty():
		return
	_auto_timer -= delta
	if _auto_timer > 0:
		return
	_auto_timer = 0.5
	var me := _my_seat_state()
	if me.is_empty() or query == null or not query.lead_builder(me)["job"].is_empty():
		return
	var owned := 0
	for p in state["producers"]:
		if int(p["seat"]) == net.my_seat:
			owned += 1
	if owned >= int(args["auto-tents"]) or int(me["coins"]) < int(net.catalog.buildings["army_tent"]["build_cost"]):
		return
	var plot: int = Bot.nearest_free_plot(query, net.my_seat, query.lead_builder(me)["spot"])
	if plot > 0:
		net.send_command({"type": "build", "building": "army_tent", "plot": plot})
