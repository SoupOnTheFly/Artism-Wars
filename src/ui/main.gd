## Entry scene: title screen, lobby (Singleplayer / Host / Join), the match HUD and the
## result screen. All match logic lives in the simulation and NetSession;
## this script only turns input into commands and state into widgets.
##
## Automation flags (after `--` on the Godot command line), used by
## tools/net_smoke.sh and handy for local testing:
##   --offline | --host | --join=ADDRESS   start without the lobby
##   --port=7777 --name=NAME --time-limit=MINUTES --sim-speed=N (host only)
##   --map=straight|lanes2|lanes3|lanes4|u|h|m|s  battlefield for --offline and --host
##   --waves=LEVEL,COUNT  boss waves instead of a battle (0 waves: endless)
##   --monsters         neutral monsters on, for --offline and --host
##   --preset=ID      lobby preset (learn, outnumbered, full_squads, mixed)
##   --tutorial[=auto]  start the tutorial match; "auto" follows every hint
##                      by itself, then plays on. A lesson's name instead
##                      (tutorial_guide.gd LESSONS) stops there
##   --draft          let everyone pick families in turns before the match
##   --auto-draft     pick the first free family whenever it is my turn
##   --party-open     open a party by address (--party-port=7778)
##   --party-join=ADDRESS  join one, and --party-ready: press Ready in lobbies
##   --party-promote=NAME  as leader, hand the lead to NAME once they are here
##   --party-host=N   as leader of N members, host a lobby and start the match
##   --party-page     show the page with invites
##   --auto-tents=N   buy the loadout's paintings in turn until N are owned;
##                    the first one is planned during the opening pause
##   --select-spot=C,R  select a yard spot at start (for screenshots);
##                      "first" selects my first painting once it is up
##   --select-pad=N     select ridge pad N (0-4, five more per extra lane)
##   --select-tower=KIND  select my team's fixed tower (outer, inner, guard)
##   --select-worker=ID select a worker ("lead") at start
##   --menu=PAGE        command card page for --select-worker (build_anime, towers)
##   --place=BUILDING   start placing a painting (shows the ghost)
##   --select-unit      select my first troop once one is out (or a hero)
##   --press=SLOT       press a command card slot once its button is there
##   --hover=SLOT       show the tooltip of a command card slot (0-11)
##   --auto-lane=N      send my paintings' troops down lane N (1 = top)
##   --auto-spawns-off=N  stop my first N troop paintings from sending troops
##   --auto-tower=N     build a Lookout on ridge pad N when affordable
##   --auto-hero=ID     paint the Hero Painting and summon hero ID
##   --quit-on-result print a RESULT line and exit when the match ends
##   --rematches=N    play N rematches before --quit-on-result applies
##   --surrender-at=SECONDS  call a surrender vote at this match time
##   --auto-vote=yes|no  answer a teammate's vote
##   --say=TEXT --say-at=SECONDS  write in the chat, "team:TEXT" to my team
##   --say-after=TEXT   write in the chat on the statistics page
##   --vote-art         vote in the Gallery of Shame after the match: the first
##                      drawing I may call the best, the last one the worst
##   --screenshot-report=SECONDS  take the screenshot this long after the result
##   --leave-at=SECONDS  leave the match like the options menu does, then quit
##   --drop-at=SECONDS  quit abruptly at this match time (rejoin testing)
##   --screenshot=PATH --screenshot-at=SECONDS   save the window and exit
##   --screenshot-game=SECONDS  take it at this match time instead
##   --camera=fit|fight|ridge|hero|boss|monster|tower:outer  framing for the screenshot
##   --no-hud           leave the HUD out of the screenshot
##   --mute             start with the sound off (M toggles in a match)
##   --options[=PAGE]   open the options menu: audio, video, game, access or keys
##   --set=KEY:VALUE,.. change options for this run, like
##                      --set=access/team_colors:yellow_purple,ui/scale:1.3
##   --language=CODE    show every text in this language (en, de, es, fr, pl,
##                      pt_BR, ru, ja, ko, zh_CN); automated runs are English
##   --screen=PAGE      open a menu page: home, loadout, shop, map_skins,
##                      artist_skins, achievements, mastery, first, lobby, studio
##   --role=N           with --screen=studio: open the family's Nth role
##                      (0 tank ... 3 siege, 4 melee hero, 5 ranged hero)
##   --auto-art         fill the player-made family with the art studio's
##                      example drawing and bring it to battle
##   --loadout=A,B,C    bring these families, owned or not
##   --skin=ID          vote for this map skin
##   --artist=ID        wear this Artist skin ("mine" with --auto-art)
##   --profile=PATH     use this saved profile. Runs with --offline, --host,
##                      --join or --screen otherwise keep a throwaway one,
##                      so automation never touches the player's Paint.
##                      Those runs also ignore the saved options.
##   --steam            use the Steam profile; those runs otherwise leave Steam alone
##   --drawings=DIR     keep drawings in this folder; without it those runs
##                      save none
extends Control

const Words := preload("res://src/text/words.gd")
const AbilityText := preload("res://src/ui/ability_text.gd")
const NetSession := preload("res://src/net/net_session.gd")
const MatchHost := preload("res://src/sim/match_host.gd")
const Presentation := preload("res://src/ui/presentation.gd")
const GameView := preload("res://src/ui/game_view.gd")
const Simulation := preload("res://src/sim/simulation.gd")
const Bot := preload("res://src/sim/bot.gd")
const Lobby := preload("res://src/sim/lobby.gd")
const ChoiceRow := preload("res://src/ui/choice_row.gd")
const SlotBox := preload("res://src/ui/slot_box.gd")
const Minimap := preload("res://src/ui/minimap.gd")
const CommandCard := preload("res://src/ui/command_card.gd")
const UserSettings := preload("res://src/ui/user_settings.gd")
const Keybinds := preload("res://src/ui/keybinds.gd")
const OptionsMenu := preload("res://src/ui/options_menu.gd")
const HudIcon := preload("res://src/ui/hud_icon.gd")
const Profile := preload("res://src/ui/profile.gd")
const TrophyPage := preload("res://src/ui/trophy_page.gd")
const TitleScreen := preload("res://src/ui/title_screen.gd")
const Sprites := preload("res://src/ui/sprites.gd")
const ArtStudio := preload("res://src/ui/art_studio.gd")
const DrawingLibrary := preload("res://src/art/drawing_library.gd")
const Drawing := preload("res://src/art/drawing.gd")
const Puppet := preload("res://src/art/puppet.gd")
const ChatBox := preload("res://src/ui/chat_box.gd")
const MatchReport := preload("res://src/ui/match_report.gd")
const ShameGallery := preload("res://src/ui/shame_gallery.gd")
const ArtVote := preload("res://src/net/art_vote.gd")
const PlayerIdentity := preload("res://src/platform/player_identity.gd")
const Party := preload("res://src/net/party.gd")
const PartyUi := preload("res://src/ui/party_ui.gd")
const WaveUi := preload("res://src/ui/wave_ui.gd")
const DraftPage := preload("res://src/ui/draft_page.gd")
const SkinRoll := preload("res://src/ui/skin_roll.gd")
const Tutorial := preload("res://src/ui/tutorial.gd")
const TutorialGuide := preload("res://src/ui/tutorial_guide.gd")
const WordFilter := preload("res://src/net/word_filter.gd")

const PAGE_ROOM := Vector2(1280, 720)
const MAP_ORDER := ["straight", "lanes2", "lanes3", "lanes4", "u", "h", "m", "s"]

var net: Node
var party: Node
var party_ui: Node
var wave_ui := WaveUi.new()
var presentation: RefCounted
var view: Node3D
var state: Dictionary = {}
var settings: Dictionary = {}

## Paint, unlocked families and loadout saved on this computer.
var profile: RefCounted
var title_layer: CanvasLayer
var title: Control
var studio: Control
## The player's drawings and the family they make up.
var library: RefCounted
## Drawings being turned into sprites: worker task -> {"seat", "units",
## "match", "baked"}. Seat -1 is my own set for the menus.
var _baking: Dictionary = {}
## The drawing each of my creatures shows in the menus: unit id -> hash.
var _worn_art: Dictionary = {}
## The page the studio goes back to, and whether that came from the lobby.
var _studio_from: Array = ["home", false]
var _match_no := 0
var loadout_label: Label
## Paint is paid once per match, even if its result shows again.
var _match_paid := false
var _match_news: Dictionary = {}   # what the match brought (profile.record_match)
var _push_shown := false

# Lobby widgets
var lobby: PanelContainer
var lobby_layer: CanvasLayer
var name_edit: LineEdit
## The store profile that names the player; its row replaces the typed one.
static var identity := PlayerIdentity.new()   # once per run, also over a restart
var profile_row: HBoxContainer
var profile_picture: TextureRect
var profile_name: Label
var address_edit: LineEdit
var port_spin: SpinBox
var length_box: VBoxContainer      # battles only
var length_row: ChoiceRow         # match length, "Custom" last
var length_hint: Label
var custom_row: HBoxContainer     # the stepper of a custom length
var custom_label: Label
var custom_buttons: Array = []
## Minutes of the custom length, and whether the host is setting one.
var _custom_minutes := 7
var _custom_open := false
var map_row: ChoiceRow
var draft_row: ChoiceRow          # bring your own families, or draft them
var draft_page: Control
var change_button: Button          # to the loadout page
var start_button: Button
var preset_row: ChoiceRow
var quick_card: PanelContainer
var team_cards: VBoxContainer       # both teams' seats
var foe_card: PanelContainer        # the other team's seats
var join_row: Control               # everything only needed outside a session
var join_buttons: Array = []       # Host and Join, the leader's while in a party
var leave_button: Button
var ready_check: CheckBox
var party_card: VBoxContainer
var slot_rows: Array = []          # per slot: {name: Label, who: ChoiceRow, sit: Button}
var lobby_problem: Label
var lobby_status: Label

# HUD widgets
var hud: CanvasLayer
var coin_label: Label
var food_label: Label
var clock_label: Label
var monster_label: Label         # the neutral monster and blessings, under the clock
var sync_label: Label
var options: CanvasLayer
var vote_panel: PanelContainer
var vote_title: Label
var vote_count: Label
var vote_buttons: HBoxContainer
## My team's latest surrender vote as the host announced it (surrender.gd).
var _vote: Dictionary = {}
var _console_root: Control
## The bottom right corner: what is selected, then the command card. Both
## hug their content, so the battlefield shows (and takes clicks) around them.
var console: HBoxContainer
var sel_pane: PanelContainer
var sel_info: VBoxContainer
var card_pane: PanelContainer
var portrait_bar: GridContainer
var message_label: Label
var tip_panel: PanelContainer
var tip_title: Label
var tip_body: RichTextLabel
var minimap: Control
var portrait: TextureRect
var sel_name: Label
var sel_sub: Label
## The longer help about the selection, shown when pointing at its panel.
var _sel_help := ""
var _sel_hover := false
## Fixed stat chart for troops, heroes and towers: same places every time.
var stat_grid: GridContainer
var _stat_cells: Dictionary = {}
## Mike likes color coding: every stat keeps one color across the chart
## and the tooltips.
const STAT_COLORS := {
	"Health": Color(0.45, 0.95, 0.45), "HP": Color(0.45, 0.95, 0.45),
	"Damage per second": Color(1, 0.45, 0.4), "Damage": Color(1, 0.45, 0.4),
	"Attack type": Color(1, 0.6, 0.9), "Attack speed": Color(1, 0.68, 0.3),
	"Range": Color(1, 0.9, 0.35), "Armor": Color(0.55, 0.75, 1),
	"Move speed": Color(0.45, 0.95, 0.95), "Mana": Color(0.5, 0.6, 1),
	"NEW": Color(1, 0.85, 0.3), "STRONGER": Color(1, 0.85, 0.3), "Strong against": Color(1, 0.6, 0.9),
	"coins": Color(1, 0.82, 0.3), "Mends": Color(0.45, 0.95, 0.45),
}
## Chart cells in reading order, two per row: stat and its short label.
const STAT_CELLS := [["Damage", "Damage"], ["Range", "Range"], ["Attack speed", "Every"], ["Armor", "Armor"], ["Move speed", "Speed"], ["Mends", "Mends"]]
var hp_bar: ProgressBar
var mana_bar: ProgressBar
var work_bar: ProgressBar
var prod_bar: ProgressBar
var card: GridContainer
## The selected worker's waiting orders.
var list_row: HBoxContainer
## What is selected: {} or {kind: "worker"|"unit"|"painting"|"site"|"pad", ...}.
var sel: Dictionary = {}
## Command card page: "" for the main page, "build_<family>" or "heroes".
var menu := ""
## The painting whose Sell button waits for a Yes or No, or -1 (Mike, Dec 26).
var selling := -1
var tower_lane := 0   # the lane the Towers page shows
## Painting being placed: {building} or {}.
var placing: Dictionary = {}
var _last_msg := ""
# Opening countdown in the middle of the screen (GDD: warmup pause).
var countdown_box: VBoxContainer
var countdown_title: Label
var countdown_num: Label
var countdown_bar: ProgressBar
var _cd_shown := -1          # whole seconds last shown, -1 = not counting
var _cd_pop := 0.0           # number "pop" animation, 1 -> 0
var _cd_go := 0.0            # seconds left on the "paint!" flash
var _msg_age := 0.0
## Read-only Simulation whose state is replaced by each snapshot, so the
## HUD asks the same rule questions (prices, locks, refunds) as the host.
var query: RefCounted
## The MVP ceremony and statistics page.
var result_panel: Control
var gallery: Control                # the Gallery of Shame, before the statistics
var gallery_button: Button
var _gallery_votes: Array = [0, 0]   # how many are through voting, of how many
var chat: PanelContainer
var chat_button: Button
var _chat_home: Control
var _report_age := -1.0
var rematch_button: Button
var return_button: Button
var tutorial: Control

# Automation
var args: Dictionary = {}
## The game started over to change its language.
static var _restarted := false
var _auto_timer: float = 0.0
var _mismatches := 0
var _checkpoints := 0
var _shot_timer := 0.0
var _shot_taken := false
var _result_exit_code := -1
var _select_tower_kind := ""


## The build's version (project.godot application/config/version), bumped
## on every merge so a player can tell which build they have.
static func version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "dev"))


func _ready() -> void:
	_parse_args()
	var automated := args.has("offline") or args.has("host") or args.has("join") or args.has("screen") or args.has("tutorial") or args.has("party-open") or args.has("party-join")
	if automated:
		UserSettings.path = ""
	UserSettings.force_mute = args.has("mute")
	if not _restarted:
		UserSettings.load_saved()
		if args.has("language"):
			UserSettings.put("language/code", args["language"])
		for pair in str(args.get("set", "")).split(",", false):
			var key := pair.get_slice(":", 0)
			var text := pair.get_slice(":", 1)
			UserSettings.put(key, text if UserSettings.DEFAULTS[key] is String else str_to_var(text))
		UserSettings.apply_all(get_window())
	Words.use(UserSettings.language())
	Words.use_font()
	# Texts are translated where they are made. The engine must not look for
	# more: a player may be called "Save".
	get_window().auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	presentation = Presentation.load_default()
	presentation.palette_id = UserSettings.value("access/team_colors")
	get_window().title = "Artism Wars v" + version()
	net = NetSession.new()
	net.name = "Net"
	add_child(net)
	if not net.catalog.is_valid():
		push_error("Rule catalog is invalid:\n" + "\n".join(net.catalog.errors))
	view = GameView.new()
	view.visible = false
	add_child(view)
	view.picked.connect(_on_picked)
	view.ground_right_clicked.connect(_on_ground_right_clicked)
	view.box_picked.connect(_on_box_picked)
	profile = Profile.new(net.catalog, str(args.get("profile", "" if automated else Profile.FILE)))
	if args.has("loadout"):
		profile.loadout = net.catalog.clean_loadout(Array(str(args["loadout"]).split(",")))
	net.set_loadout(profile.loadout)
	net.set_mastery(profile.trophies.levels_of(net.catalog.families))
	if args.has("skin"):
		profile.chosen["map"] = str(args["skin"])
	net.set_skins(profile.owned_skins("map"), profile.chosen_skin("map"))
	if args.has("artist") or args.has("auto-art"):
		profile.chosen["artist"] = str(args.get("artist", Sprites.OWN_SKIN))
	if args.has("drawings"):
		library = DrawingLibrary.new(str(args["drawings"]), str(args["drawings"]).get_base_dir())
	else:
		library = DrawingLibrary.new("" if automated else DrawingLibrary.player_folder())
	if args.has("auto-art"):
		var knight: Dictionary = library.add(Drawing.example())
		var made: Array = net.catalog.progression["player_made"]
		library.add_family(made)
		library.family_names = {made[0]: Words.t("Scribbles"), made[1]: Words.t("Doodles")}
		library.points = {"custom_1_tank": {"health": 5, "damage": 3, "attack_speed": 1, "armor": 0, "spell": "soup"},
			"custom_2_support": {"health": 3, "damage": 3, "attack_speed": 1, "spell_power": 5, "spell": "rally"},
			"custom_hero_ranged": {"health": 2, "damage": 2, "attack_speed": 3, "spell_power": 5, "spell": "patch_up"}}
		for line in net.catalog.drawn_lines(library.families):
			library.put(line["units"][0], knight)
		library.put(Sprites.ARTIST, library.add(Drawing.example_artist()))
		if not args.has("loadout"):
			profile.loadout = net.catalog.clean_loadout(library.families + profile.loadout)
			net.set_loadout(profile.loadout)
	if (not automated or args.has("steam")) and not _restarted:
		identity.connect_steam(PlayerIdentity.steam_singleton())
	party = Party.new()
	party.name = "Party"
	party.rules = net.catalog.version
	add_child(party)
	if identity.store() == "Steam":
		party.use_steam(PlayerIdentity.steam_singleton())
	wave_ui.setup(self)
	_build_lobby()
	_build_title()
	_build_hud()
	_build_draft()
	_build_options()
	party_ui = PartyUi.new()
	add_child(party_ui)
	party_ui.setup(self)
	party_ui.add_panel(title.party_corner, false)
	party_ui.add_panel(party_card, true)
	_reset_local_lobby()
	net.status.connect(_on_status)
	net.lobby_changed.connect(_on_lobby_changed)
	net.draft_changed.connect(_on_draft_changed)
	net.match_started.connect(_on_match_started)
	net.snapshot.connect(_on_snapshot)
	net.events.connect(_on_events)
	net.verified.connect(_on_verified)
	net.result.connect(_on_result)
	net.session_ended.connect(_on_session_ended)
	net.back_to_lobby.connect(_return_to_lobby)
	net.art_received.connect(_on_art_received)
	net.gallery_opened.connect(_on_gallery_opened)
	net.gallery_voted.connect(func(through, voters): _gallery_votes = [through, voters])
	net.gallery_closed.connect(_on_gallery_closed)
	_dress_menus()
	if automated and not args.has("screen"):
		_show_lobby()
	elif str(args.get("screen", "home")) == "lobby":
		if args.has("waves"):
			_auto_waves(net.lobby)
		_show_lobby()
	else:
		_show_title(str(args.get("screen", "home")))
	_auto_start()
	if args.has("options"):
		_open_options(str(args["options"]))


# --- options menu --------------------------------------------------------------

func _build_options() -> void:
	options = OptionsMenu.new()
	options.has_music = presentation.sounds().has("music")
	for id in UserSettings.CHOICES["access/team_colors"]:
		options.palettes[id] = str(presentation.data["team_palettes"][id]["name"])
	options.behind = [title, lobby, result_panel, gallery]
	add_child(options)
	get_viewport().size_changed.connect(_fit_pages)
	_fit_pages()
	options.opened.connect(_on_options_toggled)
	options.closed.connect(_on_options_toggled)
	options.shadows_changed.connect(view.apply_shadows)
	options.colors_changed.connect(_recolor)
	options.sample_wanted.connect(func(): view.sfx.play_sample(presentation.sounds()))
	options.keys_changed.connect(func():
		if hud.visible:
			_refresh_hud())


## The player picked other team colors or health bars.
func _recolor() -> void:
	var was: String = presentation.palette_id
	presentation.palette_id = UserSettings.value("access/team_colors")
	view.recolor()
	if was == presentation.palette_id:
		return
	_build_team_cards()
	_refresh_lobby_ui()
	if hud.visible:
		minimap.recolor()
		_refresh_hud()


## A speaker button that leads straight to the volumes.
func _speaker_button() -> Button:
	var b := Button.new()
	b.tooltip_text = Words.t("Volume")
	b.custom_minimum_size = Vector2(30, 30)
	b.focus_mode = Control.FOCUS_NONE
	b.flat = true
	var icon := HudIcon.new("sound", 26)
	icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	b.add_child(icon)
	b.pressed.connect(_open_options.bind("audio"))
	return b


## Speakers are crossed out while there is no sound.
func _show_sound_state() -> void:
	get_tree().call_group("sound_icons", "queue_redraw")


## Playing alone, the match waits while the menu is open; with other people
## in it, it goes on.
func _open_options(page: String = "") -> void:
	var note := ""
	if hud.visible:
		note = Words.t("The match is paused.") if net.mode == NetSession.Mode.OFFLINE else Words.t("The match goes on while this is open.")
	options.match_actions = _match_actions()
	options.open(page, note)


## The full-screen pages are laid out for PAGE_ROOM. With a large interface
## they shrink back until they fit; the match itself uses the full size.
func _fit_pages() -> void:
	var room := get_viewport().get_visible_rect().size
	var k := minf(1.0, minf(room.x / PAGE_ROOM.x, room.y / PAGE_ROOM.y))
	for page: Control in [title, studio, draft_page, result_panel, gallery]:
		page.set_anchors_preset(Control.PRESET_TOP_LEFT)
		page.position = Vector2.ZERO
		page.scale = Vector2(k, k)
		page.size = room / k


# --- leaving and surrendering ----------------------------------------------------

func _match_actions() -> Array:
	if not hud.visible or result_panel.visible:
		return []
	var out: Array = [{"text": Words.t("Leave match"), "ask": _ask_leave, "fn": _leave_match}]
	# Alone against bots on this computer, leaving is all there is.
	if net.mode != NetSession.Mode.OFFLINE:
		out.append({"text": Words.t("Surrender"), "ask": _ask_surrender, "fn": _vote_surrender.bind(true)})
	return out


func _ask_leave() -> Dictionary:
	var text := Words.t("The match ends here and doesn't count: no win, no loss and no Paint.")
	if net.mode == NetSession.Mode.HOST and net.players().size() > 1:
		text = Words.t("You are hosting, so the match ends for everyone, with no winner and no Paint. To let it count, call a surrender vote instead.")
	elif net.mode == NetSession.Mode.CLIENT:
		text = Words.t("The match goes on without you, and a bot takes your seat after %d seconds. You earn no Paint unless you come back: press Join in the lobby while the match is still running.", (int(net.catalog.economy["takeover_ticks"]) / net.catalog.tps))
	return {"text": text, "yes": Words.t("Leave match")}


func _leave_match() -> void:
	var was: int = net.mode
	print("[left] tick %d" % int(state.get("tick", 0)))
	net.leave()
	_return_to_lobby()
	_on_status(Words.t("You left the match. Press Join to return while it is still running.") if was == NetSession.Mode.CLIENT else Words.t("You left the match."))


func _ask_surrender() -> Dictionary:
	var rules: Dictionary = net.catalog.economy["surrender"]
	var tick := int(state.get("tick", 0))
	if not _vote.is_empty() and _vote["over"] == "":
		return {"text": Words.t("Your team is already voting. Answer at the top of the screen."), "yes": ""}
	var opens := maxi(int(rules["after"]), int(_vote.get("again", 0)))
	if tick < opens:
		return {"text": Words.t("Your team can vote to surrender in %d seconds.", ceili(float(opens - tick) / net.catalog.tps)), "yes": ""}
	var full_after := int(net.catalog.progression["paint"]["full_after_seconds"])
	var less := Words.t(", but less than in a match of %d minutes or more", (full_after / 60)) if tick / net.catalog.tps < full_after else ""
	var mates := 0
	for s in settings["seats"]:
		if str(s.get("kind", "human")) == "human" and int(s["team"]) == view.my_team:
			mates += 1
	if mates == 1:
		return {"text": Words.t("You are the only player on your team, so the match ends at once and the other team wins. You still earn Paint%s.", less), "yes": Words.t("Surrender")}
	return {"text": Words.t("Your teammates get %d seconds to answer. If more than half of your team's players agree, the other team wins. Everyone still earns Paint%s.", [int(rules["vote"]) / net.catalog.tps, less]), "yes": Words.t("Call the vote")}


func _vote_surrender(yes: bool) -> void:
	net.send_command({"type": "surrender_vote", "yes": yes})


func _build_vote_panel() -> void:
	vote_panel = PanelContainer.new()
	vote_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	vote_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	vote_panel.offset_top = 40
	vote_panel.theme = TitleScreen.menu_theme()
	vote_panel.add_theme_stylebox_override("panel", _style(Color(WOOD, 0.96), GILT, 2, 4, 10))
	vote_panel.visible = false
	hud.add_child(vote_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	vote_panel.add_child(box)
	vote_title = _outlined(Label.new(), 17, Color(1, 0.93, 0.75))
	vote_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(vote_title)
	vote_count = _outlined(Label.new(), 14)
	vote_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(vote_count)
	vote_buttons = HBoxContainer.new()
	vote_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	vote_buttons.add_theme_constant_override("separation", 10)
	box.add_child(vote_buttons)
	for choice in [[Words.t("Surrender"), true], [Words.t("Keep fighting"), false]]:
		var b := Button.new()
		b.text = choice[0]
		b.custom_minimum_size = Vector2(130, 38)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_vote_surrender.bind(choice[1]))
		vote_buttons.add_child(b)


