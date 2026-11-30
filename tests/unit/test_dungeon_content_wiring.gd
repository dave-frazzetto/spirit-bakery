extends GutTest
## The shipped dungeon data is wired to the real combat content (SDD 7.11, 8.3).


func test_reward_pool_holds_the_eleven_reward_cards() -> void:
	var pool: RewardPool = load("res://data/dungeon/reward_pool.tres")
	assert_eq(pool.cards.size(), 11)
	var rares: int = 0
	var mediums: int = 0
	for card: CardData in pool.cards:
		assert_not_null(card)
		if card.rarity == CardData.Rarity.RARE:
			rares += 1
		elif card.rarity == CardData.Rarity.MEDIUM:
			mediums += 1
	assert_eq(rares, 4, "four rare cards")
	assert_eq(mediums, 3, "three medium cards")


func test_every_combat_node_has_the_fixed_encounter() -> void:
	var map: DungeonMapData = load("res://data/dungeon/abyss_map.tres")
	var combats: int = 0
	for node: MapNodeData in map.nodes:
		if node.kind == MapNodeData.Kind.COMBAT:
			combats += 1
			assert_not_null(node.encounter, "%s has an encounter" % node.id)
			if node.encounter != null:
				assert_eq(node.encounter.resource_path, "res://data/encounters/abyss_trio.tres")
	assert_eq(combats, 4)
