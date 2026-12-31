## Billboard art for the 2.5D view.
##
## Every unit, painting, worker and structure can name a PNG in the
## presentation catalog (`"sprite": "res://art/units/scout.png"`). When a
## sprite is missing, a placeholder is drawn here from the catalog's shape
## and colors, so new art drops in by adding a file and one JSON line.
## Art is drawn facing right and standing on the bottom edge of the image.
extends RefCounted

const Puppet := preload("res://src/art/puppet.gd")
const Projectiles := preload("res://src/art/projectiles.gd")

## The Artist among the workers and the drawings, and the skin that is the
## player's own drawing.
const ARTIST := "lead"
const OWN_SKIN := "mine"

var presentation: RefCounted
var _cache: Dictionary = {}
var _tower_shares := {}   # look id -> tower_share
## Player drawings standing in for a troop's art: "seat:unit" ->
## {tex, icon, scale, shot}. Menus use seat -1, my own drawings.
var _skins: Dictionary = {}
## Unit id -> what shot() found for it in the catalog.
var _unit_shots: Dictionary = {}
## Artist skin each seat wears: seat -> id in the presentation catalog's
## "artist_skins". Seat -1 is mine, for menus.
var _artists: Dictionary = {}
## Seat -> painting -> reward id of the frame its mastery earned.
var _frames: Dictionary = {}


func _init(p_presentation: RefCounted) -> void:
	presentation = p_presentation


## Loads `path` if it exists, otherwise returns null.
func _art(path: String) -> Texture2D:
	if path == "" or not ResourceLoader.exists(path):
		if path != "" and FileAccess.file_exists(path):
			var img := Image.load_from_file(path)
			if img != null:
				return ImageTexture.create_from_image(img)
		return null
	return _cached("art:" + path, func(): return _smooth(load(path) as Texture2D))


## The same picture with smaller versions of itself (mipmaps). Sheets are
## several times larger than a troop on the screen; without them the game
## skips pixels and detailed art looks gritty.
static func _smooth(tex: Texture2D) -> Texture2D:
	var img := tex.get_image() if tex != null else null
	if img == null or img.has_mipmaps():
		return tex
	if img.is_compressed():
		img.decompress()
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _cached(key: String, make: Callable) -> Texture2D:
	if not _cache.has(key):
		_cache[key] = make.call()
	return _cache[key]


## Show a drawing (baked by art/puppet.gd) as these troops of one seat.
func set_skin(seat: int, unit_ids: Array, baked: Dictionary) -> void:
	if baked.is_empty():
		return
	var tex := _tex(baked["sheet"])
	var icon := AtlasTexture.new()
	icon.atlas = tex
	icon.region = Rect2(baked["icon"])
	var shot := shot_look(baked["shot"])
	for id in unit_ids:
		_skins["%d:%s" % [seat, id]] = {"tex": tex, "icon": icon, "rows": int(baked["rows"]), "scale": float(baked["scale"]), "shot": shot}


## Forget one seat's drawings except on these troops, which keep the old
## picture until the new one is baked (no flash of placeholder art).
func keep_skins(seat: int, unit_ids: Array) -> void:
	for key in _skins.keys():
		if key.begins_with("%d:" % seat) and not unit_ids.has(key.get_slice(":", 1)):
			_skins.erase(key)


func _skin(unit_id: String, seat: int) -> Dictionary:
	return _skins.get("%d:%s" % [seat, unit_id], {})


## What a troop shoots, or {} for the plain bolt: {"tex", "size", "arc", "spin"}.
## Drawings bring their own; the others name one as "shot" in the catalog,
## and those also have "grows" (bigger with the creature's tier).
func shot(unit_id: String, seat: int) -> Dictionary:
	var skin := _skin(unit_id, seat)
	if not skin.is_empty():
		return skin["shot"]
	if not _unit_shots.has(unit_id):
		var look := shot_look({"id": str(presentation.unit(unit_id).get("shot", "bolt"))})
		if not look.is_empty():
			look["grows"] = true
		_unit_shots[unit_id] = look
	return _unit_shots[unit_id]


