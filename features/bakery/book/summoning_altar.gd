@tool
class_name SummoningAltar
extends Control
## The spell book's night stage for an unknown familiar (Familiars section): a dim stone altar, an unlit chalk
## pentacle on the floor in front of it and a "?" silhouette floating above. Display only (no summoning yet).
## Placeholder art drawn in [method _draw]; the line under it is a sibling label in the stage scene.

@export var stone_color: Color = Color(0.26, 0.25, 0.3):
	set(value):
		stone_color = value
		queue_redraw()
@export var chalk_color: Color = Color(0.85, 0.85, 0.9, 0.28):
	set(value):
		chalk_color = value
		queue_redraw()
@export var silhouette_color: Color = Color(0.05, 0.04, 0.09, 0.85):
	set(value):
		silhouette_color = value
		queue_redraw()
@export var mark_color: Color = Color(0.62, 0.55, 0.78, 0.7):
	set(value):
		mark_color = value
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w <= 0.0 or h <= 0.0:
		return
	var cx: float = w * 0.5
	var unit: float = minf(w, h)
	# Chalk pentacle on the floor, seen at an angle.
	var floor_c := Vector2(cx, h * 0.8)
	var r := Vector2(unit * 0.38, unit * 0.12)
	draw_polyline(_ellipse(floor_c, r, 64), chalk_color, 3.0, true)
	draw_polyline(_ellipse(floor_c, r * 0.88, 64), chalk_color, 1.5, true)
	var star := PackedVector2Array()
	for i: int in 6:
		var a: float = -PI * 0.5 + TAU * float((i * 2) % 5) / 5.0
		star.append(floor_c + Vector2(cos(a) * r.x * 0.86, sin(a) * r.y * 0.86))
	draw_polyline(star, chalk_color, 2.0, true)
	# Altar: a slab on a pillar.
	var top_y: float = h * 0.52
	var base_w: float = unit * 0.3
	var pillar := Rect2(cx - base_w * 0.35, top_y, base_w * 0.7, h * 0.74 - top_y)
	draw_rect(pillar, stone_color)
	draw_rect(Rect2(pillar.position, Vector2(pillar.size.x * 0.2, pillar.size.y)), stone_color.lightened(0.08))
	draw_rect(Rect2(cx - base_w * 0.5, h * 0.72, base_w, h * 0.04), stone_color.darkened(0.15))
	draw_colored_polygon(PackedVector2Array([
		Vector2(cx - base_w * 0.62, top_y), Vector2(cx + base_w * 0.62, top_y),
		Vector2(cx + base_w * 0.52, top_y - h * 0.05), Vector2(cx - base_w * 0.52, top_y - h * 0.05),
	]), stone_color.lightened(0.12))
	# The "?" silhouette floating above.
	var sil := Vector2(cx, h * 0.24)
	var sr: float = unit * 0.075
	draw_circle(sil + Vector2(0.0, sr * 1.25), sr * 1.6, Color(mark_color, 0.08))
	draw_colored_polygon(_ellipse(sil + Vector2(0.0, sr * 1.3), Vector2(sr * 0.95, sr * 0.8), 32), silhouette_color)
	draw_circle(sil, sr * 0.7, silhouette_color)
	var font: Font = get_theme_default_font()
	var fs: int = int(sr * 1.3)
	draw_string(font, Vector2(sil.x - sr, sil.y + sr * 1.3 + font.get_ascent(fs) * 0.4), "?", HORIZONTAL_ALIGNMENT_CENTER,
			sr * 2.0, fs, mark_color)


func _ellipse(centre: Vector2, radius: Vector2, points: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in points + 1:
		var a: float = TAU * float(i) / float(points)
		out.append(centre + Vector2(cos(a) * radius.x, sin(a) * radius.y))
	return out