## News of a vote. Only the team that is voting sees it.
func _on_vote(e: Dictionary) -> void:
	if int(e["team"]) != view.my_team:
		return
	var was: String = _vote.get("over", "none")
	_vote = e
	if e["over"] == "" and was != "":
		print("[vote] seat %d asks" % int(e["by"]))
		if args.has("auto-vote") and not e["yes"].has(net.my_seat):
			_vote_surrender(str(args["auto-vote"]) == "yes")
	elif e["over"] == "failed":
		print("[vote] failed %d/%d" % [e["yes"].size(), int(e["needed"])])
		message_label.text = Words.t("Your team fights on: %d of the %d votes needed to surrender.", [e["yes"].size(), int(e["needed"])])
	_refresh_vote()


func _refresh_vote() -> void:
	vote_panel.visible = not _vote.is_empty() and _vote["over"] == "" and not result_panel.visible
	if not vote_panel.visible:
		return
	var by := Words.t("Your teammate")
	for s in settings["seats"]:
		if int(s["seat"]) == int(_vote["by"]):
			by = Words.t("You") if int(s["seat"]) == net.my_seat else WordFilter.clean_name(str(s.get("name", by)))
	vote_title.text = Words.t("%s asked to surrender", by)
	var left := maxi(int(_vote["ends"]) - int(state.get("tick", 0)), 0)
	vote_count.text = Words.t("%d of %d votes needed, %d against. %d s left.", [_vote["yes"].size(), int(_vote["needed"]), _vote["no"].size(), ceili(float(left) / net.catalog.tps)])
	vote_buttons.visible = not (_vote["yes"] + _vote["no"]).has(net.my_seat)
	vote_panel.reset_size()


func _on_options_toggled() -> void:
	if options.visible:
		chat.close()
	_show_sound_state()
	_update_pause()


## Alone, the match waits for the options menu and for the tutorial's texts.
func _update_pause() -> void:
	net.paused = (options.visible or tutorial.reading) and net.mode == NetSession.Mode.OFFLINE


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		UserSettings.focused = what == NOTIFICATION_APPLICATION_FOCUS_IN
		UserSettings.apply_audio()


# --- title screen --------------------------------------------------------------

func _build_title() -> void:
	title_layer = CanvasLayer.new()
	add_child(title_layer)
	title = TitleScreen.new()
	title_layer.add_child(title)
	title.setup(net.catalog, presentation, profile)
	title.language_locked = func() -> String:
		return Words.t("Leave your party first. Then you can change the language.") if party.active() else ""
	title.language_picked.connect(_change_language)
	title.play_pressed.connect(_show_lobby)
	title.closed.connect(_show_lobby)
	title.tutorial_pressed.connect(_start_tutorial)
	title.loadout_changed.connect(func(fams):
		net.set_loadout(fams)
		_pack_drawings())   # and a new family unlocks its ability
	title.skins_changed.connect(func(kind):
		if kind == "artist":
			_dress_menus()
		else:
			net.set_skins(profile.owned_skins("map"), profile.chosen_skin("map")))
	studio = ArtStudio.new()
	title_layer.add_child(studio)
	studio.owns = profile.owns
	studio.setup(net.catalog, presentation, library, title.sprites)
	studio.family_changed.connect(_dress_menus)
	studio.points_changed.connect(_pack_drawings)
	studio.artist_drawn.connect(func(): profile.choose_skin("artist", Sprites.OWN_SKIN))
	title.artist_studio_pressed.connect(func():
		_show_title("studio")
		studio.start_artist())
	studio.closed.connect(func():
		_show_title(_studio_from[0], _studio_from[1])
		_studio_from = ["home", false])
	title.family_studio_pressed.connect(_open_family)
	title.new_family_pressed.connect(func():
		var f: String = studio.new_family()
		if f != "":
			title.put_in_slot(f)
			_open_family(f))
	title.options_pressed.connect(_open_options)
	title.volume_pressed.connect(_open_options.bind("audio"))
	title.studio_pressed.connect(func(): _show_title("studio"))


## Draw one of my families, from the loadout page. The studio's Back leads
## there again.
func _open_family(family: String) -> void:
	_studio_from = ["loadout", title.is_from_outside()]
	_show_title("studio")
	studio.pick_family(family)


## Every screen is made with its texts, so the game starts over in the new
## language. Only from the title pages, and never in a party: its connection
## would be lost.
func _change_language(code: String) -> void:
	if party.active():
		return
	UserSettings.put("language/code", code)
	_restarted = true
	get_tree().reload_current_scene()


func _show_title(page: String, from_lobby: bool = false) -> void:
	lobby_layer.visible = false
	title_layer.visible = true
	title.visible = page != "studio"
	if page == "studio":
		studio.open(int(args.get("role", -1)))
	else:
		title.open(page, from_lobby)


# --- player drawings --------------------------------------------------------------

## Menus show my families as I drew and named them; so does the next match.
func _dress_menus() -> void:
	if profile.set_mine(library.mine(net.catalog.progression["player_made"])):
		net.set_loadout(profile.loadout)
	presentation.forget_names(true)
	presentation.my_family_names = {}
	for f in profile.mine:
		presentation.my_family_names[f] = str(library.family_names.get(f, "")).strip_edges()
	# My own Artist shows in the menus, and goes along only while I wear it.
	var artist: Array = library.looks([ArtStudio.ARTIST_LINE])
	title.artist_painted = not artist.is_empty()
	var skin: String = profile.chosen_skin("artist")
	if skin == Sprites.OWN_SKIN and artist.is_empty():
		skin = ""
	net.set_artist(skin)
	_pack_drawings()
	var worn := {}
	for a in library.looks(net.catalog.drawn_lines(profile.mine)) + artist:
		presentation.name_drawings(-1, a["units"], a["names"])
		var look: int = hash(a["data"])
		for u in a["units"]:
			worn[u] = look
		# Only what changed is cut up again: there may be hundreds.
		if a["units"].any(func(u): return _worn_art.get(u) != look):
			_bake_art(-1, a["units"], a["data"])
	_worn_art = worn
	title.sprites.keep_skins(-1, worn.keys())
	if title.visible:
		title.refresh()


## What I bring to battle: the drawings and stat points of the families in my
## loadout, and my own Artist while I wear it.
func _pack_drawings() -> void:
	var lines: Array = net.catalog.drawn_lines(profile.loadout)
	net.my_art = library.looks(lines)
	if net.my_artist == Sprites.OWN_SKIN:
		net.my_art += library.looks([ArtStudio.ARTIST_LINE])
	var points: Dictionary = studio.battle_points()
	var brought := {}
	for l in lines:
		if points.has(l["building"]):
			brought[l["building"]] = points[l["building"]]
	net.set_points(brought)


func _on_art_received(seat: int, units: Array, names: Array, data: PackedByteArray) -> void:
	presentation.name_drawings(seat, units, names)
	print("[art] seat %d: %s" % [seat, ",".join(units)])
	_bake_art(seat, units, data)


## Unpacking and cutting up a drawing takes a moment, so it happens on a
## worker thread. Malformed drawings from other players end up as {}.
func _bake_art(seat: int, units: Array, data: PackedByteArray) -> void:
	var job := {"seat": seat, "units": units, "match": _match_no, "look": hash(data), "baked": {}}
	var task := WorkerThreadPool.add_task(func():
		var d: RefCounted = Drawing.from_bytes(data)
		if d != null:
			job["baked"] = Puppet.bake(d, units.has(Sprites.ARTIST)))
	_baking[task] = job


func _collect_art() -> void:
	var menus := false
	for task in _baking.keys():
		if not WorkerThreadPool.is_task_completed(task):
			continue
		WorkerThreadPool.wait_for_task_completion(task)
		var job: Dictionary = _baking[task]
		_baking.erase(task)
		if job["seat"] == -1:
			# Creatures redrawn or taken out since then are skipped.
			var current: Array = job["units"].filter(func(u): return _worn_art.get(u) == job["look"])
			if not current.is_empty():
				title.sprites.set_skin(-1, current, job["baked"])
				menus = true
		elif job["match"] == _match_no and view.visible:
			view.set_skin(job["seat"], job["units"], job["baked"])
	if menus and studio.visible:
		studio.refresh_icons()
	elif menus and title.visible:
		title.refresh()


func _exit_tree() -> void:
	for task in _baking:
		WorkerThreadPool.wait_for_task_completion(task)


func _show_lobby() -> void:
	title_layer.visible = false
	studio.visible = false
	lobby_layer.visible = true
	_refresh_lobby_ui()


# --- lobby ---------------------------------------------------------------------

func _build_lobby() -> void:
	# The lobby sits on its own canvas layer so the match camera never moves it.
	lobby_layer = CanvasLayer.new()
	add_child(lobby_layer)
	var layer := lobby_layer
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back_art := TextureRect.new()
	var art_path: String = presentation.menu_art("title_background")
	if art_path != "" and ResourceLoader.exists(art_path):
		back_art.texture = load(art_path)
	back_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	back_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	back_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	back_art.modulate = Color(0.45, 0.42, 0.45)
	layer.add_child(back_art)
	layer.add_child(center)
	lobby = PanelContainer.new()
	lobby.custom_minimum_size = Vector2(1330, 0)
	lobby.add_theme_stylebox_override("panel", _roomy(Color("1c1420f5"), Color("c9a24a"), 16, 12))
	lobby.theme = TitleScreen.menu_theme().duplicate()
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb: StyleBoxFlat = lobby.theme.get_stylebox(st, "Button").duplicate()
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		lobby.theme.set_stylebox(st, "Button", sb)
	lobby.theme.set_stylebox("normal", "LineEdit", _roomy(INSET, GILT.darkened(0.4), 10, 5, 1))
	center.add_child(lobby)
	# A big interface scale or a small window shrinks the page until it fits.
	var fit := func():
		var view_size := get_viewport().get_visible_rect().size
		var need := lobby.get_combined_minimum_size() + Vector2(16, 16)
		var k := minf(1.0, minf(view_size.x / need.x, view_size.y / need.y))
		center.scale = Vector2(k, k)
		center.size = view_size / k
	lobby.minimum_size_changed.connect(fit)
	get_viewport().size_changed.connect(fit)
	fit.call_deferred()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	lobby.add_child(box)
	box.add_child(_build_lobby_top())
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	box.add_child(body)
	# Left: who I am and what we play. Right: who plays, and playing online.
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 10)
	body.add_child(left)
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 570
	right.add_theme_constant_override("separation", 10)
	body.add_child(right)
	_build_you(_card(left, Words.t("You"), LOBBY_TINTS["you"]))
	party_card = _card(left, "", PartyUi.TINT)
	_build_match_choices(_card(left, Words.t("The match"), LOBBY_TINTS["match"], true))
	_build_teams(right)
	_build_friends(_card(right, Words.t("Play with friends"), LOBBY_TINTS["friends"], true))
	box.add_child(_build_lobby_bottom())


## The Play screen's colors: one per card, so each group reads as one thing.
const LOBBY_TINTS := {
	"you": Color("d98bb8"), "length": Color("f0b541"), "map": Color("7cc06a"), "match": Color("f0b541"),
	"preset": Color("b79af0"), "draft": Color("e58a5b"), "friends": Color("5fc4c0"), "start": Color("6fbf4f"),
}


## A box whose text keeps its distance from the border.
func _roomy(bg: Color, border: Color, side: int, top: int, width: int = 2) -> StyleBoxFlat:
	var sb := _style(bg, border, width, 8)
	sb.content_margin_left = side
	sb.content_margin_right = side
	sb.content_margin_top = top
	sb.content_margin_bottom = top
	return sb


## A titled card of the Play screen; returns the column to fill.
func _card(parent: Node, title: String, tint: Color, fill: bool = false) -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _roomy(tint.darkened(0.78), tint.darkened(0.25), 14, 9))
	if fill:
		p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(p)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	p.add_child(col)
	if title != "":
		_heading(col, title, tint, 17)
	return col


## A place that keeps its size whichever of its children shows.
func _slot(parent: Node) -> SlotBox:
	var s := SlotBox.new()
	parent.add_child(s)
	return s


func _heading(parent: Node, text: String, tint: Color, size: int = 14) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", tint.lightened(0.25))
	parent.add_child(l)
	return l


func _build_lobby_top() -> Control:
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	var to_title := Button.new()
	to_title.text = Words.t("Back to title")
	to_title.pressed.connect(func():
		if net.mode != NetSession.Mode.NONE:
			net.leave()
			_reset_local_lobby()
		_show_title("home"))
	top.add_child(to_title)
	var heading := _heading(top, Words.t("Set up the battle"), GILT, 26)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ver := Label.new()
	ver.text = "v" + version()
	ver.add_theme_font_size_override("font_size", 13)
	top.add_child(ver)
	top.add_child(_speaker_button())
	var opt_b := Button.new()
	opt_b.text = Words.t("Options")
	opt_b.pressed.connect(_open_options)
	top.add_child(opt_b)
	return top


func _build_you(col: VBoxContainer) -> void:
	name_edit = _labeled_line(col, Words.t("Name"), Words.t("Player"))
	_build_profile_row(col)
	var row := HBoxContainer.new()
	col.add_child(row)
	var l := Label.new()
	l.text = Words.t("Families")
	l.custom_minimum_size.x = 90
	row.add_child(l)
	loadout_label = Label.new()
	loadout_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	loadout_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(loadout_label)
	change_button = Button.new()
	change_button.text = Words.t("Change")
	change_button.pressed.connect(func(): _show_title("loadout", true))
	row.add_child(change_button)


## How long, where, and on which skin.
func _build_match_choices(card: VBoxContainer) -> void:
	wave_ui.build_modes(card)
	# What only one mode has shares its place with something of the other's.
	var first := _slot(card)
	wave_ui.build_counts(first)
	length_box = VBoxContainer.new()
	length_box.add_theme_constant_override("separation", 6)
	first.add_child(length_box)
	var col := length_box
	_heading(col, Words.t("How long?"), LOBBY_TINTS["length"])
	var items: Array = _lengths().map(func(m): return {"text": Words.t("%d min", m) if m > 0 else Words.t("No limit"), "small": presentation.length_name(m)})
	items.append({"text": Words.t("Custom"), "small": Words.t("You decide")})
	length_row = ChoiceRow.new()
	length_row.setup(items, LOBBY_TINTS["length"], 17, Vector2(92, 0), Vector2(8, 5))
	length_row.picked.connect(_on_length_picked)
	col.add_child(length_row)
	var under := HBoxContainer.new()
	under.custom_minimum_size.y = 40
	under.add_theme_constant_override("separation", 12)
	col.add_child(under)
	custom_row = HBoxContainer.new()
	custom_row.add_theme_constant_override("separation", 6)
	custom_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	under.add_child(custom_row)
	for step in [-5, -1, 1, 5]:
		if step == 1:
			custom_label = Label.new()
			custom_label.custom_minimum_size.x = 58
			custom_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			custom_row.add_child(custom_label)
		var b := Button.new()
		b.text = "%+d" % step
		b.pressed.connect(func(): _set_length(_custom_minutes + step))
		custom_row.add_child(b)
		custom_buttons.append(b)
	length_hint = Label.new()
	length_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	length_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	length_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	length_hint.add_theme_font_size_override("font_size", 13)
	under.add_child(length_hint)
	col = card
	col.add_child(HSeparator.new())
	_heading(col, Words.t("Where?"), LOBBY_TINTS["map"])
	map_row = ChoiceRow.new()
	map_row.setup(MAP_ORDER.map(func(id): return {"text": presentation.map_name(id), "icon": _draw_road.bind(id)}),
		LOBBY_TINTS["map"], 13, Vector2(79, 0), Vector2(5, 5))
	map_row.picked.connect(func(i): _edit(func(): net.host_set_map(MAP_ORDER[i]), func(): net.lobby.set_map(MAP_ORDER[i])))
	col.add_child(map_row)
	col.add_child(HSeparator.new())
	var second := _slot(col)
	wave_ui.build_levels(second)
	monster_box = VBoxContainer.new()
	monster_box.add_theme_constant_override("separation", 6)
	second.add_child(monster_box)
	_heading(monster_box, Words.t("Neutral monsters?"), LOBBY_TINTS["map"])
	var wild := HBoxContainer.new()
	wild.add_theme_constant_override("separation", 12)
	monster_box.add_child(wild)
	monster_row = ChoiceRow.new()
	monster_row.setup([{"text": Words.t("Off")}, {"text": Words.t("On")}], LOBBY_TINTS["map"], 15, Vector2(64, 0), Vector2(8, 5))
	monster_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	monster_row.picked.connect(func(i): _edit(func(): net.host_set_monsters(i == 1), func(): net.lobby.set_monsters(i == 1)))
	wild.add_child(monster_row)
	var about := Label.new()
	about.text = Words.t("A creature in the middle of the map attacks both teams. The team that lands the last blow gets gold or a blessing for all its troops.")
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	about.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	about.add_theme_font_size_override("font_size", 13)
	wild.add_child(about)
	col.add_child(HSeparator.new())
	skin_label = _heading(col, Words.t("Map skin"), LOBBY_TINTS["map"])
	var skin_scroll := ScrollContainer.new()
	skin_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	skin_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(skin_scroll)
	skin_strip = HBoxContainer.new()
	skin_scroll.add_child(skin_strip)
	_heading(col, Words.t("Which families?"), LOBBY_TINTS["draft"])
	draft_row = ChoiceRow.new()
	draft_row.setup([{"text": Words.t("Bring your own"), "small": Words.t("Everyone's own loadout")},
		{"text": Words.t("Draft"), "small": Words.t("Pick in turns from a random pool"), "tip": Words.t("Before the match everyone picks families in turns from a random pool. A picked family is gone for everybody else.")}],
		LOBBY_TINTS["draft"], 15, Vector2(180, 0), Vector2(10, 4))
	draft_row.picked.connect(func(i): _edit(func(): net.host_set_draft(i == 1), func(): net.lobby.set_draft(i == 1)))
	col.add_child(draft_row)


## A map's road, small, on its button.
func _draw_road(on: Control, id: String) -> void:
	var m: Dictionary = net.catalog.maps[id]
	var area := Rect2(Vector2.ZERO, on.size).grow(-3)
	var lanes := int(m["lane_rules"].get("offsets", []).size())
	if lanes > 1:
		for k in lanes:
			var y := area.position.y + area.size.y * k / (lanes - 1.0)
			var mid := area.get_center().y
			on.draw_polyline(PackedVector2Array([Vector2(area.position.x, mid), Vector2(area.position.x + area.size.x * 0.22, y),
				Vector2(area.end.x - area.size.x * 0.22, y), Vector2(area.end.x, mid)]), Color.WHITE, 2.0, true)
		return
	if int(m["leg_units"]) > 0:
		# An H: the road is its crossbar.
		var h := Rect2(area.get_center() - Vector2(13, area.size.y / 2.0), Vector2(26, area.size.y))
		on.draw_line(Vector2(h.position.x, h.get_center().y), Vector2(h.end.x, h.get_center().y), Color.WHITE, 2.5, true)
		for x in [h.position.x, h.end.x]:
			on.draw_line(Vector2(x, h.position.y), Vector2(x, h.end.y), Color.WHITE, 2.5, true)
		return
	var pts := PackedVector2Array()
	for p in m["road_units"]:
		pts.append(Vector2(p[0], p[1]))
	var box := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		box = box.expand(p)
	var s := minf(area.size.x / maxf(box.size.x, 1.0), area.size.y / maxf(box.size.y, 1.0))
	for i in pts.size():
		pts[i] = area.get_center() + (pts[i] - box.get_center()) * s
	on.draw_polyline(pts, Color.WHITE, 2.5, true)


## Playing over the network. Inside a session only Ready and Leave are left.
func _build_friends(col: VBoxContainer) -> void:
	join_row = VBoxContainer.new()
	join_row.add_theme_constant_override("separation", 6)
	col.add_child(join_row)
	address_edit = _labeled_line(join_row, Words.t("Address"), "127.0.0.1")
	var line := address_edit.get_parent()
	line.add_theme_constant_override("separation", 8)
	var pl := Label.new()
	pl.text = Words.t("Port")
	line.add_child(pl)
	port_spin = SpinBox.new()
	port_spin.min_value = 1024
	port_spin.max_value = 65535
	port_spin.value = NetSession.DEFAULT_PORT
	line.add_child(port_spin)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	join_row.add_child(buttons)
	var host_b := _colored_button(Words.t("Host a match"), LOBBY_TINTS["friends"])
	host_b.pressed.connect(func(): party_ui.host(int(port_spin.value)))
	buttons.add_child(host_b)
	var join_b := _colored_button(Words.t("Join this address"), LOBBY_TINTS["friends"])
	join_b.pressed.connect(func(): net.join(address_edit.text.strip_edges(), int(port_spin.value), _my_name()))
	buttons.add_child(join_b)
	join_buttons = [host_b, join_b]
	for b in join_buttons:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	leave_button = Button.new()
	leave_button.text = Words.t("Leave this session")
	leave_button.pressed.connect(func():
		net.leave()
		_reset_local_lobby()
		_on_status(Words.t("Left the session.")))
	col.add_child(leave_button)
	lobby_status = Label.new()
	lobby_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lobby_status.add_theme_font_size_override("font_size", 13)
	col.add_child(lobby_status)


func _colored_button(text: String, tint: Color, size: int = 16) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, _roomy(tint.darkened({"normal": 0.45, "hover": 0.3, "pressed": 0.6}[st]), tint, 18, 7))
	return b


## What still stops the match on the left, the start button on the right.
func _build_lobby_bottom() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.custom_minimum_size.y = 46
	lobby_problem = Label.new()
	lobby_problem.add_theme_color_override("font_color", Color(1, 0.85, 0.5))
	lobby_problem.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lobby_problem.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lobby_problem)
	ready_check = CheckBox.new()
	ready_check.text = Words.t("I'm ready")
	ready_check.add_theme_font_size_override("font_size", 20)
	ready_check.toggled.connect(func(on): net.request_ready_state(on))
	row.add_child(ready_check)
	start_button = _colored_button(Words.t("Start"), LOBBY_TINTS["start"], 20)
	start_button.custom_minimum_size.x = 300
	start_button.pressed.connect(_on_start_pressed)
	row.add_child(start_button)
	return row


func _labeled_line(parent: Node, label: String, value: String) -> LineEdit:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var l := Label.new()
	l.text = label
	l.custom_minimum_size.x = 90
	row.add_child(l)
	var e := LineEdit.new()
	e.text = value
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(e)
	return e


func _build_profile_row(parent: Node) -> void:
	profile_row = HBoxContainer.new()
	parent.add_child(profile_row)
	var l := Label.new()
	l.text = Words.t("Name")
	l.custom_minimum_size.x = 90
	profile_row.add_child(l)
	profile_picture = TextureRect.new()
	profile_picture.custom_minimum_size = Vector2(28, 28)
	profile_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	profile_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	profile_row.add_child(profile_picture)
	profile_name = Label.new()
	profile_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	profile_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	profile_row.add_child(profile_name)


## The name others see: the store profile's, or else the typed one.
func _my_name() -> String:
	return identity.display_name() if identity.store() != "" else WordFilter.clean_name(name_edit.text)


func _refresh_my_name() -> void:
	var from_store := identity.store() != ""
	name_edit.get_parent().visible = not from_store
	profile_row.visible = from_store
	if from_store:
		profile_name.text = "%s  (%s)" % [identity.display_name(), identity.store()]
		profile_picture.texture = identity.avatar()
		profile_picture.visible = profile_picture.texture != null


## Lengths with a button of their own; no limit comes last.
func _lengths() -> Array:
	var out: Array = net.catalog.economy["time_limit_minutes"]["presets"].map(func(m): return int(m))
	out.sort_custom(func(a, b): return a < b if a > 0 and b > 0 else a > b)
	return out


## What a seat can be, each a button: open for a human, a bot of some level
## or closed.
func _seat_choices() -> Array:
	return ["open"] + Lobby.DIFFICULTIES + ["closed"]


## A quick setup on top, then one card per team, in the team's color, with
## four seat rows each.
func _build_teams(parent: Node) -> void:
	var top := _slot(parent)
	wave_ui.build_best(top)
	var quick := _card(top, "", LOBBY_TINTS["preset"])
	_heading(quick, Words.t("Quick setup"), LOBBY_TINTS["preset"])
	preset_row = ChoiceRow.new()
	preset_row.setup(net.catalog.lobby["presets"].map(func(p):
		return {"text": presentation.preset_name(p["id"]), "small": presentation.preset_blurb(p["id"])}),
		LOBBY_TINTS["preset"], 15, Vector2(128, 0), Vector2(8, 4))
	preset_row.picked.connect(_on_preset_picked)
	quick.add_child(preset_row)
	quick_card = quick.get_parent()
	team_cards = VBoxContainer.new()
	team_cards.add_theme_constant_override("separation", parent.get_theme_constant("separation"))
	parent.add_child(team_cards)
	_build_team_cards()


