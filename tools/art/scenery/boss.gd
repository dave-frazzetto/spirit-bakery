extends "res://tools/art/scenery/scenery_builder.gd"
## The boss room's own pieces (the parasite eating the sunlit depths): standing and flat red growths, two dead birds of the
## kinds that fly in the sunlit depths, the pentagram guarded and beaten, and two red shapes for the screen's corners.
## The walls, columns and gate of that room are the infected ones of sunlit.gd.
##   $GODOT --headless --path . -s tools/art/scenery/boss.gd -- <folder> [part of a name]

const DARK := "Neutral dark"
const RED := "Parasite red"
const PENTAGRAM_SIDE := 115
const EYE: PackedStringArray = [
	"..ooooo..",
	".oLLYoYo.",
	"oLWLYoYYo",
	"oLLYooYYo",
	"oYYYooYDo",
	"oYYYooYDo",
	"oYYYYoDDo",
	".oYDDoDo.",
	"..ooooo..",
]
const SMALL_EYE: PackedStringArray = [
	".ooooo.",
	"oLWYoYo",
	"oLYooYo",
	"oYYooDo",
	"oYYooDo",
	"oYDDoDo",
	".ooooo.",
]
const EYE_KEY: Dictionary[String, String] = {"o": DARK, "W": "Moonlight yellow light", "L": "Moonlight yellow light",
		"Y": "Moonlight yellow base", "D": "Moonlight yellow shadow"}


func _draw_all() -> void:
	piece("props/boss_growth_1", Vector2i(36, 32), _growth_1, false)
	piece("props/boss_growth_2", Vector2i(32, 28), _growth_2, false)
	piece("props/boss_growth_3", Vector2i(46, 36), _growth_3, false)
	piece("floor/boss_growth_flat_centre", Vector2i(96, 64), _flat_centre, false)
	piece("floor/boss_growth_flat_tendril_1", Vector2i(64, 32), _tendril_left, false)
	piece("floor/boss_growth_flat_tendril_2", Vector2i(64, 32), _tendril_right, false)
	piece("floor/boss_growth_flat_tendril_3", Vector2i(64, 32), _tendril_front_left, false)
	piece("floor/boss_growth_flat_tendril_4", Vector2i(64, 32), _tendril_front_right, false)
	piece("props/boss_dead_bird_1", Vector2i(32, 15), _dead_crane, true, _bird_red(Vector2(12, 10)))
	piece("props/boss_dead_bird_2", Vector2i(30, 15), _dead_longtail, true, _bird_red(Vector2(15, 10)))
	piece("features/pentagram_dormant", Vector2i(PENTAGRAM_SIDE, PENTAGRAM_SIDE), _pentagram.bind(false), false)
	piece("features/pentagram_active", Vector2i(PENTAGRAM_SIDE, PENTAGRAM_SIDE), _pentagram.bind(true), false)
	piece("foreground/boss_foreground_growth_left", Vector2i(96, 128), _fore_left, false)
	piece("foreground/boss_foreground_growth_right", Vector2i(160, 96), _fore_right, false)


# --- Standing growths ------------------------------------------------------------------------------------------------

## A horn: thick at [param root], curving over [param elbow] to a point.
func _horn(c: Canvas, root: Vector2, elbow: Vector2, tip: Vector2, thick: float, step: int = 0) -> void:
	c.form(c.limb([root, elbow, tip], [thick, thick * 0.75, 0.5]), RED, 1, 2, step)


## The swollen dome sitting on the bottom row, with a few knots on its skin.
func _dome(c: Canvas, middle: float, half: float, tall: float) -> void:
	var foot: float = c.size.y - 1.0
	var points := PackedVector2Array([Vector2(middle - half + 1.0, foot + 1.0)])
	for i: int in 25:
		var a: float = PI + PI * i / 24.0
		points.append(Vector2(middle + signf(cos(a)) * pow(absf(cos(a)), 0.8) * half,
				foot - 3.0 + signf(sin(a)) * pow(absf(sin(a)), 0.85) * (tall - 3.0)))
	points.append(Vector2(middle + half - 1.0, foot + 1.0))
	var dome: PackedByteArray = c.polygon(points)
	c.form(dome, RED, 2, maxi(roundi(half * 0.3), 3))
	# The shade along the foot, a shine on the upper left.
	c.patch(c.rect(Rect2(0, foot - 2.0, c.size.x, 2.0)), "Parasite red shadow", dome)
	c.patch(c.ellipse(Vector2(middle - half * 0.55, foot - tall * 0.7), Vector2(half * 0.16, tall * 0.12), 35.0),
			"Parasite red light", dome)


