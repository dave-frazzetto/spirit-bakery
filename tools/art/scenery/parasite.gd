extends RefCounted
## The parasite on a finished scenery drawing: a layer of its own over the clean picture (never blended with it), in Parasite
## red with its own dark red outline. LIGHT is a few veins and one small growth; HEAVY is a red skin over a good part, thick
## growths with feelers and, where the largest has room for it, the parasite's one eye (parasite_eye.gd: copied, never redrawn). Seeded: the same piece and seed give the same picture.
## The red stays off clear pixels (only growths reach a little out of the outline), off the hollow dark insides, off vivid
## pixels (a flame, an open gate) and off the edges where a piece goes on into another one.

const Canvas := preload("res://tools/art/scenery/scenery_canvas.gd")
const ParasiteEye := preload("res://tools/art/scenery/parasite_eye.gd")
const LIGHT := 1
const HEAVY := 2
const RED := "Parasite red"
const EDGE := "Parasite red dark"
## Ramps the red never covers, unless Options.over_vivid.
const VIVID: PackedStringArray = ["Moonlight yellow", "Obi blue", "Green", "Link pink"]
## How far a growth may reach out of the clean outline, in pixels: light, heavy.
const REACH: Array[int] = [2, 5]
## The red's distance from an edge where the piece goes on.
const JOIN_MARGIN := 3
## The most a vein turns in one step, in radians.
const VEIN_TURN := 0.55
## The red round an eye, sideways and up and down, in pixels: a growth that carries one is at least this much larger.
const EYE_RIM := Vector2(2.6, 1.8)
## A growth of at least this radius takes the medium eye, a smaller one the small eye.
const MEDIUM_FROM := 6.0
## How many pixels farther from its best place an eyed growth may move, to lie wholly on the piece instead of beside it.
const OFF_PIECE := 14.0

## BY_SIZE: small or medium by the growth's radius. An eye that finds no room becomes a smaller one, or none.
enum Eye { BY_SIZE, SMALL, MEDIUM, LARGE, NEVER }
## What the growth round an eye looks like, so no two neighbours wear the same badge: a heap of lumps, a lump that drips, one
## with a root crawling out of it, one or two uneven horns, a flat mass creeping sideways. BY_SEED: the piece's seed picks.
enum Shape { BY_SEED, HEAP, DRIPS, ROOT, HORNS, CREEP }


## What a builder may ask for; the defaults suit most pieces.
class Options:
	## Another number, another picture.
	var seed_value: int = 0
	## Of the heavy drawing.
	var eye: Eye = Eye.BY_SIZE
	## Of the growth that carries the eye.
	var shape: Shape = Shape.BY_SEED
	## Share of the piece under the red skin of the heavy drawing.
	var cover: float = 0.5
	## Where the largest growth sits (heavy, then light); empty = the kit finds a place.
	var heavy_at := Vector2.INF
	var light_at := Vector2.INF
	## How many smaller growths the heavy drawing has; -1 = by the piece's size.
	var growths: int = -1
	## The largest growth's size against what the kit would take.
	var growth_scale: float = 1.0
	## Places with no red at all, in pixels.
	var keep_clear: Array[Rect2] = []
	## The piece ends inside its canvas: no side goes on into another piece, so no side is left without red, and the
	## growths stay wholly on the canvas instead of being cut off square at its border.
	var whole: bool = false
	## For a piece that is vivid itself (the golden bell).
	var over_vivid: bool = false

	## The defaults with another [member shape]; [param picture] is the seed.
	static func shaped(as_shape: Shape, picture: int = 0) -> Options:
		var options := Options.new()
		options.shape = as_shape
		options.seed_value = picture
		return options


var _clean: Image
var _size: Vector2i
var _options: Options
var _canvas: Canvas
var _rng: RandomNumberGenerator
var _shades: Dictionary[int, Dictionary]
## Where red may lie, and how many pixels each of those is from the end of it.
var _flesh: PackedByteArray
var _depth: PackedInt32Array
## Where there is no red at all, not even a growth.
var _barred: PackedByteArray


