extends SceneTree
## Builds the placeholder art of the level-up reveal (PRD level-up-crystal-ball-reveal); replace the PNGs with final art,
## no code change needed:
##   assets/art/cards/card_back.png       tarot card back, the shape of a CardView at 2x
##   assets/art/reveal/crystal_ball.png   the glass over the fog: rim, shade and highlights on a clear middle (a full-size circle)
##   assets/art/reveal/fog_noise.png      seamless grey noise for fog.gdshader
## Run: $GODOT --headless --path . -s tools/art/build_reveal_art.gd   (then --import so Godot picks the PNGs up)

const Canvas := preload("res://tools/art/icon_canvas.gd")

const CARD := Vector2(504, 700)
const BALL_PX := 1024
const NOISE_PX := 256

const FIELD := Color(0.055, 0.045, 0.14)
const FIELD_LIGHT := Color(0.1, 0.08, 0.24)
const GOLD := Color(0.86, 0.69, 0.33)
const GOLD_DIM := Color(0.55, 0.43, 0.22)


func _init() -> void:
	_save("res://assets/art/cards/card_back.png", _card_back())
	_save("res://assets/art/reveal/crystal_ball.png", _ball())
	_save("res://assets/art/reveal/fog_noise.png", _noise())
	quit()


func _save(path: String, image: Image) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var error: Error = image.save_png(path)
	print("%s: %s" % [path, "ok" if error == OK else error_string(error)])


func _card_back() -> Image:
	var c := Canvas.new(int(CARD.y), 2)
	var mid: Vector2 = CARD * 0.5
	var edge := Rect2(Vector2.ZERO, CARD)
	c.fill(Canvas.rrect(edge, 24), GOLD)
	c.fill(Canvas.rrect(edge.grow(-9), 17), FIELD)
	c.fill(Canvas.rrect(edge.grow(-26), 12), GOLD)
	c.fill(Canvas.rrect(edge.grow(-29), 10), FIELD)
	# A faint diamond lattice in the field.
	var inner: PackedVector2Array = Canvas.rrect(edge.grow(-29), 10)
	for i: int in range(-12, 24):
		var x: float = i * 42.0
		c.fill_clip(Canvas.capsule(Vector2(x, 0), Vector2(x + CARD.y * 0.6, CARD.y), 2.0), FIELD_LIGHT, inner)
		c.fill_clip(Canvas.capsule(Vector2(x, CARD.y), Vector2(x + CARD.y * 0.6, 0), 2.0), FIELD_LIGHT, inner)
	_medallion(c, mid)
	# Moon phases above and below the sun.
	for side: float in [-1.0, 1.0]:
		var y: float = mid.y + side * 232.0
		_crescent(c, Vector2(mid.x - 62, y), 17, 1.0)
		c.fill(Canvas.circle(Vector2(mid.x, y), 21), GOLD)
		_crescent(c, Vector2(mid.x + 62, y), 17, -1.0)
	# Corner flourishes: a quarter arc, a star and two dots.
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var corner: Vector2 = mid + Vector2(sx * (mid.x - 32), sy * (mid.y - 32))
			for r: float in [62.0, 74.0]:
				var arc := PackedVector2Array()
				for i: int in 17:
					arc.append(corner + Vector2(-sx * cos(i / 16.0 * PI / 2.0), -sy * sin(i / 16.0 * PI / 2.0)) * r)
				for piece: PackedVector2Array in Canvas.polyline_band(arc, 3.0):
					c.fill(piece, GOLD if r > 70.0 else GOLD_DIM)
			c.fill(Canvas.star(corner + Vector2(-sx, -sy) * 27.0, 17, 5, 4), GOLD)
			c.fill(Canvas.circle(corner + Vector2(-sx * 100, -sy * 13), 4), GOLD)
			c.fill(Canvas.circle(corner + Vector2(-sx * 13, -sy * 100), 4), GOLD)
	return c.finish().get_region(Rect2i(Vector2i.ZERO, Vector2i(CARD)))


## A sun with long and short rays, a crescent moon inside it and stars around.
func _medallion(c: Object, at: Vector2) -> void:
	c.fill(Canvas.circle(at, 166), GOLD)
	c.fill(Canvas.circle(at, 162), FIELD)
	c.fill(Canvas.star(at, 148, 74, 16, 0.0), GOLD_DIM)
	c.fill(Canvas.star(at, 150, 66, 8), GOLD)
	c.fill(Canvas.circle(at, 80), FIELD)
	c.fill(Canvas.circle(at, 73), GOLD)
	c.fill(Canvas.circle(at, 69), FIELD)
	_crescent(c, at + Vector2(-6, 0), 50, 1.0)
	c.fill(Canvas.star(at + Vector2(24, 0), 19, 6, 4), GOLD)
	for p: Vector2 in [Vector2(38, -30), Vector2(38, 30)]:
		c.fill(Canvas.star(at + p, 8, 3, 4), GOLD)


func _crescent(c: Object, at: Vector2, r: float, facing: float) -> void:
	var bite: PackedVector2Array = Canvas.circle(at + Vector2(facing * r * 0.45, 0), r * 0.82)
	for part: PackedVector2Array in Geometry2D.clip_polygons(Canvas.circle(at, r), bite):
		if not Geometry2D.is_polygon_clockwise(part):
			c.fill(part, GOLD)


## Glass only: nothing in the middle, a dark shade that grows to the edge, a bright violet rim, a window highlight at the
## top left and a soft bounce at the bottom right.
func _ball() -> Image:
	var image: Image = Image.create(BALL_PX, BALL_PX, false, Image.FORMAT_RGBA8)
	for y: int in BALL_PX:
		for x: int in BALL_PX:
			var p: Vector2 = (Vector2(x, y) + Vector2(0.5, 0.5)) / (BALL_PX * 0.5) - Vector2.ONE
			var r: float = p.length()
			if r > 1.0:
				continue
			var col := Color(0.03, 0.01, 0.1, pow(smoothstep(0.55, 1.0, r), 1.6) * 0.85)
			col = _over(col, Color(0.72, 0.6, 1.0, exp(-pow((r - 0.965) / 0.022, 2.0)) * 0.8))
			var bounce: float = smoothstep(0.72, 0.93, r) * (1.0 - smoothstep(0.93, 0.97, r))
			col = _over(col, Color(0.55, 0.75, 1.0, bounce * pow(maxf(0.0, p.normalized().dot(Vector2(0.6, 0.8))), 5.0) * 0.5))
			var shine: float = smoothstep(0.66, 0.76, r) * (1.0 - smoothstep(0.82, 0.9, r))
			col = _over(col, Color(1, 1, 1, shine * smoothstep(0.86, 0.97, p.normalized().dot(Vector2(-0.64, -0.77))) * 0.7))
			col.a *= 1.0 - smoothstep(0.994, 1.0, r)
			image.set_pixel(x, y, col)
	return image


static func _over(under: Color, top: Color) -> Color:
	return under.blend(top)


func _noise() -> Image:
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.012
	noise.fractal_octaves = 5
	var image: Image = noise.get_seamless_image(NOISE_PX, NOISE_PX, false, false, 0.25, true)
	image.convert(Image.FORMAT_L8)
	return image
