extends GutTest
## RewardGenerator GUARD tier: never a common, rare share rises with depth.

const TRIALS := 1500


func _pool() -> RewardPool:
	var pool: RewardPool = DungeonTestSupport.make_pool(6, 5, 5)
	pool.guard_rare_chance_base = 0.15
	pool.guard_rare_chance_per_level = 0.1
	pool.guard_rare_chance_max = 0.75
	return pool


func _rare_share(pool: RewardPool, depth: int) -> float:
	var rares: int = 0
	var total: int = 0
	for s: int in TRIALS:
		var rng := RandomNumberGenerator.new()
		rng.seed = s
		for card: CardData in RewardGenerator.new(pool).generate_offer(RewardGenerator.Tier.GUARD, depth, rng):
			total += 1
			if card.rarity == CardData.Rarity.RARE:
				rares += 1
	return float(rares) / float(maxi(total, 1))


func test_guard_offers_never_hold_a_common_or_a_duplicate() -> void:
	var pool: RewardPool = _pool()
	for s: int in 300:
		var rng := RandomNumberGenerator.new()
		rng.seed = s
		var offer: Array[CardData] = RewardGenerator.new(pool).generate_offer(RewardGenerator.Tier.GUARD, 1 + s % 5, rng)
		assert_eq(offer.size(), pool.offer_size)
		for card: CardData in offer:
			assert_ne(card.rarity, CardData.Rarity.COMMON)
		for i: int in offer.size():
			for j: int in range(i + 1, offer.size()):
				assert_ne(offer[i], offer[j])


func test_rare_share_rises_with_depth() -> void:
	var pool: RewardPool = _pool()
	var shallow: float = _rare_share(pool, 1)
	var deep: float = _rare_share(pool, 5)
	assert_gt(deep, shallow + 0.2, "deeper guards give more rares (%f vs %f)" % [shallow, deep])


func test_rare_chance_is_clamped_to_the_maximum() -> void:
	var generator := RewardGenerator.new(_pool())
	assert_almost_eq(generator.guard_rare_chance(1), 0.15, 0.0001)
	assert_almost_eq(generator.guard_rare_chance(100), 0.75, 0.0001)


func test_pool_without_rares_falls_back_on_uncommons_and_vice_versa() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var no_rares: Array[CardData] = RewardGenerator.new(DungeonTestSupport.make_pool(3, 4, 0)).generate_offer(RewardGenerator.Tier.GUARD, 9, rng)
	assert_eq(no_rares.size(), 3)
	var only_rares: Array[CardData] = RewardGenerator.new(DungeonTestSupport.make_pool(3, 0, 4)).generate_offer(RewardGenerator.Tier.GUARD, 1, rng)
	assert_eq(only_rares.size(), 3)
	for card: CardData in only_rares:
		assert_eq(card.rarity, CardData.Rarity.RARE)


func test_normal_tier_is_the_classic_offer() -> void:
	var pool: RewardPool = _pool()
	var a := RandomNumberGenerator.new()
	a.seed = 7
	var b := RandomNumberGenerator.new()
	b.seed = 7
	assert_eq(RewardGenerator.new(pool).generate_offer(RewardGenerator.Tier.NORMAL, 3, a), RewardGenerator.new(pool).generate(b))
