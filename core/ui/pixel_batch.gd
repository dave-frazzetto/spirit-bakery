@tool
class_name PixelBatch
extends RefCounted
## Draws shapes in the hard pixels of the UI set ([code]core/ui/UI_SET.md[/code]): every shape is turned into squares of
## [constant PIXEL] screen pixels, and everything added is one draw call. For what moves or changes its size (clocks, stars,
## ribbons, gauges); a fixed drawing is a piece of the set instead. Call the add_* methods in `_draw`, then [method draw_on].
## Shapes lie over each other in the order they were added. Colours come from the palette by name: [method colour].

## Screen pixels per drawn pixel, as in the set.
const PIXEL := 4.0
## Theme type that holds the palette (written by UiSetBaker).
const PALETTE_TYPE := &"Palette"

var _points := PackedVector2Array()
var _colors := PackedColorArray()


## The palette colour called [param colour_name], e.g. "Bakery warm dark" (concept_art/color_palette/spirit-bakery.gpl).
static func colour(colour_name: String, alpha: float = 1.0) -> Color:
	var key: StringName = colour_name.to_lower().replace(" ", "_")
	var theme: Theme = ThemeDB.get_project_theme()
	if theme == null or not theme.has_color(key, PALETTE_TYPE):
		push_error("PixelBatch: no palette colour '%s'" % colour_name)
		return Color.MAGENTA
	return Color(theme.get_color(key, PALETTE_TYPE), alpha)


## [param value] on the pixel grid.
static func snap(value: float) -> float:
	return roundf(value / PIXEL) * PIXEL


func is_empty() -> bool:
	return _points.is_empty()


## The corners of the triangles added so far, three for each (read by tests).
func points() -> PackedVector2Array:
	return _points


func add_rect(rect: Rect2, color: Color) -> void:
	var from := Vector2(snap(rect.position.x), snap(rect.position.y))
	var to := Vector2(snap(rect.end.x), snap(rect.end.y))
	_quad(from.x, from.y, to.x, to.y, color)


## A frame [param pixels] wide just inside [param rect].
func add_frame(rect: Rect2, color: Color, pixels: int = 1) -> void:
	var w: float = pixels * PIXEL
	var from := Vector2(snap(rect.position.x), snap(rect.position.y))
	var to := Vector2(snap(rect.end.x), snap(rect.end.y))
	_quad(from.x, from.y, to.x, from.y + w, color)
	_quad(from.x, to.y - w, to.x, to.y, color)
	_quad(from.x, from.y + w, from.x + w, to.y - w, color)
	_quad(to.x - w, from.y + w, to.x, to.y - w, color)


func add_disc(at: Vector2, radius: float, color: Color) -> void:
	add_ellipse(at, Vector2(radius, radius), color)


func add_ellipse(at: Vector2, radii: Vector2, color: Color) -> void:
	add_ring(at, radii, maxf(radii.x, radii.y), color)


## A ring with the outer [param radii] and [param width] thick, inwards.
func add_ring(at: Vector2, radii: Vector2, width: float, color: Color) -> void:
	# The middle is a pixel's corner or its centre, or the two halves differ.
	at = (at / (PIXEL * 0.5)).round() * PIXEL * 0.5
	# The edge ends on the grid, or the outermost rows are a nub one or two pixels wide.
	var solid: bool = width >= maxf(radii.x, radii.y)
	radii = Vector2(snap(at.x + radii.x) - at.x, snap(at.y + radii.y) - at.y)
	var inner: Vector2 = Vector2.ZERO if solid else Vector2(radii.x - width, radii.y - width)
	for row: int in range(floori((at.y - radii.y) / PIXEL), ceili((at.y + radii.y) / PIXEL)):
		var dy: float = (row + 0.5) * PIXEL - at.y
		var outer_half: float = _half(dy, radii)
		if outer_half < 0.0:
			continue
		var hole: float = _half(dy, inner) if inner.x > 0.0 and inner.y > 0.0 else -1.0
		if hole < 0.0:
			_span(at.x - outer_half, at.x + outer_half, row, color)
		else:
			_span(at.x - outer_half, at.x - hole, row, color)
			_span(at.x + hole, at.x + outer_half, row, color)


## The part of a disc (or, with [param width], of a ring) from [param from] to [param to], in radians as draw_arc.
func add_pie(at: Vector2, radius: float, from: float, to: float, color: Color, width: float = 0.0) -> void:
	var sweep: float = to - from
	if sweep <= 0.0:
		return
	if sweep >= TAU:
		add_ring(at, Vector2(radius, radius), width if width > 0.0 else radius, color)
		return
	var inner: float = radius - width if width > 0.0 else 0.0
	var first: int = floori((at.x - radius) / PIXEL)
	var last: int = ceili((at.x + radius) / PIXEL)
	for row: int in range(floori((at.y - radius) / PIXEL), ceili((at.y + radius) / PIXEL)):
		var start: int = first
		var inside: bool = false
		for column: int in range(first, last + 1):
			var d := Vector2((column + 0.5) * PIXEL, (row + 0.5) * PIXEL) - at
			var far: float = d.length()
			var hit: bool = column < last and far <= radius and far >= inner and fposmod(d.angle() - from, TAU) <= sweep
			if hit and not inside:
				start = column
			elif inside and not hit:
				_quad(start * PIXEL, row * PIXEL, column * PIXEL, (row + 1) * PIXEL, color)
			inside = hit


