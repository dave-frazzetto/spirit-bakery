extends GutTest
## The prologue's data (PRD `prologue`): only invariants that survive tuning.

const SETTINGS_PATH := "res://data/dungeon/prologue.tres"


func test_prologue_settings_load_with_a_deck_and_a_valid_map() -> void:
	var settings: PrologueSettings = load(SETTINGS_PATH) as PrologueSettings
	assert_not_null(settings)
	assert_not_null(settings.deck, "the prologue has a deck")
	assert_false(settings.deck.cards.is_empty(), "the intro deck has cards")
	assert_not_null(settings.room, "the prologue has its room")
	var map: DungeonMapData = settings.build_map()
	assert_not_null(map, "the prologue map builds")
	assert_eq(map.validate(), PackedStringArray(), "the prologue map is valid")
	assert_false(map.get_start_nodes().is_empty())
	assert_gt(settings.start_health, 0)
	assert_true(SceneRouter.has_scene(settings.next_scene_id), "the prologue hands over to a known scene")


func test_intro_deck_cannot_form_a_sequence() -> void:
	# Sequences link a card to one costing 1 more, or through a Wildcard: one shared cost and no Wildcard means none.
	var cards: Array[CardData] = (load(SETTINGS_PATH) as PrologueSettings).deck.cards
	for card: CardData in cards:
		assert_eq(card.cost, cards[0].cost, "%s shares the deck's one cost" % card.resource_path)
		assert_false(card.wildcard, "%s is not a Wildcard" % card.resource_path)


func test_intro_deck_cards_never_reach_the_player_elsewhere() -> void:
	var pool: Array[CardData] = (load("res://data/dungeon/reward_pool.tres") as RewardPool).available_cards()
	var listed: Array[CardData] = CardLibrary.load_cards("res://data/cards")
	for card: CardData in (load(SETTINGS_PATH) as PrologueSettings).deck.cards:
		assert_true(card.hidden, "%s is hidden" % card.resource_path)
		assert_false(card.in_reward_pool, "%s is not flagged for rewards" % card.resource_path)
		assert_false(pool.has(card), "%s is not in the reward pool" % card.resource_path)
		assert_false(listed.has(card), "%s is in no card list" % card.resource_path)
