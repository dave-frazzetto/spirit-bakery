extends GutTest
## Every dungeon node after the edge of the abyss plays in its own hand-built room that passes the layout checker
## (tests/support/room_layout_check.gd): doors and guards per link, the hidden feature, the well, fight count, a
## gathering spot at the spawn, and nothing important in the camera view at the spawn.

const EDGE_ID := &"n0_edge"


func _map() -> DungeonMapData:
	return DungeonTestSupport.load_map()


func test_every_node_but_the_edge_sets_its_own_room() -> void:
	var map: DungeonMapData = _map()
	assert_true(map.validate(true).is_empty(), "the map is valid: %s" % ", ".join(map.validate(true)))
	for node: MapNodeData in map.nodes:
		if node.id == EDGE_ID:
			continue
		assert_not_null(node.room, "%s sets its own room" % node.id)


func test_every_room_passes_the_layout_check() -> void:
	var map: DungeonMapData = _map()
	var checked: int = 0
	for node: MapNodeData in map.nodes:
		if node.id == EDGE_ID or node.room == null:
			continue
		checked += 1
		var problems: Array[String] = RoomLayoutCheck.check(node.room, node, map)
		assert_eq(problems.size(), 0, "%s: %s" % [node.id, "; ".join(problems)])
	assert_eq(checked, map.nodes.size() - 1, "every node but the edge was checked")


func _spot_layout() -> PackedScene:
	var layout := RoomLayout.new()
	var spawn := Marker3D.new()
	spawn.name = "Spawn"
	layout.add_child(spawn)
	spawn.owner = layout
	var spot := FeatureSpot.new()
	spot.name = "FeatureSpot"
	layout.add_child(spot)
	spot.owner = layout
	spot.position = Vector3(30, 0, 30)
	var packed := PackedScene.new()
	packed.pack(layout)
	layout.free()
	return packed


func test_a_feature_spot_gets_the_centrepiece_of_the_nodes_kind_and_a_combat_node_none() -> void:
	var settings: DungeonSettings = load("res://data/dungeon/dungeon_settings.tres")
	var node := MapNodeData.new()
	node.id = &"t"
	node.kind = MapNodeData.Kind.ALTAR
	var world: RoomWorld = load("res://features/dungeon/world/room_world.tscn").instantiate()
	world.preview_layout = null
	add_child_autofree(world)
	world.load_room(_spot_layout(), node, [] as Array[MapNodeData], settings)
	assert_not_null(world.get_centrepiece(), "the altar node's feature stands at the spot")
	assert_eq(world.get_centrepiece().kind, MapNodeData.Kind.ALTAR)
	assert_almost_eq(world.get_centrepiece().global_position, Vector3(30, 0, 30), Vector3.ONE * 0.01)
	node.kind = MapNodeData.Kind.COMBAT
	world.load_room(_spot_layout(), node, [] as Array[MapNodeData], settings)
	assert_null(world.get_centrepiece(), "a combat node leaves the spot empty")
