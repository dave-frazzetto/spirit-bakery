extends GutTest
## The central generation table: which row rules a room by scenario and progression, what the rows make the generator
## do (fight counts, gathering spots, wells, cosmetic density), and that a retuned table changes the fingerprint.
## In-memory tables only, never the values of data/dungeon/generation_settings.tres.


func _stage(from_level: int, fights: Vector2i = Vector2i(4, 4)) -> RoomStage:
	var stage := RoomStage.new()
	stage.from_level = from_level
	stage.fights = fights
	stage.well_chance = 0.0
	return stage


func _scenario(kind: MapNodeData.Kind, levels: Array[int]) -> RoomScenario:
	var scenario := RoomScenario.new()
	scenario.kind = kind
	for level: int in levels:
		scenario.stages.append(_stage(level))
	return scenario


func test_the_row_is_the_last_one_that_has_started() -> void:
	var scenario: RoomScenario = _scenario(MapNodeData.Kind.MINIBOSS, [4, 1, 2])
	assert_eq(scenario.stage_for(1).from_level, 1)
	assert_eq(scenario.stage_for(3).from_level, 2, "between two rows the earlier one holds")
	assert_eq(scenario.stage_for(4).from_level, 4)
	assert_eq(scenario.stage_for(40).from_level, 4, "past the last row the last one holds")
	assert_eq(scenario.stage_for(0).from_level, 1, "before the first row the first one holds")
	assert_null(RoomScenario.new().stage_for(2), "no rows, no stage")


func test_a_kind_without_a_scenario_has_no_table() -> void:
	var settings := GenerationSettings.new()
	var miniboss: RoomScenario = _scenario(MapNodeData.Kind.MINIBOSS, [1])
	var altar: RoomScenario = _scenario(MapNodeData.Kind.ALTAR, [1])
	altar.stages[0].fights = Vector2i(6, 6)
	settings.scenarios = [miniboss, altar] as Array[RoomScenario]
	assert_eq(settings.stage_for(MapNodeData.Kind.ALTAR, 2).fights, Vector2i(6, 6), "its own table")
	assert_eq(settings.stage_for(MapNodeData.Kind.MINIBOSS, 2).fights, Vector2i(4, 4), "the miniboss table")
	assert_null(settings.stage_for(MapNodeData.Kind.SHOP, 2), "no table for a kind no scenario names")
	assert_null(GenerationSettings.new().stage_for(MapNodeData.Kind.MINIBOSS, 2), "nothing at all")


func test_wells_are_possible_when_any_row_of_the_scenario_has_a_chance() -> void:
	var settings := GenerationSettings.new()
	var combat: RoomScenario = _scenario(MapNodeData.Kind.MINIBOSS, [1, 3])
	settings.scenarios = [combat] as Array[RoomScenario]
	assert_false(settings.can_have_well(MapNodeData.Kind.MINIBOSS))
	combat.stages[1].well_chance = 0.4
	assert_true(settings.can_have_well(MapNodeData.Kind.MINIBOSS), "a later row may have wells")
	assert_false(settings.can_have_well(MapNodeData.Kind.CAMPFIRE), "an uncovered kind has no table, so no well")


func test_the_fight_count_of_a_room_comes_from_its_row() -> void:
	var recipe: RoomRecipe = SectionKit.recipe()
	var stages: Array[RoomStage] = recipe.settings.scenarios[0].stages
	stages[0].fights = Vector2i(3, 5)
	var seen: Dictionary[int, bool] = {}
	for s: int in 60:
		var plan: RoomPlan = RoomGenerator.generate(s, 1, 1, false, recipe, SectionKit.KIND)
		if plan == null:
			continue
		assert_between(plan.fights, 3, 5, "within the row's range")
		seen[plan.fights] = true
	assert_gt(seen.size(), 1, "a range gives rooms of different sizes")
	var deeper: RoomPlan = null
	for s: int in 30:
		deeper = RoomGenerator.generate(s, 4, 1, false, recipe, SectionKit.KIND)
		if deeper != null:
			break
	assert_not_null(deeper)
	assert_eq(deeper.fights, stages[2].fights.x, "a deeper room follows its own row")


