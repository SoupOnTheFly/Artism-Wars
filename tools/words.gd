## The translators' list.
##   godot --headless --path . -s tools/words.gd                what each language lacks
##   ... -s tools/words.gd -- --list=FILE [--missing=de]        write the texts, one JSON string a line
##   ... -s tools/words.gd -- --apply=FILE --to=de              add translations, a JSON object
## Files are data/lang/<code>.json. --apply also drops texts the game no longer has.
extends SceneTree

const Words := preload("res://src/text/words.gd")
const WordList := preload("res://src/text/word_list.gd")


func _initialize() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		args[a.trim_prefix("--").get_slice("=", 0)] = a.substr(a.find("=") + 1)
	var texts := WordList.collect()
	if args.has("list"):
		var have: Dictionary = Words.read(str(args.get("missing", "en")))
		var out := FileAccess.open(args["list"], FileAccess.WRITE)
		for t in texts:
			if not have.has(t):
				out.store_line(JSON.stringify(t))
	if args.has("apply"):
		var code: String = args["to"]
		var all: Dictionary = Words.read(code)
		all.merge(JSON.parse_string(FileAccess.get_file_as_string(args["apply"])), true)
		var kept := {}
		for t in texts:
			if all.has(t):
				kept[t] = all[t]
		FileAccess.open("%s/%s.json" % [Words.DIR, code], FileAccess.WRITE).store_string(JSON.stringify(kept, "\t", false) + "\n")
	for code in Words.LANGUAGES:
		if code != "en":
			var have := Words.read(code)
			print("%s: %d of %d texts" % [code, texts.filter(func(t): return have.has(t)).size(), texts.size()])
	quit()
