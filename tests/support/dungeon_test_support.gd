class_name DungeonTestSupport
extends RefCounted
## Helpers for the dungeon tests: plain cards, decks and the real map data.

const MAP_SETTINGS_PATH := "res://data/dungeon/map_generation_settings.tres"


static func make_card(card_name: String, cost: int = 1, rarity: CardData.Rarity = CardData.Rarity.COMMON, amount: int = 3) -> CardData:
	var card := CardData.new()
	card.display_name = card_name
	card.cost = cost
	card.rarity = rarity
	var effect := DungeonTestEffect.new()
	effect.amount = amount
	card.effects = [effect] as Array[CardEffect]
	return card


## A deck of distinct cards named "Card 0", "Card 1", ...
static func make_deck(count: int) -> Array[CardData]:
	var deck: Array[CardData] = []
	for i: int in count:
		deck.append(make_card("Card %d" % i, i % 5, CardData.Rarity.COMMON, i + 1))
	return deck


## The shipped map settings.
static func map_settings() -> MapGenerationSettings:
	return load(MAP_SETTINGS_PATH) as MapGenerationSettings


## A map generated from [param run_seed] with the shipped settings (its stitched rooms keep their recipes). The same seed
## always gives the same map.
static func load_map(run_seed: int = 1) -> DungeonMapData:
	var built: MapBuilder.Built = MapBuilder.build(map_settings(), run_seed)
	return built.map if built != null else null


## The first run seed (from [param first_seed]) whose map has a middle node of every kind in [param kinds] (the final room
## not counted), so a test that needs a shop or a cauldron always finds one. -1 when none of the next 300 seeds has them.
static func seed_with(kinds: Array[MapNodeData.Kind], first_seed: int = 1) -> int:
	for run_seed: int in range(first_seed, first_seed + 300):
		var map: DungeonMapData = load_map(run_seed)
		if map == null:
			continue
		var missing: int = 0
		for kind: MapNodeData.Kind in kinds:
			if first_node_of(map, kind) == null:
				missing += 1
		if missing == 0:
			return run_seed
	return -1


## The first node (by level, then id) of [param kind] that is not the final room, or null.
static func first_node_of(map: DungeonMapData, kind: MapNodeData.Kind) -> MapNodeData:
	var best: MapNodeData = null
	for node: MapNodeData in map.nodes:
		if node.kind != kind or node.is_final:
			continue
		if best == null or node.level < best.level or (node.level == best.level and String(node.id) < String(best.id)):
			best = node
	return best


## A pool with the given number of cards of each rarity.
static func make_pool(commons: int, uncommons: int, rares: int) -> RewardPool:
	var pool := RewardPool.new()
	var cards: Array[CardData] = []
	for i: int in commons:
		cards.append(make_card("Common %d" % i))
	for i: int in uncommons:
		cards.append(make_card("Uncommon %d" % i, 1, CardData.Rarity.UNCOMMON))
	for i: int in rares:
		cards.append(make_card("Rare %d" % i, 1, CardData.Rarity.RARE))
	pool.cards = cards
	return pool


## A combat result as the combat scene would report it.
static func make_result(won: bool, health: int) -> CombatResult:
	var result := CombatResult.new()
	result.won = won
	result.health = health
	return result
