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
	assert_eq(_colors([K.spend(2), K.paid(K.dmg(5))]), [red, yellow] as Array[Color], "attack spender")
	assert_eq(_colors([K.blk(2), K.spend(2), K.paid(K.shield_fx(1))], R.SELF), [blue, yellow] as Array[Color],
		"defense spender")
	assert_eq(_colors([K.spend(2), K.paid(K.draw(2))], R.SELF), [yellow] as Array[Color], "pure utility spender")
	var link: CardData = K.card(1, [K.blk(2)], R.SELF)
	link.moon_phase = true
	assert_eq(_p.colors_of(link), [pink] as Array[Color], "link")
	var link_spender: CardData = K.card(1, [K.spend(2), K.paid(K.dmg(4))])
	link_spender.dynamic_cost = true
	assert_eq(_p.colors_of(link_spender), [pink, yellow] as Array[Color], "link spender")
	assert_eq(_colors([K.draw(2)], R.SELF), [purple] as Array[Color], "draw")
	assert_eq(_colors([K.dmg(2, R.SELF)], R.SELF), [_p.curse_color] as Array[Color], "a card that only hurts the witch")
