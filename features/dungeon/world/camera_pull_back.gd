@tool
class_name CameraPullBack
extends Node3D
## Stands in the middle of a large place: the exploring camera moves back as the witch walks towards it and comes closer
## again as she leaves. How far depends only on where she stands, so it is as smooth as her walk. Fights have their own
## camera.

## How many metres farther back the camera stands, and the same in touch mode, where it starts closer.
@export_range(0.0, 30.0, 0.5, "suffix:m") var distance: float = 7.0
@export_range(0.0, 30.0, 0.5, "suffix:m") var touch_distance: float = 5.0
## How far from here the camera begins to move, and from where on it stands all the way back.
@export_range(0.0, 60.0, 0.5, "suffix:m") var begins_at: float = 16.0
@export_range(0.0, 60.0, 0.5, "suffix:m") var full_at: float = 8.0


## The metres to add for a witch at [param feet].
func get_extra(feet: Vector3, touch: bool) -> float:
	var away: float = Vector2(feet.x - global_position.x, feet.z - global_position.z).length()
	return amount(away, begins_at, full_at) * (touch_distance if touch else distance)


## The share, 0 to 1, at [param away] metres from the middle.
static func amount(away: float, begins: float, full: float) -> float:
	if begins <= full:
		return 1.0 if away <= full else 0.0
	return smoothstep(0.0, 1.0, clampf((begins - away) / (begins - full), 0.0, 1.0))
