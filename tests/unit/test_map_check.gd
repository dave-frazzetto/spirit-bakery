extends GutTest
## The map check catches every rule the generator keeps (PRD `generated-dungeon-map`), on maps broken by hand.

var _s: MapGenerationSettings


func before_each() -> void:
	_s = MapKit.settings()


func _good() -> DungeonMapData:
	return MapKit.map(3, _s)


func _problems(map: DungeonMapData) -> String:
	return " | ".join(MapCheck.validate(map, _s))


func test_a_generated_map_is_fine() -> void:
	assert_eq(MapCheck.validate(_good(), _s), PackedStringArray())


func test_a_missing_campfire_on_a_route_is_reported() -> void:
	var m: DungeonMapData = _good()
	for node: MapNodeData in m.nodes:
		if node.kind == MapNodeData.Kind.CAMPFIRE:
			node.kind = MapNodeData.Kind.MINIBOSS
	assert_string_contains(_problems(m), "no campfire")


func test_a_start_node_after_the_first_level_is_reported() -> void:
	var m: DungeonMapData = _good()
	for node: MapNodeData in m.nodes:
		if node.kind == MapNodeData.Kind.MINIBOSS:
			node.kind = MapNodeData.Kind.START
			break
	assert_string_contains(_problems(m), "start node")


func test_the_wrong_number_of_minibosses_or_one_on_a_wrong_level_is_reported() -> void:
	var m: DungeonMapData = _good()
	for node: MapNodeData in m.nodes:
		if node.kind == MapNodeData.Kind.MINIBOSS:
			node.kind = MapNodeData.Kind.ALTAR
	assert_string_contains(_problems(m), "miniboss rooms, want")
	m = _good()
	for node: MapNodeData in m.nodes:
		if node.kind == MapNodeData.Kind.MINIBOSS:
			_s.miniboss_levels = Vector2i(node.level + 1, node.level + 1)
	assert_string_contains(_problems(m), "outside")


## Rule: a shop before `shop_from_level` is reported.
func test_a_shop_on_a_level_before_the_first_shop_level_is_reported() -> void:
	_s.shop_from_level = 4
	var m: DungeonMapData = _good()
	for node: MapNodeData in m.nodes:
		if node.level == 2:
			node.kind = MapNodeData.Kind.SHOP
			break
	assert_string_contains(_problems(m), "before level 4")


func test_two_shops_on_a_route_are_reported() -> void:
	var m: DungeonMapData = _good()
	var route: Array = m.enumerate_paths()[0]
	var changed: int = 0
	for node: MapNodeData in route:
		if node.level >= 2 and node.level < _s.levels and changed < 2 and node.kind != MapNodeData.Kind.CAMPFIRE:
			node.kind = MapNodeData.Kind.SHOP if changed == 0 else MapNodeData.Kind.SHOP
			changed += 1
	assert_string_contains(_problems(m), "shops")


func test_the_same_perk_straight_after_itself_is_reported() -> void:
	var m: DungeonMapData = _good()
	var first: MapNodeData = m.get_node_data(&"n0_edge")
	var a: MapNodeData = m.get_next_nodes(first.id)[0]
	var b: MapNodeData = m.get_next_nodes(a.id)[0]
	a.kind = MapNodeData.Kind.ALTAR
	b.kind = MapNodeData.Kind.ALTAR
	assert_string_contains(_problems(m), "leads straight into another altar")


func test_a_shop_right_before_the_final_shop_is_reported() -> void:
	var m: DungeonMapData = _good()
	for node: MapNodeData in m.nodes:
		if node.level == _s.levels - 1:
			node.kind = MapNodeData.Kind.SHOP
	assert_string_contains(_problems(m), "another shop")


func test_two_equal_perks_on_one_level_are_reported() -> void:
	var m: DungeonMapData = _good()
	var wide: Array[MapNodeData] = []
	for node: MapNodeData in m.nodes:
		if node.level == 4 or node.level == 5:
			wide.append(node)
	var level: int = wide[0].level
	var same: Array[MapNodeData] = wide.filter(func(n: MapNodeData) -> bool: return n.level == level)
	for node: MapNodeData in same:
		node.kind = MapNodeData.Kind.ALTAR
	assert_gt(same.size(), 1, "the fixture level has siblings")
	assert_string_contains(_problems(m), "two altar nodes")


func test_a_third_door_is_reported() -> void:
	var m: DungeonMapData = _good()
	for node: MapNodeData in m.nodes:
		if node.level == 3:
			var other: MapNodeData = m.nodes[m.nodes.size() - 2]
			node.next.append(other.id)
			node.next.append(m.nodes[m.nodes.size() - 3].id)
			break
	assert_string_contains(_problems(m), "doors")


func test_a_route_of_the_wrong_length_is_reported() -> void:
	var m: DungeonMapData = _good()
	_s.levels = 8
	assert_string_contains(_problems(m), "stops")


func test_the_rules_are_skipped_when_switched_off() -> void:
	var m: DungeonMapData = _good()
	for node: MapNodeData in m.nodes:
		if node.kind == MapNodeData.Kind.CAMPFIRE:
			node.kind = MapNodeData.Kind.ALTAR
	_s.campfire_window = 1
	_s.no_repeat_kind = false
	_s.siblings_differ = false
	assert_string_contains(_problems(m), "no campfire", "the campfire rule has no switch")
	assert_false(_problems(m).contains("straight into"))
	assert_false(_problems(m).contains("two altar"))


func test_no_map_or_settings_is_a_problem() -> void:
	assert_ne(MapCheck.validate(null, _s), PackedStringArray())
	assert_ne(MapCheck.validate(_good(), null), PackedStringArray())


func test_a_level_wider_than_the_cap_is_reported() -> void:
	var m: DungeonMapData = _good()
	_s.max_width = 1
	assert_string_contains(_problems(m), "at most 1")
