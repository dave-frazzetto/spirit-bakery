class_name RowSlide
extends Node
## Makes room on the spell book's recipe page for a recipe that belongs between two others (ADR
## the-spell-book-lists-recipes-by-selling-price-sorted-in-the-view): [method fade_out] fades the row a full page no
## longer holds, [method slide_from] moves the rows from where they were drawn to where the page now lays them out. The
## slide is drawn only (offset transforms), so the container's layout is never touched and a row can unfurl right after.
## Pure presentation: which rows, and when, is the [PlanningPanel]'s. Everything is tunable here.

## Emitted when the running step ends: true when it played to its end, false when [method stop] cut it short (so
## whoever awaits it always resumes).
signal step_ended(completed: bool)

## Seconds the page is shown as it was before anything moves.
@export_range(0.0, 2.0, 0.05) var hold_time: float = 0.25
## Seconds the row that moves to the next page takes to fade out.
@export_range(0.0, 2.0, 0.05) var fade_time: float = 0.3
## Seconds the rows take to slide apart.
@export_range(0.0, 2.0, 0.05) var slide_time: float = 0.45
@export var slide_trans: Tween.TransitionType = Tween.TRANS_CUBIC
@export var slide_ease: Tween.EaseType = Tween.EASE_IN_OUT

var _tween: Tween = null
## The rows sliding -> the height each was drawn at before the page changed.
var _from: Dictionary[RecipeRow, float] = {}


func is_playing() -> bool:
	return _tween != null


## Holds the page still for [member hold_time], then fades [param leaving] out in place (null: only holds). Await
## [signal step_ended]; the caller hides the row and gives it its presence back.
func fade_out(leaving: RecipeRow) -> void:
	stop()
	_tween = create_tween()
	_tween.tween_interval(hold_time)
	if leaving != null:
		_tween.tween_property(leaving, "presence", 0.0, fade_time).from(1.0)
	_tween.tween_callback(_end.bind(true))


## Slides every row of [param from] (row -> its old y in the page) to its place in the page as laid out now. The rows are
## drawn at their old places at once, so call it in the frame the layout changed. Await [signal step_ended].
func slide_from(from: Dictionary[RecipeRow, float]) -> void:
	stop()
	_from = from.duplicate()
	_move(0.0)
	_tween = create_tween()
	_tween.tween_method(_move, 0.0, 1.0, slide_time).set_trans(slide_trans).set_ease(slide_ease)
	_tween.tween_callback(_end.bind(true))


## Cuts the running step short: the rows are drawn where the page lays them out.
func stop() -> void:
	if is_playing():
		_end(false)


func _end(completed: bool) -> void:
	_tween.kill()
	_tween = null
	for row: RecipeRow in _from:
		row.offset_transform_position = Vector2.ZERO
		row.offset_transform_enabled = false
	_from.clear()
	step_ended.emit(completed)


func _move(progress: float) -> void:
	for row: RecipeRow in _from:
		row.offset_transform_enabled = true
		row.offset_transform_position = Vector2(0.0, (_from[row] - row.position.y) * (1.0 - progress))
