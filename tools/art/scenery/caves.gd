extends "res://tools/art/scenery/scenery_builder.gd"
## The caves' scenery (rooms 4-5): jagged grey rock, rock pillars, a boulder for a gate, a shrine to an unknown god.
##   $GODOT --headless --path . -s tools/art/scenery/caves.gd -- <folder> [part of a name]

const DARK := "Neutral dark"
const SHADOW := "Neutral shadow"
const BASE := "Neutral base"
const LIGHT := "Neutral light"
## Where a side piece and a corner of the floor edge meet the front pieces: the depth of the rock behind the stones.
const EDGE_JOIN := 17.0

const SKULL: PackedStringArray = [
	"..oooooo..",
	".oWWWWWwo.",
	"oWWWWWWWwo",
	"oWooWWooWo",
	"oWooWWooWo",
	".oWWWWWwo.",
	"..oWWWwo..",
	"..oWWwwo..",
	"...oooo...",
]
const BONE: PackedStringArray = [
	".oooo.",
	"oWWWwo",
	"oWWWwo",
	".oWwo.",
	".oWwo.",
	".oWwo.",
	".oWwo.",
	"oWWWwo",
	"oWWwwo",
	".oooo.",
]
const BONE_KEY: Dictionary[String, String] = {"o": DARK, "W": "Witch white light", "w": "Witch white base"}
const FLAME: PackedStringArray = [
	".Y.",
	".Y.",
	"YLY",
	"YLY",
]
const FLAME_KEY: Dictionary[String, String] = {"Y": "Moonlight yellow base", "L": "Moonlight yellow light"}
const TUFT: PackedStringArray = [
	".......o........",
	"...o..olo.......",
	"..olo.obo..oo...",
	"..obo.obo.olo...",
	"...obooboobo....",
	".oo.obobbobo....",
	"olboobdbbdo.....",
	".obbobdbdbo.....",
	"..obbbdbdbo.....",
	"...oddddddo.....",
	"....oooooo......",
]
const TUFT_KEY: Dictionary[String, String] = {"o": DARK, "d": "Moss dark", "b": "Moss shadow", "l": "Moss light"}


func _draw_all() -> void:
	_walls()
	_columns()
	_gates()
	_floor()
	_small()
	_foreground()
	_finds()


func _walls() -> void:
	var wide := Vector2i(50, 34)
	piece("walls/caves_low_wall_1", wide, _low_wall_1)
	piece("walls/caves_low_wall_2", wide, _low_wall_2)
	piece("walls/caves_low_wall_3", wide, _low_wall_3)
	piece("walls/caves_low_wall_4", wide, _low_wall_4)
	var narrow := Vector2i(28, 34)
	piece("walls/caves_low_wall_narrow_1", narrow, _low_wall_narrow_1)
	piece("walls/caves_low_wall_narrow_2", narrow, _low_wall_narrow_2)
	piece("walls/caves_low_wall_narrow_3", narrow, _low_wall_narrow_3)
	piece("walls/caves_low_wall_end", Vector2i(28, 24), _low_wall_end)


## A pointed rock: the foot from [param left] to [param right] on the piece's bottom, the tip at [param tip]. A light facet
## under the tip on the upper left, the face right of the ridge in shadow.
func _rock(c: Canvas, left: float, right: float, tip: Vector2, step: int = 0) -> void:
	var foot: float = c.size.y - 1.0
	var height: float = foot - tip.y
	var wide: float = right - left
	var shoulder := Vector2(left + wide * 0.12, foot - height * c.rng.randf_range(0.42, 0.56))
	var hip := Vector2(right - wide * 0.1, foot - height * c.rng.randf_range(0.36, 0.55))
	var silhouette := PackedVector2Array([Vector2(left, foot), Vector2(left, foot - height * 0.24), shoulder,
			tip + Vector2(-1.5, 1.0), tip + Vector2(1.0, 0.0), hip, Vector2(right, foot - height * 0.16), Vector2(right, foot)])
	var mask: PackedByteArray = c.polygon(silhouette)
	var colours: Array[String] = [DARK, SHADOW, BASE, LIGHT]
	var base: String = colours[2 + step]
	var lit: String = colours[3 + step]
	var shade: String = colours[1 + step]
	c.outline(mask)
	c.patch(mask, base)
	var ridge: float = left + wide * c.rng.randf_range(0.55, 0.64)
	var waist: float = foot - height * c.rng.randf_range(0.4, 0.5)
	# The lit facet under the tip.
	c.patch(c.polygon([tip + Vector2(1.0, -1.0), Vector2(ridge, tip.y + height * 0.12), Vector2(ridge - 1.5, waist),
			Vector2(left + wide * 0.24, waist + 1.0), shoulder + Vector2(-2.0, 0.0), tip + Vector2(-3.0, 0.0)]), lit, mask)
	# The face in shadow.
	c.patch(c.polygon([tip + Vector2(1.0, -1.0), Vector2(ridge, tip.y + height * 0.14), Vector2(ridge - 1.0, waist),
			Vector2(ridge + 1.0, foot + 1.0), Vector2(right + 2.0, foot + 1.0), Vector2(right + 2.0, tip.y - 2.0)]), shade, mask)
	# A light left edge and a dark line along the ground.
	for y: int in c.size.y:
		for x: int in c.size.x:
			if c.inside(mask, x, y) and not c.inside(mask, x - 1, y) and y < waist + height * 0.12:
				c.dot(x, y, lit, mask)
	c.patch(c.rect(Rect2(left, foot - 1.0, wide, 1.0)), shade, mask)


func _low_wall_1(c: Canvas) -> void:
	_rock(c, 16, 36, Vector2(30, 2))
	_rock(c, 1, 17, Vector2(13, 14))
	_rock(c, 31, 49, Vector2(43, 9))


func _low_wall_2(c: Canvas) -> void:
	_rock(c, 2, 22, Vector2(10, 4))
	_rock(c, 29, 49, Vector2(37, 7))
	_rock(c, 17, 33, Vector2(27, 17))
	_rock(c, 1, 11, Vector2(6, 24))


func _low_wall_3(c: Canvas) -> void:
	_rock(c, 9, 27, Vector2(19, 9))
	_rock(c, 28, 46, Vector2(36, 1))
	_rock(c, 1, 15, Vector2(7, 18))
	_rock(c, 21, 37, Vector2(28, 19))
	_rock(c, 38, 49, Vector2(45, 17))


