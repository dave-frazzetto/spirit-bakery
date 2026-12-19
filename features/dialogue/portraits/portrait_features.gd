@tool
class_name PortraitFeatures
extends Control
## Draws a character's placeholder features (eyes, hat, hair, ears, tail) over the block of a
## [PlaceholderPortrait]. Its rect is the block; hats, ears and the tail reach outside it.
## All shapes are laid out on a 340 x 640 block and scaled to the real size.

enum Look { NONE, GIRL, WITCH, OBI, GRANDMOTHER }

const DESIGN_SIZE := Vector2(340.0, 640.0)
const INK := Color(0.13, 0.08, 0.18)
## The same hat colours as the witch walking in the world.
const HAT_COLOR := PlaceholderPainter.HAT_COLOR
const HAT_BAND := PlaceholderPainter.HAT_BAND
const CHEF_WHITE := Color(0.98, 0.95, 0.88)
const CHEF_SHADE := Color(0.8, 0.75, 0.7)
const GRAY_HAIR := Color(0.72, 0.72, 0.76)
const GIRL_HAIR := Color(0.36, 0.2, 0.3)
const BLUSH := Color(1.0, 0.45, 0.55, 0.45)
const OUTLINE := 4.0

var look: Look = Look.NONE:
	set(value):
		look = value
		queue_redraw()
## Colour of the block, for the parts made of the same stuff (Obi's ears and tail).
var body_color: Color = Color.WHITE:
	set(value):
		body_color = value
		queue_redraw()
var flip_h: bool = false:
	set(value):
		flip_h = value
		queue_redraw()


func _draw() -> void:
	var s: Vector2 = size / DESIGN_SIZE
	if flip_h:
		draw_set_transform(Vector2(size.x, 0.0), 0.0, Vector2(-s.x, s.y))
	else:
		draw_set_transform(Vector2.ZERO, 0.0, s)
	match look:
		Look.GIRL:
			_draw_girl()
		Look.WITCH:
			_draw_witch()
		Look.OBI:
			_draw_obi()
		Look.GRANDMOTHER:
			_draw_grandmother()


## Wide, startled round eyes under a straight fringe.
func _draw_girl() -> void:
	_shape([Vector2(0, 0), Vector2(340, 0), Vector2(340, 70), Vector2(290, 92), Vector2(240, 66), Vector2(180, 94),
			Vector2(120, 66), Vector2(60, 92), Vector2(0, 70)], GIRL_HAIR)
	for x: float in [108.0, 232.0]:
		_disc(Vector2(x, 168), Vector2(36, 42), Color.WHITE)
		_disc(Vector2(x, 172), Vector2(18, 22), Color(0.35, 0.2, 0.45), false)
		_disc(Vector2(x + 6, 162), Vector2(7, 8), Color.WHITE, false)
	_draw_blush(225.0)


## Confident eyes with flicked lashes, and the witch-chef hat.
func _draw_witch() -> void:
	for side: float in [-1.0, 1.0]:
		var c := Vector2(170 + side * 62, 160)
		_disc(c, Vector2(38, 32), Color.WHITE)
		_disc(c + Vector2(4, 0), Vector2(16, 22), Color(0.42, 0.16, 0.6), false)
		_disc(c + Vector2(10, -9), Vector2(6, 7), Color.WHITE, false)
		# The upper lash line over the eye, with a flick at the outer corner.
		var lash: Array[Vector2] = []
		for i: int in 13:
			lash.append(c + Vector2.from_angle(lerpf(-PI * 0.82, -PI * 0.18, i / 12.0)) * Vector2(40, 34))
		_stroke(lash, INK, 8.0)
		_stroke([c + Vector2(side * 34, -18), c + Vector2(side * 54, -30)], INK, 8.0)
	_draw_blush(212.0)
	# A crooked witch's point rising out of a puffy chef's toque, on a wide witch's brim.
	_shape([Vector2(92, -130), Vector2(140, -220), Vector2(190, -285), Vector2(284, -306), Vector2(236, -262),
			Vector2(232, -215), Vector2(252, -130)], HAT_COLOR)
	_draw_toque(-12.0, 200.0, 128.0)
	_shape([Vector2(72, -46), Vector2(268, -46), Vector2(274, -8), Vector2(66, -8)], HAT_BAND)
	_stroke([Vector2(154, -42), Vector2(186, -42), Vector2(186, -24), Vector2(154, -24), Vector2(154, -42)], CHEF_WHITE, 6.0)
	_disc(Vector2(170, 4), Vector2(188, 22), HAT_COLOR)


