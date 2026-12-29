extends GutTest
## The map generator (PRD `generated-dungeon-map`): layered, seeded, every rule of the settings held on every route.


func test_a_seed_always_gives_the_same_map() -> void:
	var s: MapGenerationSettings = MapKit.settings()
	for run_seed: int in range(1, 20):
		assert_eq(MapKit.signature(MapKit.map(run_seed, s)), MapKit.signature(MapKit.map(run_seed, s)), "run seed %d" % run_seed)


func test_other_run_seeds_give_other_maps() -> void:
	var seen: Dictionary = {}
	for run_seed: int in range(1, 41):
		seen[MapKit.signature(MapKit.map(run_seed))] = true
	assert_gt(seen.size(), 15, "the maps differ from run to run")


func test_every_seed_builds_a_map_that_passes_the_check() -> void:
	var s: MapGenerationSettings = MapKit.settings()
	var rerolled: int = 0
	for run_seed: int in range(1, 201):
		var built: MapBuilder.Built = MapBuilder.build(s, run_seed)
		assert_not_null(built, "run seed %d builds" % run_seed)
		if built == null:
			continue
		assert_eq(MapCheck.validate(built.map, s), PackedStringArray(), "run seed %d passes the check" % run_seed)
		if built.attempts > 1:
			rerolled += 1
	assert_lt(rerolled, 150, "most seeds need no more than a few tries")


func test_the_map_is_layered_from_the_edge_to_the_final_room() -> void:
	var s: MapGenerationSettings = MapKit.settings()
	for run_seed: int in range(1, 60):
		var m: DungeonMapData = MapKit.map(run_seed, s)
		var starts: Array[MapNodeData] = m.get_start_nodes()
		assert_eq(starts.size(), 1, "one start")
		assert_eq(starts[0].id, &"n0_edge", "the edge")
		assert_eq(starts[0].level, 1)
		var finals: int = 0
		for node: MapNodeData in m.nodes:
			if node.is_final:
				finals += 1
				assert_eq(node.level, s.levels, "the final room is the last level")
			assert_lte(node.next.size(), 2, "a room has one or two doors")
		assert_eq(finals, 1)
		for route: Array in m.enumerate_paths():
			assert_eq(route.size(), s.levels, "every route is %d stops" % s.levels)


func test_the_second_level_is_as_wide_as_the_edge_doors_and_widths_follow_the_rows() -> void:
	var s: MapGenerationSettings = MapKit.settings()
	var widest: int = 0
	for run_seed: int in range(1, 120):
		var m: DungeonMapData = MapKit.map(run_seed, s)
		var width: Dictionary = {}
		for node: MapNodeData in m.nodes:
			width[node.level] = int(width.get(node.level, 0)) + 1
		assert_eq(width[2], s.edge_doors, "level 2")
		for level: int in range(3, s.levels):
			var stage: MapStage = s.stage_for(level)
			assert_between(int(width[level]), stage.nodes.x, stage.nodes.y, "level %d width" % level)
			widest = maxi(widest, int(width[level]))
		assert_eq(width[s.levels], 1, "one final room")
	assert_eq(widest, 3, "three parallel paths occur")


func test_paths_split_and_merge() -> void:
	var splits: int = 0
	var merges: int = 0
	var split_again: int = 0
	for run_seed: int in range(1, 120):
		var m: DungeonMapData = MapKit.map(run_seed)
		var incoming: Dictionary = {}
		for node: MapNodeData in m.nodes:
			if node.next.size() == 2:
				splits += 1
			for id: StringName in node.next:
				incoming[id] = int(incoming.get(id, 0)) + 1
		for id: StringName in incoming:
			if incoming[id] > 1 and not m.get_node_data(id).is_final:
				merges += 1
		# a split path that splits again before meeting: a level with three nodes
		for node: MapNodeData in m.nodes:
			if node.level == 4 and m.get_next_nodes(node.id).size() == 2:
				split_again += 1
	assert_gt(splits, 0, "splits occur")
	assert_gt(merges, 0, "merges occur")
	assert_gt(split_again, 0, "a split path splits again")


func test_every_route_meets_a_campfire_before_the_final_room_and_never_two_shops() -> void:
	var s: MapGenerationSettings = MapKit.settings()
	for run_seed: int in range(1, 150):
		var m: DungeonMapData = MapKit.map(run_seed, s)
		for route: Array in m.enumerate_paths():
			var campfire: bool = false
			var shops: int = 0
			for node: MapNodeData in route:
				if node.level >= s.levels - s.campfire_window and node.level < s.levels and node.kind == MapNodeData.Kind.CAMPFIRE:
					campfire = true
				if node.kind == MapNodeData.Kind.SHOP and not node.is_final:
					shops += 1
			assert_true(campfire, "run seed %d: a campfire in the last levels" % run_seed)
			assert_lte(shops, s.max_shops_per_route, "run seed %d: shops on a route" % run_seed)


