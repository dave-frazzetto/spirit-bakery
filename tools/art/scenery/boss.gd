extends "res://tools/art/scenery/scenery_builder.gd"
## The boss room's own pieces (the parasite eating the sunlit depths): standing and flat red growths, two dead birds of the
## kinds that fly in the sunlit depths, the pentagram guarded and beaten, and two red shapes for the screen's corners.
## The walls, columns and gate of that room are the infected ones of sunlit.gd.
##   $GODOT --headless --path . -s tools/art/scenery/boss.gd -- <folder> [part of a name]

const DARK := "Neutral dark"
const RED := "Parasite red"
const PENTAGRAM_SIDE := 115
## The long roots reaching from the mass under the boss over the floor, each its own drawing for its way (name: canvas,
## the root from its cut end to its tip, its side shoots). The path starts just off the canvas, so the root is cut square
## there: [code]BossGloom[/code] tucks that end ([member SceneryArt.anchor_px]) under the centre piece.
const TENDRILS: Dictionary[String, Array] = {
	"w": [Vector2i(160, 48), [Vector2(163, 24), Vector2(132, 14), Vector2(100, 31), Vector2(66, 33), Vector2(36, 17),
			Vector2(2, 25)], [[Vector2(114, 22), Vector2(98, 7), Vector2(76, 6)],
			[Vector2(58, 32), Vector2(46, 44), Vector2(24, 43)]]],
	"e": [Vector2i(160, 48), [Vector2(-3, 22), Vector2(30, 34), Vector2(62, 18), Vector2(96, 13), Vector2(126, 31),
			Vector2(157, 26)], [[Vector2(46, 25), Vector2(60, 40), Vector2(84, 43)],
			[Vector2(108, 20), Vector2(124, 7), Vector2(143, 6)]]],
	"sw": [Vector2i(128, 112), [Vector2(131, 7), Vector2(96, 18), Vector2(88, 50), Vector2(54, 61), Vector2(40, 92),
			Vector2(5, 106)], [[Vector2(84, 52), Vector2(90, 76), Vector2(78, 92)],
			[Vector2(52, 63), Vector2(30, 56), Vector2(10, 62)]]],
	"se": [Vector2i(128, 112), [Vector2(-3, 8), Vector2(34, 14), Vector2(54, 42), Vector2(44, 70), Vector2(76, 88),
			Vector2(122, 106)], [[Vector2(52, 42), Vector2(76, 46), Vector2(96, 36)],
			[Vector2(60, 80), Vector2(50, 96), Vector2(30, 102)]]],
	"s": [Vector2i(64, 128), [Vector2(30, -3), Vector2(17, 30), Vector2(43, 60), Vector2(27, 94), Vector2(38, 124)],
			[[Vector2(36, 54), Vector2(54, 68), Vector2(56, 88)], [Vector2(26, 92), Vector2(12, 102), Vector2(8, 116)]]],
	"nw": [Vector2i(128, 80), [Vector2(131, 73), Vector2(96, 66), Vector2(82, 39), Vector2(46, 34), Vector2(6, 9)],
			[[Vector2(84, 42), Vector2(88, 22), Vector2(74, 10)], [Vector2(48, 35), Vector2(30, 48), Vector2(10, 45)]]],
	"ne": [Vector2i(128, 80), [Vector2(-3, 72), Vector2(30, 57), Vector2(48, 29), Vector2(86, 31), Vector2(121, 8)],
			[[Vector2(46, 34), Vector2(38, 18), Vector2(48, 6)], [Vector2(84, 31), Vector2(98, 48), Vector2(118, 46)]]],
}


func _draw_all() -> void:
	piece("props/boss_growth_1", Vector2i(36, 32), _growth_1, false)
	piece("props/boss_growth_2", Vector2i(32, 28), _growth_2, false)
	piece("props/boss_growth_3", Vector2i(46, 36), _growth_3, false)
	piece("floor/boss_growth_flat_centre", Vector2i(128, 88), _flat_centre, false)
	for name: String in TENDRILS:
		piece("floor/boss_growth_flat_tendril_%s" % name, TENDRILS[name][0], _tendril.bind(name), false)
	piece("props/boss_dead_bird_1", Vector2i(41, 16), _dead_crane, true,
			_bird_red(Vector2(11, 11), [Rect2(19, 0, 22, 16)]))
	piece("props/boss_dead_bird_2", Vector2i(42, 16), _dead_longtail, true,
			_bird_red(Vector2(21, 10), [Rect2(27, 0, 15, 16), Rect2(0, 0, 9, 16), Rect2(23, 0, 4, 5)]))
	piece("features/pentagram_dormant", Vector2i(PENTAGRAM_SIDE, PENTAGRAM_SIDE), _pentagram.bind(false), false)
	piece("features/pentagram_active", Vector2i(PENTAGRAM_SIDE, PENTAGRAM_SIDE), _pentagram.bind(true), false)
	piece("foreground/boss_foreground_growth_left", Vector2i(96, 128), _fore_left, false)
	piece("foreground/boss_foreground_growth_right", Vector2i(144, 104), _fore_right, false)


