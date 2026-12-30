extends "res://tools/art/scenery/scenery_builder.gd"
## The sunken forest's scenery (rooms 1-3): roots, thorns, dead wood, crooked graves and a ruined church.
##   $GODOT --headless --path . -s tools/art/scenery/forest.gd -- <folder> [part of a name]

const TrunkParasite := preload("res://tools/art/scenery/trunk_parasite.gd")
## The trunks' shade bands, and the row count after which their wavy shade edge repeats (the shafts' height).
const TRUNK_BANDS: PackedFloat32Array = [0.14, 0.62, 0.9]
const SHAFT_ROWS := 64


func _draw_all() -> void:
	_low_walls()
	_columns()
	_gates()
	_edges()
	_small_growth()
	_foreground()
	_finds()
	_props()


# --- Low walls -------------------------------------------------------------------------------------------------------

func _low_walls() -> void:
	piece("walls/forest_low_wall_1", Vector2i(52, 34), _low_wall_1)
	piece("walls/forest_low_wall_2", Vector2i(52, 30), _low_wall_2, true, Parasite.Options.shaped(Parasite.Shape.HEAP, 1))
	piece("walls/forest_low_wall_3", Vector2i(52, 34), _low_wall_3)
	piece("walls/forest_low_wall_4", Vector2i(52, 22), _low_wall_4)
	piece("walls/forest_low_wall_narrow_1", Vector2i(28, 32), _low_wall_narrow_1)
	piece("walls/forest_low_wall_narrow_2", Vector2i(28, 26), _low_wall_narrow_2)
	piece("walls/forest_low_wall_narrow_3", Vector2i(28, 34), _low_wall_narrow_3)
	piece("walls/forest_low_wall_end", Vector2i(34, 24), _low_wall_end)


func _spike(c: Canvas, root: Vector2, tip: Vector2, width: float, bend: float = 0.0) -> void:
	c.form(c.thorn(root, tip, width, bend), "Earth", 1 if width < 9.0 else 2, 3 if width < 9.0 else 5)


func _root(c: Canvas, path: PackedVector2Array, radii: PackedFloat32Array, step: int = 0) -> void:
	c.form(c.limb(path, radii), "Earth", 2 if step == 0 else 1, 3, step)


## A broken stump with a ragged, pale break.
func _stump(c: Canvas, left: float, right: float, foot: float, tops: PackedFloat32Array) -> void:
	var points := PackedVector2Array([Vector2(left - 3, foot), Vector2(left, foot - 5)])
	for i: int in tops.size():
		points.append(Vector2(lerpf(left, right, float(i) / (tops.size() - 1)), tops[i]))
	points.append(Vector2(right, foot - 5))
	points.append(Vector2(right + 3, foot))
	var mask: PackedByteArray = c.polygon(points)
	c.form(mask, "Earth", 2, 4)
	var x: float = lerpf(left, right, 0.4)
	c.line([Vector2(x, tops[1] + 4), Vector2(x, foot - 7)], "Earth shadow", mask)


## Two humps of one thick root, three thorns behind it and the ends of thinner roots under it.
func _low_wall_1(c: Canvas) -> void:
	_spike(c, Vector2(12.5, 24), Vector2(8, 7), 8.0, 0.5)
	_spike(c, Vector2(28, 28), Vector2(33, 1.5), 11.0, -1.0)
	_spike(c, Vector2(43, 26), Vector2(47.5, 11), 7.0, -0.5)
	c.form(c.limb([Vector2(17, 24), Vector2(16, 34)], [3.0, 3.5]), "Earth", 1, 3, -1)
	c.form(c.limb([Vector2(36, 24), Vector2(39, 34)], [3.0, 3.5]), "Earth", 1, 3, -1)
	c.form(c.limb([Vector2(3.5, 36), Vector2(8.5, 26), Vector2(16, 20.5), Vector2(26, 26.5), Vector2(36, 19.5),
			Vector2(43.5, 26), Vector2(48.5, 36)], [4.0, 4.6, 4.8, 4.6, 5.0, 4.6, 4.0]), "Earth", 2, 3)


## Two broken stumps of unlike height with one root running through them.
func _low_wall_2(c: Canvas) -> void:
	_spike(c, Vector2(25, 24), Vector2(27, 8), 7.0, 1.0)
	_stump(c, 7, 20, 29, [6, 11, 4, 9, 8])
	_stump(c, 33, 45, 29, [17, 13, 16, 11, 18])
	_root(c, [Vector2(2.5, 31), Vector2(12, 24), Vector2(23, 21), Vector2(33, 26), Vector2(43, 22), Vector2(49.5, 31)],
			[2.6, 3.6, 4.2, 3.8, 3.4, 2.4])
	_spike(c, Vector2(46, 22), Vector2(50, 14), 5.0)


## One high arch of root with thorns, and a low knot beside it.
func _low_wall_3(c: Canvas) -> void:
	_spike(c, Vector2(9, 18), Vector2(3, 5), 7.0, -0.5)
	_spike(c, Vector2(21, 14), Vector2(24, 1.5), 8.0, 0.5)
	_root(c, [Vector2(27, 30), Vector2(33, 22), Vector2(40, 24), Vector2(46, 34)], [3.0, 3.6, 3.6, 3.0], -1)
	_spike(c, Vector2(39, 25), Vector2(45, 10), 7.5, 0.8)
	_root(c, [Vector2(5, 35), Vector2(8, 22), Vector2(16, 12.5), Vector2(25, 15), Vector2(30, 25), Vector2(31, 35)],
			[4.6, 4.8, 5.0, 4.6, 4.2, 4.0])
	_root(c, [Vector2(23, 34), Vector2(33, 28), Vector2(41, 29), Vector2(49, 34)], [3.0, 4.6, 4.8, 3.4])


## A long low root that snakes over the ground.
func _low_wall_4(c: Canvas) -> void:
	_spike(c, Vector2(12, 15), Vector2(9, 3), 7.0)
	_spike(c, Vector2(31, 16), Vector2(36, 2.5), 8.0, -0.8)
	_root(c, [Vector2(19, 21), Vector2(25, 9.5), Vector2(31, 21)], [2.6, 3.0, 2.6], -1)
	_root(c, [Vector2(2.5, 21), Vector2(9, 12.5), Vector2(18, 15), Vector2(27, 18), Vector2(37, 12), Vector2(45, 14),
			Vector2(49.5, 23)], [2.4, 4.0, 4.2, 3.6, 4.4, 3.8, 2.4])


func _low_wall_narrow_1(c: Canvas) -> void:
	_spike(c, Vector2(15, 24), Vector2(17, 1.5), 10.0, -1.0)
	_spike(c, Vector2(7, 24), Vector2(2.5, 12), 6.0)
	_root(c, [Vector2(3, 34), Vector2(7, 23), Vector2(14, 19), Vector2(21, 23), Vector2(25, 34)], [3.4, 4.2, 4.6, 4.2, 3.4])


func _low_wall_narrow_2(c: Canvas) -> void:
	_spike(c, Vector2(19, 18), Vector2(24.5, 5), 7.0, -0.5)
	_stump(c, 8, 19, 25, [8, 4, 10, 6, 11])
	_root(c, [Vector2(2.5, 27), Vector2(8, 19), Vector2(16, 21), Vector2(25.5, 27)], [2.4, 3.4, 3.6, 2.4])


