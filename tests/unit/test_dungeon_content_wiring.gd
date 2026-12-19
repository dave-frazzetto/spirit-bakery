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


func test_every_map_encounter_fits_the_enemy_cap() -> void:
	var cap: int = CombatSettings.new().max_living_enemies
	var map: DungeonMapData = DungeonTestSupport.load_map()
	for node: MapNodeData in map.nodes:
		for enc: EncounterData in node.guard_encounters + node.optional_encounters:
			assert_not_null(enc, "%s: no empty encounter slot" % node.id)
			if enc != null:
				assert_between(enc.enemies.size(), 1, cap, "%s: %s fits the cap" % [node.id, enc.display_name])
