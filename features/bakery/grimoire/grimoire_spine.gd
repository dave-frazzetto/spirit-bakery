@tool
class_name GrimoireSpine
extends Control
## The fold between the grimoire's pages (PRD spell-book-planning FR-2): a dark crease that fades into page shadow
## on both sides, with a few stitches. Placeholder art drawn in [method _draw].

@export var crease_color: Color = Color(0.22, 0.12, 0.06, 0.95):
	set(value):
		crease_color = value
		queue_redraw()
@export var shadow_color: Color = Color(0.62, 0.48, 0.3, 1.0):
	set(value):
		shadow_color = value
		queue_redraw()
@export var stitch_color: Color = Color(0.85, 0.7, 0.4, 0.7):
	set(value):
		stitch_color = value
		queue_redraw()
@export_range(0, 40) var stitches: int = 9:
	set(value):
		stitches = value
		queue_redraw()


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	var mid: float = w * 0.5
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(mid, 0), Vector2(mid, h), Vector2(0, h)]),
			PackedColorArray([shadow_color, crease_color, crease_color, shadow_color]))
	draw_polygon(PackedVector2Array([Vector2(mid, 0), Vector2(w, 0), Vector2(w, h), Vector2(mid, h)]),
			PackedColorArray([crease_color, shadow_color, shadow_color, crease_color]))
	if stitches <= 0:
		return
	var step: float = h / float(stitches + 1)
	for i: int in stitches:
		var y: float = step * (i + 1)
		draw_line(Vector2(mid, y - step * 0.18), Vector2(mid, y + step * 0.18), stitch_color, 2.0)
