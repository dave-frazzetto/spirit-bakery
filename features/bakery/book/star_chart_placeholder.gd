@tool
class_name StarChartPlaceholder
extends Control
## Stand-in for a familiar's star chart on the spell book's night stage (Familiars section): a few faint, unlit stars
## joined by dotted guide lines and a line saying they are still faint. The real chart replaces this scene
## (FamiliarStage.chart_scene). Placeholder art drawn in [method _draw]; the text is the child label.

## Star positions as fractions of the control's size.
@export var stars: PackedVector2Array = PackedVector2Array([
	Vector2(0.22, 0.3), Vector2(0.36, 0.2), Vector2(0.5, 0.34), Vector2(0.64, 0.22), Vector2(0.78, 0.36),
	Vector2(0.42, 0.52), Vector2(0.6, 0.55),
]):
	set(value):
		stars = value
		queue_redraw()
@export var star_color: Color = Color(0.85, 0.88, 1.0, 0.4):
	set(value):
		star_color = value
		queue_redraw()
@export var guide_color: Color = Color(0.7, 0.75, 1.0, 0.16):
	set(value):
		guide_color = value
		queue_redraw()
@export_range(1.0, 20.0, 0.5) var star_radius: float = 6.0:
	set(value):
		star_radius = value
		queue_redraw()
## The line under the stars; %s is the familiar's name.
@export var faint_format: String = "%s's stars are still faint..."

@onready var _label: Label = %FaintLabel


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Shows the chart of [param familiar].
func set_familiar(familiar: FamiliarData) -> void:
	_label.text = faint_format % (familiar.display_name if familiar != null else "")


func _draw() -> void:
	var pts := PackedVector2Array()
	for s: Vector2 in stars:
		pts.append(s * size)
	for i: int in range(1, pts.size()):
		draw_dashed_line(pts[i - 1], pts[i], guide_color, 2.0, 8.0)
	for p: Vector2 in pts:
		draw_circle(p, star_radius * 2.2, Color(star_color, star_color.a * 0.2))
		draw_circle(p, star_radius, star_color)
		draw_line(p - Vector2(star_radius * 2.0, 0.0), p + Vector2(star_radius * 2.0, 0.0), Color(star_color, star_color.a * 0.6), 1.0)
		draw_line(p - Vector2(0.0, star_radius * 2.0), p + Vector2(0.0, star_radius * 2.0), Color(star_color, star_color.a * 0.6), 1.0)