func _low_wall_narrow_3(c: Canvas) -> void:
	_spike(c, Vector2(13, 14), Vector2(4, 6), 6.0, 0.5)
	_root(c, [Vector2(20, 36), Vector2(9, 25), Vector2(12, 15), Vector2(20, 8), Vector2(19, 1.5)], [4.4, 3.8, 3.2, 2.0, 0.7])
	_spike(c, Vector2(20, 24), Vector2(26, 15), 6.0, -0.5)
	_root(c, [Vector2(5, 36), Vector2(14, 27), Vector2(22, 24), Vector2(25, 36)], [3.0, 4.0, 4.0, 3.0])


## Where a wall stops: the root thins out and dives into the ground.
func _low_wall_end(c: Canvas) -> void:
	_spike(c, Vector2(11, 15), Vector2(10, 1.5), 8.0, 0.6)
	_spike(c, Vector2(20, 18), Vector2(27, 8), 5.0)
	_root(c, [Vector2(3, 26), Vector2(6, 15), Vector2(13, 12.5), Vector2(19, 19), Vector2(25, 18), Vector2(32.5, 23)],
			[3.8, 4.4, 4.2, 3.2, 2.2, 0.8])


# --- Columns ---------------------------------------------------------------------------------------------------------

## A round trunk: outline, and shades that follow its width row by row. [param above] is how many rows the drawing's top
## lies above the shaft's repeat (a foot's negative), so the wavy shade edges meet where the pieces stack.
func _trunk(c: Canvas, mask: PackedByteArray, above: int = 0, step: int = 0) -> void:
	c.outline(mask)
	var w: int = c.size.x
	for y: int in c.size.y:
		var at_row: float = TAU * posmod(y + above, SHAFT_ROWS) / SHAFT_ROWS
		var sway: float = sin(at_row + 1.3) + 0.6 * sin(at_row * 3.0 + 2.6)
		var from: int = -1
		for x: int in w + 1:
			var here: bool = x < w and mask[y * w + x] == 1
			if here and from < 0:
				from = x
			elif not here and from >= 0:
				for at: int in range(from, x):
					var across: float = (at - from + 0.5 + sway * 0.7) / float(x - from)
					var band: int = 0
					while band < TRUNK_BANDS.size() and across > TRUNK_BANDS[band]:
						band += 1
					c.dot(at, y, "Earth %s" % Canvas.ArtPalette.SHADES[clampi(3 - band + step, 0, 3)])
				from = -1


func _columns() -> void:
	# A shaft comes back every 2 m: two small lumps at most, and an eye only on the knot's and the feet's.
	_column_piece("walls/forest_column_foot", Vector2i(52, 30), _column_foot, 26,
			[_lump(23, 18, 5.0, 2), _lump(41, 23, 3.0, 0), _lump(10, 24, 2.6, 0)], 0)
	_column_piece("walls/forest_column_shaft", Vector2i(26, 64), _column_shaft, 26,
			[_lump(10, 40, 5.5, 2), _lump(18, 17, 3.2, 1)])
	_column_piece("walls/forest_column_shaft_knot", Vector2i(26, 64), _column_shaft_knot, 26,
			[_lump(14, 43, 5.5, 2), _lump(8, 18, 3.4, 1)], 0, Parasite.Shape.HORNS)
	_column_piece("walls/forest_column_shaft_back", Vector2i(26, 64), _column_shaft_back, 18,
			[_lump(12, 27, 4.2, 1), _lump(15, 48, 2.6, 0)])
	_column_piece("walls/forest_column_wide_foot", Vector2i(68, 34), _column_wide_foot, 40,
			[_lump(30, 19, 5.5, 2), _lump(55, 26, 3.6, 0), _lump(13, 27, 3.0, 0)], 2, Parasite.Shape.DRIPS)
	_column_piece("walls/forest_column_wide_shaft", Vector2i(40, 64), _column_wide_shaft, 40,
			[_lump(27, 39, 7.5, 2), _lump(12, 18, 4.2, 1)])


func _lump(x: float, y: float, radius: float, horns: int) -> TrunkParasite.Lump:
	return TrunkParasite.Lump.new(Vector2(x, y), radius, horns)


## piece() for a column: the same three drawings, with the red of [code]trunk_parasite.gd[/code].
func _column_piece(path: String, size: Vector2i, draw: Callable, shaft: int, lumps: Array[TrunkParasite.Lump],
		eye: int = -1, shape: Parasite.Shape = Parasite.Shape.BY_SEED) -> void:
	if not _wanted(path):
		return
	var canvas := Canvas.new(size, hash(path))
	draw.call(canvas)
	_write(path, [PxoWriter.Layer.new("Drawing", [canvas.image])])
	for level: int in [Parasite.LIGHT, Parasite.HEAVY]:
		var red: Image = TrunkParasite.new().paint_trunk(canvas, level, shaft, lumps, eye, shape)
		_write("%s_infected_%d" % [path, level], [PxoWriter.Layer.new("Drawing", [canvas.image]),
				PxoWriter.Layer.new("Parasite", [red])])


func _column_foot(c: Canvas) -> void:
	var mask: PackedByteArray = c.polygon([Vector2(14, 0), Vector2(38, 0), Vector2(38, 9), Vector2(39.5, 16),
			Vector2(42, 20), Vector2(46, 23.5), Vector2(51, 27), Vector2(51, 29), Vector2(1, 29), Vector2(1, 27),
			Vector2(6, 23.5), Vector2(10, 20), Vector2(12.5, 16), Vector2(14, 9)])
	_trunk(c, mask, -30)
	# The dark between the roots, and their shaded ends.
	for x: float in [9.0, 20.0, 33.0, 43.0]:
		c.patch(c.polygon([Vector2(x - 6, 29), Vector2(x, 24), Vector2(x + 6, 29)]), "Earth shadow", mask)
	for x: float in [15.0, 37.0]:
		c.patch(c.polygon([Vector2(x - 4, 29), Vector2(x, 26), Vector2(x + 4, 29)]), "Neutral dark", mask)
	c.line([Vector2(19, 3), Vector2(19, 9), Vector2(18, 10), Vector2(18, 17)], "Earth shadow", mask)
	c.line([Vector2(29, 6), Vector2(29, 13), Vector2(30, 14), Vector2(30, 22)], "Earth dark", mask)


func _column_shaft(c: Canvas) -> void:
	c.repeat_y = true
	var mask: PackedByteArray = c.rect(Rect2(1, 0, 24, 64))
	_trunk(c, mask)
	c.line([Vector2(8, 6), Vector2(8, 25)], "Earth shadow", mask)
	c.line([Vector2(14, 40), Vector2(14, 47), Vector2(13, 48), Vector2(13, 56)], "Earth shadow", mask)


## The same trunk with a knot hole: a shaft of its own, so the hole does not repeat.
func _column_shaft_knot(c: Canvas) -> void:
	c.repeat_y = true
	var mask: PackedByteArray = c.rect(Rect2(1, 0, 24, 64))
	_trunk(c, mask)
	c.line([Vector2(8, 4), Vector2(8, 17)], "Earth shadow", mask)
	c.line([Vector2(14, 48), Vector2(14, 58)], "Earth shadow", mask)
	c.patch(c.ellipse(Vector2(12, 32), Vector2(6, 9)), "Earth light", mask)
	c.patch(c.ellipse(Vector2(12.4, 32.4), Vector2(5, 8)), "Earth dark", mask)


