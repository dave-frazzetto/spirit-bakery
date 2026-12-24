class_name Shopper
extends Node3D
## A spirit of the shop front (a cafe guest): a placeholder billboard in the customer's colour
## that walks a path of points on the ground. It has no collision and no rules; the shop front tells it where to go
## and when to leave.

## The last point of the path was reached.
signal arrived

## Walking speed in metres per second (scaled by [member speed_scale]).
@export_range(0.5, 20.0, 0.1) var walk_speed: float = 3.2
## Seconds of the fade in when it appears and the fade out when it leaves.
@export_range(0.0, 2.0, 0.05) var fade_seconds: float = 0.3
## Seconds of a head shake (nothing the witch holds is what it asked for).
@export_range(0.0, 2.0, 0.05) var shake_seconds: float = 0.5
## Radians the body sways each way while shaking its head.
@export_range(0.0, 1.0, 0.01) var shake_tilt: float = 0.18

## Walking speed multiplier.
var speed_scale: float = 1.0

var _path: Array[Vector3] = []
var _bob_time: float = 0.0

@onready var _visual: PlaceholderBillboard = $Visual


var _name: String = ""
var _color: Color = Color.WHITE


func _ready() -> void:
	_apply_look()


## Shows [param customer_name] in [param color] (before or after it enters the tree).
func setup(customer_name: String, color: Color) -> void:
	_name = customer_name
	_color = color
	if is_node_ready():
		_apply_look()


func _apply_look() -> void:
	if _name.is_empty():
		return
	_visual.color = _color
	_visual.label_text = _name


## Fades in where it stands.
func appear() -> void:
	scale = Vector3.ONE * 0.01
	if fade_seconds <= 0.0:
		scale = Vector3.ONE
		return
	create_tween().tween_property(self, ^"scale", Vector3.ONE, fade_seconds) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Shakes its head: a few quick sideways sways of the body ("that's not mine").
func shake_head() -> void:
	if shake_seconds <= 0.0:
		return
	var tween: Tween = create_tween()
	var step: float = shake_seconds / 5.0
	for side: float in [1.0, -1.0, 1.0, -1.0]:
		tween.tween_property(_visual, ^"tilt", side * shake_tilt, step)
	tween.tween_property(_visual, ^"tilt", 0.0, step)


## Walks through [param points] in order (replaces any path it was on).
func walk(points: Array[Vector3]) -> void:
	_path = points.duplicate()


func is_walking() -> bool:
	return not _path.is_empty()


## The next point it walks to (its own position when standing).
func next_point() -> Vector3:
	return _path[0] if not _path.is_empty() else global_position


## Points of the path not reached yet.
func points_left() -> int:
	return _path.size()


## The last point it is walking to (its own position when standing).
func destination() -> Vector3:
	return _path.back() if not _path.is_empty() else global_position


## Top of the billboard plus [param above] metres (speech bubbles hang there).
func top(above: float = 0.0) -> Vector3:
	return _visual.get_top_global(above)


## Jumps to the end of its path at once and reports [signal arrived] (tests skip the walk with it).
func finish_walk() -> void:
	if _path.is_empty():
		return
	var to: Vector3 = _path.back()
	global_position = Vector3(to.x, global_position.y, to.z)
	_path.clear()
	_visual.position.y = 0.0
	arrived.emit()


## Shrinks away and frees itself.
func vanish() -> void:
	_path.clear()
	if fade_seconds <= 0.0 or not is_inside_tree():
		queue_free()
		return
	var tween: Tween = create_tween()
	tween.tween_property(self, ^"scale", Vector3.ONE * 0.01, fade_seconds / maxf(speed_scale, 0.01))
	tween.tween_callback(queue_free)


func _process(delta: float) -> void:
	if _path.is_empty():
		_visual.position.y = 0.0
		return
	var step: float = walk_speed * speed_scale * delta
	var to: Vector3 = _path[0]
	var flat := Vector3(to.x, global_position.y, to.z)
	global_position = global_position.move_toward(flat, step)
	# A little hop while walking, so a spirit reads as moving.
	_bob_time += delta * speed_scale
	_visual.position.y = absf(sin(_bob_time * 9.0)) * 0.08
	if global_position.distance_to(flat) < 0.02:
		_path.pop_front()
		if _path.is_empty():
			_visual.position.y = 0.0
			arrived.emit()
