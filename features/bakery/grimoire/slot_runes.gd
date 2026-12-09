@tool
class_name SlotRunes
extends Control
## The night's slots as a ring of runes (PRD spell-book-planning FR-4): one rune per slot, lit (glowing) when the
## plan uses it, faded ink when free, with "used/total" in the middle (unless [member show_label] is off, e.g. when the
## ring is drawn around the cauldron and a separate label shows the count). Placeholder art drawn in [method _draw].

## Rune strokes in a unit box (-0.5..0.5, y down): one array of polylines per rune, cycled past the last one.
const GLYPHS: Array = [
	[[Vector2(0, -0.5), Vector2(0, 0.5)], [Vector2(0, -0.2), Vector2(0.35, -0.5)], [Vector2(0, 0.05), Vector2(0.35, -0.25)]],
	[[Vector2(-0.25, 0.5), Vector2(-0.25, -0.5), Vector2(0.25, -0.2), Vector2(0.25, 0.5)]],
	[[Vector2(0, -0.5), Vector2(0, 0.5)], [Vector2(0, -0.25), Vector2(0.3, 0.0), Vector2(0, 0.25)]],
	[[Vector2(0, -0.5), Vector2(0, 0.5)], [Vector2(0, -0.5), Vector2(0.3, -0.25)], [Vector2(0, -0.2), Vector2(0.3, 0.05)]],
	[[Vector2(0, -0.5), Vector2(0, 0.5)], [Vector2(0, -0.5), Vector2(0.3, -0.3), Vector2(0, -0.05), Vector2(0.3, 0.5)]],
	[[Vector2(0.25, -0.4), Vector2(-0.2, 0.0), Vector2(0.25, 0.4)]],
	[[Vector2(-0.35, -0.45), Vector2(0.35, 0.45)], [Vector2(0.35, -0.45), Vector2(-0.35, 0.45)]],
	[[Vector2(0, -0.5), Vector2(0, 0.5)], [Vector2(0, -0.5), Vector2(0.3, -0.3), Vector2(0, -0.1)]],
]

@export_range(1, 24) var total_slots: int = 8:
	set(value):
		total_slots = maxi(value, 1)
		queue_redraw()
@export_range(0, 24) var used_slots: int = 0:
	set(value):
		used_slots = maxi(value, 0)
		queue_redraw()
## Size of one rune, in pixels.
@export_range(8.0, 96.0, 1.0) var rune_size: float = 34.0:
	set(value):
		rune_size = value
		queue_redraw()
@export_range(0.5, 8.0, 0.5) var stroke_width: float = 3.5:
	set(value):
		stroke_width = value
		queue_redraw()
@export var unlit_color: Color = Color(0.36, 0.25, 0.16, 0.45):
	set(value):
		unlit_color = value
		queue_redraw()
@export var lit_color: Color = Color(0.85, 0.32, 0.08):
	set(value):
		lit_color = value
		queue_redraw()
@export var glow_color: Color = Color(1.0, 0.72, 0.25, 0.35):
	set(value):
		glow_color = value
		queue_redraw()
@export var ring_color: Color = Color(0.3, 0.18, 0.1, 0.55):
	set(value):
		ring_color = value
		queue_redraw()
@export var label_color: Color = Color(0.3, 0.16, 0.08):
	set(value):
		label_color = value
		queue_redraw()
## Draw "used/total" in the middle of the ring.
@export var show_label: bool = true:
	set(value):
		show_label = value
		queue_redraw()
@export_range(8, 96) var label_font_size: int = 34:
	set(value):
		label_font_size = value
		queue_redraw()


func set_slots(used: int, total: int) -> void:
	total_slots = total
	used_slots = used


func label_text() -> String:
	return "%d/%d" % [used_slots, total_slots]


func _draw() -> void:
	var center: Vector2 = size * 0.5
	var radius: float = minf(size.x, size.y) * 0.5 - rune_size * 0.75
	if radius <= 0.0:
		return
	draw_arc(center, radius + rune_size * 0.72, 0.0, TAU, 64, ring_color, 2.0, true)
	draw_arc(center, radius - rune_size * 0.72, 0.0, TAU, 64, ring_color, 1.5, true)
	for i: int in total_slots:
		var angle: float = -PI * 0.5 + TAU * float(i) / float(total_slots)
		var pos: Vector2 = center + Vector2(cos(angle), sin(angle)) * radius
		var lit: bool = i < used_slots
		if lit:
			draw_circle(pos, rune_size * 0.62, glow_color)
			draw_circle(pos, rune_size * 0.4, glow_color)
		_draw_glyph(GLYPHS[i % GLYPHS.size()], pos, lit_color if lit else unlit_color)
	if not show_label:
		return
	var font: Font = get_theme_default_font()
	var y: float = center.y + font.get_ascent(label_font_size) * 0.4
	draw_string(font, Vector2(0.0, y), label_text(), HORIZONTAL_ALIGNMENT_CENTER, size.x, label_font_size, label_color)


func _draw_glyph(strokes: Array, at: Vector2, color: Color) -> void:
	for stroke: Array in strokes:
		var pts := PackedVector2Array()
		for p: Vector2 in stroke:
			pts.append(at + p * rune_size)
		draw_polyline(pts, color, stroke_width, true)
