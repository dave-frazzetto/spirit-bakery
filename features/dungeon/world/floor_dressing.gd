class_name FloorDressing
extends Node3D
## Lays the drawn floor of a [FloorTileSet] over a room's floor patches: one unlit material for the ground tiles, the
## patches of other ground, the small drawings over them and the light shafts. An empty set touches nothing. Looks only:
## built from the room seed, never saved.

const TILES_SHADER: Shader = preload("res://features/dungeon/world/floor_tiles.gdshader")
## Texels of the patch mask per metre, and the metres over which its value goes from a border to fully in or out.
const MASK_PER_METRE := 4
const MASK_SOFT := 0.5
## Layers kept per drawing: clean, lightly and heavily infected ([InfectionPick]).
const VARIANTS := 3

## Each dressed patch and the material_override it had before.
var _patches: Array[GroundPatch] = []
var _originals: Array[Material] = []
var _base_material: ShaderMaterial

## A tile's texture -> its layer (32x32, with mipmaps), and the layers of a room (by their instance ids) -> the array
## on the GPU. Both kept across rooms.
static var _tile_images: Dictionary[Texture2D, Image] = {}
static var _arrays: Dictionary[String, Texture2DArray] = {}


## Dresses [param patches] (the floor-level ones only) with [param tiles], their colours times [param brightness].
## [param infection] gives the infection ([InfectionPick]) at a point of the ground (world x, z); without it the floor
## is clean. [param share] gives the share of the infected squares that show it at a point (point, the tiles' own share);
## without it the tiles' own. Call with the patches in the tree.
func apply(patches: Array[GroundPatch], tiles: FloorTileSet, seed_value: int, brightness: float = 1.0,
		infection: Callable = Callable(), share: Callable = Callable()) -> void:
	clear()
	if tiles == null or tiles.is_empty() or patches.is_empty():
		return
	var floors: Array[Rect2] = []
	for patch: GroundPatch in patches:
		floors.append(_rect_of(patch))
	_base_material = _build(floors, tiles, seed_value, infection, share)
	if _base_material == null:
		return
	_base_material.set_shader_parameter(&"brightness", brightness)
	for patch: GroundPatch in patches:
		_patches.append(patch)
		_originals.append(patch.material_override)
		patch.material_override = _base_material


## Gives every patch its own material back.
func clear() -> void:
	for i: int in _patches.size():
		# A patch that rebuilt its material meanwhile keeps the new one.
		if is_instance_valid(_patches[i]) and _patches[i].material_override == _base_material:
			_patches[i].material_override = _originals[i]
	_patches.clear()
	_originals.clear()
	_base_material = null


## True while drawn tiles replace the floor's own look.
func has_base() -> bool:
	return _base_material != null


## The floor's material, or null while nothing is on it.
func get_material() -> ShaderMaterial:
	return _base_material


