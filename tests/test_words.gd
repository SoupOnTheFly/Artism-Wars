extends "res://tests/test_base.gd"

const Words := preload("res://src/text/words.gd")
const WordList := preload("res://src/text/word_list.gd")
const Presentation := preload("res://src/ui/presentation.gd")
const TitleScreen := preload("res://src/ui/title_screen.gd")
const UserSettings := preload("res://src/ui/user_settings.gd")

static var _texts: Array = []


func _all() -> Array:
	if _texts.is_empty():
		_texts = WordList.collect()
	return _texts


func _others() -> Array:
	return Words.LANGUAGES.keys().filter(func(c): return c != "en")


func test_every_language_has_every_text() -> void:
	ok(_all().size() > 2000, "the list finds the game's texts")
	for code in _others():
		var have := Words.read(code)
		var missing := _all().filter(func(t): return str(have.get(t, "")).strip_edges() == "")
		ok(missing.is_empty(), "%s lacks %d texts, such as %s (see tools/words.gd)" % [code, missing.size(), str(missing.slice(0, 3))])


## A translation takes the same values, or the game would stop at the first
## one that doesn't.
func test_translations_take_the_same_values() -> void:
	for code in _others():
		var have := Words.read(code)
		for text in _all():
			var out := str(have.get(text, text))
			ok(WordList.slots(text) == WordList.slots(out), "%s: other values in \"%s\"" % [code, out])
			if not WordList.slots(text).is_empty():
				var args: Array = WordList.slots(text).map(func(s): return 7 if s != "s" else "x")
				ok(not Words.fill(out, args).contains("$"), "%s: \"%s\" fills in" % [code, out])
			ok(out.contains("\n") == text.contains("\n") or text.length() > 40, "%s: line breaks of \"%s\"" % [code, out])


## Every letter of every language is in the font it brings or the engine's.
func test_fonts_have_the_letters() -> void:
	for code in Words.LANGUAGES:
		var fonts: Array = [ThemeDB.get_default_theme().default_font if ThemeDB.fallback_font == null else ThemeDB.fallback_font]
		var path: String = Words.LANGUAGES[code]["font"]
		if path != "":
			ok(ResourceLoader.exists(path), "%s has its font" % code)
			fonts.push_front(load(path))
		var missing := {}
		var have := Words.read(code)
		have["its own name"] = Words.LANGUAGES[code]["name"]
		for text in have:
			for c in str(have[text]):
				# Signs of the English text, such as arrows, come from the system.
				var known: bool = str(text).contains(c) and c.unicode_at(0) > 0x2000
				if c.unicode_at(0) >= 32 and not known and not fonts.any(func(f): return f.has_char(c.unicode_at(0))):
					missing[c] = true
		ok(missing.is_empty(), "%s: no letters for %s (see tools/lang_fonts.py)" % [code, "".join(missing.keys())])


func test_the_computers_language_is_found() -> void:
	eq(Words.best_for("de_AT"), "de", "language found")
	eq(Words.best_for("pt_BR"), "pt_BR", "language found")
	eq(Words.best_for("pt_PT"), "pt_BR", "language found")
	eq(Words.best_for("zh_CN"), "zh_CN", "language found")
	eq(Words.best_for("ja_JP"), "ja", "language found")
	eq(Words.best_for("sv_SE"), "en", "a language the game lacks starts in English")


func test_values_may_change_places() -> void:
	eq(Words.fill("%2$s has %1$d%%", [5, "Ann"]), "Ann has 5%", "values in place")
	eq(Words.fill("%s has %d", ["Ann", 5]), "Ann has 5", "values in place")


func test_texts_from_other_players() -> void:
	Words.use("de")
	eq(Words.unpack(Words.pack("%s left the lobby.", ["Ann %s"])), Words.t("%s left the lobby.", "Ann %s"), "as expected")
	eq(Words.unpack("%s left the lobby."), Words.t("%s left the lobby.", ""), "a missing value stays empty")
	eq(Words.unpack("no such text %d %"), "no such text %d %", "as expected")
	Words.use("nonsense")
	eq(Words.language, "en", "as expected")


## Only what people read is translated, never an id, a file or a color.
func test_the_catalog_keeps_its_ids() -> void:
	var plain := Presentation.load_default()
	Words.use("de")
	var german := Presentation.load_default()
	Words.use("en")
	ok(german.team_name(0) != plain.team_name(0), "names are translated")
	eq(german.data.keys(), plain.data.keys(), "as expected")
	var changed: Array = []
	_compare(plain.data, german.data, changed)
	for text in changed:
		ok(_all().has(text), "\"%s\" is a text of the list" % text)


func _compare(a, b, changed: Array) -> void:
	if a is Dictionary:
		ok(a.keys() == b.keys(), "same keys")
		for k in a:
			_compare(a[k], b[k], changed)
	elif a is Array:
		for i in a.size():
			_compare(a[i], b[i], changed)
	elif a is String and a != b and not str(a).contains(" - "):
		changed.append(Presentation.plain_name(a))


func test_the_choice_is_kept() -> void:
	var tmp := "user://test_language.cfg"
	UserSettings.path = tmp
	UserSettings.load_saved()
	UserSettings.put("language/code", "ko")
	UserSettings.load_saved()
	eq(UserSettings.language(), "ko", "as expected")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
	UserSettings.load_saved()
	UserSettings.path = ""