func _low_wall_4(c: Canvas) -> void:
	_rock(c, 24, 42, Vector2(33, 11))
	_rock(c, 4, 30, Vector2(17, 6))
	_rock(c, 35, 49, Vector2(44, 15))
	_rock(c, 1, 12, Vector2(5, 23))
	_rock(c, 22, 33, Vector2(29, 25))
	c.line([Vector2(12, 24), Vector2(15, 22), Vector2(17, 23)], SHADOW)


func _low_wall_narrow_1(c: Canvas) -> void:
	_rock(c, 5, 25, Vector2(17, 2))
	_rock(c, 1, 17, Vector2(9, 18))
	_rock(c, 16, 27, Vector2(22, 23))


func _low_wall_narrow_2(c: Canvas) -> void:
	_rock(c, 2, 22, Vector2(9, 7))
	_rock(c, 12, 27, Vector2(21, 14))


func _low_wall_narrow_3(c: Canvas) -> void:
	_rock(c, 9, 27, Vector2(19, 6))
	_rock(c, 1, 14, Vector2(8, 12))
	_rock(c, 8, 21, Vector2(14, 24))


func _low_wall_end(c: Canvas) -> void:
	_rock(c, 2, 18, Vector2(11, 7))
	_rock(c, 13, 27, Vector2(20, 14))


# --- Columns ---------------------------------------------------------------------------------------------------------

func _columns() -> void:
	# The parasite's lumps sit well inside the canvas: at the top or bottom they would be cut off flat.
	piece("walls/caves_column_foot", Vector2i(48, 24), _column_foot.bind(28.0, false), true, _growth_at(Vector2(22, 14)))
	_hand_infected("walls/caves_column_shaft", Vector2i(28, 64), _column_shaft, _red_shaft.bind(1.0))
	_hand_infected("walls/caves_column_back", Vector2i(28, 64), _column_back, _red_back)
	piece("walls/caves_column_wide_foot", Vector2i(68, 34), _column_foot.bind(40.0, true), true, _growth_at(Vector2(33, 19)))
	_hand_infected("walls/caves_column_wide_shaft", Vector2i(40, 64), _column_shaft, _red_shaft.bind(3.4))


func _growth_at(at: Vector2) -> Parasite.Options:
	var options := Parasite.Options.new()
	options.heavy_at = at
	options.light_at = at
	return options


## The edges of a shaft [param width] wide at row [param y]: waves of 64 rows, so it repeats, and none at row 0, where the
## foot takes it over.
func _shaft_edges(width: float, y: float, seed_turn: float) -> Vector2:
	var a: float = TAU * y / 64.0
	var left: float = 2.0 + 1.3 * (sin(a * 1.0 + seed_turn) - sin(seed_turn)) + 0.6 * sin(a * 3.0)
	var right: float = width - 2.0 + 1.3 * (sin(a * 2.0 + seed_turn) - sin(seed_turn)) - 0.6 * sin(a * 3.0)
	return Vector2(clampf(left, 1.0, 5.0), clampf(right, width - 5.0, width - 1.0))


## Three flat bands across each row: light, base, shadow. The light's and shadow's borders wander a little.
func _round(c: Canvas, mask: PackedByteArray) -> void:
	var colours: Array[String] = [DARK, SHADOW, BASE, LIGHT]
	for y: int in c.size.y:
		var from: int = -1
		var turn: float = TAU * y / 64.0
		for x: int in c.size.x + 1:
			var here: bool = x < c.size.x and mask[y * c.size.x + x] == 1
			if here and from < 0:
				from = x
			elif not here and from >= 0:
				var wide: float = x - from
				var lit_to: float = from + maxf(wide * 0.13, 2.0) + 0.8 * sin(turn * 2.0)
				var dark_from: float = from + wide * 0.64 + 1.4 * sin(turn)
				for at: int in range(from, x):
					var shade: int = 3 if at + 0.5 < lit_to else 2 if at + 0.5 < dark_from else 1
					c.dot(at, y, colours[shade])
				from = -1


func _cracks_on_shaft(c: Canvas, mask: PackedByteArray) -> void:
	var w: float = c.size.x
	c.line([Vector2(w * 0.5, 9), Vector2(w * 0.62, 12), Vector2(w * 0.72, 11)], SHADOW, mask)
	c.line([Vector2(w * 0.72, 11), Vector2(w * 0.84, 13)], DARK, mask)
	c.line([Vector2(3, 38), Vector2(w * 0.25, 41), Vector2(w * 0.36, 40), Vector2(w * 0.46, 43)], SHADOW, mask)
	c.line([Vector2(w - 3, 52), Vector2(w * 0.74, 55)], DARK, mask)


func _shaft_mask(c: Canvas, width: float, seed_turn: float) -> PackedByteArray:
	var mask: PackedByteArray = c.nothing()
	for y: int in c.size.y:
		var edge: Vector2 = _shaft_edges(width, y, seed_turn)
		for x: int in range(roundi(edge.x), roundi(edge.y)):
			mask[y * c.size.x + x] = 1
	return mask


func _column_shaft(c: Canvas) -> void:
	c.repeat_y = true
	var mask: PackedByteArray = _shaft_mask(c, c.size.x, 1.0)
	c.outline(mask)
	_round(c, mask)
	_cracks_on_shaft(c, mask)


## The second drawing just behind the shaft: a darker, more broken rib of rock.
func _column_back(c: Canvas) -> void:
	c.repeat_y = true
	var mask: PackedByteArray = _shaft_mask(c, c.size.x, 3.6)
	c.outline(mask)
	# Flat and dim, a narrow lit edge only: it stands in the shaft's shadow.
	c.patch(mask, SHADOW)
	for y: int in c.size.y:
		var edge: Vector2 = _shaft_edges(c.size.x, y, 3.6)
		c.patch(c.rect(Rect2(roundi(edge.x), y, 3, 1)), BASE, mask)
	c.line([Vector2(8, 20), Vector2(13, 24), Vector2(19, 23)], DARK, mask)
	c.line([Vector2(4, 50), Vector2(10, 47)], DARK, mask)


