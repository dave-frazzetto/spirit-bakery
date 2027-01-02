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
## Palette colours of the bar when [member value] is inside the band, below it and above it.
@export var in_band_colour: String = "Green base"
@export var low_colour: String = "Bakery warm light"
@export var over_colour: String = "Parasite red base"

var _batch := PixelBatch.new()


## The bar's area: the whole width, leaving room for the caption (and the bulb).
func _bar() -> Rect2:
	var bottom_room: float = float(TextStyle.px(TextStyle.Role.SMALL)) + 8.0 + (size.x * 0.6 if bulb else 0.0)
	return Rect2(Vector2(size.x * 0.2, 0.0), Vector2(size.x * 0.6, maxf(size.y - bottom_room, 1.0)))


func _draw() -> void:
	var bar: Rect2 = _bar()
	var px: float = PixelBatch.PIXEL
	var dark: Color = PixelBatch.colour("Neutral dark")
	var band_top: float = bar.end.y - bar.size.y * band_max
	var band_bottom: float = bar.end.y - bar.size.y * band_min
	var colour: Color = PixelBatch.colour(low_colour)
	if value > band_max:
		colour = PixelBatch.colour(over_colour)
	elif value >= band_min:
		colour = PixelBatch.colour(in_band_colour)
	if bulb:
		var centre := Vector2(bar.get_center().x, bar.end.y + size.x * 0.3)
		_batch.add_disc(centre, size.x * 0.4, PixelBatch.colour("Bakery warm base"))
		_batch.add_disc(centre, size.x * 0.4 - px, dark)
		_batch.add_disc(centre, size.x * 0.4 - px * 2.0, colour)
	_batch.add_rect(bar, PixelBatch.colour("Bakery warm base"))
	_batch.add_rect(bar.grow(-px), dark)
	# The target band, green behind the bar and two lines over it, so it reads under the fill too.
	var band := Rect2(Vector2(bar.position.x - px * 2.0, band_top), Vector2(bar.size.x + px * 4.0, band_bottom - band_top))
	_batch.add_rect(band.grow_individual(-px * 3.0, 0.0, -px * 3.0, 0.0), PixelBatch.colour("Green shadow"))
	var level: float = (bar.size.y - px * 2.0) * value
	_batch.add_rect(Rect2(Vector2(bar.position.x + px * 2.0, bar.end.y - px - level), Vector2(bar.size.x - px * 4.0, level)), colour)
	for y: float in [band_top, band_bottom]:
		_batch.add_rect(Rect2(band.position.x, y - px * 0.5, band.size.x, px), PixelBatch.colour(in_band_colour))
	_batch.draw_on(self)
	if caption.is_empty():
		return
	var font: Font = get_theme_default_font()
	var text_w: float = font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, TextStyle.px(TextStyle.Role.SMALL)).x
	draw_string(font, Vector2((size.x - text_w) * 0.5, size.y - 4.0), caption, HORIZONTAL_ALIGNMENT_LEFT, -1,
			TextStyle.px(TextStyle.Role.SMALL), PixelBatch.colour("Bakery warm light"))
