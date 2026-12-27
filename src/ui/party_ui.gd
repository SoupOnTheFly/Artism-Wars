## The party on screen (Mike, Dec 27), and what makes it stick together: this
## tells the party which lobby I lead it to, and follows when someone else
## leads. The panels sit on the title page and in the lobby; a click or right
## click on a member opens what can be done with them.
extends Node

const Words := preload("res://src/text/words.gd")
const Party := preload("res://src/net/party.gd")
const PartyState := preload("res://src/net/party_state.gd")
const NetSession := preload("res://src/net/net_session.gd")
const WordFilter := preload("res://src/net/word_filter.gd")
const ChoiceRow := preload("res://src/ui/choice_row.gd")
const Look := preload("res://src/ui/title_screen.gd")

const TINT := Color("5fc9c0")
const STATUS_TEXT := {"menu": "In the menus", "alone": "Playing alone", "lobby": "In a lobby", "match": "In a match"}
const SYNC_S := 0.2
const MENU_LEAVE := 0
const MENU_PROMOTE := 1

var net: Node
var party: Node
var identity: RefCounted
## main.gd: names, pages and the lobby.
var main: Control

var _panels: Array = []            # {"box": the column to fill, "wide": bool}
var _menu: PopupMenu
var _menu_id := ""
var _page: PopupPanel              # invite and join
var _by_address := false
var _notice := ""
var _sync_in := 0.0
## The last place I told the party, or null while I don't lead.
var _told: Variant = null
## Members I have made room for in the lobby I host.
var _roomed: Array = []
## The number of the last move I went along with.
var _followed := 0
var _was_active := false
var _shown := 0                    # hash of what the panels show
var _invited: Array = []           # Steam friends invited to this party
var _fields: Dictionary = {}       # what is typed on the page


func setup(p_main: Control) -> void:
	main = p_main
	net = main.net
	party = main.party
	identity = main.identity
	_by_address = party.steam == null
	party.changed.connect(_on_changed)
	party.notice.connect(func(text):
		print("[party] ", text)
		_say(text))
	party.invited.connect(func(): main.hint(Words.t("%s invites you to their party. You can answer in the menus.", party.invites[-1]["from"])))
	_menu = PopupMenu.new()
	_menu.id_pressed.connect(_on_menu)
	add_child(_menu)
	_page = PopupPanel.new()
	_page.theme = Look.menu_theme()
	_page.add_theme_stylebox_override("panel", Look._style(Look.INSET, TINT, 2, 14))
	add_child(_page)


## Show the party inside `parent`: a column on the title page, `wide` in the
## lobby.
func add_panel(parent: Control, wide: bool) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	parent.add_child(box)
	_panels.append({"box": box, "wide": wide})
	_fill(box, wide)


## May I pick a lobby myself? Only the leader moves a party.
func may_move() -> bool:
	return not party.active() or party.leading()


## Host a lobby, with seats for the whole party.
func host(port: int) -> void:
	var friends: int = party.state.members.size() - 1 if party.active() else 0
	if net.host(port, main._my_name(), party.kind == "steam") == OK and friends > 0:
		net.host_seat_party(friends, true)


# --- staying together ------------------------------------------------------------------

func _process(delta: float) -> void:
	_sync_in -= delta
	if _sync_in <= 0.0:
		_sync_in = SYNC_S
		_sync()
		# Steam pictures arrive late, and a lobby changes what can be joined.
		var now := hash([party.state.to_dict(), party.kind, party.invites, _notice, may_follow(),
			party.state.members.map(func(m): return _picture(m["id"]) != null)])
		if now != _shown:
			_shown = now
			for p in _panels:
				_fill(p["box"], p["wide"])


func _my_status() -> String:
	if main.hud.visible or net.draft != null:
		return "alone" if net.mode == NetSession.Mode.OFFLINE else "match"
	return "menu" if net.mode == NetSession.Mode.NONE else "lobby"


func _sync() -> void:
	var status := _my_status()
	party.set_me(main._my_name(), status)
	var hosting: bool = net.mode == NetSession.Mode.HOST
	if not hosting or not party.active():
		_roomed = []
	if not party.active():
		_told = null
		_followed = 0
		return
	if hosting and party.kind == "steam" and party.leading():
		net.host_through_steam()
	if hosting and status == "lobby":
		_make_room()
	if party.leading():
		_lead()
	else:
		_told = null
		if _wants_to_follow(status):
			_followed = party.where()["no"]
			if not _is_here(party.where()):
				follow()


