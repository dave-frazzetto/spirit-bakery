extends GutTest
## The map's rooms are generated, except the edge of the abyss (a unique hand-built room). test_stitched_rooms runs the
## layout checker (tests/support/room_layout_check.gd: doors and guards per link, the well, fight count, a gathering spot
## at the spawn, nothing important in the camera view at the spawn) over the generated ones, the final room included.

const EDGE_ID := &"n0_edge"
const UNIQUE_ROOMS := "res://data/dungeon/unique_rooms/"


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


func test_every_door_of_the_hand_made_rooms_faces_the_camera() -> void:
	var rooms: int = 0
	for file: String in ResourceLoader.list_directory(UNIQUE_ROOMS):
		if not file.ends_with(".tscn"):
			continue
		var layout := (load(UNIQUE_ROOMS + file) as PackedScene).instantiate() as RoomLayout
		add_child_autofree(layout)
		rooms += 1
		assert_eq(RoomLayoutCheck.door_facing_problems(layout), [] as Array[String], file)
	assert_gt(rooms, 0, "there are hand-made rooms")


func test_a_turned_door_is_reported() -> void:
	var layout := RoomLayout.new()
	var door := (load("res://features/dungeon/world/exit_door.tscn") as PackedScene).instantiate() as ExitDoor
	door.rotation_degrees.y = 90.0
	layout.add_child(door)
	add_child_autofree(layout)
	assert_eq(RoomLayoutCheck.door_facing_problems(layout).size(), 1, "a door in a side wall")