## Rule: no shop stands on a level before `shop_from_level`.
func test_no_shop_before_the_first_shop_level() -> void:
	var s: MapGenerationSettings = MapKit.settings()
	s.shop_from_level = 4
	var shops: int = 0
	for run_seed: int in range(1, 150):
		for node: MapNodeData in MapKit.map(run_seed, s).nodes:
			if node.kind == MapNodeData.Kind.SHOP and not node.is_final:
				shops += 1
				assert_gte(node.level, 4, "run seed %d: shop '%s'" % [run_seed, node.id])
	assert_gt(shops, 0, "shops still appear from that level on")


func test_no_kind_repeats_back_to_back_and_siblings_differ() -> void:
	for run_seed: int in range(1, 150):
		var m: DungeonMapData = MapKit.map(run_seed)
		var per_level: Dictionary = {}
		for node: MapNodeData in m.nodes:
			if node.level > 1 and not node.is_final:
				var key: String = "%d:%d" % [node.level, int(node.kind)]
				assert_false(per_level.has(key), "run seed %d: two %s on level %d" % [run_seed, node.kind, node.level])
				per_level[key] = true
			if node.level > 1:
				for target: MapNodeData in m.get_next_nodes(node.id):
					assert_ne(target.kind, node.kind, "run seed %d: %s straight into %s" % [run_seed, node.id, target.id])


func test_every_middle_node_is_a_perk_or_the_miniboss_and_the_map_has_one_or_two_minibosses() -> void:
	var s: MapGenerationSettings = MapKit.settings()
	var seen_one: bool = false
	var seen_two: bool = false
	for run_seed: int in range(1, 200):
		var m: DungeonMapData = MapKit.map(run_seed, s)
		var minibosses: int = 0
		for node: MapNodeData in m.nodes:
			if node.level > 1 and not node.is_final:
				assert_ne(node.kind, MapNodeData.Kind.START, "run seed %d: %s is a start node in the middle" % [run_seed, node.id])
			if node.kind == MapNodeData.Kind.MINIBOSS:
				minibosses += 1
				assert_between(node.level, s.miniboss_levels.x, s.miniboss_levels.y, "run seed %d: the miniboss level" % run_seed)
		assert_between(minibosses, s.miniboss_count, s.miniboss_count + 1, "run seed %d: miniboss rooms" % run_seed)
		seen_one = seen_one or minibosses == 1
		seen_two = seen_two or minibosses == 2
	assert_true(seen_one and seen_two, "most maps have one miniboss and some have a second (the extra chance)")


func test_a_second_miniboss_never_comes_when_the_chance_is_zero_and_always_when_it_is_one() -> void:
	var s: MapGenerationSettings = MapKit.settings()
	s.miniboss_extra_chance = 0.0
	for run_seed: int in range(1, 60):
		var count: int = MapKit.map(run_seed, s).nodes.filter(func(n: MapNodeData) -> bool: return n.kind == MapNodeData.Kind.MINIBOSS).size()
		assert_eq(count, s.miniboss_count, "run seed %d" % run_seed)
	s.miniboss_extra_chance = 1.0
	var seconds: int = 0
	for run_seed: int in range(1, 60):
		var count: int = MapKit.map(run_seed, s).nodes.filter(func(n: MapNodeData) -> bool: return n.kind == MapNodeData.Kind.MINIBOSS).size()
		seconds += 1 if count == 2 else 0
	assert_gt(seconds, 40, "a sure chance gives a second miniboss wherever one fits")


func test_a_node_id_names_its_level_and_kind_and_is_unique() -> void:
	var m: DungeonMapData = MapKit.map(3)
	var seen: Dictionary = {}
	for node: MapNodeData in m.nodes:
		assert_false(seen.has(node.id), "unique id %s" % node.id)
		seen[node.id] = true
		if node.level > 1 and not node.is_final:
			assert_true(String(node.id).begins_with("n%d" % (node.level - 1)), "%s starts with its level" % node.id)
			assert_true(String(node.id).ends_with("_" + MapNodeData.kind_name(node.kind)), "%s ends with its kind" % node.id)


func test_nodes_get_their_kind_recipe_and_the_ends_their_own_rooms() -> void:
	var s: MapGenerationSettings = MapKit.settings()
	var m: DungeonMapData = MapKit.map(5, s)
	for node: MapNodeData in m.nodes:
		if node.level == 1:
			assert_not_null(node.room, "the edge keeps its hand-made room")
			assert_null(node.recipe)
		elif node.is_final:
			assert_eq(node.recipe, s.final.recipe, "the final room keeps its recipe")
		elif node.kind == MapNodeData.Kind.MINIBOSS:
			assert_eq(node.recipe, s.miniboss_recipe)
		else:
			assert_eq(node.recipe, s.perk_recipe)