## Stands just behind the shaft, a shade darker: a split, uneven trunk with two broken branches.
func _column_shaft_back(c: Canvas) -> void:
	c.repeat_y = true
	var mask: PackedByteArray = c.polygon([Vector2(5, -1), Vector2(21, -1), Vector2(21, 14), Vector2(19, 26),
			Vector2(21, 44), Vector2(21, 65), Vector2(5, 65), Vector2(5, 50), Vector2(7, 36), Vector2(5, 20)])
	mask = Canvas.join(mask, c.thorn(Vector2(19, 24), Vector2(25, 13), 7.0, 0.5))
	mask = Canvas.join(mask, c.thorn(Vector2(7, 52), Vector2(1, 43), 6.0, -0.5))
	_trunk(c, mask, 20, -1)
	c.line([Vector2(12, 2), Vector2(12, 20), Vector2(13, 22), Vector2(13, 34)], "Earth dark", mask)


func _column_wide_foot(c: Canvas) -> void:
	var mask: PackedByteArray = c.polygon([Vector2(15, 0), Vector2(53, 0), Vector2(53, 11), Vector2(54.5, 19),
			Vector2(57, 24), Vector2(62, 28), Vector2(67, 31), Vector2(67, 33), Vector2(1, 33), Vector2(1, 31),
			Vector2(6, 28), Vector2(11, 24), Vector2(13.5, 19), Vector2(15, 11)])
	_trunk(c, mask, -34)
	for x: float in [10.0, 24.0, 43.0, 57.0]:
		c.patch(c.polygon([Vector2(x - 8, 33), Vector2(x, 26), Vector2(x + 8, 33)]), "Earth shadow", mask)
	for x: float in [17.0, 34.0, 50.0]:
		c.patch(c.polygon([Vector2(x - 4, 33), Vector2(x, 30), Vector2(x + 4, 33)]), "Neutral dark", mask)
	# Two thick roots that stand out of the flare.
	_root(c, [Vector2(26, 14), Vector2(22, 24), Vector2(15, 34)], [1.0, 2.8, 3.2])
	_root(c, [Vector2(40, 17), Vector2(45, 26), Vector2(50, 34)], [1.0, 2.6, 3.0])
	c.line([Vector2(33, 4), Vector2(33, 14), Vector2(34, 15), Vector2(34, 27)], "Earth dark", mask)


func _column_wide_shaft(c: Canvas) -> void:
	c.repeat_y = true
	var mask: PackedByteArray = c.rect(Rect2(1, 0, 38, 64))
	_trunk(c, mask)
	c.line([Vector2(11, 4), Vector2(11, 27), Vector2(12, 29), Vector2(12, 36)], "Earth shadow", mask)
	c.line([Vector2(23, 30), Vector2(23, 44), Vector2(22, 46), Vector2(22, 60)], "Earth dark", mask)
	c.line([Vector2(30, 8), Vector2(30, 18)], "Earth dark", mask)
	c.line([Vector2(17, 50), Vector2(17, 58)], "Earth shadow", mask)


# --- Gates -----------------------------------------------------------------------------------------------------------

## Gates are always free of the parasite.
func _gates() -> void:
	piece("gates/forest_gate_closed", Vector2i(76, 64), _gate_closed, false)
	piece("gates/forest_gate_open", Vector2i(76, 64), _gate_open, false)


func _opening(c: Canvas) -> PackedByteArray:
	return c.polygon([Vector2(18.5, 63), Vector2(18.5, 30), Vector2(21, 21), Vector2(27, 14), Vector2(33, 11),
			Vector2(43, 11), Vector2(50, 14), Vector2(55.5, 21), Vector2(58, 30), Vector2(58, 63)])


## The thorns first, then the thick root arch over them and over whatever fills the opening.
func _gate_thorns(c: Canvas) -> void:
	_spike(c, Vector2(13, 24), Vector2(1.5, 17), 7.0, 0.3)
	_spike(c, Vector2(12, 41), Vector2(1.5, 34), 6.0, 0.3)
	_spike(c, Vector2(63, 24), Vector2(74.5, 17), 7.0, -0.3)
	_spike(c, Vector2(64, 41), Vector2(74.5, 34), 6.0, -0.3)


func _gate_arch(c: Canvas) -> void:
	var outer: PackedByteArray = c.polygon([Vector2(3, 63), Vector2(6, 59), Vector2(8.5, 52), Vector2(9.5, 43),
			Vector2(9.5, 30), Vector2(11, 21), Vector2(16, 13), Vector2(23, 6), Vector2(31, 2.5), Vector2(37, 1.5),
			Vector2(39, 1.5), Vector2(45, 2.5), Vector2(53, 6), Vector2(60, 13), Vector2(65, 21), Vector2(66.5, 30),
			Vector2(66.5, 43), Vector2(68, 52), Vector2(70, 59), Vector2(73, 63)])
	var arch: PackedByteArray = Canvas.cut(outer, _opening(c))
	c.form(arch, "Earth", 2, 4)
	c.line([Vector2(63, 41), Vector2(63, 54)], "Earth dark", arch)
	c.line([Vector2(14, 30), Vector2(14, 45), Vector2(13, 47), Vector2(13, 55)], "Earth shadow", arch)
	c.dot(37, 0, "Earth light")


## A root inside the opening.
func _bar(c: Canvas, path: PackedVector2Array, radii: PackedFloat32Array, step: int = 0) -> void:
	c.form(Canvas.overlap(c.limb(path, radii), _opening(c)), "Earth", 1, 2, step)


func _gate_closed(c: Canvas) -> void:
	_gate_thorns(c)
	c.patch(_opening(c), "Neutral dark")
	_bar(c, [Vector2(27, 14), Vector2(30, 24), Vector2(29, 36)], [2.6, 3.4, 3.0], -1)
	_bar(c, [Vector2(19, 58), Vector2(25, 52), Vector2(31, 46)], [3.0, 3.0, 2.0], -1)
	_bar(c, [Vector2(42, 49), Vector2(49, 54), Vector2(60, 58)], [2.4, 3.2, 3.4], -1)
	_bar(c, [Vector2(17, 43), Vector2(27, 37), Vector2(36, 34), Vector2(42, 26), Vector2(46, 18), Vector2(52, 14)],
			[3.6, 3.8, 3.6, 3.4, 3.2, 3.0])
	_bar(c, [Vector2(16, 46), Vector2(28, 46), Vector2(39, 50), Vector2(44, 47), Vector2(47, 39), Vector2(53, 36),
			Vector2(60, 36)], [3.6, 3.6, 3.6, 3.4, 3.4, 3.4, 3.4])
	_gate_arch(c)


func _gate_open(c: Canvas) -> void:
	_gate_thorns(c)
	var opening: PackedByteArray = _opening(c)
	c.patch(opening, "Moonlight yellow shadow")
	c.patch(c.polygon([Vector2(22, 64), Vector2(22, 33), Vector2(25, 24), Vector2(31, 18), Vector2(38, 16),
			Vector2(45, 18), Vector2(51, 24), Vector2(55, 33), Vector2(55, 64)]), "Moonlight yellow base", opening)
	c.patch(c.polygon([Vector2(28, 64), Vector2(28, 44), Vector2(32, 35), Vector2(38, 30), Vector2(44, 35),
			Vector2(48, 44), Vector2(48, 64)]), "Moonlight yellow light", opening)
	# The roots, pulled apart to the sides.
	_bar(c, [Vector2(16, 30), Vector2(23, 37), Vector2(23, 41), Vector2(19, 49), Vector2(16, 51)], [2.0, 3.0, 3.0, 2.4, 2.0])
	_bar(c, [Vector2(60, 30), Vector2(54, 37), Vector2(53, 41), Vector2(57, 49), Vector2(60, 51)], [2.0, 3.0, 3.0, 2.4, 2.0])
	_gate_arch(c)


