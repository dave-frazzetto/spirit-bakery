extends GutTest
## RewardGenerator rarity: a base chance plus two pity counters ([RarityPity]), clamped by the room's ceiling
## ([RewardPool] tables by map level). Numbers come from the pool built here, never from data/.

const TRIALS := 1500


func _pool(commons: int = 8, uncommons: int = 8, rares: int = 8) -> RewardPool:
	var pool: RewardPool = DungeonTestSupport.make_pool(commons, uncommons, rares)
	pool.uncommon_base = 0.1
	pool.uncommon_pity_step = 0.1
	pool.rare_base = 0.05
	pool.rare_pity_step = 0.05
	pool.uncommon_ceiling_by_level = PackedFloat32Array([0.0, 0.3, 0.4])
	pool.rare_ceiling_by_level = PackedFloat32Array([0.0, 0.0, 0.2])
	return pool


func _pity(uncommon: int, rare: int) -> RarityPity:
	var pity := RarityPity.new()
	pity.uncommon = uncommon
	pity.rare = rare
	return pity


func _offer(pool: RewardPool, level: int, seed_value: int, pity: RarityPity = null) -> Array[CardData]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return RewardGenerator.new(pool).generate_offer(level, rng, -1, [], pity)


func _count(pool: RewardPool, level: int, rarity: CardData.Rarity, pity: RarityPity = null) -> int:
	var hits: int = 0
	for s: int in TRIALS:
		for card: CardData in _offer(pool, level, s, pity):
			hits += 1 if card.rarity == rarity else 0
	return hits


func _cards(rarities: Array[int]) -> Array[CardData]:
	var out: Array[CardData] = []
	for rarity: int in rarities:
		out.append(DungeonTestSupport.make_card("Card %d" % out.size(), 1, rarity as CardData.Rarity))
	return out


func test_the_first_room_offers_only_commons_whatever_the_pity() -> void:
	var huge := _pity(100, 100)
	assert_eq(RewardGenerator.new(_pool()).rarity_chances(1, huge), Vector2.ZERO)
	assert_eq(_count(_pool(), 1, CardData.Rarity.UNCOMMON, huge) + _count(_pool(), 1, CardData.Rarity.RARE, huge), 0)


func test_the_second_room_caps_uncommons_and_never_offers_a_rare() -> void:
	var pool: RewardPool = _pool()
	var chances: Vector2 = RewardGenerator.new(pool).rarity_chances(2, _pity(100, 100))
	assert_almost_eq(chances.x, pool.uncommon_ceiling(2), 0.0001, "uncommon clamped by the room's ceiling")
	assert_eq(chances.y, 0.0)
	assert_eq(_count(pool, 2, CardData.Rarity.RARE, _pity(100, 100)), 0)
	assert_gt(_count(pool, 2, CardData.Rarity.UNCOMMON), 0)


func test_chances_are_base_plus_pity_steps_clamped_by_the_ceiling() -> void:
	var pool: RewardPool = _pool()
	var generator := RewardGenerator.new(pool)
	for level: int in [0, 1, 2, 3, 4, 50]:
		for counts: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 2), Vector2i(3, 5), Vector2i(40, 40)]:
			var expected_r: float = clampf(pool.rare_base + pool.rare_pity_step * counts.y, 0.0, pool.rare_ceiling(level))
			var expected_u: float = clampf(pool.uncommon_base + pool.uncommon_pity_step * counts.x, 0.0,
					pool.uncommon_ceiling(level))
			var chances: Vector2 = generator.rarity_chances(level, _pity(counts.x, counts.y))
			assert_almost_eq(chances.y, expected_r, 0.0001, "rare at level %d, pity %s" % [level, counts])
			assert_almost_eq(chances.x, minf(expected_u, 1.0 - expected_r), 0.0001, "uncommon at level %d" % level)
	assert_eq(generator.rarity_chances(3), generator.rarity_chances(3, RarityPity.new()), "no pity = a fresh counter")


