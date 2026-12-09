@tool
class_name PatienceClock
extends Control
## A bubble's patience clock (PRD cafe-and-popularity FR-17): a disc whose coloured slice shrinks clockwise as the
## patience runs out, going from calm to hurried colours. Once the bubble is resolved it shows a check (served) or a
## cross (failed) instead. Drawn in code, presentation only.

enum Mark { CLOCK, CHECK, CROSS }

## Share of the patience left, 1 full to 0 expired.
@export_range(0.0, 1.0, 0.01) var ratio: float = 1.0:
	set(value):
		ratio = clampf(value, 0.0, 1.0)
		queue_redraw()
@export var mark: Mark = Mark.CLOCK:
	set(value):
		mark = value
		queue_redraw()
@export var face_color: Color = Color(0.25, 0.17, 0.12, 0.85)
@export var calm_color: Color = Color(0.45, 0.85, 0.4)
@export var hurry_color: Color = Color(0.98, 0.78, 0.25)
@export var late_color: Color = Color(0.95, 0.3, 0.25)
## Below this share of patience the slice turns from calm to hurry, then to late at half of it.
@export_range(0.0, 1.0, 0.01) var hurry_from: float = 0.5
@export var check_color: Color = Color(0.3, 0.75, 0.3)
@export var cross_color: Color = Color(0.85, 0.25, 0.22)


## The slice's colour for the current [member ratio].
func slice_color() -> Color:
	if ratio >= hurry_from:
		return calm_color
	var late_from: float = hurry_from * 0.5
	if ratio >= late_from:
		return hurry_color.lerp(calm_color, (ratio - late_from) / maxf(hurry_from - late_from, 0.001))
	return late_color.lerp(hurry_color, ratio / maxf(late_from, 0.001))


func _draw() -> void:
	var centre: Vector2 = size * 0.5
	var radius: float = minf(size.x, size.y) * 0.5 - 1.0
	draw_circle(centre, radius, face_color)
	match mark:
		Mark.CHECK:
			var s: float = radius * 0.62
			draw_polyline(PackedVector2Array([centre + Vector2(-s, 0.0), centre + Vector2(-s * 0.3, s * 0.65),
					centre + Vector2(s, -s * 0.6)]), check_color, maxf(radius * 0.28, 2.0), true)
		Mark.CROSS:
			var s: float = radius * 0.5
			var w: float = maxf(radius * 0.26, 2.0)
			draw_line(centre + Vector2(-s, -s), centre + Vector2(s, s), cross_color, w, true)
			draw_line(centre + Vector2(s, -s), centre + Vector2(-s, s), cross_color, w, true)
		_:
			var inner: float = radius - 3.0
			if ratio >= 0.995:
				draw_circle(centre, inner, slice_color())
				return
			# A sliver too thin to triangulate is simply not drawn.
			if ratio * TAU * inner < 1.0:
				return
			var points := PackedVector2Array([centre])
			var steps: int = maxi(int(48 * ratio), 2)
			for i: int in steps + 1:
				var angle: float = -PI * 0.5 + TAU * ratio * float(i) / steps
				points.append(centre + Vector2.from_angle(angle) * inner)
			draw_colored_polygon(points, slice_color())
