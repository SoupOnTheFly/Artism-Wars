## Finds every text a player can read, for the translators' tool
## (tools/words.gd) and the test that no language misses one. It reads the
## source files, so it works in the project folder only, not in an export.
extends RefCounted

const Words := preload("res://src/text/words.gd")
const Presentation := preload("res://src/ui/presentation.gd")

const SOURCES := ["res://src/ui", "res://src/net", "res://src/art", "res://src/platform"]
## Tables of texts that are translated where they are shown: file -> constants.
const TABLES := {
	"res://src/ui/main.gd": ["REASONS", "STAT_COLORS", "STAT_CELLS"],
	"res://src/ui/art_studio.gd": ["TOOLS", "WALK_NAMES", "ATTACK_NAMES", "HINT", "SHOT_HINT"],
	"res://src/ui/keybinds.gd": ["GROUPS"],
	"res://src/ui/match_report.gd": ["COLUMNS"],
	"res://src/ui/options_menu.gd": ["PAGES"],
	"res://src/ui/party_ui.gd": ["STATUS_TEXT"],
	"res://src/ui/shame_gallery.gd": ["WORDS"],
	"res://src/ui/title_screen.gd": ["SKIN_PAGES", "TROPHY_PAGES"],
	"res://src/ui/tutorial_guide.gd": ["TITLES"],
	"res://src/art/drawing.gd": ["PART_NAMES"],
	"res://src/art/shapes.gd": ["LIST"],
}
## Words the rules use as ids, shown as they are or with a capital.
const TERMS := ["piercing", "slashing", "blunt", "heroic", "siege", "light", "medium", "heavy", "melee", "ranged",
	"Piercing", "Slashing", "Blunt", "Heroic", "Siege", "Light", "Medium", "Heavy", "Melee", "Ranged",
	"Easy", "Moderate", "High", "Insane", "Open", "Closed",
	"Easy bot", "Moderate bot", "High bot", "Insane bot", "Practice bot", "Left", "Right",
	"Health", "Damage", "Attack speed", "Armor", "Spell power"]


## Every text, in English, in the order of the files.
static func collect() -> Array:
	var found := {}
	for dir in SOURCES:
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".gd"):
				for text in in_code(FileAccess.get_file_as_string("%s/%s" % [dir, f])):
					found[text] = true
	for path in TABLES:
		var consts: Dictionary = load(path).get_script_constant_map()
		for name in TABLES[path]:
			_walk(consts[name], found)
	for text in TERMS:
		found[text] = true
	var was := Words.language
	Words.use("en")
	var looks := Presentation.load_default()
	Words.use(was)
	var note := func(text: String) -> String:
		found[Presentation.plain_name(text)] = true
		return text
	Presentation.each_text(looks.data, note)
	Presentation.each_text(looks.skins, note)
	found.erase(looks.title())
	return found.keys()


## The texts given to Words.t and Words.pack: every string in the first
## argument itself, so both of `"a" if x else "b"`.
static func in_code(source: String) -> Array:
	var out: Array = []
	var call := RegEx.create_from_string("Words\\.(t|pack)\\(")
	var string := RegEx.create_from_string("\"((?:[^\"\\\\]|\\\\.)*)\"")
	for m in call.search_all(source):
		var at := m.get_end()
		var depth := 1
		while depth > 0 and at < source.length():
			var c := source[at]
			if c == "\"":
				var s := string.search(source, at)
				if depth == 1 and not source.substr(0, at).right(4).ends_with("== "):
					out.append(s.get_string(1).c_unescape())
				at = s.get_end()
				continue
			if c == "," and depth == 1:
				break
			depth += int(c in "([{") - int(c in ")]}")
			at += 1
	return out


## The readable strings of a constant: ids are lower case without spaces, and
## single letters are keys.
static func _walk(node, found: Dictionary) -> void:
	if node is Dictionary:
		for k in node:
			_walk(k, found)
			_walk(node[k], found)
	elif node is Array:
		for x in node:
			_walk(x, found)
	elif node is String and node.length() > 1 and (node != node.to_lower() or node.contains(" ") or node == "coins"):
		found[node] = true


## The values a text takes, in the order it takes them: ["d", "s"].
static func slots(text: String) -> Array:
	var re := RegEx.create_from_string("%(?:(\\d)\\$)?[-+0-9.]*([sdf%])")
	var out: Array = []
	var moved := {}
	for m in re.search_all(text):
		if m.get_string(2) == "%":
			continue
		if m.get_string(1) != "":
			moved[int(m.get_string(1))] = m.get_string(2)
		else:
			out.append(m.get_string(2))
	if moved.is_empty():
		return out
	for i in range(1, moved.size() + 1):
		out.append(moved.get(i, "?"))
	return out