func test_the_gathering_spot_range_limits_what_is_kept() -> void:
	var recipe: RoomRecipe = SectionKit.recipe()
	for stage: RoomStage in recipe.settings.scenarios[0].stages:
		stage.gather_spots = Vector2i(0, 0)
	for s: int in 20:
		var plan: RoomPlan = RoomGenerator.generate(s, 3, 1, false, recipe, SectionKit.KIND)
		if plan == null:
			continue
		for slot: Vector2i in plan.kept_spots:
			assert_eq(slot.x, 0, "only the one at the entrance, which always stays")


func test_the_well_chance_decides_wells() -> void:
	var recipe: RoomRecipe = SectionKit.recipe()
	for stage: RoomStage in recipe.settings.scenarios[0].stages:
		stage.well_chance = 1.0
	var with_well: int = 0
	var rooms: int = 0
	for s: int in 40:
		var plan: RoomPlan = RoomGenerator.generate(s, 3, 1, false, recipe, SectionKit.KIND)
		if plan == null:
			continue
		rooms += 1
		if plan.well != Vector2i(-1, -1):
			with_well += 1
	assert_gt(rooms, 5)
	assert_gt(with_well, 0, "a sure chance gives wells where the layout has a candidate spot")


func test_cosmetic_density_scales_the_props() -> void:
	var recipe: RoomRecipe = SectionKit.recipe()
	var plan: RoomPlan = null
	for s: int in 30:
		plan = RoomGenerator.generate(s, 3, 1, false, recipe, SectionKit.KIND)
		if plan != null:
			break
	assert_not_null(plan)
	var library := CosmeticPropLibrary.new()
	var prop := CosmeticProp.new()
	prop.id = &"p"
	prop.biomes = DungeonBiome.Kind.FOREST
	library.props = [prop] as Array[CosmeticProp]
	var slot := SectionInfo.CosmeticSlotInfo.new()
	slot.fill_chance = 1.0
	slot.max_size = 3
	plan.placed[0].info.cosmetics = [slot] as Array[SectionInfo.CosmeticSlotInfo]
	plan.cosmetic_density = 0.0
	assert_true(CosmeticPicker.pick(plan, library).is_empty(), "density 0: bare room")


func test_retuning_the_table_changes_the_fingerprint() -> void:
	var settings: GenerationSettings = SectionKit.settings()
	var before: int = settings.fingerprint()
	settings.scenarios[0].stages[1].fights = Vector2i(5, 6)
	var after_row: int = settings.fingerprint()
	assert_ne(after_row, before, "a row value")
	settings.max_attempts += 1
	assert_ne(settings.fingerprint(), after_row, "a global value")


func test_the_final_room_has_its_own_table_else_the_combat_one() -> void:
	var settings := GenerationSettings.new()
	var combat: RoomScenario = _scenario(MapNodeData.Kind.MINIBOSS, [1])
	settings.scenarios = [combat] as Array[RoomScenario]
	assert_eq(settings.stage_for(MapNodeData.Kind.MINIBOSS, 7, true).fights, Vector2i(4, 4), "no final table: the kind's own")
	var final: RoomScenario = _scenario(MapNodeData.Kind.MINIBOSS, [1])
	final.stages[0].fights = Vector2i(7, 7)
	final.stages[0].well_chance = 1.0
	settings.final_scenario = final
	assert_eq(settings.stage_for(MapNodeData.Kind.MINIBOSS, 7, true).fights, Vector2i(7, 7), "the final table")
	assert_eq(settings.stage_for(MapNodeData.Kind.MINIBOSS, 7).fights, Vector2i(4, 4), "a plain room keeps its own")
	assert_false(settings.can_have_well(MapNodeData.Kind.MINIBOSS), "no well in the kind's table")
	assert_true(settings.can_have_well(MapNodeData.Kind.MINIBOSS, true), "the final table has one")


func test_retuning_the_final_table_changes_the_fingerprint() -> void:
	var settings := GenerationSettings.new()
	settings.final_scenario = _scenario(MapNodeData.Kind.MINIBOSS, [1])
	var before: int = settings.fingerprint()
	settings.final_scenario.stages[0].fights = Vector2i(9, 9)
	assert_ne(settings.fingerprint(), before, "a saved run notices the new final table")
