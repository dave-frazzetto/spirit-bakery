@tool
class_name MoonIcon
extends Control
## The Moonlight icon of the meter, the spend badge on a card and a spender's entry in the sequence column (PRD
## new-moonlight-meter FR-20..FR-23): a crescent drawn in code (placeholder art). [member state] says what it shows:
## PLAIN (a Moonlight amount: the meter, a card's ask), LIT (the gate paid, or would pay: gold with a halo) or UNLIT (it
## did not pay, or would not: a grey crescent).

enum State { PLAIN, LIT, UNLIT }

@export var state: State = State.PLAIN:
	set(value):
		state = value
		queue_redraw()
@export var plain_color: Color = Color(0.85, 0.9, 1.0)
@export var lit_color: Color = Color(1.0, 0.86, 0.3)
## Halo drawn behind a lit crescent.
@export var halo_color: Color = Color(1.0, 0.8, 0.25, 0.45)
@export var unlit_color: Color = Color(0.6, 0.6, 0.68)
@export var outline_color: Color = Color(0.05, 0.03, 0.08, 0.9)
## A white glyph drawn instead of the crescent, tinted by the state (Oni's Fear ghost). Null = the moon.
var glyph: Texture2D = null:
	set(value):
		glyph = value
		queue_redraw()

var _pop_tween: Tween


func _draw() -> void:
	var s: float = minf(size.x, size.y)
	var o: Vector2 = (size - Vector2(s, s)) * 0.5
	var fill: Color = plain_color
	match state:
		State.LIT:
			fill = lit_color
			for i: int in 3:
				draw_circle(o + Vector2(0.5, 0.5) * s, s * (0.62 - 0.08 * i), Color(halo_color, halo_color.a * (0.35 + 0.3 * i)))
		State.UNLIT:
			fill = unlit_color
	if glyph != null:
		draw_texture_rect(glyph, Rect2(o, Vector2(s, s)), false, fill)
		return
	var points := PackedVector2Array()
	for p: Vector2 in crescent():
		points.append(o + p * s)
	draw_colored_polygon(points, fill)
	points.append(points[0])
	draw_polyline(points, outline_color, maxf(1.0, 0.06 * s), true)


## A short grow-and-settle (the gate just paid). Nothing outside the tree.
func pop(seconds: float = 0.35, grow: float = 1.5) -> void:
	if not is_inside_tree() or seconds <= 0.0:
		return
	if _pop_tween != null and _pop_tween.is_valid():
		_pop_tween.kill()
	pivot_offset = size * 0.5
	scale = Vector2.ONE * grow
	_pop_tween = create_tween()
	_pop_tween.tween_property(self, "scale", Vector2.ONE, seconds).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


## The crescent as unit-square points: the big circle minus a smaller one pushed to the upper right (the moon opens that way).
static func crescent() -> Array[Vector2]:
	var centre := Vector2(0.5, 0.5)
	var big: float = 0.44
	var small: float = 0.36
	var shift := Vector2(0.17, -0.17)
	var gap: float = shift.length()
	var dir: float = shift.angle()
	var along: float = (big * big - small * small + gap * gap) / (2.0 * gap)
	var half_angle: float = acos(along / big)
	var inner_angle: float = acos((gap - along) / small)
	var out: Array[Vector2] = []
	var steps: int = 16
	for i: int in steps + 1:
		out.append(centre + Vector2.from_angle(dir + half_angle + (TAU - 2.0 * half_angle) * i / steps) * big)
	for i: int in range(1, steps):
		out.append(centre + shift + Vector2.from_angle(dir + PI + inner_angle - 2.0 * inner_angle * i / steps) * small)
	return out