## Both teams' seats, in the colors the player picked.
func _build_team_cards() -> void:
	for c in team_cards.get_children():
		team_cards.remove_child(c)
		c.queue_free()
	slot_rows = []
	var per_team: int = net.lobby.per_team
	for team in 2:
		var tint: Color = presentation.team_color(team)
		var place: Node = team_cards
		if team == 1:
			place = _slot(team_cards)
			wave_ui.build_about(place)
		var col := _card(place, Words.t("%s team", presentation.team_name(team)), tint)
		col.add_theme_constant_override("separation", 4)
		foe_card = col.get_parent()
		for k in per_team:
			var i := team * per_team + k
			var row := HBoxContainer.new()
			row.custom_minimum_size.y = 32
			col.add_child(row)
			var name_l := Label.new()
			name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			name_l.clip_text = true
			name_l.custom_minimum_size.x = 64
			row.add_child(name_l)
			var sit := Button.new()
			sit.text = Words.t("Sit here")
			sit.add_theme_font_size_override("font_size", 13)
			sit.pressed.connect(func(): _sit(i))
			row.add_child(sit)
			var who := ChoiceRow.new()
			who.setup(_seat_choices().map(func(c): return {"text": Words.t(str(c).capitalize()),
				"tip": {"open": Words.t("A friend can take this seat."), "closed": Words.t("Nobody plays here.")}.get(c, Words.t("A bot of this level plays here."))}),
				tint, 14, Vector2(0, 32), Vector2(7, 3), 4)
			who.picked.connect(func(c): _pick_seat(i, _seat_choices()[c]))
			row.add_child(who)
			slot_rows.append({"name": name_l, "who": who, "sit": sit})


func _pick_seat(i: int, choice: String) -> void:
	var bot: bool = Lobby.DIFFICULTIES.has(choice)
	_edit_slot(i, "bot" if bot else choice, choice if bot else "")


## My peer id in the lobby: 0 offline, 1 as host, the network id as client.
func _my_peer() -> int:
	match net.mode:
		NetSession.Mode.HOST:
			return 1
		NetSession.Mode.CLIENT:
			return multiplayer.get_unique_id()
	return 0


## Apply a lobby edit as host (sent to everyone) or locally before hosting.
func _edit(as_host: Callable, local: Callable) -> void:
	if net.mode == NetSession.Mode.HOST:
		as_host.call()
	elif net.mode == NetSession.Mode.NONE:
		local.call()
		_refresh_lobby_ui()


func _edit_slot(i: int, kind: String, difficulty: String) -> void:
	_edit(func(): net.host_set_slot(i, kind, difficulty), func(): net.lobby.set_kind(i, kind, difficulty))


func _sit(i: int) -> void:
	if net.mode == NetSession.Mode.NONE:
		net.lobby.move_human(0, i)
		_refresh_lobby_ui()
	else:
		net.request_move(i)


func _on_preset_picked(k: int) -> void:
	var id: String = net.catalog.lobby["presets"][k]["id"]
	_edit(func(): net.host_apply_preset(id), func(): net.lobby.apply_preset(id, 0, _my_name()))


func _on_length_picked(i: int) -> void:
	var lengths := _lengths()
	_custom_open = i >= lengths.size()
	_set_length(_custom_minutes if _custom_open else lengths[i])


func _set_length(minutes: int) -> void:
	if _custom_open:
		var lim: Dictionary = net.catalog.economy["time_limit_minutes"]
		minutes = clampi(minutes, int(lim["min_custom"]), int(lim["max_custom"]))
		_custom_minutes = minutes
	_edit(func(): net.host_set_time_limit(minutes), func(): net.lobby.set_time_limit(minutes))
	_refresh_length()


## The length buttons, the custom stepper and what the length means.
func _refresh_length() -> void:
	var editable: bool = net.mode == NetSession.Mode.NONE or net.mode == NetSession.Mode.HOST
	var m: int = net.lobby.time_limit_minutes
	var lengths := _lengths()
	var custom: bool = not lengths.has(m) or (_custom_open and editable and m == _custom_minutes)
	if custom:
		_custom_minutes = m
	else:
		_custom_open = false
	length_row.select(lengths.size() if custom else lengths.find(m))
	length_row.set_locked(not editable)
	custom_row.visible = custom
	custom_label.text = Words.t("%d min", m)
	for b in custom_buttons:
		b.visible = editable
	length_hint.text = _length_text(m)


func _length_text(m: int) -> String:
	if m == 0:
		return Words.t("Play until a Masterpiece falls, however long that takes.")
	var pace: Dictionary = net.catalog.match_pace(m)
	var parts: Array = []
	if int(pace["money_pct"]) != 100:
		parts.append(Words.t("more coins (%d%%)" if int(pace["money_pct"]) > 100 else "fewer coins (%d%%)", int(pace["money_pct"])))
	if int(pace["defense_pct"]) != 100:
		parts.append(Words.t("tougher towers and Masterpieces (%d%% health)" if int(pace["defense_pct"]) > 100 else "weaker towers and Masterpieces (%d%% health)", int(pace["defense_pct"])))
	return Words.t("Over in %d minutes at most%s. The final push at the end makes defenses crack, then the healthier Masterpiece wins.", [m, "" if parts.is_empty() else Words.t(", with ") + Words.t(" and ").join(parts)])


func _reset_local_lobby() -> void:
	net.lobby = Lobby.new(net.catalog)
	net.set_loadout(profile.loadout)
	net.set_skins(profile.owned_skins("map"), profile.chosen_skin("map"))
	net.set_mastery(profile.trophies.levels_of(net.catalog.families))
	net.lobby.apply_preset(str(net.catalog.lobby["default_preset"]), 0, _my_name())
	_refresh_lobby_ui()


func _on_start_pressed() -> void:
	if net.mode == NetSession.Mode.HOST:
		net.host_start_match()
	elif net.mode == NetSession.Mode.NONE:
		_start_offline()


func _problem_text(why: String) -> String:
	return {
		"fill_or_close": Words.t("Every open seat needs a human: fill it, make it a bot or close it."),
		"not_ready": Words.t("Waiting for every human to press Ready."),
		"empty_team": Words.t("Each team needs at least one player."),
		"no_human": Words.t("At least one human must play."),
	}.get(why, why)


var monster_box: VBoxContainer     # battles only
var monster_row: Control         # neutral monsters off or on
var skin_strip: HBoxContainer    # the map skins on offer in the lobby
var skin_label: Label
var skin_roll: Control


## The map skins on offer, each a button that votes for it. Alone, the vote
## is simply my choice.
func _refresh_skins() -> void:
	var lb: RefCounted = net.lobby
	var tally: Dictionary = lb.skin_tally()
	var total := 0
	for id in tally:
		total += tally[id]
	var humans: int = lb.slots.filter(func(s): return s["kind"] == "human").size()
	skin_label.text = Words.t("Map skin") if humans < 2 else Words.t("Vote for a map skin")
	for c in skin_strip.get_children():
		skin_strip.remove_child(c)
		c.queue_free()
	for id in lb.skins_on_offer():
		# Alone, no vote means the default skin.
		var mine: bool = id == net.my_skin_vote or (humans < 2 and net.my_skin_vote == "" and id == net.catalog.default_skin("map"))
		var b := Button.new()
		b.custom_minimum_size = Vector2(136, 112)
		b.tooltip_text = str(presentation.skin(id).get("blurb", ""))
		b.pressed.connect(func(): _vote_skin("" if mine else id))
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, _style(INSET.lightened(0.0 if st == "normal" else 0.12), LOBBY_TINTS["map"].lightened(0.35) if mine else LOBBY_TINTS["map"].darkened(0.4), 3 if mine else 1))
		var v := VBoxContainer.new()
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
		v.add_theme_constant_override("separation", 0)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(v)
		var pic := TextureRect.new()
		pic.texture = presentation.skin_art(id, "preview")
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.size_flags_vertical = Control.SIZE_EXPAND_FILL
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(pic)
		var n := int(tally.get(id, 0))
		var texts := [presentation.skin_name(id)]
		if humans > 1:
			texts.append(Words.t("1 vote, %d%%" if n == 1 else "%d votes, %d%%", roundi(100.0 * n / total) if n == 1 else [n, roundi(100.0 * n / total)]) if n > 0 else Words.t("no votes"))
		for i in texts.size():
			var l := _outlined(Label.new(), 12 if i == 0 else 11, Color.WHITE if i == 0 else Color(1, 0.85, 0.5))
			l.text = texts[i]
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.clip_text = true
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			v.add_child(l)
		skin_strip.add_child(b)


func _vote_skin(id: String) -> void:
	profile.choose_skin("map", id)   # a friend's skin is only good for this lobby
	net.set_skins(profile.owned_skins("map"), id)
	_refresh_lobby_ui()


## Show the lobby model: seat rows, map, clock, start state.
func _refresh_lobby_ui() -> void:
	var lb: RefCounted = net.lobby
	var mine := _my_peer()
	var editable: bool = net.mode == NetSession.Mode.NONE or net.mode == NetSession.Mode.HOST
	_refresh_my_name()
	loadout_label.text = Words.t("You pick them in the draft") if lb.draft else ", ".join(profile.loadout.map(func(f): return presentation.family_name(f)))
	change_button.visible = not lb.draft
	draft_row.select(1 if lb.draft else 0)
	draft_row.set_locked(not editable)
	for i in slot_rows.size():
		var r: Dictionary = slot_rows[i]
		var sl: Dictionary = lb.slots[i]
		var human: bool = sl["kind"] == "human"
		var you: bool = human and int(sl["peer"]) == mine
		r["name"].text = (Words.t("You") if you else WordFilter.clean_name(str(sl["name"]))) + (Words.t(" (ready)") if human and bool(sl["ready"]) and int(sl["peer"]) > 1 else "") if human else Words.t("Seat %d", (i % lb.per_team + 1))
		r["who"].visible = not human
		r["who"].select(_seat_choices().find(str(sl["difficulty"]) if sl["kind"] == "bot" else str(sl["kind"])))
		r["who"].set_locked(not editable)
		r["sit"].visible = sl["kind"] == "open" and lb.slot_of_peer(mine) >= 0
	map_row.select(MAP_ORDER.find(lb.map_id))
	map_row.set_locked(not editable)
	monster_row.select(1 if lb.monsters else 0)
	monster_row.set_locked(not editable)
	_refresh_length()
	var ids: Array = net.catalog.lobby["presets"].map(func(p): return p["id"])
	preset_row.select(ids.find(lb.matching_preset()))
	preset_row.set_locked(not editable)
	wave_ui.refresh_lobby(editable)
	for box in [length_box, monster_box, quick_card, foe_card]:
		box.visible = lb.mode == "battle"
	join_row.visible = net.mode == NetSession.Mode.NONE
	leave_button.visible = not join_row.visible
	for b in join_buttons:
		b.disabled = not party_ui.may_move()
		b.tooltip_text = "" if party_ui.may_move() else Words.t("%s leads your party and picks the lobby.", party.leader_name())
	_refresh_skins()
	ready_check.visible = net.mode == NetSession.Mode.CLIENT
	if ready_check.visible:
		var me: int = lb.slot_of_peer(mine)
		ready_check.set_pressed_no_signal(me >= 0 and bool(lb.slots[me]["ready"]))
	var why: String = lb.start_problem()
	lobby_problem.text = "" if why == "" else _problem_text(why)
	start_button.visible = editable
	start_button.text = Words.t("Start match") if net.mode == NetSession.Mode.HOST else Words.t("Start singleplayer")
	start_button.disabled = why != ""


func _start_offline(seed: int = 0) -> void:
	var lb: RefCounted = net.lobby
	if lb.start_problem() != "":
		_on_status(_problem_text(lb.start_problem()))
		return
	var me: int = lb.slot_of_peer(0)
	if seed == 0:
		seed = (randi() & 0x7fffffff) | 1   # 0 would mean "no seed" to the bots' loadouts
	net.start_offline(lb.to_settings(seed), me)


# --- tutorial ----------------------------------------------------------------------

func _start_tutorial() -> void:
	profile.open_tutorial()
	var skin: String = profile.chosen_skin("map")
	net.start_offline(MatchHost.tutorial_settings(net.catalog, _my_name(), net.my_artist, skin if skin != "" else net.catalog.default_skin("map")), 0)


func in_tutorial() -> bool:
	return bool(settings.get("tutorial", false))


## Every lesson is done; winning the match counts too.
func _on_learned() -> void:
	var got: int = profile.finish_tutorial()
	print("[tutorial] done +%d" % got)
	if got > 0:
		tutorial.note = Words.t("You earned %d Paint for finishing the tutorial.", got)


## --tutorial=auto and =LESSON: do what the hint says, through the same calls as the mouse.
func _follow_hint() -> void:
	var h: Dictionary = tutorial.hint
	if h.get("read", false):
		tutorial.press_next()
	elif h.has("cancel"):
		_cancel_placing()
	elif h.has("slot"):
		var slot: int = tutorial.slot_with(h["slot"])
		if slot >= 0:
			card.press_slot(slot)
	elif h.has("portrait"):
		_select_portrait("lead", false)
	elif h.has("select"):
		_on_picked({"kind": "painting", "id": h["select"]})
	elif not h.get("at", []).is_empty():
		if h["click"] == "right":
			_on_ground_right_clicked(h["at"])
		else:
			_on_picked({"kind": "ground", "at": h["at"]})


# --- family draft ----------------------------------------------------------------

func _build_draft() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	draft_page = DraftPage.new()
	layer.add_child(draft_page)
	draft_page.setup(net, title)
	draft_page.auto = args.has("auto-draft")
	draft_page.leave_pressed.connect(func():
		if net.mode == NetSession.Mode.HOST:
			net.host_back_to_lobby(Words.pack("The host called off the draft."))
		elif net.mode == NetSession.Mode.CLIENT:
			net.leave()
		_return_to_lobby())


## The draft page covers the lobby, or the last match's statistics.
func _on_draft_changed() -> void:
	if net.draft == null:
		if draft_page.visible:
			_return_to_lobby()
		return
	if not draft_page.visible:
		if options.visible:
			options.close()
		hud.visible = false
		view.visible = false
		lobby_layer.visible = false
		title_layer.visible = false
		state = {}
	draft_page.show_draft()


func _on_status(text: String) -> void:
	lobby_status.text = text
	print("[status] ", text)


func _on_lobby_changed(_d: Dictionary) -> void:
	_refresh_lobby_ui()
	if (args.has("join") or args.has("party-ready")) and net.mode == NetSession.Mode.CLIENT:
		var me: int = net.lobby.slot_of_peer(_my_peer())
		if me >= 0 and not bool(net.lobby.slots[me]["ready"]):
			net.request_ready_state(true)
	if (args.has("host") or args.has("party-host")) and net.can_start():
		net.host_start_match(int(args.get("seed", "0")))


# --- HUD -----------------------------------------------------------------------

# --- HUD: top bar, worker portraits, bottom console ----------------------------

## The console is laid out at full size, then drawn smaller (Mike: screen
## space is king, only take what you need).
const CONSOLE_SCALE := 0.67
## The selection's text is never wider than this (unscaled).
const SEL_TEXT_MAX := 320.0
## Height the worker portraits leave free above the bottom left corner,
## where the chat goes.
const CHAT_CORNER_H := 200
## The minimap is as large as its map's shape allows within this.
const MINIMAP_MAX := Vector2(200, 130)
const WOOD := Color("3b2a1d")
const GILT := Color("c9a24a")
const INSET := Color("17140f")


func _style(bg: Color, border: Color, width: int, radius: int = 4, pad: int = 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	return sb


func _outlined(l: Label, size: int, col: Color = Color.WHITE) -> Label:
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 4)
	return l


func _make_bar(fill: Color, height: int = 15) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, height)
	b.max_value = 1.0
	b.step = 0.0
	b.add_theme_stylebox_override("background", _style(Color(0, 0, 0, 0.65), Color.BLACK, 1, 2, 0))
	b.add_theme_stylebox_override("fill", _style(fill, fill.darkened(0.35), 1, 2, 0))
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if height >= 12:
		var l := _outlined(Label.new(), 11)
		l.name = "Text"
		l.set_anchors_preset(Control.PRESET_FULL_RECT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b.add_child(l)
	return b


## Show a bar at `frac` (0-1) with a caption; a negative frac hides it.
func _set_bar(b: ProgressBar, frac: float, text: String = "") -> void:
	b.visible = frac >= 0.0
	b.value = clampf(frac, 0.0, 1.0)
	if b.has_node("Text"):
		(b.get_node("Text") as Label).text = text


## Big centered countdown for the opening pause, then a short "paint" flash
## once building opens. It never takes mouse input.
func _build_countdown() -> void:
	countdown_box = VBoxContainer.new()
	countdown_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	countdown_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	countdown_box.offset_left = -220
	countdown_box.offset_right = 220
	countdown_box.offset_top = 120
	countdown_box.alignment = BoxContainer.ALIGNMENT_CENTER
	countdown_box.add_theme_constant_override("separation", 2)
	countdown_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	countdown_box.visible = false
	hud.add_child(countdown_box)
	countdown_title = _outlined(Label.new(), 26, Color(1, 0.93, 0.75))
	countdown_title.add_theme_constant_override("outline_size", 8)
	countdown_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	countdown_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	countdown_box.add_child(countdown_title)
	countdown_num = _outlined(Label.new(), 96, GILT.lightened(0.25))
	countdown_num.add_theme_constant_override("outline_size", 14)
	countdown_num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	countdown_num.mouse_filter = Control.MOUSE_FILTER_IGNORE
	countdown_box.add_child(countdown_num)
	countdown_bar = _make_bar(GILT, 8)
	countdown_bar.custom_minimum_size = Vector2(260, 8)
	countdown_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	countdown_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	countdown_box.add_child(countdown_bar)


## Called from _refresh_hud with the match tick.
func _update_countdown(tick: int) -> void:
	var tps: int = net.catalog.tps
	var end: int = query.warmup_end()
	if end > 0 and tick < end:
		var secs := ceili(float(end - tick) / tps)
		countdown_box.visible = true
		countdown_title.text = Words.t("PLAN YOUR FIRST MOVES  -  painting starts in")
		countdown_num.text = str(secs)
		countdown_bar.visible = true
		countdown_bar.value = float(end - tick) / float(end)
		if secs != _cd_shown:
			_cd_shown = secs
			_cd_pop = 1.0
			_cd_go = 0.0
	elif _cd_shown != -1:
		# Building just opened: flash the start call once.
		_cd_shown = -1
		_cd_go = 1.6
		_cd_pop = 1.0
		countdown_title.text = Words.t("Building is open!")
		countdown_num.text = Words.t("PAINT!")
		countdown_bar.visible = false
	elif _cd_go <= 0.0:
		countdown_box.visible = false


## Show the countdown's place, already filled in, for a moment.
func flash_countdown(seconds: float) -> void:
	countdown_bar.visible = false
	countdown_box.visible = true
	countdown_box.modulate.a = 1.0
	_cd_shown = -1
	_cd_pop = 1.0
	_cd_go = seconds


## Announce the final push once, in the countdown's place.
func _update_final_push(tick: int) -> void:
	if not query.in_final_push(tick) or not state["result"].is_empty():
		_push_shown = false
		return
	if _push_shown:
		return
	_push_shown = true
	countdown_title.text = Words.t("Towers no longer mend and all defenses take double damage") if int(net.catalog.economy["match_length"]["push_damage_pct"]) == 200 else Words.t("Towers no longer mend and all defenses crack faster")
	countdown_num.text = Words.t("FINAL PUSH!")
	flash_countdown(4.0)


## Under the clock: when the next monster comes or how it is doing, then the
## blessings teams are under.
func _update_monsters(tick: int) -> void:
	monster_label.visible = state.has("monsters")
	if not monster_label.visible:
		return
	var ms: Dictionary = state["monsters"]
	var tps: int = net.catalog.tps
	var lines: Array = []
	for m in ms["live"]:
		lines.append("%s %d%%" % [presentation.monster(m["kind"])["name"], ceili(100.0 * int(m["hp"]) / int(m["max_hp"]))])
	if int(ms["next"]) >= 0:
		var left := ceili(float(int(ms["next"]) - tick) / tps)
		var plan: Dictionary = query.monster_plan(int(ms["count"]))
		lines.append(Words.t("%s in %d:%02d%s", [presentation.monster(plan["kind"])["name"], left / 60, left % 60, _lane_text(int(plan["lane"]))]))
	for team in 2:
		var b: Dictionary = query.boon_of(team, tick)
		if not b.is_empty():
			lines.append(Words.t("%s team: %s %ds", [presentation.team_name(team), presentation.monster(b["kind"]).get("blessing", ""), ceili(float(int(b["until"]) - tick) / tps)]))
	monster_label.text = "\n".join(lines)


func _lane_text(lane: int) -> String:
	return Words.t(", lane %d", (lane + 1)) if query.lane_count() > 1 else ""


## What a team gets for slaying this kind of monster.
func _monster_reward(kind: Dictionary) -> String:
	var r: Dictionary = kind["reward"]
	if r.has("coins_per_n"):
		return Words.t("%d coins, split among the team", query.paced(int(r["coins_per_n"]) * int(state["n"])))
	var parts: Array = []
	if r.has("might_pct"):
		parts.append(Words.t("%d%% more damage", int(r["might_pct"])))
	if r.has("swift_pct"):
		parts.append(Words.t("%d%% faster walking", int(r["swift_pct"])))
	if r.has("mend_pm"):
		var pm := int(r["mend_pm"])
		parts.append(Words.t("%s%% of their health back every second", (str(pm / 10) if pm % 10 == 0 else "%.1f" % (pm / 10.0))))
	return Words.t("%s for all troops of the team, for %d seconds", [Words.t(" and ").join(parts), int(r["ticks"]) / net.catalog.tps])


func _on_monster(e: Dictionary) -> void:
	var look: Dictionary = presentation.monster(e["kind"])
	match str(e["type"]):
		"monster_soon":
			message_label.text = Words.t("The %s is coming to the middle of the map%s.", [look["name"], _lane_text(int(e["lane"]))])
		"monster_came":
			message_label.text = Words.t("The %s is here%s! Last blow wins: %s.", [look["name"], _lane_text(int(e["lane"])), _monster_reward(query.monster_kind(e))])
		"monster_slain":
			message_label.text = Words.t("%s team slew the %s: %s", [presentation.team_name(int(e["team"])), look["name"],
				Words.t("%d coins for each player!", int(e["coins"])) if int(e["coins"]) > 0 else "%s!" % look.get("blessing", "")])


func _monster_panel() -> void:
	for m in view.monsters():
		if int(m["id"]) == int(sel["id"]):
			_set_bar(hp_bar, float(m["hp"]) / maxf(float(m["max_hp"]), 1.0), "%d/%d" % [int(m["hp"]), int(m["max_hp"])])
			_show(view.sprites.monster_texture(m["kind"]), str(presentation.monster(m["kind"])["name"]), Words.t("Neutral monster"),
				Words.t("Attacks both teams. The last blow wins its team this: %s.", _monster_reward(query.monster_kind(m))))


## Animation only (wall clock is fine here: it never touches the sim).
func _animate_countdown(delta: float) -> void:
	if countdown_box == null or not countdown_box.visible:
		return
	_cd_pop = maxf(_cd_pop - delta * 3.0, 0.0)
	var k := 1.0 + (0.0 if GameView.calm() else 0.35 * _cd_pop * _cd_pop)
	countdown_num.pivot_offset = countdown_num.size / 2.0
	countdown_num.scale = Vector2(k, k)
	if _cd_shown != -1 and _cd_shown <= 3:
		countdown_num.add_theme_color_override("font_color", Color(1, 0.45, 0.3).lerp(Color.WHITE, _cd_pop * 0.5))
	elif _cd_shown == -1:
		countdown_num.add_theme_color_override("font_color", Color(1, 0.55, 0.3) if _push_shown or int(state.get("waves", {}).get("number", 0)) > 0 else Color(0.55, 1, 0.5))
	else:
		countdown_num.add_theme_color_override("font_color", GILT.lightened(0.25))
	if _cd_go > 0.0:
		_cd_go -= delta
		countdown_box.modulate.a = clampf(_cd_go / 0.6, 0.0, 1.0)
		if _cd_go <= 0.0:
			countdown_box.visible = false
	else:
		countdown_box.modulate.a = 1.0


## The unscaled console root covers the screen at 1/CONSOLE_SCALE size, so
## its bottom-anchored console lands on the bottom edge once scaled.
func _fit_console_root() -> void:
	_console_root.position = Vector2.ZERO
	_console_root.size = get_viewport().get_visible_rect().size / CONSOLE_SCALE


## Messages and the tooltip float just above the console, however tall it is.
func _fit_above_console() -> void:
	var h := console.size.y * CONSOLE_SCALE
	message_label.offset_top = -h - 34
	message_label.offset_bottom = -h - 6
	tip_panel.offset_top = -h - 4
	tip_panel.offset_bottom = -h - 4


func _build_hud() -> void:
	hud = CanvasLayer.new()
	hud.visible = false
	add_child(hud)
	# Top of the screen: no bar, just coins, troops and the clock over the
	# field (Mike: keep it small).
	var res_row := HBoxContainer.new()
	res_row.position = Vector2(10, 6)
	res_row.add_theme_constant_override("separation", 6)
	res_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(res_row)
	res_row.add_child(HudIcon.new("coin", 24))
	coin_label = _outlined(Label.new(), 17, Color(1, 0.86, 0.35))
	coin_label.custom_minimum_size.x = 96
	res_row.add_child(coin_label)
	res_row.add_child(HudIcon.new("food", 30))
	food_label = _outlined(Label.new(), 17, Color(1, 0.93, 0.85))
	res_row.add_child(food_label)
	clock_label = _outlined(Label.new(), 18, Color(1, 0.93, 0.75))
	clock_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	clock_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	clock_label.offset_left = -120
	clock_label.offset_right = 120
	clock_label.offset_top = 6
	clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(clock_label)
	monster_label = _outlined(Label.new(), 14, Color.WHITE)
	monster_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	monster_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	monster_label.offset_left = -160
	monster_label.offset_right = 160
	monster_label.offset_top = 32
	monster_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	monster_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(monster_label)
	# Top right: version and buttons, the minimap below them.
	var top_right := VBoxContainer.new()
	top_right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	top_right.offset_left = -8
	top_right.offset_right = -8
	top_right.offset_top = 4
	top_right.add_theme_constant_override("separation", 3)
	top_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(top_right)
	var corner := HBoxContainer.new()
	corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corner.alignment = BoxContainer.ALIGNMENT_END
	corner.add_theme_constant_override("separation", 6)
	top_right.add_child(corner)
	var ver := _outlined(Label.new(), 11, Color(0.85, 0.8, 0.7))
	ver.text = "v" + version()
	corner.add_child(ver)
	var opt := Button.new()
	opt.tooltip_text = Words.t("Options")
	opt.custom_minimum_size = Vector2(30, 30)
	opt.focus_mode = Control.FOCUS_NONE
	opt.flat = true
	var gear := HudIcon.new("gear", 26)
	gear.set_anchors_preset(Control.PRESET_FULL_RECT)
	opt.add_child(gear)
	opt.pressed.connect(_open_options)
	chat_button = Button.new()
	chat_button.tooltip_text = Words.t("Chat")
	chat_button.custom_minimum_size = Vector2(30, 30)
	chat_button.focus_mode = Control.FOCUS_NONE
	chat_button.flat = true
	var bubble := HudIcon.new("chat", 26)
	bubble.set_anchors_preset(Control.PRESET_FULL_RECT)
	chat_button.add_child(bubble)
	chat_button.pressed.connect(func():
		if not chat.open:
			chat.begin())
	corner.add_child(chat_button)
	corner.add_child(_speaker_button())
	corner.add_child(opt)
	sync_label = _outlined(Label.new(), 11, Color(0.8, 0.8, 0.8))
	sync_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sync_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mm_pane := PanelContainer.new()
	mm_pane.add_theme_stylebox_override("panel", _style(INSET, GILT, 2, 3, 2))
	mm_pane.size_flags_horizontal = Control.SIZE_SHRINK_END
	top_right.add_child(mm_pane)
	minimap = Minimap.new()
	mm_pane.add_child(minimap)
	top_right.add_child(sync_label)
	_build_countdown()
	wave_ui.build_hud(hud)
	_build_vote_panel()
	# Worker portraits down the left side, like hero icons in WC3.
	portrait_bar = GridContainer.new()
	portrait_bar.position = Vector2(8, 40)
	portrait_bar.add_theme_constant_override("h_separation", 6)
	portrait_bar.add_theme_constant_override("v_separation", 6)
	hud.add_child(portrait_bar)
	message_label = _outlined(Label.new(), 16, Color(1, 0.85, 0.5))
	message_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(message_label)
	tip_panel = PanelContainer.new()
	tip_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	tip_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	tip_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	tip_panel.offset_left = -368
	tip_panel.offset_right = -8
	tip_panel.add_theme_stylebox_override("panel", _style(Color(INSET, 0.95), GILT, 2, 4, 8))
	tip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip_panel.visible = false
	hud.add_child(tip_panel)
	var tbox := VBoxContainer.new()
	tip_panel.add_child(tbox)
	tip_title = _outlined(Label.new(), 15, Color(1, 0.85, 0.4))
	tbox.add_child(tip_title)
	tip_body = RichTextLabel.new()
	tip_body.bbcode_enabled = true
	tip_body.fit_content = true
	tip_body.scroll_active = false
	tip_body.add_theme_font_size_override("normal_font_size", 13)
	tip_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_body.custom_minimum_size = Vector2(340, 0)
	tbox.add_child(tip_body)
	_console_root = Control.new()
	_console_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_console_root.scale = Vector2(CONSOLE_SCALE, CONSOLE_SCALE)
	hud.add_child(_console_root)
	_fit_console_root()
	get_viewport().size_changed.connect(_fit_console_root)
	console = HBoxContainer.new()
	console.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	console.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	console.grow_vertical = Control.GROW_DIRECTION_BEGIN
	console.add_theme_constant_override("separation", 0)
	console.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_console_root.add_child(console)
	console.resized.connect(_fit_above_console)
	_build_sel_pane()
	card_pane = PanelContainer.new()
	card_pane.add_theme_stylebox_override("panel", _style(INSET, GILT, 2, 3, 5))
	card_pane.size_flags_vertical = Control.SIZE_SHRINK_END
	var th := Theme.new()
	th.set_stylebox("normal", "Button", _style(Color("2e261d"), Color("6b5536"), 2, 3, 2))
	th.set_stylebox("hover", "Button", _style(Color("3a3024"), GILT, 2, 3, 2))
	th.set_stylebox("pressed", "Button", _style(Color("1d1813"), GILT.lightened(0.3), 2, 3, 2))
	th.set_stylebox("disabled", "Button", _style(Color("201b16"), Color("3d3328"), 2, 3, 2))
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	card_pane.theme = th
	console.add_child(card_pane)
	card = CommandCard.new()
	card.activated.connect(_on_card)
	card.hovered.connect(_on_card_hover)
	card_pane.add_child(card)
	_chat_home = MarginContainer.new()
	_chat_home.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_chat_home.offset_left = 8
	_chat_home.offset_right = 8 + ChatBox.SIZE.x
	_chat_home.offset_bottom = -6
	_chat_home.offset_top = -6 - ChatBox.SIZE.y
	_chat_home.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_chat_home)
	chat = ChatBox.new()
	chat.setup(net, presentation)
	chat.dock(_chat_home, false)
	result_panel = MatchReport.new()
	hud.add_child(result_panel)
	gallery = ShameGallery.new()
	hud.add_child(gallery)
	result_panel.ceremony_over.connect(_enter_gallery)
	gallery.voted.connect(func(kind, piece):
		if net.vote_art(kind, piece):
			gallery.show_votes(net.gallery.picked(net.my_seat, "best"), net.gallery.picked(net.my_seat, "worst")))
	gallery.finished.connect(_leave_gallery)
	gallery_button = _report_button(Words.t("Gallery of Shame"), func(): _show_gallery(true))
	rematch_button = _report_button(Words.t("Rematch"), _rematch)
	return_button = _report_button(Words.t("Return to lobby"), func():
		if net.mode == NetSession.Mode.HOST:
			net.host_back_to_lobby()
		_return_to_lobby())
	skin_roll = SkinRoll.new()
	hud.add_child(skin_roll)
	tutorial = Tutorial.new()
	hud.add_child(tutorial)
	hud.move_child(tutorial, result_panel.get_index())   # the statistics page covers it
	tutorial.reading_changed.connect(func(_on): _update_pause())
	tutorial.learned.connect(_on_learned)
	tutorial.leave_pressed.connect(_return_to_lobby)


