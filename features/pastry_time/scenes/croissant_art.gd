@tool
class_name CroissantArt
extends Control
## Placeholder croissant drawn in code (no external art): five overlapping crust segments along an arc, horns
## pointing down, with an outline and a highlight. Used as the Pastry Time title icon and as the rhythm target.
## Replace with real art later by swapping this node for a TextureRect.

@export var crust_color: Color = Color(0.86, 0.55, 0.22):
	set(value):
		crust_color = value
		queue_redraw()
@export var outline_color: Color = Color(0.42, 0.22, 0.08):
	set(value):
		outline_color = value
		queue_redraw()
@export var highlight_color: Color = Color(1.0, 0.85, 0.5, 0.85):
	set(value):
		highlight_color = value
		queue_redraw()
@export_range(3, 11) var segments: int = 5:
	set(value):
		segments = value
		queue_redraw()
## Outline thickness relative to the croissant size.
@export_range(0.0, 0.1, 0.005) var outline_ratio: float = 0.03:
	set(value):
		outline_ratio = value
		queue_redraw()
## 0..1 extra brightness (hit flash); tween it.
@export_range(0.0, 1.0) var flash: float = 0.0:
	set(value):
		flash = value
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	pivot_offset = size * 0.5
	resized.connect(func() -> void: pivot_offset = size * 0.5)


func _draw() -> void:
	var unit: float = minf(size.x, size.y)
	var arc_center: Vector2 = size * 0.5 + Vector2(0.0, unit * 0.3)
	var radius: float = unit * 0.3
	var thickness: float = unit * 0.34
	var outline: float = unit * outline_ratio
	var crust: Color = crust_color.lerp(Color(1.0, 0.95, 0.75), flash * 0.7)
	var steps: int = 40
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for k: int in steps + 1:
		var t: float = -1.0 + 2.0 * k / steps
		var dir: Vector2 = _dir(t)
		var center: Vector2 = arc_center + dir * radius
		var half: float = _half_thickness(t, thickness, unit)
		outer.append(center + dir * half)
		inner.append(center - dir * half * 0.8)
	var body := PackedVector2Array(outer)
	for k: int in range(inner.size() - 1, -1, -1):
		body.append(inner[k])
	# Outline: the body drawn fatter underneath, plus round caps at the horn tips.
	draw_colored_polygon(body, outline_color)
	draw_polyline(body + PackedVector2Array([body[0]]), outline_color, outline * 2.0, true)
	draw_colored_polygon(body, crust)
	# Segment folds across the body and a shine on each segment.
	var shine: Color = highlight_color.lerp(Color.WHITE, flash * 0.5)
	var fold: Color = outline_color
	fold.a = 0.75
	for i: int in segments:
		var t0: float = -1.0 + 2.0 * i / segments
		var t1: float = -1.0 + 2.0 * (i + 1) / segments
		if i > 0:
			var d: Vector2 = _dir(t0)
			var c: Vector2 = arc_center + d * radius
			var half: float = _half_thickness(t0, thickness, unit)
			var bow: Vector2 = d.orthogonal() * half * 0.18
			draw_polyline(PackedVector2Array([c + d * half * 0.92, c + bow, c - d * half * 0.72]), fold,
				maxf(1.5, unit * 0.014), true)
		var mid: float = (t0 + t1) * 0.5
		var span := PackedVector2Array()
		for k: int in 6:
			var t: float = lerpf(t0, t1, 0.2 + 0.6 * k / 5.0)
			var dir: Vector2 = _dir(t)
			span.append(arc_center + dir * (radius + _half_thickness(t, thickness, unit) * 0.45))
		draw_polyline(span, shine, maxf(2.0, unit * 0.045 * (1.0 - 0.6 * absf(mid))), true)


func _dir(t: float) -> Vector2:
	return Vector2.from_angle(deg_to_rad(-90.0 + t * 88.0))


func _half_thickness(t: float, thickness: float, unit: float) -> float:
	return maxf(unit * 0.02, thickness * 0.5 * (1.0 - 0.82 * pow(absf(t), 1.6)))