func _lead() -> void:
	var place: Dictionary = net.place()
	if _told == null and not place.is_empty() and not party.where().is_empty():
		_told = place   # I was just made leader in the lobby we are all in
	if _told == null or _told != place:
		_told = place
		party.move_to(place)
		if not place.is_empty() and party.state.members.size() > 1:
			if party.followable(place).is_empty():
				_say(Words.t("Your party can't reach this lobby. Leave it and host again."))
			print("[party] leading to %s" % place)
	_followed = int(party.where().get("no", 0))


## Seats for members who came while I host.
func _make_room() -> void:
	var others: Array = party.state.members.filter(func(m): return m["id"] != party.me())
	var ids: Array = others.map(func(m): return m["id"])
	if ids.all(func(id): return _roomed.has(id)):
		return
	var outside: int = others.filter(func(m): return _roomed.is_empty() or m["status"] != "lobby").size()
	_roomed = ids
	net.host_seat_party(outside, false)


## Go along once per move, never out of a match, and not while the leader
## is in one: nobody could get in.
func _wants_to_follow(status: String) -> bool:
	var where: Dictionary = party.where()
	return not where.is_empty() and int(where["no"]) != _followed and ["menu", "lobby"].has(status) \
		and party.state.find(party.state.leader)["status"] != "match" and _no_dialog()


## A question or a list that is open gets its answer first.
func _no_dialog() -> bool:
	return get_window().get_embedded_subwindows().all(func(w): return w == _page or w == _menu)


## Is the leader's lobby the one I am in?
func _is_here(where: Dictionary) -> bool:
	var place: Dictionary = net.place()
	if place.is_empty() or where.is_empty():
		return false
	if where.has("steam"):
		return place.get("steam") is String and place["steam"] == where["steam"] or (place.has("hosting") and where["steam"] == party.me())
	if place.has("hosting"):
		return int(place["hosting"]) == int(where["port"]) and (where.has("mine") or IP.get_local_addresses().has(where["address"]))
	return place.get("address", "") == where["address"] and int(place.get("port", 0)) == int(where["port"])


func may_follow() -> bool:
	return party.active() and not party.leading() and not party.where().is_empty() and not _is_here(party.where())


## Go to the leader's lobby. If I dropped out of their running match, this
## takes me back into it.
func follow() -> void:
	var where: Dictionary = party.where()
	if where.is_empty():
		return
	_followed = int(where["no"])
	_page.hide()
	main._show_lobby()
	if where.has("steam"):
		net.join_steam(where["steam"], main._my_name())
	else:
		net.join(where["address"], int(where["port"]), main._my_name())
	main._refresh_lobby_ui()
	print("[party] following %s" % party.leader_name())


func _on_changed() -> void:
	if party.kind == "":
		_invited = []
	elif party.active():
		_notice = ""
		if not _was_active and not party.leading():
			_page.hide()
	_was_active = party.active()
	print("[party] %s" % (", ".join(party.state.members.map(func(m):
		return "%s%s (%s)" % ["*" if m["id"] == party.state.leader else "", m["name"], m["status"]])) if party.active() else "none"))
	main._refresh_lobby_ui()


func _say(text: String) -> void:
	_notice = text
	if _page.visible:
		_build_page()


# --- the panel ------------------------------------------------------------------------------

func _fill(box: VBoxContainer, wide: bool) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	box.add_child(head)
	var count: int = party.state.members.size()
	var title := _label(Words.t("Party  %d/%d", [count, PartyState.MAX_MEMBERS]) if party.active() else Words.t("Party"), 17, TINT.lightened(0.25))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var buttons: Container = head
	if party.active():
		var list: Container = HFlowContainer.new() if wide else VBoxContainer.new()
		list.add_theme_constant_override("separation", 4)
		box.add_child(list)
		for m in party.state.members:
			list.add_child(_chip(m, wide))
	if not wide:
		buttons = VBoxContainer.new()
		box.add_child(buttons)
	if may_follow():
		buttons.add_child(_button(Words.t("Join %s", party.leader_name()), follow, true))
	if count < PartyState.MAX_MEMBERS:
		buttons.add_child(_button(Words.t("Invite friends") if party.kind != "" or party.steam != null else Words.t("Invite or join friends"), open_page))
	if party.kind != "":
		buttons.add_child(_button(Words.t("Leave group") if party.active() else Words.t("Cancel"), party.leave))
	for i in party.invites:
		var row := HFlowContainer.new()
		box.add_child(row)
		var l := _label(Words.t("%s invites you to their party.", i["from"]), 14, Look.CREAM)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 200
		row.add_child(l)
		row.add_child(_button(Words.t("Join"), party.answer.bind(i["lobby"], true), true))
		row.add_child(_button(Words.t("No thanks"), party.answer.bind(i["lobby"], false)))
	if _notice != "":
		var l := _label(_notice, 13, Color(1, 0.85, 0.5))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(l)


