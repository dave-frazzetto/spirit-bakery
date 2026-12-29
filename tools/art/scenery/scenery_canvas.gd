extends RefCounted
## The drawing surface of the dungeon's scenery builders: plain shapes at true size, in palette colours by name, with a
## dark one-pixel outline, a light upper left edge and a dark right side. No smoothing anywhere: a pixel is clear or
## exactly one palette colour. How to use it: tools/art/README.md, "Draw scenery by script".
## A shape is a mask (one byte per pixel, 1 = inside) made by polygon(), limb(), blob()...; masks are joined and cut
## with the static functions, then painted by form() (a solid piece), column(), coat() or patch(). What is painted
## later stands in front.

const ArtPalette := preload("res://tools/art/art_palette.gd")
const OUTLINE := "Neutral dark"
## How far down the light edge and the dark side reach for each pixel sideways.
const SLOPE := 0.6
## Share of a round column's width where each shade ends: light, base, shadow, and the rest dark.
const COLUMN_BANDS: PackedFloat32Array = [0.14, 0.6, 0.88]
const NEIGHBOURS: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]

var size: Vector2i
var image: Image
## Seeded with the piece's name: the same drawing every time.
var rng := RandomNumberGenerator.new()
## A piece that repeats (a column's shaft upwards, a floor tile both ways): shapes, light and outline go on over the edge.
var repeat_x: bool = false
var repeat_y: bool = false
## The piece stands on the ground: the bottom row is left to the outline. Not used where the piece repeats upwards.
var grounded: bool = true

var _palette := ArtPalette.new()


func _init(canvas_size: Vector2i, seed_value: int = 0) -> void:
	size = canvas_size
	rng.seed = seed_value
	image = Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)


## The palette colour of this name ("Earth base").
func colour(colour_name: String) -> Color:
	return _palette.named(colour_name)


# --- Shapes ----------------------------------------------------------------------------------------------------------

func nothing() -> PackedByteArray:
	var mask := PackedByteArray()
	mask.resize(size.x * size.y)
	return mask


func rect(area: Rect2) -> PackedByteArray:
	return polygon([area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)])


func polygon(points: PackedVector2Array) -> PackedByteArray:
	return _fill(_bounds(points), func(at: Vector2) -> bool: return Geometry2D.is_point_in_polygon(at, points))


func ellipse(middle: Vector2, radii: Vector2, turn_degrees: float = 0.0) -> PackedByteArray:
	var reach: float = maxf(radii.x, radii.y)
	var turn: float = -deg_to_rad(turn_degrees)
	return _fill(Rect2(middle, Vector2.ZERO).grow(reach),
			func(at: Vector2) -> bool: return ((at - middle).rotated(turn) / radii).length_squared() <= 1.0)


## A lumpy ellipse: [param wobble] is how uneven its edge is (0 = an ellipse), [param lumps] how many bumps go round.
func blob(middle: Vector2, radii: Vector2, wobble: float = 0.12, lumps: int = 5) -> PackedByteArray:
	var phase: float = rng.randf() * TAU
	var other: float = rng.randf() * TAU
	var points := PackedVector2Array()
	for i: int in 48:
		var a: float = TAU * i / 48.0
		var r: float = 1.0 + wobble * (0.65 * sin(a * lumps + phase) + 0.35 * sin(a * (lumps * 2 - 1) + other))
		points.append(middle + Vector2.from_angle(a) * radii * r)
	return polygon(points)


## A root, branch or tentacle: a smooth line through [param path], as thick as [param radii] (spread evenly over the path).
func limb(path: PackedVector2Array, radii: PackedFloat32Array) -> PackedByteArray:
	var points: PackedVector2Array = curve(path)
	var mask: PackedByteArray = nothing()
	for i: int in points.size():
		var along: float = float(i) / maxf(points.size() - 1, 1) * (radii.size() - 1)
		var from: int = mini(int(along), radii.size() - 1)
		var radius: float = lerpf(radii[from], radii[mini(from + 1, radii.size() - 1)], along - from)
		mask = join(mask, ellipse(points[i], Vector2(radius, radius)))
	return mask


## A pointed thorn, splinter or blade of grass; [param bend] moves its middle sideways.
func thorn(root: Vector2, tip: Vector2, width: float, bend: float = 0.0) -> PackedByteArray:
	var side: Vector2 = (tip - root).orthogonal().normalized()
	var middle: Vector2 = root.lerp(tip, 0.5) + side * bend
	var left: PackedVector2Array = curve([root - side * width * 0.5, middle - side * width * 0.28, tip])
	var right: PackedVector2Array = curve([root + side * width * 0.5, middle + side * width * 0.28, tip])
	right.reverse()
	return polygon(left + right.slice(1))