# --- Standing growths ------------------------------------------------------------------------------------------------

## A stalk of the growth: thick at its root, crooked, ending in a small uneven knob.
func _stalk(c: Canvas, path: PackedVector2Array, thick: float, knob: float) -> void:
	var tip: Vector2 = path[path.size() - 1]
	var radii := PackedFloat32Array()
	for i: int in path.size():
		radii.append(lerpf(thick, 0.9, float(i) / (path.size() - 1)))
	var mask: PackedByteArray = c.limb(path, radii)
	if knob > 0.0:
		mask = Canvas.join(mask, c.blob(tip, Vector2(knob, knob * 0.8), 0.25, 3))
	c.form(mask, RED, 1, 2, -1)


## One lump of the low mass, dim: only its upper left shows the brighter red.
func _lump_low(c: Canvas, at: Vector2, radius: Vector2, step: int = -1) -> void:
	var mask: PackedByteArray = c.blob(at, radius, 0.22, 5)
	c.form(mask, RED, 1, 2, step)


## The foot: dark threads running out over the floor into the flat growths, so nothing stands as a body of its own.
func _feet(c: Canvas, threads: Array) -> void:
	var foot: float = c.size.y - 2.0
	for thread: Array in threads:
		c.form(c.limb([Vector2(thread[0], foot - 2.0), Vector2(lerpf(thread[0], thread[1], 0.5), foot),
				Vector2(thread[1], foot + 0.5)], [2.0, 1.2, 0.5]), RED, 0, 1, -2)


## A narrow slit of an eye, well off to one side.
func _slit(c: Canvas, at: Vector2i) -> void:
	for x: int in 4:
		c.dot(at.x + x, at.y, "Moonlight yellow base")
		c.dot(at.x + x, at.y - 1, DARK)
		c.dot(at.x + x, at.y + 1, DARK)
	c.dot(at.x + 1, at.y, DARK)


## A knot on the skin: a dark pock with a light upper lip.
func _knot(c: Canvas, at: Vector2i) -> void:
	c.dot(at.x, at.y, "Parasite red dark")
	c.dot(at.x + 1, at.y, "Parasite red dark")
	c.dot(at.x, at.y - 1, "Parasite red base")


## Three crooked stalks of unlike height out of a low heap.
func _growth_1(c: Canvas) -> void:
	_feet(c, [[9.0, 1.0], [27.0, 35.0], [16.0, 12.0]])
	_stalk(c, [Vector2(13, 27), Vector2(9, 20), Vector2(12, 13), Vector2(8, 7)], 3.2, 2.6)
	_stalk(c, [Vector2(18, 27), Vector2(21, 21), Vector2(19, 17)], 2.6, 1.8)
	_stalk(c, [Vector2(24, 28), Vector2(29, 23), Vector2(27, 18), Vector2(32, 15)], 2.4, 0.0)
	_lump_low(c, Vector2(12, 27), Vector2(7.5, 4.0))
	_lump_low(c, Vector2(23, 28), Vector2(8.0, 3.0), -2)
	_knot(c, Vector2i(14, 27))


## A broken clump leaning to one side.
func _growth_2(c: Canvas) -> void:
	_feet(c, [[8.0, 1.0], [22.0, 31.0]])
	_stalk(c, [Vector2(17, 23), Vector2(22, 17), Vector2(20, 11), Vector2(25, 8)], 2.8, 2.2)
	_stalk(c, [Vector2(11, 23), Vector2(8, 18), Vector2(10, 15)], 2.2, 0.0)
	_lump_low(c, Vector2(11, 22), Vector2(7.0, 4.5))
	_lump_low(c, Vector2(21, 24), Vector2(7.5, 3.2), -2)
	_slit(c, Vector2i(6, 22))
	_knot(c, Vector2i(22, 24))


