extends GutTest
## CardMerger naming and CauldronSession slot rules.

var run: RunState


func before_each() -> void:
	run = RunState.start(null, DungeonTestSupport.make_deck(5), 40, 1)


func test_merged_card_takes_effect_from_one_and_cost_from_other() -> void:
	var effect_card: CardData = DungeonTestSupport.make_card("Sticky Sweep", 1, 1, CardData.Rarity.COMMON, 4)
	effect_card.target_rule = Targeting.Rule.OPPONENT_BACK
	var cost_card: CardData = DungeonTestSupport.make_card("Iced Bulwark", 3, 2, CardData.Rarity.MEDIUM, 7)
	var merged: CardData = CardMerger.merge(effect_card, cost_card)
	assert_eq(merged.display_name, "Sticky-Iced Bake")
	assert_eq(merged.cost, 3)
	assert_eq(merged.sacrifice_value, 2)
	assert_eq(merged.target_rule, Targeting.Rule.OPPONENT_BACK, "target rule comes with the effect")
	assert_eq(merged.effects.size(), 1)
	assert_eq((merged.effects[0] as DungeonTestEffect).amount, 4)
	assert_eq(merged.get_rules_text(), "Test 4")


func test_names_stay_short_when_merging_merged_cards() -> void:
	assert_eq(CardMerger.make_name("Sticky-Iced Bake", "Heart Tart"), "Sticky-Iced-Heart Bake")
	assert_eq(CardMerger.make_name("", "X"), "Mystery-X Bake")


func test_merge_with_null_is_refused() -> void:
	assert_null(CardMerger.merge(null, DungeonTestSupport.make_card("A")))


func test_pick_fills_effect_then_cost() -> void:
	var session := CauldronSession.new(run)
	assert_false(session.is_ready())
	session.pick(2)
	assert_eq(session.effect_index, 2)
	assert_eq(session.active_slot, CauldronSession.Slot.COST)
	session.pick(4)
	assert_eq(session.cost_index, 4)
	assert_true(session.is_ready())
	assert_not_null(session.preview())


func test_same_card_cannot_fill_both_slots() -> void:
	var session := CauldronSession.new(run)
	session.pick(1)
	session.pick(1)
	assert_eq(session.effect_index, -1, "picking again takes it out")
	assert_eq(session.cost_index, -1)
	session.pick(1)
	session.pick(3)
	assert_ne(session.effect_index, session.cost_index)


func test_clear_swap_and_repick() -> void:
	var session := CauldronSession.new(run)
	session.pick(0)
	session.pick(1)
	session.swap_slots()
	assert_eq([session.effect_index, session.cost_index], [1, 0])
	assert_eq(session.preview().cost, run.deck[0].cost, "swap changes which card gives the cost")
	session.clear_slot(CauldronSession.Slot.EFFECT)
	assert_false(session.is_ready())
	assert_null(session.preview())
	session.pick(3)
	assert_eq(session.effect_index, 3)


func test_full_slots_replace_the_active_one() -> void:
	var session := CauldronSession.new(run)
	session.pick(0)
	session.pick(1)
	session.select_slot(CauldronSession.Slot.COST)
	session.pick(4)
	assert_eq([session.effect_index, session.cost_index], [0, 4])


func test_confirm_consumes_both_cards_and_adds_the_new_one() -> void:
	var session := CauldronSession.new(run)
	var first: CardData = run.deck[1]
	var second: CardData = run.deck[3]
	session.pick(1)
	session.pick(3)
	var merged: CardData = session.confirm()
	assert_not_null(merged)
	assert_eq(run.deck.size(), 4, "two consumed, one added")
	assert_false(run.deck.has(first))
	assert_false(run.deck.has(second))
	assert_eq(run.deck[run.deck.size() - 1], merged)
	assert_true(session.confirmed)
	assert_null(session.confirm(), "only once")
	session.pick(0)
	assert_eq(session.effect_index, -1, "no picking after confirming")


func test_confirm_needs_both_slots() -> void:
	var session := CauldronSession.new(run)
	session.pick(0)
	assert_null(session.confirm())
	assert_eq(run.deck.size(), 5)


func test_duplicate_resources_in_deck_are_handled_by_index() -> void:
	var card: CardData = DungeonTestSupport.make_card("Strike")
	run = RunState.start(null, [card, card, card] as Array[CardData], 40, 1)
	var session := CauldronSession.new(run)
	session.pick(0)
	session.pick(1)
	assert_not_null(session.confirm())
	assert_eq(run.deck.size(), 2)
	assert_eq(run.deck[0], card, "the third copy is still there")


func test_decks_with_fewer_than_two_cards_cannot_merge() -> void:
	run = RunState.start(null, DungeonTestSupport.make_deck(1), 40, 1)
	var session := CauldronSession.new(run)
	assert_false(session.can_merge())
	session.pick(0)
	assert_eq(session.effect_index, -1)
	assert_null(session.confirm())
	run = RunState.start(null, [] as Array[CardData], 40, 1)
	session = CauldronSession.new(run)
	session.pick(0)
	assert_false(session.is_ready())
