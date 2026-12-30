extends "res://tools/art/scenery/scenery_builder.gd"
## The sunlit depths' scenery (rooms 6-7): mossy boulders, giant living roots, a curtain of vines, grass hanging over the
## drop, a giant bird's nest, a toppled idol and the birds in the fog.
##   $GODOT --headless --path . -s tools/art/scenery/sunlit.gd -- <folder> [part of a name]

const DARK := "Neutral dark"
## Rows after which the columns' shafts repeat.
const SHAFT_ROWS := 64
## How deep the soil behind the hanging grass is where one edge piece goes on into the next.
const EDGE_JOIN := 17.0
## Height of the band of ground under the floor's edge, and the rows its pale and its dark soil end at where one piece goes on
## into the next.
const BAND_ROWS := 56
const BAND_JOIN := Vector2i(24, 46)
## Heights of the ragged pieces under the band, and how deep they are where one goes on into the next.
const FOOT_ROWS: PackedInt32Array = [34, 26, 40, 30]
const FOOT_JOIN := 7.0
const SEE_THROUGH := 0.22
const SEE_THROUGH_CORE := 0.32

const SPARK: PackedStringArray = [".L.", "LWL", ".L."]
const SPARK_KEY: Dictionary[String, String] = {"L": "Moonlight yellow light", "W": "Witch white light"}


func _draw_all() -> void:
	_low_walls()
	_columns()
	_gates()
	_tiles()
	_overlays()
	_shafts()
	_edges()
	_small_growth()
	_foreground()
	_nest()
	_idol()
	_birds()


## Options of the parasite: the large growth at [param at], [param scale] times its usual size, and one small one. Less than
## the kit's own amount: the boulder, root or idol under it must still be told apart.
func _red(at: Vector2 = Vector2.INF, scale: float = 0.65, cover: float = 0.28) -> Parasite.Options:
	var options := Parasite.Options.new()
	options.heavy_at = at
	options.light_at = at
	options.growth_scale = scale
	options.cover = cover
	options.growths = 1
	options.eye_chance = 0.2
	return options


## A column's shaft repeats every 2 m: no eye, which would repeat with it.
func _red_shaft(at: Vector2) -> Parasite.Options:
	var options: Parasite.Options = _red(at, 0.55, 0.24)
	options.eye = Parasite.Eye.NEVER
	return options


## Flat ground: veins and a skin, hardly a lump, never an eye.
func _red_flat(cover: float = 0.3, scale: float = 0.3, growths: int = 0) -> Parasite.Options:
	var options := Parasite.Options.new()
	options.cover = cover
	options.growth_scale = scale
	options.growths = growths
	options.eye = Parasite.Eye.NEVER
	return options


# --- Grass, leaves, boulders -----------------------------------------------------------------------------------------

## A tall blade; [param step] -1 for one behind.
func _blade(c: Canvas, root: Vector2, tip: Vector2, width: float, bend: float = 0.0, step: int = 0) -> void:
	c.form(c.thorn(root, tip, width, bend), "Moss", 1, 2 if width >= 4.0 else 1, step)


## A tuft of [param tall] pixels standing at [param at]: outer blades first, the middle one in front.
func _tuft(c: Canvas, at: Vector2, tall: float, spread: float, step: int = 0) -> void:
	_blade(c, at + Vector2(-2, 0), at + Vector2(-spread, -tall * 0.6), 4.5, -1.0, step)
	_blade(c, at + Vector2(2, 0), at + Vector2(spread, -tall * 0.68), 4.5, 1.2, step - 1)
	_blade(c, at, at + Vector2(c.rng.randf_range(-1.5, 1.5), -tall), 5.0, c.rng.randf_range(-0.8, 0.8), step)


## A round mossy boulder standing on [param foot]: [param half] its half width, [param tall] its height, [param cover] how
## far down the moss reaches.
func _boulder(c: Canvas, middle: float, half: float, tall: float, cover: float = 0.5, step: int = 0) -> void:
	var foot: float = c.size.y - 1.0
	var points := PackedVector2Array([Vector2(middle - half, foot + 1.0)])
	for i: int in 13:
		var a: float = PI + PI * i / 12.0
		var wobble: float = 1.0 + c.rng.randf_range(-0.05, 0.05)
		points.append(Vector2(middle + signf(cos(a)) * pow(absf(cos(a)), 0.75) * half * wobble,
				foot - tall * 0.25 + signf(sin(a)) * pow(absf(sin(a)), 0.85) * tall * 0.75 * wobble))
	points.append(Vector2(middle + half, foot + 1.0))
	var rock: PackedByteArray = c.polygon(points)
	c.form(rock, "Earth", 2, maxi(roundi(half * 0.35), 2), step)
	# The moss: the crown down to a ragged line, a few tongues lower.
	var line: float = foot - tall * (1.0 - cover)
	var moss := PackedVector2Array([Vector2(middle - half - 2, foot - tall - 3), Vector2(middle + half + 2, foot - tall - 3)])
	var steps: int = maxi(roundi(half / 2.5), 3)
	for i: int in steps + 1:
		var x: float = lerpf(middle + half + 2, middle - half - 2, float(i) / steps)
		var hang: float = c.rng.randf_range(1.5, 4.0) if i % 2 == 1 else c.rng.randf_range(-2.0, 0.5)
		moss.append(Vector2(x, line + hang))
	var cap: PackedByteArray = Canvas.overlap(c.polygon(moss), rock)
	c.coat(cap, rock, "Moss", step)
	# Its right side in shadow, a light patch on the upper left.
	c.patch(Canvas.cut(cap, c.ellipse(Vector2(middle - half * 0.25, foot - tall * 0.55), Vector2(half, tall * 0.75))),
			"Moss shadow" if step == 0 else "Moss dark", cap)
	if step == 0:
		c.patch(c.ellipse(Vector2(middle - half * 0.42, foot - tall * 0.78), Vector2(half * 0.28, tall * 0.1), -25.0),
				"Moss light", cap)
	if half >= 8.0:
		var from := Vector2(middle - half * 0.15, foot - tall * 0.2)
		c.line([from, from + Vector2(3, -2), from + Vector2(6, -2)], "Earth shadow" if step == 0 else "Earth dark", rock)


# --- Low walls -------------------------------------------------------------------------------------------------------

func _low_walls() -> void:
	var wide := Vector2i(54, 30)
	piece("walls/sunlit_low_wall_1", wide, _low_wall_1, true, _red())
	piece("walls/sunlit_low_wall_2", wide, _low_wall_2, true, _red())
	piece("walls/sunlit_low_wall_3", wide, _low_wall_3, true, _red())
	piece("walls/sunlit_low_wall_4", wide, _low_wall_4, true, _red())
	var narrow := Vector2i(28, 30)
	piece("walls/sunlit_low_wall_narrow_1", narrow, _low_wall_narrow_1, true, _red(Vector2.INF, 0.6))
	piece("walls/sunlit_low_wall_narrow_2", narrow, _low_wall_narrow_2, true, _red(Vector2.INF, 0.6))
	piece("walls/sunlit_low_wall_narrow_3", narrow, _low_wall_narrow_3, true, _red(Vector2.INF, 0.6))
	piece("walls/sunlit_low_wall_end", Vector2i(30, 22), _low_wall_end, true, _red(Vector2.INF, 0.6))


func _low_wall_1(c: Canvas) -> void:
	_boulder(c, 22, 18, 28)
	_boulder(c, 41, 12, 18, 0.55)
	_tuft(c, Vector2(8, 29), 14, 7)
	_tuft(c, Vector2(31, 29), 10, 6)


func _low_wall_2(c: Canvas) -> void:
	_boulder(c, 13, 12, 20, 0.45)
	_boulder(c, 36, 17, 26, 0.55)
	_tuft(c, Vector2(22, 29), 13, 7)
	_tuft(c, Vector2(46, 29), 11, 6)


func _low_wall_3(c: Canvas) -> void:
	_tuft(c, Vector2(27, 14), 12, 7, -1)
	_boulder(c, 15, 14, 23)
	_boulder(c, 40, 13, 24, 0.45)
	_boulder(c, 28, 9, 13, 0.6)
	_tuft(c, Vector2(9, 29), 10, 6)
	_tuft(c, Vector2(44, 29), 13, 6)


func _low_wall_4(c: Canvas) -> void:
	_boulder(c, 37, 16, 21, 0.55)
	_boulder(c, 16, 15, 17, 0.45)
	_tuft(c, Vector2(7, 29), 11, 5)
	_tuft(c, Vector2(27, 29), 19, 7)
	_tuft(c, Vector2(47, 29), 9, 5)


func _low_wall_narrow_1(c: Canvas) -> void:
	_boulder(c, 14, 12, 27)
	_tuft(c, Vector2(8, 29), 12, 6)


func _low_wall_narrow_2(c: Canvas) -> void:
	_boulder(c, 16, 10, 24, 0.55)
	_boulder(c, 9, 8, 13)
	_tuft(c, Vector2(20, 29), 13, 6)


func _low_wall_narrow_3(c: Canvas) -> void:
	_tuft(c, Vector2(20, 14), 11, 6, -1)
	_boulder(c, 13, 12, 21, 0.45)
	_tuft(c, Vector2(18, 29), 10, 6)


func _low_wall_end(c: Canvas) -> void:
	_boulder(c, 13, 11, 17)
	_boulder(c, 23, 5, 9, 0.6)
	_tuft(c, Vector2(20, 21), 13, 7)


# --- Columns: a giant living root, a second one winding round it -----------------------------------------------------

func _columns() -> void:
	piece("walls/sunlit_column_foot", Vector2i(52, 30), _column_foot.bind(26.0), true, _red(Vector2(24, 17)))
	piece("walls/sunlit_column_shaft", Vector2i(26, SHAFT_ROWS), _column_shaft, true, _red_shaft(Vector2(11, 30)))
	piece("walls/sunlit_column_back", Vector2i(26, SHAFT_ROWS), _column_back, true, _red_shaft(Vector2(9, 40)))
	piece("walls/sunlit_column_wide_foot", Vector2i(68, 34), _column_foot.bind(40.0), true, _red(Vector2(32, 20)))
	piece("walls/sunlit_column_wide_shaft", Vector2i(40, SHAFT_ROWS), _column_shaft, true, _red_shaft(Vector2(17, 34)))


## Left and right edge of a trunk [param width] wide at row [param y]; whole waves over the shaft, so it repeats.
func _trunk_edges(width: float, y: float) -> Vector2:
	var a: float = TAU * y / SHAFT_ROWS
	return Vector2(2.0 + 0.8 * sin(a) + 0.4 * sin(a * 3.0), width - 2.0 + 0.8 * sin(a * 2.0) - 0.4 * sin(a * 3.0))