## A sprawling ridge with two short stalks.
func _growth_3(c: Canvas) -> void:
	_feet(c, [[10.0, 1.0], [34.0, 45.0], [24.0, 30.0]])
	_stalk(c, [Vector2(14, 29), Vector2(9, 23), Vector2(12, 17), Vector2(10, 13)], 3.0, 2.0)
	_stalk(c, [Vector2(31, 29), Vector2(34, 22), Vector2(31, 18), Vector2(35, 11), Vector2(33, 7)], 3.2, 2.6)
	_lump_low(c, Vector2(14, 30), Vector2(9.0, 4.5))
	_lump_low(c, Vector2(26, 28), Vector2(8.0, 6.0))
	_lump_low(c, Vector2(36, 31), Vector2(7.5, 3.6), -2)
	_slit(c, Vector2i(34, 30))
	_knot(c, Vector2i(12, 29))
	_knot(c, Vector2i(24, 27))


# --- Flat growths: red lying on the floor, seen from above, no outline ------------------------------------------------

## A root lying flat: dark red with a brighter run along its thick half.
func _root(c: Canvas, path: PackedVector2Array, radii: PackedFloat32Array) -> void:
	c.patch(c.limb(path, radii), "Parasite red dark")
	var points: PackedVector2Array = Canvas.curve(path)
	var vein := PackedVector2Array()
	for i: int in range(0, roundi(points.size() * 0.72), 3):
		vein.append(points[i] + Vector2(0, -0.5))
	var thick: float = radii[0]
	c.patch(c.limb(vein, [maxf(thick * 0.45, 0.7), maxf(thick * 0.3, 0.6), 0.5]), "Parasite red shadow",
			c.drawn())


func _flat_centre(c: Canvas) -> void:
	c.grounded = false
	var middle := Vector2(64, 44)
	# Thick short arms all round, over the ends of the long roots.
	for arm: Array in [[Vector2(3, 40), Vector2(26, 36)], [Vector2(125, 45), Vector2(102, 52)],
			[Vector2(20, 82), Vector2(38, 66)], [Vector2(107, 83), Vector2(90, 66)], [Vector2(26, 7), Vector2(40, 23)],
			[Vector2(101, 5), Vector2(89, 23)], [Vector2(67, 86), Vector2(59, 72)], [Vector2(58, 2), Vector2(66, 17)]]:
		_root(c, [middle.lerp(arm[0], 0.3), arm[1], arm[0]], [8.0, 4.5, 0.7])
	c.patch(c.blob(middle, Vector2(42, 28), 0.16, 7), "Parasite red dark")
	var inner: PackedByteArray = c.blob(middle + Vector2(-4, -3), Vector2(30, 18), 0.22, 6)
	c.patch(inner, "Parasite red shadow")
	# The hollow the boss stands in, and clots round it.
	c.patch(c.blob(middle + Vector2(4, 3), Vector2(19, 10), 0.14, 5), "Parasite red dark")
	for clot: Array in [[Vector2(40, 41), 4.5], [Vector2(75, 29), 3.4], [Vector2(89, 50), 4.0], [Vector2(52, 60), 2.8]]:
		c.patch(c.ellipse(clot[0], Vector2(clot[1], clot[1] * 0.7)), "Parasite red base")
		c.patch(c.ellipse(clot[0] + Vector2(-1, -1), Vector2(clot[1] * 0.4, clot[1] * 0.3)), "Parasite red light")


func _tendril(c: Canvas, name: String) -> void:
	c.grounded = false
	var spec: Array = TENDRILS[name]
	for branch: Array in spec[2]:
		_root(c, PackedVector2Array(branch), [2.2, 1.3, 0.5])
	_root(c, PackedVector2Array(spec[1]), [6.0, 4.5, 3.0, 1.8, 0.6])


# --- Dead birds: the grey wader and the long tail of sunlit.gd's flying ones -----------------------------------------
# Both lie with the head to the right, a few big shapes each, so the bird reads at true size.

## The red stays on the body: [param clear] keeps the head, the neck and whatever else names the bird.
func _bird_red(at: Vector2, clear: Array[Rect2]) -> Parasite.Options:
	var options := Parasite.Options.new()
	options.heavy_at = at
	options.light_at = at
	options.growth_scale = 0.55
	options.growths = 0
	options.cover = 0.45
	options.eye = Parasite.Eye.NEVER
	options.keep_clear = clear
	return options