## Points half a pixel apart on a smooth line through [param path].
static func curve(path: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in path.size() - 1:
		var steps: int = maxi(ceili(path[i].distance_to(path[i + 1]) * 2.0), 1)
		for step: int in steps:
			out.append(path[i].cubic_interpolate(path[i + 1], path[maxi(i - 1, 0)], path[mini(i + 2, path.size() - 1)],
					float(step) / steps))
	if not path.is_empty():
		out.append(path[-1])
	return out


# --- Masks -----------------------------------------------------------------------------------------------------------

static func join(a: PackedByteArray, b: PackedByteArray) -> PackedByteArray:
	var out: PackedByteArray = a.duplicate()
	for i: int in out.size():
		out[i] = a[i] | b[i]
	return out


## Where both are.
static func overlap(a: PackedByteArray, b: PackedByteArray) -> PackedByteArray:
	var out: PackedByteArray = a.duplicate()
	for i: int in out.size():
		out[i] = a[i] & b[i]
	return out


## [param a] without [param b].
static func cut(a: PackedByteArray, b: PackedByteArray) -> PackedByteArray:
	var out: PackedByteArray = a.duplicate()
	for i: int in out.size():
		out[i] = a[i] & (1 - b[i])
	return out


static func area(mask: PackedByteArray) -> int:
	return mask.count(1)


func grow(mask: PackedByteArray, pixels: int = 1) -> PackedByteArray:
	var out: PackedByteArray = mask
	for _i: int in pixels:
		# A packed array is handed over by reference: never write into the one that was given.
		var from: PackedByteArray = out
		out = from.duplicate()
		for y: int in size.y:
			for x: int in size.x:
				if from[y * size.x + x] == 0:
					for step: Vector2i in NEIGHBOURS:
						if inside(from, x + step.x, y + step.y):
							out[y * size.x + x] = 1
							break
	return out


func shrink(mask: PackedByteArray, pixels: int = 1) -> PackedByteArray:
	return cut(mask, grow(cut(_everything(), mask), pixels))


## Everything painted so far.
func drawn() -> PackedByteArray:
	var mask: PackedByteArray = nothing()
	for y: int in size.y:
		for x: int in size.x:
			mask[y * size.x + x] = 1 if image.get_pixel(x, y).a8 > 0 else 0
	return mask


## True when the pixel is in the mask; past an edge where the piece repeats, the other side answers.
func inside(mask: PackedByteArray, x: int, y: int) -> bool:
	if repeat_x:
		x = posmod(x, size.x)
	if repeat_y:
		y = posmod(y, size.y)
	return x >= 0 and y >= 0 and x < size.x and y < size.y and mask[y * size.x + x] == 1


# --- Painting --------------------------------------------------------------------------------------------------------

## A solid piece of one [param ramp] ("Earth"): outline all round, a light edge [param light] pixels wide on the upper left,
## a dark side [param dark] pixels wide on the right. [param step] -1 paints everything one shade darker: for what stands behind.
func form(mask: PackedByteArray, ramp: String, light: int = 2, dark: int = 4, step: int = 0,
		outline_name: String = OUTLINE) -> void:
	mask = _standing(mask)
	outline(mask, outline_name)
	for y: int in size.y:
		for x: int in size.x:
			if mask[y * size.x + x] == 0:
				continue
			var shade: int = 2
			if _near_edge(mask, x, y, -light):
				shade = 3
			elif _near_edge(mask, x, y, dark):
				shade = 1
			image.set_pixel(x, y, _shade(ramp, shade + step))


## A round trunk or pillar: outline, and shades that follow its width in every row, so it reads as round and a flared
## foot is shaded along. The shades meet in a slightly wavy line, never a straight corner. [param step] as in [method form].
func column(mask: PackedByteArray, ramp: String, step: int = 0, bands: PackedFloat32Array = COLUMN_BANDS) -> void:
	mask = _standing(mask)
	outline(mask)
	var phase: float = rng.randf() * TAU
	for y: int in size.y:
		var from: int = -1
		# Whole waves over the height, so a repeating shaft has no seam.
		var sway: float = sin(TAU * y / size.y + phase) + 0.6 * sin(TAU * 3.0 * y / size.y + phase * 2.0)
		for x: int in size.x + 1:
			var here: bool = x < size.x and mask[y * size.x + x] == 1
			if here and from < 0:
				from = x
			elif not here and from >= 0:
				for at: int in range(from, x):
					var across: float = (at - from + 0.5 + sway * 0.7) / float(x - from)
					var band: int = 0
					while band < bands.size() and across > bands[band]:
						band += 1
					image.set_pixel(at, y, _shade(ramp, 3 - band + step))
				from = -1


## Something thin lying on a piece (moss, snow, slime): only inside [param on], no outline, a light upper edge and a dark
## lower one.
func coat(mask: PackedByteArray, on: PackedByteArray, ramp: String, step: int = 0) -> void:
	mask = overlap(mask, on)
	for y: int in size.y:
		for x: int in size.x:
			if mask[y * size.x + x] == 1:
				var shade: int = 3 if not inside(mask, x, y - 1) else 1 if not inside(mask, x, y + 1) else 2
				image.set_pixel(x, y, _shade(ramp, shade + step))


## One flat colour, for example a facet of a rock; only inside [param on] when it is given.
func patch(mask: PackedByteArray, colour_name: String, on: PackedByteArray = PackedByteArray()) -> void:
	var fill: Color = colour(colour_name)
	for i: int in mask.size():
		if mask[i] == 1 and (on.is_empty() or on[i] == 1):
			image.set_pixel(i % size.x, i / size.x, fill)


## A one-pixel line through [param points] (a crack, a split); only inside [param on] when it is given.
func line(points: PackedVector2Array, colour_name: String, on: PackedByteArray = PackedByteArray()) -> void:
	for i: int in points.size() - 1:
		for at: Vector2i in Geometry2D.bresenham_line(Vector2i(points[i]), Vector2i(points[i + 1])):
			dot(at.x, at.y, colour_name, on)


func dot(x: int, y: int, colour_name: String, on: PackedByteArray = PackedByteArray()) -> void:
	if repeat_x:
		x = posmod(x, size.x)
	if repeat_y:
		y = posmod(y, size.y)
	if x >= 0 and y >= 0 and x < size.x and y < size.y and (on.is_empty() or on[y * size.x + x] == 1):
		image.set_pixel(x, y, colour(colour_name))


## Pixels placed by hand: a row of text per row of pixels, [param key] says which colour a letter is; other letters are clear.
func stamp(at: Vector2i, rows: PackedStringArray, key: Dictionary[String, String]) -> void:
	for y: int in rows.size():
		for x: int in rows[y].length():
			if key.has(rows[y][x]):
				dot(at.x + x, at.y + y, key[rows[y][x]])


## The outline alone, one pixel outside the mask.
func outline(mask: PackedByteArray, colour_name: String = OUTLINE) -> void:
	patch(cut(grow(mask), mask), colour_name)


func _standing(mask: PackedByteArray) -> PackedByteArray:
	if not grounded or repeat_y:
		return mask
	var out: PackedByteArray = mask.duplicate()
	for x: int in size.x:
		out[(size.y - 1) * size.x + x] = 0
	return out


## True when the shape ends within [param reach] pixels: to the right and below, to the left and above when negative.
func _near_edge(mask: PackedByteArray, x: int, y: int, reach: int) -> bool:
	for i: int in range(1, absi(reach) + 1):
		var step: int = i * signi(reach)
		if not inside(mask, x + step, y + roundi(step * SLOPE)):
			return true
	return false


func _shade(ramp: String, shade: int) -> Color:
	return colour("%s %s" % [ramp, ArtPalette.SHADES[clampi(shade, 0, 3)]])


func _everything() -> PackedByteArray:
	var mask: PackedByteArray = nothing()
	mask.fill(1)
	return mask


static func _bounds(points: PackedVector2Array) -> Rect2:
	var out := Rect2(points[0], Vector2.ZERO)
	for point: Vector2 in points:
		out = out.expand(point)
	return out


## The pixels whose middle [param is_in] accepts, looked for only in [param bounds].
func _fill(bounds: Rect2, is_in: Callable) -> PackedByteArray:
	var mask: PackedByteArray = nothing()
	for y: int in range(floori(bounds.position.y), ceili(bounds.end.y) + 1):
		for x: int in range(floori(bounds.position.x), ceili(bounds.end.x) + 1):
			var to := Vector2i(posmod(x, size.x) if repeat_x else x, posmod(y, size.y) if repeat_y else y)
			if Rect2i(Vector2i.ZERO, size).has_point(to) and is_in.call(Vector2(x + 0.5, y + 0.5)):
				mask[to.y * size.x + to.x] = 1
	return mask
