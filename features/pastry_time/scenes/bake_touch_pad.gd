class_name BakeTouchPad
extends Control
## A round pad worked by one finger (SDD 14, "Phone"): the base of the Fire and Stir pads. It reads the touch events
## itself, by finger index, so both pads can be worked at once (a Button only follows the first finger): a finger that
## starts on the pad belongs to it until it is lifted, wherever it goes. It takes no mouse events, so a touch's
## emulated mouse never counts twice. Hidden or paused, it lets go of its finger (the release would be lost).

## A finger came down on the pad at [param at] (the pad's own coordinates).
signal finger_pressed(at: Vector2)
signal finger_released()

## A finger that comes down this far out still takes the pad, as a multiple of its radius: a thumb lands roughly.
@export_range(1.0, 1.5, 0.01) var grab_ratio: float = 1.12

## A finger is on the pad. Kept apart from its index, which can be any number: iOS Safari's touch identifiers are
## huge and reach the game's 32 bits as negative ones.
var _has_finger: bool = false
var _finger: int = 0
## The finger's last position, in the pad's own coordinates.
var _at := Vector2.ZERO
var _batch := PixelBatch.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func is_held() -> bool:
	return _has_finger


## The finger's last position in the viewport's coordinates.
func finger_position() -> Vector2:
	return get_global_transform() * _at


## The middle of the pad in the viewport's coordinates.
func centre() -> Vector2:
	return get_global_transform() * (size * 0.5)


func radius() -> float:
	return minf(size.x, size.y) * 0.5


## Lets go of the finger.
func drop() -> void:
	if not _has_finger:
		return
	_has_finger = false
	finger_released.emit()
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT \
			or (what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree()):
		drop()


func _input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	if touch != null:
		if not touch.pressed:
			if _has_finger and touch.index == _finger:
				drop()
		elif not _has_finger and is_visible_in_tree():
			var local: Vector2 = get_global_transform().affine_inverse() * touch.position
			if local.distance_to(size * 0.5) <= radius() * grab_ratio:
				_has_finger = true
				_finger = touch.index
				_at = local
				queue_redraw()
				finger_pressed.emit(local)
		return
	var drag := event as InputEventScreenDrag
	if drag != null and _has_finger and drag.index == _finger:
		_at = get_global_transform().affine_inverse() * drag.position
		queue_redraw()


## The round face and rim in the browns of the UI set; the pads add their drawing to the same batch.
func _add_face() -> void:
	var middle: Vector2 = size * 0.5
	var r: float = PixelBatch.snap(radius())
	var px: float = PixelBatch.PIXEL
	_batch.add_ring(middle, Vector2(r, r), px * 4.0, PixelBatch.colour("Neutral dark"))
	_batch.add_ring(middle, Vector2(r - px, r - px), px * 2.0, PixelBatch.colour("Bakery warm light" if is_held() else "Bakery warm base"))
	_batch.add_disc(middle, r - px * 4.0, PixelBatch.colour("Bakery warm shadow" if is_held() else "Bakery warm dark", 0.9))