# --- The floor's edge ------------------------------------------------------------------------------------------------

func _edges() -> void:
	# The plain and the second ground that lie in large patches over the floor's tiles.
	piece("floor/forest_fill_plain", Vector2i(32, 32), _fill.bind("Bakery warm dark",
			[[5, 9], [21, 3], [13, 22], [27, 27]], "Earth dark"), false)
	piece("floor/forest_fill_leaf", Vector2i(32, 32), _fill.bind("Earth dark",
			[[4, 5], [17, 12], [26, 24], [9, 26], [23, 4]], "Earth shadow"), false)
	piece("floor/forest_edge_front_1", Vector2i(32, 40), _edge_front_1)
	piece("floor/forest_edge_front_2", Vector2i(32, 30), _edge_front_2)
	piece("floor/forest_edge_front_3", Vector2i(32, 48), _edge_front_3)
	piece("floor/forest_edge_front_4", Vector2i(32, 24), _edge_front_4)
	piece("floor/forest_edge_left_1", Vector2i(32, 40), _edge_left_1)
	piece("floor/forest_edge_left_2", Vector2i(32, 30), _edge_left_2)
	piece("floor/forest_edge_right_1", Vector2i(32, 44), _edge_right_1)
	piece("floor/forest_edge_right_2", Vector2i(32, 28), _edge_right_2)
	piece("floor/forest_edge_corner_left", Vector2i(32, 36), _edge_corner_left)
	piece("floor/forest_edge_corner_right", Vector2i(32, 34), _edge_corner_right)


## Broken soil under the floor: dark clods, a lip of trodden earth at the top and a few pale stones.
## A flat ground with a few short flecks, repeating both ways.
func _fill(c: Canvas, base: String, spots: Array, fleck: String) -> void:
	c.grounded = false
	c.repeat_x = true
	c.repeat_y = true
	c.patch(c.rect(Rect2(0, 0, 32, 32)), base)
	for at: Array in spots:
		c.dot(at[0], at[1], fleck)
		c.dot(at[0] + 1, at[1], fleck)


func _soil(c: Canvas, points: PackedVector2Array, stones: PackedVector2Array,
		lip: bool = true) -> PackedByteArray:
	c.grounded = false
	var mask: PackedByteArray = c.polygon(points)
	c.outline(mask)
	c.patch(mask, "Earth dark")
	# Clods: the upper part a step lighter than the ragged underside.
	var upper := PackedByteArray(mask)
	for i: int in upper.size():
		var x: int = i % c.size.x
		var y: int = i / c.size.x
		upper[i] = mask[i] if c.inside(mask, x, y + 5) and c.inside(mask, x - 1, y + 4) else 0
	c.patch(upper, "Earth shadow")
	for stone: Vector2 in stones:
		var x: int = int(stone.x)
		var y: int = int(stone.y)
		c.patch(c.polygon([Vector2(x, y + 2), Vector2(x + 2, y), Vector2(x + 5, y + 1), Vector2(x + 4, y + 3)]),
				"Earth base", mask)
		c.line([Vector2(x + 1, y + 3), Vector2(x + 4, y + 3)], "Earth dark", mask)
		c.dot(x + 2, y, "Earth light", mask)
	if lip:
		for x: int in c.size.x:
			c.dot(x, 0, "Neutral dark", mask)
	return mask


func _hang(c: Canvas, path: PackedVector2Array, radii: PackedFloat32Array, step: int = 0) -> void:
	c.grounded = false
	c.form(c.limb(path, radii), "Earth", 1, 2, step)


## The front pieces tile sideways: every one is 11 deep at both ends.
func _edge_front_1(c: Canvas) -> void:
	c.repeat_x = true
	_soil(c, [Vector2(0, 0), Vector2(32, 0), Vector2(32, 11), Vector2(28, 17), Vector2(23, 13), Vector2(19, 24),
			Vector2(15, 17), Vector2(9, 20), Vector2(5, 13), Vector2(0, 11)], [Vector2(21, 4), Vector2(3, 6)])
	_hang(c, [Vector2(10, 3), Vector2(12, 12), Vector2(14, 25), Vector2(18, 37)], [3.0, 2.6, 1.8, 0.5])
	_hang(c, [Vector2(24, 6), Vector2(27, 14), Vector2(25, 22)], [1.8, 1.4, 0.5], -1)


func _edge_front_2(c: Canvas) -> void:
	c.repeat_x = true
	_soil(c, [Vector2(0, 0), Vector2(32, 0), Vector2(32, 11), Vector2(27, 14), Vector2(24, 21), Vector2(18, 16),
			Vector2(12, 24), Vector2(8, 14), Vector2(4, 16), Vector2(0, 11)], [Vector2(9, 5), Vector2(25, 7)])
	_hang(c, [Vector2(21, 3), Vector2(18, 10), Vector2(20, 18), Vector2(17, 27)], [2.8, 2.4, 1.8, 0.5])


func _edge_front_3(c: Canvas) -> void:
	c.repeat_x = true
	_soil(c, [Vector2(0, 0), Vector2(32, 0), Vector2(32, 11), Vector2(29, 19), Vector2(26, 15), Vector2(21, 29),
			Vector2(17, 25), Vector2(13, 33), Vector2(10, 19), Vector2(4, 17), Vector2(0, 11)],
			[Vector2(5, 7), Vector2(20, 9), Vector2(13, 20)])
	_hang(c, [Vector2(24, 4), Vector2(23, 17), Vector2(26, 31), Vector2(23, 46)], [3.0, 2.4, 1.6, 0.5])
	_hang(c, [Vector2(8, 8), Vector2(5, 17), Vector2(7, 27)], [1.8, 1.4, 0.5], -1)


func _edge_front_4(c: Canvas) -> void:
	c.repeat_x = true
	_soil(c, [Vector2(0, 0), Vector2(32, 0), Vector2(32, 11), Vector2(26, 9), Vector2(21, 17), Vector2(16, 13),
			Vector2(11, 18), Vector2(6, 10), Vector2(0, 11)], [Vector2(13, 3)])
	_hang(c, [Vector2(5, 4), Vector2(8, 11), Vector2(6, 20)], [2.0, 1.5, 0.5])
	_hang(c, [Vector2(27, 3), Vector2(24, 12), Vector2(26, 22)], [2.4, 1.8, 0.5])


## The side pieces hold on to the floor along their inner side with a narrow, ragged strip of soil that runs out to nothing
## below, so a run of them overlaps; only the root curls further out.
func _edge_left_1(c: Canvas) -> void:
	_soil(c, [Vector2(32, 0), Vector2(28, 2), Vector2(25, 6), Vector2(21, 9), Vector2(24, 13), Vector2(22, 19),
			Vector2(25, 22), Vector2(23, 27), Vector2(28, 30), Vector2(29, 34), Vector2(32, 39)], [Vector2(25, 16)], false)
	_hang(c, [Vector2(34, 6), Vector2(23, 12), Vector2(17, 21), Vector2(13, 31), Vector2(6, 38)], [3.0, 2.3, 1.8, 1.2, 0.5])


