extends GutTest
## The fixed Abyss map (SDD 8.1) and its ingredient drops (SDD 9.3).

var map: DungeonMapData


func before_each() -> void:
	map = DungeonTestSupport.load_map()


func test_map_loads_and_validates() -> void:
	assert_not_null(map)
	assert_eq(map.validate(), PackedStringArray(), "map has no structural problems")


func test_five_levels_with_one_start_and_one_final() -> void:
	assert_eq(map.get_start_nodes().size(), 1, "one start node")
	assert_eq(map.get_start_nodes()[0].kind, MapNodeData.Kind.COMBAT, "level 1 is combat")
	var finals: Array[MapNodeData] = []
	var levels: Dictionary[int, bool] = {}
	for node: MapNodeData in map.nodes:
		levels[node.level] = true
		if node.is_final:
			finals.append(node)
	assert_eq(finals.size(), 1, "one final node")
	assert_eq(finals[0].level, 5)
	assert_eq(levels.keys(), [1, 2, 3, 4, 5])


func test_level_kinds_follow_the_design() -> void:
	for node: MapNodeData in map.nodes:
		match node.level:
			1, 5:
				assert_eq(node.kind, MapNodeData.Kind.COMBAT, "%s" % node.id)
			2, 4:
				assert_true(node.kind in [MapNodeData.Kind.COMBAT, MapNodeData.Kind.CAULDRON], "%s" % node.id)
			3:
				assert_true(node.kind in [MapNodeData.Kind.CAMPFIRE, MapNodeData.Kind.ALTAR], "%s" % node.id)


func test_every_path_is_three_combats_and_two_perks() -> void:
	var paths: Array[Array] = map.enumerate_paths()
	assert_gt(paths.size(), 1, "the map offers a choice")
	for path: Array in paths:
		var combats: int = 0
		var perks: int = 0
		var levels: Array[int] = []
		for node: MapNodeData in path:
			levels.append(node.level)
			if node.is_combat():
				combats += 1
			else:
				perks += 1
		assert_eq(levels, [1, 2, 3, 4, 5] as Array[int], "path walks every level once")
		assert_eq(combats, 3, "three combats on path")
		assert_eq(perks, 2, "two perks on path")
		assert_eq((path[2] as MapNodeData).is_perk(), true, "level 3 is a perk")
		assert_true((path[path.size() - 1] as MapNodeData).is_final, "path ends at the final combat")


func test_both_lanes_exist() -> void:
	var lane_kinds: Dictionary[String, bool] = {}
	for path: Array in map.enumerate_paths():
		lane_kinds["%s-%s" % [(path[1] as MapNodeData).kind, (path[3] as MapNodeData).kind]] = true
	assert_eq(lane_kinds.size(), 2, "combat-first and cauldron-first lanes")


func test_edges_only_go_forward() -> void:
	for node: MapNodeData in map.nodes:
		for target: MapNodeData in map.get_next_nodes(node.id):
			assert_eq(target.level, node.level + 1, "%s -> %s" % [node.id, target.id])


func test_all_paths_meet_in_the_final_combat() -> void:
	for path: Array in map.enumerate_paths():
		assert_eq((path[path.size() - 1] as MapNodeData).id, &"n5_final")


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


func _can_craft(bundle: Dictionary[StringName, int], recipe: RecipeData) -> bool:
	var need: Dictionary[StringName, int] = GameState.amounts_to_bundle(recipe.ingredients)
	for id: StringName in need:
		if bundle.get(id, 0) < need[id]:
			return false
	return true


func test_first_and_last_combat_alone_make_a_plain_bun() -> void:
	var bun: RecipeData = load("res://data/recipes/plain_bun.tres") as RecipeData
	for id: StringName in [&"n1_combat", &"n5_final"]:
		var bundle: Dictionary[StringName, int] = GameState.amounts_to_bundle(map.get_node_data(id).drops)
		assert_true(_can_craft(bundle, bun), "%s drops enough for a plain bun" % id)


func test_a_full_run_crafts_a_bun_and_a_second_recipe() -> void:
	var total: Dictionary[StringName, int] = {}
	for path: Array in map.enumerate_paths():
		total.clear()
		for node: MapNodeData in path:
			for id: StringName in GameState.amounts_to_bundle(node.drops):
				total[id] = total.get(id, 0) + GameState.amounts_to_bundle(node.drops)[id]
		var craftable: Array[StringName] = []
		for recipe_path: String in ["plain_bun", "dream_cake", "frog_eye_tart", "bat_wing_biscuits"]:
			var recipe: RecipeData = load("res://data/recipes/%s.tres" % recipe_path) as RecipeData
			if _can_craft(total, recipe):
				craftable.append(recipe.id)
		assert_true(craftable.has(&"plain_bun"), "bun craftable after any full run")
		assert_gt(craftable.size(), 1, "and at least one other recipe: %s" % [craftable])


func test_validate_reports_broken_maps() -> void:
	var broken := DungeonMapData.new()
	var lonely := MapNodeData.new()
	lonely.id = &"a"
	lonely.next = [&"ghost"] as Array[StringName]
	broken.nodes = [lonely] as Array[MapNodeData]
	assert_gt(broken.validate().size(), 0)
