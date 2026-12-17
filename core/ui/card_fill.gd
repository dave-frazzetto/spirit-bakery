class_name CardFill
extends RefCounted
## Draws a card body: a rounded rectangle in one colour, or two colours blended left to right with a soft band in the
## middle (PRD new-moonlight-meter FR-19). Call it from a [CanvasItem]'s draw, then draw the border on top.

## Steps per rounded corner, and per side of the blend band.
const CORNER_STEPS := 6
const BLEND_STEPS := 8


## Fills [param rect] on [param item] with [param colors] (one or two), corners of [param radius]; [param blend] is the
## blend band's width as a share of the rect's width, centred.
static func draw(item: CanvasItem, rect: Rect2, colors: Array[Color], radius: float, blend: float = 0.4) -> void:
	if colors.is_empty() or rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var r: float = minf(radius, minf(rect.size.x, rect.size.y) * 0.5)
	if colors.size() == 1:
		var box := StyleBoxFlat.new()
		box.bg_color = colors[0]
		box.set_corner_radius_all(int(r))
		item.draw_style_box(box, rect)
		return
	# Vertical strips at sample x positions: the corner arcs and the blend band.
	var w: float = rect.size.x
	var xs: Array[float] = []
	for i: int in CORNER_STEPS + 1:
		xs.append(r * float(i) / CORNER_STEPS)
		xs.append(w - r * float(i) / CORNER_STEPS)
	var band_start: float = w * (0.5 - blend * 0.5)
	var band_end: float = w * (0.5 + blend * 0.5)
	for i: int in BLEND_STEPS + 1:
		xs.append(lerpf(band_start, band_end, float(i) / BLEND_STEPS))
	xs.sort()
	for i: int in xs.size() - 1:
		var x0: float = xs[i]
		var x1: float = xs[i + 1]
		if x1 - x0 < 0.01:
			continue
		var inset0: float = _corner_inset(x0, w, r)
		var inset1: float = _corner_inset(x1, w, r)
		var c0: Color = _blend(colors, x0, band_start, band_end)
		var c1: Color = _blend(colors, x1, band_start, band_end)
		var points := PackedVector2Array([
			rect.position + Vector2(x0, inset0), rect.position + Vector2(x1, inset1),
			rect.position + Vector2(x1, rect.size.y - inset1), rect.position + Vector2(x0, rect.size.y - inset0)])
		item.draw_polygon(points, PackedColorArray([c0, c1, c1, c0]))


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


static func _blend(colors: Array[Color], x: float, band_start: float, band_end: float) -> Color:
	if band_end - band_start < 0.01:
		return colors[0] if x < band_start else colors[1]
	var t: float = smoothstep(band_start, band_end, x)
	return colors[0].lerp(colors[1], t)
