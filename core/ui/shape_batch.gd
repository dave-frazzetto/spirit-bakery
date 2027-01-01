@tool
class_name ShapeBatch
extends RefCounted
## Collects flat shapes that change every frame and hands them over as one draw: each draw_circle, draw_arc or
## draw_colored_polygon is a draw call with a buffer of its own, which is slow in the web build. Shapes lie over each
## other in the order they were added. Call the add_* methods in `_draw`, then [method draw_on].
##
## Use one batch for filled shapes ([method add_disc], [method add_fan], [method add_line]) and another for bubbles
## ([method add_bubble]): a bubble shares its points between triangles, the others do not.

## As draw_arc's own antialiasing: a line up to twice this wide is solid over half its width and fades out over this many
## pixels on either side.
const FEATHER := 1.25
## Corners of a disc (as draw_circle), of a bubble's ring (as draw_arc with 20 points) and of its highlight.
const DISC_CORNERS := 64
const RING_CORNERS := 19
const DOT_CORNERS := 16
## Points of one bubble: its ring is four loops (faded, full, full, faded), then its fill and its highlight.
const BUBBLE_POINTS := RING_CORNERS * 5 + DOT_CORNERS
## Indices of one bubble: three for each triangle of the fill, of the three bands between the loops and of the highlight.
const BUBBLE_INDICES := (RING_CORNERS - 2) * 3 + RING_CORNERS * 3 * 6 + (DOT_CORNERS - 2) * 3

static var _disc: PackedVector2Array = fan(circle(DISC_CORNERS))
static var _square: PackedVector2Array = fan([Vector2(0, -0.5), Vector2(1, -0.5), Vector2(1, 0.5), Vector2(0, 0.5)])
static var _ring: PackedVector2Array = circle(RING_CORNERS)
static var _dot: PackedVector2Array = circle(DOT_CORNERS)
## The triangles of many bubbles in a row, shared by every batch; it grows when more are drawn.
static var _bubble_indices := PackedInt32Array()

var _points := PackedVector2Array()
var _colors := PackedColorArray()
var _bubbles: int = 0


## The corners of a circle of radius 1.
static func circle(corners: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in corners:
		out.append(Vector2.from_angle(TAU * i / corners))
	return out


## The triangles of a convex outline, for [method add_fan]; make them once and keep them.
static func fan(outline: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in range(1, outline.size() - 1):
		out.append_array([outline[0], outline[i], outline[i + 1]])
	return out


## The triangles [param shape] ([method fan]), stretched by [param size] and moved to [param at].
func add_fan(shape: PackedVector2Array, at: Vector2, size: Vector2, color: Color) -> void:
	_add(Transform2D(Vector2(size.x, 0.0), Vector2(0.0, size.y), at) * shape, color)


func add_disc(at: Vector2, radius: float, color: Color) -> void:
	add_fan(_disc, at, Vector2(radius, radius), color)


func add_line(from: Vector2, to: Vector2, color: Color, width: float) -> void:
	var along: Vector2 = to - from
	_add(Transform2D(along, along.orthogonal().normalized() * width, from) * _square, color)


## A bubble: a see-through disc in [param fill], an antialiased ring [param width] (up to 2.5) wide and a small highlight.
func add_bubble(at: Vector2, radius: float, width: float, fill: Color, ring: Color, shine: Color) -> void:
	# The ring's corners stick out a little, so that its sides are as wide as asked.
	var corner: float = 1.0 / cos(PI / RING_CORNERS)
	var half: float = width * 0.25
	var clear := Color(ring, 0.0)
	_add_loop(_ring, at, radius + (half + FEATHER) * corner, clear)
	_add_loop(_ring, at, radius + half * corner, ring)
	_add_loop(_ring, at, radius - half * corner, ring)
	_add_loop(_ring, at, maxf(radius - (half + FEATHER) * corner, 0.0), clear)
	_add_loop(_ring, at, radius, fill)
	_add_loop(_dot, at - Vector2(radius, radius) * 0.35, maxf(radius * 0.22, 1.0), shine)
	_bubbles += 1


## Draws what was added on [param item] and empties the batch.
func draw_on(item: CanvasItem) -> void:
	if _points.is_empty():
		return
	RenderingServer.canvas_item_add_triangle_array(item.get_canvas_item(), _indices(), _points, _colors)
	_points.clear()
	_colors.clear()
	_bubbles = 0


func _add_loop(loop: PackedVector2Array, at: Vector2, radius: float, color: Color) -> void:
	_add(Transform2D(Vector2(radius, 0.0), Vector2(0.0, radius), at) * loop, color)


func _add(points: PackedVector2Array, color: Color) -> void:
	var colors := PackedColorArray()
	colors.resize(points.size())
	colors.fill(color)
	_points.append_array(points)
	_colors.append_array(colors)


## Empty for filled shapes: their points are triangles already.
func _indices() -> PackedInt32Array:
	if _bubbles == 0:
		return PackedInt32Array()
	while _bubble_indices.size() < _bubbles * BUBBLE_INDICES:
		_add_bubble_indices()
	return _bubble_indices.slice(0, _bubbles * BUBBLE_INDICES)


## Adds the triangles of one more bubble to the shared list, from the back to the front.
static func _add_bubble_indices() -> void:
	@warning_ignore("integer_division")
	var first: int = _bubble_indices.size() / BUBBLE_INDICES * BUBBLE_POINTS
	var fill: int = first + RING_CORNERS * 4
	for i: int in range(1, RING_CORNERS - 1):
		_bubble_indices.append_array([fill, fill + i, fill + i + 1])
	for loop: int in 3:
		var outer: int = first + RING_CORNERS * loop
		var inner: int = outer + RING_CORNERS
		for i: int in RING_CORNERS:
			var next: int = (i + 1) % RING_CORNERS
			_bubble_indices.append_array([outer + i, outer + next, inner + i, outer + next, inner + next, inner + i])
	var dot: int = fill + RING_CORNERS
	for i: int in range(1, DOT_CORNERS - 1):
		_bubble_indices.append_array([dot, dot + i, dot + i + 1])
