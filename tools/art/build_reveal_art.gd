extends SceneTree
## Builds the placeholder art of the level-up reveal (PRD level-up-crystal-ball-reveal); replace the PNGs with final art,
## no code change needed:
##   assets/art/cards/card_back.png       tarot card back, the shape of a CardView at 2x
##   assets/art/reveal/crystal_ball.png   the glass over the fog: rim, shade and highlights on a clear middle (a full-size circle)
##   assets/art/reveal/pillow.png         the cushion behind the ball; pillow_front.png is its lip, drawn over the ball
##   assets/art/reveal/sparkle.png        white four-point star, tinted by the particles
##   assets/art/reveal/fog_noise.png      seamless grey noise for fog.gdshader
## Run: $GODOT --headless --path . -s tools/art/build_reveal_art.gd   (then --import so Godot picks the PNGs up)

const Ownership := preload("res://tools/art/art_ownership.gd")
const Canvas := preload("res://tools/art/icon_canvas.gd")

const CARD := Vector2(504, 700)
const BALL_PX := 1536
const NOISE_PX := 256
## The part of the picture the pillow takes, in ball radii from the ball's centre, and its pixels per radius.
const PILLOW_AREA := Rect2(-1.6, 0.6, 3.2, 1.1)
const PILLOW_PX := 420.0

const FIELD := Color(0.055, 0.045, 0.14)
const FIELD_LIGHT := Color(0.1, 0.08, 0.24)
const GOLD := Color(0.86, 0.69, 0.33)
const GOLD_DIM := Color(0.55, 0.43, 0.22)


func _init() -> void:
	_save("res://assets/art/cards/card_back.png", _card_back())
	_save("res://assets/art/reveal/crystal_ball.png", _ball())
	_save("res://assets/art/reveal/pillow.png", _pillow(false))
	_save("res://assets/art/reveal/pillow_front.png", _pillow(true))
	_save("res://assets/art/reveal/fog_noise.png", _noise())
	_save("res://assets/art/reveal/sparkle.png", _sparkle())
	quit()


func _save(path: String, image: Image) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var error: Error = Ownership.new().save_png(image, path)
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


## Glass only: nothing in the middle, a dark shade that grows to the edge, a hard cut-glass edge, a window highlight at the
## top left, a soft bounce and a small sharp glint at the bottom right.
func _ball() -> Image:
	var image: Image = Image.create(BALL_PX, BALL_PX, false, Image.FORMAT_RGBA8)
	for y: int in BALL_PX:
		for x: int in BALL_PX:
			var p: Vector2 = (Vector2(x, y) + Vector2(0.5, 0.5)) / (BALL_PX * 0.5) - Vector2.ONE
			var r: float = p.length()
			if r > 1.0:
				continue
			var col := Color(0.03, 0.01, 0.1, pow(smoothstep(0.55, 1.0, r), 1.6) * 0.85)
			# The edge is cut glass: a hard bright line, the clear dark thickness of the wall, a fine second line inside.
			var light: float = absf(p.normalized().dot(Vector2(-0.6, -0.8)))
			col = _over(col, Color(0.03, 0.01, 0.1, _band(r, 0.942, 0.976) * 0.6))
			col = _over(col, Color(0.8, 0.74, 1.0, _band(r, 0.934, 0.941) * (0.2 + 0.4 * light)))
			col = _over(col, Color(0.9, 0.86, 1.0, _band(r, 0.976, 0.996) * (0.6 + 0.4 * light)))
			var bounce: float = smoothstep(0.72, 0.93, r) * (1.0 - smoothstep(0.93, 0.97, r))
			col = _over(col, Color(0.55, 0.75, 1.0, bounce * pow(maxf(0.0, p.normalized().dot(Vector2(0.6, 0.8))), 5.0) * 0.5))
			var shine: float = _band(r, 0.73, 0.85, 0.012)
			col = _over(col, Color(1, 1, 1, shine * smoothstep(0.9, 0.925, p.normalized().dot(Vector2(-0.64, -0.77))) * 0.7))
			col = _over(col, Color(1, 1, 1, smoothstep(0.034, 0.016, (p - Vector2(0.47, 0.5)).length()) * 0.75))
			col.a *= 1.0 - smoothstep(0.994, 1.0, r)
			image.set_pixel(x, y, col)
	return image


## 1 between two radii, with a hard edge [param soft] wide.
static func _band(r: float, from: float, to: float, soft: float = 0.003) -> float:
	return smoothstep(from - soft, from + soft, r) * (1.0 - smoothstep(to - soft, to + soft, r))


static func _over(under: Color, top: Color) -> Color:
	return under.blend(top)


## A red velvet cushion with gold piping and tassels, in units of the ball's radius around the ball's centre. The ball
## sinks into it: [param front] keeps only the lip that covers the bottom of the ball.
func _pillow(front: bool) -> Image:
	var px: Vector2i = Vector2i(PILLOW_AREA.size * PILLOW_PX)
	var image: Image = Image.create(px.x, px.y, false, Image.FORMAT_RGBA8)
	for y: int in px.y:
		for x: int in px.x:
			var p: Vector2 = PILLOW_AREA.position + (Vector2(x, y) + Vector2(0.5, 0.5)) / PILLOW_PX
			var lip: float = 1.0
			if front:
				var t: float = p.x / 0.66
				lip = smoothstep(0.0, 0.012, p.y - (0.8 + 0.135 * sqrt(maxf(0.0, 1.0 - t * t))))
				if lip <= 0.0:
					continue
			var col: Color = _tassels(p).blend(_cushion(p))
			col.a *= lip
			image.set_pixel(x, y, col)
	return image