## The same for a projectile from puppet.shot_of().
func shot_look(s: Dictionary) -> Dictionary:
	var look: Dictionary = presentation.projectile(s["id"]) if presentation != null else {}
	if s.has("img"):
		return {"tex": ImageTexture.create_from_image(s["img"]), "size": float(s["size"]), "spin": bool(s["spin"]), "arc": float(look.get("arc", 0.0))}
	if not look.has("layers"):
		return {}
	return {"tex": projectile_texture(s["id"]), "size": float(look["size"]), "spin": bool(look.get("spin", false)), "arc": float(look["arc"])}


## Picture of a ready-made projectile, or null when it has none.
func projectile_texture(id: String) -> Texture2D:
	var layers: Array = presentation.projectile(id).get("layers", [])
	if layers.is_empty():
		return null
	return _cached("projectile:" + id, func(): return ImageTexture.create_from_image(Projectiles.paint(layers)))


## How much taller than the creature its picture is: drawings keep room for
## raised hands, and that room must not make the creature smaller. Sheets in
## the catalog that rear up high to attack say it themselves ("scale").
func unit_scale(unit_id: String, seat: int) -> float:
	var skin := _skin(unit_id, seat)
	var look: Dictionary = presentation.unit(unit_id) if skin.is_empty() else skin
	return float(look.get("scale", 1.0))


func unit_texture(unit_id: String, family_color: Color, seat: int = -1) -> Texture2D:
	var skin := _skin(unit_id, seat)
	if not skin.is_empty():
		return skin["tex"]
	var look: Dictionary = presentation.unit(unit_id)
	return _cached("unit:" + unit_id, func():
		var art := _art(str(look.get("sprite", "")))
		return art if art != null else _placeholder_unit(str(look.get("shape", "circle")), family_color))


## Columns and rows of a unit's art: an animation sheet (`"sheet": [3, 2]`,
## row 0 walking, row 1 attacking) or 1 x 1 for a still image or placeholder.
func unit_sheet(unit_id: String, seat: int = -1) -> Vector2i:
	if not _skin(unit_id, seat).is_empty():
		return Vector2i(Puppet.COLS, _skin(unit_id, seat)["rows"])
	return _grid(presentation.unit(unit_id))


## One still frame of a unit (the standing frame) for portraits and buttons.
func unit_icon(unit_id: String, family_color: Color, seat: int = -1) -> Texture2D:
	var skin := _skin(unit_id, seat)
	if not skin.is_empty():
		return skin["icon"]
	return _still("icon:" + unit_id, unit_texture(unit_id, family_color), unit_sheet(unit_id))


## Columns and rows of a worker's art: `"sheet": [3, 3]` is walking,
## painting, and the flourish and bow (art/README.md).
func worker_sheet(builder_id: String, seat: int = -1) -> Vector2i:
	if not _artist_drawing(builder_id, seat).is_empty():
		return Vector2i(Puppet.COLS, Puppet.ARTIST_ROWS)
	return _grid(_worker_look(builder_id, seat))


func worker_icon(builder_id: String, body: Color, team_color: Color, seat: int = -1) -> Texture2D:
	var drawn := _artist_drawing(builder_id, seat)
	if not drawn.is_empty():
		return drawn["icon"]
	return _still("wicon:%s:%s:%s" % [builder_id, _artist_skin(builder_id, seat), team_color.to_html()],
		worker_texture(builder_id, body, team_color, seat), worker_sheet(builder_id, seat))


## Dress one seat's Artist. "mine" is the player's own drawing, which comes
## through set_skin as the unit "lead"; until it does, or when it can't be
## read, the plain Artist stands in.
func set_artist(seat: int, skin: String) -> void:
	_artists[seat] = skin


## A still of an Artist skin for menus; "mine" is my own drawing.
func artist_picture(skin: String) -> Texture2D:
	var before: String = _artists.get(-1, "")
	_artists[-1] = skin
	var tex := worker_icon(ARTIST, Color(0.95, 0.95, 0.95), Color.WHITE)
	_artists[-1] = before
	return tex


func _artist_skin(builder_id: String, seat: int) -> String:
	return str(_artists.get(seat, "")) if builder_id == ARTIST else ""


func _artist_drawing(builder_id: String, seat: int) -> Dictionary:
	return _skin(ARTIST, seat) if _artist_skin(builder_id, seat) == OWN_SKIN else {}


func _worker_look(builder_id: String, seat: int) -> Dictionary:
	var skin: Dictionary = presentation.artist_skin(_artist_skin(builder_id, seat))
	return skin if skin.has("sprite") else presentation.worker(builder_id)


