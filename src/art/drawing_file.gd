## A drawing as a PNG file (Mike, Dec 23): any program shows the picture,
## and a private "arTW" chunk holds what a picture cannot, as JSON: the name,
## the id and the whole drawing with its parts and moves (drawing.gd
## to_bytes). Programs that edit the picture drop the chunk.
##
## Files come from anywhere, so nothing in them is trusted: the drawing is
## read from the chunk by Drawing.from_bytes, and sizes are checked before
## anything is unpacked.
extends RefCounted

const Drawing := preload("res://src/art/drawing.gd")

const SIGNATURE: Array[int] = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]
## Lower and upper case mean: optional, private, and "drop me when you
## change the picture".
const CHUNK := "arTW"
## Signature and IHDR, the chunk that must come first.
const HEAD := 33
const MAX_FILE := 16 * 1024 * 1024
const MAX_CHUNK := 1024 * 1024
## Largest side of an ordinary picture that can be loaded.
const MAX_SIDE := 4096


## The file for a drawing; `info` is any JSON to keep with it.
static func encode(drawing: RefCounted, info: Dictionary) -> PackedByteArray:
	var d := info.duplicate()
	d["version"] = Drawing.VERSION
	d["name"] = drawing.name
	for key in ["projectile", "shot_id"]:
		d.erase(key)
	if drawing.flies:
		d["projectile"] = true
	if drawing.shot_id != "":
		d["shot_id"] = drawing.shot_id
	d["data"] = Marshalls.raw_to_base64(drawing.to_bytes())
	var body := CHUNK.to_ascii_buffer() + JSON.stringify(d).to_utf8_buffer()
	var png: PackedByteArray = drawing.art.save_png_to_buffer()
	return png.slice(0, HEAD) + _be(body.size() - 4) + body + _be(_crc(body)) + png.slice(HEAD)


## What `encode` put beside the picture, "data" included; {} for any other file.
static func info_of(file: PackedByteArray) -> Dictionary:
	if not _is_png(file):
		return {}
	var at := SIGNATURE.size()
	while at + 12 <= file.size():
		var size := _u32(file, at)
		if at + 12 + size > file.size():
			break
		if file.slice(at + 4, at + 8).get_string_from_ascii() == CHUNK:
			return {} if size > MAX_CHUNK else parse(file.slice(at + 8, at + 8 + size).get_string_from_utf8())
		at += 12 + size
	return {}


static func parse(text: String) -> Dictionary:
	var json := JSON.new()   # parse_string would log an error
	return json.data if json.parse(text) == OK and json.data is Dictionary else {}


## The drawing described by `info`, or null.
static func drawing_of(info: Dictionary) -> RefCounted:
	var text := str(info.get("data", ""))
	if text == "" or text.length() > MAX_CHUNK:
		return null
	var d := Drawing.from_bytes(Marshalls.base64_to_raw(text))
	if d != null:
		d.name = str(info.get("name", "")).substr(0, Drawing.NAME_MAX)
		d.flies = info.get("projectile") is bool and info["projectile"]
		d.shot_id = str(info.get("shot_id", "")).substr(0, 64)
	return d


## An ordinary PNG as a new drawing, all body: shrunk to fit the paper,
## half-clear pixels made solid or empty. Null when it is no picture.
static func picture(file: PackedByteArray) -> RefCounted:
	if not _is_png(file):
		return null
	var w := _u32(file, 16)
	var h := _u32(file, 20)
	if w < 1 or h < 1 or w > MAX_SIDE or h > MAX_SIDE:
		return null
	var pic := Image.new()
	if pic.load_png_from_buffer(file) != OK:
		return null
	pic.convert(Image.FORMAT_RGBA8)
	var most := maxi(w, h)
	if most > Drawing.SIZE:
		pic.resize(maxi(1, w * Drawing.SIZE / most), maxi(1, h * Drawing.SIZE / most), Image.INTERPOLATE_LANCZOS)
	var d := Drawing.new()
	d.art.blit_rect(pic, Rect2i(Vector2i.ZERO, pic.get_size()), (d.art.get_size() - pic.get_size()) / 2)
	var px: PackedByteArray = d.art.get_data()
	for i in range(0, px.size(), 4):
		if px[i + 3] >= 128:
			px[i + 3] = 255
		else:
			px.encode_u32(i, 0)
	d.art.set_data(Drawing.SIZE, Drawing.SIZE, false, Image.FORMAT_RGBA8, px)
	return null if d.is_empty() else d


## The bytes of a file; empty when it is missing or too big to be a drawing.
static func read(path: String) -> PackedByteArray:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() > MAX_FILE:
		return PackedByteArray()
	return f.get_buffer(f.get_length())


static func _is_png(file: PackedByteArray) -> bool:
	return file.size() > HEAD and Array(file.slice(0, 8)) == SIGNATURE


static func _u32(b: PackedByteArray, at: int) -> int:
	return b[at] << 24 | b[at + 1] << 16 | b[at + 2] << 8 | b[at + 3]


static func _be(n: int) -> PackedByteArray:
	return PackedByteArray([n >> 24 & 255, n >> 16 & 255, n >> 8 & 255, n & 255])


## PNG and gzip use the same checksum, and gzip ends with it: far faster
## than counting it in a script.
static func _crc(b: PackedByteArray) -> int:
	var gz := b.compress(FileAccess.COMPRESSION_GZIP)
	return gz.decode_u32(gz.size() - 8)