func _eye(c: Canvas, middle: Vector2i, rows: PackedStringArray) -> void:
	c.stamp(middle - Vector2i.ONE * (rows.size() / 2), rows, EYE_KEY)


## A knot on the skin: a dark pock with a light upper lip.
func _knot(c: Canvas, at: Vector2i) -> void:
	c.dot(at.x, at.y, "Parasite red dark")
	c.dot(at.x + 1, at.y, "Parasite red dark")
	c.dot(at.x, at.y - 1, "Parasite red light")


func _growth_1(c: Canvas) -> void:
	_horn(c, Vector2(9, 24), Vector2(3, 17), Vector2(5, 6), 3.6)
	_horn(c, Vector2(27, 24), Vector2(33, 18), Vector2(31, 8), 3.4, -1)
	_horn(c, Vector2(19, 17), Vector2(23, 9), Vector2(18, 1.5), 3.2)
	_dome(c, 18.0, 14.0, 18.0)
	_eye(c, Vector2i(17, 22), EYE)
	_knot(c, Vector2i(26, 27))
	_knot(c, Vector2i(9, 27))


func _growth_2(c: Canvas) -> void:
	_horn(c, Vector2(9, 21), Vector2(3, 15), Vector2(7, 5), 3.4)
	_horn(c, Vector2(23, 21), Vector2(29, 13), Vector2(23, 2), 3.6, -1)
	_dome(c, 16.0, 12.5, 16.0)
	_eye(c, Vector2i(16, 20), SMALL_EYE)
	_knot(c, Vector2i(23, 23))
	_knot(c, Vector2i(8, 23))


func _growth_3(c: Canvas) -> void:
	_horn(c, Vector2(12, 25), Vector2(3, 22), Vector2(3, 10), 3.8, -1)
	_horn(c, Vector2(17, 22), Vector2(9, 12), Vector2(15, 2), 4.0)
	_horn(c, Vector2(33, 25), Vector2(42, 19), Vector2(39, 5), 4.2)
	_horn(c, Vector2(37, 30), Vector2(43, 29), Vector2(44, 22), 2.6, -1)
	_dome(c, 23.0, 18.0, 20.0)
	_eye(c, Vector2i(21, 25), EYE)
	_eye(c, Vector2i(33, 27), SMALL_EYE)
	_knot(c, Vector2i(10, 30))
	_knot(c, Vector2i(14, 21))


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
	var middle := Vector2(48, 32)
	# Arms reaching out to where the tendrils start.
	for arm: Array in [[Vector2(2, 30), Vector2(20, 26)], [Vector2(94, 33), Vector2(76, 37)], [Vector2(16, 60), Vector2(28, 48)],
			[Vector2(80, 61), Vector2(68, 47)], [Vector2(22, 5), Vector2(31, 18)], [Vector2(73, 4), Vector2(66, 17)],
			[Vector2(50, 63), Vector2(45, 52)]]:
		_root(c, [middle.lerp(arm[0], 0.3), arm[1], arm[0]], [6.0, 3.0, 0.7])
	c.patch(c.blob(middle, Vector2(30, 19), 0.16, 7), "Parasite red dark")
	var inner: PackedByteArray = c.blob(middle + Vector2(-3, -2), Vector2(21, 12), 0.22, 6)
	c.patch(inner, "Parasite red shadow")
	# The hollow the boss stands in, and clots round it.
	c.patch(c.blob(middle + Vector2(3, 2), Vector2(12, 6.5), 0.14, 5), "Parasite red dark")
	for clot: Array in [[Vector2(31, 30), 3.5], [Vector2(56, 22), 2.6], [Vector2(65, 36), 3.0], [Vector2(40, 42), 2.2]]:
		c.patch(c.ellipse(clot[0], Vector2(clot[1], clot[1] * 0.7)), "Parasite red base")
		c.patch(c.ellipse(clot[0] + Vector2(-1, -1), Vector2(clot[1] * 0.4, clot[1] * 0.3)), "Parasite red light")