## A drawn Artist's picture is taller than the Artist, like any drawing's.
func worker_scale(builder_id: String, seat: int) -> float:
	return float(_artist_drawing(builder_id, seat).get("scale", 1.0))


## The easel sheet shown while a painting is made, or null without art.
func easel_texture() -> Texture2D:
	return _cached("easel", func(): return _art(str(presentation.construction().get("sprite", ""))))


func easel_sheet() -> Vector2i:
	return _grid(presentation.construction())


## Grid of a look with `"sheet": [columns, rows]`; 1 x 1 when it has no
## sheet or its art is missing (placeholders are single pictures).
func _grid(look: Dictionary) -> Vector2i:
	var grid = look.get("sheet", null)
	if not (grid is Array) or grid.size() != 2 or _art(str(look.get("sprite", ""))) == null:
		return Vector2i.ONE
	return Vector2i(maxi(1, int(grid[0])), maxi(1, int(grid[1])))


## The standing frame (column 2 of the top row) of a sheet, or the whole
## picture when it is not a sheet.
func _still(key: String, full: Texture2D, grid: Vector2i) -> Texture2D:
	if grid == Vector2i.ONE:
		return full
	return _cached(key, func():
		var a := AtlasTexture.new()
		a.atlas = full
		var w := full.get_width() / grid.x
		a.region = Rect2(w * mini(1, grid.x - 1), 0, w, full.get_height() / grid.y)
		return a)


## Hang this seat's paintings in frames: painting -> reward id. Only frames
## that have a picture show.
func set_frames(seat: int, frames: Dictionary) -> void:
	_frames[seat] = frames


## A painting of a seat, in the frame it earned.
func painting_texture(building_id: String, unit_id: String, portal_colors: Array, seat: int = -1) -> Texture2D:
	var bare := _bare_painting(building_id, unit_id, portal_colors, seat)
	var id := str(_frames.get(seat, {}).get(building_id, ""))
	var frame: Texture2D = presentation.trophy_art(id) if id != "" else null
	if frame == null:
		return bare
	# Paintings the game draws itself have their canvas at _placeholder_painting's place.
	var own := not _skin(unit_id, seat).is_empty() or _art(str(presentation.building(building_id).get("sprite", ""))) == null
	var area: Array = [14, 11, 72, 66] if own else presentation.frame_area(building_id)
	return _cached("framed:%s:%d" % [id, bare.get_rid().get_id()], func(): return framed(bare, frame, area))


## The painting with the frame's picture stretched over its canvas: `area` is
## [left, top, width, height] in percent of the picture.
static func framed(painting: Texture2D, frame: Texture2D, area: Array) -> Texture2D:
	var img := painting.get_image().duplicate() as Image
	var over := frame.get_image().duplicate() as Image
	for i in [img, over]:
		if i.is_compressed():
			i.decompress()
		i.clear_mipmaps()
		i.convert(Image.FORMAT_RGBA8)
	over.resize(maxi(img.get_width() * int(area[2]) / 100, 1), maxi(img.get_height() * int(area[3]) / 100, 1), Image.INTERPOLATE_LANCZOS)
	img.blend_rect(over, Rect2i(Vector2i.ZERO, over.get_size()), Vector2i(img.get_width() * int(area[0]) / 100, img.get_height() * int(area[1]) / 100))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _bare_painting(building_id: String, unit_id: String, portal_colors: Array, seat: int) -> Texture2D:
	var look: Dictionary = presentation.building(building_id)
	var skin := _skin(unit_id, seat)
	if not skin.is_empty():
		# A player-made painting shows the drawing that walks out of it.
		if not skin.has("painting"):
			skin["painting"] = _drawn_painting(portal_colors, (skin["tex"] as Texture2D).get_image(), Rect2i((skin["icon"] as AtlasTexture).region))
		return skin["painting"]
	var shape := str(presentation.unit(unit_id).get("shape", "")) if unit_id != "" else ""
	return _cached("painting:%s:%s" % [building_id, unit_id], func():
		var art := _art(str(look.get("sprite", "")))
		return art if art != null else _placeholder_painting(portal_colors, shape))


