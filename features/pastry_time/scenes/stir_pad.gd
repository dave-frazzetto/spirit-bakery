class_name StirPad
extends BakeTouchPad
## The Stir pad, bottom right in touch mode (SDD 14): circle on it with a thumb; the scene reads
## [method BakeTouchPad.finger_position] around [method BakeTouchPad.centre] while it is held. Any movement of the thumb
## stirs ([method StirTracker.push_travel]).

@export var arrow_colour: String = "Bakery warm light"
@export var thumb_colour: String = "Witch white light"
## Radius of the arrows' circle and of the thumb's dot, as fractions of the pad's radius.
@export_range(0.1, 0.95, 0.01) var arrow_ratio: float = 0.5
@export_range(0.02, 0.4, 0.01) var thumb_ratio: float = 0.15


func _draw() -> void:
	_add_face()
	var middle: Vector2 = size * 0.5
	var r: float = radius()
	var ring: float = r * arrow_ratio
	for half: int in 2:
		var from: float = PI * half + 0.35
		var to: float = from + PI - 0.75
		_batch.add_pie(middle, ring + PixelBatch.PIXEL * 1.5, from, to, PixelBatch.colour(arrow_colour), PixelBatch.PIXEL * 3.0)
		var tip := Vector2.from_angle(to)
		var forward: Vector2 = tip.orthogonal() * -1.0
		var head: Vector2 = middle + tip * ring
		_batch.add_polygon(PackedVector2Array([head + forward * r * 0.2,
				head + tip * r * 0.12, head - tip * r * 0.12]), PixelBatch.colour(arrow_colour))
	if is_held():
		var offset: Vector2 = (_at - middle).limit_length(r * 0.85)
		var thumb: float = r * thumb_ratio
		_batch.add_disc(middle + offset, thumb, PixelBatch.colour(thumb_colour, 0.35))
		_batch.add_ring(middle + offset, Vector2(thumb, thumb), PixelBatch.PIXEL, PixelBatch.colour(thumb_colour))
	_batch.draw_on(self)