## What follows a whole shaft downwards: its first rows again, flaring into the ground, and rubble round them.
func _column_foot(c: Canvas, width: float, wide: bool) -> void:
	var from: float = (c.size.x - width) * 0.5
	var foot: int = c.size.y - 1
	var mask: PackedByteArray = c.nothing()
	for y: int in foot:
		var edge: Vector2 = _shaft_edges(width, y, 1.0)
		var flare: float = pow(float(y) / foot, 3.0) * (6.0 if wide else 4.0)
		for x: int in range(roundi(from + edge.x - flare), roundi(from + edge.y + flare)):
			mask[y * c.size.x + x] = 1
	# The top row goes on into the shaft: no outline above it, the canvas ends there.
	c.outline(mask)
	_round(c, mask)
	if wide:
		_rock(c, 1, 23, Vector2(14, 14))
		_rock(c, 46, 67, Vector2(56, 17))
		_rock(c, 16, 29, Vector2(23, 25))
		_rock(c, 36, 50, Vector2(42, 23))
	else:
		_rock(c, 1, 18, Vector2(12, 9))
		_rock(c, 30, 47, Vector2(39, 12))


# --- The parasite by hand --------------------------------------------------------------------------------------------

## A piece whose red layer is drawn here: on pieces that repeat or frame the screen, the kit's patches are cut off flat or
## too loud. [param red] is a func(layer, clean, level).
func _hand_infected(path: String, size: Vector2i, draw: Callable, red: Callable) -> void:
	piece(path, size, draw, false)
	if not _wanted(path):
		return
	var clean := Canvas.new(size, hash(path))
	draw.call(clean)
	for level: int in [Parasite.LIGHT, Parasite.HEAVY]:
		var layer := Canvas.new(size, hash([path, level]))
		layer.grounded = false
		layer.repeat_x = clean.repeat_x
		layer.repeat_y = clean.repeat_y
		red.call(layer, clean, level)
		_write("%s_infected_%d" % [path, level], [PxoWriter.Layer.new("Drawing", [clean.image]),
				PxoWriter.Layer.new("Parasite", [layer.image])])


## A vein climbing from row [param from] to row [param to] (upwards is smaller): it winds in whole waves of 64 rows round
## [param middle], [param thick] pixels at its thickest. Over all 64 rows it goes on into itself; shorter, its ends taper.
func _climb(c: Canvas, from: int, to: int, middle: float, sway: float, thick: float, turn: float) -> PackedByteArray:
	var mask: PackedByteArray = c.nothing()
	var whole: bool = from == 0 and to == 64
	for y: int in range(from, to):
		var a: float = TAU * y / 64.0
		var x: float = middle + sway * sin(a + turn) + 1.4 * sin(a * 3.0 + turn * 2.0)
		var wide: float = thick * (0.75 + 0.25 * sin(a * 2.0 + turn * 3.0))
		if not whole:
			wide *= clampf(mini(y - from, to - 1 - y) / 9.0, 0.0, 1.0)
		var left: int = roundi(x - wide * 0.5)
		for dx: int in maxi(roundi(wide), 1):
			mask[y * c.size.x + clampi(left + dx, 2, c.size.x - 3)] = 1
	return mask


## Where the vein of [method _climb] is at row [param y].
func _climb_at(y: int, middle: float, sway: float, turn: float) -> Vector2:
	var a: float = TAU * y / 64.0
	return Vector2(middle + sway * sin(a + turn) + 1.4 * sin(a * 3.0 + turn * 2.0), y)


## A small swelling on a vein, with two stubs.
func _lump(c: Canvas, at: Vector2, radius: float, step: int = 0) -> void:
	var mask: PackedByteArray = c.blob(at, Vector2(radius, radius * 0.85), 0.14, 3)
	mask = Canvas.join(mask, c.limb([at, at + Vector2(-radius, -radius * 0.9)], [1.2, 0.6]))
	mask = Canvas.join(mask, c.limb([at, at + Vector2(radius * 0.7, -radius * 1.3)], [1.0, 0.6]))
	c.form(mask, Parasite.RED, 1, 2, step, Parasite.EDGE)
	c.dot(int(at.x - radius * 0.4), int(at.y - radius * 0.3), Parasite.RED + " light")


func _red_shaft(c: Canvas, _clean: Canvas, level: int, turn: float) -> void:
	var w: float = c.size.x
	var sway: float = w * 0.17
	if level == Parasite.LIGHT:
		var mask: PackedByteArray = _climb(c, 6, 60, w * 0.45, sway, 2.0, turn)
		var fork: Vector2 = _climb_at(34, w * 0.45, sway, turn)
		mask = Canvas.join(mask, c.limb([fork, fork + Vector2(5, -4), fork + Vector2(6, -10)], [0.8, 0.6]))
		c.form(mask, Parasite.RED, 0, 1, -1, Parasite.EDGE)
		_lump(c, _climb_at(27, w * 0.45, sway, turn), 2.6)
		return
	var middle: float = w * 0.48
	var main: PackedByteArray = _climb(c, 0, 64, middle, sway, 4.0, turn)
	main = Canvas.join(main, _climb(c, 17, 53, w * 0.6, -w * 0.2, 2.4, turn + 0.7))
	for tendril: Array in [[13, -1.0], [56, 1.0]]:
		var root: Vector2 = _climb_at(tendril[0], middle, sway, turn)
		var side: float = tendril[1]
		main = Canvas.join(main, c.limb([root, root + Vector2(side * w * 0.17, -1), root + Vector2(side * w * 0.24, -7)],
				[1.3, 0.9, 0.5]))
	c.form(main, Parasite.RED, 1, 1, -1, Parasite.EDGE)
	_lump(c, _climb_at(44, middle, sway, turn) + Vector2(-1, 0), w * 0.15)
	_lump(c, _climb_at(20, middle, sway, turn) + Vector2(1, 0), w * 0.12)


## The rib behind a shaft shows its right side only, in the shadow: one dim vein.
func _red_back(c: Canvas, _clean: Canvas, level: int) -> void:
	if level == Parasite.LIGHT:
		c.form(_climb(c, 12, 52, 20.0, 2.0, 1.6, 2.0), Parasite.RED, 0, 0, -1, Parasite.EDGE)
		return
	c.form(_climb(c, 0, 64, 19.0, 3.0, 3.0, 2.0), Parasite.RED, 0, 1, -1, Parasite.EDGE)
	_lump(c, _climb_at(39, 19.0, 3.0, 2.0), 3.0, -1)


# --- Gates -----------------------------------------------------------------------------------------------------------

## Gates are always free of the parasite.
func _gates() -> void:
	piece("gates/caves_gate_closed", Vector2i(72, 64), _gate_closed, false)
	piece("gates/caves_gate_open", Vector2i(96, 64), _gate_open, false)


