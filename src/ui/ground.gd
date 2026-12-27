## The battlefield's look in one map skin: the painted ground material
## (ground.gdshader) and the trees, rocks and tufts on the open field. Looks
## only: the terrain's shape, the lines and what blocks whom come from the
## map and the rules, the same in every skin.
extends RefCounted

const Terrain := preload("res://src/ui/terrain.gd")
const SHADER := preload("res://src/ui/ground.gdshader")

## Pictures a skin brings for the ground, in art/skins/<skin>/.
const TILES := ["grass", "road", "court", "yard", "ridge", "cliff"]
## Kinds of ground without a picture of their own borrow one and are
## repainted in their color from the skin or, like the halfway line, from
## default.json. Any other kind borrows the road.
const BORROWED := {"pad": "court", "wall": "cliff"}
## Largest side of a ground picture on the graphics card.
const TILE_PIXELS := 1024

var presentation: RefCounted
var terrain: RefCounted


func _init(p_presentation: RefCounted, p_terrain: RefCounted) -> void:
	presentation = p_presentation
	terrain = p_terrain


func material() -> ShaderMaterial:
	var images: Array[Image] = []
	var averages := PackedColorArray()
	for slot in TILES:
		var img := _tile(slot)
		images.append(img)
		averages.append(_average(img))
	# Layers of one array must agree in size.
	var side := 1
	for img in images:
		side = maxi(side, img.get_width())
	for img in images:
		if img.get_width() != side or img.get_height() != side:
			img.resize(side, side)
		img.generate_mipmaps()
	var tiles := Texture2DArray.new()
	tiles.create_from_images(images)
	var layers := PackedInt32Array()
	var groups := PackedInt32Array()
	var avgs := PackedColorArray()
	for key in Terrain.COLOR_KEYS:
		var own := TILES.has(key)
		var layer := TILES.find(key if own else BORROWED.get(key, "road"))
		layers.append(layer)
		groups.append(2 if key == "wall" else (1 if ["ridge", "walk", "pad", "ramp"].has(key) else 0))
		avgs.append(averages[layer])
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter("tiles", tiles)
	mat.set_shader_parameter("kinds", ImageTexture.create_from_image(terrain.kind_image()))
	mat.set_shader_parameter("origin", terrain.rect.position)
	mat.set_shader_parameter("cells_per_tile", float(Terrain.RES))
	mat.set_shader_parameter("layer_of", layers)
	mat.set_shader_parameter("group_of", groups)
	mat.set_shader_parameter("tint_of", tints())
	mat.set_shader_parameter("average_of", avgs)
	mat.set_shader_parameter("cliff_layer", TILES.find("cliff"))
	return mat


## The color each kind of ground without a picture is repainted in.
func tints() -> PackedColorArray:
	var out := PackedColorArray()
	for key in Terrain.COLOR_KEYS:
		out.append(Color(presentation.ground(key), 0.0 if TILES.has(key) else 1.0))
	return out


## A skin's picture of the ground, or plain paint in its color.
func _tile(slot: String) -> Image:
	var tex: Texture2D = presentation.skin_art(presentation.skin_id, slot)
	var img := tex.get_image() if tex != null else null
	if img == null or img.is_empty():
		img = Image.create(64, 64, false, Image.FORMAT_RGB8)
		img.fill(presentation.ground(slot))
	if img.is_compressed():
		img.decompress()
	img.clear_mipmaps()
	img.convert(Image.FORMAT_RGB8)
	if img.get_width() > TILE_PIXELS:
		img.resize(TILE_PIXELS, TILE_PIXELS)
	return img


static func _average(img: Image) -> Color:
	var small := img.duplicate() as Image
	small.resize(16, 16, Image.INTERPOLATE_TRILINEAR)
	var sum := Color(0, 0, 0, 0)
	for y in 16:
		for x in 16:
			sum += small.get_pixel(x, y)
	return sum / 256.0


# --- props ----------------------------------------------------------------------

## Trees and rocks on the open field and small things in the grass, placed
## by a fixed hash so every machine shows the same ones. Purely cosmetic.
func props() -> Node3D:
	var root := Node3D.new()
	var look: Dictionary = presentation.skin(presentation.skin_id)
	var spots: Dictionary = {}   # prop id -> [[map point, height]]
	var r: Rect2 = terrain.rect
	for j in range(int(r.position.y), int(r.end.y), 2):
		for i in range(int(r.position.x), int(r.end.x), 2):
			var h: int = Terrain._hash(i, j)
			var roll := h % 100
			if roll >= 20:
				continue
			var big := roll < 9
			var kinds: Array = look.get("props" if big else "small", [])
			var p := Vector2(i + 0.3 + float(h % 13) / 13.0 * 1.4, j + 0.3 + float((h >> 5) % 11) / 11.0 * 1.4)
			if kinds.is_empty() or not _open_field(p, 2.5 if big else 0.8):
				continue
			var kind: Dictionary = _pick(kinds, h >> 9)
			(spots.get_or_add(str(kind["id"]), []) as Array).append([p, float(kind["height"]) * (0.85 + float(h % 5) * 0.08)])
	for id in spots:
		var tex: Texture2D = presentation.skin_art(presentation.skin_id, id)
		if tex != null:
			root.add_child(_stand(tex, spots[id]))
	return root


static func _pick(kinds: Array, h: int) -> Dictionary:
	var total := 0
	for k in kinds:
		total += int(k["share"])
	var at := h % maxi(total, 1)
	for k in kinds:
		at -= int(k["share"])
		if at < 0:
			return k
	return kinds[0]


## True on grass, off the road and `clear` tiles from anything else.
func _open_field(p: Vector2, clear: float) -> bool:
	for off in [Vector2.ZERO, Vector2(clear, 0), Vector2(-clear, 0), Vector2(0, clear), Vector2(0, -clear)]:
		if terrain.kind_at(p + off) != Terrain.GRASS:
			return false
	return not terrain.route.in_lane(terrain.route.local_of(p), clear)


## One picture standing in many places, drawn in one go.
func _stand(tex: Texture2D, spots: Array) -> MultiMeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(float(tex.get_width()) / tex.get_height(), 1.0)
	quad.center_offset = Vector3(0, 0.5, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	quad.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = spots.size()
	for i in spots.size():
		var p: Vector2 = spots[i][0]
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * float(spots[i][1])), Vector3(p.x, terrain.height_at(p), p.y)))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node
