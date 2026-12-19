extends GutTest
## Dungeon maps: a map generated with the shipped settings is PLAYABLE (any settings a designer
## tunes must pass these), the one-room map of the prologue builds, and validation catches broken maps.
## The exact shape of a map is not tested on purpose (see test_map_generator / test_map_check).

var map: DungeonMapData


func before_each() -> void:
	map = DungeonTestSupport.load_map()


#region The shipped map is playable
func test_map_loads_and_validates() -> void:
	assert_not_null(map)
	assert_eq(map.validate(true), PackedStringArray(), "map has no structural problems (the final room has a well)")


func test_starts_with_a_combat_and_every_route_ends_in_the_final_node() -> void:
	assert_gt(map.get_start_nodes().size(), 0, "at least one start node")
	for start: MapNodeData in map.get_start_nodes():
		assert_true(start.is_combat(), "start node %s is a combat" % start.id)
	var paths: Array[Array] = map.enumerate_paths()
	assert_gt(paths.size(), 0, "at least one route")
	for path: Array in paths:
		var last: MapNodeData = path[path.size() - 1]
		assert_true(last.is_final, "route ends at a final node, not at %s" % last.id)
		assert_true(last.is_combat() or last.kind == MapNodeData.Kind.SHOP, "the final node is a combat or a shop")


func test_edges_only_go_forward() -> void:
	for node: MapNodeData in map.nodes:
		for target: MapNodeData in map.get_next_nodes(node.id):
			assert_gt(target.level, node.level, "%s -> %s" % [node.id, target.id])


#endregion


#region Maps built in code
func test_a_node_level_is_the_longest_route_to_it() -> void:
	var data := DungeonMapData.new()
	data.nodes = [_node(&"a", [&"b", &"c"]), _node(&"b", [&"c"]), _node(&"c", [], true)] as Array[MapNodeData]
	data.compute_levels()
	assert_eq(data.get_node_data(&"a").level, 1)
	assert_eq(data.get_node_data(&"b").level, 2)
	assert_eq(data.get_node_data(&"c").level, 3, "level is the longest route to the node")
	assert_eq(data.validate(), PackedStringArray())


func test_a_one_room_map_is_a_start_that_is_the_final_node() -> void:
	var room := PackedScene.new()
	var data: DungeonMapData = DungeonMapData.single(&"only", room, "Somewhere")
	assert_eq(data.nodes.size(), 1)
	var node: MapNodeData = data.get_node_data(&"only")
	assert_true(node.is_final)
	assert_eq(node.room, room)
	assert_eq(node.level, 1)
	assert_eq(data.get_start_nodes(), [node] as Array[MapNodeData])
	assert_eq(data.validate(), PackedStringArray())
	assert_eq(data.display_name, "Somewhere")


func test_a_final_node_without_a_well_is_reported_when_asked() -> void:
	var map: DungeonMapData = DungeonTestSupport.load_map()
	var final: MapNodeData = null
	for node: MapNodeData in map.nodes:
		if node.is_final:
			final = node
	assert_not_null(final)
	final.recipe = null
	assert_eq(map.validate().size(), 0, "not required by default")
	assert_eq(map.validate(true).size(), 1, "the final room must have a recipe that places a well")
#endregion


#region Validation of broken maps
func test_validate_reports_unknown_links() -> void:
	var broken := DungeonMapData.new()
	broken.nodes = [_node(&"a", [&"ghost"], true)] as Array[MapNodeData]
	broken.compute_levels()
	assert_gt(broken.validate().size(), 0)


func test_validate_reports_loops() -> void:
	var looped := DungeonMapData.new()
	looped.nodes = [_node(&"start", [&"x"]), _node(&"x", [&"y"]), _node(&"y", [&"x"]), _node(&"end", [], true)] as Array[MapNodeData]
	looped.compute_levels()
	var problems: PackedStringArray = looped.validate()
	assert_true(" ".join(problems).contains("loop"), "loop reported: %s" % [problems])


func _node(id: StringName, next: Array, final: bool = false) -> MapNodeData:
	var n := MapNodeData.new()
	n.id = id
	n.is_final = final
	for target: StringName in next:
		n.next.append(target)
	return n
#endregion