func test_the_last_ceiling_entry_holds_for_every_deeper_room() -> void:
	var pool: RewardPool = _pool()
	var last: int = pool.rare_ceiling_by_level.size()
	assert_eq(pool.rare_ceiling(last + 10), pool.rare_ceiling(last))
	assert_eq(pool.uncommon_ceiling(last + 10), pool.uncommon_ceiling(last))
	pool.rare_ceiling_by_level = PackedFloat32Array()
	assert_eq(pool.rare_ceiling(5), 0.0, "an empty table means never")


func test_pity_raises_the_sampled_rare_share() -> void:
	var pool: RewardPool = _pool()
	var deep: int = pool.rare_ceiling_by_level.size()
	assert_gt(_count(pool, deep, CardData.Rarity.RARE, _pity(0, 10)), _count(pool, deep, CardData.Rarity.RARE))
	var chances: Vector2 = RewardGenerator.new(pool).rarity_chances(deep, _pity(0, 10))
	var share: float = _count(pool, deep, CardData.Rarity.RARE, _pity(0, 10)) / float(TRIALS * pool.offer_size)
	assert_almost_eq(share, chances.y, 0.05)


func test_pity_counts_offers_without_each_rarity_and_resets_on_it() -> void:
	var pity := RarityPity.new()
	pity.record(_cards([CardData.Rarity.COMMON, CardData.Rarity.COMMON]))
	pity.record(_cards([CardData.Rarity.COMMON]))
	assert_eq([pity.uncommon, pity.rare], [2, 2], "commons only raise both")
	pity.record(_cards([CardData.Rarity.COMMON, CardData.Rarity.UNCOMMON]))
	assert_eq([pity.uncommon, pity.rare], [0, 3], "an uncommon resets only the uncommon pity")
	pity.record(_cards([CardData.Rarity.RARE, CardData.Rarity.COMMON]))
	assert_eq([pity.uncommon, pity.rare], [0, 0], "a rare is uncommon or better: resets both")
	pity.record([])
	assert_eq([pity.uncommon, pity.rare], [0, 0], "an empty offer changes nothing")


func test_a_settled_level_offer_moves_the_run_pity() -> void:
	var run := RunState.new()
	run.mark_level_offered(_cards([CardData.Rarity.COMMON]))
	assert_eq([run.rarity_pity.uncommon, run.rarity_pity.rare], [1, 1])
	run.mark_level_offered()
	assert_eq([run.rarity_pity.uncommon, run.rarity_pity.rare], [1, 1], "an offer passed as empty (forced) is not counted")
	assert_eq(run.levels_offered, 2)


func test_generating_an_offer_never_moves_the_pity() -> void:
	var pity := _pity(2, 3)
	for s: int in 20:
		_offer(_pool(), 3, s, pity)
	assert_eq([pity.uncommon, pity.rare], [2, 3], "only the settled offer is recorded (rerolls, shop stock)")


func test_empty_rarity_falls_back_down_then_up() -> void:
	var no_rares: RewardPool = _pool(4, 4, 0)
	assert_eq(_offer(no_rares, 50, 1).size(), no_rares.offer_size)
	assert_eq(_count(no_rares, 50, CardData.Rarity.RARE, _pity(10, 10)), 0)
	var only_rares: RewardPool = _pool(0, 0, 4)
	assert_eq(_offer(only_rares, 1, 1).size(), only_rares.offer_size, "only rares: still an offer")
	var no_commons: RewardPool = _pool(0, 4, 0)
	assert_eq(_offer(no_commons, 1, 1).size(), no_commons.offer_size, "common empty falls back upward")


func test_no_duplicates_small_pool_and_determinism() -> void:
	var pool: RewardPool = _pool(4, 3, 4)
	for s: int in 200:
		var offer: Array[CardData] = _offer(pool, 8, s, _pity(5, 5))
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
