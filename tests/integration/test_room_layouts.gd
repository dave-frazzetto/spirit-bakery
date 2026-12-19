extends GutTest
## The unique hand-built rooms of the map (the edge of the abyss, the final room) pass the layout checker
## (tests/support/room_layout_check.gd): doors and guards per link, the well, fight count, a gathering spot at the
## spawn, and nothing important in the camera view at the spawn. Every other node is stitched; test_stitched_rooms
## runs the same checker over generated rooms.

const EDGE_ID := &"n0_edge"


func _map() -> DungeonMapData:
	return DungeonTestSupport.load_map()


func test_every_node_has_a_unique_room_or_a_recipe_and_never_both() -> void:
	var map: DungeonMapData = _map()
	assert_true(map.validate(true).is_empty(), "the map is valid: %s" % ", ".join(map.validate(true)))
	for node: MapNodeData in map.nodes:
		assert_true((node.room != null) != (node.recipe != null), "%s is a unique room or stitched, not both" % node.id)


func test_every_unique_room_passes_the_layout_check() -> void:
	var map: DungeonMapData = _map()
	var checked: int = 0
	for node: MapNodeData in map.nodes:
		if node.id == EDGE_ID or node.room == null:
			continue
		checked += 1
		var problems: Array[String] = RoomLayoutCheck.check(node.room, node, map)
		assert_eq(problems.size(), 0, "%s: %s" % [node.id, "; ".join(problems)])
	assert_gt(checked, 0, "at least the final room was checked")
