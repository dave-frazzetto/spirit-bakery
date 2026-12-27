extends SceneTree
## Builds the stand-in drawings of the walls and giant pillars inside the dungeon's rooms, in the game's palette only:
## stone blocks lit from the top left. They stand in until each is drawn by hand, saved over the same file
## (tools/art/README.md); this builder then leaves it alone. Every piece is 64 wide: a left end (16), a middle that
## repeats (32), a right end (16); see [InnerWallSet].
## Run: $GODOT --headless --path . -s tools/art/build_inner_walls.gd   (then --import so Godot picks the PNGs up)

const Ownership := preload("res://tools/art/art_ownership.gd")
const Palette := preload("res://tools/art/art_palette.gd")
const DIR := "res://assets/art/dungeon/walls"
const WIDTH := 64
const LOW := 24
const TALL := 64
## Colours by palette name: outline, joint, stone, lit edge.
const TOP: Array[String] = ["Neutral dark", "Dungeon cold dark", "Neutral shadow", "Neutral base"]
## The low walls keep to the background; the pillars are a shade lighter.
const WALLS: Dictionary[String, Array] = {
	"front": ["Neutral dark", "Neutral dark", "Dungeon cold dark", "Dungeon cold shadow"],
	"west": ["Neutral dark", "Dungeon cold dark", "Dungeon cold shadow", "Dungeon cold base"],
	"east": ["Neutral dark", "Neutral dark", "Neutral dark", "Dungeon cold dark"],
}
const PILLARS: Dictionary[String, Array] = {
	"front": ["Neutral dark", "Dungeon cold dark", "Neutral shadow", "Neutral base"],
	"west": ["Neutral dark", "Neutral shadow", "Neutral base", "Neutral light"],
	"east": ["Neutral dark", "Neutral dark", "Dungeon cold dark", "Neutral shadow"],
}

var _palette := Palette.new()


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	_save("wall_top", _top())
	_save("wall_bend", _bend())
	for side: String in WALLS:
		_save("wall_%s" % side, _blocks(_colours(WALLS[side]), hash(side)))
		var colours: Array[Color] = _colours(PILLARS[side])
		_save("pillar_foot_%s" % side, _foot(colours))
		_save("pillar_shaft_%s" % side, _shaft(colours, hash([side, 1])))
	print("INNER_WALLS_DONE")
	quit()


func _save(id: String, image: Image) -> void:
	var path: String = "%s/%s.png" % [DIR, id]
	var error: Error = Ownership.new().save_png(image, path)
	print("%s: %s, off-palette pixels %d" % [path, "ok" if error == OK else error_string(error), _palette.foreign_pixels(image)])


func _colours(names: Array) -> Array[Color]:
	var colours: Array[Color] = []
	for colour_name: String in names:
		colours.append(_palette.named(colour_name))
	return colours


## The top: a slab with a lit rim to the far and left side and a dark one to the near and right side; capstones 16 apart.
func _top() -> Image:
	var c: Array[Color] = _colours(TOP)
	var image := Image.create_empty(WIDTH, WIDTH, false, Image.FORMAT_RGBA8)
	image.fill(c[2])
	for i: int in range(0, WIDTH, 16):
		image.fill_rect(Rect2i(i, 0, 1, WIDTH), c[1])
		image.fill_rect(Rect2i(0, i, WIDTH, 1), c[1])
	_specks(image, c[1], 26, 5)
	image.fill_rect(Rect2i(0, 0, WIDTH, 2), c[3])
	image.fill_rect(Rect2i(0, 0, 2, WIDTH), c[3])
	image.fill_rect(Rect2i(0, WIDTH - 2, WIDTH, 2), c[1])
	image.fill_rect(Rect2i(WIDTH - 2, 0, 2, WIDTH), c[1])
	_outline(image, c[0])
	return image