## Null when no ground tile can be read.
func _build(floors: Array[Rect2], tiles: FloorTileSet, seed_value: int, infection: Callable, share: Callable) -> ShaderMaterial:
	# Every drawing once, [constant VARIANTS] layers each, by the index of its first one.
	var images: Array[Image] = []
	var base: PackedInt32Array = _add_layers(images, tiles.room_base(seed_value))
	if base.is_empty():
		return null
	var patch_a: PackedInt32Array = _add_layers(images, FloorTileSet.drawn(tiles.patch_a))
	var patch_b: PackedInt32Array = _add_layers(images, FloorTileSet.drawn(tiles.patch_b))
	var overlays: PackedInt32Array = _add_layers(images, FloorTileSet.drawn(tiles.overlays))
	var shaft_layer: int = -1
	if tiles.has_shafts():
		# One layer each, side by side: light is never infected.
		shaft_layer = images.size()
		for art: SceneryArt in [tiles.shaft_edge_left, tiles.shaft, tiles.shaft_edge_right]:
			var image: Image = _tile_image(art, InfectionPick.CLEAN)
			images.append(image if image != null else _blank())
	var layers: Texture2DArray = _array_of(images)
	if layers == null:
		return null

	var bounds: Rect2 = floors[0]
	for rect: Rect2 in floors:
		bounds = bounds.merge(rect)
	var origin := Vector2i(floori(bounds.position.x), floori(bounds.position.y))
	var size: Vector2i = Vector2i(ceili(bounds.end.x), ceili(bounds.end.y)) - origin
	var cells := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	var near: PackedByteArray = _near_floor(floors, origin, size)
	for y: int in size.y:
		for x: int in size.x:
			if near[y * size.x + x] == 0:
				continue
			var cell: Vector2i = origin + Vector2i(x, y)
			var sick: int = InfectionPick.CLEAN
			var middle: Vector2 = Vector2(cell) + Vector2.ONE * 0.5
			var showing: float = share.call(middle, tiles.infection_share) if share.is_valid() else tiles.infection_share
			if infection.is_valid() and FloorTilePlan.shows_infection(cell, seed_value, showing):
				sick = infection.call(middle)
			var over: int = -1
			# Only squares wholly on floor, so a drawing is never cut off at the edge.
			if not overlays.is_empty() and FloorTilePlan.is_covered(cell, floors):
				over = FloorTilePlan.lone_overlay(cell, seed_value, overlays.size(), tiles.overlay_chance)
			cells.set_pixel(x, y, Color8(
					_layer_of(base, cell, seed_value, sick),
					_layer_of(patch_a, cell, seed_value + 1, sick),
					_layer_of(patch_b, cell, seed_value + 2, sick),
					overlays[over] + sick + 1 if over >= 0 else 0))

	var material := ShaderMaterial.new()
	material.shader = TILES_SHADER
	material.set_shader_parameter(&"tiles", layers)
	material.set_shader_parameter(&"cells", ImageTexture.create_from_image(cells))
	material.set_shader_parameter(&"mask", ImageTexture.create_from_image(_mask(floors, tiles, seed_value,
			origin, size, not patch_a.is_empty(), not patch_b.is_empty())))
	material.set_shader_parameter(&"origin", Vector2(origin))
	material.set_shader_parameter(&"extent", Vector2(size))
	material.set_shader_parameter(&"ragged", tiles.patch_ragged)
	material.set_shader_parameter(&"shaft_layer", shaft_layer)
	material.set_shader_parameter(&"shaft_spacing", tiles.shaft_spacing)
	material.set_shader_parameter(&"shaft_width", float(tiles.shaft_width))
	material.set_shader_parameter(&"shaft_slant", tiles.shaft_slant)
	material.set_shader_parameter(&"shaft_share", tiles.shaft_share)
	material.set_shader_parameter(&"shaft_offset", float(posmod(seed_value, 997)) * 0.37)
	return material


## 1 for every square on the floor or beside it (the lip hangs out over those): no other is ever seen, and a long room
## leaves most of its bounding box empty.
static func _near_floor(floors: Array[Rect2], origin: Vector2i, size: Vector2i) -> PackedByteArray:
	var near := PackedByteArray()
	near.resize(size.x * size.y)
	for rect: Rect2 in floors:
		var from: Vector2i = (Vector2i(rect.position.floor()) - origin - Vector2i.ONE).max(Vector2i.ZERO)
		var to: Vector2i = (Vector2i(rect.end.ceil()) - origin + Vector2i.ONE).min(size)
		for y: int in range(from.y, to.y):
			for x: int in range(from.x, to.x):
				near[y * size.x + x] = 1
	return near


static func _layer_of(first: PackedInt32Array, cell: Vector2i, seed_value: int, sick: int) -> int:
	return 0 if first.is_empty() else first[FloorTilePlan.variant(cell, seed_value, first.size())] + sick