func _edge_left_2(c: Canvas) -> void:
	_soil(c, [Vector2(32, 0), Vector2(29, 3), Vector2(30, 5), Vector2(23, 9), Vector2(26, 12), Vector2(24, 17),
			Vector2(29, 18), Vector2(32, 24)], [], false)
	_hang(c, [Vector2(34, 9), Vector2(23, 11), Vector2(19, 17), Vector2(20, 26)], [2.6, 1.9, 1.3, 0.5])


func _edge_right_1(c: Canvas) -> void:
	_soil(c, [Vector2(0, 0), Vector2(4, 2), Vector2(6, 6), Vector2(11, 9), Vector2(8, 15), Vector2(10, 20),
			Vector2(7, 24), Vector2(10, 29), Vector2(5, 33), Vector2(4, 37), Vector2(0, 43)], [Vector2(2, 19)], false)
	_hang(c, [Vector2(-2, 5), Vector2(10, 14), Vector2(13, 24), Vector2(19, 31), Vector2(21, 42)], [3.0, 2.4, 1.8, 1.2, 0.5])


func _edge_right_2(c: Canvas) -> void:
	_soil(c, [Vector2(0, 0), Vector2(3, 3), Vector2(8, 4), Vector2(10, 9), Vector2(6, 11), Vector2(8, 16),
			Vector2(4, 18), Vector2(0, 25)], [], false)
	_hang(c, [Vector2(-2, 10), Vector2(10, 9), Vector2(15, 14), Vector2(21, 21)], [2.6, 2.0, 1.3, 0.5])


## A corner is the front's end (11 deep on that side) running out as narrow as the sides.
func _edge_corner_left(c: Canvas) -> void:
	_soil(c, [Vector2(32, 0), Vector2(27, 0), Vector2(24, 3), Vector2(20, 6), Vector2(23, 10), Vector2(19, 15),
			Vector2(23, 17), Vector2(22, 24), Vector2(27, 17), Vector2(29, 18), Vector2(32, 11)], [Vector2(25, 5)], false)
	_hang(c, [Vector2(26, 7), Vector2(15, 10), Vector2(10, 18), Vector2(11, 26), Vector2(5, 34)], [2.8, 2.3, 1.7, 1.1, 0.5])


func _edge_corner_right(c: Canvas) -> void:
	_soil(c, [Vector2(0, 0), Vector2(5, 0), Vector2(8, 3), Vector2(13, 5), Vector2(10, 10), Vector2(12, 15),
			Vector2(8, 17), Vector2(7, 22), Vector2(4, 16), Vector2(0, 11)], [Vector2(3, 5)], false)
	_hang(c, [Vector2(5, 7), Vector2(17, 8), Vector2(22, 17), Vector2(19, 25), Vector2(26, 32)], [2.8, 2.3, 1.7, 1.1, 0.5])


# --- Plants, stones and clusters -------------------------------------------------------------------------------------

func _small_growth() -> void:
	piece("floor/forest_edge_strip_1", Vector2i(18, 13), _strip_grass, true, _on_small())
	piece("floor/forest_edge_strip_2", Vector2i(20, 10), _strip_stones, true, _on_small())
	piece("floor/forest_edge_strip_3", Vector2i(15, 14), _strip_twig, true, _on_small())
	piece("props/forest_cluster_1", Vector2i(18, 12), _cluster_grass_wide, true, _on_small())
	piece("props/forest_cluster_2", Vector2i(12, 11), _cluster_grass_thin, true, _on_small())
	piece("props/forest_cluster_3", Vector2i(17, 9), _cluster_roots, true, _on_small())
	piece("props/forest_cluster_4", Vector2i(14, 8), _cluster_tuft, true, _on_small())
	piece("clusters/forest_tall_grass_1", Vector2i(20, 26), _tall_grass_wide, true, _on_small())
	piece("clusters/forest_tall_grass_2", Vector2i(16, 25), _tall_grass_thin, true, _on_small())
	piece("clusters/forest_tall_grass_3", Vector2i(18, 26), _tall_grass_seeds, true, _on_small())


## Something this small stays readable under only a little red.
func _on_small() -> Parasite.Options:
	var options := Parasite.Options.new()
	options.cover = 0.25
	options.growth_scale = 0.55
	options.growths = 0
	options.eye = Parasite.Eye.NEVER
	return options


## Blades of dry grass, from [root x, tip x, tip y, shade step] each.
func _grass(c: Canvas, blades: Array[Vector4], width: float = 3.4) -> void:
	for blade: Vector4 in blades:
		c.form(c.thorn(Vector2(blade.x, c.size.y - 0.5), Vector2(blade.y, blade.z), width, (blade.x - blade.y) * 0.15),
				"Moss", 1, 1, int(blade.w))


func _strip_grass(c: Canvas) -> void:
	_grass(c, [Vector4(6, 2, 4, -1), Vector4(11, 15, 3, -1), Vector4(7, 6, 1.5, 0), Vector4(10, 11.5, 2, 0),
			Vector4(12, 16.5, 7, 0), Vector4(5, 1.5, 8, 0)])


func _strip_stones(c: Canvas) -> void:
	c.form(c.polygon([Vector2(1, 9), Vector2(2, 4), Vector2(6, 1.5), Vector2(10, 3), Vector2(11, 9)]), "Earth", 1, 2)
	c.form(c.polygon([Vector2(9, 9), Vector2(11, 5.5), Vector2(15, 4.5), Vector2(19, 7), Vector2(19, 9)]), "Earth", 1, 2, -1)


func _strip_twig(c: Canvas) -> void:
	c.form(c.limb([Vector2(6, 14), Vector2(7, 8), Vector2(11, 5), Vector2(13, 1.5)], [2.0, 1.6, 1.2, 0.5]), "Earth", 1, 1)
	c.form(c.thorn(Vector2(7, 9), Vector2(1.5, 4), 2.6), "Earth", 1, 1)
	_grass(c, [Vector4(9, 13, 8, 0), Vector4(4, 1.5, 9, 0)], 2.8)


func _cluster_grass_wide(c: Canvas) -> void:
	_grass(c, [Vector4(5, 1.5, 6, -1), Vector4(13, 16.5, 5, -1), Vector4(6, 5, 2, 0), Vector4(9, 9.5, 1.5, -1),
			Vector4(12, 13, 2.5, 0), Vector4(9, 3, 8, 0), Vector4(10, 15.5, 9, 0)], 3.0)


func _cluster_grass_thin(c: Canvas) -> void:
	_grass(c, [Vector4(5, 2, 3, 0), Vector4(6, 7, 1.5, 0), Vector4(7, 10.5, 5, -1)], 3.0)


func _cluster_roots(c: Canvas) -> void:
	c.form(c.limb([Vector2(2, 9), Vector2(4, 4), Vector2(8, 6), Vector2(10, 9)], [1.6, 1.4, 1.3, 1.0]), "Earth", 1, 1)
	c.form(c.limb([Vector2(8, 9), Vector2(11, 3), Vector2(14, 4), Vector2(16, 1.5)], [1.7, 1.4, 1.0, 0.5]), "Earth", 1, 1)
	c.form(c.limb([Vector2(12, 7), Vector2(16, 8)], [1.0, 0.6]), "Earth", 1, 1)


func _cluster_tuft(c: Canvas) -> void:
	_grass(c, [Vector4(4, 1.5, 3, -1), Vector4(9, 12.5, 2.5, 0), Vector4(6, 5.5, 1.5, 0), Vector4(8, 8.5, 3.5, -1)], 2.8)


