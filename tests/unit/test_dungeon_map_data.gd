extends GutTest
## Dungeon maps: the shipped hand-made map is PLAYABLE (any layout a designer
## draws must pass these), the DungeonLayout scene converts to DungeonMapData,
## and validation catches broken maps. The exact shape of the map is not tested
## on purpose: designers edit it freely and it will later be generated.

var map: DungeonMapData


func before_each() -> void:
	map = DungeonTestSupport.load_map()


#region The shipped map is playable
func test_map_loads_and_validates() -> void:
	assert_not_null(map)
	assert_eq(map.validate(true), PackedStringArray(), "map has no structural problems (the final room has a well)")


func test_starts_with_a_combat_and_every_route_ends_in_a_final_combat() -> void:
	assert_gt(map.get_start_nodes().size(), 0, "at least one start node")
	for start: MapNodeData in map.get_start_nodes():
		assert_true(start.is_combat(), "start node %s is a combat" % start.id)
	var paths: Array[Array] = map.enumerate_paths()
	assert_gt(paths.size(), 0, "at least one route")
	for path: Array in paths:
		var last: MapNodeData = path[path.size() - 1]
		assert_true(last.is_final, "route ends at a final node, not at %s" % last.id)
		assert_true(last.is_combat(), "the final node is a combat")


func test_edges_only_go_forward() -> void:
	for node: MapNodeData in map.nodes:
		for target: MapNodeData in map.get_next_nodes(node.id):
			assert_gt(target.level, node.level, "%s -> %s" % [node.id, target.id])


#endregion


#region Layout scene -> map data
func test_layout_scene_builds_ids_positions_links_and_levels() -> void:
	var layout := DungeonLayout.new()
	var a: MapMarker = _marker(layout, "a", Vector2(0, 0))
	var b: MapMarker = _marker(layout, "b", Vector2(300, 0))
	var c: MapMarker = _marker(layout, "c", Vector2(600, 0))
	a.next = [b, c] as Array[Control]
	b.next = [c] as Array[Control]
	c.is_final = true
	var data: DungeonMapData = layout.to_map_data()
	layout.free()
	assert_eq(data.nodes.size(), 3)
	assert_eq(data.get_node_data(&"a").next, [&"b", &"c"] as Array[StringName])
	assert_eq(data.get_node_data(&"a").map_position, MapMarker.SIZE * 0.5, "position is the marker centre")
	assert_eq(data.get_node_data(&"a").level, 1)
	assert_eq(data.get_node_data(&"b").level, 2)
	assert_eq(data.get_node_data(&"c").level, 3, "level is the longest route to the node")
	assert_eq(data.validate(), PackedStringArray())


func test_a_final_node_without_a_well_is_reported_when_asked() -> void:
	var map: DungeonMapData = DungeonTestSupport.load_map()
	var final: MapNodeData = null
	for node: MapNodeData in map.nodes:
		if node.is_final:
			final = node
	assert_not_null(final)
	final.well_spot = NodePath()
	assert_eq(map.validate().size(), 0, "not required by default")
	assert_eq(map.validate(true).size(), 1, "the final room must name a well spot")


func test_layout_reports_problems_as_editor_warnings() -> void:
	var layout := DungeonLayout.new()
	add_child_autofree(layout)
	_marker(layout, "lonely", Vector2.ZERO)
	assert_gt(layout._get_configuration_warnings().size(), 0, "dead end / no final is reported")


func _marker(layout: DungeonLayout, id: String, pos: Vector2) -> MapMarker:
	var m := MapMarker.new()
	m.name = id
	m.position = pos
	layout.add_child(m)
	return m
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


func test_a_nodes_own_room_overrides_the_catalog() -> void:
	var catalog := DungeonRoomCatalog.new()
	catalog.combat_room = PackedScene.new()
	var node := MapNodeData.new()
	assert_eq(catalog.scene_for(node), catalog.combat_room, "no override: the catalog picks by kind")
	node.room = PackedScene.new()
	assert_eq(catalog.scene_for(node), node.room, "the node's own room wins")