## Where the winding root is at row [param y], from the trunk's left.
func _winding(width: float, y: float) -> float:
	return width * 0.5 + width * 0.24 * sin(TAU * y / SHAFT_ROWS + 0.7)


## Light, base, shadow and a last dark strip across each row.
func _round(c: Canvas, mask: PackedByteArray) -> void:
	var colours: Array[String] = ["Earth dark", "Earth shadow", "Earth base", "Earth light"]
	for y: int in c.size.y:
		var from: int = -1
		var turn: float = TAU * y / SHAFT_ROWS
		for x: int in c.size.x + 1:
			var here: bool = x < c.size.x and mask[y * c.size.x + x] == 1
			if here and from < 0:
				from = x
			elif not here and from >= 0:
				var wide: float = x - from
				var lit_to: float = from + maxf(wide * 0.16, 2.0) + 0.7 * sin(turn * 2.0)
				var shade_from: float = from + wide * 0.64 + 1.2 * sin(turn)
				for at: int in range(from, x):
					var shade: int = 3 if at + 0.5 < lit_to else 2 if at + 0.5 < shade_from else 1
					c.dot(at, y, colours[shade])
				from = -1


func _trunk_mask(c: Canvas, width: float, from: float, rows: int, flare: float) -> PackedByteArray:
	var mask: PackedByteArray = c.nothing()
	for y: int in rows:
		var edge: Vector2 = _trunk_edges(width, y)
		var out: float = pow(float(y) / rows, 2.6) * flare
		for x: int in range(maxi(roundi(from + edge.x - out), 1 if flare > 0.0 else 0),
				mini(roundi(from + edge.y + out), c.size.x - (1 if flare > 0.0 else 0))):
			mask[y * c.size.x + x] = 1
	return mask


## Patches of moss on the bark: [x as a share of the width, row, half width].
func _bark_moss(c: Canvas, on: PackedByteArray, from: float, width: float, patches: Array) -> void:
	for patch: Array in patches:
		var at := Vector2(from + width * patch[0], patch[1])
		c.coat(c.blob(at, Vector2(patch[2], patch[2] * 0.7), 0.2, 4), on, "Moss")


func _column_shaft(c: Canvas) -> void:
	c.repeat_y = true
	var width: float = c.size.x
	var mask: PackedByteArray = _trunk_mask(c, width, 0.0, c.size.y, 0.0)
	c.outline(mask)
	_round(c, mask)
	# The bark's own lines.
	c.line([Vector2(width * 0.74, 2), Vector2(width * 0.72, 14), Vector2(width * 0.78, 22)], "Earth dark", mask)
	c.line([Vector2(width * 0.26, 36), Vector2(width * 0.22, 46), Vector2(width * 0.28, 52)], "Earth shadow", mask)
	var path := PackedVector2Array()
	for i: int in 25:
		var y: float = -16.0 + i * 4.0
		path.append(Vector2(_winding(width, y), y))
	var thick: float = width * 0.13
	var root: PackedByteArray = c.limb(path, [thick])
	c.form(root, "Earth", 2 if width < 30.0 else 3, 2 if width < 30.0 else 4)
	var moss: Array = [[0.2, 9, 3.5], [0.82, 30, 3.0], [0.24, 55, 2.5]]
	_bark_moss(c, Canvas.join(mask, root), 0.0, width, moss)


## The second drawing just behind: two thinner, darker roots.
func _column_back(c: Canvas) -> void:
	c.repeat_y = true
	for strand: Array in [[9.0, 5.5, 0.4, 1], [18.0, 4.0, 2.9, 2]]:
		var path := PackedVector2Array()
		for i: int in 25:
			var y: float = -16.0 + i * 4.0
			path.append(Vector2(strand[0] + 3.5 * sin(TAU * y / SHAFT_ROWS * strand[3] + strand[2]), y))
		c.form(c.limb(path, [strand[1]]), "Earth", 1, 3, -1)


## A root that runs out over the ground from a column's foot.
func _ground_root(c: Canvas, path: PackedVector2Array, radii: PackedFloat32Array, step: int = 0) -> void:
	c.form(c.limb(path, radii), "Earth", 2, 2, step)


func _column_foot(c: Canvas, width: float) -> void:
	var from: float = (c.size.x - width) * 0.5
	var foot: float = c.size.y - 1.0
	var mask: PackedByteArray = _trunk_mask(c, width, from, c.size.y - 1, width * 0.3)
	c.outline(mask)
	_round(c, mask)
	var mid: float = c.size.x * 0.5
	_ground_root(c, [Vector2(from + 6, foot - 13), Vector2(from - 2, foot - 5), Vector2(4, foot - 2)], [3.0, 2.6, 1.2])
	_ground_root(c, [Vector2(mid - 3, foot - 8), Vector2(mid - 6, foot - 3), Vector2(mid - 11, foot - 1)], [2.6, 2.2, 1.0], -1)
	# The winding root comes down the shaft and runs out to the right.
	var path := PackedVector2Array()
	for y: int in [-8, -4, 0, 4, 8, 12]:
		path.append(Vector2(from + _winding(width, y), y))
	path.append_array([Vector2(from + width * 0.8, foot - 10), Vector2(from + width + 1, foot - 3),
			Vector2(c.size.x - 4, foot - 2)])
	var thick: float = width * 0.13
	var root: PackedByteArray = c.limb(path, [thick, thick, thick, thick * 0.9, 1.2])
	c.form(root, "Earth", 2 if width < 30.0 else 3, 2 if width < 30.0 else 4)
	# Where the shaft goes on: its own rows, so the root has no lit end there.
	var shaft := Canvas.new(Vector2i(roundi(width), SHAFT_ROWS), 0)
	_column_shaft(shaft)
	c.image.blit_rect(shaft.image, Rect2i(0, 0, shaft.size.x, 4), Vector2i(roundi(from), 0))
	_bark_moss(c, Canvas.join(mask, root), from, width, [[0.12, foot - 9, 4.0], [0.8, 9, 3.0]])
	_tuft(c, Vector2(mid - width * 0.42, foot), 9, 5)
	if width > 30.0:
		_tuft(c, Vector2(mid + 9, foot), 11, 6)


# --- Gates: a curtain of vines in an arch of roots -------------------------------------------------------------------

func _gates() -> void:
	piece("gates/sunlit_gate_closed", Vector2i(76, 68), _gate_closed, true, _red(Vector2(11, 38)))
	var open: Parasite.Options = Parasite.Options.mostly_clean()
	open.heavy_at = Vector2(9, 46)
	open.light_at = Vector2(66, 36)
	piece("gates/sunlit_gate_open", Vector2i(76, 68), _gate_open, true, open)


## The way through both gates.
func _opening(c: Canvas, half: float, top: float) -> PackedByteArray:
	return c.polygon([Vector2(38 - half, 70), Vector2(38 - half, top + half * 1.3), Vector2(38 - half * 0.85, top + half * 0.55),
			Vector2(38 - half * 0.45, top + half * 0.1), Vector2(38, top), Vector2(38 + half * 0.45, top + half * 0.1),
			Vector2(38 + half * 0.85, top + half * 0.55), Vector2(38 + half, top + half * 1.3), Vector2(38 + half, 70)])


## The two roots that make the arch.
func _arch(c: Canvas) -> void:
	var ring: PackedByteArray = c.polygon([Vector2(1, 68), Vector2(6, 60), Vector2(8, 48), Vector2(9, 36), Vector2(13, 24),
			Vector2(20, 14), Vector2(30, 9), Vector2(46, 9), Vector2(56, 14), Vector2(63, 24), Vector2(67, 36),
			Vector2(68, 48), Vector2(70, 60), Vector2(75, 68)])
	ring = Canvas.cut(ring, _opening(c, 21.0, 16.0))
	c.form(ring, "Earth", 3, 5)
	# A second root winding along each leg.
	_ground_root(c, [Vector2(31, 12), Vector2(19, 18), Vector2(16, 28), Vector2(11, 36), Vector2(14, 48), Vector2(12, 58),
			Vector2(5, 66)], [2.4, 2.6, 2.6, 2.6, 2.8, 2.8, 2.0])
	_ground_root(c, [Vector2(47, 12), Vector2(56, 19), Vector2(58, 30), Vector2(65, 40), Vector2(61, 50), Vector2(65, 60),
			Vector2(72, 66)], [2.2, 2.4, 2.4, 2.4, 2.6, 2.8, 2.0])
	c.line([Vector2(66, 44), Vector2(67, 54)], "Earth dark", ring)
	c.line([Vector2(12, 52), Vector2(10, 60)], "Earth shadow", ring)


func _moss_crown(c: Canvas) -> void:
	for clump: Array in [[Vector2(22, 15), Vector2(8, 5.5), 0], [Vector2(54, 14), Vector2(9, 6), 0],
			[Vector2(38, 9), Vector2(17, 7), 0], [Vector2(62, 21), Vector2(5, 5), -1], [Vector2(29, 13), Vector2(8, 5), 0]]:
		var mask: PackedByteArray = c.blob(clump[0], clump[1], 0.1, 6)
		c.form(mask, "Moss", 2, 3, clump[2])
	c.patch(c.ellipse(Vector2(30, 6), Vector2(5, 1.6), -10.0), "Moss light", c.drawn())
	for at: Vector2 in [Vector2(20, 17), Vector2(43, 11), Vector2(55, 16), Vector2(36, 13)]:
		c.line([at, at + Vector2(3, 0)], "Moss shadow", c.drawn())


## One vine: a stem from [param top] down to [param bottom], swaying, with leaves on it.
func _vine(c: Canvas, top: Vector2, bottom: Vector2, thick: float, sway: float, step: int) -> void:
	var path := PackedVector2Array([top, top.lerp(bottom, 0.34) + Vector2(sway, 0), top.lerp(bottom, 0.68) - Vector2(sway, 0),
			bottom])
	c.form(c.limb(path, [thick, thick, thick * 0.85, thick * 0.4]), "Moss", 1, 2, step)
	var y: float = top.y + c.rng.randf_range(6, 12)
	var side: float = 1.0 if c.rng.randf() < 0.5 else -1.0
	while y < bottom.y - 6:
		var share: float = (y - top.y) / (bottom.y - top.y)
		var x: float = lerpf(top.x, bottom.x, share) + sway * sin(share * TAU) * 0.8
		c.form(c.ellipse(Vector2(x + side * (thick + 0.6), y), Vector2(2.4, 1.6), side * 35.0), "Moss", 1, 1, step)
		side = -side
		y += c.rng.randf_range(13, 20)