## The red layer for [param clean], as large as it.
func paint(clean: Canvas, level: int, options: Options = Options.new()) -> Image:
	_clean = clean.image
	_size = clean.size
	_options = options
	_canvas = Canvas.new(_size, hash([clean.rng.seed, options.seed_value, level]))
	_canvas.grounded = clean.grounded and not clean.repeat_y
	_rng = _canvas.rng
	_shades = Canvas.ArtPalette.new().shades()
	_read(clean)
	if Canvas.area(_flesh) == 0:
		return _canvas.image
	var place: Vector2 = options.light_at if level == LIGHT else options.heavy_at
	var radius: float = clampf(sqrt(Canvas.area(_flesh)) * (0.12 if level == LIGHT else 0.19), 1.8,
			3.6 if level == LIGHT else 8.0) * options.growth_scale
	if place == Vector2.INF:
		place = _find_place(radius, [])
	if level == LIGHT:
		_paint_light(place, radius)
	else:
		_paint_heavy(place, radius)
	_trim(level)
	return _canvas.image


func _paint_light(place: Vector2, radius: float) -> void:
	var start: float = _rng.randf() * TAU
	for i: int in 4:
		_vein(place, start + TAU * i / 4.0 + _rng.randf_range(-0.5, 0.5), roundi(sqrt(Canvas.area(_flesh)) * _rng.randf_range(0.45, 0.85)))
	_growth(place, radius, _rng.randi_range(0, 1))


func _paint_heavy(wanted: Vector2, radius: float) -> void:
	var place: Vector2 = wanted
	var eye: int = _eye_size(radius)
	while eye >= 0:
		var at: Vector2 = _place_for_eye(wanted, eye)
		if at != Vector2.INF:
			place = at
			break
		eye -= 1
	var places: Array[Vector2] = [place]
	var count: int = _options.growths if _options.growths >= 0 else clampi(Canvas.area(_flesh) / 260, 1, 4)
	for i: int in count:
		places.append(_find_place(radius * 0.6, places))
	var skin: PackedByteArray = _skin(places)
	for i: int in 3 + count:
		var from: Vector2 = places[i % places.size()]
		_vein(from, _rng.randf() * TAU, roundi(sqrt(Canvas.area(_flesh)) * _rng.randf_range(0.7, 1.2)))
	_paint_skin(skin)
	for i: int in range(places.size() - 1, 0, -1):
		_growth(places[i], radius * _rng.randf_range(0.36, 0.55), _rng.randi_range(0, 2 if eye < 0 else 1))
	if eye < 0:
		_growth(place, radius, 3)
	else:
		_eyed_growth(place, radius, eye)


## The size of eye the largest growth would like (an index of [constant ParasiteEye.SIZES]), -1 for none.
func _eye_size(radius: float) -> int:
	match _options.eye:
		Eye.NEVER:
			return -1
		Eye.BY_SIZE:
			return 1 if radius >= MEDIUM_FROM else 0
	return _options.eye - Eye.SMALL


## The place closest to [param wanted] where a growth with an eye of this size stays whole, on the canvas and off every
## place without red; INF without one.
func _place_for_eye(wanted: Vector2, eye: int) -> Vector2:
	var radii: Vector2 = _eyed_radii(eye) + Vector2.ONE
	var allowed: PackedByteArray = Canvas.cut(_canvas.grow(_flesh, REACH[HEAVY - 1]), _barred)
	var best := Vector2.INF
	var best_score: float = INF
	for y: int in range(ceili(radii.y), _size.y - ceili(radii.y)):
		for x: int in range(ceili(radii.x), _size.x - ceili(radii.x)):
			if _flesh[y * _size.x + x] == 0:
				continue
			var middle := Vector2(x, y) + Vector2.ONE * 0.5
			var under: PackedByteArray = _canvas.ellipse(middle, radii)
			if Canvas.area(Canvas.cut(under, allowed)) > 0:
				continue
			var beside: float = float(Canvas.area(Canvas.cut(under, _flesh))) / Canvas.area(under)
			var score: float = middle.distance_to(wanted) + beside * OFF_PIECE
			if score < best_score:
				best_score = score
				best = middle
	return best


