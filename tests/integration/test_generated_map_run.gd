extends PlaythroughTest
## A dungeon run plays a map generated from the run's seed (PRD generated-dungeon-map): the same seed gives the same map,
## another seed another one, and Continue rebuilds the saved map from its seed instead of loading a scene.

const SEED_A := 11
const SEED_B := 12


func before_each() -> void:
	await super.before_each()
	# The real starter deck: cards made in memory have no file, so a run holding them cannot be saved.
	GameState.set_deck((load(GameState.NEW_GAME_CONFIG_PATH) as NewGameConfig).get_starting_cards())


func test_the_run_plays_the_map_of_its_seed() -> void:
	var dungeon: DungeonRun = await enter_dungeon_on(SEED_A)
	assert_eq(MapKit.signature(dungeon.get_run().map), MapKit.signature(DungeonTestSupport.load_map(SEED_A)), "the map of seed A")
	assert_eq(dungeon.get_run().current_node_id, &"n0_edge", "it starts at the edge")
	assert_eq(dungeon.get_map_seed(), SEED_A)
	assert_eq(LiveSession.run.get_map_seed(), SEED_A, "the debug menu can read it")


func test_another_seed_is_another_map() -> void:
	var dungeon: DungeonRun = await enter_dungeon_on(SEED_A)
	var first: String = MapKit.signature(dungeon.get_run().map)
	dungeon = await enter_dungeon_on(SEED_B)
	assert_ne(MapKit.signature(dungeon.get_run().map), first, "seed B builds another map")


func test_a_normal_run_gets_a_map_that_passes_the_check() -> void:
	var dungeon: DungeonRun = await open_dungeon()
	assert_eq(MapCheck.validate(dungeon.get_run().map, DungeonTestSupport.map_settings()), PackedStringArray(), "a random map is valid")


func test_continue_rebuilds_the_saved_map_from_its_seed() -> void:
	var dungeon: DungeonRun = await enter_dungeon_on(SEED_A)
	var map: DungeonMapData = dungeon.get_run().map
	var saved: Dictionary = dungeon._save_provider()
	assert_false(saved.has(SaveScenes.KEY_CONTINUE_AS), "a generated run can be saved")
	assert_eq(int(saved["map_seed"]), SEED_A, "the save holds the seed, not the map")
	assert_false(saved.has("map"), "and no map path")
	saved = JSON.parse_string(JSON.stringify(saved))
	assert_eq(SaveScenes.validate_resume(&"dungeon", saved), "", "the save can be resumed")
	var resumed: DungeonRun = await route(&"dungeon", {DungeonRun.KEY_INSTANT: true, SaveScenes.KEY_RESUME: saved}) as DungeonRun
	await wait_for_state(resumed, [DungeonRun.State.EXPLORING, DungeonRun.State.REWARD] as Array[DungeonRun.State])
	assert_eq(MapKit.signature(resumed.get_run().map), MapKit.signature(map), "the same map comes back")
	assert_eq(resumed.get_run().current_node_id, &"n0_edge", "at the same room")


## Through the whole save: the hidden ingredient of the edge's grass is in the pantry once, before and after Continue.
func test_continue_keeps_the_hidden_ingredient_taken() -> void:
	var dungeon: DungeonRun = null
	for map_seed: int in range(SEED_A, SEED_A + 20):
		# Not [method enter_dungeon_on]: it reseeds the run after its room is built, and the place comes from the run's seed.
		dungeon = await route(&"dungeon", {DungeonRun.KEY_INSTANT: true, DungeonRun.KEY_MAP_SEED: map_seed}) as DungeonRun
		await wait_for_state(dungeon, [DungeonRun.State.EXPLORING] as Array[DungeonRun.State])
		if dungeon.get_world().get_hidden_ingredient() != null:
			break
	var hidden: HiddenIngredient = dungeon.get_world().get_hidden_ingredient()
	assert_not_null(hidden, "one of the seeds hides something at the edge")
	if hidden == null:
		return
	var at: Vector3 = hidden.global_position
	var id: StringName = hidden.ingredient.id
	var had: int = GameState.ingredients.get(id, 0)
	assert_false(dungeon.get_world().take_hidden_ingredient().is_empty())
	assert_gt(GameState.ingredients.get(id, 0), had, "it reaches the pantry")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(dungeon._save_provider()))
	var resumed: DungeonRun = await route(&"dungeon", {DungeonRun.KEY_INSTANT: true, SaveScenes.KEY_RESUME: saved}) as DungeonRun
	await wait_for_state(resumed, [DungeonRun.State.EXPLORING, DungeonRun.State.REWARD] as Array[DungeonRun.State])
	assert_eq(resumed.get_world().get_hidden_ingredient().global_position, at, "the same room")
	assert_true(resumed.get_world().take_hidden_ingredient().is_empty(), "and nothing in the grass any more")


func test_a_save_of_changed_map_settings_is_dropped() -> void:
	var dungeon: DungeonRun = await enter_dungeon_on(SEED_A)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(dungeon._save_provider()))
	saved["map_settings"] = int(saved["map_settings"]) + 1
	assert_string_contains(SaveScenes.validate_resume(&"dungeon", saved), "map settings changed")


func test_the_prologue_is_a_one_room_map_that_cannot_be_saved() -> void:
	var prologue: DungeonRun = await route(&"prologue", {DungeonRun.KEY_INSTANT: true}) as DungeonRun
	assert_not_null(prologue, "the prologue opens")
	var map: DungeonMapData = prologue.get_run().map
	assert_eq(map.nodes.size(), 1, "one room")
	assert_true(map.nodes[0].is_final)