## The rock arch both gates share; the opening's middle is at x = 36 in both.
func _arch(c: Canvas) -> PackedByteArray:
	var mask: PackedByteArray = c.polygon([Vector2(2.5, 63), Vector2(2.5, 54), Vector2(1, 48), Vector2(4, 43),
			Vector2(6.5, 42.5), Vector2(4.5, 40), Vector2(4, 25), Vector2(8, 22), Vector2(13, 17), Vector2(15.5, 8),
			Vector2(18, 6), Vector2(30, 5.5), Vector2(37.5, 1), Vector2(43, 3.5), Vector2(50, 6.5), Vector2(57, 8),
			Vector2(60, 20), Vector2(64, 23), Vector2(68.5, 27), Vector2(67, 40), Vector2(66, 42), Vector2(71, 48),
			Vector2(70.5, 58), Vector2(69, 63)])
	c.form(mask, "Neutral", 3, 7)
	for crack: Array in [[Vector2(16, 8), Vector2(20, 17)], [Vector2(51, 7), Vector2(47, 16)], [Vector2(3, 43), Vector2(12, 44)],
			[Vector2(60, 40), Vector2(70, 42)], [Vector2(29, 6), Vector2(31, 11)], [Vector2(62, 52), Vector2(66, 54)]]:
		c.line(PackedVector2Array(crack), SHADOW, mask)
	return mask


## The way through, as tall as an arch: [param grown] 0 is its full size.
func _opening(c: Canvas, half: float, top: float) -> PackedByteArray:
	var spring: float = top + half
	return Canvas.join(c.ellipse(Vector2(35.5, spring), Vector2(half, half)),
			c.rect(Rect2(35.5 - half, spring, half * 2.0, 64.0 - spring)))


func _boulder(c: Canvas, at: Vector2) -> void:
	var points := PackedVector2Array()
	for point: Vector2 in [Vector2(5, 41), Vector2(1, 32), Vector2(0.5, 21), Vector2(3, 13), Vector2(8, 6), Vector2(14, 2),
			Vector2(20, 0.5), Vector2(31, 2), Vector2(39, 11), Vector2(43, 22), Vector2(42, 32), Vector2(37, 41)]:
		points.append(at + point)
	var mask: PackedByteArray = c.polygon(points)
	c.outline(mask)
	c.patch(mask, BASE)
	c.patch(c.polygon([at + Vector2(8, 6), at + Vector2(15, 1), at + Vector2(31, 1), at + Vector2(28, 18), at + Vector2(20, 18),
			at + Vector2(13, 20), at + Vector2(10, 13)]), LIGHT, mask)
	c.patch(c.polygon([at + Vector2(31, 0), at + Vector2(27, 19), at + Vector2(30, 30), at + Vector2(26, 43),
			at + Vector2(46, 43), at + Vector2(46, 0)]), SHADOW, mask)
	for y: int in c.size.y:
		for x: int in c.size.x:
			if c.inside(mask, x, y) and not c.inside(mask, x - 1, y) and y < at.y + 26:
				c.dot(x, y, LIGHT)
	c.patch(c.rect(Rect2(at.x, c.size.y - 2, 44, 1)), SHADOW, mask)
	c.line([at + Vector2(7, 31), at + Vector2(11, 29), at + Vector2(14, 28), at + Vector2(15, 33)], SHADOW, mask)


func _gate_closed(c: Canvas) -> void:
	_arch(c)
	var hole: PackedByteArray = _opening(c, 22.5, 14.0)
	c.patch(hole, DARK)
	_boulder(c, Vector2(14, 22))


func _gate_open(c: Canvas) -> void:
	_arch(c)
	var hole: PackedByteArray = _opening(c, 22.5, 14.0)
	c.outline(hole)
	c.patch(hole, "Moonlight yellow shadow")
	c.patch(_opening(c, 17.5, 21.0), "Moonlight yellow base", hole)
	c.patch(_opening(c, 10.5, 34.0), "Moonlight yellow light", hole)
	_boulder(c, Vector2(51.5, 22))


# --- Floor: cracks and the hanging edge ------------------------------------------------------------------------------

func _floor() -> void:
	_hand_infected("floor/caves_cracks", Vector2i(32, 32), _cracks, _red_cracks)
	piece("floor/caves_edge_front_1", Vector2i(32, 40), _edge_front.bind([[0, 15, 13, 0], [15, 32, 18, 2]], 1))
	piece("floor/caves_edge_front_2", Vector2i(32, 32), _edge_front.bind([[0, 9, 9, 1], [9, 26, 15, 0], [26, 32, 8, 3]], 2))
	piece("floor/caves_edge_front_3", Vector2i(32, 46), _edge_front.bind([[0, 21, 22, 1], [21, 32, 10, 0]], 3), true,
			Parasite.Options.shaped(Parasite.Shape.DRIPS))
	piece("floor/caves_edge_front_4", Vector2i(32, 36), _edge_front.bind([[0, 11, 16, 3], [11, 19, 8, 0], [19, 32, 14, 1]], 4))
	piece("floor/caves_edge_left_1", Vector2i(32, 30), _edge_side.bind(true, 1))
	piece("floor/caves_edge_left_2", Vector2i(32, 48), _edge_side.bind(true, 2))
	piece("floor/caves_edge_right_1", Vector2i(32, 46), _edge_side.bind(false, 3))
	piece("floor/caves_edge_right_2", Vector2i(32, 26), _edge_side.bind(false, 4))
	piece("floor/caves_edge_corner_left", Vector2i(32, 46), _edge_corner.bind(true))
	piece("floor/caves_edge_corner_right", Vector2i(32, 42), _edge_corner.bind(false))


## A few short hairlines of different lengths and directions, unevenly spread: nothing a repeat could be read from.
func _cracks(c: Canvas) -> void:
	c.repeat_x = true
	c.repeat_y = true
	for crack: Array in [[Vector2(3, 5), Vector2(6, 8), Vector2(8, 8), Vector2(10, 10)], [Vector2(23, 2), Vector2(21, 6), Vector2(22, 7), Vector2(20, 10)],
			[Vector2(14, 19), Vector2(17, 21), Vector2(20, 20), Vector2(23, 22)], [Vector2(5, 26), Vector2(6, 29)]]:
		c.line(PackedVector2Array(crack), "Dungeon cold dark")