## Half the width and height of the smallest growth that carries an eye of this size.
static func _eyed_radii(eye: int) -> Vector2:
	return Vector2.ONE * ParasiteEye.SIZES[eye] * 0.5 + EYE_RIM


## Sorts the clean drawing's pixels into flesh and the rest, and measures the flesh.
func _read(clean: Canvas) -> void:
	var body: PackedByteArray = _canvas.nothing()
	var black: PackedByteArray = _canvas.nothing()
	_barred = _canvas.nothing()
	for i: int in body.size():
		var pixel: Color = _clean.get_pixel(i % _size.x, i / _size.x)
		if pixel.a8 < 255:
			continue
		var known: Dictionary = _shades.get(pixel.to_rgba32() >> 8, {})
		body[i] = 1
		black[i] = 1 if known.get("ramp", "") == "Neutral" and known.get("shade", -1) == 0 else 0
		_barred[i] = 1 if known.get("ramp", "") in VIVID and not _options.over_vivid else 0
	# A dark patch thicker than an outline is a hollow.
	var hollow: PackedByteArray = _canvas.grow(_canvas.shrink(black), 1)
	for area: Rect2 in _options.keep_clear:
		_barred = Canvas.join(_barred, _canvas.rect(area))
	if not _options.whole:
		_bar_joins(clean, body, black)
	_flesh = Canvas.cut(Canvas.cut(body, hollow), _barred)
	_depth.resize(_flesh.size())
	_depth.fill(0)
	var rest: PackedByteArray = Canvas.cut(_flesh, black)
	while Canvas.area(rest) > 0:
		for i: int in rest.size():
			_depth[i] += rest[i]
		rest = _canvas.shrink(rest)


## A side where the drawing is cut off without an outline goes on into the next piece, infected or not: no red there.
func _bar_joins(clean: Canvas, body: PackedByteArray, black: PackedByteArray) -> void:
	var w: int = _size.x
	var h: int = _size.y
	var open: Array[bool] = [clean.repeat_x, clean.repeat_x, clean.repeat_y, clean.repeat_y]
	for y: int in h:
		open[0] = open[0] or (body[y * w] == 1 and black[y * w] == 0)
		open[1] = open[1] or (body[y * w + w - 1] == 1 and black[y * w + w - 1] == 0)
	for x: int in w:
		open[2] = open[2] or (body[x] == 1 and black[x] == 0)
	for i: int in _barred.size():
		var x: int = i % w
		var y: int = i / w
		if (open[0] and x < JOIN_MARGIN) or (open[1] and x >= w - JOIN_MARGIN) or (open[2] and y < JOIN_MARGIN) \
				or (open[3] and y >= h - JOIN_MARGIN):
			_barred[i] = 1
	# Growths never hang under the foot of a piece.
	var foot: int = body.rfind(1) / w
	for i: int in range((foot + 1) * w, _barred.size()):
		_barred[i] = 1


## A place for a growth: where the piece is thick enough to carry it, away from [param taken], rather high than low.
func _find_place(radius: float, taken: Array[Vector2]) -> Vector2:
	var best := Vector2(_size) * 0.5
	var best_score: float = -INF
	var thickest: int = 0
	for depth: int in _depth:
		thickest = maxi(thickest, depth)
	for i: int in _flesh.size():
		# Never on something thin, unless all of the piece is.
		if _depth[i] < mini(roundi(radius * 0.8), thickest) or _depth[i] == 0:
			continue
		var at := Vector2(i % _size.x, i / _size.x)
		var score: float = -maxf(radius * 1.1 - _depth[i], 0.0) * 2.0 + _rng.randf() * 2.0 - at.y / _size.y * 3.0
		for other: Vector2 in taken:
			score += minf(at.distance_to(other), maxi(_size.x, _size.y) * 0.4) * 0.35
		if score > best_score:
			best_score = score
			best = at
	return best


