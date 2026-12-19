class_name RoomScenario
extends Resource
## The generation table of one kind of room (a plain combat room, or the room promising a cauldron, a campfire, an altar
## or the shop): its [RoomStage] rows by progression. Part of [GenerationSettings].

@export var kind: MapNodeData.Kind = MapNodeData.Kind.COMBAT
## Rows by map level. Each applies from its `from_level` until the next row starts; below the first row, the first row.
@export var stages: Array[RoomStage] = []


## The row for [param level] (null when the scenario has no rows).
func stage_for(level: int) -> RoomStage:
	var best: RoomStage = null
	var first: RoomStage = null
	for stage: RoomStage in stages:
		if stage == null:
			continue
		if first == null or stage.from_level < first.from_level:
			first = stage
		if stage.from_level <= level and (best == null or stage.from_level > best.from_level):
			best = stage
	return best if best != null else first