func stronghold_texture(team_color: Color) -> Texture2D:
	var look: Dictionary = presentation.structure("stronghold")
	return _cached("stronghold:" + team_color.to_html(), func():
		var art := _art(str(look.get("sprite", "")))
		if art == null:
			return _placeholder_masterpiece(team_color)
		var paint := _art(str(look.get("paint", "")))
		return art if paint == null else _painted(art, paint, team_color))


## A picture with a layer of white paint over it, in the given color. Both
## are the same size.
static func _painted(base: Texture2D, paint: Texture2D, color: Color) -> Texture2D:
	var img := base.get_image().duplicate() as Image
	var over := paint.get_image().duplicate() as Image
	for i in [img, over]:
		if i.is_compressed():
			i.decompress()
		i.clear_mipmaps()
		i.convert(Image.FORMAT_RGBA8)
	var px := over.get_data()
	var tint := [color.r8, color.g8, color.b8]
	for at in range(0, px.size(), 4):
		if px[at + 3] > 0:
			for k in 3:
				px[at + k] = px[at + k] * int(tint[k]) / 255
	over = Image.create_from_data(over.get_width(), over.get_height(), false, Image.FORMAT_RGBA8, px)
	img.blend_rect(over, Rect2i(Vector2i.ZERO, over.get_size()), Vector2i.ZERO)
	return _tex(img)


func monster_texture(id: String) -> Texture2D:
	var look: Dictionary = presentation.monster(id)
	return _cached("monster:" + id, func():
		var art := _art(str(look.get("sprite", "")))
		return art if art != null else _placeholder_unit("circle", Color(str(look["color"]))))


## A tower: fixed defenses ("outer", "inner", "guard") or a tier of the one
## players build. Those of a family have three pictures: tiers 2-4, 5-7, 8-10.
func tower_texture(kind: String, team_color: Color) -> Texture2D:
	var look: Dictionary = presentation.structure(kind)
	if look.has("sprites"):
		var path: String = look["sprites"][clampi((int(kind.get_slice("_", kind.get_slice_count("_") - 1)) - 2) / 3, 0, look["sprites"].size() - 1)]
		var tex: Texture2D = _cached("tower:" + path, func(): return _art(path))
		if tex != null:
			return tex
	return _cached("tower:%s:%s" % [kind, team_color.to_html()], func():
		var art := _art(str(look.get("sprite", "")))
		return art if art != null else _placeholder_tower(str(look.get("style", "stone")), int(look.get("marks", 1)), team_color))


## Share of a tower's picture, from the bottom, that is drawn on. The early
## stages of a family's tower leave the top empty.
func tower_share(kind: String) -> float:
	if not _tower_shares.has(kind):
		var img := tower_texture(kind, Color.WHITE).get_image()
		if img.is_compressed():
			img = img.duplicate()
			img.decompress()
		_tower_shares[kind] = 1.0 - float(img.get_used_rect().position.y) / img.get_height()
	return _tower_shares[kind]


func worker_texture(builder_id: String, body: Color, team_color: Color, seat: int = -1) -> Texture2D:
	var drawn := _artist_drawing(builder_id, seat)
	if not drawn.is_empty():
		return drawn["tex"]
	var look := _worker_look(builder_id, seat)
	return _cached("worker:%s:%s:%s" % [builder_id, _artist_skin(builder_id, seat), team_color.to_html()], func():
		var art := _art(str(look.get("sprite", "")))
		return art if art != null else _placeholder_worker(body, team_color))


## Soft round shadow / team ring painted on the ground under a sprite.
func disc_texture() -> Texture2D:
	return _cached("disc", func():
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		for y in 64:
			for x in 64:
				var r := Vector2(x - 31.5, y - 31.5).length() / 32.0
				if r < 1.0:
					var ring := 1.0 if r > 0.72 else 0.35
					img.set_pixel(x, y, Color(1, 1, 1, ring * (1.0 - smoothstep(0.92, 1.0, r))))
		return ImageTexture.create_from_image(img))


# --- placeholder drawing ------------------------------------------------------

static func _blank(w: int, h: int) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return img


static func _disc(img: Image, c: Vector2, r: float, col: Color) -> void:
	for y in range(maxi(int(c.y - r), 0), mini(int(c.y + r) + 1, img.get_height())):
		for x in range(maxi(int(c.x - r), 0), mini(int(c.x + r) + 1, img.get_width())):
			if Vector2(x + 0.5, y + 0.5).distance_to(c) <= r:
				img.set_pixel(x, y, col)


