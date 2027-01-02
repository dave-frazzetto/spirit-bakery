@tool
class_name GhostHand
extends Control
## The pointing hand of the espresso onboarding demo ([EspressoTour]): drawn in code, its index
## fingertip is the point it acts on. [method tap] plays a press (the hand dips, a ring spreads from the fingertip);
## [member held] keeps it pressed for a drag or a hold. Ignores the mouse. Presentation only.

## Pressed down (holding a drag or the carton).
@export var held: bool = false:
	set(value):
		held = value
		queue_redraw()

@export_group("Look")
## Opaque: its shapes overlap, so a see-through hand would show every seam.
@export var fill_colour: String = "Witch white light"
@export var outline_colour: String = "Neutral dark"
@export var ring_colour: String = "Moonlight yellow light"
## Fingertip as a share of the hand's size.
@export var tip: Vector2 = Vector2(0.36, 0.03)
## Seconds of one tap.
@export_range(0.05, 1.0, 0.01) var tap_seconds: float = 0.3

## The press ring, 0 none to 1 fully spread.
var _ring: float = 0.0
var _batch := PixelBatch.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## The fingertip in the hand's own coordinates.
func tip_offset() -> Vector2:
	return size * tip


## Puts the fingertip on [param at] (global).
func point_at(at: Vector2) -> void:
	global_position = at - tip_offset()


## One press: the hand dips and a ring spreads from the fingertip. Await it to wait for the tap.
func tap() -> void:
	held = true
	_ring = 0.0
	var tween: Tween = create_tween()
	tween.tween_method(_set_ring, 0.0, 1.0, tap_seconds)
	tween.tween_callback(func() -> void: held = false)
	tween.tween_method(_set_ring, 1.0, 0.0, 0.01)
	await tween.finished


func _set_ring(value: float) -> void:
	_ring = value
	queue_redraw()


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	var dip: Vector2 = Vector2(0, h * 0.05) if held else Vector2.ZERO
	var t: Vector2 = tip_offset()
	if _ring > 0.0:
		var wave: float = 8.0 + _ring * w * 0.45
		_batch.add_ring(t, Vector2(wave, wave), PixelBatch.PIXEL, PixelBatch.colour(ring_colour))
	var finger_w: float = w * 0.2
	# Index finger, straight up to the fingertip.
	var finger := Rect2(Vector2(t.x - finger_w * 0.5, t.y), Vector2(finger_w, h * 0.5))
	finger.position += dip
	# Folded fingers and palm.
	var palm := Rect2(Vector2(w * 0.2, h * 0.42), Vector2(w * 0.72, h * 0.5))
	palm.position += dip
	var knuckles: Array[Vector2] = [Vector2(w * 0.55, h * 0.46), Vector2(w * 0.7, h * 0.48), Vector2(w * 0.84, h * 0.52)]
	var thumb: PackedVector2Array = PackedVector2Array([Vector2(w * 0.22, h * 0.55), Vector2(w * 0.04, h * 0.48),
			Vector2(w * 0.0, h * 0.56), Vector2(w * 0.2, h * 0.75)])
	for i: int in thumb.size():
		thumb[i] += dip
	var line: float = PixelBatch.PIXEL
	# Outlines first (a slightly bigger dark shape), then the pale hand on top.
	_shape(finger, palm, knuckles, thumb, dip, finger_w, line, PixelBatch.colour(outline_colour))
	_shape(finger, palm, knuckles, thumb, dip, finger_w, 0.0, PixelBatch.colour(fill_colour))
	_batch.draw_on(self)


func _shape(finger: Rect2, palm: Rect2, knuckles: Array[Vector2], thumb: PackedVector2Array, dip: Vector2,
		finger_w: float, grow: float, color: Color) -> void:
	var r: float = finger_w * 0.5 + grow
	_batch.add_disc(finger.position + Vector2(finger_w * 0.5, r - grow), r, color)
	_batch.add_rect(Rect2(finger.position + Vector2(-grow, r - grow), finger.size + Vector2(grow * 2.0, 0)), color)
	for k: Vector2 in knuckles:
		_batch.add_disc(k + dip, finger_w * 0.5 + grow, color)
	var palm_g: Rect2 = palm.grow(grow)
	_batch.add_rect(Rect2(palm_g.position, palm_g.size - Vector2(0, palm_g.size.y * 0.2)), color)
	_batch.add_disc(palm_g.get_center() + Vector2(0, palm_g.size.y * 0.1), palm_g.size.x * 0.5, color)
	if grow > 0.0:
		var c: Vector2 = Vector2.ZERO
		for p: Vector2 in thumb:
			c += p / float(thumb.size())
		var grown := PackedVector2Array()
		for p: Vector2 in thumb:
			grown.append(p + (p - c).normalized() * grow)
		_batch.add_polygon(grown, color)
	else:
		_batch.add_polygon(thumb, color)