func add_polygon(outline: PackedVector2Array, color: Color) -> void:
	var top: float = INF
	var bottom: float = -INF
	for point: Vector2 in outline:
		top = minf(top, point.y)
		bottom = maxf(bottom, point.y)
	for row: int in range(floori(top / PIXEL), ceili(bottom / PIXEL)):
		var y: float = (row + 0.5) * PIXEL
		var cuts: Array[float] = []
		for i: int in outline.size():
			var a: Vector2 = outline[i]
			var b: Vector2 = outline[(i + 1) % outline.size()]
			if (a.y <= y) != (b.y <= y):
				cuts.append(a.x + (b.x - a.x) * (y - a.y) / (b.y - a.y))
		cuts.sort()
		for i: int in range(0, cuts.size() - 1, 2):
			_span(cuts[i], cuts[i + 1], row, color)


## A line [param pixels] drawn pixels wide; with [param dash] it is so many pixels on, so many off.
func add_line(from: Vector2, to: Vector2, color: Color, pixels: int = 1, dash: int = 0) -> void:
	var a: Vector2 = from / PIXEL
	var b: Vector2 = to / PIXEL
	var flat: bool = absf(b.x - a.x) >= absf(b.y - a.y)
	if (flat and a.x > b.x) or (not flat and a.y > b.y):
		var swap: Vector2 = a
		a = b
		b = swap
	var first: int = floori(a.x if flat else a.y)
	var last: int = floori(b.x if flat else b.y)
	var length: float = maxf((b.x - a.x) if flat else (b.y - a.y), 0.001)
	var start: int = first
	var side: int = 0
	var open: bool = false
	for step: int in range(first, last + 2):
		var t: float = clampf((step + 0.5 - (a.x if flat else a.y)) / length, 0.0, 1.0)
		var now: int = floori((lerpf(a.y, b.y, t) if flat else lerpf(a.x, b.x, t)) - (pixels - 1) * 0.5)
		var on: bool = step <= last and (dash <= 0 or posmod(step - first, dash * 2) < dash)
		if open and (not on or now != side):
			if flat:
				_quad(start * PIXEL, side * PIXEL, step * PIXEL, (side + pixels) * PIXEL, color)
			else:
				_quad(side * PIXEL, start * PIXEL, (side + pixels) * PIXEL, step * PIXEL, color)
			open = false
		if on and not open:
			start = step
			side = now
			open = true


func add_polyline(path: PackedVector2Array, color: Color, pixels: int = 1) -> void:
	for i: int in path.size() - 1:
		add_line(path[i], path[i + 1], color, pixels)


## Draws what was added on [param item] and empties the batch.
func draw_on(item: CanvasItem) -> void:
	if _points.is_empty():
		return
	RenderingServer.canvas_item_add_triangle_array(item.get_canvas_item(), PackedInt32Array(), _points, _colors)
	_points.clear()
	_colors.clear()


## Draws what was added into [param image], one image pixel per drawn pixel, and empties the batch. For a drawing that only
## grows: each new piece costs the same however much is there already. Colours are laid down as they are, not blended.
func stamp_on(image: Image) -> void:
	for i: int in range(0, _points.size(), 6):
		var from := Vector2i((_points[i] / PIXEL).round())
		var to := Vector2i((_points[i + 2] / PIXEL).round())
		image.fill_rect(Rect2i(from, to - from), _colors[i])
	_points.clear()
	_colors.clear()


## Half the width of an ellipse [param dy] away from its middle; -1 outside it.
static func _half(dy: float, radii: Vector2) -> float:
	var t: float = dy / radii.y
	return radii.x * sqrt(1.0 - t * t) if absf(t) < 1.0 else -1.0


## The pixels of one row whose middle lies between two places.
func _span(from: float, to: float, row: int, color: Color) -> void:
	_quad(ceilf(from / PIXEL - 0.5) * PIXEL, row * PIXEL, ceilf(to / PIXEL - 0.5) * PIXEL, (row + 1) * PIXEL, color)


func _quad(left: float, top: float, right: float, bottom: float, color: Color) -> void:
	if right <= left or bottom <= top:
		return
	_points.append_array([Vector2(left, top), Vector2(right, top), Vector2(right, bottom), Vector2(left, top), Vector2(right, bottom), Vector2(left, bottom)])
	_colors.append_array([color, color, color, color, color, color])