func _gate_closed(c: Canvas) -> void:
	c.patch(_opening(c, 22.0, 15.0), DARK, _opening(c, 22.0, 15.0))
	# Behind, then in front: uneven ends, so the dark shows at the foot.
	for vine: Array in [[21, 56], [30, 61], [40, 54], [48, 62], [56, 53]]:
		_vine(c, Vector2(vine[0], 17), Vector2(vine[0] + c.rng.randf_range(-1.5, 1.5), vine[1]), 2.4, 1.0, -1)
	for vine: Array in [[18, 49], [25, 58], [34, 52], [43, 60], [52, 56], [59, 47]]:
		_vine(c, Vector2(vine[0], 15), Vector2(vine[0] + c.rng.randf_range(-2.0, 2.0), vine[1]), 2.8, 1.4, 0)
	_arch(c)
	_moss_crown(c)


## The curtain drawn back to one side: it hangs from the top, is tied low against the leg and spreads again.
func _drawn_curtain(c: Canvas, side: float) -> void:
	var x: Callable = func(from_leg: float) -> float: return 38.0 - side * (21.0 - from_leg)
	for strand: Array in [[13.0, 5.0, 61.0, -1], [9.0, 3.0, 54.0, 0], [5.0, 2.0, 64.0, 0]]:
		var path := PackedVector2Array([Vector2(x.call(strand[0]), 17), Vector2(x.call(strand[0] * 0.62), 31),
				Vector2(x.call(strand[1]), 44), Vector2(x.call(strand[1] * 0.8 + 1.0), strand[2])])
		c.form(c.limb(path, [3.0, 2.8, 2.3, 1.0]), "Moss", 1, 2, strand[3])
	# The tie.
	c.form(c.limb([Vector2(x.call(-1.0), 42), Vector2(x.call(4.0), 45), Vector2(x.call(8.0), 43)], [1.4]), "Earth", 1, 1)
	for leaf: Array in [[8.5, 27.0], [6.5, 54.0]]:
		c.form(c.ellipse(Vector2(x.call(leaf[0]), leaf[1]), Vector2(2.4, 1.6), side * 35.0), "Moss", 1, 1)


func _gate_open(c: Canvas) -> void:
	var hole: PackedByteArray = _opening(c, 22.0, 15.0)
	c.patch(hole, "Moonlight yellow shadow")
	c.patch(_opening(c, 18.0, 19.0), "Moonlight yellow base", hole)
	c.patch(_opening(c, 13.0, 28.0), "Moonlight yellow light", hole)
	_drawn_curtain(c, 1.0)
	_drawn_curtain(c, -1.0)
	_arch(c)
	_moss_crown(c)
	# A few short ends still hang from the top.
	_vine(c, Vector2(31, 14), Vector2(30, 24), 1.8, 0.6, 0)
	_vine(c, Vector2(47, 14), Vector2(48, 21), 1.8, 0.5, 0)


# --- Floor: four mossy tiles and the patches laid over them ----------------------------------------------------------

func _tiles() -> void:
	for i: int in 4:
		_infected_by_hand("floor/floor_mossy_%d" % (i + 1), Vector2i(32, 32), _tile.bind(i), _ground_red.bind(i))


## A little clump of moss, flat: [param at] its middle.
func _fleck(c: Canvas, at: Vector2i, shape: int, colour_name: String) -> void:
	const SHAPES: Array = [
		[".XX..", "XXXXX", ".XXX."],
		["..XXX", "XXXX.", ".X..."],
		[".XXX", "XXX."],
		["XX.", ".XX"],
		["...XX..", ".XXXXXX", "XXXXXX.", "..XX..."],
	]
	c.stamp(at, PackedStringArray(SHAPES[shape % SHAPES.size()]), {"X": colour_name})


## Calm: one ground colour and a few small clumps, none of them across the edge, so any tile lies beside any other.
func _tile(c: Canvas, variant: int) -> void:
	c.patch(c.rect(Rect2(0, 0, 32, 32)), "Moss shadow")
	var spots: Array = [
		[[Vector2i(4, 5), 0, "Moss base"], [Vector2i(19, 19), 4, "Moss base"], [Vector2i(22, 6), 2, "Moss dark"]],
		[[Vector2i(18, 9), 1, "Moss base"], [Vector2i(6, 24), 2, "Moss base"], [Vector2i(9, 8), 3, "Moss dark"],
				[Vector2i(24, 26), 3, "Moss dark"]],
		[[Vector2i(9, 13), 4, "Moss base"], [Vector2i(25, 27), 3, "Moss base"]],
		[[Vector2i(23, 13), 0, "Moss base"], [Vector2i(3, 18), 3, "Moss base"], [Vector2i(13, 3), 2, "Moss dark"],
				[Vector2i(16, 25), 1, "Moss base"]],
	]
	for spot: Array in spots[variant]:
		_fleck(c, spot[0], spot[1], spot[2])
	var pale: Array[Vector2i] = [Vector2i(5, 5), Vector2i(20, 9), Vector2i(11, 13), Vector2i(24, 13)]
	c.dot(pale[variant].x, pale[variant].y, "Moss light")
	c.dot(pale[variant].x + 1, pale[variant].y, "Moss light")


func _overlays() -> void:
	_infected_by_hand("floor/sunlit_moss_fill", Vector2i(32, 32), _moss_fill, _ground_red.bind(1))
	_infected_by_hand("floor/sunlit_soil_fill", Vector2i(32, 32), _soil_fill, _ground_red.bind(2))
	_infected_by_hand("floor/sunlit_moss_patch", Vector2i(32, 32), _moss_patch, _patch_red.bind(0))
	_infected_by_hand("floor/sunlit_soil_patch", Vector2i(32, 32), _soil_patch, _patch_red.bind(1))


func _moss_fill(c: Canvas) -> void:
	c.repeat_x = true
	c.repeat_y = true
	c.patch(c.rect(Rect2(0, 0, 32, 32)), "Moss base")
	for spot: Array in [[4, 3, 0], [20, 13, 4], [11, 24, 2]]:
		_fleck(c, Vector2i(spot[0], spot[1]), spot[2], "Moss light")
	for spot: Array in [[27, 3, 2], [25, 25, 3]]:
		_fleck(c, Vector2i(spot[0], spot[1]), spot[2], "Moss shadow")


func _soil_fill(c: Canvas) -> void:
	c.repeat_x = true
	c.repeat_y = true
	c.patch(c.rect(Rect2(0, 0, 32, 32)), "Earth shadow")
	for spot: Array in [[5, 8, 3], [19, 22, 2]]:
		_fleck(c, Vector2i(spot[0], spot[1]), spot[2], "Earth base")
	for spot: Array in [[23, 6, 3], [9, 27, 3], [28, 17, 2]]:
		_fleck(c, Vector2i(spot[0], spot[1]), spot[2], "Earth dark")


## A flat change of ground: one shade, a torn edge near the tile's border, a few loose flecks, no light and no shadow.
func _moss_patch(c: Canvas) -> void:
	c.patch(c.polygon([Vector2(3, 13), Vector2(5, 11), Vector2(5, 8), Vector2(9, 7), Vector2(13, 8), Vector2(15, 4),
			Vector2(18, 6), Vector2(23, 5), Vector2(25, 8), Vector2(23, 11), Vector2(27, 13), Vector2(30, 17),
			Vector2(27, 19), Vector2(28, 23), Vector2(23, 25), Vector2(19, 23), Vector2(17, 27), Vector2(12, 28),
			Vector2(9, 25), Vector2(10, 22), Vector2(4, 21), Vector2(2, 18), Vector2(5, 16)]), "Moss base")
	for spot: Array in [[2, 4, 2], [25, 3, 3], [26, 28, 2], [2, 27, 3]]:
		_fleck(c, Vector2i(spot[0], spot[1]), spot[2], "Moss base")
	# Two small blades.
	for at: Vector2i in [Vector2i(11, 13), Vector2i(19, 18)]:
		c.stamp(at, ["L..L", ".L.L", ".LL."], {"L": "Moss light"})


func _soil_patch(c: Canvas) -> void:
	c.patch(c.polygon([Vector2(2, 18), Vector2(4, 15), Vector2(9, 15), Vector2(10, 12), Vector2(15, 11), Vector2(18, 12),
			Vector2(21, 9), Vector2(26, 9), Vector2(29, 12), Vector2(27, 15), Vector2(30, 17), Vector2(28, 21),
			Vector2(22, 21), Vector2(20, 24), Vector2(14, 23), Vector2(11, 26), Vector2(6, 24), Vector2(7, 21),
			Vector2(3, 21)]), "Earth shadow")
	for spot: Array in [[3, 7, 3], [22, 27, 2], [27, 3, 3], [2, 28, 2]]:
		_fleck(c, Vector2i(spot[0], spot[1]), spot[2], "Earth shadow")
	# Two small grains.
	for at: Vector2i in [Vector2i(11, 17), Vector2i(20, 15)]:
		c.stamp(at, [".XX", "XX."], {"X": "Earth base"})


# --- The parasite on flat ground, by hand: no lump in the middle of a tile, and veins that run on ---------------------

## A piece whose two infected drawings come from [param red], a func(red_canvas, level), not from the kit.
func _infected_by_hand(path: String, size: Vector2i, draw: Callable, red: Callable) -> void:
	piece(path, size, draw, false)
	if not _wanted(path):
		return
	var clean := Canvas.new(size, hash(path))
	draw.call(clean)
	for level: int in [Parasite.LIGHT, Parasite.HEAVY]:
		var layer := Canvas.new(size, hash([path, level]))
		layer.grounded = false
		red.call(layer, level)
		_write("%s_infected_%d" % [path, level], [PxoWriter.Layer.new("Drawing", [clean.image]),
				PxoWriter.Layer.new("Parasite", [layer.image])])


## A vein through [param path]: two pixels thick for its first [param thick] pixels, then one, a brighter stretch now and then.
func _vein(c: Canvas, path: Array, thick: int = 0) -> void:
	var at := PackedVector2Array(path)
	var run: int = 0
	for i: int in at.size() - 1:
		for p: Vector2i in Geometry2D.bresenham_line(Vector2i(at[i]), Vector2i(at[i + 1])):
			if run < thick:
				c.dot(p.x, p.y + 1, "Parasite red dark")
			c.dot(p.x, p.y, "Parasite red base" if (run / 4) % 3 == 1 else "Parasite red shadow")
			run += 1


## A flat red blotch: a dark lower right rim, brighter along the upper left.
func _blotch(c: Canvas, mask: PackedByteArray) -> void:
	for y: int in c.size.y:
		for x: int in c.size.x:
			if mask[y * c.size.x + x] == 0:
				continue
			# Past the tile's edge the blotch counts as going on, so no rim is drawn along a join.
			var under: bool = c.inside(mask, mini(x + 1, c.size.x - 1), y) and c.inside(mask, x, mini(y + 1, c.size.y - 1))
			var over: bool = c.inside(mask, maxi(x - 1, 0), y) and c.inside(mask, x, maxi(y - 1, 0))
			c.dot(x, y, "Parasite red dark" if not under else "Parasite red base" if not over else "Parasite red shadow")