## Thin veins that start in the cracks and creep on, over the tile's edges too; no lump.
func _red_cracks(c: Canvas, _clean: Canvas, level: int) -> void:
	var veins: Array[Array] = [
		[Vector2(10, 10), Vector2(13, 11), Vector2(12, 14), Vector2(14, 19), Vector2(17, 21)],
		[Vector2(23, 22), Vector2(27, 24), Vector2(30, 23), Vector2(34, 26)],
	]
	if level == Parasite.HEAVY:
		veins.append_array([
			[Vector2(6, 8), Vector2(2, 11), Vector2(-2, 10), Vector2(-5, 14)],
			[Vector2(20, 10), Vector2(17, 12), Vector2(12, 14)],
			[Vector2(6, 29), Vector2(9, 32), Vector2(8, 35), Vector2(11, 38)],
			[Vector2(23, 2), Vector2(26, 0), Vector2(25, -3), Vector2(28, -6)],
			[Vector2(17, 21), Vector2(18, 25), Vector2(16, 28)],
		])
	for vein: Array in veins:
		c.line(PackedVector2Array(vein), Parasite.RED + " shadow")
		# A brighter stretch near its root.
		c.line(PackedVector2Array(vein.slice(0, 2)), Parasite.RED + (" base" if level == Parasite.HEAVY else " shadow"))


## The rock behind the stones, from the floor down to a jagged line: [param points] are its lower side, left to right.
func _under(c: Canvas, points: Array[Vector2], left: float = -3.0, right: float = 35.0) -> void:
	var shape := PackedVector2Array([Vector2(left, -2)])
	shape.append_array(PackedVector2Array(points))
	shape.append(Vector2(right, -2))
	var mask: PackedByteArray = c.polygon(shape)
	c.outline(mask)
	c.patch(mask, SHADOW)
	# Its lower part falls into the dark.
	var lower := PackedByteArray(mask)
	for y: int in c.size.y:
		for x: int in c.size.x:
			lower[y * c.size.x + x] = 1 if c.inside(mask, x, y) and not c.inside(mask, x, mini(y + 5, c.size.y - 1)) else 0
			if y + 5 >= c.size.y:
				lower[y * c.size.x + x] = mask[y * c.size.x + x]
	c.patch(lower, "Dungeon cold dark")


## One block of the rim: from [param left] to [param right], [param deep] pixels down; [param drop] lowers its top.
func _stone(c: Canvas, left: float, right: float, deep: float, drop: float, skew: float = 0.0) -> void:
	var wide: float = right - left
	var mask: PackedByteArray = c.polygon([Vector2(left, drop), Vector2(right, drop),
			Vector2(right - wide * 0.08, drop + deep * 0.6), Vector2(right - wide * 0.3 + skew, drop + deep),
			Vector2(left + wide * 0.34 + skew, drop + deep * 0.86), Vector2(left + 1.0, drop + deep * 0.42)])
	c.outline(mask)
	c.patch(mask, BASE)
	c.patch(c.polygon([Vector2(right - wide * 0.22, drop), Vector2(right + 2, drop), Vector2(right + 2, drop + deep + 2),
			Vector2(right - wide * 0.45 + skew, drop + deep + 2), Vector2(right - wide * 0.3, drop + deep * 0.55)]), SHADOW, mask)
	for x: int in range(floori(left), ceili(right)):
		for y: int in range(floori(drop), c.size.y):
			if c.inside(mask, x, y):
				c.dot(x, y, LIGHT)
				break
	for y: int in range(floori(drop), floori(drop + deep * 0.5)):
		for x: int in range(maxi(floori(left), 0), c.size.x):
			if c.inside(mask, x, y):
				c.dot(x, y, LIGHT)
				break


## [param stones]: left, right, depth and drop of each block; blocks of unequal size, never a laid row.
func _edge_front(c: Canvas, stones: Array, variant: int) -> void:
	c.grounded = false
	var h: float = c.size.y
	# Broken ledges, not fangs: short flat stretches between steep breaks.
	var lows: Array[Array] = [
		[Vector2(3, 24), Vector2(8, 25), Vector2(10, 35), Vector2(14, 36), Vector2(16, 27), Vector2(24, 28), Vector2(27, 21)],
		[Vector2(5, 22), Vector2(12, 21), Vector2(15, 27), Vector2(21, 28), Vector2(23, 23), Vector2(29, 22)],
		[Vector2(2, 25), Vector2(9, 27), Vector2(13, 34), Vector2(17, 33), Vector2(19, 43), Vector2(23, 42), Vector2(26, 26)],
		[Vector2(4, 28), Vector2(9, 29), Vector2(11, 23), Vector2(18, 25), Vector2(20, 33), Vector2(26, 31), Vector2(28, 23)],
	]
	var points: Array[Vector2] = [Vector2(-3, EDGE_JOIN)]
	for point: Vector2 in lows[variant - 1]:
		points.append(Vector2(point.x, minf(point.y, h - 1.5)))
	points.append(Vector2(35, EDGE_JOIN))
	_under(c, points)
	var deeper: Array[Vector2] = [Vector2(12, 17), Vector2(3, 15), Vector2(23, 20), Vector2(15, 19)]
	var at: Vector2 = deeper[variant - 1]
	_stone(c, at.x, at.x + 9.0, 7.0, at.y - 4.0, -1.0)
	for stone: Array in stones:
		_stone(c, stone[0] + 0.5, stone[1] - 0.5, stone[2], stone[3], 1.0 if variant % 2 == 0 else -1.0)
	c.line([Vector2(4 + variant * 4, 21), Vector2(6 + variant * 4, 25)], DARK)


## [param points] as they are for the left side, mirrored for the right one.
func _sided(points: Array, left: bool) -> PackedVector2Array:
	var out := PackedVector2Array()
	for point: Vector2 in points:
		out.append(point if left else Vector2(32.0 - point.x, point.y))
	return out


## The broad rock under a side edge or a corner: the face right of the [param ridge] is in the dark.
func _mass(c: Canvas, silhouette: PackedVector2Array, ridge: PackedVector2Array) -> void:
	var mask: PackedByteArray = c.polygon(silhouette)
	c.outline(mask)
	c.patch(mask, SHADOW)
	var dark := PackedVector2Array(ridge)
	dark.append_array(PackedVector2Array([Vector2(40, c.size.y + 2), Vector2(40, -2)]))
	c.patch(c.polygon(dark), "Dungeon cold dark", mask)


