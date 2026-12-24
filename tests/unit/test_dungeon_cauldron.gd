extends GutTest
## CardMerger naming and CauldronSession slot rules.

var run: RunState


func before_each() -> void:
	run = RunState.start(null, _typed_deck(), 40, 1)


## Four single-colour cards of four different types (attack, defense, utility, spender): any two of them may be brewed;
## the fifth, a link card, is refused by the cauldron.
static func _typed_deck() -> Array[CardData]:
	return [_attack("Card 0"), _defense("Card 1"), DungeonTestSupport.make_card("Card 2"), _spender("Card 3"),
			_link("Card 4")] as Array[CardData]


static func _attack(card_name: String) -> CardData:
	var card: CardData = DungeonTestSupport.make_card(card_name)
	card.effects = [DamageEffect.new()] as Array[CardEffect]
	return card


static func _defense(card_name: String) -> CardData:
	var card: CardData = DungeonTestSupport.make_card(card_name)
	card.target_rule = Targeting.Rule.SELF
	card.effects = [BlockEffect.new()] as Array[CardEffect]
	return card


static func _both(card_name: String) -> CardData:
	var card: CardData = _attack(card_name)
	var block := BlockEffect.new()
	block.target = Targeting.Rule.SELF
	card.effects = [DamageEffect.new(), block] as Array[CardEffect]
	return card


static func _spender(card_name: String) -> CardData:
	var card: CardData = DungeonTestSupport.make_card(card_name)
	var gate := SpendMoonlightEffect.new()
	gate.cost = 1
	card.effects = [gate, DungeonTestEffect.new()] as Array[CardEffect]
	return card


static func _link(card_name: String) -> CardData:
	var card: CardData = DungeonTestSupport.make_card(card_name)
	card.moon_phase = true
	card.moon_phase_cost = 1
	return card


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
	assert_eq(session.second_index, -1, "a link card never goes in")
	session.pick(3)
	assert_eq(session.second_index, 3)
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
	session.pick(3)
	assert_eq([session.first_index, session.second_index], [0, 3])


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
	var card: CardData = _attack("Strike")
	var guard: CardData = _defense("Guard")
	run = RunState.start(null, [card, card, guard, guard] as Array[CardData], 40, 1)
	var session := CauldronSession.new(run)
	session.pick(1)
	session.pick(3)
	assert_not_null(session.confirm())
	assert_eq(run.deck.size(), 5, "every copy stays, one new card")


func test_cards_that_cannot_merge_are_not_pickable() -> void:
	var odd: CardData = DungeonTestSupport.make_card("Wild")
	odd.wildcard = true
	run = RunState.start(null, [odd, _attack("A"), _defense("B")] as Array[CardData], 40, 1)
	var session := CauldronSession.new(run)
	assert_false(session.is_pickable(0))
	session.pick(0)
	assert_eq(session.first_index, -1)
	run = RunState.start(null, [odd, _attack("A")] as Array[CardData], 40, 1)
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


func test_only_single_colour_cards_of_different_colours_pair() -> void:
	var cards: Dictionary[String, CardData] = {"attack": _attack("A"), "defense": _defense("D"), "both": _both("AD"),
			"attack_utility": _with_draw(_attack("AU")), "defense_utility": _with_draw(_defense("DU")),
			"utility": DungeonTestSupport.make_card("U"), "spender": _spender("S"), "link": _link("L")}
	var singles: Array[String] = ["attack", "defense", "utility", "spender"]
	for a: String in cards:
		assert_eq(CardMerger.can_merge_card(cards[a]), singles.has(a), a)
		for b: String in cards:
			var expected: bool = singles.has(a) and singles.has(b) and a != b
			assert_eq(CardMerger.can_pair(cards[a], _copy_of(cards[b])), expected, "%s + %s" % [a, b])
	var linker: CardData = _attack("Plain kind Linker")
	linker.kind = CardData.Kind.LINKER
	assert_false(CardMerger.can_merge_card(linker), "the Linker kind alone is refused")


