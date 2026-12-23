## Hides slurs in what players write (Mike, Dec 23: only slurs, everything
## else is allowed). The words are in data/moderation/slurs.json. The host
## filters what it passes on and every player's game filters again, so a
## changed host cannot send them either.
extends RefCounted

const FILE := "res://data/moderation/slurs.json"
const LOOKALIKES := {"0": "o", "1": "i", "3": "e", "4": "a", "5": "s", "7": "t", "@": "a", "$": "s", "!": "i", "|": "i",
	"á": "a", "à": "a", "ä": "a", "â": "a", "é": "e", "è": "e", "ë": "e", "ê": "e", "í": "i", "ì": "i", "ï": "i", "î": "i", "ó": "o", "ò": "o", "ö": "o", "ô": "o"}

static var _whole: RegEx
static var _inside: RegEx
const NAME_MAX := 24

static var _not_letters := RegEx.create_from_string("[^a-z]")
static var _stacked_marks := RegEx.create_from_string("(\\p{M}{2})\\p{M}+")


static func _load() -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	if typeof(d) != TYPE_DICTIONARY:
		push_error("The slur list could not be read.")
		d = {"words": ["(?!)"], "inside": ["(?!)"]}
	_whole = RegEx.create_from_string("^(%s)[sz]*$" % "|".join(d["words"]))
	_inside = RegEx.create_from_string("|".join(d["inside"]))


static func is_slur(word: String) -> bool:
	if _whole == null:
		_load()
	# "word!" ends in punctuation, "w!rd" hides a letter: try both readings.
	for w in [word, word.rstrip("!|.,?")]:
		var plain := ""
		for ch in w.to_lower():
			plain += str(LOOKALIKES.get(ch, ch))
		plain = _not_letters.sub(plain, "", true)
		if plain != "" and (_whole.search(plain) != null or _inside.search(plain) != null):
			return true
	return false


## The text on one line with every slur starred out, also one spelled with
## spaces between its letters.
static func clean(text: String, max_length: int) -> String:
	var line := ""
	for ch in text.left(max_length * 4):
		var code := ch.unicode_at(0)
		# Control characters, invisible ones and those that flip the line.
		if code < 32 or (code >= 127 and code < 160) or code == 0xAD or (code >= 0x200B and code <= 0x200F) \
				or (code >= 0x2028 and code <= 0x202E) or (code >= 0x2060 and code <= 0x206F) or code == 0xFEFF:
			line += " " if code == 9 or code == 10 else ""
		else:
			line += ch
	var words := Array(line.strip_edges().left(max_length).split(" ", false))
	var i := 0
	while i < words.size():
		var end := i
		while end < words.size() and str(words[end]).length() == 1:
			end += 1
		if end - i >= 3 and is_slur("".join(words.slice(i, end))):
			words = words.slice(0, i) + ["***"] + words.slice(end)
		elif is_slur(words[i]):
			words[i] = "***"
		i += 1
	return " ".join(words)


## A player's name as others see it: one short line without slurs or towers
## of stacked accents, never empty.
static func clean_name(text: String) -> String:
	var name := clean(_stacked_marks.sub(text.left(NAME_MAX * 8), "$1", true), NAME_MAX)
	return name if name != "" else "Player"
