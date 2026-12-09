class_name CafeTable
extends Node3D
## A cafe table of the shop front (Open Cafe, PRD cafe-and-popularity FR-15): a table between two chairs. Each chair
## has a seat marker (a [Marker3D] child of [member seats_root]) where a guest sits; the shop front numbers every
## placed table's seats into the session's chairs. The witch serves at the table when she stands within
## [member reach] of its centre. Presentation only.

## Ground distance (metres, from the table's centre) within which the witch can serve at this table.
@export_range(0.5, 6.0, 0.1) var reach: float = 1.9
## Metres above the table where the floating interaction prompt hangs.
@export_range(0.0, 5.0, 0.05) var prompt_height: float = 2.2

@onready var _seats: Node3D = $Seats


## The seat markers, in scene order (one guest per seat).
func seat_markers() -> Array[Marker3D]:
	var out: Array[Marker3D] = []
	for child: Node in _seats.get_children():
		if child is Marker3D:
			out.append(child as Marker3D)
	return out


## Ground distance from [param body] to the table's centre.
func ground_distance(body: Node3D) -> float:
	return Vector2(global_position.x, global_position.z).distance_to(Vector2(body.global_position.x,
			body.global_position.z))


## True when [param body] stands close enough to serve at this table.
func is_in_reach(body: Node3D) -> bool:
	return body != null and ground_distance(body) <= reach


func _get_configuration_warnings() -> PackedStringArray:
	if get_node_or_null(^"Seats") == null:
		return PackedStringArray(["Add a Seats node with one Marker3D per chair."])
	return PackedStringArray()
