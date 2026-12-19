extends GutTest
## A saved run remembers which room sections its stitched rooms were built from: the same library version comes
## back, another drops the run (the rooms would regenerate differently).


func _node(id: StringName, next: Array[StringName], final: bool = false) -> MapNodeData:
	var node := MapNodeData.new()
	node.id = id
	node.next = next
	node.is_final = final
	return node


## A two-node map in memory whose first node has a recipe over a library of [param version].
func _map_with_recipe(version: int) -> DungeonMapData:
	var map := DungeonMapData.new()
	map.nodes = [_node(&"a", [&"b"] as Array[StringName]), _node(&"b", [] as Array[StringName], true)] as Array[MapNodeData]
	map.compute_levels()
	var recipe := RoomRecipe.new()
	recipe.library = SectionLibrary.new()
	recipe.library.version = version
	map.nodes[0].recipe = recipe
	return map


func _run(map: DungeonMapData) -> RunState:
	# Cards need a resource path to be saved: real files from data/cards.
	var deck: Array[CardData] = []
	for file: String in DirAccess.get_files_at("res://data/cards"):
		if file.ends_with(".tres") and deck.size() < 3:
			var card: CardData = load("res://data/cards/%s" % file) as CardData
			if CardMerger.can_merge_card(card):
				deck.append(card)
	var run: RunState = RunState.start(map, deck, 30, 5)
	run.enter_node(&"a")
	return run


func test_the_library_version_is_the_highest_of_the_recipes() -> void:
	assert_eq(DungeonTestSupport.load_map().library_version(), 0, "a map of hand-made rooms has none")
	assert_eq(_map_with_recipe(3).library_version(), 3, "a map with a recipe reports its library's version")
	assert_gt(DungeonTestSupport.load_map(true).library_version(), 0, "the shipped map's recipes have a library")


func test_a_run_resumes_with_the_same_library_and_not_with_another() -> void:
	var map: DungeonMapData = _map_with_recipe(2)
	var data: Dictionary = RunSave.encode(_run(map), DungeonTestSupport.MAP_PATH, {"spots": {}, "defeated": []}, [], [], true)
	assert_eq(data["library"], 2, "the version is saved")
	assert_eq(RunSave.decode(data, map)["error"], "", "the same version resumes")
	var changed: DungeonMapData = _map_with_recipe(3)
	var result: Dictionary = RunSave.decode(data, changed)
	assert_true(String(result["error"]).contains("room sections changed"), "another version drops the run: %s" % result["error"])


func test_a_node_with_a_recipe_may_have_a_well() -> void:
	var map: DungeonMapData = _map_with_recipe(1)
	var node: MapNodeData = map.nodes[0]
	node.well_spot = NodePath()
	node.recipe.well_chance = 0.0
	assert_false(node.can_have_well(), "no well spot and no chance of one")
	node.recipe.well_chance = 0.5
	assert_true(node.can_have_well(), "a recipe that may place a well")
