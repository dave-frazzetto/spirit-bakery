@tool
class_name GrimoirePage
extends PanelContainer
## One parchment page of the open grimoire (PRD spell-book-planning FR-2). The page itself is the panel stylebox
## (theme type variation GrimoirePageLeft / GrimoirePageRight); this script draws, over it and under the content,
## the stacked page edges on the outer side and the shadow that deepens toward the spine.

## Which page of the spread this is (the spine is on the other side).
const SIDE_LEFT := 0
const SIDE_RIGHT := 1

@export_enum("Left", "Right") var side: int = SIDE_LEFT:
	set(value):
		side = value
		queue_redraw()
## Stacked page-edge lines drawn along the outer edge.
@export_range(0, 12) var edge_lines: int = 4:
	set(value):
		edge_lines = value
		queue_redraw()
@export_range(1.0, 10.0, 0.5) var edge_spacing: float = 3.5:
	set(value):
		edge_spacing = value
		queue_redraw()
@export var edge_color: Color = Color(0.55, 0.42, 0.26, 0.55):
	set(value):
		edge_color = value
		queue_redraw()
## Width of the shadow toward the spine, in pixels.
@export_range(0.0, 200.0, 1.0) var spine_shadow_width: float = 70.0:
	set(value):
		spine_shadow_width = value
		queue_redraw()
@export var spine_shadow_color: Color = Color(0.35, 0.22, 0.1, 0.4):
	set(value):
		spine_shadow_color = value
		queue_redraw()
## Faint ruled margin line on the outer side, like a scribe's guide.
@export var margin_line_color: Color = Color(0.6, 0.25, 0.18, 0.18):
	set(value):
		margin_line_color = value
		queue_redraw()


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	var clear := Color(spine_shadow_color, 0.0)
	var sw: float = minf(spine_shadow_width, w * 0.4)
	# Shadow toward the spine.
	if side == SIDE_LEFT:
		draw_polygon(PackedVector2Array([Vector2(w - sw, 0), Vector2(w, 0), Vector2(w, h), Vector2(w - sw, h)]),
				PackedColorArray([clear, spine_shadow_color, spine_shadow_color, clear]))
	else:
		draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(sw, 0), Vector2(sw, h), Vector2(0, h)]),
				PackedColorArray([spine_shadow_color, clear, clear, spine_shadow_color]))
	# Page edges on the outer side and along the bottom.
	for i: int in edge_lines:
		var inset: float = (i + 1) * edge_spacing
		var c: Color = edge_color
		c.a *= 1.0 - float(i) / float(edge_lines + 1)
		if side == SIDE_LEFT:
			draw_line(Vector2(inset, 14.0 + inset), Vector2(inset, h - 14.0 - inset), c, 1.0)
			draw_line(Vector2(14.0 + inset, h - inset), Vector2(w - 2.0, h - inset), c, 1.0)
		else:
			draw_line(Vector2(w - inset, 14.0 + inset), Vector2(w - inset, h - 14.0 - inset), c, 1.0)
			draw_line(Vector2(2.0, h - inset), Vector2(w - 14.0 - inset, h - inset), c, 1.0)
	var mx: float = 30.0 if side == SIDE_LEFT else w - 30.0
	draw_line(Vector2(mx, 24.0), Vector2(mx, h - 24.0), margin_line_color, 1.0)