static func _poly(img: Image, pts: PackedVector2Array, col: Color) -> void:
	var r := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		r = r.expand(p)
	for y in range(maxi(int(r.position.y), 0), mini(int(r.end.y) + 1, img.get_height())):
		for x in range(maxi(int(r.position.x), 0), mini(int(r.end.x) + 1, img.get_width())):
			if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), pts):
				img.set_pixel(x, y, col)


static func _box(img: Image, r: Rect2, col: Color) -> void:
	img.fill_rect(Rect2i(r.position.round(), r.size.round()), col)


static func _shape(img: Image, shape: String, c: Vector2, r: float, col: Color) -> void:
	match shape:
		"triangle":
			_poly(img, PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, r * 0.8), c + Vector2(-r, r * 0.8)]), col)
		"square":
			_box(img, Rect2(c - Vector2.ONE * r * 0.85, Vector2.ONE * r * 1.7), col)
		"diamond":
			_poly(img, PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), col)
		_:
			_disc(img, c, r, col)


static func _tex(img: Image) -> Texture2D:
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## A doodled creature: the role shape in the dimension's color with an
## outline, a highlight and two eyes looking right.
func _placeholder_unit(shape: String, body: Color) -> Texture2D:
	var img := _blank(96, 96)
	var c := Vector2(48, 54)
	_shape(img, shape, c, 40, Color(0.08, 0.06, 0.05))
	_shape(img, shape, c, 34, body)
	_shape(img, shape, c + Vector2(-8, -8), 14, body.lightened(0.35))
	var eye_y := c.y - (6 if shape != "triangle" else -4)
	for ex in [c.x + 4, c.x + 18]:
		_disc(img, Vector2(ex, eye_y), 6, Color.WHITE)
		_disc(img, Vector2(ex + 2, eye_y), 3, Color.BLACK)
	return _tex(img)


## An easel holding a framed canvas with a portal swirling in the middle.
func _placeholder_painting(portal_colors: Array, creature_shape: String) -> Texture2D:
	var img := _blank(128, 144)
	var wood: Color = presentation.ground("frame")
	# Easel legs.
	_poly(img, PackedVector2Array([Vector2(30, 140), Vector2(38, 140), Vector2(60, 40), Vector2(54, 40)]), wood.darkened(0.25))
	_poly(img, PackedVector2Array([Vector2(90, 140), Vector2(98, 140), Vector2(74, 40), Vector2(68, 40)]), wood.darkened(0.25))
	_box(img, Rect2(60, 60, 8, 84), wood.darkened(0.35))
	# Frame and canvas.
	_box(img, Rect2(10, 6, 108, 100), Color(0.08, 0.06, 0.05))
	_box(img, Rect2(14, 10, 100, 92), wood)
	_box(img, Rect2(22, 18, 84, 76), presentation.ground("canvas"))
	var c := Vector2(64, 56)
	for i in portal_colors.size():
		_disc(img, c, 34 - i * 6, (portal_colors[i] as Color))
	var core: Color = portal_colors[0] if not portal_colors.is_empty() else Color.GRAY
	for i in portal_colors.size():
		core = core.lerp(portal_colors[i], 0.5)
	_disc(img, c, 24 - (portal_colors.size() - 1) * 4, core.darkened(0.5))
	if creature_shape != "":
		_shape(img, creature_shape, c, 12, Color.WHITE)
	return _tex(img)


## The same easel with a player's drawing on the canvas.
func _drawn_painting(portal_colors: Array, sheet: Image, creature: Rect2i) -> Texture2D:
	var img := _placeholder_painting([], "").get_image()
	img.clear_mipmaps()
	_box(img, Rect2(22, 18, 84, 76), presentation.ground("canvas"))
	if not portal_colors.is_empty():
		_disc(img, Vector2(64, 56), 36, (portal_colors[0] as Color).lightened(0.45))
	var pic := sheet.get_region(creature)
	pic.clear_mipmaps()
	var k := minf(78.0 / pic.get_width(), 72.0 / pic.get_height())
	pic.resize(maxi(1, int(pic.get_width() * k)), maxi(1, int(pic.get_height() * k)), Image.INTERPOLATE_TRILINEAR)
	img.blend_rect(pic, Rect2i(Vector2i.ZERO, pic.get_size()), Vector2i(64 - pic.get_width() / 2, 92 - pic.get_height()))
	return _tex(img)


