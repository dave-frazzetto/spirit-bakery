extends PlaythroughTest
## Stage 5: the whole game loop through the real scenes. New Game -> prologue (skipped) -> intro -> bakery -> door -> every path of the
## dungeon map walked room by room (spots harvested, guards beaten, every perk used) -> boss (forced win) ->
## pentagram -> bakery with the gathered ingredients and substance -> plan a night shift
## -> Pastry Time (instant, through PastryTimeScene.auto_finish_hit_fraction) -> results -> bakery with pastries,
## the leftovers in the compost, the shop ready to open and the table and door locked for the day -> Go to sleep
## (the shop session skipped: test_cafe_session_playthrough plays it) fills the orders and unlocks both on the next
## day -> another dungeon run.
##
## Fights are forced won (the flow is under test, not balance), so tuning cards, decks or enemies never breaks it.
## The door starts an unseeded run, so the test reseeds it (WINNING_SEED) to keep rewards deterministic.

## A run seed whose map has every perk kind, so the walks below see them all.
var map_seed: int = -1
var map_data: DungeonMapData


func before_each() -> void:
	await super.before_each()
	map_seed = DungeonTestSupport.seed_with([MapNodeData.Kind.CAULDRON, MapNodeData.Kind.CAMPFIRE, MapNodeData.Kind.ALTAR, MapNodeData.Kind.SHOP] as Array[MapNodeData.Kind])
	map_data = DungeonTestSupport.load_map(map_seed)


func after_each() -> void:
	PastryTimeScene.auto_finish_hit_fraction = -1.0
	await super.after_each()


## Ids of the ingredients that never spoil (substance), from the recipe book.
func _non_spoiling() -> Array[StringName]:
	var keep: Array[StringName] = []
	for ingredient: IngredientData in (load("res://data/recipe_book.tres") as RecipeBook).ingredients:
		if not ingredient.spoils:
			keep.append(ingredient.id)
	return keep


func test_new_game_through_intro_first_run_and_a_night_shift() -> void:
	watch_signals(EventBus)
	var played: Array[StringName] = []
	var record: Callable = func(timeline: StringName) -> void: played.append(timeline)
	DialogueManager.timeline_started.connect(record)
	var menu: Node = await route(&"main_menu")
	press(menu, "NewGameButton")
	assert_true(await pass_prologue(), "New Game -> prologue -> intro")
	var bakery: Node = await wait_for_scene(&"bakery")
	assert_true(GameState.get_flag(&"intro_seen"), "intro marked as seen")
	await wait_process_frames(3)
	# The skipped prologue may have started its arrival line; it is not under test here.
	var after_prologue: Array[StringName] = Array(played.filter(func(t: StringName) -> bool: return not String(t).begins_with("prologue_")), TYPE_STRING_NAME, &"", null)
	assert_eq(after_prologue, [&"intro", &"obi_bakery_nudge"] as Array[StringName], "intro, then the first-visit nudge once")
	assert_true(GameState.get_flag(&"bakery_nudge_seen"))
	var deck_before: Array[CardData] = GameState.deck.duplicate()
	assert_eq(deck_before.size(), (load(GameState.NEW_GAME_CONFIG_PATH) as NewGameConfig).get_starting_cards().size(), "starter deck")

	var dungeon: DungeonRun = await enter_dungeon(bakery)
	var path: Array = dungeon.get_run().map.enumerate_paths()[0]
	assert_signal_emitted(EventBus, "run_started")
	var brought: Dictionary[StringName, int] = await walk_path(dungeon, path)
	bakery = SceneRouter.current_scene_node

	assert_signal_emitted_with_parameters(EventBus, "run_ended", [true])
	assert_eq(GameState.deck, deck_before, "persistent deck unchanged by the run")
	assert_eq(GameState.ingredients, brought, "what the run gathered and won landed in GameState")
	assert_eq(played.count(&"obi_bakery_nudge"), 1, "no nudge replay on return")
	assert_false(played.has(&"obi_defeat"), "a won run plays no defeat line")

	# Plan a night shift at the table.
	bakery.open_table()
	var panel: PlanningPanel = bakery.get_node("%PlanningPanel") as PlanningPanel
	var pantry_before: Dictionary[StringName, int] = GameState.ingredients.duplicate()
	var bun: RecipeData = panel.get_row(&"plain_bun").recipe
	assert_true(panel.add_recipe(bun), "a plain bun batch fits tonight")
	assert_eq(panel.planner().batches(), [bun] as Array[RecipeData])
	assert_true(panel.is_pastry_time_enabled(), "Pastry Time is enabled with a batch planned")
	assert_eq(GameState.ingredients, pantry_before, "planning reserves, it consumes nothing")
	var reserved: Dictionary[StringName, int] = panel.planner().plan().reserved_ingredients()

	# Pastry Time: the rhythm scene finishes by itself with every note hit.
	PastryTimeScene.auto_finish_hit_fraction = 1.0
	panel.press_pastry_time()
	if panel.is_confirm_open():
		panel.confirm_start()
	assert_not_null(GameState.pending_shift, "the plan waits for the rhythm game")
	var results: ShiftResultsScene = await wait_for_scene(&"shift_results") as ShiftResultsScene
	assert_not_null(results, "the song ended on the results screen")
	PastryTimeScene.auto_finish_hit_fraction = -1.0
	var result: ShiftResult = results.get_result()
	assert_eq(result.grade, ShiftResult.Grade.PERFECT, "every note hit is Perfect")
	assert_null(GameState.pending_shift, "the plan is used up")

	# Consumed once on open, pastries on the shelves, every spoiling leftover in the compost; substance stays.
	var keep: Array[StringName] = _non_spoiling()
	var leftovers: Dictionary[StringName, int] = {}
	var kept: Dictionary[StringName, int] = {}
	for id: StringName in pantry_before:
		var left: int = pantry_before[id] - reserved.get(id, 0)
		if left > 0:
			if keep.has(id):
				kept[id] = left
			else:
				leftovers[id] = left
	assert_eq(GameState.ingredients, kept, "only non-spoiling ingredients stay in the pantry after a shift")
	assert_eq(GameState.compost, leftovers, "only the unreserved, spoiling ingredients spoiled")
	assert_eq(result.spoiled, leftovers)
	var baked: int = 0
	for line: YieldLine in result.lines:
		baked += line.total()
	assert_gt(baked, 1, "a Perfect batch bakes its base yield plus a bonus")
	assert_eq(GameState.get_crafted_count(&"plain_bun"), baked, "the pastries landed on the shelves")
	assert_true(GameState.shift_locked, "one preparation per day")
	assert_true(DayCycle.shop_available(), "the shop can open at its sign once Pastry Time ends")

	await wait_process_frames(2)
	results.skip_reveal()
	assert_true(results.is_continue_enabled())
	results.press_continue()
	bakery = await wait_for_scene(&"bakery")
	assert_not_null(bakery, "Continue goes home")
	await wait_process_frames(2)
	assert_eq(GameState.compost, leftovers, "nothing applied twice on the way home")
	assert_eq(GameState.get_crafted_count(&"plain_bun"), baked)
	bakery.open_table()
	panel = bakery.get_node("%PlanningPanel") as PlanningPanel
	assert_true(panel.is_locked(), "the table is locked until the next day")
	assert_false(panel.add_recipe(bun), "nothing can be planned while locked")
	panel.close()
	assert_true(GameState.door_used_today, "one expedition per day")

	# Go to sleep: the orders not collected are filled, unsold pastries spoil, the next day unlocks the door and the table.
	bakery = await sleep_until_tomorrow()
	assert_eq(GameState.day, 2)
	assert_false(GameState.shift_locked, "a new day unlocks the table")
	assert_false(GameState.door_used_today, "a new day unlocks the door")
	assert_eq(GameState.get_crafted_count(&"plain_bun"), 0, "every pastry was sold or composted")
	for id: StringName in leftovers:
		assert_eq(GameState.get_compost_count(id), leftovers[id], "the compost is kept")
	dungeon = await enter_dungeon(bakery)
	assert_not_null(dungeon, "the door opens again the next day")
	await walk_path(dungeon, dungeon.get_run().map.enumerate_paths()[0])
	assert_true(GameState.door_used_today)
	DialogueManager.timeline_started.disconnect(record)


