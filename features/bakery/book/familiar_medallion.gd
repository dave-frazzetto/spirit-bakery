@tool
class_name FamiliarMedallion
extends Button
## One round medallion in the spell book's Familiars section: the familiar's portrait (or its placeholder colour with
## its initial) inside a bronze rim and its name below; an unrevealed familiar is a dark disc with a "?". A gold ring
## marks the selected one. Placeholder art drawn in [method _draw]; pressing it is the normal Button signal.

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

@export var rim_color: Color = Color(0.55, 0.36, 0.16):
	set(value):
		rim_color = value
		queue_redraw()
@export var selected_color: Color = Color(0.95, 0.72, 0.2):
	set(value):
		selected_color = value
		queue_redraw()
@export var unknown_color: Color = Color(0.13, 0.11, 0.16):
	set(value):
		unknown_color = value
		queue_redraw()
@export var unknown_mark_color: Color = Color(0.62, 0.55, 0.72, 0.8):
	set(value):
		unknown_mark_color = value
		queue_redraw()
@export var name_color: Color = Color(0.3, 0.12, 0.06):
	set(value):
		name_color = value
		queue_redraw()
@export_range(8, 64) var name_font_size: int = 24:
	set(value):
		name_font_size = value
		queue_redraw()
## Text under an unrevealed medallion.
@export var unknown_name: String = "?":
	set(value):
		unknown_name = value
		queue_redraw()


func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


func is_revealed() -> bool:
	return familiar != null and familiar.revealed


## A placeholder familiar: a round furry head with ears, two big eyes and a small smile, in [param color].
func _draw_placeholder_face(centre: Vector2, r: float, color: Color) -> void:
	draw_circle(centre, r, color.darkened(0.45))
	var head := centre + Vector2(0.0, r * 0.12)
	for side: float in [-1.0, 1.0]:
		draw_colored_polygon(PackedVector2Array([
			head + Vector2(side * r * 0.55, -r * 0.25), head + Vector2(side * r * 0.62, -r * 0.82),
			head + Vector2(side * r * 0.18, -r * 0.5),
		]), color)
	draw_circle(head, r * 0.6, color)
	for side: float in [-1.0, 1.0]:
		var eye := head + Vector2(side * r * 0.24, -r * 0.08)
		draw_circle(eye, r * 0.15, Color(1, 0.97, 0.85))
		draw_circle(eye + Vector2(side * r * 0.02, r * 0.02), r * 0.075, Color(0.08, 0.06, 0.1))
	draw_arc(head + Vector2(0.0, r * 0.18), r * 0.14, 0.2, PI - 0.2, 12, Color(0.1, 0.07, 0.12), 2.5, true)


func _display_name() -> String:
	return familiar.display_name if is_revealed() else unknown_name


func _draw() -> void:
	var font: Font = get_theme_default_font()
	var name_h: float = font.get_height(name_font_size) + 6.0
	var radius: float = maxf(minf(size.x, size.y - name_h) * 0.5 - 8.0, 4.0)
	var centre := Vector2(size.x * 0.5, radius + 8.0)
	if selected:
		draw_circle(centre, radius + 8.0, Color(selected_color, 0.25))
		draw_arc(centre, radius + 5.0, 0.0, TAU, 64, selected_color, 5.0, true)
	elif is_hovered():
		draw_arc(centre, radius + 5.0, 0.0, TAU, 64, Color(selected_color, 0.4), 3.0, true)
	draw_circle(centre, radius, rim_color)
	var inner: float = radius * 0.88
	if is_revealed():
		if familiar.portrait != null:
			draw_circle(centre, inner, familiar.placeholder_color.darkened(0.3))
			var side: float = inner * 1.41
			draw_texture_rect(familiar.portrait, Rect2(centre - Vector2(side, side) * 0.5, Vector2(side, side)), false)
		else:
			_draw_placeholder_face(centre, inner, familiar.placeholder_color)
	else:
		draw_circle(centre, inner, unknown_color)
		var big: int = int(inner * 1.0)
		draw_string(font, Vector2(centre.x - inner, centre.y + font.get_ascent(big) * 0.38), "?",
				HORIZONTAL_ALIGNMENT_CENTER, inner * 2.0, big, unknown_mark_color)
	draw_arc(centre, inner, 0.0, TAU, 64, rim_color.lightened(0.3), 2.0, true)
	draw_string(font, Vector2(0.0, size.y - 6.0), _display_name(), HORIZONTAL_ALIGNMENT_CENTER, size.x,
			name_font_size, name_color)
