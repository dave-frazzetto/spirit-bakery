class_name PauseButton
extends Button
## The one pause button of the game (ADR one-pause-button-at-one-place-top-right): always this size, always this far from the top
## right corner, in every scene that has the game menu. [GameMenu] owns the only instance; no scene places its own.
## Nothing else may stand under it: what belongs in the top right corner ends at [constant NEIGHBOUR_RIGHT] and, to line up with it,
## spans [constant TOP] to [constant TOP] + [constant SIZE].y (tests/integration/test_pause_button.gd checks the scenes).
## In touch mode its tap area grows to [member TouchSettings.hud_tap_min_size]; the drawing stays as it is.

const SIZE := Vector2(80, 72)
## Distance of its top edge from the top of the screen and of its right edge from the right one.
const TOP := 24.0
const RIGHT := 36.0
## The right offset (from the right edge, as in `offset_right`) of whatever stands beside it.
const NEIGHBOUR_RIGHT := -144.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	offset_left = -RIGHT - SIZE.x
	offset_right = -RIGHT
	offset_top = TOP
	offset_bottom = TOP + SIZE.y


func _has_point(point: Vector2) -> bool:
	return tap_rect().has_point(point)


## Where a press counts, in its own coordinates.
func tap_rect() -> Rect2:
	var rect := Rect2(Vector2.ZERO, size)
	if not InputMode.is_touch():
		return rect
	var extra: Vector2 = (TouchSettings.get_default().hud_tap_min_size - size).max(Vector2.ZERO) * 0.5
	return rect.grow_individual(extra.x, extra.y, extra.x, extra.y)