func _nodule(c: Canvas, middle: Vector2, radii: Vector2) -> void:
	c.form(c.blob(middle, radii, 0.12, 3), "Parasite red", 1, 2, 0, "Parasite red dark")


## Where veins cross a tile's edge, the same on opposite sides, so they go on into any infected neighbour: a two wide one
## at x 10-11 of top and bottom, a three wide one at rows 20-22 of left and right.
func _port(c: Canvas, side: int) -> void:
	var area: Rect2 = [Rect2(10, 0, 2, 3), Rect2(29, 20, 3, 3), Rect2(10, 29, 2, 3), Rect2(0, 20, 3, 3)][side]
	_blotch(c, c.rect(area))


func _ground_red(c: Canvas, level: int, variant: int) -> void:
	if level == Parasite.LIGHT:
		match variant:
			0:
				_port(c, 3)
				_vein(c, [Vector2(2, 21), Vector2(6, 20), Vector2(9, 22), Vector2(12, 25), Vector2(14, 25)], 6)
				_vein(c, [Vector2(6, 20), Vector2(7, 17), Vector2(10, 15)])
			1:
				_port(c, 0)
				_vein(c, [Vector2(10, 2), Vector2(11, 5), Vector2(15, 7), Vector2(17, 10), Vector2(21, 10)], 5)
				_vein(c, [Vector2(15, 7), Vector2(19, 4)])
			2:
				_vein(c, [Vector2(27, 17), Vector2(23, 19), Vector2(21, 23), Vector2(17, 24), Vector2(16, 27)], 4)
				_vein(c, [Vector2(21, 23), Vector2(24, 26)])
				_vein(c, [Vector2(5, 6), Vector2(8, 8), Vector2(8, 11)])
			3:
				_vein(c, [Vector2(5, 27), Vector2(7, 23), Vector2(6, 19), Vector2(9, 16)], 3)
				_vein(c, [Vector2(7, 23), Vector2(11, 22)])
				_vein(c, [Vector2(28, 5), Vector2(24, 7), Vector2(22, 6)])
		return
	for side: int in 4:
		_port(c, side)
	match variant:
		0:
			_blotch(c, Canvas.join(c.blob(Vector2(8, 20), Vector2(7, 4.5), 0.25, 4),
					c.blob(Vector2(13, 16), Vector2(4, 4), 0.25, 3)))
			_vein(c, [Vector2(10, 2), Vector2(12, 7), Vector2(10, 11), Vector2(13, 14)], 12)
			_vein(c, [Vector2(16, 16), Vector2(21, 17), Vector2(25, 21), Vector2(29, 21)], 9)
			_vein(c, [Vector2(10, 23), Vector2(9, 27), Vector2(10, 29)], 8)
			_vein(c, [Vector2(21, 17), Vector2(23, 12), Vector2(27, 10)])
			_nodule(c, Vector2(8, 19), Vector2(3.5, 2.8))
		1:
			_blotch(c, Canvas.join(c.blob(Vector2(22, 10), Vector2(7, 5), 0.28, 4),
					c.blob(Vector2(27, 15), Vector2(3, 4), 0.2, 3)))
			_vein(c, [Vector2(10, 2), Vector2(12, 5), Vector2(17, 8)], 12)
			_vein(c, [Vector2(27, 17), Vector2(27, 20), Vector2(29, 21)], 6)
			_vein(c, [Vector2(2, 21), Vector2(7, 22), Vector2(11, 26), Vector2(10, 29)], 14)
			_vein(c, [Vector2(21, 14), Vector2(18, 19), Vector2(13, 21), Vector2(11, 26)])
			_nodule(c, Vector2(21, 9), Vector2(3.5, 2.6))
			_blotch(c, c.blob(Vector2(6, 9), Vector2(2.5, 2), 0.2, 3))
		2:
			_blotch(c, Canvas.join(c.blob(Vector2(20, 24), Vector2(8, 4.5), 0.28, 5),
					c.blob(Vector2(14, 27), Vector2(5, 3), 0.25, 3)))
			_vein(c, [Vector2(10, 29), Vector2(12, 27)], 4)
			_vein(c, [Vector2(27, 23), Vector2(29, 21)], 4)
			_vein(c, [Vector2(2, 21), Vector2(6, 18), Vector2(7, 13), Vector2(12, 10), Vector2(10, 5), Vector2(10, 2)], 14)
			_vein(c, [Vector2(19, 21), Vector2(18, 15), Vector2(22, 11), Vector2(21, 7)], 5)
			_vein(c, [Vector2(7, 13), Vector2(3, 9)])
			_nodule(c, Vector2(22, 23), Vector2(3.0, 2.5))
			_nodule(c, Vector2(13, 27), Vector2(2.0, 1.8))
		3:
			_blotch(c, Canvas.join(c.blob(Vector2(9, 8), Vector2(5.5, 5), 0.28, 4),
					c.blob(Vector2(24, 22), Vector2(6, 4), 0.28, 4)))
			_vein(c, [Vector2(10, 2), Vector2(10, 4)], 3)
			_vein(c, [Vector2(10, 12), Vector2(14, 16), Vector2(19, 19), Vector2(22, 21)], 14)
			_vein(c, [Vector2(2, 21), Vector2(5, 19), Vector2(5, 13), Vector2(8, 11)], 8)
			_vein(c, [Vector2(14, 16), Vector2(13, 22), Vector2(11, 25), Vector2(10, 29)], 5)
			_vein(c, [Vector2(19, 19), Vector2(22, 13), Vector2(27, 11)])
			_nodule(c, Vector2(9, 7), Vector2(3.0, 2.6))


func _patch_red(c: Canvas, level: int, variant: int) -> void:
	var soil: bool = variant == 1
	if level == Parasite.LIGHT:
		_vein(c, [Vector2(22, 12), Vector2(18, 14), Vector2(16, 18), Vector2(11, 19), Vector2(8, 22)] if not soil
				else [Vector2(7, 14), Vector2(12, 15), Vector2(15, 18), Vector2(21, 19), Vector2(23, 21)], 5)
		_vein(c, [Vector2(16, 18), Vector2(19, 23)] if not soil else [Vector2(12, 15), Vector2(16, 11)])
		return
	if not soil:
		_blotch(c, Canvas.join(c.blob(Vector2(18, 13), Vector2(7, 4.5), 0.3, 4),
				c.blob(Vector2(14, 19), Vector2(4.5, 3.5), 0.3, 3)))
		_vein(c, [Vector2(13, 20), Vector2(9, 21), Vector2(7, 25), Vector2(3, 26)], 8)
		_vein(c, [Vector2(23, 13), Vector2(26, 9), Vector2(29, 9)], 3)
		_vein(c, [Vector2(16, 20), Vector2(20, 23), Vector2(20, 27)], 4)
		_vein(c, [Vector2(15, 11), Vector2(10, 9), Vector2(9, 5)])
		_nodule(c, Vector2(19, 12), Vector2(3.0, 2.5))
	else:
		_blotch(c, Canvas.join(c.blob(Vector2(11, 17), Vector2(6, 4), 0.3, 4),
				c.blob(Vector2(17, 20), Vector2(5, 3), 0.3, 3)))
		_vein(c, [Vector2(20, 20), Vector2(24, 17), Vector2(29, 18)], 6)
		_vein(c, [Vector2(10, 14), Vector2(9, 9), Vector2(5, 7)], 4)
		_vein(c, [Vector2(8, 20), Vector2(5, 24), Vector2(6, 28)], 3)
		_vein(c, [Vector2(16, 18), Vector2(19, 13), Vector2(23, 11)])
		_nodule(c, Vector2(10, 16), Vector2(2.8, 2.3))


# --- Light shafts: see-through, so they live with the glows ----------------------------------------------------------

func _shafts() -> void:
	piece("glow/sunlit_light_shaft", Vector2i(32, 32), _shaft.bind(0), false)
	piece("glow/sunlit_light_shaft_edge_left", Vector2i(32, 32), _shaft.bind(-1), false)
	piece("glow/sunlit_light_shaft_edge_right", Vector2i(32, 32), _shaft.bind(1), false)


## Pale light in two hard steps with straight upright borders, so stacked pieces show no repeat. [param side] 0: inside
## the shaft; -1 / 1: where it ends to the left / right.
func _shaft(c: Canvas, side: int) -> void:
	var light: Color = c.colour("Moonlight yellow light")
	for y: int in 32:
		for x: int in 32:
			# Seen from the shaft's outer side.
			var across: int = x if side <= 0 else 31 - x
			var strength: float = SEE_THROUGH
			if side == 0:
				strength = SEE_THROUGH_CORE if x >= 11 and x < 20 else SEE_THROUGH
			elif across < 22:
				strength = SEE_THROUGH * 0.5 if across >= 10 else 0.0
			if strength > 0.0:
				c.image.set_pixel(x, y, Color(light, strength))


# --- The hanging edge: grass over the drop ---------------------------------------------------------------------------

func _edges() -> void:
	_infected_by_hand("floor/sunlit_edge_front_1", Vector2i(32, 40), _edge_front.bind(1), _edge_red.bind(1))
	_infected_by_hand("floor/sunlit_edge_front_2", Vector2i(32, 34), _edge_front.bind(2), _edge_red.bind(2))
	_infected_by_hand("floor/sunlit_edge_front_3", Vector2i(32, 46), _edge_front.bind(3), _edge_red.bind(3))
	_infected_by_hand("floor/sunlit_edge_front_4", Vector2i(32, 36), _edge_front.bind(4), _edge_red.bind(4))
	for i: int in 4:
		_infected_by_hand("floor/sunlit_edge_band_%d" % (i + 1), Vector2i(32, BAND_ROWS), _edge_band.bind(i + 1),
				_band_red.bind(i + 1))
		_infected_by_hand("floor/sunlit_edge_foot_%d" % (i + 1), Vector2i(32, FOOT_ROWS[i]), _edge_foot.bind(i + 1),
				_foot_red.bind(i + 1))
	piece("floor/sunlit_edge_left_1", Vector2i(32, 36), _edge_side.bind(true, 1), true, _red(Vector2(20, 14), 0.5, 0.2))
	piece("floor/sunlit_edge_left_2", Vector2i(32, 44), _edge_side.bind(true, 2), true, _red(Vector2(21, 18), 0.5, 0.2))
	piece("floor/sunlit_edge_right_1", Vector2i(32, 40), _edge_side.bind(false, 3), true, _red(Vector2(11, 15), 0.5, 0.2))
	piece("floor/sunlit_edge_right_2", Vector2i(32, 32), _edge_side.bind(false, 4), true, _red(Vector2(12, 13), 0.5, 0.2))
	piece("floor/sunlit_edge_corner_left", Vector2i(32, 46), _edge_corner.bind(true), true, _red(Vector2(20, 17), 0.5, 0.2))
	piece("floor/sunlit_edge_corner_right", Vector2i(32, 42), _edge_corner.bind(false), true, _red(Vector2(12, 16), 0.5, 0.2))


