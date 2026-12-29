class_name MapLines
extends Control
## Draws the connections between map nodes. Presents only: the map scene feeds it
## segments (from, to, state) and redraws it when the run progresses.

enum Style { IDLE, REACHABLE, TRAVELLED }

@export var idle_color: Color = Color(0.35, 0.32, 0.42)
@export var reachable_color: Color = Color(1.0, 0.85, 0.25)
@export var travelled_color: Color = Color(0.3, 0.9, 0.5)
@export_range(1.0, 20.0) var line_width: float = 6.0

var _segments: Array[Dictionary] = []


## Each segment: {"from": Vector2, "to": Vector2, "style": Style}.
func set_segments(segments: Array[Dictionary]) -> void:
	_segments = segments
	queue_redraw()


## The map's rows moved apart or together: every end moves with them.
func scale_segments(factor_y: float) -> void:
	for segment: Dictionary in _segments:
		segment["from"] = (segment["from"] as Vector2) * Vector2(1.0, factor_y)
		segment["to"] = (segment["to"] as Vector2) * Vector2(1.0, factor_y)
	queue_redraw()


func _draw() -> void:
	# Bounds said by hand: without them every line vanished once the map's top edge had scrolled away (seen in the web
	# build; the engine seems not to count smoothed lines in an item's bounds and drops it as off screen).
	var bounds := Rect2()
	for i: int in _segments.size():
		var ends := Rect2(_segments[i]["from"], Vector2.ZERO).expand(_segments[i]["to"])
		bounds = ends if i == 0 else bounds.merge(ends)
	RenderingServer.canvas_item_set_custom_rect(get_canvas_item(), true, bounds.grow(line_width))
	# Idle lines first so highlighted ones are drawn on top.
	for style: int in [Style.IDLE, Style.REACHABLE, Style.TRAVELLED]:
		for segment: Dictionary in _segments:
			if segment["style"] != style:
				continue
			var color: Color = [idle_color, reachable_color, travelled_color][style]
			draw_line(segment["from"], segment["to"], color, line_width, true)