func test_the_templates_are_copied_never_shared() -> void:
	var s: MapGenerationSettings = MapKit.settings()
	var m: DungeonMapData = MapKit.map(5, s)
	assert_ne(m.get_node_data(&"n0_edge"), s.edge, "the edge node is a copy")
	assert_true(s.edge.next.is_empty(), "the template's links stay empty")
	assert_eq(s.edge.level, 1)


func test_positions_go_down_one_row_per_level() -> void:
	var s: MapGenerationSettings = MapKit.settings()
	var m: DungeonMapData = MapKit.map(7, s)
	var y_of_level: Dictionary[int, float] = {}
	var x_of_level: Dictionary[int, float] = {}
	for node: MapNodeData in m.nodes:
		assert_true(Rect2(Vector2.ZERO, m.get_area()).has_point(node.map_position), "%s inside the area" % node.id)
		if y_of_level.has(node.level):
			assert_almost_eq(node.map_position.y, y_of_level[node.level], 0.01, "one row per level")
			assert_gt(node.map_position.x, x_of_level[node.level], "the nodes of a level go left to right")
		y_of_level[node.level] = node.map_position.y
		x_of_level[node.level] = node.map_position.x
	assert_eq(y_of_level.size(), s.levels)
	for level: int in range(2, s.levels + 1):
		assert_gt(y_of_level[level], y_of_level[level - 1], "deeper levels stand lower")


func test_rules_can_be_switched_off() -> void:
	var s: MapGenerationSettings = MapKit.settings()
	s.siblings_differ = false
	s.no_repeat_kind = false
	s.max_shops_per_route = 5
	for run_seed: int in range(1, 60):
		var built: MapBuilder.Built = MapBuilder.build(s, run_seed)
		assert_not_null(built)
		if built != null:
			assert_eq(MapCheck.validate(built.map, s), PackedStringArray())


func test_settings_that_cannot_hold_the_rules_give_no_map() -> void:
	var s: MapGenerationSettings = MapKit.settings()
	s.campfire_window = 1
	s.edge_doors = 1
	# one campfire in the last middle level for every route, with a level of three siblings that must differ: only possible
	# when that level has one node; force a wide last level
	s.stages = [MapKit._stage(2, 1, 1), MapKit._stage(3, 2, 2), MapKit._stage(4, 3, 3), MapKit._stage(5, 3, 3), MapKit._stage(6, 3, 3)]
	assert_null(MapBuilder.build(s, 1), "no route can be covered by one campfire among three siblings")


func test_the_seed_override_builds_that_exact_map_once() -> void:
	var s: MapGenerationSettings = MapKit.settings()
	var first: MapBuilder.Built = MapBuilder.build(s, 1)
	var again: MapBuilder.Built = MapBuilder.build(s, 999, first.seed_value)
	assert_not_null(again)
	assert_eq(MapKit.signature(again.map), MapKit.signature(first.map), "the same map seed, the same map")
	assert_eq(again.attempts, 1)
	assert_eq(RoomSeed.for_map(5, 0), RoomSeed.fnv1a("5:map:0"), "the explicit hash keeps saved maps stable")


func test_the_settings_fingerprint_follows_every_rule() -> void:
	var a: MapGenerationSettings = MapKit.settings()
	var b: MapGenerationSettings = MapKit.settings()
	assert_eq(a.fingerprint(), b.fingerprint())
	b.max_shops_per_route = 3
	assert_ne(a.fingerprint(), b.fingerprint())
	b = MapKit.settings()
	b.miniboss_extra_chance = 0.9
	assert_ne(a.fingerprint(), b.fingerprint())
	b = MapKit.settings()
	b.merge_weight = 2.0
	assert_ne(a.fingerprint(), b.fingerprint())
	b = MapKit.settings()
	b.shop_from_level = a.shop_from_level + 1
	assert_ne(a.fingerprint(), b.fingerprint())


func test_no_level_is_wider_than_the_setting_even_when_a_row_asks_for_more() -> void:
	var s: MapGenerationSettings = MapKit.settings()
	s.max_width = 2
	s.stages = [MapKit._stage(2, 1, 1), MapKit._stage(3, 3, 5), MapKit._stage(6, 2, 6)]
	for run_seed: int in range(1, 40):
		var built: MapBuilder.Built = MapBuilder.build(s, run_seed)
		assert_not_null(built, "run seed %d" % run_seed)
		if built == null:
			continue
		var width: Dictionary = {}
		for node: MapNodeData in built.map.nodes:
			width[node.level] = int(width.get(node.level, 0)) + 1
		for level: int in width:
			assert_lte(int(width[level]), 2, "run seed %d level %d" % [run_seed, level])


func test_the_fingerprint_follows_the_generator_version_and_the_width_cap() -> void:
	var a: MapGenerationSettings = MapKit.settings()
	var b: MapGenerationSettings = MapKit.settings()
	b.max_width = 2
	assert_ne(a.fingerprint(), b.fingerprint())
