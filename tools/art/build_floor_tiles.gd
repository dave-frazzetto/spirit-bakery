extends SceneTree
## Builds the placeholder floor tiles of the dungeon: twelve simple 32x32 squares of ground, four each of grey stone
## (the Neutral ramp), cold stone (Dungeon cold) and warm earth (Bakery warm), in the game's palette only. They stand in until each is drawn by hand: a hand-drawn tile is
## saved outside `placeholder/` and set on its piece (see tools/art/dungeon_art_report.gd).
## Run: $GODOT --headless --path . -s tools/art/build_floor_tiles.gd   (then --import so Godot picks the PNGs up)

const Palette := preload("res://tools/art/art_palette.gd")
const DIR := "res://assets/art/dungeon/placeholder/floor"
const SIDE := 32
## A family's colours by palette name: seam, ground, speck, pebble.
const FAMILIES: Dictionary[String, Array] = {
	"grey": ["Neutral dark", "Neutral shadow", "Dungeon cold shadow", "Neutral base"],
	"cold": ["Dungeon cold dark", "Dungeon cold shadow", "Neutral shadow", "Dungeon cold base"],
	"warm": ["Neutral dark", "Bakery warm dark", "Neutral shadow", "Bakery warm shadow"],
}


func _init() -> void:
	var palette := Palette.new()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	for family: String in FAMILIES:
		var colours: Array[Color] = []
		for colour_name: String in FAMILIES[family]:
			colours.append(palette.named(colour_name))
		for variant: int in range(1, 5):
			var image: Image = _tile(colours, variant, hash([family, variant]))
			var path: String = "%s/floor_%s_%d.png" % [DIR, family, variant]
			var error: Error = image.save_png(path)
			print("%s: %s, off-palette pixels %d" % [path, "ok" if error == OK else error_string(error),
					palette.foreign_pixels(image)])
	quit()


## Variant 1: plain ground. 2: a crack. 3: pebbles. 4: four small slabs.
func _tile(colours: Array[Color], variant: int, seed_value: int) -> Image:
	var seam: Color = colours[0]
	var ground: Color = colours[1]
	var speck: Color = colours[2]
	var pebble: Color = colours[3]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var image := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGBA8)
	image.fill(ground)
	for i: int in 140:
		image.set_pixel(rng.randi_range(1, SIDE - 2), rng.randi_range(1, SIDE - 2), speck)
	for i: int in 5:
		image.fill_rect(Rect2i(rng.randi_range(2, SIDE - 4), rng.randi_range(2, SIDE - 4), 2, 1), seam)
	match variant:
		2:
			var at := Vector2i(rng.randi_range(5, 12), 3)
			while at.y < SIDE - 3:
				image.set_pixelv(at, seam)
				at += Vector2i(rng.randi_range(-1, 1), 1) if rng.randf() < 0.75 else Vector2i(1, 0)
				at.x = clampi(at.x, 2, SIDE - 3)
		3:
			for i: int in 6:
				var corner := Vector2i(rng.randi_range(3, SIDE - 6), rng.randi_range(3, SIDE - 6))
				image.fill_rect(Rect2i(corner, Vector2i(3, 2)), pebble)
				image.fill_rect(Rect2i(corner + Vector2i(0, 2), Vector2i(3, 1)), seam)
		4:
			image.fill_rect(Rect2i(SIDE / 2 - 1, 0, 1, SIDE), seam)
			image.fill_rect(Rect2i(0, SIDE / 2 - 1, SIDE, 1), seam)
	# The seam on the east and south sides, so the squares read as tiles when laid side by side.
	image.fill_rect(Rect2i(SIDE - 1, 0, 1, SIDE), seam)
	image.fill_rect(Rect2i(0, SIDE - 1, SIDE, 1), seam)
	return image
