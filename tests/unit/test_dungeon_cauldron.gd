extends GutTest
## CardMerger naming and CauldronSession slot rules.

var run: RunState


func before_each() -> void:
	run = RunState.start(null, DungeonTestSupport.make_deck(5), 40, 1)


func test_merged_card_does_both_effects_in_order_for_the_summed_cost() -> void:
	var first: CardData = DungeonTestSupport.make_card("Sticky Sweep", 1, CardData.Rarity.COMMON, 4)
	var second: CardData = DungeonTestSupport.make_card("Iced Bulwark", 3, CardData.Rarity.UNCOMMON, 7)
	var merged: CardData = CardMerger.merge(first, second)
	assert_eq(merged.display_name, "Sticky Sweep Iced Bulwark")
	assert_eq(merged.cost, 4)
	assert_eq(merged.rarity, CardData.Rarity.LEGENDARY, "cauldron cards are Legendary")
	assert_eq(merged.effects.size(), 2)
	assert_eq((merged.effects[0] as DungeonTestEffect).amount, 4, "the first card's effect resolves first")
	assert_eq((merged.effects[1] as DungeonTestEffect).amount, 7)
	assert_eq(merged.get_rules_text(), "Test 4. Test 7")
	(merged.effects[0] as DungeonTestEffect).amount = 99
	assert_eq((first.effects[0] as DungeonTestEffect).amount, 4, "effects are copies, not shared")


func test_summed_cost_is_clamped_to_the_card_range() -> void:
	var merged: CardData = CardMerger.merge(DungeonTestSupport.make_card("A", 6), DungeonTestSupport.make_card("B", 7))
	assert_eq(merged.cost, CardMerger.MAX_COST)


func test_each_effect_keeps_its_own_cards_target() -> void:
	var attack: CardData = DungeonTestSupport.make_card("Punch")
	var hit := DamageEffect.new()
	attack.effects = [hit] as Array[CardEffect]
	var guard: CardData = DungeonTestSupport.make_card("Catch")
	guard.target_rule = Targeting.Rule.SELF
	var shield := BlockEffect.new()
	shield.target = Targeting.Rule.INHERIT
	guard.effects = [shield] as Array[CardEffect]
	var merged: CardData = CardMerger.merge(attack, guard)
	assert_true(merged.hits_aimed_enemy(), "the damage can still be aimed")
	assert_eq(merged.effects[0].target, Targeting.Rule.INHERIT, "a plain front-enemy effect stays inherited")
	assert_eq(merged.effects[1].target, Targeting.Rule.SELF, "the block stays on the witch")
	assert_eq(merged.effective_target_rule(), Targeting.Rule.OPPONENT_FRONT)
	assert_eq(hit.target, Targeting.Rule.INHERIT, "sources untouched")
	assert_eq(shield.target, Targeting.Rule.INHERIT)


func test_sweep_only_widens_the_effects_of_the_sweep_card() -> void:
	var sweeper: CardData = DungeonTestSupport.make_card("Wave")
	sweeper.sweep = true
	sweeper.effects = [DamageEffect.new()] as Array[CardEffect]
	var single: CardData = DungeonTestSupport.make_card("Poke")
	single.effects = [DamageEffect.new()] as Array[CardEffect]
	var merged: CardData = CardMerger.merge(single, sweeper)
	assert_false(merged.sweep)
	assert_eq(merged.effects[0].target, Targeting.Rule.INHERIT)
	assert_eq(merged.effects[1].target, Targeting.Rule.OPPONENT_ALL)
	assert_true(merged.get_rules_text().ends_with("to every enemy"))


func test_keywords_are_combined_and_odd_cards_are_refused() -> void:
	var a: CardData = DungeonTestSupport.make_card("A")
	a.ethereal = true
	var b: CardData = DungeonTestSupport.make_card("B")
	b.moon_phase = true
	b.moon_phase_cost = 4
	var merged: CardData = CardMerger.merge(a, b)
	assert_true(merged.ethereal)
	assert_true(merged.moon_phase)
	assert_eq(merged.moon_phase_cost, 4)
	for flag: String in ["wildcard", "fits_anywhere", "dynamic_cost", "token"]:
		var odd: CardData = DungeonTestSupport.make_card("Odd")
		odd.set(flag, true)
		assert_false(CardMerger.can_merge_card(odd), flag)
		assert_null(CardMerger.merge(odd, a), flag)


