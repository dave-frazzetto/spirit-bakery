class_name PlaceholderPainter
extends RefCounted
## Draws the placeholder art of the explorable dungeon (SDD 14) into Images:
## rectangles with eyes, a line-drawn witch hat, a few lines for props.
## Node-free helpers; [PlaceholderBillboard] turns the Image into a sprite.

## Extra lines drawn on top of the block.
enum Decoration { NONE, WITCH_HAT, BERRIES, TREE, BARREL_HOOPS, FLAMES, BUBBLES, BLOOD, TEA, PASTRIES, BANDAGE, CHAIN }

const HAT_COLOR := Color(0.16, 0.08, 0.22)
const HAT_BAND := Color(0.85, 0.65, 0.2)


## A block of [param body_px] pixels with optional eyes and decoration. When
## [param decoration] is WITCH_HAT the image is taller: the hat sits above the body.
static func paint(body_px: Vector2i, color: Color, eyes: bool, decoration: Decoration) -> Image:
	var hat_px: int = int(body_px.y * 0.6) if decoration == Decoration.WITCH_HAT else 0
	var w: int = maxi(body_px.x, 8)
	var h: int = maxi(body_px.y, 8) + hat_px
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var body := Rect2i(0, hat_px, w, h - hat_px)
	if decoration == Decoration.TREE:
		_paint_tree(img, body, color)
	else:
		img.fill_rect(body, color)
		_outline(img, body, color.darkened(0.55), 3)
	if eyes:
		_paint_eyes(img, body)
	match decoration:
		Decoration.WITCH_HAT:
			_paint_hat(img, w, hat_px)
		Decoration.BERRIES:
			var rng := RandomNumberGenerator.new()
			rng.seed = 7
			for i: int in 9:
				var c := Vector2i(rng.randi_range(8, w - 9), rng.randi_range(body.position.y + 8, h - 10))
				_disc(img, c, 4, Color(0.85, 0.15, 0.3))
		Decoration.BARREL_HOOPS:
			for f: float in [0.22, 0.5, 0.78]:
				var y: int = body.position.y + int(body.size.y * f)
				img.fill_rect(Rect2i(0, y - 2, w, 4), color.darkened(0.6))
		Decoration.FLAMES:
			var cx: int = w / 2
			_triangle(img, Vector2i(cx - w / 3, h - 4), Vector2i(cx + w / 3, h - 4), Vector2i(cx, body.position.y + 6),
					Color(1.0, 0.55, 0.1))
			_triangle(img, Vector2i(cx - w / 6, h - 4), Vector2i(cx + w / 6, h - 4), Vector2i(cx, body.position.y + body.size.y / 3),
					Color(1.0, 0.9, 0.3))
		Decoration.BUBBLES:
			var rng := RandomNumberGenerator.new()
			rng.seed = 11
			for i: int in 6:
				var c := Vector2i(rng.randi_range(10, w - 11), rng.randi_range(body.position.y + 6, body.position.y + body.size.y / 3))
				_circle(img, c, rng.randi_range(3, 7), Color(0.765, 0.608, 0.941), 2)
		Decoration.BLOOD:
			var rng := RandomNumberGenerator.new()
			rng.seed = 3
			for i: int in 5:
				var x: int = rng.randi_range(6, w - 7)
				var length: int = rng.randi_range(body.size.y / 4, body.size.y * 3 / 4)
				img.fill_rect(Rect2i(x, body.position.y + 3, 3, length), Color(0.6, 0.0, 0.05))
				_disc(img, Vector2i(x + 1, body.position.y + 3 + length), 3, Color(0.6, 0.0, 0.05))
		Decoration.TEA:
			img.fill_rect(Rect2i(w / 4, body.position.y + body.size.y / 3, w / 2, body.size.y / 2), Color(0.95, 0.95, 0.9))
			_circle(img, Vector2i(w * 3 / 4 + 3, body.position.y + body.size.y / 2), 5, Color(0.95, 0.95, 0.9), 3)
			img.fill_rect(Rect2i(w / 4 + 3, body.position.y + body.size.y / 3 + 3, w / 2 - 6, 5), Color(0.55, 0.3, 0.1))
		Decoration.PASTRIES:
			for i: int in 3:
				_disc(img, Vector2i(w / 4 + i * w / 4, body.position.y + body.size.y / 2), w / 9, Color(0.95, 0.75, 0.4))
		Decoration.BANDAGE:
			_paint_bandage(img, body)
		Decoration.CHAIN:
			_paint_chain(img, body, color)
	return img


