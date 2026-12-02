extends GutTest
## The shipped dungeon data is wired to the real combat content (SDD 7.11, 8.3).


func test_reward_pool_holds_real_cards() -> void:
	var pool: RewardPool = load("res://data/dungeon/reward_pool.tres")
	assert_false(pool.cards.is_empty(), "there is something to win")
	for card: CardData in pool.cards:
		assert_not_null(card, "no empty slot in the reward pool")


func test_final_node_has_a_boss_encounter_override() -> void:
	var map: DungeonMapData = DungeonTestSupport.load_map()
	for node: MapNodeData in map.nodes:
		if node.is_final:
			assert_false(node.guard_encounters.is_empty(), "the final node names its boss")
			assert_not_null(node.guard_encounters[0])
			assert_false(node.guard_encounters[0].enemies.is_empty(), "the boss fight has enemies")