## The Masterpiece: a big gilded frame on a stone plinth.
func _placeholder_masterpiece(team_color: Color) -> Texture2D:
	var img := _blank(192, 208)
	var gold := Color(0.86, 0.68, 0.25)
	_box(img, Rect2(26, 168, 140, 40), Color(0.55, 0.53, 0.5))
	_box(img, Rect2(34, 160, 124, 10), Color(0.65, 0.63, 0.6))
	_box(img, Rect2(6, 4, 180, 160), Color(0.1, 0.07, 0.03))
	_box(img, Rect2(10, 8, 172, 152), gold)
	_box(img, Rect2(18, 16, 156, 136), gold.darkened(0.25))
	_box(img, Rect2(24, 22, 144, 124), presentation.ground("canvas"))
	var c := Vector2(96, 84)
	for i in 5:
		_disc(img, c + Vector2(cos(i * 1.3) * 10, sin(i * 1.3) * 8), 44 - i * 8, team_color.lerp(Color.WHITE, 0.15 * i) if i % 2 == 0 else team_color.darkened(0.3))
	for corner in [Vector2(14, 12), Vector2(178, 12), Vector2(14, 156), Vector2(178, 156)]:
		_disc(img, corner, 9, gold.lightened(0.3))
	return _tex(img)


## A painter with a beret: body in the worker's color, beret in team color.
func _placeholder_worker(body: Color, team_color: Color) -> Texture2D:
	var img := _blank(64, 96)
	var ink := Color(0.08, 0.06, 0.05)
	_poly(img, PackedVector2Array([Vector2(32, 34), Vector2(56, 94), Vector2(8, 94)]), ink)
	_poly(img, PackedVector2Array([Vector2(32, 40), Vector2(51, 91), Vector2(13, 91)]), body)
	_disc(img, Vector2(32, 28), 15, ink)
	_disc(img, Vector2(32, 28), 12, Color(0.96, 0.82, 0.68))
	_disc(img, Vector2(28, 14), 13, ink)
	_disc(img, Vector2(28, 14), 10, team_color)
	_disc(img, Vector2(37, 27), 2.5, Color.BLACK)
	# Palette in hand.
	_disc(img, Vector2(52, 62), 9, Color(0.75, 0.55, 0.3))
	for k in 3:
		_disc(img, Vector2(49 + k * 4, 59 + (k % 2) * 4), 2, [Color.RED, Color.YELLOW, Color.DODGER_BLUE][k])
	return _tex(img)


## Stone or wooden tower with a team banner; `marks` small windows show
## the tier.
func _placeholder_tower(style: String, marks: int, team_color: Color) -> Texture2D:
	var img := _blank(96, 160)
	var ink := Color(0.08, 0.06, 0.05)
	var body := Color(0.62, 0.6, 0.56) if style != "wood" else Color(0.55, 0.38, 0.2)
	if style == "heavy":
		body = Color(0.5, 0.47, 0.44)
	_poly(img, PackedVector2Array([Vector2(14, 159), Vector2(82, 159), Vector2(72, 44), Vector2(24, 44)]), ink)
	_poly(img, PackedVector2Array([Vector2(18, 156), Vector2(78, 156), Vector2(69, 47), Vector2(27, 47)]), body)
	_box(img, Rect2(16, 30, 64, 18), ink)
	_box(img, Rect2(19, 33, 58, 12), body.lightened(0.12))
	for k in 4:
		_box(img, Rect2(16 + k * 18, 20, 10, 12), ink)
		_box(img, Rect2(18 + k * 18, 22, 6, 9), body.lightened(0.12))
	if style == "wood":
		for y in range(60, 150, 14):
			_box(img, Rect2(22, y, 52, 2), body.darkened(0.3))
	for k in marks:
		_box(img, Rect2(40, 62 + k * 26, 16, 18), ink)
	# Banner in team color.
	_box(img, Rect2(46, 0, 3, 22), ink)
	_poly(img, PackedVector2Array([Vector2(49, 1), Vector2(76, 7), Vector2(49, 14)]), team_color)
	if style == "heavy":
		_disc(img, Vector2(70, 40), 12, ink)
		_disc(img, Vector2(70, 40), 9, Color(0.4, 0.38, 0.36))
	return _tex(img)