## One member: picture, name, what they do, a crown for the leader.
func _chip(m: Dictionary, wide: bool) -> Button:
	var leader: bool = m["id"] == party.state.leader
	var mine: bool = m["id"] == party.me()
	var b := Button.new()
	b.name = "Member_" + m["id"]
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(128 if wide else 206, 40)
	b.tooltip_text = Words.t("%s%s\nRight-click for more.", [m["name"], Words.t(", the party leader") if leader else ""])
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, Look._style(TINT.darkened(0.55 if st == "hover" else 0.7), Look.GILT if leader else TINT.darkened(0.3), 2))
	b.button_mask = MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT
	b.pressed.connect(func(): _open_menu(m["id"], b.get_global_transform_with_canvas() * Vector2(0, b.size.y)))
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var pic := Control.new()
	pic.custom_minimum_size = Vector2(28, 28)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.draw.connect(_draw_member.bind(pic, m, leader))
	row.add_child(pic)
	var texts := VBoxContainer.new()
	texts.add_theme_constant_override("separation", -5)
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(texts)
	for t in [[str(m["name"]) + (Words.t(" (you)") if mine else ""), 14, Look.CREAM], [Words.t(STATUS_TEXT[m["status"]]), 11, Look.CREAM.darkened(0.25)]]:
		var l := _label(t[0], t[1], t[2])
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		texts.add_child(l)
	return b


func _picture(id: String) -> Texture2D:
	return identity.picture(id.to_int()) if party.kind == "steam" else null


func _draw_member(on: Control, m: Dictionary, leader: bool) -> void:
	var tex := _picture(m["id"])
	var r := Rect2(Vector2(0, (on.size.y - 28) / 2.0), Vector2(28, 28))
	if tex != null:
		on.draw_texture_rect(tex, r, false)
	else:
		on.draw_circle(r.get_center(), 13, Color.from_hsv(absi(hash(m["name"])) % 360 / 360.0, 0.55, 0.6), true, -1, true)
		on.draw_string(on.get_theme_default_font(), r.position + Vector2(0, 20), str(m["name"]).left(1).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 28, 16)
	if leader:
		var at := r.position + Vector2(6, -5)
		var crown := PackedVector2Array([Vector2(0, 11), Vector2(0, 2), Vector2(4, 6), Vector2(8, 0), Vector2(12, 6), Vector2(16, 2), Vector2(16, 11)])
		for i in crown.size():
			crown[i] += at
		on.draw_colored_polygon(crown, Color("ffd34d"))
		crown.append(crown[0])
		on.draw_polyline(crown, Color("4a3205"), 1.0, true)


# --- what can be done with a member -------------------------------------------------------------

func _open_menu(id: String, at := Vector2.ZERO) -> void:
	if party.state.find(id).is_empty():
		return
	_menu_id = id
	_menu.clear()
	if id == party.me():
		_menu.add_item(Words.t("Leave group"), MENU_LEAVE)
	else:
		_menu.add_item(Words.t("Make %s party leader", party.state.find(id)["name"]), MENU_PROMOTE)
		if not party.leading():
			_menu.set_item_disabled(0, true)
			_menu.set_item_text(0, Words.t("Only %s can pick a new leader", party.leader_name()))
	_menu.reset_size()
	var room := Vector2i(main.get_viewport_rect().size) - _menu.size
	_menu.position = Vector2i(at).min(room).max(Vector2i.ZERO)
	_menu.popup()


func _on_menu(what: int) -> void:
	if what == MENU_LEAVE:
		party.leave()
	else:
		party.promote(_menu_id)


# --- inviting and joining -------------------------------------------------------------------------

func open_page() -> void:
	_notice = ""
	if party.kind != "":
		_by_address = party.kind == "address"
	_build_page()
	_page.popup_centered(Vector2i(520, 0))


func _build_page() -> void:
	for c in _page.get_children():
		_page.remove_child(c)
		c.queue_free()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	_page.add_child(col)
	col.add_child(_label(Words.t("Your party"), 22, TINT.lightened(0.3)))
	_text(col, Words.t("Your party joins every lobby the leader joins or hosts. The first one to invite someone leads."))
	if party.steam != null and party.kind == "":
		var ways := ChoiceRow.new()
		ways.setup([{"text": Words.t("Steam friends")}, {"text": Words.t("By address")}], TINT)
		ways.select(int(_by_address))
		ways.picked.connect(func(i):
			_by_address = i == 1
			_build_page())
		col.add_child(ways)
	if _by_address:
		_build_address(col)
	else:
		_build_steam(col)
	if _notice != "":
		var l := _text(col, _notice)
		l.add_theme_color_override("font_color", Color(1, 0.85, 0.5))
	var close := _button(Words.t("Close"), _page.hide)
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	col.add_child(close)
	_page.reset_size()


