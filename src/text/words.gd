## The game's texts in the player's language. The English text is the key:
## data/lang/<code>.json holds "English": "translated" and nothing else, and a
## text without a translation stays English. Everything the player reads goes
## through `t`; names in data/presentation go through it when the catalog
## loads (presentation.gd). `src/text/word_list.gd` finds every text.
## The rules and the network never see a translated text.
extends RefCounted

const WordFilter := preload("res://src/net/word_filter.gd")

const DIR := "res://data/lang"
## Every language in menu order: its own name, so that whoever speaks it
## finds it, and the font that has its letters ("" for the engine's own).
const LANGUAGES := {
	"en": {"name": "English", "font": ""},
	"de": {"name": "Deutsch", "font": ""},
	"es": {"name": "Español", "font": ""},
	"fr": {"name": "Français", "font": ""},
	"pl": {"name": "Polski", "font": ""},
	"pt_BR": {"name": "Português (Brasil)", "font": ""},
	"ru": {"name": "Русский", "font": ""},
	"ja": {"name": "日本語", "font": "res://art/fonts/ja.ttf"},
	"ko": {"name": "한국어", "font": "res://art/fonts/ko.ttf"},
	"zh_CN": {"name": "简体中文", "font": "res://art/fonts/zh_CN.ttf"},
}
const _BETWEEN := "\u001f"

static var language := "en"
static var _table: Dictionary = {}
static var _order: RegEx
static var _plain: Font


## Switch to a language; screens built before keep their old texts.
static func use(code: String) -> void:
	language = code if LANGUAGES.has(code) else "en"
	_table = read(language)
	TranslationServer.set_locale(language)


## English -> translated of a language, {} for English.
static func read(code: String) -> Dictionary:
	var path := "%s/%s.json" % [DIR, code]
	if code == "en" or not FileAccess.file_exists(path):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(d) != TYPE_DICTIONARY:
		push_error("Language file is not a JSON object: %s" % path)
		return {}
	return d


## The language to start in when the player never picked one: the computer's,
## if the game speaks it. `locale` looks like "pt_BR" or "ja_JP".
static func best_for(locale: String) -> String:
	if LANGUAGES.has(locale):
		return locale
	for code in LANGUAGES:
		if code.get_slice("_", 0) == locale.get_slice("_", 0):
			return code
	return "en"


## A text in the player's language, with `args` filled in as with the %
## operator.
static func t(text: String, args = null) -> String:
	var out := str(_table.get(text, text))
	return out if args == null else fill(out, args)


## The % operator, except that a translation may take the values in another
## order: "%2$s" is the second one.
static func fill(text: String, args) -> String:
	if not text.contains("$"):
		return text % args
	if _order == null:
		_order = RegEx.create_from_string("%(\\d)\\$")
	var picked: Array = []
	for m in _order.search_all(text):
		picked.append(args[int(m.get_string(1)) - 1])
	return _order.sub(text, "%", true) % picked


## Lower case inside an English sentence; other languages have rules of their
## own (German nouns), so their translations are written to fit as they are.
static func lower(text: String) -> String:
	return text.to_lower() if language == "en" else text


## Whether words stand together without spaces between them.
static func no_spaces() -> bool:
	return language in ["ja", "zh_CN", "ko"]


# --- texts for other players --------------------------------------------------

## A text for another player's screen, sent in English with its values (only
## %s) beside it, so that everyone reads it in their own language.
static func pack(text: String, args: Array = []) -> String:
	return _BETWEEN.join([text] + args.map(func(a): return str(a).replace(_BETWEEN, "")))


## What `pack` made, in this player's language. It comes from another
## computer, so nothing about it is taken for granted.
static func unpack(packed: String) -> String:
	var parts := packed.split(_BETWEEN)
	var pieces := t(parts[0]).split("%s")
	var out := pieces[0]
	for i in range(1, pieces.size()):
		out += (parts[i] if i < parts.size() else "") + pieces[i]
	return out


# --- letters ------------------------------------------------------------------

## The engine's font with the letters of every language behind it, the
## player's own first: Chinese and Japanese draw some signs differently.
static func _font() -> Font:
	if _plain == null:
		_plain = ThemeDB.fallback_font
	var f := FontVariation.new()
	f.base_font = _plain
	var more: Array[Font] = []
	for code in [language] + LANGUAGES.keys():
		var path: String = LANGUAGES[code]["font"]
		if path != "" and ResourceLoader.exists(path) and not more.has(load(path)):
			more.append(load(path))
	f.fallbacks = more
	return f


## A seat's name on this player's screen. Bots are named by the host in
## English and read in the player's language; people's names stay as typed.
static func seat_name(seat: Dictionary) -> String:
	var name := str(seat.get("name", ""))
	return t(name) if str(seat.get("kind", "")) == "bot" else WordFilter.clean_name(name)


## Every control and drawing without a font of its own uses this one.
static func use_font() -> void:
	ThemeDB.fallback_font = _font()
	ThemeDB.get_default_theme().default_font = ThemeDB.fallback_font
