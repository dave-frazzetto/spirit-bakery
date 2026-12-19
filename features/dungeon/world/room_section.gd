@tool
class_name RoomSection
extends Node3D
## Root of a room section scene (`data/dungeon/sections/*.tscn`): a piece of a room (ground, walls, props, doors,
## enemy and gathering slots) that the generator stitches to others at its [SectionSocket]s. The origin is the middle of
## the footprint; sizes are even metres so every corner is on the 1 m grid; walls stand INSIDE the footprint so two
## joined sections never put walls on the same line; the wall has a gap at every socket.
##
## What a section may hold: [GroundPatch] (the footprint), [WallBlock], [GatheringSpot] (group `well_candidate`: a
## well may replace it; group `feature_gather`: always kept), [WorldEnemy] role OPTIONAL (group `blocker`: it stands in
## a gate that closes the way) or GUARD (with its [ExitDoor], same local slot), a [FeatureSpot], a `Spawn` Marker3D.

@export var data: SectionData


## Every descendant that is an instance of [param script_class].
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
	var info: SectionInfo = SectionInfo.from_instance(self, null)
	return SectionLint.check(info)