## The soil under the rim, down to a ragged line: [param points] are its lower side, left to right.
func _soil(c: Canvas, points: Array[Vector2], left: float = -3.0, right: float = 35.0) -> void:
	var shape := PackedVector2Array([Vector2(left, -2)])
	shape.append_array(PackedVector2Array(points))
	shape.append(Vector2(right, -2))
	var mask: PackedByteArray = c.polygon(shape)
	c.outline(mask)
	c.patch(mask, "Earth shadow")
	var lower := PackedByteArray(mask)
	for y: int in c.size.y:
		for x: int in c.size.x:
			var i: int = y * c.size.x + x
			lower[i] = 1 if mask[i] == 1 and not c.inside(mask, x, mini(y + 7, c.size.y - 1)) else 0
			if y + 7 >= c.size.y:
				lower[i] = mask[i]
	c.patch(lower, "Earth dark")


## A hanging blade from the rim.
func _hang(c: Canvas, x: float, length: float, width: float, bend: float, step: int = 0) -> void:
	c.form(c.thorn(Vector2(x, -1.0), Vector2(x + bend * 1.6, minf(length * 0.84, c.size.y - 1.5)), width + 1.5, bend), "Moss",
			1, 3 if width >= 5.0 else 2, step)


## The turf the blades grow from: along the rim from [param from] to [param to], its lower side ragged.
func _turf(c: Canvas, from: float, to: float) -> void:
	var points := PackedVector2Array([Vector2(from, -3), Vector2(to, -3)])
	var x: float = to
	var low: bool = false
	while x > from:
		points.append(Vector2(x, 4.0 if low else 8.0))
		x -= 3.0 if low else 2.5
		low = not low
	points.append(Vector2(from, 4))
	var mask: PackedByteArray = c.polygon(points)
	c.outline(mask)
	c.patch(mask, "Moss base")
	c.patch(c.rect(Rect2(from, 0, to - from, 2)), "Moss light", mask)
	for i: int in range(floori(from) + 3, floori(to) - 2, 7):
		c.line([Vector2(i, 3), Vector2(i + 2, 4)], "Moss shadow", mask)


## Blades: [x, length, width, bend]; those of [param back] a shade darker and drawn first.
func _fringe(c: Canvas, back: Array, front: Array, from: float = 0.0, to: float = 32.0) -> void:
	for blade: Array in back:
		_hang(c, blade[0], blade[1], blade[2], blade[3], -1)
	_turf(c, from, to)
	for blade: Array in front:
		_hang(c, blade[0], blade[1], blade[2], blade[3])


func _edge_front(c: Canvas, variant: int) -> void:
	c.grounded = false
	var h: float = c.size.y
	var lows: Array[Array] = [
		[Vector2(3, 22), Vector2(8, 27), Vector2(13, 25), Vector2(19, 34), Vector2(23, 30), Vector2(28, 20)],
		[Vector2(5, 21), Vector2(11, 20), Vector2(16, 28), Vector2(22, 24), Vector2(28, 19)],
		[Vector2(4, 24), Vector2(10, 37), Vector2(14, 33), Vector2(18, 43), Vector2(23, 29), Vector2(29, 24)],
		[Vector2(3, 20), Vector2(9, 30), Vector2(15, 24), Vector2(21, 26), Vector2(26, 29), Vector2(29, 21)],
	]
	var points: Array[Vector2] = [Vector2(-3, EDGE_JOIN)]
	for point: Vector2 in lows[variant - 1]:
		points.append(Vector2(point.x, minf(point.y, h - 1.5)))
	points.append(Vector2(35, EDGE_JOIN))
	_soil(c, points)
	_front_grass(c, variant)


## The grass along the rim of front piece [param variant]; the band wears the same.
func _front_grass(c: Canvas, variant: int) -> void:
	match variant:
		1:
			_fringe(c, [[9, 23, 6, 1], [22, 19, 5, -1]],
					[[4, 16, 6, -1], [14, 27, 7, 1.5], [20, 13, 5, 0.5], [27, 21, 6.5, -1.5]])
		2:
			_fringe(c, [[6, 17, 5, -1], [18, 25, 5, 1], [27, 14, 4.5, 0]],
					[[3.5, 11, 5, 0.5], [11, 21, 7, -1.5], [23, 18, 6.5, 1], [29, 9, 4, 0]])
		3:
			_fringe(c, [[11, 27, 6, -1], [25, 25, 5.5, 1]],
					[[5, 22, 6.5, -1], [17, 36, 7, 1.5], [22, 16, 5, -0.5], [28, 19, 5.5, -1]])
		4:
			_fringe(c, [[13, 26, 6, 1], [28, 23, 5, -1]],
					[[5, 25, 7, 1.5], [10, 12, 4.5, -0.5], [19, 17, 6, -1.5], [25, 10, 4.5, 0.5]])


## A piece of the thick ground under the floor: grass on top, then soil in hard steps, darker towards the bottom, with a few
## stones and roots. It is full from side to side and goes on into any other piece; the ragged pieces ([method _edge_foot]) hang below it.
func _edge_band(c: Canvas, variant: int) -> void:
	c.grounded = false
	c.repeat_x = true
	c.patch(c.rect(Rect2(0, 0, 32, BAND_ROWS)), "Earth base")
	var uppers: Array[Array] = [
		[Vector2(5, 25), Vector2(9, 29), Vector2(17, 30), Vector2(21, 26), Vector2(27, 23)],
		[Vector2(6, 22), Vector2(12, 21), Vector2(15, 27), Vector2(23, 29), Vector2(27, 26)],
		[Vector2(4, 27), Vector2(11, 31), Vector2(15, 27), Vector2(22, 25), Vector2(28, 22)],
		[Vector2(7, 23), Vector2(11, 27), Vector2(19, 26), Vector2(24, 31), Vector2(28, 28)],
	]
	var lowers: Array[Array] = [
		[Vector2(7, 44), Vector2(12, 47), Vector2(20, 49), Vector2(26, 47)],
		[Vector2(5, 48), Vector2(13, 49), Vector2(18, 45), Vector2(27, 44)],
		[Vector2(8, 45), Vector2(14, 43), Vector2(21, 47), Vector2(26, 49)],
		[Vector2(6, 47), Vector2(12, 44), Vector2(22, 44), Vector2(27, 47)],
	]
	_below(c, uppers[variant - 1], BAND_JOIN.x, "Earth shadow")
	_below(c, lowers[variant - 1], BAND_JOIN.y, "Earth dark")
	match variant:
		1:
			_stone(c, Vector2(20, 37), Vector2(7.5, 5.5), 0)
			_clods(c, [Vector2i(5, 34), Vector2i(8, 40)], "Earth dark")
		2:
			c.form(c.limb([Vector2(9, 8), Vector2(11, 20), Vector2(8, 30), Vector2(12, 40)], [2.6, 2.4, 1.8, 0.8]), "Earth", 1, 2)
			c.form(c.limb([Vector2(9.5, 25), Vector2(15, 30), Vector2(18, 36)], [1.6, 1.3, 0.7]), "Earth", 1, 1)
			_clods(c, [Vector2i(24, 36)], "Earth dark")
		3:
			_stone(c, Vector2(9, 38), Vector2(4.5, 3.5), -1)
			_clods(c, [Vector2i(21, 34), Vector2i(25, 39)], "Earth dark")
		4:
			_stone(c, Vector2(22, 22), Vector2(4.5, 3.5), 0)
			_stone(c, Vector2(10, 36), Vector2(5.5, 4.0), -1)
	_front_grass(c, variant)


## What hangs below the band: the dark soil going on, down to the ragged line of the front pieces, with a few bare roots.
func _edge_foot(c: Canvas, variant: int) -> void:
	c.grounded = false
	var lows: Array[Array] = [
		[Vector2(3, 11), Vector2(8, 17), Vector2(13, 15), Vector2(18, 25), Vector2(23, 20), Vector2(28, 10)],
		[Vector2(5, 11), Vector2(11, 10), Vector2(16, 18), Vector2(22, 14), Vector2(28, 9)],
		[Vector2(4, 14), Vector2(9, 27), Vector2(13, 23), Vector2(17, 33), Vector2(22, 19), Vector2(28, 14)],
		[Vector2(3, 10), Vector2(9, 20), Vector2(15, 14), Vector2(21, 16), Vector2(26, 19), Vector2(29, 11)],
	]
	# Roots behind the soil, so only their ends show.
	var roots: Array[Array] = [
		[[Vector2(7, 4), Vector2(6, 14), Vector2(8, 22), Vector2(6, 28)], [Vector2(25, 4), Vector2(26, 15), Vector2(24, 22)]],
		[[Vector2(10, 2), Vector2(9, 12), Vector2(11, 21)]],
		[[Vector2(25, 4), Vector2(24, 18), Vector2(27, 26), Vector2(25, 33)]],
		[[Vector2(17, 4), Vector2(18, 16), Vector2(16, 24)], [Vector2(27, 6), Vector2(28, 18), Vector2(27, 26)]],
	]
	for path: Array in roots[variant - 1]:
		c.form(c.limb(PackedVector2Array(path), [1.7, 1.4, 0.7]), "Earth", 1, 1, -1)
	var shape := PackedVector2Array([Vector2(-3, -2), Vector2(-3, FOOT_JOIN)])
	shape.append_array(PackedVector2Array(lows[variant - 1]))
	shape.append_array([Vector2(35, FOOT_JOIN), Vector2(35, -2)])
	var soil: PackedByteArray = c.polygon(shape)
	c.outline(soil)
	c.patch(soil, "Earth dark")


## Everything below a line through [param points] in one shade; both ends lie at [param join].
func _below(c: Canvas, points: Array, join: float, colour_name: String) -> void:
	var shape := PackedVector2Array([Vector2(0, BAND_ROWS), Vector2(0, join)])
	shape.append_array(PackedVector2Array(points))
	shape.append_array([Vector2(32, join), Vector2(32, BAND_ROWS)])
	c.patch(c.polygon(shape), colour_name)


## A round stone stuck in the soil.
func _stone(c: Canvas, middle: Vector2, radii: Vector2, step: int) -> void:
	c.form(c.blob(middle, radii, 0.1, 3), "Earth", 2, 3, step)


func _clods(c: Canvas, places: Array, colour_name: String) -> void:
	for i: int in places.size():
		_fleck(c, places[i], 2 + i % 2, colour_name)


