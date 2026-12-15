extends GutTest
## Bones (run currency) and the bone shop rules (ShopSession). Prices come from an in-memory ShopSettings.


func _settings() -> ShopSettings:
	var s := ShopSettings.new()
	s.stock_size = 4
	s.price_common = 3
	s.price_uncommon = 5
	s.price_rare = 9
	s.removal_price = 4
	s.removal_price_step = 2
	return s


func _run(bones: int, deck_size: int = 5) -> RunState:
	var deck: Array[CardData] = []
	for i: int in deck_size:
		var card := CardData.new()
		card.display_name = "Deck %d" % i
		deck.append(card)
	var run := RunState.start(null, deck, 40, 7)
	run.add_bones(bones)
	run.current_node_id = &"shop"
	return run


func _encounter(enemy_count: int) -> EncounterData:
	var encounter := EncounterData.new()
	for i: int in enemy_count:
		encounter.enemies.append(EnemyData.new())
	return encounter


func test_bones_per_defeated_enemy() -> void:
	assert_eq(RunState.bones_for_encounter(_encounter(3), 4), 12)
	assert_eq(RunState.bones_for_encounter(_encounter(1), 4), 4)
	assert_eq(RunState.bones_for_encounter(null, 4), 0)


func test_spending_needs_enough_bones_and_keeps_the_earned_total() -> void:
	var run := _run(10)
	assert_false(run.spend_bones(11), "cannot overspend")
	assert_eq(run.bones, 10)
	assert_true(run.spend_bones(4))
	assert_eq(run.bones, 6)
	assert_eq(run.bones_gained, 10, "spending does not lower what was earned")


func test_stock_never_holds_a_legendary_card() -> void:
	var pool: RewardPool = DungeonTestSupport.make_pool(4, 3, 4)
	var legendary: CardData = DungeonTestSupport.make_card("Legend", 1, CardData.Rarity.LEGENDARY)
	pool.cards.append(legendary)
	for s: int in 50:
		var rng := RandomNumberGenerator.new()
		rng.seed = s
		assert_false(RewardGenerator.new(pool).generate_offer(6, rng, 8).has(legendary))


func test_stock_comes_from_the_pool_once_per_shop_and_leaves_the_pool_alone() -> void:
	var pool: RewardPool = DungeonTestSupport.make_pool(4, 3, 4)
	var offer_size: int = pool.offer_size
	var settings := _settings()
	var run := _run(100)
	var stock: Array[CardData] = ShopSession.new(run, settings, pool, &"shop").get_stock()
	assert_eq(stock.size(), settings.stock_size)
	for card: CardData in stock:
		assert_true(pool.cards.has(card))
	assert_eq(ShopSession.new(run, settings, pool, &"shop").get_stock(), stock, "reopening shows the same shelf")
	assert_eq(pool.offer_size, offer_size, "the shared pool is never changed")


func test_buying_pays_the_rarity_price_and_moves_the_card_to_the_deck() -> void:
	var settings := _settings()
	var run := _run(100)
	var session := ShopSession.new(run, settings, DungeonTestSupport.make_pool(4, 3, 4), &"shop")
	var card: CardData = session.get_stock()[0]
	var price: int = settings.price_of(card)
	var deck_before: int = run.deck.size()
	assert_eq(session.buy(0), card)
	assert_eq(run.bones, 100 - price)
	assert_eq(run.deck.size(), deck_before + 1)
	assert_true(run.deck.has(card))
	assert_false(session.get_stock().has(card), "sold cards leave the shelf")


func test_cannot_buy_without_enough_bones() -> void:
	var settings := _settings()
	var run := _run(0)
	var session := ShopSession.new(run, settings, DungeonTestSupport.make_pool(4, 3, 4), &"shop")
	var stock_size: int = session.get_stock().size()
	assert_false(session.can_buy(0))
	assert_null(session.buy(0))
	assert_eq(session.get_stock().size(), stock_size)


func test_removal_costs_more_each_time_and_respects_the_minimum_deck() -> void:
	var settings := _settings()
	var run := _run(100, 3)
	run.min_deck_size = 2
	var session := ShopSession.new(run, settings, null, &"shop")
	assert_eq(session.removal_price(), settings.removal_price)
	assert_true(session.remove(0))
	assert_eq(run.bones, 100 - settings.removal_price)
	assert_eq(session.removal_price(), settings.removal_price + settings.removal_price_step)
	assert_false(session.remove(0), "the deck never drops below its minimum")
	assert_eq(run.deck.size(), 2)


func test_removal_needs_enough_bones() -> void:
	var settings := _settings()
	var run := _run(settings.removal_price - 1)
	var session := ShopSession.new(run, settings, null, &"shop")
	assert_false(session.remove(0))
	assert_eq(run.deck.size(), 5)


func test_bone_burst_shares_the_amount_among_its_icons() -> void:
	for amount: int in [1, 5, 24, 25, 97]:
		var icons: int = clampi(amount, 0, 24)
		var total: int = 0
		for i: int in icons:
			total += BoneBurst._share(amount, icons, i)
		assert_eq(total, amount, "%d bones" % amount)


func test_stock_uses_the_shop_level_and_stock_size() -> void:
	var pool: RewardPool = DungeonTestSupport.make_pool(6, 4, 4)
	var settings := _settings()
	var stock: Array[CardData] = ShopSession.new(_run(0), settings, pool, &"shop", 1).get_stock()
	assert_eq(stock.size(), settings.stock_size)
	for card: CardData in stock:
		assert_eq(card.rarity, CardData.Rarity.COMMON, "level 1 sells commons only")
