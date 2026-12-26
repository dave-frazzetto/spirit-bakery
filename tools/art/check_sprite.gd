extends SceneTree
## The check that ends every drawing (skill spirit-bakery-art): palette, size, light direction, and a picture of the
## drawing side by side with the witch and Obi, to look at. It writes only the picture.
##   $GODOT --headless --path . -s tools/art/check_sprite.gd -- <drawing.png> <width>x<height> <side_by_side.png>
## The size is that of one frame: a strip is as many frames wide. Good only when it ends with SPRITE_CHECK_PASSED;
## the light is only a hint (a flame or a flat tile has none), the eye decides.

const ArtPalette := preload("res://tools/art/art_palette.gd")
const WITCH := "res://assets/art/characters/witch/frames/idle_front.png"
const WITCH_FRAME := Vector2i(24, 32)
## Drawn at portrait size, about twice the witch's pixels per metre: compare his colours and light, not his size.
const OBI := "res://concept_art/characters/obi/obi-A.png"
const ZOOM := 6
const GAP := 8
const BACKGROUND := "Dungeon cold shadow"
const OUTLINE_RAMP := "Neutral"
## The least lean (see _light_lean) that counts as light from the top left.
const LIGHT_MARGIN := 0.1

var _palette := ArtPalette.new()


func _init() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var size := Vector2i.ZERO
	if args.size() == 3 and args[1].split("x").size() == 2:
		size = Vector2i(int(args[1].split("x")[0]), int(args[1].split("x")[1]))
	var drawing: Image = _load(args[0]) if size.x > 0 and size.y > 0 else null
	if drawing == null:
		printerr("SPRITE_CHECK_FAILED: give a readable PNG, <width>x<height> and the picture to write")
		quit(1)
		return
	var foreign: int = _palette.foreign_pixels(drawing)
	var right_size: bool = drawing.get_height() == size.y and drawing.get_width() % size.x == 0
	print("palette  %s" % ("ok" if foreign == 0 else "WRONG: %d pixels of other colours" % foreign))
	print("size     %s" % ("ok, %d frame(s) of %s" % [drawing.get_width() / size.x, args[1]] if right_size
			else "WRONG: %s, should be %s" % [drawing.get_size(), args[1]]))
	var frame: Image = drawing.get_region(Rect2i(Vector2i.ZERO, size)) if right_size else drawing
	var lean: float = _light_lean(frame)
	print("light    %s (%+.2f)" % ["from the top left" if lean > LIGHT_MARGIN else "LOOK: not clearly from the top left", lean])
	var witch: Image = _load(WITCH).get_region(Rect2i(Vector2i.ZERO, WITCH_FRAME))
	var saved: Error = _side_by_side([witch, frame, _load(OBI)]).save_png(_absolute(args[2]))
	print("compare  %s" % (args[2] if saved == OK else "WRONG: cannot write %s" % args[2]))
	var passed: bool = foreign == 0 and right_size and saved == OK
	print("SPRITE_CHECK_PASSED" if passed else "SPRITE_CHECK_FAILED")
	quit(0 if passed else 1)


## How far the lighter shades of each colour ramp sit towards the top left of its darker ones: +1 always, 0 no
## direction, -1 always towards the bottom right. Inside a ramp, so a white dress under a dark hat does not count.
func _light_lean(image: Image) -> float:
	var shades: Dictionary[int, Dictionary] = _palette.shades()
	var by_ramp: Dictionary[String, PackedVector2Array] = {}
	for y: int in image.get_height():
		for x: int in image.get_width():
			var pixel: Color = image.get_pixel(x, y)
			var known: Dictionary = shades.get(pixel.to_rgba32() >> 8, {})
			# The darkest neutral is the outline, all round the drawing.
			if pixel.a8 == 255 and not known.is_empty() and not (known.ramp == OUTLINE_RAMP and known.shade == 0):
				var points: PackedVector2Array = by_ramp.get(known.ramp, PackedVector2Array())
				points.append(Vector2(known.shade, -x - y))
				by_ramp[known.ramp] = points
	var together: float = 0.0
	var spread := Vector2.ZERO
	for points: PackedVector2Array in by_ramp.values():
		var mean := Vector2.ZERO
		for point: Vector2 in points:
			mean += point / points.size()
		for point: Vector2 in points:
			var off: Vector2 = point - mean
			together += off.x * off.y
			spread += off * off
	return 0.0 if spread.x == 0.0 or spread.y == 0.0 else together / sqrt(spread.x * spread.y)


## Everything enlarged alike, standing on the same line.
func _side_by_side(images: Array[Image]) -> Image:
	var size := Vector2i(GAP, 0)
	for image: Image in images:
		size += Vector2i(image.get_width() + GAP, 0)
		size.y = maxi(size.y, image.get_height() + 2 * GAP)
	var out := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	out.fill(_palette.named(BACKGROUND))
	var x: int = GAP
	for image: Image in images:
		out.blend_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), Vector2i(x, size.y - GAP - image.get_used_rect().end.y))
		x += image.get_width() + GAP
	out.resize(size.x * ZOOM, size.y * ZOOM, Image.INTERPOLATE_NEAREST)
	return out


func _load(path: String) -> Image:
	path = _absolute(path)
	var image: Image = Image.load_from_file(path) if FileAccess.file_exists(path) else null
	if image != null:
		image.convert(Image.FORMAT_RGBA8)
	return image


func _absolute(path: String) -> String:
	return ProjectSettings.globalize_path(path) if path.begins_with("res://") or path.is_absolute_path() \
			else ProjectSettings.globalize_path("res://" + path)