func _tendril(c: Canvas, main: PackedVector2Array, branches: Array) -> void:
	c.grounded = false
	for branch: PackedVector2Array in branches:
		_root(c, branch, [2.0, 1.2, 0.5])
	_root(c, main, [4.6, 3.4, 2.0, 0.6])


func _tendril_left(c: Canvas) -> void:
	_tendril(c, [Vector2(66, 16), Vector2(48, 12), Vector2(32, 21), Vector2(16, 20), Vector2(1, 11)],
			[PackedVector2Array([Vector2(40, 16), Vector2(32, 8), Vector2(21, 5)])])


func _tendril_right(c: Canvas) -> void:
	_tendril(c, [Vector2(-2, 17), Vector2(17, 22), Vector2(31, 12), Vector2(48, 13), Vector2(63, 24)],
			[PackedVector2Array([Vector2(24, 17), Vector2(33, 26), Vector2(45, 27)]),
			PackedVector2Array([Vector2(46, 13), Vector2(52, 6), Vector2(60, 4)])])


func _tendril_front_left(c: Canvas) -> void:
	_tendril(c, [Vector2(65, 3), Vector2(46, 8), Vector2(38, 19), Vector2(20, 20), Vector2(2, 30)],
			[PackedVector2Array([Vector2(39, 17), Vector2(40, 26), Vector2(33, 30)]),
			PackedVector2Array([Vector2(25, 19), Vector2(18, 11), Vector2(7, 11)])])


func _tendril_front_right(c: Canvas) -> void:
	_tendril(c, [Vector2(-1, 3), Vector2(15, 6), Vector2(29, 17), Vector2(46, 17), Vector2(62, 29)],
			[PackedVector2Array([Vector2(28, 16), Vector2(24, 25), Vector2(14, 28)])])


# --- Dead birds: the grey wader and the long tail of sunlit.gd's flying ones -----------------------------------------

func _bird_red(at: Vector2) -> Parasite.Options:
	var options := Parasite.Options.new()
	options.heavy_at = at
	options.light_at = at
	options.growth_scale = 0.45
	options.growths = 0
	options.cover = 0.25
	options.eye = Parasite.Eye.NEVER
	return options


## Lying on its side: one wing stuck up stiff with its feathers apart, the long neck stretched along the ground, the legs
## straight out behind.
func _dead_crane(c: Canvas) -> void:
	c.line([Vector2(8, 11), Vector2(4, 9), Vector2(1, 9)], DARK)
	c.line([Vector2(8, 13), Vector2(1, 13)], DARK)
	c.dot(1, 9, "Moonlight yellow shadow")
	c.dot(1, 13, "Moonlight yellow shadow")
	var wing: PackedByteArray = c.polygon([Vector2(17, 9), Vector2(14, 5), Vector2(6, 1), Vector2(8, 4), Vector2(5, 4),
			Vector2(8, 6.5), Vector2(6, 7.5), Vector2(11, 11)])
	c.form(wing, "Neutral", 1, 2, -1)
	c.form(c.polygon([Vector2(10, 9), Vector2(5, 11), Vector2(10, 13)]), "Neutral", 1, 1, -1)
	c.form(c.ellipse(Vector2(13.5, 11), Vector2(6.5, 3.5)), "Neutral", 2, 2)
	c.form(c.limb([Vector2(18, 11), Vector2(21, 9.5), Vector2(23, 11), Vector2(25, 12.5)], [1.8, 1.1, 1.0, 1.1]),
			"Neutral", 1, 1)
	c.form(c.ellipse(Vector2(25.5, 11.5), Vector2(2.8, 2.5)), "Neutral", 1, 1)
	c.form(c.polygon([Vector2(27.5, 10.5), Vector2(31.5, 13.5), Vector2(27, 13.5)]), "Moonlight yellow", 1, 1)
	c.line([Vector2(24, 11), Vector2(26, 11)], DARK)
	# A second, limp wing over the flank.
	var near: PackedByteArray = c.polygon([Vector2(17, 10), Vector2(11, 9), Vector2(7, 13.5), Vector2(10, 12.5),
			Vector2(11, 14), Vector2(16, 13)])
	c.form(near, "Neutral", 1, 1)


