@tool
class_name RoomLayout
extends Node3D
## Root of a room layout scene (`data/dungeon/unique_rooms/*.tscn`, designer data). A layout
## holds the ground patches, walls and placed prefabs (WorldEnemy, GatheringSpot,
## ExitDoor, Pentagram, Centrepiece) and a `Spawn` Marker3D where the witch arrives.
## Gathering spots under the `EntryRoom` child count as reachable without a fight.

const SPAWN_NAME := &"Spawn"
const ENTRY_ROOM_NAME := &"EntryRoom"

## How bright the room is: scales the world's sun and ambient light while this room is loaded (1 = normal).
@export_range(0.05, 2.0, 0.05) var light_scale: float = 1.0
## The drawings are unlit, so the room dims them with these (times the biome's own brightness): the floor, and the walls
## and gates. Characters are never dimmed.
@export_range(0.05, 2.0, 0.01) var floor_brightness: float = 1.0
@export_range(0.05, 2.0, 0.01) var wall_brightness: float = 1.0
## Whether the biome's tall grass ([TallGrassSet]) grows here: off in a room too small or too important for it.
@export var tall_grass: bool = true
## Another number puts the patches of tall grass in other places. For a hand-made room whose patches lie so near the way
## that nothing can be hidden in them ([HiddenIngredientPlan]).
@export var tall_grass_seed: int = 0
## A stitched room names the gathering spot its sacrificial well replaces (a path inside this layout); empty = no well.
## A hand-made room leaves it empty: the map node's `well_spot` decides.
@export var well_spot: NodePath


func get_spawn_position() -> Vector3:
	var spawn: Node3D = get_node_or_null(NodePath(SPAWN_NAME)) as Node3D
	if spawn == null:
		return global_position
	return spawn.global_position


## The node grouping the peaceful entry room, or null.
func get_entry_room() -> Node3D:
	return get_node_or_null(NodePath(ENTRY_ROOM_NAME)) as Node3D


## Every descendant that is an instance of [param script_class] (a class_name script).
func find_all(script_class: Script) -> Array[Node]:
	var found: Array[Node] = []
	_collect(self, script_class, found)
	return found


static func _collect(node: Node, script_class: Script, found: Array[Node]) -> void:
	for child: Node in node.get_children():
		if is_instance_of(child, script_class):
			found.append(child)
		_collect(child, script_class, found)


func _get_configuration_warnings() -> PackedStringArray:
	var warnings := PackedStringArray()
	if get_node_or_null(NodePath(SPAWN_NAME)) == null:
		warnings.append("Add a Marker3D named 'Spawn' where the witch arrives.")
	return warnings
