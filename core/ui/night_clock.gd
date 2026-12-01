@tool
class_name NightClock
extends Control
## The night clock (Night Shift SDD 11.3): a round clock cut into
## [member total_slots] cake slices. The first [member used_slots] slices,
## clockwise from the top, are filled with [member highlight_color]; the rest
## stay [member base_color]. Used as the big planning clock (with a "5 / 8"
## label) and, small and without label, as the mini clock on recipes and plan lines.

## Slices in the clock (one per night slot).
@export_range(1, 24) var total_slots: int = 8:
	set(value):
		total_slots = maxi(1, value)
		queue_redraw()
## Slices filled with the highlight colour, from the top going clockwise.
@export_range(0, 24) var used_slots: int = 0:
	set(value):
		used_slots = maxi(0, value)
		queue_redraw()
## Colour of a free slot.
@export var base_color: Color = Color(0.96, 0.9, 0.78):
	set(value):
		base_color = value
		queue_redraw()
## Colour of a used slot (one colour for every recipe, SDD 11.1).
@export var highlight_color: Color = Color(0.95, 0.55, 0.25):
	set(value):
		highlight_color = value
		queue_redraw()
## Colour of the rim and of the lines between slices.
@export var line_color: Color = Color(0.32, 0.2, 0.12):
	set(value):
		line_color = value
		queue_redraw()
## Width of the rim and the slice lines, in pixels.
@export_range(0.0, 12.0, 0.5) var line_width: float = 3.0:
	set(value):
		line_width = value
		queue_redraw()
## Draws a "used / total" label under the clock.
@export var show_label: bool = false:
	set(value):
		show_label = value
		queue_redraw()
@export_range(8, 96) var label_font_size: int = 30:
	set(value):
		label_font_size = value
		queue_redraw()
@export var label_color: Color = Color(1.0, 0.93, 0.78):
	set(value):
		label_color = value
		queue_redraw()

## Points per slice arc (smoothness).
const ARC_POINTS := 12


## Sets both counts at once.
func set_slots(used: int, total: int) -> void:
	total_slots = total
	used_slots = used


## The text of the label, for example "5 / 8".
func label_text() -> String:
	return "%d / %d" % [mini(used_slots, total_slots), total_slots]


func _draw() -> void:
	var label_height: float = 0.0
	if show_label:
		label_height = label_font_size * 1.5
	var area := Vector2(size.x, size.y - label_height)
	var radius: float = minf(area.x, area.y) * 0.5 - line_width
	if radius <= 1.0:
		return
	var center := Vector2(size.x * 0.5, area.y * 0.5)
	var step: float = TAU / float(total_slots)
	var start: float = -PI * 0.5
	for i: int in total_slots:
		var colour: Color = highlight_color if i < used_slots else base_color
		var points := PackedVector2Array([center])
		for p: int in ARC_POINTS + 1:
			var angle: float = start + step * (i + float(p) / ARC_POINTS)
			points.append(center + Vector2.from_angle(angle) * radius)
		draw_colored_polygon(points, colour)
	if line_width > 0.0:
		if total_slots > 1:
			for i: int in total_slots:
				draw_line(center, center + Vector2.from_angle(start + step * i) * radius, line_color, line_width, true)
		draw_arc(center, radius, 0.0, TAU, 64, line_color, line_width, true)
		draw_circle(center, maxf(line_width, radius * 0.06), line_color)
	if show_label:
		var font: Font = get_theme_default_font()
		var text: String = label_text()
		var text_size: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, label_font_size)
		var baseline := Vector2((size.x - text_size.x) * 0.5, area.y + label_height * 0.5 + font.get_ascent(label_font_size) * 0.5)
		draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, label_font_size, label_color)
