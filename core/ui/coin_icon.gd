@tool
class_name CoinIcon
extends Control
## A placeholder Obol: a drawn gold coin with a rim and a hole (no font glyph, so it renders on the web too).
## Replace by assigning [member texture].

## Real art; when null the placeholder coin is drawn.
@export var texture: Texture2D:
	set(value):
		texture = value
		queue_redraw()
@export var coin_color: Color = Color(0.98, 0.8, 0.3):
	set(value):
		coin_color = value
		queue_redraw()
@export var rim_color: Color = Color(0.62, 0.42, 0.12):
	set(value):
		rim_color = value
		queue_redraw()


func _draw() -> void:
	if texture != null:
		draw_texture_rect(texture, Rect2(Vector2.ZERO, size), false)
		return
	var centre: Vector2 = size * 0.5
	var radius: float = minf(size.x, size.y) * 0.5
	draw_circle(centre, radius, rim_color)
	draw_circle(centre, radius * 0.82, coin_color)
	draw_arc(centre, radius * 0.55, 0.0, TAU, 24, rim_color, maxf(radius * 0.1, 1.0), true)
	draw_circle(centre, radius * 0.16, rim_color)
