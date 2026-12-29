class_name DungeonMapData
extends Resource
## A dungeon map (SDD 8.1): a graph of [MapNodeData] plus the reward pool used
## after each combat. This is what a run plays. [MapBuilder] generates it from the run's seed (PRD
## `generated-dungeon-map`); the prologue builds its one-room map with [method single].

## Layout of the overview map (node positions): level 1 at the top, one row per level going down, the nodes of a level
## spread over [constant AREA_WIDTH]. Never saved: a resumed run rebuilds its map from the seed.
const AREA_WIDTH := 1400.0
## From one level's row to the next, in pixels.
const LEVEL_HEIGHT := 300.0
## Room above the first row and below the last one, in pixels.
const MARGIN_TOP := 200.0
const MARGIN_BOTTOM := 340.0

@export var display_name: String = "The Abyss"
@export var nodes: Array[MapNodeData] = []
@export var reward_pool: RewardPool


## A map of one room (the prologue): a start that is also the final node, with [param room] as its hand-made room.
static func single(id: StringName, room: PackedScene, name: String = "") -> DungeonMapData:
	var map := DungeonMapData.new()
	map.display_name = name
	var node := MapNodeData.new()
	node.id = id
	node.is_final = true
	node.room = room
	node.map_position = position_of(1, 0, 1)
	map.nodes.append(node)
	map.compute_levels()
	return map


## Centre of the icon of node [param index] of the [param width] nodes on [param level] (1 = the top row).
static func position_of(level: int, index: int, width: int) -> Vector2:
	return Vector2(AREA_WIDTH * float(index + 1) / float(width + 1), MARGIN_TOP + LEVEL_HEIGHT * float(level - 1))


## Size of the area the node positions lie in, margins included.
func get_area() -> Vector2:
	var lowest: float = MARGIN_TOP
	for node: MapNodeData in nodes:
		if node != null:
			lowest = maxf(lowest, node.map_position.y)
	return Vector2(AREA_WIDTH, lowest + MARGIN_BOTTOM)


func get_node_data(id: StringName) -> MapNodeData:
	for node: MapNodeData in nodes:
		if node != null and node.id == id:
			return node
	return null


## Nodes no other node leads to: where a run starts.
func get_start_nodes() -> Array[MapNodeData]:
	var targeted: Dictionary[StringName, bool] = {}
	for node: MapNodeData in nodes:
		if node != null:
			for next_id: StringName in node.next:
				targeted[next_id] = true
	var result: Array[MapNodeData] = []
	for node: MapNodeData in nodes:
		if node != null and not targeted.has(node.id):
			result.append(node)
	return result


## Sets every node's [member MapNodeData.level] to its row on the map: 1 for start nodes,
## otherwise one more than the deepest node leading to it. Nodes that cannot be
## ordered (on or behind a loop, or unreachable) end with an unfinished level;
## [method validate] reports the map as broken in that case.
func compute_levels() -> void:
	for node: MapNodeData in nodes:
		if node != null:
			node.level = 0
	var incoming: Dictionary[StringName, int] = {}
	for node: MapNodeData in nodes:
		if node != null:
			for next_id: StringName in node.next:
				incoming[next_id] = incoming.get(next_id, 0) + 1
	var ready: Array[MapNodeData] = get_start_nodes()
	for node: MapNodeData in ready:
		node.level = 1
	while not ready.is_empty():
		var node: MapNodeData = ready.pop_front()
		for target: MapNodeData in get_next_nodes(node.id):
			target.level = maxi(target.level, node.level + 1)
			incoming[target.id] -= 1
			if incoming[target.id] == 0:
				ready.append(target)


## What decides the stitched rooms of this map (0 when no node has a recipe): the combined [method
## RoomRecipe.fingerprint] of its recipes. A saved run stores it; the rooms only come back the same while it matches.
func library_version() -> int:
	var version: int = 0
	var seen: Array[RoomRecipe] = []
	for node: MapNodeData in nodes:
		if node != null and node.recipe != null and not seen.has(node.recipe):
			seen.append(node.recipe)
			version = (version * 31 + node.recipe.fingerprint()) & 0x7FFFFFFF
	return version


func get_next_nodes(id: StringName) -> Array[MapNodeData]:
	var result: Array[MapNodeData] = []
	var node: MapNodeData = get_node_data(id)
	if node == null:
		return result
	for next_id: StringName in node.next:
		var target: MapNodeData = get_node_data(next_id)
		if target != null:
			result.append(target)
	return result


## Every route from a start node to a final node, as arrays of [MapNodeData].
func enumerate_paths() -> Array[Array]:
	var paths: Array[Array] = []
	for start: MapNodeData in get_start_nodes():
		_walk(start, [], paths)
	return paths


func _walk(node: MapNodeData, trail: Array, out: Array[Array]) -> void:
	if trail.has(node):
		return
	var here: Array = trail.duplicate()
	here.append(node)
	if node.is_final or node.next.is_empty():
		out.append(here)
		return
	for target: MapNodeData in get_next_nodes(node.id):
		_walk(target, here, out)


## Returns human readable problems (empty when the map is usable). [param require_final_well]: the real dungeon's final
## room always has a well, so its node must have a recipe that can place one (the prologue's one-room map does not).
func validate(require_final_well: bool = false) -> PackedStringArray:
	var problems := PackedStringArray()
	var seen: Dictionary[StringName, bool] = {}
	var finals: int = 0
	for node: MapNodeData in nodes:
		if node == null:
			problems.append("null node entry")
			continue
		if node.id == &"" or seen.has(node.id):
			problems.append("missing or duplicate node id '%s'" % node.id)
		seen[node.id] = true
		if node.is_final:
			finals += 1
		if node.is_final and node.kind != MapNodeData.Kind.SHOP and not node.is_start():
			problems.append("final node '%s' must be a shop (the last shop before the boss), or the start of a one-room map" % node.id)
		if require_final_well and node.is_final and not node.can_have_well():
			problems.append("final node '%s' must be able to have a well: a recipe whose final table has a well chance (the final room always has a well)" % node.id)
		for next_id: StringName in node.next:
			var target: MapNodeData = get_node_data(next_id)
			if target == null:
				problems.append("node '%s' points at unknown node '%s'" % [node.id, next_id])
			elif target.level <= node.level and target.level > 0:
				problems.append("node '%s' points backwards at '%s'" % [node.id, next_id])
		if node.level <= 0:
			problems.append("node '%s' is on a loop or not reachable from a start (call compute_levels first)" % node.id)
		if not node.is_final and node.next.is_empty():
			problems.append("dead end at node '%s'" % node.id)
	if finals == 0:
		problems.append("map has no final node")
	if get_start_nodes().is_empty() and not nodes.is_empty():
		problems.append("map has no start node (every node is the target of a link)")
	return problems
