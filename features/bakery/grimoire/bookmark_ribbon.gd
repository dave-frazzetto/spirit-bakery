@tool
class_name BookmarkRibbon
extends PanelContainer
## A cloth bookmark ribbon behind its child (a label): a band with a swallowtail notch at the end and a folded tip
## at the start (PRD spell-book-planning FR-3, the "ordered: N" hint). Placeholder art drawn in [method _draw];
## the padding around the child comes from the panel stylebox (theme type variation GrimoireRibbon).

@export var ribbon_color: Color = Color(0.62, 0.1, 0.12):
	set(value):
		ribbon_color = value
		queue_redraw()
@export var fold_color: Color = Color(0.36, 0.05, 0.07):
	set(value):
		fold_color = value
		queue_redraw()
## Depth of the swallowtail notch, in pixels.
@export_range(0.0, 40.0, 1.0) var notch_depth: float = 12.0:
	set(value):
		notch_depth = value
		queue_redraw()


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	var fold: float = 6.0
	draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(fold, -fold * 0.6), Vector2(fold, h)]), fold_color)
	draw_colored_polygon(PackedVector2Array([
		Vector2(0, 0), Vector2(w, 0), Vector2(w - notch_depth, h * 0.5), Vector2(w, h), Vector2(0, h),
	]), ribbon_color)
	draw_line(Vector2(2, 3), Vector2(w - notch_depth * 0.5 - 4.0, 3), ribbon_color.lightened(0.25), 1.5)
