class_name MapLines
extends Control
## Draws the ways between the rooms of the map as rows of square steps in the UI's pixels. Presents only: the map scene feeds
## it segments (from, to, state) and redraws it when the run progresses.

enum Style { IDLE, REACHABLE, TRAVELLED }

## Screen pixels of one drawn pixel, as everywhere in the UI.
const PIXEL := 4.0

@export var idle_color: Color = Color(0.22745098, 0.20784314, 0.2784314)
@export var reachable_color: Color = Color(1.0, 0.8235294, 0.24705882)
@export var travelled_color: Color = Color(0.81960785, 0.5686275, 0.3529412)
## Side of one step, in pixels of the screen.
@export_range(4.0, 32.0, 4.0) var step_side: float = 8.0
## From the middle of one step to the next, in pixels of the screen.
@export_range(4.0, 80.0, 4.0) var step_gap: float = 20.0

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
	# Bounds said by hand, so the steps are never dropped as off screen while the map scrolls.
	var bounds := Rect2()
	for i: int in _segments.size():
		var ends := Rect2(_segments[i]["from"], Vector2.ZERO).expand(_segments[i]["to"])
		bounds = ends if i == 0 else bounds.merge(ends)
	RenderingServer.canvas_item_set_custom_rect(get_canvas_item(), true, bounds.grow(step_side))
	# Idle lines first so highlighted ones are drawn on top.
	for style: int in [Style.IDLE, Style.REACHABLE, Style.TRAVELLED]:
		for segment: Dictionary in _segments:
			if segment["style"] != style:
				continue
			var color: Color = [idle_color, reachable_color, travelled_color][style]
			var from: Vector2 = segment["from"]
			var to: Vector2 = segment["to"]
			var steps: int = maxi(int(from.distance_to(to) / step_gap), 1)
			for i: int in steps + 1:
				var at: Vector2 = (from.lerp(to, float(i) / steps) / PIXEL).round() * PIXEL
				draw_rect(Rect2(at - Vector2.ONE * step_side * 0.5, Vector2.ONE * step_side), color)
