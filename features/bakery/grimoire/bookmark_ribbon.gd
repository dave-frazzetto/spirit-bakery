@tool
class_name BookmarkRibbon
extends PanelContainer
## A cloth bookmark ribbon behind its child (a label): a band in hard pixels that comes out of the book, with a
## swallowtail at its end (PRD spell-book-planning FR-3). The room round the child is the theme's GrimoireRibbon.

## The palette ramp of the cloth.
@export var ramp: String = "Parasite red":
	set(value):
		ramp = value
		queue_redraw()
## Depth of the swallowtail, in pixels.
@export_range(0.0, 40.0, 4.0) var notch_depth: float = 12.0:
	set(value):
		notch_depth = value
		queue_redraw()

var _batch := PixelBatch.new()


func _draw() -> void:
	var px: float = PixelBatch.PIXEL
	_add_band(0.0, PixelBatch.colour("Neutral dark"))
	_add_band(px, PixelBatch.colour(ramp + " shadow"))
	var inner: float = size.x - px * 2.0
	_batch.add_rect(Rect2(0.0, px, inner, px), PixelBatch.colour(ramp + " base"))
	_batch.add_rect(Rect2(0.0, size.y - px * 2.0, inner, px), PixelBatch.colour(ramp + " dark"))
	_batch.draw_on(self)


func _add_band(inset: float, color: Color) -> void:
	var right: float = size.x - inset * 2.0
	_batch.add_polygon(PackedVector2Array([Vector2(0.0, inset), Vector2(right, inset),
			Vector2(right - notch_depth, size.y * 0.5), Vector2(right, size.y - inset), Vector2(0.0, size.y - inset)]), color)