## Tall grass, about 70% of the witch: few broad blades, so a whole patch of it stays calm.
func _tall_grass_wide(c: Canvas) -> void:
	_grass(c, [Vector4(6, 4, 4, -1), Vector4(14, 16.5, 3, -1), Vector4(10, 9.5, -1, 0), Vector4(6, 1.5, 11, 0),
			Vector4(14, 18.5, 10, 0)], 6.0)


func _tall_grass_thin(c: Canvas) -> void:
	_grass(c, [Vector4(10, 12, 2, -1), Vector4(7, 7.5, -1, 0), Vector4(5, 1.5, 11, 0), Vector4(11, 14.5, 12, 0)], 5.4)


## With two dry seed heads.
func _tall_grass_seeds(c: Canvas) -> void:
	for stalk: PackedVector2Array in [PackedVector2Array([Vector2(7, 25), Vector2(6, 14), Vector2(4, 5)]),
			PackedVector2Array([Vector2(10, 25), Vector2(11, 14), Vector2(12.5, 4)])]:
		c.form(c.limb(stalk, [1.0, 0.8, 0.7]), "Moss", 1, 0, -1)
		c.form(c.limb([stalk[2] + Vector2(0, -2), stalk[2] + Vector2(0, 2.5)], [0.9, 1.5]), "Earth", 1, 1)
	_grass(c, [Vector4(9, 8.5, 7, -1), Vector4(5, 1.5, 10, 0), Vector4(12, 16.5, 12, 0)], 6.0)


# --- Foreground corners ----------------------------------------------------------------------------------------------

func _foreground() -> void:
	piece("foreground/forest_foreground_bottom_left", Vector2i(128, 96), _fore_bottom_left, true, _on_foreground())
	piece("foreground/forest_foreground_top_left", Vector2i(128, 112), _fore_top_left, true, _on_foreground())
	piece("foreground/forest_foreground_right", Vector2i(112, 104), _fore_right, true, _on_foreground())


## The corners stay dark and quiet: a little red, no eye.
func _on_foreground() -> Parasite.Options:
	var options := Parasite.Options.new()
	options.cover = 0.2
	options.growth_scale = 0.6
	options.growths = 2
	options.eye = Parasite.Eye.NEVER
	return options


## A plain dark shape close to the camera: one flat shade with a thin lighter rim on its upper left. It runs off the
## screen's edge without an outline there.
func _dark(c: Canvas, mask: PackedByteArray, back: bool = false) -> void:
	c.grounded = false
	c.outline(mask)
	c.patch(mask, "Neutral dark" if back else "Earth dark")
	for y: int in c.size.y:
		for x: int in c.size.x:
			if mask[y * c.size.x + x] == 1 and x >= 2 and y >= 2 and (mask[(y - 2) * c.size.x + x - 2] == 0):
				c.dot(x, y, "Earth dark" if back else "Earth shadow")


func _fore_bottom_left(c: Canvas) -> void:
	for blade: Vector3 in [Vector3(20, 6, 22), Vector3(44, 50, 40), Vector3(64, 90, 62)]:
		_dark(c, c.thorn(Vector2(blade.x, 96), Vector2(blade.y, blade.z), 15.0, -4.0), true)
	_dark(c, c.limb([Vector2(-6, 44), Vector2(22, 58), Vector2(46, 82), Vector2(52, 104)], [13.0, 12.0, 10.0, 9.0]))
	_dark(c, c.thorn(Vector2(24, 58), Vector2(44, 34), 13.0, -2.0))
	_dark(c, c.polygon([Vector2(-1, 72), Vector2(14, 70), Vector2(34, 80), Vector2(62, 82), Vector2(84, 90),
			Vector2(124, 97), Vector2(-1, 97)]))
	for blade: Vector3 in [Vector3(74, 72, 68), Vector3(86, 102, 74), Vector3(96, 120, 86)]:
		_dark(c, c.thorn(Vector2(blade.x, 97), Vector2(blade.y, blade.z), 9.0, -2.0))


func _fore_top_left(c: Canvas) -> void:
	_dark(c, c.limb([Vector2(46, -8), Vector2(50, 26), Vector2(38, 52), Vector2(46, 78), Vector2(40, 100)],
			[7.0, 6.0, 4.0, 2.5, 0.8]), true)
	_dark(c, c.limb([Vector2(92, -8), Vector2(86, 18), Vector2(94, 36), Vector2(88, 54)], [5.0, 4.0, 2.5, 0.8]), true)
	_dark(c, c.polygon([Vector2(-1, -1), Vector2(126, -1), Vector2(96, 8), Vector2(72, 12), Vector2(56, 24),
			Vector2(32, 26), Vector2(18, 44), Vector2(-1, 56)]))
	_dark(c, c.limb([Vector2(14, 20), Vector2(20, 50), Vector2(10, 72), Vector2(16, 92), Vector2(12, 108)],
			[8.0, 6.0, 4.0, 2.5, 0.8]))
	_dark(c, c.thorn(Vector2(18, 54), Vector2(36, 66), 8.0, -2.0))


## Thorn roots hanging from the top right corner: its top and right sides run off the screen. The upper part stays
## under the top bar, so most of what is seen is the hanging ends.
func _fore_right(c: Canvas) -> void:
	c.grounded = false
	_dark(c, c.limb([Vector2(34, -8), Vector2(40, 34), Vector2(30, 52), Vector2(36, 70), Vector2(31, 82)],
			[6.0, 4.5, 3.0, 2.0, 0.8]), true)
	_dark(c, c.limb([Vector2(66, -8), Vector2(60, 40), Vector2(70, 66), Vector2(62, 90), Vector2(66, 102)],
			[9.0, 7.0, 5.0, 2.5, 0.8]))
	_dark(c, c.polygon([Vector2(8, -1), Vector2(113, -1), Vector2(113, 86), Vector2(98, 66), Vector2(94, 46),
			Vector2(76, 40), Vector2(58, 26), Vector2(38, 24)]))
	_dark(c, c.limb([Vector2(100, 40), Vector2(90, 62), Vector2(98, 80), Vector2(94, 98)], [7.0, 5.0, 3.0, 0.8]))
	_dark(c, c.thorn(Vector2(62, 52), Vector2(44, 66), 9.0, 2.0))
	_dark(c, c.thorn(Vector2(92, 58), Vector2(76, 76), 9.0, 2.0))


# --- Walk-in finds ---------------------------------------------------------------------------------------------------

func _finds() -> void:
	piece("finds/forest_grave_1", Vector2i(16, 22), _grave_1)
	piece("finds/forest_grave_2", Vector2i(17, 23), _grave_2)
	piece("finds/forest_grave_3", Vector2i(14, 20), _grave_3)
	piece("finds/forest_grave_4", Vector2i(16, 21), _grave_4)
	piece("finds/forest_grave_5", Vector2i(17, 20), _grave_5)
	piece("finds/forest_church_arch", Vector2i(58, 77), _church_arch, true, Parasite.Options.shaped(Parasite.Shape.DRIPS))
	piece("finds/forest_church_stump", Vector2i(15, 35), _church_stump)
	var bell := Parasite.Options.new()
	bell.over_vivid = true
	bell.eye = Parasite.Eye.NEVER
	piece("finds/forest_church_bell", Vector2i(18, 16), _church_bell, true, bell)
	piece("finds/forest_church_pew_1", Vector2i(33, 18), _pew_1)
	piece("finds/forest_church_pew_2", Vector2i(33, 18), _pew_2)


