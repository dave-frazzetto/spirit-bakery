class_name KitchenDoor
extends Node3D
## The shop front's door back to the kitchen: a placeholder door in the back wall. The witch uses it with the
## interact action when she stands within [member reach]; the shop front decides what using it means.

## Ground distance (metres, from the door's foot) within which the witch can use the door.
@export_range(0.5, 6.0, 0.1) var reach: float = 2.0


## True when [param body] stands close enough to use the door.
func is_in_reach(body: Node3D) -> bool:
	if body == null:
		return false
	var a := Vector2(global_position.x, global_position.z)
	var b := Vector2(body.global_position.x, body.global_position.z)
	return a.distance_to(b) <= reach