func _build_steam(col: Control) -> void:
	var friends: Array = party.steam.friends()
	if friends.is_empty():
		_text(col, Words.t("None of your Steam friends is online."))
		return
	_text(col, Words.t("Friends need to have the game open to answer."))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = mini(friends.size() * 40, 320)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for f in friends:
		var row := HBoxContainer.new()
		list.add_child(row)
		var pic := TextureRect.new()
		pic.custom_minimum_size = Vector2(30, 30)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.texture = identity.picture(f["id"])
		row.add_child(pic)
		var l := _label(f["name"] + (Words.t("  (in the game)") if f["playing"] else ""), 16, Look.CREAM)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		if not party.state.find(str(f["id"])).is_empty():
			row.add_child(_label(Words.t("In your party"), 14, TINT))
			continue
		var b := _button(Words.t("Invited") if _invited.has(f["id"]) else Words.t("Invite"), Callable())
		b.pressed.connect(func():
			if party.invite(f["id"]):
				_invited.append(f["id"])
				b.text = Words.t("Invited")
			else:
				_say(Words.t("Steam could not send the invite. Try again in a moment.")))
		row.add_child(b)


## Without a store there is no friends list: one opens the party, the others
## type the address.
func _build_address(col: Control) -> void:
	if party.active():
		if party.opened_by_me():
			var mine := Array(IP.get_local_addresses()).filter(func(a): return a.contains(".") and not PartyState.is_loopback(a) and not a.begins_with("169.254."))
			_text(col, Words.t("Your party is open. Friends press \"Invite or join friends\" and join with this address and port %d:", party.port))
			col.add_child(_label(Words.t("   or   ").join(mine) if not mine.is_empty() else "127.0.0.1", 20, Color.WHITE))
			_text(col, Words.t("That works in the same home. Over the internet they need your public address, and your router has to let UDP ports %d and %d through.", [party.port, int(main.port_spin.value)]))
			_text(col, Words.t("The party ends when you leave it, because it runs on your computer."))
		else:
			_text(col, Words.t("Friends join with the same address and port that you used: %s, port %d.", [party.address_used, party.port]))
		return
	if identity.store() == "":
		var row := _row(col, Words.t("Your name"))
		var name_edit := _edit(row, main.name_edit.text)
		name_edit.text_changed.connect(func(t): main.name_edit.text = t)
	var port := _edit(_row(col, Words.t("Party port")), str(_fields.get("port", Party.DEFAULT_PORT)))
	port.text_changed.connect(func(t): _fields["port"] = t)
	var open := _button(Words.t("Open a party"), func():
		if party.open(_port(port), main._my_name()) == OK:
			open_page(), true)
	col.add_child(open)
	col.add_child(HSeparator.new())
	_text(col, Words.t("Or join a friend's party:"))
	var line := _row(col, Words.t("Address"))
	var address := _edit(line, str(_fields.get("address", "")))
	address.placeholder_text = "192.168.1.20"
	address.text_changed.connect(func(t): _fields["address"] = t)
	line.add_child(_button(Words.t("Join"), func():
		if address.text.strip_edges() != "":
			party.join_address(address.text.strip_edges(), _port(port), main._my_name()), true))


func _port(edit: LineEdit) -> int:
	return clampi(edit.text.to_int(), 1024, 65535)


# --- small parts ------------------------------------------------------------------------------------

func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _text(parent: Control, text: String) -> Label:
	var l := _label(text, 14, Look.CREAM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 480
	parent.add_child(l)
	return l


func _row(parent: Control, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var l := _label(text, 15, Look.CREAM)
	l.custom_minimum_size.x = 100
	row.add_child(l)
	return row


func _edit(parent: Control, text: String) -> LineEdit:
	var e := LineEdit.new()
	e.text = text
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(e)
	return e


func _button(text: String, on_press: Callable, strong := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 32
	b.add_theme_font_size_override("font_size", 14)
	if strong:
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, Look._style(TINT.darkened(0.45 if st == "normal" else 0.3), TINT, 2))
	if on_press.is_valid():
		b.pressed.connect(on_press)
	return b
