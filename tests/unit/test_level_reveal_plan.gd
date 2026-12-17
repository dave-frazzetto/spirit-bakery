extends GutTest
## LevelRevealPlan: the order and the flips of a level-up offer (PRD level-up-crystal-ball-reveal).

const C := CardData.Rarity.COMMON
const U := CardData.Rarity.UNCOMMON
const R := CardData.Rarity.RARE


func _offer(rarities: Array) -> Array[CardData]:
	var offer: Array[CardData] = []
	for i: int in rarities.size():
		var card := CardData.new()
		card.display_name = "Card %d" % i
		card.rarity = rarities[i]
		offer.append(card)
	return offer


func test_every_offer_is_sorted_by_rarity_and_keeps_the_order_within_one() -> void:
	for size: int in [0, 1, 2, 3]:
		for code: int in int(pow(3, size)):
			var rarities: Array = []
			for i: int in size:
				rarities.append([C, U, R][(code / int(pow(3, i))) % 3])
			var offer: Array[CardData] = _offer(rarities)
			var sorted: Array[CardData] = LevelRevealPlan.sorted(offer)
			assert_eq(sorted.size(), size, "no card is lost")
			for i: int in range(1, sorted.size()):
				var a: CardData = sorted[i - 1]
				var b: CardData = sorted[i]
				assert_true(a.rarity < b.rarity or (a.rarity == b.rarity and offer.find(a) < offer.find(b)),
						"%s: ascending and stable" % [rarities])


func test_each_rarity_plays_its_own_effect_and_a_reroll_plays_the_same_for_all() -> void:
	var settings := LevelRevealSettings.new()
	var offer: Array[CardData] = _offer([C, U, R])
	var steps: Array[LevelRevealPlan.Step] = LevelRevealPlan.steps(offer, settings)
	assert_eq(steps.map(func(s: LevelRevealPlan.Step) -> int: return s.effect), [
			LevelRevealPlan.Effect.COMMON, LevelRevealPlan.Effect.UNCOMMON, LevelRevealPlan.Effect.RARE])
	assert_eq(steps.map(func(s: LevelRevealPlan.Step) -> int: return s.index), [0, 1, 2], "left to right")
	assert_eq(steps[0].pause_seconds, settings.card_pause_seconds)
	assert_eq(steps[2].pause_seconds, 0.0, "nothing to wait for after the last card")
	assert_eq(steps[0].shake_seconds + steps[0].flight_seconds, 0.0, "a common card just turns")
	assert_gt(steps[1].shake_seconds, 0.0)
	assert_eq(steps[1].flight_seconds, 0.0)
	assert_eq(steps[2].shake_from, steps[1].shake_from, "a rare starts like an uncommon")
	assert_eq(steps[2].flight_seconds, settings.rare_flight_seconds)
	for step: LevelRevealPlan.Step in LevelRevealPlan.steps(offer, settings, true):
		assert_eq(step.shake_seconds + step.flight_seconds, 0.0)
		assert_eq(step.effect, LevelRevealPlan.Effect.PLAIN)
		assert_eq(step.flip_seconds, settings.redeal_flip_seconds)
	assert_eq(LevelRevealPlan.effect_of(CardData.Rarity.LEGENDARY), LevelRevealPlan.Effect.RARE)


func test_the_first_ritual_cannot_be_skipped_and_later_ones_take_the_set_taps() -> void:
	var first := LevelRevealSkip.new(false, 3)
	for i: int in 10:
		assert_false(first.tap(), "never on the first one")
	var later := LevelRevealSkip.new(true, 3)
	assert_eq([later.tap(), later.tap(), later.tap(), later.tap()], [false, false, true, false], "once, on the third")
