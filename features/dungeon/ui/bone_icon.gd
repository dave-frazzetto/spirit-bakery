class_name BoneIcon
extends Control
## A little placeholder bone (two knobs at each end of a shaft) drawn in code. Used by [BoneBurst] and the
## HUD's bone counter. Real art later: replace the drawing with a TextureRect.

@export var bone_color: Color = Color(0.96, 0.93, 0.84)
@export var outline_color: Color = Color(0.35, 0.3, 0.25)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if size == Vector2.ZERO:
		size = Vector2(44, 20)
	pivot_offset = size * 0.5


func _draw() -> void:
	var r: float = size.y * 0.26
	var knobs: Array[Vector2] = [
		Vector2(r, size.y * 0.5 - r * 0.8), Vector2(r, size.y * 0.5 + r * 0.8),
		Vector2(size.x - r, size.y * 0.5 - r * 0.8), Vector2(size.x - r, size.y * 0.5 + r * 0.8),
	]
	var shaft := Rect2(r, size.y * 0.5 - r * 0.6, size.x - 2.0 * r, r * 1.2)
	for c: Vector2 in knobs:
		draw_circle(c, r + 2.0, outline_color)
	draw_rect(shaft.grow(2.0), outline_color)
	for c: Vector2 in knobs:
		draw_circle(c, r, bone_color)
	draw_rect(shaft, bone_color)