## A side edge: one rock that hangs on the outer side and narrows inwards to an uneven point, stones of unlike sizes on it.
func _edge_side(c: Canvas, left: bool, variant: int) -> void:
	c.grounded = false
	var h: float = c.size.y
	var lean: float = [0.0, 2.0, -2.0, 3.0][variant - 1]
	# The narrow pieces are drawn in about their middle, so no two stick out alike.
	var narrow: float = [1.0, 0.62, 0.8, 1.0][variant - 1]
	var shape: Array = [Vector2(7, 4), Vector2(3, 10), Vector2(4 + lean * 0.5, h * 0.42),
			Vector2(8, h * 0.54), Vector2(8 + lean, h * 0.7), Vector2(12 + lean, h * 0.78), Vector2(15 + lean, h - 1.5),
			Vector2(18 + lean, h * 0.82), Vector2(21, h * 0.74), Vector2(23, h * 0.52), Vector2(28, h * 0.34), Vector2(26, 4)]
	for i: int in shape.size():
		shape[i].x = 16.0 + (shape[i].x - 16.0) * narrow
	var silhouette: PackedVector2Array = _sided(shape, left)
	var at: float = (16.0 + lean) if left else (20.0 - lean)
	_mass(c, silhouette, [Vector2(at + 3, -2), Vector2(at, h * 0.45), Vector2(at + 2, h * 0.62),
			Vector2(16 + (lean if left else -lean), h + 1)])
	# Left, right, depth, drop: given for the left side.
	var stones: Array = [
		[[2, 20, 15, 0], [19, 28, 8, 2], [8, 15, 7, 17]],
		[[3, 13, 9, 1], [11, 28, 16, 4], [5, 12, 7, 15]],
		[[4, 26, 13, 0], [6, 17, 11, 14]],
		[[2, 12, 11, 2], [12, 25, 9, 0], [9, 16, 6, 13]],
	][variant - 1]
	for stone: Array in stones:
		var near: float = 16.0 + (stone[0] - 16.0) * narrow
		var far: float = 16.0 + (stone[1] - 16.0) * narrow
		var from: float = near if left else 32.0 - far
		var to: float = far if left else 32.0 - near
		_stone(c, from, to, stone[2], stone[3], -1.5 if left else 1.5)


## The corner of the front and a side edge: one big boulder wraps round it, the rock under it goes on into the front pieces.
func _edge_corner(c: Canvas, left: bool) -> void:
	c.grounded = false
	var h: float = c.size.y
	var silhouette: PackedVector2Array = _sided([Vector2(8, 4), Vector2(3, 13), Vector2(5, 23), Vector2(10, 27),
			Vector2(12, h - 9.0), Vector2(18, h - 1.5), Vector2(21, h - 10.0), Vector2(27, 29), Vector2(29, 24),
			Vector2(35, EDGE_JOIN), Vector2(35, 3), Vector2(22, 3)], left)
	_mass(c, silhouette, [Vector2(23, -2), Vector2(19, 24), Vector2(20, 30), Vector2(18 if left else 14, h + 1)])
	if left:
		_stone(c, 22.5, 31.5, 13, 1, -1.0)
	else:
		_stone(c, 0.5, 9.5, 12, 2, 1.0)
	var boulder: PackedByteArray = c.polygon(_sided([Vector2(4, 0), Vector2(21, 0), Vector2(24.5, 5), Vector2(23, 15),
			Vector2(17, 23), Vector2(10, 22), Vector2(3, 17), Vector2(1, 8)], left))
	var from: float = 1.0 if left else 7.5
	c.outline(boulder)
	c.patch(boulder, BASE)
	c.patch(c.polygon([Vector2(from + 17, -1), Vector2(from + 25, -1), Vector2(from + 25, 24), Vector2(from + 9, 24),
			Vector2(from + 15, 14)]), SHADOW, boulder)
	for y: int in c.size.y:
		for x: int in c.size.x:
			if c.inside(boulder, x, y) and (not c.inside(boulder, x, y - 1) or not c.inside(boulder, x, y - 2)
					or (y < 15 and not c.inside(boulder, x - 1, y))):
				c.dot(x, y, LIGHT)
	c.line([Vector2(from + 5, 12), Vector2(from + 8, 11), Vector2(from + 10, 14)], SHADOW, boulder)


# --- Edge strip, clusters --------------------------------------------------------------------------------------------

func _small() -> void:
	piece("props/caves_edge_stone_1", Vector2i(14, 9), _edge_stone_1)
	piece("props/caves_edge_stone_2", Vector2i(20, 12), _edge_stone_2)
	piece("props/caves_edge_plant_1", Vector2i(16, 11), _edge_plant)
	piece("clusters/caves_mushrooms_1", Vector2i(16, 12), _mushrooms.bind([[5.0, 4.0, 4.0], [12.0, 7.0, 3.0]]))
	piece("clusters/caves_mushrooms_2", Vector2i(12, 9), _mushrooms.bind([[3.5, 5.0, 2.5], [8.0, 3.0, 3.0]]))
	piece("clusters/caves_pebbles_1", Vector2i(18, 7), _pebbles.bind([[5.5, 3.0], [11.0, 2.0], [15.0, 1.2]]))
	piece("clusters/caves_pebbles_2", Vector2i(12, 8), _pebbles.bind([[7.0, 3.5], [2.5, 1.5]]))


func _edge_stone_1(c: Canvas) -> void:
	_rock(c, 1, 9, Vector2(5, 1))
	_rock(c, 7, 13, Vector2(10, 4))


func _edge_stone_2(c: Canvas) -> void:
	_rock(c, 5, 15, Vector2(11, 1))
	_rock(c, 1, 8, Vector2(4, 6))
	_rock(c, 12, 19, Vector2(16, 5))


## A tuft of cave grass rooted in front of a small stone.
func _edge_plant(c: Canvas) -> void:
	c.form(c.blob(Vector2(11, 8), Vector2(3.6, 2.4), 0.1, 3), "Neutral", 1, 2)
	c.stamp(Vector2i(0, 0), TUFT, TUFT_KEY)


## [param caps]: middle x, top y of the stalk's cap and the cap's half width.
func _mushrooms(c: Canvas, caps: Array) -> void:
	var foot: float = c.size.y - 1.0
	for cap: Array in caps:
		var x: float = cap[0]
		var y: float = cap[1]
		var half: float = cap[2]
		c.form(c.rect(Rect2(x - 1.0, y, 2.0, foot - y)), "Neutral", 1, 1)
		var head: PackedByteArray = Canvas.overlap(c.ellipse(Vector2(x, y + 0.5), Vector2(half, half * 0.85)),
				c.rect(Rect2(x - half - 1.0, 0, half * 2.0 + 2.0, y + 1.0)))
		c.form(head, "Dungeon cold", 1, 2, 1 if half < 3.5 else 0)


