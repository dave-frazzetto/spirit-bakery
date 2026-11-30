extends GutTest
## The shipped dungeon data is wired to the real combat content (SDD 7.11, 8.3).


func test_reward_pool_holds_real_cards() -> void:
	var pool: RewardPool = load("res://data/dungeon/reward_pool.tres")
	assert_false(pool.cards.is_empty(), "there is something to win")
	for card: CardData in pool.cards:
		assert_not_null(card, "no empty slot in the reward pool")


func test_every_combat_node_has_an_encounter() -> void:
	var map: DungeonMapData = DungeonTestSupport.load_map()
	var combats: int = 0
	for node: MapNodeData in map.nodes:
		if node.kind == MapNodeData.Kind.COMBAT:
			combats += 1
			assert_not_null(node.encounter, "%s has an encounter" % node.id)
			if node.encounter != null:
				assert_false(node.encounter.enemies.is_empty(), "%s has someone to fight" % node.id)
	assert_gt(combats, 0)
