@tool
class_name ArtView
extends Control
## The single reusable visual component for characters, enemies, icons and
## backgrounds (SDD 11.3). Draws [member texture] if set, otherwise a labelled
## coloured block. Replacing a placeholder with real art = assigning a texture.

## Real art. When null the placeholder block is drawn.
@export var texture: Texture2D:
	set(value):
		texture = value
		queue_redraw()
## Placeholder block colour.
@export var color: Color = Color(0.4, 0.4, 0.5):
	set(value):
		color = value
		queue_redraw()
## Label drawn on the placeholder block (and under real art if [member always_show_label]).
@export var label_text: String = "":
	set(value):
		label_text = value
		queue_redraw()
@export var label_color: Color = Color.WHITE:
	set(value):
		label_color = value
		queue_redraw()
@export_range(8, 96) var font_size: int = 20:
	set(value):
		font_size = value
		queue_redraw()
@export var always_show_label: bool = false:
	set(value):
		always_show_label = value
		queue_redraw()
## Keep the texture aspect ratio when drawing real art.
@export var keep_aspect: bool = true:
	set(value):
		keep_aspect = value
		queue_redraw()
@export var border_width: float = 3.0:
	set(value):
		border_width = value
		queue_redraw()
## Placeholder corner rounding is not supported; flat blocks only.
@export var flip_h: bool = false:
	set(value):
		flip_h = value
		queue_redraw()


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	if texture != null:
		var draw_rect_area: Rect2 = rect
		if keep_aspect:
			var tex_size: Vector2 = texture.get_size()
			var scale_factor: float = minf(size.x / tex_size.x, size.y / tex_size.y)
			var drawn: Vector2 = tex_size * scale_factor
			draw_rect_area = Rect2((size - drawn) * 0.5, drawn)
		if flip_h:
			draw_rect_area.size.x = -draw_rect_area.size.x
			draw_rect_area.position.x -= draw_rect_area.size.x
		draw_texture_rect(texture, draw_rect_area, false)
		if always_show_label:
			_draw_label(rect)
		return
	draw_rect(rect, color, true)
	if border_width > 0.0:
		draw_rect(rect, color.darkened(0.45), false, border_width)
	_draw_label(rect)


func _draw_label(rect: Rect2) -> void:
	if label_text.is_empty():
		return
	var font: Font = get_theme_default_font()
	var lines: PackedStringArray = label_text.split("\n")
	var line_height: float = font.get_height(font_size)
	var total: float = line_height * lines.size()
	var y: float = (rect.size.y - total) * 0.5 + font.get_ascent(font_size)
	for line: String in lines:
		draw_string(font, Vector2(0.0, y), line, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, font_size, label_color)
		y += line_height