## [param stones]: middle x and half height of each pebble.
func _pebbles(c: Canvas, stones: Array) -> void:
	var foot: float = c.size.y - 1.0
	for stone: Array in stones:
		var x: float = stone[0]
		var half: float = stone[1]
		c.form(c.blob(Vector2(x, foot - half), Vector2(half * 1.4, half), 0.1, 3), "Neutral", 1, 2)


# --- Foreground ------------------------------------------------------------------------------------------------------

func _foreground() -> void:
	# Plain dark corners; the parasite shows as dark veins only, these must not draw the eye.
	for entry: Array in [["left_1", Vector2i(96, 128), _fore_left_1, Vector2(12, 3)],
			["left_2", Vector2i(160, 96), _fore_left_2, Vector2(20, 4)],
			["right_1", Vector2i(96, 112), _fore_right_1, Vector2(62, 14)],
			["right_2", Vector2i(144, 96), _fore_right_2, Vector2(110, 10)]]:
		_hand_infected("foreground/caves_foreground_" + entry[0], entry[1], entry[2], _red_fore.bind(entry[3]))


func _red_fore(c: Canvas, clean: Canvas, level: int, tip: Vector2) -> void:
	var body: PackedByteArray = clean.shrink(clean.drawn(), 2)
	var red: String = Parasite.RED + " dark"
	c.line([tip + Vector2(0, 6), tip + Vector2(-2, 13), tip + Vector2(1, 20), tip + Vector2(-3, 30),
			tip + Vector2(-2, 37)], red, body)
	if level == Parasite.HEAVY:
		c.line([tip + Vector2(1, 20), tip + Vector2(6, 26), tip + Vector2(5, 36), tip + Vector2(9, 45)], red, body)
		c.line([tip + Vector2(-3, 30), tip + Vector2(-8, 36), tip + Vector2(-9, 46)], red, body)
		c.line([tip + Vector2(0, 7), tip + Vector2(-1, 13), tip + Vector2(2, 20)], red, body)


## A dark spike of rock close to the camera, its foot under the piece: one flat shape; only the tallest one gets a dim face.
func _spike(c: Canvas, left: float, right: float, tip: Vector2, lit: bool = false) -> void:
	var foot: float = c.size.y + 2.0
	var wide: float = right - left
	var tall: float = foot - tip.y
	var mask: PackedByteArray = c.polygon([Vector2(left, foot), Vector2(left + wide * 0.08, foot - tall * 0.34),
			Vector2(left + wide * 0.2, foot - tall * 0.4), Vector2(left + wide * 0.19, foot - tall * 0.52),
			Vector2(tip.x - wide * 0.14, tip.y + tall * 0.22), tip + Vector2(-2, 1), tip + Vector2(2, 0),
			Vector2(tip.x + wide * 0.1, tip.y + tall * 0.18), Vector2(tip.x + wide * 0.19, tip.y + tall * 0.2),
			Vector2(right - wide * 0.14, foot - tall * 0.46), Vector2(right - wide * 0.15, foot - tall * 0.3),
			Vector2(right - wide * 0.03, foot - tall * 0.24), Vector2(right, foot)])
	c.patch(mask, DARK)
	if lit:
		c.patch(c.polygon([tip, Vector2(tip.x - wide * 0.03, tip.y + tall * 0.22), Vector2(left + wide * 0.24, foot - tall * 0.44),
				Vector2(tip.x - wide * 0.14, tip.y + tall * 0.22)]), "Dungeon cold dark", mask)


func _fore_left_1(c: Canvas) -> void:
	c.grounded = false
	_spike(c, -20, 40, Vector2(12, 3), true)
	_spike(c, 18, 70, Vector2(46, 52))
	_spike(c, 48, 95, Vector2(68, 94))
	_spike(c, -10, 34, Vector2(16, 80))


func _fore_left_2(c: Canvas) -> void:
	c.grounded = false
	_spike(c, -24, 54, Vector2(20, 4), true)
	_spike(c, 34, 92, Vector2(58, 40))
	_spike(c, 74, 126, Vector2(104, 62))
	_spike(c, 112, 159, Vector2(134, 78))


## A dark spike of rock hanging from the top edge, its root over the piece. Lit on its left face when [param lit].
func _drip(c: Canvas, left: float, right: float, tip: Vector2, lit: bool = false) -> void:
	var wide: float = right - left
	var tall: float = tip.y + 2.0
	var mask: PackedByteArray = c.polygon([Vector2(left, -2), Vector2(right, -2), Vector2(right - wide * 0.08, tall * 0.28),
			Vector2(tip.x + wide * 0.2, tall * 0.4), Vector2(tip.x + wide * 0.16, tall * 0.62),
			tip + Vector2(2, -1), tip + Vector2(-1, 0), Vector2(tip.x - wide * 0.1, tip.y - tall * 0.24),
			Vector2(tip.x - wide * 0.22, tall * 0.44), Vector2(left + wide * 0.1, tall * 0.3)])
	c.patch(mask, DARK)
	if lit:
		c.patch(c.polygon([tip, Vector2(tip.x - wide * 0.1, tip.y - tall * 0.24), Vector2(tip.x - wide * 0.22, tall * 0.44),
				Vector2(left + wide * 0.1, tall * 0.3), Vector2(left + wide * 0.3, tall * 0.36)]), "Dungeon cold dark", mask)


func _fore_right_1(c: Canvas) -> void:
	c.grounded = false
	_drip(c, 4, 34, Vector2(18, 70))
	_drip(c, 22, 72, Vector2(48, 92), true)
	_drip(c, 58, 100, Vector2(78, 108))
	_drip(c, 82, 104, Vector2(92, 66))
	c.patch(c.polygon([Vector2(-1, -1), Vector2(97, -1), Vector2(97, 52), Vector2(74, 40), Vector2(48, 34),
			Vector2(26, 24)]), DARK)


func _fore_right_2(c: Canvas) -> void:
	c.grounded = false
	_drip(c, 6, 34, Vector2(20, 52))
	_drip(c, 26, 66, Vector2(46, 76), true)
	_drip(c, 62, 92, Vector2(76, 62))
	_drip(c, 84, 128, Vector2(108, 92), true)
	_drip(c, 118, 150, Vector2(134, 74))
	c.patch(c.polygon([Vector2(-1, -1), Vector2(145, -1), Vector2(145, 48), Vector2(110, 40), Vector2(66, 30),
			Vector2(30, 26)]), DARK)