## On its back: the legs curled up in the air, the head fallen aside, the two long tail feathers splayed.
func _dead_longtail(c: Canvas) -> void:
	c.form(c.limb([Vector2(10, 10), Vector2(6, 7), Vector2(4, 6)], [1.2, 0.6, 0.6]), "Neutral", 1, 1, -1)
	c.form(c.ellipse(Vector2(3.5, 6), Vector2(2.8, 1.8), 25.0), "Neutral", 1, 1, -1)
	c.form(c.limb([Vector2(10, 12), Vector2(6, 12.5), Vector2(4, 12.5)], [1.2, 0.6, 0.6]), "Neutral", 1, 1)
	c.form(c.ellipse(Vector2(3.5, 12.5), Vector2(2.8, 1.7)), "Neutral", 1, 1)
	# The legs, thin and stiff in the air, with curled toes.
	for leg: Array in [[Vector2(13, 8), Vector2(12, 4), Vector2(10, 2), Vector2(9, 3)],
			[Vector2(17, 8), Vector2(18, 4), Vector2(20, 2), Vector2(21, 3)]]:
		c.line([leg[0], leg[1], leg[2]], "Neutral light")
		c.line([leg[1], leg[1] + Vector2(leg[2].x - leg[1].x, -3)], "Neutral base")
		c.line([leg[2], leg[3]], "Neutral base")
	var body: PackedByteArray = c.ellipse(Vector2(15, 10.5), Vector2(6.5, 4.0))
	c.form(body, "Neutral", 2, 2)
	c.patch(c.ellipse(Vector2(14.5, 8), Vector2(4.5, 2.2)), "Witch white shadow", body)
	var crest: PackedByteArray = c.polygon([Vector2(23, 10), Vector2(29, 7), Vector2(26, 11)])
	c.form(Canvas.join(c.ellipse(Vector2(23, 11), Vector2(3.6, 3.3)), crest), "Neutral", 1, 1)
	c.form(c.polygon([Vector2(24, 12.5), Vector2(29.5, 13), Vector2(24, 14.5)]), "Moonlight yellow", 1, 1)
	c.line([Vector2(22, 10), Vector2(24, 10)], DARK)
	var wing: PackedByteArray = c.polygon([Vector2(18, 10), Vector2(11, 11), Vector2(8, 14), Vector2(12, 13),
			Vector2(13, 14.5), Vector2(20, 12.5)])
	c.form(wing, "Neutral", 1, 1, -1)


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


func _fore_right(c: Canvas) -> void:
	c.grounded = false
	_feeler(c, [Vector2(164, 70), Vector2(136, 48), Vector2(140, 22), Vector2(122, 4)], [15, 10, 6, 0.7], true)
	_feeler(c, [Vector2(140, 102), Vector2(116, 66), Vector2(86, 58), Vector2(74, 30), Vector2(84, 20)], [17, 11, 7, 4, 0.7])
	_feeler(c, [Vector2(122, 104), Vector2(88, 84), Vector2(52, 88), Vector2(30, 68), Vector2(34, 58)], [14, 9, 6, 4, 0.7])
	_feeler(c, [Vector2(162, 82), Vector2(142, 62), Vector2(112, 40), Vector2(108, 24)], [14, 9, 5, 0.7])
	_feeler(c, [Vector2(80, 102), Vector2(48, 92), Vector2(22, 94), Vector2(2, 82)], [11, 7, 4, 0.7])
	_bud(c, Vector2(144, 90), 32.0)
