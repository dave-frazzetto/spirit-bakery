@tool
class_name StageBackdrop
extends Control
## The spell book's stage (the right side of the book overlay, PRD spell-book-planning FR-7): a scene drawn "in the
## world", not on paper. Warm: a dark kitchen lit by the hearth (recipes, upgrades). Night: a starry sky (familiars).
## Placeholder art drawn in [method _draw]; the overlay picks the mood per section with [method set_mood].

enum Mood { WARM, NIGHT }

@export var mood: Mood = Mood.WARM:
	set(value):
		mood = value
		queue_redraw()

@export_group("Warm")
@export var warm_top: Color = Color(0.17, 0.1, 0.07):
	set(value):
		warm_top = value
		queue_redraw()
@export var warm_bottom: Color = Color(0.07, 0.04, 0.03):
	set(value):
		warm_bottom = value
		queue_redraw()
## Hearth glow rising from the bottom centre (its colour at the centre, fading out).
@export var hearth_glow: Color = Color(1.0, 0.5, 0.18, 0.4):
	set(value):
		hearth_glow = value
		queue_redraw()
@export var floor_color: Color = Color(0.11, 0.06, 0.04):
	set(value):
		floor_color = value
		queue_redraw()

@export_group("Night")
@export var night_top: Color = Color(0.03, 0.04, 0.12):
	set(value):
		night_top = value
		queue_redraw()
@export var night_bottom: Color = Color(0.08, 0.07, 0.2):
	set(value):
		night_bottom = value
		queue_redraw()
@export var star_color: Color = Color(0.9, 0.92, 1.0, 0.55):
	set(value):
		star_color = value
		queue_redraw()
@export_range(0, 400) var star_count: int = 90:
	set(value):
		star_count = value
		queue_redraw()

@export_group("Frame")
@export var frame_color: Color = Color(0.85, 0.64, 0.32, 0.55):
	set(value):
		frame_color = value
		queue_redraw()
@export_range(0.0, 8.0, 0.5) var frame_width: float = 3.0:
	set(value):
		frame_width = value
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func set_mood(value: Mood) -> void:
	mood = value


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w <= 0.0 or h <= 0.0:
		return
	if mood == Mood.NIGHT:
		_draw_night(w, h)
	else:
		_draw_warm(w, h)
	draw_rect(Rect2(Vector2.ZERO, size).grow(-frame_width * 0.5), frame_color, false, frame_width)


func _draw_warm(w: float, h: float) -> void:
	_vertical_gradient(w, h, warm_top, warm_bottom)
	_radial(Vector2(w * 0.5, h * 0.95), maxf(w, h) * 0.75, hearth_glow)
	var floor_y: float = h * 0.86
	draw_rect(Rect2(0.0, floor_y, w, h - floor_y), floor_color)
	var board: Color = floor_color.lightened(0.08)
	for i: int in 9:
		var x: float = w * (float(i) + 0.5) / 9.0
		draw_line(Vector2(x, floor_y), Vector2(w * 0.5 + (x - w * 0.5) * 1.6, h), board, 1.5)
	draw_line(Vector2(0.0, floor_y), Vector2(w, floor_y), board, 2.0)


func _draw_night(w: float, h: float) -> void:
	_vertical_gradient(w, h, night_top, night_bottom)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i: int in star_count:
		var pos := Vector2(rng.randf() * w, rng.randf() * h)
		var c: Color = star_color
		c.a *= rng.randf_range(0.25, 1.0)
		draw_circle(pos, rng.randf_range(0.8, 2.2), c)


## A soft round glow: [param color] at the centre fading to clear at [param radius].
func _radial(centre: Vector2, radius: float, color: Color) -> void:
	var pts := PackedVector2Array([centre])
	var cols := PackedColorArray([color])
	var clear := Color(color, 0.0)
	for i: int in 49:
		var a: float = TAU * float(i) / 48.0
		pts.append(centre + Vector2(cos(a), sin(a)) * radius)
		cols.append(clear)
	for i: int in 48:
		draw_polygon(PackedVector2Array([pts[0], pts[i + 1], pts[i + 2]]), PackedColorArray([cols[0], cols[i + 1], cols[i + 2]]))


func _vertical_gradient(w: float, h: float, top: Color, bottom: Color) -> void:
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0.0), Vector2(w, h), Vector2(0.0, h)]),
			PackedColorArray([top, top, bottom, bottom]))
