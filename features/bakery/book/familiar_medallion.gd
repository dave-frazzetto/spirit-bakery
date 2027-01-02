@tool
class_name FamiliarMedallion
extends Button
## One round medallion in the spell book's Familiars section: the familiar's portrait (or its placeholder colour with
## its initial) inside a bronze rim and its name below; an unrevealed familiar is a dark disc with a "?". A gold ring
## marks the selected one. Drawn in hard pixels ([PixelBatch]); pressing it is the normal Button signal.

var familiar: FamiliarData:
	set(value):
		familiar = value
		tooltip_text = _display_name()
		queue_redraw()
## Draws the gold selection ring.
var selected: bool = false:
	set(value):
		selected = value
		queue_redraw()

## Text under an unrevealed medallion.
@export var unknown_name: String = "?":
	set(value):
		unknown_name = value
		queue_redraw()

var _batch := PixelBatch.new()


func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


func is_revealed() -> bool:
	return familiar != null and familiar.revealed


## A placeholder familiar: a round furry head with ears, two big eyes and a small smile, in [param color].
func _add_placeholder_face(centre: Vector2, r: float, color: Color) -> void:
	var px: float = PixelBatch.PIXEL
	var dark: Color = PixelBatch.colour("Neutral dark")
	_batch.add_disc(centre, r, PixelBatch.colour("Dungeon cold dark"))
	var head := centre + Vector2(0.0, r * 0.12)
	for side: float in [-1.0, 1.0]:
		_batch.add_polygon(PackedVector2Array([
			head + Vector2(side * r * 0.55, -r * 0.25), head + Vector2(side * r * 0.62, -r * 0.82),
			head + Vector2(side * r * 0.18, -r * 0.5),
		]), color)
	_batch.add_disc(head, r * 0.6, color)
	for side: float in [-1.0, 1.0]:
		var eye := head + Vector2(side * r * 0.24, -r * 0.08)
		_batch.add_disc(eye, r * 0.15, PixelBatch.colour("Witch white light"))
		_batch.add_rect(Rect2(eye - Vector2(px, px), Vector2(px, px) * 2.0), dark)
	_batch.add_rect(Rect2(head + Vector2(-px * 2.0, r * 0.3), Vector2(px * 4.0, px)), dark)


func _display_name() -> String:
	return familiar.display_name if is_revealed() else unknown_name


func _draw() -> void:
	var font: Font = get_theme_default_font()
	var name_h: float = font.get_height(TextStyle.px(TextStyle.Role.BODY)) + 6.0
	var px: float = PixelBatch.PIXEL
	var radius: float = maxf(PixelBatch.snap(minf(size.x, size.y - name_h) * 0.5) - px * 3.0, px)
	var centre := Vector2(size.x * 0.5, radius + px * 3.0)
	if selected:
		_batch.add_disc(centre, radius + px * 3.0, PixelBatch.colour("Neutral dark"))
		_batch.add_disc(centre, radius + px * 2.0, PixelBatch.colour("Moonlight yellow base"))
	elif is_hovered():
		_batch.add_disc(centre, radius + px * 2.0, PixelBatch.colour("Bakery warm shadow"))
	_batch.add_disc(centre, radius + px, PixelBatch.colour("Neutral dark"))
	_batch.add_disc(centre, radius, PixelBatch.colour("Bakery warm base"))
	var inner: float = radius - px * 2.0
	var portrait: Texture2D = familiar.portrait if is_revealed() else null
	if not is_revealed() or portrait != null:
		_batch.add_disc(centre, inner, PixelBatch.colour("Dungeon cold dark"))
	else:
		_add_placeholder_face(centre, inner, familiar.placeholder_color)
	_batch.draw_on(self)
	if portrait != null:
		var side: float = inner * 1.41
		draw_texture_rect(portrait, Rect2(centre - Vector2(side, side) * 0.5, Vector2(side, side)), false)
	elif not is_revealed():
		var big: int = int(inner)
		draw_string(font, Vector2(centre.x - inner, centre.y + font.get_ascent(big) * 0.38), "?",
				HORIZONTAL_ALIGNMENT_CENTER, inner * 2.0, big, PixelBatch.colour("Witch white shadow"))
	draw_string(font, Vector2(0.0, size.y - 6.0), _display_name(), HORIZONTAL_ALIGNMENT_CENTER, size.x,
			TextStyle.px(TextStyle.Role.BODY), PixelBatch.colour("Bakery warm dark"))
