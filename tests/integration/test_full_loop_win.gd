extends PlaythroughTest
## Stage 5: the whole game loop through the real scenes. New Game -> intro -> bakery -> door -> every path of the
## dungeon map (all node types) -> final fight won by the greedy bot -> bakery with the drops -> plan a night shift.
##
## Determinism: the door starts an unseeded run, so the test reseeds the run (WINNING_SEED) right after the map
## opens. Fights get their seed from the run, so with the starter deck every path below is won every time.
## If balance or the starter deck change, pick another WINNING_SEED (see tests/support/playthrough_test.gd).

var map_data: DungeonMapData


func before_each() -> void:
	await super.before_each()
	map_data = DungeonTestSupport.load_map()


## Walks one full path of the real map from the dungeon map scene; returns the bakery scene at the end.
func _walk_path(map: Node, path: Array) -> Node:
	for entry: Variant in path:
		var node: MapNodeData = entry as MapNodeData
		if node.is_combat():
			map = await fight_node(map, node.id, true)
			assert_not_null(map, "won %s" % node.id)
			if node.is_final:
				break
		else:
			map = await visit_perk(map, node.id, node.get_perk_scene_id(), act_for(node.kind))
	# The final node ends the run with a summary and a button back to the bakery.
	assert_true((map.get_node("%SummaryOverlay") as Control).visible, "run summary shown")
	press(map, "ReturnButton")
	return await wait_for_scene(&"bakery")


func _expected_drops(path: Array) -> Dictionary[StringName, int]:
	var total: Dictionary[StringName, int] = {}
	for entry: Variant in path:
		var node: MapNodeData = entry as MapNodeData
		var bundle: Dictionary[StringName, int] = GameState.amounts_to_bundle(node.drops)
		for key: StringName in bundle:
			total[key] = total.get(key, 0) + bundle[key]
	return total


func test_new_game_through_intro_and_first_run_to_a_planned_shift() -> void:
	watch_signals(EventBus)
	var played: Array[StringName] = []
	var record: Callable = func(timeline: StringName) -> void: played.append(timeline)
	DialogueManager.timeline_started.connect(record)
	var menu: Node = await route(&"main_menu")
	press(menu, "NewGameButton")
	assert_not_null(await wait_for_scene(&"intro"))
	var bakery: Node = await wait_for_scene(&"bakery")
	assert_true(GameState.get_flag(&"intro_seen"), "intro marked as seen")
	await wait_process_frames(3)
	assert_eq(played, [&"intro", &"obi_bakery_nudge"] as Array[StringName], "intro, then the first-visit nudge once")
	assert_true(GameState.get_flag(&"bakery_nudge_seen"))
	var deck_before: Array[CardData] = GameState.deck.duplicate()
	assert_eq(deck_before.size(), (load(GameState.NEW_GAME_CONFIG_PATH) as NewGameConfig).starting_deck.size(), "starter deck")

	var path: Array = map_data.enumerate_paths()[0]
	var map: Node = await enter_dungeon(bakery)
	assert_signal_emitted(EventBus, "run_started")
	bakery = await _walk_path(map, path)

	assert_signal_emitted_with_parameters(EventBus, "run_ended", [true])
	assert_eq(GameState.deck, deck_before, "persistent deck unchanged by the run")
	assert_eq(GameState.ingredients, _expected_drops(path), "the run's drops landed in GameState")
	assert_eq(played.count(&"obi_bakery_nudge"), 1, "no nudge replay on return")
	assert_false(played.has(&"obi_defeat"), "a won run plays no defeat line")

	# Plan a night shift at the table; the rhythm scene itself is not walked here.
	press(bakery, "TableButton")
	var panel: PlanningPanel = bakery.get_node("%PlanningPanel") as PlanningPanel
	var pantry_before: Dictionary[StringName, int] = GameState.ingredients.duplicate()
	var bun: RecipeData = panel.get_row(&"plain_bun").recipe
	assert_true(panel.add_recipe(bun), "a plain bun batch fits tonight")
	assert_eq(panel.planner().batches(), [bun] as Array[RecipeData])
	assert_true(panel.is_pastry_time_enabled(), "Pastry Time is enabled with a batch planned")
	assert_eq(GameState.ingredients, pantry_before, "planning reserves, it consumes nothing")
	DialogueManager.timeline_started.disconnect(record)


func test_every_path_of_the_map_can_be_won_and_visits_every_node_type() -> void:
	var paths: Array[Array] = map_data.enumerate_paths()
	assert_gt(paths.size(), 0, "the map has at least one route")
	var kinds_seen: Dictionary = {}
	for path: Array in paths:
		GameState.start_new_game()
		var deck_before: Array[CardData] = GameState.deck.duplicate()
		var bakery: Node = await route(&"bakery")
		var map: Node = await enter_dungeon(bakery)
		bakery = await _walk_path(map, path)
		for entry: Variant in path:
			kinds_seen[(entry as MapNodeData).kind] = true
		assert_eq(SceneRouter.current_scene_id, &"bakery")
		assert_eq(GameState.deck, deck_before, "deck unchanged after path %s" % [path.map(func(n: MapNodeData) -> StringName: return n.id)])
		assert_eq(GameState.ingredients, _expected_drops(path), "drops of the whole path collected")
	for kind: MapNodeData.Kind in MapNodeData.Kind.values():
		assert_true(kinds_seen.has(kind), "node kind %s visited" % MapNodeData.Kind.keys()[kind])


func test_first_and_last_combat_each_drop_enough_for_a_plain_bun() -> void:
	var bun: RecipeData = load("res://data/recipes/plain_bun.tres") as RecipeData
	var need: Dictionary[StringName, int] = GameState.amounts_to_bundle(bun.ingredients)
	var first: Dictionary[StringName, int] = GameState.amounts_to_bundle(map_data.get_start_nodes()[0].drops)
	var last: MapNodeData
	for node: MapNodeData in map_data.nodes:
		if node.is_final:
			last = node
	var final_drops: Dictionary[StringName, int] = GameState.amounts_to_bundle(last.drops)
	for id: StringName in need:
		assert_gte(first.get(id, 0), need[id], "first combat drops %s for a bun" % id)
		assert_gte(final_drops.get(id, 0), need[id], "final combat drops %s for a bun" % id)
