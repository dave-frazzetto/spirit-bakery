extends RefCounted
## The parasite's one eye (.claude/rules/art.md, "The parasite's eye"): the pixels of concept_art/parasite_eye/parasite_eye.txt,
## read from that file, so there is one definition. A builder puts it down with stamp(), open; find() says where a drawing has
## one. Never redraw, stretch or turn it.

const SOURCE := "res://concept_art/parasite_eye/parasite_eye.txt"
const Canvas := preload("res://tools/art/scenery/scenery_canvas.gd")
const NAMES: PackedStringArray = ["small", "medium", "large"]
## Width and height of each size, outline included.
const SIZES: PackedInt32Array = [9, 13, 17]
enum Lids { OPEN, HALFWAY, CLOSED }

## Size -> its three blocks of rows (open, halfway, closed).
static var _rows: Array[Array] = []
## Letter -> palette name.
static var _key: Dictionary[String, String] = {}


## The rows of characters of a size (an index of [constant SIZES]), one per pixel.
static func rows(size: int, lids: Lids = Lids.OPEN) -> PackedStringArray:
	_read()
	return _rows[size][lids]


## Letter -> palette name of [method rows]; "." is see-through.
static func key() -> Dictionary[String, String]:
	_read()
	return _key


## Puts an eye with its middle pixel at [param middle].
static func stamp(canvas: Canvas, middle: Vector2i, size: int, lids: Lids = Lids.OPEN) -> void:
	canvas.stamp(middle - Vector2i.ONE * (SIZES[size] / 2), rows(size, lids), key())


## Every whole open eye in [param image], as (x and y of its middle pixel, size).
static func find(image: Image) -> Array[Vector3i]:
	var colours: Dictionary[String, int] = {}
	var palette := Canvas.ArtPalette.new()
	for letter: String in key():
		colours[letter] = palette.named(key()[letter]).to_rgba32()
	var found: Array[Vector3i] = []
	for size: int in SIZES.size():
		for y: int in image.get_height() - SIZES[size] + 1:
			for x: int in image.get_width() - SIZES[size] + 1:
				if _is_at(image, Vector2i(x, y), rows(size), colours):
					found.append(Vector3i(x + SIZES[size] / 2, y + SIZES[size] / 2, size))
	return found


static func _is_at(image: Image, corner: Vector2i, eye: PackedStringArray, colours: Dictionary[String, int]) -> bool:
	for y: int in eye.size():
		for x: int in eye[y].length():
			if eye[y][x] != "." and image.get_pixel(corner.x + x, corner.y + y).to_rgba32() != colours[eye[y][x]]:
				return false
	return true


static func _read() -> void:
	if not _rows.is_empty():
		return
	var size: int = -1
	for line: String in FileAccess.get_file_as_string(SOURCE).split("\n"):
		if line.begins_with("# ") and line.substr(3, 3) == " = ":
			_key[line[2]] = line.substr(6).strip_edges()
		elif not line.is_empty() and line.get_slice(" ", 0) in NAMES:
			size = NAMES.find(line.get_slice(" ", 0))
			_rows.append([PackedStringArray(), PackedStringArray(), PackedStringArray()])
		elif size >= 0 and not line.strip_edges().is_empty():
			var blocks: PackedStringArray = line.strip_edges().split(" ", false)
			for lids: int in 3:
				var block: PackedStringArray = _rows[size][lids]
				block.append(blocks[lids])
				_rows[size][lids] = block