## The part of the piece under the red skin: spreads from [param places] with a ragged edge, runs down in drips.
func _skin(places: Array[Vector2]) -> PackedByteArray:
	var noise := FastNoiseLite.new()
	noise.seed = _rng.randi()
	noise.frequency = 0.13
	var order: Array[Vector2] = []
	for i: int in _flesh.size():
		if _flesh[i] == 0:
			continue
		var at := Vector2(i % _size.x, i / _size.x)
		var near: float = INF
		for k: int in places.size():
			near = minf(near, at.distance_to(places[k]) * (1.0 if k == 0 else 1.35))
		order.append(Vector2(near * (1.0 + 0.7 * noise.get_noise_2dv(at)), i))
	order.sort()
	var skin: PackedByteArray = _canvas.nothing()
	for i: int in roundi(order.size() * _options.cover):
		skin[int(order[i].y)] = 1
	# No crumbs and pinholes.
	skin = Canvas.overlap(_canvas.grow(_canvas.shrink(skin)), _flesh)
	for x: int in range(1, _size.x - 1):
		if _rng.randf() > 0.3:
			continue
		for y: int in range(_size.y - 2, 0, -1):
			if skin[y * _size.x + x] == 1:
				for down: int in range(1, _rng.randi_range(2, 5)):
					var at: int = (y + down) * _size.x + x
					if at >= skin.size() or _flesh[at] == 0:
						break
					skin[at] = 1
				break
	return skin


## The skin keeps the drawing's own lines and shades, one shade darker, so the piece still reads under it.
func _paint_skin(skin: PackedByteArray) -> void:
	var rim: PackedByteArray = Canvas.overlap(skin, _canvas.grow(Canvas.cut(_flesh, skin)))
	for i: int in skin.size():
		if skin[i] == 0:
			continue
		var x: int = i % _size.x
		var y: int = i / _size.x
		var known: Dictionary = _shades.get(_clean.get_pixel(x, y).to_rgba32() >> 8, {})
		if known.get("ramp", "") == "Neutral" and known.get("shade", -1) == 0:
			_canvas.image.set_pixel(x, y, Color.TRANSPARENT)
			continue
		var shade: int = 0 if rim[i] == 1 else clampi(int(known.get("shade", 2)) - 1, 0, 2)
		_canvas.dot(x, y, "%s %s" % [RED, Canvas.ArtPalette.SHADES[shade]])


## A winding vein along the piece: two pixels thick at first, then one, brighter in places.
func _vein(from: Vector2, heading: float, length: int) -> void:
	var at: Vector2 = from
	var bright: int = _rng.randi_range(2, 5)
	for i: int in length:
		var best: float = heading
		var best_score: float = -INF
		for turn: int in 5:
			var way: float = heading + (turn - 2) * VEIN_TURN * 0.5 + _rng.randf_range(-0.15, 0.15)
			var ahead: Vector2 = at + Vector2.from_angle(way) * 2.0
			var score: float = minf(_depth_at(ahead), 2) * 1.5 + _rng.randf() - absf(turn - 2) * 0.35
			if score > best_score:
				best_score = score
				best = way
		heading = best
		at += Vector2.from_angle(heading)
		if _depth_at(at) == 0 and _depth_at(at + Vector2.from_angle(heading)) == 0:
			return
		var x: int = floori(at.x)
		var y: int = floori(at.y)
		if i < length * 0.45:
			_canvas.dot(x, y + 1, EDGE, _flesh)
		_canvas.dot(x, y, "%s %s" % [RED, "base" if (i / bright) % 3 == 1 and i < length * 0.7 else "shadow"], _flesh)


func _depth_at(at: Vector2) -> int:
	var x: int = floori(at.x)
	var y: int = floori(at.y)
	return _depth[y * _size.x + x] if x >= 0 and y >= 0 and x < _size.x and y < _size.y else 0


