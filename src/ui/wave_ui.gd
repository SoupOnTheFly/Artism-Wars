## Boss waves on the screen (Mike, Dec 27): the choices on the Play page, the
## wave and the bosses' health during the match, and the words of the result.
## The rules are src/sim/waves.gd; the names are "waves" in the presentation
## catalog. `main` is main.gd.
extends RefCounted

const Words := preload("res://src/text/words.gd")
const ChoiceRow := preload("res://src/ui/choice_row.gd")
const TINT := Color("e0705a")
const MODES := ["battle", "waves"]
const ANNOUNCE_S := 4.0

var main: Control
var mode_row: ChoiceRow
## Shown on the Play page for boss waves only, each in the place of something
## that only battles have (slot_box.gd).
var count_box: VBoxContainer
var level_box: VBoxContainer
var best_card: PanelContainer
var best_labels: Dictionary = {}   # level -> the Label with its best result
var count_row: ChoiceRow
var level_row: ChoiceRow
var hint: Label
## Takes the other team's place on the Play page.
var about: PanelContainer
var wave_label: Label
var boss_box: VBoxContainer
var _bars: Dictionary = {}     # boss unit id -> its ProgressBar
var _announced := 0
var _heat := 0   # of the wave announced last


func setup(p_main: Control) -> void:
	main = p_main


func _words() -> Dictionary:
	return main.presentation.data["waves"]


# --- Play page --------------------------------------------------------------------

func build_modes(col: VBoxContainer) -> void:
	mode_row = ChoiceRow.new()
	mode_row.setup(MODES.map(func(m): return {"text": _words()["modes"][m]["name"], "small": _words()["modes"][m]["blurb"]}), TINT, 17, Vector2(220, 0), Vector2(10, 5))
	mode_row.picked.connect(func(i): main._edit(func(): main.net.host_set_mode(MODES[i]), func(): _set_mode_here(MODES[i])))
	col.add_child(mode_row)


func build_counts(place: Node) -> void:
	count_box = _box(place, Words.t("How many waves?"))
	count_row = ChoiceRow.new()
	count_row.setup(_counts().map(func(c): return {"text": Words.t("%d waves", c) if c > 0 else Words.t("Endless"), "small": _words()["counts"].get(str(c), "")}), TINT, 17, Vector2(130, 0), Vector2(8, 5))
	count_row.picked.connect(func(i): _choose(main.net.lobby.wave_level, _counts()[i]))
	count_box.add_child(count_row)


func build_levels(place: Node) -> void:
	level_box = _box(place, Words.t("How hard?"))
	level_row = ChoiceRow.new()
	level_row.setup(_levels().map(func(l): return {"text": _level_name(l)}), TINT, 17, Vector2(130, 0), Vector2(8, 5))
	level_row.picked.connect(func(i): _choose(_levels()[i], main.net.lobby.wave_count))
	level_box.add_child(level_row)


