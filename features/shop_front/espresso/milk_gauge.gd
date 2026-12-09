@tool
class_name MilkGauge
extends Control
## A vertical gauge of the espresso mini game's milk station (PRD cafe-and-popularity FR-25; stage 4): the jug's fill
## or, with [member bulb], the steam thermometer. Draws the bar rising to [member value] and the target band
## [[member band_min], [member band_max]] the player must stop inside, plus a caption under it. Presentation only:
## values are shares of the gauge's height (0 bottom, 1 top).

@export_range(0.0, 1.0, 0.001) var value: float = 0.0:
	set(v):
		value = clampf(v, 0.0, 1.0)
		queue_redraw()
@export_range(0.0, 1.0, 0.001) var band_min: float = 0.6:
	set(v):
		band_min = v
		queue_redraw()
@export_range(0.0, 1.0, 0.001) var band_max: float = 0.8:
	set(v):
		band_max = v
		queue_redraw()
## Draw a thermometer bulb at the bottom.
@export var bulb: bool = false:
	set(v):
		bulb = v
		queue_redraw()
## Text under the gauge.
@export var caption: String = "":
	set(v):
		caption = v
		queue_redraw()
## Bar colour when [member value] is inside the band, below it and above it.
@export var in_band_color: Color = Color(0.45, 0.85, 0.45)
@export var low_color: Color = Color(0.95, 0.93, 0.85)
@export var over_color: Color = Color(0.92, 0.3, 0.22)
@export var back_color: Color = Color(0.12, 0.08, 0.06, 0.9)
@export var band_color: Color = Color(0.45, 0.85, 0.45, 0.35)
@export var frame_color: Color = Color(1, 0.9, 0.7)
@export var caption_color: Color = Color(1, 0.93, 0.78)
@export_range(8, 64) var caption_font_size: int = 20


## The bar's area: the whole width, leaving room for the caption (and the bulb).
func _bar() -> Rect2:
	var bottom_room: float = float(caption_font_size) + 8.0 + (size.x * 0.6 if bulb else 0.0)
	return Rect2(Vector2(size.x * 0.2, 0.0), Vector2(size.x * 0.6, maxf(size.y - bottom_room, 1.0)))


func _draw() -> void:
	var bar: Rect2 = _bar()
	draw_rect(bar, back_color)
	var band_top: float = bar.end.y - bar.size.y * band_max
	var band_bottom: float = bar.end.y - bar.size.y * band_min
	var colour: Color = low_color
	if value > band_max:
		colour = over_color
	elif value >= band_min:
		colour = in_band_color
	if bulb:
		var centre := Vector2(bar.get_center().x, bar.end.y + size.x * 0.3)
		draw_circle(centre, size.x * 0.4, back_color)
		draw_circle(centre, size.x * 0.3, colour)
	var level: float = bar.size.y * value
	draw_rect(Rect2(Vector2(bar.position.x + 4.0, bar.end.y - level), Vector2(bar.size.x - 8.0, level)), colour)
	# The target band over the bar, with edge lines so it reads even under the fill.
	draw_rect(Rect2(Vector2(bar.position.x - 6.0, band_top), Vector2(bar.size.x + 12.0, band_bottom - band_top)),
			band_color)
	draw_line(Vector2(bar.position.x - 8.0, band_top), Vector2(bar.end.x + 8.0, band_top), in_band_color, 3.0)
	draw_line(Vector2(bar.position.x - 8.0, band_bottom), Vector2(bar.end.x + 8.0, band_bottom), in_band_color, 3.0)
	draw_rect(bar, frame_color, false, 2.0)
	if caption.is_empty():
		return
	var font: Font = get_theme_default_font()
	var text_w: float = font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, caption_font_size).x
	draw_string(font, Vector2((size.x - text_w) * 0.5, size.y - 4.0), caption, HORIZONTAL_ALIGNMENT_LEFT, -1,
			caption_font_size, caption_color)