# --- Finds and decorations -------------------------------------------------------------------------------------------

func _finds() -> void:
	piece("props/caves_candle_ledge", Vector2i(26, 26), _candle_ledge)
	var dripping: Parasite.Options = _growth_at(Vector2(26, 20))
	dripping.shape = Parasite.Shape.DRIPS
	piece("props/caves_hanging_bones", Vector2i(52, 40), _hanging_bones, true, dripping)
	piece("finds/caves_shrine_niche", Vector2i(48, 42), _shrine_niche, true, Parasite.Options.shaped(Parasite.Shape.HEAP))
	piece("finds/caves_shrine_figure", Vector2i(16, 26), _shrine_figure)
	piece("finds/caves_shrine_stone_1", Vector2i(16, 14), _shrine_stone_1)
	piece("finds/caves_shrine_stone_2", Vector2i(16, 14), _shrine_stone_2)
	# The whole shrine in one drawing, for the decoration that stands in a cosmetic slot.
	piece("props/caves_shrine_small", Vector2i(56, 44), _shrine_small, true, _growth_at(Vector2(16, 12)))


func _candle_ledge(c: Canvas) -> void:
	c.form(c.polygon([Vector2(1, 25), Vector2(4, 20), Vector2(20, 20), Vector2(25, 25)]), "Neutral", 2, 3)
	# Left, middle, right: the middle one stands tallest.
	for candle: Array in [[5, 13, 4], [11, 7, 4], [17, 15, 4]]:
		var x: int = candle[0]
		var top: int = candle[1]
		var body: PackedByteArray = c.rect(Rect2(x, top, candle[2], 21 - top))
		c.outline(body)
		c.patch(body, "Bakery warm light")
		c.patch(c.rect(Rect2(x + 3, top, 1, 21 - top)), "Bakery warm base")
		c.patch(c.rect(Rect2(x, 20, 4, 1)), "Bakery warm base")
		c.stamp(Vector2i(x, top - 5), FLAME, FLAME_KEY)


func _hanging_bones(c: Canvas) -> void:
	for x: float in [2.0, 47.0]:
		c.form(c.rect(Rect2(x, 2, 3, 38)), "Earth", 1, 1)
		c.dot(int(x) + 1, 4, "Earth shadow")
	var cord: PackedVector2Array = [Vector2(4, 6), Vector2(11, 10), Vector2(19, 12), Vector2(26, 13), Vector2(33, 12),
			Vector2(40, 10), Vector2(47, 6)]
	c.line(cord, "Earth light")
	for x: int in [13, 38]:
		c.line([Vector2(x, 11), Vector2(x, 14)], "Earth light")
	c.line([Vector2(26, 13), Vector2(26, 15)], "Earth light")
	c.stamp(Vector2i(10, 15), BONE, BONE_KEY)
	c.stamp(Vector2i(35, 15), BONE, BONE_KEY)
	c.stamp(Vector2i(21, 16), SKULL, BONE_KEY)


## A boulder hollowed into a niche, moss on its crown. The figure stands in the hollow, a little in front.
func _shrine_niche(c: Canvas) -> void:
	var rock: PackedByteArray = c.polygon([Vector2(1.5, 41), Vector2(1.5, 24), Vector2(6, 12), Vector2(12, 6.5),
			Vector2(23, 1.5), Vector2(34, 4), Vector2(42, 10), Vector2(46, 22), Vector2(46.5, 41)])
	c.form(rock, "Neutral", 3, 8)
	var hollow: PackedByteArray = Canvas.join(c.ellipse(Vector2(23.5, 23), Vector2(13, 13)), c.rect(Rect2(10.5, 23, 26, 19)))
	c.patch(hollow, DARK)
	c.patch(c.rect(Rect2(3, 39, 7, 1)), SHADOW, rock)
	c.patch(c.rect(Rect2(37, 39, 9, 1)), SHADOW, rock)
	var moss: PackedByteArray = c.polygon([Vector2(0, 17), Vector2(5, 7), Vector2(22, 0), Vector2(37, 4), Vector2(42, 10),
			Vector2(34, 9), Vector2(30, 11), Vector2(25, 8), Vector2(19, 10), Vector2(15, 9), Vector2(11, 14),
			Vector2(9, 13), Vector2(6, 19)])
	c.coat(moss, Canvas.cut(rock, hollow), "Moss")
	c.line([Vector2(39, 18), Vector2(42, 21), Vector2(41, 25)], DARK, rock)


## The niche with the figure a little in front of it and a side stone left and right.
func _shrine_small(c: Canvas) -> void:
	for part: Array in [[_shrine_niche, Vector2i(48, 42), Vector2i(4, 0)], [_shrine_figure, Vector2i(16, 26), Vector2i(20, 17)],
			[_shrine_stone_1, Vector2i(16, 14), Vector2i(0, 30)], [_shrine_stone_2, Vector2i(16, 14), Vector2i(40, 30)]]:
		var drawn := Canvas.new(part[1], hash(part[1]))
		(part[0] as Callable).call(drawn)
		c.image.blend_rect(drawn.image, Rect2i(Vector2i.ZERO, part[1]), part[2])


## A hooded shape with no face: nobody knows which god.
func _shrine_figure(c: Canvas) -> void:
	var body: PackedByteArray = c.polygon([Vector2(1, 25), Vector2(3, 18), Vector2(4, 8), Vector2(6, 3), Vector2(8, 1),
			Vector2(10, 3), Vector2(12, 8), Vector2(13, 18), Vector2(15, 25)])
	c.form(body, "Dungeon cold", 2, 4)
	var face: PackedByteArray = c.ellipse(Vector2(8, 9), Vector2(3.0, 3.6))
	c.patch(face, DARK)
	c.line([Vector2(4, 16), Vector2(11, 16)], "Dungeon cold shadow", body)
	c.line([Vector2(3, 23), Vector2(13, 23)], "Dungeon cold shadow", body)


func _shrine_stone_1(c: Canvas) -> void:
	_rock(c, 1, 12, Vector2(7, 1))
	_rock(c, 9, 15, Vector2(12, 8))


func _shrine_stone_2(c: Canvas) -> void:
	_rock(c, 4, 15, Vector2(9, 3))
	_rock(c, 1, 8, Vector2(4, 8))