func _box(place: Node, title: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	place.add_child(box)
	main._heading(box, title, TINT)
	return box


## The player's record on every level, in the place of the quick setups.
func build_best(place: Node) -> void:
	var col: VBoxContainer = main._card(place, "", TINT)
	best_card = col.get_parent()
	main._heading(col, Words.t("Your best"), TINT)
	var row := HBoxContainer.new()
	col.add_child(row)
	for l in _levels():
		var one := VBoxContainer.new()
		one.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		one.add_theme_constant_override("separation", 0)
		row.add_child(one)
		for size in [15, 13]:
			var label := Label.new()
			label.add_theme_font_size_override("font_size", size)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			one.add_child(label)
			if size == 15:
				label.text = _level_name(l)
			else:
				best_labels[l] = label


## What boss waves are, in the place of the other team.
func build_about(place: Node) -> void:
	var col: VBoxContainer = main._card(place, _words()["modes"]["waves"]["name"], TINT)
	about = col.get_parent()
	hint = Label.new()
	hint.text = Words.fill(str(_words()["about"]), int(main.net.catalog.waves["boss"]["every"]))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size.x = 500
	col.add_child(hint)


func _level_name(level: String) -> String:
	return Words.t(level.capitalize())


func _counts() -> Array:
	return main.net.catalog.waves["counts"]


func _levels() -> Array:
	return main.net.catalog.waves["levels"].keys()


func _set_mode_here(mode: String) -> void:
	main.net.lobby.set_mode(mode)


func _choose(level: String, count: int) -> void:
	main._edit(func(): main.net.host_set_waves(level, count), func(): main.net.lobby.set_waves(level, count))


func refresh_lobby(editable: bool) -> void:
	var lb: RefCounted = main.net.lobby
	var on: bool = lb.mode == "waves"
	mode_row.select(MODES.find(lb.mode))
	mode_row.set_locked(not editable)
	for box in [count_box, level_box, best_card, about]:
		box.visible = on
	count_row.select(_counts().find(lb.wave_count))
	count_row.set_locked(not editable)
	level_row.select(_levels().find(lb.wave_level))
	level_row.set_locked(not editable)
	for l in best_labels:
		var best: int = main.profile.best_waves.get(l, 0)
		best_labels[l].text = "-" if best == 0 else Words.t("1 wave") if best == 1 else Words.t("%d waves", best)


# --- match ------------------------------------------------------------------------

func build_hud(hud: Node) -> void:
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_CENTER_TOP)
	col.grow_horizontal = Control.GROW_DIRECTION_BOTH
	col.offset_left = -190
	col.offset_right = 190
	col.offset_top = 32
	col.add_theme_constant_override("separation", 2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(col)
	wave_label = main._outlined(Label.new(), 16, Color(1, 0.85, 0.5))
	wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wave_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(wave_label)
	boss_box = VBoxContainer.new()
	boss_box.add_theme_constant_override("separation", 4)
	boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(boss_box)


func start_match() -> void:
	_announced = 0
	_heat = 0
	wave_label.visible = main.query.waves != null
	boss_box.visible = wave_label.visible
	for id in _bars:
		_bars[id].queue_free()
	_bars = {}


func family_name(wave: int) -> String:
	return main.presentation.family_name(main.query.waves.family_of(wave))


## "Horde" and "Weak, but so many", empty for a plain wave.
func _kind(wave: int) -> Dictionary:
	return _words()["kinds"].get(main.query.waves.kind_of(wave), {})


## The family, and what kind of wave it is if not a plain one.
func wave_name(wave: int) -> String:
	var kind: String = _kind(wave).get("name", "")
	return family_name(wave) if kind == "" else "%s (%s)" % [family_name(wave), kind]


func refresh_hud(tick: int) -> void:
	if not main.state.has("waves"):
		return
	var rules: RefCounted = main.query.waves
	var w: Dictionary = main.state["waves"]
	var number := int(w["number"])
	var total := int(w["total"])
	var left: int = rules.waiting(main.net.catalog, w)
	var giants: Array = []
	for u in main.state["units"]:
		if int(u["team"]) == rules.ATTACKERS:
			left += 1
			if u.has("giant"):
				giants.append(u)
	var parts: Array = []
	if number > 0:
		parts.append(Words.t("Wave %d%s", [number, Words.t(" of %d", total) if total > 0 else ""]))
		if left > 0:
			parts.append(Words.t("%d left", left))
	if int(w["next_tick"]) >= 0 and tick >= main.query.warmup_end():
		var secs := ceili(maxf(int(w["next_tick"]) - tick, 0.0) / main.net.catalog.tps)
		parts.append(Words.t("%s%s in %d:%02d", [Words.t("Next, with a boss: ") if rules.has_boss(number + 1) else Words.t("Next: "), wave_name(number + 1), secs / 60, secs % 60]))
	wave_label.text = "   ".join(parts)
	_show_bosses(giants)
	if number > _announced:
		if _announced > 0 or number == 1:   # not again when somebody rejoins
			_announce(number)
		_announced = number


func _show_bosses(giants: Array) -> void:
	var here := {}
	for u in giants:
		var id := int(u["id"])
		here[id] = true
		if not _bars.has(id):
			_bars[id] = main._make_bar(Color("c8402f"), 20)
			_bars[id].mouse_filter = Control.MOUSE_FILTER_IGNORE
			boss_box.add_child(_bars[id])
		main._set_bar(_bars[id], float(u["hp"]) / maxf(float(u["max_hp"]), 1.0), "%s  %d%%" % [main.presentation.giant_name(u["unit"]), ceili(100.0 * int(u["hp"]) / int(u["max_hp"]))])
	for id in _bars.keys():
		if not here.has(id):
			_bars[id].queue_free()
			_bars.erase(id)


## A new wave, in the countdown's place.
func _announce(wave: int) -> void:
	var rules: RefCounted = main.query.waves
	var bosses: Array = rules.bosses(main.net.catalog, wave)
	main.countdown_num.text = Words.t("BOSS WAVE!") if not bosses.is_empty() else Words.t("WAVE %d", wave)
	main.countdown_title.text = "%s: %s" % [family_name(wave), Words.t(" and ").join(bosses.map(func(id): return main.presentation.giant_name(id)))] if not bosses.is_empty() else wave_name(wave)
	if _kind(wave).has("blurb"):
		main.countdown_title.text += "\n" + str(_kind(wave)["blurb"])
	if int(main.state["waves"]["heat"]) > _heat:
		main.countdown_title.text += "\n" + Words.t("Your army is full, so this wave is bigger")
	_heat = int(main.state["waves"]["heat"])
	if rules.is_last(wave):
		main.countdown_title.text = Words.t("The last wave!  ") + main.countdown_title.text
	main.flash_countdown(ANNOUNCE_S if not bosses.is_empty() else ANNOUNCE_S * 0.6)


# --- result ------------------------------------------------------------------------

## Title and words of the statistics page, and whether it is good news.
func result(r: Dictionary) -> Dictionary:
	var beat := int(r.get("waves", 0))
	var total := int(main.state["waves"]["total"])
	var beaten := Words.t("1 wave") if beat == 1 else Words.t("%d waves", beat)
	if r.get("reason") == "waves":
		return {"title": Words.t("Victory!"), "won": true, "sub": Words.t("You beat all %d waves.", total)}
	var how := Words.t("You gave up") if r.get("reason") == "surrender" else Words.t("Your Masterpiece fell")
	return {"title": Words.t("Defeat") if total > 0 else beaten + "!", "won": total == 0 and beat > 0,
		"sub": Words.t("%s in wave %d. You beat %s.", [how, maxi(int(main.state["waves"]["number"]), 1), beaten])}