## A closed eye: a small lid curving down.
func _closed_eye(c: Canvas, at: Vector2i) -> void:
	c.dot(at.x, at.y, DARK)
	c.dot(at.x + 1, at.y + 1, DARK)
	c.dot(at.x + 2, at.y, DARK)


## The wader: an oval body, one wing half raised and limp behind it, the long neck fallen in one S with the floor showing
## under it, the beak flat on the ground, the two straight legs behind.
func _dead_crane(c: Canvas) -> void:
	for y: float in [10.5, 13.5]:
		c.form(c.limb([Vector2(9, y - 0.5), Vector2(2, y)], [0.6, 0.6]), "Neutral", 1, 1, -1)
	c.form(c.polygon([Vector2(17, 9), Vector2(15, 4), Vector2(11, 1.2), Vector2(6, 1), Vector2(3.5, 2.5),
			Vector2(4.5, 5), Vector2(8, 7.5), Vector2(11, 10)]), "Neutral", 2, 1)
	# The neck behind the body, so it grows out of it.
	c.form(c.limb([Vector2(17, 10), Vector2(21, 5), Vector2(24.5, 3.8), Vector2(26.5, 7), Vector2(28, 11),
			Vector2(32, 12)], [1.6, 1.6, 1.6, 1.6, 1.6, 1.6]), "Neutral", 1, 1)
	c.form(c.ellipse(Vector2(12, 11), Vector2(7.8, 4.2)), "Neutral", 2, 2)
	c.form(c.ellipse(Vector2(31.5, 11.3), Vector2(3.5, 3.5)), "Neutral", 1, 1)
	c.form(c.polygon([Vector2(34.5, 11), Vector2(39.5, 14), Vector2(39, 15), Vector2(34, 15)]), "Moonlight yellow",
			1, 1)
	_closed_eye(c, Vector2i(30, 11))


## The long tail: a plump body, the round head on the ground with its crest swept up clear of it, and the two long
## feathers running from the body to their rounded flags.
func _dead_longtail(c: Canvas) -> void:
	for flag: Vector2 in [Vector2(4.5, 5), Vector2(4.5, 12.5)]:
		# Shaft and flag as one shape, so no outline parts them.
		var shaft: PackedByteArray = c.limb([Vector2(19, 10), Vector2(12, lerpf(10.0, flag.y, 0.7)), flag], [0.7, 0.7, 0.7])
		c.form(Canvas.join(shaft, c.ellipse(flag, Vector2(3.6, 2.4), 18.0 if flag.y < 9.0 else -8.0)), "Neutral", 1, 1)
	c.form(c.ellipse(Vector2(21.5, 10), Vector2(7.5, 5.0)), "Neutral", 2, 2)
	# The crest first, so the head keeps its round outline in front of its root.
	c.form(c.limb([Vector2(32, 9), Vector2(30, 3.5), Vector2(24.5, 1.8)], [1.9, 1.4, 0.5]), "Neutral", 1, 1)
	c.form(c.ellipse(Vector2(32, 11), Vector2(4.2, 4.0)), "Neutral", 2, 1)
	c.form(c.polygon([Vector2(35.5, 10.5), Vector2(40.5, 13), Vector2(35.5, 14.5)]), "Moonlight yellow", 1, 1)
	_closed_eye(c, Vector2i(31, 10))


# --- The pentagram, flat on the floor --------------------------------------------------------------------------------

