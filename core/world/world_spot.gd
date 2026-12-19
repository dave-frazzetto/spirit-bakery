class_name WorldSpot
extends Marker3D
## A place of a walkable room where the witch interacts (the shop sign, the counter tray, the bakery's cauldron and pantry):
## she uses it with the interact action when she stands within [member reach]; the room's host decides what using it means.

## Ground distance (metres) within which the witch can use the spot.
@export_range(0.5, 6.0, 0.1) var reach: float = 1.6
## Metres above the spot where the floating interaction prompt hangs.
@export_range(0.0, 5.0, 0.05) var prompt_height: float = 2.0


## Ground distance from [param body] to the spot.
func ground_distance(body: Node3D) -> float:
	return Vector2(global_position.x, global_position.z).distance_to(Vector2(body.global_position.x,
			body.global_position.z))


## True when [param body] stands close enough to use the spot.
func is_in_reach(body: Node3D) -> bool:
	return body != null and ground_distance(body) <= reach


## Where the floating prompt hangs.
func prompt_position() -> Vector3:
	return global_position + Vector3.UP * prompt_height
