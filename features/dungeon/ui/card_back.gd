class_name CardBack
extends Control
## The back of a card, always drawn with pixels of one size ([constant LevelRevealSettings.PIXEL]): far away it is a smaller
## drawing, never this one shrunk, and while it turns over it is drawn with fewer columns. Redraws only on a change.

const NEAR: Texture2D = preload("res://assets/art/cards/card_back.png")
## The smaller drawings, one per cell of the size of [constant NEAR], the largest first.
const FAR: Texture2D = preload("res://assets/art/cards/card_back_far.png")
## How much narrower each smaller drawing is than the one before, in drawn pixels.
const FAR_STEP := 6

## Which drawing: 0 is [constant NEAR], then the cells of [constant FAR].
var _far: int = 0
## Columns drawn now; all of them unless the card is turning.
var _columns: int = NEAR.get_width()


## The size of the whole back on screen, near.
static func full_size() -> Vector2:
	return NEAR.get_size() * LevelRevealSettings.PIXEL


## The scale nearest to [param amount] (1 = near) that has a drawing of its own.
static func drawn_scale(amount: float) -> float:
	return 1.0 - float(_far_for(amount) * FAR_STEP) / NEAR.get_width()


static func _far_for(amount: float) -> int:
	return clampi(roundi((1.0 - amount) * NEAR.get_width() / FAR_STEP), 0, FAR.get_width() / NEAR.get_width())


## Shows the drawing for [param amount], which must be the scale this node is shown at (see [method drawn_scale]).
func set_far(amount: float) -> void:
	var far: int = _far_for(amount)
	if far != _far:
		_far = far
		queue_redraw()


## Turned away: [param amount] of its width shows (1 = lying flat), a whole pixel less on each side at a time.
func set_width(amount: float) -> void:
	var columns: int = roundi(NEAR.get_width() * 0.5 * amount) * 2
	if columns != _columns:
		_columns = columns
		queue_redraw()


func _draw() -> void:
	var cell: Vector2 = NEAR.get_size()
	# This node is shown smaller by drawn_scale: its pixels are larger here, to come out the same on screen.
	var pixel: float = LevelRevealSettings.PIXEL / (1.0 - _far * FAR_STEP / cell.x)
	var texture: Texture2D = NEAR if _far == 0 else FAR
	var left: float = 0.0 if _far == 0 else (_far - 1) * cell.x
	var top: float = (size.y - cell.y * pixel) * 0.5
	if _columns == int(cell.x):
		draw_texture_rect_region(texture, Rect2((size.x - cell.x * pixel) * 0.5, top, cell.x * pixel, cell.y * pixel),
				Rect2(left, 0.0, cell.x, cell.y))
		return
	for i: int in _columns:
		draw_texture_rect_region(texture, Rect2(size.x * 0.5 + (i - _columns * 0.5) * pixel, top, pixel, cell.y * pixel),
				Rect2(left + floorf((i + 0.5) * cell.x / _columns), 0.0, 1.0, cell.y))