func _report_button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(150, 44)
	b.pressed.connect(on_press)
	result_panel.buttons.add_child(b)
	return b


## The selection: picture with its health below, then name, status, whatever
## is in progress, and the stat chart. Everything else is in its tooltip.
func _build_sel_pane() -> void:
	sel_pane = PanelContainer.new()
	sel_pane.add_theme_stylebox_override("panel", _style(INSET, GILT, 2, 3, 6))
	sel_pane.size_flags_vertical = Control.SIZE_SHRINK_END
	sel_pane.mouse_entered.connect(_on_sel_hover.bind(true))
	sel_pane.mouse_exited.connect(_on_sel_hover.bind(false))
	console.add_child(sel_pane)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 9)
	sel_pane.add_child(row)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 3)
	left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(left)
	portrait = TextureRect.new()
	portrait.custom_minimum_size = Vector2(92, 72)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	left.add_child(portrait)
	hp_bar = _make_bar(Color(0.25, 0.72, 0.3), 18)
	left.add_child(hp_bar)
	mana_bar = _make_bar(Color(0.3, 0.45, 0.95), 18)
	left.add_child(mana_bar)
	sel_info = VBoxContainer.new()
	sel_info.add_theme_constant_override("separation", 2)
	sel_info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(sel_info)
	sel_name = _outlined(Label.new(), 18)
	sel_info.add_child(sel_name)
	sel_sub = _outlined(Label.new(), 14, GILT.lightened(0.2))
	sel_info.add_child(sel_sub)
	for l in [sel_name, sel_sub]:
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	work_bar = _make_bar(Color(0.4, 0.65, 0.95), 20)
	sel_info.add_child(work_bar)
	prod_bar = _make_bar(Color(0.85, 0.68, 0.2), 20)
	sel_info.add_child(prod_bar)
	for b in [hp_bar, mana_bar, work_bar, prod_bar]:
		var t: Label = b.get_node("Text")
		t.add_theme_font_size_override("font_size", 13 if b == hp_bar or b == mana_bar else 14)
		t.clip_text = true
		t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	list_row = HBoxContainer.new()
	list_row.add_theme_constant_override("separation", 4)
	list_row.visible = false
	sel_info.add_child(list_row)
	stat_grid = GridContainer.new()
	stat_grid.columns = 2
	stat_grid.add_theme_constant_override("h_separation", 14)
	stat_grid.add_theme_constant_override("v_separation", 0)
	stat_grid.visible = false
	sel_info.add_child(stat_grid)
	for c in STAT_CELLS:
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", 6)
		stat_grid.add_child(pair)
		var k := _outlined(Label.new(), 14, STAT_COLORS[c[0]])
		k.text = Words.t(c[1])
		pair.add_child(k)
		var v := _outlined(Label.new(), 14)
		pair.add_child(v)
		_stat_cells[c[0]] = v


## Make the selection's column just wide enough for its texts. In steps, so
## a running countdown does not make the panel shiver.
func _fit_sel_pane() -> void:
	sel_pane.visible = sel_name.text != ""
	var w := 0.0
	for l in [sel_name, sel_sub, work_bar.get_node("Text"), prod_bar.get_node("Text")]:
		if l.is_visible_in_tree() or l == sel_name or l == sel_sub:
			w = maxf(w, l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x + 8)
	sel_info.custom_minimum_size.x = minf(ceilf(w / 24.0) * 24.0, SEL_TEXT_MAX)


## Pointing at the selection (or tapping it) shows the longer help.
func _on_sel_hover(on: bool) -> void:
	_sel_hover = on
	_show_sel_help()