## A gravestone: its outline, the middle of its cross, and how high the moss climbs on its left.
func _gravestone(c: Canvas, points: PackedVector2Array, cross: Vector2, moss: float) -> void:
	var mask: PackedByteArray = c.polygon(points)
	c.form(mask, "Dungeon cold", 2, 4)
	c.line([cross + Vector2(0, -3), cross + Vector2(0, 4)], "Dungeon cold dark", mask)
	c.line([cross + Vector2(-2, -1), cross + Vector2(2, -1)], "Dungeon cold dark", mask)
	var foot: float = c.size.y - 1
	c.coat(c.polygon([Vector2(0, foot - moss), Vector2(5, foot - moss), Vector2(9, foot - 2), Vector2(10, foot),
			Vector2(0, foot)]), mask, "Moss")


func _grave_1(c: Canvas) -> void:
	_gravestone(c, [Vector2(2, 21), Vector2(1, 9), Vector2(5, 2), Vector2(10, 1), Vector2(14, 7), Vector2(14, 21)],
			Vector2(7, 9), 6)


func _grave_2(c: Canvas) -> void:
	_gravestone(c, [Vector2(1, 22), Vector2(3, 8), Vector2(8, 1), Vector2(12, 2), Vector2(16, 9), Vector2(14, 22)],
			Vector2(9, 9), 5)


## Snapped: the top is broken off.
func _grave_3(c: Canvas) -> void:
	_gravestone(c, [Vector2(1, 19), Vector2(2, 6), Vector2(5, 3), Vector2(7, 6), Vector2(9, 1), Vector2(13, 5),
			Vector2(12, 19)], Vector2(7, 11), 4)


func _grave_4(c: Canvas) -> void:
	_gravestone(c, [Vector2(4, 20), Vector2(1, 8), Vector2(2, 3), Vector2(7, 1), Vector2(11, 3), Vector2(15, 18),
			Vector2(13, 20)], Vector2(6, 9), 6)
	c.line([Vector2(9, 3), Vector2(8, 6), Vector2(10, 8)], "Dungeon cold dark")


## A rounded stone that has sunk on one side.
func _grave_5(c: Canvas) -> void:
	_gravestone(c, [Vector2(2, 19), Vector2(3, 8), Vector2(6, 3), Vector2(10, 1), Vector2(14, 3), Vector2(16, 8),
			Vector2(14, 19)], Vector2(10, 9), 7)


func _church_stone(c: Canvas, points: PackedVector2Array) -> PackedByteArray:
	var mask: PackedByteArray = c.polygon(points)
	c.form(mask, "Dungeon cold", 2, 4)
	return mask


func _church_arch(c: Canvas) -> void:
	var arch: PackedByteArray = _church_stone(c, [Vector2(2, 72), Vector2(2, 36), Vector2(4, 25), Vector2(9, 15),
			Vector2(17, 7), Vector2(25, 2.5), Vector2(31, 1), Vector2(34, 2), Vector2(43, 7), Vector2(51, 15),
			Vector2(55, 22), Vector2(57, 26), Vector2(50, 25), Vector2(46, 26), Vector2(44, 24), Vector2(37, 16),
			Vector2(31, 11), Vector2(29, 11), Vector2(22, 16), Vector2(16, 24), Vector2(12, 34), Vector2(11, 44),
			Vector2(11, 72)])
	for joint: Array in [[Vector2(2, 62), Vector2(10, 62)], [Vector2(2, 50), Vector2(10, 50)], [Vector2(2, 37), Vector2(11, 38)],
			[Vector2(6, 22), Vector2(14, 27)], [Vector2(16, 9), Vector2(21, 17)], [Vector2(38, 5), Vector2(35, 13)],
			[Vector2(52, 19), Vector2(45, 24)]]:
		c.line(joint, "Dungeon cold dark", arch)
	_church_stone(c, [Vector2(1, 76), Vector2(1, 71), Vector2(13, 71), Vector2(13, 76)])


func _church_stump(c: Canvas) -> void:
	var shaft: PackedByteArray = _church_stone(c, [Vector2(3, 30), Vector2(3, 3), Vector2(5, 5), Vector2(7, 1),
			Vector2(9, 4), Vector2(12, 3), Vector2(12, 30)])
	c.line([Vector2(3, 20), Vector2(11, 20)], "Dungeon cold dark", shaft)
	_church_stone(c, [Vector2(1, 34), Vector2(1, 29), Vector2(14, 29), Vector2(14, 34)])


## The fallen bell, a little askew on the floor.
func _church_bell(c: Canvas) -> void:
	c.form(c.polygon([Vector2(7, 4), Vector2(7, 1), Vector2(12, 1), Vector2(12, 4)]), "Moonlight yellow", 1, 2, -1)
	var dome: PackedByteArray = c.polygon([Vector2(1, 15), Vector2(1, 13), Vector2(3, 11), Vector2(4, 6), Vector2(7, 3.5),
			Vector2(11, 3.5), Vector2(14, 6), Vector2(15, 11), Vector2(17, 13), Vector2(17, 15)])
	c.form(dome, "Moonlight yellow", 2, 5)
	c.line([Vector2(3, 11), Vector2(15, 11)], "Moonlight yellow dark", dome)


func _plank(c: Canvas, points: PackedVector2Array, step: int = 0) -> void:
	c.form(c.polygon(points), "Earth", 1, 2, step)


func _pew_1(c: Canvas) -> void:
	_plank(c, [Vector2(4, 4), Vector2(29, 4), Vector2(29, 10), Vector2(4, 10)])
	for x: float in [1.0, 28.0]:
		_plank(c, [Vector2(x, 1), Vector2(x + 4, 1), Vector2(x + 4, 17), Vector2(x, 17)])
	_plank(c, [Vector2(3, 11), Vector2(30, 11), Vector2(30, 14), Vector2(3, 14)])


## The broken one: a post snapped short, the seat hanging down to that side.
func _pew_2(c: Canvas) -> void:
	_plank(c, [Vector2(4, 4), Vector2(22, 4), Vector2(19, 7), Vector2(23, 10), Vector2(4, 10)])
	_plank(c, [Vector2(1, 1), Vector2(5, 1), Vector2(5, 17), Vector2(1, 17)])
	_plank(c, [Vector2(27, 10), Vector2(29, 8), Vector2(32, 11), Vector2(32, 17), Vector2(27, 17)], -1)
	_plank(c, [Vector2(3, 10), Vector2(29, 14), Vector2(29, 17), Vector2(3, 13)])


# --- Decorations -----------------------------------------------------------------------------------------------------

func _props() -> void:
	piece("props/forest_grave_post", Vector2i(21, 35), _grave_post)
	piece("props/forest_iron_lantern", Vector2i(22, 47), _iron_lantern)
	piece("props/forest_rock_1", Vector2i(26, 20), _rock_1)
	piece("props/forest_rock_2", Vector2i(28, 22), _rock_2)
	piece("props/forest_rock_3", Vector2i(32, 26), _rock_3)
	piece("props/forest_rock_4", Vector2i(38, 28), _rock_4)
	piece("props/forest_dead_tree_1", Vector2i(35, 58), _dead_tree_1)
	piece("props/forest_dead_tree_2", Vector2i(35, 61), _dead_tree_2)


