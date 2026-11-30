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
	assert_eq(map.validate(), PackedStringArray(), "map has no structural problems")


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


func test_every_combat_drops_the_common_ingredients_and_one_spooky_item() -> void:
	for node: MapNodeData in map.nodes:
		if not node.is_combat():
			continue
		var bundle: Dictionary[StringName, int] = GameState.amounts_to_bundle(node.drops)
		for id: StringName in [&"flour", &"sugar", &"butter"]:
			assert_gt(bundle.get(id, 0), 0, "%s drops %s" % [node.id, id])
		var spooky: int = 0
		for part: IngredientAmount in node.drops:
			if part.ingredient.category == IngredientData.Category.SPOOKY:
				spooky += 1
		assert_eq(spooky, 1, "%s drops exactly one spooky item kind" % node.id)
		assert_eq(bundle.has(&"spirit_essence"), node.is_final, "only the final combat drops spirit essence")


func test_perk_nodes_drop_nothing() -> void:
	for node: MapNodeData in map.nodes:
		if node.is_perk():
			assert_true(node.drops.is_empty(), "%s" % node.id)


func test_first_and_last_combat_alone_make_a_plain_bun() -> void:
	var bun: RecipeData = load("res://data/recipes/plain_bun.tres") as RecipeData
	var checked: Array[MapNodeData] = map.get_start_nodes()
	for node: MapNodeData in map.nodes:
		if node.is_final:
			checked.append(node)
	for node: MapNodeData in checked:
		var bundle: Dictionary[StringName, int] = GameState.amounts_to_bundle(node.drops)
		assert_true(_can_craft(bundle, bun), "%s drops enough for a plain bun" % node.id)


func _can_craft(bundle: Dictionary[StringName, int], recipe: RecipeData) -> bool:
	var need: Dictionary[StringName, int] = GameState.amounts_to_bundle(recipe.ingredients)
	for id: StringName in need:
		if bundle.get(id, 0) < need[id]:
			return false
	return true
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