## The parasite on the front edges: each variant its own kind, so a row of them shows no string of beads. The first three
## columns at either side stay clean: there the piece goes on into the next.
func _edge_red(c: Canvas, level: int, variant: int) -> void:
	var heavy: bool = level == Parasite.HEAVY
	match variant:
		1:
			# One mass over the lip and down the rock, with the only eye.
			if not heavy:
				_vein(c, [Vector2(9, 1), Vector2(11, 5), Vector2(10, 10), Vector2(13, 15), Vector2(12, 20)], 9)
				_vein(c, [Vector2(11, 5), Vector2(16, 7), Vector2(18, 11)])
				return
			_blotch(c, c.polygon([Vector2(4, 0), Vector2(22, 0), Vector2(21, 4), Vector2(25, 7), Vector2(21, 10), Vector2(22, 17),
					Vector2(19, 19), Vector2(19, 27), Vector2(17, 27), Vector2(16, 20), Vector2(12, 21), Vector2(11, 25),
					Vector2(9, 24), Vector2(9, 17), Vector2(5, 13), Vector2(7, 8), Vector2(3, 4)]))
			_nodule(c, Vector2(13, 11), Vector2(6.0, 5.0))
			c.stamp(Vector2i(11, 9), Parasite.SMALL_EYE, Parasite.EYE_KEY)
			_vein(c, [Vector2(22, 8), Vector2(26, 13), Vector2(25, 18)], 5)
		2:
			# Nothing but dripping veins.
			_vein(c, [Vector2(20, 0), Vector2(21, 7), Vector2(20, 12), Vector2(21, 19)], 8 if heavy else 0)
			_vein(c, [Vector2(26, 0), Vector2(25, 6), Vector2(26, 11)])
			if heavy:
				_blotch(c, c.rect(Rect2(17, 0, 11, 2)))
				_blotch(c, c.rect(Rect2(20, 19, 2, 4)))
				_vein(c, [Vector2(21, 7), Vector2(16, 10), Vector2(15, 17), Vector2(16, 24)], 6)
				_vein(c, [Vector2(10, 0), Vector2(9, 8), Vector2(10, 13)], 5)
				_vein(c, [Vector2(26, 11), Vector2(25, 16)])
				_blotch(c, c.rect(Rect2(9, 13, 2, 3)))
		3:
			# A growth low at the tip of the hanging soil.
			_vein(c, [Vector2(18, 39), Vector2(15, 33), Vector2(16, 27), Vector2(13, 23)], 6)
			_vein(c, [Vector2(16, 34), Vector2(20, 29), Vector2(20, 25)])
			if heavy:
				_blotch(c, c.polygon([Vector2(11, 30), Vector2(17, 33), Vector2(22, 30), Vector2(21, 36), Vector2(23, 40),
						Vector2(19, 43), Vector2(16, 42), Vector2(15, 37)]))
				_nodule(c, Vector2(17, 36), Vector2(3.8, 3.2))
				_nodule(c, Vector2(20, 40), Vector2(2.4, 2.0))
				_vein(c, [Vector2(13, 23), Vector2(9, 18), Vector2(10, 12)])
				_vein(c, [Vector2(21, 39), Vector2(24, 33), Vector2(23, 28)], 4)
			else:
				_blotch(c, c.blob(Vector2(18, 39), Vector2(2.5, 2.2), 0.2, 3))
		4:
			# Two small knots near the left side, one swollen and one budding off it.
			_blotch(c, c.polygon([Vector2(4, 5), Vector2(9, 4), Vector2(12, 7), Vector2(10, 9), Vector2(11, 12),
					Vector2(7, 11), Vector2(4, 12), Vector2(5, 9), Vector2(3, 7)]) if heavy
					else c.blob(Vector2(7, 8), Vector2(2.4, 2.0), 0.25, 3))
			_vein(c, [Vector2(7, 1), Vector2(7, 5)], 5)
			_vein(c, [Vector2(6, 11), Vector2(4, 15), Vector2(5, 19)])
			if heavy:
				_nodule(c, Vector2(7, 7), Vector2(3.0, 2.4))
				_blotch(c, c.polygon([Vector2(9, 15), Vector2(12, 16), Vector2(12, 19), Vector2(10, 21), Vector2(8, 18)]))
				_vein(c, [Vector2(9, 11), Vector2(10, 15)], 4)
				_vein(c, [Vector2(10, 20), Vector2(10, 24), Vector2(12, 26)], 3)
				_vein(c, [Vector2(11, 8), Vector2(14, 6), Vector2(17, 7)])
				_blotch(c, c.rect(Rect2(4, 0, 8, 2)))


## The parasite on the band: that of the front pieces, its veins running on down the soil.
func _band_red(c: Canvas, level: int, variant: int) -> void:
	_edge_red(c, level, variant)
	if level != Parasite.HEAVY:
		return
	match variant:
		1:
			_vein(c, [Vector2(18, 26), Vector2(17, 33), Vector2(20, 40), Vector2(18, 48), Vector2(19, 54)], 8)
			_vein(c, [Vector2(10, 24), Vector2(8, 31), Vector2(10, 37)], 3)
		2:
			_vein(c, [Vector2(21, 22), Vector2(20, 30), Vector2(23, 38), Vector2(21, 47)], 6)
			_vein(c, [Vector2(16, 24), Vector2(14, 33), Vector2(15, 41)])
		3:
			_vein(c, [Vector2(19, 42), Vector2(18, 48), Vector2(20, 54)], 4)
		4:
			_vein(c, [Vector2(12, 26), Vector2(11, 33), Vector2(14, 41), Vector2(12, 50)], 6)


## Veins that come out of the band and drip from the rags, a small growth at the tip of every other one; no eye.
func _foot_red(c: Canvas, level: int, variant: int) -> void:
	var heavy: bool = level == Parasite.HEAVY
	var veins: Array[Array] = [
		[Vector2(19, 0), Vector2(17, 6), Vector2(19, 13), Vector2(18, 21)],
		[Vector2(16, 0), Vector2(15, 5), Vector2(17, 10), Vector2(16, 15)],
		[Vector2(18, 0), Vector2(15, 8), Vector2(17, 17), Vector2(16, 27)],
		[Vector2(10, 0), Vector2(8, 6), Vector2(10, 11), Vector2(9, 17)],
	]
	_vein(c, veins[variant - 1], 9 if heavy else 0)
	if not heavy:
		return
	if variant % 2 == 0:
		# Only a skin with dripping ends, so a row of them shows no string of beads.
		var middle: float = 16.0 if variant == 2 else 9.0
		_blotch(c, c.polygon([Vector2(middle - 6, 1), Vector2(middle + 5, 0), Vector2(middle + 7, 4), Vector2(middle + 3, 6),
				Vector2(middle + 3, 11), Vector2(middle, 9), Vector2(middle - 2, 13), Vector2(middle - 3, 6)]))
		return
	var tip := Vector2(18, 21) if variant == 1 else Vector2(17, 28)
	_vein(c, [Vector2(5, 1), Vector2(6, 5), Vector2(5, 9)])
	_blotch(c, c.blob(tip - Vector2(0, 3), Vector2(3.6, 5.0), 0.25, 3))
	_nodule(c, tip, Vector2(3.0, 2.6))


## A side edge: the soil breaks off towards the outside and is cut straight where it goes under the floor.
func _edge_side(c: Canvas, left: bool, variant: int) -> void:
	c.grounded = false
	var depth: float = c.size.y - 1.5
	var shape: Array[Vector2] = [
		Vector2(14 - variant, 6), Vector2(13, 13), Vector2(17, 17), Vector2(16, depth * 0.66),
		Vector2(20, depth * 0.72), Vector2(22, depth), Vector2(27, depth - 3.0), Vector2(28, depth * 0.68), Vector2(32, depth * 0.64),
	]
	var points: Array[Vector2] = []
	for point: Vector2 in shape:
		points.append(point if left else Vector2(32.0 - point.x, point.y))
	if not left:
		points.reverse()
	_soil(c, points, 12.0 if left else -3.0, 35.0 if left else 20.0)
	var x: Callable = func(value: float) -> float: return value if left else 32.0 - value
	var long: float = c.size.y * (0.72 if variant % 2 == 0 else 0.6)
	_fringe(c, [[x.call(20), long * 0.95, 5.5, -1], [x.call(27), long * 0.6, 4.5, 1]],
			[[x.call(14), long * 0.55, 5.5, -1.5 if left else 1.5], [x.call(19.0 + variant), long, 6.5, 1],
			[x.call(27), long * 0.42, 5, -0.5]], 11.0 if left else 0.0, 32.0 if left else 21.0)


## The corner of the front and a side edge: broken off outwards, going on into the front pieces on the other side.
func _edge_corner(c: Canvas, left: bool) -> void:
	c.grounded = false
	var h: float = c.size.y
	var shape: Array[Vector2] = [Vector2(12, 7), Vector2(10, 18), Vector2(15, 22), Vector2(16, h - 6.0), Vector2(22, h - 2.0),
			Vector2(25, 29), Vector2(30, 27), Vector2(35, EDGE_JOIN)]
	var points: Array[Vector2] = []
	for point: Vector2 in shape:
		points.append(point if left else Vector2(32.0 - point.x, point.y))
	if not left:
		points.reverse()
	_soil(c, points, 9.0 if left else -3.0, 35.0 if left else 23.0)
	if left:
		_fringe(c, [[17, 29, 6, -1], [28, 19, 5, 0]], [[12, 19, 6, -2], [22, 33, 7, 1], [28, 12, 4.5, -0.5]], 8.0, 32.0)
	else:
		_fringe(c, [[14, 26, 6, 1], [4, 18, 5, 0]], [[20, 17, 6, 2], [10, 30, 7, -1], [4, 13, 4.5, 0.5]], 0.0, 24.0)


# --- Edge strip and clusters -----------------------------------------------------------------------------------------

func _small_growth() -> void:
	piece("props/sunlit_edge_plant_1", Vector2i(16, 13), _edge_plant_1, true, _red(Vector2.INF, 0.6))
	piece("props/sunlit_edge_plant_2", Vector2i(20, 11), _edge_plant_2, true, _red(Vector2.INF, 0.6))
	piece("props/sunlit_edge_stone_1", Vector2i(18, 10), _edge_stone, true, _red(Vector2.INF, 0.6))
	piece("clusters/sunlit_grass_1", Vector2i(18, 12), _grass_1, true, _red(Vector2.INF, 0.6))
	piece("clusters/sunlit_grass_2", Vector2i(12, 10), _grass_2, true, _red(Vector2.INF, 0.6))
	piece("clusters/sunlit_ferns_1", Vector2i(18, 12), _ferns_1, true, _red(Vector2.INF, 0.6))
	piece("clusters/sunlit_ferns_2", Vector2i(14, 10), _ferns_2, true, _red(Vector2.INF, 0.6))


func _edge_plant_1(c: Canvas) -> void:
	_tuft(c, Vector2(8, 12), 11, 6)


func _edge_plant_2(c: Canvas) -> void:
	_tuft(c, Vector2(13, 10), 9, 5, -1)
	_tuft(c, Vector2(6, 10), 8, 5)