## Where the two kinds of patch lie (red and green), [constant MASK_PER_METRE] texels a metre.
static func _mask(floors: Array[Rect2], tiles: FloorTileSet, seed_value: int, origin: Vector2i, size: Vector2i,
		with_a: bool, with_b: bool) -> Image:
	var width: int = size.x * MASK_PER_METRE
	var height: int = size.y * MASK_PER_METRE
	var bytes := PackedByteArray()
	bytes.resize(width * height * 2)
	var kinds: Array[Array] = [[] as Array[Vector4], [] as Array[Vector4]]
	if with_a:
		kinds[0] = FloorTilePlan.patches(floors, seed_value, 0, tiles.patch_a_coverage, tiles.patch_radius)
	if with_b:
		kinds[1] = FloorTilePlan.patches(floors, seed_value, 1, tiles.patch_b_coverage, tiles.patch_radius)
	var step: float = 1.0 / MASK_PER_METRE
	for kind: int in 2:
		for blob: Vector4 in kinds[kind]:
			# Only the texels round the ellipse: the value is 0 farther out. As [method FloorTilePlan.patch_value] for
			# one ellipse, inline: this is run for thousands of texels.
			var reach: Vector2 = Vector2(blob.z, blob.w) * (1.0 + MASK_SOFT / minf(blob.z, blob.w))
			var from := Vector2i(((Vector2(blob.x, blob.y) - reach - Vector2(origin)) * MASK_PER_METRE).floor())
			var to := Vector2i(((Vector2(blob.x, blob.y) + reach - Vector2(origin)) * MASK_PER_METRE).ceil())
			from = from.max(Vector2i.ZERO)
			to = to.min(Vector2i(width, height))
			var slope: float = minf(blob.z, blob.w) * 0.5 / MASK_SOFT * 255.0
			var left: float = (origin.x + 0.5 * step - blob.x) / blob.z
			var across: float = step / blob.z
			for y: int in range(from.y, to.y):
				var down: float = (origin.y + (y + 0.5) * step - blob.y) / blob.w
				var down_squared: float = down * down
				var at: int = (y * width + from.x) * 2 + kind
				for x: int in range(from.x, to.x):
					var along: float = left + x * across
					var value: int = clampi(int(127.5 + (1.0 - sqrt(along * along + down_squared)) * slope), 0, 255)
					if value > bytes[at]:
						bytes[at] = value
					at += 2
	return Image.create_from_data(width, height, false, Image.FORMAT_RG8, bytes)


## Appends [constant VARIANTS] layers for each drawing of [param pieces] that can be read; returns the first layer of
## each.
func _add_layers(images: Array[Image], pieces: Array[SceneryArt]) -> PackedInt32Array:
	var first := PackedInt32Array()
	for art: SceneryArt in pieces:
		var variants: Array[Image] = []
		for sick: int in VARIANTS:
			var image: Image = _tile_image(art, sick)
			if image != null:
				variants.append(image)
		if variants.size() == VARIANTS:
			first.append(images.size())
			images.append_array(variants)
	return first


## The drawing as a 32x32 RGBA8 image with mipmaps, or null when it cannot be read. Made once per texture.
func _tile_image(art: SceneryArt, infection: int) -> Image:
	var texture: Texture2D = art.texture_at(infection)
	if _tile_images.has(texture):
		return _tile_images[texture]
	var source: Image = SceneryLook.image_of(texture)
	if source == null:
		push_warning("FloorDressing: no image for tile '%s'" % art.id)
		return null
	var image: Image = source.duplicate() as Image
	var side: int = SceneryArt.PIXELS_PER_METRE
	if image.get_size() != Vector2i(side, side):
		push_warning("FloorDressing: tile '%s' is %s, resized to %dx%d" % [art.id, image.get_size(), side, side])
		image.resize(side, side, Image.INTERPOLATE_NEAREST)
	image.generate_mipmaps()
	_tile_images[texture] = image
	return image


## An empty layer, for a light shaft's side that is not drawn.
static func _blank() -> Image:
	if not _tile_images.has(null):
		var side: int = SceneryArt.PIXELS_PER_METRE
		_tile_images[null] = Image.create_empty(side, side, true, Image.FORMAT_RGBA8)
	return _tile_images[null]


static func _array_of(images: Array[Image]) -> Texture2DArray:
	var ids := PackedInt64Array()
	for image: Image in images:
		ids.append(image.get_instance_id())
	var key := str(ids)
	if not _arrays.has(key):
		var layers := Texture2DArray.new()
		if layers.create_from_images(images) != OK:
			push_warning("FloorDressing: could not build the tile array")
			return null
		_arrays[key] = layers
	return _arrays[key]


## The patch's footprint in world x/z.
static func _rect_of(patch: GroundPatch) -> Rect2:
	var half := Vector3(patch.size.x * 0.5, 0.0, patch.size.y * 0.5)
	var box: AABB = patch.global_transform * AABB(-half, half * 2.0)
	return Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
