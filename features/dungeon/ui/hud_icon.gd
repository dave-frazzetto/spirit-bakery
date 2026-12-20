@tool
class_name HudIcon
extends Control
## A small code-drawn HUD glyph (placeholder art): the heart left of the health bar, the ankh left of Obi's EXP
## bar, the bag (a randoseru, the boxy Japanese school backpack) of the inventory button. Real art later: replace the
## drawing with a TextureRect.

enum Shape { HEART, ANKH, BAG }

@export var shape: Shape = Shape.HEART:
	set(value):
		shape = value
		queue_redraw()
@export var fill_color: Color = Color(0.9, 0.25, 0.3):
	set(value):
		fill_color = value
		queue_redraw()
@export var outline_color: Color = Color(0.1, 0.05, 0.08):
	set(value):
		outline_color = value
		queue_redraw()
@export_group("Bag")
## The bag's flap (a darker leather than [member fill_color], its body).
@export var flap_color: Color = Color(0.62, 0.08, 0.12):
	set(value):
		flap_color = value
		queue_redraw()
## The two shoulder straps and the handle loop.
@export var strap_color: Color = Color(0.4, 0.06, 0.09):
	set(value):
		strap_color = value
		queue_redraw()
## The metal clasp at the bottom of the flap.
@export var clasp_color: Color = Color(0.98, 0.8, 0.32):
	set(value):
		clasp_color = value
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	match shape:
		Shape.HEART:
			_draw_heart()
		Shape.ANKH:
			_draw_ankh()
		Shape.BAG:
			_draw_bag()


func _draw_heart() -> void:
	var w: float = size.x
	var h: float = size.y
	var r: float = w * 0.26
	var lobes: Array[Vector2] = [Vector2(w * 0.5 - r * 0.92, h * 0.36), Vector2(w * 0.5 + r * 0.92, h * 0.36)]
	var tip := PackedVector2Array([Vector2(w * 0.5 - r * 1.9, h * 0.42), Vector2(w * 0.5 + r * 1.9, h * 0.42),
			Vector2(w * 0.5, h * 0.92)])
	var grown := PackedVector2Array([Vector2(w * 0.5 - r * 1.9 - 3.0, h * 0.4), Vector2(w * 0.5 + r * 1.9 + 3.0, h * 0.4),
			Vector2(w * 0.5, h * 0.92 + 4.0)])
	for c: Vector2 in lobes:
		draw_circle(c, r + 3.0, outline_color)
	draw_colored_polygon(grown, outline_color)
	for c: Vector2 in lobes:
		draw_circle(c, r, fill_color)
	draw_colored_polygon(tip, fill_color)
	draw_circle(lobes[0] + Vector2(-r * 0.3, -r * 0.3), r * 0.25, Color(1, 1, 1, 0.5))


func _draw_ankh() -> void:
	var w: float = size.x
	var h: float = size.y
	var loop_center := Vector2(w * 0.5, h * 0.24)
	var loop_r := Vector2(w * 0.2, h * 0.18)
	var t: float = maxf(w * 0.13, 3.0)
	for pass_i: int in 2:
		var col: Color = outline_color if pass_i == 0 else fill_color
		var grow: float = 3.0 if pass_i == 0 else 0.0
		var points := PackedVector2Array()
		for i: int in 33:
			var a: float = TAU * i / 32.0
			points.append(loop_center + Vector2(cos(a) * loop_r.x, sin(a) * loop_r.y))
		draw_polyline(points, col, t + grow * 2.0, true)
		draw_rect(Rect2(w * 0.5 - t * 0.5 - grow, h * 0.4 - grow, t + grow * 2.0, h * 0.56 + grow * 2.0), col)
		draw_rect(Rect2(w * 0.12 - grow, h * 0.46 - grow, w * 0.76 + grow * 2.0, t + grow * 2.0), col)