func _edge_stone(c: Canvas) -> void:
	_boulder(c, 8, 7, 8)
	_boulder(c, 14, 3.5, 5, 0.6)


func _grass_1(c: Canvas) -> void:
	_blade(c, Vector2(7, 11), Vector2(2, 5), 3.5, -1.0, -1)
	_blade(c, Vector2(11, 11), Vector2(16, 4), 3.5, 1.0, -1)
	_blade(c, Vector2(9, 11), Vector2(8, 1), 4.0, -0.5)
	_blade(c, Vector2(12, 11), Vector2(13, 6), 3.0, 0.5)
	_blade(c, Vector2(6, 11), Vector2(4, 8), 2.5, -0.5)


func _grass_2(c: Canvas) -> void:
	_blade(c, Vector2(5, 9), Vector2(2, 3), 3.5, -0.8, -1)
	_blade(c, Vector2(7, 9), Vector2(8, 1), 3.5, 0.6)
	_blade(c, Vector2(8, 9), Vector2(10.5, 5), 3.0, 0.5)


## A fern: solid arching fronds from one foot, pixel by pixel. L lit edge, B leaf, S shadowed side, d the split between fronds.
func _fern(c: Canvas, rows: PackedStringArray) -> void:
	c.stamp(Vector2i(1, 1), rows, {"L": "Moss light", "B": "Moss base", "S": "Moss shadow", "d": "Moss dark"})
	c.outline(c.drawn())


func _ferns_1(c: Canvas) -> void:
	_fern(c, [
		"......LL........",
		"......LBBS......",
		".LLL...LBS.LLLL.",
		"LBBBB..LBBSLBBBS",
		"BS.LBB.LBS.BBS.S",
		"S...LBB.LS.BS...",
		".....LBBdSBS....",
		"......LBdBS.....",
		".......BdS......",
		".......SSS......",
	])


func _ferns_2(c: Canvas) -> void:
	_fern(c, [
		".....LL.....",
		".LL..LBS.LL.",
		"LBBB..BS.BBB",
		"BS.BB.LBLB.S",
		"S...LB.BBS..",
		".....LBdS...",
		".....LBS....",
		".....SSS....",
	])


# --- Foreground: dark, plain leaves close to the camera --------------------------------------------------------------

func _foreground() -> void:
	var faint: Parasite.Options = _red_flat(0.08, 0.4)
	piece("foreground/sunlit_foreground_left_1", Vector2i(96, 128), _fore_left_1, true, faint)
	piece("foreground/sunlit_foreground_left_2", Vector2i(160, 96), _fore_left_2, true, faint)
	piece("foreground/sunlit_foreground_right_1", Vector2i(96, 112), _fore_right_1, true, faint)
	piece("foreground/sunlit_foreground_right_2", Vector2i(144, 96), _fore_right_2, true, faint)


## A huge blade from below the piece: nearly black, a dim lit half. [param back] flatter and darker still.
func _leaf(c: Canvas, root_x: float, tip: Vector2, width: float, bend: float, back: bool = false,
		hanging: bool = false) -> void:
	var root := Vector2(root_x, -3.0 if hanging else c.size.y + 3.0)
	var mask: PackedByteArray = c.thorn(root, tip, width, bend)
	# No crumb past a tip.
	mask = Canvas.overlap(mask, c.grow(c.shrink(mask)))
	c.outline(mask, DARK)
	c.patch(mask, "Moss dark")
	if not back:
		var side: Vector2 = (tip - root).orthogonal().normalized()
		if side.x > 0.0:
			side = -side
		# The half towards the light, along the rib.
		var middle: Vector2 = root.lerp(tip, 0.5) + (tip - root).orthogonal().normalized() * bend
		c.patch(c.polygon(c.curve([root + side * width * 0.3, middle + side * width * 0.18, tip])
				+ c.curve([tip, middle, root])), "Moss shadow", mask)


func _fore_left_1(c: Canvas) -> void:
	c.grounded = false
	_leaf(c, 8, Vector2(20, 4), 22, -14, true)
	_leaf(c, 20, Vector2(70, 46), 24, 14)
	_leaf(c, 2, Vector2(38, 30), 26, 8)
	_leaf(c, 36, Vector2(92, 98), 20, 14)
	_leaf(c, 6, Vector2(8, 56), 22, -6)
	_leaf(c, 30, Vector2(52, 84), 20, 6)


func _fore_left_2(c: Canvas) -> void:
	c.grounded = false
	_leaf(c, 30, Vector2(8, 8), 26, 10, true)
	_leaf(c, 22, Vector2(52, 16), 28, 12)
	_leaf(c, 60, Vector2(112, 52), 26, 16)
	_leaf(c, 10, Vector2(6, 40), 24, -6)
	_leaf(c, 98, Vector2(156, 82), 22, 12)
	_leaf(c, 46, Vector2(66, 56), 24, 4)
	_leaf(c, 92, Vector2(100, 70), 20, -4)


## Long leaves hanging from the top right corner.
func _fore_right_1(c: Canvas) -> void:
	c.grounded = false
	_leaf(c, 30, Vector2(14, 78), 20, 10, true, true)
	_leaf(c, 56, Vector2(40, 106), 22, 12, false, true)
	_leaf(c, 70, Vector2(68, 82), 24, -6, false, true)
	_leaf(c, 92, Vector2(78, 108), 22, 8, false, true)
	_leaf(c, 44, Vector2(8, 46), 20, 6, false, true)
	_leaf(c, 94, Vector2(94, 66), 20, -4, false, true)


func _fore_right_2(c: Canvas) -> void:
	c.grounded = false
	_leaf(c, 44, Vector2(10, 50), 22, 8, true, true)
	_leaf(c, 66, Vector2(44, 88), 24, 12, false, true)
	_leaf(c, 84, Vector2(80, 68), 24, -6, false, true)
	_leaf(c, 116, Vector2(94, 92), 24, 10, false, true)
	_leaf(c, 134, Vector2(128, 70), 22, -8, false, true)
	_leaf(c, 50, Vector2(16, 24), 18, 4, false, true)
	_leaf(c, 142, Vector2(142, 90), 18, 4, false, true)


# --- The giant bird's nest -------------------------------------------------------------------------------------------

func _nest() -> void:
	var nest := Vector2i(72, 30)
	piece("finds/sunlit_nest_back", nest, _nest_back, true, _red(Vector2(57, 9), 0.7))
	piece("finds/sunlit_nest_front", nest, _nest_front, true, _red(Vector2(14, 21), 0.65))
	piece("finds/sunlit_nest_egg", Vector2i(14, 18), _egg, true, _red(Vector2.INF, 0.6, 0.35))
	piece("finds/sunlit_nest_shiny", Vector2i(11, 9), _shiny, true, _red(Vector2.INF, 0.5, 0.3))
	piece("finds/sunlit_nest_feather_1", Vector2i(14, 6), _feather.bind(false), true, _red(Vector2.INF, 0.5, 0.35))
	piece("finds/sunlit_nest_feather_2", Vector2i(14, 8), _feather.bind(true), true, _red(Vector2.INF, 0.5, 0.35))


## A loose twig sticking out of the weave.
func _twig(c: Canvas, path: PackedVector2Array) -> void:
	c.form(c.limb(path, [1.1, 0.8, 0.5]), "Bakery warm", 1, 1, -1)


## The bowl's far side: its rim and the dark inside. Drawn on the front's canvas, so the two lie over each other.
func _nest_back(c: Canvas) -> void:
	_twig(c, [Vector2(14, 10), Vector2(8, 7), Vector2(2, 5)])
	_twig(c, [Vector2(58, 9), Vector2(64, 4), Vector2(70, 2)])
	var bowl: PackedByteArray = c.ellipse(Vector2(36, 12), Vector2(29, 10))
	c.form(bowl, "Bakery warm", 2, 4)
	var inside: PackedByteArray = c.ellipse(Vector2(36, 13), Vector2(24, 7))
	c.patch(inside, "Bakery warm dark", bowl)
	c.patch(Canvas.cut(inside, c.ellipse(Vector2(36, 15), Vector2(24, 7))), DARK, bowl)
	# Straws in the weave of the far rim and on the floor of the nest.
	for straw: Array in [[13, 7, 21, 4], [27, 3, 38, 4], [44, 3, 52, 6], [58, 8, 63, 11], [9, 11, 12, 15]]:
		c.line([Vector2(straw[0], straw[1]), Vector2(straw[2], straw[3])], "Bakery warm shadow", bowl)
	for straw: Array in [[22, 16, 30, 18], [40, 17, 48, 14], [31, 13, 36, 12]]:
		c.line([Vector2(straw[0], straw[1]), Vector2(straw[2], straw[3])], "Bakery warm shadow", inside)


## The bowl's near wall, woven.
func _nest_front(c: Canvas) -> void:
	var shape := PackedVector2Array()
	# The near half of the rim's ellipse, then the belly below it.
	for i: int in 25:
		var a: float = PI - PI * i / 24.0
		shape.append(Vector2(36 + cos(a) * 29.0, 12 + sin(a) * 5.5))
	shape.append_array([Vector2(64, 19), Vector2(58, 26), Vector2(48, 28.6), Vector2(24, 28.6), Vector2(14, 26), Vector2(8, 19)])
	var wall: PackedByteArray = c.polygon(shape)
	c.form(wall, "Bakery warm", 3, 8)
	# The lit lip.
	for x: int in range(9, 56):
		for y: int in c.size.y:
			if c.inside(wall, x, y):
				c.dot(x, y, "Bakery warm light")
				break
	for straw: Array in [[10, 19, 20, 22], [17, 24, 31, 26], [23, 19, 34, 21], [30, 24, 45, 23], [40, 19, 50, 22],
			[47, 26, 57, 21], [53, 17, 62, 15], [12, 15, 18, 17]]:
		c.line([Vector2(straw[0], straw[1]), Vector2(straw[2], straw[3])], "Bakery warm shadow", wall)
	for straw: Array in [[13, 20, 19, 21], [26, 22, 35, 24], [42, 23, 48, 23]]:
		c.line([Vector2(straw[0], straw[1] - 1), Vector2(straw[2], straw[3] - 1)], "Bakery warm light", wall)
	_twig(c, [Vector2(55, 25), Vector2(62, 27), Vector2(70, 26)])
	_twig(c, [Vector2(14, 23), Vector2(8, 27), Vector2(3, 26)])


func _egg(c: Canvas) -> void:
	var egg: PackedByteArray = c.polygon([Vector2(4, 17), Vector2(1.5, 13), Vector2(1.5, 9), Vector2(3.5, 4), Vector2(6, 1.5),
			Vector2(8, 1.5), Vector2(10.5, 4), Vector2(12.5, 9), Vector2(12.5, 13), Vector2(10, 17)])
	c.form(egg, "Witch white", 2, 4)
	for at: Vector2i in [Vector2i(5, 9), Vector2i(8, 6), Vector2i(7, 12)]:
		c.dot(at.x, at.y, "Witch white shadow")


