class_name AimArrow
extends Control
## The targeting arrow of a card drag: a curved band from the dragged hand card to the pointer (or to the enemy
## it snapped to), drawn in code in ONE fixed colour (placeholder art, no textures). It only draws what the combat
## scene tells it ([method point_at], [method hide_arrow]) and never takes the pointer.

## Colour of the arrow (fixed: it never changes with the play's outcome).
@export var color: Color = Color(1.0, 0.84, 0.3):
	set(value):
		color = value
		queue_redraw()
## Colour of the dark edge around the band and the head, so the arrow reads over any background.
@export var outline_color: Color = Color(0.06, 0.03, 0.08, 0.9)
## Width (pixels) of the band.
@export_range(1.0, 40.0) var line_width: float = 9.0
## Width (pixels) of the edge on each side of the band.
@export_range(0.0, 10.0) var outline_width: float = 2.5
## Length and width (pixels) of the arrowhead.
@export_range(4.0, 120.0) var head_length: float = 34.0
@export_range(4.0, 120.0) var head_width: float = 38.0
## Where the curve's control point sits: x = fraction of the way across toward the tip, y = fraction of the way
## up toward the tip. (0.15, 0.95) leaves the card going up, then bends over toward the target.
@export var bend: Vector2 = Vector2(0.15, 0.95)
## Radius (pixels) of the dot where the arrow leaves the card.
@export_range(0.0, 30.0) var origin_radius: float = 8.0
## Points sampled along the curve.
@export_range(4, 64) var segments: int = 28

var _from: Vector2 = Vector2.ZERO
var _to: Vector2 = Vector2.ZERO
var _shown: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Shows the arrow from [param from] to [param to] (global pixels).
func point_at(from: Vector2, to: Vector2) -> void:
	var inverse: Transform2D = get_global_transform().affine_inverse()
	_from = inverse * from
	_to = inverse * to
	_shown = true
	queue_redraw()


func hide_arrow() -> void:
	if _shown:
		_shown = false
		queue_redraw()


func is_shown() -> bool:
	return _shown


## Where the arrowhead points right now (global pixels).
func get_tip() -> Vector2:
	return get_global_transform() * _to


func _draw() -> void:
	if not _shown or _from.distance_to(_to) < 1.0:
		return
	var control: Vector2 = Vector2(lerpf(_from.x, _to.x, bend.x), lerpf(_from.y, _to.y, bend.y))
	var end_dir: Vector2 = (_to - control).normalized()
	if end_dir == Vector2.ZERO:
		end_dir = (_to - _from).normalized()
	var head_base: Vector2 = _to - end_dir * minf(head_length, _from.distance_to(_to) * 0.6)
	var points := PackedVector2Array()
	for i: int in segments + 1:
		var t: float = float(i) / float(segments)
		points.append(_bezier(_from, control, _to, t))
	# The band stops where the head starts, so the head's point stays sharp.
	while points.size() > 2 and points[points.size() - 1].distance_to(_to) < _to.distance_to(head_base):
		points.remove_at(points.size() - 1)
	points.append(head_base)
	var side: Vector2 = end_dir.orthogonal() * head_width * 0.5
	var head := PackedVector2Array([_to, head_base + side, head_base - side])
	if outline_width > 0.0:
		draw_polyline(points, outline_color, line_width + outline_width * 2.0, true)
		draw_circle(_from, origin_radius + outline_width, outline_color)
		var edge: Vector2 = end_dir * outline_width * 1.8
		var grow: Vector2 = end_dir.orthogonal() * outline_width * 1.8
		draw_colored_polygon(PackedVector2Array([_to + edge, head_base + side + grow - end_dir * outline_width,
				head_base - side - grow - end_dir * outline_width]), outline_color)
	draw_polyline(points, color, line_width, true)
	draw_circle(_from, origin_radius, color)
	draw_colored_polygon(head, color)


func _bezier(a: Vector2, b: Vector2, c: Vector2, t: float) -> Vector2:
	return a.lerp(b, t).lerp(b.lerp(c, t), t)