## A pentagram (circle and five-pointed star) on a transparent square image.
static func paint_pentagram(size_px: int, color: Color) -> Image:
	var img := Image.create_empty(size_px, size_px, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := Vector2(size_px, size_px) * 0.5
	var r: float = size_px * 0.46
	_circle(img, Vector2i(c), int(r), color, 5)
	_circle(img, Vector2i(c), int(r * 0.88), color, 2)
	var points: Array[Vector2] = []
	for i: int in 5:
		var a: float = -PI / 2.0 + TAU * i / 5.0
		points.append(c + Vector2(cos(a), sin(a)) * r * 0.86)
	for i: int in 5:
		_line(img, points[i], points[(i + 2) % 5], color, 4)
	return img


static func _paint_tree(img: Image, body: Rect2i, color: Color) -> void:
	var trunk := Rect2i(body.position.x + body.size.x * 2 / 5, body.position.y + body.size.y * 3 / 5,
			body.size.x / 5, body.size.y * 2 / 5)
	img.fill_rect(trunk, Color(0.4, 0.25, 0.12))
	var crown := Rect2i(body.position.x, body.position.y, body.size.x, body.size.y * 3 / 5)
	img.fill_rect(crown, color)
	_outline(img, crown, color.darkened(0.55), 3)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i: int in 6:
		var p := Vector2i(rng.randi_range(8, crown.size.x - 9), rng.randi_range(crown.position.y + 8, crown.end.y - 8))
		_disc(img, p, 4, Color(1.0, 0.55, 0.15))


## A dirty bandage wound around the eyes (blind spirit), its loose end hanging down one side, and blood
## seeping from under it.
static func _paint_bandage(img: Image, body: Rect2i) -> void:
	var cloth := Color(0.9, 0.86, 0.74)
	var y: int = body.position.y + body.size.y / 5
	var band: int = maxi(body.size.y / 7, 6)
	img.fill_rect(Rect2i(body.position.x, y, body.size.x, band), cloth)
	for i: int in 6:
		var x: int = body.position.x + (i + 1) * body.size.x / 7
		_line(img, Vector2(x - band / 2, y), Vector2(x + band / 2, y + band), cloth.darkened(0.3), 2)
	img.fill_rect(Rect2i(body.position.x + body.size.x * 3 / 4, y + band, band / 2, body.size.y / 4), cloth)
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	for i: int in 4:
		var x: int = rng.randi_range(body.position.x + 8, body.end.x - 9)
		var length: int = rng.randi_range(body.size.y / 8, body.size.y / 3)
		img.fill_rect(Rect2i(x, y + band, 3, length), Color(0.6, 0.0, 0.05))
		_disc(img, Vector2i(x + 1, y + band + length), 3, Color(0.6, 0.0, 0.05))


## A vertical chain: the block itself is not drawn, only oval links down its middle.
static func _paint_chain(img: Image, body: Rect2i, color: Color) -> void:
	img.fill_rect(body, Color(0, 0, 0, 0))
	var link_w: int = maxi(body.size.x * 2 / 3, 6)
	var link_h: int = maxi(link_w * 3 / 2, 10)
	var cx: int = body.position.x + body.size.x / 2
	var y: int = body.position.y
	var flat: bool = false
	while y < body.end.y:
		if flat:
			img.fill_rect(Rect2i(cx - 2, y, 4, link_h), color.darkened(0.2))
		else:
			_ellipse(img, Vector2i(cx, y + link_h / 2), Vector2i(link_w / 2, link_h / 2), color, 3)
		y += link_h * 3 / 4
		flat = not flat


static func _ellipse(img: Image, c: Vector2i, r: Vector2i, color: Color, width: int) -> void:
	var steps: int = maxi(int(TAU * maxi(r.x, r.y)), 12)
	for i: int in steps:
		var a: float = TAU * i / steps
		_disc(img, c + Vector2i(roundi(cos(a) * r.x), roundi(sin(a) * r.y)), width / 2, color)


static func _paint_eyes(img: Image, body: Rect2i) -> void:
	var eye: int = maxi(body.size.x / 6, 4)
	var y: int = body.position.y + body.size.y / 4
	for cx: int in [body.position.x + body.size.x / 3, body.position.x + body.size.x * 2 / 3]:
		img.fill_rect(Rect2i(cx - eye / 2, y - eye / 2, eye, eye), Color.WHITE)
		var pupil: int = maxi(eye / 2, 2)
		img.fill_rect(Rect2i(cx - pupil / 2, y - pupil / 2 + 1, pupil, pupil), Color.BLACK)


static func _paint_hat(img: Image, w: int, hat_px: int) -> void:
	var brim_y: int = hat_px + 2
	var tip := Vector2(w * 0.62, 2)
	var left := Vector2(w * 0.22, brim_y)
	var right := Vector2(w * 0.78, brim_y)
	_triangle(img, Vector2i(left), Vector2i(right), Vector2i(tip), HAT_COLOR)
	_line(img, left, tip, HAT_COLOR.lightened(0.35), 3)
	_line(img, right, tip, HAT_COLOR.lightened(0.35), 3)
	img.fill_rect(Rect2i(0, brim_y - 3, w, 6), HAT_COLOR)
	img.fill_rect(Rect2i(int(w * 0.25), brim_y - 9, int(w * 0.5), 5), HAT_BAND)


static func _outline(img: Image, rect: Rect2i, color: Color, width: int) -> void:
	img.fill_rect(Rect2i(rect.position.x, rect.position.y, rect.size.x, width), color)
	img.fill_rect(Rect2i(rect.position.x, rect.end.y - width, rect.size.x, width), color)
	img.fill_rect(Rect2i(rect.position.x, rect.position.y, width, rect.size.y), color)
	img.fill_rect(Rect2i(rect.end.x - width, rect.position.y, width, rect.size.y), color)


static func _line(img: Image, a: Vector2, b: Vector2, color: Color, width: int) -> void:
	var steps: int = int(maxf(absf(b.x - a.x), absf(b.y - a.y))) + 1
	for i: int in steps + 1:
		var p: Vector2 = a.lerp(b, float(i) / float(steps))
		_disc(img, Vector2i(p), width / 2, color)


static func _disc(img: Image, c: Vector2i, r: int, color: Color) -> void:
	for y: int in range(c.y - r, c.y + r + 1):
		for x: int in range(c.x - r, c.x + r + 1):
			if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
				if (x - c.x) * (x - c.x) + (y - c.y) * (y - c.y) <= r * r:
					img.set_pixel(x, y, color)


static func _circle(img: Image, c: Vector2i, r: int, color: Color, width: int) -> void:
	var steps: int = maxi(int(TAU * r), 12)
	for i: int in steps:
		var a: float = TAU * i / steps
		_disc(img, c + Vector2i(roundi(cos(a) * r), roundi(sin(a) * r)), width / 2, color)


static func _triangle(img: Image, a: Vector2i, b: Vector2i, c: Vector2i, color: Color) -> void:
	var min_y: int = clampi(mini(a.y, mini(b.y, c.y)), 0, img.get_height() - 1)
	var max_y: int = clampi(maxi(a.y, maxi(b.y, c.y)), 0, img.get_height() - 1)
	var min_x: int = clampi(mini(a.x, mini(b.x, c.x)), 0, img.get_width() - 1)
	var max_x: int = clampi(maxi(a.x, maxi(b.x, c.x)), 0, img.get_width() - 1)
	for y: int in range(min_y, max_y + 1):
		for x: int in range(min_x, max_x + 1):
			var p := Vector2(x, y)
			var d1: float = _edge(p, Vector2(a), Vector2(b))
			var d2: float = _edge(p, Vector2(b), Vector2(c))
			var d3: float = _edge(p, Vector2(c), Vector2(a))
			var has_neg: bool = d1 < 0 or d2 < 0 or d3 < 0
			var has_pos: bool = d1 > 0 or d2 > 0 or d3 > 0
			if not (has_neg and has_pos):
				img.set_pixel(x, y, color)


static func _edge(p: Vector2, a: Vector2, b: Vector2) -> float:
	return (p.x - b.x) * (a.y - b.y) - (a.x - b.x) * (p.y - b.y)