func _pentagram(c: Canvas, beaten: bool) -> void:
	c.grounded = false
	var middle := Vector2.ONE * (PENTAGRAM_SIDE / 2.0)
	var ring: PackedByteArray = Canvas.cut(c.ellipse(middle, Vector2(55, 55)), c.ellipse(middle, Vector2(51.5, 51.5)))
	var inner: PackedByteArray = Canvas.cut(c.ellipse(middle, Vector2(45, 45)), c.ellipse(middle, Vector2(43, 43)))
	var lines: PackedByteArray = Canvas.join(ring, inner)
	var points: PackedVector2Array = []
	for i: int in 5:
		points.append(middle + Vector2.from_angle(-PI / 2.0 + TAU * i / 5.0) * 43.5)
	for i: int in 5:
		var from: Vector2 = points[i]
		var to: Vector2 = points[(i + 2) % 5]
		var side: Vector2 = (to - from).orthogonal().normalized() * 1.4
		lines = Canvas.join(lines, c.polygon([from + side, to + side, to - side, from - side]))
	# A knot where each point meets the ring, a mark between two of them.
	var marks: PackedByteArray = c.nothing()
	for i: int in 5:
		lines = Canvas.join(lines, c.ellipse(points[i], Vector2(4.5, 4.5)))
		marks = Canvas.join(marks, c.ellipse(points[i], Vector2(1.6, 1.6)))
		var way: Vector2 = Vector2.from_angle(-PI / 2.0 + TAU * (i + 0.5) / 5.0)
		var at: Vector2 = middle + way * 48.25
		var across: Vector2 = way.orthogonal()
		marks = Canvas.join(marks, c.polygon([at + way * 3.0, at + across * 3.0, at - way * 3.0, at - across * 3.0]))
	lines = Canvas.join(lines, marks)
	var ramp: String = "Moonlight yellow" if beaten else RED
	c.outline(lines, ramp + " dark")
	c.patch(lines, ramp + (" base" if beaten else " shadow"))
	c.patch(marks, ramp + (" light" if beaten else " base"))
	if beaten:
		# The light runs along the upper left edge of every line.
		for y: int in range(1, c.size.y):
			for x: int in range(1, c.size.x):
				if c.inside(lines, x, y) and not c.inside(lines, x - 1, y - 1):
					c.dot(x, y, "Moonlight yellow light")


# --- Foreground: dark red growth reaching in from the lower corners --------------------------------------------------

## One dark feeler; a dim edge on its upper side.
func _feeler(c: Canvas, path: PackedVector2Array, radii: PackedFloat32Array, back: bool = false) -> void:
	var mask: PackedByteArray = c.limb(path, radii)
	c.outline(mask, DARK)
	c.patch(mask, "Parasite red dark")
	if not back:
		var lower: PackedByteArray = c.nothing()
		for y: int in c.size.y:
			for x: int in c.size.x:
				lower[y * c.size.x + x] = 1 if c.inside(mask, x - 2, y - 3) else 0
		c.patch(Canvas.cut(mask, lower), "Parasite red shadow")


## A closed bud of the growth: only its slit of an eye shows, dim.
func _bud(c: Canvas, at: Vector2, radius: float) -> void:
	var mask: PackedByteArray = c.blob(at, Vector2(radius, radius * 0.85), 0.07, 4)
	c.outline(mask, DARK)
	c.patch(mask, "Parasite red dark")
	c.patch(Canvas.cut(mask, c.ellipse(at + Vector2(2, 3), Vector2(radius, radius * 0.85))), "Parasite red shadow")


func _fore_left(c: Canvas) -> void:
	c.grounded = false
	_feeler(c, [Vector2(-4, 110), Vector2(10, 62), Vector2(4, 30), Vector2(18, 6)], [13, 8, 5, 0.7], true)
	_feeler(c, [Vector2(16, 132), Vector2(30, 92), Vector2(58, 78), Vector2(62, 50), Vector2(52, 40)], [15, 10, 7, 4, 0.7])
	_feeler(c, [Vector2(30, 134), Vector2(58, 112), Vector2(78, 112), Vector2(94, 96)], [13, 8, 5, 0.7])
	_feeler(c, [Vector2(-6, 100), Vector2(16, 82), Vector2(30, 52), Vector2(44, 62)], [12, 7, 4, 0.7])
	_bud(c, Vector2(12, 122), 28.0)


## The growth's feelers hanging from the top right corner.
func _fore_right(c: Canvas) -> void:
	c.grounded = false
	_feeler(c, [Vector2(46, -6), Vector2(50, 38), Vector2(30, 56), Vector2(32, 76), Vector2(42, 72)], [9, 6, 4, 2.5, 0.7], true)
	_feeler(c, [Vector2(96, -8), Vector2(82, 42), Vector2(96, 68), Vector2(80, 94), Vector2(68, 88)], [13, 9, 6, 4, 0.7])
	_feeler(c, [Vector2(150, 10), Vector2(122, 42), Vector2(130, 74), Vector2(116, 100)], [15, 10, 6, 0.7])
	_feeler(c, [Vector2(150, 40), Vector2(108, 30), Vector2(70, 36), Vector2(54, 20), Vector2(16, 24)], [14, 9, 6, 4, 0.7])
	c.patch(c.polygon([Vector2(20, -1), Vector2(145, -1), Vector2(145, 54), Vector2(124, 30), Vector2(96, 18),
			Vector2(54, 12)]), "Parasite red dark")
	_bud(c, Vector2(122, 30), 22.0)