func test_names_are_both_full_names_in_order() -> void:
	assert_eq(CardMerger.make_name("Pillow Punch", "Dreamcatcher"), "Pillow Punch Dreamcatcher")
	assert_eq(CardMerger.make_name("Pillow Punch Dreamcatcher", "Heart Tart"), "Pillow Punch Dreamcatcher Heart Tart")
	assert_eq(CardMerger.make_name("", ""), "Mystery")


func test_merging_a_legendary_card_stays_legendary() -> void:
	var merged: CardData = CardMerger.merge(DungeonTestSupport.make_card("A"), DungeonTestSupport.make_card("B", 1, CardData.Rarity.RARE))
	assert_eq(CardMerger.merge(merged, DungeonTestSupport.make_card("C")).rarity, CardData.Rarity.LEGENDARY)


func test_merge_with_null_is_refused() -> void:
	assert_null(CardMerger.merge(null, DungeonTestSupport.make_card("A")))


func test_pick_fills_first_then_second() -> void:
	var session := CauldronSession.new(run)
	assert_false(session.is_ready())
	session.pick(2)
	assert_eq(session.first_index, 2)
	assert_eq(session.active_slot, CauldronSession.Slot.SECOND)
	session.pick(4)
	assert_eq(session.second_index, 4)
	assert_true(session.is_ready())
	assert_not_null(session.preview())


func test_same_card_cannot_fill_both_slots() -> void:
	var session := CauldronSession.new(run)
	session.pick(1)
	session.pick(1)
	assert_eq(session.first_index, -1, "picking again takes it out")
	assert_eq(session.second_index, -1)
	session.pick(1)
	session.pick(3)
	assert_ne(session.first_index, session.second_index)


func test_clear_swap_and_repick() -> void:
	var session := CauldronSession.new(run)
	session.pick(0)
	session.pick(1)
	session.swap_slots()
	assert_eq([session.first_index, session.second_index], [1, 0])
	assert_eq(session.preview().effects.size(), 2)
	assert_eq(session.preview().display_name, CardMerger.make_name(run.deck[1].display_name, run.deck[0].display_name), "swap changes the order")
	session.clear_slot(CauldronSession.Slot.FIRST)
	assert_false(session.is_ready())
	assert_null(session.preview())
	session.pick(3)
	assert_eq(session.first_index, 3)


func test_full_slots_replace_the_active_one() -> void:
	var session := CauldronSession.new(run)
	session.pick(0)
	session.pick(1)
	session.select_slot(CauldronSession.Slot.SECOND)
	session.pick(4)
	assert_eq([session.first_index, session.second_index], [0, 4])


func test_confirm_keeps_both_cards_and_adds_the_new_one() -> void:
	var session := CauldronSession.new(run)
	var first: CardData = run.deck[1]
	var second: CardData = run.deck[3]
	session.pick(1)
	session.pick(3)
	var merged: CardData = session.confirm()
	assert_not_null(merged)
	assert_eq(run.deck.size(), 6, "nothing consumed, one added")
	assert_true(run.deck.has(first))
	assert_true(run.deck.has(second))
	assert_eq(run.deck[run.deck.size() - 1], merged)
	assert_true(session.confirmed)
	assert_null(session.confirm(), "only once")
	session.pick(0)
	assert_eq(session.first_index, -1, "no picking after confirming")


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
	assert_eq(run.deck.size(), 4, "all three copies stay, one new card")


func test_cards_that_cannot_merge_are_not_pickable() -> void:
	var odd: CardData = DungeonTestSupport.make_card("Wild")
	odd.wildcard = true
	run = RunState.start(null, [odd, DungeonTestSupport.make_card("A"), DungeonTestSupport.make_card("B")] as Array[CardData], 40, 1)
	var session := CauldronSession.new(run)
	assert_false(session.is_pickable(0))
	session.pick(0)
	assert_eq(session.first_index, -1)
	run = RunState.start(null, [odd, DungeonTestSupport.make_card("A")] as Array[CardData], 40, 1)
	assert_false(run.can_merge(), "only one usable card")


func test_decks_with_fewer_than_two_cards_cannot_merge() -> void:
	run = RunState.start(null, DungeonTestSupport.make_deck(1), 40, 1)
	var session := CauldronSession.new(run)
	assert_false(session.can_merge())
	session.pick(0)
	assert_eq(session.first_index, -1)
	assert_null(session.confirm())
	run = RunState.start(null, [] as Array[CardData], 40, 1)
	session = CauldronSession.new(run)
	session.pick(0)
	assert_false(session.is_ready())
