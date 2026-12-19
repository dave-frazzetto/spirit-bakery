extends GutTest
## The map's rooms are generated, except the edge of the abyss (a unique hand-built room). test_stitched_rooms runs the
## layout checker (tests/support/room_layout_check.gd: doors and guards per link, the well, fight count, a gathering spot
## at the spawn, nothing important in the camera view at the spawn) over the generated ones, the final room included.

const EDGE_ID := &"n0_edge"


func _map() -> DungeonMapData:
	return DungeonTestSupport.load_map()


func test_every_node_has_a_unique_room_or_a_recipe_and_never_both() -> void:
	var map: DungeonMapData = _map()
	assert_true(map.validate(true).is_empty(), "the map is valid: %s" % ", ".join(map.validate(true)))
	for node: MapNodeData in map.nodes:
		assert_true((node.room != null) != (node.recipe != null), "%s is a unique room or stitched, not both" % node.id)


func test_only_the_edge_of_the_abyss_is_a_unique_room() -> void:
	var map: DungeonMapData = _map()
	for node: MapNodeData in map.nodes:
		assert_eq(node.room != null, node.id == EDGE_ID, "%s: only the edge is hand-made" % node.id)
		if node.is_final:
			assert_not_null(node.recipe, "the final room is stitched around the boss section")