## A leaning wooden cross with a dull brown rag.
func _grave_post(c: Canvas) -> void:
	c.form(c.polygon([Vector2(6, 34), Vector2(7, 1), Vector2(11, 1), Vector2(10, 34)]), "Earth", 1, 2)
	c.form(c.polygon([Vector2(1, 8), Vector2(19, 6), Vector2(19, 9), Vector2(1, 11)]), "Earth", 1, 1)
	# Cloth: it hangs a little askew, one side bellies out, the end is forked and one fold lies in shade.
	var rag: PackedByteArray = c.polygon([Vector2(11, 6), Vector2(18, 6), Vector2(17.5, 11), Vector2(19, 15),
			Vector2(19.5, 24), Vector2(16, 18.5), Vector2(12, 23), Vector2(12.5, 16), Vector2(11, 12)])
	c.form(rag, "Bakery warm", 1, 2, -1)
	c.patch(c.polygon([Vector2(14, 8), Vector2(15.5, 8), Vector2(18.5, 20), Vector2(18, 22), Vector2(15.5, 17),
			Vector2(15, 12)]), "Bakery warm dark", rag)


func _iron_lantern(c: Canvas) -> void:
	c.form(c.limb([Vector2(4, 47), Vector2(3.5, 34), Vector2(3, 18), Vector2(4, 7), Vector2(8, 2.5), Vector2(13, 3),
			Vector2(15, 6)], [1.8, 1.7, 1.6, 1.5, 1.5, 1.4, 1.3]), "Neutral", 1, 1)
	var cap: PackedByteArray = c.polygon([Vector2(9, 12), Vector2(12, 7), Vector2(18, 7), Vector2(21, 12)])
	c.form(cap, "Neutral", 1, 3)
	var glass := Rect2(10, 13, 10, 10)
	c.outline(c.rect(glass))
	c.patch(c.rect(glass), "Moonlight yellow base")
	c.patch(c.rect(Rect2(17, 13, 3, 10)), "Moonlight yellow shadow")
	c.patch(c.rect(Rect2(13, 15, 3, 7)), "Moonlight yellow light")
	c.form(c.rect(Rect2(9, 24, 12, 3)), "Neutral", 1, 3)


## A faceted rock: the whole shape, the flat top that catches the light, and moss on a shoulder.
func _rock(c: Canvas, shape: PackedVector2Array, top: PackedVector2Array, crack: PackedVector2Array,
		moss: Rect2 = Rect2()) -> void:
	var mask: PackedByteArray = c.polygon(shape)
	c.form(mask, "Earth", 2, 6)
	c.patch(c.polygon(top), "Earth light", mask)
	c.line(crack, "Earth dark", mask)
	if moss.has_area():
		c.coat(c.blob(moss.get_center(), moss.size * 0.5, 0.25, 4), mask, "Moss")


func _rock_1(c: Canvas) -> void:
	_rock(c, [Vector2(1, 19), Vector2(3, 9), Vector2(9, 2), Vector2(18, 4), Vector2(24, 12), Vector2(25, 19)],
			[Vector2(6, 7), Vector2(9, 3), Vector2(16, 5), Vector2(13, 9)], [Vector2(15, 11), Vector2(17, 14), Vector2(16, 17)])


func _rock_2(c: Canvas) -> void:
	_rock(c, [Vector2(1, 21), Vector2(2, 14), Vector2(7, 9), Vector2(12, 1), Vector2(19, 6), Vector2(21, 11),
			Vector2(26, 14), Vector2(27, 21)], [Vector2(9, 7), Vector2(12, 2), Vector2(17, 6), Vector2(12, 11)],
			[Vector2(7, 12), Vector2(10, 15), Vector2(9, 18)], Rect2(17, 9, 11, 7))


func _rock_3(c: Canvas) -> void:
	_rock(c, [Vector2(1, 25), Vector2(2, 12), Vector2(8, 4), Vector2(17, 1), Vector2(27, 6), Vector2(31, 16),
			Vector2(30, 25)], [Vector2(5, 10), Vector2(9, 5), Vector2(17, 2), Vector2(24, 7), Vector2(14, 10)],
			[Vector2(21, 14), Vector2(23, 18), Vector2(21, 22)], Rect2(1, 7, 12, 7))


func _rock_4(c: Canvas) -> void:
	_rock(c, [Vector2(16, 27), Vector2(14, 10), Vector2(21, 1), Vector2(29, 4), Vector2(36, 15), Vector2(37, 27)],
			[Vector2(17, 8), Vector2(21, 2), Vector2(28, 5), Vector2(23, 11)], [Vector2(28, 14), Vector2(30, 19)],
			Rect2(27, 6, 11, 8))
	_rock(c, [Vector2(1, 27), Vector2(3, 17), Vector2(10, 11), Vector2(18, 14), Vector2(22, 22), Vector2(22, 27)],
			[Vector2(5, 16), Vector2(10, 12), Vector2(17, 15), Vector2(12, 18)], [Vector2(9, 21), Vector2(11, 24)])


## A bare tree: branches behind first, then the trunk with its roots.
func _branch(c: Canvas, path: PackedVector2Array, width: float, step: int = 0) -> void:
	c.form(c.limb(path, [width, width * 0.65, 0.5]), "Earth", 1, 2, step)


func _dead_tree_1(c: Canvas) -> void:
	_branch(c, [Vector2(17, 30), Vector2(7, 24), Vector2(2, 10)], 2.8)
	_branch(c, [Vector2(7, 24), Vector2(2, 23), Vector2(1.5, 19)], 1.4)
	_branch(c, [Vector2(19, 22), Vector2(27, 15), Vector2(33, 4)], 2.6)
	_branch(c, [Vector2(27, 15), Vector2(32, 17), Vector2(33.5, 13)], 1.4)
	_branch(c, [Vector2(17, 20), Vector2(13, 10), Vector2(16, 1.5)], 2.4)
	var trunk: PackedByteArray = c.polygon([Vector2(8, 57), Vector2(13, 50), Vector2(14, 38), Vector2(13.5, 26),
			Vector2(15, 17), Vector2(18, 21), Vector2(21, 19), Vector2(21, 34), Vector2(22, 49), Vector2(28, 57)])
	_trunk(c, trunk)
	c.patch(c.ellipse(Vector2(17.5, 34), Vector2(2.2, 3.4)), "Earth dark", trunk)
	c.line([Vector2(17, 42), Vector2(17, 49)], "Earth shadow", trunk)


func _dead_tree_2(c: Canvas) -> void:
	_branch(c, [Vector2(18, 36), Vector2(29, 29), Vector2(33, 17)], 3.0)
	_branch(c, [Vector2(29, 29), Vector2(33.5, 30), Vector2(33.5, 25)], 1.4)
	_branch(c, [Vector2(14, 27), Vector2(6, 20), Vector2(5, 7)], 2.8)
	_branch(c, [Vector2(6, 20), Vector2(1.5, 17), Vector2(1.5, 12)], 1.4)
	# The top snapped off, ragged.
	var trunk: PackedByteArray = c.polygon([Vector2(6, 60), Vector2(12, 53), Vector2(13, 40), Vector2(11, 26),
			Vector2(12, 8), Vector2(15, 13), Vector2(17, 1), Vector2(19, 10), Vector2(21, 7), Vector2(20, 26),
			Vector2(21, 46), Vector2(24, 54), Vector2(29, 60)])
	_trunk(c, trunk)
	c.line([Vector2(15, 18), Vector2(15, 30), Vector2(16, 32), Vector2(16, 41)], "Earth shadow", trunk)
