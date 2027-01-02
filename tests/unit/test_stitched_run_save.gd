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
	recipe.settings = SectionKit.settings()
	map.nodes[0].kind = SectionKit.KIND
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
	assert_eq(_map_with_recipe(0).library_version() == 0, false, "a map with a recipe has a fingerprint, even over version 0")
	var plain := DungeonMapData.new()
	plain.nodes = [_node(&"a", [] as Array[StringName], true)] as Array[MapNodeData]
	assert_eq(plain.library_version(), 0, "a map of unique rooms only has none")
	assert_ne(_map_with_recipe(3).library_version(), 0, "a map with a recipe has a fingerprint")
	assert_ne(_map_with_recipe(3).library_version(), _map_with_recipe(4).library_version(), "another section version")
	assert_eq(_map_with_recipe(3).library_version(), _map_with_recipe(3).library_version(), "the same inputs, the same number")
	assert_gt(DungeonTestSupport.load_map().library_version(), 0, "the shipped map's recipes have a library")


func test_a_run_resumes_with_the_same_library_and_not_with_another() -> void:
	var map: DungeonMapData = _map_with_recipe(2)
	var settings: MapGenerationSettings = MapKit.settings()
	var data: Dictionary = RunSave.encode(_run(map), 5, settings, {"spots": {}, "defeated": []}, [], [], true, {}, [], GameState.to_dict())
	assert_eq(data["library"], map.library_version(), "the fingerprint is saved")
	assert_eq(RunSave.decode(data, settings, map)["error"], "", "the same version resumes")
	var changed: DungeonMapData = _map_with_recipe(3)
	var result: Dictionary = RunSave.decode(data, settings, changed)
	assert_true(String(result["error"]).contains("room sections changed"), "another version drops the run: %s" % result["error"])


func test_a_node_with_a_recipe_may_have_a_well() -> void:
	var map: DungeonMapData = _map_with_recipe(1)
	var node: MapNodeData = map.nodes[0]
	node.recipe.settings.scenarios[0].stages[0].well_chance = 0.0
	assert_false(node.can_have_well(), "no chance of a well")
	node.recipe.settings.scenarios[0].stages[0].well_chance = 0.5
	assert_true(node.can_have_well(), "a recipe that may place a well")


func test_retuning_a_recipe_or_the_ramp_changes_the_fingerprint() -> void:
	var map: DungeonMapData = _map_with_recipe(1)
	var recipe: RoomRecipe = map.nodes[0].recipe
	var before: int = map.library_version()
	recipe.settings.scenarios[0].stages[0].hub_chance += 0.1
	assert_ne(map.library_version(), before, "a value of the generation table")
	before = map.library_version()
	recipe.settings.max_attempts += 1
	assert_ne(map.library_version(), before, "a generation setting")
	recipe.ramp = EncounterRamp.new()
	var with_ramp: int = map.library_version()
	var entry := EncounterRampEntry.new()
	recipe.ramp.entries = [entry] as Array[EncounterRampEntry]
	var with_entry: int = map.library_version()
	assert_ne(with_entry, with_ramp, "an entry in the ramp")
	entry.max_level = 3
	assert_ne(map.library_version(), with_entry, "the levels of an entry")


func test_room_seeds_are_pinned_not_left_to_the_engine_hash() -> void:
	# FNV-1a over the text: these values may never change, or saved runs rebuild other rooms.
	assert_eq(RoomSeed.fnv1a(""), 2166136261, "the FNV offset basis")
	assert_eq(RoomSeed.fnv1a("a"), 0xE40C292C, "a known FNV-1a value")
	assert_eq(RoomSeed.for_node(5, &"n1", 0), RoomSeed.fnv1a("5:n1:0"))
	assert_ne(RoomSeed.for_node(5, &"n1", 0), RoomSeed.for_node(5, &"n1", 1), "attempts differ")
