class_name DungeonMapData
extends Resource
## The fixed dungeon map (SDD 8.1): a graph of [MapNodeData] plus the reward pool
## used after each combat. Edit `data/dungeon/abyss_map.tres`.

@export var display_name: String = "The Abyss"
@export var nodes: Array[MapNodeData] = []
@export var reward_pool: RewardPool


func get_node_data(id: StringName) -> MapNodeData:
	for node: MapNodeData in nodes:
		if node != null and node.id == id:
			return node
	return null


## Nodes of the first level: where a run starts.
func get_start_nodes() -> Array[MapNodeData]:
	var result: Array[MapNodeData] = []
	var first_level: int = 99
	for node: MapNodeData in nodes:
		if node != null:
			first_level = mini(first_level, node.level)
	for node: MapNodeData in nodes:
		if node != null and node.level == first_level:
			result.append(node)
	return result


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


## Returns human readable problems (empty when the map is usable).
func validate() -> PackedStringArray:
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
		if node.is_final and not node.is_combat():
			problems.append("final node '%s' must be a combat" % node.id)
		for next_id: StringName in node.next:
			var target: MapNodeData = get_node_data(next_id)
			if target == null:
				problems.append("node '%s' points at unknown node '%s'" % [node.id, next_id])
			elif target.level <= node.level:
				problems.append("node '%s' points backwards at '%s'" % [node.id, next_id])
		if not node.is_final and node.next.is_empty():
			problems.append("dead end at node '%s'" % node.id)
	if finals == 0:
		problems.append("map has no final node")
	return problems
