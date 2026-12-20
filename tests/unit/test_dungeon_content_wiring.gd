extends GutTest
## The shipped dungeon data is wired to the real combat content (SDD 7.11, 8.3).


func test_reward_pool_holds_real_cards() -> void:
	var pool: RewardPool = load("res://data/dungeon/reward_pool.tres")
	assert_false(pool.available_cards().is_empty(), "there is something to win")


func test_the_final_node_is_stitched_and_the_boss_section_names_its_boss() -> void:
	var map: DungeonMapData = DungeonTestSupport.load_map()
	var bosses: int = 0
	for node: MapNodeData in map.nodes:
		if node.is_final:
			assert_not_null(node.recipe, "the final room is stitched around the boss section")
			for info: SectionInfo in node.recipe.library.get_infos():
				if info.has_role("boss"):
					bosses += 1
					assert_not_null(info.boss_encounter, "%s names its boss fight" % info.id)
					assert_false(info.boss_encounter.enemies.is_empty(), "the boss fight has enemies")
	assert_gt(bosses, 0, "the library has a boss section")


func test_every_ramp_encounter_fits_the_enemy_cap() -> void:
	var cap: int = CombatSettings.new().max_living_enemies
	var settings: MapGenerationSettings = DungeonTestSupport.map_settings()
	for recipe: RoomRecipe in [settings.perk_recipe, settings.miniboss_recipe]:
		assert_gt(recipe.ramp.entries.size(), 0, "the recipe has an encounter ramp")
		for entry: EncounterRampEntry in recipe.ramp.entries:
			assert_not_null(entry.encounter, "no empty encounter in the ramp")
			if entry.encounter != null:
				assert_between(entry.encounter.enemies.size(), 1, cap, "%s fits the cap" % entry.encounter.display_name)