func test_every_path_of_the_map_can_be_walked_and_visits_every_node_type() -> void:
	var paths: Array[Array] = map_data.enumerate_paths()
	assert_gt(paths.size(), 0, "the map has at least one route")
	var kinds_seen: Dictionary = {}
	for path: Array in paths:
		GameState.start_new_game()
		var deck_before: Array[CardData] = GameState.deck.duplicate()
		var bakery: Node = await route(&"bakery")
		var dungeon: DungeonRun = await enter_dungeon_on(map_seed)
		var brought: Dictionary[StringName, int] = await walk_path(dungeon, path)
		for entry: Variant in path:
			kinds_seen[(entry as MapNodeData).kind] = true
		var ids: Array = path.map(func(n: MapNodeData) -> StringName: return n.id)
		assert_eq(SceneRouter.current_scene_id, &"bakery", "path %s ends in the bakery" % [ids])
		assert_eq(GameState.deck, deck_before, "deck unchanged after path %s" % [ids])
		assert_eq(GameState.ingredients, brought, "everything gathered and won on path %s is home" % [ids])
	for kind: MapNodeData.Kind in MapNodeData.Kind.values():
		assert_true(kinds_seen.has(kind), "node kind %s visited" % MapNodeData.Kind.keys()[kind])


func test_every_path_reaches_the_bakery_skipping_every_hidden_feature() -> void:
	var paths: Array[Array] = map_data.enumerate_paths()
	for path: Array in paths:
		GameState.start_new_game()
		var deck_before: Array[CardData] = GameState.deck.duplicate()
		var bakery: Node = await route(&"bakery")
		var dungeon: DungeonRun = await enter_dungeon_on(map_seed)
		await walk_path(dungeon, path, false)
		var ids: Array = path.map(func(n: MapNodeData) -> StringName: return n.id)
		assert_eq(SceneRouter.current_scene_id, &"bakery", "path %s without features ends in the bakery" % [ids])
		assert_eq(GameState.deck, deck_before, "deck unchanged after path %s without features" % [ids])