## Big shiny spirit eyes with slit pupils, pointed ears and a curled tail.
func _draw_obi() -> void:
	for side: float in [-1.0, 1.0]:
		var x: float = 170 + side * 108
		_shape([Vector2(x - side * 62, 2), Vector2(x + side * 34, -124), Vector2(x + side * 62, 2)], body_color)
		_shape([Vector2(x - side * 30, 0), Vector2(x + side * 26, -84), Vector2(x + side * 40, 0)],
				Color(1.0, 0.7, 0.8), false)
	var tail: Array[Vector2] = []
	for i: int in 25:
		tail.append(Vector2(340, 500).bezier_interpolate(Vector2(500, 510), Vector2(350, 300), Vector2(462, 260), i / 24.0))
	# No round cap where the tail leaves the body.
	_stroke(tail, body_color.darkened(0.45), 52.0, false)
	_stroke(tail, body_color, 44.0, false)
	_disc(tail[-1], Vector2(24, 24), Color.WHITE, false)
	for x: float in [104.0, 236.0]:
		_disc(Vector2(x, 165), Vector2(44, 44), Color(1.0, 0.88, 0.4))
		_disc(Vector2(x, 165), Vector2(12, 34), INK, false)
		_disc(Vector2(x + 13, 147), Vector2(9, 9), Color.WHITE, false)
	_shape([Vector2(156, 212), Vector2(184, 212), Vector2(170, 228)], INK, false)


## Happy closed eyes behind round glasses, gray hair tied in a bun, and a chef's toque.
func _draw_grandmother() -> void:
	_disc(Vector2(318, -22), Vector2(54, 50), GRAY_HAIR)
	_stroke([Vector2(290, -38), Vector2(318, -50), Vector2(342, -30), Vector2(330, -4)], GRAY_HAIR.darkened(0.25), 4.0)
	# Hair parted in the middle and swept back to the bun.
	_shape([Vector2(0, 0), Vector2(340, 0), Vector2(340, 124), Vector2(304, 78), Vector2(170, 30), Vector2(36, 78),
			Vector2(0, 124)], GRAY_HAIR)
	for side: float in [-1.0, 1.0]:
		_stroke([Vector2(170 + side * 12, 12), Vector2(170 + side * 100, 38), Vector2(170 + side * 154, 78)],
				GRAY_HAIR.darkened(0.25), 4.0)
	_draw_toque(0.0, 190.0, 150.0)
	for side: float in [-1.0, 1.0]:
		var c := Vector2(170 + side * 66, 172)
		draw_arc(c, 46.0, 0.0, TAU, 40, HAT_BAND.darkened(0.25), 7.0, true)
		draw_arc(c + Vector2(0, 14), 25.0, PI * 1.12, PI * 1.88, 16, INK, 8.0, true)
		_stroke([c + Vector2(-26, -62), c + Vector2(0, -70), c + Vector2(26, -62)], GRAY_HAIR.darkened(0.15), 9.0)
	_stroke([Vector2(150, 168), Vector2(170, 162), Vector2(190, 168)], HAT_BAND.darkened(0.25), 7.0)
	_draw_blush(236.0)


## A chef's toque standing on [param base_y]: a pleated band under a puffy crown.
func _draw_toque(base_y: float, width: float, height: float) -> void:
	var top: float = base_y - height
	var half: float = width * 0.5
	var puffs: Array[Vector3] = [Vector3(-0.8, 0.22, 0.42), Vector3(0.8, 0.22, 0.42), Vector3(-0.3, 0.06, 0.46),
			Vector3(0.36, 0.06, 0.46)]
	# Outlines first, then the fills, so the puffs melt into one cloud.
	for pass_fill: bool in [false, true]:
		var grow: float = 0.0 if pass_fill else OUTLINE
		var fill: Color = CHEF_WHITE if pass_fill else CHEF_SHADE.darkened(0.45)
		draw_rect(Rect2(170 - half - grow, top + height * 0.2, width + grow * 2.0, height * 0.8 + grow), fill)
		for p: Vector3 in puffs:
			var r: float = p.z * half + grow
			_disc(Vector2(170 + p.x * half, top + p.y * height), Vector2(r, r), fill, false)
	for f: float in [-0.6, -0.2, 0.2, 0.6]:
		_stroke([Vector2(170 + f * half, base_y - 4), Vector2(170 + f * half * 1.1, top + height * 0.45)], CHEF_SHADE, 5.0)


func _draw_blush(y: float) -> void:
	for x: float in [62.0, 278.0]:
		_disc(Vector2(x, y), Vector2(28, 14), BLUSH, false)


func _shape(points: Array[Vector2], fill: Color, outlined: bool = true) -> void:
	draw_colored_polygon(PackedVector2Array(points), fill)
	if outlined:
		var ring := PackedVector2Array(points)
		ring.append(points[0])
		draw_polyline(ring, fill.darkened(0.45), OUTLINE, true)


func _disc(center: Vector2, radii: Vector2, fill: Color, outlined: bool = true) -> void:
	var points: Array[Vector2] = []
	for i: int in 40:
		points.append(center + Vector2.from_angle(TAU * i / 40.0) * radii)
	_shape(points, fill, outlined)


## A thick line with round joints and ends ([param start_cap] false: a flat start).
func _stroke(points: Array[Vector2], stroke_color: Color, width: float, start_cap: bool = true) -> void:
	draw_polyline(PackedVector2Array(points), stroke_color, width, true)
	# A flat start skips every joint whose circle would reach back past the first point.
	for p: Vector2 in points:
		if start_cap or p.distance_to(points[0]) >= width * 0.5:
			draw_circle(p, width * 0.5, stroke_color, true, -1.0, true)
