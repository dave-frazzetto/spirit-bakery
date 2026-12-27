extends SceneTree
## Builds the placeholder drink icons in assets/art/drinks/ (one PNG per drink of data/drinks): a cutaway cup on a
## saucer whose fill level shows the shots (half full = single, full = double) and whose layers show the milk
## (espresso below, steamed milk and foam on top). Drawn at SUPERSAMPLE x size, then scaled down for smooth edges.
## Run: $GODOT --headless --path . -s tools/art/build_drink_icons.gd   (then --import so Godot picks the PNGs up)

const Ownership := preload("res://tools/art/art_ownership.gd")
const OUT_DIR := "res://assets/art/drinks/"
const SIZE := 128
const SUPERSAMPLE := 4

const OUTLINE := Color(0.24, 0.14, 0.09)
const CUP_INSIDE := Color(0.8, 0.84, 0.88)
const ESPRESSO := Color(0.33, 0.18, 0.08)
const CREMA := Color(0.72, 0.47, 0.22)
const MILK := Color(0.9, 0.74, 0.52)
const FOAM := Color(1.0, 0.97, 0.9)
const SAUCER := Color(0.88, 0.84, 0.78)

## id -> [fill fraction of the cup, milk fraction of the liquid].
const DRINKS := {
	"espresso_single": [0.5, 0.0],
	"espresso_double": [1.0, 0.0],
	"cappuccino_single": [0.5, 0.5],
	"cappuccino_double": [1.0, 0.5],
}


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	for id: String in DRINKS:
		var spec: Array = DRINKS[id]
		var image: Image = _draw_cup(spec[0], spec[1])
		var path: String = OUT_DIR + id + ".png"
		var error: Error = Ownership.new().save_png(image, path)
		print("%s: %s" % [path, "ok" if error == OK else error_string(error)])
	quit()


func _draw_cup(fill: float, milk: float) -> Image:
	var n: int = SIZE * SUPERSAMPLE
	var s: float = float(SUPERSAMPLE)
	var image := Image.create(n, n, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	# Cup body, in 128 px units: a tapered bowl, wider at the rim.
	var top: float = 30.0
	var bottom: float = 102.0
	var cx: float = 56.0
	var half_top: float = 40.0
	var half_bottom: float = 30.0
	var wall: float = 5.0
	var liquid_top: float = lerpf(bottom - wall, top + 6.0, fill)
	var milk_line: float = lerpf(bottom - wall, liquid_top, 1.0 - milk)
	for py: int in n:
		for px: int in n:
			var x: float = (px + 0.5) / s
			var y: float = (py + 0.5) / s
			var color: Color = Color(0, 0, 0, 0)
			# Saucer: a flat ellipse under the cup.
			var sd: float = pow((x - cx) / 54.0, 2) + pow((y - 106.0) / 9.0, 2)
			if sd <= 1.0:
				color = OUTLINE if sd > 0.72 else SAUCER
			# Handle: a ring on the right side of the cup.
			var hd: float = Vector2((x - (cx + 38.0)) / 1.0, (y - 58.0) / 1.15).length()
			if hd >= 11.0 and hd <= 19.0 and x > cx + 30.0:
				color = OUTLINE
			# Cup.
			if y >= top and y <= bottom:
				var t: float = (y - top) / (bottom - top)
				var half: float = lerpf(half_top, half_bottom, t)
				var dx: float = absf(x - cx)
				if dx <= half:
					if dx > half - wall or y > bottom - wall or y < top + 2.5:
						color = OUTLINE
					elif y >= liquid_top:
						if milk > 0.0 and y < milk_line:
							color = FOAM if y < liquid_top + 5.0 else MILK
						else:
							color = CREMA if milk <= 0.0 and y < liquid_top + 4.0 else ESPRESSO
					else:
						color = CUP_INSIDE
			if color.a > 0.0:
				image.set_pixel(px, py, color)
	image.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
	return image
