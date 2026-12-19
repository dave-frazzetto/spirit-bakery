class_name DungeonTestSupport
extends RefCounted
## Helpers for the dungeon tests: plain cards, decks and the real map data.

const MAP_PATH := "res://data/dungeon/abyss_map.tscn"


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


## The shipped map, built fresh from its DungeonLayout scene, with every room hand-made: the recipes are cleared, so
## the old flow tests keep walking the hand-built rooms. [param stitched] keeps the recipes (rooms stitched at run time).
static func load_map(stitched: bool = false) -> DungeonMapData:
	var map: DungeonMapData = DungeonLayout.build(load(MAP_PATH) as PackedScene)
	if not stitched and map != null:
		for node: MapNodeData in map.nodes:
			node.recipe = null
	return map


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
