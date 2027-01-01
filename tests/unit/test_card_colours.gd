extends GutTest
## A card's colour comes from what it does (PRD new-moonlight-meter FR-18, FR-19): one or two colours, left to right.
## Fixture cards only; the colours themselves are read from a palette built here.

const K = preload("res://tests/support/combat_test_kit.gd")
const R = Targeting.Rule

var _p: CardKindPalette


func before_each() -> void:
	_p = CardKindPalette.new()


func _colors(effects: Array[CardEffect], rule: Targeting.Rule = R.OPPONENT_FRONT) -> Array[Color]:
	return _p.colors_of(K.card(1, effects, rule))


func test_colour_rule() -> void:
	var red: Color = _p.attack_color
	var blue: Color = _p.defense_color
	var yellow: Color = _p.spender_color
	var pink: Color = _p.link_color
	var purple: Color = _p.utility_color
	assert_eq(_colors([K.dmg(3)]), [red] as Array[Color], "attack")
	assert_eq(_colors([K.blk(3)], R.SELF), [blue] as Array[Color], "defense")
	assert_eq(_colors([K.dmg(3), K.blk(2)]), [red, blue] as Array[Color], "plain hit and block")
	assert_eq(_colors([K.spend(2), K.paid(K.dmg(5))]), [yellow] as Array[Color], "attack spender")
	assert_eq(_colors([K.blk(2), K.spend(2), K.paid(K.shield_fx(1))], R.SELF), [yellow] as Array[Color],
		"defense spender")
	assert_eq(_colors([K.spend(2), K.paid(K.draw(2))], R.SELF), [yellow] as Array[Color], "pure utility spender")
	var link: CardData = K.card(1, [K.blk(2)], R.SELF)
	link.moon_phase = true
	assert_eq(_p.colors_of(link), [pink] as Array[Color], "link")
	var link_spender: CardData = K.card(1, [K.spend(2), K.paid(K.dmg(4))])
	link_spender.dynamic_cost = true
	assert_eq(_p.colors_of(link_spender), [pink] as Array[Color], "a Linker is pink even when it spends")
	var linker_kind: CardData = K.card(1, [K.dmg(3), K.draw(1)])
	linker_kind.kind = CardData.Kind.LINKER
	assert_eq(_p.colors_of(linker_kind), [pink] as Array[Color], "the Linker kind alone is pink")
	assert_eq(_colors([K.draw(2)], R.SELF), [purple] as Array[Color], "draw")
	assert_eq(_colors([K.dmg(2, R.SELF)], R.SELF), [_p.curse_color] as Array[Color], "a card that only hurts the witch")


## Utility halves (ADR card-colours-show-utility-halves-and-linkers-are-their-own-pink-kind): attack or defense with a
## utility effect beside is half purple; all three keep red and blue; drawbacks are not utility.
func test_utility_halves() -> void:
	var red: Color = _p.attack_color
	var blue: Color = _p.defense_color
	var purple: Color = _p.utility_color
	assert_eq(_colors([K.dmg(3), K.draw(1)]), [red, purple] as Array[Color], "hit and draw")
	assert_eq(_colors([K.dmg(3), K.sleep_fx()]), [red, purple] as Array[Color], "hit and a status on the enemy")
	assert_eq(_colors([K.blk(3), K.draw(1)], R.SELF), [blue, purple] as Array[Color], "block and draw")
	assert_eq(_colors([K.tempt_fx(R.OPPONENT_FRONT), K.blk(3)]), [blue, purple] as Array[Color], "Tempt and block")
	assert_eq(_colors([K.shield_fx(1), K.mana(1)], R.SELF), [blue, purple] as Array[Color], "Shield and mana")
	assert_eq(_colors([K.dmg(3), K.blk(2), K.draw(1)]), [red, blue] as Array[Color], "all three: red and blue win")
	var recoil := RecoilEffect.new()
	assert_eq(_colors([recoil], R.SELF), [blue] as Array[Color], "Recoil alone is defense")
	assert_eq(_colors([K.blk(3), recoil], R.SELF), [blue] as Array[Color], "block and Recoil stay one colour")
	assert_eq(_colors([K.dmg(3), recoil]), [red, blue] as Array[Color], "hit and Recoil")
	assert_eq(_colors([K.discount(1), K.draw(1)], R.SELF), [purple] as Array[Color], "utility alone stays one colour")
	assert_eq(_colors([K.dmg(3), K.dmg(1, R.SELF)]), [red] as Array[Color], "self damage is no utility")
	assert_eq(_colors([K.dmg(3), LoseBlockEffect.new()]), [red] as Array[Color], "losing block is no utility")
	var roles: Dictionary = {
		CardKindPalette.Role.ATTACK_UTILITY: K.card(1, [K.dmg(3), K.draw(1)]),
		CardKindPalette.Role.DEFENSE_UTILITY: K.card(1, [K.blk(3), K.draw(1)], R.SELF),
	}
	for role: CardKindPalette.Role in roles:
		assert_eq(CardKindPalette.role_of(roles[role]), role)
		assert_false(CardKindPalette.is_single_colour(role), "two colours")


## A merged (cauldron) card follows the same rule from its combined effects.
func test_merged_cards_follow_their_combined_effects() -> void:
	var hit: CardData = K.card(1, [K.dmg(3)])
	var draw: CardData = K.card(1, [K.draw(1)], R.SELF)
	var guard: CardData = K.card(1, [K.blk(3)], R.SELF)
	assert_eq(_p.colors_of(CardMerger.merge(hit, draw)), [_p.attack_color, _p.utility_color] as Array[Color])
	assert_eq(_p.colors_of(CardMerger.merge(guard, draw)), [_p.defense_color, _p.utility_color] as Array[Color])
	assert_eq(_p.colors_of(CardMerger.merge(hit, guard)), [_p.attack_color, _p.defense_color] as Array[Color])


## Obi casts a Linker by what it does: the hop when it hurts an enemy, else the ward when it protects, else the rise.
func test_linkers_cast_by_what_they_do() -> void:
	var cases: Array = [
		[[K.dmg(3), K.blk(2)], R.OPPONENT_FRONT, CardData.Kind.ATTACK],
		[[K.blk(2), K.draw(1)], R.SELF, CardData.Kind.DEFENSE],
		[[K.draw(1)], R.SELF, CardData.Kind.UTILITY],
		[[] as Array[CardEffect], R.SELF, CardData.Kind.UTILITY],
	]
	for case: Array in cases:
		var effects: Array[CardEffect] = []
		effects.assign(case[0])
		var card: CardData = K.card(1, effects, case[1])
		card.kind = CardData.Kind.LINKER
		card.moon_phase = true
		assert_eq(card.cast_kind(), case[2], str(case))
		assert_eq(SequenceEntry.of_card(card, null).kind(), case[2], "the sequence entry casts it the same way")
	var plain: CardData = K.card(1, [K.draw(1)], R.SELF)
	plain.kind = CardData.Kind.DEFENSE
	assert_eq(plain.cast_kind(), CardData.Kind.DEFENSE, "other kinds cast as their kind")
