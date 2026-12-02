extends GutTest
## RewardGenerator: offer size, no duplicates, rare frequency, small pools.

const TRIALS := 3000


func _offer(pool: RewardPool, seed_value: int) -> Array[CardData]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return RewardGenerator.new(pool).generate(rng)


func test_offer_has_three_distinct_cards() -> void:
	var pool: RewardPool = DungeonTestSupport.make_pool(4, 3, 4)
	for s: int in 200:
		var offer: Array[CardData] = _offer(pool, s)
		assert_eq(offer.size(), 3)
		for i: int in offer.size():
			for j: int in range(i + 1, offer.size()):
				assert_ne(offer[i], offer[j], "no duplicates in one offer")


func test_about_one_offer_in_three_has_a_rare_and_never_two() -> void:
	var pool: RewardPool = DungeonTestSupport.make_pool(4, 3, 4)
	var with_rare: int = 0
	for s: int in TRIALS:
		var rares: int = 0
		for card: CardData in _offer(pool, s):
			if card.rarity == CardData.Rarity.RARE:
				rares += 1
		assert_lte(rares, 1, "at most one rare per offer")
		if rares > 0:
			with_rare += 1
	var share: float = float(with_rare) / TRIALS
	assert_almost_eq(share, 1.0 / 3.0, 0.04, "rare share %.3f" % share)


func test_rare_chance_is_tunable() -> void:
	var pool: RewardPool = DungeonTestSupport.make_pool(4, 3, 4)
	pool.rare_offer_chance = 0.0
	for s: int in 100:
		for card: CardData in _offer(pool, s):
			assert_ne(card.rarity, CardData.Rarity.RARE)
	pool.rare_offer_chance = 1.0
	for s: int in 100:
		var rares: int = 0
		for card: CardData in _offer(pool, s):
			rares += 1 if card.rarity == CardData.Rarity.RARE else 0
		assert_eq(rares, 1)


func test_every_card_of_the_pool_can_appear() -> void:
	var pool: RewardPool = DungeonTestSupport.make_pool(4, 3, 4)
	var seen: Dictionary[CardData, bool] = {}
	for s: int in 500:
		for card: CardData in _offer(pool, s):
			seen[card] = true
	assert_eq(seen.size(), pool.cards.size())


func test_commons_are_offered_more_often_than_uncommons() -> void:
	var pool: RewardPool = DungeonTestSupport.make_pool(3, 3, 0)
	var commons: int = 0
	var uncommons: int = 0
	for s: int in 1000:
		for card: CardData in _offer(pool, s):
			if card.rarity == CardData.Rarity.COMMON:
				commons += 1
			else:
				uncommons += 1
	assert_gt(commons, uncommons)


func test_same_seed_gives_the_same_offer() -> void:
	var pool: RewardPool = DungeonTestSupport.make_pool(4, 3, 4)
	assert_eq(_offer(pool, 42), _offer(pool, 42))


func test_small_pools_give_smaller_offers() -> void:
	assert_eq(_offer(DungeonTestSupport.make_pool(2, 0, 0), 1).size(), 2)
	assert_eq(_offer(DungeonTestSupport.make_pool(1, 0, 0), 1).size(), 1)
	assert_eq(_offer(DungeonTestSupport.make_pool(0, 0, 1), 1).size(), 1, "only a rare: still offered")
	assert_eq(_offer(DungeonTestSupport.make_pool(1, 0, 3), 1).size(), 3, "short on commons: rares fill in")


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


## Share of [param school] among the cards offered over [constant TRIALS] seeded offers of [param pool] to [param deck].
func _school_share(pool: RewardPool, deck: Array[CardData], school: CardData.School) -> float:
	var hits: int = 0
	var total: int = 0
	var generator := RewardGenerator.new(pool, deck)
	for s: int in TRIALS:
		var rng := RandomNumberGenerator.new()
		rng.seed = s
		for card: CardData in generator.generate(rng):
			total += 1
			hits += 1 if card.school == school else 0
	return float(hits) / float(maxi(total, 1))


## Rule (PRD dream-deck): offers lean toward the dream schools already in the deck; an empty deck (or a weight of 0)
## gives no lean; basic (school NONE) cards in the deck change nothing.
func test_school_affinity_favours_the_decks_school() -> void:
	var pool := RewardPool.new()
	var cards: Array[CardData] = []
	for i: int in 6:
		var lull: CardData = DungeonTestSupport.make_card("Lullaby %d" % i)
		lull.school = CardData.School.LULLABY
		cards.append(lull)
		var lucid: CardData = DungeonTestSupport.make_card("Lucid %d" % i)
		lucid.school = CardData.School.LUCID
		cards.append(lucid)
	pool.cards = cards
	pool.rare_offer_chance = 0.0
	var neutral: float = _school_share(pool, [], CardData.School.LULLABY)
	assert_almost_eq(neutral, 0.5, 0.05, "no lean without school cards (%.3f)" % neutral)
	var basics: Array[CardData] = [DungeonTestSupport.make_card("Pinch"), DungeonTestSupport.make_card("Pinch")]
	assert_almost_eq(_school_share(pool, basics, CardData.School.LULLABY), neutral, 0.0001, "basic cards change nothing")
	var deck: Array[CardData] = [cards[0], cards[2], cards[4]]
	var leaning: float = _school_share(pool, deck, CardData.School.LULLABY)
	assert_gt(leaning, neutral + 0.1, "three Lullaby cards make Lullaby offers more likely (%.3f)" % leaning)
	pool.school_weight_per_card = 0.0
	assert_almost_eq(_school_share(pool, deck, CardData.School.LULLABY), neutral, 0.0001, "weight 0: no lean")
