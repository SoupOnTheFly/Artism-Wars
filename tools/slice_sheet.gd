## Cleans a hand-made animation sheet into the grid the game animates.
##
##   godot --headless --path . -s tools/slice_sheet.gd -- IN.png OUT.png [--cols=3] [--rows=2] [--height=256] [--flip] [--body|--fly] [--split] [--least=60]
##
## IN is the sheet as it came out of the image tool (flat or transparent
## background, drawings roughly in rows and columns). OUT is written as a
## transparent PNG of cols x rows equal cells. --flip mirrors drawings that
## face left. --body is for animals that lunge on four legs, --fly for
## creatures that hover. --split is for the stages of a tower: every drawing
## becomes a file of its own, OUT_1.png, OUT_2.png and so on, all at the same
## scale. --least=60 then draws a stage lower than 60 percent of the tallest
## that much bigger, or a young tower would be tiny. See art/README.md for the layout the game expects.
extends SceneTree

const Slicer := preload("res://src/ui/sheet_slicer.gd")


func _initialize() -> void:
	var files: Array = []
	var cols := 3
	var rows := 2
	var height := 256
	var flip := false
	var line_up := "feet"
	var split := false
	var least := 0
	for a in OS.get_cmdline_user_args():
		var s := str(a)
		if s.begins_with("--cols="):
			cols = int(s.trim_prefix("--cols="))
		elif s.begins_with("--rows="):
			rows = int(s.trim_prefix("--rows="))
		elif s.begins_with("--height="):
			height = int(s.trim_prefix("--height="))
		elif s == "--flip":
			flip = true
		elif s == "--split":
			split = true
		elif s.begins_with("--least="):
			least = int(s.trim_prefix("--least="))
		elif s == "--body" or s == "--fly":
			line_up = s.trim_prefix("--")
		else:
			files.append(s)
	if files.size() != 2:
		printerr("usage: -s tools/slice_sheet.gd -- IN.png OUT.png [--cols=3] [--rows=2] [--height=256] [--flip] [--body|--fly] [--split] [--least=60]")
		quit(2)
		return
	var img := Image.load_from_file(_abs(files[0]))
	var res := Slicer.slice(img, cols, rows, height, flip, line_up)
	if res.has("error"):
		printerr("%s: %s" % [files[0], res["error"]])
		quit(1)
		return
	var out: Image = res["image"]
	if split:
		var stages := Slicer.stages(out, res["cell"], least)
		for i in stages.size():
			var path := "%s_%d.png" % [_abs(files[1]).trim_suffix(".png"), i + 1]
			if stages[i].save_png(path) != OK:
				printerr("could not write " + path)
				quit(1)
				return
			print("%s -> %s: %s" % [files[0], path, stages[i].get_size()])
		quit(0)
		return
	var err := out.save_png(_abs(files[1]))
	if err != OK:
		printerr("could not write %s (%s)" % [files[1], error_string(err)])
		quit(1)
		return
	print("%s -> %s: %d x %d frames of %d x %d" % [files[0], files[1], cols, rows, res["cell"].x, res["cell"].y])
	quit(0)


## Paths on the command line are relative to where the command was run.
func _abs(p: String) -> String:
	if p.begins_with("res://") or p.is_absolute_path():
		return p
	return OS.get_environment("PWD").path_join(p) if OS.get_environment("PWD") != "" else p
