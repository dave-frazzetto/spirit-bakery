class_name StirPad
extends BakeTouchPad
## The Stir pad, bottom right in touch mode (SDD 14): circle on it with a thumb; the scene reads
## [method BakeTouchPad.finger_position] around [method BakeTouchPad.centre] while it is held. Any movement of the thumb
## stirs ([method StirTracker.push_travel]).

## The circling arrows (witch white shadow) and the thumb's dot (witch white light).
@export var arrow_color: Color = Color(0.725, 0.722, 0.851, 0.75)
@export var thumb_color: Color = Color(1.0, 1.0, 1.0, 0.9)
## Radius of the arrows' circle and of the thumb's dot, as fractions of the pad's radius.
@export_range(0.1, 0.95, 0.01) var arrow_ratio: float = 0.5
@export_range(0.02, 0.4, 0.01) var thumb_ratio: float = 0.15


func _draw() -> void:
	_draw_face()
	var middle: Vector2 = size * 0.5
	var r: float = radius()
	var ring: float = r * arrow_ratio
	for half: int in 2:
		var from: float = PI * half + 0.35
		var to: float = from + PI - 0.75
		draw_arc(middle, ring, from, to, 32, arrow_color, r * 0.07, true)
		var tip := Vector2.from_angle(to)
		var forward: Vector2 = tip.orthogonal() * -1.0
		var head: Vector2 = middle + tip * ring
		draw_colored_polygon(PackedVector2Array([head + forward * r * 0.2,
				head + tip * r * 0.12, head - tip * r * 0.12]), arrow_color)
	if is_held():
		var offset: Vector2 = (_at - middle).limit_length(r * 0.85)
		draw_circle(middle + offset, r * thumb_ratio, Color(thumb_color, 0.35))
		draw_arc(middle + offset, r * thumb_ratio, 0.0, TAU, 32, thumb_color, 4.0, true)
