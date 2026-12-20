@tool
class_name BoneIcon
extends Control
## A little placeholder bone (two knobs at each end of a shaft) drawn in code. Used by [BoneBurst] (flat, 44x20) and
## the HUD's bone counter (tilted in a square slot, [member tilt_degrees]). Real art later: replace the drawing with
## a TextureRect.

@export var bone_color: Color = Color(0.96, 0.93, 0.84):
	set(value):
		bone_color = value
		queue_redraw()
@export var outline_color: Color = Color(0.35, 0.3, 0.25):
	set(value):
		outline_color = value
		queue_redraw()
## 0 = a flat bone filling the whole rect; otherwise it is turned by this angle and fitted inside the rect.
@export_range(-90.0, 90.0, 1.0) var tilt_degrees: float = 0.0:
	set(value):
		tilt_degrees = value
		queue_redraw()
## Thickness of a tilted bone, as a share of its length.
@export_range(0.2, 0.8, 0.01) var tilted_thickness: float = 0.46:
	set(value):
		tilted_thickness = value
		queue_redraw()
## Outline width in pixels.
@export_range(0.0, 6.0, 0.5) var outline_width: float = 2.0:
	set(value):
		outline_width = value
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if size == Vector2.ZERO:
		size = Vector2(44, 20)
	pivot_offset = size * 0.5
	resized.connect(func() -> void: pivot_offset = size * 0.5)


func _draw() -> void:
	var length: float = size.x
	var thick: float = size.y
	if not is_zero_approx(tilt_degrees):
		var a: float = deg_to_rad(absf(tilt_degrees))
		# The longest bone of this thickness ratio whose turned box still fits the rect.
		var fit_x: float = (size.x - 2.0 * outline_width) / (cos(a) + tilted_thickness * sin(a))
		var fit_y: float = (size.y - 2.0 * outline_width) / (sin(a) + tilted_thickness * cos(a))
		length = maxf(minf(fit_x, fit_y), 1.0)
		thick = length * tilted_thickness
	draw_set_transform(size * 0.5, deg_to_rad(tilt_degrees))
	var r: float = thick * 0.26
	var half := Vector2(length, thick) * 0.5
	var knobs: Array[Vector2] = [
		Vector2(-half.x + r, -r * 0.8), Vector2(-half.x + r, r * 0.8),
		Vector2(half.x - r, -r * 0.8), Vector2(half.x - r, r * 0.8),
	]
	var shaft := Rect2(-half.x + r, -r * 0.6, length - 2.0 * r, r * 1.2)
	for c: Vector2 in knobs:
		draw_circle(c, r + outline_width, outline_color)
	draw_rect(shaft.grow(outline_width), outline_color)
	for c: Vector2 in knobs:
		draw_circle(c, r, bone_color)
	draw_rect(shaft, bone_color)
	draw_set_transform(Vector2.ZERO)