## A randoseru seen from the front: the straps peeking out at both sides, a handle loop on top, the boxy body with
## rounded top corners, the flap over most of its face and the clasp at the flap's lower edge.
func _draw_bag() -> void:
	var w: float = size.x
	var h: float = size.y
	var o: float = 2.5
	var handle := PackedVector2Array()
	for i: int in 13:
		var a: float = PI + PI * i / 12.0
		handle.append(Vector2(w * 0.5 + cos(a) * w * 0.14, h * 0.17 + sin(a) * h * 0.11))
	var straps: Array[Rect2] = [Rect2(w * 0.08, h * 0.2, w * 0.12, h * 0.62),
			Rect2(w * 0.8, h * 0.2, w * 0.12, h * 0.62)]
	var body := Rect2(w * 0.15, h * 0.15, w * 0.7, h * 0.8)
	var flap := Rect2(w * 0.15, h * 0.15, w * 0.7, h * 0.56)
	var clasp := Rect2(w * 0.42, h * 0.62, w * 0.16, h * 0.16)
	draw_polyline(handle, outline_color, w * 0.07 + o * 2.0, true)
	for strap: Rect2 in straps:
		_round_rect(strap.grow(o), w * 0.06 + o, outline_color)
	_round_rect(body.grow(o), w * 0.16 + o, outline_color, w * 0.05 + o)
	draw_polyline(handle, strap_color, w * 0.07, true)
	for strap: Rect2 in straps:
		_round_rect(strap, w * 0.06, strap_color)
	_round_rect(body, w * 0.16, fill_color, w * 0.05)
	_round_rect(flap, w * 0.16, flap_color, w * 0.12)
	# Stitching along the flap's edge and a gloss on its top.
	draw_line(Vector2(flap.position.x + w * 0.06, flap.end.y - h * 0.04), Vector2(flap.end.x - w * 0.06, flap.end.y - h * 0.04),
			fill_color.lightened(0.25), maxf(w * 0.025, 1.0))
	draw_line(Vector2(w * 0.28, h * 0.22), Vector2(w * 0.5, h * 0.22), Color(1, 1, 1, 0.45), maxf(w * 0.05, 1.5))
	_round_rect(clasp.grow(o * 0.6), w * 0.04, outline_color)
	_round_rect(clasp, w * 0.03, clasp_color)


## A filled rectangle with rounded corners: [param top] for the two upper corners, [param bottom] (negative = the
## same as [param top]) for the two lower ones.
func _round_rect(rect: Rect2, top: float, color: Color, bottom: float = -1.0) -> void:
	if rect.size.x < 1.0 or rect.size.y < 1.0:
		return
	var bottom_r: float = top if bottom < 0.0 else bottom
	var t: float = minf(top, minf(rect.size.x, rect.size.y) * 0.5)
	var b: float = minf(bottom_r, minf(rect.size.x, rect.size.y) * 0.5)
	var points := PackedVector2Array()
	var corners: Array = [
		[Vector2(rect.end.x - b, rect.end.y - b), b, 0.0],
		[Vector2(rect.position.x + b, rect.end.y - b), b, PI * 0.5],
		[Vector2(rect.position.x + t, rect.position.y + t), t, PI],
		[Vector2(rect.end.x - t, rect.position.y + t), t, PI * 1.5],
	]
	for corner: Array in corners:
		for i: int in 7:
			var a: float = float(corner[2]) + PI * 0.5 * i / 6.0
			var p: Vector2 = corner[0] + Vector2(cos(a), sin(a)) * float(corner[1])
			# Arcs that meet (a radius of half the side) would repeat a point and break the triangulation.
			if points.is_empty() or points[points.size() - 1].distance_to(p) > 0.01:
				points.append(p)
	if points.size() > 2 and points[0].distance_to(points[points.size() - 1]) <= 0.01:
		points.remove_at(points.size() - 1)
	if points.size() < 3:
		return
	draw_colored_polygon(points, color)