static func _cushion(p: Vector2) -> Color:
	var q: Vector2 = p - Vector2(0, 1.04)
	var t: float = q.x / 1.36
	if absf(t) >= 1.1:
		return Color(0, 0, 0, 0)
	# Bulging top and bottom, sides drawn in between pointed corners.
	var half_h: float = 0.33 - 0.12 * t * t
	var half_w: float = 1.24 + 0.14 * pow(q.y / 0.24, 2.0)
	var inside: float = minf(half_h - absf(q.y), (half_w - absf(q.x)) * 0.9)
	if inside <= 0.0:
		return Color(0, 0, 0, 0)
	var cover: float = smoothstep(0.0, 0.008, inside)
	if inside < 0.034:  # gold cord, twisted
		var twist: float = 0.5 + 0.5 * sin((q.x * 1.0 + q.y * signf(q.y) * 0.6) * 105.0)
		var round_light: float = 1.0 - absf(inside - 0.014) / 0.024
		return Color(0.5, 0.32, 0.1, cover).lerp(Color(1.0, 0.84, 0.45, cover), clampf(twist * 0.55 + round_light * 0.45, 0.0, 1.0))
	# Velvet: a soft dome lit from the top left, with a sheen where the cloth turns away.
	var n := Vector2(pow(absf(t), 3.0) * signf(t), q.y / half_h)
	var up: float = sqrt(maxf(0.0, 1.0 - minf(n.length_squared(), 1.0)))
	var lit: float = clampf(0.45 * up - 0.5 * n.y - 0.22 * n.x + 0.18, 0.0, 1.0)
	# Folds run out from the dent under the ball.
	var from_dent: Vector2 = (p - Vector2(0, 0.74)) * Vector2(1.0, 1.7)
	var fold: float = sin(from_dent.angle() * 17.0 + from_dent.length() * 3.0) * exp(-pow((from_dent.length() - 0.85) / 0.32, 2.0))
	lit = clampf(lit + fold * 0.09, 0.0, 1.0)
	var col: Color = Color(0.2, 0.01, 0.05).lerp(Color(0.74, 0.07, 0.13), lit)
	col = col.lerp(Color(1.0, 0.42, 0.42), pow(1.0 - up, 3.0) * 0.28 * smoothstep(0.3, -0.8, n.y))
	# The ball's shadow in the dent, and the violet light it throws on the cloth.
	var near: float = exp(-((p - Vector2(0, 0.9)) * Vector2(1.25, 3.4)).length_squared() * 2.2)
	col = col.lerp(Color(0.1, 0.0, 0.06), near * 0.75)
	col = col.lerp(Color(0.62, 0.3, 0.95), exp(-pow((((p - Vector2(0, 0.8)) * Vector2(1.0, 2.4)).length() - 0.78) / 0.16, 2.0)) * 0.22)
	col.a = cover
	return col


static func _tassels(p: Vector2) -> Color:
	var out := Color(0, 0, 0, 0)
	for side: float in [-1.0, 1.0]:
		var q: Vector2 = (p - Vector2(side * 1.4, 1.27)).rotated(side * 0.16)
		var skirt: float = 0.045 + 0.05 * smoothstep(0.04, 0.3, q.y)
		if q.y > 0.04 and q.y < 0.31 + 0.012 * sin(q.x * 190.0) and absf(q.x) < skirt:
			var thread: float = 0.5 + 0.5 * sin(q.x / skirt * 24.0)
			out = Color(0.45, 0.28, 0.08).lerp(Color(0.98, 0.8, 0.4), thread * 0.6 + 0.3 * (1.0 - absf(q.x) / skirt))
		for knot: Vector3 in [Vector3(0, 0.0, 0.052), Vector3(0, 0.055, 0.034)]:
			var d: float = (q - Vector2(knot.x, knot.y)).length()
			if d < knot.z:
				var l: float = clampf(0.6 - (q.x + q.y - knot.y) / knot.z * 0.5, 0.0, 1.0)
				out = out.blend(Color(Color(0.5, 0.31, 0.1).lerp(Color(1.0, 0.88, 0.55), l), smoothstep(knot.z, knot.z - 0.008, d)))
	return out


func _noise() -> Image:
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.012
	noise.fractal_octaves = 5
	var image: Image = noise.get_seamless_image(NOISE_PX, NOISE_PX, false, false, 0.25, true)
	image.convert(Image.FORMAT_L8)
	return image


func _sparkle() -> Image:
	var px: int = 128
	var image: Image = Image.create(px, px, false, Image.FORMAT_RGBA8)
	for y: int in px:
		for x: int in px:
			var p: Vector2 = (Vector2(x, y) + Vector2(0.5, 0.5)) / (px * 0.5) - Vector2.ONE
			var a: Vector2 = p.abs()
			var rays: float = maxf(exp(-a.y * 26.0 - a.x * 3.2), exp(-a.x * 26.0 - a.y * 3.2))
			var core: float = exp(-p.length_squared() * 26.0)
			var edge: float = 1.0 - smoothstep(0.8, 1.0, maxf(a.x, a.y))
			image.set_pixel(x, y, Color(1, 1, 1, clampf(rays + core, 0.0, 1.0) * edge))
	return image
