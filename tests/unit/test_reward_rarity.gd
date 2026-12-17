extends GutTest
## RewardGenerator rarity by map depth (SDD dreams card pool FR-25): same curve for every fight and the shop.

const TRIALS := 1500


func _pool(commons: int = 8, uncommons: int = 8, rares: int = 8) -> RewardPool:
	var pool: RewardPool = DungeonTestSupport.make_pool(commons, uncommons, rares)
	pool.uncommon_per_level = 0.1
	pool.uncommon_cap = 0.4
	pool.rare_per_level = 0.05
	pool.rare_cap = 0.2
	pool.common_only_levels = 0
	return pool


func _offer(pool: RewardPool, level: int, seed_value: int) -> Array[CardData]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return RewardGenerator.new(pool).generate_offer(level, rng)


func _count(pool: RewardPool, level: int, rarity: CardData.Rarity) -> int:
	var hits: int = 0
	for s: int in TRIALS:
		for card: CardData in _offer(pool, level, s):
			hits += 1 if card.rarity == rarity else 0
	return hits


func test_level_one_offers_only_commons() -> void:
	assert_eq(_count(_pool(), 1, CardData.Rarity.UNCOMMON) + _count(_pool(), 1, CardData.Rarity.RARE), 0)


func test_level_two_never_offers_a_rare() -> void:
	assert_eq(_count(_pool(), 2, CardData.Rarity.RARE), 0)
	assert_gt(_count(_pool(), 2, CardData.Rarity.UNCOMMON), 0)


func test_common_only_levels_roll_no_uncommon_or_rare_and_the_ramp_resumes_after() -> void:
	var pool: RewardPool = _pool()
	pool.common_only_levels = 3
	var generator := RewardGenerator.new(pool)
	for level: int in [0, 1, 2, 3]:
		assert_eq(generator.rarity_chances(level), Vector2.ZERO, "level %d is common only" % level)
	assert_eq(_count(pool, 3, CardData.Rarity.UNCOMMON) + _count(pool, 3, CardData.Rarity.RARE), 0)
	var after: Vector2 = generator.rarity_chances(4)
	assert_almost_eq(after.x, pool.uncommon_per_level * 3.0, 0.0001, "the ramp itself is unchanged")
	assert_almost_eq(after.y, pool.rare_per_level * 2.0, 0.0001)
	assert_gt(_count(pool, 4, CardData.Rarity.UNCOMMON), 0)


func test_chances_follow_the_formula_and_caps() -> void:
	var pool: RewardPool = _pool()
	var generator := RewardGenerator.new(pool)
	for level: int in [0, 1, 2, 3, 5, 10, 100]:
		var expected_u: float = clampf(pool.uncommon_per_level * float(level - 1), 0.0, pool.uncommon_cap)
		var expected_r: float = clampf(pool.rare_per_level * float(level - 2), 0.0, pool.rare_cap)
		var chances: Vector2 = generator.rarity_chances(level)
		assert_almost_eq(chances.x, expected_u, 0.0001, "uncommon at level %d" % level)
		assert_almost_eq(chances.y, expected_r, 0.0001, "rare at level %d" % level)
		assert_lte(chances.x + chances.y, 1.0)


func test_sampled_shares_near_the_capped_chances() -> void:
	var pool: RewardPool = _pool()
	var chances: Vector2 = RewardGenerator.new(pool).rarity_chances(50)
	var total: float = float(TRIALS * pool.offer_size)
	var rare: float = _count(pool, 50, CardData.Rarity.RARE) / total
	var uncommon: float = _count(pool, 50, CardData.Rarity.UNCOMMON) / total
	assert_almost_eq(rare, chances.y, 0.05)
	assert_almost_eq(uncommon, chances.x, 0.05)


func test_empty_rarity_falls_back_down_then_up() -> void:
	var no_rares: RewardPool = _pool(4, 4, 0)
	assert_eq(_offer(no_rares, 50, 1).size(), no_rares.offer_size)
	assert_eq(_count(no_rares, 50, CardData.Rarity.RARE), 0)
	var only_rares: RewardPool = _pool(0, 0, 4)
	assert_eq(_offer(only_rares, 1, 1).size(), only_rares.offer_size, "only rares: still an offer")
	var no_commons: RewardPool = _pool(0, 4, 0)
	assert_eq(_offer(no_commons, 1, 1).size(), no_commons.offer_size, "common empty falls back upward")


func test_no_duplicates_small_pool_and_determinism() -> void:
	var pool: RewardPool = _pool(4, 3, 4)
	for s: int in 200:
		var offer: Array[CardData] = _offer(pool, 8, s)
		for i: int in offer.size():
			for j: int in range(i + 1, offer.size()):
				assert_ne(offer[i], offer[j])
	assert_eq(_offer(_pool(1, 1, 0), 3, 1).size(), 2, "a small pool gives a smaller offer")
	assert_eq(_offer(pool, 8, 42), _offer(pool, 8, 42))


func test_explicit_size_overrides_the_pool_offer_size() -> void:
	var rng := RandomNumberGenerator.new()
	assert_eq(RewardGenerator.new(_pool()).generate_offer(3, rng, 5).size(), 5)


func test_forced_rarities_replace_the_rolls_slot_by_slot() -> void:
	var rng := RandomNumberGenerator.new()
	var forced: Array[int] = [CardData.Rarity.RARE, CardData.Rarity.UNCOMMON, CardData.Rarity.COMMON]
	for level: int in [1, 9]:
		var rarities: Array = RewardGenerator.new(_pool()).generate_offer(level, rng, 3, forced).map(
				func(card: CardData) -> int: return card.rarity)
		rarities.sort()
		forced.sort()
		assert_eq(rarities, Array(forced), "level %d" % level)
