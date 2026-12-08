class_name WorldObi
extends Node3D
## Obi, the witch's companion: walks the witch's trail a little behind her. He moves
## only when she does (the world never moves by itself) and has no collision.

@export_range(0.3, 5.0, 0.1) var follow_distance: float = 1.3
@export_range(0.5, 20.0, 0.1) var speed: float = 6.5
## Where Obi stands relative to the witch when she arrives in a room.
@export var arrival_offset: Vector3 = Vector3(-1.0, 0.0, 0.7)

var target: Node3D
## False while a fight holds Obi in its line-up: he stays where he was put.
var following: bool = true

var _trail: Array[Vector3] = []

@onready var _visual: PlaceholderBillboard = $Visual


func _physics_process(delta: float) -> void:
	if target == null or not following:
		return
	var goal: Vector3 = target.global_position
	if _trail.is_empty() or _trail.back().distance_to(goal) > 0.2:
		_trail.append(goal)
		if _trail.size() > 300:
			_trail.pop_front()
	if global_position.distance_to(goal) <= follow_distance:
		return
	while _trail.size() > 1 and global_position.distance_to(_trail[0]) < 0.15:
		_trail.pop_front()
	var step_to: Vector3 = _trail[0]
	global_position = global_position.move_toward(step_to, speed * delta)


## Puts Obi next to [param witch_position] and forgets the trail.
func place_near(witch_position: Vector3) -> void:
	global_position = witch_position + arrival_offset
	_trail.clear()


## Follows the witch again from where he stands (after a fight), forgetting the old trail.
func resume_following() -> void:
	_trail.clear()
	following = true


func get_visual() -> PlaceholderBillboard:
	return _visual
