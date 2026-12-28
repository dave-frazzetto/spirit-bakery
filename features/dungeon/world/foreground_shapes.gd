class_name ForegroundShapes
extends CanvasLayer
## A few dark, plain shapes close to the camera in the corners of the screen ([member DungeonBiome.foreground_left]
## bottom left, [member DungeonBiome.foreground_top_right], [member DungeonBiome.foreground_top_left]): one of each list per
## room (none bottom right: the HUD and the touch buttons are there), held to its corner on every screen shape, under the vignette and the UI, never catching a touch. A shape turns see-through while
## the witch or something to find is under its drawing (its own [member CanvasItem.self_modulate]; a fight fades the
## [member CanvasItem.modulate]). Only to look at.

## Seconds a shape takes to turn see-through or back.
const FADE_SECONDS := 0.2
## Metres round a thing's foot, and up from it, that must stay readable.
const HALF_WIDTH := 0.5
const HEIGHT := 1.4
## Points tested across and up a thing's box on screen.
const SAMPLES := 5
## Metres to the side of the spawn whose share of the parasite the left and right shapes take.
const INFECTION_SIDE := 6.0

## A drawing -> where it is opaque, kept across rooms.
static var _opaque: Dictionary[Texture2D, BitMap] = {}

var _shapes: Array[TextureRect] = []
## The opaque pixels of each shape.
var _masks: Array[BitMap] = []
var _context: SceneryContext
var _see_through: float = 1.0


func _init() -> void:
	name = &"ForegroundShapes"
	# Over the 3D world, under the vignette (-1) and every UI.
	layer = -2
	# A fight fades the modulate of every shape under it.
	add_to_group(FightFader.DECOR_GROUP)
	set_process(false)


## Replaces what the last room had with [param context]'s.
func build(context: SceneryContext) -> void:
	clear()
	var biome: DungeonBiome = context.biome
	if biome == null:
		return
	_context = context
	_see_through = biome.foreground_see_through
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([context.seed_value, "foreground"])
	# List, then the corner: 0 left or top, 1 right or bottom.
	for slot: Array in [[biome.foreground_left, Vector2(0, 1)], [biome.foreground_top_right, Vector2(1, 0)],
			[biome.foreground_top_left, Vector2(0, 0)]]:
		var drawings: Array = slot[0]
		if drawings.is_empty():
			continue
		var art: SceneryArt = drawings[rng.randi_range(0, drawings.size() - 1)]
		var corner: Vector2 = slot[1]
		var side := Vector2(INFECTION_SIDE if corner.x > 0.0 else -INFECTION_SIDE, 0.0)
		_add(SceneryLook.texture_of(art, context.infection_at(context.spawn + side)), corner, biome.foreground_scale)
	set_process(not _shapes.is_empty())


func clear() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.queue_free()
	_shapes.clear()
	_masks.clear()
	_context = null
	set_process(false)


func get_shapes() -> Array[TextureRect]:
	return _shapes


func _add(texture: Texture2D, corner: Vector2, pixel_scale: int) -> void:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var size: Vector2 = texture.get_size() * pixel_scale
	rect.anchor_left = corner.x
	rect.anchor_right = corner.x
	rect.anchor_top = corner.y
	rect.anchor_bottom = corner.y
	rect.offset_left = -size.x * corner.x
	rect.offset_right = size.x * (1.0 - corner.x)
	rect.offset_top = -size.y * corner.y
	rect.offset_bottom = size.y * (1.0 - corner.y)
	add_child(rect)
	if not _opaque.has(texture):
		var made := BitMap.new()
		made.create_from_image_alpha(SceneryLook.image_of(texture), 0.5)
		_opaque[texture] = made
	_shapes.append(rect)
	_masks.append(_opaque[texture])


func _process(delta: float) -> void:
	var boxes: Array[Rect2] = _boxes()
	for i: int in _shapes.size():
		var goal: float = _see_through if _covers(i, boxes) else 1.0
		var alpha: float = move_toward(_shapes[i].self_modulate.a, goal, delta / FADE_SECONDS)
		_shapes[i].self_modulate = Color(1, 1, 1, alpha)


## The screen boxes of the witch and of everything to find.
func _boxes() -> Array[Rect2]:
	var things: Array = [_context.witch, _context.centrepiece, _context.well, _context.pentagram]
	things.append_array(_context.spots)
	things.append_array(_context.enemies)
	if is_instance_valid(_context.layout):
		things.append_array(_context.layout.find_all(FindPiece))
	things.append_array(_context.doors.filter(func(door: ExitDoor) -> bool: return is_instance_valid(door) and door.is_used()))
	var camera: Camera3D = _context.camera
	var boxes: Array[Rect2] = []
	for thing: Variant in things:
		if not is_instance_valid(thing):
			continue
		var node := thing as Node3D
		if not node.is_visible_in_tree() or camera.is_position_behind(node.global_position):
			continue
		var foot: Vector2 = camera.unproject_position(node.global_position)
		var head: Vector2 = camera.unproject_position(node.global_position + Vector3.UP * HEIGHT)
		var half: float = absf(camera.unproject_position(node.global_position + camera.global_basis.x * HALF_WIDTH).x - foot.x)
		# A low fight camera can put the head under the foot.
		boxes.append(Rect2(foot.x - half, head.y, half * 2.0, foot.y - head.y).abs())
	return boxes


## True when an opaque pixel of shape [param index] lies over one of [param boxes].
func _covers(index: int, boxes: Array[Rect2]) -> bool:
	var shape: Rect2 = _shapes[index].get_rect()
	var mask: BitMap = _masks[index]
	var last: Vector2i = mask.get_size() - Vector2i.ONE
	for box: Rect2 in boxes:
		if not shape.intersects(box):
			continue
		var over: Rect2 = shape.intersection(box)
		for x: int in SAMPLES:
			for y: int in SAMPLES:
				var at: Vector2 = over.position + over.size * Vector2(x, y) / float(SAMPLES - 1)
				var pixel := Vector2i((at - shape.position) / shape.size * Vector2(mask.get_size()))
				if mask.get_bitv(pixel.clamp(Vector2i.ZERO, last)):
					return true
	return false


## Draws one of each of its materials under [param _holder], so their shaders are compiled ahead of play. Returns the
## materials to keep (plain canvas drawing, compiled by the UI already).
static func warm_up(_holder: Node3D, _at: Vector3, _facing: Basis) -> Array[Material]:
	return []
