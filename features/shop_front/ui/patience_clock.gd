@tool
class_name PatienceClock
extends Control
## A bubble's patience clock (PRD cafe-and-popularity FR-17): a disc in hard pixels whose coloured slice shrinks clockwise as the
## patience runs out, going from calm to hurried colours. Once the bubble is resolved it shows a check (served) or a
## cross (failed) of the UI set instead. Presentation only.

enum Mark { CLOCK, CHECK, CROSS }

const TICK: Texture2D = preload("res://data/ui/ui_set/icons/tick.tres")
const CROSS: Texture2D = preload("res://data/ui/ui_set/icons/cross.tres")
## The slice shrinks in this many steps, so the clock is drawn again only then.
const STEPS := 48

## Share of the patience left, 1 full to 0 expired.
@export_range(0.0, 1.0, 0.01) var ratio: float = 1.0:
	set(value):
		var before: int = _step()
		ratio = clampf(value, 0.0, 1.0)
		if _step() != before:
			queue_redraw()
@export var mark: Mark = Mark.CLOCK:
	set(value):
		if mark != value:
			mark = value
			queue_redraw()
## Palette colours of the slice while there is time, when it runs short and at the end.
@export var calm_colour: String = "Green base"
@export var hurry_colour: String = "Moonlight yellow base"
@export var late_colour: String = "Parasite red base"
## Below this share of patience the slice turns from calm to hurry, then to late at half of it.
@export_range(0.0, 1.0, 0.01) var hurry_from: float = 0.5

var _batch := PixelBatch.new()


## The palette name of the slice's colour now.
func slice_colour() -> String:
	if ratio >= hurry_from:
		return calm_colour
	return hurry_colour if ratio >= hurry_from * 0.5 else late_colour


func _step() -> int:
	return ceili(ratio * STEPS)


func _draw() -> void:
	if mark != Mark.CLOCK:
		var icon: Texture2D = TICK if mark == Mark.CHECK else CROSS
		draw_texture(icon, ((size - icon.get_size()) * 0.5).floor())
		return
	var px: float = PixelBatch.PIXEL
	var centre: Vector2 = size * 0.5
	var radius: float = floorf(minf(size.x, size.y) * 0.5 / px * 2.0) * px * 0.5
	_batch.add_disc(centre, radius, PixelBatch.colour("Neutral dark"))
	_batch.add_disc(centre, radius - px, PixelBatch.colour("Neutral shadow"))
	_batch.add_pie(centre, radius - px, -PI * 0.5, -PI * 0.5 + TAU * _step() / STEPS, PixelBatch.colour(slice_colour()))
	_batch.draw_on(self)