## The top's inside corners: plain stone, a dark notch where the two outlines meet.
func _bend() -> Image:
	var c: Array[Color] = _colours(TOP)
	var image := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	image.fill(c[2])
	image.fill_rect(Rect2i(0, 0, 2, 2), c[3])
	image.fill_rect(Rect2i(14, 0, 2, 2), c[1])
	image.fill_rect(Rect2i(0, 14, 2, 2), c[1])
	image.fill_rect(Rect2i(14, 14, 2, 2), c[1])
	for corner: Vector2i in [Vector2i(0, 0), Vector2i(15, 0), Vector2i(0, 15), Vector2i(15, 15)]:
		image.set_pixelv(corner, c[0])
	return image


## Two rows of blocks 16 long, the second one shifted by half a block.
func _blocks(c: Array[Color], seed_value: int) -> Image:
	var image := Image.create_empty(WIDTH, LOW, false, Image.FORMAT_RGBA8)
	image.fill(c[2])
	for row: int in 2:
		var y: int = row * LOW / 2
		for x: int in range(-8 if row == 1 else 0, WIDTH, 16):
			_block(image, Rect2i(x, y, 16, LOW / 2), c)
	_specks(image, c[1], 10, seed_value)
	_grounded(image, c)
	return image


## The pillar's foot: a jutting slab over one row of big blocks.
func _foot(c: Array[Color]) -> Image:
	var image := Image.create_empty(WIDTH, LOW, false, Image.FORMAT_RGBA8)
	image.fill(c[2])
	image.fill_rect(Rect2i(0, 1, WIDTH, 2), c[3])
	image.fill_rect(Rect2i(0, 7, WIDTH, 2), c[0])
	for x: int in range(0, WIDTH, 16):
		_block(image, Rect2i(x, 9, 16, LOW - 9), c)
	_grounded(image, c)
	return image


## The shaft: stone drums 32 high with a rounded light (a lit left edge, a dark right one) and a few chips.
func _shaft(c: Array[Color], seed_value: int) -> Image:
	var image := Image.create_empty(WIDTH, TALL, false, Image.FORMAT_RGBA8)
	image.fill(c[2])
	_specks(image, c[1], 26, seed_value)
	for x: int in range(16, 48, 16):
		image.fill_rect(Rect2i(x, 0, 1, TALL), c[1])
	image.fill_rect(Rect2i(2, 0, 3, TALL), c[3])
	image.fill_rect(Rect2i(WIDTH - 6, 0, 5, TALL), c[1])
	for y: int in [0, 32]:
		image.fill_rect(Rect2i(0, y, WIDTH, 1), c[3])
		image.fill_rect(Rect2i(0, y + 30, WIDTH, 2), c[0])
	image.fill_rect(Rect2i(0, 0, 1, TALL), c[0])
	image.fill_rect(Rect2i(WIDTH - 1, 0, 1, TALL), c[0])
	return image


## One stone: a lit top and left edge, a dark joint below and to the right.
func _block(image: Image, rect: Rect2i, c: Array[Color]) -> void:
	image.fill_rect(Rect2i(rect.position, Vector2i(rect.size.x, 1)), c[3])
	image.fill_rect(Rect2i(rect.position.x, rect.end.y - 1, rect.size.x, 1), c[1])
	image.fill_rect(Rect2i(rect.end.x - 1, rect.position.y, 1, rect.size.y), c[1])


func _specks(image: Image, colour: Color, count: int, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i: int in count:
		image.fill_rect(Rect2i(rng.randi_range(1, image.get_width() - 4), rng.randi_range(2, image.get_height() - 4), 2, 1), colour)


## A dark outline at both ends and a dark foot where the wall stands on the floor.
func _grounded(image: Image, c: Array[Color]) -> void:
	image.fill_rect(Rect2i(0, LOW - 2, WIDTH, 2), c[0])
	image.fill_rect(Rect2i(0, 0, 1, LOW), c[0])
	image.fill_rect(Rect2i(WIDTH - 1, 0, 1, LOW), c[0])


func _outline(image: Image, colour: Color) -> void:
	var size: Vector2i = image.get_size()
	image.fill_rect(Rect2i(0, 0, size.x, 1), colour)
	image.fill_rect(Rect2i(0, size.y - 1, size.x, 1), colour)
	image.fill_rect(Rect2i(0, 0, 1, size.y), colour)
	image.fill_rect(Rect2i(size.x - 1, 0, 1, size.y), colour)
