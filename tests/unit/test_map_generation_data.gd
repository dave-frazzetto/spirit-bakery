extends GutTest
## The shipped map settings (data/dungeon/map_generation_settings.tres): only invariants that survive any tuning.

const SETTINGS_PATH := "res://data/dungeon/map_generation_settings.tres"


func test_the_settings_load_with_every_part_a_map_needs() -> void:
	var s: MapGenerationSettings = load(SETTINGS_PATH) as MapGenerationSettings
	assert_not_null(s)
	assert_not_null(s.edge)
	assert_not_null(s.edge.room, "the edge keeps its hand-made room")
	assert_not_null(s.final)
	assert_true(s.final.is_final)
	assert_not_null(s.final.recipe, "the final room is stitched")
	assert_not_null(s.combat_recipe)
	assert_not_null(s.perk_recipe)
	assert_not_null(s.reward_pool)
	assert_false(s.stages.is_empty())
	assert_gte(s.levels, 4)


func test_the_edge_room_has_as_many_doors_as_the_settings_say() -> void:
	var s: MapGenerationSettings = load(SETTINGS_PATH) as MapGenerationSettings
	var room: RoomLayout = s.edge.room.instantiate() as RoomLayout
	assert_eq(room.find_all(ExitDoor).size(), s.edge_doors, "the second level is as wide as the edge's doors")
	room.free()


func test_every_run_seed_gives_a_map_that_passes_the_check_and_is_the_same_again() -> void:
	var s: MapGenerationSettings = load(SETTINGS_PATH) as MapGenerationSettings
	for run_seed: int in range(1, 121):
		var built: MapBuilder.Built = MapBuilder.build(s, run_seed)
		assert_not_null(built, "run seed %d builds a map" % run_seed)
		if built == null:
			continue
		assert_eq(MapCheck.validate(built.map, s), PackedStringArray(), "run seed %d" % run_seed)
		assert_eq(MapKit.signature(built.map), MapKit.signature(MapBuilder.build(s, run_seed).map), "run seed %d is stable" % run_seed)
		assert_lt(built.attempts, s.max_attempts, "run seed %d needs no last-ditch retry" % run_seed)


func test_the_levels_have_rows_in_the_room_tables() -> void:
	var s: MapGenerationSettings = load(SETTINGS_PATH) as MapGenerationSettings
	var gen: GenerationSettings = s.combat_recipe.settings
	for level: int in range(1, s.levels + 1):
		assert_not_null(gen.stage_for(int(MapNodeData.Kind.COMBAT), level), "a combat room table row for level %d" % level)
		var rng := RandomNumberGenerator.new()
		assert_not_null(s.combat_recipe.ramp.pick(level, true, rng, [] as Array[EncounterData]), "the encounter ramp has a guard for level %d" % level)
