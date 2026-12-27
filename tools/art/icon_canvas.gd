extends RefCounted
## Tiny supersampled vector painter shared by the offline icon builders (build_ingredient_icons.gd,
## build_pastry_icons.gd). Everything is a polygon in a 128 x 128 unit space, filled with an even-odd scanline at
## SUPERSAMPLE x, then scaled down for smooth edges. Not used at runtime.

const OUTLINE := Color(0.24, 0.14, 0.09)

var size: int
var ss: int
var image: Image


func _init(px: int = 128, supersample: int = 4) -> void:
	size = px
	ss = supersample
	image = Image.create(px * ss, px * ss, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))


## Fills a polygon; a positive `outline` first draws the polygon grown by that many units in `outline_col`.
func fill(pts: PackedVector2Array, col: Color, outline: float = 0.0, outline_col: Color = OUTLINE) -> void:
	if outline > 0.0:
		for grown: PackedVector2Array in Geometry2D.offset_polygon(pts, outline, Geometry2D.JOIN_ROUND):
			if not Geometry2D.is_polygon_clockwise(grown):
				_raster(grown, outline_col)
	_raster(pts, col)


## Fills only the part of `pts` that lies inside `clip`.
func fill_clip(pts: PackedVector2Array, col: Color, clip: PackedVector2Array) -> void:
	for part: PackedVector2Array in Geometry2D.intersect_polygons(pts, clip):
		if not Geometry2D.is_polygon_clockwise(part):
			_raster(part, col)


func finish() -> Image:
	image.resize(size, size, Image.INTERPOLATE_LANCZOS)
	image.fix_alpha_edges()
	return image


## A sheet ghost [param height] units tall centred on [param c]: a round head, straight sides and a wavy hem.
static func ghost(c: Vector2, height: float) -> PackedVector2Array:
	var k: float = height / 100.0
	var pts := PackedVector2Array()
	for i: int in 25:
		var a: float = PI + PI * i / 24.0
		pts.append(Vector2(cos(a), sin(a)) * 36.0 + Vector2(0, -14))
	for p: Vector2 in [Vector2(38, 50), Vector2(25, 38), Vector2(13, 50), Vector2(0, 38), Vector2(-13, 50), Vector2(-25, 38),
			Vector2(-38, 50)]:
		pts.append(p)
	for i: int in pts.size():
		pts[i] = c + pts[i] * k
	return pts


## Makes every pixel of [param img] either clear or exactly one of [param colours] (the palette rule: no blended edges).
static func snap(img: Image, colours: Array[Color]) -> void:
	for y: int in img.get_height():
		for x: int in img.get_width():
			var pixel: Color = img.get_pixel(x, y)
			if pixel.a < 0.5:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue
			var best: Color = colours[0]
			var best_distance: float = INF
			for colour: Color in colours:
				var d: float = Vector3(pixel.r - colour.r, pixel.g - colour.g, pixel.b - colour.b).length_squared()
				if d < best_distance:
					best_distance = d
					best = colour
			img.set_pixel(x, y, best)


static func union(a: PackedVector2Array, b: PackedVector2Array) -> PackedVector2Array:
	return Geometry2D.merge_polygons(a, b)[0]


static func ellipse(c: Vector2, r: Vector2, rot: float = 0.0, n: int = 96) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var a: float = TAU * i / n
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y).rotated(rot))
	return pts


static func circle(c: Vector2, r: float) -> PackedVector2Array:
	return ellipse(c, Vector2(r, r))


static func rrect(rect: Rect2, rad: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	rad = minf(rad, minf(rect.size.x, rect.size.y) * 0.5)
	var corners: Array[Vector2] = [
		rect.position + Vector2(rect.size.x - rad, rad),
		rect.position + Vector2(rect.size.x - rad, rect.size.y - rad),
		rect.position + Vector2(rad, rect.size.y - rad),
		rect.position + Vector2(rad, rad),
	]
	for k in 4:
		for i in 13:
			var a: float = -PI / 2.0 + k * PI / 2.0 + (PI / 2.0) * i / 12.0
			pts.append(corners[k] + Vector2.from_angle(a) * rad)
	return pts


static func capsule(a: Vector2, b: Vector2, width: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var r: float = width * 0.5
	var d: float = (b - a).angle()
	for i in 17:
		pts.append(b + Vector2.from_angle(d - PI / 2.0 + PI * i / 16.0) * r)
	for i in 17:
		pts.append(a + Vector2.from_angle(d + PI / 2.0 + PI * i / 16.0) * r)
	return pts


static func star(c: Vector2, r_out: float, r_in: float, points: int = 5, rot: float = -PI / 2.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in points * 2:
		var r: float = r_out if i % 2 == 0 else r_in
		pts.append(c + Vector2.from_angle(rot + PI * i / points) * r)
	return pts


## A thick open curve through `ctrl` (Catmull-style smoothing is not needed: pass dense points).
static func polyline_band(points: PackedVector2Array, width: float) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for i in points.size() - 1:
		out.append(capsule(points[i], points[i + 1], width))
	return out


## Isometric box faces: top diamond centre `c`, half width `w`, half diamond height `t`, side height `v`.
## Returns [top, left, right].
static func iso_box(c: Vector2, w: float, t: float, v: float) -> Array[PackedVector2Array]:
	return [
		PackedVector2Array([c + Vector2(0, -t), c + Vector2(w, 0), c + Vector2(0, t), c + Vector2(-w, 0)]),
		PackedVector2Array([c + Vector2(-w, 0), c + Vector2(0, t), c + Vector2(0, t + v), c + Vector2(-w, v)]),
		PackedVector2Array([c + Vector2(w, 0), c + Vector2(0, t), c + Vector2(0, t + v), c + Vector2(w, v)]),
	]


func _raster(pts: PackedVector2Array, col: Color) -> void:
	var n: int = pts.size()
	if n < 3:
		return
	var limit: int = size * ss
	var min_y: float = INF
	var max_y: float = -INF
	for p: Vector2 in pts:
		min_y = minf(min_y, p.y)
		max_y = maxf(max_y, p.y)
	var y0: int = maxi(0, int(floor(min_y * ss - 0.5)))
	var y1: int = mini(limit - 1, int(ceil(max_y * ss - 0.5)))
	for py in range(y0, y1 + 1):
		var y: float = py + 0.5
		var xs: Array[float] = []
		for i in n:
			var a: Vector2 = pts[i] * ss
			var b: Vector2 = pts[(i + 1) % n] * ss
			if (a.y <= y and b.y > y) or (b.y <= y and a.y > y):
				xs.append(a.x + (y - a.y) / (b.y - a.y) * (b.x - a.x))
		xs.sort()
		for k in range(0, xs.size() - 1, 2):
			var xa: int = maxi(0, int(ceil(xs[k] - 0.5)))
			var xb: int = mini(limit, int(ceil(xs[k + 1] - 0.5)))
			if xb <= xa:
				continue
			if col.a >= 0.999:
				image.fill_rect(Rect2i(xa, py, xb - xa, 1), col)
			else:
				for x in range(xa, xb):
					image.set_pixel(x, py, image.get_pixel(x, py).blend(col))
