class_name CardFill
extends RefCounted
## Draws a card body: a rounded rectangle in one colour, or two solid halves side by side with a
## hard edge in the middle (PRD new-moonlight-meter FR-19). Call it from a [CanvasItem]'s draw, then draw the border on top.

## Steps per rounded corner.
const CORNER_STEPS := 6


## Fills [param rect] on [param item] with [param colors] (one, or two: left half and right half), corners of
## [param radius].
static func draw(item: CanvasItem, rect: Rect2, colors: Array[Color], radius: float) -> void:
	if colors.is_empty() or rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var r: float = minf(radius, minf(rect.size.x, rect.size.y) * 0.5)
	if colors.size() == 1:
		var box := StyleBoxFlat.new()
		box.bg_color = colors[0]
		box.set_corner_radius_all(int(r))
		item.draw_style_box(box, rect)
		return
	# Vertical strips at sample x positions: the corner arcs and the middle edge.
	var w: float = rect.size.x
	var xs: Array[float] = []
	for i: int in CORNER_STEPS + 1:
		xs.append(r * float(i) / CORNER_STEPS)
		xs.append(w - r * float(i) / CORNER_STEPS)
	xs.append(w * 0.5)
	xs.sort()
	for i: int in xs.size() - 1:
		var x0: float = xs[i]
		var x1: float = xs[i + 1]
		if x1 - x0 < 0.01:
			continue
		var inset0: float = _corner_inset(x0, w, r)
		var inset1: float = _corner_inset(x1, w, r)
		var color: Color = colors[0] if (x0 + x1) * 0.5 < w * 0.5 else colors[1]
		var points := PackedVector2Array([
			rect.position + Vector2(x0, inset0), rect.position + Vector2(x1, inset1),
			rect.position + Vector2(x1, rect.size.y - inset1), rect.position + Vector2(x0, rect.size.y - inset0)])
		item.draw_colored_polygon(points, color)


## How far the rounded edge sits from the top (and the bottom) at [param x].
static func _corner_inset(x: float, w: float, r: float) -> float:
	var d: float = 0.0
	if x < r:
		d = r - x
	elif x > w - r:
		d = x - (w - r)
	else:
		return 0.0
	return r - sqrt(maxf(r * r - d * d, 0.0))