func test_refused_cards_say_why() -> void:
	var legendary: CardData = CardMerger.merge(_attack("A"), _defense("D"))
	run = RunState.start(null, [_attack("A"), _both("AD"), _with_draw(_defense("DU")), _link("L"), legendary,
			_attack("B"), _defense("D")] as Array[CardData], 40, 1)
	var session := CauldronSession.new(run)
	assert_eq(session.block_reason(0), "", "pickable")
	assert_eq(session.block_reason(1), CauldronSession.REASON_DOUBLE)
	assert_eq(session.block_reason(2), CauldronSession.REASON_DOUBLE)
	assert_eq(session.block_reason(3), CauldronSession.REASON_LINKER)
	assert_eq(session.block_reason(4), CauldronSession.REASON_LEGENDARY)
	session.pick(0)
	assert_eq(session.block_reason(5), CauldronSession.REASON_SAME_TYPE)
	assert_true(session.is_pickable(6))


static func _with_draw(card: CardData) -> CardData:
	var effects: Array[CardEffect] = card.effects.duplicate()
	effects.append(DrawEffect.new())
	card.effects = effects
	return card


func test_legendary_cards_never_go_into_the_cauldron() -> void:
	var merged: CardData = CardMerger.merge(_attack("A"), _defense("D"))
	assert_false(CardMerger.can_merge_card(merged))
	assert_false(CardMerger.can_pair(merged, DungeonTestSupport.make_card("U")))
	assert_not_null(CardMerger.merge(merged, DungeonTestSupport.make_card("U")), "a saved recipe still rebuilds")
	run = RunState.start(null, [merged, DungeonTestSupport.make_card("U")] as Array[CardData], 40, 1)
	assert_false(run.can_merge())
	assert_false(CauldronSession.new(run).is_pickable(0))


func test_a_deck_of_one_type_has_no_valid_pair() -> void:
	run = RunState.start(null, [_attack("A"), _attack("B"), _both("C")] as Array[CardData], 40, 1)
	assert_false(run.can_merge(), "two attacks share red and attack + defense never goes in")
	assert_false(CauldronSession.new(run).can_merge())
	run.add_card(DungeonTestSupport.make_card("U"))
	assert_true(run.can_merge(), "a utility card pairs with any of them")


func test_session_refuses_a_second_card_of_the_same_type() -> void:
	run = RunState.start(null, [_attack("A"), _attack("B"), _both("C"), _defense("D")] as Array[CardData], 40, 1)
	var session := CauldronSession.new(run)
	assert_true(session.is_pickable(1), "both slots empty: every accepted card")
	session.pick(0)
	assert_false(session.is_pickable(1))
	assert_false(session.is_pickable(2))
	assert_eq(session.block_reason(1), CauldronSession.REASON_SAME_TYPE)
	assert_true(session.is_pickable(0), "the slotted card can be taken out")
	session.pick(1)
	assert_eq(session.second_index, -1, "refused")
	session.pick(3)
	assert_eq(session.second_index, 3)
	assert_true(session.is_ready())
	session.select_slot(CauldronSession.Slot.FIRST)
	assert_false(session.is_pickable(2), "replacing the first card must still pair with the defense")
	assert_true(session.is_pickable(1))


static func _copy_of(card: CardData) -> CardData:
	return card.duplicate() as CardData


## With single colours only, a deck that can brew always has a partner for any first pick: a valid pair holds a colour
## other than the picked card's, and that card pairs with it.
func test_a_first_pick_has_a_partner_while_the_deck_can_brew() -> void:
	run = RunState.start(null, [_attack("A"), _attack("B"), _both("AD"), _defense("D")] as Array[CardData], 40, 1)
	var session := CauldronSession.new(run)
	assert_true(session.partner_has_match(), "empty slots")
	for i: int in [0, 1, 3]:
		session.pick(i)
		assert_true(session.partner_has_match(), "card %d" % i)
		session.pick(i)