func _shiny(c: Canvas) -> void:
	var gem: PackedByteArray = c.polygon([Vector2(1, 8), Vector2(5.5, 1), Vector2(10, 8)])
	c.form(gem, "Moonlight yellow", 2, 3)
	c.stamp(Vector2i(2, 1), SPARK, SPARK_KEY)


## A pale feather lying down, or one that stuck in upright-ish.
func _feather(c: Canvas, raised: bool) -> void:
	var root := Vector2(1.5, c.size.y - 1.5)
	var tip := Vector2(12.5, 1.5)
	var vane: PackedByteArray = c.thorn(root.lerp(tip, 0.15), tip, 4.2 if raised else 3.6, 1.2)
	c.form(Canvas.join(vane, c.limb([root, root.lerp(tip, 0.4)], [0.6])), "Witch white", 1, 1)
	c.line([root.lerp(tip, 0.2), root.lerp(tip, 0.75)], "Witch white dark", vane)


# --- The toppled idol ------------------------------------------------------------------------------------------------

func _idol() -> void:
	piece("props/sunlit_idol", Vector2i(58, 34), _draw_idol, true, _red(Vector2(40, 12)))


## A huge stone head of an unknown god, fallen and sunk a little on one side, one horn left.
func _draw_idol(c: Canvas) -> void:
	# The horn that is left, and the stump of the other.
	c.form(c.polygon([Vector2(2, 2), Vector2(6, 4), Vector2(12, 9), Vector2(18, 11), Vector2(15, 20), Vector2(8, 16),
			Vector2(4, 10)]), "Dungeon cold", 2, 3)
	var head: PackedByteArray = c.polygon([Vector2(7, 34), Vector2(8, 24), Vector2(11, 16), Vector2(17, 9), Vector2(27, 6),
			Vector2(39, 7), Vector2(47, 11), Vector2(52, 19), Vector2(54, 27), Vector2(52, 34)])
	c.form(head, "Dungeon cold", 3, 9)
	c.form(c.polygon([Vector2(46, 10), Vector2(50, 7), Vector2(54, 9), Vector2(52, 15)]), "Dungeon cold", 1, 2, -1)
	# The face, tilted with the fall: heavy brow, two hollow eyes, a flat mouth.
	c.line([Vector2(14, 17), Vector2(24, 18), Vector2(29, 17)], "Dungeon cold light", head)
	c.line([Vector2(31, 17), Vector2(36, 16), Vector2(42, 17)], "Dungeon cold light", head)
	for eye: Vector2 in [Vector2(17, 20), Vector2(32, 19)]:
		c.patch(c.rect(Rect2(eye.x, eye.y, 7, 6)), "Dungeon cold dark", head)
		c.patch(c.rect(Rect2(eye.x + 2, eye.y + 2, 3, 3)), DARK, head)
		c.patch(c.rect(Rect2(eye.x + 1, eye.y + 6, 6, 1)), "Dungeon cold light", head)
	c.line([Vector2(27, 22), Vector2(27, 26), Vector2(29, 27)], "Dungeon cold shadow", head)
	c.line([Vector2(22, 30), Vector2(33, 29)], "Dungeon cold dark", head)
	c.line([Vector2(43, 9), Vector2(41, 14), Vector2(44, 18), Vector2(43, 22)], "Dungeon cold dark", head)
	# Moss over the crown, a tongue of it down the forehead.
	var moss: PackedByteArray = c.polygon([Vector2(18, 4), Vector2(42, 3), Vector2(52, 16), Vector2(46, 14), Vector2(43, 17),
			Vector2(39, 11), Vector2(34, 13), Vector2(31, 10), Vector2(27, 15), Vector2(24, 11), Vector2(18, 13),
			Vector2(14, 11)])
	c.coat(moss, c.grow(head), "Moss")
	c.patch(c.ellipse(Vector2(24, 8), Vector2(5, 1.4), -12.0), "Moss light", moss)
	_tuft(c, Vector2(48, 33), 14, 7)
	_tuft(c, Vector2(40, 33), 8, 5)
	_tuft(c, Vector2(9, 33), 7, 4)


# --- Birds: faint shapes in the fog, so the outline is all -----------------------------------------------------------

func _birds() -> void:
	var frame := Vector2i(48, 28)
	# Each way is a drawing of its own, lit from the top left: the shapes are turned, the light is not.
	for way: int in [1, -1]:
		var side: String = "right" if way > 0 else "left"
		strip("birds/sunlit_bird_crane_" + side, frame, 4, _crane.bind(way))
		strip("birds/sunlit_bird_longtail_" + side, frame, 4, _longtail.bind(way))


## [param points] given for a bird flying right on a 48 wide frame.
func _turned(way: int, points: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for point: Vector2 in points:
		out.append(point if way > 0 else Vector2(48.0 - point.x, point.y))
	return out


## How the body rides the beat.
const BOB: PackedFloat32Array = [1.0, 0.0, -1.0, 0.0]

## The near wing of each frame, from the shoulder of a bird flying right: high up, spread above the back, far below, half
## raised behind.
const CRANE_WING: Array[Array] = [
	[Vector2(4, 0), Vector2(2, -7), Vector2(-2, -12), Vector2(-6, -13.5), Vector2(-9, -12), Vector2(-10, -8),
			Vector2(-9, -2), Vector2(-6, 2)],
	[Vector2(5, 0), Vector2(0, -6), Vector2(-7, -9.5), Vector2(-13, -10), Vector2(-15, -8), Vector2(-14, -4),
			Vector2(-9, -1), Vector2(-5, 2)],
	[Vector2(4, -1), Vector2(3, 5), Vector2(-1, 11), Vector2(-5, 13), Vector2(-8, 12), Vector2(-10, 7), Vector2(-9, 2),
			Vector2(-6, -1)],
	[Vector2(4, 0), Vector2(-1, -5), Vector2(-7, -8), Vector2(-11, -9), Vector2(-13, -8), Vector2(-13, -4),
			Vector2(-10, 0), Vector2(-4, 2)],
]
const LONGTAIL_WING: Array[Array] = [
	[Vector2(3, 0), Vector2(2, -6), Vector2(-1, -10), Vector2(-4, -12), Vector2(-7, -11), Vector2(-8, -7),
			Vector2(-7, -2), Vector2(-4, 2)],
	[Vector2(4, 0), Vector2(0, -5), Vector2(-5, -8), Vector2(-10, -9), Vector2(-12, -7), Vector2(-11, -3),
			Vector2(-7, 0), Vector2(-3, 2)],
	[Vector2(3, -1), Vector2(3, 4), Vector2(0, 9), Vector2(-3, 12), Vector2(-6, 11), Vector2(-8, 6), Vector2(-7, 1),
			Vector2(-4, -1)],
	[Vector2(3, -1), Vector2(-2, -6), Vector2(-8, -9), Vector2(-11, -9), Vector2(-12, -7), Vector2(-9, -2),
			Vector2(-6, 1), Vector2(-2, 2)],
]


## The wing of [param frame]; the far one is the same shape a little ahead and smaller, so only its tip shows as a second
## bump.
func _wing(c: Canvas, way: int, shoulder: Vector2, wing: Array, far: bool) -> void:
	var shape: Array = []
	for point: Vector2 in wing:
		shape.append(shoulder + (point * 0.85 + Vector2(5.0, -0.5) if far else point))
	c.form(c.polygon(_turned(way, shape)), "Neutral", 1 if far else 2, 2, -1 if far else 0)


## A long necked wader: the neck stretched ahead, the legs trailing.
func _crane(c: Canvas, frame: int, way: int) -> void:
	c.grounded = false
	var at := Vector2(23, 15 + BOB[frame])
	_wing(c, way, at + Vector2(1, -1), CRANE_WING[frame], true)
	c.form(c.limb(_turned(way, [at + Vector2(-7, 1), at + Vector2(-15, 3), at + Vector2(-21, 3.5)]), [1.1, 0.7, 0.5]),
			"Neutral", 1, 1, -1)
	var body: PackedByteArray = c.ellipse(_turned(way, [at])[0], Vector2(8.5, 4.2), -6.0 * way)
	var tail: PackedByteArray = c.polygon(_turned(way, [at + Vector2(-5, -3), at + Vector2(-14, 0), at + Vector2(-6, 3)]))
	var neck: PackedByteArray = c.limb(_turned(way, [at + Vector2(5, 0), at + Vector2(11, -1), at + Vector2(14, -4),
			at + Vector2(17, -5)]), [3.0, 1.9, 1.7, 2.0])
	var head: PackedByteArray = c.ellipse(_turned(way, [at + Vector2(18, -5)])[0], Vector2(2.8, 2.4))
	c.form(Canvas.join(Canvas.join(body, tail), Canvas.join(neck, head)), "Neutral", 2, 2)
	c.form(c.polygon(_turned(way, [at + Vector2(20, -6.5), at + Vector2(24, -3.5), at + Vector2(19.5, -3.5)])),
			"Moonlight yellow", 1, 1)
	_wing(c, way, at + Vector2(1, -1), CRANE_WING[frame], false)


## A plump bird: a small round head on a short neck, one broad tail that tapers and sways.
func _longtail(c: Canvas, frame: int, way: int) -> void:
	c.grounded = false
	var at := Vector2(29, 15 + BOB[frame])
	var sway: float = [2.5, 0.0, -2.5, 0.0][frame]
	_wing(c, way, at + Vector2(1, -2), LONGTAIL_WING[frame], true)
	var tail: PackedByteArray = c.limb(_turned(way, [at + Vector2(-5, 0), at + Vector2(-12, 1.5),
			at + Vector2(-19, 2.0 + sway * 0.4), at + Vector2(-26, sway)]), [3.0, 2.6, 1.8, 0.7])
	var body: PackedByteArray = c.ellipse(_turned(way, [at])[0], Vector2(7.0, 4.6), -10.0 * way)
	var neck: PackedByteArray = c.limb(_turned(way, [at + Vector2(3, -1), at + Vector2(9, -4)]), [2.4, 1.4])
	var head: PackedByteArray = c.ellipse(_turned(way, [at + Vector2(10.5, -5)])[0], Vector2(3.4, 3.2))
	c.form(Canvas.join(Canvas.join(tail, body), Canvas.join(neck, head)), "Neutral", 2, 2)
	c.form(c.polygon(_turned(way, [at + Vector2(13, -6.5), at + Vector2(17.5, -4.5), at + Vector2(13, -3)])),
			"Moonlight yellow", 1, 1)
	_wing(c, way, at + Vector2(0, -1), LONGTAIL_WING[frame], false)
