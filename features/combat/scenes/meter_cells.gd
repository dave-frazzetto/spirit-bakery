class_name MeterCells
extends RefCounted
## Draws the upright bar of a fight's meter ([MoonlightMeter], [FearMeter]) in hard pixels: one cell per unit from the bottom
## up, a dark one where it is empty. Levels may lie between two units while a tween runs.

## One drawn pixel of the UI set.
const PIXEL := 4.0
## More units than this are drawn as one cell.
const MAX_CELLS := 20

var canvas: CanvasItem
var size: Vector2
var units: int


func _init(on: CanvasItem, bar_size: Vector2, unit_count: int) -> void:
	canvas = on
	size = (bar_size / PIXEL).floor() * PIXEL
	units = maxi(1, unit_count)


## The height (from the top) of level [param value], on whole drawn pixels.
func y_of(value: float) -> float:
	return size.y - roundf(clampf(value / units, 0.0, 1.0) * size.y / PIXEL) * PIXEL


## The cells between two levels; a cell that is covered whole gets a light upper left and a [param dark] lower right edge.
func fill(from: float, to: float, base: Color, light: Color = Color.TRANSPARENT, dark: Color = Color.TRANSPARENT) -> void:
	for cell: Rect2 in cells(from, to):
		canvas.draw_rect(cell, base)
		if light.a > 0.0 and cell.size.y >= 4.0 * PIXEL:
			canvas.draw_rect(Rect2(cell.position, Vector2(cell.size.x, PIXEL)), light)
			canvas.draw_rect(Rect2(cell.position, Vector2(PIXEL, cell.size.y - PIXEL)), light)
		if dark.a > 0.0 and cell.size.y >= 4.0 * PIXEL:
			canvas.draw_rect(Rect2(cell.position.x, cell.end.y - PIXEL, cell.size.x, PIXEL), dark)
			canvas.draw_rect(Rect2(cell.end.x - PIXEL, cell.position.y + PIXEL, PIXEL, cell.size.y - 2.0 * PIXEL), dark)


## Stripes over the cells between two levels: what a held card would lock.
func stripe(from: float, to: float, color: Color) -> void:
	for cell: Rect2 in cells(from, to):
		var y: float = cell.position.y
		while y < cell.end.y:
			canvas.draw_rect(Rect2(cell.position.x, y, cell.size.x, minf(PIXEL, cell.end.y - y)), color)
			y += 2.0 * PIXEL


## A frame of one drawn pixel round each cell between two levels.
func frame(from: float, to: float, color: Color) -> void:
	for cell: Rect2 in cells(from, to):
		canvas.draw_rect(cell.grow(-PIXEL * 0.5), color, false, PIXEL)


## A line across the bar at level [param value], a little wider than it.
func line(value: float, color: Color) -> void:
	canvas.draw_rect(Rect2(-PIXEL, clampf(y_of(value) - PIXEL, 0.0, size.y - PIXEL), size.x + 2.0 * PIXEL, PIXEL), color)


## The parts of the cells that lie between two levels (one drawn pixel stays clear between cells).
func cells(from: float, to: float) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var step: float = 1.0 if units <= MAX_CELLS else float(units)
	var bottom: float = 0.0
	while bottom < units:
		var low: float = maxf(from, bottom)
		var high: float = minf(to, bottom + step)
		if high > low:
			var top_y: float = y_of(high) + (PIXEL if high >= bottom + step and bottom + step < units else 0.0)
			if y_of(low) > top_y:
				out.append(Rect2(0.0, top_y, size.x, y_of(low) - top_y))
		bottom += step
	return out
