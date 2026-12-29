extends GutTest
## The Moonlight meter onboarding rules (core/onboarding), on in-memory cards.

func before_each() -> void:
	MoonlightOnboarding.reset()


func after_each() -> void:
	MoonlightOnboarding.reset()


func _plain() -> CardData:
	return CardData.new()


func _spender() -> CardData:
	var card := CardData.new()
	var gate := SpendMoonlightEffect.new()
	gate.cost = 2
	card.effects.append(gate)
	return card


func _phase() -> CardData:
	var card := CardData.new()
	card.moon_phase = true
	return card


func _deck(cards: Array) -> Array[CardData]:
	var out: Array[CardData] = []
	for card: Variant in cards:
		out.append(card as CardData)
	return out


func test_meter_is_hidden_without_a_moonlight_card() -> void:
	assert_eq(MoonlightOnboarding.meter_mode(_deck([_plain()]), false), MoonlightOnboarding.Mode.HIDDEN)


func test_meter_is_hidden_in_the_prologue_even_with_a_spender() -> void:
	assert_eq(MoonlightOnboarding.meter_mode(_deck([_spender()]), true), MoonlightOnboarding.Mode.HIDDEN)


func test_a_spender_or_a_moon_phase_card_reveals_the_meter() -> void:
	assert_eq(MoonlightOnboarding.meter_mode(_deck([_plain(), _spender()]), false), MoonlightOnboarding.Mode.REVEAL)
	assert_eq(MoonlightOnboarding.meter_mode(_deck([_phase()]), false), MoonlightOnboarding.Mode.REVEAL)


func test_meter_is_visible_for_good_once_done() -> void:
	MoonlightOnboarding.mark_done()
	assert_true(MoonlightOnboarding.is_done())
	assert_eq(MoonlightOnboarding.meter_mode(_deck([_plain()]), true), MoonlightOnboarding.Mode.VISIBLE)
	assert_eq(MoonlightOnboarding.meter_mode(_deck([_spender()]), false), MoonlightOnboarding.Mode.VISIBLE)


func test_fixed_offer_is_only_the_first_of_a_run_and_only_before_done() -> void:
	assert_true(MoonlightOnboarding.fixed_offer_due(0))
	assert_false(MoonlightOnboarding.fixed_offer_due(1))
	MoonlightOnboarding.mark_done()
	assert_false(MoonlightOnboarding.fixed_offer_due(0))


func test_reset_clears_the_flag_and_the_beat_once_flags() -> void:
	MoonlightOnboarding.mark_done()
	GameState.set_flag(MoonlightOnboarding.BEAT_ONCE_FLAG)
	GameState.set_flag(MoonlightOnboarding.SPENT_ONCE_FLAG)
	MoonlightOnboarding.reset()
	assert_false(MoonlightOnboarding.is_done())
	assert_false(GameState.get_flag(MoonlightOnboarding.BEAT_ONCE_FLAG))
	assert_false(GameState.get_flag(MoonlightOnboarding.SPENT_ONCE_FLAG))


func test_the_spent_beat_uses_the_flag_reset_clears() -> void:
	var beats: Array[StoryBeat] = StoryBeatLibrary.load_beats().filter(func(beat: StoryBeat) -> bool: return beat.trigger == StoryTriggers.MOONLIGHT_SPENT)
	assert_false(beats.is_empty())
	for beat: StoryBeat in beats:
		assert_eq(beat.once, StoryBeat.OnceScope.SAVE, "%s: once per save" % beat.id)
		assert_eq(beat.get_once_flag(), MoonlightOnboarding.SPENT_ONCE_FLAG, "%s" % beat.id)


func test_fixed_offer_keeps_order_and_drops_inactive_cards() -> void:
	var list := MoonlightFirstOffer.new()
	var off := _spender()
	off.active = false
	list.cards = [_spender(), off, _spender()] as Array[CardData]
	var offer: Array[CardData] = MoonlightOnboarding.fixed_offer(list)
	assert_eq(offer.size(), 2)
	assert_false(offer.has(off))


func test_the_shipped_first_offer_has_active_spenders() -> void:
	var offer: Array[CardData] = MoonlightOnboarding.fixed_offer()
	assert_false(offer.is_empty())
	for card: CardData in offer:
		assert_true(MoonlightOnboarding.is_moonlight_card(card), card.display_name)