func _show_sel_help() -> void:
	if not _hover_act.is_empty():
		return
	# A status too long for the panel is worth a tooltip too.
	var cut := sel_sub.get_theme_font("font").get_string_size(sel_sub.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x > SEL_TEXT_MAX
	tip_panel.visible = _sel_hover and sel_pane.visible and (_sel_help != "" or cut)
	if tip_panel.visible:
		tip_title.text = sel_name.text
		var body := _colorize(sel_sub.text + "\n" + _sel_help)
		if tip_body.text != body:
			tip_body.text = body
			tip_panel.reset_size()


func _on_match_started(p_settings: Dictionary, my_seat: int) -> void:
	settings = p_settings
	var team := 0
	for s in settings["seats"]:
		if int(s["seat"]) == my_seat:
			team = int(s["team"])
	_match_no += 1
	_vote = {}
	if options.visible:
		options.close()
	presentation.forget_names(false)
	query = Simulation.new(net.catalog, settings)
	view.query = query
	wave_ui.start_match()
	presentation.skin_id = _known_skin(settings.get("skin", ""))
	view.setup(net.catalog, presentation, my_seat, team, str(settings.get("map", "straight")), settings["seats"])
	for s in settings["seats"]:
		view.sprites.set_artist(int(s["seat"]), str(s.get("artist", "")))
		view.sprites.set_frames(int(s["seat"]), TrophyPage.frames(net.catalog, s.get("mastery", {})))
	view.visible = true
	skin_roll.start(presentation, settings)
	lobby_layer.visible = false
	title_layer.visible = false
	draft_page.visible = false
	_match_paid = false
	hud.visible = true
	result_panel.hide_report()
	gallery.visible = false
	gallery_button.visible = false
	_report_age = -1.0
	chat.dock(_chat_home, false)
	chat.start_match(settings["seats"], my_seat)
	chat_button.visible = chat.available
	message_label.text = ""
	# Start with the Artist selected, so the Build buttons are right there.
	sel = {"kind": "worker", "id": "lead"}
	view.selected_worker = "lead"
	view.selected_workers = ["lead"]
	menu = ""
	placing = {}
	minimap.setup(view, MINIMAP_MAX)
	match str(args.get("camera", "")):
		"fit":
			view.fit_camera()
		"fight":
			view.call_deferred("center_on_fight")
		"ridge":
			view.call_deferred("center_on_ridge")
	if args.has("select-pad"):
		view.selected_worker = ""
		sel = {"kind": "pad", "pad": int(args["select-pad"])}
		view.selected_pad = int(args["select-pad"])
	_select_tower_kind = str(args.get("select-tower", ""))
	if args.has("select-worker"):
		sel = {"kind": "worker", "id": str(args["select-worker"])}
		view.selected_worker = sel["id"]
		menu = str(args.get("menu", ""))
	if args.has("place"):
		placing = {"building": str(args["place"])}
		view.placing_building = placing["building"]
	tutorial.stop()
	if in_tutorial():
		var guide := TutorialGuide.new()
		guide.setup(query, presentation, my_seat)
		tutorial.start(guide, view, card, portrait_bar, func(): return {"sel": sel, "menu": menu, "placing": placing})
	sync_label.text = "" if net.is_authority() else Words.t("Waiting for first checkpoint...")
	_mismatches = 0
	_checkpoints = 0
	if settings.get("draft", false):
		print("[draft] %s" % " ".join(settings["seats"].map(func(x): return "%d:%s" % [int(x["seat"]), ",".join(x.get("families", []))])))
	print("[match] started seat=%d seed=%d limit=%d" % [my_seat, int(settings["seed"]), int(settings["time_limit_minutes"])])


## The match's skin; the host's word is only as good as what I can draw.
func _known_skin(id: Variant) -> String:
	return id if id is String and presentation.skins.has(id) else net.catalog.default_skin("map")


func _on_snapshot(s: Dictionary, interval: float) -> void:
	state = s
	if int(s["tick"]) > 8 * net.catalog.tps:
		skin_roll.visible = false   # a match I rejoined, or a sped up one
	if query != null:
		query.state = s
	view.set_state(s, interval)
	_refresh_hud()
	_refresh_vote()


const REASONS := {
	"not_enough_coins": "Not enough coins.",
	"builder_busy": "That worker is busy.",
	"plot_taken": "That spot is taken.",
	"out_of_bounds": "Too far from the battlefield.",
	"in_lane": "Keep the lane clear: paint beside it.",
	"on_ridge": "Paintings cannot go on the ridge.",
	"too_close": "Too close to another painting.",
	"near_tower": "Too close to a tower.",
	"builder_down": "That worker is down and will be back soon.",
	"enemy_grounds": "That is the enemy's walled grounds: paint on your side.",
	"enemy_half": "That is past the halfway line: paint on your half of the map.",
	"near_wall": "Too close to the wall.",
	"warmup": "Not yet: that opens when the countdown ends.",
	"not_in_loadout": "That family is not in your loadout.",
	"already_listed": "Already on the list.",
	"list_full": "That worker's list is full.",
	"building_limit": "You already have as many of these as allowed.",
	"upgrade_pending": "An upgrade is already running.",
	"top_rank": "This tower is fully upgraded.",
	"bad_branch": "That upgrade is not on this painting's branch.",
	"no_job": "Nothing to cancel.",
	"no_upgrade": "No upgrade to cancel.",
	"team_towers_full": "Your team already has a ridge tower for every player. Upgrade those instead.",
	"pad_taken": "That pad is taken.",
	"bad_pad": "That is not one of your pads.",
	"no_spawns": "That painting sends no troops.",
	"bad_lane": "This map has no such lane.",
	"needs_hero_painting": "Paint the Hero Painting first.",
	"hero_busy": "A hero is on the way.",
	"hero_limit": "You already lead as many heroes as you may.",
	"hero_owned": "That hero is already yours.",
	"already_owned": "You already have that.",
}


func _on_events(list: Array) -> void:
	view.show_events(list)
	for e in list:
		if e["type"] == "surrender_vote":
			_on_vote(e)
			continue
		if e["type"] == "takeover":
			var who := Words.t("Your seat") if int(e["seat"]) == net.my_seat else Words.t("A disconnected player's seat")
			message_label.text = Words.t("%s is now played by a %s bot.", [who, Words.t(str(net.catalog.economy["takeover_difficulty"]).capitalize())])
			continue
		if str(e["type"]).begins_with("monster_") and e.has("kind"):
			_on_monster(e)
			continue
		if int(e.get("seat", -1)) != net.my_seat:
			continue
		match str(e["type"]):
			"rejected":
				message_label.text = Words.t("Rejected: %s", Words.t(REASONS.get(str(e["reason"]), str(e["reason"]).replace("_", " "))))
			"built":
				if e["building"] == net.catalog.hero_building():
					message_label.text = Words.t("%s finished: click it to summon a hero.", presentation.building_name(e["building"]))
			"listed":
				message_label.text = Words.t("On the %s's list.", presentation.worker_name(e["builder"]))
			"order_dropped":
				message_label.text = Words.t("Off the list: %s", Words.t(REASONS.get(str(e["reason"]), str(e["reason"]).replace("_", " "))))
			"sold":
				message_label.text = Words.t("Sold for %d coins.", int(e["refund"]))
			"hero_level":
				message_label.text = Words.t("Your hero reached level %d.", int(e["level"]))
			"hero_died":
				message_label.text = Words.t("Your hero fell. You can summon it again right away.")
			"workshop_destroyed":
				message_label.text = Words.t("One of your paintings was destroyed.")


func _my_seat_state() -> Dictionary:
	for s in state.get("seats", []):
		if int(s["seat"]) == net.my_seat:
			return s
	return {}


func _secs(ticks: int) -> String:
	return AbilityText.secs(net.catalog, ticks)


## Coins per second for my seat: the base trickle plus every Art Gallery I own
## at its current tier (Mike: the top bar should count galleries).
func _income_per_s() -> float:
	var cat = net.catalog
	var eco: Dictionary = cat.economy
	var tps: int = cat.tps
	var rate: float = float(eco["income_coins"]) * int(query.paced(100)) / 100.0 * tps / float(eco["income_every_ticks"])
	return rate + query.gallery_rate(net.my_seat) / 6000.0


func _income_text() -> String:
	return Words.t("+%s/s", _rate_text(_income_per_s()))


## "2", "1.2": a rate with one decimal only when it has one.
func _rate_text(r: float) -> String:
	return ("%.1f" % r).trim_suffix(".0")


## Coins per second of a gallery that pays `per_minute` in the rules, at this
## match's pace.
func _gallery_text(per_minute: int) -> String:
	return Words.t("+%s coins per second", _rate_text(query.paced(per_minute * 100) / 6000.0))


func _coin_gate(coins: int, price: int) -> String:
	if coins >= price:
		return ""
	return Words.t("need %d more (%ds)", [price - coins, ceili(float(price - coins) / maxf(_income_per_s(), 1))])


func _refresh_hud() -> void:
	if state.is_empty() or query == null:
		return
	var me := _my_seat_state()
	if _select_tower_kind != "" and not me.is_empty():
		for st in state["structures"]:
			if st["kind"] == _select_tower_kind and int(st["team"]) == int(me["team"]):
				sel = {"kind": "tower", "id": int(st["id"])}
				view.selected_tower = int(st["id"])
				break
		_select_tower_kind = ""
	var tps: int = net.catalog.tps
	var tick := int(state["tick"])
	var secs := tick / tps
	var clock := "%d:%02d" % [secs / 60, secs % 60]
	var limit := int(state.get("time_limit_ticks", 0))
	if limit > 0:
		var left := maxi(limit - tick, 0) / tps
		clock = Words.t("%d:%02d left", [left / 60, left % 60])
		if query.in_final_push(tick):
			clock = Words.t("Final push  ") + clock
	clock_label.add_theme_color_override("font_color", Color(1, 0.5, 0.4) if query.in_final_push(tick) else Color(1, 0.93, 0.75))
	clock_label.text = clock
	coin_label.text = "%d  %s" % [int(me.get("coins", 0)), _income_text()]
	var cap: int = query.troop_cap(net.my_seat) if not me.is_empty() else 0
	var mine := _count_units(net.my_seat)
	food_label.text = "%d/%d" % [mine, cap]
	food_label.add_theme_color_override("font_color", Color(1, 0.5, 0.4) if cap > 0 and mine >= cap else Color(1, 0.93, 0.85))
	_update_countdown(tick)
	_update_final_push(tick)
	wave_ui.refresh_hud(tick)
	_update_monsters(tick)
	if me.is_empty():
		return
	_validate_selection(me)
	_sync_portraits(me)
	_refresh_console(me)


## My families for this match, in loadout order.
func _families() -> Array:
	return _my_seat_state().get("families", profile.loadout)


# --- selection -------------------------------------------------------------------

## Select something on the field (see GameView.pick_at) or {} for nothing.
## Selecting always closes a submenu and cancels a placement.
func _select(what: Dictionary) -> void:
	sel = what
	menu = ""
	selling = -1
	placing = {}
	var kind := str(what.get("kind", ""))
	view.selected_worker = str(what["id"]) if kind == "worker" else ""
	view.selected_workers = _group() if kind == "worker" else []
	view.selected_unit = int(what["id"]) if kind == "unit" else -1
	view.selected_at = _selected_point(what)
	view.selected_pad = int(what["pad"]) if kind == "pad" else -1
	view.selected_tower = int(what["id"]) if kind == "tower" else -1
	view.placing_building = ""
	_refresh_hud()


func _validate_selection(me: Dictionary) -> void:
	var ok := true
	match str(sel.get("kind", "")):
		"worker":
			ok = not query.builder(me, sel["id"]).is_empty()
		"painting":
			ok = not _producer_by_id(int(sel["id"])).is_empty()
		"site":
			var bw: Dictionary = query.builder(me, sel["builder"])
			ok = not bw.is_empty() and bw["job"].get("kind", "") == "construct"
		"unit":
			ok = not _unit_by_id(int(sel["id"])).is_empty()
		"tower":
			ok = not query.structure(int(sel["id"])).is_empty()
		"monster":
			ok = view.monsters().any(func(m): return int(m["id"]) == int(sel["id"]))
	if not state["result"].is_empty():
		ok = false
		placing = {}
		view.placing_building = ""
	if not ok:
		sel = {}
		menu = ""
		view.selected_worker = ""
		view.selected_workers = []
		view.selected_unit = -1
		view.selected_pad = -1
		view.selected_tower = -1
	view.selected_at = _selected_point(sel)


func _unit_by_id(id: int) -> Dictionary:
	for u in state.get("units", []):
		if int(u["id"]) == id:
			return u
	return {}


func _on_picked(what: Dictionary) -> void:
	if state.is_empty() or not state["result"].is_empty():
		return
	if not placing.is_empty():
		if str(what.get("kind", "")) == "ground":
			_place_at(what["at"])
		else:
			message_label.text = Words.t("Paint on open ground, away from the lane.")
		return
	if str(what.get("kind", "")) == "ground":
		_select({})
		return
	_select(what)


## Map point [x, y] of a selected painting or painting site, else [].
func _selected_point(what: Dictionary) -> Array:
	match str(what.get("kind", "")):
		"painting":
			var p := _producer_by_id(int(what["id"]))
			return p["at"] if not p.is_empty() else []
		"site":
			var bw: Dictionary = query.builder(_my_seat_state(), what["builder"]) if query != null else {}
			return bw["job"]["to"] if not bw.is_empty() and bw["job"].get("kind", "") == "construct" else []
	return []


## The selected workers: the box-selected group, or just the one.
func _group() -> Array:
	if str(sel.get("kind", "")) != "worker":
		return []
	return sel.get("group", [sel["id"]])


## A drag box around my workers selects them all (troops are never picked).
func _on_box_picked(ids: Array) -> void:
	if state.is_empty() or not state["result"].is_empty():
		return
	if ids.is_empty():
		_select({})
	elif ids.size() == 1:
		_select({"kind": "worker", "id": ids[0]})
	else:
		_select({"kind": "worker", "id": ids[0], "group": ids})


## Right-click on the ground: cancel a placement, or walk the selected
## workers there (a group spreads out around the point).
func _on_ground_right_clicked(at: Array) -> void:
	if not placing.is_empty():
		_cancel_placing()
	elif str(sel.get("kind", "")) == "worker" and not at.is_empty():
		if not query.in_field(int(at[0]), int(at[1])):
			message_label.text = REASONS["out_of_bounds"]
			return
		var ids := _group()
		var me := _my_seat_state()
		view.mark_move(at)   # the order was heard
		var gap := int(net.catalog.units_per_tile)
		for i in ids.size():
			var w: Dictionary = query.builder(me, ids[i])
			if w.is_empty() or query.is_down(w):
				continue
			var to := at
			if i > 0:
				var a := TAU * float(i - 1) / float(maxi(ids.size() - 1, 1))
				var p := [int(at[0]) + roundi(cos(a) * gap), int(at[1]) + roundi(sin(a) * gap)]
				if query.in_field(int(p[0]), int(p[1])):
					to = p
			net.send_command({"type": "move", "builder": ids[i], "to": to})


func _open_menu(m: String) -> void:
	menu = m
	_refresh_hud()


func _start_placing(bid: String) -> void:
	placing = {"building": bid}
	view.placing_building = bid
	_refresh_hud()


func _cancel_placing() -> void:
	placing = {}
	view.placing_building = ""
	_refresh_hud()


## Paint the building being placed at a map point. Shift keeps placing.
func _place_at(at: Array) -> void:
	var me := _my_seat_state()
	var bid: String = placing["building"]
	var why: String = query.placement_block_reason(int(at[0]), int(at[1]), int(me.get("team", -1)))
	if why == "" and query.near_listed(me, int(at[0]), int(at[1])):
		why = "too_close"
	if why != "":
		message_label.text = str(REASONS.get(why, why))
		return
	var who := _worker_for(me, bid)
	if who == "":
		message_label.text = str(REASONS["building_limit"])
		return
	net.send_command({"type": "build", "building": bid, "at": at, "builder": who, "queue": true})
	if not Input.is_key_pressed(KEY_SHIFT):
		_cancel_placing()


func _escape() -> void:
	if not placing.is_empty():
		_cancel_placing()
	elif selling != -1:
		_cancel_sale()
	elif menu != "":
		_open_menu("")
	elif not sel.is_empty():
		_select({})
	else:
		_open_options()


func _center_on_selection() -> void:
	match str(sel.get("kind", "")):
		"worker":
			view.center_on_worker(sel["id"])
		"unit":
			view.center_on_unit(int(sel["id"]))
		"painting", "site":
			if not view.selected_at.is_empty():
				view.center_on_at(view.selected_at)
		"pad":
			view.center_on_pad(int(sel["pad"]))
		"tower":
			view.center_on_structure(int(sel["id"]))
		_:
			view.center_on_yard()


func _cancel_sale() -> void:
	selling = -1
	_refresh_hud()


## Sell was pressed: the card asks Yes or No instead. Both keep clear of the
## Sell slot, so a double press never sells.
func _sale_question(acts: Array) -> void:
	if selling == -1:
		return
	var sale := acts.filter(func(a): return a.get("cmd", {}).get("type", "") == "sell" and int(a["cmd"]["producer"]) == selling)
	if sale.is_empty():
		selling = -1
		return
	var yes: Dictionary = sale[0].duplicate()
	var p := _producer_by_id(selling)
	_show(portrait.texture, Words.t("Sell the %s?", presentation.building_name(p["building"])), Words.t("You get %d coins back.", query.sale_refund(p)), "")
	yes.merge({"slot": CommandCard.ROW3, "glyph": Words.t("Yes"), "title": Words.t("Yes, sell it"), "sure": true}, true)
	acts.assign([yes, {"slot": CommandCard.LAST, "glyph": Words.t("No"), "title": Words.t("No, keep it"), "tip": Words.t("Esc does the same."), "fn": _cancel_sale}])


func _on_card(act: Dictionary) -> void:
	if act.get("cmd", {}).get("type", "") == "sell" and not act.has("sure"):
		selling = int(act["cmd"]["producer"])
	elif act.has("cmd"):
		selling = -1
		net.send_command(act["cmd"])
	elif act.has("fn"):
		(act["fn"] as Callable).call()
	_refresh_hud()


var _hover_act: Dictionary = {}
## True while _refresh_console hands the card its actions. The card re-emits
## the hovered slot from set_acts; refreshing the HUD from that signal looped
## forever (stack overflow, a frozen frame and a blank HUD) whenever the mouse
## rested on an empty slot.
var _filling_card := false


func _on_card_hover(act: Dictionary) -> void:
	_hover_act = act
	tip_panel.visible = not act.is_empty()
	if act.is_empty():
		if not _filling_card:
			_refresh_hud()
		return
	if act.has("preview"):
		# Hovering an upgrade: the chart shows what changes, old -> new.
		_show_unit_chart(act["preview"][1], act["preview"][0])
	tip_title.text = "%s  [%s]" % [str(act.get("title", "")), CommandCard.key_label(int(act["slot"]))]
	tip_body.text = _colorize(str(act.get("tip", "")))
	tip_panel.reset_size()


var _color_re: RegEx
var _colors: Dictionary = {}   # STAT_COLORS by the names the player reads


## Tooltip text with every stat name in its color (and [ escaped).
func _colorize(text: String) -> String:
	if _color_re == null:
		_colors = {}
		for name in STAT_COLORS:
			_colors[Words.t(name)] = STAT_COLORS[name]
		var names: Array = _colors.keys()
		names.sort_custom(func(a, b): return a.length() > b.length())
		_color_re = RegEx.create_from_string(("(%s)" if Words.no_spaces() else "\\b(%s)\\b") % "|".join(names))
	var out := ""
	var at := 0
	var t := text.replace("[", "[lb]")
	for m in _color_re.search_all(t):
		out += t.substr(at, m.get_start() - at)
		out += "[color=#%s]%s[/color]" % [(_colors[m.get_string()] as Color).to_html(false), m.get_string()]
		at = m.get_end()
	return out + t.substr(at)


static func _sentence(s: String) -> String:
	return s if s == "" else s[0].to_upper() + s.substr(1) + ("" if s.ends_with(Words.t(".")) else Words.t("."))


# --- worker portraits (left side) ----------------------------------------------------

func _worker_tex(w: Dictionary) -> Texture2D:
	var body: Color = Color(0.95, 0.95, 0.95) if str(w["family"]) == "" else presentation.family_color(w["family"])
	return view.sprites.worker_icon(w["id"], body, presentation.team_color(view.my_team), net.my_seat)


func _unit_tex(uid: String, seat: int = net.my_seat) -> Texture2D:
	var look: Dictionary = presentation.unit(uid)
	var tint: Color = Color.html(str(look["color"])) if look.has("color") else view._family_color(view._unit_family.get(uid, []))
	return view.sprites.unit_icon(uid, tint, seat)


func _family_colors(fams: Array) -> Array:
	return fams.map(func(f): return presentation.family_color(f))


func _painting_tex(bid: String, uid: String) -> Texture2D:
	return view.sprites.painting_texture(bid, uid, _family_colors(net.catalog.buildings[bid]["families"]), net.my_seat)


## One portrait per worker, then my hero while it is on the field.
func _portrait_entries(me: Dictionary) -> Array:
	var out: Array = []
	var tick := int(state["tick"])
	for w in me.get("builders", []):
		var down: bool = query.is_down(w)
		out.append({"key": w["id"], "tex": _worker_tex(w), "name": presentation.worker_name(w["id"]),
			"hp": 0.0 if down else float(w["hp"]) / maxf(float(w["max_hp"]), 1.0),
			"frac": _respawn_frac(w, tick) if down else _job_frac(w["job"], tick),
			"timer": "%d" % ceili(float(int(w["dead_until"]) - tick) / net.catalog.tps) if down else "",
			"on": _group().has(w["id"])})
	for u in state.get("units", []):
		if u.has("hero") and int(u["seat"]) == net.my_seat:
			out.append({"key": "hero", "unit": int(u["id"]), "tex": _unit_tex(u["unit"]), "name": "%s %d" % [presentation.unit_name(u["unit"]), int(u["level"])],
				"hp": float(u["hp"]) / maxf(float(u["max_hp"]), 1.0), "frac": -1.0, "timer": "",
			"on": str(sel.get("kind", "")) == "unit" and int(sel["id"]) == int(u["id"])})
	for i in out.size():
		out[i]["name"] = "%d  %s" % [i + 1, out[i]["name"]]
	return out


func _sync_portraits(me: Dictionary) -> void:
	var entries := _portrait_entries(me)
	var keys := ",".join(entries.map(func(e): return e["key"]))
	if portrait_bar.get_meta("keys", "") != keys:
		for c in portrait_bar.get_children():
			c.queue_free()
		for e in entries:
			var pc := PanelContainer.new()
			pc.mouse_filter = Control.MOUSE_FILTER_STOP
			pc.tooltip_text = Words.t("Click (or press its number) to select; double-click (or press it twice) to jump to it.")
			var key: String = e["key"]
			pc.gui_input.connect(func(ev): _on_portrait_input(ev, key))
			var vb := VBoxContainer.new()
			vb.name = "Box"
			vb.add_theme_constant_override("separation", 2)
			vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pc.add_child(vb)
			var tr := TextureRect.new()
			tr.name = "Pic"
			tr.custom_minimum_size = Vector2(64, 64)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			vb.add_child(tr)
			var tl := _outlined(Label.new(), 30)
			tl.name = "Timer"
			tl.set_anchors_preset(Control.PRESET_FULL_RECT)
			tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tr.add_child(tl)
			var nl := _outlined(Label.new(), 11)
			nl.name = "Name"
			nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			vb.add_child(nl)
			var hpb := _make_bar(Color(0.25, 0.72, 0.3), 6)
			hpb.name = "HP"
			vb.add_child(hpb)
			var bar := _make_bar(Color(0.4, 0.65, 0.95), 6)
			bar.name = "Bar"
			vb.add_child(bar)
			portrait_bar.add_child(pc)
		portrait_bar.set_meta("keys", keys)
	var boxes := portrait_bar.get_children().filter(func(c): return not c.is_queued_for_deletion())
	# Shrink the portraits (and then use a second column) so every worker
	# fits between the top bar and the console.
	var avail := get_viewport().get_visible_rect().size.y - portrait_bar.position.y - CHAT_CORNER_H
	var n := maxi(entries.size(), 1)
	var extra := 46.0   # name, two bars, padding and spacing around a picture
	var cols := 1
	var psize := minf(64.0, avail / n - extra)
	if psize < 40.0:
		cols = 2
		psize = minf(64.0, avail / ceili(n / 2.0) - extra)
	psize = maxf(psize, 24.0)
	portrait_bar.columns = cols
	var compact := psize < 48.0
	for i in mini(boxes.size(), entries.size()):
		var e: Dictionary = entries[i]
		var pc: PanelContainer = boxes[i]
		pc.set_meta("unit", int(e.get("unit", -1)))
		pc.add_theme_stylebox_override("panel", _style(Color(INSET, 0.9), GILT if e["on"] else Color("6b5536"), 3 if e["on"] else 2, 3, 4))
		var pic: TextureRect = pc.get_node("Box/Pic")
		pic.texture = e["tex"]
		pic.modulate = Color(0.35, 0.35, 0.35) if e["timer"] != "" else Color.WHITE
		(pc.get_node("Box/Pic/Timer") as Label).text = e["timer"]
		var label: Label = pc.get_node("Box/Name")
		label.text = str(e["name"]).get_slice(" ", 0) if compact else e["name"]
		pc.custom_minimum_size = Vector2(maxf(psize + 14.0, 40.0) if compact else 78.0, 0)
		_pic_size(pc, psize)
		_set_bar(pc.get_node("Box/HP"), float(e["hp"]))
		var bar: ProgressBar = pc.get_node("Box/Bar")
		bar.add_theme_stylebox_override("fill", _style(Color(0.85, 0.3, 0.25) if e["timer"] != "" else Color(0.4, 0.65, 0.95), Color.BLACK, 1, 2, 0))
		_set_bar(bar, float(e["frac"]))


func _pic_size(pc: PanelContainer, size: float) -> void:
	(pc.get_node("Box/Pic") as TextureRect).custom_minimum_size = Vector2(size, size)
	(pc.get_node("Box/Pic/Timer") as Label).add_theme_font_size_override("font_size", int(size * 0.45))


func _on_portrait_input(ev: InputEvent, key: String) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		_select_portrait(key, ev.double_click)
		portrait_bar.accept_event()


func _select_portrait(key: String, jump: bool) -> void:
	if key == "hero":
		for u in state.get("units", []):
			if u.has("hero") and int(u["seat"]) == net.my_seat:
				_select({"kind": "unit", "id": int(u["id"])})
				if jump:
					view.center_on_unit(int(u["id"]))
		return
	_select({"kind": "worker", "id": key})
	if jump:
		view.center_on_worker(key)


var _fkey_last := -1
var _fkey_time := 0


## The portrait keys (1-4, F1-F4) pick a portrait, the Artist first, then my heroes; pressing the same key twice quickly jumps to it.
func _portrait_key(i: int) -> void:
	var keys: Array = _portrait_entries(_my_seat_state()).map(func(e): return e["key"])
	if i >= keys.size():
		return
	var now := Time.get_ticks_msec()
	var jump := _fkey_last == i and now - _fkey_time < 400
	_fkey_last = i
	_fkey_time = now
	_select_portrait(keys[i], jump)


# --- console: selection portrait, stats and command card --------------------------

func _job_frac(job: Dictionary, tick: int) -> float:
	match str(job.get("kind", "")):
		"construct", "tower":
			var a := float(job["arrive_tick"])
			return 0.0 if tick < a else (tick - a) / maxf(float(job["finish_tick"]) - a, 1.0)
	return -1.0


func _worker_status(w: Dictionary) -> String:
	var job: Dictionary = w["job"]
	match str(job.get("kind", "")):
		"construct":
			return Words.t("Painting the %s", presentation.building_name(job["building"]))
		"tower":
			return Words.t("Building a %s on the ridge", _tower_name(job["tower"]))
		"move":
			return Words.t("Walking")
	if int(w.get("dead_until", 0)) > 0:
		return Words.t("Down")
	if not w["queue"].is_empty():
		if int(state["tick"]) < query.warmup_end():
			return Words.t("Ready to start")
		return Words.t("Waiting for %d coins", query.order_price(w["queue"][0]))
	return Words.t("Idle")


## What a listed order is called, and its picture (null: show the name).
func _order_look(o: Dictionary) -> Array:
	match str(o["type"]):
		"build":
			return [presentation.building_name(o["building"]), _painting_tex(o["building"], str(net.catalog.buildings[o["building"]].get("root", "")))]
		"build_tower":
			var first: String = net.catalog.defenses["ridge"]["first"]
			return [_tower_name(first), view.sprites.tower_texture(first, presentation.team_color(view.my_team))]
	return [Words.t(str(o["type"]).capitalize()), null]


## The worker's list under its status bar: one small button per waiting
## order, in turn; a click takes it off. Rebuilt only when the list changes,
## so a button is never freed under the mouse.
func _show_list(w: Dictionary) -> void:
	list_row.visible = not w["queue"].is_empty()
	var key := ",".join(w["queue"].map(func(o): return str(int(o["id"]))))
	if list_row.get_meta("key", "") == key:
		return
	list_row.set_meta("key", key)
	for c in list_row.get_children():
		list_row.remove_child(c)
		c.queue_free()
	for o in w["queue"]:
		var look := _order_look(o)
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(40, 40)
		b.tooltip_text = Words.t("%s, %d coins when its turn comes. Click to take it off the list.", [look[0], query.order_price(o)])
		if look[1] != null:
			b.icon = look[1]
			b.expand_icon = true
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		else:
			b.text = look[0]
			b.add_theme_font_size_override("font_size", 11)
		var id := int(o["id"])
		b.pressed.connect(func(): net.send_command({"type": "unqueue", "order": id}))
		list_row.add_child(b)


func _show(tex: Texture2D, title: String, sub: String, stats: String) -> void:
	portrait.texture = tex
	sel_name.text = title
	sel_sub.text = sub
	_sel_help = stats
	stat_grid.visible = false


func _refresh_console(me: Dictionary) -> void:
	for b in [hp_bar, mana_bar, work_bar, prod_bar]:
		_set_bar(b, -1.0)
	list_row.visible = false
	view.shown_lane = -1
	var acts: Array = []
	if not placing.is_empty():
		var bid: String = placing["building"]
		_show(_painting_tex(bid, ""), Words.t("Paint the %s", presentation.building_name(bid)), Words.t("Left-click a green spot"),
			Words.t("Left-click open ground (green circle): anywhere off the lane and the ridge, not touching another painting. Hold Shift to paint several: they go on the worker's list.\nRight-click or Esc cancels."))
		acts.append({"slot": CommandCard.LAST, "glyph": Words.t("Cancel"), "title": Words.t("Cancel"), "tip": Words.t("Stop placing (Esc or right-click)."), "fn": _cancel_placing})
	else:
		match str(sel.get("kind", "")):
			"worker":
				_worker_panel(me, acts)
			"painting", "site":
				_painting_panel(me, acts)
			"pad":
				_pad_panel(me, acts)
			"tower":
				_tower_panel(me, acts)
			"unit":
				_unit_panel(acts)
			"monster":
				_monster_panel()
			"masterpiece":
				_studio_panel(me, acts)
			_:
				# Nothing selected: an empty console.
				_show(null, "", "", "")
	_sale_question(acts)
	# Opening pause: orders may go on the Artist's list, all else waits.
	var wait: int = query.warmup_end() - int(state["tick"])
	if wait > 0:
		for a in acts:
			var ct := str(a.get("cmd", {}).get("type", ""))
			if a.get("lists", false):
				continue
			if a.get("spends", false) or (ct != "" and not Simulation.PAUSE_COMMANDS.has(ct)):
				a["disabled"] = true
				a["tip"] = str(a.get("tip", "")) + Words.t("\nOpens in %ds.", ceili(float(wait) / net.catalog.tps))
	_filling_card = true
	card.set_acts(acts)
	_filling_card = false
	if _hover_act.has("lane") and acts.any(func(a): return a.has("lane")):
		view.shown_lane = int(_hover_act["lane"])
		view.shown_lane_from = float(_hover_act["lane_from"])
	card_pane.visible = not acts.is_empty()
	_fit_sel_pane()
	_show_sel_help()
	if _hover_act.has("preview") and acts.any(func(a): return a.get("preview", []) == _hover_act["preview"]):
		_show_unit_chart(_hover_act["preview"][1], _hover_act["preview"][0])


func _studio_panel(me: Dictionary, acts: Array) -> void:
	var team := int(sel.get("team", me["team"]))
	var sh: Dictionary = state["strongholds"][team]
	var mp: String = presentation.structure("stronghold").get("name", "Masterpiece")
	_set_bar(hp_bar, float(sh["hp"]) / maxf(float(sh["max_hp"]), 1.0), "%d/%d" % [int(sh["hp"]), int(sh["max_hp"])])
	if state.has("waves") and team != int(me["team"]):
		_set_bar(hp_bar, 1.0, "")
		_show(view.sprites.stronghold_texture(presentation.team_color(team)), presentation.data["waves"]["source"], "", Words.t("The waves come from here. Nothing can break it: beat every wave to win."))
		return
	if team != int(me["team"]):
		_show(view.sprites.stronghold_texture(presentation.team_color(team)), Words.t("Enemy %s", mp), presentation.team_name(team),
			Words.t("Break their outer tower, any ridge towers, the inner tower and all four guards; then troops can hit the %s.", mp))
		return
	_show(view.sprites.stronghold_texture(presentation.team_color(team)), Words.t("Your %s", mp),
		presentation.team_name(team),
		Words.t("Click the %s, or their portrait on the left, to paint new portals. Right-click anywhere to walk there. Orders given while they are busy wait on their list. Press %s for the Artist; double-click a portrait or press its number twice to jump to it.\nClick a painting, a ridge pad or any troop to inspect it. %s, a middle-button drag or the screen edge pan, the wheel zooms, the minimap jumps. %s turns sound on or off, %s opens the options.", [
				presentation.worker_name("lead"), Keybinds.label("portrait_1"),
				" ".join(["cam_up", "cam_left", "cam_down", "cam_right"].map(func(a): return Keybinds.label(a))), Keybinds.label("mute"), Keybinds.label("options")]))


func _worker_panel(me: Dictionary, acts: Array) -> void:
	var id: String = sel["id"]
	var w: Dictionary = query.builder(me, id)
	var tick := int(state["tick"])
	var job: Dictionary = w["job"]
	_show(_worker_tex(w), presentation.artist_name(net.my_seat),
		Words.t("Lead builder"),
		Words.t("Paints everything: your families' portals, the %s and the %s.\nRight-click anywhere to walk there, even up to the ridge. Enemy towers shoot the %s in range; after a fall they are back at the %s in %s.", [
			Words.t(" and ").join(_economy_buildings().map(func(bid): return presentation.building_name(bid))), presentation.building_name(net.catalog.hero_building()), presentation.worker_name(id),
			presentation.structure("stronghold").get("name", "Masterpiece"), _secs(int(net.catalog.economy["builder_respawn_ticks"]))]))
	if query.is_down(w):
		sel_sub.text += Words.t("  -  Down")
		_set_bar(work_bar, _respawn_frac(w, tick), Words.t("Back in %s", _secs(int(w["dead_until"]) - tick)))
		return
	_set_bar(hp_bar, float(w["hp"]) / maxf(float(w["max_hp"]), 1.0), "%d/%d" % [int(w["hp"]), int(w["max_hp"])])
	_set_bar(work_bar, _job_frac(job, tick), Words.t("%s, %s left", [_worker_status(w), _secs(int(job.get("finish_tick", tick)) - tick)]) if job.has("finish_tick") else "")
	sel_sub.text += "  -  " + _worker_status(w)
	_show_list(w)
	if menu.begins_with("build_"):
		var f := menu.trim_prefix("build_")
		var slot := 0
		for bid in _building_order():
			if net.catalog.buildings[bid]["families"].has(f):
				acts.append(_build_act(me, bid, slot))
				slot += 1
		acts.append(_back_act())
		return
	if menu == "towers":
		_tower_menu_acts(me, acts)
		acts.append(_back_act())
		return
	var fi := 0
	for f in _families():
		var names: Array = []
		var root_bid := ""
		for bid in _building_order():
			var b: Dictionary = net.catalog.buildings[bid]
			if b["families"].has(f):
				names.append("%s (%s)" % [presentation.building_name(bid), presentation.job(b["role"])["name"]])
				if root_bid == "":
					root_bid = bid
		var ff: String = f
		acts.append({"slot": fi, "family": f, "icon": _painting_tex(root_bid, str(net.catalog.buildings[root_bid].get("root", ""))) if root_bid != "" else null,
			"caption": presentation.family_name(f), "title": Words.t("Build %s paintings", presentation.family_name(f)),
			"tip": Words.t("Portals to the %s dimension: %s.", [presentation.family_name(f), ", ".join(names)]),
			"fn": func(): _open_menu("build_" + ff)})
		fi += 1
	var coins := int(me["coins"])
	if id == "lead":
		# Mike (Dec 21): towers were only reachable by clicking a ridge pad.
		var first_tower: String = net.catalog.defenses["ridge"]["first"]
		acts.append({"slot": CommandCard.ROW3 + 1, "icon": view.sprites.tower_texture(first_tower, presentation.team_color(view.my_team)), "caption": Words.t("Towers"),
			"title": Words.t("Towers"), "tip": Words.t("Build a %s on a ridge pad (one for each player on the team, and one player may build them all), or upgrade your team's lane and guard towers.", _tower_name(first_tower)),
			"fn": func(): _open_menu("towers")})
		acts.append(_hero_painting_act(me))
		var es := CommandCard.ROW3 + 2
		for bid in _economy_buildings():
			acts.append(_build_act(me, bid, es))
			es += 1
	var kind := str(job.get("kind", ""))
	if kind != "" and kind != "move":
		acts.append({"slot": CommandCard.LAST, "glyph": Words.t("Stop"), "title": Words.t("Cancel %s", Words.lower(_worker_status(w))),
			"tip": Words.t("Refund %d coins.", query.cancel_refund(job, tick)), "cmd": {"type": "cancel_job", "builder": id}})


## The lane toggle (Mike, Dec 23): shows the lane in use, a press moves on
## to the next one. Costs nothing.
func _lane_act(slot: int, lane: int, cmd: Dictionary, from: float, tip: String) -> Dictionary:
	var n: int = query.lane_count()
	var next := (lane + 1) % n
	cmd["lane"] = next
	return {"slot": slot, "glyph": Words.t("Lane %d", (lane + 1)), "caption": Words.t("of %d", n), "title": Words.t("Lane %d of %d", [lane + 1, n]),
		"tip": (tip % (lane + 1)) + Words.t("\nPress to switch to lane %d. Lanes count from the top, and switching is free.", (next + 1)),
		"lane": lane, "lane_from": from, "cmd": cmd}


## The on/off switch of a troop painting (Mike, Dec 26). Costs nothing.
func _spawns_act(p: Dictionary) -> Dictionary:
	var off: bool = p.get("paused", false)
	return {"slot": CommandCard.ROW3, "glyph": Words.t("Spawns"), "caption": Words.t("OFF") if off else Words.t("ON"), "short": off,
		"title": Words.t("Spawns are off") if off else Words.t("Spawns are on"),
		"tip": Words.t("%s Switching is free.", (Words.t("This painting holds its next troop and sends nobody. Press to send troops again.") if off
			else Words.t("Press to stop this painting from sending troops, so it leaves room under your troop cap. It keeps one troop ready for when you turn it back on."))),
		"cmd": {"type": "set_spawns", "producer": p["id"], "on": off}}


## Arrows on the ground along the lane a painting of my team sends to.
func _show_lane_of(p: Dictionary) -> void:
	if p.has("lane") and _team_of(int(p["seat"])) == view.my_team:
		view.shown_lane = int(p["lane"])
		view.shown_lane_from = view._tiles(int(p["pos"]))


## " in lane 2" on maps with several lanes, for texts about places.
func _in_lane(lane: int) -> String:
	return Words.t(" in lane %d", (lane + 1)) if query.lane_count() > 1 else ""


func _pad_name(pad: int) -> String:
	return Words.t("ridge pad %d%s", [pad % query.pads_per_lane() + 1, _in_lane(query.lane_of_pad(pad))])


func _back_act() -> Dictionary:
	return {"slot": CommandCard.LAST, "glyph": Words.t("Back"), "title": Words.t("Back"), "tip": Words.t("Back to the main commands (Esc)."), "fn": func(): _open_menu("")}


func _gate_text(gate: String) -> String:
	return "" if gate == "" else "\n" + _sentence(gate)


func _build_act(me: Dictionary, bid: String, slot: int) -> Dictionary:
	var b: Dictionary = net.catalog.buildings[bid]
	var coins := int(me["coins"])
	var cost := int(b["build_cost"])
	var who := _worker_for(me, bid)
	var root := str(b.get("root", ""))
	var tip := ""
	var title: String = presentation.building_name(bid)
	var caption := Words.t("Free") if cost == 0 else str(cost)
	if b["heroes"]:
		tip = Words.t("Makes no troops. %s, %s to paint. While it stands you can summon heroes at it: a melee and a ranged one from each of your families. Upgrades make them arrive at a higher level and learn faster.", [Words.t("Free") if cost == 0 else Words.t("%d coins", cost), _secs(int(b["build_ticks"]))])
	elif not b["income"].is_empty():
		tip = Words.t("Makes no troops. %d coins, %s to paint, then %s, up to %s at tier %d. You own %d of %d.%s", [
			cost, _secs(int(b["build_ticks"])), _gallery_text(int(b["income"][0])), _gallery_text(int(b["income"][-1])).get_slice(" ", 0), b["income"].size(),
			query.owned_count(me, bid), query.building_limit(me, bid),
			Words.t("\nYou may own more because the other team has more players.") if query.building_limit(me, bid) > int(b["max_per_seat"]) else ""])
	else:
		var job: Dictionary = presentation.job(b["role"])
		title = "%s: %s" % [job["name"], title]
		caption = "%s %d" % [job["name"], cost]
		var spells: Array = _unit_abilities(root, {}).map(func(a): return "\n%s: %s" % [a["title"], str(a["tip"]).get_slice("\n", 0)])
		tip = Words.t("%s. %d coins, %s to paint, then a %s every %s. Upgrades to tier %d.\n%s%s", [
			_sentence(job["hint"]).trim_suffix(Words.t(".")), cost, _secs(int(b["build_ticks"])),
			presentation.unit_name(root), _secs(int(b["launch_ticks"])), b["upgrades"].size() + 1, _unit_stats(root), "".join(spells)])
	return _order(me, {"slot": slot, "building": bid, "icon": _painting_tex(bid, root), "caption": caption, "title": title,
		"tip": tip, "spends": true, "fn": func(): _start_placing(bid)}, cost, coins, str(REASONS["building_limit"]) if who == "" else "", who)


## Finish a card button that gives a worker an order: greyed out with the
## reason when it cannot be given, on the worker's list when it is busy.
func _order(me: Dictionary, act: Dictionary, cost: int, coins: int, gate: String, who: String = "lead") -> Dictionary:
	var note := ""
	var short := false
	act["lists"] = true
	if gate == "":
		var w: Dictionary = query.builder(me, who)
		if act.has("cmd"):
			act["cmd"]["queue"] = true
			if query.on_list(me, act["cmd"]):
				gate = Words.t("already on the list")
		if gate == "" and query.must_queue(w):
			if w["queue"].size() >= int(net.catalog.economy["builder_queue_max"]):
				gate = Words.t("the %s's list is full", presentation.worker_name(who))
			elif int(state["tick"]) < query.warmup_end():
				note = Words.t("\nGoes on the %s's list now; work starts, and is paid for, when the countdown ends.", presentation.worker_name(who))
			else:
				note = Words.t("\nThe %s is busy: this goes on the list, and is paid for when its turn comes.", presentation.worker_name(who))
		elif gate == "" and coins < cost:
			gate = _coin_gate(coins, cost)
			short = true
	act["tip"] += note + _gate_text(gate)
	act["disabled"] = gate != ""
	act["short"] = short
	return act


func _economy_buildings() -> Array:
	return _building_order().filter(func(bid): return not net.catalog.buildings[bid]["income"].is_empty())


## The Hero Painting on the Artist's card: paint it, or go to the one I have.
func _hero_painting_act(me: Dictionary) -> Dictionary:
	var bid: String = net.catalog.hero_building()
	var mine: Dictionary = query.owned_painting(me, bid)
	if mine.is_empty():
		return _build_act(me, bid, CommandCard.ROW3)
	return {"slot": CommandCard.ROW3, "icon": _painting_tex(bid, ""), "caption": Words.t("Heroes"), "title": Words.t("Heroes"),
		"tip": Words.t("Go to your %s to summon a hero.", presentation.building_name(bid)),
		"fn": func(): _select({"kind": "painting", "id": int(mine["id"])}); view.center_on_at(mine["at"])}


## The Hero Painting (Mike, Dec 23): one column per family of the loadout,
## its melee hero above its ranged one.
func _hero_panel(me: Dictionary, p: Dictionary, acts: Array) -> void:
	var up: Dictionary = p["upgrade"]
	var tick := int(state["tick"])
	var h: Dictionary = net.catalog.assaults["heroes"]
	var my_own: bool = int(p["seat"]) == net.my_seat
	var b: Dictionary = net.catalog.buildings[p["building"]]
	var tier := int(p["tier"])
	var owner := Words.t("Heroes") if my_own else (Words.t("Ally painting") if _team_of(int(p["seat"])) == int(me["team"]) else Words.t("Enemy painting"))
	_show(_painting_tex(p["building"], ""), presentation.building_name(p["building"]), Words.t("Tier %d of %d  -  %s", [tier, b["upgrades"].size() + 1, owner]),
		Words.t("Heroes arrive at level %d%s. Up to %d in the field, summoned one at a time.", [
			query.hero_start_level(p), _learning(int(b["xp_pct"][tier - 1])), int(h["max_alive"])]))
	if int(p.get("max_hp", 0)) > 0:
		_set_bar(hp_bar, float(p["hp"]) / float(p["max_hp"]), "%d / %d" % [int(p["hp"]), int(p["max_hp"])])
	_show_lane_of(p)
	if not my_own:
		return
	if not up.is_empty():
		var span := maxf(float(up["finish_tick"]) - float(up["start_tick"]), 1.0)
		_set_bar(work_bar, (tick - float(up["start_tick"])) / span, (Words.t("Summoning %s, %s left", [presentation.unit_name(up["hero"]), _secs(int(up["finish_tick"]) - tick)])) if up.has("hero") \
			else Words.t("Upgrading to tier %d, %s left", [tier + 1, _secs(int(up["finish_tick"]) - tick)]))
		acts.append({"slot": CommandCard.LAST, "glyph": Words.t("Cancel"), "title": Words.t("Cancel the summoning") if up.has("hero") else Words.t("Cancel upgrade"), "tip": Words.t("Refund %d coins.", query.cancel_upgrade_refund(p)),
			"cmd": {"type": "cancel_upgrade", "producer": p["id"]}})
	var coins := int(me["coins"])
	if tier <= b["upgrades"].size() and (up.is_empty() or up.has("hero")):
		var rule: Dictionary = net.catalog.upgrade_rule(p["building"], tier + 1)
		var price := int(rule["cost"])
		var block: String = query.upgrade_block_reason(me, p, "")
		var up_gate := str(REASONS.get(block, block))
		var poor := block == "" and coins < price
		if poor:
			up_gate = _coin_gate(coins, price)
		acts.append({"slot": CommandCard.ROW3, "icon": _painting_tex(p["building"], ""), "caption": str(price), "title": Words.t("Upgrade to tier %d", (tier + 1)),
			"tip": Words.t("%s to upgrade; no summoning meanwhile. New heroes then arrive at level %d instead of %d, and all your heroes learn %d%% faster than at tier 1, also those already in the field.%s", [
				_secs(int(rule["ticks"])), int(b["start_level"][tier]), int(b["start_level"][tier - 1]), int(b["xp_pct"][tier]) - 100, _gate_text(up_gate)]),
			"disabled": up_gate != "", "short": poor, "cmd": {"type": "upgrade", "producer": p["id"], "to": ""}})
	var fams := _families()
	for id in net.catalog.heroes_of(fams):
		var r: Dictionary = query.hero_rules(net.my_seat, id)
		var cost := int(r["cost"])
		var why: String = query.hero_block_reason(me, id)
		var gate := str(REASONS.get(why, why))
		var short := why == "" and coins < cost
		if short:
			gate = _coin_gate(coins, cost)
		acts.append({"slot": fams.find(r["family"]) + (CommandCard.ROW2 if r["side"] == "ranged" else 0), "icon": _unit_tex(id), "caption": str(cost),
			"title": presentation.unit_name(id), "tip": Words.t("%s %s hero. %s to summon, arrives at level %d.\n%s\n%s%s", [presentation.family_name(r["family"]), Words.t(r["side"]), _secs(int(r["ticks"])), query.hero_start_level(p), _unit_stats(id, query.hero_start_level(p)),
				"\n".join(_unit_abilities(id, {}).map(func(a): return a["title"] + ": " + a["tip"])), _gate_text(gate)]),
			"disabled": gate != "", "short": short, "cmd": {"type": "hire_hero", "hero": id}})
	if query.lane_count() > 1:
		acts.append(_lane_act(CommandCard.SELL - 1, int(p["lane"]), {"type": "set_lane", "producer": p["id"]}, view._tiles(int(p["pos"])),
			Words.t("The next hero takes lane %d. Heroes already out keep their lane.")))
	acts.append({"slot": CommandCard.SELL, "glyph": Words.t("Sell"), "caption": "+%d" % query.sale_refund(p), "title": Words.t("Sell"),
		"tip": Words.t("Sell this painting for %d coins. Heroes already in the field stay.%s", [query.sale_refund(p), "" if up.is_empty() else Words.t("\nFinish or cancel the summoning first.") if up.has("hero") else Words.t("\nFinish or cancel the upgrade first.")]),
		"disabled": not up.is_empty(), "cmd": {"type": "sell", "producer": p["id"]}})


## How much faster heroes learn, for the Hero Painting's text.
func _learning(xp_pct: int) -> String:
	return "" if xp_pct == 100 else Words.t(" and learn %d%% faster", (xp_pct - 100))


func _tiles_text(units: int) -> String:
	return AbilityText.tiles(net.catalog, units)


## A troop's rules for one seat (mine if not given): players may have
## moved the stat points of their own family.
func _rules(uid: String, seat: int = -1) -> Dictionary:
	return query.unit_rules(net.my_seat if seat < 0 else seat, uid)


## The rules of a unit, for a hero as they are at this level.
func _hero_grown(uid: String, seat: int, level: int) -> Dictionary:
	if level <= 1:
		return _rules(uid, seat)
	return query.unit_stats({"hero": true, "unit": uid, "seat": seat, "level": level})


## One line of combat numbers (for tooltips). `level` is a hero's: its stats once it has grown that far.
func _unit_stats(uid: String, level: int = 1) -> String:
	var u := _hero_grown(uid, net.my_seat, level)
	return Words.t("%d HP, %s armor. %d %s damage every %s, range %s.", [int(u["hp"]), Words.t(str(u["armor"])),
		int(u["hit"]), Words.t(str(u["attack"])), _secs(int(u["gap_ticks"])), _tiles_text(int(u["reach_units"]))])


## The full stat block for the console, like a WC3 unit panel.
## A unit's chart stats: name -> [text, number to compare, higher is better,
## and a shorter text for the chart where there is one].
func _stat_values(uid: String, seat: int = -1, level: int = 1, giant: Dictionary = {}) -> Dictionary:
	var u: Dictionary = _hero_grown(uid, seat, level) if giant.is_empty() else query.unit_stats(giant)
	var upt := float(net.catalog.units_per_tile)
	var melee: bool = int(u["reach_units"]) <= net.catalog.units_per_tile
	var speed: float = float(u["speed_units_per_tick"]) * net.catalog.tps / upt
	return {
		"Health": [str(int(u["hp"])), float(u["hp"]), true],
		"Damage": [str(int(u["hit"])), float(u["hit"]), true],
		"Damage per second": [str(snappedf(_dps(u), 0.1)), _dps(u), true],
		"Attack type": [Words.t(str(u["attack"]).capitalize()), 0.0, true],
		"Attack speed": [Words.t("every %s", _secs(int(u["gap_ticks"]))), float(u["gap_ticks"]), false, _secs(int(u["gap_ticks"]))],
		"Range": [_tiles_text(int(u["reach_units"])) + (Words.t(" (melee)") if melee else ""), float(u["reach_units"]), true, Words.t("Melee") if melee else _short_tiles(int(u["reach_units"]))],
		"Armor": [Words.t(str(u["armor"]).capitalize()) + ("" if int(u["padding"]) == 0 else " +%d" % int(u["padding"])), float(u["padding"]), true],
		"Move speed": [Words.t("%s tiles/s", str(snappedf(speed, 0.1)).trim_suffix(".0")), speed, true, str(snappedf(speed, 0.1)).trim_suffix(".0")],
	}


func _dps(u: Dictionary) -> float:
	return float(u["hit"]) * net.catalog.tps / maxf(float(u["gap_ticks"]), 1.0)


## Fill and show the stat chart for a unit type. With `from`, show each
## changed stat as "old -> new", green where it improves, red where worse.
func _show_unit_chart(uid: String, from: String = "", seat: int = -1, level: int = 1, giant: Dictionary = {}) -> void:
	var now := _stat_values(uid, seat, level, giant)
	var old: Dictionary = _stat_values(from) if from != "" else {}
	var cells := {}
	for k in ["Damage", "Range", "Attack speed", "Armor", "Move speed"]:
		var v: Array = now[k]
		var text: String = v[-1] if v.size() > 3 else v[0]
		var tint := Color.WHITE
		if old.has(k) and old[k][0] != v[0]:
			text = "%s > %s" % [old[k][-1] if v.size() > 3 else old[k][0], text]
			if v[1] != old[k][1]:
				tint = Color(0.5, 1, 0.5) if (v[1] > old[k][1]) == v[2] else Color(1, 0.55, 0.45)
		if k == "Damage":
			text += " " + str(now["Attack type"][0])
		cells[k] = [text, tint]
	_fill_chart(cells)


## The chart leaves units out where the label says enough; the tooltips spell
## it all out.
func _short_tiles(units: int) -> String:
	return str(snappedf(float(units) / net.catalog.units_per_tile, 0.1)).trim_suffix(".0")


## Show these stats (name -> [text, color]) and hide the other cells.
func _fill_chart(cells: Dictionary) -> void:
	for k in _stat_cells:
		var cell: Label = _stat_cells[k]
		cell.get_parent().visible = cells.has(k)
		if cells.has(k):
			cell.text = cells[k][0]
			cell.add_theme_color_override("font_color", cells[k][1])
	stat_grid.visible = true


## The same chart for a tower: one ridge tower tier or fixed tower tier.
func _show_tower_chart(t: Dictionary, shots: int, reach_units: int) -> void:
	var cells := {
		"Damage": "%s%d %s" % ["" if shots == 1 else Words.t("%d x ", shots), int(t["hit"]), Words.t(str(t["attack"]).capitalize())],
		"Range": _short_tiles(reach_units),
		"Attack speed": _secs(int(t["gap_ticks"])),
		"Armor": "+%d" % int(t["armor_padding"]),
	}
	if int(t["regen_pm"]) > 0:
		cells["Mends"] = "%s%%/s" % String.num(int(t["regen_pm"]) / 10.0, 1)
	for k in cells:
		cells[k] = [cells[k], Color.WHITE]
	_fill_chart(cells)


## " (+25%)" for a numeric stat change (attack speed counts faster as
## better), or "" where a percentage means nothing.
func _pct_text(k: String, x: float, y: float) -> String:
	if x <= 0 or y == x or k == "Attack type" or k == "Armor":
		return ""
	var pct := roundi((y - x) / x * 100.0)
	if k == "Attack speed":
		pct = roundi((x / y - 1.0) * 100.0)
	return "  (%s%d%%)" % ["+" if pct >= 0 else "", pct]


## Armor classes a unit's attack type beats (multiplier above 1).
func _strong_vs(uid: String) -> Array:
	var atk := str(net.catalog.units[uid]["attack"])
	var out: Array = []
	var row: Dictionary = net.catalog.damage["multipliers"].get(atk, {})
	for armor in ["light", "medium", "heavy", "siege"]:
		var r = row.get(armor)
		if r is Array and r.size() == 2 and int(r[0]) > int(r[1]):
			out.append(Words.t(armor.capitalize()))
	return out


## What an upgrade brings, for the card tooltip: every changed stat with
## its difference, damage per second, abilities gained or lost, and what
## the new creature is strong against.
func _upgrade_text(from: String, to: String) -> String:
	var a := _stat_values(from)
	var b := _stat_values(to)
	var lines: Array = []
	for k in ["Health", "Damage", "Damage per second", "Attack speed", "Range", "Armor", "Move speed", "Attack type"]:
		if a[k][0] == b[k][0]:
			continue
		var diff := _pct_text(k, float(a[k][1]), float(b[k][1]))
		lines.append("%s: %s -> %s%s" % [Words.t(k), a[k][0], b[k][0], diff])
	if lines.is_empty():
		lines.append(Words.t("Same stats."))
	# Abilities by id (falling back to the title): new ones, ones that grow
	# (same kind and stat, e.g. a bigger armor aura) and ones lost.
	var old_ab: Array = _unit_abilities(from, {})
	var new_ab: Array = _unit_abilities(to, {})
	var key := func(x: Dictionary) -> String: return str(x.get("id", x["title"]))
	var shape := func(x: Dictionary) -> String:
		var rule: Dictionary = net.catalog.get("abilities").get(str(x.get("id", "")), {}) if net.catalog.get("abilities") is Dictionary else {}
		return "" if rule.is_empty() else "%s:%s" % [rule.get("kind", ""), rule.get("stat", "")]
	var old_keys: Array = old_ab.map(key)
	var old_shapes: Array = old_ab.map(shape)
	var new_keys: Array = new_ab.map(key)
	var new_shapes: Array = new_ab.map(shape)
	for i in new_ab.size():
		if old_keys.has(new_keys[i]):
			continue
		var grows: bool = new_shapes[i] != "" and old_shapes.has(new_shapes[i])
		lines.append("%s  %s: %s" % [Words.t("STRONGER") if grows else Words.t("NEW"), new_ab[i]["title"], str(new_ab[i]["tip"]).get_slice("\n", 0)])
	for i in old_ab.size():
		if not new_keys.has(old_keys[i]) and (old_shapes[i] == "" or not new_shapes.has(old_shapes[i])):
			lines.append(Words.t("Loses %s.", old_ab[i]["title"]))
	var sv := _strong_vs(to)
	if not sv.is_empty():
		lines.append(Words.t("Strong against %s armor.", Words.t(" and ").join(sv)))
	return "\n".join(lines)


func _unit_sheet(uid: String) -> String:
	var u := _rules(uid)
	var melee: bool = int(u["reach_units"]) <= net.catalog.units_per_tile
	var speed: float = float(u["speed_units_per_tick"]) * net.catalog.tps / net.catalog.units_per_tile
	return Words.t("Damage %d (%s)     Attack speed %s     Range %s%s\nArmor %s%s     Move speed %s tiles/s", [
		int(u["hit"]), Words.t(str(u["attack"]).capitalize()), _secs(int(u["gap_ticks"])), _tiles_text(int(u["reach_units"])), Words.t(" (melee)") if melee else "",
		Words.t(str(u["armor"]).capitalize()), "" if int(u["padding"]) == 0 else Words.t(" +%d padding", int(u["padding"])), str(snappedf(speed, 0.1)).trim_suffix(".0")])


## Abilities and traits of a unit, from its rules: [{title, tip}].
## `live` is the unit in the state (for heroes' mana and level), or {}.
func _unit_abilities(uid: String, live: Dictionary) -> Array:
	var u := _rules(uid, int(live.get("seat", -1)))
	var out: Array = []
	var roster: Dictionary = net.catalog.assaults["heroes"]["roster"]
	if roster.has(uid):
		var ab: Dictionary = query.hero_rules(int(live.get("seat", net.my_seat)), uid)["ability"]
		var tip := AbilityText.hero(net.catalog, ab)
		tip += Words.t("\nCosts %d mana, cooldown %s. Values grow at hero levels %s.", [int(ab["mana"]), _secs(int(ab["cooldown_ticks"])),
			", ".join(net.catalog.assaults["heroes"]["rank_at_level"].map(func(x): return str(int(x))))])
		out.append({"title": presentation.hero_ability(uid, str(ab.get("spell", "")), str(ab["kind"])), "tip": tip})
	for aid in u.get("abilities", []):
		var tab: Dictionary = net.catalog.abilities[aid]
		var amount: int = net.catalog.spell_amount(aid, u) if net.catalog.SPELL_KEYS.has(tab["kind"]) else 0
		out.append({"id": aid, "title": presentation.ability_name(aid), "tip": AbilityText.troop(net.catalog, tab, amount)})
	if bool(u.get("splash", false)):
		out.append({"title": Words.t("Splash"), "tip": Words.t("Its hits also strike enemies next to the target.")})
	if bool(u.get("pursuit", false)):
		out.append({"title": Words.t("Pursuit"), "tip": Words.t("Deals extra damage to ranged troops.")})
	if bool(u.get("bypass", false)):
		out.append({"title": Words.t("Armor piercing"), "tip": Words.t("Ignores the target's padding.")})
	if int(u.get("structure_multiplier", 1)) > 1:
		var weak: Array = []
		for atk in ["slashing", "blunt", "heroic"]:
			var r = net.catalog.damage["multipliers"][atk].get(str(u["armor"]))
			if r is Array and int(r[0]) >= 2 * int(r[1]):
				weak.append(Words.t(atk))
		out.append({"title": Words.t("Siege"), "tip": Words.t("Deals %dx damage to towers, paintings and the %s.", [int(u["structure_multiplier"]), presentation.structure("stronghold").get("name", "Masterpiece")])
			+ ("" if weak.is_empty() else Words.t(" Takes double damage from %s attacks.", ", ".join(weak)))})
	if str(u.get("targeting", "")) == "objective_first":
		out.append({"title": Words.t("Wall breaker"), "tip": Words.t("Goes for towers and buildings before troops.")})
	return out


func _unit_panel(acts: Array) -> void:
	var u := _unit_by_id(int(sel["id"]))
	var team := int(u["team"])
	var whose := Words.t("Your") if int(u["seat"]) == net.my_seat else (Words.t("Ally") if team == view.my_team else Words.t("Enemy"))
	var sub := Words.t("%s troop  -  %s", [whose, presentation.team_name(team)])
	if u.has("hero"):
		sub = Words.t("%s hero, level %d of %d  -  %s", [whose, int(u["level"]), net.catalog.assaults["heroes"]["level_xp"].size(), presentation.team_name(team)])
	if u.has("giant"):
		sub = Words.t("Boss: cleaves, and nothing holds it. Siege hurts it most.")
	if u.has("lane"):
		sub += Words.t("  -  lane %d", (int(u["lane"]) + 1))
	var abilities := _unit_abilities(u["unit"], u)
	var stats := ""
	if not abilities.is_empty():
		stats = Words.t("Abilities: ") + ", ".join(abilities.map(func(a): return a["title"])) + Words.t(". Point at them to read more.")
	_show(_unit_tex(u["unit"], int(u["seat"])), presentation.giant_name(u["unit"]) if u.has("giant") else presentation.unit_name(u["unit"], int(u["seat"])), sub, stats)
	_show_unit_chart(u["unit"], "", int(u["seat"]), int(u.get("level", 1)), u if u.has("giant") else {})
	var max_hp := float(u["max_hp"])
	_set_bar(hp_bar, float(u["hp"]) / maxf(max_hp, 1.0), "%d/%d" % [int(u["hp"]), int(max_hp)])
	if u.has("hero"):
		var mm := float(net.catalog.assaults["heroes"]["mana_max"])
		_set_bar(mana_bar, float(u["mana"]) / maxf(mm, 1.0), "%d/%d" % [int(u["mana"]), int(mm)])
	# Abilities sit on the command card like WC3 passives: hover to read.
	var slot := 0
	for a in abilities:
		acts.append({"slot": slot, "glyph": a["title"], "title": a["title"], "tip": a["tip"]})
		slot += 1


func _painting_panel(me: Dictionary, acts: Array) -> void:
	var coins := int(me.get("coins", 0))
	var tick := int(state["tick"])
	if sel["kind"] == "site":
		var bw: Dictionary = query.builder(me, sel["builder"])
		var job: Dictionary = bw["job"]
		_show(_painting_tex(job["building"], ""), presentation.building_name(job["building"]),
			Words.t("Being painted by the %s", presentation.worker_name(bw["id"])), "")
		_set_bar(work_bar, _job_frac(job, tick), Words.t("Ready in %s", _secs(int(job["finish_tick"]) - tick)))
		acts.append({"slot": CommandCard.LAST, "glyph": Words.t("Cancel"), "title": Words.t("Cancel painting"), "tip": Words.t("Refund %d coins.", query.cancel_refund(job, tick)),
			"cmd": {"type": "cancel_job", "builder": bw["id"]}})
		return
	var p := _producer_by_id(int(sel["id"]))
	var b: Dictionary = net.catalog.buildings[p["building"]]
	var up: Dictionary = p["upgrade"]
	var next_in := maxi(int(p["due_tick"]) - tick, 0)
	if b["heroes"]:
		_hero_panel(me, p, acts)
		return
	if not b["income"].is_empty():
		_gallery_panel(me, p, b, acts)
		return
	_show(_painting_tex(p["building"], p["unit"]), presentation.building_name(p["building"]),
		Words.t("Tier %d of %d  -  %s %s  -  spawns the %s", [int(p["tier"]), b["upgrades"].size() + 1, presentation.family_name(b["families"][0]), presentation.job(b["role"])["name"], presentation.unit_name(p["unit"])]), "")
	_show_unit_chart(p["unit"], "", int(p["seat"]))
	if int(p.get("max_hp", 0)) > 0:
		_set_bar(hp_bar, float(p["hp"]) / float(p["max_hp"]), "%d/%d" % [int(p["hp"]), int(p["max_hp"])])
	var frac := 1.0 if p["waiting"] else (tick - float(p["cycle_start"])) / float(b["launch_ticks"])
	var promoted := not up.is_empty() and int(up["finish_tick"]) <= int(p["due_tick"])
	var coming: String = presentation.unit_name(up["to"] if promoted and str(up["to"]) != "" else p["unit"])
	var paused: bool = p.get("paused", false) and _team_of(int(p["seat"])) == int(me["team"])
	var prod := Words.t("Troop cap full (%d): sends its troop when one of yours falls", query.troop_cap(int(p["seat"]))) if p["waiting"] else Words.t("Next %s in %s", [coming, _secs(next_in)])
	if paused:
		prod = Words.t("Spawns off: one %s is ready", presentation.unit_name(p["unit"])) if p["waiting"] else Words.t("Spawns off: %s ready in %s", [coming, _secs(next_in)])
	_set_bar(prod_bar, frac, prod)
	_show_lane_of(p)
	if int(p["seat"]) != net.my_seat:
		var owner := Words.t("Ally") if _team_of(int(p["seat"])) == int(me["team"]) else Words.t("Enemy")
		sel_sub.text = Words.t("%s painting  -  %s", [owner, sel_sub.text])
		return
	if not up.is_empty():
		var span := maxf(float(up["finish_tick"]) - float(up["start_tick"]), 1.0)
		_set_bar(work_bar, (tick - float(up["start_tick"])) / span, Words.t("Upgrading to tier %d (%s), %s left", [int(p["tier"]) + 1, presentation.unit_name(up["to"] if str(up["to"]) != "" else p["unit"]), _secs(int(up["finish_tick"]) - tick)]))
		acts.append({"slot": CommandCard.LAST, "glyph": Words.t("Cancel"), "title": Words.t("Cancel upgrade"), "tip": Words.t("Refund %d coins. Production keeps running.", query.cancel_upgrade_refund(p)),
			"cmd": {"type": "cancel_upgrade", "producer": p["id"]}})
	else:
		var slot := 0
		# The next tier is either a printed unit to pick, or a rank-up ("")
		# of the current one (Mike: tiers up to 10).
		var nexts: Array = b["tree"].get(p["unit"], [])
		if nexts.is_empty() or int(net.catalog.units[nexts[0]]["tier"]) != int(p["tier"]) + 1:
			nexts = [""] if int(p["tier"]) < b["upgrades"].size() + 1 else []
		var ru: Dictionary = net.catalog.rank_up
		for to in nexts:
			var why: String = query.upgrade_block_reason(me, p, to)
			var rule: Dictionary = net.catalog.upgrade_rule(p["building"], int(p["tier"]) + 1)
			var cost := int(rule.get("cost", 0))
			var gate := ""
			var short := false
			if why != "" and why != "not_enough_coins":
				gate = str(REASONS.get(why, why))
			elif coins < cost:
				gate = _coin_gate(coins, cost)
				short = true
			var title := Words.t("Upgrade to %s", presentation.unit_name(to)) if to != "" else ""
			var tip := ""
			var preview: Array = []
			if to != "":
				tip = Words.t("%d coins, %s to upgrade.\n%s%s", [cost, _secs(int(rule.get("ticks", 0))), _upgrade_text(p["unit"], to), _gate_text(gate)])
				preview = [p["unit"], to]
			else:
				title = Words.t("Rank up to tier %d", (int(p["tier"]) + 1))
				tip = Words.t("%d coins, %s to upgrade.\nNew %s get +%d%% Health, +%d%% Damage and +%d Armor padding per rank above tier %d.%s", [
					cost, _secs(int(rule.get("ticks", 0))), presentation.unit_name(p["unit"]), int(ru["hp_pct"]), int(ru["hit_pct"]), int(ru["padding"]),
					int(net.catalog.units[p["unit"]]["tier"]), _gate_text(gate)])
			var act := {"slot": slot, "icon": _unit_tex(to if to != "" else p["unit"]), "caption": str(cost), "title": title,
				"tip": tip,
				"disabled": gate != "", "short": short, "cmd": {"type": "upgrade", "producer": p["id"], "to": to}}
			if not preview.is_empty():
				act["preview"] = preview
			acts.append(act)
			slot += 1
	if query.lane_count() > 1:
		acts.append(_lane_act(CommandCard.SELL - 1, int(p["lane"]), {"type": "set_lane", "producer": p["id"]}, view._tiles(int(p["pos"])),
			Words.t("New troops from this painting take lane %d. Troops already out keep their lane.")))
	acts.append(_spawns_act(p))
	acts.append({"slot": CommandCard.SELL, "glyph": Words.t("Sell"), "caption": "+%d" % query.sale_refund(p), "title": Words.t("Sell"),
		"tip": Words.t("Sell this painting for %d coins.%s", [query.sale_refund(p), Words.t("\nFinish or cancel the upgrade first.") if not up.is_empty() else ""]),
		"disabled": not up.is_empty(), "cmd": {"type": "sell", "producer": p["id"]}})


## An economic building (Mike): raises its owner's coins per second; one line
## of tiers.
func _gallery_panel(me: Dictionary, p: Dictionary, b: Dictionary, acts: Array) -> void:
	var coins := int(me.get("coins", 0))
	var tick := int(state["tick"])
	var up: Dictionary = p["upgrade"]
	var income: Array = b["income"]
	var tier := int(p["tier"])
	_show(_painting_tex(p["building"], ""), presentation.building_name(p["building"]), Words.t("Tier %d of %d  -  %s", [tier, income.size(), _gallery_text(int(income[tier - 1]))]),
		Words.t("Makes no troops."))
	if int(p.get("max_hp", 0)) > 0:
		_set_bar(hp_bar, float(p["hp"]) / float(p["max_hp"]), "%d/%d" % [int(p["hp"]), int(p["max_hp"])])
	if int(p["seat"]) != net.my_seat:
		var owner := Words.t("Ally") if _team_of(int(p["seat"])) == int(me["team"]) else Words.t("Enemy")
		sel_sub.text = Words.t("%s gallery  -  %s", [owner, sel_sub.text])
		return
	if not up.is_empty():
		var span := maxf(float(up["finish_tick"]) - float(up["start_tick"]), 1.0)
		_set_bar(work_bar, (tick - float(up["start_tick"])) / span, Words.t("Upgrading to tier %d, %s left", [tier + 1, _secs(int(up["finish_tick"]) - tick)]))
		acts.append({"slot": CommandCard.LAST, "glyph": Words.t("Cancel"), "title": Words.t("Cancel upgrade"), "tip": Words.t("Refund %d coins. It keeps paying.", query.cancel_upgrade_refund(p)),
			"cmd": {"type": "cancel_upgrade", "producer": p["id"]}})
	elif tier < income.size():
		var rule: Dictionary = net.catalog.upgrade_rule(p["building"], tier + 1)
		var cost := int(rule.get("cost", 0))
		var why: String = query.upgrade_block_reason(me, p, "")
		var gate := ""
		var short := false
		if why != "" and why != "not_enough_coins":
			gate = str(REASONS.get(why, why))
		elif coins < cost:
			gate = _coin_gate(coins, cost)
			short = true
		acts.append({"slot": 0, "icon": _painting_tex(p["building"], ""), "caption": str(cost), "title": Words.t("Upgrade to tier %d", (tier + 1)),
			"tip": Words.t("%s to upgrade. Then %s instead of %s.%s", [_secs(int(rule.get("ticks", 0))), _gallery_text(int(income[tier])), _gallery_text(int(income[tier - 1])).get_slice(" ", 0), _gate_text(gate)]),
			"disabled": gate != "", "short": short, "cmd": {"type": "upgrade", "producer": p["id"], "to": ""}})
	acts.append({"slot": CommandCard.SELL, "glyph": Words.t("Sell"), "caption": "+%d" % query.sale_refund(p), "title": Words.t("Sell"),
		"tip": Words.t("Sell this gallery for %d coins.%s", [query.sale_refund(p), Words.t("\nFinish or cancel the upgrade first.") if not up.is_empty() else ""]),
		"disabled": not up.is_empty(), "cmd": {"type": "sell", "producer": p["id"]}})


## The Artist's Towers page: one button per ridge pad (build a Lookout
## there in one click, or select the tower standing on it), then the
## team's fixed towers so their upgrades are easy to find.
func _tower_menu_acts(me: Dictionary, acts: Array) -> void:
	var team := int(me["team"])
	var tcol: Color = presentation.team_color(team)
	var ridge: Dictionary = net.catalog.defenses["ridge"]
	var first: String = ridge["first"]
	var t2: Dictionary = ridge["tiers"][first]
	var coins := int(me.get("coins", 0))
	if query.lane_count() > 1:
		_lane_tower_acts(me, acts)
		return
	for pad in mini(query.pad_count(), 8):
		var p: int = pad
		var st: Dictionary = query.ridge_tower_on(team, pad)
		if not st.is_empty():
			var mine: bool = int(st["seat"]) == net.my_seat
			acts.append({"slot": pad, "icon": view.sprites.tower_texture(st["tower"], tcol), "caption": Words.t("Pad %d", (pad + 1)),
				"title": Words.t("%s on pad %d", [_tower_name(st["tower"]), pad + 1]),
				"tip": (Words.t("Your tower") if mine else Words.t("A teammate's tower")) + Words.t(": select it to upgrade.") + "\n" + _sentence(_tower_line(st["tower"])),
				"fn": func(): _select({"kind": "pad", "pad": p}); view.center_on_pad(p)})
			continue
		var why: String = query.tower_block_reason(me, pad)
		acts.append(_order(me, {"slot": pad, "icon": view.sprites.tower_texture(first, tcol), "caption": str(int(t2["cost"])),
			"title": Words.t("Build a %s on ridge pad %d", [_tower_name(first), pad + 1]),
			"tip": Words.t("The %s walks up the ramp and builds it: %s plus the walk. %s.", [presentation.worker_name("lead"), _secs(int(t2["work_ticks"])),
				_sentence(_tower_line(first)).trim_suffix(Words.t("."))]),
			"spends": true, "cmd": {"type": "build_tower", "pad": pad}}, int(t2["cost"]), coins, str(REASONS.get(why, why))))
	var slot := CommandCard.ROW3
	var short_names := {"outer": Words.t("Outer"), "inner": Words.t("Inner"), "guard": Words.t("Guards")}
	for fixed_kind in ["outer", "inner", "guard"]:
		var fk: String = fixed_kind
		var found: Dictionary = {}
		for st2 in state["structures"]:
			if st2["kind"] == fixed_kind and int(st2["team"]) == team:
				found = st2
				break
		if found.is_empty():
			slot += 1
			continue
		var sid := int(found["id"])
		acts.append({"slot": slot, "icon": view.sprites.tower_texture(fk, tcol), "caption": str(short_names[fk]),
			"title": Words.t("Select your %s", _tower_name(fk)), "tip": Words.t("Select it to see its tier and buy the next upgrade (any teammate may pay)."),
			"fn": func(): _select({"kind": "tower", "id": sid}); view.center_on_structure(sid)})
		slot += 1


## The Towers page on maps with several lanes: one lane at a time (its
## Lookout, outer and inner tower) with a toggle, and the shared guards.
func _lane_tower_acts(me: Dictionary, acts: Array) -> void:
	var team := int(me["team"])
	var tcol: Color = presentation.team_color(team)
	var ridge: Dictionary = net.catalog.defenses["ridge"]
	var first: String = ridge["first"]
	var t2: Dictionary = ridge["tiers"][first]
	var n: int = query.lane_count()
	var lane := tower_lane % n
	view.shown_lane = lane
	view.shown_lane_from = 0.0 if team == 0 else view.route.length
	# The outermost free pad; a ridge can still be clicked for another one.
	var pad := -1
	var why := "pad_taken"
	for i in range((lane + 1) * query.pads_per_lane() - 1, lane * query.pads_per_lane() - 1, -1):
		if not query.ridge_tower_on(team, i).is_empty() and query.tower_block_reason(me, i) != "":
			pad = i
			break
		if pad < 0 and ["", "team_towers_full"].has(query.tower_block_reason(me, i)):
			pad = i
			why = query.tower_block_reason(me, i)
	var p := maxi(pad, lane * query.pads_per_lane())
	var st: Dictionary = query.ridge_tower_on(team, p)
	if not st.is_empty():
		var whose := Words.t("Your") if int(st["seat"]) == net.my_seat else Words.t("Your team's")
		acts.append({"slot": 0, "icon": view.sprites.tower_texture(st["tower"], tcol), "caption": Words.t("Ridge"),
			"title": Words.t("%s %s%s", [whose, _tower_name(st["tower"]), _in_lane(lane)]), "tip": Words.t("Select it to upgrade.\n") + _sentence(_tower_line(st["tower"])),
			"fn": func(): _select({"kind": "pad", "pad": p}); view.center_on_pad(p)})
	else:
		acts.append(_order(me, {"slot": 0, "icon": view.sprites.tower_texture(first, tcol), "caption": str(int(t2["cost"])),
			"title": Words.t("Build a %s%s", [_tower_name(first), _in_lane(lane)]),
			"tip": Words.t("The %s walks up the ramp and builds it: %s plus the walk. %s.\nClick a pad on the ridge to pick another spot.", [
				presentation.worker_name("lead"), _secs(int(t2["work_ticks"])), _sentence(_tower_line(first)).trim_suffix(Words.t("."))]),
			"spends": true, "cmd": {"type": "build_tower", "pad": p}}, int(t2["cost"]), int(me.get("coins", 0)), str(REASONS.get(why, why))))
	var names := {"outer": Words.t("Outer"), "inner": Words.t("Inner"), "guard": Words.t("Guards")}
	for st2 in state["structures"]:
		if int(st2["team"]) != team or not names.has(st2["kind"]):
			continue
		var guard: bool = st2["kind"] == "guard"
		var slot := CommandCard.ROW2 + names.keys().find(st2["kind"])
		if (not guard and int(st2["lane"]) != lane) or acts.any(func(a): return int(a["slot"]) == slot):
			continue   # the guards share one button
		var sid := int(st2["id"])
		acts.append({"slot": slot, "icon": view.sprites.tower_texture(st2["kind"], tcol), "caption": names[st2["kind"]],
			"title": Words.t("Select your %s%s", [_tower_name(st2["kind"]), "" if guard else _in_lane(lane)]),
			"tip": Words.t("Select it to see its tier and buy the next upgrade (any teammate may pay)."),
			"fn": func(): _select({"kind": "tower", "id": sid}); view.center_on_structure(sid)})
	acts.append({"slot": CommandCard.SELL, "glyph": Words.t("Lane %d", (lane + 1)), "caption": Words.t("of %d", n), "title": Words.t("Towers of lane %d", (lane + 1)),
		"tip": Words.t("Press to show the towers of lane %d.", ((lane + 1) % n + 1)),
		"fn": func(): tower_lane = (lane + 1) % n; _refresh_hud()})


## A ridge pad: build a Lookout, upgrade it along one branch, or cancel an
## upgrade (GDD 11).
func _pad_panel(me: Dictionary, acts: Array) -> void:
	var coins := int(me.get("coins", 0))
	var tick := int(state["tick"])
	var pad := int(sel["pad"])
	var team := int(me["team"])
	var tcol: Color = presentation.team_color(team)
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
		_show(view.sprites.tower_texture(st["tower"], tcol), _tower_name(st["tower"]), Words.t("Tier %d of %d. %s", [int(ridge["tiers"][st["tower"]]["tier"]), query.fixed_ranks("outer").size(), _sentence(_pad_name(pad)).trim_suffix(Words.t("."))]) + ("" if mine else Words.t("  -  a teammate's")),
			_sentence(_tower_line(st["tower"])))
		var tier: Dictionary = ridge["tiers"][st["tower"]]
		_show_tower_chart(tier, int(tier["shots"]), int(tier["reach_units"]))
		_set_bar(hp_bar, float(st["hp"]) / maxf(float(st["max_hp"]), 1.0), "%d/%d" % [int(st["hp"]), int(st["max_hp"])])
		if up.is_empty():
			var slot := 0
			for to in ridge["tiers"][st["tower"]]["next"]:
				var t: Dictionary = ridge["tiers"][to]
				var why: String = query.tower_upgrade_block_reason(me, st, to)
				var gate := ""
				var short := false
				if why != "" and why != "not_enough_coins":
					gate = str(REASONS.get(why, why))
				elif coins < int(t["cost"]):
					gate = _coin_gate(coins, int(t["cost"]))
					short = true
				acts.append({"slot": slot, "icon": view.sprites.tower_texture(to, tcol), "caption": str(int(t["cost"])), "title": Words.t("Upgrade to %s", _tower_step(st["tower"], to)),
					"tip": Words.t("%s to upgrade. %s.%s", [_secs(int(t["work_ticks"])), _sentence(_tower_line(to)).trim_suffix(Words.t(".")), _gate_text(gate)]),
					"disabled": gate != "", "short": short, "cmd": {"type": "upgrade_tower", "structure": st["id"], "to": to}})
				slot += 1
		else:
			var span := maxf(float(up["finish_tick"]) - float(up["start_tick"]), 1.0)
			_set_bar(work_bar, (tick - float(up["start_tick"])) / span, Words.t("Upgrading to %s, %s left", [_tower_step(st["tower"], up["to"]), _secs(int(up["finish_tick"]) - tick)]))
			if int(up["seat"]) != net.my_seat:
				return
			acts.append({"slot": CommandCard.LAST, "glyph": Words.t("Cancel"), "title": Words.t("Cancel upgrade"),
				"tip": Words.t("Refund %d coins. The tower keeps shooting.", query._scaled(int(up["price"]), net.catalog.economy["cancel_refund"])),
				"cmd": {"type": "cancel_tower_upgrade", "structure": st["id"]}})
	elif not job_owner.is_empty():
		var job: Dictionary = job_owner["job"]
		_show(view.sprites.tower_texture(job["tower"], tcol), _tower_name(job["tower"]), Words.t("Going up on %s", _pad_name(pad)), "")
		_set_bar(work_bar, _job_frac(job, tick), Words.t("Ready in %s", _secs(int(job["finish_tick"]) - tick)))
		if int(job_owner["seat"]["seat"]) == net.my_seat:
			acts.append({"slot": CommandCard.LAST, "glyph": Words.t("Cancel"), "title": Words.t("Cancel tower"), "tip": Words.t("Refund %d coins.", query.cancel_refund(job, tick)),
				"cmd": {"type": "cancel_job", "builder": "lead"}})
	else:
		var first: String = ridge["first"]
		var t2: Dictionary = ridge["tiers"][first]
		var why2: String = query.tower_block_reason(me, pad)
		_show(view.sprites.tower_texture(first, tcol), _sentence(_pad_name(pad)).trim_suffix(Words.t(".")), Words.t("Open"),
			Words.t("The %s walks up the ramp and builds here. Towers fire across the cliff; troops below miss uphill shots one time in three.", presentation.worker_name("lead")))
		acts.append(_order(me, {"slot": 0, "icon": view.sprites.tower_texture(first, tcol), "caption": str(int(t2["cost"])), "title": Words.t("Build a %s", _tower_name(first)),
			"tip": Words.t("%s plus the walk. %s.", [_secs(int(t2["work_ticks"])), _sentence(_tower_line(first)).trim_suffix(Words.t("."))]),
			"cmd": {"type": "build_tower", "pad": pad}}, int(t2["cost"]), coins, str(REASONS.get(why2, why2))))


var _auto_hero_tick := -1


## --auto-hero: paint the Hero Painting, then summon the hero.
func _auto_hero(id: String) -> void:
	var me := _my_seat_state()
	if me.is_empty() or int(state["tick"]) == _auto_hero_tick:
		return
	if query.has_active_hero(me):
		args.erase("auto-hero")
		return
	_auto_hero_tick = int(state["tick"])
	var bid: String = net.catalog.hero_building()
	if query.hero_block_reason(me, id) == "":
		if int(me["coins"]) >= int(query.hero_rules(net.my_seat, id)["cost"]):
			net.send_command({"type": "hire_hero", "hero": id})
	elif query.owned_count(me, bid) == 0 and query.lead_builder(me)["job"].is_empty() and int(me["coins"]) >= int(net.catalog.buildings[bid]["build_cost"]):
		var lead: Dictionary = query.lead_builder(me)
		var at: Array = Bot.free_build_point(query, net.my_seat, Vector2i(int(lead["at"][0]), int(lead["at"][1])))
		if not at.is_empty():
			net.send_command({"type": "build", "building": bid, "at": at})


## Pick the worker for a build: only the selected worker (its card is the
## one showing the button), or with nobody selected the first idle worker
## that can paint it.
func _worker_for(me: Dictionary, bid: String) -> String:
	if view.selected_worker != "":
		return view.selected_worker if query.build_block_reason(me, view.selected_worker, bid) == "" else ""
	var order: Array = []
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


func _producer_by_id(id: int) -> Dictionary:
	for p in state.get("producers", []):
		if int(p["id"]) == id:
			return p
	return {}


func _team_of(seat_id: int) -> int:
	for s in state.get("seats", []):
		if int(s["seat"]) == seat_id:
			return int(s["team"])
	return 0


func _respawn_frac(w: Dictionary, tick: int) -> float:
	var span := float(net.catalog.economy["builder_respawn_ticks"])
	return 1.0 - clampf((float(w["dead_until"]) - tick) / maxf(span, 1.0), 0, 1)


func _tower_name(tier: String) -> String:
	return str(presentation.structure(tier).get("name", tier))


## What an upgrade turns a ridge tower into: another tower, or its next tier.
func _tower_step(from: String, to: String) -> String:
	return _tower_name(to) if _tower_name(to) != _tower_name(from) else Words.t("tier %d", int(net.catalog.defenses["ridge"]["tiers"][to]["tier"]))


func _tower_line(tier: String) -> String:
	var t: Dictionary = net.catalog.defenses["ridge"]["tiers"][tier]
	return _shots_line(int(t["hp"]), int(t["shots"]), t)


func _shots_line(hp: int, shots: int, t: Dictionary) -> String:
	return Words.t("%d HP, padding %d, 1 %s shot of %d every %s%s" if shots == 1 else "%d HP, padding %d, %d %s shots of %d every %s%s",
		[hp, int(t["armor_padding"])] + ([] if shots == 1 else [shots]) + [Words.t(t["attack"]), int(t["hit"]), _secs(int(t["gap_ticks"])), _regen_text(t)])


func _regen_text(t: Dictionary) -> String:
	var pm := int(t["regen_pm"])
	return "" if pm <= 0 else Words.t(", mends %s%% HP/s", String.num(pm / 10.0, 1))


func _rank_line(rank: Dictionary) -> String:
	var n := int(state["n"])
	var shots := int(rank["shots_per_n"]) * n
	return _shots_line(int(rank["hp_per_n"]) * n, shots, rank)


## A fixed tower of my team (lane tower or Masterpiece guard): any teammate
## may pay for its next tier; only the payer may cancel.
func _tower_panel(me: Dictionary, acts: Array) -> void:
	var st: Dictionary = query.structure(int(sel["id"]))
	if st.is_empty():
		return
	var coins := int(me.get("coins", 0))
	var tick := int(state["tick"])
	var tcol: Color = presentation.team_color(int(me["team"]))
	var rank := int(st.get("rank", 1))
	var ranks: Array = query.fixed_ranks(st["kind"])
	var up: Dictionary = st["upgrade"]
	_show(view.sprites.tower_texture(st["kind"], tcol), _tower_name(st["kind"]), Words.t("Tier %d of %d%s", [rank, ranks.size(), _in_lane(int(st["lane"])) if st.has("lane") else ""]),
		_sentence(_rank_line(ranks[rank - 1])) + ("" if rank < ranks.size() else Words.t(" Fully upgraded.")))
	_show_tower_chart(ranks[rank - 1], int(ranks[rank - 1]["shots_per_n"]) * int(state["n"]), int(net.catalog.defenses["fixed_conv"][st["kind"]]["reach_units"]))
	_set_bar(hp_bar, float(st["hp"]) / maxf(float(st["max_hp"]), 1.0), "%d/%d" % [int(st["hp"]), int(st["max_hp"])])
	if not up.is_empty():
		var span := maxf(float(up["finish_tick"]) - float(up["start_tick"]), 1.0)
		_set_bar(work_bar, (tick - float(up["start_tick"])) / span, Words.t("Upgrading to tier %d, %s left", [int(up["rank"]), _secs(int(up["finish_tick"]) - tick)]))
		if int(up["seat"]) == net.my_seat:
			if int(up["seat"]) != net.my_seat:
				return
			acts.append({"slot": CommandCard.LAST, "glyph": Words.t("Cancel"), "title": Words.t("Cancel upgrade"),
				"tip": Words.t("Refund %d coins. The tower keeps shooting.", query._scaled(int(up["price"]), net.catalog.economy["cancel_refund"])),
				"cmd": {"type": "cancel_tower_upgrade", "structure": st["id"]}})
	elif rank < ranks.size():
		var nxt: Dictionary = ranks[rank]
		var why: String = query.fixed_upgrade_block_reason(me, st)
		var gate := ""
		var short := false
		if why != "" and why != "not_enough_coins":
			gate = str(REASONS.get(why, why))
		elif coins < int(nxt["cost"]):
			gate = _coin_gate(coins, int(nxt["cost"]))
			short = true
		acts.append({"slot": 0, "icon": view.sprites.tower_texture(st["kind"], tcol), "caption": str(int(nxt["cost"])), "title": Words.t("Upgrade to tier %d", (rank + 1)),
			"tip": Words.t("%s to upgrade. %s.%s", [_secs(int(nxt["work_ticks"])), _sentence(_rank_line(nxt)).trim_suffix(Words.t(".")), _gate_text(gate)]),
			"disabled": gate != "", "short": short, "cmd": {"type": "upgrade_fixed", "structure": st["id"]}})


## The paintings my loadout can make, then the economic ones.
func _building_order() -> Array:
	var out: Array = []
	var mine := _families()
	for f in mine:
		for role in net.catalog.ROLES:
			out.append(net.catalog.painting_of(f, role))
	for bid in net.catalog.buildings:
		if not net.catalog.buildings[bid]["income"].is_empty():
			out.append(bid)
	return out


func _count_units(seat_id: int) -> int:
	var n := 0
	for u in state.get("units", []):
		if int(u["seat"]) == seat_id:
			n += 1
	return n


func _unhandled_input(event: InputEvent) -> void:
	if chat.typing() or not hud.visible or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var action := Keybinds.action_for(event.keycode)
	if event.keycode == KEY_ESCAPE:
		_escape()
	elif action.begins_with("portrait_"):
		_portrait_key(int(action.trim_prefix("portrait_")) - 1)
	elif action.begins_with("card_"):
		card.press_slot(CommandCard.slot_of(action))
	else:
		match action:
			"center_selection":
				_center_on_selection()
			"center_yard":
				view.center_on_yard()
			"select_artist":
				if not _my_seat_state().is_empty():
					_select({"kind": "worker", "id": "lead"})
			"mute":
				message_label.text = Words.t("Sound off.") if UserSettings.toggle_mute() else Words.t("Sound on.")
				_show_sound_state()
			"options":
				_open_options()
			"chat":
				chat.begin()
			_:
				return
	get_viewport().set_input_as_handled()
	_refresh_hud()


func _on_verified(tick: int, matches: bool, hash: String) -> void:
	_checkpoints += 1
	if not matches:
		_mismatches += 1
		push_warning("Desync at tick %d" % tick)
	sync_label.text = Words.t("Replay check: %s at tick %d (%s)%s", [
		Words.t("matches host") if matches else Words.t("MISMATCH"), tick, hash,
		"" if _mismatches == 0 else Words.t("  [%d mismatches]", _mismatches)])


## Win or lose, a finished match earns Paint, and playing well earns more
## (Mike).
func _pay_for_match(r: Dictionary, grade: String, tally: RefCounted) -> String:
	_match_news = {"mastery": [], "achievements": []}
	if _match_paid:
		return ""
	_match_paid = true
	if in_tutorial():
		if view.my_team != int(r.get("winner_team", -1)):
			return Words.t("The tutorial costs nothing: try it again any time.")
		var first: int = profile.finish_tutorial()
		return Words.t("+%d Paint for finishing the tutorial   (you have %d)", [first, profile.paint]) if first > 0 else Words.t("You know the basics. Now try a real match!")
	var outcome := "draw"
	if r.get("outcome") != "draw":
		outcome = "win" if view.my_team == int(r.get("winner_team", 0)) else "loss"
	var waves := int(r.get("waves", -1))
	var record: bool = waves > 0 and profile.note_waves(str(settings["waves"].get("level", "")), waves)
	var got: Dictionary = profile.award(int(r.get("tick", 0)), outcome, grade, waves)
	print("[paint] +%d +%d %s" % [got["base"], got["bonus"], grade])
	_match_news = profile.record_match(int(r.get("tick", 0)), outcome, grade, {"stats": tally.seats.get(net.my_seat, {}), "units": tally.units.get(net.my_seat, {})}, waves)
	net.set_mastery(profile.trophies.levels_of(net.catalog.families))
	print("[trophies] %s %s" % [_match_news["achievements"].map(func(a): return a["id"]), _match_news["mastery"].map(func(m): return "%s+%d" % [m["family"], m["gained"]])])
	if got["base"] <= 0:
		return Words.t("Too short a match to earn Paint.")
	var extra := ""
	if got["bonus"] > 0:
		extra = Words.t(" and +%d %s", [got["bonus"], Words.t("for being the MVP") if grade == "mvp" else Words.t("for playing well")])
	return Words.t("%s+%d Paint%s   (you have %d)", [Words.t("Your best yet!   ") if record else "", got["base"], extra, profile.paint])


## Fill the statistics page from the finished match.
func _show_report(r: Dictionary) -> void:
	var tally: RefCounted = net.match_tally()
	var draw: bool = r.get("outcome") == "draw"
	var winner := -1 if draw else int(r.get("winner_team", 0))
	var won: bool = winner == view.my_team
	var sub := ""
	if draw:
		sub = {"time": Words.t("Time ran out with both sides exactly level."), "surrender": Words.t("Both teams surrendered.")}.get(r.get("reason"), Words.t("Both Masterpieces fell."))
	else:
		var how := ""
		match str(r.get("reason", "")):
			"surrender":
				how = Words.t(": %s surrendered", presentation.team_name(1 - winner))
			"time":
				how = Words.t(" on time with the healthier %s", (Words.t("Masterpiece") if r.get("by") == "masterpiece" else Words.t("towers")))
		sub = Words.t("%s wins%s.", [presentation.team_name(winner), how])
	var words := {"title": Words.t("Draw") if draw else (Words.t("Victory!") if won else Words.t("Defeat")), "won": won, "sub": sub}
	if query.waves != null:
		words = wave_ui.result(r)
	sub = words["sub"]
	sub += "  %s" % _clock_text(int(r.get("tick", 0)))
	var players: Array = []
	var mvp: int = tally.mvp(winner)
	for s in settings["seats"]:
		var seat := int(s["seat"])
		if not tally.seats.has(seat):
			continue   # the waves themselves
		var star: String = tally.star(seat)
		var tint: Color = presentation.team_color(int(s["team"]))
		players.append({
			"seat": seat, "team": int(s["team"]), "color": tint,
			"name": Words.seat_name(s),
			"stats": tally.seats[seat], "score": tally.score(seat), "economy": tally.economy(seat),
			"worker": view.sprites.worker_icon("lead", Color(0.95, 0.95, 0.95), tint, seat),
			"star": _unit_tex(star, seat) if star != "" else null,
			"star_name": presentation.unit_name(star, seat) if star != "" else "",
			"praise": _praise(tally, seat),
		})
	# Teams together, the best of each first.
	players.sort_custom(func(a, b): return a["team"] < b["team"] if a["team"] != b["team"] else (a["score"] > b["score"] if a["score"] != b["score"] else a["seat"] < b["seat"]))
	var paint := _pay_for_match(r, tally.grade(net.my_seat, winner), tally)
	result_panel.show_report({"title": words["title"], "won": words["won"], "sub": sub,
		"paint": paint, "news": TrophyPage.news(net.catalog, presentation, profile.trophies, _match_news), "my_seat": net.my_seat, "mvp": mvp, "players": players})
	print("[mvp] seat %d score %d" % [mvp, tally.score(mvp) if mvp >= 0 else 0])


# --- the Gallery of Shame -------------------------------------------------------

## May come before this computer's own result, when its replay is behind.
func _on_gallery_opened() -> void:
	var names := {}
	var teams := {}
	for s in settings["seats"]:
		names[int(s["seat"])] = Words.seat_name(s)
		teams[int(s["seat"])] = int(s["team"])
	var pieces: Array = []
	for i in net.gallery.pieces.size():
		var seat: int = net.gallery.pieces[i]["seat"]
		var unit: String = net.gallery.pieces[i]["unit"]
		var tint: Color = presentation.team_color(teams.get(seat, 0))
		var lead := unit == Sprites.ARTIST
		pieces.append({
			"name": WordFilter.clean(presentation.artist_name(seat) if lead else presentation.unit_name(unit, seat), 32),
			"by": "you" if seat == net.my_seat else names.get(seat, "?"), "color": tint,
			"best_ok": net.gallery.may(net.my_seat, "best", i),
			"tex": func(): return view.sprites.worker_texture(unit, Color(0.95, 0.95, 0.95), tint, seat) if lead else view.sprites.unit_texture(unit, tint, seat),
			"sheet": func(): return view.sprites.worker_sheet(unit, seat) if lead else view.sprites.unit_sheet(unit, seat),
		})
	_gallery_votes = [0, 0]
	gallery.open(pieces, chat.available)
	gallery_button.visible = true
	_enter_gallery()
	if args.has("vote-art"):
		var last: int = pieces.size() - 1
		for i in pieces.size():
			if i != last and net.vote_art("best", i):
				break
		net.vote_art("worst", last)
		net.finish_voting()   # with one drawing each there may be nothing left to pick


## After the ceremony, once both the result and the drawings are here.
func _enter_gallery() -> void:
	if net.gallery != null and result_panel.visible and not result_panel.in_ceremony():
		_show_gallery(true)


func _show_gallery(on: bool) -> void:
	gallery.visible = on
	_tell_gallery()
	chat.dock(gallery.chat_slot if on else result_panel.chat_slot, true)


func _leave_gallery() -> void:
	net.finish_voting()
	_show_gallery(false)


func _tell_gallery() -> void:
	if net.gallery == null or gallery.closed:
		return
	var secs := ceili(net.gallery_left)
	gallery.tell(secs, _gallery_votes[0], _gallery_votes[1])
	result_panel.tell_shame(Words.t("Gallery of Shame: the others are still voting, %d s left.", secs))


func _on_gallery_closed(best: Array, worst: Array) -> void:
	var called := func(counts: Array) -> String:
		var won: Array = ArtVote.winners(counts)
		return Words.t("%d share it", won.size()) if won.size() > 2 else Words.t(" and ").join(won.map(func(i): return gallery.piece_name(i)))
	var parts: Array = []
	for e in [[Words.t("Best drawing: "), best], [Words.t("Worst drawing: "), worst]]:
		var who: String = called.call(e[1])
		if who != "":
			parts.append(e[0] + who)
	var text := Words.t("Nobody voted.") if parts.is_empty() else ".   ".join(parts) + "."
	gallery.reveal(best, worst, text)
	result_panel.tell_shame("" if parts.is_empty() else text)
	print("[gallery] best=%s worst=%s" % [best, worst])


func _clock_text(ticks: int) -> String:
	var secs := ticks / int(net.catalog.tps)
	return "%d:%02d" % [secs / 60, secs % 60]


## What earned the MVP the most points.
func _praise(tally: RefCounted, seat: int) -> String:
	var texts := {
		"troop_damage": Words.t("Dealt %s damage to enemy troops"),
		"siege_damage": Words.t("Dealt %s damage to towers and buildings"),
		"support": Words.t("Gave the team %s in healing, shields and speed"),
		"absorbed": Words.t("Soaked up %s damage for the team"),
		"gold": Words.t("Made %s gold with galleries"),
	}
	var best := "troop_damage"
	for k in texts:
		if int(tally.seats[seat][k]) * int(tally.weights[k]) > int(tally.seats[seat][best]) * int(tally.weights[best]):
			best = k
	return Words.fill(texts[best], MatchReport.commas(int(tally.seats[seat][best])))


func _on_result(r: Dictionary, hash: String, matches: bool) -> void:
	vote_panel.visible = false
	if options.visible:
		options.close()
	tutorial.stop()
	rematch_button.visible = net.mode != NetSession.Mode.CLIENT
	rematch_button.text = Words.t("Play it again") if in_tutorial() else Words.t("Rematch")
	return_button.text = Words.t("Back to title") if in_tutorial() else Words.t("Return to lobby")
	_show_report(r)
	_report_age = 0.0
	chat.dock(result_panel.chat_slot, true)
	if not matches:
		result_panel.warn(Words.t("WARNING: this result differs from the host's."))
	if args.has("say-after"):
		_auto_say(str(args["say-after"]))
	var role := "offline" if net.mode == NetSession.Mode.OFFLINE else ("host" if net.mode == NetSession.Mode.HOST else "client")
	var tents := [0, 0]
	for p in state.get("producers", []):
		tents[view.team_of_seat(int(p["seat"]))] += 1
	print("RESULT role=%s outcome=%s winner=%s reason=%s tick=%d hash=%s tents=%d/%d matches=%s checkpoints=%d mismatches=%d" % [
		role, r.get("outcome"), r.get("winner_team", "-"), r.get("reason"), int(r.get("tick", -1)), hash,
		tents[0], tents[1], matches, _checkpoints, _mismatches])
	if int(args.get("rematches", "0")) > 0:
		args["rematches"] = str(int(args["rematches"]) - 1)
		if matches and _mismatches == 0 and net.is_authority():
			await get_tree().create_timer(1.0).timeout
			print("[rematch]")
			_rematch()
		return
	if args.has("quit-on-result"):
		_result_exit_code = 0 if matches and _mismatches == 0 else 2
		await get_tree().create_timer(1.5).timeout
		get_tree().quit(_result_exit_code)


## Same seats, map and clock; a fresh match with new coins and clocks.
func _rematch() -> void:
	if net.mode == NetSession.Mode.HOST:
		if not net.host_rematch():
			_return_to_lobby()
			_on_status(Words.t("Someone left, so the lobby is open again."))
	elif net.mode == NetSession.Mode.OFFLINE:
		net.leave()
		if in_tutorial():
			_start_tutorial()
		else:
			_start_offline()


func _on_session_ended(reason: String) -> void:
	_return_to_lobby()
	_on_status(reason)
	if args.has("quit-on-result"):
		# The host may close the session right after the result arrives;
		# keep the result's exit code instead of reporting a lost session.
		get_tree().quit(_result_exit_code if _result_exit_code >= 0 else 3)


func _return_to_lobby() -> void:
	if options.visible:
		options.close()
	if net.mode == NetSession.Mode.OFFLINE:
		net.leave()
	hud.visible = false
	gallery.visible = false
	view.visible = false
	tutorial.stop()
	if in_tutorial():
		settings = {}
		_show_title("home")
	else:
		_show_lobby()
	draft_page.visible = false
	_show_lobby()
	state = {}
	if net.mode == NetSession.Mode.NONE:
		_reset_local_lobby()
	else:
		_refresh_lobby_ui()


## A short message over the battlefield, if there is one.
func hint(text: String) -> void:
	if hud.visible:
		message_label.text = text


func _auto_say(text: String) -> void:
	net.say(text.trim_prefix("team:"), text.begins_with("team:"))


# --- automation --------------------------------------------------------------------

func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		var s := str(a).trim_prefix("--")
		var eq := s.find("=")
		if eq >= 0:
			args[s.substr(0, eq)] = s.substr(eq + 1)
		else:
			args[s] = "1"


func _auto_waves(lb: RefCounted) -> void:
	var want := str(args["waves"])
	lb.set_mode("waves")
	lb.set_waves(want.get_slice(",", 0), int(want.get_slice(",", 1)))


func _auto_start() -> void:
	if args.has("name"):
		name_edit.text = args["name"]
	var port := int(args.get("port", str(NetSession.DEFAULT_PORT)))
	net.sim_speed = maxi(int(args.get("sim-speed", "1")), 1)
	if args.has("tutorial"):
		_start_tutorial()
	elif args.has("offline"):
		var lb: RefCounted = net.lobby
		lb.apply_preset(str(args.get("preset", net.catalog.lobby["default_preset"])), 0, _my_name())
		if args.has("map"):
			lb.set_map(str(args["map"]))
		if args.has("time-limit"):
			lb.set_time_limit(int(args["time-limit"]))
		if args.has("waves"):
			_auto_waves(lb)
		lb.set_monsters(args.has("monsters"))
		lb.set_draft(args.has("draft"))
		_start_offline(int(args.get("seed", "1")))
	elif args.has("host"):
		net.host(port, _my_name())
		if args.has("preset"):
			net.host_apply_preset(str(args["preset"]))
		if args.has("map"):
			net.host_set_map(str(args["map"]))
		if args.has("waves"):
			_auto_waves(net.lobby)
		net.host_set_draft(args.has("draft"))
		net.host_set_time_limit(int(args.get("time-limit", "0")))
		net.host_set_monsters(args.has("monsters"))
	elif args.has("join"):
		net.join(args["join"], port, _my_name())
	var party_port := int(args.get("party-port", str(Party.DEFAULT_PORT)))
	if args.has("party-open"):
		party.open(party_port, _my_name())
	elif args.has("party-join"):
		party.join_address(args["party-join"], party_port, _my_name())
	if args.has("party-page"):
		party_ui.open_page.call_deferred()
	if _restarted:
		return   # that invite was answered before
	# Steam starts the game this way when a friend's invite was accepted.
	var words := OS.get_cmdline_args()
	var at := words.find("+connect_lobby")
	if at >= 0 and at + 1 < words.size() and words[at + 1].is_valid_int():
		party.join_steam(words[at + 1].to_int())


## Party flags: act once enough members are here.
func _auto_party() -> void:
	if args.has("party-promote") and party.leading():
		for m in party.state.members:
			if m["name"] == args["party-promote"]:
				party_ui._open_menu(m["id"])
				party_ui._on_menu(PartyUi.MENU_PROMOTE)
				args.erase("party-promote")
				break
	if args.has("party-host") and net.mode == NetSession.Mode.NONE and party.leading() and party.state.members.size() >= int(args["party-host"]):
		party_ui.host(int(args.get("port", str(NetSession.DEFAULT_PORT))))
		net.host_set_time_limit(int(args.get("time-limit", "0")))


func _process(delta: float) -> void:
	view.input_blocked = options.visible or chat.typing() or result_panel.visible
	if _report_age >= 0.0:
		_report_age += delta
		_tell_gallery()
	_animate_countdown(delta)
	_collect_art()
	_auto_party()
	if message_label != null:
		if message_label.text != _last_msg:
			_last_msg = message_label.text
			_msg_age = 0.0
		else:
			_msg_age += delta
			if _msg_age > 6.0 and _last_msg != "":
				message_label.text = ""
	if args.has("screenshot"):
		_shot_timer += delta
		if args.has("screenshot-report") and _report_age < 0.0:
			_shot_timer = 0.0
		var due := _shot_timer >= float(args.get("screenshot-at", "5"))
		if args.has("screenshot-report"):
			due = _report_age >= float(args["screenshot-report"])
		if args.has("screenshot-game"):
			var at_tick := int(float(args["screenshot-game"]) * net.catalog.tps)
			due = not state.is_empty() and int(state["tick"]) >= at_tick
			# Drawing frames nobody sees takes most of the time without a graphics card.
			RenderingServer.render_loop_enabled = due or not state.is_empty() and int(state["tick"]) > at_tick - 40
			if str(args.get("camera", "")) == "boss" and due:
				# The first giant after that time that is in a fight.
				due = state["units"].any(func(u): return u.has("giant") and int(u["hp"]) < int(u["max_hp"]) * 9 / 10)
				RenderingServer.render_loop_enabled = due
		if due and not _shot_taken:
			_shot_taken = true
			if args.has("no-hud"):
				hud.visible = false
				view._overlay.visible = false
			if str(args.get("camera", "")) == "fight":
				view.center_on_fight()
				view.set_zoom(float(args.get("zoom", "2.5")))
			elif str(args.get("camera", "")).begins_with("tower:"):
				view.center_on_tower(str(args["camera"]).trim_prefix("tower:"))
				view.set_zoom(float(args.get("zoom", "2.5")))
			elif str(args.get("camera", "")) == "boss":
				for u in state["units"]:
					if u.has("giant"):
						view.center_on_unit(int(u["id"]))
						view.set_zoom(float(args.get("zoom", "2.5")))
			elif str(args.get("camera", "")) == "monster":
				view.center_on_monster()
				view.set_zoom(float(args.get("zoom", "2")))
			elif str(args.get("camera", "")) == "hero":
				if not view.center_on_hero():
					view.center_on_fight()
				view.set_zoom(float(args.get("zoom", "2.5")))
			RenderingServer.render_loop_enabled = true
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(args["screenshot"])
			print("[screenshot] ", args["screenshot"])
			get_tree().quit(0)
	var opened: bool = not state.is_empty() and query != null and int(state["tick"]) >= query.warmup_end()
	if args.has("auto-tower") and opened and state["result"].is_empty():
		var me0 := _my_seat_state()
		if not me0.is_empty() and str(me0.get("ridge", "")) == "" and query.lead_builder(me0)["job"].is_empty() and int(me0["coins"]) >= 120:
			net.send_command({"type": "build_tower", "pad": int(args["auto-tower"])})
			args.erase("auto-tower")
	if args.has("auto-lane") and not state.is_empty() and state["result"].is_empty():
		for p in state["producers"]:
			if int(p["seat"]) == net.my_seat and int(p.get("lane", -1)) != int(args["auto-lane"]) - 1:
				net.send_command({"type": "set_lane", "producer": p["id"], "lane": int(args["auto-lane"]) - 1})
	if args.has("auto-spawns-off") and not state.is_empty() and state["result"].is_empty():
		var left := int(args["auto-spawns-off"])
		for p in state["producers"]:
			if int(p["seat"]) == net.my_seat and left > 0 and net.catalog.buildings[p["building"]]["role"] != "":
				left -= 1
				if not p["paused"]:
					net.send_command({"type": "set_spawns", "producer": p["id"], "on": false})
	if args.has("surrender-at") and not state.is_empty() and int(state["tick"]) >= int(float(args["surrender-at"]) * net.catalog.tps):
		args.erase("surrender-at")
		_vote_surrender(true)
	if args.has("say") and not state.is_empty() and int(state["tick"]) >= int(float(args.get("say-at", "1")) * net.catalog.tps):
		_auto_say(str(args["say"]))
		args.erase("say")
	if args.has("leave-at") and not state.is_empty() and int(state["tick"]) >= int(float(args["leave-at"]) * net.catalog.tps):
		args.erase("leave-at")
		_leave_match()
		await get_tree().create_timer(1.0).timeout
		get_tree().quit(0)
		return
	if args.has("drop-at") and not state.is_empty() and int(state["tick"]) >= int(float(args["drop-at"]) * net.catalog.tps):
		print("[dropped] tick %d" % int(state["tick"]))
		get_tree().quit(0)
		return
	if args.has("hover") and hud.visible:
		# Like the mouse resting on the slot: the card re-emits it on refresh.
		card._hover = int(args["hover"])
		_on_card_hover(card._acts[card._hover])
	if args.has("press") and hud.visible and not card._acts[int(args["press"])].is_empty():
		card.press_slot(int(args["press"]))
		args.erase("press")
	if str(args.get("select-spot", "")) == "first" and not state.is_empty():
		for p in state["producers"]:
			if int(p["seat"]) == net.my_seat:
				_select({"kind": "painting", "id": int(p["id"])})
				args.erase("select-spot")
				break
	if args.has("select-unit") and not state.is_empty():
		for u in state["units"]:
			if int(u["seat"]) == net.my_seat and (u.has("hero") or not args.has("auto-hero")):
				_select({"kind": "unit", "id": int(u["id"])})
				view.center_on_unit(int(u["id"]))
				view.set_zoom(2.5)
				args.erase("select-unit")
				break
	if args.get("tutorial", "1") != "1" and tutorial.visible and tutorial.guide.lesson() != args["tutorial"]:
		_auto_timer -= delta
		if _auto_timer <= 0.0:
			_auto_timer = 0.25
			_follow_hint()
	if args.has("auto-hero") and opened and state["result"].is_empty():
		_auto_hero(str(args["auto-hero"]))
	if not args.has("auto-tents") or state.is_empty() or not state["result"].is_empty():
		return
	_auto_timer -= delta
	if _auto_timer > 0:
		return
	_auto_timer = 0.5
	var me := _my_seat_state()
	if me.is_empty() or query == null or not query.lead_builder(me)["job"].is_empty() or not query.lead_builder(me)["queue"].is_empty():
		return
	var owned := 0
	for p in state["producers"]:
		if int(p["seat"]) == net.my_seat:
			owned += 1
	# The loadout's paintings in turn: every family's tank, then supports...
	var fams: Array = me["families"]
	var roles: Array = net.catalog.ROLES
	var tent: String = net.catalog.painting_of(fams[owned % fams.size()], roles[owned / fams.size() % roles.size()])
	if owned >= int(args["auto-tents"]) or int(me["coins"]) < int(net.catalog.buildings[tent]["build_cost"]):
		return
	var lead: Dictionary = query.lead_builder(me)
	var at: Array = Bot.free_build_point(query, net.my_seat, Vector2i(int(lead["at"][0]), int(lead["at"][1])))
	if not at.is_empty():
		net.send_command({"type": "build", "building": tent, "at": at, "queue": true})
