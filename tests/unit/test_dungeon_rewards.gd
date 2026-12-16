extends GutTest
## RewardGenerator: offer size, no duplicates, rare frequency, small pools.

const TRIALS := 3000
## A map level deep enough for every rarity.
const DEEP := 6


func _offer(pool: RewardPool, seed_value: int) -> Array[CardData]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return RewardGenerator.new(pool).generate_offer(DEEP, rng)


func test_offer_has_three_distinct_cards() -> void:
	var pool: RewardPool = DungeonTestSupport.make_pool(4, 3, 4)
	for s: int in 200:
		var offer: Array[CardData] = _offer(pool, s)
		assert_eq(offer.size(), 3)
		for i: int in offer.size():
			for j: int in range(i + 1, offer.size()):
				assert_ne(offer[i], offer[j], "no duplicates in one offer")


func test_every_card_of_the_pool_can_appear() -> void:
	var pool: RewardPool = DungeonTestSupport.make_pool(4, 3, 4)
	var seen: Dictionary[CardData, bool] = {}
	for s: int in 500:
		for card: CardData in _offer(pool, s):
			seen[card] = true
	assert_eq(seen.size(), pool.cards.size())


func test_legendary_cards_are_never_offered() -> void:
	var pool: RewardPool = DungeonTestSupport.make_pool(4, 3, 4)
	var legendary: CardData = DungeonTestSupport.make_card("Legend", 1, CardData.Rarity.LEGENDARY)
	pool.cards.append(legendary)
	for s: int in 300:
		assert_false(_offer(pool, s).has(legendary))


func test_same_seed_gives_the_same_offer() -> void:
	var pool: RewardPool = DungeonTestSupport.make_pool(4, 3, 4)
	assert_eq(_offer(pool, 42), _offer(pool, 42))


func test_small_pools_give_smaller_offers() -> void:
	assert_eq(_offer(DungeonTestSupport.make_pool(2, 0, 0), 1).size(), 2)
	assert_eq(_offer(DungeonTestSupport.make_pool(1, 0, 0), 1).size(), 1)
	assert_eq(_offer(DungeonTestSupport.make_pool(0, 0, 1), 1).size(), 1, "only a rare: still offered")
	assert_eq(_offer(DungeonTestSupport.make_pool(1, 0, 3), 1).size(), 3, "short on commons: the rest fill in")


func test_empty_or_missing_pool_gives_no_offer() -> void:
	assert_eq(_offer(RewardPool.new(), 1).size(), 0)
	assert_eq(_offer(null, 1).size(), 0)
	var pool: RewardPool = DungeonTestSupport.make_pool(3, 0, 0)
	pool.cards.append(null)
	assert_eq(_offer(pool, 1).size(), 3, "null entries are ignored")


func test_same_resource_listed_twice_is_offered_once() -> void:
	var card: CardData = DungeonTestSupport.make_card("Twin")
	var pool := RewardPool.new()
	pool.cards = [card, card, DungeonTestSupport.make_card("Other")] as Array[CardData]
	assert_eq(_offer(pool, 3).size(), 2)


func test_offer_size_is_tunable() -> void:
	var pool: RewardPool = DungeonTestSupport.make_pool(6, 0, 0)
	pool.offer_size = 5
	assert_eq(_offer(pool, 1).size(), 5)


## Rule (SDD 6 FR-5): a token card is never offered, even if it sits in the pool.
func test_tokens_are_never_offered() -> void:
	var pool := RewardPool.new()
	var cards: Array[CardData] = []
	for i: int in 4:
		cards.append(DungeonTestSupport.make_card("Card %d" % i))
	var token: CardData = DungeonTestSupport.make_card("Token")
	token.token = true
	cards.append(token)
	pool.cards = cards
	var generator := RewardGenerator.new(pool)
	for s: int in TRIALS:
		var rng := RandomNumberGenerator.new()
		rng.seed = s
		assert_does_not_have(generator.generate_offer(1, rng, 5), token)


## Rule (ADR reward-pool-scans-data-cards...): the pool offers cards with in_reward_pool on, never a token, a hexed or a
## hidden or Legendary card, and it scans a folder when no card list is injected. The folder is a fixture written by the test.
func test_pool_honours_in_reward_pool_flag_and_scans_a_folder() -> void:
	var dir: String = "user://reward_pool_scan_test"
	DirAccess.make_dir_recursive_absolute(dir)
	var made: Dictionary[String, CardData] = {}
	for key: String in ["offered", "excluded", "token", "hexed", "hidden", "legendary"]:
		var card: CardData = DungeonTestSupport.make_card(key)
		card.in_reward_pool = key != "excluded"
		card.token = key == "token"
		card.hexed = key == "hexed"
		card.hidden = key == "hidden"
		if key == "legendary":
			card.rarity = CardData.Rarity.LEGENDARY
		assert_eq(ResourceSaver.save(card, dir + "/" + key + ".tres"), OK)
		made[key] = card
	var pool := RewardPool.new()
	pool.scan_dir = dir
	var names: Array[String] = []
	for card: CardData in pool.available_cards():
		names.append(card.display_name)
	assert_eq(names, ["offered"] as Array[String], "only the flagged, plain card of the folder")
	assert_eq(RewardPool.new().available_cards().size(), 0, "no scan folder and no cards: empty")
	var injected := RewardPool.new()
	injected.scan_dir = dir
	injected.cards = [made["excluded"], made["offered"]] as Array[CardData]
	assert_eq(injected.available_cards(), [made["offered"]] as Array[CardData], "an injected list replaces the scan and still honours the flag")
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir + "/" + f)