## A swollen lump with [param feelers] curved horns behind it, as on the growths of the boss room.
func _growth(at: Vector2, radius: float, feelers: int) -> void:
	var radii := Vector2(radius * 1.2, radius * 0.8)
	var margin := Vector2.ONE * (radius * 0.6 + 1.0)
	if _options.whole:
		# The lump reaches this far from its middle.
		margin = Vector2(radius * 1.2, radius * 0.8) + Vector2.ONE * 2.0
	var middle: Vector2 = at.clamp(margin, Vector2(_size) - margin)
	var spread: float = 0.0 if feelers == 1 else 1.7
	for i: int in feelers:
		var side: float = 0.0 if feelers == 1 else lerpf(-1.0, 1.0, float(i) / (feelers - 1))
		if feelers == 1:
			side = _rng.randf_range(-0.6, 0.6)
			spread = 1.0
		var way: Vector2 = Vector2.UP.rotated(side * spread * 0.62)
		var root: Vector2 = middle + way * radius * 0.55
		var elbow: Vector2 = root + way * radius * 0.8 + Vector2(side * radius * 0.3, 0)
		var tip: Vector2 = elbow + Vector2(-side * 0.35, -1.0).normalized() * radius * _rng.randf_range(0.6, 1.0)
		tip = tip.clamp(Vector2(1.5, 1.5), Vector2(_size) - Vector2(1.5, 1.5))
		_canvas.form(_canvas.limb([root, elbow, tip], [maxf(radius * 0.27, 1.0), maxf(radius * 0.23, 0.9), 0.6]), RED, 1,
				1, 0, EDGE)
	var lump: PackedByteArray = _canvas.blob(middle, radii, 0.06, 3)
	_canvas.form(lump, RED, 1 if radius < 5.0 else 2, 1 if radius < 3.0 else 2 if radius < 5.0 else 3, 0, EDGE)


## The growth that carries an eye, whose middle is [param middle]: a lopsided mass, swollen to one side, so the eye sits off
## its middle but always has red all round it. What else hangs on it: [enum Shape].
func _eyed_growth(middle: Vector2, lump_radius: float, eye: int) -> void:
	var socket: Vector2 = _eyed_radii(eye)
	var size: float = maxf(lump_radius, socket.y)
	var shape: Shape = _options.shape
	if shape == Shape.BY_SEED:
		shape = _rng.randi_range(Shape.HEAP, Shape.CREEP) as Shape
	# Where red may lie, but for the border of the canvas, so everything ends in its own outline.
	var room: PackedByteArray = Canvas.overlap(Canvas.cut(_canvas.grow(_flesh, REACH[HEAVY - 1] - 1), _barred),
			_canvas.rect(Rect2(Vector2.ONE, Vector2(_size) - Vector2.ONE * 2.0)))
	var side: Vector2 = _way_out(middle, socket.x, room)
	var swelling: Vector2 = middle + side * socket * 0.8
	var mass: PackedByteArray = Canvas.join(_canvas.blob(middle, socket, 0.04, 3),
			_canvas.blob(swelling, Vector2(_rng.randf_range(0.75, 1.0), _rng.randf_range(0.6, 0.8)) * size, 0.12, 4))
	match shape:
		Shape.HEAP:
			var other: Vector2 = _way_out(middle, socket.x, room, side)
			_lump(_canvas.blob(middle + other * socket * 0.95, Vector2(0.7, 0.55) * size, 0.12, 3), room, -1)
			_lump(_canvas.blob(swelling + side.orthogonal() * size * 0.7, Vector2(0.5, 0.45) * size, 0.1, 3), room, 0)
		Shape.DRIPS:
			var count: int = 2 if eye == 0 else 3
			var left: float = minf(middle.x - socket.x * 0.5, swelling.x - size * 0.4)
			var right: float = maxf(middle.x + socket.x * 0.5, swelling.x + size * 0.4)
			for i: int in count:
				var x: float = lerpf(left, right, (i + _rng.randf_range(0.2, 0.8)) / count)
				var top: float = middle.y + socket.y * 0.6
				var foot: float = middle.y + socket.y + size * _rng.randf_range(0.35, 1.3)
				mass = Canvas.join(mass, _canvas.limb([Vector2(x, top), Vector2(x, foot)], [1.7, 0.8]))
				mass = Canvas.join(mass, _canvas.ellipse(Vector2(x, foot), Vector2(1.2, 1.5)))
		Shape.ROOT:
			var path: PackedVector2Array = _free_root(swelling, side, size, room)
			_lump(_canvas.limb(path, [size * 0.36, size * 0.3, size * 0.22, 0.8]), room, 0)
		Shape.HORNS:
			var lean: float = signf(side.x) if absf(side.x) > 0.2 else (1.0 if _rng.randf() < 0.5 else -1.0)
			for i: int in 1 if eye == 0 else 2:
				var root: Vector2 = middle + Vector2(lean * socket.x * (0.75 if i == 0 else 0.1), -socket.y * 0.6)
				var long: float = size * (1.15 if i == 0 else 0.7)
				_lump(_canvas.limb([root, root + Vector2(lean * 0.45, -0.55) * long, root + Vector2(lean * 0.3, -1.1) * long],
						[size * 0.28, size * 0.22, 0.6]), room, 0)
		Shape.CREEP:
			for way: float in [-1.0, 1.0]:
				var reach: float = size * _rng.randf_range(0.5, 1.5)
				mass = Canvas.join(mass, _canvas.limb([middle + Vector2(way * socket.x * 0.4, socket.y * 0.5),
						middle + Vector2(way * (socket.x * 0.8 + reach * 0.5), socket.y * 0.75),
						middle + Vector2(way * (socket.x * 0.8 + reach), socket.y * 1.05)], [size * 0.42, size * 0.34, 0.9]))
	_lump(mass, room, 0)
	ParasiteEye.stamp(_canvas, Vector2i(middle.floor()), eye)


## Paints [param mask] as far as there is [param room].
func _lump(mask: PackedByteArray, room: PackedByteArray, step: int) -> void:
	_canvas.form(Canvas.overlap(mask, room), RED, 1, 3, step, EDGE)


## The direction from [param middle] in which the most red finds room [param far] pixels away, a little by chance; away from
## [param taken].
func _way_out(middle: Vector2, far: float, room: PackedByteArray, taken := Vector2.ZERO) -> Vector2:
	var best := Vector2.DOWN
	var best_score: float = -INF
	var turn: float = _rng.randf() * TAU
	for i: int in 12:
		var way: Vector2 = Vector2.from_angle(turn + TAU * i / 12.0)
		var under: PackedByteArray = _canvas.ellipse(middle + way * far, Vector2.ONE * far * 0.7)
		var score: float = float(Canvas.area(Canvas.overlap(under, room))) / (PI * far * far * 0.49) + _rng.randf() * 0.5 \
				- way.dot(taken) * 0.5
		if score > best_score:
			best_score = score
			best = way
	return best


## The path of a root that crawls from [param from] out over the piece: of a few winding ones the one with the most room.
func _free_root(from: Vector2, side: Vector2, size: float, room: PackedByteArray) -> PackedVector2Array:
	var best := PackedVector2Array()
	var best_score: float = -INF
	for i: int in 14:
		var way: Vector2 = side.rotated(_rng.randf_range(-1.4, 1.4))
		var bend: float = _rng.randf_range(0.5, 1.0) * (1.0 if _rng.randf() < 0.5 else -1.0)
		var path := PackedVector2Array([from])
		for step: int in 3:
			path.append(path[-1] + way.rotated(bend * (step - 0.5)) * size * 0.95)
		var line: PackedVector2Array = Canvas.curve(path)
		var free: int = 0
		for at: Vector2 in line:
			free += 1 if Rect2(Vector2.ZERO, _size).has_point(at) and room[int(at.y) * _size.x + int(at.x)] == 1 else 0
		var score: float = float(free) / line.size()
		if score > best_score:
			best_score = score
			best = path
	return best


## Takes away the growths' pixels where no red may be: too far out, on something vivid, near a join, under the piece. The cut
## gets the dark red outline again.
func _trim(level: int) -> void:
	var allowed: PackedByteArray = Canvas.cut(_canvas.grow(_flesh, REACH[level - 1]), _barred)
	var red: PackedByteArray = _canvas.drawn()
	var gone: PackedByteArray = Canvas.cut(red, allowed)
	if Canvas.area(gone) == 0:
		return
	for i: int in gone.size():
		if gone[i] == 1:
			_canvas.image.set_pixel(i % _size.x, i / _size.x, Color.TRANSPARENT)
	_canvas.patch(Canvas.overlap(Canvas.overlap(red, allowed), _canvas.grow(gone)), EDGE)
